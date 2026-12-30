--!strict
-- [DEV 1] Zero-Friction 60-Second Guided FTUE Service (Order = 36)
-- Guides brand-new players through their first dopamine loop in < 60 seconds:
--   STEP 1 (LAUNCH): Golden Space Jump Pad -> Launch into Space!
--   STEP 2 (ESCAPE): 100% PvP-protected run + 1 slow dramatic AI guard (0.78x) + Void-Fall safety -> BRONZE GATE (1,800m)!
--   STEP 3 (HATCH):  3-second first incubator hatch override -> First Pet roaming in Safe Meadow + $150 bonus!
-- Auto-migrates existing players (>=1 pet OR Cash > 150 OR BestAltitude > 0) to FTUECompleted = true!
-- Disconnect-safe: seamlessly resumes at LAUNCH or HATCH if a player rejoins mid-tutorial.

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type FTUEStep = PupupomppuTypes.FTUEStep
type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile

local FTUE_DATASTORE_NAME = "Pupupomppu_FTUE_v1"
local CHECK_INTERVAL_SECONDS = 0.45

local ftueStore: DataStore? = nil
local useMemoryFallback = false
local memoryCompleted: { [number]: boolean } = {}

local globalJanitor = Janitor.new()
local activeStepByPlayer: { [Player]: FTUEStep } = {}
local completionLocks: { [Player]: boolean } = {}

local ftueSyncRemote: RemoteEvent? = nil
local profileSyncRemote: RemoteEvent? = nil
local initialized = false

local function getDataStore(): DataStore?
	if useMemoryFallback then
		return nil
	end
	if ftueStore then
		return ftueStore
	end
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(FTUE_DATASTORE_NAME)
	end)
	if ok and store then
		ftueStore = store
		return store
	end
	if RunService:IsStudio() then
		useMemoryFallback = true
	end
	return nil
end

local function loadCompletedFlag(userId: number): boolean
	if memoryCompleted[userId] == true then
		return true
	end
	local store = getDataStore()
	if not store then
		return false
	end
	local key = "ftue_" .. tostring(userId)
	local ok, val = pcall(function()
		return store:GetAsync(key)
	end)
	if ok and val == true then
		memoryCompleted[userId] = true
		return true
	end
	if not ok and RunService:IsStudio() then
		useMemoryFallback = true
	end
	return false
end

local function saveCompletedFlag(userId: number)
	memoryCompleted[userId] = true
	local store = getDataStore()
	if not store then
		return
	end
	local key = "ftue_" .. tostring(userId)
	for attempt = 1, 3 do
		local ok = pcall(function()
			store:UpdateAsync(key, function()
				return true
			end)
		end)
		if ok then
			return
		end
		if RunService:IsStudio() then
			useMemoryFallback = true
			return
		end
		task.wait(0.4 * attempt)
	end
end

local function getSpaceJumpPadPosition(): Vector3
	for _, inst in CollectionService:GetTagged(Remotes.Tags.BouncePad) do
		local part = if inst:IsA("BasePart")
			then inst
			elseif inst:IsA("Model") then (inst.PrimaryPart or inst:FindFirstChildWhichIsA(
				"BasePart"
			))
			else nil
		if part and part.Parent then
			return part.Position
		end
	end
	return Vector3.new(0, 2, -45)
end

local function getBronzeGatePosition(): Vector3
	for _, portal in CollectionService:GetTagged(Remotes.Tags.ExtractionPortal) do
		if portal:IsA("BasePart") and portal.Parent then
			local tier = portal:GetAttribute("PortalTier")
			if typeof(tier) == "number" and math.floor(tier) == 1 then
				return portal.Position
			end
		end
	end
	return Vector3.new(
		24,
		24,
		GameConfig.WorldCoordinates.DropInStart.Z - GameConfig.GATE_INTERVAL_STUDS
	)
end

local function getPlayerIncubator1Position(player: Player): Vector3
	local plotIdx = PlotAndEconomyService.GetPlotIndex(player)
	local worldFolder = Workspace:FindFirstChild("World")
	local lobby = if worldFolder then worldFolder:FindFirstChild("Lobby") else nil
	if plotIdx and lobby then
		local plotModel = lobby:FindFirstChild("Plot_" .. tostring(plotIdx))
		local inc = if plotModel then plotModel:FindFirstChild("EggIncubator_1", true) else nil
		if inc then
			if inc:IsA("BasePart") then
				return inc.Position
			elseif inc:IsA("Model") then
				return inc:GetPivot().Position
			end
		end
	end
	local spawnCf = PlotAndEconomyService.GetPlotSpawnCFrame(player)
	return if spawnCf then spawnCf.Position else Vector3.new(0, 4, 80)
end

local function hasAnyEggInPlotOrInventory(profile: PupupomppuProfile): boolean
	for _, inc in profile.Incubators do
		if inc.Rarity ~= nil then
			return true
		end
	end
	for _, rarity in EggConfig.Order do
		if (profile.EggInventory[rarity] or 0) > 0 then
			return true
		end
	end
	return false
end

local function clampFTUEIncubatorsTo3Seconds(player: Player, profile: PupupomppuProfile): boolean
	local now = os.time()
	local maxFinish = now + GameConfig.FTUEFirstHatchSeconds
	local changed = false
	for _, inc in profile.Incubators do
		if inc.Rarity ~= nil and inc.FinishesAt > maxFinish then
			inc.FinishesAt = maxFinish
			changed = true
		end
	end
	if changed and profileSyncRemote and player.Parent == Players then
		profileSyncRemote:FireClient(player, profile)
	end
	return changed
end

local function getStepPresentation(player: Player, step: FTUEStep): (string, Vector3?)
	if step == "LAUNCH" then
		return "STEP 1/3: Jump on the Golden Pad to Launch into Space!", getSpaceJumpPadPosition()
	elseif step == "ESCAPE" then
		return "STEP 2/3: Run to the BRONZE GATE with your Egg!", getBronzeGatePosition()
	elseif step == "HATCH" then
		return "STEP 3/3: Place & Hatch your First Pet (3s FAST HATCH)!",
			getPlayerIncubator1Position(player)
	elseif step == "COMPLETED" then
		return "AWESOME! Dance on your Pad to jump higher & steal rarer eggs!", nil
	end
	return "", nil
end

local function syncPlayerStep(player: Player, step: FTUEStep, showCelebrateTip: boolean?)
	activeStepByPlayer[player] = step
	local inTutorial = step == "LAUNCH" or step == "ESCAPE" or step == "HATCH"
	player:SetAttribute("IsInFTUE", inTutorial)
	player:SetAttribute("FTUEStep", step)

	if ftueSyncRemote and player.Parent == Players then
		local title, targetPos = getStepPresentation(player, step)
		ftueSyncRemote:FireClient(player, {
			Step = step,
			Completed = not inTutorial,
			Title = title,
			TargetPosition = targetPos,
			ShowCelebrateTip = showCelebrateTip == true,
		})
	end
end

local function completeFTUE(player: Player, awardBonus: boolean)
	if completionLocks[player] then
		return
	end
	completionLocks[player] = true

	local profile = PlotAndEconomyService.GetProfile(player)
	if profile then
		profile.FTUECompleted = true
	end

	if awardBonus then
		PlotAndEconomyService.AddCash(player, GameConfig.FTUECompletionBonusCash)
	end

	syncPlayerStep(player, "COMPLETED", awardBonus)
	task.spawn(saveCompletedFlag, player.UserId)
	completionLocks[player] = nil
end

local function evaluatePlayerOnJoin(player: Player)
	-- Wait briefly for PlotAndEconomyService to load the player's DataStore profile & assign plot
	local profile: PupupomppuProfile? = nil
	local deadline = os.clock() + 6.0
	while player.Parent == Players and os.clock() < deadline do
		profile = PlotAndEconomyService.GetProfile(player)
		if profile and PlotAndEconomyService.GetPlotIndex(player) ~= nil then
			break
		end
		task.wait(0.2)
	end
	if player.Parent ~= Players then
		return
	end
	if not profile then
		profile = PlotAndEconomyService.GetProfile(player)
	end

	-- Auto-migrate veteran / returning testers cleanly: NEVER trap existing players in FTUE!
	local alreadyDone = loadCompletedFlag(player.UserId)
	if not alreadyDone and profile then
		if
			profile.FTUECompleted == true
			or #profile.Pets >= 1
			or profile.Cash > 150
			or profile.BestAltitude > 0
			or profile.TotalExtractions >= 1
		then
			alreadyDone = true
		end
	end

	if alreadyDone then
		if profile then
			profile.FTUECompleted = true
		end
		syncPlayerStep(player, "NONE", false)
		return
	end

	-- Disconnect-safe resume: if player already extracted an egg before disconnecting, resume at Step 3!
	if profile and hasAnyEggInPlotOrInventory(profile) then
		clampFTUEIncubatorsTo3Seconds(player, profile)
		syncPlayerStep(player, "HATCH", false)
	else
		syncPlayerStep(player, "LAUNCH", false)
	end
end

local function stepMonitor()
	for player, step in activeStepByPlayer do
		if player.Parent ~= Players then
			continue
		end
		if step ~= "LAUNCH" and step ~= "ESCAPE" and step ~= "HATCH" then
			continue
		end

		local profile = PlotAndEconomyService.GetProfile(player)
		if not profile then
			continue
		end

		-- First pet hatched -> finish FTUE with +$150 bonus & celebration!
		if #profile.Pets >= 1 then
			completeFTUE(player, true)
			continue
		end

		if step == "HATCH" then
			clampFTUEIncubatorsTo3Seconds(player, profile)
		elseif step == "ESCAPE" then
			-- Soft-lock guard: if player returned home without carried egg and has none waiting, reset to LAUNCH
			local hasCarried = player:GetAttribute("CarriedEggRarity") ~= nil
			local inRun = player:GetAttribute("InRunZone") == true
			if not hasCarried and not inRun then
				if hasAnyEggInPlotOrInventory(profile) then
					clampFTUEIncubatorsTo3Seconds(player, profile)
					syncPlayerStep(player, "HATCH", false)
				else
					syncPlayerStep(player, "LAUNCH", false)
				end
			end
		end
	end
end

local FTUEService = {
	Order = 36,
}

function FTUEService.IsInFTUE(player: Player): boolean
	local step = activeStepByPlayer[player]
	return step == "LAUNCH" or step == "ESCAPE" or step == "HATCH"
end

-- Called by BounceAndEggService when the player grabs their egg from Space Jump
function FTUEService.OnEggClaimed(player: Player, _rarity: string)
	if activeStepByPlayer[player] == "LAUNCH" then
		syncPlayerStep(player, "ESCAPE", false)
	end
end

-- Called by ExtractionService when the player extracts at Bronze Gate (or any gate)
function FTUEService.OnHeistExtracted(player: Player, _rarity: string)
	local step = activeStepByPlayer[player]
	if step == "LAUNCH" or step == "ESCAPE" then
		local profile = PlotAndEconomyService.GetProfile(player)
		if profile then
			clampFTUEIncubatorsTo3Seconds(player, profile)
		end
		syncPlayerStep(player, "HATCH", false)
	end
end

function FTUEService.Init()
	if initialized then
		return
	end
	initialized = true
	ftueSyncRemote = Remotes.GetEvent(Remotes.EventNames.FTUEStateSync)
	profileSyncRemote = Remotes.GetEvent(Remotes.EventNames.ProfileSync)
end

function FTUEService.Start()
	local accum = 0
	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum < CHECK_INTERVAL_SECONDS then
			return
		end
		accum = 0
		stepMonitor()
	end))
end

function FTUEService.OnPlayerAdded(player: Player)
	task.spawn(evaluatePlayerOnJoin, player)
end

function FTUEService.OnPlayerRemoving(player: Player)
	activeStepByPlayer[player] = nil
	completionLocks[player] = nil
end

function FTUEService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(activeStepByPlayer)
	table.clear(completionLocks)
end

return table.freeze(FTUEService)
