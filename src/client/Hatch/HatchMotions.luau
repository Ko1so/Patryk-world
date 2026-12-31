--!strict
-- M18: finds the show of an egg and the movement of a pet. A module that fails to load is reported once and then
-- treated as missing, so one broken egg never stops the others.

local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))

type PetMotion = HatchTypes.PetMotion

local EggShows = script.Parent:WaitForChild("Eggs")
local PetMotions = script.Parent:WaitForChild("Pets")
-- Secret and exclusive pets carry the rarity of an egg but have a pack of their own
local GUEST_PACKS = { "Secrets", "Exclusives" }

local broken: { [Instance]: boolean } = {}

local HatchMotions = {}

local function load(folder: Instance, name: string): any?
	local module = folder:FindFirstChild(name)
	if not module or not module:IsA("ModuleScript") or broken[module] then
		return nil
	end
	local ok, result = pcall(require :: any, module)
	if not ok then
		broken[module] = true
		warn(`[Hatch] {module:GetFullName()} cannot load: {result}`)
		return nil
	end
	return result
end

function HatchMotions.GetShow(rarity: string): any?
	return load(EggShows, rarity)
end

function HatchMotions.FindPet(baseName: string, rarity: string): PetMotion?
	local own = load(PetMotions, rarity)
	if own and own[baseName] then
		return own[baseName]
	end
	for _, name in GUEST_PACKS do
		local motions = load(PetMotions, name)
		if motions and motions[baseName] then
			return motions[baseName]
		end
	end
	return nil
end

return table.freeze(HatchMotions)
