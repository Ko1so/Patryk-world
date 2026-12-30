--!strict
-- M17-01: ready-made pieces in the stud cartoon style: text, buttons, cards, bars, switches, sliders.
-- Pure helper (no Init/Start). Everything visual comes from CartoonUiTheme; windows are in WindowKit.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

export type ToneName = Theme.ToneName

export type TextProps = {
	Text: string,
	Size: UDim2,
	Position: UDim2?,
	Anchor: Vector2?,
	Color: Color3?,
	-- The largest text size. Longer text shrinks to fit, unless Fixed is set.
	Max: number,
	Fixed: boolean?,
	-- Lighter typeface for sentences
	Body: boolean?,
	AlignX: Enum.TextXAlignment?,
	AlignY: Enum.TextYAlignment?,
	-- 0 = no outline; omitted = matched to the text size
	Outline: number?,
	OutlineColor: Color3?,
	Wrap: boolean?,
	Rich: boolean?,
	Order: number?,
	ZIndex: number?,
	Name: string?,
}

export type ButtonProps = {
	Text: string?,
	Icon: string?,
	Tone: ToneName,
	Size: UDim2,
	Position: UDim2?,
	Anchor: Vector2?,
	Order: number?,
	ZIndex: number?,
	Max: number?,
	Radius: number?,
	-- Icon above the text instead of beside it
	Stacked: boolean?,
	IconSize: number?,
	Name: string?,
	OnActivated: (() -> ())?,
}

export type Button = {
	Instance: TextButton,
	Label: TextLabel,
	SetText: (text: string) -> (),
	SetTone: (tone: ToneName) -> (),
	SetIcon: (icon: string?) -> (),
	-- A disabled button turns grey and ignores clicks
	SetEnabled: (enabled: boolean) -> (),
}

export type Badge = {
	Instance: Frame,
	Set: (text: string?, tone: ToneName?) -> (),
}

export type Pill = {
	Instance: Frame,
	Label: TextLabel,
	Stroke: UIStroke,
	-- nil removes the icon
	SetIcon: (icon: string?) -> (),
}

export type Bar = {
	Instance: Frame,
	Fill: Frame,
	Set: (fraction: number, text: string?) -> (),
}

export type Switch = {
	Instance: GuiObject,
	Set: (on: boolean) -> (),
}

export type Slider = {
	Instance: GuiObject,
	Set: (value: number) -> (),
}

export type Choice = {
	Instance: GuiObject,
	Set: (id: string) -> (),
}

local WHITE = Color3.new(1, 1, 1)
local MIN_TEXT = 9
local PRICE_GREY: ToneName = "Grey"

local UiKit = {}

local function outlineFor(size: number): number
	return math.clamp(size * 0.115, 1.5, 4.5)
end

function UiKit.Text(parent: Instance, props: TextProps): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = props.Name or "Text"
	label.BackgroundTransparency = 1
	label.Size = props.Size
	label.Position = props.Position or UDim2.new()
	label.AnchorPoint = props.Anchor or Vector2.zero
	label.Font = if props.Body then Theme.Fonts.Body else Theme.Fonts.Title
	label.Text = props.Text
	label.TextColor3 = props.Color or WHITE
	label.TextWrapped = props.Wrap ~= false
	label.RichText = props.Rich == true
	label.TextXAlignment = props.AlignX or Enum.TextXAlignment.Center
	label.TextYAlignment = props.AlignY or Enum.TextYAlignment.Center
	label.LayoutOrder = props.Order or 0
	label.ZIndex = props.ZIndex or 5
	label.TextSize = props.Max
	if not props.Fixed then
		label.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = props.Max
		limit.MinTextSize = math.min(MIN_TEXT, props.Max)
		limit.Parent = label
	end
	local outline = props.Outline or (if props.Body then 0 else outlineFor(props.Max))
	if outline > 0 then
		Theme.AddTextOutline(label, outline, props.OutlineColor)
	end
	label.Parent = parent
	return label
end

local function setToneOf(button: TextButton, tone: ToneName)
	local def = Theme.Tones[tone]
	local gradient = button:FindFirstChildOfClass("UIGradient")
	if gradient then
		gradient.Color = ColorSequence.new(def.Top, def.Bottom)
	end
	local lip = button:FindFirstChild("Lip")
	if lip and lip:IsA("UIShadow") then
		lip.Color = def.Lip
	end
end

function UiKit.Button(parent: Instance, props: ButtonProps): Button
	local tone = Theme.Tones[props.Tone]
	local button = Instance.new("TextButton")
	button.Name = props.Name or "Button"
	button.Size = props.Size
	button.Position = props.Position or UDim2.new()
	button.AnchorPoint = props.Anchor or Vector2.zero
	button.LayoutOrder = props.Order or 0
	button.ZIndex = props.ZIndex or 5
	button.Text = ""
	button.Parent = parent
	Theme.StyleStudButton(button, tone.Top, tone.Bottom, nil, props.Radius or 12, 0.5)
	setToneOf(button, props.Tone)

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Position = UDim2.fromOffset(7, 2)
	content.Size = UDim2.new(1, -14, 1, -8)
	content.BackgroundTransparency = 1
	content.ZIndex = 5
	content.Parent = button

	local max = props.Max or 22
	local iconSize = props.IconSize or 30
	local label = UiKit.Text(content, {
		Name = "Title",
		Text = props.Text or "",
		Size = UDim2.fromScale(1, 1),
		Max = max,
		ZIndex = 6,
	})
	local image: ImageLabel? = nil
	local function layOut(hasIcon: boolean)
		if not hasIcon then
			label.Size = UDim2.fromScale(1, 1)
			label.Position = UDim2.new()
		elseif props.Stacked then
			local textHeight = max + 6
			label.Size = UDim2.new(1, 8, 0, textHeight)
			label.Position = UDim2.new(0, -4, 1, -textHeight + 3)
		else
			label.Size = UDim2.new(1, -iconSize - 5, 1, 0)
			label.Position = UDim2.fromOffset(iconSize + 5, 0)
		end
		if image then
			image.Visible = hasIcon
		end
	end
	local function setIcon(icon: string?)
		if icon and not image then
			local created = Theme.CreateIcon(
				content,
				icon,
				UDim2.fromOffset(iconSize, iconSize),
				if props.Stacked then UDim2.fromScale(0.5, 0) else UDim2.fromScale(0, 0.5),
				if props.Stacked then Vector2.new(0.5, 0) else Vector2.new(0, 0.5),
				6
			)
			image = created
		elseif icon and image then
			Theme.SetIcon(image, icon)
		end
		layOut(icon ~= nil)
	end
	setIcon(props.Icon)

	local enabled = true
	local currentTone = props.Tone
	local onActivated = props.OnActivated
	if onActivated then
		button.Activated:Connect(function()
			if enabled then
				onActivated()
			end
		end)
	end
	return {
		Instance = button,
		Label = label,
		SetText = function(text: string)
			label.Text = text
		end,
		SetTone = function(newTone: ToneName)
			currentTone = newTone
			if enabled then
				setToneOf(button, newTone)
			end
		end,
		SetIcon = setIcon,
		SetEnabled = function(newEnabled: boolean)
			enabled = newEnabled
			setToneOf(button, if enabled then currentTone else PRICE_GREY)
		end,
	}
end

-- A raised plate. `accent` colours the outline; without it the outline is ink.
function UiKit.Card(
	parent: Instance,
	size: UDim2,
	position: UDim2?,
	accent: Color3?,
	tone: ToneName?,
	radius: number?
): Frame
	local def = Theme.Tones[tone or "Navy"]
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Size = size
	card.Position = position or UDim2.new()
	card.BorderSizePixel = 0
	card.ZIndex = 4
	Theme.AddCorner(card, radius or 14)
	Theme.AddGradient(card, def.Top, def.Bottom)
	Theme.AddBorderStroke(card, accent, 3.2)
	Theme.AddBevel(card, def.Lip, 5, 0.75)
	card.Parent = parent
	return card
end

-- A sunken dark field: text boxes, bars, chips
function UiKit.Well(
	parent: Instance,
	size: UDim2,
	position: UDim2?,
	anchor: Vector2?,
	radius: number?
): Frame
	local well = Instance.new("Frame")
	well.Name = "Well"
	well.Size = size
	well.Position = position or UDim2.new()
	well.AnchorPoint = anchor or Vector2.zero
	well.BackgroundColor3 = Theme.Palette.Well
	well.BorderSizePixel = 0
	well.ZIndex = 5
	Theme.AddCorner(well, radius or 10)
	Theme.AddBorderStroke(well, nil, 2.8)
	well.Parent = parent
	return well
end

-- One line of text on a slim dark plate that is as wide as the text
function UiKit.Pill(parent: Instance, height: number, accent: Color3?, icon: string?): Pill
	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.Size = UDim2.fromOffset(0, height)
	pill.BackgroundColor3 = Theme.Palette.Well
	pill.BackgroundTransparency = 0.12
	pill.BorderSizePixel = 0
	Theme.AddCorner(pill, math.round(height * 0.34))
	local stroke = Theme.AddBorderStroke(pill, accent, 2.8)
	local label = Instance.new("TextLabel")
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	label.BackgroundTransparency = 1
	label.Font = Theme.Fonts.Title
	label.Text = ""
	label.TextColor3 = WHITE
	label.TextSize = math.round(height * 0.48)
	label.ZIndex = 5
	label.Parent = pill
	Theme.AddTextOutline(label, outlineFor(label.TextSize) * 1.15)
	local side = math.round(height * 0.42)
	local padding = Instance.new("UIPadding")
	padding.PaddingRight = UDim.new(0, side)
	padding.Parent = label
	-- The icon is a bit taller than the plate and hangs over its left end
	local iconSize = math.round(height * 1.3)
	local image: ImageLabel? = nil
	local function setIcon(name: string?)
		if name and not image then
			image = Theme.CreateIcon(
				pill,
				name,
				UDim2.fromOffset(iconSize, iconSize),
				UDim2.new(0, -iconSize * 0.3, 0.5, 0),
				Vector2.new(0, 0.5),
				6
			)
		elseif name and image then
			Theme.SetIcon(image, name)
		end
		if image then
			image.Visible = name ~= nil
		end
		padding.PaddingLeft = UDim.new(0, if name then math.round(iconSize * 0.7) + 6 else side)
	end
	setIcon(icon)
	pill.Parent = parent
	return { Instance = pill, Label = label, Stroke = stroke, SetIcon = setIcon }
end

function UiKit.Bar(
	parent: Instance,
	size: UDim2,
	position: UDim2?,
	tone: ToneName,
	textMax: number?
): Bar
	local well = UiKit.Well(parent, size, position, nil, 9)
	well.Name = "Bar"
	local def = Theme.Tones[tone]
	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.Position = UDim2.fromOffset(3, 3)
	holder.Size = UDim2.new(1, -6, 1, -6)
	holder.BackgroundTransparency = 1
	holder.Parent = well
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BorderSizePixel = 0
	fill.Visible = false
	fill.Parent = holder
	Theme.AddCorner(fill, 7)
	Theme.AddGradient(fill, def.Top, def.Bottom)
	Theme.AddBevel(fill, def.Lip, 3, 0.4)
	local label = UiKit.Text(well, {
		Text = "",
		Size = UDim2.new(1, -10, 1, 0),
		Position = UDim2.fromOffset(5, 0),
		Max = textMax or 16,
		ZIndex = 7,
	})
	local shown = -1
	return {
		Instance = well,
		Fill = fill,
		Set = function(fraction: number, text: string?)
			local clamped = math.clamp(fraction, 0, 1)
			if text then
				label.Text = text
			end
			if clamped == shown then
				return
			end
			-- A sliver narrower than the round corners looks broken
			fill.Visible = clamped > 0
			local target = UDim2.fromScale(math.max(clamped, 0.04), 1)
			if shown < 0 then
				fill.Size = target
			else
				TweenService:Create(
					fill,
					TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ Size = target }
				):Play()
			end
			shown = clamped
		end,
	}
end

-- The round counter in the corner of a button
function UiKit.Badge(parent: Instance, position: UDim2?): Badge
	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = position or UDim2.new(1, -6, 0, 5)
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.Size = UDim2.fromOffset(24, 24)
	badge.BorderSizePixel = 0
	badge.Visible = false
	badge.ZIndex = 12
	Theme.AddCorner(badge, 12)
	local gradient = Theme.AddGradient(badge, Theme.Tones.Red.Top, Theme.Tones.Red.Bottom)
	Theme.AddBorderStroke(badge, nil, 2.6)
	local label = Instance.new("TextLabel")
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.new(0, 24, 1, 0)
	label.BackgroundTransparency = 1
	label.Font = Theme.Fonts.Title
	label.Text = ""
	label.TextColor3 = WHITE
	label.TextSize = 14
	label.Parent = badge
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.Parent = label
	Theme.AddTextOutline(label, 1.8)
	badge.Parent = parent
	return {
		Instance = badge,
		Set = function(text: string?, tone: ToneName?)
			badge.Visible = text ~= nil
			if text then
				label.Text = text
				local def = Theme.Tones[tone or "Red"]
				gradient.Color = ColorSequence.new(def.Top, def.Bottom)
			end
		end,
	}
end

-- A small tilted flag on the corner of a card: NEW!, BEST!, -75%
function UiKit.Ribbon(parent: Instance, text: string, tone: ToneName, right: boolean?): TextLabel
	local def = Theme.Tones[tone]
	local ribbon = Instance.new("Frame")
	ribbon.Name = "Ribbon"
	ribbon.AnchorPoint = Vector2.new(if right then 1 else 0, 0.5)
	ribbon.Position = if right then UDim2.new(1, 7, 0, 7) else UDim2.fromOffset(-7, 7)
	ribbon.Rotation = if right then 5 else -5
	ribbon.AutomaticSize = Enum.AutomaticSize.X
	ribbon.Size = UDim2.fromOffset(0, 26)
	ribbon.BorderSizePixel = 0
	ribbon.ZIndex = 11
	Theme.AddCorner(ribbon, 7)
	Theme.AddGradient(ribbon, def.Top, def.Bottom)
	Theme.AddBorderStroke(ribbon, nil, 2.8)
	Theme.AddBevel(ribbon, def.Lip, 3, 0.4)
	local label = Instance.new("TextLabel")
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.new(0, 0, 1, -2)
	label.BackgroundTransparency = 1
	label.Font = Theme.Fonts.Title
	label.Text = text
	label.TextColor3 = WHITE
	label.TextSize = 14
	label.ZIndex = 12
	label.Parent = ribbon
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 9)
	padding.PaddingRight = UDim.new(0, 9)
	padding.Parent = label
	Theme.AddTextOutline(label, 2)
	ribbon.Parent = parent
	return label
end

-- A player's face in a round frame. Test players have no picture: they get the sneaker.
function UiKit.Headshot(parent: Instance, userId: number, size: number): Frame
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.fromOffset(size, size)
	face.BorderSizePixel = 0
	face.ZIndex = 8
	Theme.AddCorner(face, size / 2)
	Theme.AddGradient(face, WHITE, Theme.Tones.Cyan.Top)
	Theme.AddBorderStroke(face, nil, 3.2)
	if userId > 0 then
		local picture = Instance.new("ImageLabel")
		picture.Name = "Picture"
		picture.Size = UDim2.fromScale(1, 1)
		picture.BackgroundTransparency = 1
		picture.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=100&h=100", userId)
		picture.ZIndex = 9
		Theme.AddCorner(picture, size / 2)
		picture.Parent = face
	else
		Theme.CreateIcon(face, "Sneaker", UDim2.fromScale(1, 1), nil, nil, 9)
	end
	face.Parent = parent
	return face
end

function UiKit.Rays(parent: Instance, color: Color3, transparency: number, size: UDim2?): ImageLabel
	local rays = Instance.new("ImageLabel")
	rays.Name = "Rays"
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.5)
	rays.Size = size or UDim2.fromScale(1, 1)
	rays.BackgroundTransparency = 1
	rays.Image = Theme.Assets.SunburstRays
	rays.ImageColor3 = color
	rays.ImageTransparency = transparency
	rays.ZIndex = 2
	rays.Parent = parent
	return rays
end

function UiKit.List(
	parent: Instance,
	gap: number,
	direction: Enum.FillDirection?,
	alignX: Enum.HorizontalAlignment?
): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = direction or Enum.FillDirection.Vertical
	layout.HorizontalAlignment = alignX or Enum.HorizontalAlignment.Left
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, gap)
	layout.Parent = parent
	return layout
end

-- A grid that is as tall as its cards. The number of columns follows the width: as many as fit at
-- `minWidth`, stretched to fill the row.
function UiKit.Grid(
	parent: Instance,
	minWidth: number,
	height: number,
	gap: number,
	order: number?
): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Grid"
	frame.LayoutOrder = order or 0
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.Size = UDim2.fromScale(1, 0)
	frame.BackgroundTransparency = 1
	frame.ZIndex = 4
	local layout = Instance.new("UIGridLayout")
	layout.CellPadding = UDim2.fromOffset(gap, gap)
	layout.CellSize = UDim2.fromOffset(minWidth, height)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame
	frame.Parent = parent
	local columns = 0
	local function fit()
		-- AbsoluteSize includes the window's UIScale; cells are laid out before it
		local scale = 1
		local node: Instance? = frame
		while node and node:IsA("GuiObject") do
			local uiScale = node:FindFirstChildOfClass("UIScale")
			if uiScale and uiScale.Scale > 0 then
				scale *= uiScale.Scale
			end
			node = node.Parent
		end
		local width = frame.AbsoluteSize.X / scale
		if width < 1 then
			return
		end
		local count = math.max(1, math.floor((width + gap) / (minWidth + gap) + 0.01))
		if count ~= columns then
			columns = count
			layout.FillDirectionMaxCells = count
			layout.CellSize = UDim2.new(1 / count, -gap * (count - 1) / count - 0.5, 0, height)
		end
	end
	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return frame
end

-- Put a UiKit.List inside: without a list the engine lets full-width children run under the scroll bar
function UiKit.Scroll(parent: Instance, size: UDim2, position: UDim2?): ScrollingFrame
	local scroller = Instance.new("ScrollingFrame")
	scroller.Name = "Scroll"
	scroller.Size = size
	scroller.Position = position or UDim2.new()
	scroller.BackgroundTransparency = 1
	scroller.BorderSizePixel = 0
	scroller.CanvasSize = UDim2.new()
	scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroller.ScrollingDirection = Enum.ScrollingDirection.Y
	scroller.ScrollBarThickness = 8
	scroller.ScrollBarImageColor3 = WHITE
	scroller.ScrollBarImageTransparency = 0.35
	scroller.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	scroller.ZIndex = 4
	scroller.Parent = parent
	-- Room for the outlines and tilted ribbons of the outermost cards
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 12)
	padding.PaddingBottom = UDim.new(0, 16)
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = scroller
	return scroller
end

-- A heading above a group of cards
function UiKit.Section(parent: Instance, text: string, order: number, icon: string?): TextLabel
	local row = Instance.new("Frame")
	row.Name = "Section"
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, 34)
	row.BackgroundTransparency = 1
	row.ZIndex = 4
	row.Parent = parent
	local offset = 0
	if icon then
		Theme.CreateIcon(row, icon, UDim2.fromOffset(32, 32), UDim2.fromOffset(0, 1))
		offset = 38
	end
	return UiKit.Text(row, {
		Text = text,
		Size = UDim2.new(1, -offset, 1, 0),
		Position = UDim2.fromOffset(offset, 0),
		AlignX = Enum.TextXAlignment.Left,
		Max = 22,
		Wrap = false,
	})
end

function UiKit.Toggle(
	parent: Instance,
	position: UDim2,
	anchor: Vector2,
	initial: boolean,
	onChanged: (on: boolean) -> ()
): Switch
	local track = Instance.new("TextButton")
	track.Name = "Toggle"
	track.AnchorPoint = anchor
	track.Position = position
	track.Size = UDim2.fromOffset(92, 46)
	track.Text = ""
	track.AutoButtonColor = false
	track.BorderSizePixel = 0
	track.ZIndex = 6
	Theme.AddCorner(track, 14)
	local gradient = Theme.AddGradient(track, WHITE, WHITE)
	Theme.AddBorderStroke(track, nil, 3.2)
	track.Parent = parent
	local label = UiKit.Text(track, {
		Text = "",
		Size = UDim2.fromOffset(44, 40),
		Max = 16,
		ZIndex = 6,
	})
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.Size = UDim2.fromOffset(38, 38)
	knob.AnchorPoint = Vector2.new(0, 0.5)
	knob.BorderSizePixel = 0
	knob.ZIndex = 7
	Theme.AddCorner(knob, 11)
	Theme.AddGradient(knob, WHITE, Color3.fromRGB(206, 218, 242))
	Theme.AddBorderStroke(knob, nil, 3)
	Theme.AddBevel(knob, Theme.Tones.Grey.Bottom, 4, 0)
	knob.Parent = track

	local on = initial
	local function show(instant: boolean)
		local def = Theme.Tones[if on then "Lime" else "Red"]
		gradient.Color = ColorSequence.new(def.Lip:Lerp(def.Bottom, 0.45), def.Bottom)
		label.Text = if on then "ON" else "OFF"
		label.Position = UDim2.fromOffset(if on then 5 else 44, 3)
		local target = UDim2.new(0, if on then 50 else 4, 0.5, 0)
		if instant then
			knob.Position = target
		else
			TweenService:Create(
				knob,
				TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Position = target }
			):Play()
		end
	end
	show(true)
	track.Activated:Connect(function()
		on = not on
		show(false)
		Theme.PlayClick(if on then 1.8 else 1.2)
		onChanged(on)
	end)
	return {
		Instance = track,
		Set = function(newOn: boolean)
			if newOn ~= on then
				on = newOn
				show(true)
			end
		end,
	}
end

-- A 0..1 slider. `format` writes the number at the right end. onChanged gets `final = true` on release.
function UiKit.Slider(
	parent: Instance,
	size: UDim2,
	position: UDim2,
	anchor: Vector2,
	tone: ToneName,
	initial: number,
	format: (value: number) -> string,
	onChanged: (value: number, final: boolean) -> ()
): Slider
	local def = Theme.Tones[tone]
	-- The touch area is taller than the groove it draws
	local area = Instance.new("TextButton")
	area.Name = "Slider"
	area.AnchorPoint = anchor
	area.Position = position
	area.Size = size
	area.BackgroundTransparency = 1
	area.Text = ""
	area.AutoButtonColor = false
	area.ZIndex = 6
	area.Parent = parent
	local VALUE_WIDTH = 58
	local KNOB_WIDTH = 32
	local groove = UiKit.Well(
		area,
		UDim2.new(1, -VALUE_WIDTH - KNOB_WIDTH, 0, 20),
		UDim2.fromScale(0, 0.5),
		Vector2.new(0, 0.5),
		10
	)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.ZIndex = 6
	Theme.AddCorner(fill, 10)
	Theme.AddGradient(fill, def.Top, def.Bottom)
	Theme.AddBevel(fill, def.Lip, 4, 0.4)
	fill.Parent = groove
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(KNOB_WIDTH, 38)
	knob.BorderSizePixel = 0
	knob.ZIndex = 8
	Theme.AddCorner(knob, 10)
	Theme.AddGradient(knob, WHITE, Color3.fromRGB(206, 218, 242))
	Theme.AddBorderStroke(knob, nil, 3)
	Theme.AddBevel(knob, Theme.Tones.Grey.Bottom, 4, 0)
	knob.Parent = groove
	local label = UiKit.Text(area, {
		Text = "",
		Size = UDim2.new(0, VALUE_WIDTH, 1, 0),
		Position = UDim2.fromScale(1, 0),
		Anchor = Vector2.new(1, 0),
		Max = 20,
	})

	local value = initial
	local function show()
		fill.Size = UDim2.fromScale(math.max(value, 0.03), 1)
		knob.Position = UDim2.fromScale(value, 0.5)
		label.Text = format(value)
	end
	show()

	local dragging: RBXScriptConnection? = nil
	local released: RBXScriptConnection? = nil
	local function follow(x: number)
		local width = math.max(1, groove.AbsoluteSize.X)
		local raw = math.clamp((x - groove.AbsolutePosition.X) / width, 0, 1)
		local rounded = math.round(raw * 20) / 20
		if rounded ~= value then
			value = rounded
			show()
			onChanged(value, false)
		end
	end
	local function stopDrag()
		if dragging then
			dragging:Disconnect()
			dragging = nil
		end
		if released then
			released:Disconnect()
			released = nil
		end
	end
	area.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		stopDrag()
		follow(input.Position.X)
		dragging = UserInputService.InputChanged:Connect(function(moved: InputObject)
			if
				moved == input
				or (
					input.UserInputType == Enum.UserInputType.MouseButton1
					and moved.UserInputType == Enum.UserInputType.MouseMovement
				)
			then
				follow(moved.Position.X)
			end
		end)
		released = UserInputService.InputEnded:Connect(function(ended: InputObject)
			if ended == input or ended.UserInputType == input.UserInputType then
				stopDrag()
				Theme.PlayClick()
				onChanged(value, true)
			end
		end)
	end)
	area.Destroying:Once(stopDrag)
	return {
		Instance = area,
		Set = function(newValue: number)
			if not dragging and newValue ~= value then
				value = math.clamp(newValue, 0, 1)
				show()
			end
		end,
	}
end

-- Two to four options side by side; the chosen one is lit
function UiKit.Segmented(
	parent: Instance,
	size: UDim2,
	position: UDim2,
	anchor: Vector2,
	options: { { Id: string, Label: string } },
	initial: string,
	onChanged: (id: string) -> ()
): Choice
	local well = UiKit.Well(parent, size, position, anchor, 13)
	local buttons: { [string]: { Button: TextButton, Gradient: UIGradient, Label: TextLabel } } = {}
	local chosen = initial
	local function show()
		for id, entry in buttons do
			local isChosen = id == chosen
			entry.Button.BackgroundTransparency = if isChosen then 0 else 1
			entry.Label.TextColor3 = if isChosen then WHITE else Theme.Palette.TextMuted
			local lip = entry.Button:FindFirstChild("Lip") :: UIShadow
			lip.Enabled = isChosen
			local gloss = entry.Button:FindFirstChild("Gloss") :: UIShadow
			gloss.Enabled = isChosen
		end
	end
	for index, option in options do
		local button = Instance.new("TextButton")
		button.Name = option.Id
		button.Position = UDim2.new((index - 1) / #options, 4, 0, 4)
		button.Size = UDim2.new(1 / #options, -8, 1, -8)
		button.Text = ""
		button.AutoButtonColor = false
		button.BorderSizePixel = 0
		button.ZIndex = 6
		Theme.AddCorner(button, 10)
		local gradient = Theme.AddGradient(button, Theme.Tones.Lime.Top, Theme.Tones.Lime.Bottom)
		Theme.AddBevel(button, Theme.Tones.Lime.Lip, 4, 0.45)
		local label = UiKit.Text(button, {
			Text = option.Label,
			Size = UDim2.new(1, -6, 1, -6),
			Position = UDim2.fromOffset(3, 1),
			Max = 17,
		})
		button.Parent = well
		buttons[option.Id] = { Button = button, Gradient = gradient, Label = label }
		button.Activated:Connect(function()
			if option.Id ~= chosen then
				chosen = option.Id
				show()
				Theme.PlayClick()
				onChanged(chosen)
			end
		end)
	end
	show()
	return {
		Instance = well,
		Set = function(id: string)
			if id ~= chosen then
				chosen = id
				show()
			end
		end,
	}
end

-- One shared slow spin for the rays behind prizes, only while they are on screen
local spinning: { [GuiObject]: number } = {}
local spinConnection: RBXScriptConnection? = nil

-- M17-06: a gamepad button, drawn as on the connected pad (X on Xbox, a square on PlayStation).
-- It hides itself while the player is not using a gamepad.
function UiKit.PadKey(parent: Instance, keyCode: Enum.KeyCode, size: number): Frame
	local plate = Instance.new("Frame")
	plate.Name = "Pad" .. keyCode.Name
	plate.Size = UDim2.fromOffset(size, size)
	plate.BackgroundColor3 = Theme.Palette.Ink
	plate.BorderSizePixel = 0
	Theme.AddCorner(plate, math.floor(size * 0.34))
	local picture = Instance.new("ImageLabel")
	picture.Name = "Picture"
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = UDim2.fromScale(0.5, 0.5)
	picture.Size = UDim2.fromScale(0.82, 0.82)
	picture.BackgroundTransparency = 1
	picture.ScaleType = Enum.ScaleType.Fit
	picture.Parent = plate

	local function refresh()
		plate.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		picture.Image = UserInputService:GetImageForKeyCode(keyCode)
	end
	local inputChanged = UserInputService:GetPropertyChangedSignal("PreferredInput")
		:Connect(refresh)
	plate.Destroying:Once(function()
		inputChanged:Disconnect()
	end)
	refresh()
	plate.Parent = parent
	return plate
end

function UiKit.Spin(object: GuiObject, degreesPerSecond: number)
	spinning[object] = degreesPerSecond
	object.Destroying:Once(function()
		spinning[object] = nil
		if next(spinning) == nil and spinConnection then
			spinConnection:Disconnect()
			spinConnection = nil
		end
	end)
	if not spinConnection then
		spinConnection = RunService.RenderStepped:Connect(function(dt: number)
			for target, speed in spinning do
				target.Rotation = (target.Rotation + speed * dt) % 360
			end
		end)
	end
end

function UiKit.Robux(price: number): string
	return Theme.RobuxGlyph .. " " .. tostring(price)
end

function UiKit.FormatTime(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	if total >= 86400 then
		return string.format("%dd %dh", total // 86400, total % 86400 // 3600)
	elseif total >= 3600 then
		return string.format("%dh %02dm", total // 3600, total % 3600 // 60)
	end
	return string.format("%d:%02d", total // 60, total % 60)
end

function UiKit.Clear(container: Instance)
	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

return table.freeze(UiKit)
