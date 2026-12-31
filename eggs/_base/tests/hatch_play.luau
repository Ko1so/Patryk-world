-- Plays one chosen hatch in a playtest, for captures. Runs on the CLIENT:
--   return require(game.ReplicatedStorage.HatchTests.hatch_play:Clone())("Common", "Cloud Bunny", "Rare", 8)
-- Arguments: egg (key of the rarity), pet (nil = first pet of the egg), tier (nil = the pet's real tier), number of pets
-- (the others are the egg's own pets in turn). A secret tier without a secret pet plays "Secret Void Bunny".
local Store = game:GetService("ReplicatedStorage")
local Config = Store.Shared.Config
local Client = game:GetService("Players").LocalPlayer.PlayerScripts.Client
local Director = require(Client.Hatch.HatchDirector)
local EggConfig = require(Config.EggConfig)

local CHANCE = { Common = 0.3, Rare = 0.05, Legendary = 0.005 }

return function(egg: string, pet: string?, tier: string?, count: number?): string
	local def = EggConfig.GetByRarity(egg)
	local names = if def then def.PetNames else { "Comet Fennec" }
	local isSecret = tier == "Secret"
	local hero = pet or (if isSecret then "Secret Void Bunny" else names[1])
	local chance = if tier then CHANCE[tier] else EggConfig.GetPetChance(hero)
	Director.Stop()
	for i = 1, count or 1 do
		local name = if i == 1 then hero else names[(i - 1) % #names + 1]
		Director.Queue({
			EggRarity = egg,
			PetName = name,
			BaseName = name,
			PetRarity = if def then def.Rarity else egg,
			Chance = if i == 1 then chance else 0.4,
			CashPerSec = 1234,
			IsNew = i == 1,
			IsHuge = false,
			IsSecret = isSecret and i == 1,
			Note = "Placed in your meadow",
		})
	end
	return `{egg}: {hero}, {tier or "own tier"}, {count or 1} pets`
end
