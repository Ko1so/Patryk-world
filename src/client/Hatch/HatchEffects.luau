--!strict
-- M18: the big effects of the world shows: lightning, light pillars, spirals, a tear in the air, speed lines and hush.
-- All of them are puppets on the timeline. Nothing flickers: a bolt appears, stays and fades once.
-- `ctx` is a HatchContext.Context; that module requires this one, so its type cannot be named here.

local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))
local HatchEase = require(script.Parent:WaitForChild("HatchEase"))
local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))

type Puppet = HatchTypes.Puppet
type BlockSpec = HatchTypes.BlockSpec

export type Place = CFrame | Vector3 | Puppet | () -> CFrame

export type BoltSpec = {
	Color: Color3?,
	-- Of the trunk; 0.7
	Width: number?,
	-- Seconds until it is gone, at least 0.3
	Life: number?,
	-- 0 = only the trunk
	Forks: number?,
}

export type PillarSpec = {
	At: Place,
	Color: Color3?,
	Radius: number?,
	Height: number?,
	-- Seconds to open, and all together
	Open: number?,
	Life: number?,
}

export type SwirlSpec = {
	Model: string?,
	Block: BlockSpec?,
	Count: number?,
	At: Place?,
	Way: ("In" | "Out")?,
	-- Smallest and largest distance from the middle
	Radius: { number }?,
	Height: { number }?,
	Turns: number?,
	Colors: { Color3 }?,
	Scale: { number }?,
}

export type RiftSpec = {
	At: CFrame,
	-- "w_rift" (a slit) or "w_tear" (a round opening)
	Model: string?,
	-- 1 = as big as the model of the kit: the slit is 10 long, 2.7 high
	Size: number?,
	Color: Color3?,
	Inside: Color3?,
	Open: number?,
	-- It closes again at this time
	Until: number?,
}

export type SpeedSpec = { Color: Color3?, Count: number?, Power: number? }

export type HushSpec = {
	-- 0..1, how dark it gets
	Depth: number?,
	-- Seconds until it is dark
	Fade: number?,
	-- Puppets that keep their light besides the egg and the pet
	Keep: { Puppet }?,
}

local FULL_TURN = math.pi * 2
local WHITE = Color3.new(1, 1, 1)
local MAX_SWIRL = 90
local CENTER = CFrame.Angles(0, 0, math.pi / 2)
local LIGHT_BACK = 0.18
local TO_VIEWER = CFrame.Angles(math.pi / 2, 0, 0)

local HatchEffects = {}

-- ------------------------------------------------------------------ lightning

-- One stretched model instead of 30 blocks: 4 meshes, 6 with the light on the floor (2 and 3 at quality 1)
function HatchEffects.Bolt(ctx: any, at: number, from: Place, to: Place, spec: BoltSpec?)
	local given: BoltSpec = spec or {}
	local color = given.Color or Color3.fromRGB(190, 222, 255)
	-- The trunk of the model is about 0.4 thick
	local width = (given.Width or 0.7) / 0.4
	local life = math.max(given.Life or 0.45, 0.3)
	local bolt: Puppet = ctx:Prop("w_lightning")
	local light: Puppet = ctx:Prop("w_strike")
	local isWeak = ctx.Quality <= 1
	for _, puppet in { bolt, light } do
		puppet.Visible = false
		puppet.Dim = 0
	end
	bolt.PartTint.glow, bolt.PartTint.haze, light.PartTint.pool = color, color, color
	bolt.PartAlpha.glow, bolt.PartAlpha.haze, light.PartAlpha.pool = 0.55, 0.55, 0.5
	bolt.Hidden.glow, bolt.Hidden.haze, light.Hidden.veins = isWeak, isWeak, isWeak
	bolt.Hidden.forks = given.Forks == 0
	if isWeak then
		-- No coloured rim there, so the bolt itself takes the colour
		bolt.PartTint.core, bolt.PartTint.forks = color:Lerp(WHITE, 0.35), color:Lerp(WHITE, 0.35)
	end
	-- Every bolt looks a little different
	local turned =
		CFrame.Angles(0, ctx.Rng:NextNumber(-0.5, 0.5) + ctx.Rng:NextInteger(0, 1) * math.pi, 0)
	local length, isDown = 1, false
	ctx:State(at, function()
		local a, b = ctx.PlaceOf(from).Position, ctx.PlaceOf(to).Position
		local up = a - b
		length = up.Magnitude
		-- Only a bolt that comes down on the floor leaves light there
		isDown = b.Y < 1.5 and up.Y > length * 0.5
		local turn = CFrame.identity
		if length > 0.01 and math.abs(up.Unit.Y) < 0.999 then
			local axis = -up:Cross(Vector3.yAxis).Unit
			turn = CFrame.fromAxisAngle(axis, math.acos(math.clamp(up.Unit.Y, -1, 1)))
		elseif up.Y < 0 then
			turn = CFrame.Angles(math.pi, 0, 0)
		end
		bolt.CF = CFrame.new(b) * turn * turned
		light.CF = CFrame.new(b.X, math.max(b.Y, 0) + 0.12, b.Z) * turned
	end)
	ctx:Track(at, at + life, "Linear", function(alpha: number)
		-- Holds for the first half, at least 0.15 s, then gets thin and clear
		local hold = math.max(0.5, 0.15 / life)
		local gone = math.max(0, (alpha - hold) / (1 - hold))
		local isOn = alpha < 1 and not ctx.IsSeeking
		local thick = width * (1 - 0.6 * gone)
		bolt.Visible = isOn
		light.Visible = isOn and isDown
		bolt.Scale = Vector3.new(thick, length / 10, thick)
		light.Scale = Vector3.one * width * (0.8 + 0.3 * alpha)
		bolt.Alpha, light.Alpha = gone, gone
	end)
end

-- ------------------------------------------------------------------ pillar of light

function HatchEffects.Pillar(ctx: any, at: number, spec: PillarSpec)
	local color = spec.Color or ctx.TierColor
	local radius = spec.Radius or 1.6
	local height = spec.Height or 90
	local open = spec.Open or 0.12
	local life = math.max(spec.Life or 0.9, open + 0.2)
	-- Three shells: a white core and two clear ones around it, so the edge looks soft
	local shells: { { Puppet: Puppet, Wide: number, Clear: number } } = {}
	for _, shell in
		{
			{ Wide = 0.42, Clear = 0.12, Mix = 0.8 },
			{ Wide = 0.72, Clear = 0.5, Mix = 0.35 },
			{ Wide = 1, Clear = 0.74, Mix = 0 },
		}
	do
		local puppet: Puppet = ctx:Block({
			Shape = "Cylinder",
			Size = Vector3.one,
			Color = (color :: Color3):Lerp(WHITE, shell.Mix),
			Material = "Neon",
		})
		puppet.Visible = false
		puppet.Dim = 0
		table.insert(shells, { Puppet = puppet, Wide = shell.Wide, Clear = shell.Clear })
	end
	local foot = CFrame.identity
	ctx:State(at, function()
		foot = CFrame.new(ctx.PlaceOf(spec.At).Position)
	end)
	ctx:Track(at, at + life, "Linear", function(alpha: number, elapsed: number)
		local isOn = alpha < 1 and not ctx.IsSeeking
		local grown = 1 - (1 - math.clamp(elapsed / open, 0, 1)) ^ 3
		local left = math.clamp((life - elapsed) / (life - open) / 0.7, 0, 1)
		for _, shell in shells do
			local puppet = shell.Puppet
			puppet.Visible = isOn
			if isOn then
				local wide = math.max(2 * radius * shell.Wide * grown * (0.25 + 0.75 * left), 0.02)
				puppet.CF = foot * CFrame.new(0, height * grown / 2, 0) * CENTER
				puppet.Scale = Vector3.new(math.max(height * grown, 0.02), wide, wide)
				puppet.Alpha = shell.Clear + (1 - shell.Clear) * (1 - left)
			end
		end
	end)
end

-- ------------------------------------------------------------------ spiral

function HatchEffects.Swirl(ctx: any, from: number, to: number, spec: SwirlSpec)
	local rng: Random = ctx.Rng
	local count = math.min(spec.Count or 40, MAX_SWIRL)
	if ctx.Quality <= 1 then
		count = math.ceil(count * 0.4)
	elseif ctx.Quality == 2 then
		count = math.ceil(count * 0.7)
	end
	local isIn = spec.Way ~= "Out"
	local radius = spec.Radius or { 0.8, 16 }
	local height = spec.Height or { 0.2, 5 }
	local turns = spec.Turns or 1.4
	local size = spec.Scale or { 0.4, 0.9 }
	local seconds = to - from
	local each = seconds * 0.62
	local pieces: { any } = {}
	for i = 1, count do
		local puppet: Puppet = if spec.Block
			then ctx:Block(spec.Block)
			else ctx:Prop(spec.Model or "fx_star")
		puppet.Visible = false
		if spec.Colors then
			puppet.Tint, puppet.TintAmount = spec.Colors[rng:NextInteger(1, #spec.Colors)], 1
		end
		table.insert(pieces, {
			Puppet = puppet,
			-- Three arms with a little spread read as a spiral; evenly spread pieces look like dust
			Angle = (i % 3) / 3 * FULL_TURN + rng:NextNumber(-0.42, 0.42),
			Late = (i - 1) / count * (seconds - each),
			Far = radius[2] * rng:NextNumber(0.72, 1),
			High = rng:NextNumber(height[1], height[2]),
			Size = rng:NextNumber(size[1], size[2]),
			Axis = rng:NextUnitVector(),
			Spin = rng:NextNumber(2, 6),
		})
	end
	local middle = Vector3.new(0, 1.7, 0)
	ctx:Track(from, to, "Linear", function(alpha: number, elapsed: number)
		if spec.At then
			middle = ctx.PlaceOf(spec.At).Position
		end
		for _, piece in pieces do
			local puppet = piece.Puppet :: Puppet
			local share = (elapsed - piece.Late) / each
			local isOn = share > 0 and share < 1 and alpha < 1 and not ctx.IsSeeking
			puppet.Visible = isOn
			if not isOn then
				continue
			end
			-- `out` 1 = at the rim, 0 = in the middle; pieces speed up on their way in
			local out = if isIn then 1 - share ^ 1.8 else 1 - (1 - share) ^ 1.8
			local distance = radius[1] + (piece.Far - radius[1]) * out
			local angle = piece.Angle
				+ turns * FULL_TURN * (1 - out) ^ 0.8 * (if isIn then 1 else -1)
			local foot = middle.Y + (piece.High - middle.Y) * out
			puppet.CF = CFrame.new(
				middle.X + math.sin(angle) * distance,
				foot,
				middle.Z + math.cos(angle) * distance
			) * CFrame.fromAxisAngle(piece.Axis, elapsed * piece.Spin)
			local fade = math.min(share / 0.12, (1 - share) / 0.15, 1)
			local room = ctx:LensRoom(puppet.CF.Position)
			puppet.Scale = Vector3.one
				* math.max(piece.Size * fade * room * (0.45 + 0.55 * out), 0.01)
		end
	end)
end

-- ------------------------------------------------------------------ a tear with something behind it

function HatchEffects.Rift(ctx: any, at: number, spec: RiftSpec): Puppet
	local size = spec.Size or 1
	local color = spec.Color or ctx.Palette.Light
	local open = spec.Open or 0.35
	local rift: Puppet = ctx:Prop(spec.Model or "w_rift", spec.At)
	rift.Visible = false
	rift.Dim = 0
	local parts = rift.Def.Parts
	local function wide(amount: number)
		-- First a line, then an opening: the flaps turn out of the way as it gets wide
		rift.CF = spec.At
		rift.Scale = Vector3.new(
			size * math.clamp(amount * 2.2, 0.02, 1),
			size * math.max(amount, 0.03),
			size
		)
		if parts.edgeT then
			rift.Pose.edgeT = CFrame.Angles(math.rad(-38) * amount, 0, 0)
		end
		if parts.edgeB then
			rift.Pose.edgeB = CFrame.Angles(math.rad(38) * amount, 0, 0)
		end
	end
	ctx:State(at, function()
		rift.Visible = true
		rift.PartTint.rim = color
		if spec.Inside then
			rift.PartTint.inside = spec.Inside
		end
	end)
	ctx:Track(at, at + open, "OutBack", wide)
	local close = spec.Until
	if close then
		ctx:Track(close, close + 0.3, "InQuad", function(alpha: number)
			wide(1 - alpha)
			rift.Visible = alpha < 1
		end)
	end
	return rift
end

-- ------------------------------------------------------------------ speed lines

function HatchEffects.SpeedLines(ctx: any, from: number, to: number, spec: SpeedSpec?)
	local given: SpeedSpec = spec or {}
	if ctx.Reduced then
		return
	end
	local rng: Random = ctx.Rng
	local color = given.Color or WHITE
	local power = given.Power or 1
	local count = math.ceil((given.Count or 26) * (if ctx.Quality <= 1 then 0.5 else 1))
	local lines: { { Puppet: Puppet, Angle: number, Off: number, Phase: number, Speed: number } } =
		{}
	for i = 1, count do
		local puppet: Puppet = ctx:Block({ Size = Vector3.one, Color = color, Material = "Neon" })
		puppet.Visible = false
		table.insert(lines, {
			Puppet = puppet,
			Angle = (i + rng:NextNumber(-0.4, 0.4)) / count * FULL_TURN,
			Off = rng:NextNumber(0.6, 1.05),
			Phase = rng:NextNumber(),
			Speed = rng:NextNumber(1.7, 2.6),
		})
	end
	ctx:State(to, function()
		for _, line in lines do
			line.Puppet.Visible = false
		end
	end)
	-- After the camera has its place for this frame
	ctx:Late(from, to, function(elapsed: number)
		local camera, fov = ctx.Cam:Evaluate(ctx.Tl.Time)
		local seconds = to - from
		local fade = math.clamp(math.min(elapsed / 0.12, (seconds - elapsed) / 0.18), 0, 1)
		-- They pass at the edge of the picture, so the middle stays free. The lens is the one of this screen.
		local reach = math.tan(math.rad(HatchCamera.Fit(fov, ctx.Screen.Aspect)) / 2)
		local aspect = math.min(ctx.Screen.Aspect, 1.8)
		-- On an upright phone the egg takes most of the width: there they begin nearer to the edge
		local far = if aspect < 1 then 16 else 26
		for _, line in lines do
			local share = (line.Phase + elapsed * line.Speed * power) % 1
			local depth = far - (far - 3) * share
			local x = math.cos(line.Angle) * line.Off * reach * aspect * 13
			local y = math.sin(line.Angle) * line.Off * reach * 13
			line.Puppet.Visible = fade > 0.02
			line.Puppet.CF = camera * CFrame.new(x, y, -depth)
			line.Puppet.Scale = Vector3.new(0.05, 0.05, 5.5 * power)
			line.Puppet.Alpha = 1 - 0.7 * fade * math.sin(share * math.pi)
		end
	end)
end

-- ------------------------------------------------------------------ the pop

-- What every egg does at the pop, from white to the colour of the tier in a third of a second: a ball of light, one ring
-- along the ground and one towards the viewer, light on everything around, and sparks that are big at first
function HatchEffects.Blast(ctx: any, at: number, tier: number)
	local color: Color3 = ctx.TierColor
	local light: Color3 = ctx.Palette.Light
	local big = 0.8 + 0.2 * tier
	local isSoft = ctx.Reduced or not ctx.CanFlash
	local shells: { { Puppet: Puppet, Wide: number, Clear: number } } = {}
	for _, shell in { { Wide = 2.3, Clear = 0, Mix = 1 }, { Wide = 3.4, Clear = 0.45, Mix = 0.35 } } do
		local puppet: Puppet = ctx:Block({
			Shape = "Ball",
			Size = Vector3.one,
			Color = color:Lerp(WHITE, if isSoft then shell.Mix * 0.4 else shell.Mix),
			Material = "Neon",
		})
		puppet.Visible = false
		puppet.Dim = 0
		table.insert(shells, { Puppet = puppet, Wide = shell.Wide * big, Clear = shell.Clear })
	end
	local middle = CFrame.identity
	ctx:State(at, function()
		middle = ctx.PlaceOf(ctx.Egg)
	end)
	ctx:Track(at, at + 0.26, "Linear", function(alpha: number)
		local isOn = alpha < 1 and not ctx.IsSeeking
		local left = 1 - math.clamp((alpha - 0.25) / 0.75, 0, 1)
		for i, shell in shells do
			local puppet = shell.Puppet
			puppet.Visible = isOn
			puppet.CF = middle
			puppet.Scale = Vector3.one
				* shell.Wide
				* (0.55 + 0.45 * HatchEase.OutCubic(math.min(alpha * 3, 1)))
				-- The white one shrinks away in the coloured one
				* (if i == 1 then 0.35 + 0.65 * left else 1 + 0.35 * alpha)
			puppet.Alpha = 1 - (1 - shell.Clear) * left
		end
	end)
	-- The place on the ground is that of the egg, whatever height it has
	ctx:Ring(at, {
		At = function(): CFrame
			local place = ctx.PlaceOf(ctx.Egg).Position
			return CFrame.new(place.X, 0.3, place.Z)
		end,
		Color = color:Lerp(WHITE, 0.35),
		From = 1,
		To = 6 + 3 * tier,
		Life = 0.5,
	})
	if tier >= 2 and ctx.Quality > 1 then
		ctx:Ring(at, {
			At = ctx.Egg,
			Color = color:Lerp(WHITE, 0.6),
			From = 1.2,
			To = 4 + 2 * tier,
			Life = 0.38,
			Turn = TO_VIEWER,
		})
	end
	ctx:EggLight(
		at,
		0.55,
		color:Lerp(WHITE, 0.4),
		if isSoft then 2 else 5 + 2 * tier,
		18 + 6 * tier
	)
	if not isSoft then
		-- Soft edge of the ball: this is what makes it shine
		ctx:Burst(
			at,
			ctx:Like("Glow", {
				Colors = { WHITE, color, color },
				Size = { 6 * big, 10 * big, 4 },
				Life = { 0.26, 0.32 },
				Speed = { 0, 0 },
				Alpha = 0.3,
			}),
			ctx.Egg,
			3
		)
	end
	ctx:Burst(
		at,
		ctx:Like("Spark", {
			Colors = { WHITE, color, ctx.Palette.Accent },
			Size = { 1.5, 0.6, 0 },
			Speed = { 16, 38 },
			Life = { 0.3, 0.75 },
			Drag = 3,
		}),
		ctx.Egg,
		26 + 14 * tier
	)
	ctx:Burst(
		at,
		ctx:Like("Glow", {
			Colors = { WHITE, light, color },
			Size = { 0.9, 0.5, 0 },
			Speed = { 9, 22 },
			Life = { 0.35, 0.8 },
		}),
		ctx.Egg,
		12 + 8 * tier
	)
end

-- ------------------------------------------------------------------ hush

function HatchEffects.Hush(ctx: any, from: number, to: number, spec: HushSpec?)
	local given: HushSpec = spec or {}
	local depth = math.clamp(given.Depth or 0.85, 0, 1)
	local fade = math.min(given.Fade or 0.28, (to - from) * 0.8)
	for _, puppet in given.Keep or {} do
		local usual = 1
		ctx:State(from, function()
			usual = puppet.Dim
			puppet.Dim = 0
		end)
		-- Afterwards it gets dark behind the black shape like everything else
		ctx:State(to + LIGHT_BACK, function()
			puppet.Dim = usual
		end)
	end
	ctx.Cam:Hold(from, to)
	local before = 0
	ctx:State(from, function()
		before = ctx.Dim
	end)
	ctx:Track(from, from + fade, "InOutSine", function(alpha: number)
		ctx.Dim = before + (depth - before) * alpha
	end)
	-- The light comes back with the hit, eased, never as a hard cut
	ctx:Track(to, to + LIGHT_BACK, "OutQuad", function(alpha: number)
		ctx.Dim = depth * (1 - alpha)
	end)
end

return table.freeze(HatchEffects)
