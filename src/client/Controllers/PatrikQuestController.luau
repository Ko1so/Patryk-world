--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local PatrikQuests = require(DataFolder:WaitForChild("PatrikQuests") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local UIFolder = ClientRoot:WaitForChild("UI")
local PatrikQuestView = require(UIFolder:WaitForChild("PatrikQuestView") :: ModuleScript)

local HudController = require(script.Parent:WaitForChild("HudController") :: ModuleScript)
local StateController = require(script.Parent:WaitForChild("StateController") :: ModuleScript)

local localPlayer = Players.LocalPlayer

local view: PatrikQuestView.PatrikQuestViewInstance? = nil
local turnInRemote: RemoteEvent? = nil
local claimRemote: RemoteEvent? = nil

local questState: PatrikQuestView.PatrikQuestClientState = {
	HeldCount = 0,
	TotalCollected = 0,
	GoldenCollected = 0,
	Progress = {},
	Claimed = {},
}

local lastActionAt = 0
local connections: { RBXScriptConnection } = {}
local unsubscribeState: (() -> ())? = nil
local unsubscribeHudClick: (() -> ())? = nil

local function checkDebounce(): boolean
	local now = os.clock()
	if now - lastActionAt < Config.DefaultActionCooldownSeconds then
		return false
	end
	lastActionAt = now
	return true
end

local function hasClaimableQuest(): boolean
	for _, def in PatrikQuests.List do
		local progress = questState.Progress[def.Id] or 0
		if questState.Claimed[def.Id] ~= true and progress >= def.GoalCount then
			return true
		end
	end
	return false
end

local function syncHudAndView()
	local showDot = questState.HeldCount > 0 or hasClaimableQuest()
	HudController.SetKapustochkaStatus(questState.HeldCount, showDot)
	if view and view:IsOpen() then
		view:Render(questState)
	end
end

local function hydrateFromAttributes()
	local held = localPlayer:GetAttribute("KapustochkaCount")
	if typeof(held) == "number" and held >= 0 then
		questState.HeldCount = math.floor(held)
	end
	local total = localPlayer:GetAttribute("TotalKapustochka")
	if typeof(total) == "number" and total >= 0 then
		questState.TotalCollected = math.floor(total)
	end
	local golden = localPlayer:GetAttribute("GoldenKapustochka")
	if typeof(golden) == "number" and golden >= 0 then
		questState.GoldenCollected = math.floor(golden)
	end
	syncHudAndView()
end

local function onQuestStateSync(raw: unknown)
	if typeof(raw) ~= "table" then
		return
	end
	local data = raw :: { [string]: unknown }
	if typeof(data.HeldCount) == "number" then
		questState.HeldCount = math.max(0, math.floor(data.HeldCount :: number))
	end
	if typeof(data.TotalCollected) == "number" then
		questState.TotalCollected = math.max(0, math.floor(data.TotalCollected :: number))
	end
	if typeof(data.GoldenCollected) == "number" then
		questState.GoldenCollected = math.max(0, math.floor(data.GoldenCollected :: number))
	end
	if typeof(data.Progress) == "table" then
		local prog: { [string]: number } = {}
		for k, v in data.Progress :: { [unknown]: unknown } do
			if typeof(k) == "string" and typeof(v) == "number" then
				prog[k] = math.max(0, math.floor(v))
			end
		end
		questState.Progress = prog
	end
	if typeof(data.Claimed) == "table" then
		local claimed: { [string]: boolean } = {}
		for k, v in data.Claimed :: { [unknown]: unknown } do
			if typeof(k) == "string" and v == true then
				claimed[k] = true
			end
		end
		questState.Claimed = claimed
	end
	syncHudAndView()
end

local function handleTurnIn()
	if not checkDebounce() then
		return
	end
	if turnInRemote then
		turnInRemote:FireServer({})
	end
end

local function handleClaimQuest(questId: string)
	if not checkDebounce() then
		return
	end
	if claimRemote then
		claimRemote:FireServer({ QuestId = questId })
	end
end

local PatrikQuestController = {
	Order = 72,
}

function PatrikQuestController.Open()
	if view then
		view:Open(questState)
	end
end

function PatrikQuestController.Close()
	if view then
		view:Close()
	end
end

function PatrikQuestController.Toggle()
	if view then
		view:Toggle(questState)
	end
end

function PatrikQuestController.GetState(): PatrikQuestView.PatrikQuestClientState
	return questState
end

function PatrikQuestController.Init()
	local screenGui = HudController.GetScreenGui()
	local parent: Instance = if screenGui
		then (screenGui:FindFirstChild("HudRoot") or screenGui)
		else localPlayer:WaitForChild("PlayerGui")

	view = PatrikQuestView.new(parent, {
		OnTurnIn = handleTurnIn,
		OnClaimQuest = handleClaimQuest,
	})
end

function PatrikQuestController.Start()
	hydrateFromAttributes()

	unsubscribeHudClick = HudController.BindKapustochkaClick(function()
		if view then
			view:Toggle(questState)
		end
	end)

	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("KapustochkaCount"):Connect(hydrateFromAttributes)
	)
	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("TotalKapustochka"):Connect(hydrateFromAttributes)
	)
	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("GoldenKapustochka"):Connect(hydrateFromAttributes)
	)

	unsubscribeState = StateController.Subscribe(function(snapshot: StateController.StateSnapshot)
		local inCombat = snapshot.GameState.State == "BossFight"
			or snapshot.GameState.State == "BossRush"
		if inCombat and view and view:IsOpen() then
			view:Close()
		end
	end)

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed then
				return
			end
			if input.KeyCode == Enum.KeyCode.Escape and view and view:IsOpen() then
				view:Close()
			elseif input.KeyCode == Enum.KeyCode.K then
				if view then
					view:Toggle(questState)
				end
			end
		end)
	)

	task.spawn(function()
		turnInRemote = Registry.WaitForEvent("RequestTurnInKapustochka", 10)
		claimRemote = Registry.WaitForEvent("RequestClaimPatrikQuest", 10)

		local syncRemote = Registry.WaitForEvent("PatrikQuestStateSync", 10)
		if syncRemote then
			table.insert(connections, syncRemote.OnClientEvent:Connect(onQuestStateSync))
		end
	end)
end

function PatrikQuestController.Cleanup()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	if unsubscribeState then
		unsubscribeState()
		unsubscribeState = nil
	end
	if unsubscribeHudClick then
		unsubscribeHudClick()
		unsubscribeHudClick = nil
	end
	if view then
		view:Destroy()
		view = nil
	end
end

return table.freeze(PatrikQuestController)
