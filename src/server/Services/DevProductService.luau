--!strict
-- M11-03: Server-Authoritative Developer Products & Idempotent ProcessReceipt Engine (Order = 16).
-- Guarantees zero lost or duplicated Robux purchases via DataStore receipt deduplication,
-- tracks TotalRobuxSpent for the 3D Top Supporters Leaderboard, and supports instant Studio Dev-Test
-- fulfillment while ProductId == 0.

local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DevProductConfig = require(ConfigFolder:WaitForChild("DevProductConfig") :: ModuleScript)
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type DevProductId = DevProductConfig.DevProductId
type DevProductDef = DevProductConfig.DevProductDef

local RECEIPT_STORE_NAME = "Pupupomppu_Receipts_v1"
local PROMPT_COOLDOWN_SECONDS = 0.55

local receiptStore: DataStore? = nil
local useMemoryReceipts = false
local memoryReceipts: { [string]: boolean } = {}
local starterPackClaimed: { [number]: boolean } = {}
local supporterRobuxTotal: { [number]: number } = {}
local lastPromptAt: { [Player]: number } = {}

local globalJanitor = Janitor.new()
local noticeRemote: RemoteEvent? = nil
local boostActivatedCallbacks: { (Player, "Luck" | "Cash", number) -> () } = {}
local bonusSpinCallbacks: { (Player, number) -> () } = {}
local supporterSpentCallbacks: { (Player, number) -> () } = {}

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

local function notifyPlayer(player: Player, message: string, accent: Color3)
	if noticeRemote and player.Parent == Players then
		noticeRemote:FireClient(player, {
			Message = message,
			AccentColor = accent,
		})
	end
end

local function isReceiptProcessed(receiptKey: string): boolean
	if memoryReceipts[receiptKey] then
		return true
	end
	if useMemoryReceipts or not receiptStore then
		return false
	end
	local ok, val = pcall(function()
		return (receiptStore :: DataStore):GetAsync(receiptKey)
	end)
	if ok and val == true then
		memoryReceipts[receiptKey] = true
		return true
	end
	if not ok then
		local s = tostring(val)
		if string.find(s, "StudioAccessToApisNotAllowed", 1, true) then
			useMemoryReceipts = true
		end
	end
	return false
end

local function markReceiptProcessed(receiptKey: string): boolean
	memoryReceipts[receiptKey] = true
	if useMemoryReceipts or not receiptStore then
		return true
	end
	local ok, err = pcall(function()
		(receiptStore :: DataStore):UpdateAsync(receiptKey, function()
			return true
		end)
	end)
	if ok then
		return true
	end
	local s = tostring(err)
	if string.find(s, "StudioAccessToApisNotAllowed", 1, true) then
		useMemoryReceipts = true
		return true
	end
	warn("[DevProductService] Receipt UpdateAsync failed: " .. s)
	return false
end

local function triggerServerBoost(player: Player, kind: "Luck" | "Cash", durationSec: number)
	local boostSvc = getOptionalService("ServerBoostService")
	if boostSvc and typeof(boostSvc.ActivateBoost) == "function" then
		boostSvc.ActivateBoost(player, kind, durationSec)
	end
	for _, cb in boostActivatedCallbacks do
		task.spawn(cb, player, kind, durationSec)
	end
end

local function grantBonusSpins(player: Player, count: number)
	local cur = player:GetAttribute("BonusWheelSpins")
	local total = (if typeof(cur) == "number" then math.floor(cur) else 0) + count
	player:SetAttribute("BonusWheelSpins", total)
	for _, cb in bonusSpinCallbacks do
		task.spawn(cb, player, count)
	end
end

local function finishAllIncubators(player: Player): number
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return 0
	end
	local now = os.time()
	local finished = 0
	for slot = 1, GameConfig.MaxIncubatorsPerPlot do
		local inc = profile.Incubators[slot]
		if inc and inc.Rarity ~= nil and inc.FinishesAt > now then
			inc.FinishesAt = now
			finished += 1
		end
	end
	-- Sync via AddCash(0) / ActivateHeat fallback or direct profile sync helper
	PlotAndEconomyService.ActivateHeatMultiplier(player, 10)
	return finished
end

local function fulfillProduct(player: Player, def: DevProductDef): boolean
	if player.Parent ~= Players then
		return false
	end

	local id = def.Id
	if id == "StarterPack99" then
		starterPackClaimed[player.UserId] = true
		player:SetAttribute("StarterPackOwned", true)
		PlotAndEconomyService.AddEggToInventory(player, "Brainrot", 1)
		PlotAndEconomyService.AddEggToInventory(player, "Festive", 1)
		PlotAndEconomyService.AddCash(player, 2500)
		PlotAndEconomyService.ActivateHeatMultiplier(player, 15 * 60)
		notifyPlayer(
			player,
			"STARTER PACK CLAIMED! +Brainrot Egg, +Festive Egg, +$2,500 & 15m 2x Heat!",
			def.AccentColor
		)
	elseif id == "ServerLuck2x15m" then
		triggerServerBoost(player, "Luck", 15 * 60)
		notifyPlayer(player, "YOU ACTIVATED 2x SERVER LUCK FOR EVERYONE (15:00)!", def.AccentColor)
	elseif id == "ServerCash2x15m" then
		triggerServerBoost(player, "Cash", 15 * 60)
		notifyPlayer(player, "YOU ACTIVATED 2x SERVER CASH FOR EVERYONE (15:00)!", def.AccentColor)
	elseif id == "InstantHatchAll" then
		local count = finishAllIncubators(player)
		notifyPlayer(
			player,
			if count > 0
				then string.format("INSTANT HATCH! %d Egg(s) are READY to hatch!", count)
				else "Instant Hatch applied! Place an egg in your incubators!",
			def.AccentColor
		)
	elseif id == "ExtraSpin1" then
		grantBonusSpins(player, 1)
		notifyPlayer(player, "+1 BONUS WHEEL SPIN GRANTED! Spin now!", def.AccentColor)
	elseif id == "ExtraSpin5" then
		grantBonusSpins(player, 5)
		notifyPlayer(player, "+5 BONUS WHEEL SPINS GRANTED! Good luck!", def.AccentColor)
	elseif id == "ExclusiveEggPack" then
		PlotAndEconomyService.AddEggToInventory(player, "Creator", 1)
		PlotAndEconomyService.AddEggToInventory(player, "Brainrot", 1)
		PlotAndEconomyService.AddCash(player, 5000)
		notifyPlayer(
			player,
			"CREATOR & BRAINROT PACK! +Creator Egg, +Brainrot Egg & +$5,000!",
			def.AccentColor
		)
	elseif id == "CashBundleSmall" then
		PlotAndEconomyService.AddCash(player, 25000)
		notifyPlayer(player, "+$25,000 CASH VAULT DEPOSITED!", def.AccentColor)
	elseif id == "CashBundleMega" then
		PlotAndEconomyService.AddEggToInventory(player, "Cosmic", 1)
		PlotAndEconomyService.AddEggToInventory(player, "Mythic", 1)
		PlotAndEconomyService.AddEggToInventory(player, "Creator", 1)
		PlotAndEconomyService.AddCash(player, 250000)
		triggerServerBoost(player, "Luck", 15 * 60)
		notifyPlayer(
			player,
			"MULTIVERSE WHALE VAULT! +Cosmic/Mythic/Creator Eggs, +$250K & 15m Server Luck!",
			def.AccentColor
		)
	else
		return false
	end

	-- Track supporter Robux contribution for the 3D Top Supporters Leaderboard
	local nextTotal = (supporterRobuxTotal[player.UserId] or 0) + def.RobuxPrice
	supporterRobuxTotal[player.UserId] = nextTotal
	player:SetAttribute("TotalRobuxSpent", nextTotal)
	for _, cb in supporterSpentCallbacks do
		task.spawn(cb, player, nextTotal)
	end

	return true
end

local function handlePromptRequest(player: Player, rawId: unknown)
	if typeof(rawId) ~= "string" then
		return
	end
	local now = os.clock()
	if (now - (lastPromptAt[player] or 0)) < PROMPT_COOLDOWN_SECONDS then
		return
	end
	lastPromptAt[player] = now

	local def = DevProductConfig.GetById(rawId)
	if not def then
		return
	end
	if def.OneTimeOnly and starterPackClaimed[player.UserId] then
		notifyPlayer(player, "You already claimed the one-time Starter Pack!", def.AccentColor)
		return
	end

	if def.ProductId > 0 then
		local ok, err = pcall(function()
			MarketplaceService:PromptProductPurchase(player, def.ProductId)
		end)
		if not ok then
			warn("[DevProductService] PromptProductPurchase failed: " .. tostring(err))
			notifyPlayer(
				player,
				"Unable to open Roblox checkout right now.",
				Color3.fromRGB(255, 110, 110)
			)
		end
	elseif RunService:IsStudio() then
		fulfillProduct(player, def)
	else
		notifyPlayer(
			player,
			def.DisplayName .. " coming soon! Set ProductId in DevProductConfig.",
			Color3.fromRGB(255, 206, 62)
		)
	end
end

local DevProductService = {
	Order = 16,
}

function DevProductService.OnBoostActivated(cb: (Player, "Luck" | "Cash", number) -> ())
	table.insert(boostActivatedCallbacks, cb)
end

function DevProductService.OnBonusSpinsGranted(cb: (Player, number) -> ())
	table.insert(bonusSpinCallbacks, cb)
end

function DevProductService.OnSupporterSpent(cb: (Player, number) -> ())
	table.insert(supporterSpentCallbacks, cb)
end

function DevProductService.GetSupporterTotal(userId: number): number
	return supporterRobuxTotal[userId] or 0
end

function DevProductService.PromptProduct(player: Player, productIdKey: DevProductId)
	handlePromptRequest(player, productIdKey)
end

function DevProductService.Init()
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(RECEIPT_STORE_NAME)
	end)
	if ok and store then
		receiptStore = store
	else
		useMemoryReceipts = true
	end

	noticeRemote = Remotes.GetEvent(Remotes.EventNames.DevProductNotice)

	local promptRemote = Remotes.GetEvent(Remotes.EventNames.RequestPromptDevProduct)
	globalJanitor:Add(promptRemote.OnServerEvent:Connect(handlePromptRequest))

	-- Idempotent ProcessReceipt handler (zero lost or duplicated Robux purchases!)
	MarketplaceService.ProcessReceipt = function(receiptInfo: { [string]: any })
		local playerId = receiptInfo.PlayerId :: number
		local productId = receiptInfo.ProductId :: number
		local purchaseId = tostring(receiptInfo.PurchaseId)
		local receiptKey = string.format("rcpt_%d_%s", playerId, purchaseId)

		if isReceiptProcessed(receiptKey) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end

		local player = Players:GetPlayerByUserId(playerId)
		if not player then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		local def = DevProductConfig.GetByProductId(productId)
		if not def then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		local granted = fulfillProduct(player, def)
		if not granted then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		if not markReceiptProcessed(receiptKey) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
end

function DevProductService.Start() end

function DevProductService.OnPlayerAdded(player: Player)
	player:SetAttribute("StarterPackOwned", starterPackClaimed[player.UserId] == true)
	player:SetAttribute("TotalRobuxSpent", supporterRobuxTotal[player.UserId] or 0)
	if player:GetAttribute("BonusWheelSpins") == nil then
		player:SetAttribute("BonusWheelSpins", 0)
	end
end

function DevProductService.OnPlayerRemoving(player: Player)
	lastPromptAt[player] = nil
end

function DevProductService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(lastPromptAt)
end

return table.freeze(DevProductService)
