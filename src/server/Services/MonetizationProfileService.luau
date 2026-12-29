--!strict
-- [DEV 3] Keeps receipts, gifts, pass progress and paid spins inside the player's one profile
-- document (Order = 14.5, just before PlotAndEconomyService loads the same key).
--   * OnPlayerAdded reads the raw saved document (PlotAndEconomyService's read of the same key right
--     after it is served from the DataStore read cache, so this costs no extra budget).
--   * Attach (called by DevProductService, directly after the profile is loaded) copies the DEV 3
--     fields and optional pet fields that the base reconcile step drops.
--   * SaveNow writes the live profile, so a receipt and its reward always land in the same write.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonetizationProfile =
	require(Shared:WaitForChild("Utils"):WaitForChild("MonetizationProfile") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)

local GamepassService = require(script.Parent:WaitForChild("GamepassService") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile

type RawLoad = { Ok: boolean, Data: unknown }

-- Must match PlotAndEconomyService: both write the same document.
local PROFILE_STORE_NAME = "Pupupomppu_Profile_v2"
local MAX_ATTEMPTS = 4
local COALESCED_SAVE_SECONDS = 4
local PERSONAL_LUCK_BONUS = 1.0

local profileStore: DataStore? = nil
local studioMemoryMode = false
local studioMemory: { [number]: PupupomppuProfile } = {}

local rawLoads: { [Player]: RawLoad } = {}
local readyPlayers: { [Player]: boolean } = {}
local savePending: { [Player]: boolean } = {}
local readyCallbacks: { (Player, PupupomppuProfile) -> () } = {}
local profileSyncRemote: RemoteEvent? = nil

local MonetizationProfileService = {
	Order = 14.5,
}

local function isStudioApiError(message: string): boolean
	return RunService:IsStudio()
		and (
			string.find(message, "StudioAccessToApisNotAllowed", 1, true) ~= nil
			or string.find(message, "Studio access to APIs is not allowed", 1, true) ~= nil
			or string.find(message, "publish this place", 1, true) ~= nil
			or string.find(message, "must be published", 1, true) ~= nil
		)
end

local function readRaw(userId: number): RawLoad
	if studioMemoryMode then
		return { Ok = true, Data = studioMemory[userId] }
	end
	if not profileStore then
		return { Ok = false, Data = nil }
	end
	for attempt = 1, MAX_ATTEMPTS do
		local ok, result = pcall(function()
			return (profileStore :: DataStore):GetAsync("player_" .. tostring(userId))
		end)
		if ok then
			return { Ok = true, Data = result }
		end
		if isStudioApiError(tostring(result)) then
			studioMemoryMode = true
			return { Ok = true, Data = studioMemory[userId] }
		end
		task.wait(0.5 * attempt)
	end
	return { Ok = false, Data = nil }
end

-- The base service silently falls back to a default profile when its own load fails. Comparing with
-- the raw document detects that, so we never write a default profile over a real one.
local function matchesRaw(profile: PupupomppuProfile, raw: unknown): boolean
	if typeof(raw) ~= "table" then
		return true
	end
	local data = raw :: { [string]: any }
	if typeof(data.Cash) == "number" and math.floor(data.Cash) > profile.Cash then
		return false
	end
	return typeof(data.Pets) ~= "table" or #data.Pets == 0 or #profile.Pets > 0
end

local OPTIONAL_PET_FIELDS = {
	GateMultiplier = "number",
	FuseTier = "number",
	WeightKg = "number",
	Mutation = "string",
	IsHuge = "boolean",
	IsSecret = "boolean",
	Trait = "string",
	Locked = "boolean",
}

local function restorePetFields(profile: PupupomppuProfile, raw: unknown)
	if typeof(raw) ~= "table" or typeof((raw :: any).Pets) ~= "table" then
		return
	end
	local savedByUid: { [string]: any } = {}
	for _, saved in (raw :: any).Pets do
		if typeof(saved) == "table" and typeof(saved.Uid) == "string" then
			savedByUid[saved.Uid] = saved
		end
	end
	for _, pet in profile.Pets do
		local saved = savedByUid[pet.Uid]
		if saved then
			for field, expectedType in OPTIONAL_PET_FIELDS do
				if (pet :: any)[field] == nil and typeof(saved[field]) == expectedType then
					(pet :: any)[field] = saved[field]
				end
			end
		end
	end
end

function MonetizationProfileService.OnReady(callback: (Player, PupupomppuProfile) -> ())
	table.insert(readyCallbacks, callback)
end

function MonetizationProfileService.IsReady(player: Player): boolean
	return readyPlayers[player] == true
end

-- Live profile, or nil while loading / after a failed load. Callers must not cache it.
function MonetizationProfileService.Get(player: Player): PupupomppuProfile?
	if not readyPlayers[player] then
		return nil
	end
	return PlotAndEconomyService.GetProfile(player)
end

function MonetizationProfileService.Sync(player: Player)
	local profile = PlotAndEconomyService.GetProfile(player)
	if profile and profileSyncRemote and player.Parent == Players then
		player:SetAttribute("BonusWheelSpins", profile.BonusWheelSpins or 0)
		player:SetAttribute("PersonalLuckUntil", profile.PersonalLuckUntil or 0)
		profileSyncRemote:FireClient(player, profile)
	end
end

-- Returns true only when the live profile is confirmed written. Yields.
function MonetizationProfileService.SaveNow(player: Player): boolean
	local profile = MonetizationProfileService.Get(player)
	if not profile then
		return false
	end
	if studioMemoryMode then
		studioMemory[player.UserId] = profile
		return true
	end
	if not profileStore then
		return false
	end
	for attempt = 1, MAX_ATTEMPTS do
		local cancelled = false
		local ok, err = pcall(function()
			(profileStore :: DataStore):UpdateAsync("player_" .. tostring(player.UserId), function()
				-- Once the player has left, another server may own the document.
				if PlotAndEconomyService.GetProfile(player) ~= profile then
					cancelled = true
					return nil
				end
				return profile
			end)
		end)
		if ok then
			return not cancelled
		end
		if isStudioApiError(tostring(err)) then
			studioMemoryMode = true
			studioMemory[player.UserId] = profile
			return true
		end
		task.wait(0.5 * attempt)
	end
	warn("[MonetizationProfileService] Profile save failed after retries.")
	return false
end

-- Coalesced background save for free claims.
function MonetizationProfileService.RequestSave(player: Player)
	if savePending[player] then
		return
	end
	savePending[player] = true
	task.delay(COALESCED_SAVE_SECONDS, function()
		savePending[player] = nil
		if player.Parent == Players then
			MonetizationProfileService.SaveNow(player)
		end
	end)
end

function MonetizationProfileService.Attach(player: Player)
	local profile = PlotAndEconomyService.GetProfile(player)
	local load = rawLoads[player]
	rawLoads[player] = nil
	if not profile or not load then
		return
	end
	if not load.Ok or not matchesRaw(profile, load.Data) then
		warn("[MonetizationProfileService] Saved data unavailable; purchases are off this session.")
		player:SetAttribute("PurchasesUnavailable", true)
		return
	end

	MonetizationProfile.ReconcileInto(profile, load.Data)
	restorePetFields(profile, load.Data)
	if studioMemoryMode then
		studioMemory[player.UserId] = profile
	end
	readyPlayers[player] = true
	player:SetAttribute("PurchasesUnavailable", false)

	for passId in profile.GiftedPasses or {} do
		GamepassService.GrantEntitlement(player, passId, nil)
	end
	for _, callback in readyCallbacks do
		callback(player, profile)
	end
	MonetizationProfileService.Sync(player)
end

function MonetizationProfileService.Init()
	profileSyncRemote = Remotes.GetEvent(Remotes.EventNames.ProfileSync)
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(PROFILE_STORE_NAME)
	end)
	if ok then
		profileStore = store
	elseif RunService:IsStudio() then
		studioMemoryMode = true
	end

	GamepassService.RegisterBonusProvider(function(player: Player): (number, number)
		local profile = MonetizationProfileService.Get(player)
		if profile and (profile.PersonalLuckUntil or 0) > os.time() then
			return 0, PERSONAL_LUCK_BONUS
		end
		return 0, 0
	end)
end

function MonetizationProfileService.OnPlayerAdded(player: Player)
	local load = readRaw(player.UserId)
	if player.Parent == Players then
		rawLoads[player] = load
	end
end

function MonetizationProfileService.OnPlayerRemoving(player: Player)
	rawLoads[player] = nil
	readyPlayers[player] = nil
	savePending[player] = nil
end

return table.freeze(MonetizationProfileService)
