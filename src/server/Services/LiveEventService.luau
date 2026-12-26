--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)
local StatService = require(script.Parent:WaitForChild("StatService") :: ModuleScript)

export type LiveEventId = "None" | "KapustochkaRain" | "PhonkFever2x"

type LiveEventDef = {
	Id: LiveEventId,
	Title: string,
	Subtitle: string,
	Quote: string,
	CoinMultiplier: number,
	ExtraWalkSpeed: number,
}

local EVENT_INTERVAL_SECONDS = 480 -- 8 minutes between server-wide events
local INITIAL_DELAY_SECONDS = if RunService:IsStudio() then 45 else 120
local DEFAULT_EVENT_DURATION = 90
local MAX_RAIN_DROPS = 12
local DROP_FOLDER_NAME = "LiveEventDrops"

local EVENT_DEFS: { [LiveEventId]: LiveEventDef } = {
	KapustochkaRain = table.freeze({
		Id = "KapustochkaRain",
		Title = "KAPUSTOCHKA RAIN",
		Subtitle = "Golden Kapustochka drops across Lobby & Worlds!",
		Quote = "...It is raining cabbage. Run.",
		CoinMultiplier = 1.0,
		ExtraWalkSpeed = 0,
	}),
	PhonkFever2x = table.freeze({
		Id = "PhonkFever2x",
		Title = "2x PHONK FEVER",
		Subtitle = "2x Coins & +3 WalkSpeed for every runner!",
		Quote = "Bass up. Double coins. Still standing.",
		CoinMultiplier = 2.0,
		ExtraWalkSpeed = 3.0,
	}),
}

local EVENT_ROTATION: { LiveEventId } = { "KapustochkaRain", "PhonkFever2x" }

local rng = Random.new()
local activeEventId: LiveEventId = "None"
local activeEventStartedAt = 0
local activeEventEndsAt = 0
local activeEventDuration = 0
local nextScheduledAt = 0
local rotationIndex = 1
local dropCounter = 0
local shuttingDown = false

local schedulerThread: thread? = nil
local globalConnections: { RBXScriptConnection } = {}
local liveEventSyncRemote: RemoteEvent? = nil
local memeEventRemote: RemoteEvent? = nil

local function getOrCreateDropFolder(): Folder
	local existing = Workspace:FindFirstChild(DROP_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = DROP_FOLDER_NAME
	folder.Parent = Workspace
	return folder
end

local function clearRainDrops()
	local folder = Workspace:FindFirstChild(DROP_FOLDER_NAME)
	if folder then
		folder:ClearAllChildren()
	end
end

local function spawnSingleRainDrop(folder: Folder, center: Vector3, spreadRadius: number)
	dropCounter += 1
	local offset = Vector3.new(
		rng:NextNumber(-spreadRadius, spreadRadius),
		rng:NextNumber(2.5, 4.5),
		rng:NextNumber(-spreadRadius, spreadRadius)
	)

	local part = Instance.new("Part")
	part.Name = string.format("LiveRainKapustochka_%d", dropCounter)
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(3.0, 3.0, 3.0)
	part.Color = Color3.fromRGB(255, 220, 72)
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CFrame = CFrame.new(center + offset)

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(165, 255, 110)
	light.Range = 14
	light.Brightness = 1.6
	light.Parent = part

	part:SetAttribute("NodeId", string.format("LiveRain_%d", dropCounter))
	part:SetAttribute("IsGolden", true)
	part:SetAttribute("Value", 3)
	part.Parent = folder
	CollectionService:AddTag(part, "Kapustochka")
end

local function spawnKapustochkaRainDrops()
	clearRainDrops()
	local folder = getOrCreateDropFolder()
	local spawned = 0

	-- Spawn a cluster around Lobby so lobby players see rain immediately
	local lobby = Workspace:FindFirstChild("Lobby")
	local lobbySpawn = if lobby
		then (lobby:FindFirstChild("SpawnLocation") or lobby:FindFirstChild("Spawn"))
		else nil
	if lobbySpawn and lobbySpawn:IsA("BasePart") then
		for _ = 1, 4 do
			if spawned >= MAX_RAIN_DROPS then
				break
			end
			spawnSingleRainDrop(folder, lobbySpawn.Position, 34)
			spawned += 1
		end
	end

	-- Spawn bonus drops near active players in Worlds
	for _, player in Players:GetPlayers() do
		if spawned >= MAX_RAIN_DROPS then
			break
		end
		local char = player.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			for _ = 1, 2 do
				if spawned >= MAX_RAIN_DROPS then
					break
				end
				spawnSingleRainDrop(folder, root.Position, 26)
				spawned += 1
			end
		end
	end
end

local function buildSyncPayload(): { [string]: unknown }
	local now = os.clock()
	local def = EVENT_DEFS[activeEventId]
	local remaining = if activeEventId ~= "None" then math.max(0, activeEventEndsAt - now) else 0
	local nextIn = if activeEventId == "None" then math.max(0, nextScheduledAt - now) else 0

	return {
		Active = activeEventId ~= "None",
		EventId = activeEventId,
		Title = if def then def.Title else "",
		Subtitle = if def then def.Subtitle else "",
		RemainingSeconds = math.ceil(remaining),
		DurationSeconds = activeEventDuration,
		NextEventInSeconds = math.ceil(nextIn),
		CoinMultiplier = if def then def.CoinMultiplier else 1.0,
	}
end

local function syncWorkspaceAttributes()
	local now = os.clock()
	local serverNow = Workspace:GetServerTimeNow()
	local def = EVENT_DEFS[activeEventId]

	Workspace:SetAttribute("ActiveLiveEvent", activeEventId)
	Workspace:SetAttribute("LiveEventTitle", if def then def.Title else "")
	Workspace:SetAttribute(
		"LiveEventEndsAt",
		if activeEventId ~= "None" then serverNow + math.max(0, activeEventEndsAt - now) else 0
	)
	Workspace:SetAttribute(
		"NextLiveEventAt",
		if activeEventId == "None" then serverNow + math.max(0, nextScheduledAt - now) else 0
	)
end

local function broadcastEventState()
	syncWorkspaceAttributes()
	if liveEventSyncRemote then
		liveEventSyncRemote:FireAllClients(buildSyncPayload())
	end
end

local function refreshAllPlayerStats()
	for _, player in Players:GetPlayers() do
		StatService.ApplyPlayerStats(player)
	end
end

local function endActiveEvent()
	if activeEventId == "None" then
		return
	end

	local endedDef = EVENT_DEFS[activeEventId]
	activeEventId = "None"
	activeEventStartedAt = 0
	activeEventEndsAt = 0
	activeEventDuration = 0
	nextScheduledAt = os.clock() + EVENT_INTERVAL_SECONDS

	clearRainDrops()
	refreshAllPlayerStats()
	broadcastEventState()

	if endedDef then
		for _, player in Players:GetPlayers() do
			PlayerDataService.SendToast(
				player,
				"Info",
				string.format("%s ended. Next live event in 8 minutes.", endedDef.Title)
			)
		end
	end
end

local LiveEventService = {
	Order = 38,
}

function LiveEventService.GetActiveEventId(): LiveEventId
	return activeEventId
end

function LiveEventService.TriggerEvent(eventId: LiveEventId, durationOverride: number?): boolean
	local def = EVENT_DEFS[eventId]
	if not def then
		return false
	end

	local duration = if durationOverride
			and RateLimitGuard.IsFiniteNumber(durationOverride)
			and durationOverride >= 5
		then math.min(durationOverride, 300)
		else DEFAULT_EVENT_DURATION

	activeEventId = eventId
	activeEventStartedAt = os.clock()
	activeEventDuration = duration
	activeEventEndsAt = activeEventStartedAt + duration

	if eventId == "KapustochkaRain" then
		spawnKapustochkaRainDrops()
	else
		clearRainDrops()
	end

	refreshAllPlayerStats()
	broadcastEventState()

	for _, player in Players:GetPlayers() do
		PlayerDataService.SendToast(
			player,
			"Unlock",
			string.format("LIVE EVENT: %s! %s (%ds)", def.Title, def.Subtitle, math.round(duration))
		)
		if memeEventRemote then
			memeEventRemote:FireClient(player, {
				Kind = "LiveEventStart",
				Caption = def.Quote,
				Amount = duration,
			})
		end
	end

	return true
end

local function onRequestLiveEventState(player: Player, _payload: unknown)
	if not RateLimitGuard.Allow(player, "LiveEventState", 0.4) then
		return
	end
	if liveEventSyncRemote and player.Parent == Players then
		liveEventSyncRemote:FireClient(player, buildSyncPayload())
	end
end

function LiveEventService.Init()
	if workspace:FindFirstChild("World") then
		return
	end
	liveEventSyncRemote = Registry.GetOrCreateEvent("LiveEventSync")
	memeEventRemote = Registry.GetOrCreateEvent("PatrikMemeEvent")

	local reqRemote = Registry.GetOrCreateEvent("RequestLiveEventState")
	table.insert(globalConnections, reqRemote.OnServerEvent:Connect(onRequestLiveEventState))

	StatService.RegisterBonusProvider(function(_player: Player): StatService.BonusSnapshot?
		local def = EVENT_DEFS[activeEventId]
		if not def or (def.CoinMultiplier <= 1.0 and def.ExtraWalkSpeed <= 0) then
			return nil
		end
		return {
			ExtraWalkSpeed = def.ExtraWalkSpeed,
			RebirthCoinMultiplier = def.CoinMultiplier,
			GetPetTierMultiplier = nil,
		}
	end)
end

function LiveEventService.Start()
	if workspace:FindFirstChild("World") then
		return
	end
	nextScheduledAt = os.clock() + INITIAL_DELAY_SECONDS
	syncWorkspaceAttributes()

	if schedulerThread then
		return
	end

	schedulerThread = task.spawn(function()
		while not shuttingDown do
			task.wait(1)
			if shuttingDown then
				break
			end

			local now = os.clock()
			if activeEventId ~= "None" then
				if now >= activeEventEndsAt then
					endActiveEvent()
				end
			elseif now >= nextScheduledAt then
				local nextId = EVENT_ROTATION[rotationIndex]
				rotationIndex = (rotationIndex % #EVENT_ROTATION) + 1
				LiveEventService.TriggerEvent(nextId, DEFAULT_EVENT_DURATION)
			end
		end
	end)
end

function LiveEventService.OnPlayerAdded(player: Player)
	if liveEventSyncRemote and player.Parent == Players then
		liveEventSyncRemote:FireClient(player, buildSyncPayload())
	end
	if activeEventId == "PhonkFever2x" then
		StatService.ApplyPlayerStats(player)
	end
end

function LiveEventService.OnPlayerRemoving(_player: Player) end

function LiveEventService.OnShutdown()
	shuttingDown = true
	if schedulerThread then
		task.cancel(schedulerThread)
		schedulerThread = nil
	end
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)
	clearRainDrops()
end

return table.freeze(LiveEventService)
