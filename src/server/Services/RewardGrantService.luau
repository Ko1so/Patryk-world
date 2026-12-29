--!strict
-- [DEV 3] Applies RewardConfig rewards to a live profile. Grant never yields, so a caller can grant
-- and mark a receipt or tier as claimed without anything running in between.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local RewardConfig = require(ConfigFolder:WaitForChild("RewardConfig") :: ModuleScript)

local GamepassService = require(script.Parent:WaitForChild("GamepassService") :: ModuleScript)
local MonetizationProfileService =
	require(script.Parent:WaitForChild("MonetizationProfileService") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type HatchedPetRecord = PupupomppuTypes.HatchedPetRecord
type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile
type RewardDef = RewardConfig.RewardDef

local MUTATION_CASH_MULTIPLIER: { [string]: number } = table.freeze({
	Radioactive = 3,
	PhonkOvercharged = 5,
	VoidTouched = 8,
	KapustochkaBlessed = 12,
})
local HUGE_WEIGHT_KG = 100
local HATCHED_WEIGHT_KG = 5
local HUGE_BEST_PET_MULTIPLIER = 1.5
local DUPLICATE_ITEM_JUMP_POWER = 500
local EQUIP_SPACING_SECONDS = 0.35

local rng = Random.new()
local hatchedRemote: RemoteEvent? = nil
local serverBoostCallbacks: { (Player, number) -> () } = {}
local uidCounter = 0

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

-- Equips through the public API (it is rate limited, so extra pets are spaced out).
local function equipIntoFreeSlots(player: Player, uids: { string })
	task.spawn(function()
		for _, uid in uids do
			task.wait(EQUIP_SPACING_SECONDS)
			local profile = PlotAndEconomyService.GetProfile(player)
			if not profile then
				return
			end
			local slots = profile.MaxEquippedPets + GamepassService.GetExtraPetSlots(player)
			if #profile.EquippedPetUids >= slots then
				return
			end
			if not table.find(profile.EquippedPetUids, uid) then
				PlotAndEconomyService.ToggleEquipPet(player, uid)
			end
		end
	end)
end

local function addPet(player: Player, profile: PupupomppuProfile, pet: HatchedPetRecord)
	local isNew = profile.DiscoveredPetNames[pet.Name] ~= true
	profile.DiscoveredPetNames[pet.Name] = true
	table.insert(profile.Pets, pet)
	if hatchedRemote and player.Parent == Players then
		hatchedRemote:FireClient(player, {
			PetName = pet.Name,
			Rarity = pet.Rarity,
			CashPerSec = pet.CashPerSec,
			IsNew = isNew,
			AutoEquipped = false,
			SoldForOverflow = false,
			SellValue = 0,
			WeightKg = pet.WeightKg,
			Mutation = pet.Mutation,
			IsHuge = pet.IsHuge,
			IsSecret = pet.IsSecret,
		})
	end
end

local function nextUid(player: Player): string
	uidCounter += 1
	return string.format(
		"rw_%d_%d_%d_%d",
		player.UserId,
		os.time(),
		uidCounter,
		rng:NextInteger(1000, 9999)
	)
end

local function buildExclusivePet(player: Player, petId: string): HatchedPetRecord
	local def = RewardConfig.GetExclusivePet(petId)
	assert(def, "Unknown exclusive pet " .. petId)
	return {
		Uid = nextUid(player),
		Name = def.Name,
		Rarity = def.Rarity,
		CashPerSec = def.CashPerSec,
		WeightKg = def.WeightKg,
		Mutation = def.Mutation,
		IsHuge = def.IsHuge,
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
		name = "Huge " .. name
		rate = math.max(rate, bestNormalRate(profile) * HUGE_BEST_PET_MULTIPLIER)
	end
	local mutation: string? = nil
	if reward.GuaranteedMutation then
		mutation = RewardConfig.MutationIds[rng:NextInteger(1, #RewardConfig.MutationIds)]
		rate *= MUTATION_CASH_MULTIPLIER[mutation :: string]
	end
	return {
		Uid = nextUid(player),
		Name = name,
		Rarity = rarity,
		CashPerSec = math.floor(rate),
		WeightKg = if isHuge then HUGE_WEIGHT_KG else HATCHED_WEIGHT_KG,
		Mutation = mutation,
		IsHuge = if isHuge then true else nil,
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

-- Applies every reward or none. Returns false when CanGrant fails.
function RewardGrantService.Grant(player: Player, rewards: { RewardDef }): boolean
	local profile = MonetizationProfileService.Get(player)
	if not profile or not RewardGrantService.CanGrant(player, rewards) then
		return false
	end

	local newPetUids: { string } = {}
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
				addPet(player, profile, pet)
				table.insert(newPetUids, pet.Uid)
			end
		elseif kind == "InstantHatch" then
			for _ = 1, reward.Amount do
				local pet = buildHatchedPet(player, profile, reward)
				addPet(player, profile, pet)
				table.insert(newPetUids, pet.Uid)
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

	MonetizationProfileService.Sync(player)
	if #newPetUids > 0 then
		equipIntoFreeSlots(player, newPetUids)
	end
	return true
end

function RewardGrantService.Init()
	hatchedRemote = Remotes.GetEvent(Remotes.EventNames.EggHatched)
end

return table.freeze(RewardGrantService)
