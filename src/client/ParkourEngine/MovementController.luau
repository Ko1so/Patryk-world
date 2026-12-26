--!strict
-- Lane C (JUOKSU Client): Tachyon Flow MovementController (Order = 50)
-- Full 11-state 60 FPS parkour state machine:
--   Lobby | BounceCharging | AirBounce | SkyDrop | InterceptLaunch | AutoSprint |
--   Airborne | WallRun | Slide | Vault | Stumbled
-- Features:
--   - Auto-Sprint + 2-button control (Jump + Slide, PC & Mobile)
--   - Carrier weight penalty (46->70) vs Chaser speed (52->72) -> Flow chaining decides escapes!
--   - Cubic Bezier Sky-Drop (0.85s -> DropInSpeed 58) & ChaserInterceptLaunch arcs
--   - Curved 110-deg WallRun (PreSimulation): tangent = normal:Cross(Vector3.yAxis) + WallStickForce
--     + WallKick with 0.25s same-wall cooldown
--   - R15-safe Slide (< 3.2 stud clearance under 4.2-stud SlideGates) + 2.8-stud VaultBlock auto-vault
--   - Flow Combo (1x->2x->3x, 2.6s decay) + FallbackFloor reset + Stumbled reaction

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
local SLIDE_DURATION = 0.68
local SLIDE_COOLDOWN = 0.42
local SLIDE_HIP_REDUCTION = 1.85
local VAULT_DURATION = 0.26
local VAULT_COOLDOWN = 0.42
local BOOST_COOLDOWN = 0.55
local WALL_RUN_MAX_DURATION = 2.8
local FLOW_SYNC_INTERVAL = 0.35

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()
local charJanitor = Janitor.new()

local cachedHum: Humanoid? = nil
local cachedRoot: BasePart? = nil
local origHipHeight = 2.0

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

local function computeTargetRunSpeed(now: number): number
	local carrier = isPlayerCarrier()
	local base = if carrier then GameConfig.CarrierBaseSpeed else GameConfig.ChaserBaseSpeed
	local maxFlow = if carrier
		then GameConfig.CarrierMaxFlowSpeed
		else GameConfig.ChaserMaxFlowSpeed

	local mults = GameConfig.FlowComboMultipliers
	local mult = mults[math.clamp(flowTier, 1, #mults)] or 1.0
	local speed = math.min(maxFlow, base * mult)

	if now < boostBonusUntil then
		speed = math.min(maxFlow + 6, speed + 8)
	end

	-- Server-driven StickyCabbage 35% slow check
	local slowUntil = localPlayer:GetAttribute("StickySlowUntil")
	if typeof(slowUntil) == "number" and now < slowUntil then
		speed *= 0.65
	end

	return speed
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

local function enterSlide(now: number)
	local hum = cachedHum
	local root = cachedRoot
	if not hum or not root then
		return
	end
	if
		state == "Lobby"
		or state == "SkyDrop"
		or state == "InterceptLaunch"
		or state == "Stumbled"
	then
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

	local moveDir = hum.MoveDirection
	local flat = Vector3.new(moveDir.X, 0, moveDir.Z)
	if flat.Magnitude < 0.1 then
		flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	slideDir = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)

	-- Drop HipHeight cleanly so R15 avatar clears < 3.2 studs under exact 4.2-stud SlideGates!
	hum.HipHeight = math.max(0.2, origHipHeight - SLIDE_HIP_REDUCTION)

	local burstSpeed = computeTargetRunSpeed(now) + GameConfig.SlideBoost
	local curVel = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity =
		Vector3.new(slideDir.X * burstSpeed, math.min(curVel.Y, 0), slideDir.Z * burstSpeed)

	-- Award Flow boost immediately if sliding beneath a SlideGate!
	if SurfaceScanner.ScanSlideGate(root.Position, slideDir) ~= nil then
		slidePassedGate = true
		bumpFlowCombo(now)
	else
		refreshFlowTimer(now)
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

local function bindCharacter(character: Model)
	charJanitor:Cleanup()
	cachedHum = nil
	cachedRoot = nil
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

	charJanitor:Add(hum.Died:Connect(function()
		activeArc = nil
		wallSide = 0
		state = "Lobby"
		resetFlowCombo()
	end))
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

	-- 2. Safe Home Lobby check
	local inRun = isPlayerInRun(root)
	if not inRun then
		if state ~= "Lobby" then
			restoreHipHeight()
			state = "Lobby"
			wallSide = 0
			resetFlowCombo()
		end
		local isDancing = localPlayer:GetAttribute("IsDanceTraining") == true
		hum.WalkSpeed = if isDancing then 0 else LOBBY_WALK_SPEED
		currentSpeed =
			Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude
		CameraEngine.SetTelemetry(true, "Lobby", currentSpeed, 1, 0)
		SpeedVFX.SetTelemetry(true, "Lobby", currentSpeed, 1)
		return
	end

	-- 3. Stumbled (0.55s after taking a hit)
	if state == "Stumbled" then
		restoreHipHeight()
		hum.WalkSpeed = 18
		if now >= stumbleEndsAt then
			state = "AutoSprint"
		end
		currentSpeed =
			Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude
		CameraEngine.SetTelemetry(true, state, currentSpeed, flowTier, 0)
		SpeedVFX.SetTelemetry(true, state, currentSpeed, flowTier)
		return
	end

	local vel = root.AssemblyLinearVelocity
	local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local grounded = hum.FloorMaterial ~= Enum.Material.Air
	local targetRunSpeed = computeTargetRunSpeed(now)

	-- 4. BoostRamp & FallbackFloor floor detection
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
			-- Forgiving Sector 3 FallbackFloor resets Flow combo cleanly without instant death
			if flowTier > 1 then
				resetFlowCombo()
			end
		end
	end

	-- 5. Active Slide State (stays crouched under 4.2-stud SlideGates!)
	if state == "Slide" then
		local underGate = SurfaceScanner.ScanSlideGate(root.Position, slideDir) ~= nil
		if underGate and not slidePassedGate then
			slidePassedGate = true
			bumpFlowCombo(now)
		end

		if now < slideEndsAt or underGate then
			local remainRatio = math.clamp((slideEndsAt - now) / SLIDE_DURATION, 0, 1)
			local sSpeed = targetRunSpeed + GameConfig.SlideBoost * remainRatio
			root.AssemblyLinearVelocity =
				Vector3.new(slideDir.X * sSpeed, math.min(vel.Y, 0), slideDir.Z * sSpeed)
			currentSpeed = sSpeed
		else
			restoreHipHeight()
			state = if grounded then "AutoSprint" else "Airborne"
		end
	-- 6. Active Vault State (2.8-stud VaultBlock fluid hop)
	elseif state == "Vault" then
		if now < vaultEndsAt then
			local vSpeed = targetRunSpeed + 6
			root.AssemblyLinearVelocity = Vector3.new(vaultDir.X * vSpeed, 18, vaultDir.Z * vSpeed)
			currentSpeed = vSpeed
		else
			state = if grounded then "AutoSprint" else "Airborne"
		end
	-- 7. Curved 110-degree WallRun State (PreSimulation tangent + WallStickForce!)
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
	-- 8. Standard AutoSprint / Airborne / AirBounce
	else
		hum.WalkSpeed = targetRunSpeed
		currentSpeed = math.max(horizSpeed, hum.MoveDirection.Magnitude * targetRunSpeed)

		if not grounded then
			-- Detect high altitude BouncePad flight vs track Airborne
			if vel.Y > 75 or root.Position.Y > 110 then
				state = "AirBounce"
			else
				state = "Airborne"
			end

			-- Seamless entry into WallRun when airborne alongside any WallRun wall (Sector 1, Sector 3 110° curve, Sector 4 High!)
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

			-- Auto-Vault crisp 2.8-stud VaultBlocks at speed!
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

	-- Throttled state telemetry to server (only when state/flow changes or every 0.35s)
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

function MovementController.RequestSlide()
	enterSlide(os.clock())
end

function MovementController.RequestJump()
	local now = os.clock()
	if state == "WallRun" then
		performWallKick(now)
	elseif state == "Slide" then
		-- Slide-jump cancel preserves full Slide momentum!
		restoreHipHeight()
		state = "Airborne"
		if cachedHum then
			cachedHum.Jump = true
		end
	elseif cachedHum then
		cachedHum.Jump = true
	end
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

	-- Server-approved Cubic Bezier Sky-Drop straight onto DropInRamp (0, 95, -125)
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

	-- Server-approved ChaserInterceptPad launch arc onto Sector 1 / Sector 3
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

	-- Stumbled reaction when struck by CarrotBat / AI Guard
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

	-- 2-Button PC Controls: Jump (Space -> WallKick/Jump) + Dash/Slide (Q / C / LeftControl; Shift stays free for Shift Lock!)
	globalJanitor:Add(
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or not isPupuWorldActive() then
				return
			end
			if
				input.KeyCode == Enum.KeyCode.Q
				or input.KeyCode == Enum.KeyCode.C
				or input.KeyCode == Enum.KeyCode.LeftControl
			then
				enterSlide(os.clock())
			elseif input.KeyCode == Enum.KeyCode.Space then
				if state == "WallRun" then
					performWallKick(os.clock())
				end
			end
		end)
	)

	-- Mobile Jump button also triggers WallKick seamlessly!
	globalJanitor:Add(UserInputService.JumpRequest:Connect(function()
		if isPupuWorldActive() and state == "WallRun" then
			performWallKick(os.clock())
		end
	end))

	globalJanitor:Add(localPlayer.CharacterAdded:Connect(bindCharacter))
	globalJanitor:Add(localPlayer.CharacterRemoving:Connect(function()
		charJanitor:Cleanup()
		cachedHum = nil
		cachedRoot = nil
		activeArc = nil
	end))
	if localPlayer.Character then
		task.spawn(bindCharacter, localPlayer.Character)
	end

	globalJanitor:Add(RunService.PreSimulation:Connect(onPreSimulation))
end

function MovementController.Cleanup()
	restoreHipHeight()
	globalJanitor:Cleanup()
	charJanitor:Cleanup()
	activeArc = nil
end

return table.freeze(MovementController)
