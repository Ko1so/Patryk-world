--!strict
-- [DEV 3] Numeric odds shown before every Robux purchase that is random or changes odds.
-- Roblox policy: eggs, spins, luck boosts AND currency that buys random items all count.
-- Percentages are derived from the same tables the server rolls with, so they cannot drift.

local ConfigFolder = script.Parent
local SharedFolder = ConfigFolder.Parent
local DailyRewards =
	require(SharedFolder:WaitForChild("Data"):WaitForChild("DailyRewards") :: ModuleScript)
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local GlobalEventConfig = require(ConfigFolder:WaitForChild("GlobalEventConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local RewardConfig = require(ConfigFolder:WaitForChild("RewardConfig") :: ModuleScript)
local SkyBiomeConfig = require(ConfigFolder:WaitForChild("SkyBiomeConfig") :: ModuleScript)

export type OddsSection = { Title: string, Rows: { string } }
export type Disclosure = { Note: string, Sections: { OddsSection } }

-- Must match the event chances in PetMutationConfig.RollMutation
local EVENT_MUTATION_PERCENT = table.freeze({ KapustochkaBlessed = 20, PhonkOvercharged = 25 })
local ROUNDING_NOTE =
	"Probabilities are rounded; the displayed total of individual probabilities may not equal 100%."

local function percent(value: number): string
	if math.abs(value - math.round(value)) < 1e-9 then
		return string.format("%d%%", math.round(value))
	end
	return string.format("%.4f%%", value)
end

local function eggSection(rarity: string): OddsSection
	local def = EggConfig.GetByRarity(rarity)
	local rows: { string } = {}
	local title = rarity .. " Egg"
	if def then
		title = def.DisplayName
		for _, petName in def.PetNames do
			local chance = EggConfig.GetPetChance(petName) or 0
			table.insert(rows, string.format("%s — %s", petName, percent(chance * 100)))
		end
	end
	return { Title = title, Rows = rows }
end

-- Every egg pet also rolls a weight, which multiplies its cash.
local function weightSection(): OddsSection
	local rows: { string } = {}
	for _, tier in PetMutationConfig.WeightTiers do
		table.insert(
			rows,
			string.format(
				"%s (%g-%g kg, %gx Cash) — %s",
				tier.Label,
				tier.MinKg,
				tier.MaxKg,
				tier.CashMultiplier,
				percent(tier.Chance * 100)
			)
		)
	end
	return { Title = "Weight of each egg pet (Heavy Weight trait raises it)", Rows = rows }
end

local function traitSection(): OddsSection
	local total = 0
	for _, id in PetMutationConfig.TraitOrder do
		total += PetMutationConfig.Traits[id].Weight
	end
	local rows: { string } = {}
	for _, id in PetMutationConfig.TraitOrder do
		local def = PetMutationConfig.Traits[id]
		table.insert(
			rows,
			string.format("%s — %s", def.DisplayName, percent(def.Weight / total * 100))
		)
	end
	return { Title = "First Enchant on a pet", Rows = rows }
end

local function eventMutationSection(
	mutationId: "KapustochkaBlessed" | "PhonkOvercharged"
): OddsSection
	local def = PetMutationConfig.Mutations[mutationId]
	return {
		Title = "Heist eggs extracted during the event",
		Rows = {
			string.format(
				"%s (%gx Cash) — %s instead of 0%%",
				def.DisplayName,
				def.CashMultiplier,
				percent(EVENT_MUTATION_PERCENT[mutationId])
			),
		},
	}
end

local function wheelSection(): OddsSection
	local sectors = DailyRewards.GetActiveWheelSectors(true)
	local total = 0
	for _, sector in sectors do
		total += sector.Weight
	end
	local rows: { string } = {}
	for _, sector in sectors do
		table.insert(
			rows,
			string.format("%s — %s", sector.Label, percent(sector.Weight / total * 100))
		)
	end
	return { Title = "Each Wheel Spin", Rows = rows }
end

-- Shows what a luck boost does to the chance of rolling the next egg tier in each biome, and to
-- the chance of every further tier once the first upgrade has happened.
local function luckSection(title: string, boostedLuck: number): OddsSection
	local rows: { string } = {}
	local topRarity = EggConfig.Order[#EggConfig.Order]
	for _, biome in SkyBiomeConfig.Biomes do
		if biome.UpgradeRarity and biome.BaseUpgradeChance > 0 then
			local before = SkyBiomeConfig.GetUpgradeChance(biome, 1, 1)
			local after = SkyBiomeConfig.GetUpgradeChance(biome, 1, boostedLuck)
			table.insert(
				rows,
				string.format(
					"%s: %s or better instead of %s — %s to %s",
					biome.DisplayName,
					biome.UpgradeRarity :: string,
					biome.RewardRarity,
					percent(before * 100),
					percent(after * 100)
				)
			)
			if biome.UpgradeRarity ~= topRarity then
				table.insert(
					rows,
					string.format(
						"%s: each egg tier after %s — %s to %s",
						biome.DisplayName,
						biome.UpgradeRarity :: string,
						percent(SkyBiomeConfig.GetClimbChance(before) * 100),
						percent(SkyBiomeConfig.GetClimbChance(after) * 100)
					)
				)
			end
		end
	end
	return { Title = title, Rows = rows }
end

local function exclusiveEggSection(): OddsSection
	local rows: { string } = {}
	for _, entry in RewardConfig.ExclusiveEggOdds do
		local pet = RewardConfig.GetExclusivePet(entry.PetId)
		if pet then
			table.insert(rows, string.format("%s — %s", pet.Name, percent(entry.Percent)))
		end
	end
	return { Title = "Each Exclusive Egg", Rows = rows }
end

local function mutationSection(): OddsSection
	local each = percent(100 / #RewardConfig.MutationIds)
	local rows: { string } = {}
	for _, id in RewardConfig.MutationIds do
		table.insert(rows, string.format("%s — %s", id, each))
	end
	return { Title = "Guaranteed Mutation", Rows = rows }
end

local LUCK_NOTE =
	"Shown at stage I with starter legs. Better legs, stages and other luck raise both (max 92%)."

local BUILDERS: { [string]: () -> Disclosure } = {
	StarterPack99 = function()
		return {
			Note = "Contains 2 eggs. Cash can be spent on random eggs and pet Enchants.",
			Sections = {
				eggSection("Brainrot"),
				eggSection("Festive"),
				weightSection(),
				traitSection(),
			},
		}
	end,
	ExclusiveEggPack = function()
		return {
			Note = "Contains 2 eggs. Cash can be spent on random eggs and pet Enchants.",
			Sections = {
				eggSection("Creator"),
				eggSection("Brainrot"),
				weightSection(),
				traitSection(),
			},
		}
	end,
	CashBundleSmall = function()
		return {
			Note = "Cash can be spent on random eggs and pet Enchants. Their odds:",
			Sections = {
				eggSection("Common"),
				eggSection("Rare"),
				eggSection("Festive"),
				weightSection(),
				traitSection(),
			},
		}
	end,
	CashBundleMega = function()
		return {
			Note = "Contains 3 eggs and a 15 minute 2x Server Luck boost. " .. LUCK_NOTE,
			Sections = {
				eggSection("Cosmic"),
				eggSection("Mythic"),
				eggSection("Creator"),
				weightSection(),
				traitSection(),
				luckSection("2x Server Luck", 2),
			},
		}
	end,
	ExtraSpin1 = function()
		return { Note = "1 wheel spin.", Sections = { wheelSection() } }
	end,
	ExtraSpin5 = function()
		return { Note = "5 separate wheel spins.", Sections = { wheelSection() } }
	end,
	ServerLuck2x15m = function()
		return { Note = LUCK_NOTE, Sections = { luckSection("2x Server Luck", 2) } }
	end,
	SuperLucky = function()
		return { Note = LUCK_NOTE, Sections = { luckSection("Super Lucky (+50% Luck)", 1.5) } }
	end,
	TriggerPhonkFever10m = function()
		local def = GlobalEventConfig.GetById(GlobalEventConfig.BrainrotId)
		return {
			Note = LUCK_NOTE,
			Sections = {
				luckSection("2x Phonk Fever", 1 + (if def then def.LuckBonus else 0)),
				eventMutationSection("PhonkOvercharged"),
			},
		}
	end,
	TriggerMeteorShower10m = function()
		local def = GlobalEventConfig.GetById(GlobalEventConfig.MeteorId)
		return {
			Note = LUCK_NOTE,
			Sections = {
				luckSection("Meteor Shower", 1 + (if def then def.LuckBonus else 0)),
				eventMutationSection("KapustochkaBlessed"),
			},
		}
	end,
	ExclusiveEgg1 = function()
		return { Note = "Hatches instantly.", Sections = { exclusiveEggSection() } }
	end,
	ExclusiveEgg3 = function()
		return { Note = "3 separate rolls.", Sections = { exclusiveEggSection() } }
	end,
	ExclusiveEgg10 = function()
		return { Note = "10 separate rolls.", Sections = { exclusiveEggSection() } }
	end,
	ForeverStep49 = function()
		return {
			Note = LUCK_NOTE,
			Sections = {
				eggSection("Festive"),
				weightSection(),
				luckSection("2x Luck", 2),
				wheelSection(),
			},
		}
	end,
	ForeverStep99 = function()
		return {
			Note = "Later free steps on this track include wheel spins.",
			Sections = { eggSection("Brainrot"), weightSection(), wheelSection() },
		}
	end,
	ForeverStep199 = function()
		return {
			Note = "One Creator pet that always has a mutation.",
			Sections = { eggSection("Creator"), mutationSection() },
		}
	end,
	ForeverStep399 = function()
		return {
			Note = "One Mythic pet.",
			Sections = {
				eggSection("Mythic"),
				{ Title = "Size", Rows = { "HUGE — 3%", "Normal — 97%" } },
			},
		}
	end,
}

-- Gift products disclose the same odds as the item they send.
for giftId, sourceId in
	{
		Gift_StarterPack99 = "StarterPack99",
		Gift_ExclusiveEggPack = "ExclusiveEggPack",
		Gift_CashBundleSmall = "CashBundleSmall",
		Gift_CashBundleMega = "CashBundleMega",
		Gift_SuperLucky = "SuperLucky",
	}
do
	BUILDERS[giftId] = BUILDERS[sourceId]
end

-- The Forever Pack has a fixed track for restricted players, so its products stay purchasable.
local HAS_FIXED_VERSION: { [string]: boolean } = {
	ForeverStep49 = true,
	ForeverStep99 = true,
	ForeverStep199 = true,
	ForeverStep399 = true,
}

local PaidOddsConfig = {
	RoundingNote = ROUNDING_NOTE,
}

function PaidOddsConfig.IsRandom(id: string): boolean
	return BUILDERS[id] ~= nil
end

function PaidOddsConfig.HasFixedVersion(id: string): boolean
	return HAS_FIXED_VERSION[id] == true
end

function PaidOddsConfig.GetDisclosure(id: string): Disclosure?
	local build = BUILDERS[id]
	return if build then build() else nil
end

return table.freeze(PaidOddsConfig)
