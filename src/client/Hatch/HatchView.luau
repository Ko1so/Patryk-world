--!strict
-- M18: everything flat of a hatch: the cover between lobby and stage, soft flashes, the skip button, big words, the
-- climbing odds and the name card. Built once and reused. The director tells it what to show; it only reports presses back.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HatchConfig = require(Shared:WaitForChild("Config"):WaitForChild("HatchConfig"))
local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))
local Theme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("CartoonUiTheme"))

type Tier = HatchConfig.Tier

export type Card = {
	Tier: Tier,
	-- Replaces the name of the tier
	Label: string?,
	Name: string,
	-- "1 in 500"; nil when the pet did not come from a roll
	Odds: string?,
	Cash: string,
	IsNew: boolean,
	-- Small line under the chips: what happened to the pet
	Note: string?,
	-- The rest of a multi-hatch
	Others: { { Name: string, Tier: Tier, Count: number } },
	-- Shown when there is no stage behind the card
	Portrait: Model?,
}

export type SkipMode = "Off" | "Skip" | "Confirm"

-- Over every other menu of the game, under Roblox's own
local BACK_ORDER = 200
local FRONT_ORDER = 201
local CARD_WIDTH = 560
local CARD_BOTTOM = 18
-- Heights of the parts of the card, with their gaps
local CARD_HEIGHT = 232
local NOTE_HEIGHT = 30
local OTHERS_HEIGHT = 38
local OTHERS_PER_ROW = 3
local MAX_OTHER_ROWS = 2
local MAX_OTHERS = 8
-- The odds climb where the card comes up afterwards
local COUNTER_HEIGHT = 156
local COUNTER_BOTTOM = 62

local FAST = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local POP = TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local WHITE = Color3.new(1, 1, 1)
local rgb = Color3.fromRGB
local TIER_GRADIENT: { [Tier]: { Color3 } } = {
	Common = { rgb(206, 216, 232), rgb(140, 153, 176) },
	Rare = { rgb(84, 214, 255), rgb(24, 132, 246) },
	Legendary = { rgb(255, 226, 74), rgb(247, 148, 18) },
	Secret = { rgb(255, 118, 226), rgb(156, 44, 236) },
}

type Parts = {
	Back: ScreenGui,
	Front: ScreenGui,
	Tap: TextButton,
	Cover: Frame,
	CoverGradient: UIGradient,
	Flash: Frame,
	Skip: TextButton,
	SkipHint: TextLabel,
	Caption: TextLabel,
	CaptionScale: UIScale,
	Counter: Frame,
	CounterScale: UIScale,
	Number: TextLabel,
	NumberScale: UIScale,
	NumberGradient: UIGradient,
	Word: TextLabel,
	WordScale: UIScale,
	Card: Frame,
	CardScale: UIScale,
	Ribbon: Frame,
	RibbonGradient: UIGradient,
	RibbonText: TextLabel,
	NameLabel: TextLabel,
	NameGradient: UIGradient,
	Odds: Frame,
	OddsText: TextLabel,
	CashText: TextLabel,
	NewBadge: Frame,
	NewScale: UIScale,
	Note: TextLabel,
	Others: Frame,
	Continue: TextButton,
	Portrait: ViewportFrame,
}

local localPlayer = Players.LocalPlayer
local parts: Parts? = nil
local flashTween: Tween? = nil
local captionToken = 0
local cardToken = 0

local HatchView = {}

-- Set by the director
HatchView.OnTap = nil :: (() -> ())?
HatchView.OnSkip = nil :: (() -> ())?
HatchView.OnContinue = nil :: (() -> ())?

local function newLabel(parent: GuiObject, name: string, size: number, outline: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Theme.Fonts.Title
	label.TextColor3 = WHITE
	label.TextSize = size
	label.ZIndex = parent.ZIndex + 1
	Theme.AddTextOutline(label, outline, Theme.Palette.OutlineBlack)
	label.Parent = parent
	return label
end

-- The stud pattern is drawn over a button's own text, so the words are a label on top of it
local function newButton(
	parent: GuiBase2d,
	name: string,
	text: string,
	size: Vector2,
	textSize: number,
	colors: { Color3 }
): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.fromOffset(size.X, size.Y)
	button.Text = ""
	button.ZIndex = 7
	Theme.StyleStudButton(button, colors[1], colors[2], colors[3], 14, 0.55)
	local label = newLabel(button, "Label", textSize, 3)
	label.Size = UDim2.fromScale(1, 1)
	label.ZIndex = button.ZIndex + 4
	label.Text = text
	button.Parent = parent
	return button
end

local function newScale(parent: GuiObject): UIScale
	local scale = Instance.new("UIScale")
	scale.Parent = parent
	return scale
end

local function newScreen(name: string, order: number, insets: Enum.ScreenInsets): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = order
	gui.ScreenInsets = insets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	return gui
end

local function newFill(parent: Instance, name: string, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.ZIndex = zIndex
	frame.Parent = parent
	return frame
end

-- A rounded chip that grows with its text
local function newChip(parent: GuiObject, name: string, order: number, color: Color3): TextLabel
	local chip = Instance.new("Frame")
	chip.Name = name
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.Size = UDim2.fromOffset(0, 38)
	chip.BackgroundColor3 = color
	chip.LayoutOrder = order
	chip.ZIndex = parent.ZIndex + 1
	chip.Parent = parent
	Theme.AddCorner(chip, 19)
	Theme.AddBorderStroke(chip, Theme.Palette.OutlineBlack, 3)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 16)
	padding.PaddingRight = UDim.new(0, 16)
	padding.Parent = chip
	local text = newLabel(chip, "Text", 22, 2.4)
	text.AutomaticSize = Enum.AutomaticSize.X
	text.Size = UDim2.fromScale(0, 1)
	return text
end

local function buildCard(front: ScreenGui): { [string]: any }
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.new(0.5, 0, 1, -CARD_BOTTOM)
	card.Size = UDim2.fromOffset(CARD_WIDTH, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundTransparency = 1
	card.Visible = false
	card.ZIndex = 5
	card.Parent = front
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, 10)
	list.Parent = card

	local top = Instance.new("Frame")
	top.Name = "Top"
	top.Size = UDim2.new(1, 0, 0, 36)
	top.BackgroundTransparency = 1
	top.LayoutOrder = 1
	top.ZIndex = 6
	top.Parent = card
	local topList = Instance.new("UIListLayout")
	topList.FillDirection = Enum.FillDirection.Horizontal
	topList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	topList.VerticalAlignment = Enum.VerticalAlignment.Center
	topList.SortOrder = Enum.SortOrder.LayoutOrder
	topList.Padding = UDim.new(0, 12)
	topList.Parent = top

	local ribbon = Instance.new("Frame")
	ribbon.Name = "Tier"
	ribbon.AutomaticSize = Enum.AutomaticSize.X
	ribbon.Size = UDim2.fromOffset(0, 36)
	ribbon.LayoutOrder = 1
	ribbon.ZIndex = 6
	ribbon.Parent = top
	Theme.AddCorner(ribbon, 12)
	Theme.AddBorderStroke(ribbon, Theme.Palette.OutlineBlack, 3.4)
	local ribbonGradient = Theme.AddGradient(ribbon, WHITE, WHITE, 90)
	local ribbonPadding = Instance.new("UIPadding")
	ribbonPadding.PaddingLeft = UDim.new(0, 20)
	ribbonPadding.PaddingRight = UDim.new(0, 20)
	ribbonPadding.Parent = ribbon
	local ribbonText = newLabel(ribbon, "Text", 22, 2.6)
	ribbonText.AutomaticSize = Enum.AutomaticSize.X
	ribbonText.Size = UDim2.fromScale(0, 1)

	local nameRow = Instance.new("Frame")
	nameRow.Name = "NameRow"
	nameRow.Size = UDim2.new(1, 0, 0, 62)
	nameRow.BackgroundTransparency = 1
	nameRow.LayoutOrder = 2
	nameRow.ZIndex = 6
	nameRow.Parent = card
	local nameLabel = newLabel(nameRow, "PetName", 56, 4.6)
	nameLabel.Size = UDim2.fromScale(1, 1)
	nameLabel.TextScaled = true
	local nameGradient = Instance.new("UIGradient")
	nameGradient.Rotation = 90
	nameGradient.Parent = nameLabel
	local badge = Instance.new("Frame")
	badge.Name = "NewBadge"
	badge.Size = UDim2.fromOffset(82, 36)
	badge.Rotation = 5
	badge.LayoutOrder = 2
	badge.ZIndex = 8
	badge.Parent = top
	Theme.AddCorner(badge, 10)
	Theme.AddGradient(badge, Theme.Palette.RedTop, Theme.Palette.RedBottom, 90)
	Theme.AddBorderStroke(badge, Theme.Palette.OutlineBlack, 3)
	local badgeText = newLabel(badge, "Text", 22, 2.4)
	badgeText.Size = UDim2.fromScale(1, 1)
	badgeText.Text = "NEW!"

	local chips = Instance.new("Frame")
	chips.Name = "Chips"
	chips.Size = UDim2.new(1, 0, 0, 38)
	chips.BackgroundTransparency = 1
	chips.LayoutOrder = 3
	chips.ZIndex = 6
	chips.Parent = card
	local chipList = Instance.new("UIListLayout")
	chipList.FillDirection = Enum.FillDirection.Horizontal
	chipList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	chipList.SortOrder = Enum.SortOrder.LayoutOrder
	chipList.Padding = UDim.new(0, 12)
	chipList.Parent = chips
	local oddsText = newChip(chips, "Odds", 1, rgb(66, 72, 98))
	local cashText = newChip(chips, "Cash", 2, rgb(28, 128, 48))
	cashText.TextColor3 = rgb(164, 255, 140)

	local note = newLabel(card, "Note", 18, 2.2)
	note.Size = UDim2.new(1, 0, 0, 22)
	note.TextColor3 = rgb(255, 238, 170)
	note.LayoutOrder = 4

	local others = Instance.new("Frame")
	others.Name = "Others"
	others.Size = UDim2.fromScale(1, 0)
	others.AutomaticSize = Enum.AutomaticSize.Y
	others.BackgroundTransparency = 1
	others.LayoutOrder = 5
	others.ZIndex = 6
	others.Parent = card
	local othersList = Instance.new("UIListLayout")
	othersList.FillDirection = Enum.FillDirection.Horizontal
	othersList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	othersList.SortOrder = Enum.SortOrder.LayoutOrder
	othersList.Wraps = true
	othersList.Padding = UDim.new(0, 8)
	othersList.Parent = others

	local continue = newButton(card, "Continue", "AWESOME!", Vector2.new(230, 56), 28, {
		Theme.Palette.LimeTop,
		Theme.Palette.LimeBottom,
		Theme.Palette.OutlineGreen,
	})
	continue.LayoutOrder = 6

	return {
		Card = card,
		CardScale = newScale(card),
		Ribbon = ribbon,
		RibbonGradient = ribbonGradient,
		RibbonText = ribbonText,
		NameLabel = nameLabel,
		NameGradient = nameGradient,
		Odds = oddsText.Parent,
		OddsText = oddsText,
		CashText = cashText,
		NewBadge = badge,
		NewScale = newScale(badge),
		Note = note,
		Others = others,
		Continue = continue,
	}
end

local function buildCounter(front: ScreenGui): { [string]: any }
	local holder = Instance.new("Frame")
	holder.Name = "Counter"
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.new(0.5, 0, 1, -COUNTER_BOTTOM)
	holder.Size = UDim2.fromOffset(CARD_WIDTH, COUNTER_HEIGHT)
	holder.BackgroundTransparency = 1
	holder.Visible = false
	holder.ZIndex = 5
	holder.Parent = front
	local function line(name: string, y: number, height: number, outline: number): TextLabel
		local label = newLabel(holder, name, height, outline)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.new(0.5, 0, 0, y)
		label.Size = UDim2.new(1, 0, 0, height)
		label.TextScaled = true
		return label
	end
	local number = line("Number", 48, 92, 6)
	local word = line("Word", 124, 52, 4.4)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Parent = number
	return {
		Counter = holder,
		CounterScale = newScale(holder),
		Number = number,
		NumberScale = newScale(number),
		NumberGradient = gradient,
		Word = word,
		WordScale = newScale(word),
	}
end

local function build(): Parts
	local back = newScreen("HatchBack", BACK_ORDER, Enum.ScreenInsets.None)
	local front = newScreen("HatchFront", FRONT_ORDER, Enum.ScreenInsets.CoreUISafeInsets)

	local tap = Instance.new("TextButton")
	tap.Name = "Tap"
	tap.Size = UDim2.fromScale(1, 1)
	tap.BackgroundTransparency = 1
	tap.Text = ""
	tap.AutoButtonColor = false
	tap.Selectable = false
	-- Frees the mouse when the player was in first person
	tap.Modal = true
	tap.Parent = back

	local portrait = Instance.new("ViewportFrame")
	portrait.Name = "Portrait"
	portrait.AnchorPoint = Vector2.new(0.5, 0.5)
	portrait.Position = UDim2.fromScale(0.5, 0.38)
	portrait.Size = UDim2.fromScale(0.6, 0.6)
	portrait.BackgroundTransparency = 1
	portrait.Ambient = rgb(196, 208, 228)
	portrait.LightColor = rgb(255, 250, 242)
	portrait.Visible = false
	portrait.ZIndex = 4
	portrait.Parent = back

	local cover = newFill(back, "Cover", 3)
	cover.BackgroundColor3 = WHITE
	local coverGradient = Instance.new("UIGradient")
	coverGradient.Rotation = 90
	coverGradient.Parent = cover
	local flash = newFill(back, "Flash", 2)

	local skip = newButton(front, "Skip", "SKIP", Vector2.new(118, 52), 24, {
		rgb(88, 98, 122),
		rgb(52, 60, 80),
		Theme.Palette.OutlineBlack,
	})
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.Position = UDim2.new(1, -20, 1, -20)
	skip.Visible = false
	local hint = newLabel(skip, "Hint", 18, 2.4)
	hint.AnchorPoint = Vector2.new(1, 1)
	hint.Position = UDim2.new(1, 0, 0, -8)
	hint.Size = UDim2.fromOffset(260, 22)
	hint.TextXAlignment = Enum.TextXAlignment.Right
	hint.Text = "Once more to skip"
	hint.Visible = false

	local caption = newLabel(newFill(front, "CaptionHolder", 4), "Caption", 60, 5)
	local captionHolder = caption.Parent :: Frame
	captionHolder.Visible = true
	caption.AnchorPoint = Vector2.new(0.5, 0.5)
	caption.Position = UDim2.fromScale(0.5, 0.2)
	caption.Size = UDim2.new(0.9, 0, 0, 72)
	caption.TextScaled = true
	caption.Visible = false

	local made = buildCard(front)
	for name, item in buildCounter(front) do
		made[name] = item
	end
	made.Back = back
	made.Front = front
	made.Tap = tap
	made.Cover = cover
	made.CoverGradient = coverGradient
	made.Flash = flash
	made.Skip = skip
	made.SkipHint = hint
	made.Caption = caption
	made.CaptionScale = newScale(caption)
	made.Portrait = portrait
	local result = (made :: any) :: Parts

	-- Sizes are drawn for 720 pixels of height; phones held upright are limited by their width
	local fitting: { UIScale } = { result.CardScale, result.CounterScale }
	local function fit()
		local screen = front.AbsoluteSize
		local scale = math.clamp(math.min(screen.Y / 720, screen.X / (CARD_WIDTH + 24)), 0.55, 1.25)
		for _, item in fitting do
			item:SetAttribute("Rest", scale)
			item.Scale = scale
		end
	end
	front:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	tap.Activated:Connect(function()
		if HatchView.OnTap then
			HatchView.OnTap()
		end
	end)
	skip.Activated:Connect(function()
		if HatchView.OnSkip then
			HatchView.OnSkip()
		end
	end)
	result.Continue.Activated:Connect(function()
		if HatchView.OnContinue then
			HatchView.OnContinue()
		end
	end)
	return result
end

local function get(): Parts
	local ready = parts
	if ready then
		return ready
	end
	local made = build()
	parts = made
	return made
end

local function rest(scale: UIScale): number
	return (scale:GetAttribute("Rest") :: number?) or 1
end

function HatchView.Open()
	local ui = get()
	ui.Back.Enabled = true
	ui.Front.Enabled = true
end

function HatchView.Close()
	local ui = get()
	HatchView.HideCard()
	HatchView.SetCounter(nil)
	HatchView.SetSkip("Off")
	ui.Caption.Visible = false
	ui.Flash.Visible = false
	ui.Cover.Visible = false
	ui.Back.Enabled = false
	ui.Front.Enabled = false
end

-- ------------------------------------------------------------------ cover and flash

function HatchView.CoverIn(top: Color3, bottom: Color3, seconds: number)
	local ui = get()
	ui.CoverGradient.Color = ColorSequence.new(top, bottom)
	ui.Cover.BackgroundTransparency = if ui.Cover.Visible
		then ui.Cover.BackgroundTransparency
		else 1
	ui.Cover.Visible = true
	TweenService:Create(ui.Cover, TweenInfo.new(seconds), { BackgroundTransparency = 0 }):Play()
end

function HatchView.CoverOut(seconds: number)
	local ui = get()
	local tween =
		TweenService:Create(ui.Cover, TweenInfo.new(seconds), { BackgroundTransparency = 1 })
	tween.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then
			ui.Cover.Visible = false
		end
	end)
	tween:Play()
end

function HatchView.Flash(color: Color3, strength: number, fade: number)
	local ui = get()
	if flashTween then
		flashTween:Cancel()
	end
	ui.Flash.BackgroundColor3 = color
	ui.Flash.BackgroundTransparency = 1 - strength
	ui.Flash.Visible = true
	local tween = TweenService:Create(
		ui.Flash,
		TweenInfo.new(fade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ BackgroundTransparency = 1 }
	)
	flashTween = tween
	tween:Play()
end

-- ------------------------------------------------------------------ words and buttons

function HatchView.Caption(text: string, color: Color3, seconds: number)
	local ui = get()
	captionToken += 1
	local token = captionToken
	ui.Caption.Text = text
	ui.Caption.TextColor3 = color
	ui.Caption.TextTransparency = 0
	ui.Caption.Visible = true
	ui.CaptionScale.Scale = if GuiService.ReducedMotionEnabled then 1 else 0.6
	TweenService:Create(ui.CaptionScale, POP, { Scale = 1 }):Play()
	task.delay(seconds, function()
		if captionToken == token then
			ui.Caption.Visible = false
		end
	end)
end

local function fadeLabel(label: TextLabel, alpha: number)
	label.TextTransparency = alpha
	local outline = label:FindFirstChildOfClass("UIStroke")
	if outline then
		outline.Transparency = alpha
	end
end

-- The climbing odds; called every frame while they climb, nil takes them away
function HatchView.SetCounter(counter: HatchTypes.Counter?)
	local ui = get()
	ui.Counter.Visible = counter ~= nil
	if not counter then
		return
	end
	if ui.Number.Text ~= counter.Text then
		ui.Number.Text = counter.Text
		ui.NumberGradient.Color = ColorSequence.new(WHITE, counter.Color)
	end
	if ui.Word.Text ~= counter.Word then
		ui.Word.Text = counter.Word
		ui.Word.TextColor3 = counter.WordColor
	end
	ui.NumberScale.Scale = 1 + 0.12 * counter.Punch
	ui.WordScale.Scale = 1 + 0.35 * counter.Punch
	fadeLabel(ui.Number, counter.Alpha)
	fadeLabel(ui.Word, counter.Alpha)
end

function HatchView.SetSkip(mode: SkipMode)
	local ui = get()
	ui.Skip.Visible = mode ~= "Off"
	ui.SkipHint.Visible = mode == "Confirm"
end

-- ------------------------------------------------------------------ card

local function fillOthers(ui: Parts, others: { { Name: string, Tier: Tier, Count: number } })
	for _, child in ui.Others:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local hidden = 0
	for i, other in others do
		if i > MAX_OTHERS then
			hidden += other.Count
			continue
		end
		local text = newChip(ui.Others, "Pet", i, rgb(40, 45, 60))
		text.TextSize = 17
		text.TextColor3 = if other.Tier == "Common"
			then WHITE
			else HatchConfig.TierColors[other.Tier]
		text.Text = if other.Count > 1 then `{other.Name} x{other.Count}` else other.Name;
		(text.Parent :: Frame).Size = UDim2.fromOffset(0, 30)
	end
	if hidden > 0 then
		local text = newChip(ui.Others, "More", MAX_OTHERS + 1, rgb(40, 45, 60))
		text.TextSize = 17
		text.Text = `+{hidden} more`
		(text.Parent :: Frame).Size = UDim2.fromOffset(0, 30)
	end
	ui.Others.Visible = #others > 0
end

local function fillPortrait(ui: Parts, model: Model?)
	ui.Portrait:ClearAllChildren()
	ui.Portrait.Visible = model ~= nil
	if not model then
		return
	end
	model.Parent = ui.Portrait
	local middle, size = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local distance = math.max(size.X, size.Y) * 2.3 + size.Z / 2
	camera.CFrame = CFrame.lookAt(
		middle.Position + Vector3.new(distance * 0.3, size.Y * 0.15, -distance),
		middle.Position
	)
	camera.Parent = ui.Portrait
	ui.Portrait.CurrentCamera = camera
end

function HatchView.ShowCard(card: Card)
	local ui = get()
	cardToken += 1
	local token = cardToken
	local colors = TIER_GRADIENT[card.Tier]
	HatchView.SetSkip("Off")
	HatchView.SetCounter(nil)
	ui.Caption.Visible = false
	ui.RibbonGradient.Color = ColorSequence.new(colors[1], colors[2])
	ui.RibbonText.Text = card.Label or HatchConfig.TierLabels[card.Tier]
	ui.NameLabel.Text = card.Name
	ui.NameGradient.Color = if card.Tier == "Common"
		then ColorSequence.new(WHITE)
		else ColorSequence.new(WHITE, colors[1])
	ui.Odds.Visible = card.Odds ~= nil
	ui.OddsText.Text = card.Odds or ""
	ui.CashText.Text = card.Cash
	ui.Note.Text = card.Note or ""
	ui.Note.Visible = card.Note ~= nil
	ui.NewBadge.Visible = false
	fillOthers(ui, card.Others)
	fillPortrait(ui, card.Portrait)
	ui.Card.Visible = true
	local size = rest(ui.CardScale)
	if GuiService.ReducedMotionEnabled then
		ui.CardScale.Scale = size
		ui.NewBadge.Visible = card.IsNew
		return
	end
	ui.CardScale.Scale = size * 0.55
	TweenService:Create(ui.CardScale, POP, { Scale = size }):Play()
	if card.IsNew then
		task.delay(0.22, function()
			if cardToken == token then
				ui.NewBadge.Visible = true
				ui.NewScale.Scale = 1.9
				TweenService:Create(ui.NewScale, FAST, { Scale = 1 }):Play()
			end
		end)
	end
end

-- Where the card will begin: 0 is the top of the screen, 1 the bottom
function HatchView.GetCardTop(hasNote: boolean, others: number): number
	local ui = get()
	local height = CARD_HEIGHT
	if hasNote then
		height += NOTE_HEIGHT
	end
	if others > 0 then
		height += OTHERS_HEIGHT * math.min(math.ceil(others / OTHERS_PER_ROW), MAX_OTHER_ROWS)
	end
	local full = ui.Back.AbsoluteSize.Y
	if full < 1 then
		return 0.68
	end
	local front = ui.Front
	local bottom = front.AbsolutePosition.Y - ui.Back.AbsolutePosition.Y + front.AbsoluteSize.Y
	return (bottom - CARD_BOTTOM - height * rest(ui.CardScale)) / full
end

function HatchView.HideCard()
	local ui = get()
	cardToken += 1
	ui.Card.Visible = false
	ui.Portrait.Visible = false
	ui.Portrait:ClearAllChildren()
end

function HatchView.IsOwnScreen(gui: Instance): boolean
	local ui = parts
	return ui ~= nil and (gui == ui.Back or gui == ui.Front)
end

return HatchView
