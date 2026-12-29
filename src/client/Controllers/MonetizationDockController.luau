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
local MonetizationUi = require(UIFolder:WaitForChild("MonetizationUi") :: ModuleScript)
local SeasonPassView = require(UIFolder:WaitForChild("SeasonPassView") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)

local PRIVATE_SERVER_TEXT = "Join a Public Server (4+ players) for +100% PvP Luck & 5x Prismatic!"
local DOCK_DESIGN_HEIGHT = 330
local CONFIRM_SECONDS = 3
local PUBLIC_REMINDER_SECONDS = 15

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local gui: ScreenGui? = nil
local dockScale: UIScale? = nil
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
		32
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
	dock.AnchorPoint = Vector2.new(1, 0.5)
	dock.Position = UDim2.new(1, -12, 0.42, 0)
	dock.Size = UDim2.fromOffset(150, DOCK_DESIGN_HEIGHT)
	dock.BackgroundTransparency = 1
	dock.Parent = parent
	local scale = Instance.new("UIScale")
	scale.Parent = dock
	dockScale = scale
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Parent = dock

	local function dockButton(
		text: string,
		tone: MonetizationUi.ButtonTone,
		order: number,
		onActivated: () -> ()
	): TextButton
		return (
			MonetizationUi.Button(dock, {
				Text = text,
				Tone = tone,
				Size = UDim2.new(1, 0, 0, 40),
				LayoutOrder = order,
				OnActivated = onActivated,
			})
		)
	end

	local passBadge = addBadge(dockButton("HEIST PASS", "Purple", 1, SeasonPassView.Open), "!")
	local packBadge = addBadge(dockButton("FOREVER PACK", "Gold", 2, ForeverPackView.Open), "!")
	dockButton("EXCLUSIVE", "Pink", 3, ExclusiveShopView.Open)
	dockButton("🎁 GIFT", "Cyan", 4, function()
		GiftingView.Open(nil)
	end)

	-- Friend boost badge with a big invite button
	local friendCard = MonetizationUi.Card(dock, UDim2.new(1, 0, 0, 84), Theme.Palette.LimeTop)
	friendCard.LayoutOrder = 5
	local friendLabel = MonetizationUi.Label(friendCard, {
		Text = "",
		Size = UDim2.new(1, -12, 0, 24),
		Position = UDim2.fromOffset(6, 5),
		Color = Theme.Palette.LimeTop,
	})
	MonetizationUi.Button(friendCard, {
		Text = "INVITE FRIENDS (+10% LUCK!)",
		Tone = "Lime",
		Size = UDim2.new(1, -12, 0, 44),
		Position = UDim2.fromOffset(6, 34),
		OnActivated = promptInvite,
	})

	local adminButton = dockButton("EVENT ADMIN", "Red", 6, function()
		if not adminModal then
			adminModal = buildAdminModal()
		end
		if adminModal then
			adminModal.SetOpen(true)
		end
	end)

	local function refresh()
		local percent = localPlayer:GetAttribute("FriendBoostPercent")
		friendLabel.Text = if typeof(percent) == "number" and percent > 0
			then string.format("FRIENDS: +%d%% CASH & LUCK", percent)
			else "NO FRIENDS HERE YET"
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

local function fitDock()
	local camera = Workspace.CurrentCamera
	if dockScale and camera then
		-- Leaves room for the touch jump button on short phone screens
		dockScale.Scale = math.clamp(camera.ViewportSize.Y * 0.56 / DOCK_DESIGN_HEIGHT, 0.55, 1)
	end
end

local function bindForeverPackStand(stand: Instance)
	local prompt = stand:FindFirstChild("ForeverPackPrompt", true)
	if prompt and prompt:IsA("ProximityPrompt") then
		janitor:Add(prompt.Triggered:Connect(ForeverPackView.Open))
	end
end

function MonetizationDockController.Init()
	local created = Instance.new("ScreenGui")
	created.Name = "PupuMonetizationDock"
	created.ResetOnSpawn = false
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
	local camera = Workspace.CurrentCamera
	if camera then
		janitor:Add(camera:GetPropertyChangedSignal("ViewportSize"):Connect(fitDock))
	end
	for _, stand in CollectionService:GetTagged("ForeverPackStand") do
		bindForeverPackStand(stand)
	end
	janitor:Add(
		CollectionService:GetInstanceAddedSignal("ForeverPackStand"):Connect(bindForeverPackStand)
	)
end

function MonetizationDockController.Cleanup()
	janitor:Cleanup()
end

return table.freeze(MonetizationDockController)
