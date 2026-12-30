--!strict
-- [DEV 2] M12-02: Revived DailyQuestService (Order = 44) on PlotAndEconomyService Cash economy!
-- 5 Speedrun-for-Pets Daily Quests (100% English), Cash rewards (scaled for old Rebirth saves), persisted in
-- profile.DailyQuestState & connected to optional GameEventBus + player attribute signals.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local RebirthConfig = require(ConfigFolder:WaitForChild("RebirthConfig") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)
local GameEventBus = require(script.Parent:WaitForChild("GameEventBus") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)

export type SpeedrunDailyQuestDef = {
	Id: string,
	Title: string,
	Description: string,
	Goal: number,
	BaseRewardCash: number,
}

export type PlayerDailyQuestState = {
	UtcDay: number,
	Progress: { [string]: number },
	Claimed: { [string]: boolean },
}

local SECONDS_PER_DAY = 86400
local CLAIM_COOLDOWN_SECONDS = 0.4

local DAILY_QUESTS: { SpeedrunDailyQuestDef } = table.freeze({
	table.freeze({
		Id = "DailyGoldGate",
		Title = "Gold Gate Escapist",
		Description = "Extract an egg through Gold+ Gate (or extract 2 eggs)",
		Goal = 2,
		BaseRewardCash = 2500,
	}),
	table.freeze({
		Id = "DailyHatchEggs",
		Title = "Egg Hatcher",
		Description = "Hatch 5 Sky Eggs in your Safe Home Incubators",
		Goal = 5,
		BaseRewardCash = 1800,
	}),
	table.freeze({
		Id = "DailyStealEgg",
		Title = "PvP Egg Bandit",
		Description = "Steal 1 Egg from a rival runner in PvP",
		Goal = 1,
		BaseRewardCash = 3000,
	}),
	table.freeze({
		Id = "DailyKapustochka",
		Title = "Kapustochka Collector",
		Description = "Collect 10 Kapustochka pickups across the track or events",
		Goal = 10,
		BaseRewardCash = 1500,
	}),
	table.freeze({
		Id = "DailyAltitude",
		Title = "Sky Climber",
		Description = "Reach 1,200m altitude on the Space Jump Pad",
		Goal = 1200,
		BaseRewardCash = 2200,
	}),
})

local QUEST_BY_ID: { [string]: SpeedrunDailyQuestDef } = {}
for _, def in DAILY_QUESTS do
	QUEST_BY_ID[def.Id] = def
end

local lastObservedKapustochka: { [Player]: number } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local globalConnections: { RBXScriptConnection } = {}
local dailyStateSyncRemote: RemoteEvent? = nil

local function getCurrentUtcDay(): number
	return math.floor(os.time() / SECONDS_PER_DAY)
end

local function createFreshDailyState(utcDay: number): PlayerDailyQuestState
	local progress: { [string]: number } = {}
	local claimed: { [string]: boolean } = {}
	for _, def in DAILY_QUESTS do
		progress[def.Id] = 0
		claimed[def.Id] = false
	end
	return {
		UtcDay = utcDay,
		Progress = progress,
		Claimed = claimed,
	}
end

local function getOrRefreshState(player: Player): PlayerDailyQuestState
	local today = getCurrentUtcDay()
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return createFreshDailyState(today)
	end

	local raw = profile.DailyQuestState
	if
		typeof(raw) == "table"
		and typeof(raw.UtcDay) == "number"
		and raw.UtcDay == today
		and typeof(raw.Progress) == "table"
		and typeof(raw.Claimed) == "table"
	then
		for _, def in DAILY_QUESTS do
			if typeof(raw.Progress[def.Id]) ~= "number" then
				raw.Progress[def.Id] = 0
			end
			if typeof(raw.Claimed[def.Id]) ~= "boolean" then
				raw.Claimed[def.Id] = false
			end
		end
		return raw :: PlayerDailyQuestState
	end

	local fresh = createFreshDailyState(today)
	profile.DailyQuestState = fresh
	return fresh
end

local function getScaledReward(player: Player, baseCash: number): number
	local profile = PlotAndEconomyService.GetProfile(player)
	local rebirths = if profile and profile.Rebirths then profile.Rebirths else 0
	return math.floor(baseCash * RebirthConfig.GetCashMultiplier(rebirths) + 0.5)
end

local function syncDailyState(player: Player, toastMessage: string?)
	if not dailyStateSyncRemote or player.Parent ~= Players then
		return
	end
	local state = getOrRefreshState(player)
	local defsPayload = table.create(#DAILY_QUESTS)
	for i, def in DAILY_QUESTS do
		defsPayload[i] = {
			Id = def.Id,
			Title = def.Title,
			Description = def.Description,
			Goal = def.Goal,
			RewardCash = getScaledReward(player, def.BaseRewardCash),
		}
	end

	dailyStateSyncRemote:FireClient(player, {
		UtcDay = state.UtcDay,
		Progress = table.clone(state.Progress),
		Claimed = table.clone(state.Claimed),
		Quests = defsPayload,
		ToastMessage = toastMessage,
	})
end

local DailyQuestService = {
	Order = 44,
	Quests = DAILY_QUESTS,
}

function DailyQuestService.GetState(player: Player): PlayerDailyQuestState
	return getOrRefreshState(player)
end

function DailyQuestService.AddProgress(player: Player, questId: string, amount: number)
	if player.Parent ~= Players or amount <= 0 then
		return
	end
	local def = QUEST_BY_ID[questId]
	if not def then
		return
	end

	local state = getOrRefreshState(player)
	if state.Claimed[questId] then
		return
	end

	local prev = state.Progress[questId] or 0
	if prev >= def.Goal then
		return
	end

	local nextVal = math.min(def.Goal, prev + math.floor(amount))
	if nextVal == prev then
		return
	end

	state.Progress[questId] = nextVal
	local toast = if prev < def.Goal and nextVal >= def.Goal
		then string.format("DAILY QUEST READY: %s! Claim your Cash!", def.Title)
		else nil
	syncDailyState(player, toast)
end

function DailyQuestService.SetMaxProgress(player: Player, questId: string, value: number)
	if player.Parent ~= Players or value <= 0 then
		return
	end
	local def = QUEST_BY_ID[questId]
	if not def then
		return
	end
	local state = getOrRefreshState(player)
	if state.Claimed[questId] then
		return
	end
	local prev = state.Progress[questId] or 0
	local clamped = math.min(def.Goal, math.floor(value))
	if clamped > prev then
		state.Progress[questId] = clamped
		local toast = if prev < def.Goal and clamped >= def.Goal
			then string.format("DAILY QUEST READY: %s! Claim your Cash!", def.Title)
			else nil
		syncDailyState(player, toast)
	end
end

function DailyQuestService.RecordPvpHit(player: Player)
	DailyQuestService.AddProgress(player, "DailyStealEgg", 1)
end

function DailyQuestService.RecordExtraction(player: Player, gateTier: number?)
	local credit = if gateTier == nil or gateTier >= 3 then 1 else 0
	if credit > 0 then
		DailyQuestService.AddProgress(player, "DailyGoldGate", credit)
	end
end

function DailyQuestService.RecordEggHatched(player: Player)
	DailyQuestService.AddProgress(player, "DailyHatchEggs", 1)
end

function DailyQuestService.ClaimQuest(player: Player, questId: string): (boolean, string)
	local def = QUEST_BY_ID[questId]
	if not def then
		return false, "Unknown quest."
	end

	local state = getOrRefreshState(player)
	if state.Claimed[def.Id] then
		syncDailyState(player, "You already claimed this Daily Quest!")
		return false, "Already claimed!"
	end

	local progress = state.Progress[def.Id] or 0
	if progress < def.Goal then
		syncDailyState(player, "Quest not completed yet!")
		return false, "Quest not completed yet!"
	end

	state.Claimed[def.Id] = true
	local reward = getScaledReward(player, def.BaseRewardCash)
	PlotAndEconomyService.AddCash(player, reward)
	GameEventBus.Fire("DailyQuestClaimed", player, def.Id)

	local msg =
		string.format("CLAIMED %s (+%s Cash)!", def.Title, PetMutationConfig.FormatCash(reward))
	syncDailyState(player, msg)
	return true, msg
end

local function onRequestClaimDailyQuest(player: Player, payload: unknown)
	if not RateLimitGuard.Allow(player, "ClaimDailyQuest", CLAIM_COOLDOWN_SECONDS) then
		return
	end
	local questId: unknown = nil
	if typeof(payload) == "table" then
		questId = (payload :: { [string]: unknown }).QuestId
	elseif typeof(payload) == "string" then
		questId = payload
	end
	if not RateLimitGuard.IsValidString(questId, 48) then
		return
	end
	DailyQuestService.ClaimQuest(player, questId :: string)
end

function DailyQuestService.Init()
	dailyStateSyncRemote = Registry.GetOrCreateEvent("DailyStateSync")
	local claimRemote = Registry.GetOrCreateEvent("RequestClaimDailyQuest")
	table.insert(globalConnections, claimRemote.OnServerEvent:Connect(onRequestClaimDailyQuest))

	local stateRemote = Registry.GetOrCreateEvent("RequestDailyState")
	table.insert(
		globalConnections,
		stateRemote.OnServerEvent:Connect(function(player: Player)
			if RateLimitGuard.Allow(player, "RequestDailyState", 0.35) then
				syncDailyState(player, nil)
			end
		end)
	)
end

function DailyQuestService.Start()
	-- Optional GameEventBus integration (connects seamlessly when DEV 1 merges GameEventBus!)
	local busMod = script.Parent:FindFirstChild("GameEventBus")
	if busMod and busMod:IsA("ModuleScript") then
		local ok, bus = pcall(require, busMod)
		if ok and typeof(bus) == "table" and typeof(bus.Connect) == "function" then
			pcall(
				bus.Connect,
				"HeistExtracted",
				function(player: Player, _eggRarity: any, gateTier: any)
					if typeof(player) == "Instance" and player:IsA("Player") then
						local tierNum = if typeof(gateTier) == "number" then gateTier else nil
						DailyQuestService.RecordExtraction(player, tierNum)
					end
				end
			)
			pcall(bus.Connect, "PetHatched", function(player: Player)
				if typeof(player) == "Instance" and player:IsA("Player") then
					DailyQuestService.RecordEggHatched(player)
				end
			end)
			pcall(bus.Connect, "EggStolen", function(thief: Player)
				if typeof(thief) == "Instance" and thief:IsA("Player") then
					DailyQuestService.AddProgress(thief, "DailyStealEgg", 1)
				end
			end)
		end
	end
end

function DailyQuestService.OnPlayerAdded(player: Player)
	task.defer(function()
		if player.Parent ~= Players then
			return
		end
		getOrRefreshState(player)
		local kapAttr = player:GetAttribute("TotalKapustochka")
		lastObservedKapustochka[player] = if typeof(kapAttr) == "number" then kapAttr else 0

		local bestAlt = player:GetAttribute("BestAltitude")
		if typeof(bestAlt) == "number" and bestAlt > 0 then
			DailyQuestService.SetMaxProgress(player, "DailyAltitude", bestAlt)
		end

		local conns: { RBXScriptConnection } = {}
		table.insert(
			conns,
			player:GetAttributeChangedSignal("TotalKapustochka"):Connect(function()
				local cur = player:GetAttribute("TotalKapustochka")
				if typeof(cur) ~= "number" then
					return
				end
				local prev = lastObservedKapustochka[player] or cur
				lastObservedKapustochka[player] = cur
				if cur > prev then
					DailyQuestService.AddProgress(player, "DailyKapustochka", cur - prev)
				end
			end)
		)
		table.insert(
			conns,
			player:GetAttributeChangedSignal("BestAltitude"):Connect(function()
				local cur = player:GetAttribute("BestAltitude")
				if typeof(cur) == "number" and cur > 0 then
					DailyQuestService.SetMaxProgress(player, "DailyAltitude", cur)
				end
			end)
		)
		playerConnections[player] = conns
		syncDailyState(player, nil)
	end)
end

function DailyQuestService.OnPlayerRemoving(player: Player)
	local conns = playerConnections[player]
	if conns then
		for _, conn in conns do
			conn:Disconnect()
		end
		playerConnections[player] = nil
	end
	lastObservedKapustochka[player] = nil
end

function DailyQuestService.OnShutdown()
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)

	for player, conns in playerConnections do
		for _, conn in conns do
			conn:Disconnect()
		end
		playerConnections[player] = nil
	end
end

return table.freeze(DailyQuestService)
