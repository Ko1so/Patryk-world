--!strict
-- M11-03 / M12-03: the only ProcessReceipt handler (Order = 16).
-- The receipt id is stored in the player's profile in the same write as the reward:
--   1. already in ProcessedReceipts and saved  -> PurchaseGranted, nothing is granted again
--   2. already granted this session, unsaved   -> retry the save only
--   3. new                                     -> grant + mark (no yield in between), then save
-- PurchaseGranted is returned only after the save succeeded; otherwise Roblox retries later.
-- Other services add their products with Register. While ProductId == 0, Studio buys run the same
-- path with a fake receipt id.

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DevProductConfig = require(ConfigFolder:WaitForChild("DevProductConfig") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local RewardConfig = require(ConfigFolder:WaitForChild("RewardConfig") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local MonetizationProfileService =
	require(script.Parent:WaitForChild("MonetizationProfileService") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)
local PolicyGateService = require(script.Parent:WaitForChild("PolicyGateService") :: ModuleScript)
local RewardGrantService = require(script.Parent:WaitForChild("RewardGrantService") :: ModuleScript)

type DevProductId = DevProductConfig.DevProductId
type DevProductDef = DevProductConfig.DevProductDef
type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile
type RewardDef = RewardConfig.RewardDef

export type ProductHandler = {
	-- May this player start buying it now? Second value is shown to the player when not.
	CanBuy: ((player: Player, def: DevProductDef) -> (boolean, string?))?,
	-- Spends something the player already paid for instead of opening the checkout. true = done.
	UseCredit: ((player: Player, def: DevProductDef) -> boolean)?,
	-- Last yielding step before the Roblox checkout opens (e.g. save who a gift is for).
	BeforeCheckout: ((player: Player, def: DevProductDef) -> boolean)?,
	-- Yielding work that must finish before the receipt is marked. Must be idempotent per purchaseId.
	Prepare: ((player: Player, def: DevProductDef, purchaseId: string) -> boolean)?,
	-- Applies the reward to the live profile. Must not yield. false = try again later.
	Grant: (player: Player, profile: PupupomppuProfile, def: DevProductDef) -> boolean,
	-- Runs after the reward is saved (banners, fireworks).
	AfterSave: ((player: Player, def: DevProductDef) -> ())?,
}

local PROMPT_COOLDOWN_SECONDS = 0.55
local PROFILE_WAIT_SECONDS = 20
local ERROR_COLOR = Color3.fromRGB(255, 110, 110)
local INSTANT_HATCH_COLOR = Color3.fromRGB(68, 224, 255)

local globalJanitor = Janitor.new()
local handlers: { [string]: ProductHandler } = {}
local lastPromptAt: { [Player]: number } = {}
local processingReceipts: { [string]: boolean } = {}
local unsavedReceipts: { [string]: boolean } = {}
local purchaseCallbacks: { (Player, DevProductDef) -> () } = {}
local noticeRemote: RemoteEvent? = nil

local DevProductService = {
	Order = 16,
}

function DevProductService.Notify(
	player: Player,
	message: string,
	accent: Color3,
	success: boolean?
)
	if noticeRemote and player.Parent == Players then
		noticeRemote:FireClient(player, {
			Message = message,
			AccentColor = accent,
			Success = success,
		})
	end
end

function DevProductService.Register(id: DevProductId, handler: ProductHandler)
	assert(DevProductConfig.GetById(id), "Unknown product " .. id)
	assert(handlers[id] == nil, "Product registered twice: " .. id)
	handlers[id] = handler
end

function DevProductService.OnPurchaseCompleted(callback: (Player, DevProductDef) -> ())
	table.insert(purchaseCallbacks, callback)
end

function DevProductService.GetSupporterTotal(userId: number): number
	local player = Players:GetPlayerByUserId(userId)
	local profile = if player then MonetizationProfileService.Get(player) else nil
	return if profile then profile.LifetimeRobuxSpent or 0 else 0
end

local function waitForProfile(player: Player): PupupomppuProfile?
	local deadline = os.clock() + PROFILE_WAIT_SECONDS
	while player.Parent == Players and os.clock() < deadline do
		local profile = MonetizationProfileService.Get(player)
		if profile then
			return profile
		end
		if player:GetAttribute("PurchasesUnavailable") == true then
			return nil
		end
		task.wait(0.25)
	end
	return nil
end

local function finishPurchase(player: Player, def: DevProductDef, handler: ProductHandler)
	local profile = MonetizationProfileService.Get(player)
	player:SetAttribute("TotalRobuxSpent", if profile then profile.LifetimeRobuxSpent or 0 else 0)
	if handler.AfterSave then
		task.spawn(handler.AfterSave, player, def)
	end
	for _, callback in purchaseCallbacks do
		task.spawn(callback, player, def)
	end
end

local function fulfill(
	player: Player,
	def: DevProductDef,
	purchaseId: string,
	currencySpent: number?
): boolean
	local handler = handlers[def.Id]
	if not handler then
		warn("[DevProductService] No handler registered for " .. def.Id)
		return false
	end
	if not waitForProfile(player) then
		return false
	end
	if handler.Prepare and not handler.Prepare(player, def, purchaseId) then
		return false
	end

	-- Re-read after yielding. No yields from here until the receipt is marked.
	local profile = MonetizationProfileService.Get(player)
	if not profile then
		return false
	end
	local receipts = profile.ProcessedReceipts or {}
	profile.ProcessedReceipts = receipts
	if not receipts[purchaseId] then
		if not handler.Grant(player, profile, def) then
			return false
		end
		receipts[purchaseId] = true
		local spent = if typeof(currencySpent) == "number" and currencySpent > 0
			then currencySpent
			else def.RobuxPrice
		profile.LifetimeRobuxSpent = (profile.LifetimeRobuxSpent or 0) + spent
		unsavedReceipts[purchaseId] = true
	end

	if unsavedReceipts[purchaseId] then
		if not MonetizationProfileService.SaveNow(player) then
			return false
		end
		unsavedReceipts[purchaseId] = nil
		finishPurchase(player, def, handler)
	end
	return true
end

function DevProductService.HandleReceipt(receiptInfo: {
	PlayerId: number,
	ProductId: number,
	PurchaseId: string,
	CurrencySpent: number?,
}): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	local def = DevProductConfig.GetByProductId(receiptInfo.ProductId)
	local purchaseId = tostring(receiptInfo.PurchaseId)
	if not player or not def or processingReceipts[purchaseId] then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	processingReceipts[purchaseId] = true
	local ok, granted = pcall(fulfill, player, def, purchaseId, receiptInfo.CurrencySpent)
	processingReceipts[purchaseId] = nil
	if not ok then
		warn(string.format("[DevProductService] %s failed: %s", def.Id, tostring(granted)))
	end
	if ok and granted then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	DevProductService.Notify(
		player,
		"Your purchase is safe but not delivered yet. Free up pet space, then rejoin to receive it!",
		ERROR_COLOR,
		false
	)
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

local function canBuy(player: Player, def: DevProductDef): boolean
	local handler = handlers[def.Id]
	local profile = MonetizationProfileService.Get(player)
	if not handler or not profile then
		DevProductService.Notify(
			player,
			if player:GetAttribute("PurchasesUnavailable") == true
				then "Your save did not load, so purchases are off. Please rejoin!"
				else "Your data is still loading. Try again in a moment!",
			ERROR_COLOR,
			false
		)
		return false
	end
	if def.OneTimeOnly and profile.StarterPackClaimed then
		DevProductService.Notify(
			player,
			"You already claimed the one-time Starter Pack!",
			def.AccentColor,
			false
		)
		return false
	end
	if handler.CanBuy then
		local allowed, message = handler.CanBuy(player, def)
		if not allowed then
			DevProductService.Notify(
				player,
				message or "Not available right now.",
				def.AccentColor,
				false
			)
			return false
		end
	end
	return true
end

local function openCheckout(player: Player, id: string)
	local def = DevProductConfig.GetById(id)
	if not def or not canBuy(player, def) then
		return
	end
	local handler = handlers[def.Id]
	if handler.BeforeCheckout and not handler.BeforeCheckout(player, def) then
		DevProductService.Notify(
			player,
			"Could not start that purchase. Try again!",
			ERROR_COLOR,
			false
		)
		return
	end

	if def.ProductId > 0 then
		local ok, err = pcall(function()
			MarketplaceService:PromptProductPurchase(player, def.ProductId)
		end)
		if not ok then
			warn("[DevProductService] PromptProductPurchase failed: " .. tostring(err))
			DevProductService.Notify(
				player,
				"Unable to open Roblox checkout right now.",
				ERROR_COLOR,
				false
			)
		end
	elseif RunService:IsStudio() then
		fulfill(player, def, "studio_" .. HttpService:GenerateGUID(false), def.RobuxPrice)
	else
		DevProductService.Notify(
			player,
			def.DisplayName .. " is coming soon!",
			Color3.fromRGB(255, 206, 62),
			false
		)
	end
end

-- Entry point for every product button. Shows odds first when the product is random.
function DevProductService.PromptProduct(player: Player, id: DevProductId)
	local def = DevProductConfig.GetById(id)
	if not def or not canBuy(player, def) then
		return
	end
	local useCredit = handlers[def.Id].UseCredit
	if useCredit and useCredit(player, def) then
		return
	end
	if def.ProductId <= 0 and not RunService:IsStudio() then
		DevProductService.Notify(
			player,
			def.DisplayName .. " is coming soon!",
			Color3.fromRGB(255, 206, 62),
			false
		)
		return
	end
	if
		PolicyGateService.Check(player, "Product", id, def.DisplayName, def.RobuxPrice) == "Open"
	then
		openCheckout(player, id)
	end
end

local function onPromptRequest(player: Player, rawId: unknown)
	if typeof(rawId) ~= "string" or #rawId > 64 then
		return
	end
	local now = os.clock()
	if now - (lastPromptAt[player] or 0) < PROMPT_COOLDOWN_SECONDS then
		return
	end
	lastPromptAt[player] = now
	local def = DevProductConfig.GetById(rawId)
	-- Gifts need a recipient and go through GiftingService.
	if def and def.Category ~= "Gift" then
		DevProductService.PromptProduct(player, def.Id)
	end
end

local function finishAllIncubators(player: Player, profile: PupupomppuProfile): number
	local now = os.time()
	local finished = 0
	for _, incubator in profile.Incubators do
		if incubator.Rarity ~= nil and incubator.FinishesAt > now then
			incubator.FinishesAt = now
			finished += 1
		end
	end
	if finished > 0 then
		PlotAndEconomyService.SyncProfileNow(player)
		DevProductService.Notify(
			player,
			string.format("INSTANT HATCH! %d Egg(s) are READY to hatch!", finished),
			INSTANT_HATCH_COLOR
		)
	end
	return finished
end

local function registerRewardProducts()
	for id, rewards in RewardConfig.ProductRewards do
		DevProductService.Register(id :: DevProductId, {
			CanBuy = function(player: Player): (boolean, string?)
				return RewardGrantService.CanGrant(player, rewards)
			end,
			Grant = function(player: Player, profile: PupupomppuProfile): boolean
				if not RewardGrantService.Grant(player, rewards, "Shop") then
					return false
				end
				if id == "StarterPack99" then
					profile.StarterPackClaimed = true
				end
				return true
			end,
			AfterSave = function(player: Player, def: DevProductDef)
				if id == "StarterPack99" then
					player:SetAttribute("StarterPackOwned", true)
				end
				local labels: { string } = {}
				for _, reward in rewards do
					table.insert(labels, reward.Label)
				end
				DevProductService.Notify(
					player,
					string.format(
						"%s! +%s",
						string.upper(def.DisplayName),
						table.concat(labels, ", +")
					),
					def.AccentColor
				)
			end,
		})
	end
end

local function registerExclusiveEggs()
	for id, count in RewardConfig.EggCountByProduct do
		local capacityProbe: { RewardDef } =
			{ { Kind = "Pet", Label = "Exclusive Pet", Amount = count } }
		DevProductService.Register(id :: DevProductId, {
			CanBuy = function(player: Player): (boolean, string?)
				return RewardGrantService.CanGrant(player, capacityProbe)
			end,
			Grant = function(player: Player): boolean
				local rng = Random.new()
				local rolled: { RewardDef } = {}
				for index = 1, count do
					rolled[index] = {
						Kind = "Pet",
						Label = "Exclusive Pet",
						Amount = 1,
						ItemId = RewardConfig.RollExclusivePetId(rng),
					}
				end
				return RewardGrantService.Grant(player, rolled, "Instant")
			end,
		})
	end
end

function DevProductService.Init()
	noticeRemote = Remotes.GetEvent(Remotes.EventNames.DevProductNotice)

	registerRewardProducts()
	registerExclusiveEggs()
	DevProductService.Register("InstantHatchAll", {
		CanBuy = function(player: Player): (boolean, string?)
			local profile = PlotAndEconomyService.GetProfile(player)
			local now = os.time()
			for _, incubator in if profile then profile.Incubators else {} do
				if incubator.Rarity ~= nil and incubator.FinishesAt > now then
					return true, nil
				end
			end
			return false, "Place an egg in an incubator first!"
		end,
		UseCredit = function(player: Player): boolean
			local profile = MonetizationProfileService.Get(player)
			local credits = if profile then profile.InstantHatchCredits or 0 else 0
			if not profile or credits <= 0 or finishAllIncubators(player, profile) == 0 then
				return false
			end
			profile.InstantHatchCredits = credits - 1
			MonetizationProfileService.RequestSave(player)
			return true
		end,
		Grant = function(player: Player, profile: PupupomppuProfile): boolean
			-- The timers can run out while the checkout is open. The purchase is then kept for the next egg.
			if finishAllIncubators(player, profile) == 0 then
				profile.InstantHatchCredits = (profile.InstantHatchCredits or 0) + 1
				DevProductService.Notify(
					player,
					"Your eggs were already done! Your next Instant Hatch All is free.",
					INSTANT_HATCH_COLOR
				)
			end
			return true
		end,
	})

	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestPromptDevProduct).OnServerEvent
			:Connect(onPromptRequest)
	)
	PolicyGateService.OnConfirmed("Product", openCheckout)

	MarketplaceService.ProcessReceipt = DevProductService.HandleReceipt

	local unlinkedCount = 0
	for _, source in { DevProductConfig.List, DevProductConfig.SpecialList } do
		for _, def in source do
			if def.ProductId <= 0 then
				unlinkedCount += 1
			end
		end
	end
	if unlinkedCount > 0 then
		warn(
			string.format(
				"[DevProductService] %d Developer Product(s) still have ProductId == 0 (Studio test mode only).",
				unlinkedCount
			)
		)
	end
	for _, dup in DevProductConfig.DuplicateProductIds do
		warn("[DevProductService] Duplicate Developer ProductId in DevProductConfig: " .. dup)
	end
end

function DevProductService.OnPlayerAdded(player: Player)
	MonetizationProfileService.Attach(player)
	local profile = MonetizationProfileService.Get(player)
	player:SetAttribute("StarterPackOwned", profile ~= nil and profile.StarterPackClaimed == true)
	player:SetAttribute("TotalRobuxSpent", if profile then profile.LifetimeRobuxSpent or 0 else 0)
end

function DevProductService.OnPlayerRemoving(player: Player)
	lastPromptAt[player] = nil
end

function DevProductService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(lastPromptAt)
end

return table.freeze(DevProductService)
