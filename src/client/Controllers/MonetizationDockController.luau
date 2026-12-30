--!strict
-- [DEV 3] Right-side lobby dock (Order = 72): Heist Pass, Forever Pack, Exclusive, Gift, the green
-- friend-boost badge with invite, the private-server notice, and the event admin panel.
-- Hidden during runs and the tutorial.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local UIFolder = script.Parent.Parent:WaitForChild("UI")
local ExclusiveShopView = require(UIFolder:WaitForChild("ExclusiveShopView") :: ModuleScript)
local ForeverPackView = require(UIFolder:WaitForChild("ForeverPackView") :: ModuleScript)
local GiftingView = require(UIFolder:WaitForChild("GiftingView") :: ModuleScript)
local LobbyShopAndPlotUI = require(UIFolder:WaitForChild("LobbyShopAndPlotUI") :: ModuleScript)
local MonetizationUi = require(UIFolder:WaitForChild("MonetizationUi") :: ModuleScript)
local OverclockBreederUI = require(UIFolder:WaitForChild("OverclockBreederUI") :: ModuleScript)
local OverclockEnchantUI = require(UIFolder:WaitForChild("OverclockEnchantUI") :: ModuleScript)
local SeasonPassView = require(UIFolder:WaitForChild("SeasonPassView") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)

local PRIVATE_SERVER_TEXT = "Join a Public Server (4+ players) for +100% PvP Luck & 5x Prismatic!"
local DOCK_CELL_WIDTH = 150
local COMPACT_CELL_WIDTH = 62
local DOCK_CELL_HEIGHT = 52 -- smallest comfortable touch target
local DOCK_GAP = 8
local DOCK_BUTTON_COUNT = 6
local DOCK_EDGE = 12
local COLUMN_TOP_SCALE = 0.2
local COMPACT_TOP = 76
-- FlowParkourHudView keeps DASH and SLIDE in the bottom-right corner: 102 px wide, 18 px from the
-- edge. DASH is the upper one: its bottom edge is 176 px above the screen bottom and it is 58 px tall.
local ACTION_BUTTONS_TOP = 176 + 58 + DOCK_GAP
local ACTION_BUTTONS_WIDTH = 18 + 102 + DOCK_GAP
local CONFIRM_SECONDS = 3
local PUBLIC_REMINDER_SECONDS = 15

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local gui: ScreenGui? = nil
local dockTexts: { { Label: TextLabel, Text: string, CompactText: string } } = {}
local fitDock: () -> () = function() end
local adminModal: MonetizationUi.Modal? = nil

local MonetizationDockController = {
	Order = 72,
}

local function addBadge(button: TextButton, text: string): TextLabel
	local badge = MonetizationUi.Label(button, {
		Text = text,
		Size = UDim2.fromOffset(28, 22),
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromOffset(-10, -8),
		TextSize = 15,
		ZIndex = 10,
	})
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = Theme.Palette.RedTop
	badge.Visible = false
	Theme.AddCorner(badge, 8)
	return badge
end

local function promptInvite()
	task.spawn(function()
		local ok, canInvite = pcall(function()
			return SocialService:CanSendGameInviteAsync(localPlayer)
		end)
		if ok and canInvite then
			pcall(function()
				SocialService:PromptGameInvite(localPlayer)
			end)
		end
	end)
end

local function refreshVisibility()
	if gui then
		gui.Enabled = localPlayer:GetAttribute("InRunZone") ~= true
			and localPlayer:GetAttribute("IsInFTUE") ~= true
	end
end

local function buildAdminModal(): MonetizationUi.Modal
	local modal = MonetizationUi.CreateModal(
		"PupuEventAdminGui",
		"EVENT ADMIN",
		Vector2.new(440, 370),
		"Red",
		32,
		264
	)
	janitor:Add(modal.Gui)
	local actions = {
		{ Id = "MegaMeteor", Text = "MEGA METEOR SHOWER (10m)" },
		{ Id = "PhonkFever", Text = "MEGA PHONK FEVER (10m)" },
		{ Id = "ServerLuck", Text = "2x SERVER LUCK (15m)" },
		{ Id = "EventEgg", Text = "FREE EVENT EGG FOR ALL" },
	}
	for index, action in actions do
		local confirmUntil = 0
		local button, label = MonetizationUi.Button(modal.Body, {
			Text = action.Text,
			Tone = "Gold",
			Size = UDim2.new(1, 0, 0, 56),
			Position = UDim2.fromOffset(0, (index - 1) * 68),
		})
		button.Activated:Connect(function()
			if os.clock() < confirmUntil then
				confirmUntil = 0
				label.Text = action.Text
				Remotes.GetEvent(Remotes.EventNames.RequestEventAdminAction):FireServer(action.Id)
				return
			end
			confirmUntil = os.clock() + CONFIRM_SECONDS
			label.Text = "CLICK AGAIN TO CONFIRM"
			task.delay(CONFIRM_SECONDS, function()
				if os.clock() >= confirmUntil then
					label.Text = action.Text
				end
			end)
		end)
	end
	return modal
end

local function buildDock(parent: ScreenGui)
	local dock = Instance.new("Frame")
	dock.Name = "MonetizationDock"
	dock.AnchorPoint = Vector2.new(1, 0)
	dock.BackgroundTransparency = 1
	dock.Parent = parent
	local grid = Instance.new("UIGridLayout")
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Right
	grid.StartCorner = Enum.StartCorner.TopRight
	grid.CellPadding = UDim2.fromOffset(DOCK_GAP, DOCK_GAP)
	grid.Parent = dock

	local function dockButton(
		text: string,
		compactText: string,
		tone: MonetizationUi.ButtonTone,
		order: number,
		onActivated: () -> ()
	): TextButton
		local button, label = MonetizationUi.Button(dock, {
			Text = text,
			Tone = tone,
			Size = UDim2.fromOffset(DOCK_CELL_HEIGHT, DOCK_CELL_HEIGHT),
			LayoutOrder = order,
			OnActivated = onActivated,
		})
		table.insert(dockTexts, { Label = label, Text = text, CompactText = compactText })
		return button
	end

	local passBadge =
		addBadge(dockButton("HEIST PASS", "HEIST PASS", "Purple", 1, SeasonPassView.Open), "!")
	local packBadge =
		addBadge(dockButton("FOREVER PACK", "FREE PACK", "Gold", 2, ForeverPackView.Open), "!")
	dockButton("EXCLUSIVE PETS", "PETS", "Pink", 3, ExclusiveShopView.Open)
	dockButton("🎁 GIFT", "🎁 GIFT", "Cyan", 4, function()
		GiftingView.Open(nil)
	end)
	local friendBadge = addBadge(
		dockButton("INVITE FRIENDS (+10% LUCK!)", "INVITE +10%", "Lime", 5, promptInvite),
		"+0%"
	)
	friendBadge.Size = UDim2.fromOffset(48, 22)
	friendBadge.BackgroundColor3 = Theme.Palette.LimeBottom
	local adminButton = dockButton("EVENT ADMIN", "ADMIN", "Red", 6, function()
		if not adminModal then
			adminModal = buildAdminModal()
		end
		if adminModal then
			adminModal.SetOpen(true)
		end
	end)

	-- One column when it fits above DASH, otherwise three narrow columns. On phones even those reach
	-- DASH, so the block moves to the left of it.
	fitDock = function()
		local height = parent.AbsoluteSize.Y
		local freeBottom = height - ACTION_BUTTONS_TOP
		local columnHeight = DOCK_BUTTON_COUNT * (DOCK_CELL_HEIGHT + DOCK_GAP) - DOCK_GAP
		local compact = height * COLUMN_TOP_SCALE + columnHeight > freeBottom
		local columns = if compact then 3 else 1
		local rows = math.ceil(DOCK_BUTTON_COUNT / columns)
		local width = if compact then COMPACT_CELL_WIDTH else DOCK_CELL_WIDTH
		local dockHeight = rows * (DOCK_CELL_HEIGHT + DOCK_GAP) - DOCK_GAP
		grid.CellSize = UDim2.fromOffset(width, DOCK_CELL_HEIGHT)
		grid.FillDirectionMaxCells = columns
		dock.Size = UDim2.fromOffset(columns * (width + DOCK_GAP) - DOCK_GAP, dockHeight)
		if compact then
			local besideActions = COMPACT_TOP + dockHeight > freeBottom
			dock.Position = UDim2.new(
				1,
				if besideActions then -ACTION_BUTTONS_WIDTH else -DOCK_EDGE,
				0,
				COMPACT_TOP
			)
		else
			dock.Position = UDim2.new(1, -DOCK_EDGE, COLUMN_TOP_SCALE, 0)
		end
		for _, entry in dockTexts do
			entry.Label.Text = if compact then entry.CompactText else entry.Text
		end
	end

	local function refresh()
		local percent = localPlayer:GetAttribute("FriendBoostPercent")
		friendBadge.Visible = typeof(percent) == "number" and percent > 0
		friendBadge.Text =
			string.format("+%d%%", if typeof(percent) == "number" then percent else 0)
		local ready = localPlayer:GetAttribute("SeasonPassReadyCount")
		passBadge.Visible = typeof(ready) == "number" and ready > 0
		passBadge.Text = tostring(ready)
		packBadge.Visible = localPlayer:GetAttribute("ForeverPackFreeReady") == true
		adminButton.Visible = localPlayer:GetAttribute("IsEventAdmin") == true
	end
	for _, attribute in
		{ "FriendBoostPercent", "SeasonPassReadyCount", "ForeverPackFreeReady", "IsEventAdmin" }
	do
		janitor:Add(localPlayer:GetAttributeChangedSignal(attribute):Connect(refresh))
	end
	refresh()
end

local function buildPrivateServerBar(parent: ScreenGui)
	local bar = MonetizationUi.Card(parent, UDim2.fromOffset(430, 28), Theme.Palette.CyanTop)
	bar.Name = "PrivateServerInfoBar"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 42)
	MonetizationUi.Label(bar, {
		Text = PRIVATE_SERVER_TEXT,
		Size = UDim2.new(1, -16, 1, -8),
		Position = UDim2.fromOffset(8, 4),
		Outline = 1.6,
	})
	-- Stays up on private servers; on a small public server it is only a short reminder.
	local showToken = 0
	local function refresh()
		showToken += 1
		local token = showToken
		bar.Visible = Workspace:GetAttribute("PublicServerBonusesUnlocked") == false
		if bar.Visible and Workspace:GetAttribute("IsPrivateServer") ~= true then
			task.delay(PUBLIC_REMINDER_SECONDS, function()
				if token == showToken then
					bar.Visible = false
				end
			end)
		end
	end
	janitor:Add(Workspace:GetAttributeChangedSignal("PublicServerBonusesUnlocked"):Connect(refresh))
	refresh()
end

local function bindStation(tag: string, open: () -> ())
	local function bind(station: Instance)
		local prompt = station:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt then
			janitor:Add(prompt.Triggered:Connect(function()
				open()
			end))
		end
	end
	for _, station in CollectionService:GetTagged(tag) do
		bind(station)
	end
	janitor:Add(CollectionService:GetInstanceAddedSignal(tag):Connect(bind))
end

function MonetizationDockController.Init()
	local created = Instance.new("ScreenGui")
	created.Name = "PupuMonetizationDock"
	created.ResetOnSpawn = false
	created.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	created.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	created.DisplayOrder = 13
	created.Parent = localPlayer:WaitForChild("PlayerGui")
	gui = created
	janitor:Add(created)
	buildDock(created)
	buildPrivateServerBar(created)
end

function MonetizationDockController.Start()
	for _, attribute in { "InRunZone", "IsInFTUE" } do
		janitor:Add(localPlayer:GetAttributeChangedSignal(attribute):Connect(refreshVisibility))
	end
	refreshVisibility()
	fitDock()
	if gui then
		janitor:Add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitDock))
	end
	bindStation("ForeverPackStand", ForeverPackView.Open)
	bindStation("RestockShopStation", function()
		LobbyShopAndPlotUI.OpenTab("Restock")
	end)
	bindStation("RebirthPedestal", OverclockBreederUI.Open)
	bindStation("EnchantMachine", OverclockEnchantUI.Open)
end

function MonetizationDockController.Cleanup()
	janitor:Cleanup()
end

return table.freeze(MonetizationDockController)
