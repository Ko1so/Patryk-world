--!strict
-- [DEV 3] "Gift to Player" (Order = 17.2).
-- 1. The gifter picks a player in this server; the choice is validated and saved in the gifter's
--    profile before the checkout opens, so a late receipt still knows the recipient.
-- 2. The receipt first writes the gift into the recipient's durable inbox (keyed by PurchaseId, so
--    a repeated receipt cannot add it twice), then the gifter's receipt is marked.
-- 3. The recipient claims from the inbox now, or on their next join if they left.

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DevProductConfig = require(ConfigFolder:WaitForChild("DevProductConfig") :: ModuleScript)
local GamepassConfig = require(ConfigFolder:WaitForChild("GamepassConfig") :: ModuleScript)
local PaidOddsConfig = require(ConfigFolder:WaitForChild("PaidOddsConfig") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local RewardConfig = require(ConfigFolder:WaitForChild("RewardConfig") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local DevProductService = require(script.Parent:WaitForChild("DevProductService") :: ModuleScript)
local GamepassService = require(script.Parent:WaitForChild("GamepassService") :: ModuleScript)
local MonetizationProfileService =
	require(script.Parent:WaitForChild("MonetizationProfileService") :: ModuleScript)
local PolicyGateService = require(script.Parent:WaitForChild("PolicyGateService") :: ModuleScript)
local RewardGrantService = require(script.Parent:WaitForChild("RewardGrantService") :: ModuleScript)

type DevProductDef = DevProductConfig.DevProductDef
type PendingGiftTarget = PupupomppuTypes.PendingGiftTarget
type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile
type RewardDef = RewardConfig.RewardDef

type InboxGift = { ProductKey: string, FromName: string, SentAt: number }
type Inbox = { [string]: InboxGift }

local INBOX_STORE_NAME = "Pupupomppu_GiftInbox_v1"
local MAX_ATTEMPTS = 4
local REQUEST_COOLDOWN_SECONDS = 0.55
local CHECKOUT_TIMEOUT_SECONDS = 180
local GOLD = Color3.fromRGB(255, 212, 54)
local RED = Color3.fromRGB(255, 110, 110)
-- Given when the recipient already owns the gifted pass by the time it arrives
local DUPLICATE_PASS_REWARD: { RewardDef } = table.freeze({
	table.freeze({ Kind = "JumpPower", Label = "+2,000 Jump Power", Amount = 2000 } :: RewardDef),
})

local globalJanitor = Janitor.new()
local inboxStore: DataStore? = nil
local studioInbox: { [number]: Inbox } = {}
local studioMemoryMode = false
local lastRequestAt: { [Player]: number } = {}
-- Chosen recipient until the checkout opens, per gifter
local draftTargets: { [Player]: { [string]: PendingGiftTarget } } = {}
-- Recipient of the last gift each player paid for, used for the banner after saving
local deliveredTo: { [Player]: { [string]: PendingGiftTarget } } = {}
-- A checkout that may still complete, per gifter and product. The saved recipient must not change
-- while one is open, or the receipt would deliver the gift to the wrong player.
type OpenCheckout = { OpenedAt: number, Paid: boolean }
local openCheckouts: { [Player]: { [string]: OpenCheckout } } = {}
local claimLocks: { [Player]: boolean } = {}
local heistAlertRemote: RemoteEvent? = nil

local GiftingService = {
	Order = 17.2,
}

local function updateInbox(userId: number, transform: (Inbox) -> Inbox): boolean
	if studioMemoryMode then
		studioInbox[userId] = transform(studioInbox[userId] or {})
		return true
	end
	if not inboxStore then
		return false
	end
	for attempt = 1, MAX_ATTEMPTS do
		local ok, err = pcall(function()
			(inboxStore :: DataStore):UpdateAsync("User_" .. tostring(userId), function(old: any)
				return transform(if typeof(old) == "table" then old else {}), { userId }
			end)
		end)
		if ok then
			return true
		end
		if RunService:IsStudio() then
			studioMemoryMode = true
			studioInbox[userId] = transform(studioInbox[userId] or {})
			return true
		end
		warn("[GiftingService] Inbox update failed: " .. tostring(err))
		task.wait(0.5 * attempt)
	end
	return false
end

local function readInbox(userId: number): Inbox
	if studioMemoryMode or not inboxStore then
		return table.clone(studioInbox[userId] or {})
	end
	local ok, result = pcall(function()
		return (inboxStore :: DataStore):GetAsync("User_" .. tostring(userId))
	end)
	if ok and typeof(result) == "table" then
		return result :: Inbox
	elseif not ok and RunService:IsStudio() then
		studioMemoryMode = true
	end
	return {}
end

local function giftName(def: DevProductDef): string
	local source: { DisplayName: string }? = if def.GiftPassId
		then GamepassConfig.GetById(def.GiftPassId)
		else DevProductConfig.GetById(def.GiftProductId or "")
	return string.upper(if source then source.DisplayName else def.DisplayName)
end

local function burstFireworks()
	for _, tag in { "ServerBoostTotem", "StarterPackPedestal" } do
		for _, landmark in CollectionService:GetTagged(tag) do
			local anchor = landmark:FindFirstChildWhichIsA("BasePart", true)
			if anchor then
				local emitter = Instance.new("ParticleEmitter")
				emitter.Color = ColorSequence.new(GOLD, Color3.fromRGB(255, 102, 224))
				emitter.Size = NumberSequence.new(1.6, 0)
				emitter.Lifetime = NumberRange.new(1, 2)
				emitter.Speed = NumberRange.new(30, 60)
				emitter.SpreadAngle = Vector2.new(60, 60)
				emitter.LightEmission = 1
				emitter.Rate = 0
				emitter.Parent = anchor
				emitter:Emit(80)
				task.delay(2.5, emitter.Destroy, emitter)
			end
		end
	end
end

local function claimInbox(player: Player)
	if not MonetizationProfileService.IsReady(player) then
		return
	end
	if claimLocks[player] then
		claimLocks[player] = "rerun" :: any
		return
	end
	claimLocks[player] = true
	local inbox = readInbox(player.UserId)
	local claimed: { [string]: boolean } = {}
	local messages: { string } = {}
	local blockedBySpace = false

	for giftId, gift in inbox do
		local profile = MonetizationProfileService.Get(player)
		local def = DevProductConfig.GetById(gift.ProductKey)
		if not profile or not def then
			continue
		end
		local receipts = profile.ProcessedReceipts or {}
		profile.ProcessedReceipts = receipts
		local receiptKey = "gift_" .. giftId
		if not receipts[receiptKey] then
			local granted: boolean
			if def.GiftPassId then
				if GamepassService.OwnsPass(player, def.GiftPassId :: any) then
					granted = RewardGrantService.Grant(player, DUPLICATE_PASS_REWARD)
				else
					local passes = profile.GiftedPasses or {}
					passes[def.GiftPassId] = true
					profile.GiftedPasses = passes
					GamepassService.GrantEntitlement(player, def.GiftPassId, nil, true)
					granted = true
				end
			else
				granted = RewardGrantService.Grant(
					player,
					RewardConfig.ProductRewards[def.GiftProductId or ""] or {}
				)
				if granted and def.GiftProductId == "StarterPack99" then
					profile.StarterPackClaimed = true
					player:SetAttribute("StarterPackOwned", true)
				end
			end
			if not granted then
				blockedBySpace = true
				continue -- stays in the inbox until there is room
			end
			receipts[receiptKey] = true
			table.insert(
				messages,
				string.format("🎁 %s gifted you %s!", tostring(gift.FromName), giftName(def))
			)
		end
		claimed[giftId] = true
	end

	if next(claimed) and MonetizationProfileService.SaveNow(player) then
		updateInbox(player.UserId, function(current: Inbox): Inbox
			for giftId in claimed do
				current[giftId] = nil
			end
			return current
		end)
	end
	local shouldRerun = (claimLocks[player] :: any) == "rerun"
	claimLocks[player] = nil
	for _, message in messages do
		DevProductService.Notify(player, message, GOLD)
	end
	if blockedBySpace then
		DevProductService.Notify(
			player,
			"You have a waiting gift! Free up pet space to claim it.",
			Color3.fromRGB(255, 198, 68),
			false
		)
	end
	if shouldRerun and player.Parent == Players then
		task.defer(claimInbox, player)
	end
end

local function validateTarget(def: DevProductDef, target: Player): (boolean, string?)
	local targetProfile = MonetizationProfileService.Get(target)
	if not targetProfile then
		return false, target.DisplayName .. " is still loading. Try again in a moment!"
	end
	if def.GiftPassId and GamepassService.OwnsPass(target, def.GiftPassId :: any) then
		return false, string.format("%s already owns %s!", target.DisplayName, giftName(def))
	end
	if def.GiftProductId == "StarterPack99" and targetProfile.StarterPackClaimed then
		return false, target.DisplayName .. " already claimed the Starter Pack!"
	end
	if PaidOddsConfig.IsRandom(def.Id) and PolicyGateService.IsRestricted(target) then
		return false, target.DisplayName .. " can't receive this gift in their region."
	end
	return true, nil
end

local function onGiftRequest(player: Player, rawTargetId: unknown, rawProductKey: unknown)
	if
		typeof(rawTargetId) ~= "number"
		or rawTargetId ~= rawTargetId
		or typeof(rawProductKey) ~= "string"
	then
		return
	end
	local now = os.clock()
	if now - (lastRequestAt[player] or 0) < REQUEST_COOLDOWN_SECONDS then
		return
	end
	lastRequestAt[player] = now

	local def = DevProductConfig.GetById(rawProductKey)
	local target = Players:GetPlayerByUserId(rawTargetId)
	if not def or def.Category ~= "Gift" then
		return
	end
	if not target or target == player then
		DevProductService.Notify(player, "That player is not in this server anymore.", RED)
		return
	end
	local valid, message = validateTarget(def, target)
	if not valid then
		DevProductService.Notify(player, message or "That gift can't be sent.", RED)
		return
	end

	local drafts = draftTargets[player] or {}
	drafts[def.Id] = { UserId = target.UserId, Name = target.DisplayName }
	draftTargets[player] = drafts
	DevProductService.PromptProduct(player, def.Id)
end

local function hasOpenCheckout(player: Player, productKey: string): boolean
	local open = (openCheckouts[player] or {})[productKey]
	return open ~= nil and (open.Paid or os.clock() - open.OpenedAt < CHECKOUT_TIMEOUT_SECONDS)
end

local function onCheckoutFinished(userId: number, productId: number, isPurchased: boolean)
	local player = Players:GetPlayerByUserId(userId)
	local def = DevProductConfig.GetByProductId(productId)
	local open = if player and def then (openCheckouts[player] or {})[def.Id] else nil
	if player and def and open then
		if isPurchased then
			open.Paid = true
		else
			openCheckouts[player][def.Id] = nil
		end
	end
end

local function sameTarget(a: PendingGiftTarget?, b: PendingGiftTarget?): boolean
	return a ~= nil and b ~= nil and a.UserId == b.UserId
end

local function registerGift(def: DevProductDef)
	DevProductService.Register(def.Id, {
		CanBuy = function(player: Player): (boolean, string?)
			local draft = (draftTargets[player] or {})[def.Id]
			local target = if draft then Players:GetPlayerByUserId(draft.UserId) else nil
			if not target then
				return false, "Pick a player to gift first!"
			end
			return validateTarget(def, target)
		end,
		BeforeCheckout = function(player: Player): boolean
			local profile = MonetizationProfileService.Get(player)
			local draft = (draftTargets[player] or {})[def.Id]
			if not profile or not draft then
				return false
			end
			local targets = profile.PendingGiftTargets or {}
			profile.PendingGiftTargets = targets
			if not sameTarget(targets[def.Id], draft) then
				if hasOpenCheckout(player, def.Id) then
					return false
				end
				targets[def.Id] = draft
				if not MonetizationProfileService.SaveNow(player) then
					return false
				end
			end
			local open = openCheckouts[player] or {}
			open[def.Id] = { OpenedAt = os.clock(), Paid = false }
			openCheckouts[player] = open
			return true
		end,
		Prepare = function(player: Player, _: DevProductDef, purchaseId: string): boolean
			local profile = MonetizationProfileService.Get(player)
			if not profile then
				return false
			end
			if (profile.ProcessedReceipts or {})[purchaseId] then
				return true
			end
			-- The target is always saved before a checkout; without one, the buyer keeps the item.
			local target = (profile.PendingGiftTargets or {})[def.Id]
				or { UserId = player.UserId, Name = player.DisplayName }
			local written = updateInbox(target.UserId, function(inbox: Inbox): Inbox
				if not inbox[purchaseId] then
					inbox[purchaseId] = {
						ProductKey = def.Id,
						FromName = player.DisplayName,
						SentAt = os.time(),
					}
				end
				return inbox
			end)
			if written then
				local delivered = deliveredTo[player] or {}
				delivered[def.Id] = target
				deliveredTo[player] = delivered
			end
			return written
		end,
		Grant = function(): boolean
			return true
		end,
		AfterSave = function(player: Player)
			if openCheckouts[player] then
				openCheckouts[player][def.Id] = nil
			end
			local target = (deliveredTo[player] or {})[def.Id]
			if not target then
				return
			end
			burstFireworks()
			if heistAlertRemote then
				heistAlertRemote:FireAllClients({
					Kind = "MythicSpawned",
					PlayerName = player.DisplayName,
					Rarity = "Mythic",
					Message = string.format(
						"🎁 %s gifted %s to %s!",
						player.DisplayName,
						giftName(def),
						target.Name
					),
					AccentColor = GOLD,
				})
			end
			local recipient = Players:GetPlayerByUserId(target.UserId)
			if recipient then
				claimInbox(recipient)
			end
		end,
	})
end

function GiftingService.Init()
	heistAlertRemote = Remotes.GetEvent(Remotes.EventNames.HeistAlert)
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(INBOX_STORE_NAME)
	end)
	if ok then
		inboxStore = store
	elseif RunService:IsStudio() then
		studioMemoryMode = true
	end
	globalJanitor:Add(MarketplaceService.PromptProductPurchaseFinished:Connect(onCheckoutFinished))
	for _, def in DevProductConfig.SpecialList do
		if def.Category == "Gift" then
			registerGift(def)
		end
	end
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestGiftProduct).OnServerEvent:Connect(onGiftRequest)
	)
end

function GiftingService.OnPlayerAdded(player: Player)
	task.spawn(claimInbox, player)
end

function GiftingService.OnPlayerRemoving(player: Player)
	lastRequestAt[player] = nil
	draftTargets[player] = nil
	deliveredTo[player] = nil
	openCheckouts[player] = nil
	claimLocks[player] = nil
end

function GiftingService.OnShutdown()
	globalJanitor:Cleanup()
end

return table.freeze(GiftingService)
