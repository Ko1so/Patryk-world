--!strict
-- [M15 DEV 1] HotStreakService (Order = 25)
-- Server-authoritative Hot Streak, PvP Bounty (3+ Streak), and 12s Robux Streak Restore engine.
--   - Extraction increases CurrentStreak (+15% Weight/Mutation luck & +20% XP per stack, max 5 stacks)
--   - 3+ Streak activates PvP Bounty (IsBounty attribute + 2x PvP XP + Cash bounty with 60s anti-boost CD)
--   - Losing a 2+ Streak emits a 12s StreakRestoreOfferEvent (29..399 R$ across 5 deterministic tiers)
--     with a 75s ProcessReceipt grace window and guaranteed fallback compensation (never loses Robux).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type StreakRestoreTierKey = PupupomppuTypes.StreakRestoreTierKey

export type StreakMultipliers = {
	EffectiveStacks: number,
	WeightMutationLuckMult: number,
	XpMult: number,
}

type PendingLostStreak = {
	LostStreak: number,
	TierKey: StreakRestoreTierKey,
	PriceRobux: number,
	OfferExpiresAt: number,
	ReceiptGraceUntil: number,
	PromptOpenedAt: number?,
	CreatedAt: number,
}

local PROMPT_COOLDOWN_SECONDS = 1.0

local globalJanitor = Janitor.new()
local streakByUserId: { [number]: number } = {}
local bestStreakByUserId: { [number]: number } = {}
local pendingLostStreaks: { [number]: PendingLostStreak } = {}
local lastPromptAt: { [number]: number } = {}
-- Anti-boosting guard: thiefUserId -> { [victimUserId] = lastClaimedOsClock }
local bountyVictimCooldowns: { [number]: { [number]: number } } = {}

local streakRestoreOfferRemote: RemoteEvent? = nil
local heistAlertRemote: RemoteEvent? = nil
local devProductNoticeRemote: RemoteEvent? = nil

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

local function getOptionalConfig(name: string): { [string]: any }?
	local inst = ConfigFolder:FindFirstChild(name)
	if inst and inst:IsA("ModuleScript") then
		local ok, mod = pcall(require, inst)
		if ok and typeof(mod) == "table" then
			return mod :: { [string]: any }
		end
	end
	return nil
end

local function fireBus(topic: string, ...: any)
	local bus = getOptionalService("GameEventBus")
	if bus and typeof(bus.Fire) == "function" then
		pcall(bus.Fire, topic, ...)
	end
end

local function computeMultipliersFromStreak(streak: number): StreakMultipliers
	local effectiveStacks = math.clamp(math.floor(streak), 0, GameConfig.StreakMaxBonusStacks)
	return {
		EffectiveStacks = effectiveStacks,
		WeightMutationLuckMult = 1.0
			+ effectiveStacks * GameConfig.StreakWeightMutationLuckPerStack,
		XpMult = 1.0 + effectiveStacks * GameConfig.StreakXpBonusPerStack,
	}
end

local function getBestPetCashPerSec(player: Player): number
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile or typeof(profile.Pets) ~= "table" then
		return 100
	end
	local best = 0
	for _, pet in profile.Pets do
		if typeof(pet.CashPerSec) == "number" and pet.CashPerSec > best then
			best = pet.CashPerSec
		end
	end
	return math.max(100, best)
end

local function getEggThiefBountyMult(thief: Player): number
	local masterySvc = getOptionalService("MasteryService")
	if not masterySvc then
		return 1.0
	end
	if typeof(masterySvc.GetBountyCashMultiplier) == "function" then
		local ok, mult = pcall(masterySvc.GetBountyCashMultiplier, thief)
		if ok and typeof(mult) == "number" and mult >= 1.0 then
			return mult
		end
	elseif typeof(masterySvc.GetLevel) == "function" then
		local ok, level = pcall(masterySvc.GetLevel, thief, "EggThief")
		if ok and typeof(level) == "number" and level >= 25 then
			return 1.5
		end
	end
	return 1.0
end

local function hydrateFromProfile(player: Player): (number, number)
	local userId = player.UserId
	local cur = streakByUserId[userId]
	local best = bestStreakByUserId[userId]
	if cur ~= nil and best ~= nil then
		return cur, best
	end

	local profile = PlotAndEconomyService.GetProfile(player)
	local savedCur = if profile and typeof(profile.CurrentStreak) == "number"
		then math.max(0, math.floor(profile.CurrentStreak))
		else 0
	local savedBest = if profile and typeof(profile.BestStreak) == "number"
		then math.max(savedCur, math.floor(profile.BestStreak))
		else savedCur

	streakByUserId[userId] = savedCur
	bestStreakByUserId[userId] = savedBest
	return savedCur, savedBest
end

local function syncStreakState(player: Player, cur: number, best: number, persistProfile: boolean)
	local userId = player.UserId
	streakByUserId[userId] = cur
	bestStreakByUserId[userId] = best

	local isBounty = cur >= GameConfig.BountyMinStreak
	local mults = computeMultipliersFromStreak(cur)

	player:SetAttribute("CurrentStreak", cur)
	player:SetAttribute("BestStreak", best)
	player:SetAttribute("IsBounty", isBounty)
	player:SetAttribute("StreakWeightMutationMult", mults.WeightMutationLuckMult)
	player:SetAttribute("StreakXpMult", mults.XpMult)

	if persistProfile then
		local profile = PlotAndEconomyService.GetProfile(player)
		if profile then
			profile.CurrentStreak = cur
			profile.BestStreak = best
			PlotAndEconomyService.SyncProfileNow(player)
		end
	end
end

local HotStreakService = {
	Order = 25,
}

function HotStreakService.GetRestoreTierForStreak(
	lostStreak: number
): (StreakRestoreTierKey, number)
	local s = math.max(GameConfig.StreakRestoreMinLostStreak, math.floor(lostStreak))
	for _, tier in GameConfig.StreakRestoreTiers do
		if s >= tier.MinStreak and s <= tier.MaxStreak then
			return tier.TierKey :: StreakRestoreTierKey, tier.PriceRobux
		end
	end
	local lastTier = GameConfig.StreakRestoreTiers[#GameConfig.StreakRestoreTiers]
	return lastTier.TierKey :: StreakRestoreTierKey, lastTier.PriceRobux
end

-- Supports both dot (HotStreakService.GetStreak(player)) and colon (HotStreakService:GetStreak(player))
function HotStreakService.GetStreak(selfOrPlayer: any, maybePlayer: Player?): number
	local player: Player? = if typeof(selfOrPlayer) == "Instance"
		then selfOrPlayer :: Player
		else maybePlayer
	if not player or not player:IsA("Player") then
		return 0
	end
	local cur = hydrateFromProfile(player)
	return cur
end

function HotStreakService.GetBestStreak(selfOrPlayer: any, maybePlayer: Player?): number
	local player: Player? = if typeof(selfOrPlayer) == "Instance"
		then selfOrPlayer :: Player
		else maybePlayer
	if not player or not player:IsA("Player") then
		return 0
	end
	local _, best = hydrateFromProfile(player)
	return best
end

function HotStreakService.IsBounty(selfOrPlayer: any, maybePlayer: Player?): boolean
	local player: Player? = if typeof(selfOrPlayer) == "Instance"
		then selfOrPlayer :: Player
		else maybePlayer
	if not player or not player:IsA("Player") then
		return false
	end
	return HotStreakService.GetStreak(player) >= GameConfig.BountyMinStreak
end

function HotStreakService.GetStreakMultipliers(
	selfOrPlayer: any,
	maybePlayer: Player?
): StreakMultipliers
	local player: Player? = if typeof(selfOrPlayer) == "Instance"
		then selfOrPlayer :: Player
		else maybePlayer
	if not player or not player:IsA("Player") then
		return computeMultipliersFromStreak(0)
	end
	return computeMultipliersFromStreak(HotStreakService.GetStreak(player))
end

function HotStreakService.GetPendingLostStreak(player: Player): PendingLostStreak?
	local pending = pendingLostStreaks[player.UserId]
	if not pending then
		return nil
	end
	if os.clock() > pending.ReceiptGraceUntil then
		pendingLostStreaks[player.UserId] = nil
		return nil
	end
	return pending
end

function HotStreakService.OnExtractionSuccess(player: Player, wasInFTUE: boolean?): number
	if wasInFTUE == true or player:GetAttribute("IsInFTUE") == true then
		return HotStreakService.GetStreak(player)
	end

	-- Extraction supersedes any stale restore offer
	pendingLostStreaks[player.UserId] = nil

	local cur, best = hydrateFromProfile(player)
	local nextStreak = cur + 1
	local nextBest = math.max(best, nextStreak)
	syncStreakState(player, nextStreak, nextBest, true)

	local isBounty = nextStreak >= GameConfig.BountyMinStreak
	fireBus("StreakUpdated", player, nextStreak, isBounty)

	if nextStreak == GameConfig.BountyMinStreak and heistAlertRemote then
		heistAlertRemote:FireAllClients({
			Kind = "EggPickedUp",
			PlayerName = player.DisplayName,
			Rarity = "Legendary",
			Message = string.format(
				"BOUNTY ACTIVE! %s HIT A %dx HOT STREAK — STEAL THEIR EGG FOR BONUS CASH!",
				string.upper(player.DisplayName),
				nextStreak
			),
			AccentColor = Color3.fromRGB(255, 168, 38),
		})
	end

	return nextStreak
end

function HotStreakService.OnStreakLost(player: Player, _reason: string?): number
	if player:GetAttribute("IsInFTUE") == true then
		return 0
	end

	local cur, best = hydrateFromProfile(player)
	if cur <= 0 then
		return 0
	end

	syncStreakState(player, 0, best, true)
	fireBus("StreakUpdated", player, 0, false)

	if cur >= GameConfig.StreakRestoreMinLostStreak and player.Parent == Players then
		local now = os.clock()
		local tierKey, priceRobux = HotStreakService.GetRestoreTierForStreak(cur)
		-- Do not send a restore offer on live servers while its Creator Hub ProductId is still 0
		if not RunService:IsStudio() then
			local devProductCfg = getOptionalConfig("DevProductConfig")
			local productDef: any = if devProductCfg
					and typeof(devProductCfg.GetById) == "function"
				then devProductCfg.GetById(tierKey)
				else nil
			local prodId = if typeof(productDef) == "table"
					and typeof(productDef.ProductId) == "number"
				then productDef.ProductId
				else 0
			if prodId <= 0 then
				return cur
			end
		end
		local offerExpiresAt = now
			+ GameConfig.StreakRestoreOfferSeconds
			+ GameConfig.StreakRestoreOfferServerBuffer
		local receiptGraceUntil = now + GameConfig.StreakRestoreReceiptGraceSeconds

		pendingLostStreaks[player.UserId] = {
			LostStreak = cur,
			TierKey = tierKey,
			PriceRobux = priceRobux,
			OfferExpiresAt = offerExpiresAt,
			ReceiptGraceUntil = receiptGraceUntil,
			PromptOpenedAt = nil,
			CreatedAt = now,
		}

		if streakRestoreOfferRemote then
			streakRestoreOfferRemote:FireClient(player, {
				LostStreak = cur,
				TierKey = tierKey,
				PriceRobux = priceRobux,
				Duration = GameConfig.StreakRestoreOfferSeconds,
				ExpiresAt = now + GameConfig.StreakRestoreOfferSeconds,
			})
		end

		fireBus("StreakLost", player, cur, tierKey, priceRobux, offerExpiresAt)
	end

	return cur
end

function HotStreakService.AwardBountyForStreak(
	thief: Player,
	victim: Player,
	lostStreak: number,
	_eggRarity: string?
): (number, number)
	if thief == victim or thief.Parent ~= Players or lostStreak < GameConfig.BountyMinStreak then
		return 0, 0
	end

	-- Anti-boosting 60s same-victim cooldown
	local now = os.clock()
	local perVictim = bountyVictimCooldowns[thief.UserId]
	if not perVictim then
		perVictim = {}
		bountyVictimCooldowns[thief.UserId] = perVictim
	end
	local lastClaim = perVictim[victim.UserId] or 0
	if (now - lastClaim) < GameConfig.BountySameVictimCooldownSeconds then
		return 0, 0
	end
	perVictim[victim.UserId] = now

	local victimBestRate = getBestPetCashPerSec(victim)
	local streakMult = math.min(lostStreak, GameConfig.BountyMaxStreakMultiplier)
	local baseCash = math.max(
		GameConfig.BountyMinCashReward,
		victimBestRate * GameConfig.BountyCashSecondsMult * streakMult
	)
	local masteryMult = getEggThiefBountyMult(thief)
	local cashReward = math.clamp(
		math.floor(baseCash * masteryMult + 0.5),
		GameConfig.BountyMinCashReward,
		GameConfig.BountyMaxCashReward
	)
	local xpReward = GameConfig.BountyXpBaseReward

	PlotAndEconomyService.AddCash(thief, cashReward)
	fireBus("BountyClaimed", thief, victim, lostStreak, cashReward, xpReward)

	if heistAlertRemote then
		heistAlertRemote:FireAllClients({
			Kind = "EggStolen",
			PlayerName = thief.DisplayName,
			Rarity = "Legendary",
			Message = string.format(
				"BOUNTY CLAIMED! %s ENDED %s's %dx STREAK (+$%d CASH & 2x PvP XP)!",
				string.upper(thief.DisplayName),
				string.upper(victim.DisplayName),
				lostStreak,
				cashReward
			),
			AccentColor = Color3.fromRGB(255, 198, 48),
		})
	end

	return cashReward, xpReward
end

-- Called by DevProductService inside ProcessReceipt (supports both colon and dot call styles!)
function HotStreakService.RestoreStreakFromReceipt(selfOrPlayer: any, arg1: any, arg2: any): boolean
	local player: Player? = nil
	local expectedTierKey: string? = nil
	if typeof(selfOrPlayer) == "Instance" and (selfOrPlayer :: Instance):IsA("Player") then
		player = selfOrPlayer :: Player
		expectedTierKey = if typeof(arg1) == "string" then arg1 else nil
	else
		player = if typeof(arg1) == "Instance" and (arg1 :: Instance):IsA("Player")
			then arg1 :: Player
			else nil
		expectedTierKey = if typeof(arg2) == "string" then arg2 else nil
	end

	if not player or player.Parent ~= Players then
		return false
	end

	local userId = player.UserId
	local pending = pendingLostStreaks[userId]
	local now = os.clock()
	local cur, best = hydrateFromProfile(player)

	local tierMatches = pending ~= nil
		and (expectedTierKey == nil or expectedTierKey == "" or pending.TierKey == expectedTierKey)
	local withinGrace = pending ~= nil and now <= pending.ReceiptGraceUntil

	if pending and tierMatches and withinGrace and pending.LostStreak > cur then
		local restored = pending.LostStreak
		pendingLostStreaks[userId] = nil
		local nextBest = math.max(best, restored)
		syncStreakState(player, restored, nextBest, true)

		local isBounty = restored >= GameConfig.BountyMinStreak
		fireBus("StreakRestored", player, restored)
		fireBus("StreakUpdated", player, restored, isBounty)

		if devProductNoticeRemote then
			devProductNoticeRemote:FireClient(player, {
				Message = string.format("STREAK RESTORED! Your %dx Hot Streak is back!", restored),
				AccentColor = Color3.fromRGB(92, 248, 138),
			})
		end
		return true
	end

	-- Guaranteed compensation fallback: player NEVER loses paid Robux if grace expired or streak was surpassed!
	pendingLostStreaks[userId] = nil
	local profile = PlotAndEconomyService.GetProfile(player)
	local fallbackCash = math.max(
		GameConfig.StreakRestoreFallbackCashBase,
		math.floor(getBestPetCashPerSec(player) * 120)
	)
	if profile then
		local nowUnix = os.time()
		local baseLuckUntil = if typeof(profile.PersonalLuckUntil) == "number"
				and profile.PersonalLuckUntil > nowUnix
			then profile.PersonalLuckUntil
			else nowUnix
		profile.PersonalLuckUntil = baseLuckUntil + GameConfig.StreakRestoreFallbackLuckSeconds
		PlotAndEconomyService.AddCash(player, fallbackCash)
		PlotAndEconomyService.SyncProfileNow(player)
	else
		PlotAndEconomyService.AddCash(player, fallbackCash)
	end

	if devProductNoticeRemote then
		devProductNoticeRemote:FireClient(player, {
			Message = string.format(
				"Streak already changed — granted +15m 2x Personal Luck & +$%d Cash instead!",
				fallbackCash
			),
			AccentColor = Color3.fromRGB(255, 214, 64),
		})
	end
	return true
end

local function handleRequestStreakRestorePrompt(player: Player)
	local now = os.clock()
	if (now - (lastPromptAt[player.UserId] or 0)) < PROMPT_COOLDOWN_SECONDS then
		return
	end
	local pending = pendingLostStreaks[player.UserId]
	if not pending or now > pending.OfferExpiresAt then
		return
	end

	lastPromptAt[player.UserId] = now
	pending.PromptOpenedAt = now
	pending.ReceiptGraceUntil =
		math.max(pending.ReceiptGraceUntil, now + GameConfig.StreakRestoreReceiptGraceSeconds)

	-- Zero-Trust: server strictly uses its own pending.TierKey (never trusts client price/tier!)
	local devProductSvc = getOptionalService("DevProductService")
	local devProductCfg = getOptionalConfig("DevProductConfig")

	local productDef: any = nil
	if devProductCfg and typeof(devProductCfg.GetById) == "function" then
		local ok, def = pcall(devProductCfg.GetById, pending.TierKey)
		if ok then
			productDef = def
		end
	end

	-- Route through DevProductService if it already knows this product id
	if productDef ~= nil then
		if devProductSvc and typeof(devProductSvc.PromptProduct) == "function" then
			pcall(devProductSvc.PromptProduct, player, pending.TierKey)
			return
		end
		local prodId = if typeof(productDef) == "table"
				and typeof(productDef.ProductId) == "number"
			then productDef.ProductId
			else 0
		if prodId > 0 then
			pcall(function()
				MarketplaceService:PromptProductPurchase(player, prodId)
			end)
			return
		end
	end

	-- Studio test fallback before DEV 3 registers the 5 StreakRestore DevProduct IDs
	if RunService:IsStudio() then
		HotStreakService.RestoreStreakFromReceipt(player, pending.TierKey)
	elseif devProductNoticeRemote then
		devProductNoticeRemote:FireClient(player, {
			Message = "Streak Restore is coming soon!",
			AccentColor = Color3.fromRGB(255, 195, 72),
			Success = false,
		})
	end
end

local function handleDismissStreakRestore(player: Player)
	local pending = pendingLostStreaks[player.UserId]
	if not pending then
		return
	end
	pending.OfferExpiresAt = 0
	if pending.PromptOpenedAt == nil then
		pendingLostStreaks[player.UserId] = nil
	end
end

function HotStreakService.Init()
	if initialized then
		return
	end
	initialized = true

	streakRestoreOfferRemote = Remotes.GetEvent(Remotes.EventNames.StreakRestoreOfferEvent)
	heistAlertRemote = Remotes.GetEvent(Remotes.EventNames.HeistAlert)
	devProductNoticeRemote = Remotes.GetEvent(Remotes.EventNames.DevProductNotice)

	local reqPrompt = Remotes.GetEvent(Remotes.EventNames.RequestStreakRestorePrompt)
	local dismissRemote = Remotes.GetEvent(Remotes.EventNames.DismissStreakRestore)

	globalJanitor:Add(reqPrompt.OnServerEvent:Connect(function(player: Player)
		handleRequestStreakRestorePrompt(player)
	end))
	globalJanitor:Add(dismissRemote.OnServerEvent:Connect(function(player: Player)
		handleDismissStreakRestore(player)
	end))
end

function HotStreakService.Start()
	for _, player in Players:GetPlayers() do
		local cur, best = hydrateFromProfile(player)
		syncStreakState(player, cur, best, false)
	end
end

function HotStreakService.OnPlayerAdded(player: Player)
	-- Wait briefly for PlotAndEconomyService profile load if needed, then hydrate attributes
	task.defer(function()
		if player.Parent ~= Players then
			return
		end
		local cur, best = hydrateFromProfile(player)
		syncStreakState(player, cur, best, false)
	end)
end

function HotStreakService.OnPlayerRemoving(player: Player)
	local userId = player.UserId
	streakByUserId[userId] = nil
	bestStreakByUserId[userId] = nil
	pendingLostStreaks[userId] = nil
	lastPromptAt[userId] = nil
	bountyVictimCooldowns[userId] = nil
end

function HotStreakService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(streakByUserId)
	table.clear(bestStreakByUserId)
	table.clear(pendingLostStreaks)
	table.clear(lastPromptAt)
	table.clear(bountyVictimCooldowns)
end

return table.freeze(HotStreakService)
