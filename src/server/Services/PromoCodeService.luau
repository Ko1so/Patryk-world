--!strict

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local PromoCodes = require(DataFolder:WaitForChild("PromoCodes") :: ModuleScript)

local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)
local StatService = require(script.Parent:WaitForChild("StatService") :: ModuleScript)

local DATASTORE_NAME = "PatrykWorld_PromoCodes_v1"
local REDEEM_COOLDOWN_SECONDS = 0.75
local MAX_CODE_LEN = 24

local redeemedByPlayer: { [Player]: { [string]: boolean } } = {}
local dirtyPlayers: { [Player]: boolean } = {}
local globalConnections: { RBXScriptConnection } = {}

local dataStore: DataStore? = nil
local memoryFallback = false

local promoResultRemote: RemoteEvent? = nil
local memeEventRemote: RemoteEvent? = nil

local function sanitizeRedeemed(raw: unknown): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if typeof(raw) ~= "table" then
		return out
	end
	for code, used in raw :: { [unknown]: unknown } do
		if typeof(code) == "string" and used == true and PromoCodes.GetByCode(code) then
			out[code] = true
		end
	end
	return out
end

local function loadRedeemed(userId: number): { [string]: boolean }
	if memoryFallback or not dataStore then
		return {}
	end

	local key = string.format("promo_%d", userId)
	local ok, result = pcall(function()
		return (dataStore :: DataStore):GetAsync(key)
	end)
	if not ok then
		local errStr = tostring(result)
		if RunService:IsStudio() and string.find(errStr, "API", 1, true) then
			memoryFallback = true
		end
		return {}
	end

	return sanitizeRedeemed(result)
end

local function saveRedeemed(userId: number, redeemed: { [string]: boolean })
	if memoryFallback or not dataStore then
		return
	end

	local key = string.format("promo_%d", userId)
	local ok, err = pcall(function()
		(dataStore :: DataStore):SetAsync(key, redeemed)
	end)
	if not ok then
		local errStr = tostring(err)
		if RunService:IsStudio() and string.find(errStr, "API", 1, true) then
			memoryFallback = true
		end
	end
end

local function getOrCreateRedeemed(player: Player): { [string]: boolean }
	local existing = redeemedByPlayer[player]
	if existing then
		return existing
	end
	local created: { [string]: boolean } = {}
	redeemedByPlayer[player] = created
	return created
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

local function normalizeCode(raw: string): string
	local trimmed = string.gsub(raw, "^%s*(.-)%s*$", "%1")
	return string.upper(trimmed)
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
	local redeemed = getOrCreateRedeemed(player)
	promoResultRemote:FireClient(player, {
		Success = success,
		Code = code,
		Message = message,
		RewardSummary = rewardSummary or "",
		RedeemedCodes = table.clone(redeemed),
	})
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

	if not RateLimitGuard.IsValidString(rawCode, MAX_CODE_LEN) then
		fireResult(player, false, "", "Enter a valid promo code.", nil)
		return
	end

	local normalized = normalizeCode(rawCode :: string)
	if #normalized == 0 then
		fireResult(player, false, "", "Enter a valid promo code.", nil)
		return
	end

	local def = PromoCodes.GetByCode(normalized)
	if not def then
		fireResult(player, false, normalized, "Invalid promo code.", nil)
		PlayerDataService.SendToast(player, "Error", "Invalid promo code.")
		return
	end

	local redeemed = getOrCreateRedeemed(player)
	if redeemed[def.Code] then
		fireResult(player, false, def.Code, "You already redeemed this code!", nil)
		PlayerDataService.SendToast(player, "Info", "Code already redeemed.")
		return
	end

	redeemed[def.Code] = true
	dirtyPlayers[player] = true
	player:SetAttribute("RedeemedCodeCount", countRedeemed(redeemed))

	if def.RewardCoins > 0 then
		PlayerDataService.AddCoins(player, def.RewardCoins)
	end
	if def.SpeedBoostMultiplier and def.SpeedBoostDuration then
		StatService.ApplyTempBuff(
			player,
			"PromoCodeSpeed",
			def.SpeedBoostMultiplier,
			1.0,
			def.SpeedBoostDuration
		)
	end

	local successMsg = string.format("Redeemed %s: %s!", def.Code, def.RewardSummary)
	fireResult(player, true, def.Code, successMsg, def.RewardSummary)
	PlayerDataService.SendToast(player, "Reward", successMsg)

	if memeEventRemote and player.Parent == Players then
		memeEventRemote:FireClient(player, {
			Kind = "PromoCode",
			Caption = def.PatrikQuote,
			Amount = def.RewardCoins,
		})
	end

	task.spawn(saveRedeemed, player.UserId, table.clone(redeemed))
end

local PromoCodeService = {
	Order = 39,
}

function PromoCodeService.Init()
	promoResultRemote = Registry.GetOrCreateEvent("PromoCodeResult")
	memeEventRemote = Registry.GetOrCreateEvent("PatrikMemeEvent")

	local redeemRemote = Registry.GetOrCreateEvent("RequestRedeemCode")
	table.insert(globalConnections, redeemRemote.OnServerEvent:Connect(onRequestRedeemCode))

	local ok, storeOrErr = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok and storeOrErr then
		dataStore = storeOrErr :: DataStore
	else
		memoryFallback = true
	end
end

function PromoCodeService.Start() end

function PromoCodeService.OnPlayerAdded(player: Player)
	local loaded = loadRedeemed(player.UserId)
	if player.Parent ~= Players then
		return
	end
	redeemedByPlayer[player] = loaded
	player:SetAttribute("RedeemedCodeCount", countRedeemed(loaded))
end

function PromoCodeService.OnPlayerRemoving(player: Player)
	local redeemed = redeemedByPlayer[player]
	local isDirty = dirtyPlayers[player] == true
	redeemedByPlayer[player] = nil
	dirtyPlayers[player] = nil

	if redeemed and isDirty then
		saveRedeemed(player.UserId, redeemed)
	end
end

function PromoCodeService.OnShutdown()
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)

	for player, redeemed in redeemedByPlayer do
		if dirtyPlayers[player] then
			dirtyPlayers[player] = nil
			saveRedeemed(player.UserId, redeemed)
		end
	end
end

return table.freeze(PromoCodeService)
