--!strict
-- M18: lets a pet outside the show (meadow, shoulder buddy) move the way it does in its show. It only changes the
-- offsets of the parts that PetVisualBuilder made; the controller of the place still moves the whole pet.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PetVisualBuilder = require(Shared:WaitForChild("Utils"):WaitForChild("PetVisualBuilder"))
local HatchConfig = require(Shared:WaitForChild("Config"):WaitForChild("HatchConfig"))
local HatchMotions = require(script.Parent:WaitForChild("HatchMotions"))
local HatchPuppet = require(script.Parent:WaitForChild("HatchPuppet"))
local HatchReveal = require(script.Parent:WaitForChild("HatchReveal"))
local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))

type BuiltPetModel = PetVisualBuilder.BuiltPetModel

export type Idle = {
	-- Call before the parts are placed; `now` in seconds
	Step: (now: number) -> (),
}

local SAME_SIZE = 0.002
local BLINK_OFFSET = 0.8

local HatchPetIdle = {}

-- nil when this pet has no new model or no movement: then it stays as it was built
function HatchPetIdle.New(built: BuiltPetModel, phase: number): Idle?
	local hatch = built.Hatch
	if not hatch then
		return nil
	end
	local motion: HatchTypes.PetMotion? = HatchMotions.FindPet(hatch.BaseName, hatch.Rarity)
	if not motion then
		return nil
	end
	local puppet = HatchPuppet.New(hatch.Def)
	puppet.CF = hatch.Root
	puppet.Scale = Vector3.one * hatch.Scale
	local scratch: { [string]: CFrame } = {}
	local isBroken = false
	-- Only parts that were tinted at least once: the others may be painted by an evolution effect
	local ownColors: { [number]: Color3 } = {}

	return {
		Step = function(now: number)
			if isBroken then
				return
			end
			local t = now + phase
			puppet.Add = CFrame.identity
			puppet.AddScale = Vector3.one
			table.clear(puppet.Pose)
			table.clear(puppet.PartScale)
			table.clear(puppet.PartTint)
			local ok, problem = pcall(motion.Idle, puppet, t)
			if not ok then
				isBroken = true
				warn(`[Hatch] idle of {hatch.BaseName} stopped: {problem}`)
				return
			end
			HatchReveal.Blink(puppet, t - BLINK_OFFSET)
			HatchPuppet.Solve(puppet, scratch)
			for i, sub in hatch.Parts do
				sub.Offset = puppet.OutCF[i]
				local mesh = hatch.Def.Meshes[i]
				local tint = puppet.PartTint[mesh.Part]
				if tint or ownColors[i] then
					ownColors[i] = ownColors[i] or sub.Part.Color
					local color = ownColors[i]
					if tint then
						color = if mesh.Kind == "glow" then HatchConfig.ToNeon(tint, 1.12) else tint
					end
					if sub.Part.Color ~= color then
						sub.Part.Color = color
					end
				end
				local size = puppet.OutSize[i]
				if (sub.Part.Size - size).Magnitude > SAME_SIZE then
					sub.Part.Size = size
				end
			end
		end,
	}
end

return table.freeze(HatchPetIdle)
