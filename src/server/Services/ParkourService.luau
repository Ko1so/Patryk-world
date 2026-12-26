--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local PlayerStateManager = require(script.Parent:WaitForChild("PlayerStateManager") :: ModuleScript)
local SpeedrunGhostService =
	require(script.Parent:WaitForChild("SpeedrunGhostService") :: ModuleScript)
local StatService = require(script.Parent:WaitForChild("StatService") :: ModuleScript)

type CheckpointEntry = {
	WorldId: string,
	Index: number,
	CFrame: CFrame,
}

type TrackedPlatform = {
	Part: BasePart,
	OriginCFrame: CFrame,
	MoveOffset: Vector3,
	Speed: number,
	PhaseOffset: number,
	PrevPos: Vector3,
}

local CHECKPOINT_SPAWN_OFFSET = Vector3.new(0, 4, 0)
local KILLBRICK_DEBOUNCE_SECONDS = 0.5
local SPEEDPAD_DEBOUNCE_SECONDS = 0.4
local BOUNCEPAD_DEBOUNCE_SECONDS = 0.35
local PORTAL_DEBOUNCE_SECONDS = 0.75
local DEFAULT_SPEEDPAD_MULTIPLIER = 1.5
local DEFAULT_SPEEDPAD_DURATION = 2.0
local DEFAULT_BOUNCE_VELOCITY = 85
local DEFAULT_COIN_VALUE = 10
local DEFAULT_PLATFORM_OFFSET = Vector3.new(12, 0, 0)
local DEFAULT_PLATFORM_SPEED = 1.5

local checkpoints: { [Player]: CheckpointEntry } = {}
local coinCooldowns: { [Player]: { [string]: number } } = {}
local touchDebounces: { [Player]: { [string]: number } } = {}

local coinByNodeId: { [string]: BasePart } = {}
local nodeIdByPart: { [Instance]: string } = {}
local trackedPlatforms: { TrackedPlatform } = {}
local platformIndexByPart: { [BasePart]: number } = {}
local bulkParts: { BasePart } = {}
local bulkCFrames: { CFrame } = {}
local platformClock = 0
local instanceConnections: { [Instance]: { RBXScriptConnection } } = {}
local globalConnections: { RBXScriptConnection } = {}
local bouncePadImpulseRemote: RemoteEvent? = nil
local sonicLaunchImpulseRemote: RemoteEvent? = nil
local collectibleCollectedRemote: RemoteEvent? = nil

local function getPlayerFromHit(hit: BasePart): Player?
	local model = hit.Parent
	if not model or not model:IsA("Model") then
		return nil
	end
	return Players:GetPlayerFromCharacter(model)
end

local function getCharacterRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function checkDebounce(player: Player, key: string, minInterval: number): boolean
	local bucket = touchDebounces[player]
	if not bucket then
		bucket = {}
		touchDebounces[player] = bucket
	end

	local now = os.clock()
	local prev = bucket[key] or 0
	if now - prev < minInterval then
		return false
	end

	bucket[key] = now
	return true
end

local function disconnectInstance(inst: Instance)
	local conns = instanceConnections[inst]
	if conns then
		for _, conn in conns do
			conn:Disconnect()
		end
		instanceConnections[inst] = nil
	end

	local nodeId = nodeIdByPart[inst]
	if nodeId then
		nodeIdByPart[inst] = nil
		if coinByNodeId[nodeId] == inst then
			coinByNodeId[nodeId] = nil
		end
	end
end

local function addInstanceConnection(inst: Instance, conn: RBXScriptConnection)
	local conns = instanceConnections[inst]
	if not conns then
		conns = {}
		instanceConnections[inst] = conns
	end
	table.insert(conns, conn)
end

local function resolveTouchPart(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	if inst:IsA("Model") then
		local primary = inst.PrimaryPart
		if primary then
			return primary
		end
		return inst:FindFirstChildWhichIsA("BasePart")
	end
	return nil
end

local function isFinitePositive(value: unknown): boolean
	return typeof(value) == "number"
		and value == value
		and math.abs(value) < math.huge
		and value > 0
end

local ParkourService = {
	Order = 30,
}

function ParkourService.GetCheckpointCFrame(player: Player): CFrame?
	local entry = checkpoints[player]
	return if entry then entry.CFrame else nil
end

function ParkourService.GetMovingPlatformCount(): number
	return #trackedPlatforms
end

function ParkourService.RecordWorldRunFinish(player: Player, worldId: string): number?
	local startTime = PlayerStateManager.GetRunStartTime(player)
	if not startTime then
		return nil
	end

	local elapsed = os.clock() - startTime
	if elapsed <= 0 then
		return nil
	end

	if PlayerDataService.UpdateBestTime(player, worldId, elapsed) then
		SpeedrunGhostService.CommitRunIfBest(player, worldId, elapsed)
		PlayerDataService.SendToast(
			player,
			"Unlock",
			string.format("NEW SPEEDRUN PB (%s): %.2fs!", worldId, elapsed)
		)
	end
	return elapsed
end

function ParkourService.ResetCheckpoints(player: Player)
	checkpoints[player] = nil
	player:SetAttribute("CheckpointIndex", 0)
end

function ParkourService.CollectCoinForPlayer(
	player: Player,
	nodeId: string,
	maxDistOverride: number?
): boolean
	if typeof(nodeId) ~= "string" or #nodeId == 0 or #nodeId > 64 then
		return false
	end

	local coinPart = coinByNodeId[nodeId]
	if not coinPart or not coinPart:IsDescendantOf(workspace) then
		return false
	end

	local root = getCharacterRoot(player)
	if not root then
		return false
	end

	local magnetRadius = player:GetAttribute("CoinMagnetRadius")
	local baseMaxDist = if maxDistOverride and maxDistOverride > 0
		then maxDistOverride
		else Config.MaxInteractDistanceStuds
	if typeof(magnetRadius) == "number" and magnetRadius > baseMaxDist then
		baseMaxDist = magnetRadius
	end

	if (root.Position - coinPart.Position).Magnitude > baseMaxDist then
		return false
	end

	local playerCoins = coinCooldowns[player]
	if not playerCoins then
		playerCoins = {}
		coinCooldowns[player] = playerCoins
	end

	local now = os.clock()
	local availableAt = playerCoins[nodeId] or 0
	if now < availableAt then
		return false
	end

	playerCoins[nodeId] = now + Config.CoinRespawnSeconds

	local rawVal = coinPart:GetAttribute("Value")
	local baseValue = if isFinitePositive(rawVal)
		then math.floor(rawVal :: number)
		else DEFAULT_COIN_VALUE
	local multAttr = player:GetAttribute("CoinMultiplier")
	local mult = if isFinitePositive(multAttr) then multAttr :: number else 1
	local reward = math.max(1, math.round(baseValue * mult))

	PlayerDataService.AddCoins(player, reward)
	if collectibleCollectedRemote and player.Parent == Players then
		collectibleCollectedRemote:FireClient(player, {
			Target = coinPart,
			NodeId = nodeId,
			Kind = "Coin",
			RespawnSeconds = Config.CoinRespawnSeconds,
		})
	end
	return true
end

local function bindCheckpoint(inst: Instance)
	local part = resolveTouchPart(inst)
	if not part then
		return
	end

	local conn = part.Touched:Connect(function(hit: BasePart)
		local player = getPlayerFromHit(hit)
		if not player then
			return
		end

		local rawWorld = inst:GetAttribute("WorldId")
		local worldId = if typeof(rawWorld) == "string" and rawWorld ~= ""
			then rawWorld
			else PlayerStateManager.GetWorldId(player)
		local rawIndex = inst:GetAttribute("CheckpointIndex")
		local index = if isFinitePositive(rawIndex) then math.floor(rawIndex :: number) else 1

		local current = checkpoints[player]
		if current and current.WorldId == worldId and current.Index >= index then
			return
		end

		checkpoints[player] = {
			WorldId = worldId,
			Index = index,
			CFrame = part.CFrame + CHECKPOINT_SPAWN_OFFSET,
		}
		player:SetAttribute("CheckpointIndex", index)
		PlayerDataService.SendToast(player, "Info", string.format("Checkpoint #%d saved!", index))
	end)

	addInstanceConnection(inst, conn)
end

local function bindKillBrick(inst: Instance)
	local part = resolveTouchPart(inst)
	if not part then
		return
	end

	local conn = part.Touched:Connect(function(hit: BasePart)
		local player = getPlayerFromHit(hit)
		if not player then
			return
		end
		if not checkDebounce(player, "KillBrick", KILLBRICK_DEBOUNCE_SECONDS) then
			return
		end

		local cp = checkpoints[player]
		local currentWorld = PlayerStateManager.GetWorldId(player)
		if cp and cp.WorldId == currentWorld then
			PlayerStateManager.TeleportToCFrame(player, cp.CFrame)
		else
			PlayerStateManager.TeleportPlayerTo(
				player,
				if currentWorld ~= "" then currentWorld else "Lobby"
			)
		end
	end)

	addInstanceConnection(inst, conn)
end

local function bindSpeedPad(inst: Instance)
	local part = resolveTouchPart(inst)
	if not part then
		return
	end

	local conn = part.Touched:Connect(function(hit: BasePart)
		local player = getPlayerFromHit(hit)
		if not player then
			return
		end
		if not checkDebounce(player, "SpeedPad", SPEEDPAD_DEBOUNCE_SECONDS) then
			return
		end

		local rawMult = inst:GetAttribute("Multiplier")
		local mult = if isFinitePositive(rawMult)
			then math.clamp(rawMult :: number, 1.05, 3.0)
			else DEFAULT_SPEEDPAD_MULTIPLIER
		local rawDur = inst:GetAttribute("Duration")
		local duration = if isFinitePositive(rawDur)
			then math.clamp(rawDur :: number, 0.25, 10.0)
			else DEFAULT_SPEEDPAD_DURATION

		StatService.ApplyTempBuff(player, "SpeedPad", mult, 1.0, duration)
	end)

	addInstanceConnection(inst, conn)
end

local function bindBouncePad(inst: Instance)
	-- Never physically bounce players on Pupupomppu's Space Jump Launch Pad (timed minigame only!)
	if workspace:FindFirstChild("World") ~= nil then
		return
	end
	local part = resolveTouchPart(inst)
	if not part then
		return
	end

	local conn = part.Touched:Connect(function(hit: BasePart)
		if workspace:FindFirstChild("World") ~= nil then
			return
		end
		local player = getPlayerFromHit(hit)
		if not player then
			return
		end
		if not checkDebounce(player, "BouncePad", BOUNCEPAD_DEBOUNCE_SECONDS) then
			return
		end

		local root = getCharacterRoot(player)
		if not root then
			return
		end

		local rawVel = inst:GetAttribute("BounceVelocity")
		local bounceVel = if isFinitePositive(rawVel)
			then math.clamp(rawVel :: number, 20, 220)
			else DEFAULT_BOUNCE_VELOCITY

		local curVel = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(curVel.X, bounceVel, curVel.Z)

		if bouncePadImpulseRemote then
			bouncePadImpulseRemote:FireClient(player, {
				Velocity = bounceVel,
				PadPosition = part.Position,
			})
		end
	end)

	addInstanceConnection(inst, conn)
end

local function bindSonicLaunchRamp(inst: Instance)
	local part = resolveTouchPart(inst)
	if not part then
		return
	end

	local conn = part.Touched:Connect(function(hit: BasePart)
		local player = getPlayerFromHit(hit)
		if not player then
			return
		end
		if not checkDebounce(player, "SonicLaunchRamp", 0.55) then
			return
		end

		local root = getCharacterRoot(player)
		if not root then
			return
		end

		local rawFwd = inst:GetAttribute("LaunchForward")
		local launchFwd = if isFinitePositive(rawFwd)
			then math.clamp(rawFwd :: number, 45, 160)
			else 108
		local rawUp = inst:GetAttribute("LaunchUp")
		local launchUp = if isFinitePositive(rawUp)
			then math.clamp(rawUp :: number, 30, 120)
			else 68
		local rawDir = inst:GetAttribute("LaunchDir")
		local dir = if typeof(rawDir) == "Vector3" and (rawDir :: Vector3).Magnitude > 0.1
			then Vector3.new((rawDir :: Vector3).X, 0, (rawDir :: Vector3).Z).Unit
			else Vector3.new(0, 0, 1)

		local launchVel = dir * launchFwd + Vector3.new(0, launchUp, 0)
		root.AssemblyLinearVelocity = launchVel
		StatService.ApplyTempBuff(player, "SonicBoost", 1.38, 1.0, 1.8)

		if sonicLaunchImpulseRemote then
			sonicLaunchImpulseRemote:FireClient(player, {
				Velocity = launchVel,
				PadPosition = part.Position,
			})
		end
	end)

	addInstanceConnection(inst, conn)
end

local function bindCoin(inst: Instance)
	local part = resolveTouchPart(inst)
	if not part then
		return
	end

	local rawNodeId = inst:GetAttribute("NodeId")
	local nodeId = if typeof(rawNodeId) == "string" and rawNodeId ~= ""
		then rawNodeId
		else inst:GetFullName()

	coinByNodeId[nodeId] = part
	nodeIdByPart[inst] = nodeId

	local conn = part.Touched:Connect(function(hit: BasePart)
		local player = getPlayerFromHit(hit)
		if not player then
			return
		end
		ParkourService.CollectCoinForPlayer(player, nodeId, nil)
	end)

	addInstanceConnection(inst, conn)
end

local function bindWorldPortal(inst: Instance)
	local part = resolveTouchPart(inst)
	if not part then
		return
	end

	local function triggerPortalForPlayer(player: Player)
		if not checkDebounce(player, "WorldPortal", PORTAL_DEBOUNCE_SECONDS) then
			return
		end

		local targetWorld = inst:GetAttribute("TargetWorldId")
		if typeof(targetWorld) ~= "string" or targetWorld == "" then
			return
		end

		if targetWorld ~= PlayerStateManager.GetWorldId(player) then
			ParkourService.ResetCheckpoints(player)
		end
		PlayerStateManager.TeleportPlayerTo(player, targetWorld)
	end

	local conn = part.Touched:Connect(function(hit: BasePart)
		local player = getPlayerFromHit(hit)
		if not player then
			return
		end
		triggerPortalForPlayer(player)
	end)
	addInstanceConnection(inst, conn)

	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
		or inst:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		local promptConn = prompt.Triggered:Connect(triggerPortalForPlayer)
		addInstanceConnection(inst, promptConn)
	end
end

local function watchTag(tagName: string, binder: (Instance) -> ())
	for _, inst in CollectionService:GetTagged(tagName) do
		binder(inst)
	end

	table.insert(
		globalConnections,
		CollectionService:GetInstanceAddedSignal(tagName):Connect(function(inst: Instance)
			binder(inst)
		end)
	)

	table.insert(
		globalConnections,
		CollectionService:GetInstanceRemovedSignal(tagName):Connect(function(inst: Instance)
			disconnectInstance(inst)
		end)
	)
end

local function onRequestCollectCoin(player: Player, payload: unknown)
	if typeof(payload) ~= "table" then
		return
	end

	local nodeId = (payload :: { [string]: unknown }).NodeId
	if typeof(nodeId) ~= "string" then
		return
	end

	ParkourService.CollectCoinForPlayer(player, nodeId, nil)
end

function ParkourService.Init()
	bouncePadImpulseRemote = Registry.GetOrCreateEvent("BouncePadImpulse")
	sonicLaunchImpulseRemote = Registry.GetOrCreateEvent("SonicLaunchImpulse")
	collectibleCollectedRemote =
		Registry.GetOrCreateEvent(Registry.RemoteNames.CollectibleCollected)
	local collectCoinRemote = Registry.GetOrCreateEvent(Registry.RemoteNames.RequestCollectCoin)
	table.insert(globalConnections, collectCoinRemote.OnServerEvent:Connect(onRequestCollectCoin))
end

local function bindMovingPlatform(inst: Instance)
	local part = resolveTouchPart(inst)
	if not part or platformIndexByPart[part] then
		return
	end

	local rawOffset = inst:GetAttribute("MoveOffset")
	local moveOffset = if typeof(rawOffset) == "Vector3" then rawOffset else DEFAULT_PLATFORM_OFFSET
	local rawSpeed = inst:GetAttribute("Speed")
	local speed = if isFinitePositive(rawSpeed)
		then math.clamp(rawSpeed :: number, 0.1, 12.0)
		else DEFAULT_PLATFORM_SPEED
	local rawPhase = inst:GetAttribute("PhaseOffset")
	local phase = if typeof(rawPhase) == "number"
			and rawPhase == rawPhase
			and math.abs(rawPhase) < math.huge
		then rawPhase
		else 0

	local origin = part.CFrame
	local entry: TrackedPlatform = {
		Part = part,
		OriginCFrame = origin,
		MoveOffset = moveOffset,
		Speed = speed,
		PhaseOffset = phase,
		PrevPos = origin.Position,
	}

	local idx = #trackedPlatforms + 1
	trackedPlatforms[idx] = entry
	platformIndexByPart[part] = idx
end

local function unbindMovingPlatform(inst: Instance)
	local part = resolveTouchPart(inst)
	if not part then
		return
	end

	local idx = platformIndexByPart[part]
	if not idx then
		return
	end

	local lastIdx = #trackedPlatforms
	if idx ~= lastIdx then
		local moved = trackedPlatforms[lastIdx]
		trackedPlatforms[idx] = moved
		platformIndexByPart[moved.Part] = idx
	end
	trackedPlatforms[lastIdx] = nil
	platformIndexByPart[part] = nil
end

local function stepMovingPlatforms(dt: number)
	local count = #trackedPlatforms
	if count == 0 or dt <= 0 then
		return
	end

	platformClock += dt
	table.clear(bulkParts)
	table.clear(bulkCFrames)

	local writeIdx = 0
	for i = 1, count do
		local entry = trackedPlatforms[i]
		local part = entry.Part
		if part.Parent then
			local alpha = math.sin(platformClock * entry.Speed + entry.PhaseOffset)
			local targetCF = entry.OriginCFrame + entry.MoveOffset * alpha
			local newPos = targetCF.Position
			part.AssemblyLinearVelocity = (newPos - entry.PrevPos) / dt
			entry.PrevPos = newPos

			writeIdx += 1
			bulkParts[writeIdx] = part
			bulkCFrames[writeIdx] = targetCF
		end
	end

	if writeIdx > 0 then
		workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function ParkourService.Start()
	local tags = Registry.CollectionTags
	watchTag(tags.Checkpoint, bindCheckpoint)
	watchTag(tags.KillBrick, bindKillBrick)
	watchTag(tags.SpeedPad, bindSpeedPad)
	watchTag(tags.BouncePad, bindBouncePad)
	watchTag("SonicLaunchRamp", bindSonicLaunchRamp)
	watchTag(tags.Coin, bindCoin)
	watchTag(tags.WorldPortal, bindWorldPortal)

	for _, inst in CollectionService:GetTagged(tags.MovingPlatform) do
		bindMovingPlatform(inst)
	end
	table.insert(
		globalConnections,
		CollectionService:GetInstanceAddedSignal(tags.MovingPlatform):Connect(bindMovingPlatform)
	)
	table.insert(
		globalConnections,
		CollectionService:GetInstanceRemovedSignal(tags.MovingPlatform)
			:Connect(unbindMovingPlatform)
	)
	table.insert(globalConnections, RunService.Heartbeat:Connect(stepMovingPlatforms))
end

function ParkourService.OnPlayerAdded(player: Player)
	player:SetAttribute("CheckpointIndex", 0)
end

function ParkourService.OnPlayerRemoving(player: Player)
	checkpoints[player] = nil
	coinCooldowns[player] = nil
	touchDebounces[player] = nil
end

function ParkourService.OnShutdown()
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)

	for inst in instanceConnections do
		disconnectInstance(inst)
	end
end

return table.freeze(ParkourService)
