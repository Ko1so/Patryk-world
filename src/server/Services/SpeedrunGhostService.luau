--!strict

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local WorldsData = require(DataFolder:WaitForChild("Worlds") :: ModuleScript)

local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local PlayerStateManager = require(script.Parent:WaitForChild("PlayerStateManager") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)

export type GhostSample = {
	T: number,
	X: number,
	Y: number,
	Z: number,
}

export type GhostRunRecord = {
	WorldId: string,
	BestTime: number,
	Points: { GhostSample },
}

type ActiveRecording = {
	WorldId: string,
	StartClock: number,
	Points: { GhostSample },
}

local DATASTORE_NAME = "PatrykWorld_SpeedrunGhost_v1"
local SAMPLE_INTERVAL_SECONDS = 0.25 -- 4 Hz
local MAX_GHOST_POINTS = 240
local MIN_VALID_POINTS = 2

local savedGhosts: { [Player]: { [string]: GhostRunRecord } } = {}
local activeRecordings: { [Player]: ActiveRecording } = {}
local pendingRecordings: { [Player]: ActiveRecording } = {}
local lastKnownBestTimes: { [Player]: { [string]: number } } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local globalConnections: { RBXScriptConnection } = {}

local dataStore: DataStore? = nil
local memoryFallback = false
local sampleAccumulator = 0

local ghostSyncRemote: RemoteEvent? = nil

local function getCharacterRoot(player: Player): BasePart?
	local char = player.Character
	if not char then
		return nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function round2(n: number): number
	return math.round(n * 100) / 100
end

local function sanitizeSavedGhosts(raw: unknown): { [string]: GhostRunRecord }
	local out: { [string]: GhostRunRecord } = {}
	if typeof(raw) ~= "table" then
		return out
	end

	for worldId, entry in raw :: { [unknown]: unknown } do
		if
			typeof(worldId) == "string"
			and WorldsData.GetById(worldId)
			and typeof(entry) == "table"
		then
			local tbl = entry :: { [string]: unknown }
			local bestTime = tbl.BestTime
			local rawPoints = tbl.Points
			if
				RateLimitGuard.IsFiniteNumber(bestTime)
				and (bestTime :: number) > 0
				and typeof(rawPoints) == "table"
			then
				local points: { GhostSample } = {}
				for _, pt in rawPoints :: { unknown } do
					if #points >= MAX_GHOST_POINTS then
						break
					end
					if typeof(pt) == "table" then
						local p = pt :: { [string]: unknown }
						if
							RateLimitGuard.IsFiniteNumber(p.T)
							and RateLimitGuard.IsFiniteNumber(p.X)
							and RateLimitGuard.IsFiniteNumber(p.Y)
							and RateLimitGuard.IsFiniteNumber(p.Z)
						then
							local vec = Vector3.new(p.X :: number, p.Y :: number, p.Z :: number)
							if RateLimitGuard.IsFiniteVector3(vec) then
								table.insert(points, {
									T = math.max(0, p.T :: number),
									X = vec.X,
									Y = vec.Y,
									Z = vec.Z,
								})
							end
						end
					end
				end

				if #points >= MIN_VALID_POINTS then
					out[worldId] = {
						WorldId = worldId,
						BestTime = bestTime :: number,
						Points = points,
					}
				end
			end
		end
	end

	return out
end

local function loadGhosts(userId: number): { [string]: GhostRunRecord }
	if memoryFallback or not dataStore then
		return {}
	end

	local key = string.format("ghost_%d", userId)
	local ok, result = pcall(function()
		return (dataStore :: DataStore):GetAsync(key)
	end)
	if not ok then
		local errStr = tostring(result)
		if RunService:IsStudio() and string.find(errStr, "API", 1, true) then
			memoryFallback = true
		end
		return {}
	end

	return sanitizeSavedGhosts(result)
end

local function saveGhosts(userId: number, records: { [string]: GhostRunRecord })
	if memoryFallback or not dataStore then
		return
	end

	local key = string.format("ghost_%d", userId)
	local ok, err = pcall(function()
		(dataStore :: DataStore):SetAsync(key, records)
	end)
	if not ok then
		local errStr = tostring(err)
		if RunService:IsStudio() and string.find(errStr, "API", 1, true) then
			memoryFallback = true
		end
	end
end

local function sendGhostToClient(player: Player, worldId: string, isNewRecord: boolean)
	if not ghostSyncRemote or player.Parent ~= Players then
		return
	end

	local playerGhosts = savedGhosts[player]
	local record = if playerGhosts then playerGhosts[worldId] else nil

	if record then
		ghostSyncRemote:FireClient(player, {
			WorldId = worldId,
			HasGhost = true,
			BestTime = record.BestTime,
			Points = record.Points,
			IsNewRecord = isNewRecord,
		})
	else
		ghostSyncRemote:FireClient(player, {
			WorldId = worldId,
			HasGhost = false,
			BestTime = nil,
			Points = {},
			IsNewRecord = false,
		})
	end
end

local function appendSample(rec: ActiveRecording, player: Player)
	if #rec.Points >= MAX_GHOST_POINTS then
		return
	end
	local root = getCharacterRoot(player)
	if not root then
		return
	end
	local pos = root.Position
	if not RateLimitGuard.IsFiniteVector3(pos) then
		return
	end

	table.insert(rec.Points, {
		T = round2(math.max(0, os.clock() - rec.StartClock)),
		X = round2(pos.X),
		Y = round2(pos.Y),
		Z = round2(pos.Z),
	})
end

local function startRecording(player: Player, worldId: string)
	local runStart = PlayerStateManager.GetRunStartTime(player) or os.clock()
	local rec: ActiveRecording = {
		WorldId = worldId,
		StartClock = runStart,
		Points = {},
	}
	appendSample(rec, player)
	activeRecordings[player] = rec
	pendingRecordings[player] = rec
	sendGhostToClient(player, worldId, false)
end

local SpeedrunGhostService = {
	Order = 35,
}

function SpeedrunGhostService.GetBestGhost(player: Player, worldId: string): GhostRunRecord?
	local playerGhosts = savedGhosts[player]
	return if playerGhosts then playerGhosts[worldId] else nil
end

function SpeedrunGhostService.CommitRunIfBest(
	player: Player,
	worldId: string,
	elapsedSeconds: number
): boolean
	if not WorldsData.GetById(worldId) then
		return false
	end
	if not RateLimitGuard.IsFiniteNumber(elapsedSeconds) or elapsedSeconds <= 0 then
		return false
	end

	local rec = pendingRecordings[player] or activeRecordings[player]
	if not rec or rec.WorldId ~= worldId then
		return false
	end

	appendSample(rec, player)
	if #rec.Points < MIN_VALID_POINTS then
		return false
	end

	local playerGhosts = savedGhosts[player]
	if not playerGhosts then
		playerGhosts = {}
		savedGhosts[player] = playerGhosts
	end

	local existing = playerGhosts[worldId]
	if existing and elapsedSeconds >= existing.BestTime then
		return false
	end

	local newRecord: GhostRunRecord = {
		WorldId = worldId,
		BestTime = round2(elapsedSeconds),
		Points = rec.Points,
	}
	playerGhosts[worldId] = newRecord
	pendingRecordings[player] = nil
	activeRecordings[player] = nil

	player:SetAttribute("GhostPB_" .. worldId, newRecord.BestTime)
	player:SetAttribute("GhostPointCount_" .. worldId, #newRecord.Points)

	sendGhostToClient(player, worldId, true)
	task.spawn(saveGhosts, player.UserId, playerGhosts)
	return true
end

local function checkProfileForNewBestTimes(player: Player)
	local profile = PlayerDataService.GetProfile(player)
	if not profile then
		return
	end

	local known = lastKnownBestTimes[player]
	if not known then
		known = {}
		lastKnownBestTimes[player] = known
	end

	for worldId, bestTime in profile.BestTimes do
		local prev = known[worldId]
		if prev == nil or bestTime < prev then
			known[worldId] = bestTime
			SpeedrunGhostService.CommitRunIfBest(player, worldId, bestTime)
		end
	end
end

local function onPlayerStateOrWorldChanged(player: Player)
	checkProfileForNewBestTimes(player)

	local state = PlayerStateManager.GetState(player)
	local worldId = PlayerStateManager.GetWorldId(player)

	if state == "Parkour" and WorldsData.GetById(worldId) then
		local runStart = PlayerStateManager.GetRunStartTime(player)
		if runStart ~= nil then
			local current = activeRecordings[player]
			if not current or current.WorldId ~= worldId or current.StartClock ~= runStart then
				startRecording(player, worldId)
			end
		else
			-- Returned to parkour after boss fight without a fresh run timer
			activeRecordings[player] = nil
		end
	elseif state == "BossFight" then
		-- Freeze parkour trace as pending until BossFight finishes and updates PB
		local current = activeRecordings[player]
		if current then
			appendSample(current, player)
			pendingRecordings[player] = current
			activeRecordings[player] = nil
		end
	else
		activeRecordings[player] = nil
		pendingRecordings[player] = nil
	end
end

local function onRequestSpeedrunGhost(player: Player, payload: unknown)
	if not RateLimitGuard.Allow(player, "RequestSpeedrunGhost", 0.4) then
		return
	end
	if typeof(payload) ~= "table" then
		return
	end

	local worldId = (payload :: { [string]: unknown }).WorldId
	if
		not RateLimitGuard.IsValidString(worldId, 32) or not WorldsData.GetById(worldId :: string)
	then
		return
	end

	sendGhostToClient(player, worldId :: string, false)
end

local function stepSampling(dt: number)
	sampleAccumulator += dt
	if sampleAccumulator < SAMPLE_INTERVAL_SECONDS then
		return
	end
	sampleAccumulator = 0

	for player, rec in activeRecordings do
		if player.Parent == Players and PlayerStateManager.GetState(player) == "Parkour" then
			appendSample(rec, player)
		else
			activeRecordings[player] = nil
		end
	end
end

function SpeedrunGhostService.Init()
	ghostSyncRemote = Registry.GetOrCreateEvent("SpeedrunGhostSync")
	local reqRemote = Registry.GetOrCreateEvent("RequestSpeedrunGhost")
	table.insert(globalConnections, reqRemote.OnServerEvent:Connect(onRequestSpeedrunGhost))

	local ok, storeOrErr = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok and storeOrErr then
		dataStore = storeOrErr :: DataStore
	else
		memoryFallback = true
	end
end

function SpeedrunGhostService.Start()
	table.insert(globalConnections, RunService.Heartbeat:Connect(stepSampling))
end

function SpeedrunGhostService.OnPlayerAdded(player: Player)
	local loaded = loadGhosts(player.UserId)
	if player.Parent ~= Players then
		return
	end
	savedGhosts[player] = loaded

	local known: { [string]: number } = {}
	local profile = PlayerDataService.GetProfile(player)
	if profile then
		for worldId, bestTime in profile.BestTimes do
			known[worldId] = bestTime
		end
	end
	lastKnownBestTimes[player] = known

	for worldId, record in loaded do
		player:SetAttribute("GhostPB_" .. worldId, record.BestTime)
		player:SetAttribute("GhostPointCount_" .. worldId, #record.Points)
	end

	local conns: { RBXScriptConnection } = {}
	table.insert(
		conns,
		player:GetAttributeChangedSignal("GameState"):Connect(function()
			onPlayerStateOrWorldChanged(player)
		end)
	)
	table.insert(
		conns,
		player:GetAttributeChangedSignal("CurrentWorldId"):Connect(function()
			onPlayerStateOrWorldChanged(player)
		end)
	)
	playerConnections[player] = conns
end

function SpeedrunGhostService.OnPlayerRemoving(player: Player)
	local conns = playerConnections[player]
	if conns then
		for _, conn in conns do
			conn:Disconnect()
		end
		playerConnections[player] = nil
	end

	local records = savedGhosts[player]
	savedGhosts[player] = nil
	activeRecordings[player] = nil
	pendingRecordings[player] = nil
	lastKnownBestTimes[player] = nil

	if records and next(records) ~= nil then
		saveGhosts(player.UserId, records)
	end
end

function SpeedrunGhostService.OnShutdown()
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)
end

return table.freeze(SpeedrunGhostService)
