--!strict
-- Lane C (JUOKSU Client): SurfaceScanner (Order = 48)
-- Ultra-lightweight Workspace:Spherecast scanner filtered STRICTLY to CollectionService-tagged
-- parkour surfaces (WallRun, SlideGate, VaultBlock, BoostRamp, FallbackFloor).
-- Event-driven tag caches -> ZERO per-frame GetTagged() or table allocations in hot paths!

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

export type WallScanResult = {
	Side: number, -- -1 = Left wall, +1 = Right wall
	Normal: Vector3,
	Part: BasePart,
	Position: Vector3,
	Distance: number,
}

local FALLBACK_FLOOR_TAG = "FallbackFloor"
local WALL_SPHERE_RADIUS = 1.25
local WALL_SCAN_DISTANCE = 4.6
local VAULT_SPHERE_RADIUS = 1.1
local VAULT_SCAN_DISTANCE = 4.5
local SLIDE_GATE_SPHERE_RADIUS = 1.15
local SLIDE_GATE_SCAN_DISTANCE = 5.5
local FLOOR_SPHERE_RADIUS = 1.2
local FLOOR_SCAN_DISTANCE = 5.2

local globalJanitor = Janitor.new()

local function makeIncludeParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.IgnoreWater = true
	params.FilterDescendantsInstances = {}
	return params
end

local wallRunParams = makeIncludeParams()
local slideGateParams = makeIncludeParams()
local vaultBlockParams = makeIncludeParams()
local boostRampParams = makeIncludeParams()
local fallbackFloorParams = makeIncludeParams()

local wallRunList: { Instance } = {}
local slideGateList: { Instance } = {}
local vaultBlockList: { Instance } = {}
local boostRampList: { Instance } = {}
local fallbackFloorList: { Instance } = {}

local initialized = false

local function bindTagCache(tagName: string, list: { Instance }, params: RaycastParams)
	local function syncFilter()
		params.FilterDescendantsInstances = list
	end

	local function addInst(inst: Instance)
		if table.find(list, inst) == nil then
			table.insert(list, inst)
			syncFilter()
		end
	end

	local function removeInst(inst: Instance)
		local idx = table.find(list, inst)
		if idx then
			table.remove(list, idx)
			syncFilter()
		end
	end

	for _, inst in CollectionService:GetTagged(tagName) do
		table.insert(list, inst)
	end
	syncFilter()

	globalJanitor:Add(CollectionService:GetInstanceAddedSignal(tagName):Connect(addInst))
	globalJanitor:Add(CollectionService:GetInstanceRemovedSignal(tagName):Connect(removeInst))
end

local SurfaceScanner = {
	Order = 48,
}

function SurfaceScanner.Init()
	if initialized then
		return
	end
	initialized = true
	bindTagCache(Remotes.Tags.WallRun, wallRunList, wallRunParams)
	bindTagCache(Remotes.Tags.SlideGate, slideGateList, slideGateParams)
	bindTagCache(Remotes.Tags.VaultBlock, vaultBlockList, vaultBlockParams)
	bindTagCache(Remotes.Tags.BoostRamp, boostRampList, boostRampParams)
	bindTagCache(FALLBACK_FLOOR_TAG, fallbackFloorList, fallbackFloorParams)
end

function SurfaceScanner.Start() end

-- Scans Left & Right (plus forward-angled diagonals for the 110-degree concave curve!)
function SurfaceScanner.ScanWallRun(
	rootPos: Vector3,
	rightDir: Vector3,
	forwardDir: Vector3
): WallScanResult?
	if #wallRunList == 0 then
		return nil
	end

	local bestResult: RaycastResult? = nil
	local bestSide = 0
	local bestDist = math.huge

	-- Check right (+1), right-forward diagonal, left (-1), left-forward diagonal
	local rFlat = Vector3.new(rightDir.X, 0, rightDir.Z)
	if rFlat.Magnitude < 1e-3 then
		rFlat = Vector3.xAxis
	else
		rFlat = rFlat.Unit
	end
	local fFlat = Vector3.new(forwardDir.X, 0, forwardDir.Z)
	if fFlat.Magnitude < 1e-3 then
		fFlat = -Vector3.zAxis
	else
		fFlat = fFlat.Unit
	end

	local probes = {
		{ Dir = rFlat, Side = 1 },
		{ Dir = (rFlat * 0.86 + fFlat * 0.5).Unit, Side = 1 },
		{ Dir = -rFlat, Side = -1 },
		{ Dir = (-rFlat * 0.86 + fFlat * 0.5).Unit, Side = -1 },
	}

	for _, probe in probes do
		local hit = Workspace:Spherecast(
			rootPos,
			WALL_SPHERE_RADIUS,
			probe.Dir * WALL_SCAN_DISTANCE,
			wallRunParams
		)
		if hit and hit.Instance:IsA("BasePart") then
			-- Must be roughly vertical wall (|normal.Y| < 0.45)
			if math.abs(hit.Normal.Y) < 0.45 and hit.Distance < bestDist then
				bestDist = hit.Distance
				bestResult = hit
				bestSide = probe.Side
			end
		end
	end

	if bestResult and bestResult.Instance:IsA("BasePart") then
		return {
			Side = bestSide,
			Normal = Vector3.new(bestResult.Normal.X, 0, bestResult.Normal.Z).Unit,
			Part = bestResult.Instance,
			Position = bestResult.Position,
			Distance = bestDist,
		}
	end

	return nil
end

function SurfaceScanner.ScanVault(rootPos: Vector3, forwardDir: Vector3): RaycastResult?
	if #vaultBlockList == 0 then
		return nil
	end
	local flat = Vector3.new(forwardDir.X, 0, forwardDir.Z)
	if flat.Magnitude < 1e-3 then
		return nil
	end
	-- Probe near shin/knee height for 2.8-stud VaultBlocks
	local origin = rootPos + Vector3.new(0, -1.2, 0)
	return Workspace:Spherecast(
		origin,
		VAULT_SPHERE_RADIUS,
		flat.Unit * VAULT_SCAN_DISTANCE,
		vaultBlockParams
	)
end

function SurfaceScanner.ScanSlideGate(rootPos: Vector3, forwardDir: Vector3): RaycastResult?
	if #slideGateList == 0 then
		return nil
	end
	local flat = Vector3.new(forwardDir.X, 0, forwardDir.Z)
	if flat.Magnitude < 1e-3 then
		return nil
	end
	-- Probe at head/overhead height (~3 studs above root) for 4.2-stud SlideGate crossbars
	local origin = rootPos + Vector3.new(0, 2.2, 0)
	return Workspace:Spherecast(
		origin,
		SLIDE_GATE_SPHERE_RADIUS,
		flat.Unit * SLIDE_GATE_SCAN_DISTANCE,
		slideGateParams
	)
end

function SurfaceScanner.ScanBoostRamp(rootPos: Vector3): RaycastResult?
	if #boostRampList == 0 then
		return nil
	end
	return Workspace:Spherecast(
		rootPos,
		FLOOR_SPHERE_RADIUS,
		Vector3.new(0, -FLOOR_SCAN_DISTANCE, 0),
		boostRampParams
	)
end

function SurfaceScanner.ScanFallbackFloor(rootPos: Vector3): RaycastResult?
	if #fallbackFloorList == 0 then
		return nil
	end
	return Workspace:Spherecast(
		rootPos,
		FLOOR_SPHERE_RADIUS,
		Vector3.new(0, -FLOOR_SCAN_DISTANCE, 0),
		fallbackFloorParams
	)
end

function SurfaceScanner.Cleanup()
	globalJanitor:Cleanup()
	table.clear(wallRunList)
	table.clear(slideGateList)
	table.clear(vaultBlockList)
	table.clear(boostRampList)
	table.clear(fallbackFloorList)
end

return table.freeze(SurfaceScanner)
