--!strict
-- Shared Studded Cartoon Simulator UI Theme Library (M10-23)
-- Delivers the cohesive Roblox Simulator visual language across all Pupupomppu UIs:
--   - Tiled Roblox stud pattern overlays + diagonal gloss header stripes
--   - Thick dark rounded UIStroke outlines + bright inner glossy bevel rims
--   - Bold black-outlined FredokaOne typography (UIStroke Contextual)
--   - Uploaded glossy cartoon 2D icons (Shop Cart, Index Book, Sneaker, Cash Stack, Star, Bunny, etc.)
--   - Snappy UIScale hover/press bounce micro-interactions & studded toggle switches

local TweenService = game:GetService("TweenService")

local Assets = table.freeze({
	StudTile = "rbxassetid://134186530680342",
	StripeTile = "rbxassetid://95847599150000",
	SunburstRays = "rbxassetid://94327368198180",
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

local Palette = table.freeze({
	OutlineBlack = Color3.fromRGB(16, 20, 24),
	OutlineGreen = Color3.fromRGB(12, 68, 8),
	OutlineCyan = Color3.fromRGB(8, 36, 78),
	OutlineGold = Color3.fromRGB(82, 46, 6),
	OutlinePurple = Color3.fromRGB(48, 14, 78),
	OutlineOrange = Color3.fromRGB(86, 32, 10),
	OutlineRed = Color3.fromRGB(72, 10, 14),

	LimeTop = Color3.fromRGB(98, 250, 42),
	LimeBottom = Color3.fromRGB(54, 214, 16),

	CyanTop = Color3.fromRGB(48, 232, 255),
	CyanBottom = Color3.fromRGB(14, 174, 248),

	GoldTop = Color3.fromRGB(255, 224, 52),
	GoldBottom = Color3.fromRGB(246, 166, 18),

	PurpleTop = Color3.fromRGB(196, 102, 255),
	PurpleBottom = Color3.fromRGB(134, 52, 228),

	OrangeTop = Color3.fromRGB(255, 168, 58),
	OrangeBottom = Color3.fromRGB(232, 98, 28),

	PinkTop = Color3.fromRGB(255, 108, 232),
	PinkBottom = Color3.fromRGB(214, 48, 186),

	RedTop = Color3.fromRGB(250, 74, 74),
	RedBottom = Color3.fromRGB(204, 30, 38),

	ModalBg = Color3.fromRGB(24, 28, 36),
	CardBgTop = Color3.fromRGB(44, 50, 62),
	CardBgBottom = Color3.fromRGB(28, 33, 42),
	CashNeonGreen = Color3.fromRGB(56, 255, 48),
})

local CartoonUiTheme = {
	Assets = Assets,
	Palette = Palette,
}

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
	st.Color = color or Palette.OutlineBlack
	st.Thickness = thickness or 3.5
	st.Transparency = transparency or 0
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.LineJoinMode = Enum.LineJoinMode.Round
	st.Parent = parent
	return st
end

function CartoonUiTheme.AddTextOutline(
	label: TextLabel | TextButton,
	thickness: number?,
	color: Color3?
): UIStroke
	label.TextStrokeTransparency = 1
	local st = Instance.new("UIStroke")
	st.Color = color or Palette.OutlineBlack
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
	parent.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(topColor, bottomColor)
	grad.Rotation = rotation or 90
	grad.Parent = parent
	return grad
end

function CartoonUiTheme.AddButtonBounce(btn: GuiButton)
	local scale = btn:FindFirstChildOfClass("UIScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Scale = 1
		scale.Parent = btn
	end
	local s = scale :: UIScale
	local hoverInfo = TweenInfo.new(0.11, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local pressInfo = TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	local conns: { RBXScriptConnection } = {
		btn.MouseEnter:Connect(function()
			TweenService:Create(s, hoverInfo, { Scale = 1.05 }):Play()
		end),
		btn.MouseLeave:Connect(function()
			TweenService:Create(s, pressInfo, { Scale = 1.0 }):Play()
		end),
		btn.MouseButton1Down:Connect(function()
			TweenService:Create(s, pressInfo, { Scale = 0.94 }):Play()
		end),
		btn.MouseButton1Up:Connect(function()
			TweenService:Create(s, hoverInfo, { Scale = 1.03 }):Play()
		end),
	}
	btn.Destroying:Once(function()
		for _, conn in conns do
			conn:Disconnect()
		end
		table.clear(conns)
	end)
end

-- Adds a clipped inner stud-tile + optional diagonal-stripe + bright inner gloss bevel layer
-- without forcing ClipsDescendants on the outer parent (so badges & outer strokes never clip!).
function CartoonUiTheme.AddStudSurface(
	parent: GuiObject,
	cornerRadius: number,
	studAlpha: number?,
	tileSizePx: number?,
	addStripes: boolean?
): Frame
	local clip = Instance.new("Frame")
	clip.Name = "StudSurface"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	clip.BorderSizePixel = 0
	clip.ClipsDescendants = true
	clip.ZIndex = math.max(1, parent.ZIndex)
	clip.Parent = parent
	CartoonUiTheme.AddCorner(clip, cornerRadius)

	local ts = tileSizePx or 26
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

	if addStripes then
		local stripe = Instance.new("ImageLabel")
		stripe.Name = "GlossStripes"
		stripe.Size = UDim2.fromScale(1, 1)
		stripe.BackgroundTransparency = 1
		stripe.Image = Assets.StripeTile
		stripe.ImageTransparency = 0.25
		stripe.ScaleType = Enum.ScaleType.Tile
		stripe.TileSize = UDim2.fromOffset(76, 76)
		stripe.ZIndex = clip.ZIndex + 1
		stripe.Parent = clip
	end

	-- Crisp inner light bevel rim (signature bright cartoon button edge!)
	local innerRim = Instance.new("Frame")
	innerRim.Name = "InnerBevel"
	innerRim.Size = UDim2.new(1, -6, 1, -6)
	innerRim.Position = UDim2.fromOffset(3, 3)
	innerRim.BackgroundTransparency = 1
	innerRim.BorderSizePixel = 0
	innerRim.ZIndex = clip.ZIndex + 1
	innerRim.Parent = clip
	CartoonUiTheme.AddCorner(innerRim, math.max(4, cornerRadius - 3))
	CartoonUiTheme.AddBorderStroke(innerRim, Color3.fromRGB(255, 255, 255), 1.8, 0.52)

	return clip
end

function CartoonUiTheme.StyleStudButton(
	btn: TextButton,
	topColor: Color3,
	bottomColor: Color3,
	borderColor: Color3?,
	cornerRadius: number?,
	studAlpha: number?
)
	local radius = cornerRadius or 12
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	CartoonUiTheme.AddCorner(btn, radius)
	CartoonUiTheme.AddGradient(btn, topColor, bottomColor, 90)
	CartoonUiTheme.AddBorderStroke(btn, borderColor or Palette.OutlineBlack, 4.0, 0)
	CartoonUiTheme.AddStudSurface(btn, radius, studAlpha or 0.42, 24, false)
	CartoonUiTheme.AddButtonBounce(btn)
end

function CartoonUiTheme.CreateDarkModal(parent: Instance, name: string, size: UDim2): Frame
	local modal = Instance.new("Frame")
	modal.Name = name
	modal.Size = size
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.BackgroundColor3 = Palette.ModalBg
	modal.BackgroundTransparency = 0.06
	modal.BorderSizePixel = 0
	modal.Parent = parent
	CartoonUiTheme.AddCorner(modal, 14)
	CartoonUiTheme.AddBorderStroke(modal, Palette.OutlineBlack, 4.5, 0)

	local innerFrame = Instance.new("Frame")
	innerFrame.Name = "ModalInnerTrim"
	innerFrame.Size = UDim2.new(1, -6, 1, -6)
	innerFrame.Position = UDim2.fromOffset(3, 3)
	innerFrame.BackgroundTransparency = 1
	innerFrame.BorderSizePixel = 0
	innerFrame.Parent = modal
	CartoonUiTheme.AddCorner(innerFrame, 11)
	CartoonUiTheme.AddBorderStroke(innerFrame, Color3.fromRGB(255, 255, 255), 1.5, 0.82)

	return modal
end

-- Exact reference Image 3 studded diagonal-striped modal header + chunky red X close button
function CartoonUiTheme.CreateStudHeader(
	parent: Frame,
	titleText: string,
	topColor: Color3,
	bottomColor: Color3,
	onClose: () -> ()
): (Frame, TextLabel)
	local header = Instance.new("Frame")
	header.Name = "StudModalHeader"
	header.Size = UDim2.new(1, 0, 0, 58)
	header.Position = UDim2.fromOffset(0, 0)
	header.BorderSizePixel = 0
	header.ZIndex = parent.ZIndex + 1
	header.Parent = parent
	CartoonUiTheme.AddCorner(header, 12)
	CartoonUiTheme.AddGradient(header, topColor, bottomColor, 90)
	CartoonUiTheme.AddBorderStroke(header, Palette.OutlineBlack, 3.8, 0)
	CartoonUiTheme.AddStudSurface(header, 12, 0.48, 22, true)

	local title = Instance.new("TextLabel")
	title.Name = "HeaderTitle"
	title.Size = UDim2.new(1, -210, 1, -8)
	title.Position = UDim2.fromOffset(18, 4)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.Text = titleText
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextSize = 32
	title.ZIndex = header.ZIndex + 3
	title.Parent = header
	CartoonUiTheme.AddTextOutline(title, 3.6, Palette.OutlineBlack)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseButton"
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Size = UDim2.fromOffset(44, 44)
	closeBtn.Position = UDim2.new(1, -8, 0.5, 0)
	closeBtn.Font = Enum.Font.FredokaOne
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.TextSize = 28
	closeBtn.ZIndex = header.ZIndex + 4
	closeBtn.Parent = header
	CartoonUiTheme.StyleStudButton(
		closeBtn,
		Palette.RedTop,
		Palette.RedBottom,
		Palette.OutlineBlack,
		8,
		0.52
	)
	CartoonUiTheme.AddTextOutline(closeBtn, 3.2, Palette.OutlineBlack)
	local closeConn = closeBtn.Activated:Connect(onClose)
	closeBtn.Destroying:Once(function()
		closeConn:Disconnect()
	end)

	return header, title
end

-- Exact reference Image 1 studded toggle switch ("Slow Mode" style!)
function CartoonUiTheme.CreateStudToggle(
	parent: Instance,
	name: string,
	labelText: string,
	initialOn: boolean,
	onChanged: (isOn: boolean) -> ()
): (Frame, (isOn: boolean) -> ())
	local wrap = Instance.new("Frame")
	wrap.Name = name
	wrap.Size = UDim2.fromOffset(224, 42)
	wrap.BackgroundTransparency = 1
	wrap.Parent = parent

	local track = Instance.new("TextButton")
	track.Name = "ToggleTrack"
	track.Size = UDim2.fromOffset(92, 38)
	track.Position = UDim2.fromOffset(0, 2)
	track.BackgroundColor3 = Color3.fromRGB(48, 72, 42)
	track.BackgroundTransparency = 0.18
	track.BorderSizePixel = 0
	track.Text = ""
	track.AutoButtonColor = false
	track.Parent = wrap
	CartoonUiTheme.AddCorner(track, 9)
	CartoonUiTheme.AddBorderStroke(track, Palette.OutlineBlack, 3.4, 0)

	local knob = Instance.new("Frame")
	knob.Name = "ToggleKnob"
	knob.Size = UDim2.fromOffset(36, 28)
	knob.AnchorPoint = Vector2.new(0, 0.5)
	knob.Position = UDim2.new(0, 5, 0.5, 0)
	knob.BorderSizePixel = 0
	knob.Parent = track
	CartoonUiTheme.AddCorner(knob, 6)
	CartoonUiTheme.AddBorderStroke(knob, Palette.OutlineBlack, 3.0, 0)
	local knobGrad = CartoonUiTheme.AddGradient(knob, Palette.LimeTop, Palette.LimeBottom, 90)
	CartoonUiTheme.AddStudSurface(knob, 6, 0.45, 16, false)

	local lbl = Instance.new("TextLabel")
	lbl.Name = "ToggleLabel"
	lbl.Size = UDim2.new(1, -104, 1, 0)
	lbl.Position = UDim2.fromOffset(102, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = labelText
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextSize = 20
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = wrap
	CartoonUiTheme.AddTextOutline(lbl, 3.0, Palette.OutlineBlack)

	local state = initialOn
	local function applyVisual(instant: boolean)
		local targetPos = if state then UDim2.new(1, -41, 0.5, 0) else UDim2.new(0, 5, 0.5, 0)
		local trackColor = if state then Color3.fromRGB(48, 92, 34) else Color3.fromRGB(44, 50, 58)
		knobGrad.Color = if state
			then ColorSequence.new(Palette.LimeTop, Palette.LimeBottom)
			else ColorSequence.new(
				Color3.fromRGB(165, 176, 192),
				Color3.fromRGB(115, 126, 142)
			)
		track.BackgroundColor3 = trackColor
		if instant then
			knob.Position = targetPos
		else
			TweenService:Create(
				knob,
				TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Position = targetPos }
			):Play()
		end
	end

	applyVisual(true)
	local toggleConn = track.Activated:Connect(function()
		state = not state
		applyVisual(false)
		onChanged(state)
	end)
	track.Destroying:Once(function()
		toggleConn:Disconnect()
	end)

	return wrap, function(nextOn: boolean)
		state = nextOn
		applyVisual(false)
	end
end

return table.freeze(CartoonUiTheme)
