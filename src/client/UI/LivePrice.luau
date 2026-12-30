--!strict
-- M19-07: live Robux prices per player via MarketplaceService:GetProductInfoAsync.
-- Pure helper (no Init/Start). When a ProductId or GamePassId is still 0:
--   * Studio keeps the config price so every purchase flow can be tested locally.
--   * Live servers show a grey "COMING SOON" button and refuse before opening odds/checkout.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DevProductConfig = require(ConfigFolder:WaitForChild("DevProductConfig") :: ModuleScript)
local GamepassConfig = require(ConfigFolder:WaitForChild("GamepassConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)

local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local Toasts = require(script.Parent:WaitForChild("Toasts") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)

export type PriceState = "Ready" | "Loading" | "ComingSoon"

export type BindOptions = {
	Tone: Theme.ToneName?,
	Prefix: string?,
}

type Entry = {
	State: PriceState,
	Price: number?,
	Failed: boolean,
	RetryAfter: number,
}

type LookupInfo = {
	AssetId: number,
	InfoType: Enum.InfoType,
	FallbackPrice: number,
	IsPass: boolean,
}

local BUY_COOLDOWN_SECONDS = 0.6
local MAX_FETCH_ATTEMPTS = 3
local RETRY_COOLDOWN_SECONDS = 30

local localPlayer = Players.LocalPlayer
local isStudio = RunService:IsStudio()

local cache: { [string]: Entry } = {}
local inFlight: { [string]: boolean } = {}
local listeners: { [number]: (id: string) -> () } = {}
local nextListenerId = 0
local lastBuyAt = 0

local LivePrice = {}

local function lookup(id: string): LookupInfo?
	local product = DevProductConfig.GetById(id)
	if product then
		return {
			AssetId = product.ProductId,
			InfoType = Enum.InfoType.Product,
			FallbackPrice = product.RobuxPrice,
			IsPass = false,
		}
	end
	local pass = GamepassConfig.GetById(id)
	if pass then
		return {
			AssetId = pass.GamePassId,
			InfoType = Enum.InfoType.GamePass,
			FallbackPrice = pass.RobuxPrice,
			IsPass = true,
		}
	end
	return nil
end

local function notify(id: string)
	for _, callback in table.clone(listeners) do
		task.spawn(callback, id)
	end
end

local function ensureFetch(id: string, info: LookupInfo)
	if inFlight[id] then
		return
	end
	local existing = cache[id]
	if existing and existing.State == "Ready" and existing.Price ~= nil then
		return
	end
	if existing and existing.Failed and os.clock() < existing.RetryAfter then
		return
	end
	inFlight[id] = true
	if not existing then
		cache[id] = {
			State = "Loading",
			Price = nil,
			Failed = false,
			RetryAfter = 0,
		}
	end

	task.spawn(function()
		local price: number? = nil
		local offSale = false
		for attempt = 1, MAX_FETCH_ATTEMPTS do
			local ok, result = pcall(function()
				return MarketplaceService:GetProductInfoAsync(info.AssetId, info.InfoType)
			end)
			if ok and typeof(result) == "table" then
				local data = result :: { [string]: any }
				if data.IsForSale == false then
					offSale = true
					break
				end
				if typeof(data.PriceInRobux) == "number" and data.PriceInRobux > 0 then
					price = data.PriceInRobux
					break
				end
			end
			if attempt < MAX_FETCH_ATTEMPTS then
				task.wait(attempt)
			end
		end

		inFlight[id] = nil
		if offSale then
			cache[id] = {
				State = "ComingSoon",
				Price = nil,
				Failed = false,
				RetryAfter = 0,
			}
		elseif price ~= nil then
			cache[id] = {
				State = "Ready",
				Price = price,
				Failed = false,
				RetryAfter = 0,
			}
		else
			-- Keep checkout open even if the lookup temporarily failed, without showing a stale price.
			cache[id] = {
				State = "Ready",
				Price = nil,
				Failed = true,
				RetryAfter = os.clock() + RETRY_COOLDOWN_SECONDS,
			}
		end
		notify(id)
	end)
end

function LivePrice.IsAvailable(id: string): boolean
	local info = lookup(id)
	if not info then
		return false
	end
	if info.AssetId <= 0 then
		return isStudio
	end
	local entry = cache[id]
	return not (entry and entry.State == "ComingSoon")
end

function LivePrice.GetState(id: string): PriceState
	local info = lookup(id)
	if not info then
		return "ComingSoon"
	end
	if info.AssetId <= 0 then
		return if isStudio then "Ready" else "ComingSoon"
	end
	ensureFetch(id, info)
	local entry = cache[id]
	return if entry then entry.State else "Loading"
end

function LivePrice.GetRobux(id: string): number?
	local info = lookup(id)
	if not info then
		return nil
	end
	if info.AssetId <= 0 then
		return if isStudio then info.FallbackPrice else nil
	end
	ensureFetch(id, info)
	local entry = cache[id]
	if entry and entry.State == "Ready" then
		return entry.Price
	end
	return nil
end

function LivePrice.GetText(id: string, prefix: string?): string
	local state = LivePrice.GetState(id)
	if state == "ComingSoon" then
		return "COMING SOON"
	elseif state == "Loading" then
		return if prefix and prefix ~= "" then prefix .. "  ..." else "..."
	end
	local price = LivePrice.GetRobux(id)
	if price then
		local formatted = UiKit.Robux(price)
		return if prefix and prefix ~= "" then prefix .. "  " .. formatted else formatted
	end
	return if prefix and prefix ~= "" then prefix else "BUY"
end

-- Real savings percent computed strictly from live prices; nil when unknown or negligible.
function LivePrice.GetSaving(bundleId: string, singleId: string, count: number): number?
	if count <= 1 then
		return nil
	end
	local bundlePrice = LivePrice.GetRobux(bundleId)
	local singlePrice = LivePrice.GetRobux(singleId)
	if not bundlePrice or not singlePrice or singlePrice <= 0 then
		return nil
	end
	local fullPrice = singlePrice * count
	if bundlePrice >= fullPrice then
		return nil
	end
	local pct = math.floor((1 - bundlePrice / fullPrice) * 100 + 0.5)
	return if pct >= 5 then pct else nil
end

function LivePrice.Show(button: UiKit.Button, id: string, tone: Theme.ToneName?, prefix: string?)
	local state = LivePrice.GetState(id)
	button.SetText(LivePrice.GetText(id, prefix))
	button.SetTone(if state == "ComingSoon" then "Grey" else (tone or "Lime"))
end

function LivePrice.Observe(callback: (id: string) -> ()): () -> ()
	nextListenerId += 1
	local handle = nextListenerId
	listeners[handle] = callback
	return function()
		listeners[handle] = nil
	end
end

function LivePrice.Bind(button: UiKit.Button, id: string, options: BindOptions?): () -> ()
	local tone = if options then options.Tone else nil
	local prefix = if options then options.Prefix else nil
	local function update()
		if button.Instance.Parent ~= nil then
			LivePrice.Show(button, id, tone, prefix)
		end
	end
	update()
	local stop = LivePrice.Observe(function(changedId: string)
		if changedId == id then
			update()
		end
	end)
	local conn: RBXScriptConnection? = nil
	conn = button.Instance.Destroying:Connect(function()
		stop()
		if conn then
			conn:Disconnect()
			conn = nil
		end
	end)
	return function()
		stop()
		if conn then
			conn:Disconnect()
			conn = nil
		end
	end
end

function LivePrice.CanBuy(id: string): boolean
	if localPlayer:GetAttribute("PurchasesUnavailable") == true then
		Toasts.Error("Your save did not load, so purchases are off. Please rejoin!")
		return false
	end
	if not LivePrice.IsAvailable(id) then
		Toasts.Error("Coming soon!")
		return false
	end
	return true
end

function LivePrice.Buy(id: string): boolean
	local now = os.clock()
	if now - lastBuyAt < BUY_COOLDOWN_SECONDS then
		return false
	end
	local info = lookup(id)
	if not info or not LivePrice.CanBuy(id) then
		return false
	end
	lastBuyAt = now
	if info.IsPass then
		Remotes.GetEvent(Remotes.EventNames.RequestPromptGamepass):FireServer(id)
	else
		Remotes.GetEvent(Remotes.EventNames.RequestPromptDevProduct):FireServer(id)
	end
	return true
end

return table.freeze(LivePrice)
