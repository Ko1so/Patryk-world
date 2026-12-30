--!strict
-- [M15 DEV 3] ActiveBuddyService (Order = 27)
-- Server-authoritative 3D Active Buddy selection & replication across all clients.
--   - Validates ownership of petUid (or nil to unequip) against PlotAndEconomyService
--   - Persists profile.ActiveBuddyPetId & sets Player attribute ActiveBuddyPetId
--     (automatically enables DEV 1's 18-stud Kapustochka magnet on the track!)
--   - Fires GameEventBus "ActiveBuddyChanged" and broadcasts ActiveBuddySyncEvent to all clients

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type HatchedPetRecord = PupupomppuTypes.HatchedPetRecord
type ActiveBuddyVisualPayload = PupupomppuTypes.ActiveBuddyVisualPayload

local ACTION_COOLDOWN_SECONDS = 0.35

local globalJanitor = Janitor.new()
local lastActionAt: { [Player]: number } = {}
local activePayloadByUserId: { [number]: ActiveBuddyVisualPayload } = {}

local buddySyncRemote: RemoteEvent? = nil
local initialized = false

local function getOptionalService(name: string): { [string]: any }?
	local inst = script.Parent:FindFirstChild(name)
	if inst and inst:IsA("ModuleScript") then
		local ok, mod = pcall(require, inst)
		if ok and typeof(mod) == "table" then
			return mod :: { [string]: any }
		end
	end
	return nil
end

local function findOwnedPet(player: Player, petUid: string): HatchedPetRecord?
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile or typeof(profile.Pets) ~= "table" then
		return nil
	end
	for _, pet in profile.Pets do
		if pet.Uid == petUid then
			return pet
		end
	end
	return nil
end

local function buildPayload(player: Player, pet: HatchedPetRecord?): ActiveBuddyVisualPayload
	if not pet then
		return {
			UserId = player.UserId,
			PetUid = nil,
		}
	end
	local anyPet = pet :: any
	return {
		UserId = player.UserId,
		PetUid = pet.Uid,
		Name = pet.Name,
		Rarity = pet.Rarity,
		WeightKg = pet.WeightKg,
		IsHuge = pet.IsHuge,
		Mutation = pet.Mutation,
		EvolutionTier = if typeof(anyPet.EvolutionTier) == "string"
			then anyPet.EvolutionTier
			else nil,
		Level = if typeof(anyPet.Level) == "number" then anyPet.Level else 1,
	}
end

local function applyAndBroadcastBuddy(player: Player, pet: HatchedPetRecord?, persist: boolean)
	local petUid = if pet then pet.Uid else nil
	player:SetAttribute("ActiveBuddyPetId", petUid)

	if persist then
		local profile = PlotAndEconomyService.GetProfile(player)
		if profile then
			profile.ActiveBuddyPetId = petUid
			PlotAndEconomyService.SyncProfileNow(player)
		end
	end

	local payload = buildPayload(player, pet)
	if pet then
		activePayloadByUserId[player.UserId] = payload
	else
		activePayloadByUserId[player.UserId] = nil
	end

	if buddySyncRemote then
		buddySyncRemote:FireAllClients(payload)
	end

	local bus = getOptionalService("GameEventBus")
	if bus and typeof(bus.Fire) == "function" then
		pcall(bus.Fire, "ActiveBuddyChanged", player, pet)
	end
end

local function handleSetActiveBuddy(player: Player, payload: unknown)
	local now = os.clock()
	if (now - (lastActionAt[player] or 0)) < ACTION_COOLDOWN_SECONDS then
		return
	end
	lastActionAt[player] = now

	local rawUid: unknown = if typeof(payload) == "table"
		then (payload :: { [string]: unknown }).PetUid or (payload :: { [string]: unknown }).PetId
		else payload

	if rawUid == nil or rawUid == "" then
		applyAndBroadcastBuddy(player, nil, true)
		return
	end
	if typeof(rawUid) ~= "string" or #rawUid > 96 then
		return
	end

	local ownedPet = findOwnedPet(player, rawUid)
	if not ownedPet then
		return
	end
	applyAndBroadcastBuddy(player, ownedPet, true)
end

local ActiveBuddyService = {
	Order = 27,
}

function ActiveBuddyService.GetActiveBuddy(player: Player): HatchedPetRecord?
	local rawUid = player:GetAttribute("ActiveBuddyPetId")
	if typeof(rawUid) ~= "string" or #rawUid == 0 then
		return nil
	end
	return findOwnedPet(player, rawUid)
end

function ActiveBuddyService.Init()
	if initialized then
		return
	end
	initialized = true

	buddySyncRemote = Remotes.GetEvent(Remotes.EventNames.ActiveBuddySyncEvent)
	local setRemote = Remotes.GetEvent(Remotes.EventNames.SetActiveBuddy)
	globalJanitor:Add(setRemote.OnServerEvent:Connect(handleSetActiveBuddy))

	-- Live-refresh 3D buddy visuals whenever the player's buddy levels up (Lv 99 Crown) or evolves!
	local bus = getOptionalService("GameEventBus")
	if bus and typeof(bus.Connect) == "function" then
		local function refreshPlayerBuddy(player: any)
			if typeof(player) ~= "Instance" or not player:IsA("Player") then
				return
			end
			local activePet = ActiveBuddyService.GetActiveBuddy(player)
			if activePet then
				applyAndBroadcastBuddy(player, activePet, false)
			end
		end
		local okLv, lvConn = pcall(bus.Connect, "PetLevelUp", function(player: any)
			refreshPlayerBuddy(player)
		end)
		if okLv and lvConn then
			globalJanitor:Add(lvConn)
		end
		local okOc, ocConn = pcall(
			bus.Connect,
			"OverclockResolved",
			function(player: any, machineType: any, success: any)
				if success == true and machineType == "Breed" then
					refreshPlayerBuddy(player)
				end
			end
		)
		if okOc and ocConn then
			globalJanitor:Add(ocConn)
		end
	end
end

function ActiveBuddyService.Start()
	for _, player in Players:GetPlayers() do
		local profile = PlotAndEconomyService.GetProfile(player)
		local savedUid = if profile then profile.ActiveBuddyPetId else nil
		if typeof(savedUid) == "string" and #savedUid > 0 then
			local pet = findOwnedPet(player, savedUid)
			applyAndBroadcastBuddy(player, pet, false)
		end
	end
end

function ActiveBuddyService.OnPlayerAdded(player: Player)
	-- Hydrate joining player with all existing active buddies in this server
	if buddySyncRemote then
		for _, payload in activePayloadByUserId do
			buddySyncRemote:FireClient(player, payload)
		end
	end

	-- Restore player's own persisted ActiveBuddyPetId once PlotAndEconomyService finishes loading
	task.defer(function()
		if player.Parent ~= Players then
			return
		end
		local profile = PlotAndEconomyService.GetProfile(player)
		local savedUid = if profile then profile.ActiveBuddyPetId else nil
		if typeof(savedUid) == "string" and #savedUid > 0 then
			local pet = findOwnedPet(player, savedUid)
			if pet then
				applyAndBroadcastBuddy(player, pet, false)
			end
		end
	end)
end

function ActiveBuddyService.OnPlayerRemoving(player: Player)
	lastActionAt[player] = nil
	if activePayloadByUserId[player.UserId] ~= nil then
		activePayloadByUserId[player.UserId] = nil
		if buddySyncRemote then
			buddySyncRemote:FireAllClients({
				UserId = player.UserId,
				PetUid = nil,
			})
		end
	end
end

function ActiveBuddyService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(lastActionAt)
	table.clear(activePayloadByUserId)
end

return table.freeze(ActiveBuddyService)
