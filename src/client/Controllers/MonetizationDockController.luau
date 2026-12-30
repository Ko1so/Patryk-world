--!strict
-- [DEV 3] The lobby's single OFFERS tile and its panel (Order = 72): Robux shop, Heist Pass, Forever
-- Pack, Exclusive, Starter Pack, Gift, Invite and the event admin panel. Also the private-server
-- notice and the plaza stations. Hidden during runs and the tutorial (LobbyDock).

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
local LobbyDock = require(UIFolder:WaitForChild("LobbyDock") :: ModuleScript)
local LobbyShopAndPlotUI = require(UIFolder:WaitForChild("LobbyShopAndPlotUI") :: ModuleScript)
local MonetizationUi = require(UIFolder:WaitForChild("MonetizationUi") :: ModuleScript)
local OverclockBreederUI = require(UIFolder:WaitForChild("OverclockBreederUI") :: ModuleScript)
local OverclockEnchantUI = require(UIFolder:WaitForChild("OverclockEnchantUI") :: ModuleScript)
local SeasonPassView = require(UIFolder:WaitForChild("SeasonPassView") :: ModuleScript)
local StarterPackView = require(UIFolder:WaitForChild("StarterPackView") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(UIFolder:WaitForChild("UiKit") :: ModuleScript)
local WindowKit = require(UIFolder:WaitForChild("WindowKit") :: ModuleScript)
local StationPromptController =
	require(script.Parent:WaitForChild("StationPromptController") :: ModuleScript)

local PRIVATE_SERVER_TEXT = "4+ player public servers: +100% PvP Luck & 5x Prismatic!"
local OFFER_MIN_WIDTH = 290
local OFFER_HEIGHT = 98
local OFFER_GAP = 14
local CONFIRM_SECONDS = 3
local PUBLIC_REMINDER_SECONDS = 15

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local adminModal: MonetizationUi.Modal? = nil
local offersWindow: WindowKit.Window? = nil

local MonetizationDockController = {
	Order = 72,
}

function MonetizationDockController.OpenOffers()
	if offersWindow then
		offersWindow.SetOpen(true)
	end
end

type Offer = {
	Text: string,
	Detail: string,
	Icon: string,
	Tone: Theme.ToneName,
	OnActivated: () -> (),
	-- The offers panel closes first; true keeps it open behind a Roblox prompt
	KeepOpen: boolean?,
}

type OfferCard = { Instance: TextButton, Badge: UiKit.Badge }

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
		264,
		"Bolt"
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

local function buildOfferCard(parent: Instance, offer: Offer, order: number): OfferCard
	local button = UiKit.Button(parent, {
		Name = "Offer",
		Tone = offer.Tone,
		Size = UDim2.fromScale(1, 1),
		Order = order,
		Radius = 16,
		OnActivated = offer.OnActivated,
	})
	local card = button.Instance
	Theme.CreateIcon(
		card,
		offer.Icon,
		UDim2.fromOffset(82, 82),
		UDim2.new(0, 6, 0.5, -4),
		Vector2.new(0, 0.5),
		6
	)
	UiKit.Text(card, {
		Text = offer.Text,
		Size = UDim2.new(1, -106, 0, 34),
		Position = UDim2.fromOffset(94, 13),
		AlignX = Enum.TextXAlignment.Left,
		Max = 23,
		ZIndex = 7,
	})
	UiKit.Text(card, {
		Text = offer.Detail,
		Size = UDim2.new(1, -106, 0, 34),
		Position = UDim2.fromOffset(94, 47),
		AlignX = Enum.TextXAlignment.Left,
		AlignY = Enum.TextYAlignment.Top,
		Max = 14,
		Outline = 1.8,
		ZIndex = 7,
	})
	return { Instance = card, Badge = UiKit.Badge(card, UDim2.new(1, -10, 0, 6)) }
end

local function buildOffers()
	local window = WindowKit.Create({
		Name = "PupuOffersGui",
		Title = "OFFERS",
		Icon = "Sale",
		Tone = "Gold",
		Size = Vector2.new(720, 520),
	})
	offersWindow = window
	janitor:Add(window.Gui)
	local scroll = UiKit.Scroll(window.Content, UDim2.fromScale(1, 1))
	UiKit.List(scroll, OFFER_GAP)
	local grid = UiKit.Grid(scroll, OFFER_MIN_WIDTH, OFFER_HEIGHT, OFFER_GAP)

	local count = 0
	local function addOffer(offer: Offer): OfferCard
		count += 1
		local open = offer.OnActivated
		offer.OnActivated = function()
			if not offer.KeepOpen then
				window.SetOpen(false)
			end
			open()
		end
		return buildOfferCard(grid, offer, count)
	end

	local starter = addOffer({
		Text = "STARTER PACK",
		Detail = "Brainrot egg, Festive egg, $2,500 and 15 min of 2x heat",
		Icon = "Gift",
		Tone = "Gold",
		OnActivated = StarterPackView.Open,
	})
	starter.Badge.Set("1X", "Lime")
	addOffer({
		Text = "ROBUX SHOP",
		Detail = "Passes, boosts and cash",
		Icon = "Cart",
		Tone = "Lime",
		OnActivated = function()
			LobbyShopAndPlotUI.OpenTab("Robux")
		end,
	})
	local pass = addOffer({
		Text = "HEIST PASS",
		Detail = "Free and golden rewards every level",
		Icon = "Ticket",
		Tone = "Purple",
		OnActivated = SeasonPassView.Open,
	})
	local pack = addOffer({
		Text = "FOREVER PACK",
		Detail = "The deals never end, some are free",
		Icon = "Box",
		Tone = "Orange",
		OnActivated = ForeverPackView.Open,
	})
	addOffer({
		Text = "EXCLUSIVE PETS",
		Detail = "Pets that no egg on the track gives",
		Icon = "Crown",
		Tone = "Pink",
		OnActivated = ExclusiveShopView.Open,
	})
	addOffer({
		Text = "SEND A GIFT",
		Detail = "Buy something for a friend",
		Icon = "Heart",
		Tone = "Red",
		OnActivated = function()
			GiftingView.Open(nil)
		end,
	})
	local friends = addOffer({
		Text = "INVITE FRIENDS",
		Detail = "+10% luck for each friend in your server",
		Icon = "Friends",
		Tone = "Cyan",
		KeepOpen = true,
		OnActivated = promptInvite,
	})
	local admin = addOffer({
		Text = "EVENT ADMIN",
		Detail = "Start an event on this server",
		Icon = "Bolt",
		Tone = "Grey",
		OnActivated = openAdmin,
	})

	local tile = LobbyDock.AddTile({
		Side = "Right",
		Name = "OffersBtn",
		Label = "Offers",
		Icon = "Sale",
		Tone = "Gold",
		Order = 3,
		HideInTutorial = true,
		OnActivated = window.Toggle,
	})

	local function refresh()
		local percent = localPlayer:GetAttribute("FriendBoostPercent")
		local boost = if typeof(percent) == "number" then percent else 0
		friends.Badge.Set(if boost > 0 then string.format("+%d%%", boost) else nil, "Lime")
		local readyCount = localPlayer:GetAttribute("SeasonPassReadyCount")
		local ready = if typeof(readyCount) == "number" then readyCount else 0
		pass.Badge.Set(if ready > 0 then tostring(ready) else nil)
		local freePack = localPlayer:GetAttribute("ForeverPackFreeReady") == true
		pack.Badge.Set(if freePack then "FREE" else nil, "Lime")
		local restricted = localPlayer:GetAttribute("PaidRandomItemsChecked") == true
			and localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false
		admin.Instance.Visible = localPlayer:GetAttribute("IsEventAdmin") == true
		starter.Instance.Visible = localPlayer:GetAttribute("StarterPackOwned") ~= true
			and not restricted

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
			"PaidRandomItemsRestricted",
			"PaidRandomItemsChecked",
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

function MonetizationDockController.Init()
	buildOffers()
	buildPrivateServerPill()
end

function MonetizationDockController.Start()
	StationPromptController.Bind("ForeverPackStand", ForeverPackView.Open)
	StationPromptController.Bind("RestockShopStation", function()
		LobbyShopAndPlotUI.OpenTab("Restock")
	end)
	StationPromptController.Bind("RebirthPedestal", OverclockBreederUI.Open)
	StationPromptController.Bind("EnchantMachine", OverclockEnchantUI.Open)
end

function MonetizationDockController.Cleanup()
	janitor:Cleanup()
end

return table.freeze(MonetizationDockController)
