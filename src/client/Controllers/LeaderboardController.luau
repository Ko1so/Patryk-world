--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local UIFolder = ClientRoot:WaitForChild("UI")
local LeaderboardView = require(UIFolder:WaitForChild("LeaderboardView") :: ModuleScript)

local HudController = require(script.Parent:WaitForChild("HudController") :: ModuleScript)
local StateController = require(script.Parent:WaitForChild("StateController") :: ModuleScript)

local TAG_LEADERBOARD_BOARD = "LeaderboardBoard"
local REQUEST_DEBOUNCE_SECONDS = 1.1

local localPlayer = Players.LocalPlayer

local view: LeaderboardView.LeaderboardViewInstance? = nil
local quickButton: TextButton? = nil
local requestRemote: RemoteEvent? = nil
local lastRequestAt = 0

local activeTab: LeaderboardView.LeaderboardTab = "W1Best"
local cachedSnapshot: LeaderboardView.LeaderboardSnapshot = {
	W1Best = {},
	W2Best = {},
	BossRush = {},
}

local boundBoards: { [BasePart]: RBXScriptConnection? } = {}
local connections: { RBXScriptConnection } = {}
local unsubscribeState: (() -> ())? = nil

local function parseEntryList(rawList: unknown): { LeaderboardView.LeaderboardEntry }
	local out: { LeaderboardView.LeaderboardEntry } = {}
	if typeof(rawList) ~= "table" then
		return out
	end

	for _, item in rawList :: { unknown } do
		if typeof(item) == "table" then
			local row = item :: { [string]: unknown }
			local rank = if typeof(row.Rank) == "number" then row.Rank else (#out + 1)
			local userId = if typeof(row.UserId) == "number" then row.UserId else 0
			local displayName = if typeof(row.DisplayName) == "string"
				then row.DisplayName
				else "Player"
			local value = if typeof(row.Value) == "number" then row.Value else 0
			local formatted = if typeof(row.Formatted) == "string"
				then (string.gsub(row.Formatted :: string, "^Aalto ", "Wave "))
				else tostring(value)

			table.insert(out, {
				Rank = rank,
				UserId = userId,
				DisplayName = displayName,
				Value = value,
				Formatted = formatted,
			})
		end
	end
	return out
end

local function parseSnapshot(raw: unknown): LeaderboardView.LeaderboardSnapshot?
	if typeof(raw) ~= "table" then
		return nil
	end

	local data = raw :: { [string]: unknown }
	return {
		W1Best = parseEntryList(data.W1Best),
		W2Best = parseEntryList(data.W2Best),
		BossRush = parseEntryList(data.BossRush),
	}
end

local function updateAllSurfaceBoards()
	for boardPart in boundBoards do
		if boardPart.Parent then
			LeaderboardView.UpdateSurfaceBoard(boardPart, cachedSnapshot, activeTab)
		end
	end
end

local function requestRefresh(forceIgnoreCooldown: boolean?)
	local now = os.clock()
	if not forceIgnoreCooldown and (now - lastRequestAt) < REQUEST_DEBOUNCE_SECONDS then
		return
	end
	lastRequestAt = now

	if requestRemote then
		requestRemote:FireServer({})
	end
end

local function openModal(tab: LeaderboardView.LeaderboardTab?)
	if tab then
		activeTab = tab
	end
	requestRefresh(false)
	if view then
		view:Open(cachedSnapshot, activeTab)
	end
	updateAllSurfaceBoards()
end

local function bindBoardInstance(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	if boundBoards[inst] ~= nil then
		return
	end

	local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt then
		boundBoards[inst] = prompt.Triggered:Connect(function(triggeringPlayer: Player)
			if triggeringPlayer ~= localPlayer then
				return
			end
			openModal(nil)
		end)
	else
		boundBoards[inst] = false :: any
	end

	LeaderboardView.UpdateSurfaceBoard(inst, cachedSnapshot, activeTab)
end

local function unbindBoardInstance(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	local conn = boundBoards[inst]
	if conn and typeof(conn) == "RBXScriptConnection" then
		conn:Disconnect()
	end
	boundBoards[inst] = nil
end

local function onLeaderboardsUpdated(raw: unknown)
	local parsed = parseSnapshot(raw)
	if not parsed then
		return
	end
	cachedSnapshot = parsed

	if view and view:IsOpen() then
		view:Render(cachedSnapshot, activeTab)
	end
	updateAllSurfaceBoards()
end

local function buildQuickButton(parent: Instance)
	local btn = Instance.new("TextButton")
	btn.Name = "LeaderboardQuickButton"
	btn.AnchorPoint = Vector2.new(0, 0.5)
	btn.Position = UDim2.new(0, 14, 0.5, 82)
	btn.Size = UDim2.fromOffset(112, 36)
	btn.BackgroundColor3 = UIConfig.Colors.PanelBgLight
	btn.BackgroundTransparency = 0.06
	btn.AutoButtonColor = true
	btn.Font = UIConfig.Fonts.Title
	btn.Text = "TOP 10"
	btn.TextColor3 = UIConfig.Colors.AccentCyan
	btn.TextSize = 15
	btn.ZIndex = 18
	btn.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = UIConfig.Colors.AccentCyan
	stroke.Thickness = UIConfig.StrokeThickness.Medium
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = btn

	quickButton = btn

	table.insert(
		connections,
		btn.Activated:Connect(function()
			if view and view:IsOpen() then
				view:Close()
			else
				openModal(nil)
			end
		end)
	)
end

local LeaderboardController = {
	Order = 68,
}

function LeaderboardController.Open(tab: LeaderboardView.LeaderboardTab?)
	openModal(tab)
end

function LeaderboardController.Close()
	if view then
		view:Close()
	end
end

function LeaderboardController.SelectTab(tab: LeaderboardView.LeaderboardTab)
	activeTab = tab
	if view then
		view:SetActiveTab(tab)
	end
	updateAllSurfaceBoards()
end

function LeaderboardController.GetSnapshot(): LeaderboardView.LeaderboardSnapshot
	return cachedSnapshot
end

function LeaderboardController.Refresh()
	requestRefresh(false)
end

function LeaderboardController.Init()
	if workspace:FindFirstChild("World") then
		return
	end
	local screenGui = HudController.GetScreenGui()
	local parent: Instance = if screenGui
		then (screenGui:FindFirstChild("HudRoot") or screenGui)
		else localPlayer:WaitForChild("PlayerGui")

	view = LeaderboardView.new(parent, {
		OnSelectTab = function(tab: LeaderboardView.LeaderboardTab)
			activeTab = tab
			updateAllSurfaceBoards()
		end,
		OnRefresh = function()
			requestRefresh(false)
		end,
	})

	buildQuickButton(parent)
end

function LeaderboardController.Start()
	if workspace:FindFirstChild("World") then
		return
	end
	for _, inst in CollectionService:GetTagged(TAG_LEADERBOARD_BOARD) do
		bindBoardInstance(inst)
	end
	table.insert(
		connections,
		CollectionService:GetInstanceAddedSignal(TAG_LEADERBOARD_BOARD):Connect(bindBoardInstance)
	)
	table.insert(
		connections,
		CollectionService:GetInstanceRemovedSignal(TAG_LEADERBOARD_BOARD)
			:Connect(unbindBoardInstance)
	)

	-- Auto-close modal when transitioning into active combat/boss rush
	unsubscribeState = StateController.Subscribe(function(snapshot: StateController.StateSnapshot)
		local inCombat = snapshot.GameState.State == "BossFight"
			or snapshot.GameState.State == "BossRush"
		if inCombat and view and view:IsOpen() then
			view:Close()
		end
		if quickButton then
			quickButton.Visible = not inCombat
		end
	end)

	-- Escape key closes modal cleanly on desktop
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed then
				return
			end
			if input.KeyCode == Enum.KeyCode.Escape and view and view:IsOpen() then
				view:Close()
			end
		end)
	)

	task.spawn(function()
		requestRemote = Registry.WaitForEvent("RequestLeaderboards", 10)
		local updatedRemote = Registry.WaitForEvent("LeaderboardsUpdated", 10)
		if updatedRemote then
			table.insert(connections, updatedRemote.OnClientEvent:Connect(onLeaderboardsUpdated))
		end
		requestRefresh(true)
	end)
end

function LeaderboardController.Cleanup()
	for boardPart, conn in boundBoards do
		if conn and typeof(conn) == "RBXScriptConnection" then
			conn:Disconnect()
		end
		boundBoards[boardPart] = nil
	end

	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)

	if unsubscribeState then
		unsubscribeState()
		unsubscribeState = nil
	end

	if quickButton then
		quickButton:Destroy()
		quickButton = nil
	end
	if view then
		view:Destroy()
		view = nil
	end
end

return table.freeze(LeaderboardController)
