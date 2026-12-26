--!strict

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)

export type LeaderboardEntry = {
	Rank: number,
	UserId: number,
	DisplayName: string,
	Value: number,
	Formatted: string,
}

export type LeaderboardSnapshot = {
	W1Best: { LeaderboardEntry },
	W2Best: { LeaderboardEntry },
	BossRush: { LeaderboardEntry },
}

local STORE_W1 = "PatrykWorld_LB_W1Best_v1"
local STORE_W2 = "PatrykWorld_LB_W2Best_v1"
local STORE_RUSH = "PatrykWorld_LB_BossRush_v1"
local TOP_LIMIT = 10
local REFRESH_INTERVAL_SECONDS = 60
local REQUEST_COOLDOWN_SECONDS = 1.0

local stores: { [string]: OrderedDataStore } = {}
local memoryBoards: { [string]: { [number]: number } } = {
	W1Best = {},
	W2Best = {},
	BossRush = {},
}
local nameCache: { [number]: string } = {}
local cachedSnapshot: LeaderboardSnapshot = {
	W1Best = {},
	W2Best = {},
	BossRush = {},
}

local memoryFallback = false
local shuttingDown = false
local refreshThread: thread? = nil
local globalConnections: { RBXScriptConnection } = {}
local leaderboardsUpdatedRemote: RemoteEvent? = nil

local function resolveDisplayName(userId: number): string
	local cached = nameCache[userId]
	if cached then
		return cached
	end

	local online = Players:GetPlayerByUserId(userId)
	if online then
		nameCache[userId] = online.DisplayName
		return online.DisplayName
	end

	local ok, result = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and typeof(result) == "string" and result ~= "" then
		nameCache[userId] = result
		return result
	end

	return string.format("Player_%d", userId)
end

local function formatBoardValue(boardKey: string, value: number): string
	if boardKey == "BossRush" then
		return string.format("Aalto %d", value)
	end
	return string.format("%.2fs", value / 1000)
end

local function buildMemoryBoardList(boardKey: string, isAscending: boolean): { LeaderboardEntry }
	local raw = memoryBoards[boardKey]
	local pairsList: { { UserId: number, Value: number } } = {}
	for userId, value in raw do
		table.insert(pairsList, { UserId = userId, Value = value })
	end

	table.sort(pairsList, function(a, b): boolean
		if a.Value ~= b.Value then
			if isAscending then
				return a.Value < b.Value
			end
			return a.Value > b.Value
		end
		return a.UserId < b.UserId
	end)

	local entries: { LeaderboardEntry } = {}
	local count = math.min(TOP_LIMIT, #pairsList)
	for rank = 1, count do
		local item = pairsList[rank]
		table.insert(entries, {
			Rank = rank,
			UserId = item.UserId,
			DisplayName = resolveDisplayName(item.UserId),
			Value = item.Value,
			Formatted = formatBoardValue(boardKey, item.Value),
		})
	end
	return entries
end

local function fetchBoard(boardKey: string, isAscending: boolean): { LeaderboardEntry }
	local store = stores[boardKey]
	if memoryFallback or not store then
		return buildMemoryBoardList(boardKey, isAscending)
	end

	local ok, pagesOrErr = pcall(function()
		return store:GetSortedAsync(isAscending, TOP_LIMIT)
	end)
	if not ok or not pagesOrErr then
		if RunService:IsStudio() then
			memoryFallback = true
		end
		return buildMemoryBoardList(boardKey, isAscending)
	end

	local page = (pagesOrErr :: DataStorePages):GetCurrentPage()
	local entries: { LeaderboardEntry } = {}
	for rank, item in page do
		local uid = tonumber(string.match(tostring(item.key), "%d+")) or 0
		local val = tonumber(item.value) or 0
		table.insert(entries, {
			Rank = rank,
			UserId = uid,
			DisplayName = resolveDisplayName(uid),
			Value = val,
			Formatted = formatBoardValue(boardKey, val),
		})
	end
	return entries
end

local function refreshAllBoards()
	cachedSnapshot = {
		W1Best = fetchBoard("W1Best", true),
		W2Best = fetchBoard("W2Best", true),
		BossRush = fetchBoard("BossRush", false),
	}

	if leaderboardsUpdatedRemote then
		leaderboardsUpdatedRemote:FireAllClients(cachedSnapshot)
	end
end

local function recordScore(boardKey: string, userId: number, intValue: number, isAscending: boolean)
	local board = memoryBoards[boardKey]
	local existing = board[userId]
	local isBetter = existing == nil
		or (if isAscending then intValue < existing else intValue > existing)
	if not isBetter then
		return
	end

	board[userId] = intValue

	local store = stores[boardKey]
	if not memoryFallback and store then
		task.spawn(function()
			local ok = pcall(function()
				store:SetAsync(string.format("u_%d", userId), intValue)
			end)
			if not ok and RunService:IsStudio() then
				memoryFallback = true
			end
		end)
	end
end

local LeaderboardService = {
	Order = 48,
}

function LeaderboardService.GetSnapshot(): LeaderboardSnapshot
	return cachedSnapshot
end

function LeaderboardService.SubmitSpeedrunTime(
	player: Player,
	worldId: string,
	elapsedSeconds: number
)
	if not RateLimitGuard.IsFiniteNumber(elapsedSeconds) or elapsedSeconds <= 0 then
		return
	end

	local boardKey = if worldId == "World1"
		then "W1Best"
		elseif worldId == "World2" then "W2Best"
		else nil
	if not boardKey then
		return
	end

	nameCache[player.UserId] = player.DisplayName
	local millis = math.max(1, math.round(elapsedSeconds * 1000))
	recordScore(boardKey, player.UserId, millis, true)

	if memoryFallback then
		cachedSnapshot[boardKey] = buildMemoryBoardList(boardKey, true)
	end
end

function LeaderboardService.SubmitBossRushWave(player: Player, wave: number)
	if not RateLimitGuard.IsFiniteInt(wave) or wave <= 0 then
		return
	end

	nameCache[player.UserId] = player.DisplayName
	recordScore("BossRush", player.UserId, wave, false)

	if memoryFallback then
		cachedSnapshot.BossRush = buildMemoryBoardList("BossRush", false)
	end
end

local function onRequestLeaderboards(player: Player, _payload: unknown)
	if not RateLimitGuard.Allow(player, "RequestLeaderboards", REQUEST_COOLDOWN_SECONDS) then
		return
	end

	if leaderboardsUpdatedRemote and player.Parent == Players then
		leaderboardsUpdatedRemote:FireClient(player, cachedSnapshot)
	end
end

function LeaderboardService.Init()
	leaderboardsUpdatedRemote = Registry.GetOrCreateEvent("LeaderboardsUpdated")
	local reqRemote = Registry.GetOrCreateEvent("RequestLeaderboards")
	table.insert(globalConnections, reqRemote.OnServerEvent:Connect(onRequestLeaderboards))

	local defs = {
		W1Best = STORE_W1,
		W2Best = STORE_W2,
		BossRush = STORE_RUSH,
	}
	for key, storeName in defs do
		local ok, storeOrErr = pcall(function()
			return DataStoreService:GetOrderedDataStore(storeName)
		end)
		if ok and storeOrErr then
			stores[key] = storeOrErr :: OrderedDataStore
		else
			memoryFallback = true
		end
	end
end

function LeaderboardService.Start()
	if refreshThread then
		return
	end

	refreshThread = task.spawn(function()
		refreshAllBoards()
		while not shuttingDown do
			task.wait(REFRESH_INTERVAL_SECONDS)
			if shuttingDown then
				break
			end
			refreshAllBoards()
		end
	end)
end

function LeaderboardService.OnPlayerAdded(player: Player)
	nameCache[player.UserId] = player.DisplayName
	local profile = PlayerDataService.GetProfile(player)
	if profile then
		if profile.BestTimes.World1 then
			LeaderboardService.SubmitSpeedrunTime(player, "World1", profile.BestTimes.World1)
		end
		if profile.BestTimes.World2 then
			LeaderboardService.SubmitSpeedrunTime(player, "World2", profile.BestTimes.World2)
		end
		if profile.BestBossRushWave > 0 then
			LeaderboardService.SubmitBossRushWave(player, profile.BestBossRushWave)
		end
	end

	if leaderboardsUpdatedRemote and player.Parent == Players then
		leaderboardsUpdatedRemote:FireClient(player, cachedSnapshot)
	end
end

function LeaderboardService.OnPlayerRemoving(_player: Player) end

function LeaderboardService.OnShutdown()
	shuttingDown = true
	if refreshThread then
		task.cancel(refreshThread)
		refreshThread = nil
	end
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)
end

return table.freeze(LeaderboardService)
