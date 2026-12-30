--!strict
-- M15-02: Player Level 1-100 (Order = 16). Turns GameEventBus events into XP on the saved profile.
-- The client never sends XP. Other services read levels through GetLevel and GetLevelJumpBonus.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlayerLevelConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("PlayerLevelConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local GameEventBus = require(script.Parent:WaitForChild("GameEventBus") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

local LEVEL_UP_COLOR = Color3.fromRGB(255, 212, 54)

local globalJanitor = Janitor.new()
local lastPaidAt: { [Player]: { [string]: number } } = {}
local noticeRemote: RemoteEvent? = nil

-- HotStreakService arrives with M15-03; without it every run pays the base XP
local function getStreakXPMultiplier(player: Player): number
	local mod = script.Parent:FindFirstChild("HotStreakService")
	if not mod or not mod:IsA("ModuleScript") then
		return 1
	end
	local ok, mults = pcall(function()
		return (require :: any)(mod).GetStreakMultipliers(player)
	end)
	local xpMult = if ok and typeof(mults) == "table" then mults.XpMult else nil
	return if typeof(xpMult) == "number" then math.clamp(xpMult, 1, 2) else 1
end

local function getMasteryXpMult(player: Player, getterName: string, fieldName: string): number
	local mod = script.Parent:FindFirstChild("MasteryService")
	if not mod or not mod:IsA("ModuleScript") then
		return 1
	end
	local ok, bonuses = pcall(function()
		return (require :: any)(mod)[getterName](player)
	end)
	local val = if ok and typeof(bonuses) == "table" then bonuses[fieldName] else nil
	return if typeof(val) == "number" then math.clamp(val, 1, 2) else 1
end

local PlayerLevelService = {
	Order = 16,
}

function PlayerLevelService.GetLevel(player: Player): number
	local profile = PlotAndEconomyService.GetProfile(player)
	return if profile then profile.PlayerLevel or 1 else 1
end

function PlayerLevelService.GetLevelJumpBonus(player: Player): PlayerLevelConfig.LevelJumpBonus
	return PlayerLevelConfig.GetJumpBonus(PlayerLevelService.GetLevel(player))
end

-- Server-only. Returns true when the XP was added.
function PlayerLevelService.AddXP(player: Player, amount: number): boolean
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile or amount ~= amount or amount <= 0 or amount == math.huge then
		return false
	end
	local oldLevel = profile.PlayerLevel or 1
	if oldLevel >= PlayerLevelConfig.MaxLevel then
		return false
	end
	local newLevel, newXP =
		PlayerLevelConfig.ApplyXP(oldLevel, profile.PlayerXP or 0, math.floor(amount + 0.5))
	profile.PlayerLevel = newLevel
	profile.PlayerXP = newXP

	if newLevel == oldLevel then
		PlotAndEconomyService.SyncLevelProgress(player)
		return true
	end

	PlotAndEconomyService.SyncProfileNow(player)
	local bonus = PlayerLevelConfig.GetJumpBonus(newLevel)
	GameEventBus.Fire("PlayerLevelUp", player, newLevel, bonus.JumpPowerMultiplier)
	if noticeRemote and player.Parent == Players then
		noticeRemote:FireClient(player, {
			Kind = "LevelUp",
			Level = newLevel,
			Message = string.format("LEVEL %d! Your Space Jump goes higher!", newLevel),
			AccentColor = LEVEL_UP_COLOR,
		})
	end
	return true
end

local function award(player: any, source: PlayerLevelConfig.XPSource, multiplier: number)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return
	end
	local cooldown = PlayerLevelConfig.XPCooldownSeconds[source]
	if cooldown then
		-- Both steal kinds share one cooldown
		local key = if source == "ClutchSteal" then "EggStolen" else source
		local paid = lastPaidAt[player]
		if not paid then
			paid = {}
			lastPaidAt[player] = paid
		end
		local now = os.clock()
		if now - (paid[key] or -math.huge) < cooldown then
			return
		end
		paid[key] = now
	end
	PlayerLevelService.AddXP(player, PlayerLevelConfig.XPRewards[source] * multiplier)
end

function PlayerLevelService.Init()
	noticeRemote = Remotes.GetEvent(Remotes.EventNames.ProgressionNotice)
end

function PlayerLevelService.Start()
	local function on(topic: string, handler: (...any) -> ())
		globalJanitor:Add(GameEventBus.Connect(topic, handler))
	end
	on("HeistExtracted", function(player: any, _rarity: any, gateTier: any)
		local tier = if typeof(gateTier) == "number" then math.clamp(gateTier, 1, 5) else 1
		local masteryMult = if typeof(player) == "Instance" and player:IsA("Player")
			then getMasteryXpMult(player, "GetEscapeArtistBonuses", "ExtractionXpMult")
			else 1
		award(player, "HeistExtracted", tier * getStreakXPMultiplier(player) * masteryMult)
	end)
	on("EggStolen", function(thief: any, _victim: any, _rarity: any, _dist: any, isClutch: any)
		local pvpMult = if typeof(thief) == "Instance" and thief:IsA("Player")
			then getMasteryXpMult(thief, "GetEggThiefBonuses", "PvpXpMult")
			else 1
		award(thief, if isClutch == true then "ClutchSteal" else "EggStolen", pvpMult)
	end)
	on("PetHatched", function(player: any)
		award(player, "PetHatched", 1)
	end)
	on("DailyQuestClaimed", function(player: any)
		award(player, "DailyQuest", 1)
	end)
	-- The next two topics are fired by M15-03
	on("DanceOverdriveHit", function(player: any)
		local padMult = if typeof(player) == "Instance" and player:IsA("Player")
			then PlayerLevelConfig.GetDanceXPMultiplier(
				PlotAndEconomyService.GetDancePadLevel(player)
			)
			else 1
		award(player, "DanceOverdrive", padMult)
	end)
	on("KapustochkaCollected", function(player: any, isGolden: any)
		award(player, if isGolden == true then "GoldenKapustochka" else "Kapustochka", 1)
	end)
end

function PlayerLevelService.OnPlayerRemoving(player: Player)
	lastPaidAt[player] = nil
end

function PlayerLevelService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(lastPaidAt)
end

return table.freeze(PlayerLevelService)
