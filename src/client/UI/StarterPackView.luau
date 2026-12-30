--!strict
-- M19-07: dedicated Starter Pack window (Order = 66).
-- Shows the exact 4 rewards from RewardConfig.ProductRewards.StarterPack99, honest live pricing,
-- and clear button states (buy, checking region, coming soon, already owned, region alternative).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local RewardConfig = require(ConfigFolder:WaitForChild("RewardConfig") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local ExclusiveShopView = require(script.Parent:WaitForChild("ExclusiveShopView") :: ModuleScript)
local LivePrice = require(script.Parent:WaitForChild("LivePrice") :: ModuleScript)
local RewardArt = require(script.Parent:WaitForChild("RewardArt") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local Toasts = require(script.Parent:WaitForChild("Toasts") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)
local WindowKit = require(script.Parent:WaitForChild("WindowKit") :: ModuleScript)

type RewardDef = RewardConfig.RewardDef

local PRODUCT_ID = "StarterPack99"
local CARD_GAP = 12
local SECTION_HEIGHT = 38
local COMPACT_BELOW = 320
local FOOTER_HEIGHT = 72
local BUY_HEIGHT = 60

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local window: WindowKit.Window? = nil
local buyButton: UiKit.Button? = nil
local noteLabel: TextLabel? = nil
local heatDetailLabel: TextLabel? = nil

local StarterPackView = {
	Order = 66,
}

local function rewardDetail(reward: RewardDef): string
	if reward.Kind == "Egg" then
		return "Hatches on your plot"
	elseif reward.Kind == "Cash" then
		return "Spend on boots, gear & eggs"
	elseif reward.Kind == "Heat" then
		if localPlayer:GetAttribute("HasGoldenCrown") == true then
			return "Permanent 2x Heat already active"
		end
		return "2x pet cash on your plot"
	end
	return ""
end

local function isRestricted(): boolean
	return localPlayer:GetAttribute("PaidRandomItemsChecked") == true
		and localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false
end

local function isCheckingRegion(): boolean
	return localPlayer:GetAttribute("PaidRandomItemsChecked") ~= true
end

local function refreshState()
	local button = buyButton
	local note = noteLabel
	if not button or not note then
		return
	end
	if heatDetailLabel then
		heatDetailLabel.Text = if localPlayer:GetAttribute("HasGoldenCrown") == true
			then "Permanent 2x Heat already active"
			else "2x pet cash on your plot"
	end

	if localPlayer:GetAttribute("StarterPackOwned") == true then
		button.SetText("YOURS!")
		button.SetTone("Grey")
		note.Text = "You already claimed this one-time Starter Pack."
		return
	end
	if localPlayer:GetAttribute("PurchasesUnavailable") == true then
		button.SetText("REJOIN TO BUY")
		button.SetTone("Grey")
		note.Text = "Your save did not load, so purchases are off right now."
		return
	end
	if not LivePrice.IsAvailable(PRODUCT_ID) then
		button.SetText("COMING SOON")
		button.SetTone("Grey")
		note.Text = "This pack is not on sale yet. Check back soon!"
		return
	end
	if isCheckingRegion() then
		button.SetText("CHECKING...")
		button.SetTone("Grey")
		note.Text = "Checking item availability for your account..."
		return
	end
	if isRestricted() then
		button.SetText("EXCLUSIVE PETS")
		button.SetTone("Pink")
		note.Text =
			"Random packs are unavailable in your region. Fixed bundles are in Exclusive Pets."
		return
	end
	LivePrice.Show(button, PRODUCT_ID, "Lime", "BUY")
	note.Text = "One-time purchase. Full egg & cash odds are shown before checkout."
end

local function onBuyActivated()
	if localPlayer:GetAttribute("StarterPackOwned") == true then
		Toasts.Show("You already own the one-time Starter Pack!", Theme.Palette.GoldTop)
		return
	end
	if localPlayer:GetAttribute("PurchasesUnavailable") == true then
		Toasts.Error("Your save did not load, so purchases are off. Please rejoin!")
		return
	end
	if not LivePrice.IsAvailable(PRODUCT_ID) then
		Toasts.Error("Starter Pack is coming soon!")
		return
	end
	if isRestricted() then
		if window then
			window.SetOpen(false)
		end
		ExclusiveShopView.Open()
		return
	end
	LivePrice.Buy(PRODUCT_ID)
end

local function buildRewardCard(parent: Instance, reward: RewardDef, index: number, total: number)
	local accent = RewardArt.GetAccent(reward)
	local card = UiKit.Card(
		parent,
		UDim2.new(1 / total, -CARD_GAP, 1, -10),
		UDim2.new((index - 1) / total, CARD_GAP / 2, 0, 5),
		accent
	)
	card.Name = "Reward_" .. tostring(index)
	local gradient = card:FindFirstChildOfClass("UIGradient") :: UIGradient
	gradient.Color = ColorSequence.new(
		accent:Lerp(Theme.Palette.WindowBottom, 0.25),
		accent:Lerp(Theme.Palette.WindowBottom, 0.78)
	)

	local art = Instance.new("Frame")
	art.Name = "Art"
	art.Position = UDim2.new(0, 8, 0.04, 0)
	art.Size = UDim2.new(1, -16, 0.5, 0)
	art.BackgroundTransparency = 1
	art.ClipsDescendants = true
	art.ZIndex = 5
	art.Parent = card
	local rays = UiKit.Rays(art, Color3.new(1, 1, 1), 0.62, UDim2.fromScale(1.5, 1.5))
	rays.SizeConstraint = Enum.SizeConstraint.RelativeXX
	RewardArt.Draw(art, reward)

	UiKit.Text(card, {
		Name = "Title",
		Text = reward.Label,
		Size = UDim2.new(1, -12, 0.2, 0),
		Position = UDim2.new(0, 6, 0.56, 0),
		Color = Theme.Palette.TextGold,
		Max = 19,
		ZIndex = 7,
	})
	local detail = UiKit.Text(card, {
		Name = "Detail",
		Text = rewardDetail(reward),
		Size = UDim2.new(1, -12, 0.21, 0),
		Position = UDim2.new(0, 6, 0.76, 0),
		Body = true,
		Color = Theme.Palette.TextSoft,
		Max = 14,
		ZIndex = 7,
	})
	if reward.Kind == "Heat" then
		heatDetailLabel = detail
	end
end

function StarterPackView.Open()
	if window then
		window.SetOpen(true)
	end
end

function StarterPackView.Close()
	if window then
		window.SetOpen(false)
	end
end

function StarterPackView.Init()
	local created = WindowKit.Create({
		Name = "PupuStarterPackGui",
		Title = "STARTER PACK",
		Icon = "Gift",
		Tone = "Gold",
		Size = Vector2.new(760, 460),
	})
	window = created
	janitor:Add(created.Gui)

	local section = UiKit.Section(created.Content, "One-time pack — everything inside", 1, "Gift")
	local sectionRow = section.Parent

	local cards = Instance.new("Frame")
	cards.Name = "Rewards"
	cards.BackgroundTransparency = 1
	cards.ZIndex = 4
	cards.Parent = created.Content
	local rewards = RewardConfig.ProductRewards[PRODUCT_ID] or {}
	local total = math.max(1, #rewards)
	for index, reward in rewards do
		buildRewardCard(cards, reward, index, total)
	end

	local function applyCompact(compact: boolean)
		if sectionRow and sectionRow:IsA("GuiObject") then
			sectionRow.Visible = not compact
		end
		local top = if compact then 4 else SECTION_HEIGHT + 8
		cards.Position = UDim2.fromOffset(0, top)
		cards.Size = UDim2.new(1, 0, 1, -top - FOOTER_HEIGHT - 4)
	end
	applyCompact(false)
	created.OnFit(function(contentSize: Vector2)
		applyCompact(contentSize.Y < COMPACT_BELOW)
	end)

	local footer = Instance.new("Frame")
	footer.Name = "Footer"
	footer.Position = UDim2.new(0, 0, 1, -FOOTER_HEIGHT)
	footer.Size = UDim2.new(1, 0, 0, FOOTER_HEIGHT)
	footer.BackgroundTransparency = 1
	footer.ZIndex = 5
	footer.Parent = created.Content

	noteLabel = UiKit.Text(footer, {
		Name = "Note",
		Text = "",
		Size = UDim2.new(1, -278, 1, -8),
		Position = UDim2.fromOffset(6, 4),
		Body = true,
		Color = Theme.Palette.TextSoft,
		AlignX = Enum.TextXAlignment.Left,
		Max = 15,
	})
	buyButton = UiKit.Button(footer, {
		Name = "BuyButton",
		Text = "",
		Tone = "Lime",
		Anchor = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(258, BUY_HEIGHT),
		Max = 26,
		OnActivated = onBuyActivated,
	})

	created.OnOpenChanged(function(open: boolean)
		if open then
			refreshState()
		end
	end)
end

function StarterPackView.Start()
	janitor:Add(LivePrice.Observe(function(changedId: string)
		if changedId == PRODUCT_ID and window and window.IsOpen() then
			refreshState()
		end
	end))
	for _, attr in
		{
			"StarterPackOwned",
			"PaidRandomItemsRestricted",
			"PaidRandomItemsChecked",
			"PurchasesUnavailable",
			"HasGoldenCrown",
		}
	do
		janitor:Add(localPlayer:GetAttributeChangedSignal(attr):Connect(function()
			if window and window.IsOpen() then
				refreshState()
			end
		end))
	end
end

function StarterPackView.Cleanup()
	janitor:Cleanup()
end

return table.freeze(StarterPackView)
