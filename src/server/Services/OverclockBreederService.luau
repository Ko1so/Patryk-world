--!strict
-- M15-02 part 3/4: Master Breeder Overclock Service (Order = 21).
-- Push-Your-Luck pet evolution (Normal 1x -> Golden 2.5x -> Rainbow 5x -> DarkMatter 10x -> CosmicPrismatic 20x).
-- Zero rage-quit: failing NEVER destroys or downgrades the target pet and builds persistent OverclockPity!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local OverclockConfig = require(ConfigFolder:WaitForChild("OverclockConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local GameEventBus = require(script.Parent:WaitForChild("GameEventBus") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type HatchedPetRecord = PupupomppuTypes.HatchedPetRecord

local COOLDOWN_SECONDS = 1.5
local MAX_FUEL_PETS = 60
local MAX_WEIGHT_KG = 115.0

local globalJanitor = Janitor.new()
local locks: { [Player]: boolean } = {}
local cooldowns: { [Player]: number } = {}
local rng = Random.new()
local resultRemote: RemoteEvent? = nil

local function getMasteryBonuses(player: Player): (number, number, number)
	local mod = script.Parent:FindFirstChild("MasteryService")
	if not mod or not mod:IsA("ModuleScript") then
		return 0, OverclockConfig.BaseBreedPityGain, 0
	end
	local ok, bonuses = pcall(function()
		return (require :: any)(mod).GetBreederBonuses(player)
	end)
	if ok and typeof(bonuses) == "table" then
		local disc = if typeof(bonuses.FuelDiscount) == "number" then bonuses.FuelDiscount else 0
		local pity = if typeof(bonuses.PityGain) == "number"
			then bonuses.PityGain
			else OverclockConfig.BaseBreedPityGain
		local crit = if typeof(bonuses.CriticalChance) == "number"
			then bonuses.CriticalChance
			else 0
		return math.clamp(disc, 0, 0.35), math.clamp(pity, 0.08, 0.20), math.clamp(crit, 0, 0.10)
	end
	return 0, OverclockConfig.BaseBreedPityGain, 0
end

local function stripEvolutionPrefixes(name: string): string
	local cur = name
	for _, p in { "Cosmic ", "Dark Matter ", "Prismatic ", "Rainbow ", "Golden " } do
		if string.sub(cur, 1, #p) == p then
			return string.sub(cur, #p + 1)
		end
	end
	return cur
end

local function getActiveBuddyUid(
	player: Player,
	profile: PupupomppuTypes.PupupomppuProfile
): string?
	local attr = player:GetAttribute("ActiveBuddyPetId")
	if typeof(attr) == "string" and #attr > 0 then
		return attr
	end
	return profile.ActiveBuddyPetId
end

local function findPet(pets: { HatchedPetRecord }, uid: string): HatchedPetRecord?
	for _, pet in pets do
		if pet.Uid == uid then
			return pet
		end
	end
	return nil
end

local function sendResult(
	player: Player,
	ok: boolean,
	succeededRoll: boolean,
	message: string,
	pet: HatchedPetRecord?,
	chance: number?,
	isCritical: boolean?
)
	if resultRemote and player.Parent == Players then
		resultRemote:FireClient(player, {
			Success = ok,
			RolledSuccess = succeededRoll,
			Message = message,
			PetUid = if pet then pet.Uid else nil,
			EvolutionTier = if pet then pet.EvolutionTier else nil,
			OverclockPity = if pet then pet.OverclockPity or 0 else 0,
			Chance = chance or 0,
			IsCritical = isCritical == true,
		})
	end
end

local OverclockBreederService = {
	Order = 21,
}

function OverclockBreederService.TryOverclockBreed(
	player: Player,
	payload: unknown
): (boolean, string)
	if locks[player] or player:GetAttribute("InRunZone") == true then
		return false, "Use the Overclock Breeder safely in your Home Lobby!"
	end
	local now = os.clock()
	if now - (cooldowns[player] or 0) < COOLDOWN_SECONDS then
		return false, "Cooling down Overclock Chamber..."
	end
	if typeof(payload) ~= "table" then
		return false, "Invalid Overclock payload."
	end
	local data = payload :: { [string]: any }
	local petUid = data.PetUid
	if typeof(petUid) ~= "string" or #petUid == 0 then
		return false, "Select a target pet!"
	end

	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return false, "Profile loading..."
	end
	local targetPet = findPet(profile.Pets, petUid)
	if not targetPet then
		return false, "Target pet not found!"
	end

	local curEvo = OverclockConfig.InferEvolutionTier(
		targetPet.EvolutionTier,
		targetPet.FuseTier,
		targetPet.Name
	)
	local nextEvo = OverclockConfig.GetNextEvolution(curEvo)
	if not nextEvo then
		local msg = targetPet.Name .. " is already Cosmic Prismatic (20x MAX)!"
		sendResult(player, false, false, msg, targetPet, 0, false)
		return false, msg
	end

	locks[player] = true
	cooldowns[player] = now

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

	if profile.Cash < fuelCash then
		locks[player] = nil
		sendResult(player, false, false, "Not enough Cash for fuel!", targetPet, 0, false)
		return false, "Not enough Cash!"
	end
	if (profile.KapustochkaNormal or 0) < fuelKap then
		locks[player] = nil
		sendResult(player, false, false, "Not enough Kapustochka!", targetPet, 0, false)
		return false, "Not enough Kapustochka!"
	end
	if (profile.KapustochkaGolden or 0) < fuelGoldKap then
		locks[player] = nil
		sendResult(player, false, false, "Not enough Golden Kapustochka!", targetPet, 0, false)
		return false, "Not enough Golden Kapustochka!"
	end

	-- Validate sacrifice fuel pets atomically (unique, not target, unlocked, unequipped, not buddy/huge/secret)
	local eqSet: { [string]: boolean } = {}
	for _, uid in profile.EquippedPetUids do
		eqSet[uid] = true
	end
	local buddyUid = getActiveBuddyUid(player, profile)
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
		locks[player] = nil
		local msg = "Add Cash, Kapustochka, or surplus pets as Overclock fuel!"
		sendResult(player, false, false, msg, targetPet, 0, false)
		return false, msg
	end

	-- Deduct all fuel atomically BEFORE rolling RNG!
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

	local fuelDiscount, pityGain, critChance = getMasteryBonuses(player)
	local reqFuel = OverclockConfig.GetRequiredBreedFuel(targetPet.Rarity, nextEvo.Id, fuelDiscount)
	local chance = OverclockConfig.ComputeChance(totalFuelPts, reqFuel, targetPet.OverclockPity)
	local rolled = rng:NextNumber() < chance

	if rolled then
		local curDef = OverclockConfig.GetEvolutionDef(curEvo)
		local finalEvo = nextEvo
		local isCrit = critChance > 0 and rng:NextNumber() < critChance
		local critNote = ""

		if isCrit then
			local skipNext = OverclockConfig.GetNextEvolution(nextEvo.Id)
			if nextEvo.Index < 3 and skipNext and rng:NextNumber() < 0.25 then
				finalEvo = skipNext
				critNote = " ⚡ CRITICAL DOUBLE JUMP!"
			else
				local baseW = if typeof(targetPet.WeightKg) == "number"
						and targetPet.WeightKg > 0
					then targetPet.WeightKg
					else 2.5
				targetPet.WeightKg =
					math.min(MAX_WEIGHT_KG, math.floor(baseW * 1.10 * 10 + 0.5) / 10)
				critNote = " ⚡ CRITICAL +10% WEIGHT!"
			end
		end

		local ratio = finalEvo.Multiplier / math.max(0.1, curDef.Multiplier)
		targetPet.CashPerSec = math.max(2, math.floor(targetPet.CashPerSec * ratio + 0.5))
		targetPet.EvolutionTier = finalEvo.Id
		targetPet.FuseTier = finalEvo.Index
		targetPet.OverclockPity = 0
		targetPet.Name = finalEvo.Prefix .. stripEvolutionPrefixes(targetPet.Name)
		if finalEvo.Index >= 2 then
			targetPet.Locked = true
		end
		profile.DiscoveredPetNames[targetPet.Name] = true

		PlotAndEconomyService.SyncProfileNow(player)
		GameEventBus.Fire("OverclockResolved", player, "Breed", true, finalEvo.Id, isCrit)

		if finalEvo.AnnounceServer then
			PlotAndEconomyService.BroadcastServerBanner(
				string.format(
					"⚡ OVERCLOCK %s! %s evolved %s (+%s/s)!",
					string.upper(finalEvo.DisplayName),
					player.DisplayName,
					targetPet.Name,
					PetMutationConfig.FormatCash(targetPet.CashPerSec)
				),
				finalEvo.AccentColor
			)
		end

		local msg = string.format(
			"OVERCLOCK SUCCESS! %s -> %s (%.1fx)!%s",
			targetPet.Name,
			finalEvo.DisplayName,
			finalEvo.Multiplier,
			critNote
		)
		sendResult(player, true, true, msg, targetPet, chance, isCrit)
		locks[player] = nil
		return true, msg
	else
		local newPity = math.min(OverclockConfig.MaxPity, (targetPet.OverclockPity or 0) + pityGain)
		targetPet.OverclockPity = newPity
		PlotAndEconomyService.SyncProfileNow(player)
		GameEventBus.Fire("OverclockResolved", player, "Breed", false, nextEvo.Id, false)

		local msg = string.format(
			"Overclock fizzled — %s is SAFE! Pity boosted to +%d%%!",
			targetPet.Name,
			math.floor(newPity * 100 + 0.5)
		)
		sendResult(player, true, false, msg, targetPet, chance, false)
		locks[player] = nil
		return true, msg
	end
end

function OverclockBreederService.Init()
	resultRemote = Remotes.GetEvent(Remotes.EventNames.OverclockBreedResult)

	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.OverclockBreed).OnServerEvent
			:Connect(function(player: Player, payload: unknown)
				OverclockBreederService.TryOverclockBreed(player, payload)
			end)
	)
end

function OverclockBreederService.Start() end

function OverclockBreederService.OnPlayerRemoving(player: Player)
	locks[player] = nil
	cooldowns[player] = nil
end

function OverclockBreederService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(locks)
	table.clear(cooldowns)
end

return table.freeze(OverclockBreederService)
