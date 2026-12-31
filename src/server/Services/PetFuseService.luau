--!strict
-- M11-07b: Server-Authoritative Pet Golden (2.5x) & Rainbow (5.0x) Fuse Machine Service (Order = 20).
-- Fuels pet-collection demand and egg hatching by letting players fuse:
--   - 5x Standard pets of the same rarity -> 1x GOLDEN pet (2.5x Cash/s!)
--   - 5x GOLDEN pets of the same rarity   -> 1x RAINBOW (Prismatic) pet (5.0x Cash/s!)
-- One fuse per second and player; equipped pets, the Active Buddy and locked pets are never used up.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local OverclockConfig = require(ConfigFolder:WaitForChild("OverclockConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type HatchedPetRecord = PupupomppuTypes.HatchedPetRecord
type EggRarity = PupupomppuTypes.EggRarity

local FUSE_REQUIRED_COUNT = 5
local GOLDEN_MULT = 2.5
local RAINBOW_MULT = 2.0 -- On top of Golden (2.5x * 2.0 = 5.0x base!)
local FUSE_COOLDOWN_SECONDS = 1

local globalJanitor = Janitor.new()
local lastFuseAt: { [Player]: number } = {}

local fuseResultRemote: RemoteEvent? = nil

local cachedEventBus: any = nil
local checkedEventBus = false

local function emitPetHatched(player: Player, petRec: HatchedPetRecord)
	if not checkedEventBus then
		checkedEventBus = true
		local mod = script.Parent:FindFirstChild("GameEventBus")
		if mod and mod:IsA("ModuleScript") then
			local ok, bus = pcall(require, mod)
			if ok and typeof(bus) == "table" then
				cachedEventBus = bus
			end
		end
	end
	if cachedEventBus and typeof(cachedEventBus.Fire) == "function" then
		pcall(cachedEventBus.Fire, "PetHatched", player, petRec)
	end
end

-- The part in front of the pet's own name, so "Prismatic Hare" counts as a standard pet
local function getNamePrefix(name: string): string
	return string.sub(name, 1, #name - #EggConfig.GetBasePetName(name))
end

local function isGoldenPet(name: string): boolean
	return string.sub(getNamePrefix(name), 1, 7) == "Golden "
end

local function isRainbowOrPrismatic(name: string): boolean
	local prefix = getNamePrefix(name)
	return string.sub(prefix, 1, 8) == "Rainbow " or string.sub(prefix, 1, 10) == "Prismatic "
end

-- Rainbow, Dark Matter and Cosmic Prismatic pets are worth more than anything this machine makes
local function isTooEvolvedToFuse(pet: HatchedPetRecord): boolean
	local tier = OverclockConfig.InferEvolutionTier(pet.EvolutionTier, pet.FuseTier, pet.Name)
	return OverclockConfig.GetEvolutionDef(tier).Index >= 2
end

local function sendResult(player: Player, ok: boolean, message: string, accent: Color3)
	if fuseResultRemote and player.Parent == Players then
		fuseResultRemote:FireClient(player, {
			Success = ok,
			Message = message,
			AccentColor = accent,
		})
	end
end

local function tryFuse(player: Player, targetTier: "Golden" | "Rainbow")
	local now = os.clock()
	if
		now - (lastFuseAt[player] or 0) < FUSE_COOLDOWN_SECONDS
		or player:GetAttribute("InRunZone") == true
	then
		return
	end
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return
	end
	lastFuseAt[player] = now
	local buddyUid = player:GetAttribute("ActiveBuddyPetId") or profile.ActiveBuddyPetId

	-- Group eligible unlocked non-Huge/non-Secret pets by rarity!
	local byRarity: { [EggRarity]: { HatchedPetRecord } } = {}
	for _, pet in profile.Pets do
		if
			pet.Locked == true
			or pet.IsHuge == true
			or pet.IsSecret == true
			or pet.Uid == buddyUid
			or table.find(profile.EquippedPetUids, pet.Uid)
		then
			continue
		end
		local eligible = if targetTier == "Golden"
			then (not isGoldenPet(pet.Name) and not isRainbowOrPrismatic(pet.Name))
			else isGoldenPet(pet.Name)
		if eligible and not isTooEvolvedToFuse(pet) then
			local list = byRarity[pet.Rarity]
			if not list then
				list = {}
				byRarity[pet.Rarity] = list
			end
			table.insert(list, pet)
		end
	end

	local chosenRarity: EggRarity? = nil
	local chosenGroup: { HatchedPetRecord }? = nil
	for i = #EggConfig.Order, 1, -1 do
		local r = EggConfig.Order[i]
		local g = byRarity[r]
		if g and #g >= FUSE_REQUIRED_COUNT then
			chosenRarity = r
			chosenGroup = g
			break
		end
	end

	if not chosenRarity or not chosenGroup then
		sendResult(
			player,
			false,
			if targetTier == "Golden"
				then "Need 5 unequipped standard pets of the same rarity to fuse a GOLDEN Pet (2.5x)!"
				else "Need 5 unequipped GOLDEN pets of the same rarity to fuse a RAINBOW Pet (5.0x)!",
			Color3.fromRGB(255, 130, 82)
		)
		return
	end

	-- Consume the 5 lowest-earning pets in that group so players keep their strongest variants!
	local rates: { [HatchedPetRecord]: number } = {}
	for _, pet in chosenGroup do
		rates[pet] = PlotAndEconomyService.GetEffectivePetRateForProfile(profile, pet)
	end
	table.sort(chosenGroup, function(a: HatchedPetRecord, b: HatchedPetRecord): boolean
		if rates[a] ~= rates[b] then
			return rates[a] < rates[b]
		end
		return a.Uid < b.Uid
	end)

	local consumeSet: { [string]: boolean } = {}
	local avgRate = 0
	local bestBaseName = EggConfig.GetBasePetName(chosenGroup[FUSE_REQUIRED_COUNT].Name)
	local bestWeightKg: number? = nil
	local bestMutation: string? = nil
	local bestMutMult = 1.0
	local inheritedTrait: string? = nil
	local inheritedTraitTier: number? = nil
	for i = 1, FUSE_REQUIRED_COUNT do
		local p = chosenGroup[i]
		consumeSet[p.Uid] = true
		avgRate += p.CashPerSec
		if typeof(p.WeightKg) == "number" and (not bestWeightKg or p.WeightKg > bestWeightKg) then
			bestWeightKg = p.WeightKg
		end
		if p.Mutation then
			local mMult = PetMutationConfig.GetMutationMultiplier(p.Mutation)
			if mMult > bestMutMult then
				bestMutMult = mMult
				bestMutation = p.Mutation
			end
		end
		if p.Trait and (not inheritedTrait or (p.TraitTier or 1) > (inheritedTraitTier or 1)) then
			inheritedTrait = p.Trait
			inheritedTraitTier = p.TraitTier
		end
	end
	avgRate /= FUSE_REQUIRED_COUNT

	for i = #profile.Pets, 1, -1 do
		if consumeSet[profile.Pets[i].Uid] then
			table.remove(profile.Pets, i)
		end
	end

	local newPrefix = if targetTier == "Golden" then "Golden " else "Prismatic "
	local newMult = if targetTier == "Golden" then GOLDEN_MULT else RAINBOW_MULT
	local newName = newPrefix .. bestBaseName
	local newRate = math.max(2, math.floor(avgRate * newMult + 0.5))

	local fusedPet: HatchedPetRecord = {
		Uid = PlotAndEconomyService.NewPetUid(player),
		Name = newName,
		Rarity = chosenRarity,
		CashPerSec = newRate,
		FuseTier = if targetTier == "Golden" then 1 else 2,
		WeightKg = bestWeightKg,
		Mutation = bestMutation,
		Trait = inheritedTrait,
		TraitTier = inheritedTraitTier,
		Locked = targetTier == "Rainbow",
	}
	-- The rest of the team stays as the player picked it: an unequipped pet could be eaten by the next fuse
	local isNew = PlotAndEconomyService.AddPet(player, fusedPet)
	PlotAndEconomyService.SyncProfileNow(player)
	emitPetHatched(player, fusedPet)

	local accent = if targetTier == "Golden"
		then Color3.fromRGB(255, 212, 54)
		else Color3.fromRGB(255, 86, 244)
	sendResult(
		player,
		true,
		string.format(
			"FUSE SUCCESS! Created %s (+%s/s)!",
			newName,
			PetMutationConfig.FormatCash(newRate)
		),
		accent
	)

	PlotAndEconomyService.FireEggHatched(player, fusedPet, { Source = "Fuse", IsNew = isNew })
end

local function bindFuseMachine(machine: Instance)
	local glass = machine:FindFirstChild("FusionChamber")
	local base = machine:FindFirstChild("FuseBase")
	local goldPrompt = if glass then glass:FindFirstChild("FuseGoldenPrompt") else nil
	local rainPrompt = if base then base:FindFirstChild("FuseRainbowPrompt") else nil

	if goldPrompt and goldPrompt:IsA("ProximityPrompt") then
		globalJanitor:Add(goldPrompt.Triggered:Connect(function(player: Player)
			tryFuse(player, "Golden")
		end))
	end
	if rainPrompt and rainPrompt:IsA("ProximityPrompt") then
		globalJanitor:Add(rainPrompt.Triggered:Connect(function(player: Player)
			tryFuse(player, "Rainbow")
		end))
	end
end

local PetFuseService = {
	Order = 20,
}

function PetFuseService.Init()
	fuseResultRemote = Remotes.GetEvent(Remotes.EventNames.PetFuseResult)

	local reqRemote = Remotes.GetEvent(Remotes.EventNames.RequestFusePets)
	globalJanitor:Add(reqRemote.OnServerEvent:Connect(function(player: Player, rawTier: unknown)
		if rawTier == "Golden" or rawTier == "Rainbow" then
			tryFuse(player, rawTier)
		end
	end))
end

function PetFuseService.Start()
	for _, m in CollectionService:GetTagged("PetFuseMachine") do
		bindFuseMachine(m)
	end
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal("PetFuseMachine"):Connect(bindFuseMachine)
	)
end

function PetFuseService.OnPlayerRemoving(player: Player)
	lastFuseAt[player] = nil
end

function PetFuseService.TryFuse(player: Player, targetTier: "Golden" | "Rainbow")
	tryFuse(player, targetTier)
end

function PetFuseService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(lastFuseAt)
end

return table.freeze(PetFuseService)
