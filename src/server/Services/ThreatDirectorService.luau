--!strict
-- Lane C (JUOKSU Server): ThreatDirectorService (Order = 34)
-- 100% Physics-Free CFrame AI Guard Director (ZERO PathfindingService, ZERO Humanoids!).
--   - Dynamic player-count scaling on egg pickup:
--       1-2 players -> EggConfig.SoloGuardCount (1..3) guards staggered 1.4s behind carrier
--       3+  players -> 1 guard for every carrier
--   - M12-18 rage: every gate passed makes the hares faster and may add one to the pack
--       (GameConfig.AIGuardRage, at most 3 / 2 / 1 per carrier with 1-2 / 3-6 / 7+ players)
--   - CFrame spline advancement along Workspace/World/TrackWaypoints (Node_1..45)
--   - DirectChase intercept (<= 24 studs + clear Raycast)
--   - M12-12 strike: Windup (dodge window) -> Swing -> ApplyAIGuardHit decides the outcome:
--       Captured -> guard holds the player (Grab), ShieldBroken / TutorialEscape -> guard is Stunned
--   - M12-21 first run: slow at first, then follows close behind up to the Bronze Gate
--   - 93% ChaserBaseSpeed + soft rubber-banding (max +12% if > 70 studs behind)
--   - Replicates compact 18 Hz snapshots via UnreliableRemoteEvent to client AIGuardRenderer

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

type EggRarity = PupupomppuTypes.EggRarity
type WaypointAction = PupupomppuTypes.WaypointAction
type AIGuardAction = PupupomppuTypes.AIGuardAction
type AIGuardHitOutcome = PupupomppuTypes.AIGuardHitOutcome
type AIGuardSnapshot = PupupomppuTypes.AIGuardSnapshot

type CachedWaypoint = {
	Order: number,
	Pos: Vector3,
	LookDir: Vector3,
	Action: WaypointAction,
	SpeedMult: number,
	FloorY: number,
}

type ActiveGuard = {
	Id: number,
	Position: Vector3,
	LookDir: Vector3,
	CurrentNodeOrder: number,
	LateralOffset: number,
	PackSpreadX: number,
	IsSparing: boolean, -- Tutorial hare: scares the runner but does not take the egg yet
	OffPath: boolean, -- Left the waypoint path in a direct chase; node must be looked up again
	Action: AIGuardAction,
	Scale: number,
	SpawnedAt: number,
	RampSeconds: number,
	AttackCooldown: number,
	SwingAnimUntil: number,
	-- 0 = not winding up, otherwise the moment the strike lands
	StrikeAt: number,
	WindupAt: number,
	StunnedUntil: number,
	GrabUntil: number,
	TargetPlayer: Player,
	TargetUserId: number,
}

local GUARD_SPAWN_ATTACK_GRACE = 2.2
local REINFORCEMENT_ATTACK_GRACE = 1.2
local GUARD_SWING_ANIM_SECONDS = 0.35
local GUARD_INITIAL_SPAWN_DELAY = 3.2
local GUARD_STAGGER_SECONDS = 1.6
local GUARD_SPAWN_BACK_OFFSET_STUDS = 65
local GUARD_EXTRA_BACK_PER_INDEX = 28
local GUARD_INITIAL_SPEED_SCALE = 0.55
local GUARD_SPEED_RAMP_SECONDS = 6.5
local REINFORCEMENT_BACK_STUDS = 60
local REINFORCEMENT_RAMP_SECONDS = 1.2
local REINFORCEMENT_STAGGER_SECONDS = 0.7
local NODE_ADVANCE_RADIUS = 7.5
local MAX_LATERAL_OFFSET = 64
local LATERAL_TRACK_RATE = 6.0
local PACK_SPREAD_STUDS = 2.6
local SNAPSHOT_INTERVAL = 1 / GameConfig.AIGuardSnapshotRateHz

local globalJanitor = Janitor.new()
local carrierJanitors: { [Player]: Janitor.Janitor } = {}
local waypoints: { CachedWaypoint } = {}
local activeGuards: { ActiveGuard } = {}
-- Highest rage level each carrier has woken during the current run
local carrierRage: { [Player]: number } = {}
-- Hares sent after each carrier in the current run, including those still waiting to spawn
local carrierPackSize: { [Player]: number } = {}

local nextGuardId = 0
local snapshotAccum = 0
local lastSnapshotWasEmpty = true

local snapshotsRemote: UnreliableRemoteEvent? = nil
local combatFeedbackRemote: RemoteEvent? = nil
local HARE_ROOT_HEIGHT = 3 -- hare position above its floor
local STACKED_DECK_MIN_STUDS = 8 -- a lower floor counts only with room for a hare in between
local STACKED_DECK_SEARCH_STUDS = 30
local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.RespectCanCollide = true
local cachedTrackRoot: Instance? = nil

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

local function toWaypointAction(raw: unknown): WaypointAction
	if
		raw == "Run"
		or raw == "Jump"
		or raw == "Slide"
		or raw == "WallRunLeft"
		or raw == "WallRunRight"
	then
		return raw
	end
	return "Run"
end

local function refreshWaypointCache()
	table.clear(waypoints)
	local worldFolder = Workspace:FindFirstChild("World")
	local wpFolder = if worldFolder then worldFolder:FindFirstChild("TrackWaypoints") else nil
	if not wpFolder then
		return
	end

	for _, child in wpFolder:GetChildren() do
		if not child:IsA("BasePart") then
			continue
		end
		local orderAttr = child:GetAttribute("Order")
		local order = if typeof(orderAttr) == "number" then math.floor(orderAttr) else 0
		if order <= 0 then
			continue
		end
		local speedAttr = child:GetAttribute("SpeedMult")
		local speedMult = if typeof(speedAttr) == "number"
			then math.clamp(speedAttr, 0.7, 1.5)
			else 1.0
		local floorAttr = child:GetAttribute("FloorY")
		local floorY = if typeof(floorAttr) == "number" then floorAttr else child.Position.Y

		table.insert(waypoints, {
			Order = order,
			Pos = child.Position,
			LookDir = child.CFrame.LookVector,
			Action = toWaypointAction(child:GetAttribute("Action")),
			SpeedMult = speedMult,
			FloorY = floorY,
		})
	end

	table.sort(waypoints, function(a: CachedWaypoint, b: CachedWaypoint): boolean
		return a.Order < b.Order
	end)
end

local function findClosestWaypointIndex(pos: Vector3): number
	if #waypoints == 0 then
		refreshWaypointCache()
	end
	local bestIdx = 1
	local bestDist = math.huge
	for i = 1, #waypoints do
		local d = (waypoints[i].Pos - pos).Magnitude
		if d < bestDist then
			bestDist = d
			bestIdx = i
		end
	end
	return bestIdx
end

local function findWaypointIndexAtZ(z: number): number
	if #waypoints == 0 then
		refreshWaypointCache()
	end
	local bestIdx = 1
	local bestDz = math.huge
	for i = 1, #waypoints do
		local dz = math.abs(waypoints[i].Pos.Z - z)
		if dz < bestDz then
			bestDz = dz
			bestIdx = i
		end
	end
	return bestIdx
end

-- Where decks run on top of each other, the hare takes the one closest to the carrier's height, so
-- running under a deck is no hiding place
local function sampleLaneFloorY(x: number, refY: number, z: number, carrierY: number): number?
	local worldFolder = Workspace:FindFirstChild("World")
	local trackFolder = if worldFolder then worldFolder:FindFirstChild("EscapeTrack") else nil
	if not trackFolder then
		return nil
	end
	if cachedTrackRoot ~= trackFolder then
		cachedTrackRoot = trackFolder
		groundParams.FilterDescendantsInstances = { trackFolder }
	end
	local hit =
		Workspace:Raycast(Vector3.new(x, refY + 20, z), Vector3.new(0, -56, 0), groundParams)
	if not hit then
		return nil
	end
	local topY = hit.Position.Y + HARE_ROOT_HEIGHT
	if topY - carrierY > HARE_ROOT_HEIGHT then
		-- The ray starts inside the upper deck, which it therefore ignores
		local under = Workspace:Raycast(
			hit.Position - Vector3.new(0, 0.1, 0),
			Vector3.new(0, -STACKED_DECK_SEARCH_STUDS, 0),
			groundParams
		)
		if under and hit.Position.Y - under.Position.Y >= STACKED_DECK_MIN_STUDS then
			local underY = under.Position.Y + HARE_ROOT_HEIGHT
			if math.abs(underY - carrierY) < topY - carrierY then
				return underY
			end
		end
	end
	return topY
end

-- Last waypoint on solid road at least this far behind the carrier, nil near the track start
local function findWaypointBehind(pos: Vector3, minDistance: number): number?
	for i = findWaypointIndexAtZ(pos.Z) - 1, 1, -1 do
		local wp = waypoints[i]
		if wp.Action == "Run" and (wp.Pos.Z - pos.Z) >= minDistance then
			return i
		end
	end
	return nil
end

local function hasClearLineOfSight(fromPos: Vector3, toPos: Vector3, targetChar: Model): boolean
	local delta = toPos - fromPos
	if delta.Magnitude < 0.5 then
		return true
	end
	losParams.FilterDescendantsInstances = { targetChar }
	local hit = Workspace:Raycast(fromPos + Vector3.new(0, 1.5, 0), delta, losParams)
	return hit == nil
end

local function broadcastSnapshots(forceEmpty: boolean)
	if not snapshotsRemote then
		return
	end
	local count = #activeGuards
	if count == 0 then
		if not lastSnapshotWasEmpty or forceEmpty then
			snapshotsRemote:FireAllClients({})
			lastSnapshotWasEmpty = true
		end
		return
	end

	local payload: { AIGuardSnapshot } = table.create(count)
	for i = 1, count do
		local g = activeGuards[i]
		payload[i] = {
			Id = g.Id,
			Position = g.Position,
			LookDir = g.LookDir,
			Action = g.Action,
			TargetUserId = g.TargetUserId,
			Scale = g.Scale,
		}
	end
	snapshotsRemote:FireAllClients(payload)
	lastSnapshotWasEmpty = false
end

local function getTrackDistance(pos: Vector3): number
	return math.max(0, GameConfig.WorldCoordinates.DropInStart.Z - pos.Z)
end

-- The tutorial only protects the first stretch: past the Bronze Gate the hare plays for real
local function isTutorialRun(player: Player, pos: Vector3): boolean
	return player:GetAttribute("IsInFTUE") == true
		and getTrackDistance(pos) <= GameConfig.GATE_INTERVAL_STUDS
end

-- 0 = calm. Pets and upgrades can set HareCalmGates to delay the rage by that many gates.
local function computeRageLevel(player: Player, pos: Vector3): number
	local gatesPassed = math.floor(getTrackDistance(pos) / GameConfig.GATE_INTERVAL_STUDS)
	local calm = player:GetAttribute("HareCalmGates")
	if typeof(calm) == "number" and calm == calm then
		gatesPassed -= math.max(0, math.floor(calm))
	end
	return math.clamp(gatesPassed, 0, #GameConfig.AIGuardRage - 1)
end

local function getPackLimit(): number
	local playerCount = #Players:GetPlayers()
	if playerCount <= GameConfig.ThreatThresholds.SoloMaxPlayers then
		return GameConfig.AIGuardPackSolo
	elseif playerCount <= GameConfig.ThreatThresholds.MidMaxPlayers then
		return GameConfig.AIGuardPackMid
	end
	return GameConfig.AIGuardPackFull
end

local function clearGuardsForPlayerInternal(carrier: Player)
	carrierRage[carrier] = nil
	carrierPackSize[carrier] = nil
	local cJan = carrierJanitors[carrier]
	if cJan then
		cJan:Cleanup()
	end

	local now = os.clock()
	local removedAny = false
	for i = #activeGuards, 1, -1 do
		-- A guard that is holding the player finishes its grab first
		if activeGuards[i].TargetPlayer == carrier and now >= activeGuards[i].GrabUntil then
			table.remove(activeGuards, i)
			removedAny = true
		end
	end

	if removedAny and #activeGuards == 0 then
		broadcastSnapshots(true)
	end
end

local function spawnSingleGuard(carrier: Player, guardIndex: number, isReinforcement: boolean?)
	if shuttingDown or carrier.Parent ~= Players then
		return
	end
	if carrier:GetAttribute("CarriedEggRarity") == nil then
		return
	end

	if #waypoints == 0 then
		refreshWaypointCache()
	end

	local anchorPos = GameConfig.WorldCoordinates.DropInStart + Vector3.new(0, 3, 0)
	local startLook = Vector3.new(0, 0, -1)
	local startOrder = 1
	if #waypoints >= 1 then
		anchorPos = waypoints[1].Pos
		startLook = waypoints[1].LookDir
		startOrder = 1
	end

	local flatLook = Vector3.new(startLook.X, 0, startLook.Z)
	local forwardDir = if flatLook.Magnitude > 1e-3 then flatLook.Unit else Vector3.new(0, 0, -1)
	-- Spawn well behind the Drop-In landing zone so the carrier never gets spawn-killed!
	local backDist = if isReinforcement
		then REINFORCEMENT_BACK_STUDS
		else GUARD_SPAWN_BACK_OFFSET_STUDS
			+ math.max(0, guardIndex - 1) * GUARD_EXTRA_BACK_PER_INDEX
	local startPos = anchorPos - forwardDir * backDist + Vector3.new(0, 2, 0)

	-- A fast carrier is far down the track by now: climb out right behind them, not at the start
	local packSpread = if guardIndex <= 1
		then 0
		elseif guardIndex % 2 == 0 then -PACK_SPREAD_STUDS
		else PACK_SPREAD_STUDS
	local initialLateral = packSpread
	local root = getCharacterRoot(carrier)
	local behindIdx = if root then findWaypointBehind(root.Position, backDist) else nil
	if behindIdx then
		local wp = waypoints[behindIdx]
		startPos = wp.Pos
		startOrder = behindIdx + 1
		local flat = Vector3.new(wp.LookDir.X, 0, wp.LookDir.Z)
		if flat.Magnitude > 1e-3 then
			forwardDir = flat.Unit
		end
		if root then
			local carrierWp = waypoints[findWaypointIndexAtZ(root.Position.Z)]
			if carrierWp then
				initialLateral = math.clamp(
					root.Position.X - carrierWp.Pos.X + packSpread,
					-MAX_LATERAL_OFFSET,
					MAX_LATERAL_OFFSET
				)
			end
			local spawnX = wp.Pos.X + initialLateral
			local laneY = sampleLaneFloorY(
				spawnX,
				math.max(wp.Pos.Y, root.Position.Y),
				wp.Pos.Z,
				root.Position.Y
			)
			if laneY then
				startPos = Vector3.new(spawnX, laneY, wp.Pos.Z)
			else
				startPos = Vector3.new(spawnX, math.max(wp.Pos.Y, root.Position.Y), wp.Pos.Z)
			end
		end
	end

	nextGuardId += 1
	table.insert(activeGuards, {
		Id = nextGuardId,
		Position = startPos,
		LookDir = forwardDir,
		CurrentNodeOrder = startOrder,
		LateralOffset = initialLateral,
		PackSpreadX = packSpread,
		IsSparing = false,
		OffPath = false,
		Action = if isReinforcement then "Run" else "Emerge",
		Scale = if guardIndex == 1
			then GameConfig.AIGuardLeaderScale
			else GameConfig.AIGuardPackScale,
		-- Reinforcements are already running: a pause would leave them far behind for good
		SpawnedAt = os.clock() - (if isReinforcement then GameConfig.AIGuardEmergeSeconds else 0),
		RampSeconds = if isReinforcement
			then REINFORCEMENT_RAMP_SECONDS
			else GUARD_SPEED_RAMP_SECONDS,
		AttackCooldown = if isReinforcement
			then REINFORCEMENT_ATTACK_GRACE
			else GUARD_SPAWN_ATTACK_GRACE,
		SwingAnimUntil = 0,
		StrikeAt = 0,
		WindupAt = 0,
		StunnedUntil = 0,
		GrabUntil = 0,
		TargetPlayer = carrier,
		TargetUserId = carrier.UserId,
	})
	lastSnapshotWasEmpty = false
end

-- Each gate the carrier passes wakes a new rage level: tell them, and grow the pack
local function updateRage(carrier: Player, pos: Vector3): number
	local level = computeRageLevel(carrier, pos)
	local previous = carrierRage[carrier] or 0
	if level <= previous then
		return level
	end
	carrierRage[carrier] = level

	local rage = GameConfig.AIGuardRage[level + 1]
	-- Planned, not alive: the first hares may still be waiting for their delayed spawn
	local packSize = carrierPackSize[carrier] or 0
	local missing = math.min(rage.Pack, getPackLimit()) - packSize
	local cJan = carrierJanitors[carrier]
	if missing > 0 and cJan then
		carrierPackSize[carrier] = packSize + missing
		for i = 1, missing do
			cJan:Add(task.delay((i - 1) * REINFORCEMENT_STAGGER_SECONDS, function()
				spawnSingleGuard(carrier, packSize + i, true)
			end))
		end
	end
	if combatFeedbackRemote then
		combatFeedbackRemote:FireClient(carrier, {
			Kind = "HareRage",
			Level = level,
			Cue = rage.Cue,
		})
	end
	return level
end

-- The windup is over: hit the carrier if they are still in reach, then react to what happened
local function resolveStrike(
	g: ActiveGuard,
	distToCarrier: number,
	now: number,
	rage: { AttackCooldown: number, MissStagger: number }
)
	g.StrikeAt = 0
	g.AttackCooldown = rage.AttackCooldown
	g.SwingAnimUntil = now + GUARD_SWING_ANIM_SECONDS
	if distToCarrier > GameConfig.AIGuardAttackRange + GameConfig.AIGuardReachBonusStuds then
		g.StunnedUntil = now + rage.MissStagger
		return
	end
	-- A dash during the windup always dodges, even if the server still sees the carrier up close
	local dashedAt = g.TargetPlayer:GetAttribute("LastDashAt")
	if
		typeof(dashedAt) == "number"
		and dashedAt >= g.WindupAt - GameConfig.AIGuardDodgeEarlySeconds
	then
		g.StunnedUntil = now + rage.MissStagger
		if combatFeedbackRemote then
			combatFeedbackRemote:FireClient(g.TargetPlayer, { Kind = "StrikeDodged" })
		end
		return
	end
	local combatSvc = getOptionalService("CombatAndStealService")
	if not combatSvc then
		return
	end
	-- Marked first: capturing clears the egg, which would otherwise despawn this guard
	g.GrabUntil = now + GameConfig.AIGuardCaptureSeconds
	local ok, result = pcall(combatSvc.ApplyAIGuardHit, g.TargetPlayer, g.Position, g.Id)
	if not ok then
		warn("[ThreatDirectorService] Guard strike failed: " .. tostring(result))
	end
	local outcome: AIGuardHitOutcome = if ok then result else "Missed"
	if outcome == "Captured" then
		g.Action = "Grab"
		return
	end
	g.GrabUntil = 0
	if outcome ~= "Missed" then
		g.StunnedUntil = now + GameConfig.AIGuardStunSeconds
	end
end

local function stepGuards(dt: number)
	-- 0% AI CPU load without an active heist!
	if #activeGuards == 0 then
		return
	end

	local now = os.clock()
	local baseSpeed = GameConfig.ChaserBaseSpeed * GameConfig.AIGuardSpeedRatio
	local waypointCount = #waypoints

	for i = #activeGuards, 1, -1 do
		local g = activeGuards[i]
		local target = g.TargetPlayer

		-- Holding a caught player: stand still until the server sends them home
		if g.GrabUntil > 0 then
			if now >= g.GrabUntil or target.Parent ~= Players then
				table.remove(activeGuards, i)
			end
			continue
		end

		-- Immediately despawn if carrier left, returned to Safe Home, or dropped/extracted egg
		if
			target.Parent ~= Players
			or target:GetAttribute("CarriedEggRarity") == nil
			or target:GetAttribute("InRunZone") == false
		then
			table.remove(activeGuards, i)
			continue
		end

		local root = getCharacterRoot(target)
		if not root then
			table.remove(activeGuards, i)
			continue
		end

		if g.AttackCooldown > 0 then
			g.AttackCooldown = math.max(0, g.AttackCooldown - dt)
		end

		local targetPos = root.Position
		local toCarrier = targetPos - g.Position
		local distToCarrier = toCarrier.Magnitude

		local rageLevel = updateRage(target, targetPos)
		local rage = GameConfig.AIGuardRage[rageLevel + 1]

		local isTargetFTUE = isTutorialRun(target, targetPos)
		if g.IsSparing and not isTargetFTUE then
			g.StunnedUntil = math.max(g.StunnedUntil, now + GameConfig.FTUEGuardGatePauseSeconds)
			g.StrikeAt = 0
		end
		g.IsSparing = isTargetFTUE

		if now - g.SpawnedAt < GameConfig.AIGuardEmergeSeconds then
			g.Action = "Emerge"
			continue
		elseif now < g.StunnedUntil then
			g.Action = if now < g.SwingAnimUntil then "Swing" else "Stunned"
			continue
		end

		-- Gentle opening speed ramp (0.55x -> 1.0x over 6.5s) prevents unfair spawn-kills!
		local guardAge = math.max(0, now - g.SpawnedAt)
		local rampAlpha = math.clamp(guardAge / g.RampSeconds, 0, 1)
		local speedRampMult = GUARD_INITIAL_SPEED_SCALE
			+ (1.0 - GUARD_INITIAL_SPEED_SCALE) * rampAlpha

		-- [DEV 1] Hyper Speed Escalation scaling + FTUE slow dramatic guard (0.78x, no rubber-band!)
		local distAlongTrack = getTrackDistance(targetPos)
		local zoneIdx = math.clamp(
			math.floor(distAlongTrack / GameConfig.GATE_INTERVAL_STUDS) + 1,
			1,
			#GameConfig.HyperSpeedZoneMultipliers
		)
		local zoneSpeedMult = if isTargetFTUE
			then GameConfig.FTUEGuardSpeedScale
			else (GameConfig.HyperSpeedZoneMultipliers[zoneIdx] or 1.0)

		-- Soft rubber-banding (+0..+12% when > 70 studs behind carrier) only after opening ramp & non-FTUE!
		local rubberMult = 1.0
		if
			not isTargetFTUE
			and rampAlpha >= 1
			and distToCarrier > GameConfig.AIGuardRubberBandDistance
		then
			local excess =
				math.clamp((distToCarrier - GameConfig.AIGuardRubberBandDistance) / 90, 0, 1)
			rubberMult += excess * GameConfig.AIGuardRubberBandMaxBonus
		end

		-- DirectChase when close and unobstructed; otherwise pure CFrame waypoint spline
		local targetChar = target.Character
		local useDirectChase = distToCarrier <= GameConfig.AIGuardDirectChaseRange
			and targetChar ~= nil
			and hasClearLineOfSight(g.Position, targetPos, targetChar)

		local desiredAction: AIGuardAction = "Run"
		local moveSpeed = math.min(
			rage.SpeedCap,
			baseSpeed * zoneSpeedMult * speedRampMult * rubberMult * rage.Speed
		)
		if isTargetFTUE and distAlongTrack >= GameConfig.FTUEGuardCalmStuds then
			local follow = GameConfig.FTUEGuardFollowStuds
			if g.Position.Z < targetPos.Z then
				-- A fall rescue can put the runner behind the hare: wait for them instead of running off
				moveSpeed = GameConfig.FTUEGuardCreepSpeed
			elseif distToCarrier > follow then
				local lag = math.min(1, (distToCarrier - follow) / GameConfig.FTUEGuardBlendStuds)
				moveSpeed += (GameConfig.FTUEGuardCatchUpSpeed - moveSpeed) * lag
			else
				local creep = GameConfig.FTUEGuardCreepStuds
				local closeness = math.clamp((follow - distToCarrier) / (follow - creep), 0, 1)
				moveSpeed += (GameConfig.FTUEGuardCreepSpeed - moveSpeed) * closeness
			end
		end

		-- Track the carrier's lateral & vertical lane offset so hares follow side routes too
		local carrierWp = if waypointCount > 0
			then waypoints[findWaypointIndexAtZ(targetPos.Z)]
			else nil
		local desiredLateral = if carrierWp
			then math.clamp(
				targetPos.X - carrierWp.Pos.X + g.PackSpreadX,
				-MAX_LATERAL_OFFSET,
				MAX_LATERAL_OFFSET
			)
			else g.PackSpreadX
		local carrierVertOffset = if carrierWp
			then math.clamp(targetPos.Y - carrierWp.Pos.Y, -14, 24)
			else 0
		g.LateralOffset += (desiredLateral - g.LateralOffset) * math.min(1, dt * LATERAL_TRACK_RATE)

		if useDirectChase then
			g.OffPath = true
			local gap = distToCarrier - GameConfig.AIGuardStopDistance
			if gap > 0.2 then
				local dir = toCarrier.Unit
				local sprintSpeed = math.max(moveSpeed, rage.SprintSpeed * speedRampMult)
				local stepDist = math.min(gap, sprintSpeed * dt)
				g.Position += dir * stepDist
				local flatDir = Vector3.new(dir.X, 0, dir.Z)
				if flatDir.Magnitude > 1e-3 then
					g.LookDir = flatDir.Unit
				end
			end
			if waypointCount > 0 then
				local hareWp = waypoints[findWaypointIndexAtZ(g.Position.Z)]
				if hareWp then
					g.LateralOffset = math.clamp(
						g.Position.X - hareWp.Pos.X,
						-MAX_LATERAL_OFFSET,
						MAX_LATERAL_OFFSET
					)
				end
			end
			desiredAction = "Run"
		elseif waypointCount > 0 then
			-- Rejoin the path ahead of the hare; the old node is where the direct chase began
			if g.OffPath then
				g.OffPath = false
				g.CurrentNodeOrder = math.min(waypointCount, findWaypointIndexAtZ(g.Position.Z) + 1)
			end
			local wpIdx = math.clamp(g.CurrentNodeOrder, 1, waypointCount)
			local wp = waypoints[wpIdx]
			moveSpeed *= wp.SpeedMult
			desiredAction = wp.Action

			local aimX = wp.Pos.X + g.LateralOffset
			local aimZ = wp.Pos.Z
			local toNodeXZ = Vector3.new(aimX - g.Position.X, 0, aimZ - g.Position.Z)
			local nodeDistXZ = toNodeXZ.Magnitude
			local stepDist = moveSpeed * dt

			local nextX = g.Position.X
			local nextZ = g.Position.Z
			if
				nodeDistXZ <= math.max(NODE_ADVANCE_RADIUS, stepDist)
				or g.Position.Z <= aimZ + 1.5
			then
				nextX = aimX
				nextZ = aimZ
				if wpIdx < waypointCount then
					g.CurrentNodeOrder = wpIdx + 1
				end
			elseif nodeDistXZ > 1e-3 then
				local dirXZ = toNodeXZ.Unit
				nextX += dirXZ.X * stepDist
				nextZ += dirXZ.Z * stepDist
				g.LookDir = dirXZ
			end

			-- Snap vertically to whichever lane (center, catacomb, sky slide or stepping pillar) the hare runs over
			local onSideLane = math.abs(g.LateralOffset) > 10
			local fallbackY = wp.Pos.Y + (if onSideLane then carrierVertOffset else 0)
			local laneFloorY =
				sampleLaneFloorY(nextX, math.max(g.Position.Y, fallbackY), nextZ, targetPos.Y)
			local nextY = g.Position.Y
			if laneFloorY then
				nextY += (laneFloorY - nextY) * math.min(1, dt * 16)
				if onSideLane then
					desiredAction = "Run"
				end
			else
				nextY += (fallbackY - nextY) * math.min(1, dt * 8)
				if onSideLane then
					desiredAction = "Jump"
				end
			end
			g.Position = Vector3.new(nextX, nextY, nextZ)
		end

		if g.StrikeAt > 0 then
			if now >= g.StrikeAt then
				resolveStrike(g, distToCarrier, now, rage)
			end
		elseif distToCarrier <= GameConfig.AIGuardAttackRange and g.AttackCooldown <= 0 then
			local pingGrace = math.clamp(target:GetNetworkPing(), 0, GameConfig.AIGuardMaxPingGrace)
			g.WindupAt = now
			g.StrikeAt = now + GameConfig.AIGuardWindupSeconds + pingGrace
		end

		if g.GrabUntil > 0 then
			continue
		elseif g.StrikeAt > 0 then
			g.Action = "Windup"
		elseif now < g.SwingAnimUntil then
			g.Action = "Swing"
		else
			g.Action = desiredAction
		end
	end

	snapshotAccum += dt
	if snapshotAccum >= SNAPSHOT_INTERVAL or #activeGuards == 0 then
		snapshotAccum = 0
		broadcastSnapshots(#activeGuards == 0)
	end
end

local ThreatDirectorService = {
	Order = 34,
}

-- Pure scaling rule: 1-2p -> SoloGuardCount (1..3), 3+p -> 1. Rage may add more after the gates.
function ThreatDirectorService.ComputeGuardCountForServer(
	playerCount: number,
	rarity: EggRarity
): number
	local thresholds = GameConfig.ThreatThresholds
	if playerCount <= thresholds.SoloMaxPlayers then
		local eggDef = EggConfig.GetByRarity(rarity)
		return if eggDef then eggDef.SoloGuardCount else 1
	end
	return 1
end

-- True while the tutorial still keeps the hare from taking this player's egg
function ThreatDirectorService.IsTutorialRun(player: Player, pos: Vector3): boolean
	return isTutorialRun(player, pos)
end

-- Gates' worth of anger the hares have against this player at this spot (0 = calm)
function ThreatDirectorService.GetRageLevel(player: Player, pos: Vector3): number
	return computeRageLevel(player, pos)
end

function ThreatDirectorService.OnEggPickedUp(carrier: Player, rarity: EggRarity)
	if shuttingDown or not EggConfig.IsValidRarity(rarity) then
		return
	end

	-- Reset any previous guards targeting this carrier
	clearGuardsForPlayerInternal(carrier)

	local isFTUE = carrier:GetAttribute("IsInFTUE") == true
	local playerCount = #Players:GetPlayers()
	local guardCount = if isFTUE
		then 1
		else ThreatDirectorService.ComputeGuardCountForServer(playerCount, rarity)
	if guardCount <= 0 then
		return
	end

	local cJan = carrierJanitors[carrier]
	if not cJan then
		cJan = Janitor.new()
		carrierJanitors[carrier] = cJan
	end

	carrierPackSize[carrier] = guardCount
	-- Stagger guard spawns starting 3.2s after egg pickup so carrier lands & gets moving cleanly!
	for idx = 1, guardCount do
		local delaySec = GUARD_INITIAL_SPAWN_DELAY + (idx - 1) * GUARD_STAGGER_SECONDS
		local th = task.delay(delaySec, function()
			spawnSingleGuard(carrier, idx)
		end)
		cJan:Add(th)
	end
end

function ThreatDirectorService.ClearGuardsForCarrier(carrier: Player)
	clearGuardsForPlayerInternal(carrier)
end

function ThreatDirectorService.GetActiveGuardCount(): number
	return #activeGuards
end

function ThreatDirectorService.GetWaypointCount(): number
	return #waypoints
end

-- [DEV 1] Dynamic waypoint lookup helpers for Intercept PvP & FTUE void-rescue!
function ThreatDirectorService.FindClosestWaypointIndex(pos: Vector3): number
	return findClosestWaypointIndex(pos)
end

function ThreatDirectorService.GetWaypointData(index: number): {
	Order: number,
	Pos: Vector3,
	LookDir: Vector3,
	FloorY: number,
}?
	if #waypoints == 0 then
		refreshWaypointCache()
	end
	local clamped = math.clamp(math.floor(index), 1, #waypoints)
	local wp = waypoints[clamped]
	if not wp then
		return nil
	end
	return {
		Order = wp.Order,
		Pos = wp.Pos,
		LookDir = wp.LookDir,
		FloorY = wp.FloorY,
	}
end

function ThreatDirectorService.Init()
	if initialized then
		return
	end
	initialized = true
	snapshotsRemote = Remotes.GetUnreliableEvent(Remotes.UnreliableEventNames.AIGuardSnapshots)
	combatFeedbackRemote = Remotes.GetEvent(Remotes.EventNames.CombatFeedback)
	refreshWaypointCache()
end

function ThreatDirectorService.Start()
	-- Re-cache TrackWaypoints automatically if World is rebuilt during edit/test
	globalJanitor:Add(Workspace.ChildAdded:Connect(function(child: Instance)
		if child.Name == "World" then
			task.defer(refreshWaypointCache)
		end
	end))

	local worldFolder = Workspace:FindFirstChild("World")
	if worldFolder then
		globalJanitor:Add(worldFolder.ChildAdded:Connect(function(child: Instance)
			if child.Name == "TrackWaypoints" then
				task.defer(refreshWaypointCache)
			end
		end))
	end

	globalJanitor:Add(RunService.Heartbeat:Connect(stepGuards))
end

function ThreatDirectorService.OnPlayerRemoving(player: Player)
	clearGuardsForPlayerInternal(player)
	local cJan = carrierJanitors[player]
	if cJan then
		cJan:Destroy()
		carrierJanitors[player] = nil
	end
end

function ThreatDirectorService.OnShutdown()
	shuttingDown = true
	globalJanitor:Cleanup()
	for _, cJan in carrierJanitors do
		cJan:Destroy()
	end
	table.clear(carrierJanitors)
	table.clear(activeGuards)
end

return table.freeze(ThreatDirectorService)
