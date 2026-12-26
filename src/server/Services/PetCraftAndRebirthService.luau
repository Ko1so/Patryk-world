--!strict

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local PetsData = require(DataFolder:WaitForChild("Pets") :: ModuleScript)

local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)
local StatService = require(script.Parent:WaitForChild("StatService") :: ModuleScript)

export type PetTier = "Normal" | "Shiny" | "Golden"

export type TrailDef = {
	Id: string,
	DisplayName: string,
	RequiredRebirths: number,
	PrimaryColor: Color3,
	SecondaryColor: Color3,
}

type PlayerCraftRebirthState = {
	RebirthCount: number,
	UnlockedTrails: { [string]: boolean },
	EquippedTrail: string,
	PetTiers: { [string]: PetTier },
	Dirty: boolean,
}

local DATASTORE_NAME = "PatrykWorld_CraftRebirth_v1"
local MAX_REBIRTHS = 10
local REBIRTH_COIN_BONUS_PER_LEVEL = 0.15
local REBIRTH_SPEED_BONUS_PER_LEVEL = 1.5
local BASE_REBIRTH_COST = 1000

local SHINY_MULTIPLIER = 1.5
local GOLDEN_MULTIPLIER = 2.25
local SHINY_FUSE_COST = 250
local SHINY_UPGRADE_COST = 600
local GOLDEN_FUSE_COST = 750
local GOLDEN_UPGRADE_COST = 1500

local TRAIL_DEFS: { TrailDef } = {
	table.freeze({
		Id = "NeonGreen",
		DisplayName = "Neon Kapustochka Trail",
		RequiredRebirths = 1,
		PrimaryColor = Color3.fromRGB(90, 255, 130),
		SecondaryColor = Color3.fromRGB(220, 255, 190),
	}),
	table.freeze({
		Id = "GoldenKapustochka",
		DisplayName = "Golden Kapustochka Trail",
		RequiredRebirths = 2,
		PrimaryColor = Color3.fromRGB(255, 215, 70),
		SecondaryColor = Color3.fromRGB(160, 255, 120),
	}),
	table.freeze({
		Id = "PhonkMagenta",
		DisplayName = "Phonk Bass Magenta",
		RequiredRebirths = 3,
		PrimaryColor = Color3.fromRGB(255, 65, 200),
		SecondaryColor = Color3.fromRGB(90, 210, 255),
	}),
	table.freeze({
		Id = "CosmicFlame",
		DisplayName = "Cosmic Lava Flame",
		RequiredRebirths = 5,
		PrimaryColor = Color3.fromRGB(255, 110, 45),
		SecondaryColor = Color3.fromRGB(160, 80, 255),
	}),
}

local TRAIL_BY_ID: { [string]: TrailDef } = {}
for _, def in TRAIL_DEFS do
	TRAIL_BY_ID[def.Id] = def
end

local playerStates: { [Player]: PlayerCraftRebirthState } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local reapplyingAttributes: { [Player]: boolean } = {}
local globalConnections: { RBXScriptConnection } = {}

local dataStore: DataStore? = nil
local memoryFallback = false

local craftRebirthSyncRemote: RemoteEvent? = nil
local memeEventRemote: RemoteEvent? = nil

local function getRebirthCost(currentRebirths: number): number
	return BASE_REBIRTH_COST * (currentRebirths + 1)
end

local function getTierMultiplier(tier: PetTier?): number
	if tier == "Golden" then
		return GOLDEN_MULTIPLIER
	elseif tier == "Shiny" then
		return SHINY_MULTIPLIER
	end
	return 1.0
end

local function createDefaultState(): PlayerCraftRebirthState
	return {
		RebirthCount = 0,
		UnlockedTrails = {},
		EquippedTrail = "None",
		PetTiers = {},
		Dirty = false,
	}
end

local function unlockEligibleTrails(state: PlayerCraftRebirthState): string?
	local newestTrail: string? = nil
	for _, def in TRAIL_DEFS do
		if state.RebirthCount >= def.RequiredRebirths then
			if not state.UnlockedTrails[def.Id] then
				state.UnlockedTrails[def.Id] = true
				newestTrail = def.Id
			end
		end
	end
	return newestTrail
end

local function sanitizeState(raw: unknown): PlayerCraftRebirthState
	local state = createDefaultState()
	if typeof(raw) ~= "table" then
		return state
	end

	local tbl = raw :: { [string]: unknown }
	if RateLimitGuard.IsFiniteNumber(tbl.RebirthCount) then
		state.RebirthCount = math.clamp(math.floor(tbl.RebirthCount :: number), 0, MAX_REBIRTHS)
	end

	if typeof(tbl.UnlockedTrails) == "table" then
		for trailId, unlocked in tbl.UnlockedTrails :: { [unknown]: unknown } do
			if typeof(trailId) == "string" and unlocked == true and TRAIL_BY_ID[trailId] then
				state.UnlockedTrails[trailId] = true
			end
		end
	end
	unlockEligibleTrails(state)

	if typeof(tbl.EquippedTrail) == "string" then
		local eq = tbl.EquippedTrail :: string
		if eq == "None" or (TRAIL_BY_ID[eq] ~= nil and state.UnlockedTrails[eq] == true) then
			state.EquippedTrail = eq
		end
	end

	if typeof(tbl.PetTiers) == "table" then
		for instId, tier in tbl.PetTiers :: { [unknown]: unknown } do
			if typeof(instId) == "string" and #instId > 0 and #instId <= 64 then
				if tier == "Shiny" or tier == "Golden" then
					state.PetTiers[instId] = tier
				end
			end
		end
	end

	return state
end

local function loadState(userId: number): PlayerCraftRebirthState
	if memoryFallback or not dataStore then
		return createDefaultState()
	end

	local key = string.format("craft_rebirth_%d", userId)
	local ok, result = pcall(function()
		return (dataStore :: DataStore):GetAsync(key)
	end)
	if not ok then
		local errStr = tostring(result)
		if RunService:IsStudio() and string.find(errStr, "API", 1, true) then
			memoryFallback = true
		end
		return createDefaultState()
	end

	return sanitizeState(result)
end

local function saveState(userId: number, state: PlayerCraftRebirthState)
	if memoryFallback or not dataStore or not state.Dirty then
		return
	end

	state.Dirty = false
	local key = string.format("craft_rebirth_%d", userId)
	local payload = {
		RebirthCount = state.RebirthCount,
		UnlockedTrails = state.UnlockedTrails,
		EquippedTrail = state.EquippedTrail,
		PetTiers = state.PetTiers,
	}

	local ok, err = pcall(function()
		(dataStore :: DataStore):SetAsync(key, payload)
	end)
	if not ok then
		local errStr = tostring(err)
		if RunService:IsStudio() and string.find(errStr, "API", 1, true) then
			memoryFallback = true
		end
	end
end

local function getOrCreateState(player: Player): PlayerCraftRebirthState
	local existing = playerStates[player]
	if existing then
		return existing
	end
	local created = createDefaultState()
	playerStates[player] = created
	return created
end

local function countTotalBossDefeats(profile: Types.PlayerProfile): number
	local total = 0
	for _, count in profile.DefeatedBosses do
		total += count
	end
	return total
end

local function reapplyPlayerStatsGuarded(player: Player)
	if reapplyingAttributes[player] or player.Parent ~= Players then
		return
	end
	reapplyingAttributes[player] = true
	StatService.ApplyPlayerStats(player)
	reapplyingAttributes[player] = nil
end

local function syncState(player: Player)
	local state = getOrCreateState(player)
	local coinMult = 1 + state.RebirthCount * REBIRTH_COIN_BONUS_PER_LEVEL
	local speedBonus = state.RebirthCount * REBIRTH_SPEED_BONUS_PER_LEVEL

	player:SetAttribute("RebirthCount", state.RebirthCount)
	player:SetAttribute("RebirthCoinMultiplier", coinMult)
	player:SetAttribute("RebirthWalkSpeedBonus", speedBonus)
	player:SetAttribute("EquippedTrail", state.EquippedTrail)

	reapplyPlayerStatsGuarded(player)

	if craftRebirthSyncRemote and player.Parent == Players then
		local unlockedCopy = table.clone(state.UnlockedTrails)
		local tiersCopy = table.clone(state.PetTiers)

		craftRebirthSyncRemote:FireClient(player, {
			RebirthCount = state.RebirthCount,
			MaxRebirths = MAX_REBIRTHS,
			NextRebirthCost = getRebirthCost(state.RebirthCount),
			RebirthCoinMultiplier = coinMult,
			RebirthWalkSpeedBonus = speedBonus,
			UnlockedTrails = unlockedCopy,
			EquippedTrail = state.EquippedTrail,
			PetTiers = tiersCopy,
			TrailDefs = TRAIL_DEFS,
			Costs = {
				ShinyFuse = SHINY_FUSE_COST,
				ShinyUpgrade = SHINY_UPGRADE_COST,
				GoldenFuse = GOLDEN_FUSE_COST,
				GoldenUpgrade = GOLDEN_UPGRADE_COST,
			},
		})
	end
end

local function fireMemeEvent(player: Player, kind: string, caption: string)
	if memeEventRemote and player.Parent == Players then
		memeEventRemote:FireClient(player, {
			Kind = kind,
			Caption = caption,
			Amount = 1,
		})
	end
end

local function findOwnedPetIndex(profile: Types.PlayerProfile, instanceId: string): number?
	for i, petInst in profile.OwnedPets do
		if petInst.InstanceId == instanceId then
			return i
		end
	end
	return nil
end

local function onRequestCraftPet(player: Player, payload: unknown)
	if not RateLimitGuard.Allow(player, "CraftPet", 0.35) then
		return
	end
	if typeof(payload) ~= "table" then
		return
	end

	local profile = PlayerDataService.GetProfile(player)
	if not profile then
		return
	end

	local data = payload :: { [string]: unknown }
	local rawInstanceId = data.InstanceId
	local rawPetId = data.PetId
	local state = getOrCreateState(player)

	-- Resolve target pet instance either by explicit InstanceId or first eligible PetId
	local targetIdx: number? = nil
	if RateLimitGuard.IsValidString(rawInstanceId, 64) then
		targetIdx = findOwnedPetIndex(profile, rawInstanceId :: string)
	elseif RateLimitGuard.IsValidString(rawPetId, 64) then
		local wantedPetId = rawPetId :: string
		local rawTargetTier = data.TargetTier
		local wantedSourceTier: PetTier = if rawTargetTier == "Golden" then "Shiny" else "Normal"
		for i, petInst in profile.OwnedPets do
			if petInst.PetId == wantedPetId then
				local curTier: PetTier = state.PetTiers[petInst.InstanceId] or "Normal"
				if curTier == wantedSourceTier then
					targetIdx = i
					break
				end
			end
		end
		if not targetIdx then
			for i, petInst in profile.OwnedPets do
				if petInst.PetId == wantedPetId then
					local curTier: PetTier = state.PetTiers[petInst.InstanceId] or "Normal"
					if curTier ~= "Golden" then
						targetIdx = i
						break
					end
				end
			end
		end
	end

	if not targetIdx then
		PlayerDataService.SendToast(player, "Error", "No eligible pet found for fusion.")
		return
	end

	local targetPet = profile.OwnedPets[targetIdx]
	local petDef = PetsData.GetById(targetPet.PetId)
	if not petDef then
		return
	end

	local currentTier: PetTier = state.PetTiers[targetPet.InstanceId] or "Normal"
	if currentTier == "Golden" then
		PlayerDataService.SendToast(player, "Info", "This pet is already Golden (2.25x)!")
		return
	end

	local nextTier: PetTier = if currentTier == "Normal" then "Shiny" else "Golden"

	-- Look for a duplicate of the same PetId and same currentTier to fuse (prefer unequipped duplicate)
	local sacrificeIdx: number? = nil
	for i, petInst in profile.OwnedPets do
		if i ~= targetIdx and petInst.PetId == targetPet.PetId then
			local otherTier: PetTier = state.PetTiers[petInst.InstanceId] or "Normal"
			if otherTier == currentTier then
				if not petInst.Equipped then
					sacrificeIdx = i
					break
				elseif not sacrificeIdx then
					sacrificeIdx = i
				end
			end
		end
	end

	local cost: number
	if nextTier == "Shiny" then
		cost = if sacrificeIdx then SHINY_FUSE_COST else SHINY_UPGRADE_COST
	else
		cost = if sacrificeIdx then GOLDEN_FUSE_COST else GOLDEN_UPGRADE_COST
	end

	if not PlayerDataService.SpendCoins(player, cost) then
		PlayerDataService.SendToast(
			player,
			"Error",
			string.format("Need %d Coins for %s fusion.", cost, nextTier)
		)
		return
	end

	-- Consume duplicate copy if fusing 2 -> 1
	if sacrificeIdx then
		local removed = profile.OwnedPets[sacrificeIdx]
		state.PetTiers[removed.InstanceId] = nil
		table.remove(profile.OwnedPets, sacrificeIdx)
		PlayerDataService.MarkDirty(player)
	end

	state.PetTiers[targetPet.InstanceId] = nextTier
	state.Dirty = true
	PlayerDataService.SyncToClient(player)
	syncState(player)

	local multLabel = if nextTier == "Golden" then "2.25x" else "1.5x"
	local actionLabel = if sacrificeIdx then "Fused" else "Upgraded"
	PlayerDataService.SendToast(
		player,
		"Unlock",
		string.format("%s %s %s (%s stats)!", actionLabel, nextTier, petDef.DisplayName, multLabel)
	)
	fireMemeEvent(
		player,
		"PetFusion",
		if nextTier == "Golden"
			then "GOLDEN PET. *slow blink* Acceptable."
			else "*ear twitch* Shiny pet. Faster now."
	)
end

local function onRequestRebirth(player: Player, _payload: unknown)
	if not RateLimitGuard.Allow(player, "Rebirth", 1.0) then
		return
	end

	local profile = PlayerDataService.GetProfile(player)
	if not profile then
		return
	end

	local state = getOrCreateState(player)
	if state.RebirthCount >= MAX_REBIRTHS then
		PlayerDataService.SendToast(player, "Info", "Max Rebirth rank reached!")
		return
	end

	local hasProgress = profile.UnlockedWorlds.World2 == true or countTotalBossDefeats(profile) >= 1
	if not hasProgress then
		PlayerDataService.SendToast(
			player,
			"Error",
			"Defeat a Boss or unlock World 2 before Rebirthing."
		)
		return
	end

	local cost = getRebirthCost(state.RebirthCount)
	if not PlayerDataService.SpendCoins(player, cost) then
		PlayerDataService.SendToast(
			player,
			"Error",
			string.format("Need %d Coins to Rebirth.", cost)
		)
		return
	end

	state.RebirthCount += 1
	local newlyUnlockedTrail = unlockEligibleTrails(state)
	if newlyUnlockedTrail and state.EquippedTrail == "None" then
		state.EquippedTrail = newlyUnlockedTrail
	end
	state.Dirty = true

	syncState(player)

	local trailNote = ""
	if newlyUnlockedTrail then
		local def = TRAIL_BY_ID[newlyUnlockedTrail]
		if def then
			trailNote = " Unlocked trail: " .. def.DisplayName .. "!"
		end
	end

	PlayerDataService.SendToast(
		player,
		"Unlock",
		string.format(
			"Rebirth #%d complete! (+%d%% Coins, +%.1f Speed)%s",
			state.RebirthCount,
			math.round(state.RebirthCount * REBIRTH_COIN_BONUS_PER_LEVEL * 100),
			state.RebirthCount * REBIRTH_SPEED_BONUS_PER_LEVEL,
			trailNote
		)
	)
	fireMemeEvent(player, "Rebirth", "*slow blink* Rebirth complete. ...Faster now.")
end

local function onRequestEquipTrail(player: Player, payload: unknown)
	if not RateLimitGuard.Allow(player, "EquipTrail", 0.25) then
		return
	end
	if typeof(payload) ~= "table" then
		return
	end

	local trailId = (payload :: { [string]: unknown }).TrailId
	if not RateLimitGuard.IsValidString(trailId, 32) then
		return
	end

	local id = trailId :: string
	local state = getOrCreateState(player)
	if id ~= "None" then
		local def = TRAIL_BY_ID[id]
		if not def then
			return
		end
		if not state.UnlockedTrails[id] then
			PlayerDataService.SendToast(
				player,
				"Error",
				string.format(
					"Requires Rebirth #%d to unlock %s.",
					def.RequiredRebirths,
					def.DisplayName
				)
			)
			return
		end
	end

	state.EquippedTrail = id
	state.Dirty = true
	syncState(player)

	local label = if id == "None"
		then "Trail unequipped."
		else string.format("Equipped trail: %s!", TRAIL_BY_ID[id].DisplayName)
	PlayerDataService.SendToast(player, "Info", label)
end

local function onRequestState(player: Player, _payload: unknown)
	if not RateLimitGuard.Allow(player, "CraftRebirthState", 0.4) then
		return
	end
	syncState(player)
end

local PetCraftAndRebirthService = {
	Order = 34,
}

function PetCraftAndRebirthService.GetPetTier(player: Player, instanceId: string): PetTier
	local state = playerStates[player]
	if not state then
		return "Normal"
	end
	return state.PetTiers[instanceId] or "Normal"
end

function PetCraftAndRebirthService.GetPetTierMultiplier(player: Player, instanceId: string): number
	return getTierMultiplier(PetCraftAndRebirthService.GetPetTier(player, instanceId))
end

function PetCraftAndRebirthService.GetRebirthCount(player: Player): number
	local state = playerStates[player]
	return if state then state.RebirthCount else 0
end

function PetCraftAndRebirthService.Init()
	craftRebirthSyncRemote = Registry.GetOrCreateEvent("CraftRebirthSync")
	memeEventRemote = Registry.GetOrCreateEvent("PatrikMemeEvent")

	local craftRemote = Registry.GetOrCreateEvent("RequestCraftPet")
	local rebirthRemote = Registry.GetOrCreateEvent("RequestRebirth")
	local trailRemote = Registry.GetOrCreateEvent("RequestEquipTrail")
	local stateRemote = Registry.GetOrCreateEvent("RequestCraftRebirthState")

	table.insert(globalConnections, craftRemote.OnServerEvent:Connect(onRequestCraftPet))
	table.insert(globalConnections, rebirthRemote.OnServerEvent:Connect(onRequestRebirth))
	table.insert(globalConnections, trailRemote.OnServerEvent:Connect(onRequestEquipTrail))
	table.insert(globalConnections, stateRemote.OnServerEvent:Connect(onRequestState))

	local ok, storeOrErr = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok and storeOrErr then
		dataStore = storeOrErr :: DataStore
	else
		memoryFallback = true
	end

	StatService.RegisterBonusProvider(function(player: Player): StatService.BonusSnapshot?
		local state = playerStates[player]
		if not state then
			return nil
		end
		return {
			ExtraWalkSpeed = state.RebirthCount * REBIRTH_SPEED_BONUS_PER_LEVEL,
			RebirthCoinMultiplier = 1 + state.RebirthCount * REBIRTH_COIN_BONUS_PER_LEVEL,
			GetPetTierMultiplier = function(instanceId: string): number
				return getTierMultiplier(state.PetTiers[instanceId])
			end,
		}
	end)
end

function PetCraftAndRebirthService.Start() end

function PetCraftAndRebirthService.OnPlayerAdded(player: Player)
	local loaded = loadState(player.UserId)
	if player.Parent ~= Players then
		return
	end
	playerStates[player] = loaded

	local conns: { RBXScriptConnection } = {}
	-- Re-apply Shiny/Golden & Rebirth multipliers whenever PlayerDataService syncs base CoinMultiplier
	table.insert(
		conns,
		player:GetAttributeChangedSignal("CoinMultiplier"):Connect(function()
			if not reapplyingAttributes[player] then
				reapplyPlayerStatsGuarded(player)
			end
		end)
	)
	playerConnections[player] = conns

	syncState(player)
end

function PetCraftAndRebirthService.OnPlayerRemoving(player: Player)
	local conns = playerConnections[player]
	if conns then
		for _, conn in conns do
			conn:Disconnect()
		end
		playerConnections[player] = nil
	end

	local state = playerStates[player]
	playerStates[player] = nil
	reapplyingAttributes[player] = nil

	if state and state.Dirty then
		saveState(player.UserId, state)
	end
end

function PetCraftAndRebirthService.OnShutdown()
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)

	for player, state in playerStates do
		if state.Dirty then
			saveState(player.UserId, state)
		end
	end
end

return table.freeze(PetCraftAndRebirthService)
