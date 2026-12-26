--!strict

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local DailyRewards = require(DataFolder:WaitForChild("DailyRewards") :: ModuleScript)

local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)
local ShopService = require(script.Parent:WaitForChild("ShopService") :: ModuleScript)
local StatService = require(script.Parent:WaitForChild("StatService") :: ModuleScript)

local WHEEL_STORE_NAME = "PatrykWorld_DailyWheel_v1"
local SPIN_RATE_LIMIT_SECONDS = 1.5
local MEGA_TURBO_MULTIPLIER = 1.35
local MEGA_TURBO_DURATION = 15.0

local rng = Random.new()
local nextFreeSpinAt: { [Player]: number } = {}
local globalConnections: { RBXScriptConnection } = {}

local wheelStore: DataStore? = nil
local memoryFallback = false
local wheelResultRemote: RemoteEvent? = nil
local dailyStateSyncRemote: RemoteEvent? = nil

local function rollWheelSector(): DailyRewards.WheelSectorDef
	local sectors = DailyRewards.WheelSectors
	local totalWeight = 0
	for _, sector in sectors do
		totalWeight += math.max(0, sector.Weight)
	end

	local roll = rng:NextNumber(0, totalWeight)
	local accum = 0
	for _, sector in sectors do
		accum += math.max(0, sector.Weight)
		if roll <= accum then
			return sector
		end
	end

	return sectors[1]
end

local function loadNextSpinTime(userId: number): number
	if memoryFallback or not wheelStore then
		return 0
	end

	local store = wheelStore :: DataStore
	local ok, val = pcall(function()
		return store:GetAsync(string.format("wheel_%d", userId))
	end)
	if ok and typeof(val) == "number" and val == val and math.abs(val) < math.huge then
		return math.max(0, math.floor(val))
	end
	if not ok and RunService:IsStudio() then
		memoryFallback = true
	end
	return 0
end

local function saveNextSpinTime(userId: number, timestamp: number)
	if memoryFallback or not wheelStore then
		return
	end

	local store = wheelStore :: DataStore
	local ok = pcall(function()
		store:SetAsync(string.format("wheel_%d", userId), timestamp)
	end)
	if not ok and RunService:IsStudio() then
		memoryFallback = true
	end
end

local function formatRemainingCooldown(seconds: number): string
	local clamped = math.max(1, math.floor(seconds))
	local hours = math.floor(clamped / 3600)
	local mins = math.floor((clamped % 3600) / 60)
	if hours > 0 then
		return string.format("%dh %dm", hours, mins)
	end
	return string.format("%dm %ds", mins, clamped % 60)
end

local function grantWheelSectorReward(player: Player, sector: DailyRewards.WheelSectorDef): string
	if sector.Kind == "Coins" then
		PlayerDataService.AddCoins(player, sector.Amount)
		return sector.Label
	elseif sector.Kind == "Turbo" then
		if sector.Amount > 0 then
			PlayerDataService.AddCoins(player, sector.Amount)
		end
		StatService.ApplyTempBuff(
			player,
			"WheelMegaTurbo",
			MEGA_TURBO_MULTIPLIER,
			1.0,
			MEGA_TURBO_DURATION
		)
		return sector.Label
	elseif sector.Kind == "Gear" and sector.Category and sector.ItemId then
		local granted = ShopService.GrantBossDrop(player, sector.Category, sector.ItemId)
		if granted then
			return sector.Label
		end
		return string.format("%s (omistit jo -> +150 kolikkoa)", sector.Label)
	end
	return sector.Label
end

local function onRequestSpinDailyWheel(player: Player, payload: unknown)
	if not RateLimitGuard.Allow(player, "SpinDailyWheel", SPIN_RATE_LIMIT_SECONDS) then
		return
	end

	local usePaidSpin = false
	if typeof(payload) == "table" then
		usePaidSpin = (payload :: { [string]: unknown }).UsePaidSpin == true
	elseif payload ~= nil then
		return
	end

	local now = os.time()
	local freeAt = nextFreeSpinAt[player] or 0

	if usePaidSpin then
		if not PlayerDataService.SpendCoins(player, DailyRewards.PaidSpinCost) then
			PlayerDataService.SendToast(
				player,
				"Error",
				string.format("Tarvitset %d kolikkoa lisäspinniin!", DailyRewards.PaidSpinCost)
			)
			return
		end
	else
		if now < freeAt then
			PlayerDataService.SendToast(
				player,
				"Info",
				string.format("Seuraava ilmainen spinni: %s", formatRemainingCooldown(freeAt - now))
			)
			return
		end
		freeAt = now + DailyRewards.FreeSpinCooldownSeconds
		nextFreeSpinAt[player] = freeAt
		player:SetAttribute("NextFreeSpinAt", freeAt)
		task.spawn(saveNextSpinTime, player.UserId, freeAt)
	end

	local winningSector = rollWheelSector()
	local rewardText = grantWheelSectorReward(player, winningSector)

	PlayerDataService.SendToast(player, "Reward", string.format("Onnenpyörä: %s!", rewardText))

	if wheelResultRemote and player.Parent == Players then
		wheelResultRemote:FireClient(player, {
			SectorIndex = winningSector.Index,
			SectorId = winningSector.Id,
			RewardLabel = rewardText,
			NextFreeSpinAt = freeAt,
			PaidSpin = usePaidSpin,
		})
	end

	if dailyStateSyncRemote and player.Parent == Players then
		dailyStateSyncRemote:FireClient(player, {
			NextFreeSpinAt = freeAt,
		})
	end
end

local DailyWheelService = {
	Order = 46,
}

function DailyWheelService.GetNextFreeSpinAt(player: Player): number
	return nextFreeSpinAt[player] or 0
end

function DailyWheelService.Init()
	wheelResultRemote = Registry.GetOrCreateEvent("DailyWheelResult")
	dailyStateSyncRemote = Registry.GetOrCreateEvent("DailyStateSync")
	local spinRemote = Registry.GetOrCreateEvent("RequestSpinDailyWheel")
	table.insert(globalConnections, spinRemote.OnServerEvent:Connect(onRequestSpinDailyWheel))

	local ok, storeOrErr = pcall(function()
		return DataStoreService:GetDataStore(WHEEL_STORE_NAME)
	end)
	if ok and storeOrErr then
		wheelStore = storeOrErr :: DataStore
	else
		memoryFallback = true
	end
end

function DailyWheelService.Start() end

function DailyWheelService.OnPlayerAdded(player: Player)
	local nextAt = loadNextSpinTime(player.UserId)
	if player.Parent ~= Players then
		return
	end
	nextFreeSpinAt[player] = nextAt
	player:SetAttribute("NextFreeSpinAt", nextAt)
end

function DailyWheelService.OnPlayerRemoving(player: Player)
	nextFreeSpinAt[player] = nil
end

function DailyWheelService.OnShutdown()
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)
end

return table.freeze(DailyWheelService)
