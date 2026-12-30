--!strict
-- [DEV 3] Shared building blocks for the monetization screens: one responsive modal frame, labels
-- and buttons in the CartoonUiTheme style. Only one of these modals is open at a time.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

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
	TextSize: number?, -- omitted = TextScaled
	Font: Enum.Font?,
	AlignX: Enum.TextXAlignment?,
	AlignY: Enum.TextYAlignment?,
	Outline: number?, -- 0 = none
	LayoutOrder: number?,
	ZIndex: number?,
}

export type ButtonTone = "Lime" | "Gold" | "Cyan" | "Pink" | "Purple" | "Red" | "Grey"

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

local HEADER_HEIGHT = 58
local MAX_TITLE_TEXT_SIZE = 28
local VIEWPORT_FILL_X = 0.94
local VIEWPORT_FILL_Y = 0.92
local MIN_WINDOW_WIDTH = 560
local BODY_BLEED = 6

local TONES: { [string]: { Color3 } } = {
	Lime = { Theme.Palette.LimeTop, Theme.Palette.LimeBottom, Theme.Palette.OutlineGreen },
	Gold = { Theme.Palette.GoldTop, Theme.Palette.GoldBottom, Theme.Palette.OutlineGold },
	Cyan = { Theme.Palette.CyanTop, Theme.Palette.CyanBottom, Theme.Palette.OutlineCyan },
	Pink = { Theme.Palette.PinkTop, Theme.Palette.PinkBottom, Theme.Palette.OutlinePurple },
	Purple = { Theme.Palette.PurpleTop, Theme.Palette.PurpleBottom, Theme.Palette.OutlinePurple },
	Red = { Theme.Palette.RedTop, Theme.Palette.RedBottom, Theme.Palette.OutlineRed },
	Grey = {
		Color3.fromRGB(102, 112, 128),
		Color3.fromRGB(68, 76, 90),
		Theme.Palette.OutlineBlack,
	},
}

local openModal: Modal? = nil
local playerListHiders: { [ScreenGui]: boolean } = {}

local MonetizationUi = {}

function MonetizationUi.Label(parent: Instance, props: LabelProps): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = props.Size
	label.Position = props.Position or UDim2.new()
	label.AnchorPoint = props.AnchorPoint or Vector2.zero
	label.Font = props.Font or Enum.Font.FredokaOne
	label.Text = props.Text
	label.TextColor3 = props.Color or Color3.fromRGB(255, 255, 255)
	label.TextWrapped = true
	label.TextXAlignment = props.AlignX or Enum.TextXAlignment.Center
	label.TextYAlignment = props.AlignY or Enum.TextYAlignment.Center
	label.LayoutOrder = props.LayoutOrder or 0
	label.ZIndex = props.ZIndex or 6
	if props.TextSize then
		label.TextSize = props.TextSize
	else
		label.TextScaled = true
	end
	label.Parent = parent
	local outline = props.Outline or 2.2
	if outline > 0 then
		Theme.AddTextOutline(label, outline, Theme.Palette.OutlineBlack)
	end
	return label
end

function MonetizationUi.Button(parent: Instance, props: ButtonProps): (TextButton, TextLabel)
	local tone = TONES[props.Tone]
	local button = Instance.new("TextButton")
	button.Size = props.Size
	button.Position = props.Position or UDim2.new()
	button.AnchorPoint = props.AnchorPoint or Vector2.zero
	button.Text = ""
	button.LayoutOrder = props.LayoutOrder or 0
	button.ZIndex = props.ZIndex or 5
	button.Parent = parent
	Theme.StyleStudButton(button, tone[1], tone[2], tone[3], 10, 0.42)
	local label = MonetizationUi.Label(button, {
		Text = props.Text,
		Size = UDim2.new(1, -12, 1, -8),
		Position = UDim2.fromOffset(6, 4),
		ZIndex = button.ZIndex + 3,
		Outline = 2.4,
	})
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 24
	limit.Parent = label
	local onActivated = props.OnActivated
	if onActivated then
		button.Activated:Connect(function()
			onActivated()
		end)
	end
	return button, label
end

function MonetizationUi.Card(parent: Instance, size: UDim2, accent: Color3): Frame
	local card = Instance.new("Frame")
	card.Size = size
	card.BorderSizePixel = 0
	card.ZIndex = 4
	card.Parent = parent
	Theme.AddCorner(card, 12)
	Theme.AddGradient(card, Theme.Palette.CardBgTop, Theme.Palette.CardBgBottom, 90)
	Theme.AddBorderStroke(card, accent, 3, 0)
	return card
end

function MonetizationUi.Scroller(
	parent: Instance,
	size: UDim2,
	position: UDim2,
	direction: Enum.FillDirection
): ScrollingFrame
	local horizontal = direction == Enum.FillDirection.Horizontal
	local scroller = Instance.new("ScrollingFrame")
	scroller.Size = size
	scroller.Position = position
	scroller.BackgroundTransparency = 1
	scroller.BorderSizePixel = 0
	scroller.CanvasSize = UDim2.new()
	scroller.AutomaticCanvasSize = if horizontal then Enum.AutomaticSize.X else Enum.AutomaticSize.Y
	scroller.ScrollingDirection = if horizontal
		then Enum.ScrollingDirection.X
		else Enum.ScrollingDirection.Y
	scroller.ScrollBarThickness = 7
	scroller.ScrollBarImageColor3 = Theme.Palette.GoldTop
	scroller.ZIndex = 4
	scroller.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = direction
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 10)
	layout.Parent = scroller
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 5)
	padding.PaddingLeft = UDim.new(0, 5)
	padding.PaddingRight = UDim.new(0, 12)
	padding.PaddingBottom = UDim.new(0, 12)
	padding.Parent = scroller
	return scroller
end

function MonetizationUi.Clear(container: Instance)
	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

-- Roblox draws its player list above every ScreenGui, where it would cover the right side of a wide
-- window (and its close button). Windows hide the list for as long as they are open.
function MonetizationUi.SetPlayerListHidden(gui: ScreenGui, hidden: boolean)
	playerListHiders[gui] = if hidden then true else nil
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, next(playerListHiders) == nil)
end

function MonetizationUi.FormatTime(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	if total >= 86400 then
		return string.format("%dd %dh", total // 86400, total % 86400 // 3600)
	elseif total >= 3600 then
		return string.format("%dh %02dm", total // 3600, total % 3600 // 60)
	end
	return string.format("%02d:%02d", total // 60, total % 60)
end

-- `size` is the design size in pixels. On small screens the window shrinks instead of being scaled
-- down, so buttons stay thumb-sized; content that needs more than the window's height scrolls.
function MonetizationUi.CreateModal(
	name: string,
	title: string,
	size: Vector2,
	tone: ButtonTone,
	displayOrder: number,
	minBodyHeight: number
): Modal
	local colors = TONES[tone]
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = displayOrder
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local scrim = Instance.new("TextButton")
	scrim.Name = "Scrim"
	-- Oversized so the dimming also covers the safe-area margins
	scrim.AnchorPoint = Vector2.new(0.5, 0.5)
	scrim.Position = UDim2.fromScale(0.5, 0.5)
	scrim.Size = UDim2.fromScale(1.5, 1.5)
	scrim.BackgroundColor3 = Color3.new()
	scrim.BackgroundTransparency = 0.45
	scrim.Text = ""
	scrim.AutoButtonColor = false
	scrim.Parent = gui

	local frame = Instance.new("Frame")
	frame.Name = "Window"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromOffset(size.X, size.Y)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.ZIndex = 2
	frame.Parent = gui
	Theme.AddCorner(frame, 16)
	Theme.AddGradient(frame, Theme.Palette.CardBgTop, Theme.Palette.CardBgBottom, 90)
	Theme.AddBorderStroke(frame, Theme.Palette.OutlineBlack, 4, 0)

	local scale = Instance.new("UIScale")
	scale.Parent = frame

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, HEADER_HEIGHT)
	header.BorderSizePixel = 0
	header.ZIndex = 3
	header.Parent = frame
	Theme.AddCorner(header, 14)
	Theme.AddGradient(header, colors[1], colors[2], 90)
	Theme.AddBorderStroke(header, Theme.Palette.OutlineBlack, 3.2, 0)

	local titleLabel = MonetizationUi.Label(header, {
		Text = title,
		Size = UDim2.new(1, -84, 1, -14),
		Position = UDim2.fromOffset(18, 7),
		AlignX = Enum.TextXAlignment.Left,
		Outline = 3,
	})
	local titleLimit = Instance.new("UITextSizeConstraint")
	titleLimit.MaxTextSize = MAX_TITLE_TEXT_SIZE
	titleLimit.Parent = titleLabel

	-- The scroller is BODY_BLEED wider than the body on every side so card outlines are not clipped
	local bodyScroller = Instance.new("ScrollingFrame")
	bodyScroller.Name = "BodyScroller"
	bodyScroller.Size = UDim2.new(1, -28 + 2 * BODY_BLEED, 1, -HEADER_HEIGHT - 26 + 2 * BODY_BLEED)
	bodyScroller.Position = UDim2.fromOffset(14 - BODY_BLEED, HEADER_HEIGHT + 14 - BODY_BLEED)
	bodyScroller.BackgroundTransparency = 1
	bodyScroller.BorderSizePixel = 0
	bodyScroller.ScrollingDirection = Enum.ScrollingDirection.Y
	bodyScroller.ScrollBarImageColor3 = Theme.Palette.GoldTop
	bodyScroller.ZIndex = 3
	bodyScroller.Parent = frame

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Position = UDim2.fromOffset(BODY_BLEED, BODY_BLEED)
	body.BackgroundTransparency = 1
	body.ZIndex = 3
	body.Parent = bodyScroller

	local callbacks: { (boolean) -> () } = {}
	local isOpen = false

	-- Sizes the window for the current screen and returns the scale it should be shown at.
	local function fitWindow(): number
		local camera = Workspace.CurrentCamera
		local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		local topInset = GuiService:GetGuiInset()
		local availableX = viewport.X * VIEWPORT_FILL_X
		local availableY = (viewport.Y - topInset.Y) * VIEWPORT_FILL_Y
		-- Only screens narrower than any landscape phone need real scaling
		local fitted = math.min(1, availableX / math.min(size.X, MIN_WINDOW_WIDTH))
		local height = math.min(size.Y, availableY / fitted)
		frame.Size = UDim2.fromOffset(math.min(size.X, availableX / fitted), height)

		local visibleHeight = height - HEADER_HEIGHT - 26
		local bodyHeight = math.max(visibleHeight, minBodyHeight)
		local scrolls = bodyHeight > visibleHeight
		body.Size = UDim2.new(1, -2 * BODY_BLEED - (if scrolls then 8 else 0), 0, bodyHeight)
		bodyScroller.CanvasSize = UDim2.fromOffset(0, bodyHeight + 2 * BODY_BLEED)
		bodyScroller.ScrollingEnabled = scrolls
		bodyScroller.ScrollBarThickness = if scrolls then 8 else 0
		return fitted
	end

	local modal: Modal
	local function setOpen(open: boolean)
		if open == isOpen then
			return
		end
		if open and openModal and openModal ~= modal then
			openModal.SetOpen(false)
		end
		isOpen = open
		openModal = if open then modal else nil
		gui.Enabled = open
		MonetizationUi.SetPlayerListHidden(gui, open)
		if open then
			local target = fitWindow()
			bodyScroller.CanvasPosition = Vector2.zero
			scale.Scale = target * 0.9
			TweenService:Create(
				scale,
				TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = target }
			):Play()
		end
		for _, callback in callbacks do
			callback(open)
		end
	end

	modal = {
		Gui = gui,
		Body = body,
		TitleLabel = titleLabel,
		SetOpen = setOpen,
		IsOpen = function(): boolean
			return isOpen
		end,
		OnOpenChanged = function(callback: (boolean) -> ())
			table.insert(callbacks, callback)
		end,
	}

	MonetizationUi.Button(header, {
		Text = "X",
		Tone = "Red",
		AnchorPoint = Vector2.new(1, 0.5),
		Size = UDim2.fromOffset(52, 52),
		Position = UDim2.new(1, -5, 0.5, 0),
		OnActivated = function()
			setOpen(false)
		end,
	})
	scrim.Activated:Connect(function(input: InputObject)
		-- Clicks on empty parts of the window fall through to the scrim and must not close it
		local offset = Vector2.new(input.Position.X, input.Position.Y) - frame.AbsolutePosition
		local windowSize = frame.AbsoluteSize
		local inside = offset.X >= 0
			and offset.Y >= 0
			and offset.X <= windowSize.X
			and offset.Y <= windowSize.Y
		if not inside then
			setOpen(false)
		end
	end)

	local camera = Workspace.CurrentCamera
	if camera then
		local connection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			if isOpen then
				scale.Scale = fitWindow()
			end
		end)
		gui.Destroying:Once(function()
			connection:Disconnect()
		end)
	end
	return modal
end

return table.freeze(MonetizationUi)
