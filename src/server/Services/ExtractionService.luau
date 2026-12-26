--!strict
-- Lane A (LOBBY Server): ExtractionService
-- Monitors all 3 Extraction Portals (High / Mid / Low), deposits extracted eggs atomically
-- into the player's safe inventory/incubator, activates 2x Heat Multiplier, clears AI guards,
-- restores SafeZone collision group, teleports player home with celebration VFX, and enforces
-- the 0.5s NoCampZone anti-camp check (non-carriers > 3.0s relocated to Sector 3 start).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type ExtractionResultPayload = PupupomppuTypes.ExtractionResultPayload

local PORTAL_PROXIMITY_MAX_STUDS = 22
local EXTRACTION_DEBOUNCE_SECONDS = 1.5

local globalJanitor = Janitor.new()
local portalJanitors: { [Instance]: Janitor.Janitor } = {}
local noCampZones: { BasePart } = {}

-- Atomic per-player extraction lock (prevents same-frame duplicate egg deposits)
local extractionLocks: { [Player]: boolean } = {}
local lastExtractionAt: { [Player]: number } = {}
local noCampDwellSeconds: { [Player]: number } = {}

local celebrationRemote: RemoteEvent? = nil
local noCampRelocateRemote: RemoteEvent? = nil
local heistAlertRemote: RemoteEvent? = nil

-- Optional cross-lane service hooks (resolved lazily so Lane A runs cleanly before Lanes B/C merge!)
local function getOptionalService(name: string): { [string]: any }?
	local inst = script.Parent:FindFirstChild(name)
	if inst and inst:IsA("ModuleScript") then
		local ok, mod = pcall(require, inst)
		if ok and typeof(mod) == "table" then
			return mod :: { [string]: any }
		end
	end
	return nil
end

local function getCharacterRoot(player: Player): BasePart?
	local char = player.Character
	if not char then
		return nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function getCarriedEggRarity(player: Player): EggRarity?
	local bounceSvc = getOptionalService("BounceAndEggService")
	if bounceSvc and typeof(bounceSvc.GetCarriedEgg) == "function" then
		local state = bounceSvc.GetCarriedEgg(player)
		if typeof(state) == "table" and EggConfig.IsValidRarity(state.Rarity) then
			return state.Rarity :: EggRarity
		end
	end
	local attr = player:GetAttribute("CarriedEggRarity")
	if EggConfig.IsValidRarity(attr) then
		return attr :: EggRarity
	end
	return nil
end

local function getSector3RelocateCFrame(): CFrame
	local worldFolder = workspace:FindFirstChild("World")
	local waypoints = if worldFolder then worldFolder:FindFirstChild("TrackWaypoints") else nil
	if waypoints then
		-- Node_25 sits near Sector 3 entry on the 45-node loop
		local node = waypoints:FindFirstChild("Node_25")
		if node and node:IsA("BasePart") then
			return node.CFrame + Vector3.new(0, 4, 0)
		end
	end
	return GameConfig.WorldCoordinates.Sector3FallbackCFrame
end

local function isPointInsidePart(part: BasePart, worldPos: Vector3): boolean
	local rel = part.CFrame:PointToObjectSpace(worldPos)
	local half = part.Size * 0.5
	return math.abs(rel.X) <= half.X and math.abs(rel.Y) <= half.Y and math.abs(rel.Z) <= half.Z
end

local ExtractionService = {
	Order = 32,
}

function ExtractionService.TryExtract(player: Player, portalPart: BasePart): boolean
	-- 1. Atomic lock prevents race conditions / duplicate deposits
	if extractionLocks[player] then
		return false
	end
	local now = os.clock()
	if (now - (lastExtractionAt[player] or 0)) < EXTRACTION_DEBOUNCE_SECONDS then
		return false
	end

	local root = getCharacterRoot(player)
	if not root then
		return false
	end

	-- 2. Spatial proximity check
	if (root.Position - portalPart.Position).Magnitude > PORTAL_PROXIMITY_MAX_STUDS then
		return false
	end

	-- 3. Must be carrying an egg (non-carriers cannot trigger Extraction deposit)
	local rarity = getCarriedEggRarity(player)
	if not rarity then
		return false
	end

	extractionLocks[player] = true

	-- 4. Optional AntiCheat minimum escape time verification
	local antiCheat = getOptionalService("AntiCheatService")
	if antiCheat and typeof(antiCheat.ValidateExtractionTime) == "function" then
		local pickedUpAt = player:GetAttribute("EggPickedUpAt")
		local startTs = if typeof(pickedUpAt) == "number" then pickedUpAt else 0
		local valid = antiCheat.ValidateExtractionTime(
			player,
			startTs,
			GameConfig.WorldCoordinates.TrackTotalLengthStuds
		)
		if valid == false then
			extractionLocks[player] = nil
			return false
		end
	end

	-- 5. Atomically clear carried egg from BounceAndEggService (Lane B) if active
	local bounceSvc = getOptionalService("BounceAndEggService")
	if bounceSvc and typeof(bounceSvc.ConsumeCarriedEggForExtraction) == "function" then
		local consumed = bounceSvc.ConsumeCarriedEggForExtraction(player)
		if consumed == false then
			extractionLocks[player] = nil
			return false
		end
	else
		player:SetAttribute("CarriedEggRarity", nil)
	end

	-- 6. Deposit egg safely into player's plot incubator / inventory + activate 2x Heat!
	local deposited, placedInIncubator = PlotAndEconomyService.DepositExtractedEgg(player, rarity)
	if not deposited then
		extractionLocks[player] = nil
		return false
	end

	lastExtractionAt[player] = now
	noCampDwellSeconds[player] = 0

	-- 7. Clear AI guards chasing this carrier (Lane C ThreatDirectorService)
	local threatSvc = getOptionalService("ThreatDirectorService")
	if threatSvc and typeof(threatSvc.ClearGuardsForCarrier) == "function" then
		pcall(threatSvc.ClearGuardsForCarrier, player)
	end

	-- 8. Restore SafeZone collision group (Lane B CollisionService)
	local colSvc = getOptionalService("CollisionService")
	if colSvc and typeof(colSvc.SetPlayerSafeZone) == "function" then
		pcall(colSvc.SetPlayerSafeZone, player)
	end
	player:SetAttribute("InRunZone", false)

	-- 9. Teleport player safely home to their Plot SpawnPad (with AntiCheat server-teleport exemption)
	local homeCf = PlotAndEconomyService.GetPlotSpawnCFrame(player)
	if homeCf and player.Character then
		if antiCheat and typeof(antiCheat.GrantExemptionWindow) == "function" then
			pcall(antiCheat.GrantExemptionWindow, player, "InterceptLaunch", 0.6, homeCf.Position)
		end
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		player.Character:PivotTo(homeCf)
	end

	-- 10. Celebration VFX & Server Alert
	local payload: ExtractionResultPayload = {
		Success = true,
		Rarity = rarity,
		PlacedInIncubator = placedInIncubator,
		HeatSeconds = GameConfig.HeatDurationSeconds,
		Reason = nil,
	}
	if celebrationRemote then
		celebrationRemote:FireClient(player, payload)
	end

	local eggDef = EggConfig.GetByRarity(rarity)
	if heistAlertRemote and eggDef then
		heistAlertRemote:FireAllClients({
			Kind = "EggExtracted",
			PlayerName = player.DisplayName,
			Rarity = rarity,
			Message = string.format(
				"%s EXTRACTED a %s! (2x Heat Activated)",
				player.DisplayName,
				eggDef.DisplayName
			),
			AccentColor = eggDef.BeaconColor,
		})
	end

	extractionLocks[player] = nil
	return true
end

local function bindExtractionPortal(inst: Instance)
	if not inst:IsA("BasePart") or portalJanitors[inst] then
		return
	end
	local pJan = Janitor.new()
	portalJanitors[inst] = pJan

	pJan:Add(inst.Touched:Connect(function(hit: BasePart)
		local model = hit.Parent
		if not model or not model:IsA("Model") then
			return
		end
		local player = Players:GetPlayerFromCharacter(model)
		if player then
			ExtractionService.TryExtract(player, inst)
		end
	end))
end

local function unbindExtractionPortal(inst: Instance)
	local pJan = portalJanitors[inst]
	if pJan then
		pJan:Destroy()
		portalJanitors[inst] = nil
	end
end

local function refreshNoCampZones()
	table.clear(noCampZones)
	for _, inst in CollectionService:GetTagged(Remotes.Tags.NoCampZone) do
		if inst:IsA("BasePart") then
			table.insert(noCampZones, inst)
		end
	end
end

local function stepNoCampCheck(interval: number)
	if #noCampZones == 0 then
		return
	end

	for _, player in Players:GetPlayers() do
		-- Carriers are exempt (they are trying to extract!)
		if getCarriedEggRarity(player) ~= nil then
			noCampDwellSeconds[player] = 0
			continue
		end

		local root = getCharacterRoot(player)
		if not root then
			noCampDwellSeconds[player] = 0
			continue
		end

		local insideAny = false
		for _, zone in noCampZones do
			if zone.Parent and isPointInsidePart(zone, root.Position) then
				insideAny = true
				break
			end
		end

		if insideAny then
			local dwell = (noCampDwellSeconds[player] or 0) + interval
			noCampDwellSeconds[player] = dwell
			if dwell >= GameConfig.NoCampMaxSeconds then
				noCampDwellSeconds[player] = 0
				local targetCf = getSector3RelocateCFrame()
				local antiCheat = getOptionalService("AntiCheatService")
				if antiCheat and typeof(antiCheat.GrantExemptionWindow) == "function" then
					pcall(
						antiCheat.GrantExemptionWindow,
						player,
						"InterceptLaunch",
						0.6,
						targetCf.Position
					)
				end
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
				if player.Character then
					player.Character:PivotTo(targetCf)
				end
				if noCampRelocateRemote then
					noCampRelocateRemote:FireClient(player, {
						Reason = "No portal camping! Relocated to Sector 3.",
					})
				end
			end
		else
			noCampDwellSeconds[player] = 0
		end
	end
end

function ExtractionService.Init()
	celebrationRemote = Remotes.GetEvent(Remotes.EventNames.ExtractionCelebration)
	noCampRelocateRemote = Remotes.GetEvent(Remotes.EventNames.NoCampRelocate)
	heistAlertRemote = Remotes.GetEvent(Remotes.EventNames.HeistAlert)
end

function ExtractionService.Start()
	for _, inst in CollectionService:GetTagged(Remotes.Tags.ExtractionPortal) do
		bindExtractionPortal(inst)
	end
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal(Remotes.Tags.ExtractionPortal)
			:Connect(bindExtractionPortal)
	)
	globalJanitor:Add(
		CollectionService:GetInstanceRemovedSignal(Remotes.Tags.ExtractionPortal)
			:Connect(unbindExtractionPortal)
	)

	refreshNoCampZones()
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal(Remotes.Tags.NoCampZone)
			:Connect(refreshNoCampZones)
	)
	globalJanitor:Add(
		CollectionService:GetInstanceRemovedSignal(Remotes.Tags.NoCampZone)
			:Connect(refreshNoCampZones)
	)

	-- Exact 0.5s NoCampZone enforcement cycle
	local accum = 0
	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum >= GameConfig.NoCampCheckIntervalSeconds then
			local elapsed = accum
			accum = 0
			stepNoCampCheck(elapsed)
		end
	end))
end

function ExtractionService.OnPlayerRemoving(player: Player)
	extractionLocks[player] = nil
	lastExtractionAt[player] = nil
	noCampDwellSeconds[player] = nil
end

function ExtractionService.OnShutdown()
	globalJanitor:Cleanup()
	for inst, pJan in portalJanitors do
		pJan:Destroy()
		portalJanitors[inst] = nil
	end
	table.clear(noCampZones)
end

return table.freeze(ExtractionService)
