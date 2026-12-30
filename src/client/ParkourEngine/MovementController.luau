--!strict
-- Lane C (JUOKSU Client): Tachyon Flow MovementController (Order = 50, updated M10-08)
-- Full 12-state 60 FPS parkour state machine + procedural R15/R6 Dash & Power-Slide animations:
--   Lobby | BounceCharging | AirBounce | SkyDrop | InterceptLaunch | AutoSprint |
--   Airborne | WallRun | Dash | Slide | Vault | Stumbled
-- Features:
--   - Clean separation of DASH [Q] (zero HipHeight drop, never sinks underground!) vs SLIDE [C / Ctrl]
--   - Smooth RunService.Stepped Motor6D.Transform procedural animations (R15 & R6):
--       * Dash: aerodynamic forward lunge, arms swept back, explosive stride + shockwave ring
--       * Slide: low parkour baseball-slide pose, head looking forward, lead leg extended, sparks!
--   - Works smoothly in both Escape Highway & Safe Home Valley (respects IsDanceTraining)
--   - Curved 110-deg WallRun, 4.2-stud SlideGate clearance, 2.8-stud Auto-Vault & Flow 1x->3x

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local HazardConfig = require(ConfigFolder:WaitForChild("HazardConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local DropInSlide = require(script.Parent:WaitForChild("DropInSlide") :: ModuleScript)
local CameraEngine = require(script.Parent:WaitForChild("CameraEngine") :: ModuleScript)
local SpeedVFX = require(script.Parent:WaitForChild("SpeedVFX") :: ModuleScript)
local SurfaceScanner = require(script.Parent:WaitForChild("SurfaceScanner") :: ModuleScript)

type ParkourState = PupupomppuTypes.ParkourState

export type FlowTelemetry = {
	InPupuMode: boolean,
	InRunZone: boolean,
	State: ParkourState,
	FlowTier: number,
	FlowDecayAlpha: number,
	SpeedStudsPerSec: number,
	IsCarrier: boolean,
	WallSide: number,
	-- 1 right after a dash, 0 = ready
	DashCooldown: number,
}

type BezierArc = {
	Kind: "SkyDrop" | "InterceptLaunch",
	P0: Vector3,
	P1: Vector3,
	P2: Vector3,
	P3: Vector3,
	StartedAt: number,
	Duration: number,
	ExitSpeed: number,
	Slide: DropInSlide.SlidePath?, -- Sky-Drop only: the ramp slide it flows into
}

-- What the runner did well; "Hit" ends the streak
export type CleanMove = "Jump" | "Slide" | "WallKick" | "Bounce" | "Hazard" | "Dodge" | "Hit"

local LOBBY_WALK_SPEED = 26
local LOBBY_DASH_SPEED = 56
local LOBBY_SLIDE_SPEED = 42

local DASH_DURATION = 0.26
local DASH_COOLDOWN = 0.85
local DASH_SPEED_BONUS = 24

local SLIDE_DURATION = 0.68
local SLIDE_COOLDOWN = 0.42
-- Gentle HipHeight drop keeps the baseball-sliding avatar gliding ON TOP of the floor (zero sinking!)
-- while the -56 deg lean-back lowers head clearance cleanly below 3.0 studs for 4.2-stud SlideGates!
local SLIDE_HIP_REDUCTION = 1.15
local SLIDE_MIN_HIP_HEIGHT = 0.8
local GUARD_THROW_HOLD_SECONDS = 0.3
local LOST_JUMP_MAX_RISE = 24 -- rising slower than this right after a jump means it never fired
local STAND_UP_RATE = 9 -- studs/s

-- [M12-15] Automatic slide down DropInRamp between the Sky-Drop and the player taking control
local DROP_IN_POP_LIMIT = 120 -- studs the client may start the drop away from the server's point
local DROP_IN_ABORT_DISTANCE = 40 -- further off the path than this = the server moved the player
-- Always looks down steeper than the ramp itself, otherwise the camera ends up inside it
local DROP_IN_CAMERA_PITCH_BIAS = math.rad(-12)

local OBSTACLE_HIT_LOOKAHEAD = 0.055
local OBSTACLE_STUMBLE_SECONDS = 0.42
local OBSTACLE_SLOW_SECONDS = 1.35
local OBSTACLE_CLEAR_MARGIN = 0.55
local BOOST_COOLDOWN = 0.55
local BOOST_SPEED_BONUS = 16
-- [M20-01] TrackBounce pads throw the runner along the pad. The speed range keeps the landing on the
-- upper deck for every flow tier; the pad's "Rise" attribute sets the height in studs.
local BOUNCE_COOLDOWN = 0.6
local BOUNCE_DEFAULT_RISE = 26
local BOUNCE_MIN_SPEED = 60
local BOUNCE_MAX_SPEED = 82
-- [M20-01] A clean move at full flow pays in speed instead of a tier
local CLEAN_MOVE_BOOST_SECONDS = 0.8
local WALL_RUN_MAX_DURATION = 2.8
-- [M12-13] Soft magnet: a wall is reachable from mid-lane, and pulls the runner in smoothly
local WALL_RUN_REACH = 10
local WALL_RUN_PULL_RATE = 8
local WALL_RUN_MAX_PULL = 45
local WALL_RUN_MAX_RISE = 14
local WALL_RUN_MIN_HEIGHT = 6.5 -- root height above the wall's base (= deck level): always lands on the deck
local WALL_RUN_LIFT_RATE = 9
local WALL_RUN_MIN_KICK_TIME = 0.12
local WALL_RUN_EXIT_HOP = 12
local WALL_RUN_MIN_NORMAL_MATCH = 0.9 -- a sudden normal change means the wall ended
local WALL_RUN_EXIT_NUDGE = 10 -- studs/s back toward the lane center
local FLOW_SYNC_INTERVAL = 0.35

-- [M12-13] Momentum: every maneuver hands its exit speed to the sprint, which eases to the target speed
local MOMENTUM_ACCEL = 60
local MOMENTUM_DECEL = 16
local MOMENTUM_BRAKE = 120
local SLIDE_STEER_RATE = 2.8 -- rad/s
local DASH_STEER_RATE = 2.0 -- rad/s

-- Obstacles stay passable briefly after a clean clear or stumble impact so runners never snag inside them
local PASS_THROUGH_SECONDS = 0.65

-- [M12-13] Ledge assist: clipping a platform edge lifts the runner onto it
local LEDGE_ASSIST_MAX_HEIGHT = 4.5
local LEDGE_ASSIST_COOLDOWN = 0.3
local JUMP_REQUEST_REPEAT_GAP = 0.15

-- Pre-computed procedural R15 Motor6D.Transform target poses (zero per-frame CFrame allocations!)
local R15_DASH_POSE: { [string]: CFrame } = {
	Root = CFrame.new(0, 0.16, -0.24) * CFrame.Angles(math.rad(-32), 0, 0),
	Waist = CFrame.Angles(math.rad(-14), 0, 0),
	Neck = CFrame.Angles(math.rad(38), 0, 0),
	LeftShoulder = CFrame.Angles(math.rad(-62), 0, math.rad(-18)),
	RightShoulder = CFrame.Angles(math.rad(-62), 0, math.rad(18)),
	LeftElbow = CFrame.Angles(math.rad(28), 0, 0),
	RightElbow = CFrame.Angles(math.rad(28), 0, 0),
	RightHip = CFrame.Angles(math.rad(40), 0, math.rad(4)),
	RightKnee = CFrame.Angles(math.rad(-44), 0, 0),
	LeftHip = CFrame.Angles(math.rad(-48), 0, math.rad(-4)),
	LeftKnee = CFrame.Angles(math.rad(-26), 0, 0),
}

local R15_SLIDE_POSE: { [string]: CFrame } = {
	Root = CFrame.new(0, -0.35, 0.22) * CFrame.Angles(math.rad(56), math.rad(16), 0),
	Waist = CFrame.Angles(math.rad(-18), math.rad(-10), 0),
	Neck = CFrame.Angles(math.rad(-34), math.rad(-8), 0),
	LeftShoulder = CFrame.Angles(math.rad(64), 0, math.rad(-18)),
	LeftElbow = CFrame.Angles(math.rad(24), 0, 0),
	RightShoulder = CFrame.Angles(math.rad(-54), 0, math.rad(26)),
	RightElbow = CFrame.Angles(math.rad(16), 0, 0),
	RightHip = CFrame.Angles(math.rad(30), 0, math.rad(6)),
	RightKnee = CFrame.Angles(math.rad(-8), 0, 0),
	LeftHip = CFrame.Angles(math.rad(-18), math.rad(-10), math.rad(-18)),
	LeftKnee = CFrame.Angles(math.rad(-92), 0, 0),
}

-- Procedural R6 fallback Motor6D.Transform poses
local R6_DASH_POSE: { [string]: CFrame } = {
	RootJoint = CFrame.new(0, 0.14, 0) * CFrame.Angles(math.rad(-34), 0, 0),
	Neck = CFrame.Angles(math.rad(30), 0, 0),
	["Left Shoulder"] = CFrame.Angles(0, 0, math.rad(58)),
	["Right Shoulder"] = CFrame.Angles(0, 0, math.rad(-58)),
	["Right Hip"] = CFrame.Angles(0, 0, math.rad(38)),
	["Left Hip"] = CFrame.Angles(0, 0, math.rad(42)),
}

local R6_SLIDE_POSE: { [string]: CFrame } = {
	RootJoint = CFrame.new(0, -0.4, 0) * CFrame.Angles(math.rad(56), 0, math.rad(12)),
	Neck = CFrame.Angles(math.rad(-38), 0, 0),
	["Left Shoulder"] = CFrame.Angles(0, 0, math.rad(-56)),
	["Right Shoulder"] = CFrame.Angles(0, 0, math.rad(-48)),
	["Right Hip"] = CFrame.Angles(0, 0, math.rad(28)),
	["Left Hip"] = CFrame.Angles(0, 0, math.rad(-42)),
}

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()
local charJanitor = Janitor.new()

local cachedHum: Humanoid? = nil
local cachedRoot: BasePart? = nil
local cachedMotors: { [string]: Motor6D | AnimationConstraint } = {}
local isR6Rig = false
local origHipHeight = 2.0
local isStandingUp = false

-- Smooth procedural animation blend weights (zero snapping, zero stuck joints!)
local dashPoseWeight = 0
local slidePoseWeight = 0

-- State machine fields
local state: ParkourState = "Lobby"
local flowTier = 1
local flowExpiresAt = 0
local currentSpeed = 0

-- Active maneuver timers & vectors
local activeArc: BezierArc? = nil
local dropInSlide: DropInSlide.SlidePath? = nil
local dropInSlideStartedAt = 0
local dropInSlideLastPos = Vector3.zero
local jumpLockedHum: Humanoid? = nil
local wallNormal = Vector3.zero
local wallSide = 0 -- -1 left, +1 right
local wallRunStartedAt = 0
local wallRunVelocity = Vector3.zero -- along the wall, without the sideways pull
local wallRunRise = 0 -- vertical speed relative to the (possibly sloped) wall
local wallKickLockSide = 0
local wallKickLockUntil = 0

local dashEndsAt = 0
local lastDashAt = -10
local dashDir = Vector3.new(0, 0, -1)

local slideEndsAt = 0
local lastSlideAt = -10
local slideDir = Vector3.new(0, 0, -1)
local slidePassedGate = false

local vaultEndsAt = 0
local vaultDir = Vector3.new(0, 0, -1)
local vaultSpeed = 0

-- Obstacles this client is currently clearing (locally non-colliding until the stored time)
local passThroughUntil: { [BasePart]: number } = {}

-- Throw from a chaser strike, applied on the next step so no other listener can overwrite it
local pendingThrow: Vector3? = nil
local lastRunVelocity = Vector3.zero -- horizontal, as of the last step
local isHeld = false

local momentumSpeed = 0
local lastLedgeAssistAt = -10
local lastJumpRequestAt = -10
local ledgeParams = RaycastParams.new()
ledgeParams.FilterType = Enum.RaycastFilterType.Exclude
ledgeParams.IgnoreWater = true
ledgeParams.RespectCanCollide = true

local lastBoostAt = -10
local boostBonusUntil = 0
local lastBounceAt = -10
local stumbleEndsAt = 0
local hazardSlowUntil = 0

-- [DEV 1] Mobile-friendly Coyote Time (0.14s) & Jump Input Buffering (0.14s)
local lastGroundedAt = -10
local jumpBufferUntil = -10
local coyoteUsed = false
local wasGroundedLastFrame = false
local groundJumpUntil = -10 -- a ground jump was asked for and has not left the ground yet

local flowSyncRemote: RemoteEvent? = nil
local lastFlowSyncAt = 0
local lastSyncedTier = 1
local lastSyncedState: ParkourState = "Lobby"

local initialized = false

local function evalCubicBezier(
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	t: number
): Vector3
	local u = 1 - t
	local u2 = u * u
	local u3 = u2 * u
	local t2 = t * t
	local t3 = t2 * t
	return p0 * u3 + p1 * (3 * u2 * t) + p2 * (3 * u * t2) + p3 * t3
end

local function isPupuWorldActive(): boolean
	return Workspace:FindFirstChild("World") ~= nil
end

local function isPlayerCarrier(): boolean
	return localPlayer:GetAttribute("CarriedEggRarity") ~= nil
end

local function isPlayerInRun(root: BasePart): boolean
	return localPlayer:GetAttribute("InRunZone") == true
		or root.Position.Z < GameConfig.WorldCoordinates.RunEntryZ
end

local function getMoveOrLookFlat(hum: Humanoid, root: BasePart): Vector3
	local moveDir = hum.MoveDirection
	local flat = Vector3.new(moveDir.X, 0, moveDir.Z)
	if flat.Magnitude < 0.1 then
		flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	return if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
end

local function computeHyperSpeedZoneMultiplier(root: BasePart?): number
	if not root then
		return 1.0
	end
	local distAlongTrack = math.max(0, GameConfig.WorldCoordinates.DropInStart.Z - root.Position.Z)
	local zoneIdx = math.clamp(
		math.floor(distAlongTrack / GameConfig.GATE_INTERVAL_STUDS) + 1,
		1,
		#GameConfig.HyperSpeedZoneMultipliers
	)
	return GameConfig.HyperSpeedZoneMultipliers[zoneIdx] or 1.0
end

local function computeTargetRunSpeed(now: number): number
	local carrier = isPlayerCarrier()
	local zoneMult = computeHyperSpeedZoneMultiplier(cachedRoot)
	local base = (if carrier then GameConfig.CarrierBaseSpeed else GameConfig.ChaserBaseSpeed)
		* zoneMult
	local maxFlow = math.min(
		GameConfig.MAX_SAFE_RUN_SPEED,
		(if carrier then GameConfig.CarrierMaxFlowSpeed else GameConfig.ChaserMaxFlowSpeed)
			* zoneMult
	)

	local mults = GameConfig.FlowComboMultipliers
	local mult = mults[math.clamp(flowTier, 1, #mults)] or 1.0
	local speed = math.min(maxFlow, base * mult)

	if now < boostBonusUntil then
		speed = math.min(GameConfig.MAX_SAFE_RUN_SPEED, speed + 8)
	end

	if now < hazardSlowUntil then
		speed *= HazardConfig.HitSlowMultiplier
	end

	-- Server-driven StickyCabbage 35% slow check
	local slowUntil = localPlayer:GetAttribute("StickySlowUntil")
	if typeof(slowUntil) == "number" and now < slowUntil then
		speed *= 0.65
	end

	return math.min(GameConfig.MAX_SAFE_RUN_SPEED, speed)
end

-- Set by the server: Escape Artist Mastery Lv 10 makes the flow last longer
local function getFlowSeconds(): number
	local seconds = localPlayer:GetAttribute("FlowDurationSeconds")
	return if typeof(seconds) == "number" then seconds else GameConfig.FlowDecayTime
end

local function bumpFlowCombo(now: number)
	flowTier = math.min(3, flowTier + 1)
	flowExpiresAt = now + getFlowSeconds()
end

local cleanMoveSignal = Instance.new("BindableEvent")

-- An obstacle beaten without a mistake: more flow, or a short burst of speed when the flow is full
local function cleanMove(kind: CleanMove, now: number)
	if flowTier >= 3 then
		boostBonusUntil = math.max(boostBonusUntil, now + CLEAN_MOVE_BOOST_SECONDS)
	end
	bumpFlowCombo(now)
	cleanMoveSignal:Fire(kind)
end

local function refreshFlowTimer(now: number)
	if flowTier > 1 then
		flowExpiresAt = now + getFlowSeconds()
	end
end

local function resetFlowCombo()
	flowTier = 1
	flowExpiresAt = 0
end

-- Stands up over a few frames: an instant HipHeight jump on a slope brakes the runner
local function restoreHipHeight()
	isStandingUp = true
end

local function stepHipHeight(hum: Humanoid, dt: number)
	if not isStandingUp then
		return
	end
	hum.HipHeight = math.min(origHipHeight, hum.HipHeight + STAND_UP_RATE * dt)
	isStandingUp = hum.HipHeight < origHipHeight
end

-- The local character glides past an obstacle it is already clearing, so a pixel-tight
-- vault or slide never stops the run. Collision comes back as soon as the runner is through.
local function passThrough(part: BasePart, now: number)
	if passThroughUntil[part] == nil then
		part.CanCollide = false
	end
	passThroughUntil[part] = now + PASS_THROUGH_SECONDS
end

local function restorePassedObstacles(now: number)
	for part, untilTime in passThroughUntil do
		if now >= untilTime then
			passThroughUntil[part] = nil
			part.CanCollide = true
		end
	end
end

local function carryMomentum(speed: number)
	momentumSpeed = math.clamp(math.max(momentumSpeed, speed), 0, GameConfig.MAX_SAFE_RUN_SPEED)
end

-- Eases the sprint speed toward its target instead of snapping between Flow tiers, zones and maneuvers
local function stepMomentum(target: number, horizSpeed: number, moving: boolean, dt: number): number
	if not moving then
		momentumSpeed = math.max(horizSpeed, momentumSpeed - MOMENTUM_BRAKE * dt)
	elseif momentumSpeed < target then
		momentumSpeed = math.min(target, momentumSpeed + MOMENTUM_ACCEL * dt)
	else
		momentumSpeed = math.max(target, momentumSpeed - MOMENTUM_DECEL * dt)
	end
	-- Never fall below the base sprint, so starting from a standstill stays snappy
	momentumSpeed = math.max(momentumSpeed, math.min(target, GameConfig.CarrierBaseSpeed))
	return momentumSpeed
end

-- False once the runner has passed either end of the panel
local function isBesideWall(wall: BasePart, position: Vector3, normal: Vector3): boolean
	local offset = wall.CFrame:PointToObjectSpace(position)
	local alongX = math.abs(normal:Dot(wall.CFrame.LookVector)) > 0.7
	return if alongX
		then math.abs(offset.X) <= wall.Size.X * 0.5
		else math.abs(offset.Z) <= wall.Size.Z * 0.5
end

local function steerToward(current: Vector3, hum: Humanoid, maxRadians: number): Vector3
	local move = Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z)
	if move.Magnitude < 0.1 then
		return current
	end
	local wanted = move.Unit
	local angle = math.atan2(current:Cross(wanted).Y, current:Dot(wanted))
	local turn = math.clamp(angle, -maxRadians, maxRadians)
	return CFrame.fromAxisAngle(Vector3.yAxis, turn):VectorToWorldSpace(current)
end

local function requestGroundJump(hum: Humanoid, now: number)
	coyoteUsed = true
	groundJumpUntil = now + GameConfig.CoyoteTimeSeconds
	hum.Jump = true
end

local function launchAirJump(hum: Humanoid, root: BasePart)
	local vel = root.AssemblyLinearVelocity
	local jumpSpeed = math.sqrt(2 * Workspace.Gravity * math.max(5.5, hum.JumpHeight))
	root.AssemblyLinearVelocity = Vector3.new(vel.X, math.max(vel.Y, jumpSpeed), vel.Z)
	hum:ChangeState(Enum.HumanoidStateType.Jumping)
end

-- The Nightmare Hare has the runner in its hand: the server anchors the character until release
local function isHeldByGuard(): boolean
	return localPlayer:GetAttribute("CapturedByGuard") ~= nil
end

local function canStartManeuver(): boolean
	if isHeldByGuard() then
		return false
	end
	if dropInSlide or localPlayer:GetAttribute("IsDanceTraining") == true then
		return false
	end
	if
		state == "SkyDrop"
		or state == "InterceptLaunch"
		or state == "AirBounce"
		or state == "Stumbled"
	then
		return false
	end
	return true
end

local function enterDash(now: number)
	local hum = cachedHum
	local root = cachedRoot
	if not hum or not root or not canStartManeuver() then
		return
	end
	if state == "Dash" or (now - lastDashAt) < DASH_COOLDOWN then
		return
	end

	-- Never lower HipHeight during Dash (fixes sinking into the ground completely!)
	restoreHipHeight()

	lastDashAt = now
	state = "Dash"
	dashEndsAt = now + DASH_DURATION
	wallSide = 0
	wallNormal = Vector3.zero

	dashDir = getMoveOrLookFlat(hum, root)
	-- Face the dash direction crisply without tilting the root part
	local pos = root.Position
	root.CFrame = CFrame.lookAt(pos, pos + dashDir)

	local inRun = isPlayerInRun(root)
	local burstSpeed = if inRun
		then computeTargetRunSpeed(now) + DASH_SPEED_BONUS
		else LOBBY_DASH_SPEED
	local grounded = hum.FloorMaterial ~= Enum.Material.Air
	local curVel = root.AssemblyLinearVelocity
	local yVel = if grounded then math.max(curVel.Y, 0) else math.max(curVel.Y, 6)
	root.AssemblyLinearVelocity = Vector3.new(dashDir.X * burstSpeed, yVel, dashDir.Z * burstSpeed)

	if inRun then
		refreshFlowTimer(now)
		-- The server sees positions late, so it is told about the dash to judge a chaser dodge
		if flowSyncRemote then
			flowSyncRemote:FireServer({ State = "Dash", FlowTier = flowTier })
		end
	end
	SpeedVFX.TriggerDashBurst(root.Position, dashDir)
end

local function enterSlide(now: number)
	local hum = cachedHum
	local root = cachedRoot
	if not hum or not root or not canStartManeuver() then
		return
	end
	if state == "Slide" or (now - lastSlideAt) < SLIDE_COOLDOWN then
		return
	end

	lastSlideAt = now
	state = "Slide"
	slideEndsAt = now + SLIDE_DURATION
	slidePassedGate = false
	wallSide = 0
	wallNormal = Vector3.zero

	slideDir = getMoveOrLookFlat(hum, root)
	local pos = root.Position
	root.CFrame = CFrame.lookAt(pos, pos + slideDir)

	-- Gentle HipHeight drop paired with the -56 deg procedural baseball-slide pose:
	-- clears < 3.0 studs under 4.2-stud SlideGates without burying legs underground!
	isStandingUp = false
	hum.HipHeight = math.max(SLIDE_MIN_HIP_HEIGHT, origHipHeight - SLIDE_HIP_REDUCTION)

	local inRun = isPlayerInRun(root)
	local burstSpeed = if inRun
		then computeTargetRunSpeed(now) + GameConfig.SlideBoost
		else LOBBY_SLIDE_SPEED
	local curVel = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity =
		Vector3.new(slideDir.X * burstSpeed, math.min(curVel.Y, 0), slideDir.Z * burstSpeed)

	if inRun then
		-- Award Flow boost immediately if sliding beneath a SlideGate!
		if SurfaceScanner.ScanSlideGate(root.Position, slideDir) ~= nil then
			slidePassedGate = true
			cleanMove("Slide", now)
		else
			refreshFlowTimer(now)
		end
	end
end

local function performWallKick(now: number)
	local root = cachedRoot
	if not root or state ~= "WallRun" then
		return
	end
	if now - wallRunStartedAt < WALL_RUN_MIN_KICK_TIME then
		return
	end

	local tangent = wallNormal:Cross(Vector3.yAxis)
	if tangent.Magnitude < 1e-3 then
		tangent = root.CFrame.LookVector
	else
		tangent = tangent.Unit
	end
	local lookFlat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if lookFlat.Magnitude > 1e-3 and tangent:Dot(lookFlat) < 0 then
		tangent = -tangent
	end

	local speed = computeTargetRunSpeed(now)
	root.AssemblyLinearVelocity = wallNormal * 34 + tangent * (speed * 0.96) + Vector3.new(0, 48, 0)

	wallKickLockSide = wallSide
	wallKickLockUntil = now + GameConfig.WallKickCooldown
	wallSide = 0
	wallNormal = Vector3.zero
	state = "Airborne"
	carryMomentum(speed)
	cleanMove("WallKick", now)
end

local function triggerObstacleHit(obstacle: BasePart, now: number, root: BasePart)
	passThrough(obstacle, now)
	restoreHipHeight()
	wallSide = 0
	wallNormal = Vector3.zero
	state = "Stumbled"
	stumbleEndsAt = now + OBSTACLE_STUMBLE_SECONDS
	hazardSlowUntil = math.max(hazardSlowUntil, now + OBSTACLE_SLOW_SECONDS)
	momentumSpeed = 0
	flowTier = math.max(1, flowTier - 1)
	refreshFlowTimer(now)
	local vel = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(vel.X * 0.35, math.max(vel.Y, 10), vel.Z * 0.35)
	CameraEngine.TriggerShake(0.75, 0.24)
	cleanMoveSignal:Fire("Hit")
end

-- Real obstacle checks: spike walls (VaultBlock) require jumping over, laser gates (SlideGate)
-- require sliding under. Hitting either triggers a Stumbled slow + Flow drop so chasers close in!
local function checkObstacles(now: number, hum: Humanoid, root: BasePart, horizSpeed: number)
	if horizSpeed < 10 then
		return
	end
	local vel = root.AssemblyLinearVelocity
	local flat = Vector3.new(vel.X, 0, vel.Z)
	if flat.Magnitude < 1e-3 then
		return
	end
	local dir = flat.Unit
	local lookahead = math.max(2.6, horizSpeed * OBSTACLE_HIT_LOOKAHEAD)
	local footY = root.Position.Y - root.Size.Y * 0.5 - hum.HipHeight

	-- 1. Spike barricade (VaultBlock): clear by jumping over; running into spikes stumbles!
	local vaultHit = SurfaceScanner.ScanVault(root.Position, dir, lookahead)
	if vaultHit and vaultHit.Instance:IsA("BasePart") then
		local block = vaultHit.Instance
		if passThroughUntil[block] == nil then
			local topY = block.Position.Y + block.Size.Y * 0.5
			if footY >= topY - OBSTACLE_CLEAR_MARGIN then
				passThrough(block, now)
				cleanMove("Jump", now)
			else
				triggerObstacleHit(block, now, root)
				return
			end
		end
	end

	if hum.FloorMaterial == Enum.Material.Air then
		local below = SurfaceScanner.ScanVaultBelow(root.Position)
		if below and passThroughUntil[below] == nil then
			local topY = below.Position.Y + below.Size.Y * 0.5
			if footY >= topY - OBSTACLE_CLEAR_MARGIN then
				passThrough(below, now)
				cleanMove("Jump", now)
			end
		end
	end

	-- 2. Overhead laser gate (SlideGate): must slide under! Standing/jumping into the bar stumbles!
	if state ~= "Slide" then
		local gateHit = SurfaceScanner.ScanSlideGate(root.Position, dir, lookahead)
		if gateHit and gateHit.Instance:IsA("BasePart") then
			local gate = gateHit.Instance
			if passThroughUntil[gate] == nil then
				local barBottomY = gate.Position.Y - gate.Size.Y * 0.5
				local barTopY = gate.Position.Y + gate.Size.Y * 0.5
				local headY = root.Position.Y + 2.2
				if footY < barTopY and headY >= barBottomY then
					triggerObstacleHit(gate, now, root)
				end
			end
		end
	end
end

local function launchFromBounce(pad: BasePart, now: number, hum: Humanoid, root: BasePart)
	lastBounceAt = now
	local rise = pad:GetAttribute("Rise")
	local height = if typeof(rise) == "number" then rise else BOUNCE_DEFAULT_RISE
	local look = pad.CFrame.LookVector
	local forward = Vector3.new(look.X, 0, look.Z).Unit
	local speed = math.clamp(currentSpeed, BOUNCE_MIN_SPEED, BOUNCE_MAX_SPEED)
	restoreHipHeight()
	state = "Airborne"
	coyoteUsed = true -- the bounce is the jump
	groundJumpUntil = -10
	root.AssemblyLinearVelocity = forward * speed
		+ Vector3.new(0, math.sqrt(2 * Workspace.Gravity * height), 0)
	hum:ChangeState(Enum.HumanoidStateType.Freefall)
	momentumSpeed = speed
	CameraEngine.TriggerFovPunch(8, 0.45)
	cleanMove("Bounce", now)
end

local function tryLedgeAssist(now: number, hum: Humanoid, root: BasePart, horizSpeed: number)
	local vel = root.AssemblyLinearVelocity
	if horizSpeed < 14 or vel.Y > 8 or now - lastLedgeAssistAt < LEDGE_ASSIST_COOLDOWN then
		return
	end
	local dir = Vector3.new(vel.X, 0, vel.Z).Unit
	local reach = math.max(2.4, horizSpeed * 0.06)
	local footY = root.Position.Y - root.Size.Y * 0.5 - hum.HipHeight
	local shin = Vector3.new(root.Position.X, footY + 0.4, root.Position.Z)
	local face = Workspace:Raycast(shin, dir * reach, ledgeParams)
	if not face or math.abs(face.Normal.Y) > 0.5 or face.Instance.Name == "VaultBlock" then
		return
	end
	-- Measure the real top surface just past the edge (works on sloped decks too)
	local above = face.Position + dir * 0.6 + Vector3.new(0, LEDGE_ASSIST_MAX_HEIGHT + 0.5, 0)
	local top =
		Workspace:Raycast(above, Vector3.new(0, -LEDGE_ASSIST_MAX_HEIGHT - 1, 0), ledgeParams)
	if not top or top.Normal.Y < 0.7 then
		return
	end
	local rise = top.Position.Y - footY
	if rise <= 0.1 or rise > LEDGE_ASSIST_MAX_HEIGHT then
		return
	end
	lastLedgeAssistAt = now
	local up = math.sqrt(2 * Workspace.Gravity * (rise + 1))
	root.AssemblyLinearVelocity = Vector3.new(vel.X, math.max(vel.Y, up), vel.Z)
end

-- Behind the runner, looking down the track
local function setDropInCamera(travelDir: Vector3)
	local flat = Vector3.new(travelDir.X, 0, travelDir.Z)
	if flat.Magnitude < 1e-3 then
		return
	end
	local slope = math.asin(math.clamp(travelDir.Y, -1, 1))
	local pitch = slope + DROP_IN_CAMERA_PITCH_BIAS
	CameraEngine.SetFollowLook(flat.Unit * math.cos(pitch) + Vector3.new(0, math.sin(pitch), 0))
end

-- A jump during the ride would shake the runner off the path for a frame
local function lockJump(hum: Humanoid)
	jumpLockedHum = hum
	hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
end

local function unlockJump()
	local hum = jumpLockedHum
	if hum then
		jumpLockedHum = nil
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	end
end

-- Safe to call from anywhere: leaves no lowered hips, camera pull, jump lock or slide behind
local function cancelDropIn()
	activeArc = nil
	unlockJump()
	CameraEngine.SetFollowLook(nil)
	if dropInSlide then
		dropInSlide = nil
		restoreHipHeight()
	end
end

local function beginDropInSlide(startedAt: number, path: DropInSlide.SlidePath, hum: Humanoid)
	dropInSlide = path
	dropInSlideStartedAt = startedAt
	dropInSlideLastPos = path.Top
	state = "Slide"
	isStandingUp = false
	hum.HipHeight = math.max(SLIDE_MIN_HIP_HEIGHT, origHipHeight - SLIDE_HIP_REDUCTION)
end

local function stepDropInSlide(now: number, path: DropInSlide.SlidePath, root: BasePart)
	-- Caught, sent home or corrected by the server: let go instead of fighting it
	if root.Anchored or (root.Position - dropInSlideLastPos).Magnitude > DROP_IN_ABORT_DISTANCE then
		cancelDropIn()
		state = "Airborne"
		return
	end

	local elapsed = now - dropInSlideStartedAt
	local pos, dir, speed = DropInSlide.Sample(path, elapsed)
	local forward = Vector3.new(dir.X, 0, dir.Z).Unit
	root.CFrame = CFrame.lookAt(pos, pos + forward)
	root.AssemblyLinearVelocity = dir * speed
	root.AssemblyAngularVelocity = Vector3.zero
	dropInSlideLastPos = pos
	currentSpeed = speed

	if elapsed >= path.Duration then
		-- The player takes over at full speed on flat ground, already facing down the track
		cancelDropIn()
		state = "AutoSprint"
		root.AssemblyLinearVelocity = forward * speed
		carryMomentum(speed)
		refreshFlowTimer(now)
		boostBonusUntil = now + 0.7
		wasGroundedLastFrame = false -- a jump pressed right at the end still counts
	else
		setDropInCamera(dir)
	end
end

local function startBezierArc(
	kind: "SkyDrop" | "InterceptLaunch",
	startPos: Vector3,
	targetPos: Vector3,
	duration: number,
	exitSpeed: number
)
	cancelDropIn()
	restoreHipHeight()
	wallSide = 0
	local landing = targetPos + Vector3.new(0, 4.5, 0)
	local arcDuration = math.clamp(duration, 0.35, 2.0)
	local slidePath: DropInSlide.SlidePath? = nil
	local root = cachedRoot
	local hum = cachedHum
	if kind == "SkyDrop" and root and hum then
		lockJump(hum)
		local slideHip = math.max(SLIDE_MIN_HIP_HEIGHT, origHipHeight - SLIDE_HIP_REDUCTION)
		local path = DropInSlide.Create(
			targetPos,
			GameConfig.WorldCoordinates.DropInRampEnd,
			root.Size.Y * 0.5 + slideHip,
			exitSpeed,
			GameConfig.DropInSlideExitSpeed
		)
		slidePath = path
		landing = path.Top
		-- Drop from where the character really is, so the hand-off from the apex never pops
		if (root.Position - startPos).Magnitude < DROP_IN_POP_LIMIT then
			startPos = root.Position
		end
		setDropInCamera(path.Direction)
	end
	local arcLift = math.max(24, math.abs(startPos.Y - landing.Y) * 0.22)
	local p1 = startPos:Lerp(landing, 0.30) + Vector3.new(0, arcLift, 0)
	local p2 = startPos:Lerp(landing, 0.72) + Vector3.new(0, 16, 0)
	if slidePath then
		-- Arrive along the ramp at exactly the slide's entry speed: no bump on landing
		p2 = landing - slidePath.Direction * (slidePath.EntrySpeed * arcDuration / 3)
	end

	activeArc = {
		Kind = kind,
		P0 = startPos,
		P1 = p1,
		P2 = p2,
		P3 = landing,
		StartedAt = os.clock(),
		Duration = arcDuration,
		ExitSpeed = exitSpeed,
		Slide = slidePath,
	}
	state = kind
	bumpFlowCombo(os.clock())
end

local function cacheCharacterMotors(character: Model)
	table.clear(cachedMotors)
	isR6Rig = character:FindFirstChild("Torso") ~= nil
	for _, desc in character:GetDescendants() do
		if desc:IsA("Motor6D") or desc:IsA("AnimationConstraint") then
			cachedMotors[desc.Name] = desc
		end
	end
end

local function bindCharacter(character: Model)
	charJanitor:Cleanup()
	cachedHum = nil
	cachedRoot = nil
	table.clear(cachedMotors)
	dashPoseWeight = 0
	slidePoseWeight = 0
	cancelDropIn()
	wallSide = 0
	state = "Lobby"
	resetFlowCombo()

	local hum = character:WaitForChild("Humanoid", 5)
	local root = character:WaitForChild("HumanoidRootPart", 5)
	if not hum or not hum:IsA("Humanoid") or not root or not root:IsA("BasePart") then
		return
	end
	cachedHum = hum
	cachedRoot = root
	origHipHeight = math.max(1.5, hum.HipHeight)
	isStandingUp = false
	momentumSpeed = 0
	ledgeParams.FilterDescendantsInstances = { character }
	cacheCharacterMotors(character)

	charJanitor:Add(hum.Died:Connect(function()
		cancelDropIn()
		wallSide = 0
		dashPoseWeight = 0
		slidePoseWeight = 0
		state = "Lobby"
		resetFlowCombo()
	end))
end

local ARM_JOINT_NAMES: { [string]: boolean } = {
	LeftShoulder = true,
	RightShoulder = true,
	LeftElbow = true,
	RightElbow = true,
	LeftWrist = true,
	RightWrist = true,
	["Left Shoulder"] = true,
	["Right Shoulder"] = true,
}

-- Applies crisp procedural Dash & Power-Slide poses to Motor6D/AnimationConstraint.Transform
-- during RunService.PreSimulation (official Roblox timing: right after Animator, before batch apply!).
-- When carrying an egg, legs & torso still Dash/Slide while arms stay clutching the egg in front!
local function onPreSimulationPose(dt: number)
	if not isPupuWorldActive() or not cachedHum or cachedHum.Health <= 0 then
		dashPoseWeight = 0
		slidePoseWeight = 0
		return
	end
	if localPlayer:GetAttribute("IsDanceTraining") == true then
		dashPoseWeight = 0
		slidePoseWeight = 0
		return
	end

	local clampedDt = math.min(dt, 0.05)
	local wantDash = if state == "Dash" then 1 else 0
	local wantSlide = if state == "Slide" then 1 else 0

	local dashRate = if wantDash > dashPoseWeight then 24 else 14
	local slideRate = if wantSlide > slidePoseWeight then 22 else 13
	dashPoseWeight += (wantDash - dashPoseWeight) * (1 - math.exp(-dashRate * clampedDt))
	slidePoseWeight += (wantSlide - slidePoseWeight) * (1 - math.exp(-slideRate * clampedDt))

	if dashPoseWeight < 0.01 then
		dashPoseWeight = 0
	end
	if slidePoseWeight < 0.01 then
		slidePoseWeight = 0
	end

	if dashPoseWeight == 0 and slidePoseWeight == 0 then
		return
	end

	local carryingEgg = isPlayerCarrier()
	local dashTable = if isR6Rig then R6_DASH_POSE else R15_DASH_POSE
	local slideTable = if isR6Rig then R6_SLIDE_POSE else R15_SLIDE_POSE

	if dashPoseWeight > 0 then
		for jointName, targetCf in dashTable do
			if carryingEgg and ARM_JOINT_NAMES[jointName] then
				continue
			end
			local joint = cachedMotors[jointName]
			if joint and joint.Parent then
				joint.Transform = joint.Transform:Lerp(targetCf, dashPoseWeight)
			end
		end
	end

	if slidePoseWeight > 0 then
		for jointName, targetCf in slideTable do
			if carryingEgg and ARM_JOINT_NAMES[jointName] then
				continue
			end
			local joint = cachedMotors[jointName]
			if joint and joint.Parent then
				joint.Transform = joint.Transform:Lerp(targetCf, slidePoseWeight)
			end
		end
	end
end

local function dropManeuvers()
	cancelDropIn()
	wallSide = 0
	wallNormal = Vector3.zero
	jumpBufferUntil = -10
	groundJumpUntil = -10
	pendingThrow = nil
	restoreHipHeight()
end

-- A strike throws the runner clear of the monster. It never costs speed, and with no safe
-- direction (over a chasm) the runner keeps their own line instead of stopping in mid-air.
local function applyGuardThrow(root: BasePart, impulse: Vector3, now: number)
	if state == "WallRun" then
		return -- knocked off the wall would mean falling into the chasm
	end
	local flat = Vector3.new(impulse.X, 0, impulse.Z)
	local horizontal = lastRunVelocity
	if flat.Magnitude > 1 then
		local speed = math.max(flat.Magnitude, lastRunVelocity.Magnitude)
		horizontal = flat.Unit * math.min(speed, GameConfig.MAX_SAFE_RUN_SPEED)
	end
	local isSlow = lastRunVelocity.Magnitude < flat.Magnitude
	dropManeuvers()
	coyoteUsed = true
	if isSlow then
		-- Standing still, the Humanoid would brake the throw at once: hold it like a vault hop
		state = "Vault"
		vaultDir = flat.Unit
		vaultSpeed = horizontal.Magnitude
		vaultEndsAt = now + GUARD_THROW_HOLD_SECONDS
	else
		state = "Airborne"
	end
	root.AssemblyLinearVelocity = horizontal + Vector3.new(0, impulse.Y, 0)
	carryMomentum(horizontal.Magnitude)
end

local function onPreSimulation(dt: number)
	local inPupu = isPupuWorldActive()
	local hum = cachedHum
	local root = cachedRoot
	if not inPupu or not hum or not root or hum.Health <= 0 or not root.Parent then
		CameraEngine.SetTelemetry(false, "Lobby", 0, 1, 0)
		SpeedVFX.SetTelemetry(false, "Lobby", 1)
		return
	end

	local now = os.clock()
	restorePassedObstacles(now)
	stepHipHeight(hum, dt)

	if isHeldByGuard() then
		if not isHeld then
			isHeld = true
			dropManeuvers()
			resetFlowCombo()
			momentumSpeed = 0
			currentSpeed = 0
			state = "Lobby"
		end
		CameraEngine.SetTelemetry(false, "Lobby", 0, 1, 0)
		SpeedVFX.SetTelemetry(false, "Lobby", 1)
		return
	end
	isHeld = false

	-- Expire Flow Combo if idle past the flow time
	if flowTier > 1 and now >= flowExpiresAt then
		flowTier -= 1
		flowExpiresAt = if flowTier > 1 then now + getFlowSeconds() else 0
	end

	-- 1. Active Cubic Bezier Arc (SkyDrop or ChaserInterceptLaunch)
	local arc = activeArc
	if arc then
		local t = math.clamp((now - arc.StartedAt) / arc.Duration, 0, 1)
		local pos = evalCubicBezier(arc.P0, arc.P1, arc.P2, arc.P3, t)
		local nextPos = evalCubicBezier(arc.P0, arc.P1, arc.P2, arc.P3, math.min(1, t + 0.04))
		local tangent = nextPos - pos
		local flatTan = Vector3.new(tangent.X, 0, tangent.Z)
		local lookDir = if flatTan.Magnitude > 1e-3 then flatTan.Unit else Vector3.new(0, 0, -1)

		root.CFrame = CFrame.lookAt(pos, pos + lookDir)
		root.AssemblyLinearVelocity = Vector3.zero
		currentSpeed = arc.ExitSpeed

		if t >= 1 and arc.Slide then
			activeArc = nil
			-- Counted from the arc's exact end and stepped at once, so no frame stands still
			beginDropInSlide(arc.StartedAt + arc.Duration, arc.Slide, hum)
			stepDropInSlide(now, arc.Slide, root)
		elseif t >= 1 then
			activeArc = nil
			state = "AutoSprint"
			root.AssemblyLinearVelocity = lookDir * arc.ExitSpeed
			carryMomentum(arc.ExitSpeed)
			boostBonusUntil = now + 0.7
		end

		CameraEngine.SetTelemetry(true, state, currentSpeed, flowTier, 0)
		SpeedVFX.SetTelemetry(true, state, flowTier)
		return
	end

	-- [M12-15] Automatic ramp slide: no input until the runner reaches the plaza
	local slide = dropInSlide
	if slide then
		stepDropInSlide(now, slide, root)
		CameraEngine.SetTelemetry(true, state, currentSpeed, flowTier, 0)
		SpeedVFX.SetTelemetry(true, state, flowTier)
		return
	end

	local inRun = isPlayerInRun(root)
	local throw = pendingThrow
	pendingThrow = nil
	if throw and inRun then
		applyGuardThrow(root, throw, now)
	end
	local vel = root.AssemblyLinearVelocity
	lastRunVelocity = Vector3.new(vel.X, 0, vel.Z)
	local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local grounded = hum.FloorMaterial ~= Enum.Material.Air

	-- [DEV 1] Coyote Time (0.14s) & Jump Input Buffering (0.14s) state tracking
	if grounded then
		lastGroundedAt = now
		coyoteUsed = false
		if not wasGroundedLastFrame and now <= jumpBufferUntil and canStartManeuver() then
			jumpBufferUntil = -10
			if state == "Slide" then
				restoreHipHeight()
				state = "Airborne"
			end
			requestGroundJump(hum, now)
		end
	elseif now <= groundJumpUntil then
		-- At full speed the runner can leave the edge before the Humanoid acts on the jump
		groundJumpUntil = -10
		if vel.Y < LOST_JUMP_MAX_RISE then
			launchAirJump(hum, root)
			vel = root.AssemblyLinearVelocity
		end
	end
	wasGroundedLastFrame = grounded

	-- Real obstacle collision checks: jump over spikes (VaultBlock) & slide under lasers (SlideGate)
	if inRun and state ~= "Stumbled" and state ~= "Vault" then
		checkObstacles(now, hum, root, horizSpeed)
	end

	if inRun and grounded and state ~= "Stumbled" and now - lastBounceAt >= BOUNCE_COOLDOWN then
		local pad = SurfaceScanner.ScanTrackBounce(root.Position)
		if pad then
			launchFromBounce(pad, now, hum, root)
			return
		end
	end

	-- 2. Active Dash State (works seamlessly in BOTH Lobby & Escape Highway, zero HipHeight drop!)
	if state == "Dash" then
		if now < dashEndsAt and localPlayer:GetAttribute("IsDanceTraining") ~= true then
			local remainRatio = math.clamp((dashEndsAt - now) / DASH_DURATION, 0, 1)
			local baseSpd = if inRun then computeTargetRunSpeed(now) else LOBBY_WALK_SPEED
			local bonus = if inRun then DASH_SPEED_BONUS else (LOBBY_DASH_SPEED - LOBBY_WALK_SPEED)
			local dSpeed = baseSpd + bonus * (0.45 + 0.55 * remainRatio)
			-- Grounded dashes keep the slope's vertical speed, so hills no longer fight the dash
			local yVel = if grounded then vel.Y else math.max(vel.Y, -2)
			dashDir = steerToward(dashDir, hum, DASH_STEER_RATE * dt)
			root.AssemblyLinearVelocity = Vector3.new(dashDir.X * dSpeed, yVel, dashDir.Z * dSpeed)
			currentSpeed = dSpeed
			CameraEngine.SetTelemetry(true, "Dash", currentSpeed, flowTier, 0)
			SpeedVFX.SetTelemetry(true, "Dash", flowTier)
			return
		else
			carryMomentum(horizSpeed)
			state = if not inRun then "Lobby" elseif grounded then "AutoSprint" else "Airborne"
		end
	end

	-- 3. Active Slide State (works seamlessly in BOTH Lobby & Escape Highway, clears 4.2-stud SlideGates!)
	if state == "Slide" then
		local gateHit = if inRun then SurfaceScanner.ScanSlideGate(root.Position, slideDir) else nil
		local underGate = gateHit ~= nil
		if gateHit and gateHit.Instance:IsA("BasePart") then
			passThrough(gateHit.Instance, now)
		end
		if underGate and not slidePassedGate then
			slidePassedGate = true
			cleanMove("Slide", now)
		end

		if
			(now < slideEndsAt or underGate)
			and localPlayer:GetAttribute("IsDanceTraining") ~= true
		then
			local remainRatio = math.clamp((slideEndsAt - now) / SLIDE_DURATION, 0, 1)
			local baseSpd = if inRun then computeTargetRunSpeed(now) else LOBBY_WALK_SPEED
			local bonus = if inRun
				then GameConfig.SlideBoost
				else (LOBBY_SLIDE_SPEED - LOBBY_WALK_SPEED)
			local sSpeed = baseSpd + bonus * remainRatio
			slideDir = steerToward(slideDir, hum, SLIDE_STEER_RATE * dt)
			local yVel = if grounded then vel.Y else math.min(vel.Y, 0)
			root.AssemblyLinearVelocity =
				Vector3.new(slideDir.X * sSpeed, yVel, slideDir.Z * sSpeed)
			currentSpeed = sSpeed
			CameraEngine.SetTelemetry(true, "Slide", currentSpeed, flowTier, 0)
			SpeedVFX.SetTelemetry(true, "Slide", flowTier)
			return
		else
			restoreHipHeight()
			carryMomentum(horizSpeed)
			state = if not inRun then "Lobby" elseif grounded then "AutoSprint" else "Airborne"
		end
	end

	-- 4. Safe Home Lobby idle/walk check
	if not inRun then
		if state ~= "Lobby" then
			restoreHipHeight()
			state = "Lobby"
			wallSide = 0
			momentumSpeed = 0
			resetFlowCombo()
		end
		local isDancing = localPlayer:GetAttribute("IsDanceTraining") == true
		hum.WalkSpeed = if isDancing then 0 else LOBBY_WALK_SPEED
		currentSpeed = horizSpeed
		CameraEngine.SetTelemetry(true, "Lobby", currentSpeed, 1, 0)
		SpeedVFX.SetTelemetry(true, "Lobby", 1)
		return
	end

	-- 5. Stumbled (0.55s after taking a hit)
	if state == "Stumbled" then
		restoreHipHeight()
		hum.WalkSpeed = 18
		momentumSpeed = 0
		if now >= stumbleEndsAt then
			state = "AutoSprint"
		end
		currentSpeed = horizSpeed
		CameraEngine.SetTelemetry(true, state, currentSpeed, flowTier, 0)
		SpeedVFX.SetTelemetry(true, state, flowTier)
		return
	end

	local targetRunSpeed = computeTargetRunSpeed(now)

	-- 6. BoostRamp & FallbackFloor floor detection
	if grounded then
		if
			(now - lastBoostAt) >= BOOST_COOLDOWN and SurfaceScanner.ScanBoostRamp(root.Position)
		then
			lastBoostAt = now
			boostBonusUntil = now + 1.1
			bumpFlowCombo(now)
			-- A boost only ever adds speed, and keeps the feet on the deck
			local boostDir = getMoveOrLookFlat(hum, root)
			local launchSpeed = math.max(
				horizSpeed,
				math.min(GameConfig.MAX_SAFE_RUN_SPEED, targetRunSpeed + BOOST_SPEED_BONUS)
			)
			root.AssemblyLinearVelocity =
				Vector3.new(boostDir.X * launchSpeed, vel.Y, boostDir.Z * launchSpeed)
			carryMomentum(launchSpeed)
		elseif SurfaceScanner.ScanFallbackFloor(root.Position) then
			if flowTier > 1 then
				resetFlowCombo()
			end
		end
	end

	-- 7. Active Vault State (gravity shapes the hop; only the forward speed is held)
	if state == "Vault" then
		if now < vaultEndsAt then
			vaultDir = steerToward(vaultDir, hum, DASH_STEER_RATE * dt)
			root.AssemblyLinearVelocity =
				Vector3.new(vaultDir.X * vaultSpeed, vel.Y, vaultDir.Z * vaultSpeed)
			currentSpeed = vaultSpeed
		else
			state = if grounded then "AutoSprint" else "Airborne"
		end
	-- 8. Curved 110-degree WallRun State (PreSimulation tangent + WallStickForce!)
	elseif state == "WallRun" then
		local wallScan = SurfaceScanner.ScanWallRun(
			root.Position,
			root.CFrame.RightVector,
			root.CFrame.LookVector,
			WALL_RUN_REACH
		)
		if
			wallScan
			and not grounded
			and (now - wallRunStartedAt) < WALL_RUN_MAX_DURATION
			and wallScan.Side == wallSide
			and wallScan.Normal:Dot(wallNormal) > WALL_RUN_MIN_NORMAL_MATCH
			and isBesideWall(wallScan.Part, root.Position, wallScan.Normal)
		then
			wallNormal = wallScan.Normal
			local tangent = wallNormal:Cross(Vector3.yAxis)
			if tangent.Magnitude < 1e-3 then
				tangent = root.CFrame.LookVector
			else
				tangent = tangent.Unit
			end
			local refFwd = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
			if refFwd.Magnitude > 1e-3 and tangent:Dot(refFwd) < 0 then
				tangent = -tangent
			end

			local runSpeed = math.max(targetRunSpeed, momentumSpeed, 50)
			local pull = math.clamp(
				wallScan.Distance * WALL_RUN_PULL_RATE,
				GameConfig.WallStickForce * 0.28,
				WALL_RUN_MAX_PULL
			)
			local stickForce = -wallNormal * pull
			-- Follow the wall's own slope and never sink below the landing deck
			local wall = wallScan.Part
			local along = wall.CFrame.LookVector
			if along:Dot(tangent) < 0 then
				along = -along
			end
			wallRunRise = math.clamp(
				wallRunRise - Workspace.Gravity * GameConfig.WallRunGravityScale * dt,
				-2.5,
				WALL_RUN_MAX_RISE
			)
			local height = wall.CFrame:PointToObjectSpace(root.Position).Y + wall.Size.Y * 0.5
			if height < WALL_RUN_MIN_HEIGHT then
				wallRunRise =
					math.max(wallRunRise, (WALL_RUN_MIN_HEIGHT - height) * WALL_RUN_LIFT_RATE)
			end
			local nextY = along.Y * runSpeed + wallRunRise
			local desiredVel = tangent * runSpeed + stickForce + Vector3.new(0, nextY, 0)
			root.AssemblyLinearVelocity = desiredVel
			wallRunVelocity = tangent * runSpeed
			refreshFlowTimer(now)
			currentSpeed = runSpeed
		else
			carryMomentum(wallRunVelocity.Magnitude)
			if not grounded then
				-- Running off the end of a wall pops the runner up and back over the landing deck
				root.AssemblyLinearVelocity = wallRunVelocity
					+ wallNormal * WALL_RUN_EXIT_NUDGE
					+ Vector3.new(0, math.max(vel.Y, WALL_RUN_EXIT_HOP), 0)
			end
			wallSide = 0
			wallNormal = Vector3.zero
			state = if grounded then "AutoSprint" else "Airborne"
		end
	-- 9. Standard AutoSprint / Airborne / AirBounce
	else
		local slowUntil = localPlayer:GetAttribute("StickySlowUntil")
		if typeof(slowUntil) == "number" and now < slowUntil then
			momentumSpeed = math.min(momentumSpeed, targetRunSpeed) -- slows bite immediately
		end
		local runSpeed =
			stepMomentum(targetRunSpeed, horizSpeed, hum.MoveDirection.Magnitude > 0.06, dt)
		hum.WalkSpeed = runSpeed
		-- [DEV 1] Mobile Auto-Sprint assist: smoothly sprint forward along camera look if no thumbstick push
		if
			UserInputService.TouchEnabled
			and hum.MoveDirection.Magnitude < 0.06
			and localPlayer:GetAttribute("IsDanceTraining") ~= true
		then
			local cam = Workspace.CurrentCamera
			local camLook = if cam then cam.CFrame.LookVector else root.CFrame.LookVector
			local autoDir = Vector3.new(camLook.X, 0, camLook.Z)
			if autoDir.Magnitude > 1e-3 then
				hum:Move(autoDir.Unit, false)
			end
		end
		currentSpeed = math.max(horizSpeed, hum.MoveDirection.Magnitude * runSpeed)

		if not grounded then
			tryLedgeAssist(now, hum, root, horizSpeed)
			if vel.Y > 75 or root.Position.Y > 110 then
				state = "AirBounce"
			else
				state = "Airborne"
			end

			if horizSpeed >= 18 and vel.Y > -65 and root.Position.Y < 115 then
				local wallScan = SurfaceScanner.ScanWallRun(
					root.Position,
					root.CFrame.RightVector,
					root.CFrame.LookVector,
					WALL_RUN_REACH
				)
				if
					wallScan
					and not (wallScan.Side == wallKickLockSide and now < wallKickLockUntil)
				then
					state = "WallRun"
					wallNormal = wallScan.Normal
					wallSide = wallScan.Side
					wallRunStartedAt = now
					wallRunRise = vel.Y
					wallRunVelocity = Vector3.new(vel.X, 0, vel.Z)
					bumpFlowCombo(now)
				end
			end
		else
			state = "AutoSprint"
		end
	end

	-- Sync camera & pooled VFX
	CameraEngine.SetTelemetry(true, state, currentSpeed, flowTier, wallSide)
	SpeedVFX.SetTelemetry(true, state, flowTier)

	-- Throttled state telemetry to server
	if
		flowSyncRemote
		and (
			flowTier ~= lastSyncedTier
			or state ~= lastSyncedState
			or (now - lastFlowSyncAt) >= FLOW_SYNC_INTERVAL
		)
	then
		lastFlowSyncAt = now
		lastSyncedTier = flowTier
		lastSyncedState = state
		flowSyncRemote:FireServer({
			State = state,
			FlowTier = flowTier,
		})
	end
end

local MovementController = {
	Order = 50,
}

function MovementController.RequestDash()
	enterDash(os.clock())
end

function MovementController.RequestSlide()
	enterSlide(os.clock())
end

local function handleJumpInput(now: number)
	local hum = cachedHum
	local root = cachedRoot
	if not hum or not root or isHeldByGuard() then
		return
	end
	if activeArc or dropInSlide then
		jumpBufferUntil = now + GameConfig.JumpBufferSeconds
		return
	end
	if state == "WallRun" then
		performWallKick(now)
		return
	end
	if state == "Slide" then
		-- Slide-jump cancel preserves full Slide momentum!
		restoreHipHeight()
		state = "Airborne"
		local flat = root.AssemblyLinearVelocity
		carryMomentum(Vector3.new(flat.X, 0, flat.Z).Magnitude)
		requestGroundJump(hum, now)
		return
	end

	local grounded = hum.FloorMaterial ~= Enum.Material.Air
	if grounded then
		requestGroundJump(hum, now)
	elseif not coyoteUsed and (now - lastGroundedAt) <= GameConfig.CoyoteTimeSeconds then
		-- [DEV 1] Coyote Time (0.14s) grace jump after running off a ledge!
		coyoteUsed = true
		jumpBufferUntil = -10
		launchAirJump(hum, root)
	else
		-- [DEV 1] Queue Jump Input Buffer (0.14s) so tapping jump right before landing fires instantly!
		jumpBufferUntil = now + GameConfig.JumpBufferSeconds
	end
end

function MovementController.RequestJump()
	handleJumpInput(os.clock())
end

-- A biome hazard hit costs one flow tier and some speed, but never stops the runner
function MovementController.ApplyHazardHit()
	local now = os.clock()
	hazardSlowUntil = now + HazardConfig.HitSlowSeconds
	momentumSpeed *= HazardConfig.HitSlowMultiplier
	flowTier = math.max(1, flowTier - 1)
	refreshFlowTimer(now)
	cleanMoveSignal:Fire("Hit")
end

-- Fires with a CleanMove each time the runner beats an obstacle, and with "Hit" on a mistake
MovementController.CleanMoved = cleanMoveSignal.Event

-- A biome hazard on the runner's own road went by without a hit
function MovementController.ReportHazardCleared()
	cleanMove("Hazard", os.clock())
end

function MovementController.GetTelemetry(): FlowTelemetry
	local now = os.clock()
	local decayAlpha = if flowTier > 1
		then math.clamp((flowExpiresAt - now) / getFlowSeconds(), 0, 1)
		else 0
	local root = cachedRoot
	return {
		InPupuMode = isPupuWorldActive(),
		InRunZone = if root then isPlayerInRun(root) else false,
		State = state,
		FlowTier = flowTier,
		FlowDecayAlpha = decayAlpha,
		SpeedStudsPerSec = currentSpeed,
		IsCarrier = isPlayerCarrier(),
		WallSide = wallSide,
		DashCooldown = math.clamp(1 - (now - lastDashAt) / DASH_COOLDOWN, 0, 1),
	}
end

function MovementController.Init()
	if initialized then
		return
	end
	initialized = true
end

function MovementController.Start()
	flowSyncRemote = Remotes.WaitForEvent(Remotes.EventNames.FlowStateSync, 10)

	local skyDropRemote = Remotes.WaitForEvent(Remotes.EventNames.SkyDropApproved, 10)
	if skyDropRemote then
		globalJanitor:Add(skyDropRemote.OnClientEvent:Connect(function(payload: any)
			if typeof(payload) ~= "table" then
				return
			end
			local root = cachedRoot
			local startPos = if typeof(payload.StartPos) == "Vector3"
				then payload.StartPos
				elseif root then root.Position
				else GameConfig.WorldCoordinates.DropInStart
			local targetPos = if typeof(payload.TargetPos) == "Vector3"
				then payload.TargetPos
				else GameConfig.WorldCoordinates.DropInStart
			local duration = if typeof(payload.Duration) == "number"
				then payload.Duration
				else GameConfig.DropInDuration
			local exitSpeed = if typeof(payload.DropInSpeed) == "number"
				then payload.DropInSpeed
				else GameConfig.DropInSpeed

			startBezierArc("SkyDrop", startPos, targetPos, duration, exitSpeed)
		end))
	end

	local interceptRemote = Remotes.WaitForEvent(Remotes.EventNames.InterceptApproved, 10)
	if interceptRemote then
		globalJanitor:Add(interceptRemote.OnClientEvent:Connect(function(payload: any)
			if typeof(payload) ~= "table" then
				return
			end
			local root = cachedRoot
			local startPos = if typeof(payload.StartPos) == "Vector3"
				then payload.StartPos
				elseif root then root.Position
				else Vector3.zero
			local targetPos = if typeof(payload.TargetPos) == "Vector3"
				then payload.TargetPos
				else GameConfig.WorldCoordinates.Sector3FallbackCFrame.Position
			local duration = if typeof(payload.Duration) == "number"
				then payload.Duration
				else GameConfig.InterceptLaunchDuration

			startBezierArc(
				"InterceptLaunch",
				startPos,
				targetPos,
				duration,
				GameConfig.ChaserBaseSpeed
			)
		end))
	end

	local combatRemote = Remotes.WaitForEvent(Remotes.EventNames.CombatFeedback, 10)
	if combatRemote then
		globalJanitor:Add(combatRemote.OnClientEvent:Connect(function(payload: any)
			if typeof(payload) ~= "table" then
				return
			end
			local fromGuard = payload.Kind == "TutorialEscape"
				or (payload.Kind == "ShieldBreak" and payload.FromGuard == true)
			if fromGuard then
				if typeof(payload.Impulse) == "Vector3" and not activeArc and not dropInSlide then
					pendingThrow = payload.Impulse
				end
			elseif payload.Kind == "StrikeDodged" then
				cleanMove("Dodge", os.clock())
			elseif payload.Kind == "CheckpointHazardHit" then
				MovementController.ApplyHazardHit()
			elseif
				payload.Kind == "ShieldBreak"
				or payload.Kind == "EggDropped"
				or payload.Kind == "Stumbled"
			then
				if dropInSlide then
					cancelDropIn()
				end
				restoreHipHeight()
				wallSide = 0
				state = "Stumbled"
				stumbleEndsAt = os.clock() + GameConfig.StumbleDuration
				resetFlowCombo()
				cleanMoveSignal:Fire("Hit")
			end
		end))
	end

	-- Clean PC Controls: Q = DASH (zero ground sink!), C / LeftControl = POWER SLIDE, Space = Jump / WallKick / Slide-Jump!
	globalJanitor:Add(
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or not isPupuWorldActive() then
				return
			end
			if input.KeyCode == Enum.KeyCode.Q then
				enterDash(os.clock())
			elseif input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.LeftControl then
				enterSlide(os.clock())
			elseif input.KeyCode == Enum.KeyCode.Space then
				handleJumpInput(os.clock())
			end
		end)
	)

	-- Mobile Jump button also triggers WallKick / Slide-Jump / Coyote Time / Jump Buffer seamlessly!
	globalJanitor:Add(UserInputService.JumpRequest:Connect(function()
		if not isPupuWorldActive() then
			return
		end
		-- JumpRequest repeats while the button is held. Only a fresh press may act, otherwise
		-- holding jump kicks the runner off a wall on the first frame. Space uses InputBegan.
		local now = os.clock()
		local isRepeat = now - lastJumpRequestAt < JUMP_REQUEST_REPEAT_GAP
		lastJumpRequestAt = now
		if isRepeat or UserInputService:IsKeyDown(Enum.KeyCode.Space) then
			return
		end
		handleJumpInput(now)
	end))

	globalJanitor:Add(localPlayer.CharacterAdded:Connect(bindCharacter))
	globalJanitor:Add(localPlayer.CharacterRemoving:Connect(function()
		charJanitor:Cleanup()
		cancelDropIn()
		cachedHum = nil
		cachedRoot = nil
		table.clear(cachedMotors)
	end))
	if localPlayer.Character then
		task.spawn(bindCharacter, localPlayer.Character)
	end

	globalJanitor:Add(RunService.PreSimulation:Connect(onPreSimulation))
	globalJanitor:Add(RunService.PreSimulation:Connect(onPreSimulationPose))
end

function MovementController.Cleanup()
	cancelDropIn()
	if cachedHum and cachedHum.Parent then
		cachedHum.HipHeight = origHipHeight
	end
	restorePassedObstacles(math.huge)
	globalJanitor:Cleanup()
	charJanitor:Cleanup()
	table.clear(cachedMotors)
end

return table.freeze(MovementController)
