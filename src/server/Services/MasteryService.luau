--!strict
-- M15-02: 4 F2P Mastery Trees Service (Order = 18).
-- Listens to GameEventBus events (0% P2W) and exposes pure bonus getters for DEV 1, DEV 2 & DEV 3.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local MasteryConfig = require(ConfigFolder:WaitForChild("MasteryConfig") :: ModuleScript)
local PlayerLevelConfig = require(ConfigFolder:WaitForChild("PlayerLevelConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local GameEventBus = require(script.Parent:WaitForChild("GameEventBus") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type MasteryId = MasteryConfig.MasteryId
type MasteryProgress = PupupomppuTypes.MasteryProgress

local SNAPSHOT_COOLDOWN = 0.5
local EVENT_COOLDOWNS: { [string]: number } = {
	PerfectLaunch = 1.0,
	DanceOverdriveHit = 1.0,
	EggStolen = 10.0,
	BountyClaimed = 5.0,
}

local globalJanitor = Janitor.new()
local lastEventAt: { [Player]: { [string]: number } } = {}
local lastSnapshotAt: { [Player]: number } = {}

local noticeRemote: RemoteEvent? = nil
local requestSnapshotRemote: RemoteEvent? = nil
local snapshotSyncRemote: RemoteEvent? = nil

local function ensureMasteryEntry(
	profile: PupupomppuTypes.PupupomppuProfile,
	treeId: MasteryId
): MasteryProgress
	if not profile.Masteries then
		profile.Masteries = {}
	end
	local map = profile.Masteries :: { [string]: MasteryProgress }
	local entry = map[treeId]
	if not entry then
		entry = { Level = 1, XP = 0 }
		map[treeId] = entry
	end
	return entry
end

local function isEventCooledDown(player: Player, key: string): boolean
	local cd = EVENT_COOLDOWNS[key]
	if not cd then
		return true
	end
	local map = lastEventAt[player]
	if not map then
		map = {}
		lastEventAt[player] = map
	end
	local now = os.clock()
	if now - (map[key] or -math.huge) < cd then
		return false
	end
	map[key] = now
	return true
end

local MasteryService = {
	Order = 18,
}

function MasteryService.GetLevel(player: Player, treeId: MasteryId): number
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile or not profile.Masteries then
		return 1
	end
	local entry = profile.Masteries[treeId]
	return if entry then math.clamp(math.floor(entry.Level), 1, MasteryConfig.MaxLevel) else 1
end

function MasteryService.GetSkyJumperBonuses(player: Player): MasteryConfig.SkyJumperBonuses
	return MasteryConfig.GetSkyJumperBonuses(MasteryService.GetLevel(player, "SkyJumper"))
end

function MasteryService.GetEscapeArtistBonuses(player: Player): MasteryConfig.EscapeArtistBonuses
	return MasteryConfig.GetEscapeArtistBonuses(MasteryService.GetLevel(player, "EscapeArtist"))
end

function MasteryService.GetEggThiefBonuses(player: Player): MasteryConfig.EggThiefBonuses
	return MasteryConfig.GetEggThiefBonuses(MasteryService.GetLevel(player, "EggThief"))
end

function MasteryService.GetBreederBonuses(player: Player): MasteryConfig.BreederBonuses
	return MasteryConfig.GetBreederBonuses(MasteryService.GetLevel(player, "MasterBreeder"))
end

-- The movement engine runs on the client and reads the flow time from this attribute.
local function syncFlowDuration(player: Player)
	local bonuses = MasteryService.GetEscapeArtistBonuses(player)
	player:SetAttribute("FlowDurationSeconds", bonuses.FlowDurationSeconds)
end

function MasteryService.GetSnapshot(player: Player): { [string]: any }?
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return nil
	end
	local playerLv = profile.PlayerLevel or 1
	local masteriesOut: { [string]: any } = {}
	for _, treeId in MasteryConfig.Order do
		local entry = ensureMasteryEntry(profile, treeId)
		masteriesOut[treeId] = {
			Level = entry.Level,
			XP = entry.XP,
			XPToNext = MasteryConfig.GetXPToNext(entry.Level),
			MaxLevel = MasteryConfig.MaxLevel,
		}
	end
	return {
		PlayerLevel = playerLv,
		PlayerXP = profile.PlayerXP or 0,
		PlayerXPToNext = PlayerLevelConfig.GetXPToNext(playerLv),
		MaxPlayerLevel = PlayerLevelConfig.MaxLevel,
		UnlockedIncubators = profile.UnlockedIncubators or 3,
		KapustochkaNormal = profile.KapustochkaNormal or 0,
		KapustochkaGolden = profile.KapustochkaGolden or 0,
		ActiveBuddyPetId = profile.ActiveBuddyPetId,
		Masteries = masteriesOut,
	}
end

local function pushSnapshot(player: Player)
	if not snapshotSyncRemote or player.Parent ~= Players then
		return
	end
	local snap = MasteryService.GetSnapshot(player)
	if snap then
		snapshotSyncRemote:FireClient(player, snap)
	end
end

function MasteryService.AddXP(player: Player, treeId: MasteryId, amount: number): boolean
	if not MasteryConfig.IsValidId(treeId) then
		return false
	end
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile or amount ~= amount or amount <= 0 or amount == math.huge then
		return false
	end
	local entry = ensureMasteryEntry(profile, treeId)
	local oldLv = entry.Level
	if oldLv >= MasteryConfig.MaxLevel then
		return false
	end

	local newLv, newXP = MasteryConfig.ApplyXP(oldLv, entry.XP, math.floor(amount + 0.5))
	entry.Level = newLv
	entry.XP = newXP

	if newLv == oldLv then
		PlotAndEconomyService.SyncLevelProgress(player)
		pushSnapshot(player)
		return true
	end

	local unlockedMilestoneText: string? = nil
	local treeDef = MasteryConfig.GetById(treeId)
	if treeDef then
		for _, m in treeDef.Milestones do
			if oldLv < m.Level and newLv >= m.Level then
				unlockedMilestoneText = string.format("%s: %s", m.Title, m.Description)
			end
		end
	end

	if treeId == "EscapeArtist" then
		syncFlowDuration(player)
	end
	PlotAndEconomyService.SyncProfileNow(player)
	pushSnapshot(player)
	GameEventBus.Fire("MasteryLevelUp", player, treeId, newLv)

	if noticeRemote and player.Parent == Players and treeDef then
		local msg = if unlockedMilestoneText
			then string.format(
				"%s Lv %d! UNLOCKED %s",
				treeDef.DisplayName,
				newLv,
				unlockedMilestoneText
			)
			else string.format("%s Mastery reached Lv %d!", treeDef.DisplayName, newLv)
		noticeRemote:FireClient(player, {
			Kind = "MasteryLevelUp",
			MasteryId = treeId,
			Level = newLv,
			Message = msg,
			AccentColor = treeDef.AccentColor,
		})
	end
	return true
end

local function isPlayer(val: any): boolean
	return typeof(val) == "Instance" and val:IsA("Player")
end

function MasteryService.Init()
	noticeRemote = Remotes.GetEvent(Remotes.EventNames.ProgressionNotice)
	requestSnapshotRemote = Remotes.GetEvent(Remotes.EventNames.RequestProgressionSnapshot)
	snapshotSyncRemote = Remotes.GetEvent(Remotes.EventNames.ProgressionSnapshotSync)

	if requestSnapshotRemote then
		globalJanitor:Add(requestSnapshotRemote.OnServerEvent:Connect(function(player: Player)
			local now = os.clock()
			if now - (lastSnapshotAt[player] or -math.huge) < SNAPSHOT_COOLDOWN then
				return
			end
			lastSnapshotAt[player] = now
			pushSnapshot(player)
		end))
	end
end

function MasteryService.Start()
	local function on(topic: string, handler: (...any) -> ())
		globalJanitor:Add(GameEventBus.Connect(topic, handler))
	end

	on("PerfectLaunch", function(player: any)
		if isPlayer(player) and isEventCooledDown(player, "PerfectLaunch") then
			MasteryService.AddXP(player, "SkyJumper", MasteryConfig.XPRewards.PerfectLaunch)
		end
	end)

	on("DanceOverdriveHit", function(player: any)
		if isPlayer(player) and isEventCooledDown(player, "DanceOverdriveHit") then
			MasteryService.AddXP(player, "SkyJumper", MasteryConfig.XPRewards.DanceOverdriveHit)
		end
	end)

	on("HeistExtracted", function(player: any, _rarity: any, gateTier: any)
		if isPlayer(player) then
			local tier = if typeof(gateTier) == "number" then math.clamp(gateTier, 1, 5) else 1
			MasteryService.AddXP(
				player,
				"EscapeArtist",
				MasteryConfig.XPRewards.HeistExtractedPerTier * tier
			)
		end
	end)

	on("EggStolen", function(thief: any, _victim: any, _rarity: any, _dist: any, isClutch: any)
		if isPlayer(thief) and isEventCooledDown(thief, "EggStolen") then
			local xp = if isClutch == true
				then MasteryConfig.XPRewards.ClutchSteal
				else MasteryConfig.XPRewards.EggStolen
			MasteryService.AddXP(thief, "EggThief", xp)
		end
	end)

	on("BountyClaimed", function(killer: any)
		if isPlayer(killer) and isEventCooledDown(killer, "BountyClaimed") then
			MasteryService.AddXP(killer, "EggThief", MasteryConfig.XPRewards.BountyClaimed)
		end
	end)

	on("PetHatched", function(player: any)
		if isPlayer(player) then
			MasteryService.AddXP(player, "MasterBreeder", MasteryConfig.XPRewards.PetHatched)
		end
	end)

	on("OverclockResolved", function(player: any, _kind: any, success: any)
		if isPlayer(player) then
			local xp = if success == true
				then MasteryConfig.XPRewards.OverclockSuccess
				else MasteryConfig.XPRewards.OverclockFail
			MasteryService.AddXP(player, "MasterBreeder", xp)
		end
	end)
end

-- PlotAndEconomyService (Order 15) has loaded the profile by now
function MasteryService.OnPlayerAdded(player: Player)
	syncFlowDuration(player)
end

function MasteryService.OnPlayerRemoving(player: Player)
	lastEventAt[player] = nil
	lastSnapshotAt[player] = nil
end

function MasteryService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(lastEventAt)
	table.clear(lastSnapshotAt)
end

return table.freeze(MasteryService)
