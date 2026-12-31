--!strict
-- [DEV 3] Applies RewardConfig rewards to a live profile. Grant never yields, so a caller can grant
-- and mark a receipt or tier as claimed without anything running in between.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local RewardConfig = require(ConfigFolder:WaitForChild("RewardConfig") :: ModuleScript)

local MonetizationProfileService =
	require(script.Parent:WaitForChild("MonetizationProfileService") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type HatchSource = PupupomppuTypes.HatchSource
type HatchedPetRecord = PupupomppuTypes.HatchedPetRecord
type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile
type RewardDef = RewardConfig.RewardDef

local HUGE_WEIGHT_KG = 100
local HATCHED_WEIGHT_KG = 5
local DUPLICATE_ITEM_JUMP_POWER = 500

local rng = Random.new()
local serverBoostCallbacks: { (Player, number) -> () } = {}

type Reveal = {
	Pet: HatchedPetRecord,
	Info: PlotAndEconomyService.HatchInfo,
}

local RewardGrantService = {
	Order = 15.2,
}

local function countPets(rewards: { RewardDef }): number
	local count = 0
	for _, reward in rewards do
		if reward.Kind == "Pet" or reward.Kind == "InstantHatch" then
			count += reward.Amount
		end
	end
	return count
end

local function bestNormalRate(profile: PupupomppuProfile): number
	local best = 0
	for _, pet in profile.Pets do
		if not pet.IsHuge and pet.CashPerSec > best then
			best = pet.CashPerSec
		end
	end
	return best
end

-- Percent (0..100) of each exclusive pet in the Exclusive Egg
local exclusiveOdds: { [string]: number } = {}
for _, entry in RewardConfig.ExclusiveEggOdds do
	exclusiveOdds[entry.PetId] = entry.Percent
end

local function buildExclusivePet(player: Player, petId: string): HatchedPetRecord
	local def = RewardConfig.GetExclusivePet(petId)
	assert(def, "Unknown exclusive pet " .. petId)
	return {
		Uid = PlotAndEconomyService.NewPetUid(player),
		Name = def.Name,
		Rarity = def.Rarity,
		CashPerSec = def.CashPerSec,
		WeightKg = def.WeightKg,
		Mutation = def.Mutation,
		IsHuge = def.IsHuge,
		Locked = true, -- paid pets must not be fused away by accident
	}
end

local function buildHatchedPet(
	player: Player,
	profile: PupupomppuProfile,
	reward: RewardDef
): HatchedPetRecord
	local rarity: EggRarity = if reward.EggRarity then reward.EggRarity else "Common"
	local eggDef = EggConfig.GetByRarity(rarity)
	assert(eggDef, "Unknown egg rarity " .. rarity)
	local name = EggConfig.PickPetName(rarity, rng)
	local rate = eggDef.BaseCashPerSec
	local isHuge = rng:NextNumber(0, 100) < (reward.HugeChancePercent or 0)
	if isHuge then
		name = "HUGE " .. name
		rate = math.max(rate, bestNormalRate(profile) * PetMutationConfig.HugeDynamicMultiplier)
	end
	local mutation: string? = nil
	if reward.GuaranteedMutation then
		mutation = RewardConfig.MutationIds[rng:NextInteger(1, #RewardConfig.MutationIds)]
		rate *= PetMutationConfig.GetMutationMultiplier(mutation)
	end
	return {
		Uid = PlotAndEconomyService.NewPetUid(player),
		Name = name,
		Rarity = rarity,
		CashPerSec = math.floor(rate),
		WeightKg = if isHuge then HUGE_WEIGHT_KG else HATCHED_WEIGHT_KG,
		Mutation = mutation,
		IsHuge = if isHuge then true else nil,
		Locked = if isHuge then true else nil,
	}
end

-- Pets beyond MaxPetInventory are cut on the next load, so never grant past the limit.
function RewardGrantService.CanGrant(player: Player, rewards: { RewardDef }): (boolean, string?)
	local profile = MonetizationProfileService.Get(player)
	if not profile then
		return false, "Your data is still loading. Try again in a moment!"
	end
	local needed = countPets(rewards)
	if needed > 0 and #profile.Pets + needed > GameConfig.MaxPetInventory then
		return false,
			string.format("Pet storage full! Fuse pets to free up %d slot(s) first.", needed)
	end
	return true, nil
end

function RewardGrantService.OnServerLuckReward(callback: (Player, number) -> ())
	table.insert(serverBoostCallbacks, callback)
end

-- Applies every reward or none. Returns false when CanGrant fails. `petSource` is where the reveal says a fixed pet
-- came from (default "Reward"); pass "Instant" only for pets that were rolled from the Exclusive Egg.
function RewardGrantService.Grant(
	player: Player,
	rewards: { RewardDef },
	petSource: HatchSource?
): boolean
	local profile = MonetizationProfileService.Get(player)
	if not profile or not RewardGrantService.CanGrant(player, rewards) then
		return false
	end

	local source: HatchSource = petSource or "Reward"
	local reveals: { Reveal } = {}
	for _, reward in rewards do
		local kind = reward.Kind
		if kind == "Cash" then
			PlotAndEconomyService.AddCash(player, reward.Amount)
		elseif kind == "JumpPower" then
			PlotAndEconomyService.AddJumpPower(player, reward.Amount)
		elseif kind == "Heat" then
			local remaining = math.max(0, profile.HeatExpiresAt - os.time())
			PlotAndEconomyService.ActivateHeatMultiplier(player, remaining + reward.Amount)
		elseif kind == "Luck" then
			profile.PersonalLuckUntil = math.max(os.time(), profile.PersonalLuckUntil or 0)
				+ reward.Amount
		elseif kind == "ServerLuck" then
			for _, callback in serverBoostCallbacks do
				task.spawn(callback, player, reward.Amount)
			end
		elseif kind == "Spin" then
			profile.BonusWheelSpins = (profile.BonusWheelSpins or 0) + reward.Amount
		elseif kind == "Egg" and reward.EggRarity then
			PlotAndEconomyService.AddEggToInventory(player, reward.EggRarity, reward.Amount)
		elseif kind == "Pet" and reward.ItemId then
			for _ = 1, reward.Amount do
				local pet = buildExclusivePet(player, reward.ItemId)
				local odds = if source == "Instant" then exclusiveOdds[reward.ItemId] else nil
				table.insert(reveals, {
					Pet = pet,
					Info = {
						Source = source,
						IsNew = PlotAndEconomyService.AddPet(player, pet),
						-- "Huge" belongs to an exclusive pet's name, so it is not cut off
						BaseName = pet.Name,
						Chance = if odds then odds / 100 else nil,
					},
				})
			end
		elseif kind == "InstantHatch" then
			for _ = 1, reward.Amount do
				local pet = buildHatchedPet(player, profile, reward)
				local hugeChance = if pet.IsHuge then (reward.HugeChancePercent or 0) / 100 else 1
				table.insert(reveals, {
					Pet = pet,
					Info = {
						Source = "Instant" :: HatchSource,
						IsNew = PlotAndEconomyService.AddPet(player, pet),
						EggId = pet.Rarity,
						Chance = (EggConfig.GetPetChance(pet.Name) :: number) * hugeChance,
					},
				})
			end
		elseif (kind == "Trail" or kind == "Dance") and reward.ItemId then
			local owned = if kind == "Trail" then profile.OwnedTrails else profile.OwnedDances
			if owned[reward.ItemId] then
				PlotAndEconomyService.AddJumpPower(player, DUPLICATE_ITEM_JUMP_POWER)
			else
				owned[reward.ItemId] = true
			end
		end
	end

	if #reveals > 0 then
		PlotAndEconomyService.SyncProfileNow(player)
	end
	MonetizationProfileService.Sync(player)
	for index, reveal in reveals do
		reveal.Info.BatchId = reveals[1].Pet.Uid
		reveal.Info.BatchIndex = index
		reveal.Info.BatchSize = #reveals
		PlotAndEconomyService.FireEggHatched(player, reveal.Pet, reveal.Info)
	end
	return true
end

return table.freeze(RewardGrantService)
