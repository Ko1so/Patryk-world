--!strict
-- Sample show "Comet Egg", the pattern for every world show (eggs/WORLD_SHOWS.md).
-- A star falls on the egg in bright daylight and brings its night along. The comet it broke off from flies by, comes back
-- and passes right over our heads. In the secret show it breaks the sky, and a fox made of stars bends down to the egg.
-- One function per beat, in the order in which they are seen; all times are at the top.

local HatchContext = require(script.Parent.Parent:WaitForChild("HatchContext"))
local HatchReveal = require(script.Parent.Parent:WaitForChild("HatchReveal"))
local HatchTypes = require(script.Parent.Parent:WaitForChild("HatchTypes"))

type Context = HatchContext.Context
type Puppet = HatchTypes.Puppet

local rgb = Color3.fromRGB
local rad = math.rad
local turn = CFrame.Angles

local PALETTE = {
	Cover = rgb(88, 66, 190),
	Main = rgb(94, 78, 214),
	Accent = rgb(120, 246, 220),
	Light = rgb(255, 243, 206),
	Dark = rgb(26, 18, 74),
}
local NIGHT_FLOOR = { rgb(104, 94, 190), rgb(90, 80, 172), rgb(120, 110, 206) }
local CRYSTALS = { rgb(92, 214, 214), rgb(132, 112, 240), rgb(84, 156, 244) }
local HORIZON = rgb(90, 63, 180)

-- Beats, in seconds. The first ones are the same in every tier, so nobody knows the result early.
local STAR_LANDS = 0.6
local NIGHT_THERE = 1.2
local HINT = 0.95
local FLY_BY, FLY_BY_END = 1.35, 2.55
local RETURN, OVERHEAD, GONE_BY = 2.7, 4.55, 5.35
local SKY_BREAKS, DEEP_SKY = 4.95, 5.85
local FOX_DRAWN, FOX_WAKES, FOX_BENDS, BOOP, FOX_BACK = 6.75, 7.35, 7.75, 8.5, 8.75
local HUSH = 0.62

local EGG_TOP = Vector3.new(0, 3.3, 0)
-- He begins beside the egg. From the fly-by on he stands at the lookout: small, between the camera and the giant
local BESIDE_EGG = CFrame.lookAt(Vector3.new(3.4, 0, -1.4), Vector3.new(0, 0, 0.6))
local LOOKOUT = CFrame.lookAt(Vector3.new(2.7, 0, -5), Vector3.new(1, 0, 6))
-- For the hit he makes room for the camera
local ASIDE = CFrame.lookAt(Vector3.new(4.3, 0, -0.6), Vector3.new(0, 0, 0))

local FAR_COMET_SCALE, COMET_SCALE = 4.4, 13
local FOX_SCALE = 13
-- The fox looks over the edge of the world, touches the egg with its nose, and watches the pet at the end
local FOX_FAR = CFrame.new(0, -10, 128)
local FOX_NEAR = CFrame.new(0, -40, 74)
local FOX_WATCHES = CFrame.new(0, -48, 128)
local FOX_DARK = rgb(5, 3, 18)
local FOX_COLORS: { [string]: Color3 } = { fur = rgb(86, 68, 190), nose = rgb(255, 143, 189) }

-- 1 and 2: an ordinary day, and one star too many in it
local function fallingStar(ctx: Context)
	ctx.ActorHome = BESIDE_EGG
	ctx.World:Start({ Sky = "Plaza" })
	ctx.Cam:Key(0, Vector3.new(1.5, 2.3, -14), Vector3.new(0.9, 3.9, 0), 48)
	ctx.Cam:Key(STAR_LANDS, Vector3.new(1.3, 2.3, -13), Vector3.new(0.7, 2.7, 0), 46)

	local star = ctx:Prop("fx_star4")
	star.Tint, star.TintAmount = PALETTE.Light, 1
	local trail = ctx:Stream(
		ctx:Like("Glow", { Colors = { PALETTE.Light, PALETTE.Accent }, Size = { 0.8, 0.4, 0 } }),
		CFrame.identity,
		60
	)
	trail.On = true
	ctx:Track(0, STAR_LANDS, "InQuad", function(alpha, elapsed)
		-- It comes from far away behind the egg, in a curve
		local place = Vector3.new(-9, 24, 44):Lerp(EGG_TOP, alpha)
			+ Vector3.new(0, 5 * math.sin(alpha * math.pi), 0)
		star.CF = CFrame.new(place) * turn(0, 0, elapsed * 5)
		star.Scale = Vector3.one * (2.2 - 1.4 * alpha)
		trail.CF = star.CF
	end)
	ctx:State(STAR_LANDS, function()
		star.Visible = false
		trail.On = false
	end)
	ctx:Act(0.08, "LookUp", 0.2)
	ctx:ActLook(0.04, star, 0.15)
	ctx:Sound(0.02, "FallingTone", { Volume = 0.5, Speed = 1.6, Until = STAR_LANDS, FadeOut = 0.1 })
end

-- 3: the night runs out from the egg over floor, sky and land in one wave
local function takeover(ctx: Context): any
	local at = STAR_LANDS
	ctx:Ring(at, { At = EGG_TOP, Color = PALETTE.Light, To = 7 })
	ctx:Burst(at, ctx:Like("Spark", { Colors = { PALETTE.Light, PALETTE.Accent } }), EGG_TOP, 26)
	ctx:Shake(at, 0.5, 0.4)
	ctx:SoundHit(at, "Impact")
	ctx:Sound(at, "SkyTurn", { Volume = 0.7 })
	-- The egg ducks under the hit and swings back
	ctx:Track(at, at + 0.5, "Hit", function(alpha)
		ctx.Egg.AddScale = Vector3.new(1 + 0.12 * alpha, 1 - 0.16 * alpha, 1 + 0.12 * alpha)
	end)
	ctx.World:Sky(at, NIGHT_THERE, "dome", {
		Kind = "Sweep",
		Light = { ClockTime = 15, SunPower = 1.7, Ambient = rgb(112, 104, 178) },
	})
	ctx.World:Ground(at, NIGHT_THERE + 0.1, {
		Color = NIGHT_FLOOR,
		Move = "Flip",
		Rest = "Broken",
		Power = 0.6,
		Gap = 0.07,
		Glow = PALETTE.Accent,
		Far = rgb(64, 46, 140),
	})
	ctx:Act(at + 0.02, "StepBack", 0.22)
	ctx:ActLook(at, ctx.Egg)
	return ctx.World:Raise(at + 0.12, {
		Model = { "w_crystals", "w_spire", "w_crystals" },
		Count = 13,
		Ring = { 17, 52 },
		Arc = { -125, 125 },
		Scale = { 0.8, 1.7 },
		Color = CRYSTALS,
		Haze = HORIZON,
		Way = "Rise",
		Spread = 0.4,
	})
end

local function newComet(ctx: Context): Puppet
	local comet = ctx:Prop("prop_great_comet")
	comet.Visible = false
	ctx:Loop(0, 1e6, function(elapsed)
		comet.Pose.core = turn(0, 0, elapsed * 0.9)
		comet.Pose.tail = turn(0, 0, elapsed * -0.6)
		comet.Pose.veil = turn(0, 0, elapsed * 0.4)
	end)
	return comet
end

-- 4, small: "it is not over yet". The comet crosses the whole sky behind the egg, he turns after it
local function flyBy(ctx: Context, comet: Puppet)
	ctx:CrackTo(NIGHT_THERE, NIGHT_THERE + 0.2, 0.35)
	ctx:Sound(NIGHT_THERE, "Crack1")
	local function place(alpha: number): Vector3
		return Vector3.new(-190 + 380 * alpha, 30 + 36 * math.sin(alpha * math.pi), 150)
	end
	ctx:State(FLY_BY, function()
		comet.Visible = true
		comet.Scale = Vector3.one * FAR_COMET_SCALE
	end)
	ctx:Track(FLY_BY, FLY_BY_END, "Linear", function(alpha)
		comet.CF = CFrame.lookAt(place(alpha), place(alpha + 0.02))
		comet.Visible = alpha < 1
	end)
	ctx.World:Ground(
		FLY_BY,
		FLY_BY_END,
		{ At = Vector3.new(-60, 0, 40), Move = "Hop", Height = 0.8 }
	)
	ctx:ActMove(FLY_BY - 0.1, 0.5, LOOKOUT, "Walk")
	ctx:ActLook(FLY_BY, comet, 0.25)
	ctx:Act(FLY_BY + 0.45, "Point", 0.3)
	ctx.Cam:Key(NIGHT_THERE, Vector3.new(1, 2, -13.5), Vector3.new(0.4, 3, 0), 48)
	ctx.Cam:Key(FLY_BY + 0.6, Vector3.new(0.7, 1.5, -16.5), Vector3.new(0.3, 6.4, 0), 60)
	ctx:SoundHit(FLY_BY + 0.6, "WhooshBig")
	ctx:Sound(FLY_BY, "FairyDust", { Volume = 0.6 })
end

-- 4, full: it has turned round and comes straight at us, over the egg and over the camera
local function overhead(ctx: Context, comet: Puppet)
	ctx:State(RETURN, function()
		comet.Visible = true
		comet.Scale = Vector3.one * COMET_SCALE
	end)
	ctx:Track(RETURN, GONE_BY, "Linear", function(alpha, elapsed)
		-- Every tenth of a second it looks bigger by the same share: that reads as coming closer
		local share = elapsed / (OVERHEAD - RETURN)
		local depth = 380 * math.exp(-2.4 * share) - 34 * share ^ 4
		comet.CF = CFrame.lookAt(
			Vector3.new(0, 50 + 26 * share ^ 3, depth),
			Vector3.new(0, 46 + 26 * share ^ 3, depth - 40)
		)
		comet.Visible = alpha < 1
	end)
	ctx:ActLook(RETURN, comet, 0.3)
	ctx:Act(RETURN, "Stand", 0.3)
	ctx:Act(RETURN + 0.75, "Brace", 0.35)
	ctx:Act(OVERHEAD - 0.35, "Crouch", 0.3)
	-- The stones feel it first
	ctx.World:Ground(RETURN + 0.5, RETURN + 1.4, {
		At = Vector3.new(0, 0, 50),
		Move = "Hop",
		Rest = "Float",
		Power = 0.8,
		Gap = 0.16,
	})
	ctx.World:Light(RETURN + 0.6, OVERHEAD, { SunPower = 2.6, Ambient = rgb(150, 210, 214) })
	ctx.Cam:Key(RETURN, Vector3.new(0.5, 1.5, -16.5), Vector3.new(0.2, 6.6, 0), 60)
	ctx.Cam:Key(OVERHEAD - 0.7, Vector3.new(0.2, 1.4, -16), Vector3.new(0.1, 9.5, 0), 68)
	ctx.Cam:Key(OVERHEAD + 0.15, Vector3.new(0.2, 1.4, -15.4), Vector3.new(0.1, 13, 0), 74)
	ctx:Shake(RETURN + 1, 0.5, 1.2)
	ctx:Shake(OVERHEAD - 0.05, 1.5, 1)
	ctx:SpeedLines(OVERHEAD - 0.5, OVERHEAD + 0.35, { Color = PALETTE.Accent })
	ctx:Sound(RETURN, "BigRumble", { Volume = 0.8, Until = GONE_BY, FadeOut = 0.4 })
	ctx:SoundHit(OVERHEAD, "RockBlast")
end

-- The world breaks once more: the comet has knocked the sky loose, and there is a deeper one behind it
local function breakTheSky(ctx: Context, crystals: any)
	ctx.World:Sink(SKY_BREAKS, crystals, { Way = "Fly", Seconds = 0.8 })
	ctx.World:Sky(SKY_BREAKS, DEEP_SKY, "dome_deep", {
		Kind = "Fall",
		Light = { ClockTime = 14, SunPower = 1.6, Ambient = rgb(128, 104, 176) },
	})
	ctx.World:Ground(SKY_BREAKS, DEEP_SKY, { Rest = "Gone" })
	ctx:SoundHit(SKY_BREAKS + 0.1, "GlassWall")
	ctx:Act(SKY_BREAKS + 0.4, "LookUp", 0.5)
	ctx:ActLook(SKY_BREAKS, Vector3.new(0, 40, 90), 0.4)
	ctx.Cam:Key(DEEP_SKY, Vector3.new(0.5, 1.7, -18), Vector3.new(0.1, 9.5, 0), 66)
end

-- The giant of the secret: lines between stars, then a head in the dark, then two open eyes
local function skyFox(ctx: Context)
	local fox = ctx:Prop("prop_sky_fox", FOX_FAR)
	fox.Visible = false
	fox.Scale = Vector3.one * FOX_SCALE
	-- First only a darkness without stars. Then lines run through it, from the chin to the ears
	local dark = { "head", "earL", "earR", "nose" }
	local lines = { "lineLow", "lineSide", "lineTop", "lineEarL", "lineEarR" }
	ctx:State(DEEP_SKY - 0.5, function()
		fox.Visible = true
		fox.Hidden.eyes, fox.Hidden.shut = true, true
		for _, name in dark do
			fox.PartTint[name] = FOX_DARK
		end
		for _, name in lines do
			fox.Hidden[name] = true
		end
	end)
	ctx:Track(DEEP_SKY - 0.5, DEEP_SKY + 0.15, "OutCubic", function(alpha)
		fox.CF = FOX_FAR * CFrame.new(0, -170 * (1 - alpha), 0)
	end)
	local step = (FOX_DRAWN - DEEP_SKY) / #lines
	for i, name in lines do
		local at = DEEP_SKY + (i - 1) * step
		ctx:Track(at, at + step * 1.6, "OutCubic", function(alpha)
			fox.Hidden[name] = false
			fox.PartScale[name] = Vector3.new(math.max(alpha, 0.02), math.max(alpha, 0.02), 1)
		end)
		ctx:Sound(
			at,
			"GlassChime",
			{ Volume = 0.4 + 0.1 * i, Speed = 0.8 + 0.1 * i, Until = at + 1 }
		)
	end
	-- It sleeps. Its own colour comes with the first breath
	ctx:State(FOX_DRAWN + 0.1, function()
		fox.Hidden.shut = false
	end)
	ctx:Track(FOX_DRAWN, FOX_WAKES, "InOutSine", function(alpha)
		for _, name in dark do
			fox.PartTint[name] = FOX_DARK:Lerp(FOX_COLORS[name] or FOX_COLORS.fur, alpha)
		end
	end)

	ctx:Track(FOX_WAKES, FOX_WAKES + 0.35, "OutBack", function(alpha)
		fox.Hidden.eyes, fox.Hidden.shut = false, true
		fox.PartScale.eyes = Vector3.new(1, math.max(alpha, 0.05), 1)
	end)
	ctx:Track(FOX_WAKES, FOX_WAKES + 0.6, "OutElastic", function(alpha)
		fox.Pose.earL = turn(0, 0, rad(-14) * (1 - alpha))
		fox.Pose.earR = turn(0, 0, rad(14) * (1 - alpha))
	end)
	ctx:SoundHit(FOX_WAKES + 0.1, "EyesOpen")
	ctx:Act(FOX_WAKES + 0.05, "LookUp", 0.25)
	ctx:ActLook(FOX_WAKES, function()
		return ctx:PointOf(fox, "eyes")
	end, 0.2)

	-- It bends down, and the biggest nose of the world touches the egg very gently
	ctx:Track(FOX_BENDS, BOOP, "InOutCubic", function(alpha)
		fox.CF = FOX_FAR:Lerp(FOX_NEAR, alpha)
	end)
	ctx:Track(BOOP, BOOP + 0.45, "Hit", function(alpha)
		ctx.Egg.Add = turn(rad(-13) * alpha, 0, 0)
	end)
	ctx:Ring(BOOP, { At = Vector3.new(0, 2.2, 1.4), Color = PALETTE.Accent, To = 5 })
	ctx:CrackTo(BOOP, BOOP + 0.12, 0.7)
	ctx:Sound(FOX_BENDS, "GiantPurr", { Volume = 0.7 })
	ctx:SoundHit(BOOP, "DuckSqueak")
	ctx:ActMove(FOX_BENDS, 0.45, ASIDE, "Walk")
	ctx:Act(FOX_BENDS + 0.45, "Crouch", 0.3)
	ctx.Cam:Key(FOX_WAKES, Vector3.new(0.4, 1.5, -18), Vector3.new(0.1, 9.5, 0), 64)
	ctx.Cam:Key(BOOP, Vector3.new(-0.8, 1.5, -13), Vector3.new(0, 6, 0), 66)
	ctx.Cam:Key(BOOP + 0.3, Vector3.new(-0.8, 1.5, -12.8), Vector3.new(0, 5.8, 0), 66)

	-- Then it only watches
	ctx:Track(FOX_BACK, ctx.T.Pop, "InOutSine", function(alpha)
		fox.CF = FOX_NEAR:Lerp(FOX_WATCHES, alpha)
	end)
	ctx:Loop(ctx.T.Pop, 1e6, function(elapsed)
		fox.Add = CFrame.new(0, math.sin(elapsed * 0.8) * 1.4, 0)
	end)
end

-- 6: everything flows into the egg, then nothing at all, then the hit
local function hushAndHit(ctx: Context)
	local pop = ctx.T.Pop
	local still = pop - HUSH
	if ctx.TierIndex > 1 then
		ctx:Swirl(still - 0.75, still + 0.15, {
			Model = "fx_star4",
			Count = 34,
			At = ctx.Egg,
			Colors = { PALETTE.Accent, PALETTE.Light },
		})
		ctx.Cam:Key(still + 0.05, Vector3.new(0.2, 1.9, -9.5), Vector3.new(0, 1.9, 0), 44)
		ctx.Cam:Key(pop, Vector3.new(0.2, 1.8, -8.4), Vector3.new(0, 1.9, 0), 42)
		ctx:Hush(still, pop)
		if ctx.TierIndex < 4 then
			ctx:ActMove(still - 0.65, 0.5, ASIDE, "Walk")
		end
		ctx:Act(still, "CoverEyes")
		ctx:ActLook(still, ctx.Egg)
		ctx:SoundHit(still + 0.2, "HushIn")
		ctx:Pillar(pop, { At = Vector3.new(0, 0, 3), Life = 0.7 })
		ctx:SoundHit(pop, "BigHit")
	else
		ctx.Cam:Key(pop, Vector3.new(0.9, 2.3, -12), Vector3.new(0.5, 2.1, 0), 42)
		ctx:Sound(NIGHT_THERE, "Crack2")
	end
	ctx:CrackTo(if ctx.TierIndex > 1 then still else NIGHT_THERE - 0.1, pop, 1, "InQuad")
	-- The egg swells and holds its breath
	ctx:Loop(pop - 0.3, pop, function(elapsed)
		ctx.Egg.AddScale = Vector3.one * (1 + 0.27 * elapsed)
	end)
	ctx:Shatter(pop)
	ctx:Chunks(pop, {
		Model = "fx_star",
		Count = 12 + 8 * ctx.TierIndex,
		From = ctx.Egg,
		Speed = { 7, 14 },
		Up = 0.5,
		Life = { 0.8, 1.4 },
		Scale = { 0.4, 0.9 },
		Floor = 0.2,
		Colors = { PALETTE.Accent, PALETTE.Light, ctx.TierColor },
	})
end

local function Compose(ctx: Context)
	local tier = ctx.TierIndex
	fallingStar(ctx)
	local crystals = takeover(ctx)
	-- 5: the rarity light, in every tier at the same moment
	ctx:TierHint(HINT)
	if tier >= 2 then
		local comet = newComet(ctx)
		flyBy(ctx, comet)
		if tier >= 3 then
			overhead(ctx, comet)
		end
	end
	if tier >= 4 then
		breakTheSky(ctx, crystals)
		skyFox(ctx)
	elseif tier == 3 then
		ctx.World:Light(OVERHEAD + 0.1, GONE_BY, { SunPower = 1.6, Ambient = rgb(112, 104, 178) })
	end
	hushAndHit(ctx)
	-- 7 and 8 are shared: black shape, climbing odds, eyes, colour, card, he cheers
	ctx.RevealDim = 0.6
end

local Show: HatchReveal.Show = {
	Config = {
		Title = "Comet Egg",
		Palette = PALETTE,
		CoreColor = rgb(255, 236, 170),
		Timing = {
			Common = { Pop = 1.5, Card = 2.1, Settle = 2.6 },
			Rare = { Pop = 3.3, Card = 4.4, Settle = 5 },
			Legendary = { Pop = 6, Card = 7.9, Settle = 8.7 },
			Secret = { Pop = 9.8, Card = 12.6, Settle = 13.5 },
		},
		-- 9: the way out. The night breaks like glass, and the game is behind it
		Veil = { Style = "Glass", Line = PALETTE.Light },
		-- Every sound of this file and of the Stages in pets.luau
		Sounds = {
			"FallingTone",
			"Impact",
			"SkyTurn",
			"Crack1",
			"Crack2",
			"WhooshBig",
			"FairyDust",
			"BigRumble",
			"RockBlast",
			"GlassWall",
			"GlassChime",
			"EyesOpen",
			"GiantPurr",
			"DuckSqueak",
			"HushIn",
			"BigHit",
			"Twinkle",
		},
	},
	Compose = Compose,
}

return Show
