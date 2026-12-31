--!strict
-- M18: how a pet moves that has no movement of its own in pets.luau: breathing, looking around, small hops, and ears,
-- tail, wings and arms when the model has them (HatchAdopt finds them by name). Also finds its two eyes.

local HatchShell = require(script.Parent:WaitForChild("HatchShell"))
local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))

type ModelDef = HatchTypes.ModelDef
type PetMotion = HatchTypes.PetMotion
type Puppet = HatchTypes.Puppet

local BEAT = 5.6
local REVEAL_SECONDS = 1.5
local BREATH = 2.3
local TURN = math.pi * 2

local sin, rad, clamp = math.sin, math.rad, math.clamp

-- Up and down again between two times, soft at both ends
local function bump(t: number, from: number, to: number): number
	local share = (t - from) / (to - from)
	return if share <= 0 or share >= 1 then 0 else sin(share * math.pi) ^ 2
end

-- Height of a hop between two times, 0..1
local function hop(t: number, from: number, to: number): number
	local share = (t - from) / (to - from)
	return if share <= 0 or share >= 1 then 0 else 4 * share * (1 - share)
end

local HatchPetMotion = {}

-- From a slow swing to a fast one; two waves, because a changing speed would make one wave jump
local function wave(t: number, slow: number, fast: number, joy: number): number
	return sin(t * slow) * (1 - joy) + sin(t * fast) * joy
end

local function findEyes(def: ModelDef): ({ Vector3 }, number)
	local function front(x: number, y: number): Vector3
		local far = def.Center.Z - def.Size.Z
		local distance = HatchShell.Probe(def.Meshes, Vector3.new(x, y, far), Vector3.zAxis)
		return Vector3.new(x, y, if distance then far + distance else def.Center.Z - def.Size.Z / 2)
	end
	-- Two groups, left and right of their middle
	local sums: { [boolean]: Vector3 } = {}
	local counts: { [boolean]: number } = {}
	local tall = 0
	local joint = def.Parts.eyes
	if joint then
		for _, mesh in def.Meshes do
			if mesh.Part == "eyes" then
				local isLeft = mesh.Offset.X >= joint.Joint.X
				sums[isLeft] = (sums[isLeft] or Vector3.zero) + mesh.Offset
				counts[isLeft] = (counts[isLeft] or 0) + 1
				tall = math.max(tall, mesh.Size.Y)
			end
		end
	end
	local left, right = sums[true], sums[false]
	if left and right then
		left, right = left / counts[true], right / counts[false]
		if left.X - right.X > def.Size.X * 0.06 then
			return { front(left.X, left.Y), front(right.X, right.Y) },
				clamp(tall * 0.95, def.Size.Y * 0.05, def.Size.Y * 0.2)
		end
	end
	if left or right then
		-- One mesh with both eyes, or one big eye
		local mesh: HatchTypes.MeshDef? = nil
		for _, item in def.Meshes do
			if item.Part == "eyes" and (not mesh or item.Size.X > mesh.Size.X) then
				mesh = item
			end
		end
		if mesh then
			local size, at = mesh.Size, mesh.Offset
			if size.X < size.Y * 1.35 then
				return { front(at.X, at.Y) }, size.Y * 0.8
			end
			local wide = math.min(size.Y, size.X / 2) * 0.62
			local apart = size.X / 2 - wide * 0.8
			return { front(at.X + apart, at.Y), front(at.X - apart, at.Y) }, wide
		end
	end
	-- No eyes to be found: two lights where a face would be
	local middle, room = def.Center + Vector3.yAxis * def.Size.Y * 0.2, def.Size * 0.6
	if def.Parts.head then
		local most = 0
		for _, mesh in def.Meshes do
			local volume = mesh.Size.X * mesh.Size.Y * mesh.Size.Z
			if mesh.Part == "head" and volume > most then
				middle, room, most = mesh.Offset, mesh.Size, volume
			end
		end
	end
	local y, x = middle.Y + room.Y * 0.08, room.X * 0.2
	return { front(middle.X + x, y), front(middle.X - x, y) },
		clamp(room.Y * 0.17, def.Size.Y * 0.05, def.Size.Y * 0.12)
end

function HatchPetMotion.For(def: ModelDef): PetMotion
	local parts = def.Parts
	local height = def.Size.Y
	-- Two pets of one hatch must not move in step
	local own = (#def.Meshes * 0.37 + def.Size.X * 1.9) % 1.3
	local hasHead = parts.head ~= nil
	local hasEars = parts.earL ~= nil or parts.earR ~= nil
	local hasTail = parts.tail ~= nil
	local hasWings = parts.wingL ~= nil or parts.wingR ~= nil
	local hasArms = parts.armL ~= nil or parts.armR ~= nil

	-- `lift`: -1 falls, 1 rises; `joy` 0..1
	local function limbs(pet: Puppet, t: number, lift: number, joy: number)
		local pose = pet.Pose
		if hasEars then
			local swing = rad(3.5) * sin(t * BREATH - 0.7) + rad(16) * lift
			local flick = rad(20) * bump(t % BEAT, 4.7, 5)
			pose.earL = CFrame.Angles(rad(6) * lift, 0, -swing)
			pose.earR = CFrame.Angles(rad(6) * lift + flick, 0, swing + flick * 0.5)
		end
		if hasTail then
			pose.tail =
				CFrame.Angles(0, rad(9 + 14 * joy) * wave(t, 4.2, 11, joy), rad(5) * sin(t * 2.1))
		end
		if hasWings then
			local flap = rad(9 + 26 * joy) * wave(t, 3.1, 16, joy) + rad(6)
			pose.wingL = CFrame.Angles(0, 0, flap)
			pose.wingR = CFrame.Angles(0, 0, -flap)
		end
		if hasArms then
			local raise = rad(5) * sin(t * BREATH) + rad(70) * joy
			pose.armL = CFrame.Angles(0, 0, raise)
			pose.armR = CFrame.Angles(0, 0, -raise)
		end
	end

	local function idle(pet: Puppet, t: number)
		-- Starts at rest, whatever its own rhythm is
		local start = clamp(t / 0.8, 0, 1)
		local beat = (t + own * start) % BEAT
		local breath = sin(t * BREATH) * start
		local up = hop(beat, 3.4, 3.72) + 0.7 * hop(beat, 3.8, 4.08)
		local dip = bump(beat, 3.2, 3.44) + 0.8 * bump(beat, 3.68, 3.84) + bump(beat, 4.05, 4.3)
		-- A look to one side, a longer one to the other
		local look = bump(beat, 0.7, 1.7) - 1.15 * bump(beat, 1.7, 3)
		local sway = sin(t * 0.9) * start
		pet.Add = CFrame.new(0, height * 0.075 * up, 0)
			* CFrame.Angles(0, rad(if hasHead then 5 else 13) * look, rad(1.6) * sway)
		local squash = 0.016 * breath - 0.075 * dip + 0.04 * up
		pet.AddScale = Vector3.new(1 - squash * 0.6, 1 + squash, 1 - squash * 0.6)
		if hasHead then
			pet.Pose.head = CFrame.Angles(rad(1.8) * breath, rad(17) * look, rad(-5) * look)
		end
		limbs(pet, t, clamp(up - dip, -1, 1), 0.35 * bump(beat, 3.2, 4.4))
	end

	-- Ducks, jumps with a full turn, lands, one more small hop
	local function reveal(pet: Puppet, t: number)
		local duck = bump(t, 0, 0.24)
		local up = hop(t, 0.16, 0.68)
		local second = hop(t, 0.86, 1.14)
		local land = bump(t, 0.64, 0.86) + 0.6 * bump(t, 1.1, 1.3)
		local spin = clamp((t - 0.18) / 0.46, 0, 1)
		spin = spin * spin * (3 - 2 * spin)
		pet.Add = CFrame.new(0, height * (0.3 * up + 0.1 * second), 0)
			* CFrame.Angles(0, TURN * (if spin >= 1 then 0 else spin), 0)
		local squash = 0.14 * up - 0.2 * duck - 0.17 * land
		pet.AddScale = Vector3.new(1 - squash * 0.55, 1 + squash, 1 - squash * 0.55)
		if hasHead then
			pet.Pose.head = CFrame.Angles(rad(14) * (up + 0.6 * second) - rad(10) * duck, 0, 0)
		end
		local calm = 1 - clamp((t - 1.1) / 0.4, 0, 1)
		-- Counted from the end, so that Idle goes on where this stops
		limbs(pet, t - REVEAL_SECONDS, clamp((up + second - duck - land) * calm, -1, 1), 0.9 * calm)
	end

	local eyes, size = findEyes(def)
	return {
		Idle = idle,
		Reveal = reveal,
		RevealSeconds = REVEAL_SECONDS,
		Eyes = eyes,
		EyeSize = size,
	}
end

return table.freeze(HatchPetMotion)
