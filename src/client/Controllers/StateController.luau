--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local GadgetsData = require(DataFolder:WaitForChild("Gadgets") :: ModuleScript)

export type ClientGameState = {
	State: Types.PlayerGameState,
	WorldId: string,
	ActiveGadget: Types.GadgetId?,
	RunStartTime: number?,
	AimMode: Types.AimMode,
	MockEnabled: boolean,
}

export type StateSnapshot = {
	Profile: Types.PlayerProfile,
	GameState: ClientGameState,
}

export type MockStatePatch = {
	Coins: number?,
	State: Types.PlayerGameState?,
	WorldId: string?,
	ActiveGadget: Types.GadgetId?,
	ClearGadget: boolean?,
	ResetRunTimer: boolean?,
}

export type StateListener = (snapshot: StateSnapshot) -> ()
export type ToastListener = (toast: Types.ToastPayload) -> ()

local VALID_GAME_STATES: { [string]: boolean } = {
	Lobby = true,
	Parkour = true,
	BossFight = true,
	BossRush = true,
}

local VALID_TOAST_KINDS: { [string]: boolean } = {
	Info = true,
	Reward = true,
	Unlock = true,
	Error = true,
}

local localPlayer = Players.LocalPlayer

local serverProfile: Types.PlayerProfile = Config.CreateDefaultProfile()
local serverGameState: ClientGameState = {
	State = "Lobby",
	WorldId = "Lobby",
	ActiveGadget = nil,
	RunStartTime = nil,
	AimMode = "Auto",
	MockEnabled = false,
}

local mockEnabled = false
local mockProfile: Types.PlayerProfile = Config.CreateDefaultProfile()
local mockGameState: ClientGameState = {
	State = "Parkour",
	WorldId = "World1",
	ActiveGadget = "TurboBoost",
	RunStartTime = nil,
	AimMode = "Auto",
	MockEnabled = true,
}

local aimMode: Types.AimMode = "Auto"
local lastServerRunStartTime: number? = nil

local stateListeners: { [number]: StateListener } = {}
local toastListeners: { [number]: ToastListener } = {}
local nextListenerId = 0

local connections: { RBXScriptConnection } = {}
local initialized = false

local function isFiniteNumber(value: unknown): boolean
	return typeof(value) == "number" and value == value and math.abs(value) < math.huge
end

local function cloneProfile(source: Types.PlayerProfile): Types.PlayerProfile
	local ownedPetsCopy: { Types.PetInstance } = table.create(#source.OwnedPets)
	for index, pet in source.OwnedPets do
		ownedPetsCopy[index] = {
			InstanceId = pet.InstanceId,
			PetId = pet.PetId,
			Equipped = pet.Equipped,
		}
	end

	return {
		SchemaVersion = source.SchemaVersion,
		Coins = source.Coins,
		UnlockedWorlds = table.clone(source.UnlockedWorlds),
		DefeatedBosses = table.clone(source.DefeatedBosses),
		BestTimes = table.clone(source.BestTimes),
		BestBossRushWave = source.BestBossRushWave,
		OwnedShoes = table.clone(source.OwnedShoes),
		EquippedShoe = source.EquippedShoe,
		OwnedWeapons = table.clone(source.OwnedWeapons),
		EquippedWeapon = source.EquippedWeapon,
		OwnedPets = ownedPetsCopy,
	}
end

local function cloneGameState(source: ClientGameState): ClientGameState
	return {
		State = source.State,
		WorldId = source.WorldId,
		ActiveGadget = source.ActiveGadget,
		RunStartTime = source.RunStartTime,
		AimMode = aimMode,
		MockEnabled = mockEnabled,
	}
end

local function buildSnapshot(): StateSnapshot
	if mockEnabled then
		return {
			Profile = cloneProfile(mockProfile),
			GameState = cloneGameState(mockGameState),
		}
	end

	return {
		Profile = cloneProfile(serverProfile),
		GameState = cloneGameState(serverGameState),
	}
end

local function notifyStateListeners()
	local snapshot = buildSnapshot()
	for _, listener in stateListeners do
		task.spawn(listener, snapshot)
	end
end

local function emitToast(kind: Types.ToastKind, text: string)
	local payload: Types.ToastPayload = {
		Kind = kind,
		Text = text,
	}
	for _, listener in toastListeners do
		task.spawn(listener, payload)
	end
end

local function sanitizeGadgetId(raw: unknown): Types.GadgetId?
	if typeof(raw) ~= "string" then
		return nil
	end
	local def = GadgetsData.GetById(raw)
	if not def then
		return nil
	end
	return def.Id
end

local function parseProfilePayload(raw: unknown): Types.PlayerProfile?
	if typeof(raw) ~= "table" then
		return nil
	end

	local data = raw :: { [string]: unknown }
	local parsed = Config.CreateDefaultProfile()

	if isFiniteNumber(data.SchemaVersion) then
		parsed.SchemaVersion = math.floor(data.SchemaVersion :: number)
	end
	if isFiniteNumber(data.Coins) then
		parsed.Coins = math.max(0, math.floor(data.Coins :: number))
	end
	if typeof(data.UnlockedWorlds) == "table" then
		for key, val in data.UnlockedWorlds :: { [unknown]: unknown } do
			if typeof(key) == "string" and typeof(val) == "boolean" then
				parsed.UnlockedWorlds[key] = val
			end
		end
	end
	if typeof(data.DefeatedBosses) == "table" then
		for key, val in data.DefeatedBosses :: { [unknown]: unknown } do
			if typeof(key) == "string" and isFiniteNumber(val) then
				parsed.DefeatedBosses[key] = math.max(0, math.floor(val :: number))
			end
		end
	end
	if typeof(data.BestTimes) == "table" then
		for key, val in data.BestTimes :: { [unknown]: unknown } do
			if typeof(key) == "string" and isFiniteNumber(val) and (val :: number) > 0 then
				parsed.BestTimes[key] = val :: number
			end
		end
	end
	if isFiniteNumber(data.BestBossRushWave) then
		parsed.BestBossRushWave = math.max(0, math.floor(data.BestBossRushWave :: number))
	end
	if typeof(data.OwnedShoes) == "table" then
		for key, val in data.OwnedShoes :: { [unknown]: unknown } do
			if typeof(key) == "string" and typeof(val) == "boolean" then
				parsed.OwnedShoes[key] = val
			end
		end
	end
	if typeof(data.EquippedShoe) == "string" and #(data.EquippedShoe :: string) > 0 then
		parsed.EquippedShoe = data.EquippedShoe :: string
	end
	if typeof(data.OwnedWeapons) == "table" then
		for key, val in data.OwnedWeapons :: { [unknown]: unknown } do
			if typeof(key) == "string" and typeof(val) == "boolean" then
				parsed.OwnedWeapons[key] = val
			end
		end
	end
	if typeof(data.EquippedWeapon) == "string" and #(data.EquippedWeapon :: string) > 0 then
		parsed.EquippedWeapon = data.EquippedWeapon :: string
	end
	if typeof(data.OwnedPets) == "table" then
		local pets: { Types.PetInstance } = {}
		for _, item in data.OwnedPets :: { unknown } do
			if typeof(item) == "table" then
				local entry = item :: { [string]: unknown }
				if
					typeof(entry.InstanceId) == "string"
					and typeof(entry.PetId) == "string"
					and typeof(entry.Equipped) == "boolean"
				then
					table.insert(pets, {
						InstanceId = entry.InstanceId,
						PetId = entry.PetId,
						Equipped = entry.Equipped,
					})
				end
			end
		end
		parsed.OwnedPets = pets
	end

	return parsed
end

local function onProfileUpdated(raw: unknown)
	local parsed = parseProfilePayload(raw)
	if not parsed then
		return
	end

	serverProfile = parsed
	if not mockEnabled then
		notifyStateListeners()
	end
end

local function onStateChanged(raw: unknown)
	if typeof(raw) ~= "table" then
		return
	end

	local data = raw :: { [string]: unknown }
	local rawState = data.State
	if typeof(rawState) ~= "string" or not VALID_GAME_STATES[rawState] then
		return
	end

	local nextState = rawState :: Types.PlayerGameState
	local nextWorldId = if typeof(data.WorldId) == "string"
			and #(data.WorldId :: string) > 0
		then data.WorldId :: string
		else serverGameState.WorldId
	local nextGadget = sanitizeGadgetId(data.ActiveGadget)

	-- Server RunStartTime uses server os.clock(); anchor a local os.clock() timestamp
	-- whenever a new Parkour run starts, and preserve it across ActiveGadget updates.
	local nextRunStartTime: number? = nil
	if nextState == "Parkour" then
		local serverStart = if isFiniteNumber(data.RunStartTime)
			then data.RunStartTime :: number
			else nil
		if serverStart ~= nil then
			if lastServerRunStartTime ~= serverStart or serverGameState.RunStartTime == nil then
				lastServerRunStartTime = serverStart
				nextRunStartTime = os.clock()
			else
				nextRunStartTime = serverGameState.RunStartTime
			end
		else
			nextRunStartTime = serverGameState.RunStartTime or os.clock()
		end
	else
		lastServerRunStartTime = nil
		nextRunStartTime = nil
	end

	serverGameState.State = nextState
	serverGameState.WorldId = nextWorldId
	serverGameState.ActiveGadget = nextGadget
	serverGameState.RunStartTime = nextRunStartTime

	if not mockEnabled then
		notifyStateListeners()
	end
end

local function onToastNotification(raw: unknown)
	if typeof(raw) ~= "table" then
		return
	end

	local data = raw :: { [string]: unknown }
	local rawKind = data.Kind
	local rawText = data.Text
	if typeof(rawKind) ~= "string" or not VALID_TOAST_KINDS[rawKind] then
		return
	end
	if typeof(rawText) ~= "string" or #rawText == 0 then
		return
	end

	emitToast(rawKind :: Types.ToastKind, rawText)
end

local function hydrateFromPlayerAttributes()
	if not localPlayer then
		return
	end

	local attrCoins = localPlayer:GetAttribute("Coins")
	if isFiniteNumber(attrCoins) then
		serverProfile.Coins = math.max(0, math.floor(attrCoins :: number))
	end

	local attrState = localPlayer:GetAttribute("GameState")
	if typeof(attrState) == "string" and VALID_GAME_STATES[attrState] then
		serverGameState.State = attrState :: Types.PlayerGameState
		if serverGameState.State == "Parkour" and serverGameState.RunStartTime == nil then
			serverGameState.RunStartTime = os.clock()
		end
	end

	local attrWorld = localPlayer:GetAttribute("CurrentWorldId")
	if typeof(attrWorld) == "string" and #attrWorld > 0 then
		serverGameState.WorldId = attrWorld
	end

	local attrGadget = localPlayer:GetAttribute("ActiveGadget")
	serverGameState.ActiveGadget = sanitizeGadgetId(attrGadget)
end

local function initDefaultMockState()
	mockProfile = Config.CreateDefaultProfile()
	mockProfile.Coins = 420
	mockProfile.UnlockedWorlds = {
		World1 = true,
		World2 = false,
	}
	mockGameState = {
		State = "Parkour",
		WorldId = "World1",
		ActiveGadget = "TurboBoost",
		RunStartTime = os.clock(),
		AimMode = aimMode,
		MockEnabled = true,
	}
end

local StateController = {
	Order = 10,
}

function StateController.GetProfile(): Types.PlayerProfile
	return cloneProfile(if mockEnabled then mockProfile else serverProfile)
end

function StateController.GetGameState(): ClientGameState
	return cloneGameState(if mockEnabled then mockGameState else serverGameState)
end

function StateController.GetSnapshot(): StateSnapshot
	return buildSnapshot()
end

function StateController.GetAimMode(): Types.AimMode
	return aimMode
end

function StateController.SetAimMode(mode: Types.AimMode)
	if mode ~= "Auto" and mode ~= "Free" then
		return
	end
	if aimMode == mode then
		return
	end

	aimMode = mode
	serverGameState.AimMode = mode
	mockGameState.AimMode = mode
	notifyStateListeners()
end

function StateController.ToggleAimMode(): Types.AimMode
	local nextMode: Types.AimMode = if aimMode == "Auto" then "Free" else "Auto"
	StateController.SetAimMode(nextMode)
	return nextMode
end

function StateController.Subscribe(listener: StateListener): () -> ()
	nextListenerId += 1
	local id = nextListenerId
	stateListeners[id] = listener

	return function()
		stateListeners[id] = nil
	end
end

function StateController.SubscribeToast(listener: ToastListener): () -> ()
	nextListenerId += 1
	local id = nextListenerId
	toastListeners[id] = listener

	return function()
		toastListeners[id] = nil
	end
end

function StateController.PushLocalToast(kind: Types.ToastKind, text: string)
	if not VALID_TOAST_KINDS[kind] or #text == 0 then
		return
	end
	emitToast(kind, text)
end

function StateController.IsMockStateEnabled(): boolean
	return mockEnabled
end

function StateController.SetMockStateEnabled(enabled: boolean)
	if mockEnabled == enabled then
		return
	end

	mockEnabled = enabled
	if enabled then
		initDefaultMockState()
		notifyStateListeners()
		emitToast("Info", "MockState aktivoitu (UI-testitila)")
	else
		notifyStateListeners()
		emitToast("Info", "Live-palvelintila aktivoitu")
	end
end

function StateController.UpdateMockState(patch: MockStatePatch)
	if not mockEnabled then
		return
	end

	if patch.Coins ~= nil and isFiniteNumber(patch.Coins) then
		mockProfile.Coins = math.max(0, math.floor(patch.Coins))
	end
	if patch.State ~= nil and VALID_GAME_STATES[patch.State] then
		local prevState = mockGameState.State
		mockGameState.State = patch.State
		if patch.State == "Parkour" and (prevState ~= "Parkour" or patch.ResetRunTimer) then
			mockGameState.RunStartTime = os.clock()
		elseif patch.State ~= "Parkour" then
			mockGameState.RunStartTime = nil
		end
	elseif patch.ResetRunTimer and mockGameState.State == "Parkour" then
		mockGameState.RunStartTime = os.clock()
	end
	if patch.WorldId ~= nil and #patch.WorldId > 0 then
		mockGameState.WorldId = patch.WorldId
	end
	if patch.ClearGadget then
		mockGameState.ActiveGadget = nil
	elseif patch.ActiveGadget ~= nil then
		mockGameState.ActiveGadget = sanitizeGadgetId(patch.ActiveGadget)
	end

	notifyStateListeners()
end

function StateController.Init()
	if initialized then
		return
	end
	initialized = true
	hydrateFromPlayerAttributes()
end

function StateController.Start()
	local profileRemote = Registry.WaitForEvent(Registry.RemoteNames.ProfileUpdated, 10)
	if profileRemote then
		table.insert(connections, profileRemote.OnClientEvent:Connect(onProfileUpdated))
	else
		warn("[StateController] Timed out waiting for ProfileUpdated remote")
	end

	local stateRemote = Registry.WaitForEvent(Registry.RemoteNames.StateChanged, 10)
	if stateRemote then
		table.insert(connections, stateRemote.OnClientEvent:Connect(onStateChanged))
	else
		warn("[StateController] Timed out waiting for StateChanged remote")
	end

	local toastRemote = Registry.WaitForEvent(Registry.RemoteNames.ToastNotification, 10)
	if toastRemote then
		table.insert(connections, toastRemote.OnClientEvent:Connect(onToastNotification))
	else
		warn("[StateController] Timed out waiting for ToastNotification remote")
	end

	-- Re-hydrate once remotes are connected in case initial server attributes arrived during Init/Start.
	hydrateFromPlayerAttributes()
	notifyStateListeners()
end

function StateController.Cleanup()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	table.clear(stateListeners)
	table.clear(toastListeners)
end

return table.freeze(StateController)
