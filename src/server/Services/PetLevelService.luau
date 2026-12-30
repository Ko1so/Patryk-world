--!strict
-- M15-02 part 2/4: Pet Leveling (Lv 1-99), Meadow Passive XP, 5x Active Buddy Bonus,
-- Kapustochka & Dupe Pet Feeding (Order = 17).
-- Milestones: Lv 25 star, Lv 50 unlocks 2nd Enchant slot, Lv 99 grants one-time +15% WeightKg!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)
local PetMutationConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("PetMutationConfig") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local GameEventBus = require(script.Parent:WaitForChild("GameEventBus") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type HatchedPetRecord = PupupomppuTypes.HatchedPetRecord

local MAX_PET_LEVEL = 99
local PASSIVE_TICK_SECONDS = 30.0
local PASSIVE_XP_PER_TICK = 2
local ACTIVE_BUDDY_XP_MULT = 5
local NORMAL_KAPUSTOCHKA_XP = 60
local GOLDEN_KAPUSTOCHKA_XP = 400
local GOLDEN_KAPUSTOCHKA_WEIGHT_MULT = 1.01
local ASCENDED_LV99_WEIGHT_MULT = 1.15
local FEED_COOLDOWN_SECONDS = 0.35
local MAX_FEED_QTY = 100
-- Same limits as Player Level XP, so dancing or trading an egg with a friend never beats a run
local EVENT_COOLDOWN_SECONDS: { [string]: number } = table.freeze({
	DanceOverdriveHit = 5,
	EggStolen = 15,
})

local DUPE_XP_BY_RARITY: { [string]: number } = table.freeze({
	Common = 80,
	Rare = 180,
	Festive = 320,
	Epic = 500,
	Brainrot = 850,
	Legendary = 1400,
	Creator = 2100,
	Mythic = 3200,
	Cosmic = 4500,
	Stellar = 6500,
	Glacial = 9200,
	Toxic = 13000,
	Neon = 18500,
	Infernal = 26000,
	Abyssal = 36500,
	Chrono = 51000,
	Void = 72000,
	Divine = 100000,
	Patrik = 145000,
})

local globalJanitor = Janitor.new()
local feedCooldowns: { [Player]: number } = {}
local feedLocks: { [Player]: boolean } = {}
local lastPaidAt: { [Player]: { [string]: number } } = {}
local resultRemote: RemoteEvent? = nil
local noticeRemote: RemoteEvent? = nil

local function getXPRequired(level: number): number
	local clamped = math.clamp(math.floor(level), 1, MAX_PET_LEVEL - 1)
	return math.floor(40 * math.pow(clamped, 1.48))
end

local function findPet(pets: { HatchedPetRecord }, uid: string): HatchedPetRecord?
	for _, pet in pets do
		if pet.Uid == uid then
			return pet
		end
	end
	return nil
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

local function getStreakXPMult(player: Player): number
	local mod = script.Parent:FindFirstChild("HotStreakService")
	if not mod or not mod:IsA("ModuleScript") then
		return 1
	end
	local ok, mults = pcall(function()
		return (require :: any)(mod).GetStreakMultipliers(player)
	end)
	local xpMult = if ok and typeof(mults) == "table" then mults.XpMult else nil
	return if typeof(xpMult) == "number" then math.clamp(xpMult, 1, 2) else 1
end

local function applyPetXP(pet: HatchedPetRecord, xpAmount: number): (number, number, boolean)
	local oldLvl = math.clamp(math.floor(pet.Level or 1), 1, MAX_PET_LEVEL)
	local curLvl = oldLvl
	local curXP = math.max(0, math.floor(pet.XP or 0))
	if curLvl >= MAX_PET_LEVEL or xpAmount <= 0 then
		pet.Level = curLvl
		pet.XP = if curLvl >= MAX_PET_LEVEL then 0 else curXP
		return oldLvl, curLvl, false
	end

	curXP += math.floor(xpAmount + 0.5)
	while curLvl < MAX_PET_LEVEL do
		local need = getXPRequired(curLvl)
		if curXP < need then
			break
		end
		curXP -= need
		curLvl += 1
	end
	if curLvl >= MAX_PET_LEVEL then
		curXP = 0
	end

	pet.Level = curLvl
	pet.XP = curXP

	local ascendedNow = false
	if curLvl >= MAX_PET_LEVEL and pet.AscendedWeightApplied ~= true then
		pet.AscendedWeightApplied = true
		pet.WeightKg, pet.CashPerSec =
			PetMutationConfig.GrowWeight(pet.WeightKg, pet.CashPerSec, ASCENDED_LV99_WEIGHT_MULT)
		ascendedNow = true
	end

	return oldLvl, curLvl, ascendedNow
end

local function notifyMilestones(
	player: Player,
	pet: HatchedPetRecord,
	oldLvl: number,
	newLvl: number
)
	if newLvl <= oldLvl then
		return
	end
	GameEventBus.Fire("PetLevelUp", player, pet.Uid, newLvl)
	if not noticeRemote or player.Parent ~= Players then
		return
	end
	if oldLvl < 99 and newLvl >= 99 then
		noticeRemote:FireClient(player, {
			Kind = "PetMaxLevel",
			Message = string.format(
				"👑 %s REACHED LV.99 MAX! +15%% Weight & Ascended Crown!",
				pet.Name
			),
			AccentColor = Color3.fromRGB(255, 212, 54),
		})
	elseif oldLvl < 50 and newLvl >= 50 then
		noticeRemote:FireClient(player, {
			Kind = "PetSlot2Unlocked",
			Message = string.format("✨ %s reached Lv.50! Unlocked 2nd Enchant Slot!", pet.Name),
			AccentColor = Color3.fromRGB(186, 92, 255),
		})
	elseif oldLvl < 25 and newLvl >= 25 then
		noticeRemote:FireClient(player, {
			Kind = "PetStarUnlocked",
			Message = string.format("★ %s reached Lv.25!", pet.Name),
			AccentColor = Color3.fromRGB(82, 238, 255),
		})
	end
end

local function isEventReady(player: Player, topic: string): boolean
	local paid = lastPaidAt[player]
	if not paid then
		paid = {}
		lastPaidAt[player] = paid
	end
	local now = os.clock()
	if now - (paid[topic] or -math.huge) < EVENT_COOLDOWN_SECONDS[topic] then
		return false
	end
	paid[topic] = now
	return true
end

local function awardEquippedPetsXP(player: Player, baseXP: number)
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile or baseXP <= 0 or #profile.EquippedPetUids == 0 then
		return
	end
	local streakMult = getStreakXPMult(player)
	local buddyUid = getActiveBuddyUid(player, profile)
	local leveledAny = false

	for _, uid in profile.EquippedPetUids do
		local pet = findPet(profile.Pets, uid)
		if pet and (pet.Level or 1) < MAX_PET_LEVEL then
			local mult = if buddyUid == uid then ACTIVE_BUDDY_XP_MULT else 1
			local oldLvl, newLvl = applyPetXP(pet, baseXP * mult * streakMult)
			if newLvl > oldLvl then
				leveledAny = true
				notifyMilestones(player, pet, oldLvl, newLvl)
			end
		end
	end

	if leveledAny then
		PlotAndEconomyService.SyncProfileNow(player)
	end
end

local function sendFeedResult(player: Player, ok: boolean, message: string, pet: HatchedPetRecord?)
	if resultRemote and player.Parent == Players then
		resultRemote:FireClient(player, {
			Success = ok,
			Message = message,
			PetUid = if pet then pet.Uid else nil,
			Level = if pet then pet.Level or 1 else nil,
			XP = if pet then pet.XP or 0 else nil,
			WeightKg = if pet then pet.WeightKg else nil,
		})
	end
end

local PetLevelService = {
	Order = 17,
	MaxLevel = MAX_PET_LEVEL,
}

function PetLevelService.GetXPRequired(level: number): number
	return getXPRequired(level)
end

function PetLevelService.GetLevelMultiplier(level: number): number
	local clamped = math.clamp(math.floor(level), 1, MAX_PET_LEVEL)
	return 1.0 + (clamped - 1) * 0.025
end

function PetLevelService.FeedPet(player: Player, payload: unknown): (boolean, string)
	if feedLocks[player] or player:GetAttribute("InRunZone") == true then
		return false, "Feed pets safely in your Home Lobby!"
	end
	local now = os.clock()
	if now - (feedCooldowns[player] or 0) < FEED_COOLDOWN_SECONDS then
		return false, "Slow down a moment!"
	end
	feedCooldowns[player] = now

	if typeof(payload) ~= "table" then
		return false, "Invalid feed request."
	end
	local data = payload :: { [string]: any }
	local petUid = data.PetUid
	local kind = data.Kind
	if typeof(petUid) ~= "string" or #petUid == 0 or typeof(kind) ~= "string" then
		return false, "Select a valid pet and food!"
	end

	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return false, "Profile loading..."
	end
	local targetPet = findPet(profile.Pets, petUid)
	if not targetPet then
		return false, "Pet not found!"
	end
	-- Golden Kapustochka still adds weight at Lv 99, until the pet cannot grow any more
	local canStillGrow = kind == "KapustochkaGolden"
		and (targetPet.WeightKg or 0) < PetMutationConfig.MaxGrownWeightKg
	if (targetPet.Level or 1) >= MAX_PET_LEVEL and not canStillGrow then
		sendFeedResult(player, false, "Pet is already Lv.99 MAX!", targetPet)
		return false, "Pet is already Lv.99 MAX!"
	end

	feedLocks[player] = true
	local gainedXP = 0
	local weightBoosted = false

	if kind == "KapustochkaNormal" or kind == "KapustochkaGolden" then
		local rawQty = if typeof(data.Quantity) == "number" then data.Quantity else 1
		if rawQty ~= rawQty or rawQty == math.huge then
			feedLocks[player] = nil
			return false, "Invalid quantity."
		end
		local qty = math.clamp(math.floor(rawQty), 1, MAX_FEED_QTY)
		local isGolden = kind == "KapustochkaGolden"
		if not PlotAndEconomyService.SpendKapustochka(player, isGolden, qty) then
			feedLocks[player] = nil
			local msg = if isGolden
				then "Not enough Golden Kapustochka!"
				else "Not enough Kapustochka!"
			sendFeedResult(player, false, msg, targetPet)
			return false, msg
		end
		gainedXP = qty * (if isGolden then GOLDEN_KAPUSTOCHKA_XP else NORMAL_KAPUSTOCHKA_XP)
		if isGolden then
			local oldWeight = targetPet.WeightKg
			targetPet.WeightKg, targetPet.CashPerSec = PetMutationConfig.GrowWeight(
				oldWeight,
				targetPet.CashPerSec,
				math.pow(GOLDEN_KAPUSTOCHKA_WEIGHT_MULT, qty)
			)
			weightBoosted = targetPet.WeightKg ~= oldWeight
		end
	elseif kind == "DupePets" then
		local rawIds = data.SacrificeUids
		if typeof(rawIds) ~= "table" or #rawIds == 0 then
			feedLocks[player] = nil
			return false, "Select unlocked unequipped pets to feed!"
		end

		local eqSet: { [string]: boolean } = {}
		for _, uid in profile.EquippedPetUids do
			eqSet[uid] = true
		end
		local buddyUid = getActiveBuddyUid(player, profile)
		local consumeSet: { [string]: boolean } = {}
		local consumedCount = 0

		for _, rawUid in rawIds :: { any } do
			if consumedCount >= MAX_FEED_QTY then
				break
			end
			if typeof(rawUid) ~= "string" or rawUid == petUid or consumeSet[rawUid] then
				continue
			end
			if eqSet[rawUid] or buddyUid == rawUid then
				continue
			end
			local sacPet = findPet(profile.Pets, rawUid)
			if
				not sacPet
				or sacPet.Locked == true
				or sacPet.IsHuge == true
				or sacPet.IsSecret == true
			then
				continue
			end
			consumeSet[rawUid] = true
			consumedCount += 1
			gainedXP += DUPE_XP_BY_RARITY[sacPet.Rarity] or 80
		end

		if consumedCount == 0 then
			feedLocks[player] = nil
			local msg = "No eligible unlocked unequipped pets selected!"
			sendFeedResult(player, false, msg, targetPet)
			return false, msg
		end

		for i = #profile.Pets, 1, -1 do
			if consumeSet[profile.Pets[i].Uid] then
				table.remove(profile.Pets, i)
			end
		end
	else
		feedLocks[player] = nil
		return false, "Unknown food type."
	end

	local oldLvl, newLvl = applyPetXP(targetPet, gainedXP)
	PlotAndEconomyService.SyncProfileNow(player)
	notifyMilestones(player, targetPet, oldLvl, newLvl)

	local msg = string.format(
		"Fed %s: +%d XP (Lv.%d)%s",
		targetPet.Name,
		gainedXP,
		newLvl,
		if weightBoosted then string.format(" · %.2fkg!", targetPet.WeightKg or 0) else ""
	)
	sendFeedResult(player, true, msg, targetPet)
	feedLocks[player] = nil
	return true, msg
end

function PetLevelService.Init()
	resultRemote = Remotes.GetEvent(Remotes.EventNames.PetLevelResult)
	noticeRemote = Remotes.GetEvent(Remotes.EventNames.ProgressionNotice)

	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.FeedPetXP).OnServerEvent
			:Connect(function(player: Player, payload: unknown)
				PetLevelService.FeedPet(player, payload)
			end)
	)
end

function PetLevelService.Start()
	globalJanitor:Add(
		GameEventBus.Connect("HeistExtracted", function(player: any, _r: any, tier: any)
			if typeof(player) == "Instance" and player:IsA("Player") then
				local gateTier = if typeof(tier) == "number" then math.clamp(tier, 1, 5) else 1
				awardEquippedPetsXP(player, 25 * gateTier)
			end
		end)
	)
	globalJanitor:Add(GameEventBus.Connect("EggStolen", function(thief: any)
		if
			typeof(thief) == "Instance"
			and thief:IsA("Player")
			and isEventReady(thief, "EggStolen")
		then
			awardEquippedPetsXP(thief, 35)
		end
	end))
	globalJanitor:Add(GameEventBus.Connect("DanceOverdriveHit", function(player: any)
		if
			typeof(player) == "Instance"
			and player:IsA("Player")
			and isEventReady(player, "DanceOverdriveHit")
		then
			awardEquippedPetsXP(player, 8)
		end
	end))
	globalJanitor:Add(
		GameEventBus.Connect("KapustochkaCollected", function(player: any, isGold: any, amt: any)
			if typeof(player) == "Instance" and player:IsA("Player") then
				PlotAndEconomyService.AddKapustochka(
					player,
					isGold == true,
					if typeof(amt) == "number" then amt else 1
				)
			end
		end)
	)

	-- Passive Meadow XP: +2 XP every 30s for all equipped pets
	local accum = 0
	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum < PASSIVE_TICK_SECONDS then
			return
		end
		accum -= PASSIVE_TICK_SECONDS
		for _, player in Players:GetPlayers() do
			local profile = PlotAndEconomyService.GetProfile(player)
			if not profile or #profile.EquippedPetUids == 0 then
				continue
			end
			local leveledAny = false
			for _, uid in profile.EquippedPetUids do
				local pet = findPet(profile.Pets, uid)
				if pet and (pet.Level or 1) < MAX_PET_LEVEL then
					local oldLvl, newLvl = applyPetXP(pet, PASSIVE_XP_PER_TICK)
					if newLvl > oldLvl then
						leveledAny = true
						notifyMilestones(player, pet, oldLvl, newLvl)
					end
				end
			end
			if leveledAny then
				PlotAndEconomyService.SyncProfileNow(player)
			end
		end
	end))
end

function PetLevelService.OnPlayerRemoving(player: Player)
	feedCooldowns[player] = nil
	feedLocks[player] = nil
	lastPaidAt[player] = nil
end

function PetLevelService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(feedCooldowns)
	table.clear(feedLocks)
	table.clear(lastPaidAt)
end

return table.freeze(PetLevelService)
