--!strict
-- M18: what every hatch from Rare up shows between the pop and the card: the pet as a black shape with a bright rim, the
-- odds that climb to the number of the card, two eyes that open. The colour comes back at Moments.Color.
-- The counter runs evenly on a logarithmic scale and stops at the true odds: it never slows down in front of a better
-- value and never passes its goal (eggs/WORLD_SHOWS.md, section 3).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HatchConfig = require(Shared:WaitForChild("Config"):WaitForChild("HatchConfig"))
local HatchContext = require(script.Parent:WaitForChild("HatchContext"))
local HatchEase = require(script.Parent:WaitForChild("HatchEase"))
local HatchPuppet = require(script.Parent:WaitForChild("HatchPuppet"))
local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))

type Context = HatchContext.Context
type Puppet = HatchTypes.Puppet
type PetMotion = HatchTypes.PetMotion

export type Moments = {
	CountFrom: number,
	CountTo: number,
	Eyes: number,
	Color: number,
	Card: number,
}

local BLACK = Color3.fromRGB(9, 8, 16)
local WHITE = Color3.new(1, 1, 1)
local COLOR_SECONDS = 0.2
-- How far behind the pet its bright copy stands, and how much bigger every mesh of it is
local RIM_BEHIND, RIM_WIDTH = 0.07, 0.24
-- Of a model that is not from a pack: smaller pieces (share of its size) and clear ones get no bright edge
local RIM_LEAST, RIM_CLEAR, RIM_PARTS = 0.15, 0.6, 40
local TICKS_PER_SECOND = 9
-- Seconds after the pop until the shape can be seen as it stands, by its way to arrive. The counter waits for it, but it
-- always has some time left to climb.
local SEEN_AFTER: { [HatchContext.Arrival]: number } =
	{ Jump = 0.42, Drop = 0.36, Rise = 0.36, Slide = 0.36, Float = 0.62, Grow = 0.14 }
local MIN_COUNT_SECONDS = 0.3
local FACE = CFrame.Angles(math.pi / 2, 0, 0)

local HatchClimb = {}

function HatchClimb.IsOn(ctx: Context): boolean
	return ctx.TierIndex >= 2 and ctx.Pet ~= nil
end

function HatchClimb.GetMoments(ctx: Context): Moments
	local pop, card = ctx.T.Pop, ctx.T.Card
	local length = card - pop
	local eyes = card - math.clamp(length * 0.26, 0.26, 0.6)
	local countTo = eyes - 0.03
	local seen = pop + math.max(length * 0.14, SEEN_AFTER[ctx.Arrival] or 0)
	return {
		CountFrom = math.max(math.min(seen, countTo - MIN_COUNT_SECONDS), pop + length * 0.14),
		CountTo = countTo,
		Eyes = eyes,
		Color = card - COLOR_SECONDS / 2,
		Card = card,
	}
end

-- What the counter shows at `alpha` (0..1) of its way
function HatchClimb.GetValue(oneIn: number, alpha: number): number
	if alpha >= 1 then
		return oneIn
	end
	return math.min(math.floor(math.exp(math.log(oneIn) * math.max(alpha, 0)) + 1e-6), oneIn)
end

local function composeCounter(ctx: Context, moments: Moments, oneIn: number)
	local seconds = moments.CountTo - moments.CountFrom
	local color = ctx.TierColor
	local punchAt, lastWord = -10, 1
	ctx:Loop(moments.CountFrom, moments.Card, function(elapsed)
		local alpha = math.min(elapsed / seconds, 1)
		local value = HatchClimb.GetValue(oneIn, alpha)
		local word, index = HatchConfig.GetLuckWord(value)
		if index ~= lastWord then
			lastWord, punchAt = index, elapsed
		end
		if alpha >= 1 and punchAt < seconds then
			punchAt = seconds
		end
		local punch = 1 - math.clamp((elapsed - punchAt) / 0.22, 0, 1)
		local left = (moments.Card - moments.CountFrom - elapsed) / COLOR_SECONDS
		ctx.Backend.Counter({
			Text = HatchConfig.FormatOdds(value),
			Color = WHITE:Lerp(color, alpha),
			Word = word.Text,
			WordColor = word.Color,
			Punch = if ctx.Reduced then 0 else punch * punch,
			Alpha = 1 - math.clamp(math.min(elapsed / 0.1, left), 0, 1),
		})
	end)
	ctx:State(moments.Card, function()
		ctx.Backend.Counter(nil)
	end)

	local ticks = math.max(math.floor(seconds * TICKS_PER_SECOND), 2)
	for i = 0, ticks - 1 do
		local share = i / ticks
		ctx:Sound(
			moments.CountFrom + share * seconds,
			"CountTick",
			{ Speed = 0.9 + 0.75 * share, Volume = 0.6 }
		)
	end
	for i, word in HatchConfig.LuckWords do
		if i > 1 and word.From <= oneIn then
			ctx:Sound(
				moments.CountFrom + math.log(word.From) / math.log(oneIn) * seconds,
				"Sparkle",
				{ Speed = 0.86 + 0.09 * i, Volume = 0.7 }
			)
		end
	end
	ctx:SoundHit(moments.CountTo, "ChimeNote", { Volume = 0.8 })
end

-- Middle of both eyes in model space and their size. Pets with a part "eyes" need nothing, others say it in pets.luau.
function HatchClimb.FindEyes(pet: Puppet, motion: PetMotion?): ({ Vector3 }, number, string)
	local def = pet.Def
	if motion and motion.Eyes then
		return motion.Eyes,
			motion.EyeSize or def.Size.Y * 0.1,
			if def.Parts.eyes then "eyes" elseif def.Parts.head then "head" else "body"
	end
	local low, high: Vector3? = nil, nil
	for _, mesh in def.Meshes do
		if mesh.Part == "eyes" then
			local a, b = mesh.Offset - mesh.Size / 2, mesh.Offset + mesh.Size / 2
			low = if low then (low :: Vector3):Min(a) else a
			high = if high then (high :: Vector3):Max(b) else b
		end
	end
	if low and high then
		local size, middle = high - low, (low + high) / 2
		if size.X < size.Y * 1.35 then
			-- One big eye
			return { Vector3.new(middle.X, middle.Y, low.Z) }, size.Y * 0.8, "eyes"
		end
		local wide = math.min(size.Y, size.X / 2) * 0.62
		local apart = size.X / 2 - wide * 0.8
		return {
			Vector3.new(middle.X - apart, middle.Y, low.Z),
			Vector3.new(middle.X + apart, middle.Y, low.Z),
		},
			wide,
			"eyes"
	end
	local size = def.Size
	local face = Vector3.new(def.Center.X, size.Y * 0.68, def.Center.Z - size.Z * 0.46)
	return {
		face - Vector3.new(size.X * 0.15, 0, 0),
		face + Vector3.new(size.X * 0.15, 0, 0),
	},
		size.Y * 0.1,
		if def.Parts.head then "head" else def.Meshes[1].Part
end

local function composeEyes(ctx: Context, moments: Moments, motion: PetMotion?)
	local pet = ctx.Pet
	local disc = ctx:FindDef("fx_disc")
	if not disc then
		return
	end
	local points, size, part = HatchClimb.FindEyes(pet, motion)
	local glow = HatchPuppet.GlowDef(disc)
	local eyes: { { Puppet: Puppet, Point: Vector3, Wide: number } } = {}
	for _, point in points do
		for layer, wide in { 1, 1.5 } do
			local puppet = ctx:_add(glow)
			puppet.Visible = false
			puppet.Dim = 0
			puppet.TintAmount = 1
			puppet.Tint = ctx.TierColor:Lerp(WHITE, if layer == 1 then 0.75 else 0.1)
			puppet.Alpha = if layer == 1 then 0 else 0.55
			table.insert(eyes, { Puppet = puppet, Point = point, Wide = wide })
		end
	end
	local finish = moments.Color + COLOR_SECONDS * 0.6
	ctx:Late(moments.Eyes, finish, function(elapsed)
		local open = HatchEase.OutBack(math.clamp(elapsed / 0.16, 0, 1))
		local left = math.clamp((finish - moments.Eyes - elapsed) / 0.1, 0, 1)
		local scale = pet.Scale * pet.AddScale
		for i, eye in eyes do
			local place = HatchPuppet.PointOf(pet, part, eye.Point)
			local wide = size * scale.Y * eye.Wide
			-- The bright one lies in front of its soft edge
			eye.Puppet.CF = place * CFrame.new(0, 0, if i % 2 == 1 then -0.12 else -0.06) * FACE
			eye.Puppet.Scale = Vector3.new(wide * left, 0.3, wide * math.max(open, 0.05) * left)
			eye.Puppet.Visible = not ctx.IsSeeking and left > 0.02
		end
	end)
	ctx:State(finish, function()
		for _, eye in eyes do
			eye.Puppet.Visible = false
		end
	end)
	ctx:SoundHit(moments.Eyes + 0.08, "EyesOpen", { Volume = 0.9 })
end

-- A model from elsewhere may be one part or a hundred: everything that makes its outline
local function getPlainRimDef(def: HatchTypes.ModelDef): HatchTypes.ModelDef
	local copy = table.clone(def)
	copy.Meshes = {}
	local least = def.Size.Magnitude * RIM_LEAST
	for _, mesh in def.Meshes do
		if
			mesh.Part ~= "eyes"
			and (mesh.Alpha or 0) <= RIM_CLEAR
			and mesh.Size.Magnitude >= least
			and #copy.Meshes < RIM_PARTS
		then
			table.insert(copy.Meshes, mesh)
		end
	end
	return HatchPuppet.GlowDef(copy)
end

-- The copy for the bright edge: only the biggest mesh of every part. Painted faces and patches lie on top of it and
-- would shine through the black shape.
local function getRimDef(def: HatchTypes.ModelDef): HatchTypes.ModelDef
	local isStandIn = def.Meshes[1] and def.Meshes[1].Source ~= nil
	if isStandIn then
		return getPlainRimDef(def)
	end
	local biggest: { [string]: HatchTypes.MeshDef } = {}
	for _, mesh in def.Meshes do
		local best = biggest[mesh.Part]
		if not best or mesh.Size.Magnitude > best.Size.Magnitude then
			biggest[mesh.Part] = mesh
		end
	end
	local copy = table.clone(def)
	copy.Meshes = {}
	for _, mesh in def.Meshes do
		if biggest[mesh.Part] == mesh and mesh.Part ~= "eyes" then
			table.insert(copy.Meshes, mesh)
		end
	end
	return HatchPuppet.GlowDef(copy)
end

-- A glowing copy of the pet, moved away from the camera along its own lines of sight: only its edge can be seen
local function composeShape(ctx: Context, moments: Moments)
	local pet = ctx.Pet
	local pop = ctx.T.Pop
	local rimColor = ctx.TierColor:Lerp(WHITE, 0.4)
	local rim = ctx:_add(getRimDef(pet.Def))
	rim.Visible = false
	rim.Dim = 0
	rim.Tint, rim.TintAmount = rimColor, 1
	rim.Pose, rim.PartScale, rim.Hidden = pet.Pose, pet.PartScale, pet.Hidden
	local finish = moments.Color + COLOR_SECONDS

	local tint, amount = pet.Tint, pet.TintAmount
	ctx:State(pop, function()
		tint, amount = pet.Tint, pet.TintAmount
		pet.Tint, pet.TintAmount = BLACK, 1
		pet.Solid = true
		ctx.Backend.Outline(pet, rimColor)
	end)
	ctx:Track(moments.Color, finish, "OutQuad", function(alpha)
		pet.TintAmount = 1 - alpha
		if alpha >= 1 then
			pet.Tint, pet.TintAmount = tint, amount
		end
	end)
	ctx:State(moments.Color, function()
		pet.Solid = false
		ctx.Backend.Outline(pet, nil)
	end)
	ctx:Late(pop, finish, function(elapsed)
		local camera = ctx.Cam:Evaluate(ctx.Tl.Time)
		local eye = camera.Position
		local root = pet.CF * pet.Add
		local away = root.Position - eye
		local fade = math.clamp((finish - pop - elapsed) / COLOR_SECONDS, 0, 1)
		rim.Visible = pet.Visible and not ctx.IsSeeking
		rim.CF = root.Rotation + eye + away * (1 + RIM_BEHIND)
		rim.Scale = pet.Scale * pet.AddScale * (1 + RIM_BEHIND)
		rim.Grow = RIM_WIDTH * math.clamp(elapsed / 0.3, 0.2, 1) * fade
	end)
	ctx:State(finish, function()
		rim.Visible = false
	end)

	-- Soft light behind the shape, so a dark pet stands out in front of a dark world
	local halo = ctx:Stream(
		ctx:Like("Glow", {
			Colors = { rimColor, ctx.TierColor },
			Size = { 5, 9, 10 },
			Life = { 0.7, 0.7 },
			Speed = { 0, 0 },
			Alpha = 0.55,
		}),
		CFrame.identity,
		7
	)
	ctx:Late(pop, moments.Color, function()
		halo.CF = ctx.PlaceOf(pet)
			+ (pet.CF.Position - ctx.Cam:Evaluate(ctx.Tl.Time).Position).Unit * 3
		halo.On = pet.Visible and not ctx.IsSeeking
	end)
	ctx:State(moments.Color, function()
		halo.On = false
	end)

	ctx:Track(pop, pop + 0.25, "InOutSine", function(alpha)
		ctx.Shade = ctx.RevealDim * alpha
	end)
	ctx:Track(moments.Color, moments.Color + 0.3, "InOutSine", function(alpha)
		ctx.Shade = ctx.RevealDim * (1 - alpha)
	end)
end

function HatchClimb.Compose(ctx: Context, motion: PetMotion?): Moments
	local moments = HatchClimb.GetMoments(ctx)
	composeShape(ctx, moments)
	composeEyes(ctx, moments, motion)
	local chance = ctx.PetInfo[1].Chance
	if chance and chance > 0 and chance < 1 then
		composeCounter(ctx, moments, 1 / chance)
	end
	return moments
end

return table.freeze(HatchClimb)
