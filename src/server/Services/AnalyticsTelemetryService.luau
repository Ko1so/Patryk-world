--!strict
-- [DEV 3] Soft-launch telemetry (Order = 50). Read-only: it observes attributes, the event bus and
-- remotes, and never changes gameplay. AnalyticsService records nothing in Studio.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DevProductConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("DevProductConfig") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local DevProductService = require(script.Parent:WaitForChild("DevProductService") :: ModuleScript)
local GameEventBus = require(script.Parent:WaitForChild("GameEventBus") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile

type Session = {
	StepsLogged: { [number]: boolean },
	LastCash: number,
	EarnedSinceFlush: number,
	Snapshot: { [string]: number },
	Offers: number,
	Clicks: number,
	LastShopRequest: string?,
	LastShopRequestAt: number,
}

local CASH_FLUSH_SECONDS = 120
local SHOP_REQUEST_SECONDS = 1.5
-- Purchases that leave no counter in the profile are named after the request that caused them.
local SHOP_REQUESTS: { [string]: string } = table.freeze({
	[Remotes.EventNames.RequestEnchantPet] = "PetEnchant",
	[Remotes.EventNames.RequestBuyRestockItem] = "RestockShop",
	[Remotes.EventNames.RequestBuyEgg] = "ShopEgg",
	[Remotes.EventNames.OverclockBreed] = "OverclockBreed",
	[Remotes.EventNames.RollPetEnchant] = "RollPetEnchant",
	[Remotes.EventNames.OverclockEnchant] = "OverclockEnchant",
	[Remotes.EventNames.BuyIncubatorSlot] = "IncubatorSlot",
})
local FUNNEL_STEPS: { [number]: string } = table.freeze({
	"Joined",
	"Launched Space Jump",
	"Reached Bronze Gate",
	"Hatched First Pet",
	"Used Dance Pad",
	"Second Heist",
})

local globalJanitor = Janitor.new()
local playerJanitors: { [Player]: Janitor.Janitor } = {}
local sessions: { [Player]: Session } = {}

local AnalyticsTelemetryService = {
	Order = 50,
}

local function logFunnel(player: Player, step: number)
	local session = sessions[player]
	if not session or session.StepsLogged[step] then
		return
	end
	session.StepsLogged[step] = true
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, FUNNEL_STEPS[step])
	end)
end

local function logCustom(player: Player, eventName: string, value: number?, detail: string?)
	pcall(function()
		AnalyticsService:LogCustomEvent(
			player,
			eventName,
			value,
			if detail then { [Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = detail } else nil
		)
	end)
end

local function logCash(
	player: Player,
	flow: Enum.AnalyticsEconomyFlowType,
	amount: number,
	balance: number,
	transaction: Enum.AnalyticsEconomyTransactionType,
	sku: string
)
	pcall(function()
		AnalyticsService:LogEconomyEvent(
			player,
			flow,
			"Cash",
			amount,
			balance,
			transaction.Name,
			sku
		)
	end)
end

local function countKeys(map: { [any]: any }): number
	local count = 0
	for _ in map do
		count += 1
	end
	return count
end

-- Counters whose growth explains what a Cash decrease was spent on.
local function snapshotOf(profile: PupupomppuProfile): { [string]: number }
	return {
		LegUpgrade = countKeys(profile.OwnedLegs),
		Tool = countKeys(profile.OwnedTools),
		Trail = countKeys(profile.OwnedTrails),
		Dance = countKeys(profile.OwnedDances),
		DancePad = profile.DancePadLevel,
		PetSlot = profile.MaxEquippedPets,
		IncubatorSlot = profile.UnlockedIncubators or 0,
	}
end

local function flushEarnings(player: Player, session: Session)
	if session.EarnedSinceFlush > 0 then
		logCash(
			player,
			Enum.AnalyticsEconomyFlowType.Source,
			session.EarnedSinceFlush,
			session.LastCash,
			Enum.AnalyticsEconomyTransactionType.Gameplay,
			"PetIncome"
		)
		session.EarnedSinceFlush = 0
	end
end

local function onCashChanged(player: Player)
	local session = sessions[player]
	local profile = PlotAndEconomyService.GetProfile(player)
	if not session or not profile then
		return
	end
	local delta = profile.Cash - session.LastCash
	session.LastCash = profile.Cash
	if delta > 0 then
		-- Auto-collect ticks every second, so income is summed and sent every two minutes.
		session.EarnedSinceFlush += delta
	elseif delta < 0 then
		local after = snapshotOf(profile)
		local requestAge = os.clock() - session.LastShopRequestAt
		local sku = if session.LastShopRequest and requestAge < SHOP_REQUEST_SECONDS
			then session.LastShopRequest
			else "Other"
		for name, value in after do
			if value > (session.Snapshot[name] or 0) then
				sku = name
				break
			end
		end
		session.Snapshot = after
		logCash(
			player,
			Enum.AnalyticsEconomyFlowType.Sink,
			-delta,
			profile.Cash,
			Enum.AnalyticsEconomyTransactionType.Shop,
			sku
		)
	end
end

local function onEggCarried(carrier: Player)
	if carrier:GetAttribute("CarriedEggRarity") == nil then
		return
	end
	for _, other in Players:GetPlayers() do
		local session = sessions[other]
		if other ~= carrier and session and other:GetAttribute("InRunZone") ~= true then
			session.Offers += 1
		end
	end
end

function AnalyticsTelemetryService.Init()
	globalJanitor:Add(
		GameEventBus.Connect(
			"HeistExtracted",
			function(player: Player, rarity: string, gateTier: number)
				local session = sessions[player]
				if session and session.StepsLogged[3] then
					logFunnel(player, 6)
				end
				logFunnel(player, 3)
				logCustom(player, "ExtractionGateTier", gateTier, rarity)
			end
		)
	)
	globalJanitor:Add(
		GameEventBus.Connect(
			"EggStolen",
			function(
				thief: Player,
				_victim: Player,
				rarity: string,
				_distance: number,
				isClutch: boolean
			)
				logCustom(thief, if isClutch then "ClutchSteal" else "EggSteal", 1, rarity)
			end
		)
	)
	globalJanitor:Add(GameEventBus.Connect("PetHatched", function(player: Player)
		logFunnel(player, 4)
	end))
	-- [M15 DEV 3] Progression 2.0, Overclock, Streak Restore & Endless Altitude custom telemetry
	globalJanitor:Add(
		GameEventBus.Connect(
			"OverclockResolved",
			function(
				player: Player,
				machineType: string,
				success: boolean,
				targetTier: any,
				isCrit: boolean?
			)
				local outcome = if isCrit == true
					then "Crit"
					elseif success then "Success"
					else "Fail"
				local detail =
					string.format("%s:%s:%s", tostring(machineType), tostring(targetTier), outcome)
				logCustom(player, "OverclockAttempt", if success then 1 else 0, detail)
			end
		)
	)
	globalJanitor:Add(
		GameEventBus.Connect("StreakRestored", function(player: Player, restoredStreak: number)
			local count = if typeof(restoredStreak) == "number" then restoredStreak else 0
			logCustom(player, "StreakRestoreConverted", count, string.format("Streak_%d", count))
		end)
	)
	globalJanitor:Add(
		GameEventBus.Connect(
			"EndlessAltitudeRecord",
			function(player: Player, altitudeY: number, endlessTiers: number?)
				local alt = if typeof(altitudeY) == "number" then math.floor(altitudeY + 0.5) else 0
				local tiers = if typeof(endlessTiers) == "number" then endlessTiers else 1
				logCustom(player, "EndlessAltitudeRecord", alt, string.format("Tier_%d", tiers))
			end
		)
	)
	globalJanitor:Add(
		GameEventBus.Connect("PlayerLevelUp", function(player: Player, newLevel: number)
			local lv = if typeof(newLevel) == "number" then math.floor(newLevel) else 1
			logCustom(player, "PlayerLevelUp", lv, string.format("Lv_%d", lv))
		end)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestInterceptLaunch).OnServerEvent
			:Connect(function(player: Player)
				local session = sessions[player]
				if session and session.Clicks < session.Offers then
					session.Clicks += 1
				end
			end)
	)
	for remoteName, sku in SHOP_REQUESTS do
		globalJanitor:Add(
			Remotes.GetEvent(remoteName).OnServerEvent:Connect(function(player: Player)
				local session = sessions[player]
				if session then
					session.LastShopRequest = sku
					session.LastShopRequestAt = os.clock()
				end
			end)
		)
	end
	DevProductService.OnPurchaseCompleted(
		function(player: Player, def: DevProductConfig.DevProductDef)
			logCustom(player, "RobuxPurchase", def.RobuxPrice, def.Id)
		end
	)
end

function AnalyticsTelemetryService.Start()
	globalJanitor:Add(task.spawn(function()
		while true do
			task.wait(CASH_FLUSH_SECONDS)
			for player, session in sessions do
				flushEarnings(player, session)
			end
		end
	end))
end

function AnalyticsTelemetryService.OnPlayerAdded(player: Player)
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return
	end
	local session: Session = {
		StepsLogged = {},
		LastCash = profile.Cash,
		EarnedSinceFlush = 0,
		Snapshot = snapshotOf(profile),
		Offers = 0,
		Clicks = 0,
		LastShopRequestAt = 0,
	}
	sessions[player] = session
	-- Returning players already passed these; Roblox ignores repeats, this avoids sending them.
	if profile.TotalExtractions >= 1 then
		session.StepsLogged[3] = true
	end
	if profile.TotalExtractions >= 2 then
		session.StepsLogged[6] = true
	end
	if #profile.Pets > 0 then
		session.StepsLogged[4] = true
	end
	logFunnel(player, 1)

	local janitor = Janitor.new()
	playerJanitors[player] = janitor
	janitor:Add(player:GetAttributeChangedSignal("PupuCash"):Connect(function()
		onCashChanged(player)
	end))
	janitor:Add(player:GetAttributeChangedSignal("InRunZone"):Connect(function()
		if player:GetAttribute("InRunZone") == true then
			logFunnel(player, 2)
		end
	end))
	janitor:Add(player:GetAttributeChangedSignal("IsDanceTraining"):Connect(function()
		if player:GetAttribute("IsDanceTraining") == true then
			logFunnel(player, 5)
		end
	end))
	janitor:Add(player:GetAttributeChangedSignal("CarriedEggRarity"):Connect(function()
		onEggCarried(player)
	end))
end

function AnalyticsTelemetryService.OnPlayerRemoving(player: Player)
	local session = sessions[player]
	if session then
		flushEarnings(player, session)
		if session.Offers > 0 then
			logCustom(player, "InterceptClickPercent", session.Clicks / session.Offers * 100)
		end
	end
	sessions[player] = nil
	local janitor = playerJanitors[player]
	if janitor then
		janitor:Destroy()
		playerJanitors[player] = nil
	end
end

function AnalyticsTelemetryService.OnShutdown()
	globalJanitor:Cleanup()
end

return table.freeze(AnalyticsTelemetryService)
