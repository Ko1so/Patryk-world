--!strict
-- Lane B (HYPPY Server): BounceAndEggService (Order = 26)
-- Zero-Trust validation for BouncePads (leg-upgrade impulse + timing bonus), EmptyReturnPads
-- (non-carriers only), ChaserInterceptPads (non-carriers + 4s cooldown + AntiCheat window),
-- SkyRings egg spawning (Common/Rare/Epic/Legendary/Mythic) + Lobby Global Mythic Timer sync,
-- and atomic egg pickup with non-collidable back-welded egg + sky beacon + DropInInvuln + ThreatDirector alert.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local LegUpgradeConfig = require(ConfigFolder:WaitForChild("LegUpgradeConfig") :: ModuleScript)
local EggGambleConfig = require(ConfigFolder:WaitForChild("EggGambleConfig") :: ModuleScript)
local SkyBiomeConfig = require(ConfigFolder:WaitForChild("SkyBiomeConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local EggModelFactory = require(UtilsFolder:WaitForChild("EggModelFactory") :: ModuleScript)
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local CollisionService = require(script.Parent:WaitForChild("CollisionService") :: ModuleScript)
local GamepassService = require(script.Parent:WaitForChild("GamepassService") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type CarriedEggState = PupupomppuTypes.CarriedEggState

type ActiveSkyEgg = {
	EggId: string,
	Rarity: EggRarity,
	Anchor: BasePart,
	Part: Part,
	Claimed: boolean,
	Janitor: Janitor.Janitor,
}

type PendingSkyLaunch = {
	LaunchId: number,
	Character: Model?,
	TargetApexY: number,
	Duration: number,
	ReadyAt: number,
	RewardRarity: EggRarity,
	LuckyUpgrade: boolean,
	BiomeName: string,
	Stage: number,
	EndlessDeepSpaceTiers: number,
	EndlessWeightBonusMult: number,
	EndlessHugeSecretMult: number,
	Claimed: boolean,
}

type DanceTrainingSession = {
	PlotIndex: number,
	Pad: BasePart,
	StandCFrame: CFrame,
	ExitCFrame: CFrame,
	LastTickAt: number,
}

local BOUNCE_COOLDOWN_SECONDS = 0.45
local PAD_MAX_DIST_STUDS = 26
local EGG_PICKUP_MAX_DIST_STUDS = 26
local MYTHIC_SYNC_INTERVAL = 1.0
local DANCE_OVERDRIVE_DURATION = 4.5
local DANCE_OVERDRIVE_MIN_CLICK_INTERVAL = 1.35
local DANCE_OVERDRIVE_TICK_SCALE = 0.65
-- The drop-in window closes while the client is sliding down the ramp, so AntiCheat compares
-- against the middle of the ramp (M12-15)
local DROP_IN_CHECK_POS =
	GameConfig.WorldCoordinates.DropInStart:Lerp(GameConfig.WorldCoordinates.DropInRampEnd, 0.5)

local globalJanitor = Janitor.new()
local padJanitors: { [Instance]: Janitor.Janitor } = {}
local carriedJanitors: { [Player]: Janitor.Janitor } = {}

local carriedEggs: { [Player]: CarriedEggState } = {}
local carriedLocks: { [Player]: boolean } = {}
local lastBounceAt: { [Player]: number } = {}
local lastTrainAt: { [Player]: number } = {}
local lastInterceptAt: { [Player]: number } = {}
local lastLiveInterceptAt: { [Player]: number } = {}
local activeSkyLaunches: { [Player]: PendingSkyLaunch } = {}
local danceSessions: { [Player]: DanceTrainingSession } = {}
local danceExitCooldownUntil: { [Player]: number } = {}
local danceOverdriveUntil: { [Player]: number } = {}
local danceOverdriveCombo: { [Player]: number } = {}
local lastDanceBoostClickAt: { [Player]: number } = {}
local partyBillboards: { [BasePart]: BillboardGui } = {}
local nextLaunchId = 0
local launchRng = Random.new()

local activeSkyEggs: { [string]: ActiveSkyEgg } = {}
local anchorToEggId: { [BasePart]: string } = {}
local nextEggSeq = 0
local nextMythicSpawnAt = 0
local mythicActive = false

local skyDropApprovedRemote: RemoteEvent? = nil
local skyLaunchApprovedRemote: RemoteEvent? = nil
local powerTrainedRemote: RemoteEvent? = nil
local trainingSessionChangedRemote: RemoteEvent? = nil
local danceOverdriveSyncRemote: RemoteEvent? = nil
local interceptApprovedRemote: RemoteEvent? = nil
local carriedEggSyncRemote: RemoteEvent? = nil
local heistAlertRemote: RemoteEvent? = nil
local interceptAlertRemote: RemoteEvent? = nil
local mythicTimerSyncRemote: RemoteEvent? = nil

local initialized = false
local shuttingDown = false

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

local function isFiniteNumber(v: unknown): boolean
	return typeof(v) == "number" and v == v and math.abs(v) < math.huge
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

local function getPlayerLegsDef(player: Player): PupupomppuTypes.LegUpgradeDef
	local profile = PlotAndEconomyService.GetProfile(player)
	local legId = if profile then profile.EquippedLegs else LegUpgradeConfig.DefaultId
	return LegUpgradeConfig.GetById(legId)
		or LegUpgradeConfig.GetById(LegUpgradeConfig.DefaultId) :: PupupomppuTypes.LegUpgradeDef
end

local function findNearestTaggedPad(tagName: string, pos: Vector3, maxDist: number): BasePart?
	local best: BasePart? = nil
	local bestDist = maxDist
	for _, inst in CollectionService:GetTagged(tagName) do
		local part = if inst:IsA("BasePart")
			then inst
			elseif inst:IsA("Model") then (inst.PrimaryPart or inst:FindFirstChildWhichIsA(
				"BasePart"
			))
			else nil
		if part and part.Parent then
			local d = (part.Position - pos).Magnitude
			if d <= bestDist then
				bestDist = d
				best = part
			end
		end
	end
	return best
end

local EPIC_PLUS_RARITIES: { [string]: boolean } = {
	Epic = true,
	Brainrot = true,
	Legendary = true,
	Creator = true,
	Mythic = true,
	Cosmic = true,
}

local function isEpicPlusRarity(rarity: string): boolean
	local isAtLeast = (EggConfig :: any).IsAtLeast
	if typeof(isAtLeast) == "function" then
		local ok, res = pcall(isAtLeast, rarity, "Epic")
		if ok and typeof(res) == "boolean" then
			return res
		end
	end
	return EPIC_PLUS_RARITIES[rarity] == true
end

local function isPositionInsideNoCampZone(pos: Vector3): boolean
	for _, zone in CollectionService:GetTagged(Remotes.Tags.NoCampZone) do
		if zone:IsA("BasePart") and zone.Parent then
			local rel = zone.CFrame:PointToObjectSpace(pos)
			local half = zone.Size * 0.5
			if
				math.abs(rel.X) <= half.X + 2
				and math.abs(rel.Y) <= half.Y + 4
				and math.abs(rel.Z) <= half.Z + 2
			then
				return true
			end
		end
	end
	return false
end

local function getMythicEndGateZ(): number
	for _, portal in CollectionService:GetTagged(Remotes.Tags.ExtractionPortal) do
		if portal:IsA("BasePart") and portal.Parent then
			local tier = portal:GetAttribute("PortalTier")
			if typeof(tier) == "number" and tier >= 5 then
				return portal.Position.Z
			end
		end
	end
	local world = Workspace:FindFirstChild("World")
	local track = if world then world:FindFirstChild("EscapeTrack") else nil
	local rawLen = if track then track:GetAttribute("TrackTotalLengthStuds") else nil
	local trackLen = if typeof(rawLen) == "number" and rawLen > 0
		then rawLen
		else GameConfig.TRACK_LENGTH_STUDS
	return GameConfig.WorldCoordinates.DropInStart.Z - trackLen
end

-- [M15 DEV 1] Dynamic EggThief Mastery Lv 10 Intercept cooldown (6.0s -> 4.5s)
local function getInterceptCooldownFor(player: Player): number
	local masterySvc = getOptionalService("MasteryService")
	if masterySvc and typeof(masterySvc.GetLevel) == "function" then
		local ok, lvl = pcall(masterySvc.GetLevel, player, "EggThief")
		if ok and typeof(lvl) == "number" and lvl >= 10 then
			return 4.5
		end
	end
	return GameConfig.InterceptPersonalCooldownSeconds
end

-- [M15 DEV 1] Query DEV 2 PlayerLevelService jump bonuses (graceful fallback before PR #1 merges)
local function getPlayerLevelJumpBonus(player: Player): (number, number)
	local levelSvc = getOptionalService("PlayerLevelService")
	if levelSvc and typeof(levelSvc.GetLevelJumpBonus) == "function" then
		local ok, bonus = pcall(levelSvc.GetLevelJumpBonus, player)
		if not ok or typeof(bonus) ~= "table" then
			ok, bonus = pcall(levelSvc.GetLevelJumpBonus, levelSvc, player)
		end
		if ok and typeof(bonus) == "table" then
			local flat = if typeof(bonus.AltitudeFlatBonus) == "number"
				then math.max(0, bonus.AltitudeFlatBonus)
				else 0
			local mult = if typeof(bonus.JumpPowerMultiplier) == "number"
				then math.max(1.0, bonus.JumpPowerMultiplier)
				else 1.0
			return flat, mult
		end
	end
	local rawLevel = player:GetAttribute("PlayerLevel")
	local lvl = if typeof(rawLevel) == "number" and rawLevel >= 1 then math.floor(rawLevel) else 1
	return (lvl - 1) * 42, 1.0 + (lvl - 1) * 0.045
end

-- [M15 DEV 1] Query DEV 2 SkyJumper Mastery level (Lv 10 Perfect window, Lv 25 +20% Apex, Lv 50 +10% +1 Rarity)
local function getSkyJumperLevel(player: Player): number
	local masterySvc = getOptionalService("MasteryService")
	if masterySvc and typeof(masterySvc.GetLevel) == "function" then
		local ok, lvl = pcall(masterySvc.GetLevel, player, "SkyJumper")
		if ok and typeof(lvl) == "number" then
			return math.max(0, math.floor(lvl))
		end
	end
	return 0
end

-- [M15 DEV 1] Uncapped Endless Space Jump altitude & logarithmic 2.6s..6.2s flight duration (NO shoe altitude!)
local function computeEndlessSpaceApex(
	player: Player,
	jumpPower: number,
	timingMult: number,
	skyJumperLevel: number
): (number, number, number, number, number)
	local levelAltBonus, levelPowerMult = getPlayerLevelJumpBonus(player)
	local skyJumperApexMult = if skyJumperLevel >= 25 then 1.20 else 1.0
	local effectivePower = math.max(1, jumpPower) * levelPowerMult
	local powerTerm = 28 * (effectivePower ^ 0.62)
	local rawHeight = (90 + levelAltBonus + powerTerm)
		* math.clamp(timingMult, 0.85, 1.45)
		* skyJumperApexMult
	local targetApexY = math.max(115, math.floor(rawHeight + 0.5))

	-- Logarithmic flight duration: snappy 2.6s..6.2s even at 10,000m+ Endless Deep Space!
	local logNorm = math.clamp(math.log10(math.max(100, targetApexY) / 100) / 2.7, 0, 1)
	local minDur = GameConfig.EndlessMinAscentDuration
	local maxDur = GameConfig.EndlessMaxAscentDuration
	local duration = math.clamp(minDur + logNorm * (maxDur - minDur), minDur, maxDur)

	-- Endless Deep Space bonuses for every +500m beyond the last Sky Biome (M16-01 SkyBiomeConfig.EndlessStartY or 2,600m)
	local rawEndlessStart = (SkyBiomeConfig :: any).EndlessStartY
	local endlessThresholdY = if typeof(rawEndlessStart) == "number"
			and rawEndlessStart > 0
		then rawEndlessStart
		else GameConfig.EndlessSpaceThresholdY
	local extraTiers = if targetApexY > endlessThresholdY
		then math.floor(
			(targetApexY - endlessThresholdY) / GameConfig.EndlessDeepSpaceTierStepStuds
		)
		else 0
	local weightBonus = math.min(
		extraTiers * GameConfig.EndlessWeightBonusPerTier,
		GameConfig.EndlessMaxWeightBonus
	)
	local endlessWeightMult = 1.0 + weightBonus
	local endlessHugeSecretMult = math.min(
		1.0 + extraTiers * GameConfig.EndlessHugeSecretBonusPerTier,
		GameConfig.EndlessMaxHugeSecretMult
	)

	return targetApexY, duration, extraTiers, endlessWeightMult, endlessHugeSecretMult
end

local function upgradeRarityOneStep(rarity: EggRarity): EggRarity
	local idx = table.find(EggConfig.Order, rarity)
	if idx and idx < #EggConfig.Order then
		return EggConfig.Order[idx + 1]
	end
	return rarity
end

local function getDancePartyInfo(player: Player): (number, number)
	local root = getCharacterRoot(player)
	if not root then
		return 1, 0
	end
	local myPos = root.Position
	local myPlot = PlotAndEconomyService.GetPlotIndex(player)
	local extraDancers = 0
	local maxExtra = GameConfig.DancePartyMaxExtraDancers
	local radius = GameConfig.DancePartyRadiusStuds

	for _, other in Players:GetPlayers() do
		if other == player then
			continue
		end
		local otherDancing = danceSessions[other] ~= nil
			or other:GetAttribute("OnVipDancePad") == true
		if not otherDancing then
			continue
		end
		local otherRoot = getCharacterRoot(other)
		if not otherRoot then
			continue
		end
		local samePlot = myPlot ~= nil and PlotAndEconomyService.GetPlotIndex(other) == myPlot
		if samePlot or (otherRoot.Position - myPos).Magnitude <= radius then
			extraDancers += 1
			if extraDancers >= maxExtra then
				break
			end
		end
	end

	local totalDancers = 1 + extraDancers
	local bonusFrac = extraDancers * GameConfig.DancePartyBonusPerDancer
	return totalDancers, bonusFrac
end

local function updatePadPartySign(pad: BasePart, totalDancers: number, bonusFrac: number)
	local existing = partyBillboards[pad]
	if totalDancers <= 1 or bonusFrac <= 0 then
		if existing then
			existing.Enabled = false
		end
		return
	end

	if not existing or not existing.Parent then
		local bb = Instance.new("BillboardGui")
		bb.Name = "PhonkPartyBillboard"
		bb.Adornee = pad
		bb.Size = UDim2.fromScale(11.5, 2.4)
		bb.StudsOffset = Vector3.new(0, 8.6, 0)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 120
		bb.Parent = pad

		local lbl = Instance.new("TextLabel")
		lbl.Name = "PartyLabel"
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = Color3.fromRGB(22, 16, 42)
		lbl.BackgroundTransparency = 0.14
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextColor3 = Color3.fromRGB(115, 255, 162)
		lbl.TextScaled = true
		lbl.Parent = bb

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 10)
		corner.Parent = lbl

		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(255, 214, 62)
		stroke.Thickness = 2.4
		stroke.Parent = lbl

		partyBillboards[pad] = bb
		existing = bb
	end

	existing.Enabled = true
	local lbl = existing:FindFirstChild("PartyLabel")
	if lbl and lbl:IsA("TextLabel") then
		local pct = math.floor(bonusFrac * 100 + 0.5)
		lbl.Text = string.format("PHONK PARTY: +%d%% SPEED (%d Dancers)", pct, totalDancers)
	end
end

local function broadcastInterceptAlertFor(carrier: Player, rarity: EggRarity)
	if not interceptAlertRemote or not isEpicPlusRarity(rarity) then
		return
	end
	if carrier:GetAttribute("IsInFTUE") == true then
		return
	end
	local eggDef = EggConfig.GetByRarity(rarity)
	if not eggDef then
		return
	end
	local carrierRoot = getCharacterRoot(carrier)
	local carrierPos = if carrierRoot
		then carrierRoot.Position
		else GameConfig.WorldCoordinates.DropInStart
	local now = os.clock()

	for _, other in Players:GetPlayers() do
		if other == carrier then
			continue
		end
		if carriedEggs[other] ~= nil or other:GetAttribute("IsInFTUE") == true then
			continue
		end
		if (now - (lastLiveInterceptAt[other] or 0)) < getInterceptCooldownFor(other) then
			continue
		end
		local otherRoot = getCharacterRoot(other)
		local dist = if otherRoot
			then math.floor((otherRoot.Position - carrierPos).Magnitude + 0.5)
			else 0
		interceptAlertRemote:FireClient(other, {
			TargetUserId = carrier.UserId,
			TargetName = carrier.DisplayName,
			Rarity = rarity,
			DisplayName = eggDef.DisplayName,
			DistanceStuds = dist,
			AccentColor = eggDef.BeaconColor,
			DurationSeconds = GameConfig.InterceptAlertDurationSeconds,
		})
	end
end

local function getInterceptTargetCFrame(targetSector: number): CFrame
	local worldFolder = Workspace:FindFirstChild("World")
	local waypoints = if worldFolder then worldFolder:FindFirstChild("TrackWaypoints") else nil
	if waypoints then
		local nodeName = if targetSector == 3 then "Node_25" else "Node_12"
		local node = waypoints:FindFirstChild(nodeName)
		if node and node:IsA("BasePart") then
			return node.CFrame + Vector3.new(0, 5, 0)
		end
	end
	if targetSector == 3 then
		return GameConfig.WorldCoordinates.Sector3FallbackCFrame
	end
	return CFrame.new(GameConfig.WorldCoordinates.DropInStart + Vector3.new(0, -18, -95))
end

local function broadcastCarriedState(player: Player)
	local state = carriedEggs[player]
	if state then
		player:SetAttribute("CarriedEggRarity", state.Rarity)
		player:SetAttribute("CarriedEggShields", state.Shields)
		player:SetAttribute("CarriedEggMaxShields", state.MaxShields)
		player:SetAttribute("EggPickedUpAt", state.PickedUpAt)
	else
		player:SetAttribute("CarriedEggRarity", nil)
		player:SetAttribute("CarriedEggShields", 0)
		player:SetAttribute("CarriedEggMaxShields", 0)
		player:SetAttribute("EggPickedUpAt", nil)
	end

	if carriedEggSyncRemote then
		carriedEggSyncRemote:FireAllClients({
			UserId = player.UserId,
			State = state,
		})
	end
end

local function cleanupCarriedVisual(player: Player)
	local cJan = carriedJanitors[player]
	if cJan then
		cJan:Cleanup()
	end
end

local function attachCarriedEggVisual(player: Player, rarity: EggRarity)
	cleanupCarriedVisual(player)

	local char = player.Character
	if not char then
		return
	end
	local attachTarget = char:FindFirstChild("UpperTorso")
		or char:FindFirstChild("Torso")
		or char:FindFirstChild("HumanoidRootPart")
	if not attachTarget or not attachTarget:IsA("BasePart") then
		return
	end

	local eggDef = EggConfig.GetByRarity(rarity)
	if not eggDef then
		return
	end

	local cJan = carriedJanitors[player]
	if not cJan then
		cJan = Janitor.new()
		carriedJanitors[player] = cJan
	end

	-- Non-collidable stylized 3D egg model cradled in front of the player's chest ("Steal an Egg" style!)
	local isR6Torso = attachTarget.Name == "Torso"
	local carryScale = if rarity == "Mythic"
		then 0.84
		elseif rarity == "Legendary" or rarity == "Epic" then 0.80
		else 0.76
	local chestOffset = if isR6Torso
		then CFrame.new(0, -0.04, -1.55) * CFrame.Angles(math.rad(12), 0, 0)
		else CFrame.new(0, -0.34, -1.55) * CFrame.Angles(math.rad(12), 0, 0)
	local built = EggModelFactory.BuildEggModel(rarity, {
		Name = "CarriedEggModel",
		Scale = carryScale,
		CFrame = attachTarget.CFrame * chestOffset,
		Anchored = false,
		AllowTouch = false,
		IsCarried = true,
		IncludeGlow = true,
	})
	local eggPart = built.Core
	CollisionService.ConfigureEggPart(built.Model)
	built.Model.Parent = char
	cJan:Add(built.Model)

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = attachTarget
	weld.Part1 = eggPart
	weld.Parent = eggPart
	cJan:Add(weld)

	-- High-visibility sky beacon beam so the entire Lobby & every chaser can track the carrier!
	local attBottom = Instance.new("Attachment")
	attBottom.Position = Vector3.new(0, 0, 0)
	attBottom.Parent = eggPart
	cJan:Add(attBottom)

	local attTop = Instance.new("Attachment")
	attTop.Position = Vector3.new(0, 140, 0)
	attTop.Parent = eggPart
	cJan:Add(attTop)

	local beam = Instance.new("Beam")
	beam.Name = "CarrierSkyBeacon"
	beam.Attachment0 = attBottom
	beam.Attachment1 = attTop
	beam.Color = ColorSequence.new(eggDef.BeaconColor, Color3.fromRGB(255, 255, 255))
	beam.Width0 = 2.4
	beam.Width1 = 6.5
	beam.LightEmission = 1
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.7, 0.65),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Parent = eggPart
	cJan:Add(beam)
end

local function updateMythicLobbyBoard(remainingSeconds: number, isActive: boolean)
	local worldFolder = Workspace:FindFirstChild("World")
	local lobby = if worldFolder then worldFolder:FindFirstChild("Lobby") else nil
	local board = if lobby then lobby:FindFirstChild("GlobalMythicTimer", true) else nil
	if not board then
		return
	end

	local mins = math.floor(math.max(0, remainingSeconds) / 60)
	local secs = math.floor(math.max(0, remainingSeconds) % 60)
	local timeText = if isActive
		then "MYTHIC EGG LIVE AT Y=1650!"
		else string.format("NEXT MYTHIC EGG IN %02d:%02d", mins, secs)

	for _, desc in board:GetDescendants() do
		if desc:IsA("TextLabel") and (desc.Name == "TimerText" or desc.Name == "Subtitle") then
			desc.Text = timeText
		end
	end
end

local BounceAndEggService = {
	Order = 26,
}

function BounceAndEggService.GetCarriedEgg(player: Player): CarriedEggState?
	return carriedEggs[player]
end

function BounceAndEggService.GetActiveCarrierCount(): number
	local n = 0
	for _ in carriedEggs do
		n += 1
	end
	return n
end

function BounceAndEggService.UpdateCarriedShields(
	player: Player,
	newShields: number,
	hitIFramesUntil: number
)
	local state = carriedEggs[player]
	if not state then
		return
	end
	state.Shields = math.max(0, newShields)
	state.HitIFramesUntil = hitIFramesUntil
	broadcastCarriedState(player)
end

function BounceAndEggService.ClearCarriedEgg(player: Player, _reason: string?): CarriedEggState?
	local existing = carriedEggs[player]
	if not existing then
		return nil
	end
	carriedEggs[player] = nil
	cleanupCarriedVisual(player)
	broadcastCarriedState(player)
	return existing
end

function BounceAndEggService.ConsumeCarriedEggForExtraction(player: Player): boolean
	if carriedLocks[player] then
		return false
	end
	local existing = carriedEggs[player]
	if not existing then
		return false
	end
	carriedLocks[player] = true
	carriedEggs[player] = nil
	cleanupCarriedVisual(player)
	broadcastCarriedState(player)
	carriedLocks[player] = nil
	return true
end

function BounceAndEggService.AssignCarriedEgg(
	player: Player,
	eggId: string,
	rarity: EggRarity,
	isSteal: boolean
): CarriedEggState?
	if carriedLocks[player] or carriedEggs[player] ~= nil then
		return nil
	end
	local eggDef = EggConfig.GetByRarity(rarity)
	if not eggDef then
		return nil
	end

	carriedLocks[player] = true
	local now = os.clock()
	local maxShields = eggDef.ShieldCount
	local state: CarriedEggState = {
		CarrierUserId = player.UserId,
		EggId = eggId,
		Rarity = rarity,
		CashPerSec = eggDef.BaseCashPerSec,
		Shields = maxShields,
		MaxShields = maxShields,
		PickedUpAt = now,
		InvulnUntil = now + (if isSteal then GameConfig.HitIFrames else GameConfig.DropInInvuln),
		HitIFramesUntil = now + GameConfig.HitIFrames,
	}
	carriedEggs[player] = state
	CollisionService.SetPlayerInRun(player)
	attachCarriedEggVisual(player, rarity)
	broadcastCarriedState(player)
	carriedLocks[player] = nil

	-- Alert entire server for Epic+ pickups or ANY mid-escape steal!
	if heistAlertRemote then
		if isSteal then
			heistAlertRemote:FireAllClients({
				Kind = "EggStolen",
				PlayerName = player.DisplayName,
				Rarity = rarity,
				Message = string.format(
					"%s STOLE A %s MID-ESCAPE!",
					player.DisplayName,
					string.upper(eggDef.DisplayName)
				),
				AccentColor = eggDef.BeaconColor,
			})
		elseif isEpicPlusRarity(rarity) then
			heistAlertRemote:FireAllClients({
				Kind = "EggPickedUp",
				PlayerName = player.DisplayName,
				Rarity = rarity,
				Message = string.format(
					"%s IS ESCAPING WITH A %s!",
					player.DisplayName,
					string.upper(eggDef.DisplayName)
				),
				AccentColor = eggDef.BeaconColor,
			})
		end
	end

	-- [DEV 1] Fire live PvP INTERCEPT ALERT! banner to eligible chasers for Epic+ eggs!
	broadcastInterceptAlertFor(player, rarity)

	-- Notify Lane C ThreatDirectorService to spawn CFrame AI guards if player count <= 6
	local threatSvc = getOptionalService("ThreatDirectorService")
	if threatSvc and typeof(threatSvc.OnEggPickedUp) == "function" then
		pcall(threatSvc.OnEggPickedUp, player, rarity)
	end

	-- [DEV 1] Advance Guided 60s FTUE Step 1 -> Step 2 immediately upon grabbing first egg!
	local ftueSvc = getOptionalService("FTUEService")
	if ftueSvc and typeof(ftueSvc.OnEggClaimed) == "function" then
		pcall(ftueSvc.OnEggClaimed, player, rarity)
	end

	return state
end

local function spawnEggAtAnchor(anchor: BasePart)
	if shuttingDown or not anchor.Parent then
		return
	end
	if anchorToEggId[anchor] then
		return
	end

	local rawRarity = anchor:GetAttribute("Rarity")
	if not EggConfig.IsValidRarity(rawRarity) then
		return
	end
	local rarity = rawRarity :: EggRarity
	local eggDef = EggConfig.GetByRarity(rarity)
	if not eggDef then
		return
	end

	nextEggSeq += 1
	local eggId = string.format("SkyEgg_%s_%d", rarity, nextEggSeq)
	local eJan = Janitor.new()

	local scale = if rarity == "Mythic"
		then 1.75
		elseif rarity == "Legendary" then 1.45
		elseif rarity == "Epic" then 1.3
		else 1.15

	local built = EggModelFactory.BuildEggModel(rarity, {
		Name = eggId,
		Scale = scale,
		CFrame = anchor.CFrame + Vector3.new(0, 3.2 * scale, 0),
		Anchored = true,
		AllowTouch = true,
		IsCarried = false,
		IncludeGlow = true,
	})
	local eggPart = built.Core
	eggPart:SetAttribute("EggId", eggId)
	eggPart:SetAttribute("Rarity", rarity)
	built.Model:SetAttribute("EggId", eggId)
	CollisionService.ConfigureEggPart(built.Model)
	built.Model.Parent = anchor.Parent
	eJan:Add(built.Model)

	local entry: ActiveSkyEgg = {
		EggId = eggId,
		Rarity = rarity,
		Anchor = anchor,
		Part = eggPart,
		Claimed = false,
		Janitor = eJan,
	}
	activeSkyEggs[eggId] = entry
	anchorToEggId[anchor] = eggId

	if rarity == "Mythic" then
		mythicActive = true
		nextMythicSpawnAt = 0
		if heistAlertRemote then
			heistAlertRemote:FireAllClients({
				Kind = "MythicSpawned",
				PlayerName = "SKY RING",
				Rarity = "Mythic",
				Message = "MYTHIC EGG SPAWNED AT Y=1650! JUMP NOW!",
				AccentColor = eggDef.BeaconColor,
			})
		end
	end

	eJan:Add(eggPart.Touched:Connect(function(hit: BasePart)
		local model = hit.Parent
		if not model or not model:IsA("Model") then
			return
		end
		local player = Players:GetPlayerFromCharacter(model)
		if player then
			BounceAndEggService.TryPickupSkyEgg(player, eggId)
		end
	end))
end

function BounceAndEggService.TryPickupSkyEgg(player: Player, eggId: string): boolean
	if typeof(eggId) ~= "string" or #eggId == 0 or #eggId > 64 then
		return false
	end
	local entry = activeSkyEggs[eggId]
	if not entry or entry.Claimed or not entry.Part.Parent then
		return false
	end
	if carriedEggs[player] ~= nil or carriedLocks[player] then
		return false
	end

	local root = getCharacterRoot(player)
	if not root then
		return false
	end

	-- Spatial proximity check
	if (root.Position - entry.Part.Position).Magnitude > EGG_PICKUP_MAX_DIST_STUDS then
		return false
	end

	local eggDef = EggConfig.GetByRarity(entry.Rarity)
	if not eggDef then
		return false
	end

	-- AntiCheat vertical reachability validation (uses AntiCheatService if present, else built-in LegUpgradeConfig check)
	local antiCheat = getOptionalService("AntiCheatService")
	if antiCheat and typeof(antiCheat.ValidateEggPickupHeight) == "function" then
		local ok = antiCheat.ValidateEggPickupHeight(player, eggDef.MinY)
		if ok == false then
			return false
		end
	else
		local legsDef = getPlayerLegsDef(player)
		local maxReachY = LegUpgradeConfig.GetMaxReachableY(legsDef.Id, Workspace.Gravity)
			* GameConfig.AntiCheatHeightTolerance
		if eggDef.MinY > maxReachY + 25 then
			return false
		end
	end

	-- Atomic claim! Zero possibility of duplicate eggs
	entry.Claimed = true
	activeSkyEggs[eggId] = nil
	local anchor = entry.Anchor
	if anchorToEggId[anchor] == eggId then
		anchorToEggId[anchor] = nil
	end
	entry.Janitor:Destroy()

	-- Grant server-side SkyDrop exemption window so AntiCheat accepts the Bezier drop to DropInRamp
	if antiCheat and typeof(antiCheat.GrantExemptionWindow) == "function" then
		pcall(
			antiCheat.GrantExemptionWindow,
			player,
			"InSkyDrop",
			GameConfig.DropInDuration + GameConfig.DropInExemptionPadding,
			DROP_IN_CHECK_POS
		)
	end

	local assigned = BounceAndEggService.AssignCarriedEgg(player, eggId, entry.Rarity, false)
	if not assigned then
		return false
	end

	-- Approve client Sky-Drop Bezier arc straight onto DropInRamp (0, 95, -125)
	if skyDropApprovedRemote and player.Parent == Players then
		skyDropApprovedRemote:FireClient(player, {
			StartPos = root.Position,
			TargetPos = GameConfig.WorldCoordinates.DropInStart,
			Duration = GameConfig.DropInDuration,
			DropInSpeed = GameConfig.DropInSpeed,
			Rarity = entry.Rarity,
		})
	end

	-- Schedule anchor respawn
	local respawnSec = eggDef.RespawnSeconds
	if entry.Rarity == "Mythic" then
		mythicActive = false
		nextMythicSpawnAt = os.clock() + respawnSec
	end
	task.delay(respawnSec, function()
		if not shuttingDown and anchor.Parent then
			spawnEggAtAnchor(anchor)
		end
	end)

	return true
end

local function completeApexEggClaim(player: Player, launchId: number?): boolean
	local launch = activeSkyLaunches[player]
	if not launch or launch.Claimed then
		return false
	end
	if launchId ~= nil and launch.LaunchId ~= launchId then
		return false
	end

	local now = os.clock()
	if now < launch.ReadyAt then
		return false
	end

	launch.Claimed = true
	activeSkyLaunches[player] = nil

	if player.Parent ~= Players or carriedEggs[player] ~= nil then
		return false
	end

	-- Died or respawned mid-launch: never hand the egg to a fresh character standing at home
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if character ~= launch.Character or not humanoid or humanoid.Health <= 0 then
		return false
	end

	local preProfile = PlotAndEconomyService.GetProfile(player)
	local prevBestAltitude = if preProfile then preProfile.BestAltitude else 0
	PlotAndEconomyService.RecordBestAltitude(player, launch.TargetApexY)
	if launch.EndlessDeepSpaceTiers >= 1 and launch.TargetApexY > prevBestAltitude then
		local eventBus = getOptionalService("GameEventBus")
		if eventBus and typeof(eventBus.Fire) == "function" then
			pcall(
				eventBus.Fire,
				"EndlessAltitudeRecord",
				player,
				math.floor(launch.TargetApexY + 0.5),
				launch.EndlessDeepSpaceTiers
			)
		end
	end

	-- [M15 DEV 1] Store Endless Deep Space run bonuses on player for ExtractionService -> Hatching!
	player:SetAttribute("ActiveRunEndlessTiers", launch.EndlessDeepSpaceTiers)
	player:SetAttribute("ActiveRunEndlessWeightMult", launch.EndlessWeightBonusMult)
	player:SetAttribute("ActiveRunEndlessHugeSecretMult", launch.EndlessHugeSecretMult)

	local eggId = string.format("Apex_%d_%d", player.UserId, launch.LaunchId)
	local assigned = BounceAndEggService.AssignCarriedEgg(player, eggId, launch.RewardRarity, false)
	if not assigned then
		return false
	end

	-- Grant server-side SkyDrop exemption window so AntiCheat accepts the Bezier plunge onto DropInRamp
	local antiCheat = getOptionalService("AntiCheatService")
	if antiCheat and typeof(antiCheat.GrantExemptionWindow) == "function" then
		pcall(
			antiCheat.GrantExemptionWindow,
			player,
			"InSkyDrop",
			GameConfig.DropInDuration + GameConfig.DropInExemptionPadding,
			DROP_IN_CHECK_POS
		)
	end

	-- Fire Cubic Bezier Sky-Drop straight from the space apex onto DropInRamp (0, 95, -125)!
	local skyCenter = GameConfig.WorldCoordinates.SkyRingCenter
	local dropStart = Vector3.new(skyCenter.X, math.min(launch.TargetApexY, 1950), skyCenter.Z)
	if skyDropApprovedRemote and player.Parent == Players then
		skyDropApprovedRemote:FireClient(player, {
			StartPos = dropStart,
			TargetPos = GameConfig.WorldCoordinates.DropInStart,
			Duration = GameConfig.DropInDuration,
			DropInSpeed = GameConfig.DropInSpeed,
			Rarity = launch.RewardRarity,
		})
	end

	return true
end

local function isPlayerInDanceOverdrive(player: Player): boolean
	return os.clock() < (danceOverdriveUntil[player] or 0)
end

local function clearDanceOverdrive(player: Player)
	local wasActive = danceOverdriveUntil[player] ~= nil
	danceOverdriveUntil[player] = nil
	danceOverdriveCombo[player] = nil
	player:SetAttribute("DanceOverdriveUntil", 0)
	player:SetAttribute("DanceOverdriveCombo", 0)
	if wasActive and danceOverdriveSyncRemote then
		danceOverdriveSyncRemote:FireAllClients({
			UserId = player.UserId,
			Active = false,
			Duration = 0,
			Combo = 0,
		})
	end
end

local function handleDanceBoostClick(player: Player)
	local now = os.clock()
	if (now - (lastDanceBoostClickAt[player] or 0)) < DANCE_OVERDRIVE_MIN_CLICK_INTERVAL then
		return
	end
	if
		player:GetAttribute("InRunZone") == true
		or carriedEggs[player] ~= nil
		or activeSkyLaunches[player] ~= nil
	then
		return
	end
	local isDancing = danceSessions[player] ~= nil or player:GetAttribute("OnVipDancePad") == true
	if not isDancing then
		return
	end

	lastDanceBoostClickAt[player] = now
	local prevUntil = danceOverdriveUntil[player] or 0
	local nextCombo = if now < (prevUntil + 2.0)
		then math.min(99, (danceOverdriveCombo[player] or 0) + 1)
		else 1
	danceOverdriveUntil[player] = now + DANCE_OVERDRIVE_DURATION
	danceOverdriveCombo[player] = nextCombo
	player:SetAttribute(
		"DanceOverdriveUntil",
		workspace:GetServerTimeNow() + DANCE_OVERDRIVE_DURATION
	)
	player:SetAttribute("DanceOverdriveCombo", nextCombo)

	if danceOverdriveSyncRemote then
		danceOverdriveSyncRemote:FireAllClients({
			UserId = player.UserId,
			Active = true,
			Duration = DANCE_OVERDRIVE_DURATION,
			Combo = nextCombo,
		})
	end

	-- [M15 DEV 1] Notify GameEventBus for DEV 2 PlayerLevelService & SkyJumper Mastery XP!
	local eventBus = getOptionalService("GameEventBus")
	if eventBus and typeof(eventBus.Fire) == "function" then
		pcall(eventBus.Fire, "DanceOverdriveHit", player, nextCombo)
	end
end

local function awardTrainingRep(player: Player, onGymPad: boolean)
	local profile = PlotAndEconomyService.GetProfile(player)
	-- [M15] Shoes are 100% Pure Egg Luck: always use neutral base rep gain (Dance Pad + Pets + Level drive jump power!)
	local petCount = if profile then #profile.EquippedPetUids else 0
	local padLevel = PlotAndEconomyService.GetDancePadLevel(player)

	local overdrive = isPlayerInDanceOverdrive(player)
	local overdriveMult = if overdrive then 2.0 else 1.0
	-- [DEV 1] Social Phonk Party Dance Pad (+15% per extra dancer within 35 studs, max +75%!)
	local totalDancers, partyBonusFrac = getDancePartyInfo(player)
	local partyMult = 1.0 + partyBonusFrac
	player:SetAttribute("DancePartyCount", totalDancers)
	player:SetAttribute("DancePartyBonusPct", math.floor(partyBonusFrac * 100 + 0.5))
	local session = danceSessions[player]
	if session and session.Pad.Parent then
		updatePadPartySign(session.Pad, totalDancers, partyBonusFrac)
	end

	local rawGain =
		SkyBiomeConfig.GetGainPerRep(LegUpgradeConfig.DefaultId, petCount, onGymPad, padLevel)
	local gain = math.max(
		1,
		math.floor(
			rawGain * GamepassService.GetPowerMultiplier(player) * overdriveMult * partyMult + 0.5
		)
	)
	local newPower = PlotAndEconomyService.AddJumpPower(player, gain)

	if powerTrainedRemote and player.Parent == Players then
		powerTrainedRemote:FireClient(player, {
			JumpPower = newPower,
			Gain = gain,
			OnGymPad = onGymPad,
			Overdrive = overdrive,
			Combo = if overdrive then (danceOverdriveCombo[player] or 1) else 0,
			PartyDancers = totalDancers,
			PartyBonusPct = math.floor(partyBonusFrac * 100 + 0.5),
		})
	end
end

local function stopDanceTraining(player: Player, stepOffPad: boolean)
	clearDanceOverdrive(player)
	local session = danceSessions[player]
	player:SetAttribute("DancePartyCount", 1)
	player:SetAttribute("DancePartyBonusPct", 0)
	if not session then
		player:SetAttribute("IsDanceTraining", false)
		return
	end
	if session.Pad.Parent then
		updatePadPartySign(session.Pad, 1, 0)
	end
	danceSessions[player] = nil
	danceExitCooldownUntil[player] = os.clock() + SkyBiomeConfig.DanceExitCooldownSeconds
	player:SetAttribute("IsDanceTraining", false)

	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum then
		hum.WalkSpeed = 26
		hum.JumpHeight = 7.2
	end
	if stepOffPad and char and char.Parent then
		local root = char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
		char:PivotTo(session.ExitCFrame)
	end

	if trainingSessionChangedRemote and player.Parent == Players then
		trainingSessionChangedRemote:FireClient(player, {
			Active = false,
		})
	end
end

local function tryStartDanceTraining(player: Player, pad: BasePart)
	if
		danceSessions[player] ~= nil
		or carriedEggs[player] ~= nil
		or activeSkyLaunches[player] ~= nil
	then
		return
	end
	local now = os.clock()
	if now < (danceExitCooldownUntil[player] or 0) then
		return
	end
	local root = getCharacterRoot(player)
	if not root then
		return
	end

	-- 100% owner-locked plot training pad: players dance on their own plot's front pad!
	local padPlotIdx = pad:GetAttribute("PlotIndex")
	local ownerPlotIdx = PlotAndEconomyService.GetPlotIndex(player)
	if typeof(padPlotIdx) == "number" and ownerPlotIdx ~= nil and padPlotIdx ~= ownerPlotIdx then
		return
	end

	local rawStandPos = pad:GetAttribute("StandPosition")
	local standPos = if typeof(rawStandPos) == "Vector3"
		then rawStandPos
		else pad.Position + Vector3.new(0, 3.2, 0)
	local rawStandFwd = pad:GetAttribute("StandForward")
	local standFwd = if typeof(rawStandFwd) == "Vector3" and rawStandFwd.Magnitude > 1e-3
		then rawStandFwd.Unit
		else Vector3.new(0, 0, -1)

	local standCf = CFrame.lookAt(standPos, standPos + standFwd)
	local exitPos = standPos + standFwd * 7.5
	local exitCf = CFrame.lookAt(exitPos, exitPos + standFwd * 4.0)

	danceSessions[player] = {
		PlotIndex = if typeof(padPlotIdx) == "number" then padPlotIdx else 0,
		Pad = pad,
		StandCFrame = standCf,
		ExitCFrame = exitCf,
		LastTickAt = now,
	}

	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum then
		hum.WalkSpeed = 0
		hum.JumpHeight = 0
	end
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	if char then
		char:PivotTo(standCf)
	end

	player:SetAttribute("IsDanceTraining", true)
	if trainingSessionChangedRemote and player.Parent == Players then
		trainingSessionChangedRemote:FireClient(player, {
			Active = true,
			PlotIndex = danceSessions[player].PlotIndex,
			PadCFrame = standCf,
		})
	end
end

local function handleTrainPowerRequest(player: Player)
	local now = os.clock()
	if (now - (lastTrainAt[player] or 0)) < SkyBiomeConfig.TrainCooldownSeconds then
		return
	end
	-- Cannot train while carrying an egg or mid-Space Launch
	if carriedEggs[player] ~= nil or activeSkyLaunches[player] ~= nil then
		return
	end
	local root = getCharacterRoot(player)
	if not root then
		return
	end

	-- Extra rhythm tap bonus while dancing on your Plot Training Pad or standing on a Gym Pad!
	local inDance = danceSessions[player] ~= nil
	local onGymPad = inDance
		or findNearestTaggedPad(
				Remotes.Tags.LegTrainingPad,
				root.Position,
				SkyBiomeConfig.GymPadRadiusStuds
			)
			~= nil
	if not onGymPad then
		return
	end

	lastTrainAt[player] = now
	awardTrainingRep(player, true)
end

local function handleBounceRequest(player: Player, chargeAlphaArg: unknown)
	local now = os.clock()
	if (now - (lastBounceAt[player] or 0)) < BOUNCE_COOLDOWN_SECONDS then
		return
	end
	-- Reject if player already carries an egg or is already rocketing into space!
	if carriedEggs[player] ~= nil or activeSkyLaunches[player] ~= nil then
		return
	end
	local root = getCharacterRoot(player)
	if not root then
		return
	end
	local pad = findNearestTaggedPad(Remotes.Tags.BouncePad, root.Position, PAD_MAX_DIST_STUDS)
	if not pad then
		return
	end

	lastBounceAt[player] = now
	CollisionService.SetPlayerInRun(player)

	local alpha = if isFiniteNumber(chargeAlphaArg)
		then math.clamp(chargeAlphaArg :: number, 0, 1)
		else 0.6
	local legsDef = getPlayerLegsDef(player)
	local jumpPower = PlotAndEconomyService.GetJumpPower(player)
	local skyJumperLevel = getSkyJumperLevel(player)

	-- [M15 DEV 1] SkyJumper Lv 10 widens the PERFECT timing window by +15% (0.88 -> 0.84)
	local timingLabel, timingMult = SkyBiomeConfig.EvaluateTiming(alpha)
	if skyJumperLevel >= 10 and timingLabel ~= "PERFECT!" and alpha >= 0.84 then
		timingLabel = "PERFECT!"
		timingMult = 1.35
	end

	-- [M15 DEV 1] Uncapped Endless Space Jump altitude (Player Level + JumpPower + Timing + SkyJumper; NO shoe altitude!)
	local targetApexY, duration, endlessTiers, endlessWeightMult, endlessHugeSecretMult =
		computeEndlessSpaceApex(player, jumpPower, timingMult, skyJumperLevel)

	local serverLuckUntil = Workspace:GetAttribute("ServerLuckBoostUntil")
	local serverLuckMult = if typeof(serverLuckUntil) == "number"
			and serverLuckUntil > os.time()
		then 2.0
		else 1.0
	local hotStreakSvc = getOptionalService("HotStreakService")
	local streakLuckMult = 1.0
	if hotStreakSvc and typeof(hotStreakSvc.GetStreakMultipliers) == "function" then
		local ok, mults = pcall(hotStreakSvc.GetStreakMultipliers, player)
		if ok and typeof(mults) == "table" and typeof(mults.WeightMutationLuckMult) == "number" then
			streakLuckMult = mults.WeightMutationLuckMult
		end
	end
	-- Shoes are 100% Pure Egg Luck!
	local effectiveLuck = (legsDef.LuckMultiplier + GamepassService.GetLuckBonus(player))
		* serverLuckMult
		* streakLuckMult
	local rewardRarity, luckyUpgrade, biome, stage =
		SkyBiomeConfig.RollRewardRarity(targetApexY, effectiveLuck, launchRng)
	local upgradeChance = SkyBiomeConfig.GetUpgradeChance(biome, stage, effectiveLuck)

	-- Endless Deep Space (>EndlessStartY) guarantees top-tier egg + bonus Weight/Huge-Secret multipliers!
	local topRarity = EggConfig.Order[#EggConfig.Order] or "Cosmic"
	if endlessTiers >= 1 and rewardRarity ~= topRarity then
		rewardRarity = topRarity
		luckyUpgrade = true
	end
	-- SkyJumper Lv 50: +10% chance for +1 Egg Rarity sky upgrade!
	if skyJumperLevel >= 50 and rewardRarity ~= topRarity and launchRng:NextNumber() < 0.10 then
		rewardRarity = upgradeRarityOneStep(rewardRarity)
		luckyUpgrade = true
	end

	-- Fire GameEventBus "PerfectLaunch" for DEV 2 SkyJumper Mastery XP!
	if timingLabel == "PERFECT!" then
		local eventBus = getOptionalService("GameEventBus")
		if eventBus and typeof(eventBus.Fire) == "function" then
			pcall(eventBus.Fire, "PerfectLaunch", player, targetApexY)
		end
	end

	-- The client may skip the egg gamble cinematic; the server only needs its longest length
	local apexHoldSeconds = EggGambleConfig.GetApexHoldSeconds(rewardRarity, upgradeChance)

	nextLaunchId += 1
	local myLaunchId = nextLaunchId
	activeSkyLaunches[player] = {
		LaunchId = myLaunchId,
		Character = player.Character,
		TargetApexY = targetApexY,
		Duration = duration,
		ReadyAt = now + duration * 0.85,
		RewardRarity = rewardRarity,
		LuckyUpgrade = luckyUpgrade,
		BiomeName = if endlessTiers >= 1
			then string.format("Endless Deep Space +%d", endlessTiers)
			else biome.DisplayName,
		Stage = stage,
		EndlessDeepSpaceTiers = endlessTiers,
		EndlessWeightBonusMult = endlessWeightMult,
		EndlessHugeSecretMult = endlessHugeSecretMult,
		Claimed = false,
	}

	-- Grant AntiCheat exemption for the full vertical Space Ascent (no premature landing clamp while rising!)
	local antiCheat = getOptionalService("AntiCheatService")
	if antiCheat and typeof(antiCheat.GrantExemptionWindow) == "function" then
		pcall(
			antiCheat.GrantExemptionWindow,
			player,
			"InSkyDrop",
			duration + apexHoldSeconds + GameConfig.DropInDuration + 1.5,
			nil
		)
	end

	-- Fire Space-Jump vertical ascent payload to client SkyBiomeController!
	if skyLaunchApprovedRemote and player.Parent == Players then
		skyLaunchApprovedRemote:FireClient(player, {
			LaunchId = myLaunchId,
			StartPos = root.Position,
			ColumnCenter = GameConfig.WorldCoordinates.SkyRingCenter,
			TargetApexY = targetApexY,
			Duration = duration,
			TimingLabel = timingLabel,
			TimingMultiplier = timingMult,
			JumpPower = jumpPower,
			BiomeName = activeSkyLaunches[player].BiomeName,
			Stage = stage,
			RewardRarity = rewardRarity,
			LuckyUpgrade = luckyUpgrade,
			BaseRarity = biome.RewardRarity,
			UpgradeRarity = biome.UpgradeRarity,
			UpgradeChance = upgradeChance,
			EndlessDeepSpaceTiers = endlessTiers,
			EndlessWeightBonusMult = endlessWeightMult,
			EndlessHugeSecretMult = endlessHugeSecretMult,
		})
	end

	-- Automatic server fallback claim in case client doesn't fire RequestClaimApexEgg
	task.delay(duration + apexHoldSeconds + EggGambleConfig.ServerClaimGraceSeconds, function()
		if not shuttingDown and player.Parent == Players then
			completeApexEggClaim(player, myLaunchId)
		end
	end)
end

local function handleEmptyReturnRequest(player: Player)
	-- Strictly reject carriers! Only empty players can use EmptyReturnPad
	if carriedEggs[player] ~= nil then
		return
	end
	local root = getCharacterRoot(player)
	if not root then
		return
	end
	local pad = findNearestTaggedPad(Remotes.Tags.EmptyReturnPad, root.Position, PAD_MAX_DIST_STUDS)
	if not pad then
		return
	end

	local homeCf = PlotAndEconomyService.GetPlotSpawnCFrame(player)
	if homeCf and player.Character then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		player.Character:PivotTo(homeCf)
	end
	CollisionService.SetPlayerSafeZone(player)
end

local function handleInterceptRequest(player: Player)
	-- Strictly reject carriers! Chasers only + 4s cooldown
	if carriedEggs[player] ~= nil then
		return
	end
	local now = os.clock()
	if (now - (lastInterceptAt[player] or 0)) < GameConfig.InterceptCooldownSeconds then
		return
	end
	local root = getCharacterRoot(player)
	if not root then
		return
	end
	local pad =
		findNearestTaggedPad(Remotes.Tags.ChaserInterceptPad, root.Position, PAD_MAX_DIST_STUDS)
	if not pad then
		return
	end

	lastInterceptAt[player] = now
	CollisionService.SetPlayerInRun(player)

	local rawSector = pad:GetAttribute("TargetSector")
	local targetSector = if isFiniteNumber(rawSector)
			and math.floor(rawSector :: number) == 3
		then 3
		else 1
	local targetCf = getInterceptTargetCFrame(targetSector)

	local antiCheat = getOptionalService("AntiCheatService")
	if antiCheat and typeof(antiCheat.GrantExemptionWindow) == "function" then
		pcall(
			antiCheat.GrantExemptionWindow,
			player,
			"InterceptLaunch",
			GameConfig.InterceptLaunchDuration + 0.65,
			targetCf.Position
		)
	end

	if interceptApprovedRemote and player.Parent == Players then
		interceptApprovedRemote:FireClient(player, {
			StartPos = root.Position,
			TargetPos = targetCf.Position,
			Duration = GameConfig.InterceptLaunchDuration,
			TargetSector = targetSector,
		})
	end

	-- Fallback server placement after launch duration in case client has no custom Bezier mover yet
	task.delay(GameConfig.InterceptLaunchDuration + 0.08, function()
		if player.Parent ~= Players or not player.Character then
			return
		end
		local r = getCharacterRoot(player)
		if r and (r.Position - targetCf.Position).Magnitude > 90 then
			player.Character:PivotTo(targetCf)
		end
	end)
end

-- [DEV 1] Zero-Trust Live PvP Intercept Teleport from INTERCEPT ALERT! banner!
local function handleLiveInterceptAlertClick(player: Player, payload: unknown)
	local now = os.clock()
	if
		carriedEggs[player] ~= nil
		or activeSkyLaunches[player] ~= nil
		or player:GetAttribute("IsInFTUE") == true
		or player:GetAttribute("CapturedByGuard") ~= nil
	then
		return
	end
	if (now - (lastLiveInterceptAt[player] or 0)) < getInterceptCooldownFor(player) then
		return
	end
	local requesterRoot = getCharacterRoot(player)
	if not requesterRoot then
		return
	end

	if danceSessions[player] ~= nil then
		stopDanceTraining(player, false)
	end

	local requestedUserId: number? = nil
	if typeof(payload) == "table" then
		local rawId = (payload :: { [string]: unknown }).TargetUserId
		if isFiniteNumber(rawId) then
			requestedUserId = math.floor(rawId :: number)
		end
	end

	local targetPlayer: Player? = nil
	local targetState: CarriedEggState? = nil
	if requestedUserId then
		local p = Players:GetPlayerByUserId(requestedUserId)
		if p and p ~= player and carriedEggs[p] and isEpicPlusRarity(carriedEggs[p].Rarity) then
			targetPlayer = p
			targetState = carriedEggs[p]
		end
	else
		local bestRank = 0
		for carrier, st in carriedEggs do
			if carrier ~= player and isEpicPlusRarity(st.Rarity) then
				local rank = table.find(EggConfig.Order, st.Rarity) or 0
				if rank > bestRank then
					bestRank = rank
					targetPlayer = carrier
					targetState = st
				end
			end
		end
	end

	local function notifyTooLate(msg: string)
		if heistAlertRemote and player.Parent == Players then
			heistAlertRemote:FireClient(player, {
				Kind = "EggExtracted",
				PlayerName = player.DisplayName,
				Rarity = "Common",
				Message = msg,
				AccentColor = Color3.fromRGB(255, 145, 75),
			})
		end
	end

	if
		not targetPlayer
		or not targetState
		or targetPlayer:GetAttribute("IsInFTUE") == true
		or not CollisionService.IsPlayerInRun(targetPlayer)
	then
		notifyTooLate("Too late — target escaped!")
		return
	end

	local targetRoot = getCharacterRoot(targetPlayer)
	if not targetRoot then
		notifyTooLate("Too late — target escaped!")
		return
	end

	local endGateZ = getMythicEndGateZ()
	if
		isPositionInsideNoCampZone(targetRoot.Position)
		or targetRoot.Position.Z <= (endGateZ + GameConfig.InterceptEndGateProtectStuds)
	then
		notifyTooLate("Too late — target reached the safe extraction threshold!")
		return
	end

	local threatSvc = getOptionalService("ThreatDirectorService")
	local spawnPos: Vector3? = nil
	if
		threatSvc
		and typeof(threatSvc.FindClosestWaypointIndex) == "function"
		and typeof(threatSvc.GetWaypointData) == "function"
		and typeof(threatSvc.GetWaypointCount) == "function"
	then
		local wpCount = threatSvc.GetWaypointCount() :: number
		if wpCount > 0 then
			local baseIdx = threatSvc.FindClosestWaypointIndex(targetRoot.Position) :: number
			local stepAhead = launchRng:NextInteger(4, 7)
			local chosenIdx = math.clamp(baseIdx + stepAhead, 1, wpCount)
			for offset = 0, 5 do
				local probeIdx = math.clamp(chosenIdx - offset, 1, wpCount)
				local wp = threatSvc.GetWaypointData(probeIdx)
				if wp then
					local candidate = Vector3.new(wp.Pos.X, wp.FloorY + 4.0, wp.Pos.Z)
					if
						not isPositionInsideNoCampZone(candidate)
						and candidate.Z > (endGateZ + 32)
					then
						spawnPos = candidate
						break
					end
				end
			end
		end
	end

	if not spawnPos then
		local fallbackZ = math.max(endGateZ + 60, targetRoot.Position.Z - 75)
		spawnPos =
			Vector3.new(targetRoot.Position.X, math.max(26, targetRoot.Position.Y + 2), fallbackZ)
	end

	lastLiveInterceptAt[player] = now
	CollisionService.SetPlayerInRun(player)

	local finalPos = spawnPos :: Vector3
	local faceTarget = Vector3.new(targetRoot.Position.X, finalPos.Y, targetRoot.Position.Z)
	local spawnCf = if (faceTarget - finalPos).Magnitude > 0.5
		then CFrame.lookAt(finalPos, faceTarget)
		else CFrame.new(finalPos)

	local antiCheat = getOptionalService("AntiCheatService")
	if antiCheat and typeof(antiCheat.RegisterAuthorizedTeleport) == "function" then
		pcall(antiCheat.RegisterAuthorizedTeleport, player, finalPos, 1.0)
	elseif antiCheat and typeof(antiCheat.GrantExemptionWindow) == "function" then
		pcall(antiCheat.GrantExemptionWindow, player, "InterceptLaunch", 1.0, finalPos)
	end

	requesterRoot.AssemblyLinearVelocity = Vector3.zero
	requesterRoot.AssemblyAngularVelocity = Vector3.zero
	if player.Character then
		player.Character:PivotTo(spawnCf)
	end

	player:SetAttribute("InterceptSettleUntil", now + GameConfig.InterceptSpawnSettleSeconds)

	if heistAlertRemote and player.Parent == Players then
		heistAlertRemote:FireClient(player, {
			Kind = "EggPickedUp",
			PlayerName = targetPlayer.DisplayName,
			Rarity = targetState.Rarity,
			Message = string.format(
				"INTERCEPTED AHEAD OF %s! HIT THEM WITH CARROT BAT!",
				string.upper(targetPlayer.DisplayName)
			),
			AccentColor = GameConfig.Colors.ChaserInterceptPad,
		})
	end
end

local function bindPadTouch(inst: Instance, kind: "EmptyReturn" | "Intercept" | "PlotTraining")
	if not inst:IsA("BasePart") or padJanitors[inst] then
		return
	end
	local pJan = Janitor.new()
	padJanitors[inst] = pJan

	pJan:Add(inst.Touched:Connect(function(hit: BasePart)
		local model = hit.Parent
		if not model or not model:IsA("Model") then
			return
		end
		local player = Players:GetPlayerFromCharacter(model)
		if not player then
			return
		end
		if kind == "EmptyReturn" then
			handleEmptyReturnRequest(player)
		elseif kind == "PlotTraining" then
			tryStartDanceTraining(player, inst)
		else
			handleInterceptRequest(player)
		end
	end))
end

local function unbindPad(inst: Instance)
	local pJan = padJanitors[inst]
	if pJan then
		pJan:Destroy()
		padJanitors[inst] = nil
	end
end

function BounceAndEggService.Init()
	if initialized then
		return
	end
	initialized = true

	skyDropApprovedRemote = Remotes.GetEvent(Remotes.EventNames.SkyDropApproved)
	skyLaunchApprovedRemote = Remotes.GetEvent(Remotes.EventNames.SkyLaunchApproved)
	powerTrainedRemote = Remotes.GetEvent(Remotes.EventNames.PowerTrained)
	trainingSessionChangedRemote = Remotes.GetEvent(Remotes.EventNames.TrainingSessionChanged)
	danceOverdriveSyncRemote = Remotes.GetEvent(Remotes.EventNames.DanceOverdriveSync)
	interceptApprovedRemote = Remotes.GetEvent(Remotes.EventNames.InterceptApproved)
	carriedEggSyncRemote = Remotes.GetEvent(Remotes.EventNames.CarriedEggSync)
	heistAlertRemote = Remotes.GetEvent(Remotes.EventNames.HeistAlert)
	interceptAlertRemote = Remotes.GetEvent(Remotes.EventNames.InterceptAlert)
	mythicTimerSyncRemote = Remotes.GetEvent(Remotes.EventNames.MythicTimerSync)

	local reqBounce = Remotes.GetEvent(Remotes.EventNames.RequestBounceLaunch)
	local reqTrain = Remotes.GetEvent(Remotes.EventNames.RequestTrainPower)
	local reqStopTrain = Remotes.GetEvent(Remotes.EventNames.RequestStopTraining)
	local reqDanceBoost = Remotes.GetEvent(Remotes.EventNames.RequestDanceBoostClick)
	local reqClaimApex = Remotes.GetEvent(Remotes.EventNames.RequestClaimApexEgg)
	local reqReturn = Remotes.GetEvent(Remotes.EventNames.RequestEmptyReturn)
	local reqIntercept = Remotes.GetEvent(Remotes.EventNames.RequestInterceptLaunch)
	local reqLiveIntercept = Remotes.GetEvent(Remotes.EventNames.RequestIntercept)
	local reqPickup = Remotes.GetEvent(Remotes.EventNames.RequestPickupEgg)

	globalJanitor:Add(reqBounce.OnServerEvent:Connect(function(player: Player, payload: unknown)
		local alpha: unknown = if typeof(payload) == "table"
			then (payload :: { [string]: unknown }).ChargeAlpha
			else payload
		handleBounceRequest(player, alpha)
	end))
	globalJanitor:Add(reqTrain.OnServerEvent:Connect(function(player: Player)
		handleTrainPowerRequest(player)
	end))
	globalJanitor:Add(reqStopTrain.OnServerEvent:Connect(function(player: Player)
		stopDanceTraining(player, true)
	end))
	globalJanitor:Add(reqDanceBoost.OnServerEvent:Connect(function(player: Player)
		handleDanceBoostClick(player)
	end))
	globalJanitor:Add(reqClaimApex.OnServerEvent:Connect(function(player: Player, payload: unknown)
		local launchId = if typeof(payload) == "table"
			then (payload :: { [string]: unknown }).LaunchId
			else payload
		if isFiniteNumber(launchId) then
			completeApexEggClaim(player, math.floor(launchId :: number))
		end
	end))
	globalJanitor:Add(reqReturn.OnServerEvent:Connect(function(player: Player)
		handleEmptyReturnRequest(player)
	end))
	globalJanitor:Add(reqIntercept.OnServerEvent:Connect(function(player: Player)
		handleInterceptRequest(player)
	end))
	globalJanitor:Add(
		reqLiveIntercept.OnServerEvent:Connect(function(player: Player, payload: unknown)
			handleLiveInterceptAlertClick(player, payload)
		end)
	)
	globalJanitor:Add(reqPickup.OnServerEvent:Connect(function(player: Player, payload: unknown)
		local eggId = if typeof(payload) == "table"
			then (payload :: { [string]: unknown }).EggId
			else payload
		if typeof(eggId) == "string" then
			BounceAndEggService.TryPickupSkyEgg(player, eggId)
		end
	end))
end

function BounceAndEggService.Start()
	for _, inst in CollectionService:GetTagged(Remotes.Tags.EmptyReturnPad) do
		bindPadTouch(inst, "EmptyReturn")
	end
	for _, inst in CollectionService:GetTagged(Remotes.Tags.ChaserInterceptPad) do
		bindPadTouch(inst, "Intercept")
	end
	for _, inst in CollectionService:GetTagged(Remotes.Tags.PlotTrainingPad) do
		bindPadTouch(inst, "PlotTraining")
	end
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal(Remotes.Tags.PlotTrainingPad)
			:Connect(function(inst)
				bindPadTouch(inst, "PlotTraining")
			end)
	)
	globalJanitor:Add(
		CollectionService:GetInstanceRemovedSignal(Remotes.Tags.PlotTrainingPad):Connect(unbindPad)
	)

	-- Continuous automatic Dance-Training loop while players are locked on their PlotTrainingPad!
	globalJanitor:Add(RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for player, session in danceSessions do
			if
				player.Parent ~= Players
				or carriedEggs[player] ~= nil
				or activeSkyLaunches[player] ~= nil
			then
				stopDanceTraining(player, false)
				continue
			end
			local root = getCharacterRoot(player)
			if not root then
				stopDanceTraining(player, false)
				continue
			end
			local char = player.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			if hum then
				hum.WalkSpeed = 0
				hum.JumpHeight = 0
			end
			local tickInterval = if isPlayerInDanceOverdrive(player)
				then SkyBiomeConfig.DanceTickSeconds * DANCE_OVERDRIVE_TICK_SCALE
				else SkyBiomeConfig.DanceTickSeconds
			if (now - session.LastTickAt) >= tickInterval then
				session.LastTickAt = now
				awardTrainingRep(player, true)
			end
		end
		-- Auto-expire Overdrive attributes cleanly when timer finishes
		for player, untilAt in danceOverdriveUntil do
			if now >= untilAt then
				clearDanceOverdrive(player)
			end
		end
	end))
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal(Remotes.Tags.EmptyReturnPad):Connect(function(inst)
			bindPadTouch(inst, "EmptyReturn")
		end)
	)
	globalJanitor:Add(
		CollectionService:GetInstanceRemovedSignal(Remotes.Tags.EmptyReturnPad):Connect(unbindPad)
	)
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal(Remotes.Tags.ChaserInterceptPad)
			:Connect(function(inst)
				bindPadTouch(inst, "Intercept")
			end)
	)
	globalJanitor:Add(
		CollectionService:GetInstanceRemovedSignal(Remotes.Tags.ChaserInterceptPad)
			:Connect(unbindPad)
	)

	-- Spawn eggs on all existing & newly added EggSpawnAnchors
	for _, inst in CollectionService:GetTagged(Remotes.Tags.EggSpawnAnchor) do
		if inst:IsA("BasePart") then
			spawnEggAtAnchor(inst)
		end
	end
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal(Remotes.Tags.EggSpawnAnchor):Connect(function(inst)
			if inst:IsA("BasePart") then
				spawnEggAtAnchor(inst)
			end
		end)
	)

	-- Periodic Global Mythic Timer broadcast & Lobby board update
	globalJanitor:Add(task.spawn(function()
		while not shuttingDown do
			local remaining = if mythicActive
				then 0
				else math.max(0, nextMythicSpawnAt - os.clock())
			updateMythicLobbyBoard(remaining, mythicActive)
			if mythicTimerSyncRemote then
				mythicTimerSyncRemote:FireAllClients({
					RemainingSeconds = remaining,
					IsActive = mythicActive,
				})
			end
			task.wait(MYTHIC_SYNC_INTERVAL)
		end
	end))
end

function BounceAndEggService.OnPlayerAdded(player: Player)
	player:SetAttribute("CarriedEggShields", 0)
	player:SetAttribute("CarriedEggMaxShields", 0)
	-- Sync existing carriers to the joining player
	if carriedEggSyncRemote then
		for carrier, state in carriedEggs do
			carriedEggSyncRemote:FireClient(player, {
				UserId = carrier.UserId,
				State = state,
			})
		end
	end
end

function BounceAndEggService.OnPlayerRemoving(player: Player)
	-- Note: CombatAndStealService handles Combat Log egg drop BEFORE cleanup if carrier left;
	-- ensure any lingering visual janitor or locks are cleaned up cleanly.
	lastBounceAt[player] = nil
	lastTrainAt[player] = nil
	lastInterceptAt[player] = nil
	lastLiveInterceptAt[player] = nil
	activeSkyLaunches[player] = nil
	local leavingSession = danceSessions[player]
	if leavingSession and leavingSession.Pad.Parent then
		updatePadPartySign(leavingSession.Pad, 1, 0)
	end
	danceSessions[player] = nil
	danceExitCooldownUntil[player] = nil
	danceOverdriveUntil[player] = nil
	danceOverdriveCombo[player] = nil
	lastDanceBoostClickAt[player] = nil
	carriedLocks[player] = nil

	local cJan = carriedJanitors[player]
	if cJan then
		cJan:Destroy()
		carriedJanitors[player] = nil
	end
end

function BounceAndEggService.OnShutdown()
	shuttingDown = true
	globalJanitor:Cleanup()
	for inst, pJan in padJanitors do
		pJan:Destroy()
		padJanitors[inst] = nil
	end
	for _, entry in activeSkyEggs do
		entry.Janitor:Destroy()
	end
	table.clear(activeSkyEggs)
	table.clear(anchorToEggId)
	for player, cJan in carriedJanitors do
		cJan:Destroy()
		carriedJanitors[player] = nil
	end
	table.clear(carriedEggs)
	for pad, bb in partyBillboards do
		if bb.Parent then
			bb:Destroy()
		end
		partyBillboards[pad] = nil
	end
end

return table.freeze(BounceAndEggService)
