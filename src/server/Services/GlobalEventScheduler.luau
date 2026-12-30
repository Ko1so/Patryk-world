--!strict
-- [DEV 3] 24/7 live events (Order = 19.2).
-- The hourly schedule is computed from Workspace:GetServerTimeNow(), so every server switches at the
-- same moment and nothing can drift. Sponsored (Robux) and admin events run on this server only;
-- they take priority over the schedule and queue behind each other. A paid event that a shutdown or
-- a crash cut short is kept in a data store and goes on when its buyer joins a server again.
-- Published state: Workspace attributes GlobalEventId ("" = none), GlobalEventEndsAt,
-- GlobalEventLuckBonus, GlobalEventSponsor, NextGlobalEventId, NextGlobalEventAt, plus
-- GameEventBus "GlobalEventChanged" (eventId?, endsAt).
-- ActiveGlobalEventId / ActiveGlobalEventEndsAt decide which mutation an egg can roll. They are shared
-- with LiveEventService's 90 second lobby events, so a running global event keeps them and hands them
-- back when it ends.

local DataStoreService = game:GetService("DataStoreService")
local GroupService = game:GetService("GroupService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local GlobalEventConfig = require(ConfigFolder:WaitForChild("GlobalEventConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local AvatarStatue = require(script.Parent:WaitForChild("AvatarStatue") :: ModuleScript)
local DevProductService = require(script.Parent:WaitForChild("DevProductService") :: ModuleScript)
local GameEventBus = require(script.Parent:WaitForChild("GameEventBus") :: ModuleScript)
local GamepassService = require(script.Parent:WaitForChild("GamepassService") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)
local ServerBoostService = require(script.Parent:WaitForChild("ServerBoostService") :: ModuleScript)

type GlobalEventDef = GlobalEventConfig.GlobalEventDef

type SponsoredEvent = {
	Def: GlobalEventDef,
	SponsorName: string,
	SponsorUserId: number?, -- shows this player's giant avatar
	LuckBonus: number,
	Seconds: number,
	EndsAt: number?, -- set when it starts
	OwedId: string?, -- paid events only: the entry in the owed store
}

-- One paid event that has not run to its end. BusyUntil: a server is (or was) running it until then.
type OwedEvent = {
	Id: string,
	EventId: string,
	Seconds: number,
	BusyUntil: number,
}

local MAX_WAIT_SECONDS = 5
local ADMIN_ACTION_COOLDOWN_SECONDS = 3
local ADMIN_GROUP_RANK = 255
local ADMIN_BOOST_SECONDS = 15 * 60
local OWED_STORE_NAME = "Pupu_SponsoredEvents_v1"
-- After the planned end; only then a crashed server's event may start somewhere else
local OWED_MARGIN_SECONDS = 120
local OWED_MIN_SECONDS = 30
local SHUTDOWN_WAIT_SECONDS = 4
local MAX_QUEUE_SECONDS = 30 * 60
local AVATAR_SCALE = 12
-- Soles of the avatar, above the Patrik monument. Players run north, so it looks south at them.
local AVATAR_STAND = CFrame.lookAt(Vector3.new(0, 60, 108), Vector3.new(0, 60, 200))
local GOLD = Color3.fromRGB(255, 212, 54)

local globalJanitor = Janitor.new()
local sponsoredQueue: { SponsoredEvent } = {}
local currentKey = ""
local currentEventId = ""
local currentEndsAt = 0
local activeAvatar: Model? = nil
local avatarToken = 0
local loopThread: thread? = nil
local adminCache: { [Player]: boolean } = {}
local lastAdminActionAt: { [Player]: number } = {}
local heistAlertRemote: RemoteEvent? = nil
local owedStore: DataStore? = nil
local pendingOwedSaves = 0

local GlobalEventScheduler = {
	Order = 19.2,
}

local function announce(message: string, sponsorName: string, accent: Color3)
	if heistAlertRemote then
		heistAlertRemote:FireAllClients({
			Kind = "MythicSpawned",
			PlayerName = sponsorName,
			Rarity = "Mythic",
			Message = message,
			AccentColor = accent,
		})
	end
end

local function clearAvatar()
	avatarToken += 1
	if activeAvatar then
		activeAvatar:Destroy()
		activeAvatar = nil
	end
end

local function showAvatar(userId: number)
	clearAvatar()
	local token = avatarToken
	task.spawn(function()
		local model = AvatarStatue.Create(userId)
		if not model then
			return
		end
		if token ~= avatarToken then
			model:Destroy()
			return
		end
		model.Name = "EventSponsorAvatar"
		AvatarStatue.StandOn(model, AVATAR_STAND, AVATAR_SCALE)
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") then
				item.CastShadow = false
			end
		end
		-- GlobalEventController hovers the pivot with its own rotation, so the pivot carries the turn
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
		model.PrimaryPart = root
		root.PivotOffset = AVATAR_STAND.Rotation:Inverse()
		model:SetAttribute("BaseY", root.Position.Y)
		model.Parent = Workspace
		activeAvatar = model
	end)
end

local function readOwed(raw: unknown): { OwedEvent }
	local list: { OwedEvent } = {}
	if typeof(raw) ~= "table" then
		return list
	end
	for _, item in raw :: { any } do
		if
			typeof(item) == "table"
			and typeof(item.Id) == "string"
			and typeof(item.EventId) == "string"
			and typeof(item.Seconds) == "number"
			and typeof(item.BusyUntil) == "number"
		then
			table.insert(list, item :: OwedEvent)
		end
	end
	return list
end

-- entry = nil: the event ran to its end, nothing is owed any more
local function saveOwed(userId: number, owedId: string, entry: OwedEvent?)
	local store = owedStore
	if not store then
		return
	end
	pendingOwedSaves += 1
	task.spawn(function()
		local ok, err = pcall(function()
			store:UpdateAsync("u_" .. tostring(userId), function(raw: unknown)
				local list = readOwed(raw)
				for index = #list, 1, -1 do
					if list[index].Id == owedId then
						table.remove(list, index)
					end
				end
				if entry then
					table.insert(list, entry)
				end
				return list
			end)
		end)
		pendingOwedSaves -= 1
		if not ok and not RunService:IsStudio() then
			warn("[GlobalEventScheduler] Owed event not saved: " .. tostring(err))
		end
	end)
end

local function getQueueSeconds(now: number): number
	local total = 0
	for _, event in sponsoredQueue do
		total += if event.EndsAt then math.max(0, event.EndsAt - now) else event.Seconds
	end
	return total
end

local function syncMutationEvent()
	if currentEventId ~= "" then
		Workspace:SetAttribute("ActiveGlobalEventEndsAt", currentEndsAt)
		Workspace:SetAttribute("ActiveGlobalEventId", currentEventId)
	end
end

local function releaseMutationEvent()
	local lobbyEvent = Workspace:GetAttribute("ActiveLiveEvent")
	local lobbyEndsAt = Workspace:GetAttribute("LiveEventEndsAt")
	local lobbyRunning = typeof(lobbyEvent) == "string"
		and lobbyEvent ~= "None"
		and typeof(lobbyEndsAt) == "number"
		and lobbyEndsAt > Workspace:GetServerTimeNow()
	Workspace:SetAttribute("ActiveGlobalEventEndsAt", if lobbyRunning then lobbyEndsAt else 0)
	Workspace:SetAttribute("ActiveGlobalEventId", if lobbyRunning then lobbyEvent else "")
end

-- Returns what should be running at `now`, starting queued events when it is their turn.
local function evaluate(now: number): (GlobalEventDef?, number, SponsoredEvent?)
	while sponsoredQueue[1] do
		local event = sponsoredQueue[1]
		if event.EndsAt == nil then
			event.EndsAt = now + event.Seconds
		end
		if now < event.EndsAt :: number then
			return event.Def, event.EndsAt :: number, event
		end
		table.remove(sponsoredQueue, 1)
		if event.OwedId and event.SponsorUserId then
			saveOwed(event.SponsorUserId, event.OwedId, nil)
		end
	end
	local def, endsAt = GlobalEventConfig.GetScheduledAt(now)
	return def, endsAt, nil
end

local function publish(): number
	local now = Workspace:GetServerTimeNow()
	local def, endsAt, sponsored = evaluate(now)
	local nextDef, nextAt = GlobalEventConfig.GetNextAfter(now)
	Workspace:SetAttribute("NextGlobalEventId", nextDef.Id)
	Workspace:SetAttribute("NextGlobalEventAt", nextAt)

	local key = if def then string.format("%s@%.3f", def.Id, endsAt) else ""
	if key ~= currentKey then
		currentKey = key
		Workspace:SetAttribute(
			"GlobalEventSponsor",
			if sponsored then sponsored.SponsorName else ""
		)
		Workspace:SetAttribute(
			"GlobalEventLuckBonus",
			if sponsored then sponsored.LuckBonus elseif def then def.LuckBonus else 0
		)
		currentEventId = if def then def.Id else ""
		currentEndsAt = endsAt
		Workspace:SetAttribute("GlobalEventEndsAt", endsAt)
		Workspace:SetAttribute("GlobalEventId", currentEventId)
		if sponsored and sponsored.SponsorUserId then
			showAvatar(sponsored.SponsorUserId)
		else
			clearAvatar()
		end
		if def and sponsored then
			announce(
				string.format(
					"%s THANK YOU %s! %s IS LIVE FOR EVERYONE (%d min)!",
					def.Icon,
					string.upper(sponsored.SponsorName),
					def.DisplayName,
					math.max(1, math.round((endsAt - now) / 60))
				),
				sponsored.SponsorName,
				GOLD
			)
		elseif def then
			announce(
				string.format("%s %s HAS STARTED! %s", def.Icon, def.DisplayName, def.Summary),
				"Patrik",
				def.AccentColor
			)
		end
		GameEventBus.Fire("GlobalEventChanged", if def then def.Id else nil, endsAt)
		if def then
			syncMutationEvent()
		else
			releaseMutationEvent()
		end
	end

	local changeAt = if def then math.min(endsAt, nextAt) else nextAt
	return math.clamp(changeAt - now, 0.05, MAX_WAIT_SECONDS)
end

local function restartLoop()
	if loopThread then
		task.cancel(loopThread)
	end
	loopThread = task.spawn(function()
		while true do
			task.wait(publish())
		end
	end)
end

local function enqueue(event: SponsoredEvent)
	table.insert(sponsoredQueue, event)
	-- Deferred: enqueue can be reached from inside the loop thread's own event handlers.
	task.defer(restartLoop)
end

local function startPaidEvent(player: Player, def: GlobalEventDef, seconds: number, owedId: string)
	local now = Workspace:GetServerTimeNow()
	local wait = getQueueSeconds(now)
	if wait > 0 then
		DevProductService.Notify(
			player,
			string.format(
				"%s is queued and starts in %d min!",
				def.DisplayName,
				math.max(1, math.ceil(wait / 60))
			),
			GOLD
		)
	end
	enqueue({
		Def = def,
		SponsorName = player.DisplayName,
		SponsorUserId = player.UserId,
		LuckBonus = def.LuckBonus,
		Seconds = seconds,
		OwedId = owedId,
	})
end

function GlobalEventScheduler.TriggerSponsored(player: Player, eventId: string)
	local def = GlobalEventConfig.GetById(eventId)
	if not def then
		return
	end
	local owedId = HttpService:GenerateGUID(false)
	local seconds = GlobalEventConfig.SponsoredDurationSeconds
	local now = Workspace:GetServerTimeNow()
	saveOwed(player.UserId, owedId, {
		Id = owedId,
		EventId = eventId,
		Seconds = seconds,
		BusyUntil = now + getQueueSeconds(now) + seconds + OWED_MARGIN_SECONDS,
	})
	startPaidEvent(player, def, seconds, owedId)
end

-- Yields. Starts the paid events that an earlier server could not finish.
local function resumeOwedEvents(player: Player)
	local store = owedStore
	if not store then
		return
	end
	local key = "u_" .. tostring(player.UserId)
	local ok, raw = pcall(function()
		return store:GetAsync(key)
	end)
	if not ok or #readOwed(raw) == 0 then
		return
	end
	local claimed: { OwedEvent } = {}
	local saved = pcall(function()
		store:UpdateAsync(key, function(current: unknown)
			claimed = {}
			local now = Workspace:GetServerTimeNow()
			local busyUntil = now + getQueueSeconds(now) + OWED_MARGIN_SECONDS
			local list = readOwed(current)
			for _, entry in list do
				if entry.BusyUntil < now then
					busyUntil += entry.Seconds
					entry.BusyUntil = busyUntil
					table.insert(claimed, entry)
				end
			end
			return if #claimed > 0 then list else nil
		end)
	end)
	if not saved then
		return
	end
	for _, entry in claimed do
		local def = GlobalEventConfig.GetById(entry.EventId)
		if def then
			startPaidEvent(player, def, entry.Seconds, entry.Id)
		end
	end
end

local function isAdmin(player: Player): boolean
	if RunService:IsStudio() or table.find(GlobalEventConfig.AdminUserIds, player.UserId) then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end
	local ok, membership = pcall(function()
		return GroupService:GetRolesInGroupAsync(player.UserId, game.CreatorId)
	end)
	if ok and typeof(membership) == "table" and membership.IsMember then
		for _, role in membership.Roles do
			if role.Rank >= ADMIN_GROUP_RANK then
				return true
			end
		end
	end
	return false
end

local ADMIN_ACTIONS: { [string]: (Player) -> () } = {
	MegaMeteor = function(player: Player)
		local def = GlobalEventConfig.GetById(GlobalEventConfig.MeteorId) :: GlobalEventDef
		enqueue({
			Def = def,
			SponsorName = "the Pupupomppu team",
			LuckBonus = def.LuckBonus * GlobalEventConfig.MegaLuckMultiplier,
			Seconds = GlobalEventConfig.SponsoredDurationSeconds,
		})
		DevProductService.Notify(player, "Mega Meteor Shower started.", GOLD)
	end,
	PhonkFever = function(player: Player)
		local def = GlobalEventConfig.GetById(GlobalEventConfig.BrainrotId) :: GlobalEventDef
		enqueue({
			Def = def,
			SponsorName = "the Pupupomppu team",
			LuckBonus = def.LuckBonus * GlobalEventConfig.MegaLuckMultiplier,
			Seconds = GlobalEventConfig.SponsoredDurationSeconds,
		})
		DevProductService.Notify(player, "Mega Phonk Fever started.", GOLD)
	end,
	ServerLuck = function(player: Player)
		ServerBoostService.ActivateBoost(player, "Luck", ADMIN_BOOST_SECONDS)
	end,
	EventEgg = function(player: Player)
		for _, recipient in Players:GetPlayers() do
			PlotAndEconomyService.AddEggToInventory(
				recipient,
				GlobalEventConfig.AdminEventEggRarity,
				1
			)
		end
		announce(
			"🥚 FREE EVENT EGG FOR EVERYONE! Check your incubators!",
			player.DisplayName,
			GOLD
		)
	end,
}

local function onAdminAction(player: Player, rawAction: unknown)
	if typeof(rawAction) ~= "string" or adminCache[player] ~= true then
		return
	end
	local action = ADMIN_ACTIONS[rawAction]
	local now = os.clock()
	if not action or now - (lastAdminActionAt[player] or 0) < ADMIN_ACTION_COOLDOWN_SECONDS then
		return
	end
	lastAdminActionAt[player] = now
	print(string.format("[GlobalEventScheduler] Admin %d ran %s", player.UserId, rawAction))
	action(player)
end

function GlobalEventScheduler.Init()
	heistAlertRemote = Remotes.GetEvent(Remotes.EventNames.HeistAlert)
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(OWED_STORE_NAME)
	end)
	owedStore = if ok then store else nil
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestEventAdminAction).OnServerEvent
			:Connect(onAdminAction)
	)
	GamepassService.RegisterBonusProvider(function(): (number, number)
		local luck = Workspace:GetAttribute("GlobalEventLuckBonus")
		return 0, if typeof(luck) == "number" then luck else 0
	end)

	local function registerTrigger(
		id: "TriggerPhonkFever10m" | "TriggerMeteorShower10m",
		eventId: string
	)
		DevProductService.Register(id, {
			CanBuy = function(): (boolean, string?)
				local wait = getQueueSeconds(Workspace:GetServerTimeNow())
				if wait < MAX_QUEUE_SECONDS then
					return true, nil
				end
				return false, "The event queue is full. Try again in a few minutes!"
			end,
			Grant = function(): boolean
				return true
			end,
			AfterSave = function(player: Player)
				GlobalEventScheduler.TriggerSponsored(player, eventId)
			end,
		})
	end
	registerTrigger("TriggerPhonkFever10m", GlobalEventConfig.BrainrotId)
	registerTrigger("TriggerMeteorShower10m", GlobalEventConfig.MeteorId)
end

function GlobalEventScheduler.Start()
	for _, attribute in { "ActiveGlobalEventId", "ActiveGlobalEventEndsAt" } do
		globalJanitor:Add(Workspace:GetAttributeChangedSignal(attribute):Connect(syncMutationEvent))
	end
	restartLoop()
end

function GlobalEventScheduler.OnPlayerAdded(player: Player)
	task.spawn(function()
		local admin = isAdmin(player)
		if player.Parent == Players then
			adminCache[player] = admin
			player:SetAttribute("IsEventAdmin", admin)
		end
	end)
	task.spawn(resumeOwedEvents, player)
end

function GlobalEventScheduler.OnPlayerRemoving(player: Player)
	adminCache[player] = nil
	lastAdminActionAt[player] = nil
end

function GlobalEventScheduler.OnShutdown()
	if loopThread then
		task.cancel(loopThread)
		loopThread = nil
	end
	clearAvatar()
	globalJanitor:Cleanup()

	local now = Workspace:GetServerTimeNow()
	for _, event in sponsoredQueue do
		local userId, owedId = event.SponsorUserId, event.OwedId
		if userId and owedId then
			local left = if event.EndsAt then event.EndsAt - now else event.Seconds
			saveOwed(
				userId,
				owedId,
				if left >= OWED_MIN_SECONDS
					then { Id = owedId, EventId = event.Def.Id, Seconds = left, BusyUntil = 0 }
					else nil
			)
		end
	end
	table.clear(sponsoredQueue)
	local deadline = os.clock() + SHUTDOWN_WAIT_SECONDS
	while pendingOwedSaves > 0 and os.clock() < deadline do
		task.wait()
	end
end

return table.freeze(GlobalEventScheduler)
