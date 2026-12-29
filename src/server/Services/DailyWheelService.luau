--!strict

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local DailyRewards = require(DataFolder:WaitForChild("DailyRewards") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local MonetizationProfileService =
	require(script.Parent:WaitForChild("MonetizationProfileService") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)
local ShopService = require(script.Parent:WaitForChild("ShopService") :: ModuleScript)
local StatService = require(script.Parent:WaitForChild("StatService") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity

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

local function isPupupomppuMode(): boolean
	return Workspace:FindFirstChild("World") ~= nil
end

local function rollWheelSector(isPupupomppu: boolean): DailyRewards.WheelSectorDef
	local sectors = DailyRewards.GetActiveWheelSectors(isPupupomppu)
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

local function grantWheelSectorReward(
	player: Player,
	sector: DailyRewards.WheelSectorDef,
	isPupupomppu: boolean
): string
	if isPupupomppu then
		if sector.Kind == "Cash" then
			PlotAndEconomyService.AddCash(player, sector.Amount)
			return sector.Label
		elseif sector.Kind == "JumpPower" then
			PlotAndEconomyService.AddJumpPower(player, sector.Amount)
			return sector.Label
		elseif sector.Kind == "Heat" then
			PlotAndEconomyService.ActivateHeatMultiplier(player, sector.Amount)
			return sector.Label
		elseif sector.Kind == "Egg" and sector.EggRarity then
			PlotAndEconomyService.AddEggToInventory(player, sector.EggRarity :: EggRarity, 1)
			return sector.Label .. " (sent to Plot!)"
		end
		return sector.Label
	end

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
		return string.format("%s (already owned -> +150 Coins)", sector.Label)
	end
	return sector.Label
end

local function sendWheelError(player: Player, message: string, freeAt: number)
	if wheelResultRemote and player.Parent == Players then
		wheelResultRemote:FireClient(player, {
			Error = message,
			NextFreeSpinAt = freeAt,
		})
	end
end

-- [DEV 3] Spins bought with Robux or won from packs. Used automatically once the free spin is gone.
local function tryUseBonusSpin(player: Player): boolean
	local profile = MonetizationProfileService.Get(player)
	local spins = if profile then profile.BonusWheelSpins or 0 else 0
	if not profile or spins <= 0 then
		return false
	end
	profile.BonusWheelSpins = spins - 1
	MonetizationProfileService.Sync(player)
	MonetizationProfileService.RequestSave(player)
	return true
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

	local pupuMode = isPupupomppuMode()
	local now = os.time()
	local freeAt = nextFreeSpinAt[player] or 0

	if usePaidSpin then
		local paid = if pupuMode
			then PlotAndEconomyService.SpendCash(player, DailyRewards.PaidSpinCost)
			else PlayerDataService.SpendCoins(player, DailyRewards.PaidSpinCost)
		if not paid then
			local errMsg = if pupuMode
				then string.format("Need $%d Cash for an Extra Spin!", DailyRewards.PaidSpinCost)
				else string.format(
					"Need %d Coins for an Extra Spin!",
					DailyRewards.PaidSpinCost
				)
			sendWheelError(player, errMsg, freeAt)
			if not pupuMode then
				PlayerDataService.SendToast(player, "Error", errMsg)
			end
			return
		end
	elseif now < freeAt then
		if not (pupuMode and tryUseBonusSpin(player)) then
			local errMsg =
				string.format("Next Free Spin in %s", formatRemainingCooldown(freeAt - now))
			sendWheelError(player, errMsg, freeAt)
			if not pupuMode then
				PlayerDataService.SendToast(player, "Info", errMsg)
			end
			return
		end
	else
		freeAt = now + DailyRewards.FreeSpinCooldownSeconds
		nextFreeSpinAt[player] = freeAt
		player:SetAttribute("NextFreeSpinAt", freeAt)
		task.spawn(saveNextSpinTime, player.UserId, freeAt)
	end

	local winningSector = rollWheelSector(pupuMode)
	local rewardText = grantWheelSectorReward(player, winningSector, pupuMode)

	if not pupuMode then
		PlayerDataService.SendToast(player, "Reward", string.format("Daily Wheel: %s!", rewardText))
	end

	if wheelResultRemote and player.Parent == Players then
		wheelResultRemote:FireClient(player, {
			SectorIndex = winningSector.Index,
			SectorId = winningSector.Id,
			RewardLabel = rewardText,
			NextFreeSpinAt = freeAt,
			PaidSpin = usePaidSpin,
			IsPupupomppu = pupuMode,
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
