--!strict
-- M11-07b: Server-Authoritative Pet Golden (2.5x) & Rainbow (5.0x) Fuse Machine Service (Order = 20).
-- Fuels pet-collection demand and egg hatching by letting players fuse:
--   - 5x Standard pets of the same rarity -> 1x GOLDEN pet (2.5x Cash/s!)
--   - 5x GOLDEN pets of the same rarity   -> 1x RAINBOW (Prismatic) pet (5.0x Cash/s!)
-- Protected by atomic per-player locks (zero duplication exploits!) and fires the 3D Hatch Reveal!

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

local globalJanitor = Janitor.new()
local fuseLocks: { [Player]: boolean } = {}
local rng = Random.new()

local fuseResultRemote: RemoteEvent? = nil
local eggHatchedRemote: RemoteEvent? = nil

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
	if fuseLocks[player] or player:GetAttribute("InRunZone") == true then
		return
	end
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return
	end
	fuseLocks[player] = true

	-- Group eligible unlocked non-Huge/non-Secret pets by rarity!
	local byRarity: { [EggRarity]: { HatchedPetRecord } } = {}
	for _, pet in profile.Pets do
		if pet.Locked == true or pet.IsHuge == true or pet.IsSecret == true then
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
		fuseLocks[player] = nil
		sendResult(
			player,
			false,
			if targetTier == "Golden"
				then "Need 5 standard pets of the same rarity to fuse a GOLDEN Pet (2.5x)!"
				else "Need 5 GOLDEN pets of the same rarity to fuse a RAINBOW Pet (5.0x)!",
			Color3.fromRGB(255, 130, 82)
		)
		return
	end

	-- Consume the 5 lowest-earning pets in that group so players keep their strongest variants!
	table.sort(chosenGroup, function(a, b)
		return a.CashPerSec < b.CashPerSec
	end)

	local consumeSet: { [string]: boolean } = {}
	local avgRate = 0
	local bestBaseName = EggConfig.GetBasePetName(chosenGroup[FUSE_REQUIRED_COUNT].Name)
	local bestWeightKg: number? = nil
	local bestMutation: string? = nil
	local bestMutMult = 1.0
	local inheritedTrait: string? = nil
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
		if p.Trait and not inheritedTrait then
			inheritedTrait = p.Trait
		end
	end
	avgRate /= FUSE_REQUIRED_COUNT

	-- Remove consumed pets from Pets & EquippedPetUids atomically
	for i = #profile.Pets, 1, -1 do
		if consumeSet[profile.Pets[i].Uid] then
			table.remove(profile.Pets, i)
		end
	end
	for i = #profile.EquippedPetUids, 1, -1 do
		if consumeSet[profile.EquippedPetUids[i]] then
			table.remove(profile.EquippedPetUids, i)
		end
	end

	local newPrefix = if targetTier == "Golden" then "Golden " else "Prismatic "
	local newMult = if targetTier == "Golden" then GOLDEN_MULT else RAINBOW_MULT
	local newName = newPrefix .. bestBaseName
	local newRate = math.max(2, math.floor(avgRate * newMult + 0.5))
	local newUid =
		string.format("fuse_%d_%d_%d", player.UserId, os.time(), rng:NextInteger(1000, 9999))

	local fusedPet: HatchedPetRecord = {
		Uid = newUid,
		Name = newName,
		Rarity = chosenRarity,
		CashPerSec = newRate,
		FuseTier = if targetTier == "Golden" then 1 else 2,
		WeightKg = bestWeightKg,
		Mutation = bestMutation,
		Trait = inheritedTrait,
		Locked = targetTier == "Rainbow",
	}
	table.insert(profile.Pets, fusedPet)
	local isNew = profile.DiscoveredPetNames[newName] ~= true
	profile.DiscoveredPetNames[newName] = true

	-- Auto-equip best pets so the shiny new Golden/Rainbow pet hops straight into the Meadow!
	PlotAndEconomyService.EquipBestPets(player)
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

	if eggHatchedRemote and player.Parent == Players then
		eggHatchedRemote:FireClient(player, {
			PetName = newName,
			Rarity = chosenRarity,
			CashPerSec = newRate,
			IsNew = isNew,
			AutoEquipped = true,
			SoldForOverflow = false,
			SellValue = 0,
			WeightKg = bestWeightKg,
			WeightLabel = if bestWeightKg
				then PetMutationConfig.GetWeightLabel(bestWeightKg)
				else nil,
			Mutation = bestMutation,
			IsHuge = false,
			IsSecret = false,
		})
	end

	fuseLocks[player] = nil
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
	eggHatchedRemote = Remotes.GetEvent(Remotes.EventNames.EggHatched)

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
	fuseLocks[player] = nil
end

function PetFuseService.TryFuse(player: Player, targetTier: "Golden" | "Rainbow")
	tryFuse(player, targetTier)
end

function PetFuseService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(fuseLocks)
end

return table.freeze(PetFuseService)
