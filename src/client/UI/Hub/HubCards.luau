--!strict
-- M17-03: the cards every hub window shares: an item in a shop grid, a wide row with a button, and
-- the rule for what a buy button says.

local UIFolder = script.Parent.Parent
local HubState = require(script.Parent:WaitForChild("HubState") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)
local Toasts = require(UIFolder:WaitForChild("Toasts") :: ModuleScript)
local UiKit = require(UIFolder:WaitForChild("UiKit") :: ModuleScript)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)

export type ItemCard = {
	Instance: Frame,
	-- Where the picture goes, above the rays
	Art: Frame,
	Name: TextLabel,
	Detail: TextLabel,
	Button: UiKit.Button,
	SetAccent: (color: Color3) -> (),
	SetRibbon: (text: string?, tone: Theme.ToneName?) -> (),
}

export type ItemSpec = {
	Name: string,
	Detail: string,
	Accent: Color3,
	Order: number,
	Icon: string?,
	IconSize: number?,
	-- For icons that can be recoloured (Theme.TintIcon)
	IconTint: Color3?,
	-- Taller than one line for cards that must explain themselves
	DetailHeight: number?,
	OnActivated: () -> (),
}

export type RowCard = {
	Instance: Frame,
	Icon: ImageLabel,
	Title: TextLabel,
	Detail: TextLabel,
	Bar: UiKit.Bar?,
	Button: UiKit.Button,
}

export type RowSpec = {
	Title: string,
	Detail: string,
	Icon: string,
	Order: number,
	Accent: Color3?,
	BarTone: Theme.ToneName?,
	OnActivated: () -> (),
}

export type Offer = {
	Cost: number,
	Owned: boolean?,
	Equipped: boolean?,
	-- Things that are only owned, not worn
	NoEquip: boolean?,
	SoldOut: boolean?,
}

local BUTTON_HEIGHT = 52

local HubCards = {
	ItemWidth = 158,
	ItemHeight = 204,
	RowHeight = 88,
}

local function darker(color: Color3, amount: number): Color3
	return color:Lerp(Theme.Palette.WindowBottom, amount)
end

function HubCards.Item(parent: Instance, spec: ItemSpec): ItemCard
	local card = UiKit.Card(parent, UDim2.fromScale(1, 1))
	card.Name = "Item"
	card.LayoutOrder = spec.Order
	local gradient = card:FindFirstChildOfClass("UIGradient") :: UIGradient
	local detailHeight = spec.DetailHeight or 18
	local textTop = BUTTON_HEIGHT + 12 + detailHeight

	local art = Instance.new("Frame")
	art.Name = "Art"
	art.Position = UDim2.fromOffset(6, 6)
	art.Size = UDim2.new(1, -12, 1, -textTop - 36)
	art.BackgroundTransparency = 1
	art.ClipsDescendants = true
	art.ZIndex = 5
	art.Parent = card
	UiKit.Rays(art, Color3.new(1, 1, 1), 0.62, UDim2.fromScale(1.5, 1.5)).SizeConstraint =
		Enum.SizeConstraint.RelativeXX
	local iconName = spec.Icon
	if iconName then
		local size = spec.IconSize or 78
		local icon = Theme.CreateIcon(
			art,
			iconName,
			UDim2.fromOffset(size, size),
			UDim2.fromScale(0.5, 0.5),
			Vector2.new(0.5, 0.5)
		)
		if spec.IconTint then
			Theme.TintIcon(icon, iconName, spec.IconTint)
		end
	end
	local name = UiKit.Text(card, {
		Name = "ItemName",
		Text = spec.Name,
		Size = UDim2.new(1, -14, 0, 30),
		Position = UDim2.new(0, 7, 1, -textTop - 30),
		Max = 17,
		ZIndex = 7,
	})
	local detail = UiKit.Text(card, {
		Name = "Detail",
		Text = spec.Detail,
		Size = UDim2.new(1, -14, 0, detailHeight),
		Position = UDim2.new(0, 7, 1, -textTop),
		Color = Theme.Palette.TextGold,
		Max = 15,
		ZIndex = 7,
	})
	local button = UiKit.Button(card, {
		Text = "",
		Tone = "Lime",
		Size = UDim2.new(1, -16, 0, BUTTON_HEIGHT - 6),
		Position = UDim2.new(0, 8, 1, -BUTTON_HEIGHT - 4),
		Max = 20,
		ZIndex = 7,
		OnActivated = spec.OnActivated,
	})
	local ribbon: TextLabel? = nil
	local function setAccent(color: Color3)
		gradient.Color = ColorSequence.new(darker(color, 0.28), darker(color, 0.74))
	end
	setAccent(spec.Accent)
	return {
		Instance = card,
		Art = art,
		Name = name,
		Detail = detail,
		Button = button,
		SetAccent = setAccent,
		SetRibbon = function(text: string?, tone: Theme.ToneName?)
			if ribbon and ribbon.Parent then
				if ribbon.Text == text then
					return
				end
				ribbon.Parent:Destroy()
				ribbon = nil
			end
			if text then
				ribbon = UiKit.Ribbon(card, text, tone or "Red")
			end
		end,
	}
end

function HubCards.Row(parent: Instance, spec: RowSpec): RowCard
	local card = UiKit.Card(parent, UDim2.new(1, 0, 0, HubCards.RowHeight), nil, nil)
	card.Name = "Row"
	card.LayoutOrder = spec.Order
	if spec.Accent then
		local gradient = card:FindFirstChildOfClass("UIGradient") :: UIGradient
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, darker(spec.Accent, 0.3)),
			ColorSequenceKeypoint.new(0.5, Theme.Tones.Navy.Top:Lerp(spec.Accent, 0.1)),
			ColorSequenceKeypoint.new(1, Theme.Tones.Navy.Bottom),
		})
		gradient.Rotation = 0
	end
	local icon = Theme.CreateIcon(
		card,
		spec.Icon,
		UDim2.fromOffset(66, 66),
		UDim2.new(0, 10, 0.5, -2),
		Vector2.new(0, 0.5)
	)
	local BUTTON_WIDTH = 146
	local textWidth = UDim2.new(1, -86 - BUTTON_WIDTH - 24, 0, 28)
	local title = UiKit.Text(card, {
		Name = "Title",
		Text = spec.Title,
		Size = textWidth,
		Position = UDim2.fromOffset(86, if spec.BarTone then 6 else 14),
		AlignX = Enum.TextXAlignment.Left,
		Max = 21,
	})
	local detail = UiKit.Text(card, {
		Name = "Detail",
		Text = spec.Detail,
		Size = UDim2.new(1, -86 - BUTTON_WIDTH - 24, 0, if spec.BarTone then 18 else 34),
		Position = UDim2.fromOffset(86, if spec.BarTone then 33 else 42),
		Color = Theme.Palette.TextSoft,
		Body = true,
		AlignX = Enum.TextXAlignment.Left,
		AlignY = if spec.BarTone then Enum.TextYAlignment.Center else Enum.TextYAlignment.Top,
		Max = 15,
	})
	local bar: UiKit.Bar? = nil
	if spec.BarTone then
		bar = UiKit.Bar(
			card,
			UDim2.new(1, -86 - BUTTON_WIDTH - 26, 0, 24),
			UDim2.fromOffset(86, 54),
			spec.BarTone,
			15
		)
	end
	local button = UiKit.Button(card, {
		Text = "",
		Tone = "Lime",
		Anchor = Vector2.new(1, 0.5),
		Size = UDim2.fromOffset(BUTTON_WIDTH, 56),
		Position = UDim2.new(1, -12, 0.5, -2),
		Max = 21,
		OnActivated = spec.OnActivated,
	})
	return {
		Instance = card,
		Icon = icon,
		Title = title,
		Detail = detail,
		Bar = bar,
		Button = button,
	}
end

-- Writes the price or state on a buy button. Returns what a click means now.
function HubCards.ShowOffer(
	button: UiKit.Button,
	offer: Offer
): "Buy" | "Equip" | "TooPoor" | "None"
	if offer.Equipped then
		button.SetText("EQUIPPED")
		button.SetTone("Grey")
		return "None"
	elseif offer.Owned then
		button.SetText(if offer.NoEquip then "OWNED" else "EQUIP")
		button.SetTone(if offer.NoEquip then "Grey" else "Cyan")
		return if offer.NoEquip then "None" else "Equip"
	elseif offer.SoldOut then
		button.SetText("SOLD OUT")
		button.SetTone("Grey")
		return "None"
	end
	button.SetText(if offer.Cost <= 0 then "FREE" else PetMutationConfig.FormatCash(offer.Cost))
	local canAfford = HubState.GetCash() >= offer.Cost
	button.SetTone(if canAfford then "Lime" else "Red")
	return if canAfford then "Buy" else "TooPoor"
end

function HubCards.SayTooPoor(cost: number)
	local missing = cost - HubState.GetCash()
	Toasts.Error("You need " .. PetMutationConfig.FormatCash(missing) .. " more!")
end

return table.freeze(HubCards)
