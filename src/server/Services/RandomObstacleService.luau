--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local WorldsData = require(DataFolder:WaitForChild("Worlds") :: ModuleScript)

local FlowMomentumService =
	require(script.Parent:WaitForChild("FlowMomentumService") :: ModuleScript)
local PlayerStateManager = require(script.Parent:WaitForChild("PlayerStateManager") :: ModuleScript)

type ObstacleKind = "Slider" | "Spinner" | "PopBarrier" | "PulseGate"

type WorldDifficultyConfig = {
	Count: number,
	SpeedMultiplier: number,
	KnockbackPower: number,
	ColorA: Color3,
	ColorB: Color3,
	Material: Enum.Material,
}

type DynamicObstacle = {
	WorldId: string,
	Kind: ObstacleKind,
	Part: Part,
	OriginCFrame: CFrame,
	SlideAxis: Vector3,
	Amplitude: number,
	Speed: number,
	Phase: number,
	KnockbackPower: number,
	TouchConn: RBXScriptConnection,
}

local OBSTACLE_FOLDER_NAME = "DynamicObstacles"
local OBSTACLE_TAG = "DynamicObstacle"
local HIT_DEBOUNCE_SECONDS = 0.55
local EXCLUDE_LANDMARK_RADIUS = 38
local RESHUFFLE_INTERVAL_SECONDS = 120

local EXCLUDED_TAGS = {
	"StageHazardFloor",
	"StageFinishPortal",
	"KillBrick",
	"BossTrigger",
	"WorldPortal",
	"SpeedPad",
	"BouncePad",
	"MovingPlatform",
	"Coin",
	"ItemBox",
	"Kapustochka",
	"PatrikNpc",
}

local WORLD_DIFFICULTY: { [string]: WorldDifficultyConfig } = {
	World1 = table.freeze({
		Count = 6,
		SpeedMultiplier = 1.0,
		KnockbackPower = 48,
		ColorA = Color3.fromRGB(235, 92, 48),
		ColorB = Color3.fromRGB(255, 196, 56),
		Material = Enum.Material.SmoothPlastic,
	}),
	World2 = table.freeze({
		Count = 9,
		SpeedMultiplier = 1.35,
		KnockbackPower = 58,
		ColorA = Color3.fromRGB(255, 88, 62),
		ColorB = Color3.fromRGB(255, 168, 42),
		Material = Enum.Material.Metal,
	}),
	World3 = table.freeze({
		Count = 12,
		SpeedMultiplier = 1.65,
		KnockbackPower = 68,
		ColorA = Color3.fromRGB(110, 255, 72),
		ColorB = Color3.fromRGB(255, 62, 118),
		Material = Enum.Material.Neon,
	}),
	World4 = table.freeze({
		Count = 15,
		SpeedMultiplier = 2.0,
		KnockbackPower = 78,
		ColorA = Color3.fromRGB(245, 65, 255),
		ColorB = Color3.fromRGB(56, 235, 255),
		Material = Enum.Material.Neon,
	}),
}

local KINDS: { ObstacleKind } = { "Slider", "Spinner", "PopBarrier", "PulseGate" }

local rng = Random.new()
local simClock = 0
local obstacleCounter = 0
local shuttingDown = false

local obstacles: { DynamicObstacle } = {}
local lastHitAt: { [Player]: number } = {}
local bulkParts: { BasePart } = {}
local bulkCFrames: { CFrame } = {}
local globalConnections: { RBXScriptConnection } = {}
local reshuffleThread: thread? = nil

local disruptionRemote: RemoteEvent? = nil

local function getOrCreateFolder(): Folder
	local existing = Workspace:FindFirstChild(OBSTACLE_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = OBSTACLE_FOLDER_NAME
	folder.Parent = Workspace
	return folder
end

local function isExcludedPart(part: BasePart): boolean
	for _, tagName in EXCLUDED_TAGS do
		if CollectionService:HasTag(part, tagName) then
			return true
		end
	end
	return false
end

local function findLandmarks(worldInst: Instance): { Vector3 }
	local out: { Vector3 } = {}
	for _, desc in worldInst:GetDescendants() do
		if desc:IsA("BasePart") then
			if
				desc.Name == "Spawn"
				or desc.Name == "SpawnLocation"
				or CollectionService:HasTag(desc, "StageFinishPortal")
				or CollectionService:HasTag(desc, "BossTrigger")
			then
				table.insert(out, desc.Position)
			end
		end
	end
	return out
end

local function isNearLandmark(pos: Vector3, landmarks: { Vector3 }): boolean
	local r2 = EXCLUDE_LANDMARK_RADIUS * EXCLUDE_LANDMARK_RADIUS
	for _, lm in landmarks do
		local dx = pos.X - lm.X
		local dz = pos.Z - lm.Z
		if (dx * dx + dz * dz) < r2 then
			return true
		end
	end
	return false
end

local function collectDeckParts(worldId: string): { BasePart }
	local worldsFolder = Workspace:FindFirstChild("Worlds")
	if not worldsFolder then
		return {}
	end
	local worldInst = worldsFolder:FindFirstChild(worldId)
	if not worldInst then
		return {}
	end

	local searchRoot: Instance = worldInst:FindFirstChild("Course") or worldInst
	local landmarks = findLandmarks(worldInst)
	local decks: { BasePart } = {}

	for _, desc in searchRoot:GetDescendants() do
		if
			desc:IsA("Part")
			and desc.Shape == Enum.PartType.Block
			and desc.Anchored
			and desc.CanCollide
			and desc.Transparency < 0.5
			and desc.Size.X >= 14
			and desc.Size.Z >= 14
			and desc.Size.Y <= 6
			and not isExcludedPart(desc)
		then
			if desc.CFrame.UpVector.Y > 0.95 and not isNearLandmark(desc.Position, landmarks) then
				table.insert(decks, desc)
			end
		end
	end

	return decks
end

local function getPlayerFromHit(hit: BasePart): Player?
	local model = hit.Parent
	if not model or not model:IsA("Model") then
		return nil
	end
	return Players:GetPlayerFromCharacter(model)
end

local function getCharacterRoot(player: Player): BasePart?
	local char = player.Character
	if not char then
		return nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function onObstacleHit(obstacle: DynamicObstacle, hit: BasePart)
	local player = getPlayerFromHit(hit)
	if not player then
		return
	end
	if PlayerStateManager.GetState(player) ~= "Parkour" then
		return
	end

	local now = os.clock()
	if (now - (lastHitAt[player] or 0)) < HIT_DEBOUNCE_SECONDS then
		return
	end
	lastHitAt[player] = now

	local root = getCharacterRoot(player)
	if not root then
		return
	end

	-- Reset Flow momentum so hitting hazards carries a real speedrun penalty
	FlowMomentumService.ResetMomentum(player)

	local pushDir = root.Position - obstacle.Part.Position
	local flat = Vector3.new(pushDir.X, 0, pushDir.Z)
	if flat.Magnitude < 0.2 then
		flat = -root.CFrame.LookVector
	else
		flat = flat.Unit
	end

	local impulse = flat * obstacle.KnockbackPower + Vector3.new(0, 26, 0)
	if disruptionRemote and player.Parent == Players then
		local payload: Types.DisruptionPayload = {
			Kind = "Knockback",
			Impulse = impulse,
			Duration = 0.35,
		}
		disruptionRemote:FireClient(player, payload)
	end
end

local function updateCountAttribute()
	Workspace:SetAttribute("DynamicObstacleCount", #obstacles)
end

local function clearWorldObstacles(worldId: string)
	for i = #obstacles, 1, -1 do
		local obs = obstacles[i]
		if obs.WorldId == worldId then
			obs.TouchConn:Disconnect()
			if obs.Part.Parent then
				obs.Part:Destroy()
			end
			table.remove(obstacles, i)
		end
	end
	updateCountAttribute()
end

local function isAnyPlayerInWorld(worldId: string): boolean
	for _, player in Players:GetPlayers() do
		if PlayerStateManager.GetWorldId(player) == worldId then
			return true
		end
	end
	return false
end

local function populateWorldObstacles(worldId: string)
	clearWorldObstacles(worldId)

	local cfg = WORLD_DIFFICULTY[worldId] or WORLD_DIFFICULTY.World1
	local decks = collectDeckParts(worldId)
	if #decks == 0 then
		return
	end

	local folder = getOrCreateFolder()
	local spawnedPositions: { Vector3 } = {}
	local created = 0
	local attempts = 0

	while created < cfg.Count and attempts < cfg.Count * 6 do
		attempts += 1
		local deck = decks[rng:NextInteger(1, #decks)]
		local kind = KINDS[rng:NextInteger(1, #KINDS)]

		local offsetZ = rng:NextNumber(-deck.Size.Z * 0.28, deck.Size.Z * 0.28)
		local deckTopY = deck.Size.Y * 0.5
		local baseWorldPos = deck.CFrame:PointToWorldSpace(Vector3.new(0, deckTopY, offsetZ))

		-- Keep obstacles spaced out enough to stay readable & fair at speed
		local tooClose = false
		for _, prevPos in spawnedPositions do
			if (prevPos - baseWorldPos).Magnitude < 22 then
				tooClose = true
				break
			end
		end
		if tooClose then
			continue
		end

		obstacleCounter += 1
		local useAltColor = (created % 2 == 1)
		local color = if useAltColor then cfg.ColorB else cfg.ColorA

		local part = Instance.new("Part")
		part.Name = string.format("%s_Obs_%s_%d", worldId, kind, obstacleCounter)
		part.Color = color
		part.Material = cfg.Material
		part.Anchored = true
		part.CanCollide = false -- Impulse knockback via Touched prevents physics snag/fling bugs
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth

		local deckWidth = math.min(deck.Size.X, 56)
		local originCF: CFrame
		local slideAxis = deck.CFrame.RightVector
		local amplitude = math.max(5, deckWidth * 0.32)
		local baseSpeed = rng:NextNumber(1.6, 2.5) * cfg.SpeedMultiplier

		if kind == "Slider" then
			local barWidth = math.clamp(deckWidth * 0.28, 8, 16)
			part.Size = Vector3.new(barWidth, 4.6, 2.6)
			originCF = CFrame.fromMatrix(
				baseWorldPos + Vector3.new(0, 2.4, 0),
				deck.CFrame.RightVector,
				deck.CFrame.UpVector
			)
		elseif kind == "Spinner" then
			local beamLen = math.clamp(deckWidth * 0.48, 14, 24)
			part.Size = Vector3.new(beamLen, 2.0, 2.2)
			originCF = CFrame.fromMatrix(
				baseWorldPos + Vector3.new(0, 2.2, 0),
				deck.CFrame.RightVector,
				deck.CFrame.UpVector
			)
			baseSpeed = rng:NextNumber(1.4, 2.1) * cfg.SpeedMultiplier
		elseif kind == "PopBarrier" then
			local wallWidth = math.clamp(deckWidth * 0.52, 12, 26)
			part.Size = Vector3.new(wallWidth, 5.2, 2.4)
			originCF = CFrame.fromMatrix(
				baseWorldPos + Vector3.new(0, 0.2, 0),
				deck.CFrame.RightVector,
				deck.CFrame.UpVector
			)
			slideAxis = Vector3.new(0, 1, 0)
			amplitude = 3.0
		else
			-- PulseGate: glowing laser sweep bar across half-lane
			local gateWidth = math.clamp(deckWidth * 0.42, 10, 20)
			part.Size = Vector3.new(gateWidth, 2.2, 1.8)
			part.Material = Enum.Material.Neon
			originCF = CFrame.fromMatrix(
				baseWorldPos + Vector3.new(0, 3.2, 0),
				deck.CFrame.RightVector,
				deck.CFrame.UpVector
			)
			amplitude = math.max(6, deckWidth * 0.28)
			baseSpeed = rng:NextNumber(2.1, 3.0) * cfg.SpeedMultiplier
		end

		part.CFrame = originCF
		part:SetAttribute("WorldId", worldId)
		part:SetAttribute("ObstacleKind", kind)
		part.Parent = folder
		CollectionService:AddTag(part, OBSTACLE_TAG)

		local obs: DynamicObstacle = {
			WorldId = worldId,
			Kind = kind,
			Part = part,
			OriginCFrame = originCF,
			SlideAxis = slideAxis,
			Amplitude = amplitude,
			Speed = baseSpeed,
			Phase = rng:NextNumber(0, math.pi * 2),
			KnockbackPower = cfg.KnockbackPower,
			TouchConn = part.Touched:Connect(function(_hit: BasePart) end),
		}

		obs.TouchConn:Disconnect()
		obs.TouchConn = part.Touched:Connect(function(hit: BasePart)
			onObstacleHit(obs, hit)
		end)

		table.insert(obstacles, obs)
		table.insert(spawnedPositions, baseWorldPos)
		created += 1
	end

	updateCountAttribute()
end

local function stepObstacles(dt: number)
	local count = #obstacles
	if count == 0 or dt <= 0 then
		return
	end

	simClock += dt
	table.clear(bulkParts)
	table.clear(bulkCFrames)

	local writeIdx = 0
	for i = 1, count do
		local obs = obstacles[i]
		if obs.Part.Parent then
			local targetCF: CFrame
			if obs.Kind == "Spinner" then
				targetCF = obs.OriginCFrame * CFrame.Angles(0, simClock * obs.Speed + obs.Phase, 0)
			else
				local wave = math.sin(simClock * obs.Speed + obs.Phase)
				targetCF = obs.OriginCFrame + obs.SlideAxis * (wave * obs.Amplitude)
			end
			writeIdx += 1
			bulkParts[writeIdx] = obs.Part
			bulkCFrames[writeIdx] = targetCF
		end
	end

	if writeIdx > 0 then
		Workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local RandomObstacleService = {
	Order = 41,
}

function RandomObstacleService.GetObstacleCount(): number
	return #obstacles
end

function RandomObstacleService.ReshuffleWorld(worldId: string)
	if WorldsData.GetById(worldId) then
		populateWorldObstacles(worldId)
	end
end

function RandomObstacleService.Init()
	disruptionRemote = Registry.GetOrCreateEvent(Registry.RemoteNames.ApplyDisruption)
end

function RandomObstacleService.Start()
	table.insert(globalConnections, RunService.Heartbeat:Connect(stepObstacles))

	if reshuffleThread then
		return
	end

	reshuffleThread = task.spawn(function()
		-- Wait briefly so SpeedRunMapBuilder finishes constructing all worlds
		task.wait(1.4)
		if shuttingDown then
			return
		end

		for _, worldDef in WorldsData.List do
			populateWorldObstacles(worldDef.Id)
		end

		while not shuttingDown do
			task.wait(RESHUFFLE_INTERVAL_SECONDS)
			if shuttingDown then
				break
			end
			for _, worldDef in WorldsData.List do
				if not isAnyPlayerInWorld(worldDef.Id) then
					populateWorldObstacles(worldDef.Id)
				end
			end
		end
	end)
end

function RandomObstacleService.OnPlayerAdded(_player: Player) end

function RandomObstacleService.OnPlayerRemoving(player: Player)
	lastHitAt[player] = nil
end

function RandomObstacleService.OnShutdown()
	shuttingDown = true
	if reshuffleThread then
		task.cancel(reshuffleThread)
		reshuffleThread = nil
	end
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)

	for i = #obstacles, 1, -1 do
		local obs = obstacles[i]
		obs.TouchConn:Disconnect()
		if obs.Part.Parent then
			obs.Part:Destroy()
		end
	end
	table.clear(obstacles)
	updateCountAttribute()
end

return table.freeze(RandomObstacleService)
