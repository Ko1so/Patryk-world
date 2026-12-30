--!strict
-- M19-08: dedicated Server Boost Totem window (Order = 66.5).
-- Explains 2x Server Luck and 2x Server Cash clearly before checkout:
--   * Shows live remaining time, who sponsored each boost, and that buying again adds +15 min
--   * Shows honest per-player luck preview from the player's last SkyLaunchApproved UpgradeChance
--   * Reminds non-auto-collect players that the 8m plot chest fills 2x faster during 2x Cash
--   * Uses LivePrice for real regional Robux prices and live-server COMING SOON handling

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local HubState = require(script.Parent:WaitForChild("Hub"):WaitForChild("HubState") :: ModuleScript)
local GiftingView = require(script.Parent:WaitForChild("GiftingView") :: ModuleScript)
local LivePrice = require(script.Parent:WaitForChild("LivePrice") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local Toasts = require(script.Parent:WaitForChild("Toasts") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)
local WindowKit = require(script.Parent:WaitForChild("WindowKit") :: ModuleScript)

type BoostCardUi = {
	Header: Frame,
	Icon: ImageLabel,
	Rays: ImageLabel,
	TitleLabel: TextLabel,
	StatusLabel: TextLabel,
	Well: Frame,
	DetailLabel: TextLabel,
	Button: UiKit.Button,
}

local LUCK_ID = "ServerLuck2x15m"
local CASH_ID = "ServerCash2x15m"
local MAX_UPGRADE_CHANCE = 0.92
local CARD_GAP = 14
local FOOTER_HEIGHT = 64
local COMPACT_FOOTER_HEIGHT = 56
local HEADER_HEIGHT = 72
local COMPACT_HEADER_HEIGHT = 54
local BUY_HEIGHT = 56
local COMPACT_BUY_HEIGHT = 52
local COMPACT_BELOW = 340

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local window: WindowKit.Window? = nil
local luckCard: BoostCardUi? = nil
local cashCard: BoostCardUi? = nil

-- Tracked from SkyLaunchApproved so the luck card can show an honest personal preview
local lastLaunchUpgradeChance: number? = nil
local lastLaunchHadServerLuck = false

local ServerBoostView = {
	Order = 66.5,
}

local function readAttrNumber(inst: Instance, name: string): number
	local value = inst:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function readAttrString(inst: Instance, name: string): string
	local value = inst:GetAttribute(name)
	return if typeof(value) == "string" then value else ""
end

local function isLuckRestricted(): boolean
	return localPlayer:GetAttribute("PaidRandomItemsChecked") == true
		and localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false
end

local function isRegionChecking(): boolean
	return localPlayer:GetAttribute("PaidRandomItemsChecked") ~= true
end

local function buildLuckDetail(luckLeft: number): string
	local base = "2x Egg Luck for everyone here for 15 min. Buying again adds +15 min."
	local chance = lastLaunchUpgradeChance
	if chance == nil or chance <= 0 then
		return base
	end
	if luckLeft > 0 or lastLaunchHadServerLuck then
		if chance >= MAX_UPGRADE_CHANCE - 0.005 then
			return "Already at the 92% upgrade cap with active luck. Adding +15m keeps it going for everyone!"
		end
		return string.format(
			"Your last jump had %d%% upgrade odds (max 92%%). Buying again adds +15 min!",
			math.round(chance * 100)
		)
	end
	if chance >= MAX_UPGRADE_CHANCE - 0.005 then
		return "Your last jump was already at the 92% cap — this boost still helps everyone else here!"
	end
	local boosted = math.min(MAX_UPGRADE_CHANCE, chance * 2)
	return string.format(
		"Your last jump: %d%% -> %d%% upgrade odds (max 92%%). Helps everyone for 15 min!",
		math.round(chance * 100),
		math.round(boosted * 100)
	)
end

local function buildCashDetail(): string
	if HubState.OwnsPass("InstantHatch") then
		return "Doubles pet Cash/s for everyone here for 15 min. Buying again adds +15 min!"
	end
	return "Doubles pet Cash/s for everyone here for 15 min (+15m stack). Collect often: your chest fills 2x faster!"
end

local function refreshCardButton(
	button: UiKit.Button,
	productId: string,
	isRunning: boolean,
	isRandomItem: boolean,
	activeTone: Theme.ToneName
)
	if localPlayer:GetAttribute("PurchasesUnavailable") == true then
		button.SetText("REJOIN TO BUY")
		button.SetTone("Grey")
		return
	end
	if not LivePrice.IsAvailable(productId) then
		button.SetText("COMING SOON")
		button.SetTone("Grey")
		return
	end
	if isRandomItem and isRegionChecking() then
		button.SetText("CHECKING...")
		button.SetTone("Grey")
		return
	end
	if isRandomItem and isLuckRestricted() then
		button.SetText("UNAVAILABLE")
		button.SetTone("Grey")
		return
	end
	local prefix = if isRunning then "ADD +15m" else "GIFT"
	LivePrice.Show(button, productId, activeTone, prefix)
end

local function refresh()
	if not window or not window.IsOpen() then
		return
	end
	local now = HubState.GetServerTime()
	local luckLeft = math.max(0, readAttrNumber(Workspace, "ServerLuckBoostUntil") - now)
	local cashLeft = math.max(0, readAttrNumber(Workspace, "ServerCashBoostUntil") - now)
	local luckSponsor = readAttrString(Workspace, "ServerLuckSponsor")
	local cashSponsor = readAttrString(Workspace, "ServerCashSponsor")

	if luckCard then
		if luckLeft > 0 then
			local by = if #luckSponsor > 0 then " · by " .. luckSponsor else ""
			luckCard.StatusLabel.Text = "ACTIVE  " .. UiKit.FormatTime(luckLeft) .. by
			luckCard.StatusLabel.TextColor3 = Theme.Tones.Lime.Top
		else
			luckCard.StatusLabel.Text = "NOT ACTIVE — WHOLE SERVER (15m)"
			luckCard.StatusLabel.TextColor3 = Theme.Palette.TextSoft
		end
		luckCard.DetailLabel.Text = buildLuckDetail(luckLeft)
		refreshCardButton(luckCard.Button, LUCK_ID, luckLeft > 0, true, "Lime")
	end

	if cashCard then
		if cashLeft > 0 then
			local by = if #cashSponsor > 0 then " · by " .. cashSponsor else ""
			cashCard.StatusLabel.Text = "ACTIVE  " .. UiKit.FormatTime(cashLeft) .. by
			cashCard.StatusLabel.TextColor3 = Theme.Palette.TextGold
		else
			cashCard.StatusLabel.Text = "NOT ACTIVE — WHOLE SERVER (15m)"
			cashCard.StatusLabel.TextColor3 = Theme.Palette.TextSoft
		end
		cashCard.DetailLabel.Text = buildCashDetail()
		refreshCardButton(cashCard.Button, CASH_ID, cashLeft > 0, false, "Gold")
	end
end

local function onBuyBoost(productId: string, isRandomItem: boolean)
	if localPlayer:GetAttribute("PurchasesUnavailable") == true then
		Toasts.Error("Your save did not load, so purchases are off. Please rejoin!")
		return
	end
	if not LivePrice.IsAvailable(productId) then
		Toasts.Error("Coming soon!")
		return
	end
	if isRandomItem and isLuckRestricted() then
		Toasts.Error("2x Server Luck is unavailable in your region. Try 2x Server Cash!")
		return
	end
	LivePrice.Buy(productId)
end

local function buildBoostCard(
	parent: Frame,
	sideIndex: number,
	title: string,
	icon: string,
	accent: Color3,
	tone: Theme.ToneName,
	productId: string,
	isRandomItem: boolean
): BoostCardUi
	local card = UiKit.Card(
		parent,
		UDim2.new(0.5, -CARD_GAP * 0.5, 1, -8),
		UDim2.new(sideIndex * 0.5, if sideIndex == 0 then 0 else CARD_GAP * 0.5, 0, 4),
		accent
	)
	card.Name = if sideIndex == 0 then "LuckCard" else "CashCard"
	local gradient = card:FindFirstChildOfClass("UIGradient") :: UIGradient
	gradient.Color = ColorSequence.new(
		accent:Lerp(Theme.Palette.WindowBottom, 0.24),
		accent:Lerp(Theme.Palette.WindowBottom, 0.78)
	)

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Position = UDim2.fromOffset(10, 8)
	header.Size = UDim2.new(1, -20, 0, HEADER_HEIGHT)
	header.BackgroundTransparency = 1
	header.ZIndex = 5
	header.Parent = card

	local rays = UiKit.Rays(header, Color3.new(1, 1, 1), 0.58, UDim2.fromOffset(108, 108))
	rays.Position = UDim2.new(0, 34, 0.5, 0)
	UiKit.Spin(rays, 16)
	local iconLabel = Theme.CreateIcon(
		header,
		icon,
		UDim2.fromOffset(62, 62),
		UDim2.new(0, 2, 0.5, 0),
		Vector2.new(0, 0.5),
		7
	)
	local titleLabel = UiKit.Text(header, {
		Name = "Title",
		Text = title,
		Size = UDim2.new(1, -72, 0.58, 0),
		Position = UDim2.fromOffset(70, 2),
		Color = Theme.Palette.TextGold,
		AlignX = Enum.TextXAlignment.Left,
		Max = 24,
		ZIndex = 7,
	})
	local statusLabel = UiKit.Text(header, {
		Name = "Status",
		Text = "",
		Size = UDim2.new(1, -72, 0.42, 0),
		Position = UDim2.new(0, 70, 0.58, 0),
		AlignX = Enum.TextXAlignment.Left,
		Max = 15,
		ZIndex = 7,
	})

	local well = UiKit.Well(
		card,
		UDim2.new(1, -20, 1, -(HEADER_HEIGHT + BUY_HEIGHT + 30)),
		UDim2.fromOffset(10, HEADER_HEIGHT + 12),
		Vector2.zero,
		12
	)
	local detailLabel = UiKit.Text(well, {
		Name = "Detail",
		Text = "",
		Size = UDim2.new(1, -14, 1, -8),
		Position = UDim2.fromOffset(7, 4),
		Body = true,
		Color = Color3.new(1, 1, 1),
		AlignX = Enum.TextXAlignment.Left,
		Max = 15,
		ZIndex = 7,
	})

	local button = UiKit.Button(card, {
		Name = "BuyButton",
		Text = "",
		Tone = tone,
		Anchor = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.new(1, -20, 0, BUY_HEIGHT),
		Max = 22,
		ZIndex = 7,
		OnActivated = function()
			onBuyBoost(productId, isRandomItem)
		end,
	})

	return {
		Header = header,
		Icon = iconLabel,
		Rays = rays,
		TitleLabel = titleLabel,
		StatusLabel = statusLabel,
		Well = well,
		DetailLabel = detailLabel,
		Button = button,
	}
end

function ServerBoostView.Open()
	if window then
		window.SetOpen(true)
	end
end

function ServerBoostView.Close()
	if window then
		window.SetOpen(false)
	end
end

function ServerBoostView.Init()
	local created = WindowKit.Create({
		Name = "PupuServerBoostGui",
		Title = "SERVER BOOSTS",
		Icon = "Bolt",
		Tone = "Cyan",
		Size = Vector2.new(780, 470),
	})
	window = created
	janitor:Add(created.Gui)

	local section = UiKit.Section(
		created.Content,
		"Gift a 15-minute boost to everyone in this server!",
		1,
		"Friends"
	)
	local sectionRow = section.Parent

	local cards = Instance.new("Frame")
	cards.Name = "Cards"
	cards.BackgroundTransparency = 1
	cards.ZIndex = 4
	cards.Parent = created.Content

	luckCard = buildBoostCard(
		cards,
		0,
		"2x SERVER LUCK",
		"Clover",
		Color3.fromRGB(76, 245, 134),
		"Lime",
		LUCK_ID,
		true
	)
	cashCard = buildBoostCard(
		cards,
		1,
		"2x SERVER CASH",
		"Cash",
		Color3.fromRGB(255, 212, 54),
		"Gold",
		CASH_ID,
		false
	)

	local footer = Instance.new("Frame")
	footer.Name = "Footer"
	footer.Position = UDim2.new(0, 0, 1, -FOOTER_HEIGHT)
	footer.Size = UDim2.new(1, 0, 0, FOOTER_HEIGHT)
	footer.BackgroundTransparency = 1
	footer.ZIndex = 5
	footer.Parent = created.Content

	UiKit.Text(footer, {
		Name = "Note",
		Text = "Boosts light up the plaza totem and announce your name to the server!",
		Size = UDim2.new(1, -228, 1, -8),
		Position = UDim2.fromOffset(6, 4),
		Body = true,
		Color = Theme.Palette.TextSoft,
		AlignX = Enum.TextXAlignment.Left,
		Max = 15,
	})
	UiKit.Button(footer, {
		Name = "GiftFriendBtn",
		Text = "GIFT A FRIEND",
		Icon = "Heart",
		IconSize = 32,
		Tone = "Pink",
		Anchor = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(212, 54),
		Max = 19,
		OnActivated = function()
			created.SetOpen(false)
			GiftingView.Open(nil)
		end,
	})

	local function layoutCard(cardUi: BoostCardUi?, compact: boolean)
		if not cardUi then
			return
		end
		local headerH = if compact then COMPACT_HEADER_HEIGHT else HEADER_HEIGHT
		local buyH = if compact then COMPACT_BUY_HEIGHT else BUY_HEIGHT
		local iconSize = if compact then 46 else 62
		local textX = iconSize + 10
		local topPad = if compact then 6 else 8
		local gap = if compact then 6 else 10
		local bottomPad = if compact then 6 else 8

		cardUi.Header.Position = UDim2.fromOffset(10, topPad)
		cardUi.Header.Size = UDim2.new(1, -20, 0, headerH)
		cardUi.Icon.Size = UDim2.fromOffset(iconSize, iconSize)
		cardUi.Rays.Size = UDim2.fromOffset(iconSize + 36, iconSize + 36)
		cardUi.Rays.Position = UDim2.new(0, iconSize * 0.5 + 2, 0.5, 0)
		cardUi.TitleLabel.Position = UDim2.fromOffset(textX, 1)
		cardUi.TitleLabel.Size = UDim2.new(1, -textX, 0.56, 0)
		cardUi.StatusLabel.Position = UDim2.new(0, textX, 0.56, 0)
		cardUi.StatusLabel.Size = UDim2.new(1, -textX, 0.44, 0)

		cardUi.Well.Position = UDim2.fromOffset(10, topPad + headerH + gap)
		cardUi.Well.Size = UDim2.new(1, -20, 1, -(topPad + headerH + gap + gap + buyH + bottomPad))
		cardUi.Button.Instance.Position = UDim2.new(0.5, 0, 1, -bottomPad)
		cardUi.Button.Instance.Size = UDim2.new(1, -20, 0, buyH)
	end

	local function applyCompact(compact: boolean)
		if sectionRow and sectionRow:IsA("GuiObject") then
			sectionRow.Visible = not compact
		end
		local footerH = if compact then COMPACT_FOOTER_HEIGHT else FOOTER_HEIGHT
		footer.Position = UDim2.new(0, 0, 1, -footerH)
		footer.Size = UDim2.new(1, 0, 0, footerH)
		local top = if compact then 2 else 44
		cards.Position = UDim2.fromOffset(0, top)
		cards.Size = UDim2.new(1, 0, 1, -top - footerH - 2)
		layoutCard(luckCard, compact)
		layoutCard(cashCard, compact)
	end
	applyCompact(false)
	created.OnFit(function(contentSize: Vector2)
		applyCompact(contentSize.Y < COMPACT_BELOW)
	end)

	created.OnOpenChanged(function(open: boolean)
		if open then
			refresh()
		end
	end)
end

function ServerBoostView.Start()
	janitor:Add(LivePrice.Observe(function()
		if window and window.IsOpen() then
			refresh()
		end
	end))
	for _, attr in
		{
			"ServerLuckBoostUntil",
			"ServerCashBoostUntil",
			"ServerLuckSponsor",
			"ServerCashSponsor",
		}
	do
		janitor:Add(Workspace:GetAttributeChangedSignal(attr):Connect(function()
			if window and window.IsOpen() then
				refresh()
			end
		end))
	end
	for _, attr in { "PaidRandomItemsRestricted", "PaidRandomItemsChecked", "PurchasesUnavailable" } do
		janitor:Add(localPlayer:GetAttributeChangedSignal(attr):Connect(function()
			if window and window.IsOpen() then
				refresh()
			end
		end))
	end

	local launchRemote = Remotes.WaitForEvent(Remotes.EventNames.SkyLaunchApproved, 10)
	if launchRemote then
		janitor:Add(launchRemote.OnClientEvent:Connect(function(payload: unknown)
			if typeof(payload) ~= "table" then
				return
			end
			local data = payload :: { [string]: any }
			if typeof(data.UpgradeChance) == "number" then
				lastLaunchUpgradeChance = data.UpgradeChance
				lastLaunchHadServerLuck = readAttrNumber(Workspace, "ServerLuckBoostUntil")
					> HubState.GetServerTime()
				if window and window.IsOpen() then
					refresh()
				end
			end
		end))
	end

	janitor:Add(task.spawn(function()
		while true do
			task.wait(1)
			if window and window.IsOpen() then
				refresh()
			end
		end
	end))
end

function ServerBoostView.Cleanup()
	janitor:Cleanup()
end

return table.freeze(ServerBoostView)
