--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local BossesData = require(DataFolder:WaitForChild("Bosses") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local UIFolder = ClientRoot:WaitForChild("UI")
local BossRushView = require(UIFolder:WaitForChild("BossRushView") :: ModuleScript)
local HudController = require(script.Parent:WaitForChild("HudController") :: ModuleScript)
local StateController = require(script.Parent:WaitForChild("StateController") :: ModuleScript)

local localPlayer = Players.LocalPlayer

local rushView: BossRushView.BossRushViewInstance? = nil
local requestStartRushRemote: RemoteEvent? = nil

local lastStartClickAt = 0
local trackingRushRun = false
local rushStartCoins = 0
local rushPeakWave = 1
local rushPeakMultiplier = 1.0

local portalConnections: { [Instance]: RBXScriptConnection } = {}
local connections: { RBXScriptConnection } = {}
local unsubscribeState: (() -> ())? = nil

local function checkDebounce(): boolean
	local now = os.clock()
	if now - lastStartClickAt < Config.DefaultActionCooldownSeconds then
		return false
	end
	lastStartClickAt = now
	return true
end

local function handleStartGauntlet()
	if not checkDebounce() then
		return
	end

	if rushView then
		rushView:CloseMenu()
	end

	if StateController.IsMockStateEnabled() then
		StateController.PushLocalToast("Info", "Mock: Boss Rush Gauntlet aloitettu!")
		return
	end

	if requestStartRushRemote then
		local payload: Types.StartBossRushPayload = {
			Mode = "Gauntlet",
			BossId = nil,
		}
		requestStartRushRemote:FireServer(payload)
	end
end

local function handleStartSingle(bossId: string)
	if not checkDebounce() then
		return
	end

	if rushView then
		rushView:CloseMenu()
	end

	if StateController.IsMockStateEnabled() then
		StateController.PushLocalToast("Info", "Mock: Boss Rush Single: " .. bossId)
		return
	end

	if requestStartRushRemote then
		local payload: Types.StartBossRushPayload = {
			Mode = "Single",
			BossId = bossId,
		}
		requestStartRushRemote:FireServer(payload)
	end
end

local function bindBossRushPortal(inst: Instance)
	if portalConnections[inst] then
		return
	end

	local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt then
		return
	end

	portalConnections[inst] = prompt.Triggered:Connect(function(triggeringPlayer: Player)
		if triggeringPlayer ~= localPlayer then
			return
		end
		if rushView then
			rushView:OpenMenu(StateController.GetProfile())
		end
	end)
end

local function onBossStateSync(raw: unknown)
	if typeof(raw) ~= "table" then
		return
	end

	local data = raw :: { [string]: unknown }
	local active = data.Active == true
	local wave = if typeof(data.Wave) == "number" then data.Wave else nil
	local mult = if typeof(data.LootMultiplier) == "number" then data.LootMultiplier else 1.0
	local bossId = if typeof(data.BossId) == "string" then data.BossId else nil

	if active and wave ~= nil then
		if not trackingRushRun then
			trackingRushRun = true
			rushStartCoins = StateController.GetProfile().Coins
			rushPeakWave = wave
			rushPeakMultiplier = mult
		else
			if wave > rushPeakWave then
				rushPeakWave = wave
			end
			if mult > rushPeakMultiplier then
				rushPeakMultiplier = mult
			end
		end

		local bossDef = if bossId then BossesData.GetById(bossId) else nil
		local bossName = if bossDef then bossDef.DisplayName else (bossId or "Bossi")
		if rushView then
			if rushView:IsMenuOpen() then
				rushView:CloseMenu()
			end
			rushView:UpdateWaveBanner(true, wave, mult, bossName)
		end
	elseif not active then
		if rushView then
			rushView:UpdateWaveBanner(false, 1, 1.0, "")
		end
	end
end

local function onStateSnapshot(snapshot: StateController.StateSnapshot)
	if snapshot.GameState.State == "BossRush" then
		if rushView and rushView:IsMenuOpen() then
			rushView:CloseMenu()
		end
		if not trackingRushRun then
			trackingRushRun = true
			rushStartCoins = snapshot.Profile.Coins
			rushPeakWave = 1
			rushPeakMultiplier = 1.0
		end
		return
	end

	if rushView and rushView:IsMenuOpen() then
		rushView:RenderMenu(snapshot.Profile)
	end

	if trackingRushRun then
		-- Rush session ended (returned to Lobby / Parkour): show reward summary screen!
		trackingRushRun = false
		local coinsEarned = math.max(0, snapshot.Profile.Coins - rushStartCoins)
		if rushView then
			rushView:UpdateWaveBanner(false, 1, 1.0, "")
			rushView:ShowRewards({
				WavesReached = rushPeakWave,
				PeakMultiplier = rushPeakMultiplier,
				CoinsEarned = coinsEarned,
				BestWave = snapshot.Profile.BestBossRushWave,
			})
		end
	end
end

local BossRushController = {
	Order = 62,
}

function BossRushController.OpenMenu()
	if rushView then
		rushView:OpenMenu(StateController.GetProfile())
	end
end

function BossRushController.CloseAll()
	if rushView then
		rushView:CloseMenu()
		rushView:CloseRewards()
	end
end

function BossRushController.IsMenuOpen(): boolean
	return rushView ~= nil and rushView:IsMenuOpen()
end

function BossRushController.Init()
	local screenGui = HudController.GetScreenGui()
	local parent: Instance = if screenGui
		then (screenGui:FindFirstChild("HudRoot") or screenGui)
		else localPlayer:WaitForChild("PlayerGui")

	rushView = BossRushView.new(parent, {
		OnStartGauntlet = handleStartGauntlet,
		OnStartSingle = handleStartSingle,
	})
end

function BossRushController.Start()
	requestStartRushRemote = Registry.WaitForEvent(Registry.RemoteNames.RequestStartBossRush, 10)
	local bossSyncRemote = Registry.WaitForEvent(Registry.RemoteNames.BossStateSync, 10)
	if bossSyncRemote then
		table.insert(connections, bossSyncRemote.OnClientEvent:Connect(onBossStateSync))
	end

	unsubscribeState = StateController.Subscribe(onStateSnapshot)
	onStateSnapshot(StateController.GetSnapshot())

	local tag = Registry.CollectionTags.BossRushPortal
	for _, inst in CollectionService:GetTagged(tag) do
		bindBossRushPortal(inst)
	end

	table.insert(
		connections,
		CollectionService:GetInstanceAddedSignal(tag):Connect(bindBossRushPortal)
	)
	table.insert(
		connections,
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst: Instance)
			local conn = portalConnections[inst]
			if conn then
				conn:Disconnect()
				portalConnections[inst] = nil
			end
		end)
	)

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed then
				return
			end
			if input.KeyCode == Enum.KeyCode.Escape and rushView then
				if rushView:IsMenuOpen() then
					rushView:CloseMenu()
				elseif rushView:IsRewardsOpen() then
					rushView:CloseRewards()
				end
			end
		end)
	)
end

function BossRushController.Cleanup()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)

	for inst, conn in portalConnections do
		conn:Disconnect()
		portalConnections[inst] = nil
	end

	if unsubscribeState then
		unsubscribeState()
		unsubscribeState = nil
	end

	if rushView then
		rushView:Destroy()
		rushView = nil
	end
end

return table.freeze(BossRushController)
