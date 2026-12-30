--!strict
-- [DEV 3] The lobby's single OFFERS tile and its panel (Order = 72): Robux shop, Heist Pass, Forever
-- Pack, Exclusive, Starter Pack, Gift, Invite and the event admin panel. Also the private-server
-- notice and the plaza stations. Hidden during runs and the tutorial (LobbyDock).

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
local HudMode = require(UIFolder:WaitForChild("HudMode") :: ModuleScript)
local LobbyDock = require(UIFolder:WaitForChild("LobbyDock") :: ModuleScript)
local LobbyShopAndPlotUI = require(UIFolder:WaitForChild("LobbyShopAndPlotUI") :: ModuleScript)
local MonetizationUi = require(UIFolder:WaitForChild("MonetizationUi") :: ModuleScript)
local SeasonPassView = require(UIFolder:WaitForChild("SeasonPassView") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)

local PRIVATE_SERVER_TEXT = "4+ player public servers: +100% PvP Luck & 5x Prismatic!"
local OFFER_COLUMNS = 2
local OFFER_ROW_HEIGHT = 64
local OFFER_GAP = 10
local MAX_OFFER_COUNT = 8
local CONFIRM_SECONDS = 3
local PUBLIC_REMINDER_SECONDS = 15

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local offersModal: MonetizationUi.Modal? = nil
local adminModal: MonetizationUi.Modal? = nil

local MonetizationDockController = {
	Order = 72,
}

type Offer = {
	Text: string,
	Tone: MonetizationUi.ButtonTone,
	OnActivated: () -> (),
	-- The offers panel closes first; false keeps it open behind a Roblox prompt
	KeepOpen: boolean?,
}

local function addBadge(button: TextButton): TextLabel
	local badge = MonetizationUi.Label(button, {
		Text = "",
		Size = UDim2.fromOffset(52, 22),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 4, 0, -6),
		TextSize = 14,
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

local function openAdmin()
	if not adminModal then
		adminModal = buildAdminModal()
	end
	if adminModal then
		adminModal.SetOpen(true)
	end
end

local function buildOffers()
	local rows = math.ceil(MAX_OFFER_COUNT / OFFER_COLUMNS)
	local modal = MonetizationUi.CreateModal(
		"PupuOffersGui",
		"OFFERS",
		Vector2.new(560, 390),
		"Gold",
		30,
		rows * (OFFER_ROW_HEIGHT + OFFER_GAP) - OFFER_GAP
	)
	offersModal = modal
	janitor:Add(modal.Gui)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(1 / OFFER_COLUMNS, -OFFER_GAP / 2, 0, OFFER_ROW_HEIGHT)
	grid.CellPadding = UDim2.fromOffset(OFFER_GAP, OFFER_GAP)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = modal.Body

	local count = 0
	local function addOffer(offer: Offer): (TextButton, TextLabel)
		count += 1
		local button = MonetizationUi.Button(modal.Body, {
			Text = offer.Text,
			Tone = offer.Tone,
			Size = UDim2.new(),
			LayoutOrder = count,
			OnActivated = function()
				if not offer.KeepOpen then
					modal.SetOpen(false)
				end
				offer.OnActivated()
			end,
		})
		return button, addBadge(button)
	end

	local starterButton, starterBadge = addOffer({
		Text = "STARTER PACK",
		Tone = "Gold",
		KeepOpen = true,
		OnActivated = function()
			Remotes.GetEvent(Remotes.EventNames.RequestPromptDevProduct):FireServer("StarterPack99")
		end,
	})
	starterBadge.Text = "-75%"
	starterBadge.Visible = true
	addOffer({
		Text = "ROBUX SHOP",
		Tone = "Lime",
		OnActivated = function()
			LobbyShopAndPlotUI.OpenTab("Robux")
		end,
	})
	local _, passBadge =
		addOffer({ Text = "HEIST PASS", Tone = "Purple", OnActivated = SeasonPassView.Open })
	local _, packBadge =
		addOffer({ Text = "FOREVER PACK", Tone = "Gold", OnActivated = ForeverPackView.Open })
	packBadge.Text = "FREE"
	packBadge.BackgroundColor3 = Theme.Palette.LimeBottom
	addOffer({ Text = "EXCLUSIVE PETS", Tone = "Pink", OnActivated = ExclusiveShopView.Open })
	addOffer({
		Text = "SEND A GIFT",
		Tone = "Cyan",
		OnActivated = function()
			GiftingView.Open(nil)
		end,
	})
	local _, friendBadge = addOffer({
		Text = "INVITE (+10% LUCK)",
		Tone = "Lime",
		KeepOpen = true,
		OnActivated = promptInvite,
	})
	friendBadge.BackgroundColor3 = Theme.Palette.LimeBottom
	local adminButton = addOffer({ Text = "EVENT ADMIN", Tone = "Red", OnActivated = openAdmin })

	local tile = LobbyDock.AddTile({
		Side = "Right",
		Name = "OffersBtn",
		Label = "Offers",
		Icon = Theme.Assets.RobuxTag,
		TopColor = Theme.Palette.GoldTop,
		BottomColor = Theme.Palette.GoldBottom,
		Order = 1,
		HideInTutorial = true,
		OnActivated = function()
			modal.SetOpen(not modal.IsOpen())
		end,
	})

	local function refresh()
		local percent = localPlayer:GetAttribute("FriendBoostPercent")
		local boost = if typeof(percent) == "number" then percent else 0
		friendBadge.Visible = boost > 0
		friendBadge.Text = string.format("+%d%%", boost)
		local readyCount = localPlayer:GetAttribute("SeasonPassReadyCount")
		local ready = if typeof(readyCount) == "number" then readyCount else 0
		passBadge.Visible = ready > 0
		passBadge.Text = tostring(ready)
		local freePack = localPlayer:GetAttribute("ForeverPackFreeReady") == true
		packBadge.Visible = freePack
		adminButton.Visible = localPlayer:GetAttribute("IsEventAdmin") == true
		starterButton.Visible = localPlayer:GetAttribute("StarterPackOwned") ~= true

		-- The tile only calls for attention when something free is waiting
		local waiting = ready + (if freePack then 1 else 0)
		tile.SetBadge(if waiting > 0 then tostring(waiting) else nil)
	end
	for _, attribute in
		{
			"FriendBoostPercent",
			"SeasonPassReadyCount",
			"ForeverPackFreeReady",
			"IsEventAdmin",
			"StarterPackOwned",
		}
	do
		janitor:Add(localPlayer:GetAttributeChangedSignal(attribute):Connect(refresh))
	end
	refresh()
end

local function buildPrivateServerPill()
	local pill, label = LobbyDock.AddPill("PrivateServerPill", 3, Theme.Palette.CyanTop)
	label.Text = PRIVATE_SERVER_TEXT
	-- Stays up on private servers; on a small public server it is only a short reminder.
	local showToken = 0
	local function refresh()
		showToken += 1
		local token = showToken
		pill.Visible = Workspace:GetAttribute("PublicServerBonusesUnlocked") == false
		if pill.Visible and Workspace:GetAttribute("IsPrivateServer") ~= true then
			task.delay(PUBLIC_REMINDER_SECONDS, function()
				if token == showToken then
					pill.Visible = false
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
	buildOffers()
	buildPrivateServerPill()
	janitor:Add(HudMode.Observe(function(mode)
		if mode ~= "Lobby" and offersModal then
			offersModal.SetOpen(false)
		end
	end))
end

function MonetizationDockController.Start()
	bindStation("ForeverPackStand", ForeverPackView.Open)
	bindStation("RestockShopStation", function()
		LobbyShopAndPlotUI.OpenTab("Restock")
	end)
	bindStation("RebirthPedestal", function()
		LobbyShopAndPlotUI.OpenTab("Level")
	end)
	bindStation("EnchantMachine", function()
		LobbyShopAndPlotUI.OpenTab("Pets")
	end)
end

function MonetizationDockController.Cleanup()
	janitor:Cleanup()
end

return table.freeze(MonetizationDockController)
