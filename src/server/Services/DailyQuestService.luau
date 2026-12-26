--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local DailyRewards = require(DataFolder:WaitForChild("DailyRewards") :: ModuleScript)

local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)

export type PlayerDailyQuestState = {
	UtcDay: number,
	Progress: { [string]: number },
	Claimed: { [string]: boolean },
}

local SECONDS_PER_DAY = 86400
local CLAIM_COOLDOWN_SECONDS = 0.4

local dailyStates: { [Player]: PlayerDailyQuestState } = {}
local lastObservedCoins: { [Player]: number } = {}
local lastObservedBossKills: { [Player]: number } = {}
local ignoreNextCoinIncrease: { [Player]: boolean } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local globalConnections: { RBXScriptConnection } = {}

local dailyStateSyncRemote: RemoteEvent? = nil

local function getCurrentUtcDay(): number
	return math.floor(os.time() / SECONDS_PER_DAY)
end

local function createFreshDailyState(utcDay: number): PlayerDailyQuestState
	local progress: { [string]: number } = {}
	local claimed: { [string]: boolean } = {}
	for _, def in DailyRewards.DailyQuests do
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
	local current = dailyStates[player]
	if not current or current.UtcDay ~= today then
		current = createFreshDailyState(today)
		dailyStates[player] = current
	end
	return current
end

local function countTotalBossKills(player: Player): number
	local profile = PlayerDataService.GetProfile(player)
	if not profile then
		return 0
	end
	local total = 0
	for _, count in profile.DefeatedBosses do
		total += count
	end
	return total
end

local function syncDailyState(player: Player)
	if not dailyStateSyncRemote or player.Parent ~= Players then
		return
	end

	local state = getOrRefreshState(player)
	local nextFree = player:GetAttribute("NextFreeSpinAt")
	dailyStateSyncRemote:FireClient(player, {
		UtcDay = state.UtcDay,
		Progress = state.Progress,
		Claimed = state.Claimed,
		NextFreeSpinAt = if typeof(nextFree) == "number" then nextFree else 0,
	})
end

local DailyQuestService = {
	Order = 44,
}

function DailyQuestService.GetState(player: Player): PlayerDailyQuestState
	return getOrRefreshState(player)
end

function DailyQuestService.AddProgress(player: Player, questId: string, amount: number)
	if player.Parent ~= Players or amount <= 0 then
		return
	end

	local def = DailyRewards.GetQuestById(questId)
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
	if prev < def.Goal and nextVal >= def.Goal then
		PlayerDataService.SendToast(
			player,
			"Reward",
			string.format("Päivätehtävä valmis: %s! Lunasta palkinto!", def.Title)
		)
	end
	syncDailyState(player)
end

function DailyQuestService.RecordPvpHit(player: Player)
	DailyQuestService.AddProgress(player, "DailyPvp", 1)
end

function DailyQuestService.RecordBossDefeat(player: Player)
	DailyQuestService.AddProgress(player, "DailyBoss", 1)
end

local function onRequestClaimDailyQuest(player: Player, payload: unknown)
	if not RateLimitGuard.Allow(player, "ClaimDailyQuest", CLAIM_COOLDOWN_SECONDS) then
		return
	end
	if typeof(payload) ~= "table" then
		return
	end

	local questId = (payload :: { [string]: unknown }).QuestId
	if not RateLimitGuard.IsValidString(questId, 48) then
		return
	end

	local def = DailyRewards.GetQuestById(questId :: string)
	if not def then
		return
	end

	local state = getOrRefreshState(player)
	if state.Claimed[def.Id] then
		PlayerDataService.SendToast(player, "Info", "Olet jo lunastanut tämän päivätehtävän!")
		return
	end

	local progress = state.Progress[def.Id] or 0
	if progress < def.Goal then
		PlayerDataService.SendToast(player, "Error", "Tehtävä ei ole vielä valmis!")
		return
	end

	state.Claimed[def.Id] = true
	ignoreNextCoinIncrease[player] = true
	PlayerDataService.AddCoins(player, def.RewardCoins)
	ignoreNextCoinIncrease[player] = nil
	lastObservedCoins[player] = (player:GetAttribute("Coins") :: number?) or 0

	PlayerDataService.SendToast(
		player,
		"Reward",
		string.format("Lunastettu: %s (+%d kolikkoa)!", def.Title, def.RewardCoins)
	)
	syncDailyState(player)
end

function DailyQuestService.Init()
	dailyStateSyncRemote = Registry.GetOrCreateEvent("DailyStateSync")
	local claimRemote = Registry.GetOrCreateEvent("RequestClaimDailyQuest")
	table.insert(globalConnections, claimRemote.OnServerEvent:Connect(onRequestClaimDailyQuest))
end

function DailyQuestService.Start() end

function DailyQuestService.OnPlayerAdded(player: Player)
	getOrRefreshState(player)
	lastObservedCoins[player] = (player:GetAttribute("Coins") :: number?) or 0
	lastObservedBossKills[player] = countTotalBossKills(player)

	local conns: { RBXScriptConnection } = {}
	table.insert(
		conns,
		player:GetAttributeChangedSignal("Coins"):Connect(function()
			local currentCoins = player:GetAttribute("Coins")
			if typeof(currentCoins) ~= "number" then
				return
			end
			local prev = lastObservedCoins[player] or currentCoins
			lastObservedCoins[player] = currentCoins

			if ignoreNextCoinIncrease[player] then
				return
			end
			local delta = currentCoins - prev
			if delta > 0 then
				DailyQuestService.AddProgress(player, "DailyCoins", delta)
			end
		end)
	)

	table.insert(
		conns,
		player:GetAttributeChangedSignal("ActiveBossId"):Connect(function()
			local totalKills = countTotalBossKills(player)
			local prevKills = lastObservedBossKills[player] or totalKills
			if totalKills > prevKills then
				lastObservedBossKills[player] = totalKills
				DailyQuestService.AddProgress(player, "DailyBoss", totalKills - prevKills)
			end
		end)
	)

	playerConnections[player] = conns
	syncDailyState(player)
end

function DailyQuestService.OnPlayerRemoving(player: Player)
	local conns = playerConnections[player]
	if conns then
		for _, conn in conns do
			conn:Disconnect()
		end
		playerConnections[player] = nil
	end
	dailyStates[player] = nil
	lastObservedCoins[player] = nil
	lastObservedBossKills[player] = nil
	ignoreNextCoinIncrease[player] = nil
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
