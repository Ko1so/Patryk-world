--!strict
-- The older building blocks of the offer, gift, lab and wheel screens. Since M17-01 a thin layer over
-- UiKit and WindowKit: same look, same one-window-at-a-time rule. New windows use WindowKit directly.

local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)
local WindowKit = require(script.Parent:WaitForChild("WindowKit") :: ModuleScript)

export type Modal = {
	Gui: ScreenGui,
	Body: Frame,
	TitleLabel: TextLabel,
	SetOpen: (open: boolean) -> (),
	IsOpen: () -> boolean,
	OnOpenChanged: (callback: (open: boolean) -> ()) -> (),
}

export type LabelProps = {
	Text: string,
	Size: UDim2,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	Color: Color3?,
	TextSize: number?, -- the largest size; long text shrinks. Omitted = fills the box
	Font: Enum.Font?,
	AlignX: Enum.TextXAlignment?,
	AlignY: Enum.TextYAlignment?,
	Outline: number?, -- 0 = none
	LayoutOrder: number?,
	ZIndex: number?,
}

export type ButtonTone = Theme.ToneName

export type ButtonProps = {
	Text: string,
	Tone: ButtonTone,
	Size: UDim2,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	ZIndex: number?,
	OnActivated: (() -> ())?,
}

local LARGEST_TEXT = 40
local BUTTON_TEXT = 23
local BODY_TOP = 12
local BODY_BLEED = 6

local MonetizationUi = {
	SetPlayerListHidden = WindowKit.SetPlayerListHidden,
	FormatTime = UiKit.FormatTime,
	Clear = UiKit.Clear,
}

function MonetizationUi.Label(parent: Instance, props: LabelProps): TextLabel
	return UiKit.Text(parent, {
		Text = props.Text,
		Size = props.Size,
		Position = props.Position,
		Anchor = props.AnchorPoint,
		Color = props.Color,
		Max = props.TextSize or LARGEST_TEXT,
		-- Labels that grow with their text cannot also shrink it
		Fixed = props.Size.Y == UDim.new(0, 0),
		Body = props.Font ~= nil and props.Font ~= Theme.Fonts.Title,
		AlignX = props.AlignX,
		AlignY = props.AlignY,
		Outline = props.Outline or (if props.TextSize then nil else 2.6),
		Order = props.LayoutOrder,
		ZIndex = props.ZIndex or 6,
	})
end

function MonetizationUi.Button(parent: Instance, props: ButtonProps): (TextButton, TextLabel)
	local button = UiKit.Button(parent, {
		Text = props.Text,
		Tone = props.Tone,
		Size = props.Size,
		Position = props.Position,
		Anchor = props.AnchorPoint,
		Order = props.LayoutOrder,
		ZIndex = props.ZIndex,
		Max = BUTTON_TEXT,
		OnActivated = props.OnActivated,
	})
	return button.Instance, button.Label
end

function MonetizationUi.Card(parent: Instance, size: UDim2, accent: Color3): Frame
	return UiKit.Card(parent, size, nil, accent)
end

function MonetizationUi.Scroller(
	parent: Instance,
	size: UDim2,
	position: UDim2,
	direction: Enum.FillDirection
): ScrollingFrame
	local scroller = UiKit.Scroll(parent, size, position)
	if direction == Enum.FillDirection.Horizontal then
		scroller.AutomaticCanvasSize = Enum.AutomaticSize.X
		scroller.ScrollingDirection = Enum.ScrollingDirection.X
	end
	UiKit.List(scroller, 12, direction)
	return scroller
end

-- `size` is the design size in pixels; content that needs more than the window's height scrolls
function MonetizationUi.CreateModal(
	name: string,
	title: string,
	size: Vector2,
	tone: ButtonTone,
	displayOrder: number,
	minBodyHeight: number,
	icon: string?
): Modal
	local window = WindowKit.Create({
		Name = name,
		Title = title,
		Icon = icon or "Sale",
		Tone = tone,
		Size = size,
		DisplayOrder = displayOrder,
	})

	-- The scroller is wider than the body on every side so card outlines are not clipped
	local bodyScroller = Instance.new("ScrollingFrame")
	bodyScroller.Name = "BodyScroller"
	bodyScroller.Size = UDim2.fromScale(1, 1)
	bodyScroller.BackgroundTransparency = 1
	bodyScroller.BorderSizePixel = 0
	bodyScroller.CanvasSize = UDim2.new()
	bodyScroller.ScrollingDirection = Enum.ScrollingDirection.Y
	bodyScroller.ScrollBarImageColor3 = Color3.new(1, 1, 1)
	bodyScroller.ScrollBarImageTransparency = 0.35
	bodyScroller.ZIndex = 3
	bodyScroller.Parent = window.Content

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Position = UDim2.fromOffset(BODY_BLEED, BODY_TOP)
	body.BackgroundTransparency = 1
	body.ZIndex = 3
	body.Parent = bodyScroller

	window.OnFit(function(contentSize: Vector2)
		local visibleHeight = contentSize.Y - BODY_TOP - BODY_BLEED
		local bodyHeight = math.max(visibleHeight, minBodyHeight)
		local scrolls = bodyHeight > visibleHeight
		body.Size = UDim2.new(1, -2 * BODY_BLEED - (if scrolls then 10 else 0), 0, bodyHeight)
		bodyScroller.CanvasSize = UDim2.fromOffset(0, bodyHeight + BODY_TOP + BODY_BLEED)
		bodyScroller.ScrollingEnabled = scrolls
		bodyScroller.ScrollBarThickness = if scrolls then 8 else 0
	end)
	window.OnOpenChanged(function(open)
		if open then
			bodyScroller.CanvasPosition = Vector2.zero
		end
	end)

	return {
		Gui = window.Gui,
		Body = body,
		TitleLabel = window.TitleLabel,
		SetOpen = window.SetOpen,
		IsOpen = window.IsOpen,
		OnOpenChanged = window.OnOpenChanged,
	}
end

return table.freeze(MonetizationUi)
