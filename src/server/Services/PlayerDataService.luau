--!strict

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local PetsData = require(DataFolder:WaitForChild("Pets") :: ModuleScript)
local ShoesData = require(DataFolder:WaitForChild("Shoes") :: ModuleScript)
local WeaponsData = require(DataFolder:WaitForChild("Weapons") :: ModuleScript)
local WorldsData = require(DataFolder:WaitForChild("Worlds") :: ModuleScript)

local DATASTORE_NAME = "PatrykWorld_Profile_v1"
local RETRY_DELAYS = { 0.5, 1.5, 3.0 }
local MAX_SAVE_ATTEMPTS = 3

local profiles: { [Player]: Types.PlayerProfile } = {}
local dirtyPlayers: { [Player]: boolean } = {}
local activeUserIds: { [Player]: number } = {}

local dataStore: DataStore? = nil
local memoryFallback = false
local warnedFallback = false
local autoSaveThread: thread? = nil
local shuttingDown = false

local profileUpdatedRemote: RemoteEvent? = nil
local toastRemote: RemoteEvent? = nil

local function isFiniteNumber(value: unknown): boolean
	return typeof(value) == "number" and value == value and math.abs(value) < math.huge
end

local function enableMemoryFallback(reason: string)
	memoryFallback = true
	if not warnedFallback then
		warnedFallback = true
		warn(
			string.format(
				"[PlayerDataService] Switching to in-memory Studio fallback (%s). Data will not persist across sessions.",
				reason
			)
		)
	end
end

local function sanitizeProfile(raw: unknown): Types.PlayerProfile
	local defaults = Config.CreateDefaultProfile()
	if typeof(raw) ~= "table" then
		return defaults
	end

	local data = raw :: { [string]: unknown }
	local profile: Types.PlayerProfile = defaults

	if isFiniteNumber(data.Coins) then
		profile.Coins = math.max(0, math.floor(data.Coins :: number))
	end

	if typeof(data.UnlockedWorlds) == "table" then
		for worldId, unlocked in data.UnlockedWorlds :: { [unknown]: unknown } do
			if
				typeof(worldId) == "string"
				and typeof(unlocked) == "boolean"
				and WorldsData.GetById(worldId)
			then
				profile.UnlockedWorlds[worldId] = unlocked
			end
		end
	end
	profile.UnlockedWorlds.World1 = true

	if typeof(data.DefeatedBosses) == "table" then
		for bossId, count in data.DefeatedBosses :: { [unknown]: unknown } do
			if typeof(bossId) == "string" and isFiniteNumber(count) then
				profile.DefeatedBosses[bossId] = math.max(0, math.floor(count :: number))
			end
		end
	end

	if typeof(data.BestTimes) == "table" then
		for worldId, elapsed in data.BestTimes :: { [unknown]: unknown } do
			if
				typeof(worldId) == "string"
				and isFiniteNumber(elapsed)
				and (elapsed :: number) > 0
			then
				profile.BestTimes[worldId] = elapsed :: number
			end
		end
	end

	if isFiniteNumber(data.BestBossRushWave) then
		profile.BestBossRushWave = math.max(0, math.floor(data.BestBossRushWave :: number))
	end

	if typeof(data.OwnedShoes) == "table" then
		for shoeId, owned in data.OwnedShoes :: { [unknown]: unknown } do
			if typeof(shoeId) == "string" and owned == true and ShoesData.GetById(shoeId) then
				profile.OwnedShoes[shoeId] = true
			end
		end
	end
	profile.OwnedShoes[ShoesData.DefaultId] = true

	if
		typeof(data.EquippedShoe) == "string"
		and profile.OwnedShoes[data.EquippedShoe] == true
		and ShoesData.GetById(data.EquippedShoe)
	then
		profile.EquippedShoe = data.EquippedShoe
	end

	if typeof(data.OwnedWeapons) == "table" then
		for weaponId, owned in data.OwnedWeapons :: { [unknown]: unknown } do
			if typeof(weaponId) == "string" and owned == true and WeaponsData.GetById(weaponId) then
				profile.OwnedWeapons[weaponId] = true
			end
		end
	end
	profile.OwnedWeapons[WeaponsData.DefaultId] = true

	if
		typeof(data.EquippedWeapon) == "string"
		and profile.OwnedWeapons[data.EquippedWeapon] == true
		and WeaponsData.GetById(data.EquippedWeapon)
	then
		profile.EquippedWeapon = data.EquippedWeapon
	end

	if typeof(data.OwnedPets) == "table" then
		local equippedCount = 0
		for _, entry in data.OwnedPets :: { unknown } do
			if typeof(entry) == "table" then
				local petTable = entry :: { [string]: unknown }
				local instanceId = petTable.InstanceId
				local petId = petTable.PetId
				local equipped = petTable.Equipped == true
				if
					typeof(instanceId) == "string"
					and typeof(petId) == "string"
					and PetsData.GetById(petId)
				then
					if equipped and equippedCount >= Config.MaxEquippedPets then
						equipped = false
					elseif equipped then
						equippedCount += 1
					end
					table.insert(profile.OwnedPets, {
						InstanceId = instanceId,
						PetId = petId,
						Equipped = equipped,
					})
				end
			end
		end
	end

	profile.SchemaVersion = Config.ProfileSchemaVersion
	return profile
end

local function loadRawProfile(userId: number): unknown
	if memoryFallback or not dataStore then
		return nil
	end

	local key = string.format("player_%d", userId)
	local store = dataStore :: DataStore

	for attempt = 1, MAX_SAVE_ATTEMPTS do
		local ok, result = pcall(function()
			return store:GetAsync(key)
		end)
		if ok then
			return result
		end

		local errStr = tostring(result)
		if RunService:IsStudio() and string.find(errStr, "API", 1, true) then
			enableMemoryFallback(errStr)
			return nil
		end

		if attempt < MAX_SAVE_ATTEMPTS then
			task.wait(RETRY_DELAYS[attempt] or 1.5)
		else
			warn(
				string.format(
					"[PlayerDataService] Failed to load profile for %d: %s",
					userId,
					errStr
				)
			)
		end
	end

	return nil
end

local function saveRawProfile(userId: number, profile: Types.PlayerProfile): boolean
	if memoryFallback or not dataStore then
		return true
	end

	local key = string.format("player_%d", userId)
	local store = dataStore :: DataStore

	for attempt = 1, MAX_SAVE_ATTEMPTS do
		local ok, err = pcall(function()
			store:SetAsync(key, profile)
		end)
		if ok then
			return true
		end

		local errStr = tostring(err)
		if RunService:IsStudio() and string.find(errStr, "API", 1, true) then
			enableMemoryFallback(errStr)
			return true
		end

		if attempt < MAX_SAVE_ATTEMPTS then
			task.wait(RETRY_DELAYS[attempt] or 1.5)
		else
			warn(
				string.format(
					"[PlayerDataService] Failed to save profile for %d: %s",
					userId,
					errStr
				)
			)
		end
	end

	return false
end

local function updateLeaderstats(player: Player, profile: Types.PlayerProfile)
	-- In Pupupomppu mode (Workspace.World present), PlotAndEconomyService owns real Cash/BestJump/Rebirths leaderstats!
	if workspace:FindFirstChild("World") then
		return
	end
	local folder = player:FindFirstChild("leaderstats")
	if not folder or not folder:IsA("Folder") then
		folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
	end

	local coinsVal = folder:FindFirstChild("Coins")
	if not coinsVal or not coinsVal:IsA("IntValue") then
		coinsVal = Instance.new("IntValue")
		coinsVal.Name = "Coins"
		coinsVal.Parent = folder
	end
	(coinsVal :: IntValue).Value = profile.Coins

	local bestWaveVal = folder:FindFirstChild("BestWave")
	if not bestWaveVal or not bestWaveVal:IsA("IntValue") then
		bestWaveVal = Instance.new("IntValue")
		bestWaveVal.Name = "BestWave"
		bestWaveVal.Parent = folder
	end
	(bestWaveVal :: IntValue).Value = profile.BestBossRushWave

	local w1BestVal = folder:FindFirstChild("W1Best")
	if not w1BestVal or not w1BestVal:IsA("StringValue") then
		w1BestVal = Instance.new("StringValue")
		w1BestVal.Name = "W1Best"
		w1BestVal.Parent = folder
	end
	local bestW1 = profile.BestTimes.World1;
	(w1BestVal :: StringValue).Value = if bestW1 then string.format("%.2fs", bestW1) else "--"
end

local function syncPlayerAttributes(player: Player, profile: Types.PlayerProfile)
	player:SetAttribute("Coins", profile.Coins)
	for _, worldDef in WorldsData.List do
		local unlocked = worldDef.DefaultUnlocked or profile.UnlockedWorlds[worldDef.Id] == true
		player:SetAttribute("Unlocked_" .. worldDef.Id, unlocked)
	end
	player:SetAttribute("EquippedShoe", profile.EquippedShoe)
	player:SetAttribute("EquippedWeapon", profile.EquippedWeapon)

	local coinMultBonus = 0
	local bossDpsBonus = 0
	local speedBonus = 0
	for _, petInst in profile.OwnedPets do
		if petInst.Equipped then
			local def = PetsData.GetById(petInst.PetId)
			if def then
				coinMultBonus += def.CoinMultiplierBonus
				bossDpsBonus += def.BossDpsBonus
				speedBonus += def.SpeedBonus
			end
		end
	end

	player:SetAttribute("CoinMultiplier", 1 + coinMultBonus)
	player:SetAttribute("PetBossDps", bossDpsBonus)
	player:SetAttribute("PetSpeedBonus", speedBonus)
	updateLeaderstats(player, profile)
end

local PlayerDataService = {
	Order = 10,
}

function PlayerDataService.Init()
	profileUpdatedRemote = Registry.GetOrCreateEvent(Registry.RemoteNames.ProfileUpdated)
	toastRemote = Registry.GetOrCreateEvent(Registry.RemoteNames.ToastNotification)

	local ok, storeOrErr = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok and storeOrErr then
		dataStore = storeOrErr :: DataStore
	else
		enableMemoryFallback(tostring(storeOrErr))
	end
end

function PlayerDataService.Start()
	if autoSaveThread then
		return
	end

	autoSaveThread = task.spawn(function()
		while not shuttingDown do
			task.wait(Config.DataStoreAutoSaveSeconds)
			if shuttingDown then
				break
			end
			for player, isDirty in dirtyPlayers do
				if isDirty and player.Parent == Players then
					local profile = profiles[player]
					local userId = activeUserIds[player]
					if profile and userId then
						dirtyPlayers[player] = nil
						saveRawProfile(userId, profile)
					end
				end
			end
		end
	end)
end

function PlayerDataService.OnPlayerAdded(player: Player)
	activeUserIds[player] = player.UserId
	local raw = loadRawProfile(player.UserId)
	if player.Parent ~= Players then
		activeUserIds[player] = nil
		return
	end

	local profile = sanitizeProfile(raw)
	profiles[player] = profile
	dirtyPlayers[player] = nil

	syncPlayerAttributes(player, profile)
	PlayerDataService.SyncToClient(player)
end

function PlayerDataService.OnPlayerRemoving(player: Player)
	local profile = profiles[player]
	local userId = activeUserIds[player] or player.UserId
	local isDirty = dirtyPlayers[player] == true

	profiles[player] = nil
	dirtyPlayers[player] = nil
	activeUserIds[player] = nil

	if profile and isDirty then
		saveRawProfile(userId, profile)
	end
end

function PlayerDataService.OnShutdown()
	shuttingDown = true
	if autoSaveThread then
		task.cancel(autoSaveThread)
		autoSaveThread = nil
	end

	local pending = 0
	for player, profile in profiles do
		if dirtyPlayers[player] then
			local userId = activeUserIds[player] or player.UserId
			dirtyPlayers[player] = nil
			pending += 1
			task.spawn(function()
				saveRawProfile(userId, profile)
				pending -= 1
			end)
		end
	end

	local deadline = os.clock() + 8
	while pending > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end

function PlayerDataService.GetProfile(player: Player): Types.PlayerProfile?
	return profiles[player]
end

function PlayerDataService.MarkDirty(player: Player)
	if profiles[player] then
		dirtyPlayers[player] = true
	end
end

function PlayerDataService.SyncToClient(player: Player)
	local profile = profiles[player]
	if not profile or player.Parent ~= Players then
		return
	end

	syncPlayerAttributes(player, profile)
	if profileUpdatedRemote then
		profileUpdatedRemote:FireClient(player, profile)
	end
end

function PlayerDataService.SendToast(player: Player, kind: Types.ToastKind, text: string)
	if toastRemote and player.Parent == Players then
		local payload: Types.ToastPayload = {
			Kind = kind,
			Text = text,
		}
		toastRemote:FireClient(player, payload)
	end
end

function PlayerDataService.AddCoins(player: Player, amount: number): number
	local profile = profiles[player]
	if not profile or not isFiniteNumber(amount) or amount <= 0 then
		return if profile then profile.Coins else 0
	end

	local delta = math.floor(amount)
	if delta <= 0 then
		return profile.Coins
	end

	profile.Coins += delta
	dirtyPlayers[player] = true
	PlayerDataService.SyncToClient(player)
	return profile.Coins
end

function PlayerDataService.SpendCoins(player: Player, amount: number): boolean
	local profile = profiles[player]
	if not profile or not isFiniteNumber(amount) or amount < 0 then
		return false
	end

	local cost = math.floor(amount)
	if profile.Coins < cost then
		return false
	end

	profile.Coins -= cost
	dirtyPlayers[player] = true
	PlayerDataService.SyncToClient(player)
	return true
end

function PlayerDataService.UnlockWorld(player: Player, worldId: string): boolean
	local profile = profiles[player]
	if not profile or not WorldsData.GetById(worldId) then
		return false
	end

	if profile.UnlockedWorlds[worldId] == true then
		return false
	end

	profile.UnlockedWorlds[worldId] = true
	dirtyPlayers[player] = true
	PlayerDataService.SyncToClient(player)
	return true
end

function PlayerDataService.RecordBossDefeat(player: Player, bossId: string): number
	local profile = profiles[player]
	if not profile or typeof(bossId) ~= "string" or bossId == "" then
		return 0
	end

	local nextCount = (profile.DefeatedBosses[bossId] or 0) + 1
	profile.DefeatedBosses[bossId] = nextCount
	dirtyPlayers[player] = true
	PlayerDataService.SyncToClient(player)
	return nextCount
end

function PlayerDataService.UpdateBestTime(
	player: Player,
	worldId: string,
	elapsedSeconds: number
): boolean
	local profile = profiles[player]
	if
		not profile
		or not WorldsData.GetById(worldId)
		or not isFiniteNumber(elapsedSeconds)
		or elapsedSeconds <= 0
	then
		return false
	end

	local currentBest = profile.BestTimes[worldId]
	if currentBest and elapsedSeconds >= currentBest then
		return false
	end

	profile.BestTimes[worldId] = elapsedSeconds
	dirtyPlayers[player] = true
	PlayerDataService.SyncToClient(player)
	return true
end

function PlayerDataService.UpdateBestBossRushWave(player: Player, wave: number): boolean
	local profile = profiles[player]
	if not profile or not isFiniteNumber(wave) then
		return false
	end

	local intWave = math.floor(wave)
	if intWave <= profile.BestBossRushWave then
		return false
	end

	profile.BestBossRushWave = intWave
	dirtyPlayers[player] = true
	PlayerDataService.SyncToClient(player)
	return true
end

function PlayerDataService.IsMemoryFallback(): boolean
	return memoryFallback
end

return table.freeze(PlayerDataService)
