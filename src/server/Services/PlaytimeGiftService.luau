--!strict
-- M11-07a: 12-Step Free Session Playtime Gifts Service (Order = 19).
-- Boosts session length & Roblox Engagement Payouts by rewarding players at 1..90 minutes
-- with Cash, Jump Power, Bonus Wheel Spins, and Festive / Brainrot / Creator Eggs!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity

type GiftStep = {
	Index: number,
	Minutes: number,
	Label: string,
	Kind: "Cash" | "JumpPower" | "Egg" | "Heat",
	Amount: number,
	EggRarity: EggRarity?,
}

local GIFTS: { GiftStep } = table.freeze({
	table.freeze({ Index = 1, Minutes = 1, Label = "$250 Cash", Kind = "Cash", Amount = 250 }),
	table.freeze({
		Index = 2,
		Minutes = 3,
		Label = "+40 Jump Power",
		Kind = "JumpPower",
		Amount = 40,
	}),
	table.freeze({
		Index = 3,
		Minutes = 5,
		Label = "1x Cloud Egg",
		Kind = "Egg",
		Amount = 1,
		EggRarity = "Common",
	}),
	table.freeze({ Index = 4, Minutes = 8, Label = "$750 Cash", Kind = "Cash", Amount = 750 }),
	table.freeze({ Index = 5, Minutes = 12, Label = "10m 2x Heat", Kind = "Heat", Amount = 600 }),
	table.freeze({
		Index = 6,
		Minutes = 18,
		Label = "1x Emerald Egg",
		Kind = "Egg",
		Amount = 1,
		EggRarity = "Rare",
	}),
	table.freeze({
		Index = 7,
		Minutes = 25,
		Label = "+200 Jump Power",
		Kind = "JumpPower",
		Amount = 200,
	}),
	table.freeze({
		Index = 8,
		Minutes = 35,
		Label = "1x Christmas Egg!",
		Kind = "Egg",
		Amount = 1,
		EggRarity = "Festive",
	}),
	table.freeze({ Index = 9, Minutes = 45, Label = "$3,500 Cash", Kind = "Cash", Amount = 3500 }),
	table.freeze({
		Index = 10,
		Minutes = 60,
		Label = "1x Brainrot Egg!",
		Kind = "Egg",
		Amount = 1,
		EggRarity = "Brainrot",
	}),
	table.freeze({
		Index = 11,
		Minutes = 75,
		Label = "$12,000 Cash",
		Kind = "Cash",
		Amount = 12000,
	}),
	table.freeze({
		Index = 12,
		Minutes = 90,
		Label = "1x Creator Egg!",
		Kind = "Egg",
		Amount = 1,
		EggRarity = "Creator",
	}),
})

local globalJanitor = Janitor.new()
local joinedAt: { [Player]: number } = {}
local claimedSteps: { [Player]: { [number]: boolean } } = {}
local claimCooldowns: { [Player]: number } = {}

local giftsSyncRemote: RemoteEvent? = nil
local noticeRemote: RemoteEvent? = nil

local function syncPlayer(player: Player)
	if not giftsSyncRemote or player.Parent ~= Players then
		return
	end
	local start = joinedAt[player] or os.clock()
	local elapsedSec = math.max(0, math.floor(os.clock() - start))
	local claimed = claimedSteps[player] or {}
	local items = table.create(#GIFTS)
	local readyCount = 0

	for i, g in GIFTS do
		local reqSec = g.Minutes * 60
		local isClaimed = claimed[g.Index] == true
		local isReady = (not isClaimed) and elapsedSec >= reqSec
		if isReady then
			readyCount += 1
		end
		items[i] = {
			Index = g.Index,
			Minutes = g.Minutes,
			Label = g.Label,
			Kind = g.Kind,
			EggRarity = g.EggRarity,
			Claimed = isClaimed,
			Ready = isReady,
			RemainingSec = math.max(0, reqSec - elapsedSec),
		}
	end

	giftsSyncRemote:FireClient(player, {
		ElapsedSeconds = elapsedSec,
		ReadyCount = readyCount,
		Items = items,
	})
end

local function handleClaim(player: Player, rawIdx: unknown)
	if typeof(rawIdx) ~= "number" or rawIdx ~= rawIdx then
		return
	end
	local now = os.clock()
	if (now - (claimCooldowns[player] or 0)) < 0.3 then
		return
	end
	claimCooldowns[player] = now

	local idx = math.floor(rawIdx)
	local gift = GIFTS[idx]
	if not gift then
		return
	end
	local claimed = claimedSteps[player]
	local start = joinedAt[player]
	if not claimed or not start or claimed[idx] == true then
		return
	end
	if (now - start) < (gift.Minutes * 60) then
		return
	end

	claimed[idx] = true
	if gift.Kind == "Cash" then
		PlotAndEconomyService.AddCash(player, gift.Amount)
	elseif gift.Kind == "JumpPower" then
		PlotAndEconomyService.AddJumpPower(player, gift.Amount)
	elseif gift.Kind == "Heat" then
		PlotAndEconomyService.ActivateHeatMultiplier(player, gift.Amount)
	elseif gift.Kind == "Egg" and gift.EggRarity then
		PlotAndEconomyService.AddEggToInventory(player, gift.EggRarity, gift.Amount)
	end

	if noticeRemote then
		noticeRemote:FireClient(player, {
			Message = string.format("PLAYTIME GIFT #%d CLAIMED: %s!", idx, gift.Label),
			AccentColor = Color3.fromRGB(82, 248, 128),
		})
	end
	syncPlayer(player)
end

local PlaytimeGiftService = {
	Order = 19,
}

function PlaytimeGiftService.Init()
	giftsSyncRemote = Remotes.GetEvent(Remotes.EventNames.PlaytimeGiftsSync)
	noticeRemote = Remotes.GetEvent(Remotes.EventNames.DevProductNotice)

	local claimRemote = Remotes.GetEvent(Remotes.EventNames.RequestClaimPlaytimeGift)
	globalJanitor:Add(claimRemote.OnServerEvent:Connect(handleClaim))
end

function PlaytimeGiftService.Start()
	local accum = 0
	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum < 5.0 then
			return
		end
		accum = 0
		for _, player in Players:GetPlayers() do
			syncPlayer(player)
		end
	end))
end

function PlaytimeGiftService.OnPlayerAdded(player: Player)
	joinedAt[player] = os.clock()
	claimedSteps[player] = {}
	task.defer(syncPlayer, player)
end

function PlaytimeGiftService.OnPlayerRemoving(player: Player)
	joinedAt[player] = nil
	claimedSteps[player] = nil
	claimCooldowns[player] = nil
end

function PlaytimeGiftService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(joinedAt)
	table.clear(claimedSteps)
	table.clear(claimCooldowns)
end

return table.freeze(PlaytimeGiftService)
