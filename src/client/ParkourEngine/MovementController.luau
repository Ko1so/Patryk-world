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
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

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
}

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

local VAULT_DURATION = 0.26
local VAULT_COOLDOWN = 0.42
local BOOST_COOLDOWN = 0.55
local WALL_RUN_MAX_DURATION = 2.8
local FLOW_SYNC_INTERVAL = 0.35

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
local wallNormal = Vector3.zero
local wallSide = 0 -- -1 left, +1 right
local wallRunStartedAt = 0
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
local lastVaultAt = -10
local vaultDir = Vector3.new(0, 0, -1)

local lastBoostAt = -10
local boostBonusUntil = 0
local stumbleEndsAt = 0

-- [DEV 1] Mobile-friendly Coyote Time (0.14s) & Jump Input Buffering (0.14s)
local lastGroundedAt = -10
local jumpBufferUntil = -10
local coyoteUsed = false
local wasGroundedLastFrame = false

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

	-- Server-driven StickyCabbage 35% slow check
	local slowUntil = localPlayer:GetAttribute("StickySlowUntil")
	if typeof(slowUntil) == "number" and now < slowUntil then
		speed *= 0.65
	end

	return math.min(GameConfig.MAX_SAFE_RUN_SPEED, speed)
end

local function bumpFlowCombo(now: number)
	flowTier = math.min(3, flowTier + 1)
	flowExpiresAt = now + GameConfig.FlowDecayTime
end

local function refreshFlowTimer(now: number)
	if flowTier > 1 then
		flowExpiresAt = now + GameConfig.FlowDecayTime
	end
end

local function resetFlowCombo()
	flowTier = 1
	flowExpiresAt = 0
end

local function restoreHipHeight()
	if cachedHum and cachedHum.Parent then
		cachedHum.HipHeight = origHipHeight
	end
end

local function canStartManeuver(): boolean
	if localPlayer:GetAttribute("IsDanceTraining") == true then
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
		then math.min(
			GameConfig.ChaserMaxFlowSpeed + 22,
			computeTargetRunSpeed(now) + DASH_SPEED_BONUS
		)
		else LOBBY_DASH_SPEED
	local grounded = hum.FloorMaterial ~= Enum.Material.Air
	local curVel = root.AssemblyLinearVelocity
	local yVel = if grounded then math.max(curVel.Y, 0) else math.max(curVel.Y, 6)
	root.AssemblyLinearVelocity = Vector3.new(dashDir.X * burstSpeed, yVel, dashDir.Z * burstSpeed)

	if inRun then
		refreshFlowTimer(now)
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
			bumpFlowCombo(now)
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
	bumpFlowCombo(now)
end

local function startBezierArc(
	kind: "SkyDrop" | "InterceptLaunch",
	startPos: Vector3,
	targetPos: Vector3,
	duration: number,
	exitSpeed: number
)
	restoreHipHeight()
	wallSide = 0
	local landing = targetPos + Vector3.new(0, 4.5, 0)
	local arcLift = math.max(24, math.abs(startPos.Y - landing.Y) * 0.22)
	local p1 = startPos:Lerp(landing, 0.30) + Vector3.new(0, arcLift, 0)
	local p2 = startPos:Lerp(landing, 0.72) + Vector3.new(0, 16, 0)

	activeArc = {
		Kind = kind,
		P0 = startPos,
		P1 = p1,
		P2 = p2,
		P3 = landing,
		StartedAt = os.clock(),
		Duration = math.clamp(duration, 0.35, 2.0),
		ExitSpeed = exitSpeed,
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
	activeArc = nil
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
	cacheCharacterMotors(character)

	charJanitor:Add(hum.Died:Connect(function()
		activeArc = nil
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

local function onPreSimulation(dt: number)
	local inPupu = isPupuWorldActive()
	local hum = cachedHum
	local root = cachedRoot
	if not inPupu or not hum or not root or hum.Health <= 0 or not root.Parent then
		CameraEngine.SetTelemetry(false, "Lobby", 0, 1, 0)
		SpeedVFX.SetTelemetry(false, "Lobby", 0, 1)
		return
	end

	local now = os.clock()

	-- Expire Flow Combo if idle past FlowDecayTime (2.6s)
	if flowTier > 1 and now >= flowExpiresAt then
		flowTier -= 1
		flowExpiresAt = if flowTier > 1 then now + GameConfig.FlowDecayTime else 0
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

		if t >= 1 then
			activeArc = nil
			state = "AutoSprint"
			root.AssemblyLinearVelocity = lookDir * arc.ExitSpeed
			boostBonusUntil = now + 0.7
		end

		CameraEngine.SetTelemetry(true, state, currentSpeed, flowTier, 0)
		SpeedVFX.SetTelemetry(true, state, currentSpeed, flowTier)
		return
	end

	local inRun = isPlayerInRun(root)
	local vel = root.AssemblyLinearVelocity
	local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local grounded = hum.FloorMaterial ~= Enum.Material.Air

	-- [DEV 1] Coyote Time (0.14s) & Jump Input Buffering (0.14s) state tracking
	if grounded then
		lastGroundedAt = now
		coyoteUsed = false
		if not wasGroundedLastFrame and now <= jumpBufferUntil and canStartManeuver() then
			jumpBufferUntil = -10
			coyoteUsed = true
			if state == "Slide" then
				restoreHipHeight()
				state = "Airborne"
			end
			hum.Jump = true
		end
	end
	wasGroundedLastFrame = grounded

	-- 2. Active Dash State (works seamlessly in BOTH Lobby & Escape Highway, zero HipHeight drop!)
	if state == "Dash" then
		if now < dashEndsAt and localPlayer:GetAttribute("IsDanceTraining") ~= true then
			local remainRatio = math.clamp((dashEndsAt - now) / DASH_DURATION, 0, 1)
			local baseSpd = if inRun then computeTargetRunSpeed(now) else LOBBY_WALK_SPEED
			local bonus = if inRun then DASH_SPEED_BONUS else (LOBBY_DASH_SPEED - LOBBY_WALK_SPEED)
			local dSpeed = baseSpd + bonus * (0.45 + 0.55 * remainRatio)
			local yVel = if grounded then math.min(vel.Y, 0) else math.max(vel.Y, -2)
			root.AssemblyLinearVelocity = Vector3.new(dashDir.X * dSpeed, yVel, dashDir.Z * dSpeed)
			currentSpeed = dSpeed
			CameraEngine.SetTelemetry(true, "Dash", currentSpeed, flowTier, 0)
			SpeedVFX.SetTelemetry(true, "Dash", currentSpeed, flowTier)
			return
		else
			state = if not inRun then "Lobby" elseif grounded then "AutoSprint" else "Airborne"
		end
	end

	-- 3. Active Slide State (works seamlessly in BOTH Lobby & Escape Highway, clears 4.2-stud SlideGates!)
	if state == "Slide" then
		local underGate = inRun and (SurfaceScanner.ScanSlideGate(root.Position, slideDir) ~= nil)
		if underGate and not slidePassedGate then
			slidePassedGate = true
			bumpFlowCombo(now)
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
			root.AssemblyLinearVelocity =
				Vector3.new(slideDir.X * sSpeed, math.min(vel.Y, 0), slideDir.Z * sSpeed)
			currentSpeed = sSpeed
			CameraEngine.SetTelemetry(true, "Slide", currentSpeed, flowTier, 0)
			SpeedVFX.SetTelemetry(true, "Slide", currentSpeed, flowTier)
			return
		else
			restoreHipHeight()
			state = if not inRun then "Lobby" elseif grounded then "AutoSprint" else "Airborne"
		end
	end

	-- 4. Safe Home Lobby idle/walk check
	if not inRun then
		if state ~= "Lobby" then
			restoreHipHeight()
			state = "Lobby"
			wallSide = 0
			resetFlowCombo()
		end
		local isDancing = localPlayer:GetAttribute("IsDanceTraining") == true
		hum.WalkSpeed = if isDancing then 0 else LOBBY_WALK_SPEED
		currentSpeed = horizSpeed
		CameraEngine.SetTelemetry(true, "Lobby", currentSpeed, 1, 0)
		SpeedVFX.SetTelemetry(true, "Lobby", currentSpeed, 1)
		return
	end

	-- 5. Stumbled (0.55s after taking a hit)
	if state == "Stumbled" then
		restoreHipHeight()
		hum.WalkSpeed = 18
		if now >= stumbleEndsAt then
			state = "AutoSprint"
		end
		currentSpeed = horizSpeed
		CameraEngine.SetTelemetry(true, state, currentSpeed, flowTier, 0)
		SpeedVFX.SetTelemetry(true, state, currentSpeed, flowTier)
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
			local boostDir = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
			if boostDir.Magnitude > 1e-3 then
				boostDir = boostDir.Unit
				local launchSpeed = math.min(GameConfig.ChaserMaxFlowSpeed + 6, targetRunSpeed + 16)
				root.AssemblyLinearVelocity = Vector3.new(
					boostDir.X * launchSpeed,
					math.max(vel.Y, 12),
					boostDir.Z * launchSpeed
				)
			end
		elseif SurfaceScanner.ScanFallbackFloor(root.Position) then
			if flowTier > 1 then
				resetFlowCombo()
			end
		end
	end

	-- 7. Active Vault State (2.8-stud VaultBlock fluid hop)
	if state == "Vault" then
		if now < vaultEndsAt then
			local vSpeed = targetRunSpeed + 6
			root.AssemblyLinearVelocity = Vector3.new(vaultDir.X * vSpeed, 18, vaultDir.Z * vSpeed)
			currentSpeed = vSpeed
		else
			state = if grounded then "AutoSprint" else "Airborne"
		end
	-- 8. Curved 110-degree WallRun State (PreSimulation tangent + WallStickForce!)
	elseif state == "WallRun" then
		local wallScan = SurfaceScanner.ScanWallRun(
			root.Position,
			root.CFrame.RightVector,
			root.CFrame.LookVector
		)
		if
			wallScan
			and not grounded
			and (now - wallRunStartedAt) < WALL_RUN_MAX_DURATION
			and wallScan.Side == wallSide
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

			local runSpeed = math.max(targetRunSpeed, 50)
			local stickForce = -wallNormal * (GameConfig.WallStickForce * 0.28)
			local nextY =
				math.max(vel.Y - Workspace.Gravity * GameConfig.WallRunGravityScale * dt, -2.5)
			local desiredVel = tangent * runSpeed + stickForce + Vector3.new(0, nextY, 0)
			root.AssemblyLinearVelocity = desiredVel
			refreshFlowTimer(now)
			currentSpeed = runSpeed
		else
			wallSide = 0
			wallNormal = Vector3.zero
			state = if grounded then "AutoSprint" else "Airborne"
		end
	-- 9. Standard AutoSprint / Airborne / AirBounce
	else
		hum.WalkSpeed = targetRunSpeed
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
		currentSpeed = math.max(horizSpeed, hum.MoveDirection.Magnitude * targetRunSpeed)

		if not grounded then
			if vel.Y > 75 or root.Position.Y > 110 then
				state = "AirBounce"
			else
				state = "Airborne"
			end

			if horizSpeed >= 18 and vel.Y > -65 and root.Position.Y < 115 then
				local wallScan = SurfaceScanner.ScanWallRun(
					root.Position,
					root.CFrame.RightVector,
					root.CFrame.LookVector
				)
				if
					wallScan
					and not (wallScan.Side == wallKickLockSide and now < wallKickLockUntil)
				then
					state = "WallRun"
					wallNormal = wallScan.Normal
					wallSide = wallScan.Side
					wallRunStartedAt = now
					bumpFlowCombo(now)
				end
			end
		else
			state = "AutoSprint"

			if (now - lastVaultAt) >= VAULT_COOLDOWN and horizSpeed >= 16 then
				local lookFlat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
				if lookFlat.Magnitude > 1e-3 then
					local vaultHit = SurfaceScanner.ScanVault(root.Position, lookFlat)
					if vaultHit then
						lastVaultAt = now
						state = "Vault"
						vaultEndsAt = now + VAULT_DURATION
						vaultDir = lookFlat.Unit
						bumpFlowCombo(now)
					end
				end
			end
		end
	end

	-- Sync camera & pooled VFX
	CameraEngine.SetTelemetry(true, state, currentSpeed, flowTier, wallSide)
	SpeedVFX.SetTelemetry(true, state, currentSpeed, flowTier)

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
	if not hum or not root then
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
		coyoteUsed = true
		hum.Jump = true
		return
	end

	local grounded = hum.FloorMaterial ~= Enum.Material.Air
	if grounded then
		coyoteUsed = true
		hum.Jump = true
	elseif not coyoteUsed and (now - lastGroundedAt) <= GameConfig.CoyoteTimeSeconds then
		-- [DEV 1] Coyote Time (0.14s) grace jump after running off a ledge!
		coyoteUsed = true
		jumpBufferUntil = -10
		local curVel = root.AssemblyLinearVelocity
		local jumpVel = math.sqrt(2 * Workspace.Gravity * math.max(5.5, hum.JumpHeight))
		root.AssemblyLinearVelocity = Vector3.new(curVel.X, math.max(curVel.Y, jumpVel), curVel.Z)
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	else
		-- [DEV 1] Queue Jump Input Buffer (0.14s) so tapping jump right before landing fires instantly!
		jumpBufferUntil = now + GameConfig.JumpBufferSeconds
	end
end

function MovementController.RequestJump()
	handleJumpInput(os.clock())
end

function MovementController.GetTelemetry(): FlowTelemetry
	local now = os.clock()
	local decayAlpha = if flowTier > 1
		then math.clamp((flowExpiresAt - now) / GameConfig.FlowDecayTime, 0, 1)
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
			if payload.Kind == "ShieldBreak" or payload.Kind == "Stumbled" then
				restoreHipHeight()
				wallSide = 0
				state = "Stumbled"
				stumbleEndsAt = os.clock() + GameConfig.StumbleDuration
				resetFlowCombo()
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
		handleJumpInput(os.clock())
	end))

	globalJanitor:Add(localPlayer.CharacterAdded:Connect(bindCharacter))
	globalJanitor:Add(localPlayer.CharacterRemoving:Connect(function()
		charJanitor:Cleanup()
		cachedHum = nil
		cachedRoot = nil
		table.clear(cachedMotors)
		activeArc = nil
	end))
	if localPlayer.Character then
		task.spawn(bindCharacter, localPlayer.Character)
	end

	globalJanitor:Add(RunService.PreSimulation:Connect(onPreSimulation))
	globalJanitor:Add(RunService.PreSimulation:Connect(onPreSimulationPose))
end

function MovementController.Cleanup()
	restoreHipHeight()
	globalJanitor:Cleanup()
	charJanitor:Cleanup()
	table.clear(cachedMotors)
	activeArc = nil
end

return table.freeze(MovementController)
