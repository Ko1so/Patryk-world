--!strict
-- M18: the part every show shares: the pet jumps out, lands on ctx.Home, shows its own move, the card comes up and
-- the pet idles until the player continues. From Rare up it is a black shape first and the odds climb (HatchClimb).
-- A show may replace the jump with its own Reveal(ctx).

local HatchClimb = require(script.Parent:WaitForChild("HatchClimb"))
local HatchContext = require(script.Parent:WaitForChild("HatchContext"))
local HatchEffects = require(script.Parent:WaitForChild("HatchEffects"))
local HatchFrame = require(script.Parent:WaitForChild("HatchFrame"))
local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))

type Context = HatchContext.Context
type Puppet = HatchTypes.Puppet
type PetMotion = HatchTypes.PetMotion

export type Show = {
	Config: HatchTypes.ShowConfig,
	-- Everything from the first frame to the burst at ctx.T.Pop
	Compose: (ctx: Context) -> (),
	-- Optional: the show brings the best pet to ctx.Home itself. ctx.Arrival is enough for most shows.
	Reveal: ((ctx: Context) -> ())?,
}

export type MotionLookup = (petName: string) -> PetMotion?

local FOREVER = 1e6
local REST = CFrame.identity
-- Pets are shown at the same height whatever their model size
local HERO_HEIGHT = 4.2
local HERO_WIDTH = 5.4
local HERO_DEPTH = 5.4
local HUGE_SCALE = 1.22
local GROUP_SCALE = 0.62
local REVEAL_SECONDS = 1.5
local BLINK_EVERY = 3.4
local BLINK_SECONDS = 0.16
-- The black shape idles; its own move grows out of that
local BLEND_SECONDS = 0.2
local HOP_SECONDS = 0.42

local HatchReveal = {}

function HatchReveal.GetPetScale(pet: Puppet, isHuge: boolean, isHero: boolean): number
	local size = pet.Def.Size
	local scale = math.min(HERO_HEIGHT / size.Y, HERO_WIDTH / size.X, HERO_DEPTH / size.Z)
	if not isHero then
		return scale * GROUP_SCALE
	end
	return if isHuge then scale * HUGE_SCALE else scale
end

-- Width and height of the best pet on stage
function HatchReveal.GetHeroSize(ctx: Context): Vector2
	local hero = ctx.Pets[1]
	local size = hero.Def.Size * HatchReveal.GetPetScale(hero, ctx.PetInfo[1].IsHuge, true)
	return Vector2.new(size.X, size.Y)
end

-- The final camera, relative to ctx.Home
function HatchReveal.GetFrame(ctx: Context): HatchFrame.Frame
	return HatchFrame.Compute(ctx.Screen, HatchReveal.GetHeroSize(ctx), #ctx.Pets - 1)
end

-- The best pet stands on ctx.Home, the others hover around it
local function getHome(ctx: Context, index: number): CFrame
	if index == 1 then
		return ctx.Home
	end
	local place = HatchFrame.GetOtherPlace(
		ctx.Screen,
		index - 1,
		#ctx.Pets - 1,
		HatchReveal.GetHeroSize(ctx).Y
	)
	return ctx.Home * CFrame.new(place)
end

-- Squash on landing: a short dip that settles
local function landing(elapsed: number): number
	return math.exp(-9 * elapsed) * math.cos(22 * elapsed)
end

-- Every way to arrive: puts the pet somewhere on its way to `home`; alpha runs from 0 to 1
type Path = (pet: Puppet, alpha: number, home: CFrame, egg: Vector3, from: Vector3?) -> ()
type Way = { Path: Path, Seconds: number, Landing: number }

local function easeOut(alpha: number): number
	return 1 - (1 - alpha) ^ 3
end

-- Overshoots a little before it rests at 1
local function easeBack(alpha: number): number
	local back = alpha - 1
	return 1 + 2.4 * back ^ 3 + 1.4 * back ^ 2
end

local WAYS: { [HatchContext.Arrival]: Way } = {
	Jump = {
		Seconds = 0.5,
		Landing = 0.2,
		Path = function(pet, alpha, home, egg)
			local rise = 1 - (1 - alpha) ^ 2
			pet.CF = CFrame.new(
				egg:Lerp(home.Position, rise) + Vector3.new(0, math.sin(alpha * math.pi) * 1.1, 0)
			) * home.Rotation * CFrame.Angles(0, (1 - rise) * math.pi * 1.5, 0)
			local grow = math.clamp(alpha * 2.2, 0.05, 1)
			pet.AddScale = Vector3.new(grow, grow * (1 + 0.22 * math.sin(alpha * math.pi)), grow)
		end,
	},
	Drop = {
		Seconds = 0.42,
		Landing = 0.3,
		Path = function(pet, alpha, home, _, from)
			pet.CF = home * CFrame.new((from or Vector3.new(0, 13, 0)) * (1 - alpha * alpha))
			local stretch = 1 + 0.25 * alpha
			pet.AddScale = Vector3.new(1 / stretch, stretch, 1 / stretch)
		end,
	},
	Rise = {
		Seconds = 0.6,
		Landing = 0.06,
		Path = function(pet, alpha, home)
			local depth = pet.Def.Size.Y * pet.Scale.Y + 0.4
			pet.CF = home * CFrame.new(0, -depth * (1 - easeBack(alpha)), 0)
		end,
	},
	Slide = {
		Seconds = 0.55,
		Landing = 0.08,
		Path = function(pet, alpha, home, _, from)
			local left = 1 - easeOut(alpha)
			local way = from or Vector3.new(11, 0, 0)
			pet.CF = home
				* CFrame.new(way * left)
				* CFrame.Angles(0, 0, -math.sign(way.X) * 0.35 * math.sin(alpha * math.pi))
		end,
	},
	Float = {
		Seconds = 1.1,
		Landing = 0.05,
		Path = function(pet, alpha, home, _, from)
			local left = 1 - alpha * alpha * (3 - 2 * alpha)
			local swing = math.sin(alpha * math.pi * 2) * left
			pet.CF = home
				* CFrame.new((from or Vector3.new(0, 6, 0)) * left + Vector3.new(swing * 0.7, 0, 0))
				* CFrame.Angles(0, 0, swing * 0.16)
		end,
	},
	Grow = {
		Seconds = 0.45,
		Landing = 0,
		Path = function(pet, alpha, home)
			pet.CF = home
			pet.AddScale = Vector3.one * math.max(easeBack(alpha), 0.04)
		end,
	},
}

-- The best pet arrives as the show wants it, all others hop out behind it
local function composeArrival(ctx: Context, hasOwnReveal: boolean)
	local from = ctx.T.Pop
	for index, pet in ctx.Pets do
		local isHero = index == 1
		if isHero and hasOwnReveal then
			continue
		end
		local info = ctx.PetInfo[index]
		local home = getHome(ctx, index)
		local way = if isHero then WAYS[ctx.Arrival] else WAYS.Jump
		local start = from + (index - 1) * math.min(0.09, 0.8 / math.max(#ctx.Pets, 1))
		local seconds = if isHero then math.min(way.Seconds, (ctx.T.Settle - from) * 0.7) else 0.42
		local egg = Vector3.zero
		ctx:State(start, function()
			egg = (ctx.Egg.CF * ctx.Egg.Add).Position
			pet.Visible = true
			pet.CF = home
			pet.Scale = Vector3.one * HatchReveal.GetPetScale(pet, info.IsHuge, isHero)
		end)
		ctx:Loop(start, start + seconds, function(elapsed)
			way.Path(
				pet,
				math.min(elapsed / seconds, 1),
				home,
				egg,
				if isHero then ctx.ArrivalFrom else nil
			)
		end)
		ctx:State(start + seconds, function()
			pet.CF = home
		end)
		ctx:Loop(start + seconds, FOREVER, function(elapsed)
			if elapsed < 0.7 then
				local dip = landing(elapsed) * way.Landing
				pet.AddScale = Vector3.new(1 + dip * 0.6, 1 - dip, 1 + dip * 0.6)
			end
			if not isHero then
				pet.Add = CFrame.new(0, math.sin(elapsed * 2.1 + index) * 0.14, 0)
			end
		end)
	end
end

-- `colour`: when the pet can be seen as it is, the pop for a common one
local function composeEffects(ctx: Context, colour: number)
	local pop = ctx.T.Pop
	local tier = ctx.TierIndex
	local hasClimb = colour > pop
	local middle = ctx.Home * CFrame.new(0, 2, 0)
	-- Rings run along the ground: at the height of the face they would cross it
	local floor = ctx.Home * CFrame.new(0, 0.35, 0)
	if ctx.RevealFx == "None" then
		return
	end
	HatchEffects.Blast(ctx, pop, tier)
	if hasClimb then
		ctx:Ring(
			colour,
			{ At = floor, Color = ctx.TierColor, From = 1, To = 4 + 2.6 * tier, Life = 0.6 }
		)
		ctx:Burst(
			colour,
			ctx:Like("Spark", { Colors = { ctx.TierColor, ctx.Palette.Light } }),
			middle,
			16 + 10 * tier
		)
	end
	if ctx.RevealFx == "Light" then
		return
	end
	ctx:Sound(pop, "Pop", { Volume = 0.7 + 0.1 * tier })
	if hasClimb then
		ctx:SoundHit(colour, "Reveal" .. ctx.Tier)
	else
		ctx:Sound(pop + 0.12, "Reveal" .. ctx.Tier)
	end
	ctx:Shake(pop, 0.35 + 0.3 * tier, 0.3 + 0.12 * tier)
	if tier >= 2 then
		-- Weak and full of colour: a strong pale one lies over a dark world like a grey veil. The light comes from Blast.
		ctx:Flash(pop, ctx.TierColor, 0.1 + 0.03 * tier, 0.3)
	end
	if tier >= 3 then
		local rays = ctx:Rays({
			At = middle * CFrame.new(0, 0, 3),
			Color = ctx.TierColor,
			Count = 9,
			Length = 17,
			Width = 3,
		})
		ctx:Track(colour, colour + 0.5, "OutCubic", function(alpha)
			rays.Power = 0.65 * alpha
		end)
		ctx:Loop(colour, FOREVER, function(elapsed)
			rays.Turn = if ctx.Reduced then 0 else elapsed * 0.22
		end)
		ctx:Burst(colour + 0.15, ctx:Like("Glow", { Colors = { ctx.TierColor } }), middle, 26)
	end
	if ctx.Tier == "Secret" then
		ctx:Ring(
			colour + 0.18,
			{ At = floor, Color = ctx.Palette.Light, From = 1, To = 15, Life = 0.7 }
		)
	end
end

local function composeCamera(ctx: Context, colour: number)
	local pop, settle = ctx.T.Pop, ctx.T.Settle
	local home = ctx.Home
	local frame = HatchReveal.GetFrame(ctx)
	if not ctx.OwnCamera then
		if ctx.Reduced then
			-- One quiet cut, hidden in the burst of the egg
			ctx.Cam:Cut(pop, home * frame.Eye, home * frame.Target, frame.Fov)
		elseif colour > pop then
			-- Low and near at the black shape, creeping closer until the colour comes
			local function near(share: number, side: number): Vector3
				return home
					* Vector3.new(
						side,
						math.max(frame.Eye.Y - 1.1 * (1 - share), 1.35),
						frame.Eye.Z * (0.93 + 0.12 * share)
					)
			end
			local target = home * (frame.Target + Vector3.new(0, 0.25, 0))
			ctx.Cam:Key(pop + (colour - pop) * 0.3, near(0.45, 0.9), target, frame.Fov, "OutCubic")
			ctx.Cam:Key(colour, near(0, 0.35), target, frame.Fov, "InOutSine")
		end
		ctx.Cam:Key(settle, home * frame.Eye, home * frame.Target, frame.Fov, "OutCubic")
	end
	ctx:Loop(settle, FOREVER, function(elapsed)
		if ctx.Reduced then
			return
		end
		local ease = math.min(elapsed / 1.5, 1)
		ctx.Cam.AddEye = home.Rotation
			* Vector3.new(
				math.sin(elapsed * 0.55) * 1.0 * ease,
				math.sin(elapsed * 0.4) * 0.25 * ease,
				0
			)
	end)
end

type Blend = {
	Pose: { [string]: CFrame },
	PartScale: { [string]: Vector3 },
	Add: CFrame,
	AddScale: Vector3,
}

-- Mixes the movement that is over (`old`) with the one the pet does now
local function blendMotion(pet: Puppet, old: Blend, weight: number)
	for part, pose in old.Pose do
		pet.Pose[part] = pose:Lerp(pet.Pose[part] or CFrame.identity, weight)
	end
	for part, pose in pet.Pose do
		if not old.Pose[part] then
			pet.Pose[part] = REST:Lerp(pose, weight)
		end
	end
	for part, scale in old.PartScale do
		pet.PartScale[part] = scale:Lerp(pet.PartScale[part] or Vector3.one, weight)
	end
	pet.Add = old.Add:Lerp(pet.Add, weight)
	pet.AddScale = old.AddScale:Lerp(pet.AddScale, weight)
end

local function composeMotion(ctx: Context, findMotion: MotionLookup, colour: number)
	for index, pet in ctx.Pets do
		local info = ctx.PetInfo[index]
		local motion = findMotion(info.BaseName)
		local blinkAt = 0.8 + (index * 0.7) % BLINK_EVERY
		local revealSeconds = HatchReveal.GetRevealSeconds(motion)
		-- The others show themselves at once; the best pet waits for its colour
		local begin = if index == 1 then colour else ctx.T.Pop
		local waiting = begin - ctx.T.Pop
		if index == 1 and motion and motion.Stage then
			motion.Stage(ctx, pet, begin)
		end
		local old: Blend =
			{ Pose = {}, PartScale = {}, Add = CFrame.identity, AddScale = Vector3.one }
		ctx:Loop(ctx.T.Pop, FOREVER, function(sincePop)
			local elapsed = sincePop - waiting
			table.clear(pet.Pose)
			table.clear(pet.PartScale)
			table.clear(pet.PartTint)
			-- The pet's own movement goes on top of its arrival
			local add, addScale = pet.Add, pet.AddScale
			pet.Add, pet.AddScale = CFrame.identity, Vector3.one
			if motion then
				local isMixed = waiting > 0 and elapsed < BLEND_SECONDS and motion.Reveal ~= nil
				if elapsed < 0 or isMixed then
					motion.Idle(pet, sincePop)
				end
				if isMixed and elapsed >= 0 then
					old.Pose, old.PartScale = table.clone(pet.Pose), table.clone(pet.PartScale)
					old.Add, old.AddScale = pet.Add, pet.AddScale
					table.clear(pet.Pose)
					table.clear(pet.PartScale)
					table.clear(pet.PartTint)
					pet.Add, pet.AddScale = CFrame.identity, Vector3.one
				end
				if elapsed >= 0 then
					if motion.Reveal and elapsed < revealSeconds then
						motion.Reveal(pet, elapsed)
					else
						motion.Idle(pet, elapsed - revealSeconds)
					end
				end
				if isMixed and elapsed >= 0 then
					blendMotion(pet, old, elapsed / BLEND_SECONDS)
				end
			end
			pet.Add = add * pet.Add
			pet.AddScale *= addScale
			HatchReveal.Blink(pet, elapsed - blinkAt)
		end)
	end
end

-- Where the character stands at the end when the show does not say it, relative to ctx.Home
function HatchReveal.GetActorEnd(ctx: Context): CFrame
	local body = if ctx.Actor then ctx.Actor.Def.Size else Vector3.new(4, 5.2, 2)
	local place = HatchFrame.GetActorPlace(
		ctx.Screen,
		HatchReveal.GetHeroSize(ctx),
		#ctx.Pets - 1,
		Vector2.new(body.X, body.Y)
	)
	-- Between the pet and the viewer, so both can see his face
	return ctx.Home * CFrame.lookAt(place, Vector3.new(place.X * 0.35, 0, place.Z - 5))
end

-- The hit of the pop carries him back beside the pet, out of the way of the camera; there he watches the black shape
-- and cheers when the colour comes
local function composeActor(ctx: Context, colour: number)
	local actor = ctx.Actor
	if not actor or ctx.OwnActor then
		return
	end
	local pop = ctx.T.Pop
	local goal = ctx.ActorEnd or HatchReveal.GetActorEnd(ctx)
	ctx.ActorEnd = goal
	ctx.World:ClearSight((ctx.Home * HatchReveal.GetFrame(ctx).Eye), goal.Position)
	local cheer = math.max(colour, pop + HOP_SECONDS + 0.12)
	ctx:ActLook(pop, ctx.Pet, 0.25)
	ctx:Act(pop, "Fall", 0.14)
	ctx:ActMove(pop, HOP_SECONDS, goal, "Hop")
	ctx:Act(pop + HOP_SECONDS - 0.08, "Land", 0.12)
	if cheer > pop + HOP_SECONDS + 0.4 then
		ctx:Act(pop + HOP_SECONDS + 0.25, "Brace", 0.3)
	end
	ctx:Act(cheer, "Cheer", 0.3)
end

function HatchReveal.GetRevealSeconds(motion: PetMotion?): number
	if not motion or not motion.Reveal then
		return 0
	end
	return motion.RevealSeconds or REVEAL_SECONDS
end

-- Closes the eyes for a moment every few seconds
function HatchReveal.Blink(pet: Puppet, elapsed: number)
	if elapsed < 0 or not pet.Def.Parts.eyes or pet.PartScale.eyes then
		return
	end
	local phase = elapsed % BLINK_EVERY
	if phase < BLINK_SECONDS then
		local open = math.abs(phase / BLINK_SECONDS * 2 - 1)
		pet.PartScale.eyes = Vector3.new(1, math.max(open, 0.08), 1)
	end
end

-- Puts a whole show on the timeline. Used by the game and by the offline preview.
function HatchReveal.Compose(ctx: Context, show: Show, findMotion: MotionLookup)
	show.Compose(ctx)
	if show.Reveal then
		show.Reveal(ctx)
	end
	composeArrival(ctx, show.Reveal ~= nil)
	local colour = ctx.T.Pop
	if HatchClimb.IsOn(ctx) then
		colour = HatchClimb.Compose(ctx, findMotion(ctx.PetInfo[1].BaseName)).Color
	end
	composeEffects(ctx, colour)
	composeCamera(ctx, colour)
	composeMotion(ctx, findMotion, colour)
	composeActor(ctx, colour)
	ctx:State(ctx.T.Card, function()
		ctx.Backend.Card()
	end)
end

return HatchReveal
