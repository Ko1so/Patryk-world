--!strict
-- [DEV 3] Friend Boost and the public-server rule (Order = 18.2).
--   * +10% Cash and +10% Luck per friend in this server, up to +50%.
--   * Workspace.PublicServerBonusesUnlocked is true only on public servers with 4+ players. The PvP
--     Luck bonus and the Mythic Gate 5x read it.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local GamepassService = require(script.Parent:WaitForChild("GamepassService") :: ModuleScript)

local PERCENT_PER_FRIEND = 10
local MAX_PERCENT = 50
local MIN_PUBLIC_PLAYERS = 4
local MAX_ATTEMPTS = 3

local boostPercent: { [Player]: number } = {}
local friendPairs: { [string]: boolean } = {}

local FriendBoostService = {
	Order = 18.2,
}

local function pairKey(a: Player, b: Player): string
	return string.format("%d_%d", math.min(a.UserId, b.UserId), math.max(a.UserId, b.UserId))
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
	Workspace:SetAttribute(
		"PublicServerBonusesUnlocked",
		game.PrivateServerId == "" and #present >= MIN_PUBLIC_PLAYERS
	)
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
		return bonus, bonus
	end)
end

function FriendBoostService.Start()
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

return table.freeze(FriendBoostService)
