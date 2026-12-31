--!strict
-- Movements of the sample pets. Write only Pose, PartScale, PartTint, Add and AddScale: CF and Scale belong to the show.
-- Parts turn around their joint. The pet faces -Z, so parts ending in L (+X) are on the left of the screen. A positive
-- X turn leans back, a positive Z turn lifts an L arm and lowers an R arm.

local HatchContext = require(script.Parent.Parent:WaitForChild("HatchContext"))
local HatchTypes = require(script.Parent.Parent:WaitForChild("HatchTypes"))

type Context = HatchContext.Context
type Puppet = HatchTypes.Puppet
type PetMotion = HatchTypes.PetMotion

local rad = math.rad
local turn = CFrame.Angles

local STARS = 4
local STAR_COLOR = Color3.fromRGB(115, 242, 255)
-- The star on the forehead, in the model as it stands in the file
local FOREHEAD = Vector3.new(0, 2.95, -0.9)

local CometFennec: PetMotion = {
	-- One loop is 4 seconds: every wave below fits into it
	Idle = function(pet: Puppet, t: number)
		local wave = t * math.pi / 2
		local breath = math.sin(wave * 2)
		local pose = pet.Pose
		pose.torso = turn(0, 0, rad(2) * math.sin(wave))
		pet.PartScale.torso =
			Vector3.new(1 + 0.015 * breath, 1 - 0.015 * breath, 1 + 0.015 * breath)
		pose.head = turn(rad(3) * breath, rad(9) * math.sin(wave), rad(4) * math.sin(wave + 0.6))
		pose.tail = turn(0, rad(22) * math.sin(wave * 2), 0)
		-- A quick flick of one ear
		local flick = math.max(math.sin(wave) - 0.9, 0) * 10
		pose.earL = turn(0, 0, rad(-14) * flick)
		pose.earR = turn(0, 0, rad(3) * breath)
		pose.armL = turn(rad(8) * breath, 0, rad(4) + rad(3) * breath)
		pose.armR = turn(rad(8) * breath, 0, rad(-4) - rad(3) * breath)
	end,
	Reveal = function(pet: Puppet, t: number)
		local pose = pet.Pose
		-- Arms up while it flies, then a happy shake of the head
		local up = math.clamp(t / 0.25, 0, 1) * math.clamp((1.4 - t) / 0.35, 0, 1)
		pose.armL = turn(rad(-20) * up, 0, rad(72) * up)
		pose.armR = turn(rad(-20) * up, 0, rad(-72) * up)
		local shake = math.exp(-3 * math.max(t - 0.45, 0)) * math.clamp((t - 0.4) / 0.1, 0, 1)
		pose.head = turn(rad(-8) * up, rad(16) * shake * math.sin(t * 22), 0)
		pose.earL = turn(rad(18) * math.sin(t * 16) * math.exp(-3 * t), 0, 0)
		pose.earR = turn(rad(18) * math.sin(t * 16) * math.exp(-3 * t), 0, 0)
		pose.tail = turn(0, rad(30) * math.sin(t * 14) * up, 0)
	end,
	RevealSeconds = 1.4,
	-- Extra things for the entrance: four little stars circle the fennec and fly into the star on its forehead. All of
	-- it is over before Settle, and Reveal also works without it (other pets of a hatch, meadow).
	Stage = function(ctx: Context, pet: Puppet, from: number)
		local start, stop = from + 0.4, ctx.T.Settle - 0.15
		for i = 1, STARS do
			local star = ctx:Prop("fx_star")
			star.Visible = false
			star.Tint, star.TintAmount = STAR_COLOR, 1
			ctx:State(start, function()
				star.Visible = true
			end)
			ctx:Loop(start, stop, function(elapsed)
				local alpha = elapsed / (stop - start)
				local angle = (i / STARS + alpha * 1.2) * math.pi * 2
				local around = CFrame.new(math.cos(angle) * 2.6, 2.4, math.sin(angle) * 2.6)
				local goal = ctx:PointOf(pet, "head", FOREHEAD).Position
				star.CF = CFrame.new((ctx.Home * around).Position:Lerp(goal, alpha ^ 3))
					* turn(0, angle * 2, 0)
				star.Scale = Vector3.one * 0.5 * math.min(elapsed / 0.15, 1) * (1 - 0.7 * alpha ^ 3)
			end)
			ctx:State(stop, function()
				star.Visible = false
			end)
			ctx:Burst(stop, ctx:Like("Spark", { Colors = { STAR_COLOR } }), star, 4)
		end
		ctx:Sound(stop, "Twinkle")
	end,
}

return { ["Comet Fennec"] = CometFennec } :: { [string]: PetMotion }
