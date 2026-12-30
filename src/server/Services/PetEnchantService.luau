--!strict
-- M15-02 part 3/4: Overclock Enchant Lab Service (Order = 24).
-- Supports 2 Enchant slots (Slot 2 unlocks at Pet Lv.50, never duplicates Slot 1) and
-- Tier I -> Tier V MYTHIC Overclocking with zero downgrade on fail + persistent Pity!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local OverclockConfig = require(ConfigFolder:WaitForChild("OverclockConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local GameEventBus = require(script.Parent:WaitForChild("GameEventBus") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type HatchedPetRecord = PupupomppuTypes.HatchedPetRecord

local MAX_FUEL_PETS = 40
local OVERCLOCK_COOLDOWN_SECONDS = 1.0

local globalJanitor = Janitor.new()
local enchantLocks: { [Player]: boolean } = {}
local overclockCooldowns: { [Player]: number } = {}
local rng = Random.new()
local enchantResultRemote: RemoteEvent? = nil

local function findPet(pets: { HatchedPetRecord }, uid: string): HatchedPetRecord?
	for _, pet in pets do
		if pet.Uid == uid then
			return pet
		end
	end
	return nil
end

local function pickNonDuplicateTrait(
	excludeA: string?,
	excludeB: string?
): PetMutationConfig.TraitDef
	local pool: { PetMutationConfig.TraitDef } = {}
	local totalW = 0
	for _, id in PetMutationConfig.TraitOrder do
		if id ~= excludeA and id ~= excludeB then
			local def = PetMutationConfig.Traits[id]
			totalW += def.Weight
			table.insert(pool, def)
		end
	end
	if #pool == 0 then
		return PetMutationConfig.RollRandomTrait(rng, excludeA)
	end
	local pick = rng:NextNumber(0, totalW)
	local acc = 0
	for _, def in pool do
		acc += def.Weight
		if pick <= acc then
			return def
		end
	end
	return pool[#pool]
end

local function getFuelDiscount(player: Player): number
	local mod = script.Parent:FindFirstChild("MasteryService")
	if not mod or not mod:IsA("ModuleScript") then
		return 0
	end
	local ok, bonuses = pcall(function()
		return (require :: any)(mod).GetBreederBonuses(player)
	end)
	if ok and typeof(bonuses) == "table" and typeof(bonuses.FuelDiscount) == "number" then
		return math.clamp(bonuses.FuelDiscount, 0, 0.35)
	end
	return 0
end

local PetEnchantService = {
	Order = 24,
}

function PetEnchantService.TryRollEnchant(
	player: Player,
	petUid: string,
	slotIndexArg: number?
): (boolean, string)
	if enchantLocks[player] then
		return false, "Enchanting in progress..."
	end
	if player:GetAttribute("InRunZone") == true then
		return false, "Enchant pets safely in your Home Lobby!"
	end
	local slotIndex = if slotIndexArg == 2 then 2 else 1
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return false, "Profile not ready."
	end

	local targetPet = findPet(profile.Pets, petUid)
	if not targetPet then
		return false, "Pet not found!"
	end
	if slotIndex == 2 and (targetPet.Level or 1) < OverclockConfig.Slot2UnlockLevel then
		local msg = string.format(
			"Reach Pet Lv.%d to unlock Enchant Slot 2!",
			OverclockConfig.Slot2UnlockLevel
		)
		if enchantResultRemote and player.Parent == Players then
			enchantResultRemote:FireClient(player, {
				Success = false,
				PetUid = petUid,
				SlotIndex = slotIndex,
				Message = msg,
			})
		end
		return false, msg
	end

	enchantLocks[player] = true

	local cost = PetMutationConfig.GetEnchantCost(0, targetPet.Rarity)
		* (if slotIndex == 2 then 2 else 1)
	if not PlotAndEconomyService.SpendCash(player, cost) then
		enchantLocks[player] = nil
		local msg =
			string.format("Need %s Cash to Roll Enchant!", PetMutationConfig.FormatCash(cost))
		if enchantResultRemote and player.Parent == Players then
			enchantResultRemote:FireClient(player, {
				Success = false,
				PetUid = petUid,
				SlotIndex = slotIndex,
				Message = msg,
			})
		end
		return false, msg
	end

	local newTrait: PetMutationConfig.TraitDef
	if slotIndex == 1 then
		newTrait = pickNonDuplicateTrait(targetPet.Trait, targetPet.Trait2)
		targetPet.Trait = newTrait.Id
		targetPet.TraitTier = 1
		targetPet.EnchantPity1 = 0
	else
		newTrait = pickNonDuplicateTrait(targetPet.Trait2, targetPet.Trait)
		targetPet.Trait2 = newTrait.Id
		targetPet.Trait2Tier = 1
		targetPet.EnchantPity2 = 0
	end

	PlotAndEconomyService.SyncProfileNow(player)

	local msg = string.format(
		"SLOT %d ENCHANTED: %s -> %s (Tier I)!",
		slotIndex,
		targetPet.Name,
		newTrait.DisplayName
	)
	if enchantResultRemote and player.Parent == Players then
		enchantResultRemote:FireClient(player, {
			Success = true,
			PetUid = petUid,
			SlotIndex = slotIndex,
			TraitId = newTrait.Id,
			TraitTier = 1,
			TraitName = newTrait.DisplayName,
			TraitDesc = newTrait.ShortDesc,
			TraitColor = newTrait.Color,
			Message = msg,
		})
	end

	enchantLocks[player] = nil
	return true, msg
end

-- Backwards-compatible alias for legacy RequestEnchantPet (Slot 1)
function PetEnchantService.TryEnchantPet(player: Player, petUid: string): (boolean, string)
	return PetEnchantService.TryRollEnchant(player, petUid, 1)
end

function PetEnchantService.TryOverclockEnchant(player: Player, payload: unknown): (boolean, string)
	if enchantLocks[player] or player:GetAttribute("InRunZone") == true then
		return false, "Overclock Enchants safely in your Home Lobby!"
	end
	local now = os.clock()
	if now - (overclockCooldowns[player] or 0) < OVERCLOCK_COOLDOWN_SECONDS then
		return false, "Cooling down Enchant Lab..."
	end
	if typeof(payload) ~= "table" then
		return false, "Invalid Enchant Overclock payload."
	end
	local data = payload :: { [string]: any }
	local petUid = data.PetUid
	local slotIndex = if data.SlotIndex == 2 then 2 else 1
	if typeof(petUid) ~= "string" or #petUid == 0 then
		return false, "Select a pet!"
	end

	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return false, "Profile loading..."
	end
	local targetPet = findPet(profile.Pets, petUid)
	if not targetPet then
		return false, "Pet not found!"
	end
	if slotIndex == 2 and (targetPet.Level or 1) < OverclockConfig.Slot2UnlockLevel then
		return false, "Enchant Slot 2 unlocks at Pet Lv.50!"
	end

	local traitId = if slotIndex == 1 then targetPet.Trait else targetPet.Trait2
	if not traitId then
		return false, "Roll a Trait into this slot first!"
	end
	local curTier = math.clamp(
		math.floor((if slotIndex == 1 then targetPet.TraitTier else targetPet.Trait2Tier) or 1),
		1,
		OverclockConfig.MaxEnchantTier
	)
	if curTier >= OverclockConfig.MaxEnchantTier then
		return false, "Trait is already Tier V MYTHIC MAX!"
	end

	enchantLocks[player] = true
	overclockCooldowns[player] = now

	local fuelCash = if typeof(data.FuelCash) == "number"
			and data.FuelCash == data.FuelCash
			and data.FuelCash ~= math.huge
		then math.max(0, math.floor(data.FuelCash))
		else 0
	local fuelKap = if typeof(data.FuelKapustochka) == "number"
			and data.FuelKapustochka == data.FuelKapustochka
			and data.FuelKapustochka ~= math.huge
		then math.max(0, math.floor(data.FuelKapustochka))
		else 0
	local fuelGoldKap = if typeof(data.FuelGoldenKapustochka) == "number"
			and data.FuelGoldenKapustochka == data.FuelGoldenKapustochka
			and data.FuelGoldenKapustochka ~= math.huge
		then math.max(0, math.floor(data.FuelGoldenKapustochka))
		else 0

	if
		profile.Cash < fuelCash
		or (profile.KapustochkaNormal or 0) < fuelKap
		or (profile.KapustochkaGolden or 0) < fuelGoldKap
	then
		enchantLocks[player] = nil
		return false, "Not enough fuel!"
	end

	local eqSet: { [string]: boolean } = {}
	for _, uid in profile.EquippedPetUids do
		eqSet[uid] = true
	end
	local buddyAttr = player:GetAttribute("ActiveBuddyPetId")
	local buddyUid = if typeof(buddyAttr) == "string" and #buddyAttr > 0
		then buddyAttr
		else profile.ActiveBuddyPetId
	local consumeSet: { [string]: boolean } = {}
	local petFuelPts = 0
	local consumedPets = 0
	if typeof(data.SacrificeUids) == "table" then
		for _, rawUid in data.SacrificeUids :: { any } do
			if consumedPets >= MAX_FUEL_PETS then
				break
			end
			if typeof(rawUid) ~= "string" or rawUid == petUid or consumeSet[rawUid] then
				continue
			end
			if eqSet[rawUid] or buddyUid == rawUid then
				continue
			end
			local sac = findPet(profile.Pets, rawUid)
			if not sac or sac.Locked == true or sac.IsHuge == true or sac.IsSecret == true then
				continue
			end
			consumeSet[rawUid] = true
			consumedPets += 1
			petFuelPts += OverclockConfig.GetSacrificeFuel(sac.Rarity)
		end
	end

	local totalFuelPts = (fuelCash / OverclockConfig.CashPerFuelPoint)
		+ fuelKap * OverclockConfig.KapustochkaNormalFuel
		+ fuelGoldKap * OverclockConfig.KapustochkaGoldenFuel
		+ petFuelPts

	if totalFuelPts <= 0 then
		enchantLocks[player] = nil
		return false, "Add Cash, Kapustochka, or surplus pets as fuel!"
	end

	if fuelCash > 0 then
		PlotAndEconomyService.SpendCash(player, fuelCash)
	end
	if fuelKap > 0 then
		PlotAndEconomyService.SpendKapustochka(player, false, fuelKap)
	end
	if fuelGoldKap > 0 then
		PlotAndEconomyService.SpendKapustochka(player, true, fuelGoldKap)
	end
	if consumedPets > 0 then
		for i = #profile.Pets, 1, -1 do
			if consumeSet[profile.Pets[i].Uid] then
				table.remove(profile.Pets, i)
			end
		end
	end

	local nextTier = curTier + 1
	local curPity = if slotIndex == 1 then targetPet.EnchantPity1 else targetPet.EnchantPity2
	local reqFuel =
		OverclockConfig.GetRequiredEnchantFuel(targetPet.Rarity, nextTier, getFuelDiscount(player))
	local chance = OverclockConfig.ComputeChance(totalFuelPts, reqFuel, curPity)
	local rolled = rng:NextNumber() < chance
	local traitDef = PetMutationConfig.GetTraitDef(traitId)
	local traitName = if traitDef then traitDef.DisplayName else traitId

	if rolled then
		if slotIndex == 1 then
			targetPet.TraitTier = nextTier
			targetPet.EnchantPity1 = 0
		else
			targetPet.Trait2Tier = nextTier
			targetPet.EnchantPity2 = 0
		end
		PlotAndEconomyService.SyncProfileNow(player)
		GameEventBus.Fire("OverclockResolved", player, "Enchant", true, nextTier, false)

		local label = OverclockConfig.EnchantTierLabels[nextTier] or tostring(nextTier)
		local msg = string.format("ENCHANT OVERCLOCK! %s -> Tier %s!", traitName, label)
		if enchantResultRemote and player.Parent == Players then
			enchantResultRemote:FireClient(player, {
				Success = true,
				RolledSuccess = true,
				PetUid = petUid,
				SlotIndex = slotIndex,
				TraitId = traitId,
				TraitTier = nextTier,
				TraitName = traitName,
				TraitColor = if traitDef then traitDef.Color else Color3.fromRGB(255, 212, 54),
				Chance = chance,
				Message = msg,
			})
		end
		enchantLocks[player] = nil
		return true, msg
	else
		local newPity =
			math.min(OverclockConfig.MaxPity, (curPity or 0) + OverclockConfig.EnchantPityGain)
		if slotIndex == 1 then
			targetPet.EnchantPity1 = newPity
		else
			targetPet.EnchantPity2 = newPity
		end
		PlotAndEconomyService.SyncProfileNow(player)
		GameEventBus.Fire("OverclockResolved", player, "Enchant", false, nextTier, false)

		local msg = string.format(
			"Enchant Overclock fizzled — Tier kept SAFE! Pity +%d%%!",
			math.floor(newPity * 100 + 0.5)
		)
		if enchantResultRemote and player.Parent == Players then
			enchantResultRemote:FireClient(player, {
				Success = true,
				RolledSuccess = false,
				PetUid = petUid,
				SlotIndex = slotIndex,
				TraitId = traitId,
				TraitTier = curTier,
				OverclockPity = newPity,
				Chance = chance,
				Message = msg,
			})
		end
		enchantLocks[player] = nil
		return true, msg
	end
end

function PetEnchantService.Init()
	enchantResultRemote = Remotes.GetEvent(Remotes.EventNames.EnchantPetResult)

	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestEnchantPet).OnServerEvent
			:Connect(function(player: Player, petUid: unknown)
				if typeof(petUid) == "string" and #petUid > 0 then
					PetEnchantService.TryRollEnchant(player, petUid, 1)
				end
			end)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RollPetEnchant).OnServerEvent
			:Connect(function(player: Player, payload: unknown)
				if typeof(payload) == "table" then
					local d = payload :: { [string]: any }
					if typeof(d.PetUid) == "string" and #d.PetUid > 0 then
						local slot = if d.SlotIndex == 2 then 2 else 1
						PetEnchantService.TryRollEnchant(player, d.PetUid, slot)
					end
				elseif typeof(payload) == "string" and #payload > 0 then
					PetEnchantService.TryRollEnchant(player, payload, 1)
				end
			end)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.OverclockEnchant).OnServerEvent
			:Connect(function(player: Player, payload: unknown)
				PetEnchantService.TryOverclockEnchant(player, payload)
			end)
	)
end

function PetEnchantService.Start() end

function PetEnchantService.OnPlayerRemoving(player: Player)
	enchantLocks[player] = nil
	overclockCooldowns[player] = nil
end

function PetEnchantService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(enchantLocks)
	table.clear(overclockCooldowns)
end

return table.freeze(PetEnchantService)
