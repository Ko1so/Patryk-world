--!strict
-- [DEV 2] M12-02: 5-Minute Globally Synchronized Restock Shop Service (Order = 22).
-- Every Roblox server worldwide rolls identical stock on every 5-minute boundary via
-- Workspace:GetServerTimeNow() + RestockShopConfig.GenerateCycleOffers(cycleId).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local RestockShopConfig = require(ConfigFolder:WaitForChild("RestockShopConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type RestockItemOffer = RestockShopConfig.RestockItemOffer

type PlayerCyclePurchases = {
	CycleId: number,
	Bought: { [string]: number },
}

local globalJanitor = Janitor.new()
local currentCycleId = 0
local currentOffers: { RestockItemOffer } = {}
local purchasesByPlayer: { [Player]: PlayerCyclePurchases } = {}
local buyLocks: { [Player]: boolean } = {}

local restockSyncRemote: RemoteEvent? = nil

local function getServerTime(): number
	local ok, t = pcall(function()
		return Workspace:GetServerTimeNow()
	end)
	return if ok and typeof(t) == "number" then t else os.time()
end

local function getPlayerBoughtMap(player: Player): { [string]: number }
	local rec = purchasesByPlayer[player]
	if not rec or rec.CycleId ~= currentCycleId then
		rec = {
			CycleId = currentCycleId,
			Bought = {},
		}
		purchasesByPlayer[player] = rec
	end
	return rec.Bought
end

local function buildSnapshotForPlayer(player: Player): { [string]: any }
	local now = getServerTime()
	local bought = getPlayerBoughtMap(player)
	local profile = PlotAndEconomyService.GetProfile(player)
	local items = table.create(#currentOffers)

	for i, offer in currentOffers do
		local used = bought[offer.Id] or 0
		local rem = math.max(0, offer.MaxStock - used)
		local alreadyOwned = false
		if offer.Category == "Trail" and offer.TrailId and profile then
			alreadyOwned = profile.OwnedTrails[offer.TrailId] == true
		end
		items[i] = {
			Id = offer.Id,
			DisplayName = offer.DisplayName,
			Description = offer.Description,
			Category = offer.Category,
			PriceCash = offer.PriceCash,
			MaxStock = offer.MaxStock,
			Remaining = if alreadyOwned then 0 else rem,
			AlreadyOwned = alreadyOwned,
			AccentColor = offer.AccentColor,
			Tag = offer.Tag,
			EggRarity = offer.EggRarity,
			TrailId = offer.TrailId,
			ConsumableKind = offer.ConsumableKind,
			IsRareHighlight = offer.IsRareHighlight,
		}
	end

	return {
		CycleId = currentCycleId,
		NextRestockAt = (currentCycleId + 1) * RestockShopConfig.CycleSeconds,
		SecondsRemaining = RestockShopConfig.GetSecondsUntilNextRestock(now),
		Offers = items,
	}
end

local function syncPlayer(player: Player, toastMessage: string?, toastColor: Color3?)
	if not restockSyncRemote or player.Parent ~= Players then
		return
	end
	local payload = buildSnapshotForPlayer(player)
	if toastMessage then
		payload.ToastMessage = toastMessage
		payload.ToastColor = toastColor or Color3.fromRGB(92, 245, 118)
	end
	restockSyncRemote:FireClient(player, payload)
end

local function refuse(player: Player, message: string): (boolean, string)
	syncPlayer(player, message, Color3.fromRGB(255, 118, 84))
	return false, message
end

local function refreshCycle(announce: boolean)
	local now = getServerTime()
	currentCycleId = RestockShopConfig.GetCycleId(now)
	currentOffers = RestockShopConfig.GenerateCycleOffers(currentCycleId)
	table.clear(purchasesByPlayer)

	for _, player in Players:GetPlayers() do
		syncPlayer(player, nil, nil)
	end

	if announce then
		local rareNames: { string } = {}
		for _, offer in currentOffers do
			if offer.IsRareHighlight then
				table.insert(rareNames, offer.DisplayName)
			end
		end
		local highlightText = if #rareNames > 0
			then table.concat(rareNames, ", ")
			else "eggs and gear"
		PlotAndEconomyService.BroadcastServerBanner(
			string.format("NEW IN THE SHOP: %s!", highlightText),
			Color3.fromRGB(72, 232, 255)
		)
	end
end

local function findOffer(offerId: string): RestockItemOffer?
	for _, offer in currentOffers do
		if offer.Id == offerId then
			return offer
		end
	end
	return nil
end

local RestockShopService = {
	Order = 22,
}

function RestockShopService.GetPlayerSnapshot(player: Player): { [string]: any }
	return buildSnapshotForPlayer(player)
end

function RestockShopService.BuyItem(player: Player, offerId: string): (boolean, string)
	if buyLocks[player] or player:GetAttribute("InRunZone") == true then
		return refuse(player, "Finish your run before you shop!")
	end
	local offer = findOffer(offerId)
	if not offer then
		return refuse(player, "The shop just restocked! That item is gone.")
	end
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return refuse(player, "Your data is still loading. Try again in a moment!")
	end

	buyLocks[player] = true
	local bought = getPlayerBoughtMap(player)
	local used = bought[offer.Id] or 0
	if used >= offer.MaxStock then
		buyLocks[player] = nil
		syncPlayer(player, "SOLD OUT! Wait for next 5-min restock.", Color3.fromRGB(255, 118, 84))
		return false, "Sold out for this cycle!"
	end

	if offer.Category == "Trail" and offer.TrailId and profile.OwnedTrails[offer.TrailId] then
		buyLocks[player] = nil
		syncPlayer(player, "You already own this Trail!", Color3.fromRGB(255, 198, 52))
		return false, "Already owned!"
	end

	if not PlotAndEconomyService.SpendCash(player, offer.PriceCash) then
		buyLocks[player] = nil
		syncPlayer(
			player,
			"Need " .. PetMutationConfig.FormatCash(offer.PriceCash) .. " Cash!",
			Color3.fromRGB(255, 100, 96)
		)
		return false, "Not enough Cash!"
	end

	bought[offer.Id] = used + 1

	local granted = false
	if offer.Category == "Egg" and offer.EggRarity then
		granted = PlotAndEconomyService.AddEggToInventory(player, offer.EggRarity :: EggRarity, 1)
	elseif offer.Category == "Trail" and offer.TrailId then
		granted = PlotAndEconomyService.GrantTrail(player, offer.TrailId)
	elseif offer.Category == "Consumable" and offer.ConsumableKind then
		granted = PlotAndEconomyService.GrantRestockConsumable(player, offer.ConsumableKind)
	end

	if not granted then
		-- Refund safely if grant failed for any unexpected reason
		bought[offer.Id] = used
		PlotAndEconomyService.AddCash(player, offer.PriceCash)
		buyLocks[player] = nil
		return refuse(player, "That did not work. You got your Cash back!")
	end

	buyLocks[player] = nil
	local msg = "BOUGHT " .. offer.DisplayName .. "!"
	syncPlayer(player, msg, offer.AccentColor)
	return true, msg
end

function RestockShopService.Init()
	restockSyncRemote = Remotes.GetEvent(Remotes.EventNames.RestockShopSync)
	refreshCycle(false)

	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestBuyRestockItem).OnServerEvent
			:Connect(function(player: Player, offerId: unknown)
				if typeof(offerId) == "string" and #offerId > 0 then
					RestockShopService.BuyItem(player, offerId)
				end
			end)
	)
end

function RestockShopService.Start()
	local accum = 0
	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum < 1.0 then
			return
		end
		accum = 0
		local nextCycle = RestockShopConfig.GetCycleId(getServerTime())
		if nextCycle ~= currentCycleId then
			refreshCycle(true)
		end
	end))
end

function RestockShopService.OnPlayerAdded(player: Player)
	task.defer(function()
		if player.Parent == Players then
			syncPlayer(player, nil, nil)
		end
	end)
end

function RestockShopService.OnPlayerRemoving(player: Player)
	purchasesByPlayer[player] = nil
	buyLocks[player] = nil
end

function RestockShopService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(purchasesByPlayer)
	table.clear(buyLocks)
end

return table.freeze(RestockShopService)
