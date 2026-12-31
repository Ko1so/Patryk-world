--!strict
-- Installed from eggs/CloudEgg/show/show.luau. Edit that file and run eggs/_base/tools/install.py.
-- Common, Cloud Egg: "The sneeze" (eggs/SHOWS.md, section 1).
-- A feather lands on the nose of the sleeping egg. The plaza turns into a bedroom of clouds, and the hills behind it turn
-- out to be a sleeping face with a nose of its own. One function per beat; all times are at the top.

local HatchContext = require(script.Parent.Parent:WaitForChild("HatchContext"))
local HatchReveal = require(script.Parent.Parent:WaitForChild("HatchReveal"))
local HatchTypes = require(script.Parent.Parent:WaitForChild("HatchTypes"))
local HatchWorld = require(script.Parent.Parent:WaitForChild("HatchWorld"))

type Context = HatchContext.Context
type Puppet = HatchTypes.Puppet

local rgb = Color3.fromRGB
local rad = math.rad
local turn = CFrame.Angles
local v3 = Vector3.new

local PALETTE = {
	Cover = rgb(220, 232, 255),
	Main = rgb(185, 210, 255),
	Accent = rgb(255, 183, 201),
	Light = rgb(255, 253, 244),
	Dark = rgb(74, 111, 168),
}
local MATTRESS = { rgb(255, 243, 220), rgb(255, 217, 194), rgb(185, 210, 255) }
local DREAM_FLOOR = { rgb(112, 126, 206), rgb(94, 108, 188), rgb(132, 146, 220) }
local PUFFS = { rgb(255, 253, 244), rgb(255, 232, 226), rgb(214, 226, 255) }
local DAWN: HatchWorld.LightSpec =
	{ ClockTime = 14.6, SunPower = 1.9, Ambient = rgb(172, 160, 188) }
local MORNING: HatchWorld.LightSpec =
	{ ClockTime = 14.2, SunPower = 1.7, Ambient = rgb(176, 188, 214) }
local DREAM: HatchWorld.LightSpec =
	{ ClockTime = 14.6, SunPower = 1.3, Ambient = rgb(120, 126, 196) }

-- Beats, in seconds. The opening is the same in every tier, so nobody knows the result early
local FEATHER, LANDS, TAKEOVER, CLOUDS_THERE = 0.28, 0.65, 0.9, 1.35
local AH = 1.4
local HOLD: { [string]: number } = { Common = 1.65, Rare = 3.1, Legendary = 5.5, Secret = 9.3 }
-- Rare: only the nose and the cap look over the clouds
local NOSE_LIFTS, NOSE_PULLS = 2.05, 2.75
-- Legendary and Secret: the whole horizon is a face
local FACE_RISES, FACE_THERE, BREATHES_IN = 2.3, 3.3, 3.7
local LEGENDARY_HINT = 4.8
-- Legendary: a small joke after everything is at rest
local JOKE = 9.15
-- Secret: a dream grows out of the nightcap
local BUBBLE, BUBBLE_LANDS, DREAM_THERE = 4.1, 4.95, 5.6
local MOON_RISES, MOON_THERE = 5.4, 6.9
local MOON_HINT, MOON_AH = 7.7, 8.6

local BESIDE_EGG = CFrame.lookAt(v3(3.7, 0, 0.7), v3(0, 0, -0.6))
-- Small in front of the giant, but beside its nose and not over it
local LOOKOUT = CFrame.lookAt(v3(6.4, 0, -2.6), v3(1.5, 0, 9))
local ASIDE = CFrame.lookAt(v3(4.4, 0, 0.8), v3(0, 0, -0.4))

local SLEEPER_SCALE = 3.4
local SLEEPER_HOME = v3(0, -1, 74)
local MOON_SCALE = 4.2
local MOON_HOME = v3(0, 2, 84)
-- Height of a half open mouth: asleep, and "ah"
local MOUTH_SHUT, MOUTH_AH = 0.35, 1.5

local KNEES = {
	LowerTorso = turn(rad(-20), 0, 0),
	UpperTorso = turn(rad(-24), 0, 0),
	Head = turn(rad(16), 0, 0),
	RightUpperArm = turn(rad(58), 0, rad(6)),
	LeftUpperArm = turn(rad(58), 0, rad(-6)),
	RightLowerArm = turn(rad(14), 0, 0),
	LeftLowerArm = turn(rad(14), 0, 0),
	RightUpperLeg = turn(rad(44), 0, rad(5)),
	LeftUpperLeg = turn(rad(44), 0, rad(-5)),
	RightLowerLeg = turn(rad(-34), 0, 0),
	LeftLowerLeg = turn(rad(-34), 0, 0),
}
local EARS = {
	UpperTorso = turn(rad(-6), 0, 0),
	Head = turn(rad(-8), 0, 0),
	RightUpperArm = turn(rad(100), 0, rad(30)),
	LeftUpperArm = turn(rad(100), 0, rad(-30)),
	RightLowerArm = turn(rad(118), 0, rad(-20)),
	LeftLowerArm = turn(rad(118), 0, rad(20)),
}
local SHADE_EYES = {
	UpperTorso = turn(rad(6), 0, 0),
	Head = turn(rad(12), 0, 0),
	RightUpperArm = turn(rad(108), 0, rad(16)),
	RightLowerArm = turn(rad(96), 0, rad(-34)),
	LeftUpperArm = turn(rad(2), 0, rad(-10)),
}

-- ------------------------------------------------------------------ small helpers

local function smooth(share: number): number
	local x = math.clamp(share, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Up to 1 and back to 0
local function hump(time: number, from: number, to: number): number
	return math.sin(math.clamp((time - from) / (to - from), 0, 1) * math.pi)
end

local function eggNose(ctx: Context): Vector3
	if ctx.Egg.Def.Parts.nose then
		return ctx:PointOf(ctx.Egg, "nose").Position + v3(0, 0.1, -0.25)
	end
	local size = ctx.Egg.Def.Size
	return v3(0, size.Y * 0.44, -size.Z * 0.5 - 0.1)
end

-- Everything the egg does until it opens, in one place: breathing, two twitches, the "ah" and the held breath
local function eggLife(ctx: Context)
	local pop = ctx.T.Pop
	local hold = HOLD[ctx.Tier]
	local egg = ctx.Egg
	local isFalseAlarm = ctx.TierIndex > 1
	ctx:Loop(0, pop, function(time)
		local breath = 0.035 * math.sin(math.min(time, hold) * math.pi * 1.6)
		local twitch = hump(time, LANDS + 0.02, LANDS + 0.12)
			+ hump(time, LANDS + 0.13, LANDS + 0.24)
		local swell
		if isFalseAlarm then
			-- It breathes in, and nothing comes of it. The real one is just before the pop
			swell = 0.13 * hump(time, AH - 0.1, AH + 0.75)
				+ 0.17 * smooth((time - hold + 0.45) / 0.45)
		else
			swell = 0.2 * smooth((time - AH + 0.05) / (hold - AH + 0.05))
		end
		local lean = -7 * twitch - 16 * swell / 0.2 * (if time < hold then 0.7 else 0.8)
		egg.AddScale =
			v3(1 + breath * 0.6 + swell * 1.1, 1 + breath + swell * 0.55, 1 + breath * 0.6 + swell)
		egg.Add = turn(rad(-lean * 0.6), 0, rad(3 * twitch))
		if egg.Def.Parts.nose then
			egg.PartScale.nose = Vector3.one * (1 + 0.35 * twitch + swell)
		end
	end)
end

-- ------------------------------------------------------------------ the opening, the same in every tier

-- An ordinary afternoon, and one feather out of a sky without a bird
local function feather(ctx: Context): Puppet
	ctx.ActorHome = BESIDE_EGG
	ctx.World:Start({ Sky = "Plaza" })
	ctx.Cam:Key(0, v3(3.2, 3.1, -11.4), v3(0.7, 2.3, 0), 42)
	ctx.Cam:Key(TAKEOVER, v3(2.8, 2.9, -10.4), v3(0.6, 2.1, 0), 40, "InOutSine")

	local plume = ctx:Prop("fx_feather")
	plume.Scale = Vector3.one * 1.5
	-- White on the white face of the egg cannot be seen: a little blue
	plume.Tint, plume.TintAmount = rgb(150, 188, 255), 0.75
	ctx:Track(0, LANDS, "Linear", function(_, time)
		local share = math.clamp((time - FEATHER + 0.16) / (LANDS - FEATHER + 0.16), 0, 1)
		plume.Visible = share > 0
		local from = v3(1.9, 6.6, -5.6)
		local sway = math.sin(share * math.pi * 2.2) * (1 - share)
		plume.CF = CFrame.new(from:Lerp(eggNose(ctx), smooth(share)) + v3(sway * 1.1, 0, 0))
			* turn(rad(20), 0, rad(70) + sway * 0.9)
	end)
	ctx:Track(LANDS, TAKEOVER, "Linear", function(_, time)
		local shiver = math.sin(time * 40) * 0.12
		plume.CF = CFrame.new(eggNose(ctx)) * turn(rad(20), 0, rad(70) + shiver)
	end)
	ctx:ActLook(0.1, plume, 0.2)
	ctx:Act(LANDS - 0.1, KNEES, 0.28)
	ctx:Sound(0, "Birds", { Volume = 0.6, Until = TAKEOVER, FadeOut = 0.2 })
	ctx:Sound(0.02, "Breath", { Volume = 0.6, Until = 0.7, FadeOut = 0.2 })
	ctx:Sound(FEATHER, "WhooshSoft", { Volume = 0.4 })
	ctx:Sound(LANDS, "SneezeBuild", { Volume = 0.6, Until = TAKEOVER + 0.3, FadeOut = 0.2 })
	return plume
end

type Bedroom = { Banks: any, Lamp: Puppet }

-- Dawn clouds swell up behind the egg and close above us, the plates come down as mattresses
local function takeover(ctx: Context): Bedroom
	local at = TAKEOVER
	ctx.World:Sky(
		at,
		CLOUDS_THERE,
		"dome",
		{ Kind = "Iris", From = "Back", Angle = 0, Light = DAWN }
	)
	ctx.World:Ground(at, CLOUDS_THERE + 0.05, {
		Color = MATTRESS,
		Move = "Hop",
		Height = 1.3,
		Rest = "Flat",
		Gap = 0.04,
		Glow = rgb(255, 226, 214),
		Far = rgb(255, 240, 222),
	})
	-- Left and right only: the middle belongs to the Sleeper
	local places: { CFrame } = {}
	local spots = { { 44, 40 }, { -44, 40 }, { 70, 30 }, { -70, 30 }, { 98, 26 }, { -98, 26 } }
	if ctx.Quality <= 1 then
		spots = { { 44, 40 }, { -44, 40 }, { 74, 30 }, { -74, 30 } }
	end
	for _, spot in spots do
		local angle = rad(spot[1])
		local place = v3(math.sin(angle), 0, math.cos(angle)) * spot[2]
		table.insert(places, CFrame.lookAt(place - v3(0, 0.6, 0), v3(0, -0.6, 0)))
	end
	local banks = ctx.World:Raise(at + 0.05, {
		Model = "w_cloudbank",
		Places = places,
		Scale = { 1, 1.35 },
		Way = "Rise",
		Order = "Wave",
		Spread = 0.2,
		Seconds = 0.35,
	})
	for i, piece in banks.Pieces do
		ctx:Loop(at, 1e6, function(time)
			piece.Add = CFrame.new(0, 0.35 * math.sin(time * 0.9 + i * 1.7), 0)
		end)
	end

	-- The lamp drops out of the sky beside the egg
	local lamp = ctx:Prop("prop_moon_lamp")
	lamp.Visible = false
	local home = CFrame.new(-3.5, 0, 1.6) * turn(0, rad(-16), 0)
	ctx:Track(at + 0.12, at + 0.47, "OutBounce", function(alpha)
		lamp.Visible = alpha > 0
		lamp.Scale = Vector3.one * 0.95
		lamp.CF = home + v3(0, 8 * (1 - alpha), 0)
	end)
	ctx:Loop(at + 0.4, 1e6, function(time)
		lamp.Pose.star = turn(0, 0, rad(9) * math.sin(time * 2.6))
	end)

	local puffs = ctx:Like("Smoke", { Colors = PUFFS, Size = { 0.8, 1.9, 0 } })
	ctx:Burst(at + 0.02, puffs, v3(0, 0.4, 0), 14)
	ctx:Act(at + 0.02, "StepBack", 0.25)
	ctx:ActLook(at, ctx.Egg)
	ctx.Cam:Key(CLOUDS_THERE, v3(2.9, 3.7, -13), v3(0.4, 2.7, 0), 46, "OutCubic")
	ctx:Sound(at, "WhooshSoft")
	for i = 0, 2 do
		ctx:Sound(at + 0.05 + i * 0.13, "CloudPuff", { Volume = 0.7, Speed = 0.85 + 0.12 * i })
	end
	return { Banks = banks, Lamp = lamp }
end

local function lightLamp(ctx: Context, lamp: Puppet, at: number)
	local warm = rgb(255, 255, 255)
	ctx:Track(at, at + 0.25, "OutQuad", function(alpha)
		local color = warm:Lerp(ctx.TierColor, alpha)
		lamp.PartTint.star = color
		-- The moon is painted yellow: blue on it would turn green
		if ctx.Tier == "Legendary" then
			lamp.PartTint.moon = color
		end
	end)
	ctx:Track(at, at + 0.35, "Hit", function(alpha)
		lamp.AddScale = Vector3.one * (1 + 0.14 * alpha)
	end)
end

-- ------------------------------------------------------------------ the Sleeper

type Breath = { In: number, Hold: number, Out: number }

-- `depth`: how far below the clouds it stays (Rare shows less of it than Legendary)
local function newSleeper(
	ctx: Context,
	from: number,
	to: number,
	depth: number,
	breath: Breath
): Puppet
	local sleeper = ctx:Prop("giant_sleeper")
	sleeper.Visible = false
	sleeper.Scale = Vector3.one * SLEEPER_SCALE
	sleeper.PartScale.mouth = v3(1, MOUTH_SHUT, 1)
	local home = CFrame.new(SLEEPER_HOME - v3(0, depth, 0))
	-- First only hills in the colour of the clouds
	local haze = rgb(226, 214, 246)
	local parts = { "face", "nose", "cheekL", "cheekR", "chest", "cap", "captip", "browL", "browR" }
	ctx:Track(from, to, "InOutSine", function(alpha)
		sleeper.Visible = alpha > 0
		sleeper.CF = home * CFrame.new(0, -46 * (1 - alpha), 0)
		for _, name in parts do
			sleeper.PartTint[name] = haze:Lerp(rgb(255, 255, 255), alpha)
		end
	end)
	ctx:Loop(from, 1e6, function(elapsed)
		local time = from + elapsed
		local calm = math.sin(time * math.pi * 2 / 2.4)
		local full = smooth((time - breath.In) / (breath.Hold - breath.In))
			* (1 - smooth((time - breath.Out) / 0.22))
		sleeper.PartScale.chest = v3(1, 1 + 0.06 * calm + 0.55 * full, 1)
		local sniff = hump(time, to - 0.15, to + 0.05) + hump(time, to + 0.12, to + 0.32)
		sleeper.Pose.nose = CFrame.new(0, 0.8 * full + 0.3 * sniff, 0) * turn(rad(10) * full, 0, 0)
		sleeper.PartScale.nose = Vector3.one * (1 + 0.15 * full + 0.07 * sniff)
		sleeper.PartScale.mouth =
			v3(1 + 0.25 * full, MOUTH_SHUT + (MOUTH_AH - MOUTH_SHUT) * full, 1)
		sleeper.Pose.browL = CFrame.new(0, 0.5 * full, 0) * turn(0, 0, rad(8) * full)
		sleeper.Pose.browR = CFrame.new(0, 0.5 * full, 0) * turn(0, 0, rad(-8) * full)
		sleeper.Pose.captip = turn(0, 0, rad(3) * calm + rad(9) * full)
		-- The whole head goes back, and forward with the sneeze
		local kick = hump(time, breath.Out, breath.Out + 0.5)
		sleeper.Add = turn(rad(5) * full - rad(9) * kick, 0, 0)
	end)
	return sleeper
end

local function giantNose(sleeper: Puppet): () -> CFrame
	return function()
		local joint = sleeper.Def.Parts.nose.Joint
		return sleeper.CF * CFrame.new((joint + v3(0, 0.2, -2.6)) * SLEEPER_SCALE)
	end
end

-- Clouds and feathers fly over our heads into the nose, and hang still while the breath is held
local function pulledIn(ctx: Context, from: number, hold: number, pop: number, goal: () -> CFrame)
	local count = if ctx.Reduced then 0 elseif ctx.Quality <= 1 then 5 else 11
	for i = 1, count do
		local isFeather = i % 4 == 0
		local thing = ctx:Prop(if isFeather then "fx_feather" else "fx_cloud")
		thing.Visible = false
		thing.Tint, thing.TintAmount = PUFFS[i % #PUFFS + 1], 0.7
		local side = if i % 2 == 0 then 1 else -1
		local start = v3(side * ctx.Rng:NextNumber(4, 15), ctx.Rng:NextNumber(5, 15), -20)
		local size = if isFeather then 2.2 else ctx.Rng:NextNumber(3, 6.5)
		local phase = i / count
		local spin = ctx.Rng:NextNumber(-1, 1)
		ctx:Loop(from, pop, function(elapsed)
			local time = math.min(elapsed, hold - from)
			local round = time / 1.15 + phase
			local share = round % 1
			-- Nothing is there at once in the first round
			local isOut = round >= 1 or share > phase + 0.02
			local place = start:Lerp(goal().Position, share ^ 1.6)
			thing.Visible = isOut
			thing.CF = CFrame.new(place) * turn(spin * time, spin * 2 * time, spin * 3 * time)
			thing.Scale = Vector3.one
				* math.max(
					size * math.min(1, share * 5) * (1 - 0.75 * share ^ 3) * ctx:LensRoom(place),
					0.01
				)
		end)
		ctx:State(pop, function()
			thing.Visible = false
		end)
	end
end

-- The sneeze of a giant: a wall of clouds runs over us, left and right of the egg
local function cloudWall(ctx: Context, at: number)
	if ctx.Reduced then
		return
	end
	local count = if ctx.Quality <= 1 then 5 else 12
	for i = 1, count do
		local puff = ctx:Prop("fx_cloud")
		puff.Visible = false
		puff.Tint, puff.TintAmount = PUFFS[i % #PUFFS + 1], 0.75
		local side = if i % 2 == 0 then 1 else -1
		local x = side * ctx.Rng:NextNumber(6, 19)
		local y = ctx.Rng:NextNumber(1, 11)
		local size = ctx.Rng:NextNumber(7, 12)
		local late = ctx.Rng:NextNumber(0, 0.22)
		ctx:Track(at + late, at + late + 0.75, "Linear", function(alpha, elapsed)
			local place = v3(x * (0.5 + 0.8 * alpha), y, 62 - 92 * alpha)
			puff.Visible = alpha > 0 and alpha < 1
			puff.CF = CFrame.new(place) * turn(0, elapsed * 2 * side, elapsed * 3)
			puff.Scale = Vector3.one * math.max(size * ctx:LensRoom(place), 0.01)
		end)
	end
	ctx:SpeedLines(at, at + 0.4, { Color = PALETTE.Light, Count = 16 })
end

-- ------------------------------------------------------------------ the tiers

-- "Ah... no." The egg smacks its lips, and the feather floats up again
local function falseAlarm(ctx: Context, plume: Puppet, goal: () -> CFrame, till: number)
	ctx.Cam:Key(AH + 0.35, v3(2, 2.9, -11.4), v3(0.6, 2.5, 0), 42, "InOutSine")
	ctx:Act(AH, "Brace", 0.25)
	ctx:ActLook(AH + 0.6, plume, 0.25)
	ctx:Act(AH + 0.55, "Stand", 0.35)
	ctx:Track(AH + 0.45, till, "InOutSine", function(alpha, elapsed)
		local from = eggNose(ctx)
		local away = goal().Position
		plume.Visible = true
		plume.CF = CFrame.new(
			from:Lerp(away, alpha ^ 1.8)
				+ v3(1.2 * math.sin(elapsed * 4) * hump(alpha, 0, 1), 7 * hump(alpha, 0, 1), 0)
		) * turn(rad(20), elapsed * 1.6, rad(70))
		-- It has to be seen from far away as well
		plume.Scale = Vector3.one * (1.5 + 7 * alpha ^ 1.8)
	end)
	ctx:Sound(AH - 0.05, "Breath", { Speed = 1.2, Until = AH + 0.6, FadeOut = 0.2 })
	ctx:Sound(AH + 0.55, "BalloonLeak", { Volume = 0.3, Until = AH + 1.1, FadeOut = 0.2 })
end

local function common(ctx: Context, plume: Puppet, lamp: Puppet)
	local pop, hold = ctx.T.Pop, HOLD.Common
	ctx:TierHint(AH)
	lightLamp(ctx, lamp, AH)
	-- The room holds its breath too. The burst of light on this pale floor needs a darker start
	ctx.World:Light(AH, hold, { SunPower = 0.7, Ambient = rgb(104, 98, 132) })
	ctx:Track(TAKEOVER, pop, "Linear", function(alpha)
		plume.Visible = alpha < 1
		plume.CF = CFrame.new(eggNose(ctx)) * turn(rad(20), 0, rad(70))
	end)
	ctx.Cam:Key(hold, v3(1.5, 3, -11.6), v3(0.7, 2.5, 0), 42, "InOutSine")
	ctx.Cam:Key(pop, v3(1.4, 3, -11.2), v3(0.6, 2.5, 0), 42)
	ctx:Act(AH, "Brace", 0.2)
	ctx:Act(hold - 0.05, EARS, 0.15)
	ctx:Sound(AH - 0.05, "Breath", { Speed = 1.35, Until = hold, FadeOut = 0.05 })
	ctx:CrackTo(AH, pop, 1, "InQuad")
end

local function rare(ctx: Context, plume: Puppet, lamp: Puppet)
	local pop, hold = ctx.T.Pop, HOLD.Rare
	local breath = { In = NOSE_PULLS, Hold = hold, Out = pop }
	local sleeper = newSleeper(ctx, 1.7, NOSE_LIFTS + 0.55, 8, breath)
	local nose = giantNose(sleeper)
	falseAlarm(ctx, plume, nose, hold)
	ctx:State(pop, function()
		plume.Visible = false
	end)
	ctx:ActMove(NOSE_LIFTS - 0.3, 0.45, LOOKOUT, "Walk")
	ctx:Act(NOSE_LIFTS + 0.15, "LookUp", 0.3)
	ctx:ActLook(NOSE_LIFTS, nose, 0.3)
	ctx.Cam:Key(NOSE_LIFTS + 0.35, v3(1.6, 1.7, -15.5), v3(0.2, 6.2, 0), 58, "InOutSine")
	ctx:Sound(NOSE_LIFTS - 0.2, "GiantPurr", { Volume = 0.8, Until = hold, FadeOut = 0.1 })
	-- Clouds stream to the nose
	pulledIn(ctx, NOSE_PULLS - 0.3, hold, pop, nose)
	ctx.World:Ground(NOSE_PULLS - 0.1, hold, { At = v3(0, 0, 50), Move = "Hop", Height = 0.5 })
	ctx:TierHint(NOSE_PULLS + 0.05)
	lightLamp(ctx, lamp, NOSE_PULLS + 0.05)
	ctx:ActMove(NOSE_PULLS, 0.35, ASIDE, "Walk")
	ctx:Act(NOSE_PULLS + 0.3, "Brace", 0.2)
	ctx:ActLook(hold, ctx.Egg)
	ctx.Cam:Key(hold, v3(0.9, 2, -12), v3(0.1, 4, 0), 52, "InOutSine")
	ctx.Cam:Key(pop, v3(0.8, 2, -11.7), v3(0.1, 3.9, 0), 52)
	ctx:Sound(NOSE_PULLS - 0.3, "WindGust", { Until = hold, FadeOut = 0.08 })
	ctx:Sound(NOSE_PULLS, "SneezeBuild", { Speed = 0.85, Until = hold, FadeOut = 0.05 })
	ctx:CrackTo(NOSE_PULLS + 0.1, hold, 0.5)
	ctx:CrackTo(hold, pop, 1, "InQuad")
	ctx:Hush(hold, pop, { Depth = 0.35, Fade = 0.15, Keep = { sleeper } })
	cloudWall(ctx, pop)
end

-- The pull-back: three hills, a cap, two lids. The whole horizon is a face, and it breathes in
local function wholeFace(ctx: Context, plume: Puppet, breath: Breath): (Puppet, () -> CFrame)
	local sleeper = newSleeper(ctx, FACE_RISES - 0.3, FACE_THERE, 0, breath)
	local nose = giantNose(sleeper)
	falseAlarm(ctx, plume, nose, FACE_THERE + 0.15)
	ctx:Act(AH + 0.8, SHADE_EYES, 0.3)
	ctx:ActMove(FACE_RISES - 0.1, 0.5, LOOKOUT, "Walk")
	ctx:Act(FACE_RISES + 0.4, "StepBack", 0.35)
	ctx:Act(FACE_THERE + 0.1, "LookUp", 0.3)
	ctx:ActLook(FACE_RISES + 0.3, nose, 0.4)
	ctx.Cam:Key(FACE_RISES - 0.1, v3(2.2, 2.4, -12), v3(0.3, 4, 0), 50, "InOutSine")
	ctx.Cam:Key(FACE_THERE - 0.05, v3(1.6, 1.7, -19), v3(0.1, 7.2, 0), 62, "InOutSine")
	ctx.Cam:Key(BREATHES_IN, v3(1.4, 1.6, -19), v3(0.1, 7.4, 0), 61)
	ctx:Sound(FACE_RISES - 0.2, "GiantPurr", { Until = BREATHES_IN + 0.4, FadeOut = 0.4 })
	ctx:Sound(FACE_RISES, "ChoirSwell", { Volume = 0.6, Until = BREATHES_IN + 0.3, FadeOut = 0.4 })
	-- The feather has landed on the biggest nose of the world
	ctx:Track(FACE_THERE + 0.15, breath.Out, "Linear", function(alpha)
		plume.Visible = alpha < 1
		plume.CF = nose() * turn(rad(20), 0, rad(70))
	end)
	return sleeper, nose
end

local function legendary(ctx: Context, plume: Puppet, lamp: Puppet)
	local pop, hold = ctx.T.Pop, HOLD.Legendary
	local sleeper, nose = wholeFace(ctx, plume, { In = BREATHES_IN, Hold = hold, Out = pop })
	pulledIn(ctx, BREATHES_IN, hold, pop, nose)
	ctx.World:Ground(BREATHES_IN + 0.1, BREATHES_IN + 1.2, {
		At = v3(0, 0, 55),
		Move = "Hop",
		Height = 0.8,
	})
	ctx.World:Light(BREATHES_IN, hold, { SunPower = 1.3, Ambient = rgb(146, 138, 182) })
	ctx:Act(BREATHES_IN + 0.25, "Brace", 0.3)
	-- He slides half a stud towards the nose, then holds on beside the egg
	ctx:ActMove(BREATHES_IN + 0.5, 0.9, LOOKOUT + v3(-0.2, 0, 1.4), "Slide")
	ctx:ActMove(hold - 0.65, 0.45, ASIDE, "Walk")
	ctx:Act(hold - 0.15, "Crouch", 0.15)
	ctx:ActLook(hold, ctx.Egg)
	ctx:TierHint(LEGENDARY_HINT)
	lightLamp(ctx, lamp, LEGENDARY_HINT)
	ctx.Cam:Key(LEGENDARY_HINT, v3(0.9, 1.5, -16.5), v3(0, 6.6, 0), 62, "InOutSine")
	ctx.Cam:Key(hold, v3(0.3, 1.7, -12.5), v3(0, 4.4, 0), 58, "InOutSine")
	ctx.Cam:Key(pop, v3(0.2, 1.7, -12), v3(0, 4.2, 0), 57)
	ctx:Shake(BREATHES_IN + 0.6, 0.35, 1.2)
	ctx:Sound(BREATHES_IN, "WindRush", { Until = hold, FadeOut = 0.08 })
	ctx:Sound(hold - 1.6, "SneezeBuild", { Speed = 0.7, Until = hold, FadeOut = 0.05 })
	ctx:Sound(hold + 0.12, "Heartbeat", { Until = pop, FadeOut = 0.05 })
	ctx:CrackTo(LEGENDARY_HINT, hold, 0.5)
	ctx:CrackTo(hold, pop, 1, "InQuad")
	ctx:Hush(hold, pop, { Depth = 0.45, Fade = 0.2, Keep = { sleeper } })
	cloudWall(ctx, pop)
	ctx:SoundHit(pop, "BigHit")

	-- Once, after the card: one tiny sneeze of his own
	if not ctx.Reduced then
		ctx:Act(JOKE, KNEES, 0.12)
		ctx:Act(JOKE + 0.4, "Cheer", 0.35)
	end
	ctx:Sound(JOKE, "Sneeze", { Volume = 0.35, Speed = 1.9 })
end

-- The breath goes out again, and a dream grows out of the tip of the nightcap
local function intoTheDream(ctx: Context, sleeper: Puppet, bedroom: Bedroom)
	local bubble = ctx:Block({
		Shape = "Ball",
		Size = Vector3.one,
		Color = rgb(74, 92, 190),
		Material = "Glass",
		Alpha = 0.35,
	})
	bubble.Visible = false
	local tip = SLEEPER_HOME + v3(9, 11, -1.5) * SLEEPER_SCALE
	ctx:Track(BUBBLE, BUBBLE_LANDS, "InOutSine", function(alpha)
		bubble.Visible = alpha > 0
		bubble.CF = CFrame.new(tip:Lerp(v3(0, 5, 2), alpha) + v3(0, 8 * hump(alpha, 0, 1), 0))
		local wobble = 0.05 * math.sin(alpha * 22)
		bubble.Scale = v3(1 + wobble, 1 - wobble, 1 + wobble) * (1 + 14 * smooth(alpha * 1.4))
	end)
	-- It takes us in: its skin runs past the camera and is gone, the dream is what was inside
	ctx:Track(BUBBLE_LANDS, BUBBLE_LANDS + 0.4, "InOutSine", function(alpha)
		bubble.Scale = Vector3.one * (15 + 30 * alpha)
		bubble.Alpha = alpha
		bubble.Visible = alpha < 1
	end)
	ctx.World:Sky(BUBBLE_LANDS, DREAM_THERE, "dome_dream", {
		Kind = "Iris",
		From = "Top",
		Light = DREAM,
	})
	ctx.World:Ground(BUBBLE_LANDS, DREAM_THERE + 0.2, {
		Color = DREAM_FLOOR,
		Rest = "Float",
		Power = 0.8,
		Gap = 0.12,
		Glow = rgb(150, 170, 255),
		Far = rgb(98, 112, 190),
	})
	ctx.World:Sink(BUBBLE_LANDS, bedroom.Banks, { Way = "Sink", Seconds = 0.4 })
	ctx:Track(BUBBLE_LANDS, DREAM_THERE - 0.15, "InQuad", function(alpha)
		sleeper.CF = CFrame.new(SLEEPER_HOME - v3(0, 62 * alpha, 0))
		sleeper.Visible = alpha < 1
	end)
	ctx:Act(BUBBLE - 0.1, "LookUp", 0.4)
	ctx:ActLook(BUBBLE, bubble, 0.3)
	ctx:Act(BUBBLE_LANDS - 0.25, "Reach", 0.25)
	ctx:Act(BUBBLE_LANDS + 0.3, "RaiseArms", 0.4)
	ctx.Cam:Key(BUBBLE + 0.1, v3(1.5, 1.7, -18.5), v3(0.4, 8.4, 0), 62, "InOutSine")
	ctx.Cam:Key(BUBBLE_LANDS, v3(1.4, 2, -16), v3(0.2, 5.6, 0), 58, "InOutSine")
	ctx:Sound(BUBBLE, "StretchCreak", { Volume = 0.5, Until = BUBBLE_LANDS, FadeOut = 0.2 })
	ctx:Sound(BUBBLE, "BubblesRise", { Volume = 0.7, Until = DREAM_THERE, FadeOut = 0.3 })
	ctx:SoundHit(BUBBLE_LANDS + 0.2, "HushIn")
end

-- A huge moon that wears the face and the nightcap of the egg
local function dreamMoon(ctx: Context, plume: Puppet): Puppet
	local pop, hold = ctx.T.Pop, HOLD.Secret
	local moon = ctx:Prop("prop_dream_moon")
	moon.Visible = false
	moon.Scale = Vector3.one * MOON_SCALE
	moon.PartScale.mouth = v3(1, MOUTH_SHUT, 1)
	local crescents = { "crescent1", "crescent2", "crescent3" }
	moon.Hidden.ring = true
	for _, name in crescents do
		moon.Hidden[name] = true
	end
	ctx:Track(MOON_RISES, MOON_THERE, "OutCubic", function(alpha)
		moon.Visible = alpha > 0
		moon.CF = CFrame.new(MOON_HOME - v3(0, 78 * (1 - alpha), 0))
	end)
	ctx:Loop(MOON_RISES, 1e6, function(elapsed)
		local time = MOON_RISES + elapsed
		local calm = math.sin(time * 1.5)
		local full = smooth((time - MOON_AH) / (hold - MOON_AH)) * (1 - smooth((time - pop) / 0.2))
		moon.Add = CFrame.new(0, 0.8 * calm, 0) * turn(rad(7) * full, 0, rad(2) * calm)
		moon.PartScale.mouth = v3(1 + 0.3 * full, MOUTH_SHUT + (MOUTH_AH - MOUTH_SHUT) * full, 1)
		moon.PartScale.nose = Vector3.one * (1 + 0.25 * full)
		moon.Pose.captip = turn(0, 0, rad(4) * calm + rad(10) * full)
	end)
	ctx:Act(MOON_RISES + 0.7, "LookUp", 0.4)
	ctx:ActLook(MOON_RISES + 0.3, moon, 0.4)
	ctx.Cam:Key(MOON_THERE - 0.2, v3(1.2, 1.6, -18), v3(0.1, 7.6, 0), 62, "InOutSine")
	ctx.Cam:Key(MOON_HINT, v3(1, 1.6, -17), v3(0.1, 7.3, 0), 61)
	ctx:Sound(DREAM_THERE, "Choir", { Volume = 0.5, Until = hold, FadeOut = 0.1 })
	for i = 0, 3 do
		ctx:Sound(
			DREAM_THERE + 0.1 + i * 0.4,
			"MusicBoxNote",
			{ Volume = 0.7, Speed = 0.9 + 0.12 * i }
		)
	end

	-- The same feather once more, and the only light that tells: a thin ring round the moon
	ctx:Track(MOON_THERE - 0.1, MOON_AH + 0.2, "InOutSine", function(alpha, elapsed)
		plume.Visible = true
		plume.Scale = Vector3.one * (8 - 6.4 * alpha)
		local sway = v3(5 * math.sin(elapsed * 2.6) * (1 - alpha), 0, 0)
		plume.CF = CFrame.new(v3(5, 44, 60):Lerp(eggNose(ctx), alpha) + sway)
			* turn(rad(20), elapsed, rad(70))
	end)
	ctx:Track(MOON_AH + 0.2, pop, "Linear", function(alpha)
		plume.Visible = alpha < 1
		plume.CF = CFrame.new(eggNose(ctx)) * turn(rad(20), 0, rad(70))
	end)
	ctx:TierHint(MOON_HINT)
	ctx:Track(MOON_HINT, MOON_HINT + 0.5, "OutBack", function(alpha)
		moon.Hidden.ring = alpha <= 0
		moon.PartTint.ring = ctx.TierColor
		moon.PartScale.ring = Vector3.one * math.max(0.7 + 0.3 * alpha, 0.05)
	end)
	ctx:Act(MOON_HINT, "Point", 0.3)
	ctx:Sound(MOON_HINT, "FairyDust")

	-- The sneeze of the moon: three crescents fly out as a ring
	ctx:Track(pop, pop + 0.9, "OutCubic", function(alpha)
		for _, name in crescents do
			moon.Hidden[name] = alpha <= 0 or alpha >= 1
			moon.PartScale[name] = Vector3.one * (1 + 2 * alpha)
			moon.PartAlpha[name] = alpha ^ 2
		end
	end)
	return moon
end

local function secret(ctx: Context, plume: Puppet, bedroom: Bedroom)
	local pop, hold = ctx.T.Pop, HOLD.Secret
	-- As Legendary up to the breath. It goes out again without a sneeze
	local sleeper =
		wholeFace(ctx, plume, { In = BREATHES_IN - 0.1, Hold = BUBBLE, Out = BUBBLE + 0.25 })
	ctx:Act(BREATHES_IN, "Brace", 0.3)
	ctx:Sound(BREATHES_IN - 0.1, "WindRush", { Volume = 0.8, Until = BUBBLE + 0.2, FadeOut = 0.3 })
	ctx:Track(BUBBLE + 0.25, BUBBLE_LANDS, "Linear", function()
		plume.Visible = false
	end)
	intoTheDream(ctx, sleeper, bedroom)
	local moon = dreamMoon(ctx, plume)
	-- Moon and egg say "ah" together, and the stars are pulled in
	ctx:Swirl(MOON_AH, hold + 0.05, {
		Model = "fx_star4",
		Count = 30,
		At = ctx.Egg,
		Colors = { PALETTE.Light, PALETTE.Main },
	})
	ctx:ActMove(MOON_AH - 0.1, 0.45, ASIDE, "Walk")
	ctx:Act(MOON_AH + 0.3, "Brace", 0.25)
	ctx:ActLook(hold, ctx.Egg)
	ctx:Act(hold, "CoverEyes", 0.2)
	ctx.Cam:Key(MOON_AH + 0.1, v3(0.7, 1.7, -14.5), v3(0, 5.6, 0), 60, "InOutSine")
	ctx.Cam:Key(hold, v3(0.2, 1.9, -11), v3(0, 3.8, 0), 56, "InOutSine")
	ctx.Cam:Key(pop, v3(0.1, 1.9, -10.5), v3(0, 3.6, 0), 55)
	ctx:Sound(MOON_AH, "SneezeBuild", { Speed = 0.7, Until = hold, FadeOut = 0.05 })
	ctx:CrackTo(MOON_AH, hold, 0.5)
	ctx:CrackTo(hold, pop, 1, "InQuad")
	ctx:Hush(hold, pop, { Depth = 0.55, Fade = 0.2, Keep = { moon } })
	ctx:SoundHit(pop, "ImpactBig")
	ctx:Sound(pop + 0.1, "GlassChime")
	ctx:Chunks(pop, {
		Model = "fx_star4",
		Count = 22,
		From = CFrame.new(0, 13, 4),
		Speed = { 4, 11 },
		Up = 0.2,
		Gravity = 12,
		Life = { 1.2, 2 },
		Scale = { 0.5, 1 },
		Radius = 5,
		Colors = { PALETTE.Light, PALETTE.Main, ctx.TierColor },
	})
end

-- ------------------------------------------------------------------ the sneeze

local function sneeze(ctx: Context)
	local pop, tier = ctx.T.Pop, ctx.TierIndex
	local parts = ctx.Egg.Def.Parts
	-- A finished egg has a nightcap: it is shot straight up. Everything else on the egg goes at once
	if parts.cap then
		ctx:Shatter(pop, { KeepBody = true, Power = 1.1, Up = 0.4 })
		ctx:Track(pop, pop + 0.4, "OutQuad", function(alpha)
			ctx.Egg.Add, ctx.Egg.AddScale = CFrame.identity, Vector3.one
			for name in parts do
				if name ~= "cap" and name ~= "captip" and name ~= "pompom" then
					ctx.Egg.Hidden[name] = true
				end
			end
			ctx.Egg.Pose.cap = CFrame.new(0, 13 * alpha, 0) * turn(0, 5 * alpha, 0)
			ctx.Egg.Visible = alpha < 1
		end)
	else
		ctx:Shatter(pop, { Power = 1.1, Up = 0.4 })
	end
	ctx:SoundHit(pop, "Sneeze", { Speed = if tier == 1 then 1.3 else 1.1 })
	ctx:Sound(pop, "CloudPuff")
	if tier == 2 then
		ctx:Sound(pop, "WindRush", { Volume = 0.6, Until = pop + 0.9, FadeOut = 0.4 })
	end
	local puffs = ctx:Like("Smoke", { Colors = PUFFS, Size = { 1, 2.4, 0 } })
	ctx:Burst(pop, puffs, v3(0, 1.8, 0), if tier == 1 then 6 else 10)
	ctx:Chunks(pop, {
		Model = "fx_cloud",
		Count = 6 + 2 * tier,
		From = ctx.Egg,
		Speed = { 8, 14 },
		Up = 0.4,
		Gravity = 8,
		Life = { 0.7, 1.1 },
		Scale = { 0.7, 1.4 },
		Colors = PUFFS,
	})
	ctx:Chunks(pop, {
		Model = "fx_feather",
		Count = 6 + 2 * tier,
		From = ctx.Egg,
		Speed = { 5, 10 },
		Up = 0.8,
		Gravity = 5,
		Drag = 2.4,
		Life = { 1, 1.7 },
		Scale = { 0.6, 1.1 },
		Colors = { PALETTE.Light, PALETTE.Accent },
	})
	if tier < 4 then
		-- The air is clean now
		ctx.World:Light(pop + 0.3, pop + 0.9, MORNING)
	end
	-- Two pillows come down at the sides
	if tier > 1 and ctx.Quality > 1 then
		local spots = { v3(-7.4, 0, 4.4), v3(11.5, 0, 7.5) }
		for i, spot in spots do
			local pillow = ctx:Prop("prop_pillow")
			pillow.Visible = false
			ctx:Track(pop + 0.1 + 0.15 * i, pop + 0.75 + 0.15 * i, "OutBounce", function(alpha)
				pillow.Visible = alpha > 0
				pillow.CF = CFrame.new(spot + v3(0, 11 * (1 - alpha), 0))
					* turn(0, rad(35 * i), rad(20) * (1 - alpha))
			end)
		end
	end
end

local function Compose(ctx: Context)
	local plume = feather(ctx)
	local bedroom = takeover(ctx)
	eggLife(ctx)
	if ctx.TierIndex > 1 then
		-- Until the "ah" it stays on the nose
		ctx:Track(TAKEOVER, AH + 0.45, "Linear", function()
			plume.CF = CFrame.new(eggNose(ctx)) * turn(rad(20), 0, rad(70))
		end)
	end
	if ctx.Tier == "Common" then
		common(ctx, plume, bedroom.Lamp)
	elseif ctx.Tier == "Rare" then
		rare(ctx, plume, bedroom.Lamp)
	elseif ctx.Tier == "Legendary" then
		legendary(ctx, plume, bedroom.Lamp)
	else
		secret(ctx, plume, bedroom)
	end
	sneeze(ctx)
	-- Black shape, climbing odds, eyes, colour and card are shared
	ctx.RevealDim = 0.5
end

local Show: HatchReveal.Show = {
	Config = {
		Title = "Cloud Egg",
		Palette = PALETTE,
		CoreColor = rgb(255, 241, 207),
		Timing = {
			Common = { Pop = 1.85, Card = 2.4, Settle = 2.8 },
			Rare = { Pop = 3.5, Card = 4.5, Settle = 5.1 },
			Legendary = { Pop = 6, Card = 7.8, Settle = 8.9 },
			Secret = { Pop = 9.8, Card = 12.4, Settle = 13.5 },
		},
		-- Cloud puffs drift together and part again
		Veil = {
			Style = "Pieces",
			Model = "fx_cloud",
			Colors = { rgb(255, 253, 244), rgb(255, 232, 226), rgb(185, 210, 255) },
			Count = 70,
		},
		Sounds = {
			"Birds",
			"Breath",
			"WhooshSoft",
			"SneezeBuild",
			"CloudPuff",
			"Sneeze",
			"BalloonLeak",
			"GiantPurr",
			"WindGust",
			"WindRush",
			"ChoirSwell",
			"Heartbeat",
			"BigHit",
			"StretchCreak",
			"BubblesRise",
			"HushIn",
			"Choir",
			"MusicBoxNote",
			"FairyDust",
			"ImpactBig",
			"GlassChime",
		},
	},
	Compose = Compose,
}

return Show
