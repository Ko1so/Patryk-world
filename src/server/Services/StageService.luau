--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local ConfigFolder = Shared:WaitForChild("Config")
local BiomeConfig = require(ConfigFolder:WaitForChild("BiomeConfig") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local WorldsData = require(DataFolder:WaitForChild("Worlds") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local FlowMomentumService =
	require(script.Parent:WaitForChild("FlowMomentumService") :: ModuleScript)
local ParkourService = require(script.Parent:WaitForChild("ParkourService") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local PlayerStateManager = require(script.Parent:WaitForChild("PlayerStateManager") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)
local StatService = require(script.Parent:WaitForChild("StatService") :: ModuleScript)

type PlayerStageState = {
	WorldId: string,
	StageStartedAt: number,
	LastHazardRespawnAt: number,
	LastFinishAt: number,
	CompletedStages: { [string]: boolean },
}

local TAG_HAZARD_FLOOR = "StageHazardFloor"
local TAG_FINISH_PORTAL = "StageFinishPortal"
local REMOTE_REQUEST_STAGE_FINISH = "RequestStageFinish"

local HAZARD_RESPAWN_DEBOUNCE = 0.45
local FINISH_PORTAL_DEBOUNCE = 2.5
local FINISH_PROXIMITY_MAX_STUDS = 28
local SPAWN_HEIGHT_OFFSET = Vector3.new(0, 4.5, 0)
local DEFAULT_COURSE_LENGTH_STUDS = 420
local SPEED_TOLERANCE_MULTIPLIER = 1.95
local MIN_REALISTIC_SECONDS = 3.0

local playerStages: { [Player]: PlayerStageState } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local instanceConnections: { [Instance]: { RBXScriptConnection } } = {}
local globalConnections: { RBXScriptConnection } = {}
local finishPortalsByWorld: { [string]: BasePart } = {}
local stageFallHandlers: { (player: Player, worldId: string) -> () } = {}
local stageClearHandlers: { (player: Player, worldId: string, stageOrder: number) -> () } = {}

local function getOrCreatePlayerStage(player: Player): PlayerStageState
	local existing = playerStages[player]
	if existing then
		return existing
	end
	local created: PlayerStageState = {
		WorldId = "Lobby",
		StageStartedAt = os.clock(),
		LastHazardRespawnAt = 0,
		LastFinishAt = 0,
		CompletedStages = {},
	}
	playerStages[player] = created
	return created
end

local function getCharacterRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function getPlayerFromHit(hit: BasePart): Player?
	local model = hit.Parent
	if not model or not model:IsA("Model") then
		return nil
	end
	return Players:GetPlayerFromCharacter(model)
end

local function resolveTouchPart(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	if inst:IsA("Model") then
		return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart")
	end
	return nil
end

local function findWorldSpawnCFrame(worldId: string): CFrame?
	local worldsFolder = Workspace:FindFirstChild("Worlds")
	if worldsFolder then
		local worldInst = worldsFolder:FindFirstChild(worldId)
		if worldInst then
			local spawnObj = worldInst:FindFirstChild("Spawn")
				or worldInst:FindFirstChild("SpawnLocation")
				or worldInst:FindFirstChild("Spawn", true)
				or worldInst:FindFirstChild("SpawnLocation", true)
			if spawnObj and spawnObj:IsA("BasePart") then
				return spawnObj.CFrame + SPAWN_HEIGHT_OFFSET
			end
		end
	end
	return nil
end

local function getCourseLengthStuds(worldId: string): number
	local worldsFolder = Workspace:FindFirstChild("Worlds")
	if worldsFolder then
		local worldInst = worldsFolder:FindFirstChild(worldId)
		if worldInst then
			local attr = worldInst:GetAttribute("CourseLengthStuds")
			if typeof(attr) == "number" and attr == attr and attr > 50 then
				return attr
			end
		end
	end
	return DEFAULT_COURSE_LENGTH_STUDS
end

local function hasStageUnlockPrerequisites(player: Player, worldId: string): boolean
	local biome = BiomeConfig.GetById(worldId)
	local targetWorldId = if biome then biome.WorldId else worldId

	local worldDef = WorldsData.GetById(targetWorldId)
	if worldDef and worldDef.DefaultUnlocked then
		return true
	end

	local profile = PlayerDataService.GetProfile(player)
	if profile and profile.UnlockedWorlds[targetWorldId] == true then
		return true
	end
	if player:GetAttribute("Unlocked_" .. targetWorldId) == true then
		return true
	end

	-- Fallback: check if player satisfies BiomeConfig.RequiredQuestsToUnlock
	if biome and biome.RequiredQuestsToUnlock <= 0 then
		return true
	end
	if biome and profile then
		local clearedCount = 0
		for _, defeated in profile.DefeatedBosses do
			if typeof(defeated) == "number" and defeated > 0 then
				clearedCount += 1
			end
		end
		if clearedCount >= biome.RequiredQuestsToUnlock then
			return true
		end
	end

	return false
end

local function applyBiomeMovementProfile(player: Player, worldId: string)
	local biome = BiomeConfig.GetById(worldId)
	if not biome then
		StatService.ClearTempBuff(player, "BiomeSpeed")
		return
	end

	local speedMult = math.clamp(biome.WalkSpeed / math.max(1, Config.BaseWalkSpeed), 1.0, 1.8)
	local jumpMult = math.clamp(biome.JumpHeight / math.max(1, Config.BaseJumpHeight), 1.0, 1.4)
	StatService.ApplyTempBuff(player, "BiomeSpeed", speedMult, jumpMult, 3600)
end

local function respawnAtActiveStage(player: Player, worldId: string)
	local state = getOrCreatePlayerStage(player)
	local now = os.clock()
	if (now - state.LastHazardRespawnAt) < HAZARD_RESPAWN_DEBOUNCE then
		return
	end
	state.LastHazardRespawnAt = now

	-- Classic Speed Run 4 rule: zero mid-stage checkpoints — falling restarts cleanly at Start Line
	ParkourService.ResetCheckpoints(player)
	FlowMomentumService.ResetMomentum(player)
	state.StageStartedAt = now

	for _, handler in stageFallHandlers do
		handler(player, worldId)
	end

	local spawnCf = findWorldSpawnCFrame(worldId)
	if spawnCf then
		PlayerStateManager.TeleportToCFrame(player, spawnCf)
		PlayerStateManager.SetState(player, "Parkour", worldId, now)
	else
		PlayerStateManager.TeleportPlayerTo(player, "Lobby")
	end
end

local function validateAndCompleteStage(player: Player, portalPart: BasePart, worldId: string)
	local state = getOrCreatePlayerStage(player)
	local now = os.clock()

	-- 1) Per-player completion debounce (prevents double completion / spam)
	if (now - state.LastFinishAt) < FINISH_PORTAL_DEBOUNCE then
		return
	end

	-- 2) Zero-Trust spatial proximity check (never trust blind client claims)
	local root = getCharacterRoot(player)
	if not root then
		return
	end
	local distance = (root.Position - portalPart.Position).Magnitude
	if distance > FINISH_PROXIMITY_MAX_STUDS then
		return
	end

	-- 3) Verify world unlock prerequisites
	if not hasStageUnlockPrerequisites(player, worldId) then
		return
	end

	-- 4) Anti-Cheat minimum realistic time check based on course length & max WalkSpeed
	local startedAt = PlayerStateManager.GetRunStartTime(player) or state.StageStartedAt
	local elapsed = now - startedAt
	local stats = StatService.GetComputedStats(player)
	local biome = BiomeConfig.GetById(worldId)
	local maxRefSpeed = math.max(stats.WalkSpeed, if biome then biome.WalkSpeed else 34)
	local courseLen = getCourseLengthStuds(worldId)
	local minRealisticTime =
		math.max(MIN_REALISTIC_SECONDS, courseLen / (maxRefSpeed * SPEED_TOLERANCE_MULTIPLIER))

	if elapsed < minRealisticTime then
		-- Reject impossible instant-teleport completion silently
		return
	end

	state.LastFinishAt = now
	state.CompletedStages[worldId] = true

	-- Record PB time via ParkourService
	local recordedTime = ParkourService.RecordWorldRunFinish(player, worldId) or elapsed

	-- Award stage clear coin bonus
	local stageOrder = if biome then biome.Order else 1
	local rewardCoins = 150 * stageOrder
	PlayerDataService.AddCoins(player, rewardCoins)

	-- Unlock the next biome/world cleanly
	local nextWorldId: string? = nil
	if biome then
		for _, candidate in BiomeConfig.List do
			if candidate.Order == biome.Order + 1 then
				nextWorldId = candidate.WorldId
				break
			end
		end
	end
	if nextWorldId then
		PlayerDataService.UnlockWorld(player, nextWorldId)
		player:SetAttribute("Unlocked_" .. nextWorldId, true)
	end

	local biomeName = if biome then biome.DisplayName else worldId
	PlayerDataService.SendToast(
		player,
		"Reward",
		string.format("STAGE CLEAR! %s in %.2fs (+%d Coins)", biomeName, recordedTime, rewardCoins)
	)

	local memeEvent = Registry.GetOrCreateEvent("PatrikMemeEvent")
	memeEvent:FireClient(player, {
		Kind = "StageClear",
		WorldId = worldId,
		BannerText = "STAGE CLEAR — PATRIK APPROVES (...)",
		Quote = "*slow blink* Fast enough.",
	})

	for _, handler in stageClearHandlers do
		handler(player, worldId, stageOrder)
	end
end

local function disconnectInstance(inst: Instance)
	local conns = instanceConnections[inst]
	if conns then
		for _, conn in conns do
			conn:Disconnect()
		end
		instanceConnections[inst] = nil
	end
end

local function bindHazardFloor(inst: Instance)
	local part = resolveTouchPart(inst)
	if not part then
		return
	end
	disconnectInstance(inst)

	local conn = part.Touched:Connect(function(hit: BasePart)
		local player = getPlayerFromHit(hit)
		if not player then
			return
		end
		local worldAttr = part:GetAttribute("WorldId")
		local targetWorld = if typeof(worldAttr) == "string" and #worldAttr > 0
			then worldAttr
			else PlayerStateManager.GetWorldId(player)
		respawnAtActiveStage(player, targetWorld)
	end)

	instanceConnections[inst] = { conn }
end

local function bindFinishPortal(inst: Instance)
	local part = resolveTouchPart(inst)
	if not part then
		return
	end
	disconnectInstance(inst)

	local worldAttr = part:GetAttribute("WorldId")
	local worldId = if typeof(worldAttr) == "string" and #worldAttr > 0 then worldAttr else "World1"
	finishPortalsByWorld[worldId] = part

	local conn = part.Touched:Connect(function(hit: BasePart)
		local player = getPlayerFromHit(hit)
		if not player then
			return
		end
		validateAndCompleteStage(player, part, worldId)
	end)

	instanceConnections[inst] = { conn }
end

local function onRequestStageFinish(player: Player, payload: unknown)
	if not RateLimitGuard.Allow(player, "StageFinish", 1.0) then
		return
	end
	if typeof(payload) ~= "table" then
		return
	end
	local rawWorldId = (payload :: { [string]: unknown }).WorldId
	if not RateLimitGuard.IsValidString(rawWorldId, 32) then
		return
	end
	local worldId = rawWorldId :: string
	local portalPart = finishPortalsByWorld[worldId]
	if not portalPart or not portalPart.Parent then
		return
	end
	validateAndCompleteStage(player, portalPart, worldId)
end

local StageService = {
	Order = 36,
}

function StageService.GetActiveStage(player: Player): string
	local state = playerStages[player]
	return if state then state.WorldId else "Lobby"
end

function StageService.RegisterStageFallHandler(handler: (player: Player, worldId: string) -> ())
	table.insert(stageFallHandlers, handler)
end

function StageService.RegisterStageClearHandler(handler: (
	player: Player,
	worldId: string,
	stageOrder: number
) -> ())
	table.insert(stageClearHandlers, handler)
end

function StageService.Init()
	local finishRemote = Registry.GetOrCreateEvent(REMOTE_REQUEST_STAGE_FINISH)
	table.insert(globalConnections, finishRemote.OnServerEvent:Connect(onRequestStageFinish))
end

function StageService.Start()
	for _, inst in CollectionService:GetTagged(TAG_HAZARD_FLOOR) do
		bindHazardFloor(inst)
	end
	for _, inst in CollectionService:GetTagged(TAG_FINISH_PORTAL) do
		bindFinishPortal(inst)
	end

	table.insert(
		globalConnections,
		CollectionService:GetInstanceAddedSignal(TAG_HAZARD_FLOOR):Connect(bindHazardFloor)
	)
	table.insert(
		globalConnections,
		CollectionService:GetInstanceRemovedSignal(TAG_HAZARD_FLOOR):Connect(disconnectInstance)
	)
	table.insert(
		globalConnections,
		CollectionService:GetInstanceAddedSignal(TAG_FINISH_PORTAL):Connect(bindFinishPortal)
	)
	table.insert(
		globalConnections,
		CollectionService:GetInstanceRemovedSignal(TAG_FINISH_PORTAL):Connect(function(inst)
			disconnectInstance(inst)
			local wAttr = inst:GetAttribute("WorldId")
			if typeof(wAttr) == "string" and finishPortalsByWorld[wAttr] == inst then
				finishPortalsByWorld[wAttr] = nil
			end
		end)
	)
end

function StageService.OnPlayerAdded(player: Player)
	local state = getOrCreatePlayerStage(player)
	local conns: { RBXScriptConnection } = {}
	playerConnections[player] = conns

	local function syncWorld()
		local currentWorld = player:GetAttribute("CurrentWorldId")
		local worldId = if typeof(currentWorld) == "string" and #currentWorld > 0
			then currentWorld
			else "Lobby"
		if state.WorldId ~= worldId then
			state.WorldId = worldId
			state.StageStartedAt = os.clock()
			applyBiomeMovementProfile(player, worldId)
		end
	end

	table.insert(conns, player:GetAttributeChangedSignal("CurrentWorldId"):Connect(syncWorld))
	syncWorld()
end

function StageService.OnPlayerRemoving(player: Player)
	local conns = playerConnections[player]
	if conns then
		for _, conn in conns do
			conn:Disconnect()
		end
		playerConnections[player] = nil
	end
	playerStages[player] = nil
end

function StageService.OnShutdown()
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)

	for inst in instanceConnections do
		disconnectInstance(inst)
	end
	table.clear(instanceConnections)
	table.clear(finishPortalsByWorld)
end

return table.freeze(StageService)
