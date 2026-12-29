--!strict
-- [DEV 2] M12-02: Revived LiveEventService (Order = 38) on Workspace.World.Lobby & Cash economy!
-- Drops glowing Golden Kapustochka pickups in Workspace.World.Lobby (awarding Rebirth-scaled Cash
-- + TotalKapustochka), sets Workspace.ActiveGlobalEvent for Mutation rolls (KapustochkaBlessed 12x
-- / PhonkOvercharged 5x), and listens to optional GameEventBus GlobalEventChanged from DEV 3!

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local RebirthConfig = require(ConfigFolder:WaitForChild("RebirthConfig") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)

export type LiveEventId = "None" | "KapustochkaRain" | "PhonkFever2x"

type LiveEventDef = {
	Id: LiveEventId,
	Title: string,
	Subtitle: string,
	Quote: string,
	CashMultiplier: number,
	AccentColor: Color3,
}

local EVENT_INTERVAL_SECONDS = 480 -- 8 minutes between server-wide events
local INITIAL_DELAY_SECONDS = if RunService:IsStudio() then 60 else 120
local DEFAULT_EVENT_DURATION = 90
local MAX_RAIN_DROPS = 14
local BASE_KAPUSTOCHKA_CASH = 250
local DROP_FOLDER_NAME = "LiveEventDrops"

local EVENT_DEFS: { [LiveEventId]: LiveEventDef } = {
	KapustochkaRain = table.freeze({
		Id = "KapustochkaRain",
		Title = "KAPUSTOCHKA METEOR RAIN",
		Subtitle = "Golden Kapustochka drops in Lobby + 12x KapustochkaBlessed Egg Mutation!",
		Quote = "...It is raining cabbage. Run.",
		CashMultiplier = 1.0,
		AccentColor = Color3.fromRGB(255, 224, 62),
	}),
	PhonkFever2x = table.freeze({
		Id = "PhonkFever2x",
		Title = "2x PHONK FEVER",
		Subtitle = "2x Server Cash + 5x Phonk Overcharged Egg Mutation!",
		Quote = "Bass up. Double Cash. Still standing.",
		CashMultiplier = 2.0,
		AccentColor = Color3.fromRGB(186, 78, 255),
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

local function findLobbyAnchorPosition(): Vector3
	local world = Workspace:FindFirstChild("World")
	local lobby = if world then world:FindFirstChild("Lobby") else Workspace:FindFirstChild("Lobby")
	if lobby then
		local candidates = {
			lobby:FindFirstChild("LobbySpawn"),
			lobby:FindFirstChild("SpawnLocation"),
			lobby:FindFirstChild("Spawn"),
			lobby:FindFirstChild("PlazaFloor"),
		}
		for _, inst in candidates do
			if inst and inst:IsA("BasePart") then
				return inst.Position
			end
		end
	end
	return Vector3.new(0, 6, 42)
end

local function spawnSingleRainDrop(folder: Folder, center: Vector3, spreadRadius: number)
	dropCounter += 1
	local offset = Vector3.new(
		rng:NextNumber(-spreadRadius, spreadRadius),
		rng:NextNumber(2.8, 4.2),
		rng:NextNumber(-spreadRadius, spreadRadius)
	)

	local part = Instance.new("Part")
	part.Name = string.format("LiveRainKapustochka_%d", dropCounter)
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(3.2, 3.2, 3.2)
	part.Color = Color3.fromRGB(255, 224, 68)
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
	part:SetAttribute("Value", 1)
	part.Parent = folder
	CollectionService:AddTag(part, "Kapustochka")

	local collected = false
	part.Touched:Connect(function(hit: BasePart)
		if collected or not part.Parent then
			return
		end
		local char = hit.Parent
		local player = if char then Players:GetPlayerFromCharacter(char) else nil
		if not player then
			return
		end
		collected = true

		local profile = PlotAndEconomyService.GetProfile(player)
		local rebirths = if profile and profile.Rebirths then profile.Rebirths else 0
		local cashGain =
			math.floor(BASE_KAPUSTOCHKA_CASH * RebirthConfig.GetCashMultiplier(rebirths) + 0.5)
		PlotAndEconomyService.AddCash(player, cashGain)

		local prevKap = player:GetAttribute("TotalKapustochka")
		local nextKap = (if typeof(prevKap) == "number" then prevKap else 0) + 1
		player:SetAttribute("TotalKapustochka", nextKap)

		if memeEventRemote and player.Parent == Players then
			memeEventRemote:FireClient(player, {
				Kind = "KapustochkaPickup",
				Caption = string.format(
					"+%s Cash! Golden Kapustochka!",
					PetMutationConfig.FormatCash(cashGain)
				),
				Amount = cashGain,
			})
		end

		part:Destroy()
	end)
end

local function spawnKapustochkaRainDrops()
	clearRainDrops()
	local folder = getOrCreateDropFolder()
	local spawned = 0

	-- Spawn a cluster right in Workspace.World.Lobby so lobby players see rain immediately!
	local lobbyPos = findLobbyAnchorPosition()
	for _ = 1, 8 do
		if spawned >= MAX_RAIN_DROPS then
			break
		end
		spawnSingleRainDrop(folder, lobbyPos, 52)
		spawned += 1
	end

	-- Spawn bonus drops near active players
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
		CashMultiplier = if def then def.CashMultiplier else 1.0,
	}
end

local function syncWorkspaceAttributes()
	local now = os.clock()
	local serverNow = Workspace:GetServerTimeNow()
	local def = EVENT_DEFS[activeEventId]

	Workspace:SetAttribute("ActiveLiveEvent", activeEventId)
	local globalId = if activeEventId == "KapustochkaRain"
		then "KapustochkaMeteorShower"
		elseif activeEventId ~= "None" then activeEventId
		else ""
	Workspace:SetAttribute("ActiveGlobalEvent", globalId)
	Workspace:SetAttribute("ActiveGlobalEventId", globalId)
	Workspace:SetAttribute("LiveEventTitle", if def then def.Title else "")
	Workspace:SetAttribute(
		"LiveEventEndsAt",
		if activeEventId ~= "None" then serverNow + math.max(0, activeEventEndsAt - now) else 0
	)
	Workspace:SetAttribute(
		"ActiveGlobalEventEndsAt",
		if activeEventId ~= "None" then serverNow + math.max(0, activeEventEndsAt - now) else 0
	)
	Workspace:SetAttribute(
		"NextLiveEventAt",
		if activeEventId == "None" then serverNow + math.max(0, nextScheduledAt - now) else 0
	)

	-- During 2x Phonk Fever, also activate ServerCashBoostUntil for PlotAndEconomyService!
	if activeEventId == "PhonkFever2x" then
		local endUnix = os.time() + math.max(1, math.ceil(activeEventEndsAt - now))
		local existingBoost = Workspace:GetAttribute("ServerCashBoostUntil")
		if typeof(existingBoost) ~= "number" or endUnix > existingBoost then
			Workspace:SetAttribute("ServerCashBoostUntil", endUnix)
		end
	end
end

local function broadcastEventState()
	syncWorkspaceAttributes()
	if liveEventSyncRemote then
		liveEventSyncRemote:FireAllClients(buildSyncPayload())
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
	broadcastEventState()

	if endedDef then
		PlotAndEconomyService.BroadcastServerBanner(
			string.format("%s ENDED! Next Live Event in 8 minutes.", endedDef.Title),
			Color3.fromRGB(168, 212, 255)
		)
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

	broadcastEventState()
	PlotAndEconomyService.BroadcastServerBanner(
		string.format(
			"🌟 LIVE EVENT: %s! %s (%ds)",
			def.Title,
			def.Subtitle,
			math.round(duration)
		),
		def.AccentColor
	)

	for _, player in Players:GetPlayers() do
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
	liveEventSyncRemote = Registry.GetOrCreateEvent("LiveEventSync")
	memeEventRemote = Registry.GetOrCreateEvent("PatrikMemeEvent")

	local reqRemote = Registry.GetOrCreateEvent("RequestLiveEventState")
	table.insert(globalConnections, reqRemote.OnServerEvent:Connect(onRequestLiveEventState))
end

function LiveEventService.Start()
	nextScheduledAt = os.clock() + INITIAL_DELAY_SECONDS
	syncWorkspaceAttributes()

	-- Listen to optional DEV 3 GlobalEventChanged bus so weather events sync ActiveGlobalEvent!
	local busMod = script.Parent:FindFirstChild("GameEventBus")
	if busMod and busMod:IsA("ModuleScript") then
		local ok, bus = pcall(require, busMod)
		if ok and typeof(bus) == "table" and typeof(bus.Connect) == "function" then
			pcall(bus.Connect, "GlobalEventChanged", function(eventName: any, endsAt: any)
				local evStr = if typeof(eventName) == "string" then eventName else ""
				Workspace:SetAttribute("ActiveGlobalEvent", evStr)
				Workspace:SetAttribute("ActiveGlobalEventId", evStr)
				if typeof(endsAt) == "number" then
					Workspace:SetAttribute("ActiveGlobalEventEndsAt", endsAt)
				end
			end)
		end
	end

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
