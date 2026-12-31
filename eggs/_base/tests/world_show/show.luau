--!strict
-- Engine test: uses everything of WORLD_API.md once, in the order of eggs/WORLD_SHOWS.md. Not an egg of the game.

local HatchContext = require(script.Parent.Parent:WaitForChild("HatchContext"))
local HatchReveal = require(script.Parent.Parent:WaitForChild("HatchReveal"))

type Context = HatchContext.Context

local rgb = Color3.fromRGB

local PALETTE = {
	Cover = rgb(120, 82, 200),
	Main = rgb(106, 92, 230),
	Accent = rgb(255, 172, 92),
	Light = rgb(255, 240, 214),
	Dark = rgb(38, 26, 92),
}

local DUSK = { rgb(150, 108, 190), rgb(128, 92, 176), rgb(174, 126, 204) }
local NIGHT = { rgb(52, 92, 150), rgb(40, 76, 134), rgb(66, 112, 170) }

-- Take over at `at`: sky, light, floor and things around in one wave
local function takeOver(ctx: Context, at: number, seconds: number)
	ctx.World:Sky(at, at + seconds, "dome", {
		Kind = "Sweep",
		Angle = 0,
		Light = {
			ClockTime = 17,
			SunPower = 2,
			Ambient = rgb(150, 110, 170),
		},
	})
	ctx.World:Ground(at, at + seconds, {
		Color = DUSK,
		Move = "Flip",
		Gap = 0.1,
		Rest = "Broken",
		Power = 0.8,
		Far = rgb(108, 70, 150),
		Glow = rgb(255, 170, 90),
	})
end

local function Compose(ctx: Context)
	local pop = ctx.T.Pop
	local tier = ctx.TierIndex
	ctx.World:Start({ Sky = "Plaza" })
	ctx.Cam:Key(0, Vector3.new(1.4, 3.1, -13), Vector3.new(0.6, 2.2, 0), 46)

	-- The wrong thing: a small light falls beside the egg
	local spark = ctx:Block({
		Shape = "Ball",
		Size = Vector3.one * 0.4,
		Color = PALETTE.Accent,
		Material = "Neon",
	})
	local turn = pop * (if tier == 1 then 0.36 else 0.24)
	ctx:Track(0.05, turn, "InQuad", function(alpha)
		spark.CF = CFrame.new(-1.6 * alpha, 7 - 6.6 * alpha, -0.4)
	end)
	ctx:State(turn, function()
		spark.Visible = false
	end)
	ctx:Act(0.12, "LookUp", 0.3)
	ctx:ActLook(0.05, spark)

	takeOver(ctx, turn, if tier == 1 then 0.45 else 0.7)
	ctx:Ring(
		turn,
		{ At = Vector3.new(-1.6, 0.3, -0.4), Color = PALETTE.Accent, To = 9, Life = 0.6 }
	)
	ctx:Act(turn + 0.05, "StepBack", 0.25)
	ctx:ActLook(turn + 0.05, ctx.Egg)
	local trees = ctx.World:Raise(turn + 0.15, {
		Model = { "fx_crystal", "fx_rock" },
		Count = 14,
		Ring = { 14, 34 },
		Scale = { 4, 9 },
		Color = { rgb(120, 80, 210), rgb(200, 110, 220) },
		Haze = rgb(224, 110, 150),
		Lean = 12,
		Way = "Rise",
	})
	ctx:TierHint(turn + 0.35)

	if tier == 1 then
		ctx.Cam:Key(pop, Vector3.new(0.4, 2.4, -10), Vector3.new(0, 1.9, 0), 42)
		ctx:CrackTo(turn, pop, 1, "InQuad")
	else
		ctx.Cam:Key(turn, Vector3.new(1.8, 2.8, -11.4), Vector3.new(0.4, 2.2, 0), 46)
		ctx.Cam:Key(turn + 0.9, Vector3.new(2.6, 2, -15), Vector3.new(0.3, 4, 0), 56, "Flow")
		ctx:SpeedLines(turn + 0.1, turn + 0.9)
		ctx:CrackTo(turn + 0.8, turn + 1, 0.35)
		ctx:Swirl(
			pop - 1.2,
			pop - 0.1,
			{ Model = "fx_star", At = ctx.Egg, Colors = { PALETTE.Accent, PALETTE.Light } }
		)
		ctx:Hush(pop - 0.75, pop, { Depth = 0.85 })
		ctx:Act(pop - 0.7, "CoverEyes", 0.3)
		ctx:CrackTo(pop - 0.6, pop, 1, "InQuad")
		ctx:Pillar(pop, { At = Vector3.new(0, 0, 3), Color = ctx.TierColor, Life = 0.6 })
	end
	if tier >= 3 then
		-- The giant looks in from behind the horizon
		local giant = pop * 0.45
		local eye = ctx:Prop("w_eye", CFrame.new(0, -60, 90))
		eye.Scale = Vector3.one * 7
		ctx:Track(giant, giant + 0.8, "OutCubic", function(alpha)
			eye.CF = CFrame.new(0, -60 + 78 * alpha, 90)
		end)
		ctx:Bolt(giant + 0.5, Vector3.new(-14, 34, 40), Vector3.new(-9, 0, 14))
		ctx:Bolt(
			giant + 0.8,
			Vector3.new(20, 36, 44),
			Vector3.new(12, 0, 18),
			{ Color = PALETTE.Accent }
		)
		ctx.World:Ground(
			giant + 0.5,
			giant + 1.2,
			{ Rest = "Float", Gap = 0.2, Move = "Hop", At = Vector3.new(0, 0, 40) }
		)
		ctx:Act(giant + 0.2, "Brace", 0.3)
		ctx:ActLook(giant, eye)
		ctx.Cam:Key(
			giant + 0.9,
			Vector3.new(3.4, 1.2, -15),
			Vector3.new(0, 6.5, 0),
			62,
			"InOutSine"
		)
		ctx:Track(pop - 0.7, pop - 0.1, "InQuad", function(alpha)
			eye.CF = CFrame.new(0, 18 - 80 * alpha, 90)
			eye.Visible = alpha < 1
		end)
	end
	if tier >= 4 then
		-- The second world behind the first
		local second = pop * 0.7
		local rift =
			ctx:Rift(second - 0.7, { At = CFrame.new(0, 7, 9), Size = 1, Until = second + 0.2 })
		rift.Visible = false
		ctx.World:Sink(second - 0.3, trees, { Way = "Fly" })
		ctx.World:Sky(
			second,
			second + 0.9,
			"dome_night",
			{ Kind = "Fall", Light = { ClockTime = 14, Ambient = rgb(90, 120, 180) } }
		)
		ctx.World:Ground(
			second,
			second + 0.9,
			{ Color = NIGHT, Rest = "Gone", Far = "None", Glow = rgb(120, 230, 255) }
		)
		ctx:Act(second, "RaiseArms", 0.4)
	end
	ctx.Cam:Key(pop, Vector3.new(0.6, 2, -8.2), Vector3.new(0, 1.9, 0), 44, "InOutSine")
	ctx:Act(pop, "Land", 0.12)
	ctx:Shatter(pop)
	ctx:Chunks(pop, {
		Model = "fx_star",
		Count = 10 + 8 * tier,
		From = ctx.Egg,
		Speed = { 7, 13 },
		Up = 0.5,
		Life = { 0.8, 1.3 },
		Scale = { 0.4, 0.8 },
		Floor = 0.2,
		Colors = { PALETTE.Accent, PALETTE.Light, ctx.TierColor },
	})
end

local Show: HatchReveal.Show = {
	Config = {
		Title = "World Test",
		Palette = PALETTE,
		Timing = {
			Common = { Pop = 1.5, Card = 2.1, Settle = 2.6 },
			Rare = { Pop = 3.2, Card = 4.3, Settle = 5 },
			Legendary = { Pop = 5.6, Card = 7.5, Settle = 8.4 },
			Secret = { Pop = 8.8, Card = 11.6, Settle = 12.6 },
		},
		CoreColor = rgb(255, 214, 120),
		Ambient = rgb(150, 138, 176),
		Veil = { Style = "Glass", Line = rgb(255, 244, 214) },
		Sounds = {},
	},
	Compose = Compose,
}

return Show
