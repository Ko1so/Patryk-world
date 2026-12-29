--!strict
-- M11-07c: 3D Giant Lobby Leaderboards & Live Top-3 Avatar Statues Service (Order = 21).
-- Refreshes Board_TopRichest, Board_TopAltitude & Board_TopSupporters every 30s using
-- OrderedDataStores (with instant live-server fallback in Studio) and spawns real 3D player
-- avatar statues onto the 3-step ChampionPodium (#1 Gold, #2 Silver, #3 Bronze)!

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)
local DevProductService = require(script.Parent:WaitForChild("DevProductService") :: ModuleScript)

type LeaderEntry = {
	UserId: number,
	Name: string,
	Value: number,
}

local REFRESH_INTERVAL_SECONDS = 30
local NAME_CACHE: { [number]: string } = {}
local spawnedStatues: { [number]: Model } = {}
local statueUserIds: { [number]: number } = {}
local running = false

local stores: { [string]: OrderedDataStore? } = {
	TopRichest = nil,
	TopAltitude = nil,
	TopSupporters = nil,
}
local useLiveFallback = false

local function isStudioApiBlockedError(err: unknown): boolean
	if RunService:IsStudio() then
		return true
	end
	local msg = string.lower(tostring(err))
	return string.find(msg, "studio access", 1, true) ~= nil
		or string.find(msg, "studioaccesstoapisnotallowed", 1, true) ~= nil
		or string.find(msg, "not allowed", 1, true) ~= nil
end

local function formatCompact(n: number): string
	if n >= 1_000_000_000 then
		return string.format("%.1fB", n / 1_000_000_000)
	elseif n >= 1_000_000 then
		return string.format("%.1fM", n / 1_000_000)
	elseif n >= 1_000 then
		return string.format("%.1fK", n / 1_000)
	end
	return tostring(math.floor(n))
end

local function resolveUsername(userId: number): string
	if NAME_CACHE[userId] then
		return NAME_CACHE[userId]
	end
	local live = Players:GetPlayerByUserId(userId)
	if live then
		NAME_CACHE[userId] = live.DisplayName
		return live.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local resolved = if ok and typeof(name) == "string"
		then name
		else "Player #" .. tostring(userId)
	NAME_CACHE[userId] = resolved
	return resolved
end

local function updateBoardGui(
	boardPart: Instance?,
	entries: { LeaderEntry },
	prefix: string,
	suffix: string
)
	if not boardPart then
		return
	end
	local surf = boardPart:FindFirstChild("BoardSurface")
	local bg = if surf then surf:FindFirstChild("Bg") else nil
	local rows = if bg then bg:FindFirstChild("Rows") else nil
	if not rows then
		return
	end

	for rank = 1, 8 do
		local row = rows:FindFirstChild("Row_" .. tostring(rank))
		if row and row:IsA("TextLabel") then
			local e = entries[rank]
			if e then
				row.Text = string.format(
					" #%d  %s  —  %s%s%s",
					rank,
					e.Name,
					prefix,
					formatCompact(e.Value),
					suffix
				)
			else
				row.Text = string.format(" #%d  ---", rank)
			end
		end
	end
end

local function updatePodiumStatue(podium: Instance, rank: number, entry: LeaderEntry?)
	local step = podium:FindFirstChild("PodiumStep_" .. tostring(rank))
	if not step or not step:IsA("BasePart") then
		return
	end
	local targetUid = if entry then entry.UserId else 0
	if statueUserIds[rank] == targetUid then
		return
	end

	if spawnedStatues[rank] then
		spawnedStatues[rank]:Destroy()
		spawnedStatues[rank] = nil
	end
	statueUserIds[rank] = targetUid
	if targetUid <= 0 then
		return
	end

	task.spawn(function()
		local ok, rig = pcall(function()
			return Players:CreateHumanoidModelFromUserIdAsync(targetUid)
		end)
		if not ok or not rig or not rig:IsA("Model") or not step.Parent then
			return
		end
		if statueUserIds[rank] ~= targetUid then
			rig:Destroy()
			return
		end

		rig.Name = "ChampionStatue_" .. tostring(rank)
		for _, desc in rig:GetDescendants() do
			if desc:IsA("BasePart") then
				desc.Anchored = true
				desc.CanCollide = false
				desc.CanTouch = false
				desc.CanQuery = false
			elseif desc:IsA("Script") or desc:IsA("LocalScript") then
				desc:Destroy()
			end
		end
		local hum = rig:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end

		local topY = step.Position.Y + step.Size.Y * 0.5
		-- Face North (-Z) straight toward Spawn & Standing Patrik!
		rig:PivotTo(CFrame.new(step.Position.X, topY + 2.8, step.Position.Z))
		rig.Parent = podium
		spawnedStatues[rank] = rig
	end)
end

local function buildLiveServerEntries(metric: "Cash" | "Altitude" | "Supporters"): { LeaderEntry }
	local list: { LeaderEntry } = {}
	for _, player in Players:GetPlayers() do
		local profile = PlotAndEconomyService.GetProfile(player)
		local val = 0
		if metric == "Cash" and profile then
			val = profile.Cash
		elseif metric == "Altitude" and profile then
			val = profile.BestAltitude
		elseif metric == "Supporters" then
			val = DevProductService.GetSupporterTotal(player.UserId)
		end
		table.insert(list, {
			UserId = player.UserId,
			Name = player.DisplayName,
			Value = val,
		})
	end
	table.sort(list, function(a, b)
		return a.Value > b.Value
	end)
	return list
end

local function queryOrderedBoard(
	storeKey: string,
	metric: "Cash" | "Altitude" | "Supporters"
): { LeaderEntry }
	local store = stores[storeKey]
	if useLiveFallback or not store then
		return buildLiveServerEntries(metric)
	end

	-- Push current server players' latest stats first
	for _, player in Players:GetPlayers() do
		local profile = PlotAndEconomyService.GetProfile(player)
		local val = 0
		if metric == "Cash" and profile then
			val = math.floor(profile.Cash)
		elseif metric == "Altitude" and profile then
			val = math.floor(profile.BestAltitude)
		elseif metric == "Supporters" then
			val = math.floor(DevProductService.GetSupporterTotal(player.UserId))
		end
		if val > 0 then
			local ok, err = pcall(function()
				store:SetAsync("u_" .. tostring(player.UserId), val)
			end)
			if not ok and isStudioApiBlockedError(err) then
				useLiveFallback = true
				return buildLiveServerEntries(metric)
			end
		end
	end

	local ok, pages = pcall(function()
		return store:GetSortedAsync(false, 8)
	end)
	if not ok or not pages then
		if isStudioApiBlockedError(pages) then
			useLiveFallback = true
		end
		return buildLiveServerEntries(metric)
	end

	local entries: { LeaderEntry } = {}
	for _, row in pages:GetCurrentPage() do
		local uid = tonumber(string.match(tostring(row.key), "%d+")) or 0
		if uid > 0 then
			table.insert(entries, {
				UserId = uid,
				Name = resolveUsername(uid),
				Value = tonumber(row.value) or 0,
			})
		end
	end
	if #entries == 0 then
		return buildLiveServerEntries(metric)
	end
	return entries
end

local function refreshAllLeaderboards()
	local world = Workspace:FindFirstChild("World")
	local lobby = if world then world:FindFirstChild("Lobby") else nil
	local plaza = if lobby then lobby:FindFirstChild("M11_ConversionPlaza") else nil
	local folder = if plaza then plaza:FindFirstChild("LobbyLeaderboards") else nil
	if not folder then
		return
	end

	local richest = queryOrderedBoard("TopRichest", "Cash")
	local altitude = queryOrderedBoard("TopAltitude", "Altitude")
	local supporters = queryOrderedBoard("TopSupporters", "Supporters")

	updateBoardGui(folder:FindFirstChild("Board_TopRichest"), richest, "$", "")
	updateBoardGui(folder:FindFirstChild("Board_TopAltitude"), altitude, "", "m")
	updateBoardGui(folder:FindFirstChild("Board_TopSupporters"), supporters, "R$ ", "")

	local podium = folder:FindFirstChild("ChampionPodium")
	if podium then
		for rank = 1, 3 do
			updatePodiumStatue(podium, rank, richest[rank])
		end
	end
end

local LobbyLeaderboardService = {
	Order = 21,
}

function LobbyLeaderboardService.Init()
	local defs = {
		TopRichest = "Pupu_LB_Richest_v1",
		TopAltitude = "Pupu_LB_Altitude_v1",
		TopSupporters = "Pupu_LB_Supporters_v1",
	}
	for k, dsName in defs do
		local ok, ds = pcall(function()
			return DataStoreService:GetOrderedDataStore(dsName)
		end)
		if ok and ds then
			stores[k] = ds
		else
			useLiveFallback = true
		end
	end
end

function LobbyLeaderboardService.Start()
	if running then
		return
	end
	running = true
	task.spawn(function()
		task.wait(2.5)
		while running do
			refreshAllLeaderboards()
			task.wait(REFRESH_INTERVAL_SECONDS)
		end
	end)
end

function LobbyLeaderboardService.OnShutdown()
	running = false
	for rank, model in spawnedStatues do
		if model.Parent then
			model:Destroy()
		end
		spawnedStatues[rank] = nil
	end
end

return table.freeze(LobbyLeaderboardService)
