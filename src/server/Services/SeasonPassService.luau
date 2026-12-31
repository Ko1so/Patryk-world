--!strict
-- [DEV 3] Patrik's Heist Pass (Order = 17.6). XP comes only from playing (GameEventBus) and from
-- SeasonPassService.AddXP for quests. Rewards are fixed, so every player may buy the pass.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DevProductConfig = require(ConfigFolder:WaitForChild("DevProductConfig") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local SeasonPassConfig = require(ConfigFolder:WaitForChild("SeasonPassConfig") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local DevProductService = require(script.Parent:WaitForChild("DevProductService") :: ModuleScript)
local GameEventBus = require(script.Parent:WaitForChild("GameEventBus") :: ModuleScript)
local MonetizationProfileService =
	require(script.Parent:WaitForChild("MonetizationProfileService") :: ModuleScript)
local RewardGrantService = require(script.Parent:WaitForChild("RewardGrantService") :: ModuleScript)

type DevProductDef = DevProductConfig.DevProductDef
type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile

local CLAIM_COOLDOWN_SECONDS = 0.2
local MAX_XP_PER_GRANT = 5000
local OLD_SEASON_MESSAGE = "Free up pet storage to collect last season's rewards first!"
local GOLD = Color3.fromRGB(255, 212, 54)

local globalJanitor = Janitor.new()
local lastClaimAt: { [Player]: number } = {}
local syncRemote: RemoteEvent? = nil

local SeasonPassService = {
	Order = 17.6,
}

local function currentSeason(): (string, number)
	return SeasonPassConfig.GetSeason(math.floor(Workspace:GetServerTimeNow()))
end

local function claimedMap(profile: PupupomppuProfile, premium: boolean): { [string]: boolean }
	if premium then
		local map = profile.ClaimedPremiumTiers or {}
		profile.ClaimedPremiumTiers = map
		return map
	end
	local map = profile.ClaimedFreeTiers or {}
	profile.ClaimedFreeTiers = map
	return map
end

-- Grants one tier reward. false when it is locked, already claimed or does not fit.
local function claimTier(
	player: Player,
	profile: PupupomppuProfile,
	tier: number,
	premium: boolean
): boolean
	if
		tier > SeasonPassConfig.GetTierForXp(profile.SeasonPassXP or 0)
		or (premium and not profile.SeasonPassPremium)
	then
		return false
	end
	local claimed = claimedMap(profile, premium)
	local key = tostring(tier)
	if claimed[key] then
		return false
	end
	local tierDef = SeasonPassConfig.Tiers[tier]
	if
		not RewardGrantService.Grant(player, { if premium then tierDef.Premium else tierDef.Free })
	then
		return false
	end
	claimed[key] = true
	return true
end

-- Rolls the profile into the current season; earned but unclaimed rewards are handed out first.
-- false while an earned pet does not fit: the old season then stays open so nothing is lost.
local function refreshSeason(player: Player, profile: PupupomppuProfile): boolean
	local seasonId = currentSeason()
	if profile.SeasonPassSeasonId == seasonId then
		return true
	end
	if profile.SeasonPassSeasonId ~= nil then
		local earnedTier = SeasonPassConfig.GetTierForXp(profile.SeasonPassXP or 0)
		for tier = 1, earnedTier do
			for _, premium in { false, true } do
				local owed = (not premium or profile.SeasonPassPremium == true)
					and not claimedMap(profile, premium)[tostring(tier)]
				if owed and not claimTier(player, profile, tier, premium) then
					return false
				end
			end
		end
	end
	profile.SeasonPassSeasonId = seasonId
	profile.SeasonPassXP = 0
	profile.SeasonPassPremium = false
	profile.ClaimedFreeTiers = {}
	profile.ClaimedPremiumTiers = {}
	MonetizationProfileService.RequestSave(player)
	return true
end

local function sync(player: Player)
	local profile = MonetizationProfileService.Get(player)
	local remote = syncRemote
	if not profile or not remote or player.Parent ~= Players then
		return
	end
	if not refreshSeason(player, profile) then
		DevProductService.Notify(player, OLD_SEASON_MESSAGE, GOLD)
	end
	local seasonId, endsAt = currentSeason()
	local xp = profile.SeasonPassXP or 0
	local tier = SeasonPassConfig.GetTierForXp(xp)
	local ready = 0
	for index = 1, tier do
		if not claimedMap(profile, false)[tostring(index)] then
			ready += 1
		end
		if profile.SeasonPassPremium and not claimedMap(profile, true)[tostring(index)] then
			ready += 1
		end
	end
	player:SetAttribute("SeasonPassReadyCount", ready)
	remote:FireClient(player, {
		SeasonId = seasonId,
		EndsAt = endsAt,
		XP = xp,
		Tier = tier,
		Premium = profile.SeasonPassPremium == true,
		ClaimedFree = claimedMap(profile, false),
		ClaimedPremium = claimedMap(profile, true),
	})
end

function SeasonPassService.AddXP(player: Player, amount: number, _reason: string)
	local profile = MonetizationProfileService.Get(player)
	if not profile or amount ~= amount or amount <= 0 then
		return
	end
	if not refreshSeason(player, profile) then
		return
	end
	local before = SeasonPassConfig.GetTierForXp(profile.SeasonPassXP or 0)
	local cap = SeasonPassConfig.TierCount * SeasonPassConfig.XpPerTier
	profile.SeasonPassXP =
		math.min(cap, (profile.SeasonPassXP or 0) + math.min(MAX_XP_PER_GRANT, math.floor(amount)))
	local after = SeasonPassConfig.GetTierForXp(profile.SeasonPassXP or 0)
	if after > before then
		DevProductService.Notify(
			player,
			string.format("HEIST PASS TIER %d REACHED! Claim your reward!", after),
			GOLD
		)
	end
	MonetizationProfileService.RequestSave(player)
	sync(player)
end

local function onClaimRequest(player: Player, rawTier: unknown, rawPremium: unknown)
	if typeof(rawTier) ~= "number" or rawTier % 1 ~= 0 or typeof(rawPremium) ~= "boolean" then
		return
	end
	if rawTier < 1 or rawTier > SeasonPassConfig.TierCount then
		return
	end
	local now = os.clock()
	if now - (lastClaimAt[player] or 0) < CLAIM_COOLDOWN_SECONDS then
		return
	end
	lastClaimAt[player] = now

	local profile = MonetizationProfileService.Get(player)
	if not profile then
		return
	end
	refreshSeason(player, profile)
	local tierDef = SeasonPassConfig.Tiers[rawTier]
	local reward = if rawPremium then tierDef.Premium else tierDef.Free
	if claimTier(player, profile, rawTier, rawPremium) then
		MonetizationProfileService.RequestSave(player)
		DevProductService.Notify(player, "HEIST PASS: " .. reward.Label .. "!", GOLD)
	else
		local fits, message = RewardGrantService.CanGrant(player, { reward })
		if not fits then
			DevProductService.Notify(player, message or "Try again later.", GOLD)
		end
	end
	sync(player)
end

local function registerProducts()
	local fullXp = SeasonPassConfig.TierCount * SeasonPassConfig.XpPerTier
	local function notifyAndSync(message: string): (Player, DevProductDef) -> ()
		return function(player: Player, _def: DevProductDef)
			DevProductService.Notify(player, message, GOLD)
			sync(player)
		end
	end

	DevProductService.Register("SeasonPremium", {
		CanBuy = function(player: Player): (boolean, string?)
			local profile = MonetizationProfileService.Get(player)
			if profile and not refreshSeason(player, profile) then
				return false, OLD_SEASON_MESSAGE
			end
			return profile ~= nil and not profile.SeasonPassPremium, "Premium is already unlocked!"
		end,
		Grant = function(player: Player, profile: PupupomppuProfile): boolean
			if not refreshSeason(player, profile) then
				return false -- the old season is still open and would swallow the purchase
			end
			profile.SeasonPassPremium = true
			return true
		end,
		AfterSave = notifyAndSync("PREMIUM HEIST PASS UNLOCKED!"),
	})
	DevProductService.Register("SeasonSkipTier", {
		CanBuy = function(player: Player): (boolean, string?)
			local profile = MonetizationProfileService.Get(player)
			if profile and not refreshSeason(player, profile) then
				return false, OLD_SEASON_MESSAGE
			end
			return profile ~= nil and (profile.SeasonPassXP or 0) < fullXp,
				"You already reached the last tier!"
		end,
		Grant = function(player: Player, profile: PupupomppuProfile): boolean
			if not refreshSeason(player, profile) then
				return false
			end
			profile.SeasonPassXP =
				math.min(fullXp, (profile.SeasonPassXP or 0) + SeasonPassConfig.XpPerTier)
			return true
		end,
		AfterSave = notifyAndSync("HEIST PASS: +1 TIER!"),
	})
	DevProductService.Register("SeasonUnlockAll", {
		CanBuy = function(player: Player): (boolean, string?)
			local profile = MonetizationProfileService.Get(player)
			if profile and not refreshSeason(player, profile) then
				return false, OLD_SEASON_MESSAGE
			end
			return profile ~= nil
				and not (profile.SeasonPassPremium and (profile.SeasonPassXP or 0) >= fullXp),
				"Everything is already unlocked!"
		end,
		Grant = function(player: Player, profile: PupupomppuProfile): boolean
			if not refreshSeason(player, profile) then
				return false
			end
			profile.SeasonPassPremium = true
			profile.SeasonPassXP = fullXp
			return true
		end,
		AfterSave = notifyAndSync("ALL 30 HEIST PASS TIERS UNLOCKED!"),
	})
end

function SeasonPassService.Init()
	syncRemote = Remotes.GetEvent(Remotes.EventNames.SeasonPassSync)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestClaimSeasonTier).OnServerEvent
			:Connect(onClaimRequest)
	)
	registerProducts()

	local xp = SeasonPassConfig.Xp
	globalJanitor:Add(
		GameEventBus.Connect(
			"HeistExtracted",
			function(player: Player, _rarity: string, gateTier: number)
				SeasonPassService.AddXP(
					player,
					xp.HeistBase + xp.HeistPerGateTier * math.clamp(gateTier, 0, 5),
					"HeistExtracted"
				)
			end
		)
	)
	globalJanitor:Add(
		GameEventBus.Connect(
			"EggStolen",
			function(
				thief: Player,
				_victim: Player,
				_rarity: string,
				_distance: number,
				isClutch: boolean
			)
				SeasonPassService.AddXP(
					thief,
					xp.EggStolen + (if isClutch then xp.ClutchStealBonus else 0),
					"EggStolen"
				)
			end
		)
	)
	globalJanitor:Add(GameEventBus.Connect("PetHatched", function(player: Player)
		SeasonPassService.AddXP(player, xp.PetHatched, "PetHatched")
	end))
end

function SeasonPassService.OnPlayerAdded(player: Player)
	sync(player)
end

function SeasonPassService.OnPlayerRemoving(player: Player)
	lastClaimAt[player] = nil
end

function SeasonPassService.OnShutdown()
	globalJanitor:Cleanup()
end

return table.freeze(SeasonPassService)
