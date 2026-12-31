--!strict
-- The egg and the pets as the game builds them today, out of parts, and as its adapter gives them to a show
-- (HatchAdopt, HatchShell, HatchPetMotion). So a show is seen and checked with exactly what players have.
local roblox = require("@lune/roblox")
local Env = require("./env")

local Today = {}
Today.__index = Today

-- EggModelFactory builds eggs for a viewer on the +Z side; on the stage he stands at -Z (HatchDirector.luau)
local EGG_TURN = roblox.CFrame.Angles(0, math.pi, 0)

function Today.new(world, module)
	local utils = world.Shared:WaitForChild("Utils")
	-- Loaded when they are asked for: a show with finished models needs none of them
	local ways = {
		Adopt = function()
			return module("HatchAdopt")
		end,
		Shell = function()
			return module("HatchShell")
		end,
		PetMotion = function()
			return module("HatchPetMotion")
		end,
		EggFactory = function()
			return world.Require(utils:WaitForChild("EggModelFactory"))
		end,
		PetBuilder = function()
			return world.Require(utils:WaitForChild("PetVisualBuilder"))
		end,
		EggConfig = function()
			return world.Require(world.Shared:WaitForChild("Config"):WaitForChild("EggConfig"))
		end,
	}
	return setmetatable({ Pets = {}, Eggs = {}, _ways = ways, _loaded = {} }, Today)
end

function Today:_get(key)
	if not self._loaded[key] then
		self._loaded[key] = Env.Try(key, self._ways[key])
	end
	return self._loaded[key]
end

-- -> { Def, Shards, Cracks }, made once per run
function Today:Egg(rarity, sharedPacks, light)
	local known = self.Eggs[rarity]
	if known then
		return known
	end
	local built = Env.Try(`the egg of {rarity}`, self:_get("EggFactory").BuildEggModel, rarity, {})
	local def = Env.Try("HatchAdopt.Egg", self:_get("Adopt").Egg, built.Model, EGG_TURN)
	if not def then
		error({ Clear = `HatchAdopt.Egg found nothing in the egg of {rarity}` }, 0)
	end
	local world = nil
	for _, pack in sharedPacks do
		if pack.w_ground then
			world = pack
		end
	end
	local shell = Env.Try("HatchShell.New", self:_get("Shell").New, def, world, light)
	local egg = { Def = def, Shards = shell.Shards, Cracks = shell.Cracks }
	self.Eggs[rarity] = egg
	return egg
end

function Today:Pet(name, rarity)
	local known = self.Pets[name]
	if known then
		return known
	end
	local home = self:_get("EggConfig").GetRarityForPetName(name) or rarity
	local folder = roblox.Instance.new("Folder")
	local built = Env.Try(`the pet {name}`, self:_get("PetBuilder").Build, folder, name, home, {})
	local def = Env.Try("HatchAdopt.Pet", self:_get("Adopt").Pet, built.Model)
	if not def then
		error({ Clear = `HatchAdopt.Pet found nothing in {name}` }, 0)
	end
	self.Pets[name] = def
	return def
end

function Today:Motion(name)
	return Env.Try("HatchPetMotion.For", self:_get("PetMotion").For, self.Pets[name])
end

return Today
