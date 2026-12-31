--!strict
-- Lane A (LOBBY Server): Safe Home Plot allocation (100% owner-locked — zero cross-plot theft!),
-- safe DataStoreService:UpdateAsync + retry-backoff + BindToClose persistence, Egg Incubators,
-- CashCollector passive income (8-minute storage cap + 5-minute 2x Heat Multiplier),
-- and server-authoritative Legs/Gear/Trail shops (zero run-speed P2W).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DanceConfig = require(ConfigFolder:WaitForChild("DanceConfig") :: ModuleScript)
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local LegUpgradeConfig = require(ConfigFolder:WaitForChild("LegUpgradeConfig") :: ModuleScript)
local LobbyLayoutConfig = require(ConfigFolder:WaitForChild("LobbyLayoutConfig") :: ModuleScript)
local OverclockConfig = require(ConfigFolder:WaitForChild("OverclockConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local PlayerLevelConfig = require(ConfigFolder:WaitForChild("PlayerLevelConfig") :: ModuleScript)
local RebirthConfig = require(ConfigFolder:WaitForChild("RebirthConfig") :: ModuleScript)
local SettingsConfig = require(ConfigFolder:WaitForChild("SettingsConfig") :: ModuleScript)
local SkyBiomeConfig = require(ConfigFolder:WaitForChild("SkyBiomeConfig") :: ModuleScript)
local ToolConfig = require(ConfigFolder:WaitForChild("ToolConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local EggModelFactory = require(UtilsFolder:WaitForChild("EggModelFactory") :: ModuleScript)
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local GamepassService = require(script.Parent:WaitForChild("GamepassService") :: ModuleScript)

type EggDef = PupupomppuTypes.EggDef
type EggRarity = PupupomppuTypes.EggRarity
type EggHatchedPayload = PupupomppuTypes.EggHatchedPayload
type HatchSource = PupupomppuTypes.HatchSource
type HatchedPetRecord = PupupomppuTypes.HatchedPetRecord
type HeistEggData = PupupomppuTypes.HeistEggData
type HeistEggStack = PupupomppuTypes.HeistEggStack
type IncubatorSlot = PupupomppuTypes.IncubatorSlot
type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile
type PlotSummary = PupupomppuTypes.PlotSummary
type TrailId = PupupomppuTypes.TrailId

local DATASTORE_NAME = "Pupupomppu_Profile_v2"
local MAX_DATASTORE_RETRIES = 3
local AUTOSAVE_INTERVAL_SECONDS = 90
local PASSIVE_TICK_SECONDS = 1.0
local ACTION_COOLDOWN_SECONDS = 0.25
-- After a hatch the same key press must not also put the next egg into that incubator
local HATCH_PRESS_LOCK_SECONDS = 3
local MAX_LUCK_MULTIPLIER = 10
local MAX_SAVED_STREAK = 1e9
local SAVE_NOT_LOADED_MESSAGE =
	"Your save did not load! It is safe, but nothing you do now is kept. Please rejoin!"

local HEIST_FIELDS: { string } = table.freeze({
	"GateMultiplier",
	"TierPrefix",
	"RemainingShields",
	"GateTier",
	"BiomeName",
	"ActiveEventId",
	"StreakWeightMutationMult",
	"EndlessWeightMult",
	"EndlessHugeSecretMult",
})

local profileStore: DataStore? = nil
local useMemoryFallback = false
local memoryProfiles: { [number]: PupupomppuProfile } = {}

local profiles: { [Player]: PupupomppuProfile } = {}
local dirtyPlayers: { [Player]: boolean } = {}
local loadFailedPlayers: { [Player]: boolean } = {}
-- How many slots of the +4 pass the saved team used. Counts only until Roblox has answered who owns the pass.
local savedPassSlots: { [Player]: number } = {}
local plotOwnerByIndex: { [number]: Player } = {}
local plotIndexByPlayer: { [Player]: number } = {}
local plotLock = false
local actionCooldowns: { [Player]: number } = {}
local lastHatches: { [Player]: { SlotIndex: number, At: number } } = {}
local petUidCounter = 0

local globalJanitor = Janitor.new()
local playerJanitors: { [Player]: Janitor.Janitor } = {}
local rng = Random.new()

local profileSyncRemote: RemoteEvent? = nil
local plotsSyncRemote: RemoteEvent? = nil
local eggHatchedRemote: RemoteEvent? = nil
local heistAlertRemote: RemoteEvent? = nil
local indexMilestoneResultRemote: RemoteEvent? = nil
local progressionNoticeRemote: RemoteEvent? = nil

local cachedEventBus: any = nil
local checkedEventBus = false

local function getGameEventBus(): any
	if checkedEventBus then
		return cachedEventBus
	end
	checkedEventBus = true
	local mod = script.Parent:FindFirstChild("GameEventBus")
	if mod and mod:IsA("ModuleScript") then
		local ok, bus = pcall(require, mod)
		if ok and typeof(bus) == "table" then
			cachedEventBus = bus
		end
	end
	return cachedEventBus
end

local function emitGameEvent(eventName: string, ...: any)
	local bus = getGameEventBus()
	if bus and typeof(bus.Fire) == "function" then
		pcall(bus.Fire, eventName, ...)
	end
end

local function createDefaultProfile(): PupupomppuProfile
	local now = os.time()
	local incubators: { IncubatorSlot } = {}
	for slot = 1, RebirthConfig.MaxIncubators do
		incubators[slot] = {
			SlotIndex = slot,
			Rarity = nil,
			StartedAt = 0,
			FinishesAt = 0,
		}
	end

	local eggInventory: { [EggRarity]: number } = {}
	local discoveredRarities: { [EggRarity]: boolean } = {}
	for _, rarity in EggConfig.Order do
		eggInventory[rarity] = 0
		discoveredRarities[rarity] = false
	end

	return {
		SchemaVersion = 2,
		Cash = GameConfig.StartingCash,
		EquippedLegs = LegUpgradeConfig.DefaultId,
		OwnedLegs = {
			[LegUpgradeConfig.DefaultId] = true,
		},
		OwnedTools = {
			CarrotBat = true,
		},
		EquippedTrail = "None",
		OwnedTrails = {
			None = true,
		},
		EquippedDance = DanceConfig.DefaultId,
		OwnedDances = {
			[DanceConfig.DefaultId] = true,
		},
		EggInventory = eggInventory,
		HeistEggs = {},
		DiscoveredRarities = discoveredRarities,
		DiscoveredPetNames = {},
		Incubators = incubators,
		Pets = {},
		EquippedPetUids = {},
		MaxEquippedPets = GameConfig.StartingPetEquipSlots,
		StoredCollectorCash = 0,
		LastCollectorTickAt = now,
		HeatExpiresAt = 0,
		TotalExtractions = 0,
		TotalSteals = 0,
		JumpPower = SkyBiomeConfig.StartingJumpPower,
		BestAltitude = 0,
		BestRunDistance = 0,
		DancePadLevel = 1,
		Rebirths = 0,
		PlayerLevel = 1,
		PlayerXP = 0,
		UnlockedIncubators = RebirthConfig.BaseIncubators,
		LegacyRebirthMigrated = true,
		KapustochkaNormal = 0,
		KapustochkaGolden = 0,
		ActiveBuddyPetId = nil,
		Masteries = {},
		ClaimedIndexMilestones = {},
		RedeemedCodes = {},
		DailyQuestState = nil,
		UnlockedTitles = {},
		EquippedTitle = nil,
	}
end

local function readWholeNumber(value: unknown, min: number, max: number): number
	if typeof(value) ~= "number" or value ~= value then
		return min
	end
	return math.clamp(math.floor(value), min, max)
end

local function readNumber(value: unknown, min: number, max: number): number?
	if typeof(value) ~= "number" or value ~= value then
		return nil
	end
	return math.clamp(value, min, max)
end

-- "Golden  The First Patrik" -> "Golden The First Patrik". Pets hatched before M18 were saved with two spaces.
local function cleanPetName(name: string): string
	local single = string.gsub(name, "%s+", " ")
	return (string.gsub(single, "^%s*(.-)%s*$", "%1"))
end

-- Pets from a save: M18 gave some of them a new name
local function readPetName(name: string): string
	return EggConfig.GetCurrentPetName(cleanPetName(name))
end

-- Reads heist data from a save or from ExtractionService
local function readHeistData(raw: { [string]: any }): HeistEggData
	return {
		GateMultiplier = readNumber(raw.GateMultiplier, 0, 100),
		TierPrefix = if typeof(raw.TierPrefix) == "string"
			then cleanPetName(raw.TierPrefix)
			else nil,
		RemainingShields = readNumber(raw.RemainingShields, 0, 100),
		GateTier = readNumber(raw.GateTier, 0, 10),
		BiomeName = if typeof(raw.BiomeName) == "string" then raw.BiomeName else nil,
		ActiveEventId = if typeof(raw.ActiveEventId) == "string" then raw.ActiveEventId else nil,
		StreakWeightMutationMult = readNumber(raw.StreakWeightMutationMult, 1, MAX_LUCK_MULTIPLIER),
		EndlessWeightMult = readNumber(raw.EndlessWeightMult, 1, MAX_LUCK_MULTIPLIER),
		EndlessHugeSecretMult = readNumber(raw.EndlessHugeSecretMult, 1, MAX_LUCK_MULTIPLIER),
	}
end

-- `from` = nil removes the data
local function copyHeistData(from: HeistEggData?, to: IncubatorSlot)
	for _, field in HEIST_FIELDS do
		(to :: any)[field] = if from then (from :: any)[field] else nil
	end
end

local function hasSameHeistData(a: HeistEggData, b: HeistEggData): boolean
	for _, field in HEIST_FIELDS do
		if (a :: any)[field] ~= (b :: any)[field] then
			return false
		end
	end
	return true
end

-- Saves from before M18 have no list. Their eggs keep the rule they were bagged under: every egg the shop does not
-- sell counts as a heist egg.
local function readHeistEggs(raw: unknown, eggInventory: { [EggRarity]: number }): { HeistEggStack }
	local stacks: { HeistEggStack } = {}
	if typeof(raw) ~= "table" then
		for _, rarity in EggConfig.Order do
			local count = eggInventory[rarity] or 0
			if count > 0 and not EggConfig.IsShopPurchasable(rarity) then
				table.insert(stacks, { Rarity = rarity, Count = count, Data = {} })
			end
		end
		return stacks
	end

	local uncounted = table.clone(eggInventory)
	for _, entry in raw :: { any } do
		if typeof(entry) ~= "table" or not EggConfig.IsValidRarity(entry.Rarity) then
			continue
		end
		local rarity = entry.Rarity :: EggRarity
		local count = readWholeNumber(entry.Count, 0, uncounted[rarity] or 0)
		if count > 0 then
			uncounted[rarity] -= count
			table.insert(stacks, {
				Rarity = rarity,
				Count = count,
				Data = readHeistData(if typeof(entry.Data) == "table" then entry.Data else {}),
			})
		end
	end
	return stacks
end

local function getBestNormalPetRate(profile: PupupomppuProfile): number
	local best = 0
	for _, pet in profile.Pets do
		if pet.IsHuge ~= true and pet.CashPerSec > best then
			best = pet.CashPerSec
		end
	end
	return best
end

local function getPetLevelMultiplier(pet: HatchedPetRecord): number
	local lvl = if typeof(pet.Level) == "number"
		then math.clamp(math.floor(pet.Level), 1, 99)
		else 1
	return 1.0 + (lvl - 1) * 0.025
end

local function getEffectivePetRate(pet: HatchedPetRecord, bestNormalRate: number): number
	local lvlMult = getPetLevelMultiplier(pet)
	if pet.IsHuge == true and bestNormalRate > 0 then
		local mutMult = PetMutationConfig.GetMutationMultiplier(pet.Mutation)
		local dyn =
			math.floor(bestNormalRate * PetMutationConfig.HugeDynamicMultiplier * mutMult + 0.5)
		return math.max(1, math.floor(math.max(pet.CashPerSec, dyn) * lvlMult + 0.5))
	end
	return math.max(1, math.floor(pet.CashPerSec * lvlMult + 0.5))
end

-- All pets, best earner first
local function getPetsByIncome(profile: PupupomppuProfile): { HatchedPetRecord }
	local bestNormal = getBestNormalPetRate(profile)
	local sorted = table.clone(profile.Pets)
	table.sort(sorted, function(a: HatchedPetRecord, b: HatchedPetRecord): boolean
		local rateA = getEffectivePetRate(a, bestNormal)
		local rateB = getEffectivePetRate(b, bestNormal)
		if rateA ~= rateB then
			return rateA > rateB
		end
		return a.Uid < b.Uid
	end)
	return sorted
end

local function fillOpenPetSlots(profile: PupupomppuProfile, maxSlots: number)
	for _, pet in getPetsByIncome(profile) do
		if #profile.EquippedPetUids >= maxSlots then
			return
		end
		if not table.find(profile.EquippedPetUids, pet.Uid) then
			table.insert(profile.EquippedPetUids, pet.Uid)
		end
	end
end

-- Marks the pet as collected. Returns true when no variant of it was collected before. Pets outside the Index
-- (SECRET, exclusive) are remembered by their full name.
local function discoverPet(profile: PupupomppuProfile, petName: string): boolean
	local known = profile.DiscoveredPetNames
	local baseName = EggConfig.GetBasePetName(petName)
	local isNew = known[petName] ~= true and known[baseName] ~= true
	known[petName] = true
	if EggConfig.GetRarityForPetName(baseName) then
		known[baseName] = true
	end
	return isNew
end

local function getDiscoveredIndexCount(profile: PupupomppuProfile): number
	local uniqueBase: { [string]: boolean } = {}
	local count = 0
	for petName, discovered in profile.DiscoveredPetNames do
		if discovered == true then
			local baseName = EggConfig.GetBasePetName(petName)
			if EggConfig.GetRarityForPetName(baseName) ~= nil and not uniqueBase[baseName] then
				uniqueBase[baseName] = true
				count += 1
			end
		end
	end
	return count
end

type IndexBonuses = {
	DiscoveredCount: number,
	LuckBonus: number,
	ExtraPetSlots: number,
	CashBonus: number,
	PermanentDoubleHeat: boolean,
}

local function getIndexBonuses(profile: PupupomppuProfile): IndexBonuses
	local luck = 0
	local extraSlots = 0
	local cashBonus = 0
	local permHeat = false
	local claimed = profile.ClaimedIndexMilestones
	if claimed then
		for _, m in EggConfig.IndexMilestones do
			if claimed[m.Id] == true then
				luck += m.LuckBonus
				extraSlots += m.ExtraPetSlots
				cashBonus += m.CashMultiplierBonus
				if m.PermanentDoubleHeat then
					permHeat = true
				end
			end
		end
	end
	return {
		DiscoveredCount = getDiscoveredIndexCount(profile),
		LuckBonus = luck,
		ExtraPetSlots = extraSlots,
		CashBonus = cashBonus,
		PermanentDoubleHeat = permHeat,
	}
end

local function reconcileProfile(raw: unknown): PupupomppuProfile
	local base = createDefaultProfile()
	if typeof(raw) ~= "table" then
		return base
	end

	local data = raw :: { [string]: any }
	if typeof(data.Cash) == "number" and data.Cash == data.Cash and data.Cash >= 0 then
		base.Cash = math.floor(data.Cash)
	end
	if typeof(data.OwnedLegs) == "table" then
		for legId, owned in data.OwnedLegs do
			if owned == true and LegUpgradeConfig.GetById(tostring(legId)) then
				base.OwnedLegs[tostring(legId)] = true
			end
		end
	end
	if typeof(data.EquippedLegs) == "string" and base.OwnedLegs[data.EquippedLegs] then
		base.EquippedLegs = data.EquippedLegs
	end
	if typeof(data.OwnedTools) == "table" then
		for toolId, owned in data.OwnedTools do
			if owned == true and ToolConfig.GetTool(tostring(toolId)) then
				base.OwnedTools[tostring(toolId)] = true
			end
		end
	end
	if typeof(data.OwnedTrails) == "table" then
		for trailId, owned in data.OwnedTrails do
			if owned == true and ToolConfig.GetTrail(tostring(trailId)) then
				base.OwnedTrails[tostring(trailId)] = true
			end
		end
	end
	if typeof(data.EquippedTrail) == "string" and base.OwnedTrails[data.EquippedTrail] then
		base.EquippedTrail = data.EquippedTrail :: TrailId
	end
	if typeof(data.OwnedDances) == "table" then
		for danceId, owned in data.OwnedDances do
			if owned == true and DanceConfig.GetById(tostring(danceId)) then
				base.OwnedDances[tostring(danceId)] = true
			end
		end
	end
	if typeof(data.EquippedDance) == "string" and base.OwnedDances[data.EquippedDance] then
		base.EquippedDance = data.EquippedDance
	end
	if typeof(data.EggInventory) == "table" then
		for _, rarity in EggConfig.Order do
			local count = data.EggInventory[rarity]
			if typeof(count) == "number" and count == count and count >= 0 then
				base.EggInventory[rarity] = math.floor(count)
			end
		end
	end
	base.HeistEggs = readHeistEggs(data.HeistEggs, base.EggInventory)
	if typeof(data.DiscoveredRarities) == "table" then
		for _, rarity in EggConfig.Order do
			if data.DiscoveredRarities[rarity] == true then
				base.DiscoveredRarities[rarity] = true
			end
		end
	end
	if typeof(data.DiscoveredPetNames) == "table" then
		for petName, discovered in data.DiscoveredPetNames do
			if discovered == true and typeof(petName) == "string" and #petName <= 64 then
				discoverPet(base, readPetName(petName))
			end
		end
	end
	if typeof(data.Incubators) == "table" then
		for slot = 1, RebirthConfig.MaxIncubators do
			local savedSlot = data.Incubators[slot]
			if typeof(savedSlot) == "table" then
				local r = savedSlot.Rarity
				if EggConfig.IsValidRarity(r) then
					local restored: IncubatorSlot = {
						SlotIndex = slot,
						Rarity = r :: EggRarity,
						StartedAt = if typeof(savedSlot.StartedAt) == "number"
							then savedSlot.StartedAt
							else os.time(),
						FinishesAt = if typeof(savedSlot.FinishesAt) == "number"
							then savedSlot.FinishesAt
							else os.time(),
						FromHeist = savedSlot.FromHeist == true,
						FastHatchApplied = if savedSlot.FastHatchApplied == true then true else nil,
					}
					copyHeistData(readHeistData(savedSlot), restored)
					base.Incubators[slot] = restored
				end
			end
		end
	end
	if typeof(data.Pets) == "table" then
		for _, petRaw in data.Pets do
			if #base.Pets >= GameConfig.MaxPetInventory then
				break
			end
			if
				typeof(petRaw) == "table"
				and typeof(petRaw.Uid) == "string"
				and typeof(petRaw.Name) == "string"
				and EggConfig.IsValidRarity(petRaw.Rarity)
				and typeof(petRaw.CashPerSec) == "number"
			then
				local validMut = if PetMutationConfig.GetMutationDef(petRaw.Mutation)
					then petRaw.Mutation :: string
					else nil
				local validTrait = if PetMutationConfig.GetTraitDef(petRaw.Trait)
					then petRaw.Trait :: string
					else nil
				local validTrait2 = if PetMutationConfig.GetTraitDef(petRaw.Trait2)
					then petRaw.Trait2 :: string
					else nil
				local validEvo: string? = nil
				if
					petRaw.EvolutionTier == "Normal"
					or petRaw.EvolutionTier == "Golden"
					or petRaw.EvolutionTier == "Rainbow"
					or petRaw.EvolutionTier == "DarkMatter"
					or petRaw.EvolutionTier == "CosmicPrismatic"
				then
					validEvo = petRaw.EvolutionTier
				end
				table.insert(base.Pets, {
					Uid = petRaw.Uid,
					Name = readPetName(petRaw.Name),
					Rarity = petRaw.Rarity :: EggRarity,
					CashPerSec = math.max(1, math.floor(petRaw.CashPerSec)),
					GateMultiplier = if typeof(petRaw.GateMultiplier) == "number"
						then petRaw.GateMultiplier
						else nil,
					FuseTier = if typeof(petRaw.FuseTier) == "number"
						then math.clamp(math.floor(petRaw.FuseTier), 0, 4)
						else nil,
					WeightKg = if typeof(petRaw.WeightKg) == "number"
							and petRaw.WeightKg == petRaw.WeightKg
							and petRaw.WeightKg > 0
						then math.clamp(petRaw.WeightKg, 0.5, 115.0)
						else nil,
					Mutation = validMut,
					IsHuge = petRaw.IsHuge == true,
					IsSecret = petRaw.IsSecret == true,
					Trait = validTrait,
					Locked = petRaw.Locked == true,
					Level = if typeof(petRaw.Level) == "number"
							and petRaw.Level == petRaw.Level
						then math.clamp(math.floor(petRaw.Level), 1, 99)
						else 1,
					XP = if typeof(petRaw.XP) == "number"
							and petRaw.XP == petRaw.XP
							and petRaw.XP >= 0
						then math.floor(petRaw.XP)
						else 0,
					AscendedWeightApplied = petRaw.AscendedWeightApplied == true,
					EvolutionTier = validEvo,
					OverclockPity = if typeof(petRaw.OverclockPity) == "number"
							and petRaw.OverclockPity == petRaw.OverclockPity
						then math.clamp(petRaw.OverclockPity, 0, 0.60)
						else nil,
					TraitTier = if typeof(petRaw.TraitTier) == "number"
							and petRaw.TraitTier == petRaw.TraitTier
						then math.clamp(math.floor(petRaw.TraitTier), 1, 5)
						else nil,
					Trait2 = validTrait2,
					Trait2Tier = if typeof(petRaw.Trait2Tier) == "number"
							and petRaw.Trait2Tier == petRaw.Trait2Tier
						then math.clamp(math.floor(petRaw.Trait2Tier), 1, 5)
						else nil,
					EnchantPity1 = if typeof(petRaw.EnchantPity1) == "number"
							and petRaw.EnchantPity1 == petRaw.EnchantPity1
						then math.clamp(petRaw.EnchantPity1, 0, 0.60)
						else nil,
					EnchantPity2 = if typeof(petRaw.EnchantPity2) == "number"
							and petRaw.EnchantPity2 == petRaw.EnchantPity2
						then math.clamp(petRaw.EnchantPity2, 0, 0.60)
						else nil,
				})
			end
		end
	end
	if
		typeof(data.MaxEquippedPets) == "number"
		and data.MaxEquippedPets == data.MaxEquippedPets
	then
		base.MaxEquippedPets = math.clamp(
			math.floor(data.MaxEquippedPets),
			GameConfig.StartingPetEquipSlots,
			GameConfig.MaxPetEquipSlots
		)
	end
	if typeof(data.ClaimedIndexMilestones) == "table" then
		local claimed: { [string]: boolean } = {}
		for mId, okVal in data.ClaimedIndexMilestones do
			if
				okVal == true
				and typeof(mId) == "string"
				and EggConfig.GetIndexMilestoneById(mId)
			then
				claimed[mId] = true
			end
		end
		base.ClaimedIndexMilestones = claimed
	end
	local ownedByUid: { [string]: boolean } = {}
	for _, pet in base.Pets do
		ownedByUid[pet.Uid] = true
		discoverPet(base, pet.Name)
	end
	if typeof(data.EquippedPetUids) == "table" then
		-- Gamepass ownership is not known yet, so keep every slot the player could have. trimEquippedPets removes the
		-- rest once it is.
		local possibleSlots = base.MaxEquippedPets
			+ getIndexBonuses(base).ExtraPetSlots
			+ GamepassService.MaxExtraPetSlots
		local seen: { [string]: boolean } = {}
		for _, rawUid in data.EquippedPetUids do
			if
				typeof(rawUid) == "string"
				and ownedByUid[rawUid]
				and not seen[rawUid]
				and #base.EquippedPetUids < possibleSlots
			then
				seen[rawUid] = true
				table.insert(base.EquippedPetUids, rawUid)
			end
		end
	elseif #base.Pets > 0 then
		-- Legacy save migration: auto-equip best existing pets up to MaxEquippedPets
		fillOpenPetSlots(base, base.MaxEquippedPets)
	end
	if
		typeof(data.StoredCollectorCash) == "number"
		and data.StoredCollectorCash == data.StoredCollectorCash
		and data.StoredCollectorCash >= 0
	then
		base.StoredCollectorCash = math.floor(data.StoredCollectorCash)
	end
	if typeof(data.HeatExpiresAt) == "number" and data.HeatExpiresAt == data.HeatExpiresAt then
		base.HeatExpiresAt = data.HeatExpiresAt
	end
	if typeof(data.TotalExtractions) == "number" then
		base.TotalExtractions = math.max(0, math.floor(data.TotalExtractions))
	end
	if typeof(data.TotalSteals) == "number" then
		base.TotalSteals = math.max(0, math.floor(data.TotalSteals))
	end
	local streak = readWholeNumber(data.CurrentStreak, 0, MAX_SAVED_STREAK)
	base.CurrentStreak = streak
	base.BestStreak = readWholeNumber(data.BestStreak, streak, MAX_SAVED_STREAK)
	if
		typeof(data.JumpPower) == "number"
		and data.JumpPower == data.JumpPower
		and data.JumpPower >= SkyBiomeConfig.StartingJumpPower
	then
		base.JumpPower = math.clamp(
			math.floor(data.JumpPower),
			SkyBiomeConfig.StartingJumpPower,
			SkyBiomeConfig.MaxJumpPower
		)
	end
	if
		typeof(data.BestAltitude) == "number"
		and data.BestAltitude == data.BestAltitude
		and data.BestAltitude >= 0
	then
		base.BestAltitude = math.floor(data.BestAltitude)
	end
	base.BestRunDistance =
		readWholeNumber(data.BestRunDistance, 0, GameConfig.WorldCoordinates.TrackTotalLengthStuds)
	if
		typeof(data.DancePadLevel) == "number"
		and data.DancePadLevel == data.DancePadLevel
		and data.DancePadLevel >= 1
	then
		base.DancePadLevel =
			math.clamp(math.floor(data.DancePadLevel), 1, SkyBiomeConfig.MaxDancePadLevel)
	end
	if
		typeof(data.Rebirths) == "number"
		and data.Rebirths == data.Rebirths
		and data.Rebirths >= 0
	then
		base.Rebirths = math.floor(data.Rebirths)
	end
	base.PlayerLevel = readWholeNumber(data.PlayerLevel, 1, PlayerLevelConfig.MaxLevel)
	base.PlayerXP = readWholeNumber(
		data.PlayerXP,
		0,
		math.max(0, PlayerLevelConfig.GetXPToNext(base.PlayerLevel :: number) - 1)
	)
	base.UnlockedIncubators = readWholeNumber(
		data.UnlockedIncubators,
		RebirthConfig.BaseIncubators,
		RebirthConfig.MaxIncubators
	)
	-- M15-02: one-time credit for saves from the Rebirth era. Rebirths itself stays on the profile
	-- because it still carries the permanent Cash multiplier and plot tier those players earned.
	local oldRebirths = base.Rebirths or 0
	if data.LegacyRebirthMigrated ~= true and oldRebirths > 0 then
		base.PlayerLevel = math.max(
			base.PlayerLevel :: number,
			math.min(
				PlayerLevelConfig.MaxLevel,
				1 + oldRebirths * PlayerLevelConfig.LegacyLevelsPerRebirth
			)
		)
		base.UnlockedIncubators = math.max(
			base.UnlockedIncubators :: number,
			RebirthConfig.GetUnlockedIncubatorCount(oldRebirths)
		)
		base.Cash += oldRebirths * PlayerLevelConfig.LegacyCashPerRebirth
	end
	if typeof(data.RedeemedCodes) == "table" then
		local codes: { [string]: boolean } = {}
		for codeKey, okVal in data.RedeemedCodes do
			if okVal == true and typeof(codeKey) == "string" and #codeKey <= 32 then
				codes[codeKey] = true
			end
		end
		base.RedeemedCodes = codes
	end
	if typeof(data.DailyQuestState) == "table" then
		base.DailyQuestState = data.DailyQuestState
	end
	if typeof(data.UnlockedTitles) == "table" then
		local titles: { [string]: boolean } = {}
		for tId, okVal in data.UnlockedTitles do
			if okVal == true and typeof(tId) == "string" and #tId <= 48 then
				titles[tId] = true
			end
		end
		base.UnlockedTitles = titles
	end
	if typeof(data.EquippedTitle) == "string" and #data.EquippedTitle <= 48 then
		base.EquippedTitle = data.EquippedTitle
	end
	if data.FTUECompleted == true then
		base.FTUECompleted = true
	end
	base.Settings = SettingsConfig.Sanitize(data.Settings)
	if
		typeof(data.KapustochkaNormal) == "number"
		and data.KapustochkaNormal == data.KapustochkaNormal
		and data.KapustochkaNormal >= 0
	then
		base.KapustochkaNormal = math.floor(data.KapustochkaNormal)
	end
	if
		typeof(data.KapustochkaGolden) == "number"
		and data.KapustochkaGolden == data.KapustochkaGolden
		and data.KapustochkaGolden >= 0
	then
		base.KapustochkaGolden = math.floor(data.KapustochkaGolden)
	end
	if typeof(data.ActiveBuddyPetId) == "string" and ownedByUid[data.ActiveBuddyPetId] then
		base.ActiveBuddyPetId = data.ActiveBuddyPetId
	end
	if typeof(data.Masteries) == "table" then
		local validIds: { [string]: boolean } = {
			SkyJumper = true,
			EscapeArtist = true,
			EggThief = true,
			MasterBreeder = true,
		}
		local masteries: { [string]: PupupomppuTypes.MasteryProgress } = {}
		for treeId, rawEntry in data.Masteries do
			if validIds[tostring(treeId)] and typeof(rawEntry) == "table" then
				local lv = readWholeNumber((rawEntry :: any).Level, 1, 50)
				local xp = readWholeNumber((rawEntry :: any).XP, 0, 1000000)
				masteries[tostring(treeId)] = { Level = lv, XP = if lv >= 50 then 0 else xp }
			end
		end
		base.Masteries = masteries
	end

	-- [DEV 3] Preserve monetization / Forever Pack / Season Pass / Gifting fields across reloads!
	local monHelper = UtilsFolder:FindFirstChild("MonetizationProfile")
	if monHelper and monHelper:IsA("ModuleScript") then
		local okMon, mod = pcall(require, monHelper)
		if
			okMon
			and typeof(mod) == "table"
			and typeof((mod :: any).ReconcileInto) == "function"
		then
			pcall((mod :: any).ReconcileInto, base, raw)
		end
	else
		if typeof(data.ProcessedReceipts) == "table" then
			base.ProcessedReceipts = data.ProcessedReceipts
		end
		if typeof(data.ForeverPackStep) == "number" then
			base.ForeverPackStep = math.max(0, math.floor(data.ForeverPackStep))
		end
		if typeof(data.ForeverPackDayKey) == "string" then
			base.ForeverPackDayKey = data.ForeverPackDayKey
		end
		if typeof(data.SeasonPassXP) == "number" then
			base.SeasonPassXP = math.max(0, math.floor(data.SeasonPassXP))
		end
		if typeof(data.SeasonPassPremium) == "boolean" then
			base.SeasonPassPremium = data.SeasonPassPremium
		end
		if typeof(data.SeasonPassSeasonId) == "string" then
			base.SeasonPassSeasonId = data.SeasonPassSeasonId
		end
		if typeof(data.ClaimedFreeTiers) == "table" then
			base.ClaimedFreeTiers = data.ClaimedFreeTiers
		end
		if typeof(data.ClaimedPremiumTiers) == "table" then
			base.ClaimedPremiumTiers = data.ClaimedPremiumTiers
		end
		if typeof(data.LifetimeRobuxSpent) == "number" then
			base.LifetimeRobuxSpent = math.max(0, math.floor(data.LifetimeRobuxSpent))
		end
		if typeof(data.StarterPackClaimed) == "boolean" then
			base.StarterPackClaimed = data.StarterPackClaimed
		end
		if typeof(data.GiftedPasses) == "table" then
			base.GiftedPasses = data.GiftedPasses
		end
		if typeof(data.BonusWheelSpins) == "number" then
			base.BonusWheelSpins = math.max(0, math.floor(data.BonusWheelSpins))
		end
	end

	base.LastCollectorTickAt = os.time()
	return base
end

local function tellSaveNotLoaded(player: Player)
	if progressionNoticeRemote and player.Parent == Players then
		progressionNoticeRemote:FireClient(player, {
			Kind = "SaveNotLoaded",
			Success = false,
			Message = SAVE_NOT_LOADED_MESSAGE,
		})
	end
end

local function isActionAllowed(player: Player): boolean
	local now = os.clock()
	local last = actionCooldowns[player] or 0
	if (now - last) < ACTION_COOLDOWN_SECONDS then
		return false
	end
	actionCooldowns[player] = now
	if loadFailedPlayers[player] then
		tellSaveNotLoaded(player)
		return false
	end
	return true
end

local function getEquippedPetRecords(profile: PupupomppuProfile): { HatchedPetRecord }
	local byUid: { [string]: HatchedPetRecord } = {}
	for _, pet in profile.Pets do
		byUid[pet.Uid] = pet
	end
	local result: { HatchedPetRecord } = {}
	for _, uid in profile.EquippedPetUids do
		local rec = byUid[uid]
		if rec then
			table.insert(result, rec)
		end
	end
	return result
end

type TraitBonuses = {
	MagnetCashCount: number,
	MagnetCashBonus: number,
	LuckyAuraBonus: number,
	FastHatchReduction: number,
	HeatExtenderBonus: number,
	HeavyWeightBonus: number,
}

local function getEquippedTraitBonuses(profile: PupupomppuProfile): TraitBonuses
	local magnetCount = 0
	local magnetBonus = 0
	local lucky = 0
	local fastHatch = 0
	local heatExt = 0
	local heavyW = 0
	local function addTrait(t: string?, tier: number?)
		if not t then
			return
		end
		local val = OverclockConfig.GetTraitValue(t, tier)
		if t == "MagnetCash" then
			magnetCount += 1
			magnetBonus += val
		elseif t == "LuckyAura" then
			lucky += val
		elseif t == "FastHatch" then
			fastHatch += val
		elseif t == "HeatExtender" then
			heatExt += val
		elseif t == "HeavyWeight" then
			heavyW += val
		end
	end
	for _, pet in getEquippedPetRecords(profile) do
		addTrait(pet.Trait, pet.TraitTier)
		if (pet.Level or 1) >= OverclockConfig.Slot2UnlockLevel then
			addTrait(pet.Trait2, pet.Trait2Tier)
		end
	end
	local caps = OverclockConfig.PlotCaps
	return {
		MagnetCashCount = magnetCount,
		MagnetCashBonus = math.min(caps.MagnetCash, magnetBonus),
		LuckyAuraBonus = math.min(caps.LuckyAura, lucky),
		FastHatchReduction = math.min(caps.FastHatch, fastHatch),
		HeatExtenderBonus = math.min(caps.HeatExtender, heatExt),
		HeavyWeightBonus = math.min(caps.HeavyWeight, heavyW),
	}
end

local function computeBaseCashPerSec(profile: PupupomppuProfile): number
	local bestNormal = getBestNormalPetRate(profile)
	local total = 0
	for _, pet in getEquippedPetRecords(profile) do
		total += getEffectivePetRate(pet, bestNormal)
	end
	local rebirthMult = RebirthConfig.GetCashMultiplier(profile.Rebirths or 0)
	local idxBonuses = getIndexBonuses(profile)
	return math.floor(total * rebirthMult * (1 + idxBonuses.CashBonus) + 0.5)
end

-- Slots that belong to the profile, without the +4 pass
local function getOwnPetSlots(profile: PupupomppuProfile): number
	return profile.MaxEquippedPets + getIndexBonuses(profile).ExtraPetSlots
end

local function getEffectiveMaxPetSlots(player: Player, profile: PupupomppuProfile): number
	local passSlots = GamepassService.GetExtraPetSlots(player)
	local gifted = profile.GiftedPasses
	if gifted and gifted.ExtraPetSlots then
		passSlots = GamepassService.MaxExtraPetSlots -- a gifted pass is switched on later in the join
	elseif not GamepassService.HasCheckedPasses(player) then
		-- An API error must not shrink the team when the player swaps a pet or presses "Equip best"
		passSlots = math.max(passSlots, savedPassSlots[player] or 0)
	end
	return getOwnPetSlots(profile) + passSlots
end

-- Unequips pets beyond the slots the player really has. Does nothing until Roblox has answered for every gamepass,
-- so an API error never unequips a paid slot.
local function trimEquippedPets(player: Player): boolean
	local profile = profiles[player]
	if not profile or not GamepassService.HasCheckedPasses(player) then
		return false
	end
	local limit = getEffectiveMaxPetSlots(player, profile)
	local trimmed = false
	while #profile.EquippedPetUids > limit do
		table.remove(profile.EquippedPetUids)
		trimmed = true
	end
	return trimmed
end

local function getUnlockedIncubatorCount(profile: PupupomppuProfile): number
	return profile.UnlockedIncubators or RebirthConfig.BaseIncubators
end

local function getHeatMultiplier(profile: PupupomppuProfile, nowUnix: number): number
	if getIndexBonuses(profile).PermanentDoubleHeat then
		return GameConfig.HeatMultiplier
	end
	if profile.HeatExpiresAt > nowUnix then
		return GameConfig.HeatMultiplier
	end
	return 1.0
end

local function getServerCashBoostMultiplier(nowUnix: number): number
	local untilTs = Workspace:GetAttribute("ServerCashBoostUntil")
	if typeof(untilTs) == "number" and untilTs > nowUnix then
		return 2.0
	end
	return 1.0
end

local function computeStorageCap(profile: PupupomppuProfile): number
	local baseRate = computeBaseCashPerSec(profile)
	local tBonuses = getEquippedTraitBonuses(profile)
	local magnetMult = 1 + tBonuses.MagnetCashBonus
	return math.max(0, math.floor(baseRate * GameConfig.CashStorageCapSeconds * magnetMult))
end

local function getMasteryBonusesSafe(player: Player, getterName: string): any?
	local mod = script.Parent:FindFirstChild("MasteryService")
	if not mod or not mod:IsA("ModuleScript") then
		return nil
	end
	local ok, res = pcall(function()
		local svc = (require :: any)(mod)
		return svc[getterName](player)
	end)
	return if ok and typeof(res) == "table" then res else nil
end

local function getLiveEventId(): string?
	local live = Workspace:GetAttribute("ActiveGlobalEventId")
		or Workspace:GetAttribute("ActiveGlobalEvent")
	return if typeof(live) == "string" and #live > 0 then live else nil
end

local function computeHatchSeconds(
	player: Player,
	profile: PupupomppuProfile,
	baseSeconds: number
): number
	local gpMult = GamepassService.GetHatchTimeMultiplier(player)
	local tBonuses = getEquippedTraitBonuses(profile)
	local breeder = getMasteryBonusesSafe(player, "GetBreederBonuses")
	local masteryRed = if breeder and typeof(breeder.HatchTimeReduction) == "number"
		then breeder.HatchTimeReduction
		else 0
	local totalRed = math.min(0.65, tBonuses.FastHatchReduction + masteryRed)
	return math.max(3, math.floor(baseSeconds * gpMult * (1 - totalRed) + 0.5))
end

-- Eggs that were placed before the Fast Hatch pass was known get their share of the time that is left. Every egg
-- remembers it, so neither a rejoin nor a second unlock shortens it again.
local function applyFastHatchPass(player: Player, profile: PupupomppuProfile)
	local multiplier = GamepassService.GetHatchTimeMultiplier(player)
	if multiplier >= 1 then
		return
	end
	local now = os.time()
	for _, inc in profile.Incubators do
		if inc.Rarity and not inc.FastHatchApplied and inc.FinishesAt > now then
			inc.FinishesAt = now + math.max(1, math.floor((inc.FinishesAt - now) * multiplier))
			inc.FastHatchApplied = true
			dirtyPlayers[player] = true
		end
	end
end

local function getPlotModel(plotIndex: number): Model?
	local worldFolder = Workspace:FindFirstChild("World")
	if not worldFolder then
		return nil
	end
	local lobby = worldFolder:FindFirstChild("Lobby")
	if not lobby then
		return nil
	end
	local plots = lobby:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	local model = plots:FindFirstChild("Plot_" .. tostring(plotIndex))
	if model and model:IsA("Model") then
		return model
	end
	return nil
end

local function formatSeconds(sec: number): string
	local clamped = math.max(0, math.ceil(sec))
	local m = math.floor(clamped / 60)
	local s = clamped % 60
	return string.format("%02d:%02d", m, s)
end

local function updatePlotWorldVisuals(plotIndex: number)
	local plotModel = getPlotModel(plotIndex)
	if not plotModel then
		return
	end

	local owner = plotOwnerByIndex[plotIndex]
	local profile = if owner then profiles[owner] else nil
	local now = os.time()

	-- Update OwnerSign
	local ownerSign = plotModel:FindFirstChild("OwnerSign")
	if ownerSign then
		for _, child in ownerSign:GetChildren() do
			if child:IsA("SurfaceGui") then
				local bg = child:FindFirstChild("Bg")
				local t = if bg then bg:FindFirstChild("TitleLabel") else nil
				local s = if bg then bg:FindFirstChild("SubLabel") else nil
				if t and t:IsA("TextLabel") and s and s:IsA("TextLabel") then
					if owner then
						t.Text = string.format("%s's SAFE HOME", string.upper(owner.DisplayName))
						s.Text = string.format("PLOT #%d · 100%% PROTECTED", plotIndex)
					else
						t.Text = string.format("PLOT #%d — OPEN", plotIndex)
						s.Text = "100% SAFE HOME · ZERO THEFT ZONE"
					end
				end
			end
		end
	end

	-- Update CashCollector Billboard
	local collector = plotModel:FindFirstChild("CashCollector")
	local chest = if collector then collector:FindFirstChild("ChestBody") else nil
	local bb = if chest then chest:FindFirstChild("CollectorGui") else nil
	local card = if bb then bb:FindFirstChild("Card") else nil
	if card then
		local titleLbl = card:FindFirstChild("TitleLabel")
		local subLbl = card:FindFirstChild("SubLabel")
		if titleLbl and titleLbl:IsA("TextLabel") and subLbl and subLbl:IsA("TextLabel") then
			if profile and owner then
				local cap = computeStorageCap(profile)
				local mult = getHeatMultiplier(profile, now) * getServerCashBoostMultiplier(now)
				local gpMult = GamepassService.GetCashMultiplier(owner)
				local rate = math.floor(computeBaseCashPerSec(profile) * mult * gpMult)
				titleLbl.Text = string.format(
					"%s / %s",
					PetMutationConfig.FormatCash(profile.StoredCollectorCash),
					PetMutationConfig.FormatCash(cap)
				)
				if GamepassService.HasAutoCollect(owner) then
					subLbl.Text = string.format(
						"AUTO-COLLECT ACTIVE · +%s/s",
						PetMutationConfig.FormatCash(rate)
					)
				elseif getIndexBonuses(profile).PermanentDoubleHeat then
					subLbl.Text = string.format(
						"👑 PERM 2x HEAT · +%s/s",
						PetMutationConfig.FormatCash(rate)
					)
				elseif mult > 1.0 then
					local heatRem = profile.HeatExpiresAt - now
					local srvCashUntil = Workspace:GetAttribute("ServerCashBoostUntil")
					local srvRem = if typeof(srvCashUntil) == "number"
						then srvCashUntil - now
						else 0
					if heatRem > 0 then
						subLbl.Text = string.format(
							"2x HEAT (%s) · +%s/s",
							formatSeconds(heatRem),
							PetMutationConfig.FormatCash(rate)
						)
					else
						subLbl.Text = string.format(
							"2x SERVER CASH (%s) · +%s/s",
							formatSeconds(math.max(0, srvRem)),
							PetMutationConfig.FormatCash(rate)
						)
					end
				else
					subLbl.Text = string.format(
						"+%s/s · Run track for 2x Heat!",
						PetMutationConfig.FormatCash(rate)
					)
				end
			else
				titleLbl.Text = "$0 / $0"
				subLbl.Text = "8m Storage Cap · Safe Plot"
			end
		end
	end

	-- Update EggIncubator_1..3 timers & visible eggs
	for slot = 1, GameConfig.MaxIncubatorsPerPlot do
		local incModel = plotModel:FindFirstChild("EggIncubator_" .. tostring(slot))
		if not incModel then
			continue
		end
		local eggAnchor = incModel:FindFirstChild("EggAnchor")
		if not eggAnchor or not eggAnchor:IsA("BasePart") then
			continue
		end

		local slotState = if profile then profile.Incubators[slot] else nil
		local timerGui = eggAnchor:FindFirstChild("TimerGui")
		local tCard = if timerGui then timerGui:FindFirstChild("Card") else nil
		local tTitle = if tCard then tCard:FindFirstChild("TitleLabel") else nil
		local tSub = if tCard then tCard:FindFirstChild("SubLabel") else nil

		local existingVisual = incModel:FindFirstChild("DisplayEggModel")
		if slotState and slotState.Rarity then
			eggAnchor.Transparency = 1
			local displayedRarity = if existingVisual
				then existingVisual:GetAttribute("Rarity")
				else nil
			if displayedRarity ~= slotState.Rarity then
				if existingVisual then
					existingVisual:Destroy()
				end
				local built = EggModelFactory.BuildEggModel(slotState.Rarity, {
					Name = "DisplayEggModel",
					Scale = 0.88,
					CFrame = eggAnchor.CFrame,
					Anchored = true,
					AllowTouch = false,
					IsCarried = false,
					IncludeGlow = true,
				})
				built.Model.Parent = incModel
			end
			local remaining = slotState.FinishesAt - now
			if tTitle and tTitle:IsA("TextLabel") and tSub and tSub:IsA("TextLabel") then
				tTitle.Text = string.upper(slotState.Rarity) .. " EGG"
				tSub.Text = if remaining <= 0
					then "READY TO HATCH!"
					else "Hatching: " .. formatSeconds(remaining)
			end
		else
			eggAnchor.Transparency = 1
			if existingVisual then
				existingVisual:Destroy()
			end
			if tTitle and tTitle:IsA("TextLabel") and tSub and tSub:IsA("TextLabel") then
				tTitle.Text = string.format("INCUBATOR #%d", slot)
				tSub.Text = "EMPTY — Extract an Egg!"
			end
		end
	end

	-- Update Plot-Front Leg Dance-Training Pad tier visuals (M10-05)
	local dancePadModel = plotModel:FindFirstChild("PlotTrainingPad")
	if dancePadModel then
		local padLvl = if profile then profile.DancePadLevel else 1
		local padDef = SkyBiomeConfig.GetDancePadUpgrade(padLvl)
		local disc = dancePadModel:FindFirstChild("DancePadTrigger")
		if disc and disc:IsA("BasePart") then
			disc.Color = padDef.PadColor
			local sign = disc:FindFirstChild("DancePadSign")
			local padCard = if sign then sign:FindFirstChild("Card") else nil
			local st = if padCard then padCard:FindFirstChildOfClass("UIStroke") else nil
			local ttl = if padCard then padCard:FindFirstChild("TitleLabel") else nil
			local sub = if padCard then padCard:FindFirstChild("SubLabel") else nil
			if st then
				st.Color = padDef.PadColor
			end
			if ttl and ttl:IsA("TextLabel") then
				ttl.Text = string.format("LV.%d %s", padDef.Level, string.upper(padDef.DisplayName))
				ttl.TextColor3 = padDef.PadColor
			end
			if sub and sub:IsA("TextLabel") then
				sub.Text =
					string.format("%.2fx Power · Step On to Dance & Train!", padDef.Multiplier)
			end
		end
		local inner = dancePadModel:FindFirstChild("DanceInnerRing")
		if inner and inner:IsA("BasePart") then
			inner.Color = padDef.RingColor
		end
	end
end

local function buildPlotSummaries(): { PlotSummary }
	local now = os.time()
	local summaries: { PlotSummary } = table.create(GameConfig.PlotCount)
	for i = 1, GameConfig.PlotCount do
		local owner = plotOwnerByIndex[i]
		local profile = if owner then profiles[owner] else nil
		if owner and profile then
			local mult = getHeatMultiplier(profile, now) * getServerCashBoostMultiplier(now)
			local gpMult = GamepassService.GetCashMultiplier(owner)
			local equippedPets = getEquippedPetRecords(profile)
			summaries[i] = {
				PlotIndex = i,
				OwnerUserId = owner.UserId,
				OwnerName = owner.DisplayName,
				StoredCash = profile.StoredCollectorCash,
				CashCap = computeStorageCap(profile),
				HeatRemaining = math.max(0, profile.HeatExpiresAt - now),
				CashPerSecTotal = math.floor(computeBaseCashPerSec(profile) * mult * gpMult),
				PetCount = #equippedPets,
				EquippedPets = equippedPets,
				Incubators = profile.Incubators,
			}
		else
			summaries[i] = {
				PlotIndex = i,
				OwnerUserId = nil,
				OwnerName = nil,
				StoredCash = 0,
				CashCap = 0,
				HeatRemaining = 0,
				CashPerSecTotal = 0,
				PetCount = 0,
				EquippedPets = {},
				Incubators = {},
			}
		end
	end
	return summaries
end

local function syncLevelAttributes(player: Player, profile: PupupomppuProfile)
	local level = profile.PlayerLevel or 1
	player:SetAttribute("PlayerLevel", level)
	player:SetAttribute("PlayerXP", profile.PlayerXP or 0)
	player:SetAttribute("PlayerXPToNext", PlayerLevelConfig.GetXPToNext(level))
end

local function syncPlayerProfile(player: Player)
	local profile = profiles[player]
	if not profile or player.Parent ~= Players then
		return
	end
	local rebirths = profile.Rebirths or 0
	local idxBonuses = getIndexBonuses(profile)
	local tBonuses = getEquippedTraitBonuses(profile)
	local level = profile.PlayerLevel or 1
	local plotTier = PlayerLevelConfig.GetPlotTier(level, rebirths)

	player:SetAttribute("PupuCash", profile.Cash)
	player:SetAttribute("EquippedLegs", profile.EquippedLegs)
	player:SetAttribute("EquippedTrail", profile.EquippedTrail)
	player:SetAttribute("EquippedDance", profile.EquippedDance)
	player:SetAttribute("PlotIndex", plotIndexByPlayer[player] or 0)
	player:SetAttribute("HeatExpiresAt", profile.HeatExpiresAt)
	player:SetAttribute("DancePadLevel", profile.DancePadLevel)
	syncLevelAttributes(player, profile)
	player:SetAttribute("PlotTier", plotTier.Id)
	player:SetAttribute("ActiveIncubatorSlots", getUnlockedIncubatorCount(profile))
	player:SetAttribute("PetSlots", getEffectiveMaxPetSlots(player, profile))
	player:SetAttribute("IndexDiscoveredCount", idxBonuses.DiscoveredCount)
	player:SetAttribute("IndexLuckBonus", idxBonuses.LuckBonus)
	player:SetAttribute("TraitLuckBonus", tBonuses.LuckyAuraBonus)
	player:SetAttribute("HasGoldenCrown", idxBonuses.PermanentDoubleHeat)
	player:SetAttribute("EquippedTitle", profile.EquippedTitle or "")

	-- [DEV 1] M14-01: Real Pupupomppu leaderstats (Cash, BestJump, Level) replacing legacy 0/0/-- columns!
	local ls = player:FindFirstChild("leaderstats")
	if not ls or not ls:IsA("Folder") then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player
	end
	for _, legacyName in { "Coins", "BestWave", "W1Best" } do
		local oldStat = ls:FindFirstChild(legacyName)
		if oldStat then
			oldStat:Destroy()
		end
	end
	local function setIntStat(statName: string, val: number)
		local stat = ls:FindFirstChild(statName)
		if not stat or not stat:IsA("IntValue") then
			if stat then
				stat:Destroy()
			end
			stat = Instance.new("IntValue")
			stat.Name = statName
			stat.Parent = ls
		end
		(stat :: IntValue).Value = math.max(0, math.floor(val))
	end
	setIntStat("Cash", profile.Cash)
	setIntStat("BestJump", profile.BestAltitude)
	setIntStat("Level", level)

	if profileSyncRemote then
		profileSyncRemote:FireClient(player, profile)
	end
end

local function broadcastPlots()
	if plotsSyncRemote then
		plotsSyncRemote:FireAllClients(buildPlotSummaries())
	end
end

local function loadProfileAsync(userId: number): (PupupomppuProfile, boolean)
	if useMemoryFallback or not profileStore then
		return reconcileProfile(memoryProfiles[userId]), false
	end

	local key = "player_" .. tostring(userId)
	for attempt = 1, MAX_DATASTORE_RETRIES do
		local ok, result = pcall(function()
			return (profileStore :: DataStore):GetAsync(key)
		end)
		if ok then
			return reconcileProfile(result), false
		end
		local errStr = tostring(result)
		if
			string.find(errStr, "StudioAccessToApisNotAllowed", 1, true)
			or string.find(errStr, "Studio access to APIs is not allowed", 1, true)
		then
			useMemoryFallback = true
			return reconcileProfile(memoryProfiles[userId]), false
		end
		task.wait(0.5 * attempt)
	end

	warn(
		string.format(
			"[PlotAndEconomyService] Failed to load profile for %d; blocking saves this session to prevent overwrite.",
			userId
		)
	)
	return createDefaultProfile(), true
end

-- Always uses DataStoreService:UpdateAsync with retry backoff (never blind SetAsync!).
local function saveProfileAsync(userId: number, profile: PupupomppuProfile): boolean
	memoryProfiles[userId] = profile
	if useMemoryFallback or not profileStore then
		return true
	end

	local key = "player_" .. tostring(userId)
	for attempt = 1, MAX_DATASTORE_RETRIES do
		local ok, err = pcall(function()
			(profileStore :: DataStore):UpdateAsync(key, function(_oldData: any)
				return profile
			end)
		end)
		if ok then
			return true
		end
		local errStr = tostring(err)
		if
			string.find(errStr, "StudioAccessToApisNotAllowed", 1, true)
			or string.find(errStr, "Studio access to APIs is not allowed", 1, true)
		then
			useMemoryFallback = true
			return true
		end
		task.wait(0.5 * attempt)
	end

	warn(string.format("[PlotAndEconomyService] UpdateAsync failed for %d after retries.", userId))
	return false
end

local function allocatePlotAtomic(player: Player): number?
	while plotLock do
		task.wait()
	end
	plotLock = true

	local assigned: number? = nil
	for i = 1, GameConfig.PlotCount do
		if plotOwnerByIndex[i] == nil then
			plotOwnerByIndex[i] = player
			plotIndexByPlayer[player] = i
			assigned = i
			break
		end
	end

	plotLock = false
	return assigned
end

local function releasePlotAtomic(player: Player)
	while plotLock do
		task.wait()
	end
	plotLock = true

	local idx = plotIndexByPlayer[player]
	if idx then
		if plotOwnerByIndex[idx] == player then
			plotOwnerByIndex[idx] = nil
		end
		plotIndexByPlayer[player] = nil
	end

	plotLock = false
	if idx then
		updatePlotWorldVisuals(idx)
	end
end

local PlotAndEconomyService = {
	Order = 15,
}

function PlotAndEconomyService.GetProfile(player: Player): PupupomppuProfile?
	return profiles[player]
end

function PlotAndEconomyService.GetPlotIndex(player: Player): number?
	return plotIndexByPlayer[player]
end

function PlotAndEconomyService.GetPlotSpawnCFrame(player: Player): CFrame?
	local plotIdx = plotIndexByPlayer[player]
	if plotIdx then
		local model = getPlotModel(plotIdx)
		local pad = if model then model:FindFirstChild("SpawnPad") else nil
		if pad and pad:IsA("BasePart") then
			-- The first thing a player sees at home is the launch gate
			local feet = pad.Position + Vector3.new(0, 4, 0)
			local gate = LobbyLayoutConfig.Gate
			return CFrame.lookAt(feet, Vector3.new(gate.X, feet.Y, gate.Z))
		end
	end
	local worldFolder = Workspace:FindFirstChild("World")
	local lobby = if worldFolder then worldFolder:FindFirstChild("Lobby") else nil
	local fallback = if lobby then lobby:FindFirstChild("LobbySpawn") else nil
	if fallback and fallback:IsA("BasePart") then
		return fallback.CFrame + Vector3.new(0, 4, 0)
	end
	return CFrame.new(0, 5, 42)
end

function PlotAndEconomyService.ActivateHeatMultiplier(player: Player, durationSeconds: number?)
	local profile = profiles[player]
	if not profile then
		return
	end
	local tBonuses = getEquippedTraitBonuses(profile)
	local baseDur = durationSeconds or GameConfig.HeatDurationSeconds
	local escape = getMasteryBonusesSafe(player, "GetEscapeArtistBonuses")
	local masteryMult = if escape and typeof(escape.HeatDurationMult) == "number"
		then escape.HeatDurationMult
		else 1.0
	local dur = math.floor(baseDur * (1 + tBonuses.HeatExtenderBonus) * masteryMult + 0.5)
	local target = os.time() + dur
	if target > profile.HeatExpiresAt then
		profile.HeatExpiresAt = target
		dirtyPlayers[player] = true
		syncPlayerProfile(player)
		local plotIdx = plotIndexByPlayer[player]
		if plotIdx then
			updatePlotWorldVisuals(plotIdx)
		end
	end
end

export type HeistDepositMeta = HeistEggData

local function startIncubator(
	player: Player,
	profile: PupupomppuProfile,
	inc: IncubatorSlot,
	eggDef: EggDef,
	heistData: HeistEggData?
)
	local now = os.time()
	inc.Rarity = eggDef.Rarity
	inc.StartedAt = now
	inc.FinishesAt = now + computeHatchSeconds(player, profile, eggDef.HatchSeconds)
	inc.FastHatchApplied = if GamepassService.GetHatchTimeMultiplier(player) < 1 then true else nil
	inc.FromHeist = heistData ~= nil
	copyHeistData(heistData, inc)
end

local function clearIncubator(inc: IncubatorSlot)
	inc.Rarity = nil
	inc.StartedAt = 0
	inc.FinishesAt = 0
	inc.FastHatchApplied = nil
	inc.FromHeist = nil
	copyHeistData(nil, inc)
end

local function bagHeistEgg(profile: PupupomppuProfile, rarity: EggRarity, data: HeistEggData)
	profile.EggInventory[rarity] = (profile.EggInventory[rarity] or 0) + 1
	local stacks: { HeistEggStack } = profile.HeistEggs or {}
	profile.HeistEggs = stacks
	for _, stack in stacks do
		if stack.Rarity == rarity and hasSameHeistData(stack.Data, data) then
			stack.Count += 1
			return
		end
	end
	table.insert(stacks, { Rarity = rarity, Count = 1, Data = data })
end

-- Takes one egg out of the bag, best gate first. Returns its heist data, or nil for an egg that is not from a heist.
local function takeEggFromBag(profile: PupupomppuProfile, rarity: EggRarity): HeistEggData?
	profile.EggInventory[rarity] -= 1
	local stacks: { HeistEggStack } = profile.HeistEggs or {}
	local bestIndex: number? = nil
	local bestGate = -1
	for index, stack in stacks do
		local gate = stack.Data.GateMultiplier or 0
		if stack.Rarity == rarity and gate > bestGate then
			bestIndex, bestGate = index, gate
		end
	end
	if not bestIndex then
		return nil
	end
	local best = stacks[bestIndex]
	best.Count -= 1
	if best.Count <= 0 then
		table.remove(stacks, bestIndex)
	end
	return best.Data
end

-- Deposits an extracted egg safely into the player's first open incubator or EggInventory.
-- Backwards-compatible: 3rd param `heistMeta` is optional for DEV 1 ExtractionService!
function PlotAndEconomyService.DepositExtractedEgg(
	player: Player,
	rarity: EggRarity,
	heistMeta: HeistDepositMeta?
): (boolean, boolean)
	local profile = profiles[player]
	local eggDef = EggConfig.GetByRarity(rarity)
	if not profile or not eggDef then
		return false, false
	end

	profile.DiscoveredRarities[rarity] = true
	profile.TotalExtractions += 1

	local data = readHeistData((heistMeta or {}) :: any)
	data.ActiveEventId = data.ActiveEventId or getLiveEventId()

	local placedInIncubator = false
	for slot = 1, getUnlockedIncubatorCount(profile) do
		local inc = profile.Incubators[slot]
		if inc and inc.Rarity == nil then
			startIncubator(player, profile, inc, eggDef, data)
			placedInIncubator = true
			break
		end
	end
	if not placedInIncubator then
		bagHeistEgg(profile, rarity, data)
	end

	PlotAndEconomyService.ActivateHeatMultiplier(player, GameConfig.HeatDurationSeconds)
	dirtyPlayers[player] = true
	syncPlayerProfile(player)

	local plotIdx = plotIndexByPlayer[player]
	if plotIdx then
		updatePlotWorldVisuals(plotIdx)
	end
	broadcastPlots()
	return true, placedInIncubator
end

function PlotAndEconomyService.CollectPlotCash(player: Player, plotIndexArg: number?): boolean
	if not isActionAllowed(player) then
		return false
	end
	local myPlot = plotIndexByPlayer[player]
	-- 100% Safe Home owner enforcement: never allow collecting another player's chest or while InRun!
	if not myPlot or player:GetAttribute("InRunZone") == true then
		return false
	end
	if plotIndexArg ~= nil and plotIndexArg ~= myPlot then
		return false
	end
	local profile = profiles[player]
	if not profile or profile.StoredCollectorCash <= 0 then
		return false
	end

	profile.Cash += profile.StoredCollectorCash
	profile.StoredCollectorCash = 0
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
	updatePlotWorldVisuals(myPlot)
	broadcastPlots()
	return true
end

-- Unique per pet. A counter keeps two pets of the same second apart; saved uids are never changed.
function PlotAndEconomyService.NewPetUid(player: Player): string
	petUidCounter += 1
	return string.format(
		"%d_%d_%d_%d",
		player.UserId,
		os.time(),
		petUidCounter,
		rng:NextInteger(1000, 9999)
	)
end

function PlotAndEconomyService.DiscoverPet(profile: PupupomppuProfile, petName: string): boolean
	return discoverPet(profile, petName)
end

-- Stores a new pet and equips it when a slot is open. Returns whether it is new to the collection. The caller checks
-- the space first and syncs the profile afterwards.
function PlotAndEconomyService.AddPet(player: Player, pet: HatchedPetRecord): boolean
	local profile = profiles[player]
	assert(profile, "AddPet needs a loaded profile")
	table.insert(profile.Pets, pet)
	if #profile.EquippedPetUids < getEffectiveMaxPetSlots(player, profile) then
		table.insert(profile.EquippedPetUids, pet.Uid)
	end
	dirtyPlayers[player] = true
	return discoverPet(profile, pet.Name)
end

export type HatchInfo = {
	Source: HatchSource,
	IsNew: boolean,
	EggId: string?,
	SlotIndex: number?,
	Chance: number?,
	BaseName: string?,
	BatchId: string?,
	BatchIndex: number?,
	BatchSize: number?,
}

-- One description of a revealed pet for every sender, read from the stored pet
function PlotAndEconomyService.BuildHatchPayload(
	profile: PupupomppuProfile,
	pet: HatchedPetRecord,
	info: HatchInfo
): EggHatchedPayload
	-- HUGE pets keep their normal weight roll, and "HUGE PET (2.3 kg)" reads as a mistake
	local weightKg = if pet.IsHuge == true or pet.IsSecret == true then nil else pet.WeightKg
	return {
		PetName = pet.Name,
		Rarity = pet.Rarity,
		CashPerSec = getEffectivePetRate(pet, getBestNormalPetRate(profile)),
		IsNew = info.IsNew,
		AutoEquipped = table.find(profile.EquippedPetUids, pet.Uid) ~= nil,
		SoldForOverflow = false,
		SellValue = 0,
		WeightKg = weightKg,
		WeightLabel = if weightKg then PetMutationConfig.GetWeightLabel(weightKg) else nil,
		Mutation = pet.Mutation,
		IsHuge = pet.IsHuge == true,
		IsSecret = pet.IsSecret == true,
		Source = info.Source,
		EggId = info.EggId,
		Uid = pet.Uid,
		SlotIndex = info.SlotIndex,
		BatchId = info.BatchId or pet.Uid,
		BatchIndex = info.BatchIndex or 1,
		BatchSize = info.BatchSize or 1,
		Chance = info.Chance,
		BaseName = info.BaseName or EggConfig.GetBasePetName(pet.Name),
	}
end

-- Call after the pet is stored and the profile is synced
function PlotAndEconomyService.FireEggHatched(
	player: Player,
	pet: HatchedPetRecord,
	info: HatchInfo
)
	local profile = profiles[player]
	if profile and eggHatchedRemote and player.Parent == Players then
		eggHatchedRemote:FireClient(
			player,
			PlotAndEconomyService.BuildHatchPayload(profile, pet, info)
		)
	end
end

local function refreshPlot(player: Player)
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
	local plotIdx = plotIndexByPlayer[player]
	if plotIdx then
		updatePlotWorldVisuals(plotIdx)
	end
	broadcastPlots()
end

local function refuseIncubator(player: Player, message: string): boolean
	if progressionNoticeRemote and player.Parent == Players then
		progressionNoticeRemote:FireClient(player, {
			Kind = "Incubator",
			Success = false,
			Message = message,
		})
	end
	return false
end

local function announceRareHatch(
	player: Player,
	pet: HatchedPetRecord,
	weightTier: PetMutationConfig.WeightTierDef,
	mutDef: PetMutationConfig.MutationDef?
)
	local owner = player.DisplayName
	if pet.IsSecret then
		PlotAndEconomyService.BroadcastServerBanner(
			string.format("🌌 SECRET PET! %s hatched %s!", owner, pet.Name),
			Color3.fromRGB(255, 86, 244)
		)
	elseif pet.IsHuge then
		PlotAndEconomyService.BroadcastServerBanner(
			string.format("👑 HUGE PET! %s hatched %s!", owner, pet.Name),
			Color3.fromRGB(255, 212, 54)
		)
	elseif weightTier.AnnounceServer then
		PlotAndEconomyService.BroadcastServerBanner(
			string.format(
				"⚡ TITANIC HATCH! %s hatched a %.1f kg %s (3x Cash/s)!",
				owner,
				pet.WeightKg or 0,
				pet.Name
			),
			weightTier.Color
		)
	elseif mutDef and mutDef.CashMultiplier >= 8.0 then
		PlotAndEconomyService.BroadcastServerBanner(
			string.format(
				"%s MUTATION! %s hatched %s %s!",
				mutDef.ShortTag,
				owner,
				mutDef.DisplayName,
				pet.Name
			),
			mutDef.Color
		)
	end
end

-- Checks who, where and which slot. Nil = refused, and the player was told why.
local function openIncubator(
	player: Player,
	plotIndexArg: number,
	slotIndex: number
): (PupupomppuProfile?, IncubatorSlot?)
	local myPlot = plotIndexByPlayer[player]
	local profile = profiles[player]
	-- 100% owner-locked: zero cross-plot interaction & never while InRun!
	if not myPlot or not profile then
		return nil, nil
	end
	if plotIndexArg ~= myPlot then
		refuseIncubator(
			player,
			string.format("That is not your incubator. Yours are on Plot #%d!", myPlot)
		)
		return nil, nil
	end
	if player:GetAttribute("InRunZone") == true then
		refuseIncubator(player, "Finish your run before you use your incubators!")
		return nil, nil
	end
	local inc = profile.Incubators[slotIndex]
	if not inc then
		return nil, nil
	end
	if slotIndex > getUnlockedIncubatorCount(profile) then
		refuseIncubator(player, string.format("Incubator #%d is still locked!", slotIndex))
		return nil, nil
	end
	return profile, inc
end

local function hatchEgg(player: Player, profile: PupupomppuProfile, inc: IncubatorSlot): boolean
	local hatchedRarity = inc.Rarity
	local eggDef = if hatchedRarity then EggConfig.GetByRarity(hatchedRarity) else nil
	if not hatchedRarity or not eggDef then
		return refuseIncubator(player, "This incubator is empty. Place an egg first!")
	end
	local now = os.time()
	if now < inc.FinishesAt then
		return refuseIncubator(
			player,
			string.format("Not ready yet! %s left.", formatSeconds(inc.FinishesAt - now))
		)
	end
	-- Checked before anything is rolled: the egg stays closed in its slot until there is room for the pet
	if #profile.Pets >= GameConfig.MaxPetInventory then
		return refuseIncubator(
			player,
			string.format(
				"PET BAG FULL (%d/%d)! Your egg is safe. Fuse, feed or breed pets to make room.",
				#profile.Pets,
				GameConfig.MaxPetInventory
			)
		)
	end

	local idxBonuses = getIndexBonuses(profile)
	local tBonuses = getEquippedTraitBonuses(profile)
	local elixirUntil = player:GetAttribute("LuckElixirUntil")
	local elixirBonus = if typeof(elixirUntil) == "number" and elixirUntil > now then 0.35 else 0
	local totalLuck = 1.0 + idxBonuses.LuckBonus + tBonuses.LuckyAuraBonus + elixirBonus

	local breeder = getMasteryBonusesSafe(player, "GetBreederBonuses")
	local masteryHeavy = if breeder and typeof(breeder.HeavyWeightBonus) == "number"
		then breeder.HeavyWeightBonus
		else 0
	local totalHeavyBonus = tBonuses.HeavyWeightBonus + masteryHeavy
	local streakLuck = inc.StreakWeightMutationMult or 1

	local rollCtx: PetMutationConfig.HeistRollContext = {
		FromHeist = inc.FromHeist == true,
		GateTier = inc.GateTier,
		RemainingShields = inc.RemainingShields,
		BiomeName = inc.BiomeName,
		-- The event of the run counts, not the one at hatch time. Eggs from before M18 have no gate and keep the old rule.
		ActiveEventId = inc.ActiveEventId
			or (if inc.GateTier == nil then getLiveEventId() else nil),
		LuckMultiplier = totalLuck * (inc.EndlessHugeSecretMult or 1),
		MutationLuckMultiplier = streakLuck,
		HeavyWeightBonus = totalHeavyBonus,
		Rarity = hatchedRarity,
	}

	local weightKg, weightTier = PetMutationConfig.RollWeight(
		rng,
		totalHeavyBonus,
		streakLuck * (inc.EndlessWeightMult or 1)
	)
	local mutDef = PetMutationConfig.RollMutation(rng, rollCtx)
	local isHuge, isSecret, secretName, specialChance =
		PetMutationConfig.RollHugeAndSecret(rng, rollCtx)

	local basePetName = EggConfig.PickPetName(hatchedRarity, rng)
	local tierPrefix = cleanPetName(inc.TierPrefix or "")
	if #tierPrefix > 0 then
		tierPrefix ..= " "
	end
	local petName = if isSecret and secretName
		then secretName
		elseif isHuge then "HUGE " .. tierPrefix .. basePetName
		else tierPrefix .. basePetName

	local gateMult = if typeof(inc.GateMultiplier) == "number" and inc.GateMultiplier > 0
		then inc.GateMultiplier
		else 1.0
	local mutMult = if mutDef then mutDef.CashMultiplier else 1.0
	-- A SECRET pet earns by the pet that was rolled under it, but only the SECRET is shown and collected
	local petCashMult = EggConfig.GetPetCashMultiplier(basePetName)
	local secretMult = if isSecret then PetMutationConfig.SecretIncomeMultiplier else 1.0
	local finalCashPerSec = math.max(
		1,
		math.floor(
			eggDef.BaseCashPerSec
					* petCashMult
					* gateMult
					* weightTier.CashMultiplier
					* mutMult
					* secretMult
				+ 0.5
		)
	)

	local pet: HatchedPetRecord = {
		Uid = PlotAndEconomyService.NewPetUid(player),
		Name = petName,
		Rarity = hatchedRarity,
		CashPerSec = finalCashPerSec,
		GateMultiplier = inc.GateMultiplier,
		FuseTier = 0,
		WeightKg = weightKg,
		Mutation = if mutDef then mutDef.Id else nil,
		IsHuge = isHuge,
		IsSecret = isSecret,
		Trait = nil,
		Locked = isHuge or isSecret or weightTier.AnnounceServer,
	}
	local isNew = PlotAndEconomyService.AddPet(player, pet)
	local baseChance = EggConfig.GetPetChance(basePetName)
	clearIncubator(inc)
	lastHatches[player] = { SlotIndex = inc.SlotIndex, At = os.clock() }
	refreshPlot(player)

	emitGameEvent("PetHatched", player, pet)
	announceRareHatch(player, pet, weightTier, mutDef)
	PlotAndEconomyService.FireEggHatched(player, pet, {
		Source = "Incubator",
		IsNew = isNew,
		EggId = hatchedRarity,
		SlotIndex = inc.SlotIndex,
		Chance = if isSecret
			then specialChance
			elseif baseChance then baseChance * (specialChance or 1)
			else nil,
	})
	return true
end

-- Without `requested` the highest rarity in the bag is taken
local function placeEgg(
	player: Player,
	profile: PupupomppuProfile,
	inc: IncubatorSlot,
	requested: EggRarity?
): boolean
	local rarity = requested
	if not rarity then
		for i = #EggConfig.Order, 1, -1 do
			if (profile.EggInventory[EggConfig.Order[i]] or 0) > 0 then
				rarity = EggConfig.Order[i]
				break
			end
		end
	end
	local eggDef = if rarity then EggConfig.GetByRarity(rarity) else nil
	if not rarity or not eggDef then
		return refuseIncubator(player, "No eggs in your bag! Jump into space to steal one.")
	end
	if (profile.EggInventory[rarity] or 0) <= 0 then
		return refuseIncubator(player, string.format("You have no %s Egg in your bag!", rarity))
	end

	startIncubator(player, profile, inc, eggDef, takeEggFromBag(profile, rarity))
	refreshPlot(player)
	return true
end

-- Opens a finished egg. Never places one.
function PlotAndEconomyService.ClaimIncubator(player: Player, slotIndex: number): boolean
	if not isActionAllowed(player) then
		return false
	end
	local profile, inc = openIncubator(player, plotIndexByPlayer[player] or 0, slotIndex)
	if not profile or not inc then
		return false
	end
	return hatchEgg(player, profile, inc)
end

-- Puts an egg from the bag into an empty incubator. Never opens one.
function PlotAndEconomyService.PlaceEgg(
	player: Player,
	slotIndex: number,
	rarity: EggRarity?
): boolean
	if not isActionAllowed(player) then
		return false
	end
	local profile, inc = openIncubator(player, plotIndexByPlayer[player] or 0, slotIndex)
	if not profile or not inc then
		return false
	end
	if inc.Rarity ~= nil then
		return refuseIncubator(player, "There is already an egg in this incubator!")
	end
	return placeEgg(player, profile, inc, rarity)
end

-- The one key of the plot prompt: opens the egg in the incubator, or places one when it is empty
function PlotAndEconomyService.InteractIncubator(
	player: Player,
	plotIndexArg: number,
	slotIndex: number,
	preferredRarity: EggRarity?
): boolean
	if not isActionAllowed(player) then
		return false
	end
	local profile, inc = openIncubator(player, plotIndexArg, slotIndex)
	if not profile or not inc then
		return false
	end
	if inc.Rarity ~= nil then
		return hatchEgg(player, profile, inc)
	end
	local hatch = lastHatches[player]
	if
		hatch
		and hatch.SlotIndex == slotIndex
		and os.clock() - hatch.At < HATCH_PRESS_LOCK_SECONDS
	then
		return false
	end
	return placeEgg(player, profile, inc, preferredRarity)
end

local function handleBuyLegUpgrade(player: Player, legId: unknown)
	if not isActionAllowed(player) or typeof(legId) ~= "string" then
		return
	end
	local def = LegUpgradeConfig.GetById(legId)
	local profile = profiles[player]
	if not def or not profile then
		return
	end
	if profile.OwnedLegs[def.Id] then
		profile.EquippedLegs = def.Id
		dirtyPlayers[player] = true
		syncPlayerProfile(player)
		return
	end
	if profile.Cash < def.Cost then
		return
	end

	profile.Cash -= def.Cost
	profile.OwnedLegs[def.Id] = true
	profile.EquippedLegs = def.Id
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
end

local function handleEquipLegUpgrade(player: Player, legId: unknown)
	if not isActionAllowed(player) or typeof(legId) ~= "string" then
		return
	end
	local profile = profiles[player]
	if not profile or not profile.OwnedLegs[legId] then
		return
	end
	profile.EquippedLegs = legId
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
end

local function handleBuyGear(player: Player, payload: unknown)
	if not isActionAllowed(player) or typeof(payload) ~= "table" then
		return
	end
	local profile = profiles[player]
	if not profile then
		return
	end
	local data = payload :: { [string]: unknown }
	local kind = data.Kind
	local itemId = data.ItemId
	if typeof(kind) ~= "string" or typeof(itemId) ~= "string" then
		return
	end

	if kind == "Tool" then
		local toolDef = ToolConfig.GetTool(itemId)
		if not toolDef or profile.OwnedTools[toolDef.Id] or profile.Cash < toolDef.Cost then
			return
		end
		profile.Cash -= toolDef.Cost
		profile.OwnedTools[toolDef.Id] = true
		dirtyPlayers[player] = true
		syncPlayerProfile(player)
	elseif kind == "Trail" then
		local trailDef = ToolConfig.GetTrail(itemId)
		if not trailDef then
			return
		end
		if profile.OwnedTrails[trailDef.Id] then
			profile.EquippedTrail = trailDef.Id
			dirtyPlayers[player] = true
			syncPlayerProfile(player)
			return
		end
		if profile.Cash < trailDef.Cost then
			return
		end
		profile.Cash -= trailDef.Cost
		profile.OwnedTrails[trailDef.Id] = true
		profile.EquippedTrail = trailDef.Id
		dirtyPlayers[player] = true
		syncPlayerProfile(player)
	end
end

local function handleEquipTrail(player: Player, trailId: unknown)
	if not isActionAllowed(player) or typeof(trailId) ~= "string" then
		return
	end
	local profile = profiles[player]
	if not profile or not profile.OwnedTrails[trailId] then
		return
	end
	profile.EquippedTrail = trailId :: TrailId
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
end

local function handleBuyEgg(player: Player, rarity: unknown)
	if not isActionAllowed(player) or not EggConfig.IsValidRarity(rarity) then
		return
	end
	local profile = profiles[player]
	local eggDef = EggConfig.GetByRarity(rarity :: string)
	if not profile or not eggDef or typeof(eggDef.ShopPrice) ~= "number" then
		return
	end
	-- [DEV 2] M12-02 Shop Lock: Epic..Cosmic eggs are SKY HEIST ONLY!
	if not EggConfig.IsShopPurchasable(eggDef.Rarity) then
		warn(
			string.format(
				"[PlotAndEconomyService] Blocked locked egg shop purchase attempt by %s (%s)",
				player.Name,
				eggDef.Rarity
			)
		)
		return
	end
	local cost = math.max(1, math.floor(eggDef.ShopPrice))
	if profile.Cash < cost then
		return
	end
	profile.Cash -= cost
	PlotAndEconomyService.AddEggToInventory(player, eggDef.Rarity, 1)
end

local function handleBuyDance(player: Player, danceId: unknown)
	if not isActionAllowed(player) or typeof(danceId) ~= "string" then
		return
	end
	local def = DanceConfig.GetById(danceId)
	local profile = profiles[player]
	if not def or not profile then
		return
	end
	if profile.OwnedDances[def.Id] then
		profile.EquippedDance = def.Id
		dirtyPlayers[player] = true
		syncPlayerProfile(player)
		return
	end
	if profile.Cash < def.Cost then
		return
	end
	profile.Cash -= def.Cost
	profile.OwnedDances[def.Id] = true
	profile.EquippedDance = def.Id
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
end

local function handleEquipDance(player: Player, danceId: unknown)
	if not isActionAllowed(player) or typeof(danceId) ~= "string" then
		return
	end
	local profile = profiles[player]
	if not profile or not profile.OwnedDances[danceId] then
		return
	end
	profile.EquippedDance = danceId
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
end

local function bindPlotPrompts()
	for i = 1, GameConfig.PlotCount do
		local plotModel = getPlotModel(i)
		if not plotModel then
			continue
		end

		local collector = plotModel:FindFirstChild("CashCollector")
		local chest = if collector then collector:FindFirstChild("ChestBody") else nil
		local collectPrompt = if chest then chest:FindFirstChild("CollectCashPrompt") else nil
		if collectPrompt and collectPrompt:IsA("ProximityPrompt") then
			globalJanitor:Add(collectPrompt.Triggered:Connect(function(player: Player)
				PlotAndEconomyService.CollectPlotCash(player, i)
			end))
		end

		for slot = 1, GameConfig.MaxIncubatorsPerPlot do
			local incModel = plotModel:FindFirstChild("EggIncubator_" .. tostring(slot))
			local ped = if incModel then incModel:FindFirstChild("Pedestal") else nil
			local incPrompt = if ped then ped:FindFirstChild("IncubatorPrompt") else nil
			if incPrompt and incPrompt:IsA("ProximityPrompt") then
				globalJanitor:Add(incPrompt.Triggered:Connect(function(player: Player)
					PlotAndEconomyService.InteractIncubator(player, i, slot, nil)
				end))
			end
		end
	end
end

function PlotAndEconomyService.Init()
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok and store then
		profileStore = store
	else
		useMemoryFallback = true
	end

	profileSyncRemote = Remotes.GetEvent(Remotes.EventNames.ProfileSync)
	plotsSyncRemote = Remotes.GetEvent(Remotes.EventNames.PlotsSync)
	eggHatchedRemote = Remotes.GetEvent(Remotes.EventNames.EggHatched)
	heistAlertRemote = Remotes.GetEvent(Remotes.EventNames.HeistAlert)
	indexMilestoneResultRemote = Remotes.GetEvent(Remotes.EventNames.IndexMilestoneResult)
	progressionNoticeRemote = Remotes.GetEvent(Remotes.EventNames.ProgressionNotice)

	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.BuyIncubatorSlot).OnServerEvent
			:Connect(function(player: Player, slotIndex: unknown)
				PlotAndEconomyService.TryBuyIncubatorSlot(player, slotIndex)
			end)
	)

	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestCollectCash).OnServerEvent
			:Connect(function(player: Player)
				PlotAndEconomyService.CollectPlotCash(player, nil)
			end)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestPlaceEggInIncubator).OnServerEvent
			:Connect(function(player: Player, payload: unknown)
				if typeof(payload) ~= "table" then
					return
				end
				local d = payload :: { [string]: unknown }
				local slot = d.SlotIndex
				local rarity = d.Rarity
				if typeof(slot) ~= "number" then
					return
				end
				local chosen: EggRarity? = if EggConfig.IsValidRarity(rarity)
					then rarity :: EggRarity
					else nil
				PlotAndEconomyService.PlaceEgg(player, math.floor(slot), chosen)
			end)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestClaimIncubator).OnServerEvent
			:Connect(function(player: Player, slotIndex: unknown)
				if typeof(slotIndex) == "number" then
					PlotAndEconomyService.ClaimIncubator(player, math.floor(slotIndex))
				end
			end)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestBuyLegUpgrade).OnServerEvent
			:Connect(handleBuyLegUpgrade)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestEquipLegUpgrade).OnServerEvent
			:Connect(handleEquipLegUpgrade)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestBuyGear).OnServerEvent:Connect(handleBuyGear)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestBuyEgg).OnServerEvent:Connect(handleBuyEgg)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestEquipTrail).OnServerEvent
			:Connect(handleEquipTrail)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestBuyDance).OnServerEvent:Connect(handleBuyDance)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestEquipDance).OnServerEvent
			:Connect(handleEquipDance)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestUpgradeDancePad).OnServerEvent
			:Connect(function(player: Player)
				PlotAndEconomyService.TryUpgradeDancePad(player)
			end)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestToggleEquipPet).OnServerEvent
			:Connect(function(player: Player, petUid: unknown)
				if typeof(petUid) == "string" then
					PlotAndEconomyService.ToggleEquipPet(player, petUid)
				end
			end)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestEquipBestPets).OnServerEvent
			:Connect(function(player: Player)
				PlotAndEconomyService.EquipBestPets(player)
			end)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestUpgradePetSlots).OnServerEvent
			:Connect(function(player: Player)
				PlotAndEconomyService.TryUpgradePetSlots(player)
			end)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestTogglePetLock).OnServerEvent
			:Connect(function(player: Player, petUid: unknown)
				if typeof(petUid) == "string" then
					PlotAndEconomyService.TogglePetLock(player, petUid)
				end
			end)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestClaimIndexMilestone).OnServerEvent
			:Connect(function(player: Player, milestoneId: unknown)
				if typeof(milestoneId) == "string" then
					PlotAndEconomyService.ClaimIndexMilestone(player, milestoneId)
				end
			end)
	)

	local initFn = Remotes.GetFunction(Remotes.FunctionNames.RequestInitialState)
	initFn.OnServerInvoke = function(player: Player)
		return {
			Profile = profiles[player],
			PlotIndex = plotIndexByPlayer[player],
			Plots = buildPlotSummaries(),
			OwnedGamepasses = GamepassService.GetOwnedMap(player),
		}
	end
end

function PlotAndEconomyService.Start()
	bindPlotPrompts()

	-- Immediately refresh economy & visuals whenever a player unlocks a Gamepass mid-session
	GamepassService.OnPassUnlocked(function(player: Player, passId: string, isNew: boolean)
		local profile = profiles[player]
		if not profile then
			return
		end
		if passId == "InstantHatch" then
			if profile.StoredCollectorCash > 0 then
				profile.Cash += profile.StoredCollectorCash
				profile.StoredCollectorCash = 0
			end
			applyFastHatchPass(player, profile)
		elseif passId == "ExtraPetSlots" and isNew then
			-- Only a purchase fills the new slots. On a join the player's own team comes back as it was, open slots too.
			fillOpenPetSlots(profile, getEffectiveMaxPetSlots(player, profile))
		end
		refreshPlot(player)
	end)
	GamepassService.OnPassesChecked(function(player: Player)
		if trimEquippedPets(player) then
			refreshPlot(player)
		else
			syncPlayerProfile(player) -- the number of slots can change without a change of the team
		end
	end)

	-- Passive pet income loop (1 Hz, respects 8-minute storage cap + 2x Heat + Gamepass Multipliers)
	local accum = 0
	local autosaveAccum = 0
	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		autosaveAccum += dt

		if accum >= PASSIVE_TICK_SECONDS then
			local elapsed = accum
			accum = 0
			local now = os.time()

			for player, profile in profiles do
				local baseRate = computeBaseCashPerSec(profile)
				if baseRate > 0 then
					local mult = getHeatMultiplier(profile, now) * getServerCashBoostMultiplier(now)
					local gpMult = GamepassService.GetCashMultiplier(player)
					local earned = math.floor(baseRate * mult * gpMult * elapsed + 0.5)
					if GamepassService.HasAutoCollect(player) then
						local totalAdd = earned + profile.StoredCollectorCash
						if totalAdd > 0 then
							profile.Cash += totalAdd
							profile.StoredCollectorCash = 0
							dirtyPlayers[player] = true
							syncPlayerProfile(player)
						end
					else
						local cap = computeStorageCap(profile)
						if profile.StoredCollectorCash < cap and earned > 0 then
							profile.StoredCollectorCash =
								math.min(cap, profile.StoredCollectorCash + earned)
							dirtyPlayers[player] = true
						end
						-- MagnetCash trait: auto-collect when player walks near their CashCollector!
						if
							profile.StoredCollectorCash > 0
							and player:GetAttribute("InRunZone") ~= true
							and getEquippedTraitBonuses(profile).MagnetCashCount > 0
						then
							local pIdx = plotIndexByPlayer[player]
							local pModel = if pIdx then getPlotModel(pIdx) else nil
							local col = if pModel
								then pModel:FindFirstChild("CashCollector")
								else nil
							local ch = if col then col:FindFirstChild("ChestBody") else nil
							local hrp = if player.Character
								then player.Character:FindFirstChild("HumanoidRootPart")
								else nil
							if
								ch
								and ch:IsA("BasePart")
								and hrp
								and hrp:IsA("BasePart")
								and (hrp.Position - ch.Position).Magnitude <= 28
							then
								profile.Cash += profile.StoredCollectorCash
								profile.StoredCollectorCash = 0
								dirtyPlayers[player] = true
								syncPlayerProfile(player)
							end
						end
					end
				end

				local plotIdx = plotIndexByPlayer[player]
				if plotIdx then
					updatePlotWorldVisuals(plotIdx)
				end
			end
		end

		if autosaveAccum >= AUTOSAVE_INTERVAL_SECONDS then
			autosaveAccum = 0
			for player, isDirty in dirtyPlayers do
				if isDirty and profiles[player] and not loadFailedPlayers[player] then
					local profile = profiles[player]
					dirtyPlayers[player] = nil
					task.spawn(function()
						local saved = saveProfileAsync(player.UserId, profile)
						if not saved and profiles[player] == profile then
							dirtyPlayers[player] = true
						end
					end)
				end
			end
		end
	end))
end

function PlotAndEconomyService.OnPlayerAdded(player: Player)
	local pJan = Janitor.new()
	playerJanitors[player] = pJan

	local profile, loadFailed = loadProfileAsync(player.UserId)
	if player.Parent ~= Players then
		pJan:Destroy()
		playerJanitors[player] = nil
		return
	end

	profiles[player] = profile
	savedPassSlots[player] = math.max(0, #profile.EquippedPetUids - getOwnPetSlots(profile))
	if loadFailed then
		loadFailedPlayers[player] = true
		tellSaveNotLoaded(player)
	end
	local plotIdx = allocatePlotAtomic(player)

	-- Teleport character cleanly to their Safe Home Plot SpawnPad on every respawn
	local function onCharacterAdded(character: Model)
		local spawnCf = PlotAndEconomyService.GetPlotSpawnCFrame(player)
		if spawnCf then
			task.defer(function()
				if character.Parent then
					character:PivotTo(spawnCf)
				end
			end)
		end
	end

	pJan:Add(player.CharacterAdded:Connect(onCharacterAdded))
	if player.Character then
		onCharacterAdded(player.Character)
	end

	if plotIdx then
		updatePlotWorldVisuals(plotIdx)
	end
	player:SetAttribute("JumpPower", profile.JumpPower)
	player:SetAttribute("BestAltitude", profile.BestAltitude)
	applyFastHatchPass(player, profile) -- the pass may have been confirmed before the save was loaded
	trimEquippedPets(player)
	player:SetAttribute("BestRunDistance", profile.BestRunDistance)
	syncPlayerProfile(player)
	broadcastPlots()
end

function PlotAndEconomyService.GetJumpPower(player: Player): number
	local profile = profiles[player]
	if profile then
		return profile.JumpPower
	end
	return SkyBiomeConfig.StartingJumpPower
end

function PlotAndEconomyService.GetDancePadLevel(player: Player): number
	local profile = profiles[player]
	if profile then
		return profile.DancePadLevel
	end
	return 1
end

function PlotAndEconomyService.TryUpgradeDancePad(player: Player): boolean
	if not isActionAllowed(player) then
		return false
	end
	local profile = profiles[player]
	if not profile then
		return false
	end
	local nextDef = SkyBiomeConfig.GetNextDancePadUpgrade(profile.DancePadLevel)
	if not nextDef then
		return false
	end
	if profile.Cash < nextDef.Cost then
		return false
	end

	profile.Cash -= nextDef.Cost
	profile.DancePadLevel = nextDef.Level
	dirtyPlayers[player] = true
	player:SetAttribute("DancePadLevel", profile.DancePadLevel)
	syncPlayerProfile(player)
	local plotIdx = plotIndexByPlayer[player]
	if plotIdx then
		updatePlotWorldVisuals(plotIdx)
	end
	return true
end

-- `slotIndex` must be the next locked slot, so a double click can never buy two
function PlotAndEconomyService.TryBuyIncubatorSlot(player: Player, slotIndex: unknown): boolean
	if not isActionAllowed(player) then
		return false
	end
	local profile = profiles[player]
	if not profile or slotIndex ~= getUnlockedIncubatorCount(profile) + 1 then
		return false
	end
	local slot = slotIndex :: number
	local cost = GameConfig.IncubatorSlotCosts[slot]
	if not cost then
		return false
	end

	local canAfford = profile.Cash >= cost
	if canAfford then
		profile.Cash -= cost
		profile.UnlockedIncubators = slot
		PlotAndEconomyService.SyncProfileNow(player)
	end
	if progressionNoticeRemote and player.Parent == Players then
		progressionNoticeRemote:FireClient(player, {
			Kind = "IncubatorSlot",
			Success = canAfford,
			Message = if canAfford
				then string.format("INCUBATOR #%d UNLOCKED!", slot)
				else string.format(
					"You need %s Cash for Incubator #%d!",
					PetMutationConfig.FormatCash(cost),
					slot
				),
		})
	end
	return canAfford
end

function PlotAndEconomyService.ToggleEquipPet(player: Player, petUid: string): boolean
	if not isActionAllowed(player) or typeof(petUid) ~= "string" or #petUid == 0 then
		return false
	end
	local profile = profiles[player]
	if not profile then
		return false
	end

	-- Verify player owns this pet UID
	local ownsPet = false
	for _, pet in profile.Pets do
		if pet.Uid == petUid then
			ownsPet = true
			break
		end
	end
	if not ownsPet then
		return false
	end

	local existingIdx = table.find(profile.EquippedPetUids, petUid)
	if existingIdx then
		table.remove(profile.EquippedPetUids, existingIdx)
	else
		if #profile.EquippedPetUids >= getEffectiveMaxPetSlots(player, profile) then
			return false
		end
		table.insert(profile.EquippedPetUids, petUid)
	end

	dirtyPlayers[player] = true
	syncPlayerProfile(player)
	local plotIdx = plotIndexByPlayer[player]
	if plotIdx then
		updatePlotWorldVisuals(plotIdx)
	end
	broadcastPlots()
	return true
end

-- Replaces the team the player picked, so only the player's own button may call this
function PlotAndEconomyService.EquipBestPets(player: Player): boolean
	if not isActionAllowed(player) then
		return false
	end
	local profile = profiles[player]
	if not profile then
		return false
	end
	table.clear(profile.EquippedPetUids)
	fillOpenPetSlots(profile, getEffectiveMaxPetSlots(player, profile))
	refreshPlot(player)
	return true
end

function PlotAndEconomyService.TryUpgradePetSlots(player: Player): boolean
	if not isActionAllowed(player) then
		return false
	end
	local profile = profiles[player]
	if not profile or profile.MaxEquippedPets >= GameConfig.MaxPetEquipSlots then
		return false
	end

	local nextSlot = profile.MaxEquippedPets + 1
	local cost = GameConfig.PetSlotUpgradeCosts[nextSlot]
	if typeof(cost) ~= "number" or profile.Cash < cost then
		return false
	end

	profile.Cash -= cost
	profile.MaxEquippedPets = nextSlot

	-- Auto-equip highest earning unequipped pet into the newly unlocked slot!
	fillOpenPetSlots(
		profile,
		math.min(#profile.EquippedPetUids + 1, getEffectiveMaxPetSlots(player, profile))
	)
	refreshPlot(player)
	return true
end

function PlotAndEconomyService.AddCash(player: Player, amount: number): number
	local profile = profiles[player]
	if not profile or typeof(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return if profile then profile.Cash else 0
	end
	profile.Cash += math.floor(amount + 0.5)
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
	return profile.Cash
end

function PlotAndEconomyService.SpendCash(player: Player, amount: number): boolean
	local profile = profiles[player]
	if not profile or typeof(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return false
	end
	local cost = math.floor(amount + 0.5)
	if profile.Cash < cost then
		return false
	end
	profile.Cash -= cost
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
	return true
end

function PlotAndEconomyService.AddEggToInventory(
	player: Player,
	rarity: EggRarity,
	count: number?
): boolean
	local profile = profiles[player]
	local eggDef = EggConfig.GetByRarity(rarity)
	if not profile or not eggDef then
		return false
	end
	local qty = math.max(1, math.floor(count or 1))
	profile.DiscoveredRarities[rarity] = true

	-- Auto-place into an open incubator if available, remainder goes to EggInventory
	local remaining = qty
	for slot = 1, getUnlockedIncubatorCount(profile) do
		if remaining <= 0 then
			break
		end
		local inc = profile.Incubators[slot]
		if inc and inc.Rarity == nil then
			startIncubator(player, profile, inc, eggDef, nil)
			remaining -= 1
		end
	end
	if remaining > 0 then
		profile.EggInventory[rarity] = (profile.EggInventory[rarity] or 0) + remaining
	end

	dirtyPlayers[player] = true
	syncPlayerProfile(player)
	local plotIdx = plotIndexByPlayer[player]
	if plotIdx then
		updatePlotWorldVisuals(plotIdx)
	end
	broadcastPlots()
	return true
end

function PlotAndEconomyService.AddJumpPower(player: Player, amount: number): number
	local profile = profiles[player]
	if not profile or typeof(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return if profile then profile.JumpPower else SkyBiomeConfig.StartingJumpPower
	end
	local espressoUntil = player:GetAttribute("LaunchEspressoUntil")
	local mult = if typeof(espressoUntil) == "number" and espressoUntil > os.time()
		then 2.0
		else 1.0
	local gain = math.max(1, math.floor(amount * mult + 0.5))
	profile.JumpPower = math.clamp(
		profile.JumpPower + gain,
		SkyBiomeConfig.StartingJumpPower,
		SkyBiomeConfig.MaxJumpPower
	)
	dirtyPlayers[player] = true
	player:SetAttribute("JumpPower", profile.JumpPower)
	syncPlayerProfile(player)
	return profile.JumpPower
end

function PlotAndEconomyService.TogglePetLock(player: Player, petUid: string): boolean
	if not isActionAllowed(player) or typeof(petUid) ~= "string" or #petUid == 0 then
		return false
	end
	local profile = profiles[player]
	if not profile then
		return false
	end
	for _, pet in profile.Pets do
		if pet.Uid == petUid then
			pet.Locked = not (pet.Locked == true)
			dirtyPlayers[player] = true
			syncPlayerProfile(player)
			return true
		end
	end
	return false
end

function PlotAndEconomyService.ClaimIndexMilestone(player: Player, milestoneId: string): boolean
	if not isActionAllowed(player) then
		return false
	end
	local profile = profiles[player]
	local def = EggConfig.GetIndexMilestoneById(milestoneId)
	if not profile or not def then
		return false
	end
	if not profile.ClaimedIndexMilestones then
		profile.ClaimedIndexMilestones = {}
	end
	local claimed = profile.ClaimedIndexMilestones :: { [string]: boolean }
	if claimed[def.Id] == true then
		return false
	end
	local discovered = getDiscoveredIndexCount(profile)
	if discovered < def.RequiredCount then
		if indexMilestoneResultRemote and player.Parent == Players then
			indexMilestoneResultRemote:FireClient(player, {
				Success = false,
				MilestoneId = def.Id,
				Message = string.format(
					"Discover %d/%d unique pets first!",
					discovered,
					def.RequiredCount
				),
			})
		end
		return false
	end

	claimed[def.Id] = true
	if def.ExtraPetSlots > 0 then
		fillOpenPetSlots(profile, getEffectiveMaxPetSlots(player, profile))
	end
	refreshPlot(player)

	if indexMilestoneResultRemote and player.Parent == Players then
		indexMilestoneResultRemote:FireClient(player, {
			Success = true,
			MilestoneId = def.Id,
			Message = "CLAIMED! " .. def.RewardSummary,
		})
	end
	if def.PermanentDoubleHeat then
		PlotAndEconomyService.BroadcastServerBanner(
			string.format(
				"👑 %s COMPLETED THE FULL PET INDEX & UNLOCKED THE GOLDEN PATRIK CROWN!",
				player.DisplayName
			),
			Color3.fromRGB(255, 212, 54)
		)
	end
	return true
end

function PlotAndEconomyService.GrantTrail(player: Player, trailId: string): boolean
	local profile = profiles[player]
	local tDef = ToolConfig.GetTrail(trailId)
	if not profile or not tDef then
		return false
	end
	profile.OwnedTrails[tDef.Id] = true
	profile.EquippedTrail = tDef.Id
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
	return true
end

function PlotAndEconomyService.GrantRestockConsumable(
	player: Player,
	consumableKind: string
): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	local now = os.time()
	if consumableKind == "StickyCabbage" then
		profile.OwnedTools["StickyCabbage"] = true
		profile.Cash += 250
		dirtyPlayers[player] = true
		syncPlayerProfile(player)
		return true
	elseif consumableKind == "LuckElixir" then
		local cur = player:GetAttribute("LuckElixirUntil")
		local baseTs = if typeof(cur) == "number" and cur > now then cur else now
		player:SetAttribute("LuckElixirUntil", baseTs + 300)
		return true
	elseif consumableKind == "ExtraShield" then
		local cur = player:GetAttribute("BonusHeistShields")
		local nextVal = math.min(2, (if typeof(cur) == "number" then cur else 0) + 1)
		player:SetAttribute("BonusHeistShields", nextVal)
		return true
	elseif consumableKind == "LaunchEspresso" then
		local cur = player:GetAttribute("LaunchEspressoUntil")
		local baseTs = if typeof(cur) == "number" and cur > now then cur else now
		player:SetAttribute("LaunchEspressoUntil", baseTs + 300)
		return true
	end
	return false
end

function PlotAndEconomyService.BroadcastServerBanner(message: string, color: Color3?)
	if heistAlertRemote then
		heistAlertRemote:FireAllClients({
			Text = message,
			Message = message,
			AccentColor = color or Color3.fromRGB(255, 212, 54),
		})
	end
end

function PlotAndEconomyService.SyncProfileNow(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	dirtyPlayers[player] = true
	player:SetAttribute("JumpPower", profile.JumpPower)
	player:SetAttribute("BestAltitude", profile.BestAltitude)
	syncPlayerProfile(player)
	local plotIdx = plotIndexByPlayer[player]
	if plotIdx then
		updatePlotWorldVisuals(plotIdx)
	end
	broadcastPlots()
end

-- Small XP gains are frequent, so they update attributes only and skip the full profile sync
function PlotAndEconomyService.SyncLevelProgress(player: Player)
	local profile = profiles[player]
	if profile then
		dirtyPlayers[player] = true
		syncLevelAttributes(player, profile)
	end
end

-- Turns any saved table (old or broken) into a valid profile. Exposed so migrations can be tested.
function PlotAndEconomyService.ReconcileProfile(raw: unknown): PupupomppuProfile
	return reconcileProfile(raw)
end

-- [DEV 3] Alias for granting pets/rewards directly into profile and refreshing visuals/sync
function PlotAndEconomyService.CommitProfile(player: Player)
	PlotAndEconomyService.SyncProfileNow(player)
end

-- The profile on screen is then only a stand-in that is never saved
function PlotAndEconomyService.DidLoadFail(player: Player): boolean
	return loadFailedPlayers[player] == true
end

-- [DEV 3] Synchronous UpdateAsync save for ProcessReceipt atomicity (respects loadFailed guard!)
function PlotAndEconomyService.SaveProfileNow(player: Player): boolean
	local profile = profiles[player]
	if not profile or loadFailedPlayers[player] then
		return false
	end
	local saved = saveProfileAsync(player.UserId, profile)
	if saved then
		dirtyPlayers[player] = nil
	end
	return saved
end

function PlotAndEconomyService.GetDiscoveredIndexCount(player: Player): number
	local profile = profiles[player]
	return if profile then getDiscoveredIndexCount(profile) else 0
end

function PlotAndEconomyService.GetEffectivePetRateForProfile(
	profile: PupupomppuProfile,
	pet: HatchedPetRecord
): number
	return getEffectivePetRate(pet, getBestNormalPetRate(profile))
end

function PlotAndEconomyService.AddKapustochka(
	player: Player,
	isGolden: boolean,
	amount: number?
): number
	local profile = profiles[player]
	local add = math.max(1, math.floor(amount or 1))
	if not profile then
		return 0
	end
	if isGolden then
		profile.KapustochkaGolden = (profile.KapustochkaGolden or 0) + add
		player:SetAttribute("KapustochkaGolden", profile.KapustochkaGolden)
		dirtyPlayers[player] = true
		return profile.KapustochkaGolden :: number
	end
	profile.KapustochkaNormal = (profile.KapustochkaNormal or 0) + add
	player:SetAttribute("KapustochkaNormal", profile.KapustochkaNormal)
	dirtyPlayers[player] = true
	return profile.KapustochkaNormal :: number
end

function PlotAndEconomyService.SpendKapustochka(
	player: Player,
	isGolden: boolean,
	amount: number
): boolean
	local profile = profiles[player]
	local qty = math.floor(amount)
	if not profile or qty <= 0 then
		return false
	end
	if isGolden then
		local cur = profile.KapustochkaGolden or 0
		if cur < qty then
			return false
		end
		profile.KapustochkaGolden = cur - qty
		player:SetAttribute("KapustochkaGolden", profile.KapustochkaGolden)
	else
		local cur = profile.KapustochkaNormal or 0
		if cur < qty then
			return false
		end
		profile.KapustochkaNormal = cur - qty
		player:SetAttribute("KapustochkaNormal", profile.KapustochkaNormal)
	end
	dirtyPlayers[player] = true
	return true
end

function PlotAndEconomyService.RecordBestAltitude(player: Player, altitudeY: number): number
	local profile = profiles[player]
	if not profile or typeof(altitudeY) ~= "number" or altitudeY ~= altitudeY then
		return if profile then profile.BestAltitude else 0
	end
	local rounded = math.max(0, math.floor(altitudeY + 0.5))
	if rounded > profile.BestAltitude then
		profile.BestAltitude = rounded
		dirtyPlayers[player] = true
		player:SetAttribute("BestAltitude", profile.BestAltitude)
		syncPlayerProfile(player)
	end
	return profile.BestAltitude
end

-- M20-03: the longest run with an egg, in studs from the start. Called while the run goes on, so it
-- does not send the whole profile; the client reads the attribute.
function PlotAndEconomyService.RecordBestRunDistance(player: Player, distance: number)
	local profile = profiles[player]
	if not profile or distance ~= distance then
		return
	end
	local rounded =
		math.clamp(math.floor(distance), 0, GameConfig.WorldCoordinates.TrackTotalLengthStuds)
	if rounded > (profile.BestRunDistance or 0) then
		profile.BestRunDistance = rounded
		dirtyPlayers[player] = true
		player:SetAttribute("BestRunDistance", rounded)
	end
end

function PlotAndEconomyService.OnPlayerRemoving(player: Player)
	local profile = profiles[player]
	if profile and not loadFailedPlayers[player] then
		saveProfileAsync(player.UserId, profile)
	end

	profiles[player] = nil
	dirtyPlayers[player] = nil
	loadFailedPlayers[player] = nil
	savedPassSlots[player] = nil
	actionCooldowns[player] = nil
	lastHatches[player] = nil

	local pJan = playerJanitors[player]
	if pJan then
		pJan:Destroy()
		playerJanitors[player] = nil
	end

	releasePlotAtomic(player)
	broadcastPlots()
end

function PlotAndEconomyService.OnShutdown()
	local saving = 0
	for player, profile in profiles do
		if not loadFailedPlayers[player] then
			saving += 1
			task.spawn(function()
				saveProfileAsync(player.UserId, profile)
				saving -= 1
			end)
		end
	end
	while saving > 0 do
		task.wait()
	end
	globalJanitor:Cleanup()
	for player, pJan in playerJanitors do
		pJan:Destroy()
		playerJanitors[player] = nil
	end
end

return table.freeze(PlotAndEconomyService)
