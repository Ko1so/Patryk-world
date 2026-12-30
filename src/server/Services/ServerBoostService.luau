--!strict
-- M11-05 / M19-08: Social Server Boost Totem Service (Order = 17).
-- Manages server-wide stacking 15-minute 2x Server Luck & 2x Server Cash boosts:
--   * RegisterPaidStart stores owed boosts/events inside profile.OwedServerItems in the same write
--     as ProcessedReceipts so a failed SaveNow or early leave can never lose a paid boost/event.
--   * Active paid boosts are persisted in Pupu_PaidBoosts_v1 on shutdown and resumed on next join.
--   * Tracks separate sponsor names per boost (ServerLuckSponsor / ServerCashSponsor).

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DevProductConfig = require(ConfigFolder:WaitForChild("DevProductConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local DevProductService = require(script.Parent:WaitForChild("DevProductService") :: ModuleScript)
local MonetizationProfileService =
	require(script.Parent:WaitForChild("MonetizationProfileService") :: ModuleScript)
local RewardGrantService = require(script.Parent:WaitForChild("RewardGrantService") :: ModuleScript)

type DevProductId = DevProductConfig.DevProductId
type DevProductDef = DevProductConfig.DevProductDef
type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile
type BoostKind = "Luck" | "Cash"

type PaidRun = {
	Id: string,
	UserId: number,
	Kind: BoostKind,
	StartsAt: number,
	EndsAt: number,
}

type StoredBoost = {
	Id: string,
	Kind: BoostKind,
	Seconds: number,
	BusyUntil: number,
}

local BOOST_SECONDS = 15 * 60
local PAID_STORE_NAME = "Pupu_PaidBoosts_v1"
local OWED_MARGIN_SECONDS = 90
local OWED_MIN_SECONDS = 60
local SHUTDOWN_WAIT_SECONDS = 4

local globalJanitor = Janitor.new()
local paidStartHandlers: { [string]: (Player) -> () } = {}
local paidStore: DataStore? = nil
local pendingStoreSaves = 0

local serverLuckUntil = 0
local serverCashUntil = 0
local luckSponsorName = ""
local cashSponsorName = ""
local lastSponsorName = ""
local activeRuns: { PaidRun } = {}

local boostSyncRemote: RemoteEvent? = nil
local heistAlertRemote: RemoteEvent? = nil

local function getServerNow(): number
	local ok, now = pcall(function()
		return Workspace:GetServerTimeNow()
	end)
	return if ok then now else os.time()
end

local function readStoredBoosts(raw: unknown): { StoredBoost }
	local list: { StoredBoost } = {}
	if typeof(raw) ~= "table" then
		return list
	end
	for _, entry in raw :: { any } do
		if
			typeof(entry) == "table"
			and typeof(entry.Id) == "string"
			and (entry.Kind == "Luck" or entry.Kind == "Cash")
			and typeof(entry.Seconds) == "number"
			and entry.Seconds >= OWED_MIN_SECONDS
		then
			table.insert(list, {
				Id = entry.Id,
				Kind = entry.Kind,
				Seconds = math.floor(entry.Seconds),
				BusyUntil = if typeof(entry.BusyUntil) == "number" then entry.BusyUntil else 0,
			})
		end
	end
	return list
end

local function saveStoredBoost(userId: number, runId: string, entry: StoredBoost?)
	local store = paidStore
	if not store or RunService:IsStudio() then
		return
	end
	pendingStoreSaves += 1
	task.spawn(function()
		pcall(function()
			store:UpdateAsync("u_" .. tostring(userId), function(raw: unknown)
				local list = readStoredBoosts(raw)
				local kept: { StoredBoost } = {}
				for _, item in list do
					if item.Id ~= runId then
						table.insert(kept, item)
					end
				end
				if entry then
					table.insert(kept, entry)
				end
				return kept
			end)
		end)
		pendingStoreSaves -= 1
	end)
end

local function buildPayload(): { [string]: any }
	local now = getServerNow()
	return {
		LuckRemaining = math.max(0, serverLuckUntil - now),
		CashRemaining = math.max(0, serverCashUntil - now),
		Sponsor = lastSponsorName,
		LuckSponsor = if serverLuckUntil > now then luckSponsorName else "",
		CashSponsor = if serverCashUntil > now then cashSponsorName else "",
	}
end

local function syncAll(targetPlayer: Player?)
	local now = getServerNow()
	if serverLuckUntil <= now then
		luckSponsorName = ""
	end
	if serverCashUntil <= now then
		cashSponsorName = ""
	end

	Workspace:SetAttribute("ServerLuckBoostUntil", serverLuckUntil)
	-- LiveEventService's 2x Phonk Fever extends the same attribute, so never shorten it here
	local cashUntil = Workspace:GetAttribute("ServerCashBoostUntil")
	Workspace:SetAttribute(
		"ServerCashBoostUntil",
		math.max(serverCashUntil, if typeof(cashUntil) == "number" then cashUntil else 0)
	)
	Workspace:SetAttribute("ServerLuckSponsor", luckSponsorName)
	Workspace:SetAttribute("ServerCashSponsor", cashSponsorName)
	Workspace:SetAttribute(
		"ServerBoostSponsor",
		if #luckSponsorName > 0 then luckSponsorName else cashSponsorName
	)

	if boostSyncRemote then
		local payload = buildPayload()
		if targetPlayer then
			boostSyncRemote:FireClient(targetPlayer, payload)
		else
			boostSyncRemote:FireAllClients(payload)
		end
	end
end

local function burstTotemFireworks(accent: Color3)
	for _, totem in CollectionService:GetTagged("ServerBoostTotem") do
		local crystal = totem:FindFirstChild("ApexCrystal")
		if crystal and crystal:IsA("BasePart") then
			local pe = Instance.new("ParticleEmitter")
			pe.Color = ColorSequence.new(accent, Color3.fromRGB(255, 255, 255))
			pe.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.4),
				NumberSequenceKeypoint.new(1, 0),
			})
			pe.Lifetime = NumberRange.new(0.8, 1.7)
			pe.Speed = NumberRange.new(26, 54)
			pe.SpreadAngle = Vector2.new(180, 180)
			pe.LightEmission = 1
			pe.Rate = 0
			pe.Parent = crystal
			pe:Emit(70)
			task.delay(2.4, function()
				if pe.Parent then
					pe:Destroy()
				end
			end)
		end
	end
end

local function pruneFinishedRuns(now: number)
	for i = #activeRuns, 1, -1 do
		local run = activeRuns[i]
		if now >= run.EndsAt then
			table.remove(activeRuns, i)
			saveStoredBoost(run.UserId, run.Id, nil)
		end
	end
end

local function startOwed(player: Player, id: string, startAll: boolean)
	local starter = paidStartHandlers[id]
	if not starter or player.Parent ~= Players then
		return
	end
	local profile = MonetizationProfileService.Get(player)
	if not profile or not profile.OwedServerItems then
		return
	end
	local count = profile.OwedServerItems[id] or 0
	if count <= 0 then
		return
	end
	local toRun = if startAll then count else 1
	profile.OwedServerItems[id] = if count - toRun > 0 then count - toRun else nil
	MonetizationProfileService.RequestSave(player)

	for _ = 1, toRun do
		task.spawn(function()
			local ok, err = pcall(starter, player)
			if not ok then
				warn(
					string.format(
						"[ServerBoostService] Paid start failed for %s: %s",
						id,
						tostring(err)
					)
				)
				local liveProfile = MonetizationProfileService.Get(player)
				if liveProfile then
					local owed = liveProfile.OwedServerItems or {}
					owed[id] = (owed[id] or 0) + 1
					liveProfile.OwedServerItems = owed
					MonetizationProfileService.RequestSave(player)
				end
			end
		end)
	end
end

local ServerBoostService = {
	Order = 17,
}

-- Registers a server-wide paid product whose reward is persisted in profile.OwedServerItems inside
-- Grant (same write as ProcessedReceipts) and started safely after save or on next join.
function ServerBoostService.RegisterPaidStart(
	id: DevProductId,
	start: (player: Player) -> (),
	canBuy: ((
		player: Player,
		def: DevProductDef
	) -> (boolean, string?))?
)
	assert(paidStartHandlers[id] == nil, "Paid start registered twice: " .. id)
	paidStartHandlers[id] = start
	DevProductService.Register(id, {
		CanBuy = canBuy,
		Grant = function(_player: Player, profile: PupupomppuProfile): boolean
			local owed = profile.OwedServerItems or {}
			owed[id] = (owed[id] or 0) + 1
			profile.OwedServerItems = owed
			return true
		end,
		AfterSave = function(player: Player)
			startOwed(player, id, false)
		end,
	})
end

function ServerBoostService.GetLuckMultiplier(): number
	return if getServerNow() < serverLuckUntil then 2.0 else 1.0
end

function ServerBoostService.GetCashMultiplier(): number
	return if getServerNow() < serverCashUntil then 2.0 else 1.0
end

local function activateInternal(
	sponsor: Player,
	kind: BoostKind,
	durationSeconds: number,
	trackForShutdown: boolean,
	existingRunId: string?
)
	local now = getServerNow()
	local dur = math.max(OWED_MIN_SECONDS, math.floor(durationSeconds))
	lastSponsorName = sponsor.DisplayName

	local accent: Color3
	local label: string
	local startsAt: number
	local endsAt: number
	if kind == "Luck" then
		startsAt = math.max(serverLuckUntil, now)
		endsAt = startsAt + dur
		serverLuckUntil = endsAt
		luckSponsorName = sponsor.DisplayName
		accent = Color3.fromRGB(82, 248, 128)
		label = "2x SERVER LUCK"
	else
		startsAt = math.max(serverCashUntil, now)
		endsAt = startsAt + dur
		serverCashUntil = endsAt
		cashSponsorName = sponsor.DisplayName
		accent = Color3.fromRGB(255, 212, 54)
		label = "2x SERVER CASH"
	end

	if trackForShutdown then
		local runId = existingRunId or HttpService:GenerateGUID(false)
		table.insert(activeRuns, {
			Id = runId,
			UserId = sponsor.UserId,
			Kind = kind,
			StartsAt = startsAt,
			EndsAt = endsAt,
		})
		saveStoredBoost(sponsor.UserId, runId, {
			Id = runId,
			Kind = kind,
			Seconds = dur,
			BusyUntil = endsAt + OWED_MARGIN_SECONDS,
		})
	end

	syncAll(nil)
	burstTotemFireworks(accent)

	if heistAlertRemote then
		heistAlertRemote:FireAllClients({
			Kind = "MythicSpawned",
			PlayerName = sponsor.DisplayName,
			Rarity = "Mythic",
			Message = string.format(
				"SERVER HERO! %s GIFTED %s TO EVERYONE (%d min)!",
				sponsor.DisplayName,
				label,
				math.max(1, math.round(dur / 60))
			),
			AccentColor = accent,
		})
	end
end

function ServerBoostService.ActivateBoost(
	sponsor: Player,
	kind: BoostKind,
	durationSeconds: number,
	isAdminBoost: boolean?
)
	activateInternal(sponsor, kind, durationSeconds, isAdminBoost ~= true, nil)
end

local function resumeSavedBoosts(player: Player)
	local store = paidStore
	if not store or RunService:IsStudio() then
		return
	end
	local key = "u_" .. tostring(player.UserId)
	local ok, raw = pcall(function()
		return store:GetAsync(key)
	end)
	if not ok or #readStoredBoosts(raw) == 0 then
		return
	end
	local claimed: { StoredBoost } = {}
	local saved = pcall(function()
		store:UpdateAsync(key, function(current: unknown)
			claimed = {}
			local now = getServerNow()
			local list = readStoredBoosts(current)
			for _, entry in list do
				if entry.BusyUntil < now then
					entry.BusyUntil = now + entry.Seconds + OWED_MARGIN_SECONDS
					table.insert(claimed, entry)
				end
			end
			return if #claimed > 0 then list else nil
		end)
	end)
	if not saved or player.Parent ~= Players then
		return
	end
	for _, entry in claimed do
		activateInternal(player, entry.Kind, entry.Seconds, true, entry.Id)
	end
end

function ServerBoostService.Init()
	boostSyncRemote = Remotes.GetEvent(Remotes.EventNames.ServerBoostSync)
	heistAlertRemote = Remotes.GetEvent(Remotes.EventNames.HeistAlert)

	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(PAID_STORE_NAME)
	end)
	paidStore = if ok then store else nil

	ServerBoostService.RegisterPaidStart("ServerLuck2x15m", function(player: Player)
		ServerBoostService.ActivateBoost(player, "Luck", BOOST_SECONDS)
	end)
	ServerBoostService.RegisterPaidStart("ServerCash2x15m", function(player: Player)
		ServerBoostService.ActivateBoost(player, "Cash", BOOST_SECONDS)
	end)
	RewardGrantService.OnServerLuckReward(function(player: Player, seconds: number)
		ServerBoostService.ActivateBoost(player, "Luck", seconds)
	end)

	-- Never yields or throws inside OnReady: starts any paid boosts/events saved before a failed SaveNow
	MonetizationProfileService.OnReady(function(player: Player, profile: PupupomppuProfile)
		local owed = profile.OwedServerItems
		if not owed then
			return
		end
		for productId in table.clone(owed) do
			if paidStartHandlers[productId] then
				startOwed(player, productId, true)
			end
		end
	end)
end

function ServerBoostService.Start()
	-- Periodic 5s sync & run cleanup while boosts are active
	local accum = 0
	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum < 5.0 then
			return
		end
		accum = 0
		local now = getServerNow()
		pruneFinishedRuns(now)
		if
			serverLuckUntil > now
			or serverCashUntil > now
			or #luckSponsorName > 0
			or #cashSponsorName > 0
		then
			syncAll(nil)
		end
	end))
end

function ServerBoostService.OnPlayerAdded(player: Player)
	syncAll(player)
	task.spawn(resumeSavedBoosts, player)
end

function ServerBoostService.OnShutdown()
	globalJanitor:Cleanup()
	local now = getServerNow()
	for _, run in activeRuns do
		local left = if now < run.StartsAt then run.EndsAt - run.StartsAt else run.EndsAt - now
		saveStoredBoost(
			run.UserId,
			run.Id,
			if left >= OWED_MIN_SECONDS
				then {
					Id = run.Id,
					Kind = run.Kind,
					Seconds = math.floor(left),
					BusyUntil = 0,
				}
				else nil
		)
	end
	table.clear(activeRuns)
	local deadline = os.clock() + SHUTDOWN_WAIT_SECONDS
	while pendingStoreSaves > 0 and os.clock() < deadline do
		task.wait()
	end
end

return table.freeze(ServerBoostService)
