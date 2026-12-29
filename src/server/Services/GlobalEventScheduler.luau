--!strict
-- [DEV 3] 24/7 live events (Order = 19.2).
-- The hourly schedule is computed from Workspace:GetServerTimeNow(), so every server switches at the
-- same moment and nothing can drift. Sponsored (Robux) and admin events run on this server only;
-- they take priority over the schedule and queue behind each other.
-- Published state: Workspace attributes GlobalEventId ("" = none), GlobalEventEndsAt,
-- GlobalEventLuckBonus, GlobalEventSponsor, NextGlobalEventId, NextGlobalEventAt, plus
-- GameEventBus "GlobalEventChanged" (eventId?, endsAt).
-- ActiveGlobalEventId / ActiveGlobalEventEndsAt decide which mutation an egg can roll. They are shared
-- with LiveEventService's 90 second lobby events, so a running global event keeps them and hands them
-- back when it ends.

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local GlobalEventConfig = require(ConfigFolder:WaitForChild("GlobalEventConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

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
	EndsAt: number?, -- set when it starts
}

local MAX_WAIT_SECONDS = 5
local ADMIN_ACTION_COOLDOWN_SECONDS = 3
local ADMIN_GROUP_RANK = 255
local ADMIN_BOOST_SECONDS = 15 * 60
local AVATAR_SCALE = 12
local AVATAR_POSITION = Vector3.new(0, 95, 108) -- above the Patrik monument on the central plaza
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

local function loadAvatarModel(userId: number): Model?
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromUserIdAsync(userId)
	end)
	if ok and model then
		return model
	end
	local player = Players:GetPlayerByUserId(userId)
	local character = if player then player.Character else nil
	if not character then
		return nil
	end
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = false
	return copy
end

local function showAvatar(userId: number)
	clearAvatar()
	local token = avatarToken
	task.spawn(function()
		local model = loadAvatarModel(userId)
		if not model then
			return
		end
		if token ~= avatarToken then
			model:Destroy()
			return
		end
		model.Name = "EventSponsorAvatar"
		model:ScaleTo(AVATAR_SCALE)
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") then
				item.Anchored = true
				item.CanCollide = false
				item.CanTouch = false
				item.CanQuery = false
				item.CastShadow = false
			elseif item:IsA("LuaSourceContainer") or item:IsA("ForceField") then
				item:Destroy()
			elseif item:IsA("Humanoid") then
				item.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			end
		end
		-- Unrotated models face -Z, the same way as the Patrik monument below
		model:PivotTo(CFrame.new(AVATAR_POSITION))
		model:SetAttribute("BaseY", AVATAR_POSITION.Y)
		model.Parent = Workspace
		activeAvatar = model
	end)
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
			event.EndsAt = now + GlobalEventConfig.SponsoredDurationSeconds
		end
		if now < event.EndsAt :: number then
			return event.Def, event.EndsAt :: number, event
		end
		table.remove(sponsoredQueue, 1)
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
					"%s THANK YOU %s! %s IS LIVE FOR EVERYONE (10 min)!",
					def.Icon,
					string.upper(sponsored.SponsorName),
					def.DisplayName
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

function GlobalEventScheduler.TriggerSponsored(player: Player, eventId: string)
	local def = GlobalEventConfig.GetById(eventId)
	if not def then
		return
	end
	if #sponsoredQueue > 0 then
		DevProductService.Notify(
			player,
			string.format("%s is queued and starts right after the current event!", def.DisplayName),
			GOLD
		)
	end
	enqueue({
		Def = def,
		SponsorName = player.DisplayName,
		SponsorUserId = player.UserId,
		LuckBonus = def.LuckBonus,
	})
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
		})
		DevProductService.Notify(player, "Mega Meteor Shower started.", GOLD)
	end,
	PhonkFever = function(player: Player)
		local def = GlobalEventConfig.GetById(GlobalEventConfig.BrainrotId) :: GlobalEventDef
		enqueue({
			Def = def,
			SponsorName = "the Pupupomppu team",
			LuckBonus = def.LuckBonus * GlobalEventConfig.MegaLuckMultiplier,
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
end

return table.freeze(GlobalEventScheduler)
