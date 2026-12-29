--!strict
-- [DEV 3] Friend Boost and the public-server rule (Order = 18.2).
--   * +10% Cash and +10% Luck per friend in this server, up to +50%.
--   * Workspace.PublicServerBonusesUnlocked is true only on public servers with 4+ players. It turns
--     on +100% Luck for every Sky Heist and the Mythic End Gate's own 5x Prismatic tier. While it is
--     false that gate pays the tier below, through the same attributes ExtractionService and the run
--     HUD already read.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local GamepassService = require(script.Parent:WaitForChild("GamepassService") :: ModuleScript)

local PERCENT_PER_FRIEND = 10
local MAX_PERCENT = 50
local MIN_PUBLIC_PLAYERS = 4
local MAX_ATTEMPTS = 3
local PUBLIC_SERVER_LUCK_BONUS = 1.0

local globalJanitor = Janitor.new()
local publicBonusesUnlocked = false

local boostPercent: { [Player]: number } = {}
local friendPairs: { [string]: boolean } = {}

local FriendBoostService = {
	Order = 18.2,
}

local function pairKey(a: Player, b: Player): string
	return string.format("%d_%d", math.min(a.UserId, b.UserId), math.max(a.UserId, b.UserId))
end

local function applyMythicGateRule(portal: Instance)
	local tiers = GameConfig.ExtractionPortalTiers
	if portal:GetAttribute("PortalTier") ~= #tiers then
		return
	end
	local source = tiers[if publicBonusesUnlocked then #tiers else #tiers - 1]
	portal:SetAttribute("QualityMultiplier", source.QualityMultiplier)
	portal:SetAttribute("TierPrefix", source.TierPrefix)
end

local function refreshAll()
	local present = Players:GetPlayers()
	for _, player in present do
		local count = 0
		for _, other in present do
			if other ~= player and friendPairs[pairKey(player, other)] then
				count += 1
			end
		end
		local percent = math.min(MAX_PERCENT, count * PERCENT_PER_FRIEND)
		boostPercent[player] = percent
		player:SetAttribute("FriendBoostCount", count)
		player:SetAttribute("FriendBoostPercent", percent)
	end
	Workspace:SetAttribute("IsPrivateServer", game.PrivateServerId ~= "")
	publicBonusesUnlocked = game.PrivateServerId == "" and #present >= MIN_PUBLIC_PLAYERS
	Workspace:SetAttribute("PublicServerBonusesUnlocked", publicBonusesUnlocked)
	for _, portal in CollectionService:GetTagged(Remotes.Tags.ExtractionPortal) do
		applyMythicGateRule(portal)
	end
end

local function resolveFriendship(player: Player, other: Player)
	for attempt = 1, MAX_ATTEMPTS do
		local ok, isFriend = pcall(function()
			return player:IsFriendsWithAsync(other.UserId)
		end)
		if player.Parent ~= Players or other.Parent ~= Players then
			return
		end
		if ok then
			if isFriend then
				friendPairs[pairKey(player, other)] = true
				refreshAll()
			end
			return
		end
		task.wait(2 ^ attempt)
	end
end

function FriendBoostService.Init()
	GamepassService.RegisterBonusProvider(function(player: Player): (number, number)
		local bonus = (boostPercent[player] or 0) / 100
		return bonus, bonus + (if publicBonusesUnlocked then PUBLIC_SERVER_LUCK_BONUS else 0)
	end)
end

function FriendBoostService.Start()
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal(Remotes.Tags.ExtractionPortal)
			:Connect(applyMythicGateRule)
	)
	refreshAll()
end

function FriendBoostService.OnPlayerAdded(player: Player)
	refreshAll()
	for _, other in Players:GetPlayers() do
		if other ~= player then
			task.spawn(resolveFriendship, player, other)
		end
	end
end

function FriendBoostService.OnPlayerRemoving(player: Player)
	boostPercent[player] = nil
	for _, other in Players:GetPlayers() do
		friendPairs[pairKey(player, other)] = nil
	end
	-- The leaving player is still listed while PlayerRemoving runs.
	task.defer(refreshAll)
end

function FriendBoostService.OnShutdown()
	globalJanitor:Cleanup()
end

return table.freeze(FriendBoostService)
