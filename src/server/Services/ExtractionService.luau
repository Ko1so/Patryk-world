--!strict
-- Lane A/C ExtractionService — Push-Your-Luck Tiered Portal Extraction!
-- Monitors all Extraction Portals spaced along the 3,200-stud straight Escape Highway:
--   - Higher-tier portals (Bronze 1x -> Silver 1.5x -> Gold +1 Rarity 2.25x ->
--     Diamond +1 Rarity 3.5x -> Mythic +2 Rarity 5.0x) reward braver carriers with
--     upgraded Egg Rarity AND significantly stronger, prefixed Pets upon hatching!
--   - Zero-Trust server validation: reads tier/multiplier/distance directly from the
--     server-owned PortalTrigger part and checks AntiCheatService against THAT portal's distance.
--   - Enforces 0.5s NoCampZone anti-camp relocation (3.0s non-carrier dwell -> pushed back).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity

type PendingPetUpgrade = {
	QualityMultiplier: number,
	TierPrefix: string,
	PortalLabel: string,
}

local PORTAL_PROXIMITY_MAX_STUDS = 28
local EXTRACTION_DEBOUNCE_SECONDS = 1.5

local globalJanitor = Janitor.new()
local portalJanitors: { [Instance]: Janitor.Janitor } = {}
local portalParts: { BasePart } = {}
local noCampZones: { BasePart } = {}

local extractionLocks: { [Player]: boolean } = {}
local lastExtractionAt: { [Player]: number } = {}
local noCampDwellSeconds: { [Player]: number } = {}

-- Tracks tier-upgraded eggs waiting to hatch so hatched pets automatically receive
-- the portal's QualityMultiplier & TierPrefix (without conflicting with PlotAndEconomyService!).
local pendingPetUpgrades: { [Player]: { PendingPetUpgrade } } = {}
local lastObservedPetCount: { [Player]: number } = {}

local celebrationRemote: RemoteEvent? = nil
local noCampRelocateRemote: RemoteEvent? = nil
local heistAlertRemote: RemoteEvent? = nil
local profileSyncRemote: RemoteEvent? = nil

local function getOptionalService(name: string): { [string]: any }?
	local inst = script.Parent:FindFirstChild(name)
	if inst and inst:IsA("ModuleScript") then
		local ok, mod = pcall(require, inst)
		if ok and typeof(mod) == "table" then
			return mod :: { [string]: any }
		end
	end
	return nil
end

local function getCharacterRoot(player: Player): BasePart?
	local char = player.Character
	if not char then
		return nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function getCarriedEggRarity(player: Player): EggRarity?
	local bounceSvc = getOptionalService("BounceAndEggService")
	if bounceSvc and typeof(bounceSvc.GetCarriedEgg) == "function" then
		local state = bounceSvc.GetCarriedEgg(player)
		if typeof(state) == "table" and EggConfig.IsValidRarity(state.Rarity) then
			return state.Rarity :: EggRarity
		end
	end
	local attr = player:GetAttribute("CarriedEggRarity")
	if EggConfig.IsValidRarity(attr) then
		return attr :: EggRarity
	end
	return nil
end

local function upgradeEggRarity(baseRarity: EggRarity, boostSteps: number): EggRarity
	if boostSteps <= 0 then
		return baseRarity
	end
	local order = EggConfig.Order
	local currentIdx = 1
	for idx, r in order do
		if r == baseRarity then
			currentIdx = idx
			break
		end
	end
	local targetIdx = math.min(#order, currentIdx + boostSteps)
	return order[targetIdx]
end

local function getNoCampRelocateCFrame(portalZ: number): CFrame
	-- Push camping chasers 220 studs back along the highway (or Sector 3 fallback)
	local targetZ = math.min(-260, portalZ + 220)
	local worldFolder = workspace:FindFirstChild("World")
	local waypoints = if worldFolder then worldFolder:FindFirstChild("TrackWaypoints") else nil
	if waypoints then
		local bestPart: BasePart? = nil
		local bestDiff = math.huge
		for _, child in waypoints:GetChildren() do
			if child:IsA("BasePart") then
				local diff = math.abs(child.Position.Z - targetZ)
				if diff < bestDiff then
					bestDiff = diff
					bestPart = child
				end
			end
		end
		if bestPart then
			return bestPart.CFrame + Vector3.new(0, 4, 0)
		end
	end
	return GameConfig.WorldCoordinates.Sector3FallbackCFrame
end

local function isPointInsidePart(part: BasePart, worldPos: Vector3, pad: number?): boolean
	local rel = part.CFrame:PointToObjectSpace(worldPos)
	local half = part.Size * 0.5
	local extra = pad or 0
	return math.abs(rel.X) <= (half.X + extra)
		and math.abs(rel.Y) <= (half.Y + extra)
		and math.abs(rel.Z) <= (half.Z + extra)
end

-- Applies queued Portal Quality upgrades whenever a player's egg hatches into profile.Pets
local function stepPetUpgradeWatcher()
	for _, player in Players:GetPlayers() do
		local profile = PlotAndEconomyService.GetProfile(player)
		if not profile then
			continue
		end
		local petCount = #profile.Pets
		local prevCount = lastObservedPetCount[player]
		if prevCount == nil then
			lastObservedPetCount[player] = petCount
			continue
		end

		if petCount > prevCount then
			local queue = pendingPetUpgrades[player]
			for idx = prevCount + 1, petCount do
				local pet = profile.Pets[idx]
				if pet and queue and #queue > 0 then
					local upgrade = table.remove(queue, 1) :: PendingPetUpgrade
					if upgrade.QualityMultiplier > 1.0 then
						pet.CashPerSec = math.max(
							pet.CashPerSec + 1,
							math.round(pet.CashPerSec * upgrade.QualityMultiplier)
						)
					end
					if
						#upgrade.TierPrefix > 0
						and string.sub(pet.Name, 1, #upgrade.TierPrefix) ~= upgrade.TierPrefix
					then
						pet.Name = upgrade.TierPrefix .. pet.Name
					end
				end
			end
			if profileSyncRemote then
				profileSyncRemote:FireClient(player, profile)
			end
		end

		lastObservedPetCount[player] = petCount
	end
end

local ExtractionService = {
	Order = 32,
}

function ExtractionService.TryExtract(player: Player, portalPart: BasePart): boolean
	if extractionLocks[player] then
		return false
	end
	local now = os.clock()
	if (now - (lastExtractionAt[player] or 0)) < EXTRACTION_DEBOUNCE_SECONDS then
		return false
	end

	local root = getCharacterRoot(player)
	if not root then
		return false
	end

	if (root.Position - portalPart.Position).Magnitude > PORTAL_PROXIMITY_MAX_STUDS then
		return false
	end

	local baseRarity = getCarriedEggRarity(player)
	if not baseRarity then
		return false
	end

	extractionLocks[player] = true

	-- Read server-authoritative portal tier & reward attributes
	local rawTier = portalPart:GetAttribute("PortalTier")
	local portalTier = if typeof(rawTier) == "number"
		then math.clamp(math.floor(rawTier), 1, 5)
		else 1
	local rawMult = portalPart:GetAttribute("QualityMultiplier")
	local qualityMult = if typeof(rawMult) == "number" and rawMult >= 1.0 then rawMult else 1.0
	local rawBoost = portalPart:GetAttribute("RarityBoost")
	local rarityBoost = if typeof(rawBoost) == "number" and rawBoost >= 0
		then math.floor(rawBoost)
		else 0
	local rawPrefix = portalPart:GetAttribute("TierPrefix")
	local tierPrefix = if typeof(rawPrefix) == "string" then rawPrefix else ""
	local rawLabel = portalPart:GetAttribute("TierLabel")
	local tierLabel = if typeof(rawLabel) == "string" and #rawLabel > 0
		then rawLabel
		else "EXTRACTION GATE"
	local rawDist = portalPart:GetAttribute("TrackDistanceStuds")
	local trackDist = if typeof(rawDist) == "number" and rawDist > 0
		then rawDist
		else GameConfig.WorldCoordinates.TrackTotalLengthStuds
	local rawHeatMult = portalPart:GetAttribute("HeatDurationMult")
	local heatMult = if typeof(rawHeatMult) == "number" and rawHeatMult >= 1.0
		then rawHeatMult
		else 1.0
	local rawColor = portalPart:GetAttribute("AccentColor")
	local accentColor = if typeof(rawColor) == "Color3"
		then rawColor
		else Color3.fromRGB(255, 215, 100)

	-- Validate minimum escape time against THIS specific portal's distance along the straight highway
	local antiCheat = getOptionalService("AntiCheatService")
	if antiCheat and typeof(antiCheat.ValidateExtractionTime) == "function" then
		local pickedUpAt = player:GetAttribute("EggPickedUpAt")
		local startTs = if typeof(pickedUpAt) == "number" then pickedUpAt else 0
		local valid = antiCheat.ValidateExtractionTime(player, startTs, trackDist)
		if valid == false then
			extractionLocks[player] = nil
			return false
		end
	end

	-- Capture remaining shields & FTUE state BEFORE consuming the carried egg
	local wasInFTUE = player:GetAttribute("IsInFTUE") == true
	local rawShields = player:GetAttribute("CarriedEggShields")
	local remainingShields = if typeof(rawShields) == "number" then math.floor(rawShields) else 0
	local hotStreakSvc = getOptionalService("HotStreakService")
	local streakWeightMult = 1.0
	if hotStreakSvc and typeof(hotStreakSvc.GetStreakMultipliers) == "function" then
		local ok, mults = pcall(hotStreakSvc.GetStreakMultipliers, player)
		if ok and typeof(mults) == "table" and typeof(mults.WeightMutationLuckMult) == "number" then
			streakWeightMult = mults.WeightMutationLuckMult
		end
	end
	local rawEndlessWeight = player:GetAttribute("ActiveRunEndlessWeightMult")
	local endlessWeightMult = if typeof(rawEndlessWeight) == "number"
			and rawEndlessWeight > 1.0
		then rawEndlessWeight
		else 1.0
	local rawEndlessHuge = player:GetAttribute("ActiveRunEndlessHugeSecretMult")
	local endlessHugeMult = if typeof(rawEndlessHuge) == "number" and rawEndlessHuge > 1.0
		then rawEndlessHuge
		else 1.0
	local rawEndlessTiers = player:GetAttribute("ActiveRunEndlessTiers")
	local endlessTiers = if typeof(rawEndlessTiers) == "number" and rawEndlessTiers > 0
		then math.floor(rawEndlessTiers)
		else 0

	-- Atomically consume carried egg from BounceAndEggService
	local bounceSvc = getOptionalService("BounceAndEggService")
	if bounceSvc and typeof(bounceSvc.ConsumeCarriedEggForExtraction) == "function" then
		local consumed = bounceSvc.ConsumeCarriedEggForExtraction(player)
		if consumed == false then
			extractionLocks[player] = nil
			return false
		end
	else
		player:SetAttribute("CarriedEggRarity", nil)
	end

	-- Upgrade egg rarity & pass full Heist metadata straight into PlotAndEconomyService!
	local rawActiveEventPre = workspace:GetAttribute("ActiveGlobalEventId")
	local activeEventPre = if typeof(rawActiveEventPre) == "string"
			and #rawActiveEventPre > 0
		then rawActiveEventPre
		else nil
	local upgradedRarity = upgradeEggRarity(baseRarity, rarityBoost)
	local deposited, placedInIncubator =
		PlotAndEconomyService.DepositExtractedEgg(player, upgradedRarity, {
			GateTier = portalTier,
			GateMultiplier = qualityMult,
			TierPrefix = tierPrefix,
			RemainingShields = remainingShields,
			ActiveEventId = activeEventPre,
			StreakWeightMutationMult = streakWeightMult,
			EndlessWeightMult = endlessWeightMult,
			EndlessHugeSecretMult = endlessHugeMult,
			EndlessDeepSpaceTiers = endlessTiers,
		})
	if not deposited then
		extractionLocks[player] = nil
		return false
	end

	-- Clear per-run Endless Deep Space attributes after depositing egg
	player:SetAttribute("ActiveRunEndlessWeightMult", nil)
	player:SetAttribute("ActiveRunEndlessHugeSecretMult", nil)
	player:SetAttribute("ActiveRunEndlessTiers", nil)

	-- Only queue fallback pet-upgrade watcher if incubators were full (egg went to inventory)
	if not placedInIncubator and (qualityMult > 1.0 or #tierPrefix > 0) then
		local queue = pendingPetUpgrades[player]
		if not queue then
			queue = {}
			pendingPetUpgrades[player] = queue
		end
		table.insert(queue, {
			QualityMultiplier = qualityMult,
			TierPrefix = tierPrefix,
			PortalLabel = tierLabel,
		})
	end

	-- Bonus longer 2x Heat duration for braving deeper highway portals + EscapeArtist Mastery Lv 25 (+25% Heat)!
	local escapeHeatMult = 1.0
	local masterySvc = getOptionalService("MasteryService")
	if masterySvc and typeof(masterySvc.GetLevel) == "function" then
		local ok, lvl = pcall(masterySvc.GetLevel, player, "EscapeArtist")
		if ok and typeof(lvl) == "number" and lvl >= 25 then
			escapeHeatMult = 1.25
		end
	end
	local heatSeconds = math.floor(GameConfig.HeatDurationSeconds * heatMult * escapeHeatMult)
	if heatMult > 1.0 or escapeHeatMult > 1.0 then
		PlotAndEconomyService.ActivateHeatMultiplier(player, heatSeconds)
	end

	-- [M15 DEV 1] Increment Hot Streak on every post-FTUE extraction!
	local newStreak = 0
	if hotStreakSvc and typeof(hotStreakSvc.OnExtractionSuccess) == "function" then
		local ok, s = pcall(hotStreakSvc.OnExtractionSuccess, player, wasInFTUE)
		if ok and typeof(s) == "number" then
			newStreak = s
		end
	end

	lastExtractionAt[player] = now
	noCampDwellSeconds[player] = 0

	-- Clear AI guards chasing this carrier
	local threatSvc = getOptionalService("ThreatDirectorService")
	if threatSvc and typeof(threatSvc.ClearGuardsForCarrier) == "function" then
		pcall(threatSvc.ClearGuardsForCarrier, player)
	end

	-- Teleport safely home to Plot SpawnPad FIRST, then restore SafeZone collision group
	-- (pass nil landing pos + clear exemption so AntiCheat NEVER snaps the player back to their farm on their next run!)
	local homeCf = PlotAndEconomyService.GetPlotSpawnCFrame(player)
	if homeCf and player.Character then
		if antiCheat and typeof(antiCheat.ClearExemption) == "function" then
			pcall(antiCheat.ClearExemption, player)
		end
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		player.Character:PivotTo(homeCf)
	end

	local colSvc = getOptionalService("CollisionService")
	if colSvc and typeof(colSvc.SetPlayerSafeZone) == "function" then
		pcall(colSvc.SetPlayerSafeZone, player)
	end
	player:SetAttribute("InRunZone", false)

	-- Celebration VFX & Server-wide Risk/Reward Alert!
	if celebrationRemote then
		celebrationRemote:FireClient(player, {
			Success = true,
			Rarity = upgradedRarity,
			BaseRarity = baseRarity,
			PlacedInIncubator = placedInIncubator,
			HeatSeconds = heatSeconds,
			PortalTier = portalTier,
			PortalLabel = tierLabel,
			QualityMultiplier = qualityMult,
			TierPrefix = tierPrefix,
			AccentColor = accentColor,
			CurrentStreak = newStreak,
			IsBounty = newStreak >= GameConfig.BountyMinStreak,
		})
	end

	local eggDef = EggConfig.GetByRarity(upgradedRarity)
	if heistAlertRemote and eggDef then
		local boostNote = if upgradedRarity ~= baseRarity
			then string.format(" (%s -> %s!)", baseRarity, upgradedRarity)
			else ""
		heistAlertRemote:FireAllClients({
			Kind = "EggExtracted",
			PlayerName = player.DisplayName,
			Rarity = upgradedRarity,
			Message = string.format(
				"%s EXTRACTED at %s -> %.2fx %s%s!",
				player.DisplayName,
				tierLabel,
				qualityMult,
				eggDef.DisplayName,
				boostNote
			),
			AccentColor = accentColor,
		})
	end

	-- [DEV 1] Fire GameEventBus "HeistExtracted" & advance FTUE Step 2 -> Step 3 (3s first hatch!)
	local rawActiveEvent = workspace:GetAttribute("ActiveGlobalEventId")
	local activeEventId = if typeof(rawActiveEvent) == "string" and #rawActiveEvent > 0
		then rawActiveEvent
		else nil
	local eventBus = getOptionalService("GameEventBus")
	if eventBus and typeof(eventBus.Fire) == "function" then
		pcall(
			eventBus.Fire,
			"HeistExtracted",
			player,
			upgradedRarity,
			portalTier,
			remainingShields,
			activeEventId
		)
	end
	local ftueSvc = getOptionalService("FTUEService")
	if ftueSvc and typeof(ftueSvc.OnHeistExtracted) == "function" then
		pcall(ftueSvc.OnHeistExtracted, player, upgradedRarity)
	end

	extractionLocks[player] = nil
	return true
end

-- Fast spatial sweep guarantees high-speed Flow runners (70+ studs/s) never tunnel past a portal!
local function stepPortalOverlapCheck()
	if #portalParts == 0 then
		return
	end
	for _, player in Players:GetPlayers() do
		if extractionLocks[player] or getCarriedEggRarity(player) == nil then
			continue
		end
		local root = getCharacterRoot(player)
		if not root then
			continue
		end
		for _, portal in portalParts do
			if portal.Parent and isPointInsidePart(portal, root.Position, 3.0) then
				ExtractionService.TryExtract(player, portal)
				break
			end
		end
	end
end

local function bindExtractionPortal(inst: Instance)
	if not inst:IsA("BasePart") or portalJanitors[inst] then
		return
	end
	local pJan = Janitor.new()
	portalJanitors[inst] = pJan
	table.insert(portalParts, inst)

	pJan:Add(inst.Touched:Connect(function(hit: BasePart)
		local model = hit.Parent
		if not model or not model:IsA("Model") then
			return
		end
		local player = Players:GetPlayerFromCharacter(model)
		if player then
			ExtractionService.TryExtract(player, inst)
		end
	end))
end

local function unbindExtractionPortal(inst: Instance)
	local pJan = portalJanitors[inst]
	if pJan then
		pJan:Destroy()
		portalJanitors[inst] = nil
	end
	for idx = #portalParts, 1, -1 do
		if portalParts[idx] == inst then
			table.remove(portalParts, idx)
		end
	end
end

local function refreshNoCampZones()
	table.clear(noCampZones)
	for _, inst in CollectionService:GetTagged(Remotes.Tags.NoCampZone) do
		if inst:IsA("BasePart") then
			table.insert(noCampZones, inst)
		end
	end
end

local function stepNoCampCheck(interval: number)
	if #noCampZones == 0 then
		return
	end

	for _, player in Players:GetPlayers() do
		if getCarriedEggRarity(player) ~= nil then
			noCampDwellSeconds[player] = 0
			continue
		end

		local root = getCharacterRoot(player)
		if not root then
			noCampDwellSeconds[player] = 0
			continue
		end

		local activeZone: BasePart? = nil
		for _, zone in noCampZones do
			if zone.Parent and isPointInsidePart(zone, root.Position) then
				activeZone = zone
				break
			end
		end

		if activeZone then
			local dwell = (noCampDwellSeconds[player] or 0) + interval
			noCampDwellSeconds[player] = dwell
			if dwell >= GameConfig.NoCampMaxSeconds then
				noCampDwellSeconds[player] = 0
				local targetCf = getNoCampRelocateCFrame(activeZone.Position.Z)
				local antiCheat = getOptionalService("AntiCheatService")
				if antiCheat and typeof(antiCheat.GrantExemptionWindow) == "function" then
					pcall(
						antiCheat.GrantExemptionWindow,
						player,
						"InterceptLaunch",
						0.6,
						targetCf.Position
					)
				end
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
				if player.Character then
					player.Character:PivotTo(targetCf)
				end
				if noCampRelocateRemote then
					noCampRelocateRemote:FireClient(player, {
						Reason = "No portal camping! Pushed back along the highway.",
					})
				end
			end
		else
			noCampDwellSeconds[player] = 0
		end
	end
end

function ExtractionService.Init()
	celebrationRemote = Remotes.GetEvent(Remotes.EventNames.ExtractionCelebration)
	noCampRelocateRemote = Remotes.GetEvent(Remotes.EventNames.NoCampRelocate)
	heistAlertRemote = Remotes.GetEvent(Remotes.EventNames.HeistAlert)
	profileSyncRemote = Remotes.GetEvent(Remotes.EventNames.ProfileSync)
end

function ExtractionService.Start()
	for _, inst in CollectionService:GetTagged(Remotes.Tags.ExtractionPortal) do
		bindExtractionPortal(inst)
	end
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal(Remotes.Tags.ExtractionPortal)
			:Connect(bindExtractionPortal)
	)
	globalJanitor:Add(
		CollectionService:GetInstanceRemovedSignal(Remotes.Tags.ExtractionPortal)
			:Connect(unbindExtractionPortal)
	)

	refreshNoCampZones()
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal(Remotes.Tags.NoCampZone)
			:Connect(refreshNoCampZones)
	)
	globalJanitor:Add(
		CollectionService:GetInstanceRemovedSignal(Remotes.Tags.NoCampZone)
			:Connect(refreshNoCampZones)
	)

	local accum = 0
	local portalAccum = 0
	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		portalAccum += dt
		if portalAccum >= 0.1 then
			portalAccum = 0
			stepPortalOverlapCheck()
		end
		accum += dt
		if accum >= GameConfig.NoCampCheckIntervalSeconds then
			local elapsed = accum
			accum = 0
			stepNoCampCheck(elapsed)
			stepPetUpgradeWatcher()
		end
	end))
end

function ExtractionService.OnPlayerRemoving(player: Player)
	extractionLocks[player] = nil
	lastExtractionAt[player] = nil
	noCampDwellSeconds[player] = nil
	pendingPetUpgrades[player] = nil
	lastObservedPetCount[player] = nil
end

function ExtractionService.OnShutdown()
	globalJanitor:Cleanup()
	for inst, pJan in portalJanitors do
		pJan:Destroy()
		portalJanitors[inst] = nil
	end
	table.clear(portalParts)
	table.clear(noCampZones)
end

return table.freeze(ExtractionService)
