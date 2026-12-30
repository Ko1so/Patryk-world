--!strict
-- [M15 DEV 1] CheckpointDifficultyService (Order = 35)
-- Automatic 5-Checkpoint Progressive Difficulty Curve (1 Jump Pad, 1 Track — NO difficulty buttons!):
--   - Dynamically adapts to live EscapeTrack dimensions (works on both 3,000m and 9,000m tracks!)
--   - Segment 1 (Bronze): Calm, forgiving main lane (zero moving hazards)
--   - Segment 2 (Silver): Smoothly oscillating laser SlideGates (BulkMoveTo, always >= safe slide height)
--   - Segment 3 (Gold):   Faster SlideGates + telegraphed 0.85s environmental pulse pads + side-lane Golden Kapustochkas
--   - Segment 4 (Diamond): Dense telegraphed 0.80s pulse pads + faster rhythms + high-risk side Kapustochkas
--   - Segment 5 (Mythic): Max rhythm density & adrenaline push to Mythic End Gate
-- Zero per-frame allocations in Heartbeat; zero edits to EscapeTrackWorldBuilder (0% merge conflict!).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

type OscillatingSlide = {
	Part: BasePart,
	BaseCFrame: CFrame,
	Amp: number,
	Hz: number,
	Phase: number,
}

type PulseHazard = {
	Segment: number,
	Ring: Part,
	Core: Part,
	Pos: Vector3,
	CycleSeconds: number,
	WarnSeconds: number,
	PhaseOffset: number,
	LastState: number, -- 0 = idle, 1 = warn, 2 = active
}

local BULK_STEP_INTERVAL = 1 / 30
local PLAYER_CHECK_INTERVAL = 0.12
local PULSE_ACTIVE_SECONDS = 0.60
local PULSE_HIT_RADIUS_XZ = 6.5
local PULSE_HIT_HEIGHT_Y = 4.6
local PULSE_IMMUNITY_SECONDS = 1.4
local PORTAL_SAFE_CLEARANCE = 85
local TRACK_HAZARD_MIN_SPACING_STUDS = 40
local TRACK_HAZARD_TAG = "TrackHazardPoint"

local COLOR_IDLE = Color3.fromRGB(70, 56, 84)
local COLOR_WARN = Color3.fromRGB(255, 208, 48)
local COLOR_ACTIVE = Color3.fromRGB(255, 58, 92)

local globalJanitor = Janitor.new()
local trackJanitor = Janitor.new()

local oscillatingSlides: { OscillatingSlide } = {}
local slidePartsScratch: { BasePart } = {}
local slideCFramesScratch: { CFrame } = {}
local pulseHazards: { PulseHazard } = {}
local lastPulseHitAt: { [Player]: number } = {}
local lastReportedSegment: { [Player]: number } = {}

local combatFeedbackRemote: RemoteEvent? = nil
local cachedGateInterval = GameConfig.GATE_INTERVAL_STUDS
local initialized = false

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

local function refreshTrackMetrics(): number
	local world = Workspace:FindFirstChild("World")
	local track = if world then world:FindFirstChild("EscapeTrack") else nil
	if track then
		local rawInterval = track:GetAttribute("GateIntervalStuds")
		if typeof(rawInterval) == "number" and rawInterval >= 200 then
			cachedGateInterval = rawInterval
			return cachedGateInterval
		end
		local rawTotal = track:GetAttribute("TrackTotalLengthStuds")
		if typeof(rawTotal) == "number" and rawTotal >= 1000 then
			cachedGateInterval = rawTotal / 5
			return cachedGateInterval
		end
	end
	cachedGateInterval = GameConfig.GATE_INTERVAL_STUDS
	return cachedGateInterval
end

local function getSegmentForZ(posZ: number): number
	local dist = math.max(0, GameConfig.WorldCoordinates.DropInStart.Z - posZ)
	return math.clamp(math.floor(dist / math.max(100, cachedGateInterval)) + 1, 1, 5)
end

local function isNearAnyPortalOrNoCamp(pos: Vector3): boolean
	for _, portal in CollectionService:GetTagged(Remotes.Tags.ExtractionPortal) do
		if portal:IsA("BasePart") and portal.Parent then
			if (portal.Position - pos).Magnitude < PORTAL_SAFE_CLEARANCE then
				return true
			end
		end
	end
	for _, zone in CollectionService:GetTagged(Remotes.Tags.NoCampZone) do
		if zone:IsA("BasePart") and zone.Parent then
			if (zone.Position - pos).Magnitude < 36 then
				return true
			end
		end
	end
	for _, hazard in CollectionService:GetTagged(TRACK_HAZARD_TAG) do
		local hPos: Vector3? = nil
		if hazard:IsA("BasePart") and hazard.Parent then
			hPos = hazard.Position
		elseif hazard:IsA("Model") and hazard.Parent then
			local pp = hazard.PrimaryPart or hazard:FindFirstChildWhichIsA("BasePart")
			if pp then
				hPos = pp.Position
			end
		end
		if hPos and (hPos - pos).Magnitude < TRACK_HAZARD_MIN_SPACING_STUDS then
			return true
		end
	end
	return false
end

local function createPulseHazardVisual(
	parent: Instance,
	pos: Vector3,
	segment: number,
	cycleSec: number,
	warnSec: number,
	phaseOffset: number
): PulseHazard
	local ring = Instance.new("Part")
	ring.Name = string.format("CheckpointPulseRing_S%d", segment)
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.45, PULSE_HIT_RADIUS_XZ * 2, PULSE_HIT_RADIUS_XZ * 2)
	ring.CFrame = CFrame.new(pos + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Material = Enum.Material.Neon
	ring.Color = COLOR_IDLE
	ring.Transparency = 0.72
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Parent = parent

	local core = Instance.new("Part")
	core.Name = string.format("CheckpointPulseCore_S%d", segment)
	core.Shape = Enum.PartType.Cylinder
	core.Size = Vector3.new(0.65, PULSE_HIT_RADIUS_XZ * 1.15, PULSE_HIT_RADIUS_XZ * 1.15)
	core.CFrame = CFrame.new(pos + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, 0, math.rad(90))
	core.Material = Enum.Material.Neon
	core.Color = COLOR_IDLE
	core.Transparency = 0.80
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.CastShadow = false
	core.Parent = parent

	return {
		Segment = segment,
		Ring = ring,
		Core = core,
		Pos = pos,
		CycleSeconds = cycleSec,
		WarnSeconds = warnSec,
		PhaseOffset = phaseOffset,
		LastState = -1,
	}
end

local function spawnBonusSideLettuce(parent: Instance, idx: number, pos: Vector3)
	local model = Instance.new("Model")
	model.Name = string.format("CheckpointBonusLettuce_%02d", idx)
	model:SetAttribute("NodeId", model.Name)
	model:SetAttribute("IsGolden", true)
	model:SetAttribute("Value", 3)
	model.Parent = parent

	local core = Instance.new("Part")
	core.Name = "LettuceCore"
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.new(2.6, 2.4, 2.6)
	core.CFrame = CFrame.new(pos)
	core.Color = Color3.fromRGB(255, 224, 72)
	core.Material = Enum.Material.Neon
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CastShadow = false
	core.Parent = model
	model.PrimaryPart = core

	CollectionService:AddTag(model, "Kapustochka")
end

local function rebuildDynamicDifficulty()
	trackJanitor:Cleanup()
	table.clear(oscillatingSlides)
	table.clear(slidePartsScratch)
	table.clear(slideCFramesScratch)
	table.clear(pulseHazards)

	local world = Workspace:FindFirstChild("World")
	if not world then
		return
	end
	refreshTrackMetrics()

	-- 1. Cache Silver..Mythic SlideGates for smooth BulkMoveTo oscillation (Bronze stays 100% calm)
	local slidePhaseIndex = 0
	for _, inst in CollectionService:GetTagged(Remotes.Tags.SlideGate) do
		if not inst:IsA("BasePart") or not inst.Parent then
			continue
		end
		local seg = getSegmentForZ(inst.Position.Z)
		local tier = GameConfig.CheckpointDifficultyTiers[seg]
		if tier and tier.SlideOscillationAmp > 0 and tier.SlideOscillationHz > 0 then
			slidePhaseIndex += 1
			table.insert(oscillatingSlides, {
				Part = inst,
				BaseCFrame = inst.CFrame,
				Amp = tier.SlideOscillationAmp,
				Hz = tier.SlideOscillationHz,
				Phase = slidePhaseIndex * 1.15,
			})
			table.insert(slidePartsScratch, inst)
			table.insert(slideCFramesScratch, inst.CFrame)
		end
	end

	-- 2. Place Gold..Mythic telegraphed environmental pulse pads & Silver..Mythic bonus side Kapustochkas
	local wpFolder = world:FindFirstChild("TrackWaypoints")
	if not wpFolder then
		return
	end

	local nodesBySegment: { [number]: { { Order: number, Pos: Vector3, FloorY: number } } } = {
		[1] = {},
		[2] = {},
		[3] = {},
		[4] = {},
		[5] = {},
	}
	for _, child in wpFolder:GetChildren() do
		if not child:IsA("BasePart") then
			continue
		end
		local rawOrder = child:GetAttribute("Order")
		local order = if typeof(rawOrder) == "number" then math.floor(rawOrder) else 0
		if order <= 4 then
			continue
		end
		if child:GetAttribute("Action") ~= "Run" then
			continue
		end
		local rawFloor = child:GetAttribute("FloorY")
		local floorY = if typeof(rawFloor) == "number" then rawFloor else child.Position.Y
		local groundPos = Vector3.new(child.Position.X, floorY, child.Position.Z)
		if isNearAnyPortalOrNoCamp(groundPos) then
			continue
		end
		local seg = getSegmentForZ(groundPos.Z)
		table.insert(nodesBySegment[seg], {
			Order = order,
			Pos = groundPos,
			FloorY = floorY,
		})
	end

	local dynamicFolder = Instance.new("Folder")
	dynamicFolder.Name = "M15_CheckpointDifficulty"
	dynamicFolder.Parent = world
	trackJanitor:Add(dynamicFolder)

	local bonusIdx = 0
	for seg = 2, 5 do
		local tier = GameConfig.CheckpointDifficultyTiers[seg]
		local list = nodesBySegment[seg]
		if not tier or #list < 3 then
			continue
		end
		table.sort(list, function(a, b)
			return a.Order < b.Order
		end)

		-- Spawn evenly spaced telegraphed pulse pads (Segments 3..5: Gold, Diamond, Mythic)
		local hazardCount = math.min(tier.PulseHazardCount, math.floor(#list / 3))
		if hazardCount > 0 and tier.PulseCycleSeconds > 0 then
			local step = math.max(1, math.floor(#list / (hazardCount + 1)))
			for i = 1, hazardCount do
				local node = list[math.min(#list, i * step)]
				if node then
					local phaseOffset = (i - 1)
						* (tier.PulseCycleSeconds / math.max(1, hazardCount))
					local hazard = createPulseHazardVisual(
						dynamicFolder,
						node.Pos,
						seg,
						tier.PulseCycleSeconds,
						tier.PulseWarnSeconds,
						phaseOffset
					)
					table.insert(pulseHazards, hazard)
				end
			end
		end

		-- Spawn high-risk/high-reward side-lane Golden Kapustochkas (Segments 2..5)
		local bonusCount = math.min(tier.BonusLettuceCount, math.floor(#list / 2))
		if bonusCount > 0 then
			local step = math.max(1, math.floor(#list / (bonusCount + 1)))
			for i = 1, bonusCount do
				local pickIdx = math.clamp(i * step + 1, 1, #list)
				local node = list[pickIdx]
				if node then
					bonusIdx += 1
					local sideSign = if (bonusIdx % 2) == 0 then 1 else -1
					local bonusPos = node.Pos + Vector3.new(sideSign * 10.5, 3.6, 0)
					spawnBonusSideLettuce(dynamicFolder, bonusIdx, bonusPos)
				end
			end
		end
	end
end

local function stepDynamicObstacles(now: number)
	-- 1. BulkMoveTo oscillating Silver..Mythic SlideGates (always moves UP >= 0 so mobile slide stays 100% passable!)
	local slideCount = #oscillatingSlides
	if slideCount > 0 then
		local validCount = 0
		for i = 1, slideCount do
			local item = oscillatingSlides[i]
			if item.Part.Parent then
				validCount += 1
				local wave = 0.5 + 0.5 * math.sin(now * item.Hz * math.pi * 2 + item.Phase)
				slidePartsScratch[validCount] = item.Part
				slideCFramesScratch[validCount] = item.BaseCFrame
					+ Vector3.new(0, wave * item.Amp, 0)
			end
		end
		if validCount > 0 then
			-- Trim trailing slots only if parts were destroyed
			for j = #slidePartsScratch, validCount + 1, -1 do
				slidePartsScratch[j] = nil
				slideCFramesScratch[j] = nil
			end
			Workspace:BulkMoveTo(
				slidePartsScratch,
				slideCFramesScratch,
				Enum.BulkMoveMode.FireCFrameChanged
			)
		end
	end

	-- 2. Update telegraphed pulse hazard visual states (Idle -> 0.8s Warn -> 0.6s Active)
	for i = 1, #pulseHazards do
		local h = pulseHazards[i]
		if not h.Ring.Parent then
			continue
		end
		local cycleT = (now + h.PhaseOffset) % h.CycleSeconds
		local warnStart = math.max(0, h.CycleSeconds - h.WarnSeconds - PULSE_ACTIVE_SECONDS)
		local activeStart = math.max(0, h.CycleSeconds - PULSE_ACTIVE_SECONDS)

		local state = 0
		if cycleT >= activeStart then
			state = 2
		elseif cycleT >= warnStart then
			state = 1
		end

		if state ~= h.LastState then
			h.LastState = state
			if state == 2 then
				h.Ring.Color = COLOR_ACTIVE
				h.Ring.Transparency = 0.12
				h.Core.Color = COLOR_ACTIVE
				h.Core.Transparency = 0.15
			elseif state == 1 then
				h.Ring.Color = COLOR_WARN
				h.Ring.Transparency = 0.28
				h.Core.Color = COLOR_WARN
				h.Core.Transparency = 0.42
			else
				h.Ring.Color = COLOR_IDLE
				h.Ring.Transparency = 0.72
				h.Core.Color = COLOR_IDLE
				h.Core.Transparency = 0.80
			end
		end
	end
end

local function stepPlayerSegmentAndHazards(now: number)
	for _, player in Players:GetPlayers() do
		local inRun = player:GetAttribute("InRunZone") == true
		if not inRun then
			if (lastReportedSegment[player] or 0) ~= 0 then
				lastReportedSegment[player] = 0
				player:SetAttribute("CurrentTrackSegment", 0)
				player:SetAttribute("CurrentSegmentLabel", "")
			end
			continue
		end

		local root = getCharacterRoot(player)
		if not root then
			continue
		end

		local pPos = root.Position
		local seg = getSegmentForZ(pPos.Z)
		if lastReportedSegment[player] ~= seg then
			lastReportedSegment[player] = seg
			local tier = GameConfig.CheckpointDifficultyTiers[seg]
			player:SetAttribute("CurrentTrackSegment", seg)
			player:SetAttribute("CurrentSegmentLabel", if tier then tier.Label else "BRONZE")
		end

		-- FTUE runners & invulnerable runners are protected from environmental pulse stumble
		if
			player:GetAttribute("IsInFTUE") == true
			or (now - (lastPulseHitAt[player] or 0)) < PULSE_IMMUNITY_SECONDS
		then
			continue
		end

		for i = 1, #pulseHazards do
			local h = pulseHazards[i]
			if h.LastState ~= 2 or h.Segment ~= seg then
				continue
			end
			local dx = pPos.X - h.Pos.X
			local dz = pPos.Z - h.Pos.Z
			local dy = pPos.Y - h.Pos.Y
			if
				(dx * dx + dz * dz) <= (PULSE_HIT_RADIUS_XZ * PULSE_HIT_RADIUS_XZ)
				and dy >= -2.0
				and dy <= PULSE_HIT_HEIGHT_Y
			then
				lastPulseHitAt[player] = now
				-- Per CONTRACTS.md: never mutate runner velocity from server; ParkourEngine handles ApplyHazardHit!
				if combatFeedbackRemote and player.Parent == Players then
					combatFeedbackRemote:FireClient(player, {
						Kind = "CheckpointHazardHit",
						HitPosition = h.Pos,
					})
				end
				break
			end
		end
	end
end

local CheckpointDifficultyService = {
	Order = 35,
}

function CheckpointDifficultyService.GetSegmentForPosition(pos: Vector3): number
	return getSegmentForZ(pos.Z)
end

function CheckpointDifficultyService.Init()
	if initialized then
		return
	end
	initialized = true
	combatFeedbackRemote = Remotes.GetEvent(Remotes.EventNames.CombatFeedback)
end

function CheckpointDifficultyService.Start()
	rebuildDynamicDifficulty()

	local world = Workspace:FindFirstChild("World")
	if world then
		globalJanitor:Add(world.ChildAdded:Connect(function(child: Instance)
			if child.Name == "TrackWaypoints" or child.Name == "EscapeTrack" then
				task.delay(0.5, rebuildDynamicDifficulty)
			end
		end))
	end

	local bulkAccum = 0
	local playerAccum = 0
	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		bulkAccum += dt
		if bulkAccum >= BULK_STEP_INTERVAL then
			bulkAccum = 0
			stepDynamicObstacles(now)
		end

		playerAccum += dt
		if playerAccum >= PLAYER_CHECK_INTERVAL then
			playerAccum = 0
			stepPlayerSegmentAndHazards(now)
		end
	end))
end

function CheckpointDifficultyService.OnPlayerRemoving(player: Player)
	lastPulseHitAt[player] = nil
	lastReportedSegment[player] = nil
end

function CheckpointDifficultyService.OnShutdown()
	globalJanitor:Cleanup()
	trackJanitor:Cleanup()
	table.clear(oscillatingSlides)
	table.clear(slidePartsScratch)
	table.clear(slideCFramesScratch)
	table.clear(pulseHazards)
	table.clear(lastPulseHitAt)
	table.clear(lastReportedSegment)
end

return table.freeze(CheckpointDifficultyService)
