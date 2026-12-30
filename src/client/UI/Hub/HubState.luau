--!strict
-- M17-03: what the hub windows know about the player: the last profile, passes and daily data.
-- LobbyShopAndPlotUI feeds it from the server's remotes; windows read it and observe changes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local RebirthConfig = require(ConfigFolder:WaitForChild("RebirthConfig") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile
type HatchedPetRecord = PupupomppuTypes.HatchedPetRecord

export type Snapshot = { [string]: any }

local localPlayer = Players.LocalPlayer
local callbacks: { () -> () } = {}

local HubState = {
	Profile = nil :: PupupomppuProfile?,
	Passes = {} :: { [string]: boolean },
	Restock = nil :: Snapshot?,
	Daily = nil :: Snapshot?,
	Titles = nil :: Snapshot?,
}

function HubState.Observe(callback: () -> ())
	table.insert(callbacks, callback)
end

function HubState.Notify()
	for _, callback in callbacks do
		callback()
	end
end

function HubState.OwnsPass(passId: string): boolean
	return HubState.Passes[passId] == true or localPlayer:GetAttribute("GP_" .. passId) == true
end

function HubState.GetCash(): number
	local profile = HubState.Profile
	return if profile then profile.Cash else 0
end

function HubState.GetMaxPetSlots(profile: PupupomppuProfile): number
	local slots = profile.MaxEquippedPets or GameConfig.StartingPetEquipSlots
	if HubState.OwnsPass("ExtraPetSlots") then
		slots += 4
	end
	local claimed = profile.ClaimedIndexMilestones
	if claimed then
		for _, milestone in EggConfig.IndexMilestones do
			if claimed[milestone.Id] == true then
				slots += milestone.ExtraPetSlots
			end
		end
	end
	return slots
end

function HubState.GetCashMultiplier(): number
	local multiplier = 1
	if HubState.OwnsPass("VIP") then
		multiplier *= 1.5
	end
	if HubState.OwnsPass("DoubleCash") then
		multiplier *= 2
	end
	local serverCashUntil = Workspace:GetAttribute("ServerCashBoostUntil")
	if typeof(serverCashUntil) == "number" and serverCashUntil > HubState.GetServerTime() then
		multiplier *= 2
	end
	local profile = HubState.Profile
	if profile then
		multiplier *= RebirthConfig.GetCashMultiplier(profile.Rebirths or 0)
		local claimed = profile.ClaimedIndexMilestones
		if claimed then
			local bonus = 0
			for _, milestone in EggConfig.IndexMilestones do
				if claimed[milestone.Id] == true then
					bonus += milestone.CashMultiplierBonus
				end
			end
			multiplier *= 1 + bonus
		end
	end
	return multiplier
end

function HubState.CountDiscoveredPets(profile: PupupomppuProfile): number
	local attribute = localPlayer:GetAttribute("IndexDiscoveredCount")
	if typeof(attribute) == "number" and attribute >= 0 then
		return math.floor(attribute)
	end
	local count = 0
	for _, found in profile.DiscoveredPetNames or {} do
		if found == true then
			count += 1
		end
	end
	return math.min(EggConfig.TotalPetCount, count)
end

function HubState.GetEquippedLookup(profile: PupupomppuProfile): { [string]: boolean }
	local lookup: { [string]: boolean } = {}
	for _, uid in profile.EquippedPetUids or {} do
		lookup[uid] = true
	end
	return lookup
end

-- Huge pets always earn at least 1.5x the best normal pet in the bag
function HubState.GetBestNormalRate(profile: PupupomppuProfile): number
	local best = 0
	for _, pet in profile.Pets do
		if pet.IsHuge ~= true then
			best = math.max(best, pet.CashPerSec)
		end
	end
	return best
end

function HubState.GetPetRate(pet: HatchedPetRecord, bestNormalRate: number): number
	if pet.IsHuge ~= true or bestNormalRate <= 0 then
		return pet.CashPerSec
	end
	local mutation = PetMutationConfig.GetMutationMultiplier(pet.Mutation)
	return math.max(
		pet.CashPerSec,
		math.floor(bestNormalRate * PetMutationConfig.HugeDynamicMultiplier * mutation + 0.5)
	)
end

-- Cash per second from the equipped pets, and how many are equipped
function HubState.GetIncome(): (number, number)
	local profile = HubState.Profile
	if not profile then
		return 0, 0
	end
	local equipped = HubState.GetEquippedLookup(profile)
	local bestRate = HubState.GetBestNormalRate(profile)
	local total, count = 0, 0
	for _, pet in profile.Pets do
		if equipped[pet.Uid] then
			total += HubState.GetPetRate(pet, bestRate)
			count += 1
		end
	end
	return math.floor(total * HubState.GetCashMultiplier()), count
end

function HubState.GetServerTime(): number
	local ok, now = pcall(function()
		return Workspace:GetServerTimeNow()
	end)
	return if ok then now else os.time()
end

return HubState
