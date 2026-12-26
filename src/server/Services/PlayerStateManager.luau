--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local WorldsData = require(DataFolder:WaitForChild("Worlds") :: ModuleScript)

local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)

type PlayerRuntimeState = {
	State: Types.PlayerGameState,
	WorldId: string,
	ActiveGadget: Types.GadgetId?,
	RunStartTime: number?,
}

local TELEPORT_HEIGHT_OFFSET = Vector3.new(0, 4, 0)

local runtimeStates: { [Player]: PlayerRuntimeState } = {}
local lastTeleportAt: { [Player]: number } = {}
local teleportConnection: RBXScriptConnection? = nil

local requestTeleportRemote: RemoteEvent? = nil
local stateChangedRemote: RemoteEvent? = nil

local function findSpawnCFrame(destination: string): CFrame?
	if destination == "Lobby" then
		local lobby = workspace:FindFirstChild("Lobby")
		if lobby then
			local spawnObj = lobby:FindFirstChild("SpawnLocation") or lobby:FindFirstChild("Spawn")
			if spawnObj and spawnObj:IsA("BasePart") then
				return spawnObj.CFrame + TELEPORT_HEIGHT_OFFSET
			end
		end
		local rootSpawn = workspace:FindFirstChildOfClass("SpawnLocation")
		if rootSpawn then
			return rootSpawn.CFrame + TELEPORT_HEIGHT_OFFSET
		end
		return nil
	end

	if destination == "BossRushArena" then
		local arena = workspace:FindFirstChild("BossRushArena")
		if arena then
			local spawnObj = arena:FindFirstChild("Spawn") or arena:FindFirstChild("SpawnLocation")
			if spawnObj and spawnObj:IsA("BasePart") then
				return spawnObj.CFrame + TELEPORT_HEIGHT_OFFSET
			end
		end
		return nil
	end

	local worldsFolder = workspace:FindFirstChild("Worlds")
	if worldsFolder then
		local worldModel = worldsFolder:FindFirstChild(destination)
		if worldModel then
			local spawnObj = worldModel:FindFirstChild("Spawn")
				or worldModel:FindFirstChild("SpawnLocation")
				or worldModel:FindFirstChild("Spawn", true)
				or worldModel:FindFirstChild("SpawnLocation", true)
			if spawnObj and spawnObj:IsA("BasePart") then
				return spawnObj.CFrame + TELEPORT_HEIGHT_OFFSET
			end
		end
	end

	return nil
end

local function emitStateChanged(player: Player, entry: PlayerRuntimeState)
	player:SetAttribute("GameState", entry.State)
	player:SetAttribute("CurrentWorldId", entry.WorldId)
	player:SetAttribute("ActiveGadget", entry.ActiveGadget)

	if stateChangedRemote and player.Parent == Players then
		local payload: Types.StateChangedPayload = {
			State = entry.State,
			WorldId = entry.WorldId,
			ActiveGadget = entry.ActiveGadget,
			RunStartTime = entry.RunStartTime,
		}
		stateChangedRemote:FireClient(player, payload)
	end
end

local function getOrCreateEntry(player: Player): PlayerRuntimeState
	local existing = runtimeStates[player]
	if existing then
		return existing
	end

	local created: PlayerRuntimeState = {
		State = "Lobby",
		WorldId = "Lobby",
		ActiveGadget = nil,
		RunStartTime = nil,
	}
	runtimeStates[player] = created
	return created
end

local PlayerStateManager = {
	Order = 25,
}

function PlayerStateManager.TeleportToCFrame(player: Player, targetCFrame: CFrame): boolean
	local character = player.Character
	if not character then
		return false
	end

	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end

	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	character:PivotTo(targetCFrame)
	return true
end

function PlayerStateManager.GetState(player: Player): Types.PlayerGameState
	local entry = runtimeStates[player]
	return if entry then entry.State else "Lobby"
end

function PlayerStateManager.GetWorldId(player: Player): string
	local entry = runtimeStates[player]
	return if entry then entry.WorldId else "Lobby"
end

function PlayerStateManager.GetActiveGadget(player: Player): Types.GadgetId?
	local entry = runtimeStates[player]
	return if entry then entry.ActiveGadget else nil
end

function PlayerStateManager.GetRunStartTime(player: Player): number?
	local entry = runtimeStates[player]
	return if entry then entry.RunStartTime else nil
end

function PlayerStateManager.SetState(
	player: Player,
	newState: Types.PlayerGameState,
	worldId: string?,
	runStartTime: number?
)
	local entry = getOrCreateEntry(player)
	entry.State = newState
	if worldId then
		entry.WorldId = worldId
	end
	if newState == "Lobby" then
		entry.ActiveGadget = nil
		entry.RunStartTime = nil
	elseif runStartTime ~= nil then
		entry.RunStartTime = runStartTime
	elseif newState ~= "Parkour" then
		entry.RunStartTime = nil
	end

	emitStateChanged(player, entry)
end

function PlayerStateManager.SetActiveGadget(player: Player, gadgetId: Types.GadgetId?)
	local entry = getOrCreateEntry(player)
	entry.ActiveGadget = gadgetId
	emitStateChanged(player, entry)
end

function PlayerStateManager.TeleportPlayerTo(player: Player, destination: string): boolean
	if destination == "Lobby" then
		local spawnCFrame = findSpawnCFrame("Lobby")
		if spawnCFrame then
			PlayerStateManager.TeleportToCFrame(player, spawnCFrame)
		end
		PlayerStateManager.SetState(player, "Lobby", "Lobby", nil)
		return true
	end

	if destination == "TestLab" then
		local spawnCFrame = findSpawnCFrame("TestLab")
		if spawnCFrame then
			PlayerStateManager.TeleportToCFrame(player, spawnCFrame)
		end
		PlayerStateManager.SetState(player, "Lobby", "TestLab", nil)
		return true
	end

	local worldDef = WorldsData.GetById(destination)
	if not worldDef then
		return false
	end

	local profile = PlayerDataService.GetProfile(player)
	local isUnlocked = worldDef.DefaultUnlocked
		or (profile ~= nil and profile.UnlockedWorlds[destination] == true)
		or player:GetAttribute("Unlocked_" .. destination) == true

	if not isUnlocked then
		PlayerDataService.SendToast(
			player,
			"Error",
			string.format("%s on vielä lukittu!", worldDef.DisplayName)
		)
		return false
	end

	local spawnCFrame = findSpawnCFrame(destination)
	if spawnCFrame then
		PlayerStateManager.TeleportToCFrame(player, spawnCFrame)
	end

	PlayerStateManager.SetState(player, "Parkour", destination, os.clock())
	return true
end

local function onRequestTeleport(player: Player, payload: unknown)
	if typeof(payload) ~= "table" then
		return
	end

	local dest = (payload :: { [string]: unknown }).Destination
	if typeof(dest) ~= "string" or #dest == 0 or #dest > 32 then
		return
	end

	if dest ~= "Lobby" and dest ~= "TestLab" and not WorldsData.GetById(dest) then
		return
	end

	local now = os.clock()
	local prev = lastTeleportAt[player] or 0
	if now - prev < Config.TeleportCooldownSeconds then
		return
	end
	lastTeleportAt[player] = now

	PlayerStateManager.TeleportPlayerTo(player, dest)
end

function PlayerStateManager.Init()
	requestTeleportRemote = Registry.GetOrCreateEvent(Registry.RemoteNames.RequestTeleport)
	stateChangedRemote = Registry.GetOrCreateEvent(Registry.RemoteNames.StateChanged)

	if requestTeleportRemote then
		teleportConnection = requestTeleportRemote.OnServerEvent:Connect(onRequestTeleport)
	end
end

function PlayerStateManager.Start() end

function PlayerStateManager.OnPlayerAdded(player: Player)
	local entry = getOrCreateEntry(player)
	entry.State = "Lobby"
	entry.WorldId = "Lobby"
	entry.ActiveGadget = nil
	entry.RunStartTime = nil
	emitStateChanged(player, entry)
end

function PlayerStateManager.OnPlayerRemoving(player: Player)
	runtimeStates[player] = nil
	lastTeleportAt[player] = nil
end

function PlayerStateManager.OnShutdown()
	if teleportConnection then
		teleportConnection:Disconnect()
		teleportConnection = nil
	end
end

return table.freeze(PlayerStateManager)
