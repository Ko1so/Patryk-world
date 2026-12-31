--!strict
-- Checks every fixed server bug of M18 in a running game. Run on the SERVER during a playtest, as one chunk that
-- returns a table: { { Id, Pass, Detail }, ... }. See README.md next to this file.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

type Result = { Id: string, Pass: boolean, Detail: string }

local BAG_LIMIT = 96
local ACTION_WAIT = 0.3 -- the game allows one plot action per 0.25 s
local FUSE_WAIT = 1.1
local HATCH_LOCK_WAIT = 3.1
-- Old code equips reward pets one by one and blocks other actions meanwhile; let it finish before the next check
local OLD_EQUIP_WAIT = 1.6
local CLIENT_TIMEOUT = 2
local FAR_FUTURE = 100000
local FORCED_HUGE_CHANCE = 2 -- not 1, or the shown chance would look the same with and without the HUGE roll

local results: { Result } = {}
local player = Players:GetPlayers()[1]
if not player then
	return { { Id = "SETUP", Pass = false, Detail = "no player in the game" } }
end

-- Untyped on purpose: the same script runs against old code without the new functions
local services: any = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local shared: any = ReplicatedStorage:WaitForChild("Shared")
local requireAny = require :: any
local Plot: any = requireAny(services.PlotAndEconomyService)
local Gamepass: any = requireAny(services.GamepassService)
local Rewards: any = requireAny(services.RewardGrantService)
local Products: any = requireAny(services.DevProductService)
local Fuse: any = requireAny(services.PetFuseService)
local Tutorial: any = requireAny(services.FTUEService)
local Extraction: any = requireAny(services.ExtractionService)
local EggConfig: any = requireAny(shared.Config.EggConfig)
local RewardConfig: any = requireAny(shared.Config.RewardConfig)
local ProductConfig: any = requireAny(shared.Config.DevProductConfig)
local MutationConfig: any = requireAny(shared.Config.PetMutationConfig)
local VisualBuilder: any = requireAny(shared.Utils.PetVisualBuilder)

local profile: any = Plot.GetProfile(player)
local plotIndex: number = Plot.GetPlotIndex(player) or 0
if not profile or plotIndex == 0 then
	return {
		{
			Id = "SETUP",
			Pass = false,
			Detail = "no profile: wait until the player has joined, and run this in the game's own module cache",
		},
	}
end

local function deepCopy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, inner in value do
		copy[deepCopy(key)] = deepCopy(inner)
	end
	return copy
end

-- Nil in the old code
local buildPayload: any = Plot.BuildHatchPayload
local claimIncubator: any = Plot.ClaimIncubator
local newPetUid: any = Plot.NewPetUid
local getHatchTarget: any = Tutorial.GetHatchTargetPosition

local savedProfile = deepCopy(profile)
local CHANGED_ATTRIBUTES =
	{ "InRunZone", "ActiveBuddyPetId", "IsInFTUE", "FTUEStep", "EggPickedUpAt" }
local savedAttributes: { [string]: any } = {}
for _, name in CHANGED_ATTRIBUTES do
	savedAttributes[name] = player:GetAttribute(name)
end
local savedPasses: { [string]: boolean } = table.clone(Gamepass.GetOwnedMap(player) :: any)

local bridge = ReplicatedStorage:WaitForChild("Remotes"):FindFirstChild("Pupu_RequestInitialState")

type Message = { Name: string, Payload: any }

local hasRecorder = true

-- Everything the client received since the last call; nil when client_recorder.luau is not running
local function readClient(): { Message }?
	if not hasRecorder then
		return nil
	end
	local answer: { Message }? = nil
	local done = false
	task.spawn(function()
		pcall(function()
			answer = (bridge :: any):InvokeClient(player)
		end)
		done = true
	end)
	local deadline = os.clock() + CLIENT_TIMEOUT
	while not done and os.clock() < deadline do
		task.wait()
	end
	return if typeof(answer) == "table" then answer else nil
end

hasRecorder = readClient() ~= nil

-- Sends a remote from the client, then waits out the time between two plot actions
local function fireFromClient(name: string, ...: any)
	(bridge :: any):InvokeClient(player, "Fire", name, ...)
	task.wait(ACTION_WAIT)
end

local function readMessages(name: string): { any }
	local found: { any } = {}
	for _, message in readClient() or {} do
		if message.Name == name then
			table.insert(found, message.Payload)
		end
	end
	return found
end

-- An empty, rich player with six unlocked incubators
local function reset()
	for key in table.clone(profile) do
		if savedProfile[key] == nil then
			profile[key] = nil
		end
	end
	for key, value in savedProfile do
		profile[key] = deepCopy(value)
	end
	profile.Cash = 1e12
	profile.StoredCollectorCash = 0
	profile.Pets = {}
	profile.EquippedPetUids = {}
	profile.MaxEquippedPets = 4
	profile.DiscoveredPetNames = {}
	profile.ClaimedIndexMilestones = {}
	profile.ActiveBuddyPetId = nil
	profile.HeistEggs = {}
	profile.InstantHatchCredits = nil
	profile.UnlockedIncubators = 6
	for slot = 1, 6 do
		profile.Incubators[slot] = { SlotIndex = slot, StartedAt = 0, FinishesAt = 0 }
	end
	for _, rarity in EggConfig.Order do
		profile.EggInventory[rarity] = 0
	end
	player:SetAttribute("InRunZone", false)
	player:SetAttribute("ActiveBuddyPetId", nil)
	task.wait(ACTION_WAIT)
	readClient()
end

local uidCounter = 0
local function addPet(name: string, rarity: string, rate: number, extra: { [string]: any }?): any
	uidCounter += 1
	local pet: any =
		{ Uid = "test_" .. uidCounter, Name = name, Rarity = rarity, CashPerSec = rate }
	for key, value in extra or {} do
		pet[key] = value
	end
	table.insert(profile.Pets, pet)
	return pet
end

-- An egg that is done, in an otherwise untouched slot
local function setEgg(slot: number, rarity: string, extra: { [string]: any }?, secondsLeft: number?)
	local inc: any = {
		SlotIndex = slot,
		Rarity = rarity,
		StartedAt = 0,
		FinishesAt = if secondsLeft then os.time() + secondsLeft else 0,
	}
	for key, value in extra or {} do
		inc[key] = value
	end
	profile.Incubators[slot] = inc
end

-- Tests that place an egg use slots 5 and 6: a slot that was just opened ignores the key for a few seconds
local function fillSlots()
	for slot = 1, 6 do
		setEgg(slot, "Common", nil, FAR_FUTURE)
	end
end

local function interact(slot: number): boolean
	task.wait(ACTION_WAIT)
	return Plot.InteractIncubator(player, plotIndex, slot) == true
end

local function hatch(slot: number, rarity: string, extra: { [string]: any }?): any
	setEgg(slot, rarity, extra)
	local before = #profile.Pets
	interact(slot)
	return if #profile.Pets > before then profile.Pets[#profile.Pets] else nil
end

-- Makes the next heist egg roll HUGE or SECRET: the roll caps its chance with math.min, so that is what is swapped
local function withForcedRoll(kind: "Huge" | "Secret", action: () -> any): any
	local roll = MutationConfig.RollHugeAndSecret
	local realEnv = getfenv(roll) :: any
	local calls = 0
	local fakeMath = setmetatable({
		min = function(): number
			calls += 1
			return if kind == "Secret" then 1 elseif calls == 2 then FORCED_HUGE_CHANCE else 0
		end,
	}, { __index = math })
	setfenv(roll, setmetatable({ math = fakeMath }, { __index = realEnv }) :: any)
	local ok, value = pcall(action)
	setfenv(roll, realEnv)
	assert(ok, tostring(value))
	return value
end

local function countKept(wantedUids: { string }, uids: { string }): number
	local kept = 0
	for _, uid in wantedUids do
		kept += if table.find(uids, uid) then 1 else 0
	end
	return kept
end

local function lastHatchPayload(): any
	local payloads = readMessages("Pupu_EggHatched")
	return payloads[#payloads]
end

-- What the reveal of `pet` says: from the client when it is recorded, otherwise from the function that builds it
local function describe(pet: any): (any, string)
	if hasRecorder then
		local payload = lastHatchPayload()
		return payload or {}, "client"
	end
	if buildPayload ~= nil then
		return (buildPayload :: any)(profile, pet, { Source = "Incubator", IsNew = true }),
			"builder"
	end
	return {}, "no payload builder and no client recorder"
end

-- Optional: a comma separated list of ids in Workspace.ServerBugsOnly runs just those checks
local wanted = Workspace:GetAttribute("ServerBugsOnly")

local function check(id: string, body: () -> (boolean, string))
	if typeof(wanted) == "string" and not table.find(string.split(wanted, ","), id) then
		return
	end
	local ok, pass, detail = pcall(function(): (boolean, string)
		reset()
		return body()
	end)
	if ok then
		table.insert(results, { Id = id, Pass = pass == true, Detail = detail })
	else
		table.insert(results, { Id = id, Pass = false, Detail = "ERROR " .. tostring(pass) })
	end
end

check("S1", function()
	for index = 1, BAG_LIMIT do
		addPet("Cloud Bunny", "Common", index)
	end
	setEgg(1, "Patrik", { FromHeist = true })
	interact(1)
	local kept = profile.Incubators[1].Rarity == "Patrik"
	table.remove(profile.Pets)
	local opened = kept and interact(1) and #profile.Pets == BAG_LIMIT
	return kept and opened, `egg kept while full: {kept}, opens after making room: {opened}`
end)

check("S2", function()
	setEgg(4, "Cosmic", nil, 600)
	local def = ProductConfig.GetById("InstantHatchAll")
	if def.ProductId == 0 then
		assert(RunService:IsStudio(), "needs Studio while the product has no id")
		Products.PromptProduct(player, "InstantHatchAll")
	else
		Products.HandleReceipt({
			PlayerId = player.UserId,
			ProductId = def.ProductId,
			PurchaseId = "test_" .. os.clock(),
		})
	end
	task.wait(0.2)
	local left = profile.Incubators[4].FinishesAt - os.time()
	return left <= 0, `slot 4 has {math.max(0, left)} s left after Instant Hatch All`
end)

check("S2-credit", function()
	setEgg(4, "Cosmic", nil, 600)
	profile.InstantHatchCredits = 1
	local spent = profile.LifetimeRobuxSpent or 0
	Products.PromptProduct(player, "InstantHatchAll")
	task.wait(0.2)
	local done = profile.Incubators[4].FinishesAt <= os.time()
	local free = (profile.LifetimeRobuxSpent or 0) == spent
	local left = profile.InstantHatchCredits
	return done and free and left == 0, `finished: {done}, free: {free}, credits left: {left}`
end)

check("S3", function()
	local names: { string } = {}
	local bad: string? = nil
	for _, prefix in { "Silver ", "Golden ", "Diamond ", "Prismatic " } do
		local pet =
			hatch(1, "Patrik", { FromHeist = true, GateMultiplier = 2, TierPrefix = prefix })
		table.insert(names, pet.Name)
		if not pet.IsSecret and EggConfig.GetRarityForPetName(pet.Name) ~= "Patrik" then
			bad = pet.Name
		end
	end
	return bad == nil, `hatched "{table.concat(names, '", "')}"`
end)

check("S3-load", function()
	local loaded = Plot.ReconcileProfile({
		Pets = { { Uid = "a", Name = "Golden  Cloud Bunny", Rarity = "Common", CashPerSec = 5 } },
		DiscoveredPetNames = { ["Silver  Cloud Bunny"] = true },
	})
	local name = loaded.Pets[1].Name
	local index = loaded.DiscoveredPetNames["Silver Cloud Bunny"] == true
		and loaded.DiscoveredPetNames["Silver  Cloud Bunny"] == nil
	return name == "Golden Cloud Bunny" and index,
		`old save loads as "{name}", index cleaned: {index}`
end)

check("S4", function()
	fillSlots()
	Plot.DepositExtractedEgg(player, "Mythic", {
		GateTier = 4,
		GateMultiplier = 3.5,
		TierPrefix = "Diamond ",
		RemainingShields = 2,
	})
	assert(profile.EggInventory.Mythic == 1, "the egg did not go to the bag")
	local rejoined = Plot.ReconcileProfile(deepCopy(profile))
	profile.EggInventory, profile.HeistEggs = rejoined.EggInventory, rejoined.HeistEggs
	profile.Incubators[5] = { SlotIndex = 5, StartedAt = 0, FinishesAt = 0 }
	interact(5)
	local inc = profile.Incubators[5]
	local detail = `after bag and rejoin: {inc.Rarity}, gate x{inc.GateMultiplier}`
	if inc.GateMultiplier ~= 3.5 then
		return false, detail
	end
	inc.FinishesAt = 0
	interact(5)
	local pet = profile.Pets[1]
	local right = pet.IsSecret or string.find(pet.Name, "Diamond ", 1, true) ~= nil
	return right, `{detail}, hatched "{pet.Name}"`
end)

-- The other half of S4: the bonus of a bagged egg went to whatever pet appeared next
check("S4-wrong-pet", function()
	local portal: any = nil
	for _, part in game:GetService("CollectionService"):GetTagged("ExtractionPortal") do
		if part:GetAttribute("PortalTier") == 3 then
			portal = part
		end
	end
	local character = player.Character
	assert(portal and character, "not tested: no tier 3 portal or no character")
	fillSlots()
	setEgg(1, "Common")
	player:SetAttribute("IsInFTUE", true) -- keeps the Hot Streak of the player as it is
	character:PivotTo(portal.CFrame)
	requireAny(services.BounceAndEggService).AssignCarriedEgg(player, "test", "Mythic", false)
	player:SetAttribute("EggPickedUpAt", nil)
	local extracted = Extraction.TryExtract(player, portal)
	player:SetAttribute("IsInFTUE", savedAttributes.IsInFTUE)
	player:SetAttribute("InRunZone", false)
	assert(extracted, "not tested: the extraction was refused")
	task.wait(1)
	interact(1)
	local pet = profile.Pets[#profile.Pets]
	local name, rate = pet.Name, pet.CashPerSec
	task.wait(1)
	local same = pet.Name == name and pet.CashPerSec == rate
	return same, `shop pet "{name}" +{rate}/s is "{pet.Name}" +{pet.CashPerSec}/s a second later`
end)

check("S8", function()
	Plot.DepositExtractedEgg(player, "Common", {
		GateTier = 1,
		GateMultiplier = 1,
		ActiveEventId = "KapustochkaMeteorShower",
		StreakWeightMutationMult = 10,
		EndlessWeightMult = 10,
		EndlessHugeSecretMult = 4,
	})
	local inc = profile.Incubators[1]
	local huge = inc.EndlessHugeSecretMult
	-- 10x luck makes the 20 % event mutation and the 1.5 % TITANIC weight certain
	local certain = 0
	local data = deepCopy(inc)
	for _ = 1, 4 do
		local pet = hatch(1, "Common", {
			FromHeist = true,
			GateTier = data.GateTier,
			ActiveEventId = data.ActiveEventId,
			StreakWeightMutationMult = data.StreakWeightMutationMult,
			EndlessWeightMult = data.EndlessWeightMult,
		})
		if
			pet.Mutation == "KapustochkaBlessed"
			and MutationConfig.GetWeightTier(pet.WeightKg).AnnounceServer
		then
			certain += 1
		end
	end
	return certain == 4 and huge == 4,
		`{certain} of 4 hatches show the 10x run luck, HUGE luck saved: {huge}`
end)

check("S9", function()
	fillSlots()
	Plot.AddEggToInventory(player, "Epic", 1)
	Plot.DepositExtractedEgg(player, "Common", {
		GateTier = 1,
		GateMultiplier = 1,
		RemainingShields = 0,
		ActiveEventId = "BrainrotInvasion",
	})
	for slot = 5, 6 do
		profile.Incubators[slot] = { SlotIndex = slot, StartedAt = 0, FinishesAt = 0 }
	end
	interact(5)
	interact(6)
	local gift, heist = profile.Incubators[5], profile.Incubators[6]
	assert(gift.Rarity == "Epic" and heist.Rarity == "Common", "unexpected order of placed eggs")
	local pass = gift.FromHeist ~= true
		and heist.FromHeist == true
		and heist.ActiveEventId == "BrainrotInvasion"
	return pass,
		`given Epic egg counts as heist: {gift.FromHeist}, heist Common egg: {heist.FromHeist} with event {heist.ActiveEventId}`
end)

check("S11", function()
	for index = 1, 10 do
		addPet("Cloud Bunny", "Common", index)
	end
	task.wait(FUSE_WAIT)
	Fuse.TryFuse(player, "Golden")
	Fuse.TryFuse(player, "Golden")
	return #profile.Pets == 6, `a double press left {#profile.Pets} of 10 pets (6 = one fuse)`
end)

check("S12", function()
	local count = 0
	for _, rarity in EggConfig.Order do
		for _, name in EggConfig.GetByRarity(rarity).PetNames do
			if count < 30 then
				profile.DiscoveredPetNames[name] = true
				count += 1
			end
		end
	end
	for index = 1, 20 do
		addPet("Cloud Bunny", "Common", index)
	end
	Plot.EquipBestPets(player)
	-- The same number of pets, but the weakest ones: a team that only the player would pick
	local team: { string } = {}
	for index = 1, #profile.EquippedPetUids do
		team[index] = profile.Pets[index].Uid
	end
	profile.EquippedPetUids = table.clone(team)
	task.wait(ACTION_WAIT)
	Plot.ClaimIndexMilestone(player, "Index_30")
	local after = profile.EquippedPetUids
	local kept = countKept(team, after)
	local gotBest = table.find(after, profile.Pets[20].Uid) ~= nil
	return #team > 0 and kept == #team and #after == #team + 1 and gotBest,
		`{kept} of {#team} hand-picked pets still equipped, {#after} in the team, new slot got the best pet: {gotBest}`
end)

check("S14", function()
	local pet = hatch(2, "Rare")
	local seen, from = describe(pet)
	local missing: { string } = {}
	for _, field in { "Source", "Uid", "BaseName", "BatchId", "BatchIndex", "BatchSize" } do
		if seen[field] == nil then
			table.insert(missing, field)
		end
	end
	if from == "client" and #missing == 0 then
		local chance = EggConfig.GetPetChance(pet.Name)
		if
			seen.Source ~= "Incubator"
			or seen.EggId ~= "Rare"
			or seen.SlotIndex ~= 2
			or seen.Uid ~= pet.Uid
			or seen.Chance ~= chance
		then
			table.insert(missing, "right values")
		end
	end
	return #missing == 0,
		`{from}: missing {if #missing > 0 then table.concat(missing, ", ") else "nothing"}`
end)

check("S14-huge", function()
	assert(EggConfig.GetPetChance ~= nil, "no pet odds: old code sends no chance")
	withForcedRoll("Huge", function()
		return hatch(1, "Epic", { FromHeist = true })
	end)
	local pet = profile.Pets[1]
	assert(pet and pet.IsHuge, "the HUGE roll could not be forced")
	local seen, from = describe(pet)
	local base = EggConfig.GetPetChance(seen.BaseName)
	local right = seen.Chance ~= nil and math.abs(seen.Chance - base * FORCED_HUGE_CHANCE) < 1e-9
	-- The real chance: no SECRET on the first number, HUGE on the second
	local numbers = { 0.999999, 0 }
	local rng = {
		NextNumber = function(): number
			return table.remove(numbers, 1) or 1
		end,
	}
	local _, _, _, chance =
		MutationConfig.RollHugeAndSecret(rng, { FromHeist = true, Rarity = "Epic" })
	local expected = (1 - MutationConfig.BaseSecretChance) * MutationConfig.BaseHugeChance
	return right and chance ~= nil and math.abs(chance - expected) < 1e-9,
		`{from}: base pet {base}, shown for HUGE {seen.Chance} ({FORCED_HUGE_CHANCE} x expected), real HUGE roll {chance}`
end)

-- Three pets in one reward: one batch, exclusive names stay whole, equipped before the reveal is sent
check("S14-batch", function()
	assert(hasRecorder, "not tested: client_recorder.luau is not running")
	local ids: { string } = {}
	for id in RewardConfig.ExclusivePets do
		table.insert(ids, id)
	end
	local rewards: { any } = {}
	for index = 1, 3 do
		rewards[index] = { Kind = "Pet", Label = "Test", Amount = 1, ItemId = ids[index] }
	end
	assert(Rewards.Grant(player, rewards), "the reward was refused")
	local payloads = readMessages("Pupu_EggHatched")
	local good = 0
	for index, seen in payloads do
		if
			seen.Source == "Reward"
			and seen.BatchId == payloads[1].BatchId
			and seen.BatchId ~= nil
			and seen.BatchIndex == index
			and seen.BatchSize == 3
			and seen.AutoEquipped == true
			and seen.BaseName == seen.PetName
			and seen.Chance == nil
		then
			good += 1
		end
	end
	task.wait(OLD_EQUIP_WAIT)
	return good == 3, `{good} of {#payloads} reveals describe the reward correctly`
end)

check("S15", function()
	withForcedRoll("Secret", function()
		return hatch(1, "Epic", { FromHeist = true })
	end)
	local secret = profile.Pets[1]
	assert(secret and secret.IsSecret, "the SECRET roll could not be forced")
	local credit = Plot.GetDiscoveredIndexCount(player)
	-- A HUGE pet from a pack counts for the Index, so the plain pet is not new afterwards
	local loaded = Plot.ReconcileProfile({
		DiscoveredPetNames = { ["HUGE Cloud Bunny"] = true },
	})
	local knowsBase = loaded.DiscoveredPetNames["Cloud Bunny"] == true
	return credit == 0 and knowsBase,
		`Index pets credited for a SECRET: {credit}, HUGE variant marks its base pet: {knowsBase}`
end)

check("S16", function()
	withForcedRoll("Secret", function()
		return hatch(1, "Epic", { FromHeist = true })
	end)
	local pet = profile.Pets[1]
	assert(pet and pet.IsSecret, "the SECRET roll could not be forced")
	local seen, from = describe(pet)
	local pass = pet.Rarity == "Epic"
		and seen.Rarity == "Epic"
		and seen.IsSecret == true
		and seen.BaseName == pet.Name
	return pass,
		`{from}: saved rarity {pet.Rarity}, IsSecret {seen.IsSecret}, BaseName {seen.BaseName}`
end)

check("S17", function()
	for index = 1, 10 do
		local pet = addPet("Cloud Bunny", "Common", index)
		if index <= 6 then
			table.insert(profile.EquippedPetUids, pet.Uid)
		end
	end
	profile.ClaimedIndexMilestones = { Index_30 = true, Index_90 = true }
	local loaded = Plot.ReconcileProfile(deepCopy(profile))
	return #loaded.EquippedPetUids == 6,
		`{#loaded.EquippedPetUids} of 6 pets still equipped after a rejoin (4 slots + 2 from the Index)`
end)

check("S19", function()
	profile.EggInventory.Legendary = 2
	hatch(1, "Common")
	readClient()
	interact(1)
	local stayedEmpty = profile.Incubators[1].Rarity == nil
	local claimPlaces: any = "no ClaimIncubator"
	if claimIncubator ~= nil then
		task.wait(ACTION_WAIT)
		local claim: any = claimIncubator
		claim(player, 2)
		claimPlaces = profile.Incubators[2].Rarity ~= nil
	end
	local told: any = "not recorded"
	if hasRecorder then
		told = #readMessages("Pupu_ProgressionNotice") > 0
	end
	task.wait(HATCH_LOCK_WAIT)
	local placesLater = interact(1) and profile.Incubators[1].Rarity == "Legendary"
	return stayedEmpty and claimPlaces == false and told ~= false and placesLater,
		`second press left the slot empty: {stayedEmpty}, claim places an egg: {claimPlaces}, player told why: {told}, places later: {placesLater}`
end)

-- What the two incubator buttons of the plot window send, with good and with broken values
check("S19-remotes", function()
	assert(hasRecorder, "not tested: client_recorder.luau is not running")
	local claimName, placeName = "Pupu_RequestClaimIncubator", "Pupu_RequestPlaceEggInIncubator"
	profile.EggInventory.Common, profile.EggInventory.Legendary = 1, 1
	setEgg(1, "Common")
	setEgg(2, "Common")
	local function describePlot(): string
		local parts: { string } = { tostring(#profile.Pets) }
		for slot = 1, 6 do
			table.insert(parts, tostring(profile.Incubators[slot].Rarity))
		end
		for _, rarity in EggConfig.Order do
			table.insert(parts, tostring(profile.EggInventory[rarity]))
		end
		return table.concat(parts, ",")
	end

	local before = describePlot()
	local changedBy: string? = nil
	for _, bad in { 0 / 0, math.huge, -1, 0, 99, "1", {}, true } :: { any } do
		for _, remote in { claimName, placeName } do
			fireFromClient(remote, if remote == placeName then { SlotIndex = bad } else bad)
			if describePlot() ~= before then
				changedBy = changedBy or `{remote} with {bad}`
			end
		end
	end
	fireFromClient(placeName, "3")
	fireFromClient(placeName)
	fireFromClient(claimName)
	if describePlot() ~= before then
		changedBy = changedBy or "a remote without a slot"
	end

	-- Placing on a finished egg must not open it, claiming an empty slot must not fill it
	fireFromClient(placeName, { SlotIndex = 1, Rarity = "Common" })
	fireFromClient(claimName, 3)
	local kept = describePlot() == before
	fireFromClient(claimName, 2)
	local opened = #profile.Pets == 1 and profile.Incubators[2].Rarity == nil
	fireFromClient(placeName, { SlotIndex = 3, Rarity = "Common" })
	fireFromClient(placeName, { SlotIndex = 4 })
	local placed = profile.Incubators[3].Rarity == "Common"
		and profile.Incubators[4].Rarity == "Legendary"
	return changedBy == nil and kept and opened and placed,
		`broken values changed something: {changedBy or "no"}, each remote does only its own job: {kept}, claim opens: {opened}, place places: {placed}`
end)

check("S22", function()
	-- A new player with an egg in the bag starts at the hatch step. A second copy of the service, because the real
	-- one remembers who finished the tutorial.
	profile.Cash, profile.BestAltitude, profile.TotalExtractions = 0, 0, 0
	profile.FTUECompleted = false
	profile.EggInventory.Common = 1
	local copy = services.FTUEService:Clone()
	copy.Name = "FTUEServiceTestCopy"
	copy.Parent = services
	local tutorial = requireAny(copy)
	tutorial.Init()
	tutorial.OnPlayerAdded(player)
	task.wait(0.5)
	local steps = readMessages("Pupu_FTUEStateSync")
	local message = steps[#steps]
	profile.FTUECompleted = true
	tutorial.OnPlayerAdded(player) -- hides the tutorial again
	task.wait(0.2)
	tutorial.OnPlayerRemoving(player)
	copy:Destroy()

	local target: any, from = nil, "message to the client"
	if message and message.Step == "HATCH" then
		target = message.TargetPosition
	else
		assert(
			getHatchTarget ~= nil,
			"not tested: this player finished the tutorial, or no client recorder"
		)
		target, from = (getHatchTarget :: any)(player), "function (tutorial already finished)"
	end
	local lobby: any = (Workspace :: any).World.Lobby
	local model = lobby.Plots["Plot_" .. plotIndex]:FindFirstChild("EggIncubator_1", true)
	local distance = (target - model:GetPivot().Position).Magnitude
	return distance < 1,
		string.format("%s: the arrow is %.1f studs from incubator 1", from, distance)
end)

check("S23", function()
	assert(
		Plot.NewPetUid,
		"no shared uid function: old uids repeat for 1 in 9000 pets of the same second"
	)
	local seen: { [string]: boolean } = {}
	local repeated = 0
	for _ = 1, 5000 do
		local uid = newPetUid(player)
		if seen[uid] then
			repeated += 1
		end
		seen[uid] = true
	end
	return repeated == 0, `{repeated} repeats in 5000 uids made in one second`
end)

check("M1", function()
	local function unlock(isNew: boolean): number
		Gamepass.OnPlayerAdded(player) -- forgets the passes, like a new join
		task.wait(0.2)
		Gamepass.GrantEntitlement(player, "InstantHatch", nil, isNew)
		task.wait(0.2)
		return profile.Incubators[1].FinishesAt - os.time()
	end
	setEgg(1, "Common", nil, 1000)
	local purchase = unlock(true)
	local rejoin = unlock(false)
	Gamepass.OnPlayerAdded(player)
	task.wait(0.2)
	for passId, owned in savedPasses do
		if owned then
			Gamepass.GrantEntitlement(player, passId, nil, false)
		end
	end
	task.wait(0.2)
	return purchase > 450 and purchase < 510 and rejoin > purchase - 5,
		`1000 s timer: {purchase} s after a purchase, {rejoin} s after a rejoin with the pass`
end)

check("M2", function()
	addPet("Cloud Bunny", "Common", 1000000)
	withForcedRoll("Huge", function()
		return hatch(1, "Epic", { FromHeist = true })
	end)
	local pet = profile.Pets[2]
	assert(pet and pet.IsHuge, "the HUGE roll could not be forced")
	local seen, from = describe(pet)
	local earns = Plot.GetEffectivePetRateForProfile(profile, pet)
	return seen.CashPerSec == earns, `{from}: shows +{seen.CashPerSec}/s, earns +{earns}/s`
end)

check("M4", function()
	-- A full team of the weakest pets, and two fuses worth of stronger spares
	local team: { string } = {}
	for index = 1, 4 do
		team[index] = addPet("Cloud Bunny", "Common", index).Uid
	end
	profile.EquippedPetUids = table.clone(team)
	local buddy = addPet("Cloud Bunny", "Common", 5)
	profile.ActiveBuddyPetId = buddy.Uid
	for index = 1, 10 do
		local tier = if index <= 5 then index else 11 - index
		addPet("Cloud Bunny", "Common", 10 + index, { Trait = "LuckyAura", TraitTier = tier })
	end
	for _ = 1, 2 do
		task.wait(FUSE_WAIT)
		Fuse.TryFuse(player, "Golden")
	end
	local owned: { string } = {}
	local tiers: { number } = {}
	for _, pet in profile.Pets do
		table.insert(owned, pet.Uid)
		if pet.FuseTier == 1 then
			table.insert(tiers, pet.TraitTier)
		end
	end
	local kept = countKept(team, owned)
	local equipped = countKept(team, profile.EquippedPetUids)
	local buddyKept = table.find(owned, buddy.Uid) ~= nil
	return kept == 4 and equipped == 4 and buddyKept and tiers[1] == 5 and tiers[2] == 5,
		`after two fuses: {kept} of 4 team pets left, {equipped} still equipped, buddy left: {buddyKept}, trait tiers of the fused pets: {table.concat(
			tiers,
			" and "
		)} (5 and 5)`
end)

check("M6", function()
	for _ = 1, 4 do
		table.insert(profile.EquippedPetUids, addPet("Cloud Bunny", "Common", 1000).Uid)
	end
	addPet("Cloud Bunny", "Common", 100)
	local huge = addPet("HUGE Cloud Bunny", "Common", 10, { IsHuge = true })
	Plot.TryUpgradePetSlots(player)
	local pick = table.find(profile.EquippedPetUids, huge.Uid) ~= nil
	return pick and #profile.EquippedPetUids == 5, `the new slot got the best earner (HUGE): {pick}`
end)

check("M7", function()
	local holder = Instance.new("Folder")
	-- "Prismatic Hare" before M18, "Prism Jackalope" since
	local name = ""
	for _, petName in EggConfig.GetByRarity("Mythic").PetNames do
		name = if string.sub(petName, 1, 5) == "Prism" then petName else name
	end
	local plain = VisualBuilder.Build(holder, name, "Mythic")
	local gate = VisualBuilder.Build(holder, "Prismatic " .. name, "Mythic")
	local pass = plain.TierColor == nil and gate.TierColor ~= nil
	local detail =
		`gate finish on "{name}": {plain.TierColor ~= nil}, on its Prismatic Gate variant: {gate.TierColor ~= nil}`
	holder:Destroy()
	return pass, detail
end)

check("M8", function()
	withForcedRoll("Huge", function()
		return hatch(1, "Epic", { FromHeist = true })
	end)
	local pet = profile.Pets[1]
	assert(pet and pet.IsHuge, "the HUGE roll could not be forced")
	local seen, from = describe(pet)
	return seen.PetName == pet.Name and seen.WeightKg == nil and pet.WeightKg ~= nil,
		`{from}: HUGE pet of {pet.WeightKg} kg is shown with weight {seen.WeightKg}`
end)

check("M10", function()
	local id = next(RewardConfig.ExclusivePets)
	Rewards.Grant(player, { { Kind = "Pet", Label = "Test", Amount = 3, ItemId = id } })
	local atOnce = #profile.EquippedPetUids
	task.wait(OLD_EQUIP_WAIT)
	return atOnce == 3, `{atOnce} of 3 reward pets equipped at once`
end)

check("V2", function()
	assert(hasRecorder, "not tested: client_recorder.luau is not running")
	local color = Color3.fromRGB(1, 2, 3)
	Plot.BroadcastServerBanner("TEST BANNER", color)
	local banners = readMessages("Pupu_HeistAlert")
	local banner = banners[#banners] or {}
	return banner.AccentColor == color,
		`AccentColor reached the client: {banner.AccentColor ~= nil}`
end)

check("V8", function()
	setEgg(1, "Common")
	Plot.SyncProfileNow(player)
	local lobby: any = (Workspace :: any).World.Lobby
	local model = lobby.Plots["Plot_" .. plotIndex].EggIncubator_1
	local text = model.EggAnchor.TimerGui.Card.SubLabel.Text
	return string.find(text, "Press E", 1, true) == nil, `the sign says "{text}"`
end)

reset()
for key in table.clone(profile) do
	profile[key] = nil
end
for key, value in savedProfile do
	profile[key] = value
end
for _, name in CHANGED_ATTRIBUTES do
	player:SetAttribute(name, savedAttributes[name])
end
Plot.SyncProfileNow(player)

-- For eval tools that give up before the script is done
Workspace:SetAttribute("ServerBugsReport", game:GetService("HttpService"):JSONEncode(results))

local passed = 0
for _, result in results do
	passed += if result.Pass then 1 else 0
	print(`[server_bugs] {if result.Pass then "PASS" else "FAIL"} {result.Id}: {result.Detail}`)
end
print(`[server_bugs] {passed} of {#results} passed, client recorder: {hasRecorder}`)
return results
