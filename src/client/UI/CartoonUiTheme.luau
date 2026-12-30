--!strict
-- M17-01: the game's one visual language, "stud cartoon" (first version M10-23).
--   - Real round studs on every button and header, a thick dark ink outline, a chunky lip at the bottom
--   - One heavy typeface (Fonts.Title) with an ink outline; Fonts.Body for longer text
--   - Colours come as Tones: a light top, a deep bottom and a dark lip
--   - Icons are names ("Gear", "Quest"...) from three uploaded sheets (scripts/ui_icons)
-- Low-level styling only. Ready-made buttons, cards and bars are in UiKit, windows in WindowKit.

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

export type ToneName =
	"Lime"
	| "Cyan"
	| "Blue"
	| "Gold"
	| "Orange"
	| "Pink"
	| "Purple"
	| "Red"
	| "Grey"
	| "Navy"

export type Tone = {
	Top: Color3,
	Bottom: Color3,
	-- The dark edge under a button, also used for quiet accents
	Lip: Color3,
}

local Assets = table.freeze({
	StudTile = "rbxassetid://80048185642449",
	StripeTile = "rbxassetid://95847599150000",
	-- White rays that fade out; tint with ImageColor3
	SunburstRays = "rbxassetid://113210393463499",
	-- Painted icons from M10-23, still used by the prize wheel
	ShopCart = "rbxassetid://90969816603148",
	IndexBook = "rbxassetid://104525467740750",
	Sneaker = "rbxassetid://114726578154438",
	CashStack = "rbxassetid://93821414053789",
	StarWheel = "rbxassetid://136508026710597",
	PetBunny = "rbxassetid://94554607124664",
	RobuxTag = "rbxassetid://90733143727702",
	HomeHouse = "rbxassetid://83266338701792",
	MusicDance = "rbxassetid://78751706981047",
	GearBat = "rbxassetid://122263430049089",
	TapHand = "rbxassetid://86119968245084",
})

-- Each sheet is 4x4 icons of 256 px, in reading order
local ICON_SIZE = 256
local ICONS_PER_ROW = 4
local ICON_SHEETS: { { Image: string, Names: { string } } } = {
	{
		Image = "rbxassetid://113045527673536",
		Names = {
			"Gear",
			"Quest",
			"Gift",
			"Egg",
			"Lock",
			"Check",
			"Trophy",
			"Clock",
			"Bolt",
			"Shield",
			"Crown",
			"Star",
			"Clover",
			"Flame",
			"Ticket",
			"Friends",
		},
	},
	{
		Image = "rbxassetid://82295842965983",
		Names = {
			"Speaker",
			"Screen",
			"Gamepad",
			"Magnet",
			"Cabbage",
			"GoldCabbage",
			"Paw",
			"Evolve",
			"Enchant",
			"Coin",
			"Potion",
			"Rocket",
			"Trap",
			"Slide",
			"Dash",
			"Info",
		},
	},
	{
		Image = "rbxassetid://117780354331137",
		Names = {
			"Cart",
			"Book",
			"Sneaker",
			"Cash",
			"Wheel",
			"Bunny",
			"Hare",
			"House",
			"Music",
			"Bat",
			"Sale",
			"Box",
			"Heart",
			"Flag",
			"Plus",
			"Hand",
		},
	},
	{
		-- Only the coloured part of an icon, in white: TintIcon draws it over the icon
		Image = "rbxassetid://97666595252961",
		Names = { "SneakerTint", "MusicTint" },
	},
}

type IconPlace = { Image: string, Offset: Vector2 }
local iconPlaces: { [string]: IconPlace } = {}
for _, sheet in ICON_SHEETS do
	for index, name in sheet.Names do
		local column = (index - 1) % ICONS_PER_ROW
		local row = (index - 1) // ICONS_PER_ROW
		iconPlaces[name] = {
			Image = sheet.Image,
			Offset = Vector2.new(column * ICON_SIZE, row * ICON_SIZE),
		}
	end
end

local INK = Color3.fromRGB(23, 19, 31)
local WHITE = Color3.new(1, 1, 1)

local Tones: { [ToneName]: Tone } = {
	Lime = {
		Top = Color3.fromRGB(150, 255, 70),
		Bottom = Color3.fromRGB(58, 205, 30),
		Lip = Color3.fromRGB(24, 122, 20),
	},
	Cyan = {
		Top = Color3.fromRGB(90, 232, 255),
		Bottom = Color3.fromRGB(20, 160, 245),
		Lip = Color3.fromRGB(10, 92, 170),
	},
	Blue = {
		Top = Color3.fromRGB(116, 172, 255),
		Bottom = Color3.fromRGB(52, 96, 242),
		Lip = Color3.fromRGB(26, 48, 156),
	},
	Gold = {
		Top = Color3.fromRGB(255, 232, 80),
		Bottom = Color3.fromRGB(255, 170, 20),
		Lip = Color3.fromRGB(190, 100, 0),
	},
	Orange = {
		Top = Color3.fromRGB(255, 190, 80),
		Bottom = Color3.fromRGB(255, 112, 30),
		Lip = Color3.fromRGB(176, 58, 8),
	},
	Pink = {
		Top = Color3.fromRGB(255, 140, 236),
		Bottom = Color3.fromRGB(228, 50, 190),
		Lip = Color3.fromRGB(140, 16, 120),
	},
	Purple = {
		Top = Color3.fromRGB(206, 140, 255),
		Bottom = Color3.fromRGB(136, 62, 245),
		Lip = Color3.fromRGB(78, 24, 160),
	},
	Red = {
		Top = Color3.fromRGB(255, 118, 118),
		Bottom = Color3.fromRGB(228, 38, 54),
		Lip = Color3.fromRGB(138, 12, 30),
	},
	Grey = {
		Top = Color3.fromRGB(172, 184, 212),
		Bottom = Color3.fromRGB(108, 120, 154),
		Lip = Color3.fromRGB(62, 70, 100),
	},
	Navy = {
		Top = Color3.fromRGB(80, 98, 176),
		Bottom = Color3.fromRGB(52, 62, 124),
		Lip = Color3.fromRGB(28, 34, 76),
	},
}

local Palette = table.freeze({
	Ink = INK,
	WindowTop = Color3.fromRGB(52, 66, 130),
	WindowBottom = Color3.fromRGB(30, 36, 82),
	-- Sunken fields inside a window: bars, text boxes, chips
	Well = Color3.fromRGB(20, 23, 52),
	TextSoft = Color3.fromRGB(204, 216, 246),
	TextMuted = Color3.fromRGB(146, 160, 206),
	TextGold = Color3.fromRGB(255, 228, 92),
	Scrim = Color3.fromRGB(12, 12, 34),

	OutlineBlack = INK,
	OutlineGreen = Tones.Lime.Lip,
	OutlineCyan = Tones.Cyan.Lip,
	OutlineGold = Tones.Gold.Lip,
	OutlinePurple = Tones.Purple.Lip,
	OutlineOrange = Tones.Orange.Lip,
	OutlineRed = Tones.Red.Lip,

	LimeTop = Tones.Lime.Top,
	LimeBottom = Tones.Lime.Bottom,
	CyanTop = Tones.Cyan.Top,
	CyanBottom = Tones.Cyan.Bottom,
	GoldTop = Tones.Gold.Top,
	GoldBottom = Tones.Gold.Bottom,
	PurpleTop = Tones.Purple.Top,
	PurpleBottom = Tones.Purple.Bottom,
	OrangeTop = Tones.Orange.Top,
	OrangeBottom = Tones.Orange.Bottom,
	PinkTop = Tones.Pink.Top,
	PinkBottom = Tones.Pink.Bottom,
	RedTop = Tones.Red.Top,
	RedBottom = Tones.Red.Bottom,

	ModalBg = Color3.fromRGB(34, 40, 90),
	CardBgTop = Tones.Navy.Top,
	CardBgBottom = Tones.Navy.Bottom,
	CashNeonGreen = Color3.fromRGB(100, 255, 82),
})

local Fonts = table.freeze({
	Title = Enum.Font.GothamBlack,
	Body = Enum.Font.GothamBold,
	-- Slanted digits for the player's money and power
	Number = Font.new(
		"rbxasset://fonts/families/Montserrat.json",
		Enum.FontWeight.Heavy,
		Enum.FontStyle.Italic
	),
})

local LIP_HEIGHT = 6
local GLOSS_HEIGHT = 3
local CLICK_SOUND = "rbxasset://sounds/volume_slider.ogg"

local CartoonUiTheme = {
	Assets = Assets,
	Palette = Palette,
	Tones = Tones,
	Fonts = Fonts,
	-- Roblox draws this character as the Robux symbol
	RobuxGlyph = utf8.char(0xE002),
}

local clickSound: Sound? = nil

-- One shared tick for every button. The settings window's sound volume also covers it.
function CartoonUiTheme.PlayClick(pitch: number?)
	local sound = clickSound
	if not sound then
		sound = Instance.new("Sound")
		local created = sound :: Sound
		created.Name = "UiClick"
		created.SoundId = CLICK_SOUND
		created.Volume = 0.45
		created.Parent = SoundService
		clickSound = created
	end
	local click = sound :: Sound
	click.PlaybackSpeed = pitch or 1.5
	click:Play()
end

function CartoonUiTheme.AddCorner(parent: GuiObject, radius: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
	return c
end

function CartoonUiTheme.AddBorderStroke(
	parent: GuiObject,
	color: Color3?,
	thickness: number?,
	transparency: number?
): UIStroke
	local st = Instance.new("UIStroke")
	st.Color = color or INK
	st.Thickness = thickness or 3.5
	st.Transparency = transparency or 0
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.LineJoinMode = Enum.LineJoinMode.Round
	st.Parent = parent
	return st
end

function CartoonUiTheme.AddTextOutline(
	label: TextLabel | TextButton | TextBox,
	thickness: number?,
	color: Color3?
): UIStroke
	label.TextStrokeTransparency = 1
	local st = Instance.new("UIStroke")
	st.Color = color or INK
	st.Thickness = thickness or 3.0
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	st.LineJoinMode = Enum.LineJoinMode.Round
	st.Parent = label
	return st
end

function CartoonUiTheme.AddGradient(
	parent: GuiObject,
	topColor: Color3,
	bottomColor: Color3,
	rotation: number?
): UIGradient
	parent.BackgroundColor3 = WHITE
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(topColor, bottomColor)
	grad.Rotation = rotation or 90
	grad.Parent = parent
	return grad
end

-- A hard band along the inner bottom edge (or the top edge when `offset` is positive)
local function addInset(parent: GuiObject, offset: number, color: Color3, transparency: number)
	local band = Instance.new("UIShadow")
	band.Name = if offset < 0 then "Lip" else "Gloss"
	band.Inset = true
	band.BlurRadius = UDim.new(0, 0)
	band.Offset = UDim2.fromOffset(0, offset)
	band.Color = color
	band.Transparency = transparency
	band.Parent = parent
	return band
end

-- The chunky bottom lip and the bright top edge that make a flat frame look like a toy brick
function CartoonUiTheme.AddBevel(
	parent: GuiObject,
	lipColor: Color3,
	lipHeight: number?,
	glossTransparency: number?
): UIShadow
	addInset(parent, GLOSS_HEIGHT, WHITE, glossTransparency or 0.45)
	return addInset(parent, -(lipHeight or LIP_HEIGHT), lipColor, 0)
end

function CartoonUiTheme.AddDropShadow(parent: GuiObject, blur: number?, offsetY: number?)
	local shadow = Instance.new("UIShadow")
	shadow.Name = "DropShadow"
	shadow.BlurRadius = UDim.new(0, blur or 26)
	shadow.Offset = UDim2.fromOffset(0, offsetY or 12)
	shadow.Color = Color3.new(0, 0, 0)
	shadow.Transparency = 0.45
	shadow.Parent = parent
	return shadow
end

function CartoonUiTheme.AddButtonBounce(btn: GuiButton)
	local scale = btn:FindFirstChildOfClass("UIScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Scale = 1
		scale.Parent = btn
	end
	local s = scale :: UIScale
	local hoverInfo = TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local pressInfo = TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local function to(target: number, info: TweenInfo)
		TweenService:Create(s, info, { Scale = target }):Play()
	end

	local conns: { RBXScriptConnection } = {
		btn.MouseEnter:Connect(function()
			to(1.04, hoverInfo)
		end),
		btn.MouseLeave:Connect(function()
			to(1, pressInfo)
		end),
		btn.SelectionGained:Connect(function()
			to(1.04, hoverInfo)
		end),
		btn.SelectionLost:Connect(function()
			to(1, pressInfo)
		end),
		btn.MouseButton1Down:Connect(function()
			to(0.93, pressInfo)
		end),
		btn.MouseButton1Up:Connect(function()
			to(1.02, hoverInfo)
		end),
		btn.Activated:Connect(function()
			CartoonUiTheme.PlayClick()
		end),
	}
	btn.Destroying:Once(function()
		for _, conn in conns do
			conn:Disconnect()
		end
		table.clear(conns)
	end)
end

-- Tiled studs over the parent's colour. Clipped to the parent's round corners.
function CartoonUiTheme.AddStudSurface(
	parent: GuiObject,
	cornerRadius: number,
	studAlpha: number?,
	tileSizePx: number?,
	_addStripes: boolean?
): Frame
	local clip = Instance.new("Frame")
	clip.Name = "StudSurface"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	clip.BorderSizePixel = 0
	clip.ZIndex = 1
	clip.Parent = parent
	CartoonUiTheme.AddCorner(clip, cornerRadius)

	local ts = tileSizePx or 24
	local stud = Instance.new("ImageLabel")
	stud.Name = "StudTile"
	stud.Size = UDim2.fromScale(1, 1)
	stud.BackgroundTransparency = 1
	stud.Image = Assets.StudTile
	stud.ImageTransparency = studAlpha or 0.42
	stud.ScaleType = Enum.ScaleType.Tile
	stud.TileSize = UDim2.fromOffset(ts, ts)
	stud.ZIndex = clip.ZIndex
	stud.Parent = clip
	CartoonUiTheme.AddCorner(stud, cornerRadius)
	return clip
end

function CartoonUiTheme.StyleStudButton(
	btn: TextButton,
	topColor: Color3,
	bottomColor: Color3,
	_borderColor: Color3?,
	cornerRadius: number?,
	studAlpha: number?
)
	local radius = cornerRadius or 12
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	CartoonUiTheme.AddCorner(btn, radius)
	CartoonUiTheme.AddGradient(btn, topColor, bottomColor, 90)
	CartoonUiTheme.AddBorderStroke(btn, INK, 3.5, 0)
	CartoonUiTheme.AddStudSurface(btn, radius, studAlpha or 0.45, 22)
	CartoonUiTheme.AddBevel(btn, bottomColor:Lerp(Color3.new(0, 0, 0), 0.42))
	CartoonUiTheme.AddButtonBounce(btn)
end

-- `icon` is a name from the sheets above, or a plain rbxassetid
function CartoonUiTheme.SetIcon(image: ImageLabel, icon: string)
	local place = iconPlaces[icon]
	if place then
		image.Image = place.Image
		image.ImageRectOffset = place.Offset
		image.ImageRectSize = Vector2.new(ICON_SIZE, ICON_SIZE)
	else
		image.Image = icon
		image.ImageRectOffset = Vector2.zero
		image.ImageRectSize = Vector2.zero
	end
end

function CartoonUiTheme.CreateIcon(
	parent: Instance,
	icon: string,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	zIndex: number?
): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = "Icon"
	image.AnchorPoint = anchorPoint or Vector2.zero
	image.Position = position or UDim2.new()
	image.Size = size
	image.BackgroundTransparency = 1
	image.ScaleType = Enum.ScaleType.Fit
	image.ZIndex = zIndex or 5
	CartoonUiTheme.SetIcon(image, icon)
	image.Parent = parent
	return image
end

-- Recolours the main part of an icon that has a "<name>Tint" picture; other icons stay as they are
function CartoonUiTheme.TintIcon(image: ImageLabel, icon: string, color: Color3)
	local tintName = icon .. "Tint"
	if not iconPlaces[tintName] then
		return
	end
	local tint = CartoonUiTheme.CreateIcon(
		image,
		tintName,
		UDim2.fromScale(1, 1),
		nil,
		nil,
		image.ZIndex + 1
	)
	tint.Name = "Tint"
	tint.ImageColor3 = color
end

function CartoonUiTheme.CreateDarkModal(parent: Instance, name: string, size: UDim2): Frame
	local modal = Instance.new("Frame")
	modal.Name = name
	modal.Size = size
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.BorderSizePixel = 0
	modal.Parent = parent
	CartoonUiTheme.AddCorner(modal, 18)
	CartoonUiTheme.AddGradient(modal, Palette.WindowTop, Palette.WindowBottom)
	CartoonUiTheme.AddBorderStroke(modal, INK, 5, 0)
	CartoonUiTheme.AddStudSurface(modal, 18, 0.84, 34)
	CartoonUiTheme.AddDropShadow(modal)
	return modal
end

return table.freeze(CartoonUiTheme)
