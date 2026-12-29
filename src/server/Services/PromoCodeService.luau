--!strict
-- [DEV 2] M12-02: Revived PromoCodeService (Order = 39) on PlotAndEconomyService Cash economy!
-- Launch codes: PATRIK, KAPUSTOCHKA, SPEEDRUN, REWOL (plus legacy PromoCodes mapped to Cash).
-- Idempotently persisted inside profile.RedeemedCodes (never reset by Rebirth!).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local LegacyPromoCodes = require(DataFolder:WaitForChild("PromoCodes") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity

type ActiveCodeDef = {
	Code: string,
	RewardCash: number,
	BonusEgg: EggRarity?,
	BonusHeatSeconds: number?,
	BonusLuckElixir: boolean?,
	RewardSummary: string,
	PatrikQuote: string,
}

local ACTIVE_CODES: { [string]: ActiveCodeDef } = table.freeze({
	PATRIK = table.freeze({
		Code = "PATRIK",
		RewardCash = 1000,
		BonusEgg = nil,
		BonusHeatSeconds = 300,
		BonusLuckElixir = false,
		RewardSummary = "+$1,000 Cash + 5m 2x Heat!",
		PatrikQuote = "*slow blink* Good code. Run faster now.",
	}),
	KAPUSTOCHKA = table.freeze({
		Code = "KAPUSTOCHKA",
		RewardCash = 1500,
		BonusEgg = "Rare" :: EggRarity,
		BonusHeatSeconds = nil,
		BonusLuckElixir = false,
		RewardSummary = "+$1,500 Cash + 1x Rare Sky Egg!",
		PatrikQuote = "...Kapustochka approved. Hatch it.",
	}),
	SPEEDRUN = table.freeze({
		Code = "SPEEDRUN",
		RewardCash = 2500,
		BonusEgg = nil,
		BonusHeatSeconds = nil,
		BonusLuckElixir = true,
		RewardSummary = "+$2,500 Cash + 5m Luck Elixir (+35% Luck)!",
		PatrikQuote = "Speedrun for Pets. No slowing down.",
	}),
	REWOL = table.freeze({
		Code = "REWOL",
		RewardCash = 5000,
		BonusEgg = "Festive" :: EggRarity,
		BonusHeatSeconds = 300,
		BonusLuckElixir = false,
		RewardSummary = "+$5,000 Cash + 1x Festive Egg + 5m 2x Heat!",
		PatrikQuote = "Secret dev code accepted. Respect.",
	}),
})

local REDEEM_COOLDOWN_SECONDS = 0.6
local MAX_CODE_LEN = 24

local globalConnections: { RBXScriptConnection } = {}
local promoResultRemote: RemoteEvent? = nil
local memeEventRemote: RemoteEvent? = nil

local function normalizeCode(raw: string): string
	local trimmed = string.gsub(raw, "^%s*(.-)%s*$", "%1")
	return string.upper(trimmed)
end

local function lookupCode(code: string): ActiveCodeDef?
	local direct = ACTIVE_CODES[code]
	if direct then
		return direct
	end
	local legacy = LegacyPromoCodes.GetByCode(code)
	if legacy then
		local cash = math.max(500, legacy.RewardCoins * 2)
		return {
			Code = legacy.Code,
			RewardCash = cash,
			BonusEgg = nil,
			BonusHeatSeconds = 180,
			BonusLuckElixir = false,
			RewardSummary = string.format(
				"+%s Cash + 3m 2x Heat!",
				PetMutationConfig.FormatCash(cash)
			),
			PatrikQuote = legacy.PatrikQuote,
		}
	end
	return nil
end

local function getRedeemedMap(player: Player): { [string]: boolean }
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return {}
	end
	if not profile.RedeemedCodes then
		profile.RedeemedCodes = {}
	end
	return profile.RedeemedCodes :: { [string]: boolean }
end

local function countRedeemed(map: { [string]: boolean }): number
	local count = 0
	for _, used in map do
		if used then
			count += 1
		end
	end
	return count
end

local function fireResult(
	player: Player,
	success: boolean,
	code: string,
	message: string,
	rewardSummary: string?
)
	if not promoResultRemote or player.Parent ~= Players then
		return
	end
	promoResultRemote:FireClient(player, {
		Success = success,
		Code = code,
		Message = message,
		RewardSummary = rewardSummary or "",
		RedeemedCodes = table.clone(getRedeemedMap(player)),
	})
end

local PromoCodeService = {
	Order = 39,
}

function PromoCodeService.RedeemCode(player: Player, rawCode: unknown): (boolean, string)
	if not RateLimitGuard.IsValidString(rawCode, MAX_CODE_LEN) then
		fireResult(player, false, "", "Enter a valid promo code.", nil)
		return false, "Enter a valid promo code."
	end

	local normalized = normalizeCode(rawCode :: string)
	if #normalized == 0 then
		fireResult(player, false, "", "Enter a valid promo code.", nil)
		return false, "Enter a valid promo code."
	end

	local def = lookupCode(normalized)
	if not def then
		fireResult(player, false, normalized, "Invalid promo code!", nil)
		return false, "Invalid promo code!"
	end

	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return false, "Profile still loading..."
	end

	local redeemed = getRedeemedMap(player)
	if redeemed[def.Code] == true then
		fireResult(player, false, def.Code, "You already redeemed this code!", nil)
		return false, "Code already redeemed!"
	end

	redeemed[def.Code] = true
	player:SetAttribute("RedeemedCodeCount", countRedeemed(redeemed))

	if def.RewardCash > 0 then
		PlotAndEconomyService.AddCash(player, def.RewardCash)
	end
	if def.BonusEgg then
		PlotAndEconomyService.AddEggToInventory(player, def.BonusEgg, 1)
	end
	if def.BonusHeatSeconds and def.BonusHeatSeconds > 0 then
		PlotAndEconomyService.ActivateHeatMultiplier(player, def.BonusHeatSeconds)
	end
	if def.BonusLuckElixir then
		PlotAndEconomyService.GrantRestockConsumable(player, "LuckElixir")
	end

	PlotAndEconomyService.SyncProfileNow(player)

	local successMsg = string.format("REDEEMED %s: %s", def.Code, def.RewardSummary)
	fireResult(player, true, def.Code, successMsg, def.RewardSummary)

	if memeEventRemote and player.Parent == Players then
		memeEventRemote:FireClient(player, {
			Kind = "PromoCode",
			Caption = def.PatrikQuote,
			Amount = def.RewardCash,
		})
	end

	return true, successMsg
end

local function onRequestRedeemCode(player: Player, payload: unknown)
	if not RateLimitGuard.Allow(player, "RedeemPromoCode", REDEEM_COOLDOWN_SECONDS) then
		fireResult(player, false, "", "Please wait a moment before trying another code.", nil)
		return
	end

	local rawCode: unknown = nil
	if typeof(payload) == "table" then
		rawCode = (payload :: { [string]: unknown }).Code
	elseif typeof(payload) == "string" then
		rawCode = payload
	end

	PromoCodeService.RedeemCode(player, rawCode)
end

function PromoCodeService.Init()
	promoResultRemote = Registry.GetOrCreateEvent("PromoCodeResult")
	memeEventRemote = Registry.GetOrCreateEvent("PatrikMemeEvent")

	local redeemRemote = Registry.GetOrCreateEvent("RequestRedeemCode")
	table.insert(globalConnections, redeemRemote.OnServerEvent:Connect(onRequestRedeemCode))
end

function PromoCodeService.Start() end

function PromoCodeService.OnPlayerAdded(player: Player)
	task.defer(function()
		if player.Parent == Players then
			player:SetAttribute("RedeemedCodeCount", countRedeemed(getRedeemedMap(player)))
		end
	end)
end

function PromoCodeService.OnPlayerRemoving(_player: Player) end

function PromoCodeService.OnShutdown()
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)
end

return table.freeze(PromoCodeService)
