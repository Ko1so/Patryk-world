--!strict
-- [DEV 1] M15-05: Prize wheel widget: coloured slices with prize icons, a gold rim with light bulbs,
-- a hub button, a pointer that ticks over the pegs, and the prize that pops out of the wheel.
-- DailyWheelView owns the window and the rules around it.
--
-- Every slice is a pair of right triangles: a Frame that a UIGradient cuts in half along its
-- diagonal. That needs no uploaded images, and the gold rim hides the corners that stick out of the
-- circle. Everything is laid out for DIAMETER pixels and SetDiameter scales the whole widget.

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

export type Slice = {
	Color: Color3,
	Text: string,
	-- Fills `holder` with the prize picture. Also called for the big picture of a win.
	BuildIcon: (holder: Frame) -> (),
}

export type Win = {
	Index: number,
	Title: string,
	Text: string,
	-- Runs when the prize pops out of the wheel.
	OnShown: () -> (),
}

export type PrizeWheel = {
	Frame: Frame,
	Hub: TextButton,
	HubLabel: TextLabel,
	Ribbon: TextLabel,
	SetDiameter: (pixels: number) -> (),
	SetHubGlow: (glowing: boolean) -> (),
	-- Spins up and keeps turning until LandOn or Brake.
	Start: () -> (),
	-- Stops on a slice, flashes it and shows the prize.
	LandOn: (win: Win) -> (),
	-- Stops anywhere, without a prize.
	Brake: () -> (),
	-- Skips to the end of whatever is going on. Does nothing until LandOn has been called.
	Finish: () -> (),
	HidePrize: () -> (),
	Step: (deltaTime: number) -> (),
}

type Phase = "Idle" | "Cruise" | "Landing" | "Flash"

local DIAMETER = 480
local CENTER = DIAMETER / 2
local SLICE_RADIUS = 200
local RIM_THICKNESS = 30
local LABEL_RADIUS = 158
local ICON_RADIUS = 104
local ICON_SIZE = 68
local HUB_RADIUS = 48
local BULB_COUNT = 16

local WINDUP_SPEED = 180 -- degrees per second, backwards
local CRUISE_SPEED = 900
local ACCELERATION = 2600
local LANDING_TURNS = 3
local LANDING_SPREAD = 0.32 -- how far from the middle of a slice the pointer may stop, in slices
local BRAKE_SECONDS = 0.9
local POINTER_KICK = 24
local POINTER_RETURN_RATE = 13
local FLASH_SECONDS = 0.8

local WHITE = Color3.fromRGB(255, 255, 255)
local INK = Theme.Palette.OutlineBlack
local CREAM = Color3.fromRGB(255, 246, 214)
local BULB_ON = Color3.fromRGB(255, 252, 226)
local BULB_OFF = Color3.fromRGB(196, 112, 18)
local POINTER_RED = Color3.fromRGB(255, 62, 84)
local RIM_COLOR = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 238, 128)),
	ColorSequenceKeypoint.new(0.45, Color3.fromRGB(252, 184, 30)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(186, 100, 12)),
})
-- Opaque up to the diagonal, invisible after it. The colours shade each slice towards its edges.
local HALF_CUT = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.498, 0),
	NumberSequenceKeypoint.new(0.502, 1),
	NumberSequenceKeypoint.new(1, 1),
})
local HALF_SHADE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, WHITE),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(206, 206, 214)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(206, 206, 214)),
})

local rng = Random.new()

-- A centred, borderless Frame; transparent when no colour is given.
local function box(
	parent: Instance,
	size: Vector2,
	position: Vector2,
	zIndex: number,
	color: Color3?
): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(size.X, size.Y)
	frame.Position = UDim2.fromOffset(position.X, position.Y)
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	if color then
		frame.BackgroundColor3 = color
	else
		frame.BackgroundTransparency = 1
	end
	frame.Parent = parent
	return frame
end

local function disc(
	parent: Instance,
	radius: number,
	position: Vector2,
	zIndex: number,
	color: Color3?
): Frame
	local frame = box(parent, Vector2.new(radius * 2, radius * 2), position, zIndex, color)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	return frame
end

-- A ring that starts at `radius` and grows outwards.
local function ring(
	parent: Instance,
	radius: number,
	thickness: number,
	zIndex: number,
	color: Color3,
	transparency: number?
): UIStroke
	local middle = Vector2.new(CENTER, CENTER)
	return Theme.AddBorderStroke(
		disc(parent, radius, middle, zIndex, nil),
		color,
		thickness,
		transparency
	)
end

local function text(
	parent: Instance,
	size: Vector2,
	position: Vector2,
	zIndex: number,
	content: string,
	maxTextSize: number
): TextLabel
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Size = UDim2.fromOffset(size.X, size.Y)
	label.Position = UDim2.fromOffset(position.X, position.Y)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = content
	label.TextColor3 = WHITE
	label.TextScaled = true
	label.ZIndex = zIndex
	label.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxTextSize
	limit.Parent = label
	Theme.AddTextOutline(label, 3.4, INK)
	return label
end

local function polar(radius: number, degrees: number): Vector2
	local angle = math.rad(degrees - 90)
	return Vector2.new(CENTER + math.cos(angle) * radius, CENTER + math.sin(angle) * radius)
end

local function buildSlice(
	rotor: Frame,
	index: number,
	slice: Slice,
	sliceDegrees: number
): { Frame }
	local halfAngle = sliceDegrees / 2
	local halfWidth = math.tan(math.rad(halfAngle)) * SLICE_RADIUS
	local middle = Vector2.new(CENTER, CENTER)
	local arm = box(rotor, Vector2.new(halfWidth * 2, SLICE_RADIUS * 2), middle, 1, nil)
	arm.Name = "Slice_" .. index
	arm.Rotation = (index - 1) * sliceDegrees

	local halves: { Frame } = {}
	for _, side in { -1, 1 } do
		-- The halves overlap by 2 px, otherwise a hairline shows between them
		local half = box(
			arm,
			Vector2.new(halfWidth + 1, SLICE_RADIUS),
			Vector2.new(halfWidth + side * (halfWidth - 1) / 2, SLICE_RADIUS / 2),
			1,
			slice.Color
		)
		local cut = Instance.new("UIGradient")
		cut.Color = HALF_SHADE
		cut.Transparency = HALF_CUT
		cut.Rotation = if side < 0 then 180 - halfAngle else halfAngle
		cut.Parent = half
		table.insert(halves, half)
	end

	local iconPosition = Vector2.new(halfWidth, SLICE_RADIUS - ICON_RADIUS)
	slice.BuildIcon(box(arm, Vector2.new(ICON_SIZE, ICON_SIZE), iconPosition, 2, nil))
	text(
		arm,
		Vector2.new(124, 30),
		Vector2.new(halfWidth, SLICE_RADIUS - LABEL_RADIUS),
		3,
		slice.Text,
		26
	)
	return halves
end

local function buildRim(root: Frame): { Frame }
	-- Soft shadow and shine on top of the slices make the wheel look like a shallow bowl
	ring(root, SLICE_RADIUS - 16, 16, 3, INK, 0.8)
	local shine = disc(root, SLICE_RADIUS, Vector2.new(CENTER, CENTER), 3, WHITE)
	local shineFade = Instance.new("UIGradient")
	shineFade.Rotation = 90
	shineFade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(0.5, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	shineFade.Parent = shine

	local gold = ring(root, SLICE_RADIUS + 3, RIM_THICKNESS, 4, WHITE)
	local goldColor = Instance.new("UIGradient")
	goldColor.Color = RIM_COLOR
	goldColor.Rotation = 90
	goldColor.Parent = gold
	ring(root, SLICE_RADIUS, 5, 5, INK)
	ring(root, SLICE_RADIUS + 5, 2, 5, WHITE, 0.45)
	ring(root, SLICE_RADIUS + 2 + RIM_THICKNESS, 6, 5, INK)

	local bulbs: { Frame } = {}
	for index = 1, BULB_COUNT do
		local degrees = (index - 0.5) * 360 / BULB_COUNT
		local position = polar(SLICE_RADIUS + 4 + RIM_THICKNESS / 2, degrees)
		local bulb = disc(root, 7.5, position, 6, BULB_OFF)
		Theme.AddBorderStroke(bulb, INK, 2.4, 0)
		table.insert(bulbs, bulb)
	end
	return bulbs
end

local function buildHub(root: Frame): (TextButton, TextLabel, UIStroke)
	local middle = Vector2.new(CENTER, CENTER)
	disc(root, HUB_RADIUS + 8, middle, 7, Theme.Palette.OutlineGold)
	local glow = ring(root, HUB_RADIUS + 8, 6, 7, INK)

	local hub = Instance.new("TextButton")
	hub.Name = "HubButton"
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	hub.Size = UDim2.fromOffset(HUB_RADIUS * 2, HUB_RADIUS * 2)
	hub.Position = UDim2.fromOffset(CENTER, CENTER)
	hub.Text = ""
	hub.AutoButtonColor = false
	hub.BorderSizePixel = 0
	hub.ZIndex = 8
	hub.Parent = root
	Theme.AddCorner(hub, HUB_RADIUS)
	Theme.AddGradient(hub, Theme.Palette.GoldTop, Theme.Palette.GoldBottom, 90)
	Theme.AddBorderStroke(hub, INK, 4, 0)
	Theme.AddButtonBounce(hub)
	local bevel = disc(hub, HUB_RADIUS - 5, Vector2.new(HUB_RADIUS, HUB_RADIUS), 9, nil)
	Theme.AddBorderStroke(bevel, WHITE, 2.4, 0.45)

	local star = Instance.new("ImageLabel")
	star.AnchorPoint = Vector2.new(0.5, 0.5)
	star.Position = UDim2.fromOffset(HUB_RADIUS, HUB_RADIUS - 12)
	star.Size = UDim2.fromOffset(52, 52)
	star.BackgroundTransparency = 1
	star.Image = Theme.Assets.StarWheel
	star.ZIndex = 10
	star.Parent = hub
	local label =
		text(hub, Vector2.new(84, 32), Vector2.new(HUB_RADIUS, HUB_RADIUS + 24), 11, "SPIN", 27)
	return hub, label, glow
end

-- A pin that hangs from the rim. It swings around the middle of the returned frame.
local function buildPointer(root: Frame): Frame
	local holder = box(root, Vector2.new(60, 60), polar(SLICE_RADIUS + 20, 0), 12, nil)
	holder.Name = "Pointer"
	local middle = Vector2.new(30, 30)
	-- A circle plus a square that has one corner in the middle of the circle makes a teardrop.
	-- The dark one behind the red one is its outline.
	local function teardrop(radius: number, zIndex: number, color: Color3)
		disc(holder, radius, middle, zIndex, color)
		local tip = middle + Vector2.new(0, radius / math.sqrt(2))
		local blade = box(holder, Vector2.new(radius, radius), tip, zIndex, color)
		blade.Rotation = 45
		Theme.AddCorner(blade, 3)
	end
	teardrop(30, 1, INK)
	teardrop(25, 2, POINTER_RED)
	local eye = disc(holder, 9, middle, 3, CREAM)
	Theme.AddBorderStroke(eye, INK, 3, 0)
	return holder
end

local function buildRibbon(root: Frame): TextLabel
	local y = CENTER + SLICE_RADIUS + 14
	for _, side in { -1, 1 } do
		local tail = box(
			root,
			Vector2.new(60, 40),
			Vector2.new(CENTER + side * 148, y + 9),
			13,
			Color3.fromRGB(150, 14, 40)
		)
		tail.Rotation = side * -5
		Theme.AddCorner(tail, 6)
		Theme.AddBorderStroke(tail, INK, 4, 0)
	end
	local band = box(root, Vector2.new(306, 50), Vector2.new(CENTER, y), 14, WHITE)
	band.Name = "Ribbon"
	Theme.AddCorner(band, 12)
	Theme.AddGradient(band, Color3.fromRGB(255, 92, 110), Color3.fromRGB(214, 26, 58), 90)
	Theme.AddBorderStroke(band, INK, 4.5, 0)
	return text(band, Vector2.new(286, 40), Vector2.new(153, 25), 2, "", 27)
end

local PrizeWheel = {}

function PrizeWheel.new(parent: Instance, slices: { Slice }, onTick: () -> ()): PrizeWheel
	local sliceDegrees = 360 / #slices
	local middle = Vector2.new(CENTER, CENTER)

	local root = box(parent, Vector2.new(DIAMETER, DIAMETER), middle, 3, nil)
	root.Name = "PrizeWheel"
	local rootScale = Instance.new("UIScale")
	rootScale.Parent = root

	local shadow = disc(root, SLICE_RADIUS + RIM_THICKNESS + 8, middle + Vector2.new(0, 11), 1, INK)
	shadow.BackgroundTransparency = 0.45

	local rotor = disc(root, CENTER, middle, 2, nil)
	rotor.Name = "Rotor"
	local halvesBySlice: { { Frame } } = {}
	for index, slice in slices do
		halvesBySlice[index] = buildSlice(rotor, index, slice, sliceDegrees)
	end
	for index = 1, #slices do
		-- One spoke per slice, from the hub to the rim
		local spoke = box(rotor, Vector2.new(5, SLICE_RADIUS * 2), middle, 2, nil)
		spoke.Rotation = (index - 0.5) * sliceDegrees
		box(spoke, Vector2.new(5, SLICE_RADIUS), Vector2.new(2.5, SLICE_RADIUS / 2), 1, INK)
	end

	local bulbs = buildRim(root)
	local pegs = box(root, Vector2.new(DIAMETER, DIAMETER), middle, 10, nil)
	for index = 1, #slices do
		local peg = disc(pegs, 6, polar(SLICE_RADIUS + 1, (index - 0.5) * sliceDegrees), 1, CREAM)
		Theme.AddBorderStroke(peg, INK, 3, 0)
	end

	local hub, hubLabel, hubRing = buildHub(root)
	local pointer = buildPointer(root)
	local ribbon = buildRibbon(root)

	-- The prize that pops out after a win covers the slices but not the rim
	local prizeRadius = SLICE_RADIUS + 1
	local prizeMiddle = Vector2.new(prizeRadius, prizeRadius)
	local prize = disc(root, prizeRadius, middle, 9, Color3.fromRGB(14, 16, 32))
	prize.Name = "Prize"
	prize.BackgroundTransparency = 0.06
	prize.Visible = false
	local rays = Instance.new("ImageLabel")
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.5)
	rays.Size = UDim2.fromScale(0.98, 0.98)
	rays.BackgroundTransparency = 1
	rays.Image = Theme.Assets.SunburstRays
	rays.Parent = prize
	local prizeContent = box(prize, prizeMiddle * 2, prizeMiddle, 2, nil)
	local prizeScale = Instance.new("UIScale")
	prizeScale.Parent = prizeContent
	local prizeTitle =
		text(prizeContent, Vector2.new(230, 50), prizeMiddle - Vector2.new(0, 112), 3, "", 44)
	local prizeText =
		text(prizeContent, Vector2.new(320, 60), prizeMiddle + Vector2.new(0, 112), 3, "", 40)
	local prizeIcon: Frame? = nil

	local phase: Phase = "Idle"
	local win: Win? = nil
	local rotation = 0
	local velocity = 0
	local landingFrom = 0
	local landingDistance = 0
	local landingSeconds = 1
	local phaseElapsed = 0
	local pegsPassed = 0
	local pointerAngle = 0
	local lightsClock = 0
	local lightsStep = -1
	local hubGlowing = false

	local function applyRotation()
		rotor.Rotation = rotation % 360
		pegs.Rotation = rotation % 360
	end

	local function setPhase(nextPhase: Phase)
		phase = nextPhase
		phaseElapsed = 0
	end

	-- `flashOn` is nil when no slice stands out.
	local function paintSlices(flashOn: boolean?)
		local winner = if win and flashOn ~= nil then win.Index else nil
		for index, halves in halvesBySlice do
			local color = slices[index].Color
			if winner == index then
				color = if flashOn then color:Lerp(WHITE, 0.55) else color
			elseif winner then
				color = color:Lerp(INK, 0.6)
			end
			for _, half in halves do
				half.BackgroundColor3 = color
			end
		end
	end

	local function hidePrize()
		prize.Visible = false
		paintSlices(nil)
	end

	local function showPrize(shown: Win)
		setPhase("Idle")
		paintSlices(nil)
		if prizeIcon then
			prizeIcon:Destroy()
		end
		local icon =
			box(prizeContent, Vector2.new(168, 168), prizeMiddle - Vector2.new(0, 4), 2, nil)
		slices[shown.Index].BuildIcon(icon)
		prizeIcon = icon
		prizeTitle.Text = shown.Title
		prizeText.Text = shown.Text
		prizeText.TextColor3 = slices[shown.Index].Color:Lerp(WHITE, 0.35)
		rays.ImageColor3 = slices[shown.Index].Color
		prize.Visible = true
		prizeScale.Scale = 0.2
		TweenService:Create(
			prizeScale,
			TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		):Play()
		shown.OnShown()
	end

	local function spinUp()
		if phase == "Idle" or phase == "Flash" then
			velocity = -WINDUP_SPEED
		end
		setPhase("Cruise")
		hidePrize()
	end

	-- Continues at the current speed and slows down evenly over `distance`.
	local function beginLanding(distance: number)
		landingFrom = rotation
		landingDistance = distance
		landingSeconds = 3 * distance / velocity
		setPhase("Landing")
	end

	local function landWhenFast()
		if win and velocity >= CRUISE_SPEED then
			local offset = rng:NextNumber(-LANDING_SPREAD, LANDING_SPREAD) * sliceDegrees
			local target = offset - (win.Index - 1) * sliceDegrees
			beginLanding((target - rotation) % 360 + 360 * LANDING_TURNS)
		end
	end

	local function endLanding()
		rotation = (landingFrom + landingDistance) % 360
		pegsPassed = math.floor(rotation / sliceDegrees + 0.5)
		setPhase(if win then "Flash" else "Idle")
		applyRotation()
	end

	local function stepWheel(deltaTime: number)
		phaseElapsed += deltaTime
		if phase == "Cruise" then
			velocity = math.min(CRUISE_SPEED, velocity + ACCELERATION * deltaTime)
			rotation += velocity * deltaTime
			landWhenFast()
		elseif phase == "Landing" then
			local remaining = 1 - math.min(1, phaseElapsed / landingSeconds)
			rotation = landingFrom + landingDistance * (1 - remaining ^ 3)
			velocity = 3 * landingDistance / landingSeconds * remaining ^ 2
			if remaining <= 0 then
				endLanding()
			end
		elseif phase == "Flash" and win and phaseElapsed >= FLASH_SECONDS then
			showPrize(win)
		end
		applyRotation()

		local passed = math.floor(rotation / sliceDegrees + 0.5)
		if passed ~= pegsPassed and (phase == "Cruise" or phase == "Landing") then
			pointerAngle = -POINTER_KICK
			onTick()
		end
		pegsPassed = passed
		pointerAngle *= math.exp(-POINTER_RETURN_RATE * deltaTime)
		pointer.Rotation = pointerAngle
	end

	local function stepLights(deltaTime: number)
		local celebrating = phase == "Flash" or prize.Visible
		local spinning = phase == "Cruise" or phase == "Landing"
		lightsClock += deltaTime
		if lightsClock >= (if celebrating then 0.13 elseif spinning then 0.07 else 0.5) then
			lightsClock = 0
			lightsStep += 1
			for index, bulb in bulbs do
				local on = if celebrating
					then lightsStep % 2 == 0
					elseif spinning then (index - lightsStep) % 4 == 0
					else (index + lightsStep) % 2 == 0
				bulb.BackgroundColor3 = if on then BULB_ON else BULB_OFF
			end
			if phase == "Flash" then
				paintSlices(lightsStep % 2 == 0)
			end
		end
		hubRing.Color = if hubGlowing
			then Theme.Palette.LimeTop:Lerp(WHITE, 0.5 + 0.5 * math.sin(os.clock() * 5))
			else INK
	end

	applyRotation()

	return {
		Frame = root,
		Hub = hub,
		HubLabel = hubLabel,
		Ribbon = ribbon,
		SetDiameter = function(pixels: number)
			rootScale.Scale = pixels / DIAMETER
		end,
		SetHubGlow = function(glowing: boolean)
			hubGlowing = glowing
		end,
		Start = function()
			win = nil
			spinUp()
		end,
		LandOn = function(nextWin: Win)
			win = nextWin
			spinUp()
			landWhenFast()
		end,
		Brake = function()
			win = nil
			if phase == "Cruise" then
				velocity = math.max(velocity, 60)
				beginLanding(velocity * BRAKE_SECONDS / 3)
			end
		end,
		Finish = function()
			if win and phase == "Cruise" then
				velocity = CRUISE_SPEED
				landWhenFast()
			end
			if phase == "Landing" then
				endLanding()
			end
			if win and phase == "Flash" then
				showPrize(win)
			end
		end,
		HidePrize = hidePrize,
		Step = function(deltaTime: number)
			stepWheel(deltaTime)
			stepLights(deltaTime)
			if prize.Visible then
				rays.Rotation = (rays.Rotation + 28 * deltaTime) % 360
			end
		end,
	}
end

return table.freeze(PrizeWheel)
