--!strict
-- Lane C (JUOKSU Client): CameraEngine (Order = 52)
-- Spring-damped 60 FPS Tachyon Flow camera controller (RenderStepped):
--   - Dynamic FOV (72 -> 104) driven by run speed, Flow combo & Sky-Drop velocity
--   - Dutch Tilt (+-14 deg) during WallRun (including smooth 110-deg concave curve!)
--   - Smooth -2.2 stud vertical camera drop during Slide
--   - Sky-Drop pullback & CarrotBat impact camera shake
--   - Swings behind the runner during the Sky-Drop & automatic ramp slide (M12-15)
--   - Zero allocations in RenderStepped; cleans up cleanly via Janitor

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
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local SettingsController = require(
	script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("SettingsController") :: ModuleScript
)

type ParkourState = PupupomppuTypes.ParkourState

local RENDER_STEP_NAME = "PupuTachyonCameraEngine"
local BASE_FOV = 70
local HYPER_RUN_MAX_FOV = 86
local MAX_FOV = 96
local WALL_RUN_TILT_DEG = 14
local SLIDE_CAMERA_DROP = -1.15
local DASH_FOV_BONUS = 6
local SKY_DROP_FOV_BONUS = 8
local FOLLOW_LOOK_RATE = 5

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

-- Externally fed telemetry from MovementController (zero table churn!)
local activeInPupu = false
local targetState: ParkourState = "Lobby"
local targetSpeed = 0
local targetFlowTier = 1
local targetWallSide = 0 -- -1 left, +1 right, 0 none

-- Spring-smoothed camera channels
local currentFov = BASE_FOV
local currentTiltDeg = 0
local currentDropY = 0
local shakeIntensity = 0
local shakeRemaining = 0
local shakeDuration = 0.25
local shakeSeed = 0
local fovPunchBonus = 0
local fovPunchRemaining = 0
local fovPunchDuration = 0.35

-- While set, the camera eases toward this look direction (nil = the player owns the camera)
local followLook: Vector3? = nil
local followLookRate = FOLLOW_LOOK_RATE

local cachedHumanoid: Humanoid? = nil
local initialized = false

local function smoothExp(current: number, target: number, rate: number, dt: number): number
	local alpha = 1 - math.exp(-rate * math.min(dt, 0.1))
	return current + (target - current) * alpha
end

local function bindCharacter(character: Model)
	local hum = character:WaitForChild("Humanoid", 5)
	if hum and hum:IsA("Humanoid") then
		cachedHumanoid = hum
	end
end

-- Orbits around the camera's own focus. Roblox's camera script reads its angle back from
-- camera.CFrame every frame, so the new angle sticks and the player keeps it afterwards.
local function stepFollowLook(camera: Camera, dt: number)
	local look = followLook
	if not look then
		return
	end
	local current = camera.CFrame.LookVector
	local pitch = math.asin(math.clamp(current.Y, -1, 1))
	local yaw = math.atan2(-current.X, -current.Z)
	local wantedPitch = math.asin(math.clamp(look.Y, -1, 1))
	local wantedYaw = math.atan2(-look.X, -look.Z)
	-- Yaw and pitch separately: a straight blend would flip over the top on a 180-degree turn
	local yawDelta = (wantedYaw - yaw + math.pi) % (2 * math.pi) - math.pi
	yaw = smoothExp(yaw, yaw + yawDelta, followLookRate, dt)
	pitch = smoothExp(pitch, wantedPitch, followLookRate, dt)

	local focus = camera.Focus.Position
	local distance = (camera.CFrame.Position - focus).Magnitude
	camera.CFrame = CFrame.new(focus)
		* CFrame.fromOrientation(pitch, yaw, 0)
		* CFrame.new(0, 0, distance)
end

local function onRenderStep(dt: number)
	if not activeInPupu then
		return
	end

	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end

	stepFollowLook(camera, dt)

	-- 1. Compute target FOV (70 -> 86 dynamic Hyper-Gauntlet speed + Flow ramp, up to 96 on Dash/Clutch!)
	local speedNorm = math.clamp((targetSpeed - 24) / (GameConfig.MAX_SAFE_RUN_SPEED - 24), 0, 1.0)
	local desiredFov = BASE_FOV + speedNorm * (HYPER_RUN_MAX_FOV - BASE_FOV - 3)
	if targetFlowTier >= 3 then
		desiredFov += 3
	elseif targetFlowTier == 2 then
		desiredFov += 1.5
	end
	if targetState == "SkyDrop" or targetState == "InterceptLaunch" then
		desiredFov = math.min(MAX_FOV, desiredFov + SKY_DROP_FOV_BONUS)
	elseif targetState == "Dash" then
		desiredFov =
			math.min(MAX_FOV, math.max(BASE_FOV + DASH_FOV_BONUS, desiredFov + DASH_FOV_BONUS))
	elseif targetState == "Lobby" then
		desiredFov = BASE_FOV
	end
	if fovPunchRemaining > 0 then
		fovPunchRemaining = math.max(0, fovPunchRemaining - dt)
		local punchAlpha = fovPunchRemaining / math.max(0.05, fovPunchDuration)
		desiredFov += fovPunchBonus * punchAlpha
	end
	if not SettingsController.AllowsSpeedEffects() then
		desiredFov = BASE_FOV
	end
	desiredFov = math.clamp(desiredFov, BASE_FOV, MAX_FOV)
	currentFov = smoothExp(currentFov, desiredFov, 11, dt)
	camera.FieldOfView = currentFov

	-- 2. Compute Dutch Tilt (+-14 deg on WallRun, gentle banking on Slide)
	local desiredTilt = 0
	if targetState == "WallRun" and targetWallSide ~= 0 then
		-- Tilts away from the wall for exhilarating WallRun readability
		desiredTilt = targetWallSide * WALL_RUN_TILT_DEG
	elseif targetState == "Slide" then
		desiredTilt = 2.5
	end
	currentTiltDeg = smoothExp(currentTiltDeg, desiredTilt, 11, dt)

	-- 3. Smooth vertical Slide camera drop (-2.2 studs)
	local desiredDrop = if targetState == "Slide" then SLIDE_CAMERA_DROP else 0
	currentDropY = smoothExp(currentDropY, desiredDrop, 14, dt)
	if cachedHumanoid and cachedHumanoid.Parent then
		cachedHumanoid.CameraOffset = Vector3.new(0, currentDropY, 0)
	end

	-- 4. Impact Shake decay (CarrotBat hit / Shield break / Stumble)
	local shakeOffsetCf = CFrame.identity
	if shakeRemaining > 0 then
		shakeRemaining = math.max(0, shakeRemaining - dt)
		shakeSeed += dt * 46
		local decay = shakeRemaining / math.max(0.05, shakeDuration)
		local amp = shakeIntensity * decay
		local ox = math.sin(shakeSeed * 1.7) * amp
		local oy = math.cos(shakeSeed * 2.3) * amp * 0.75
		local roll = math.sin(shakeSeed * 3.1) * amp * 2.2
		shakeOffsetCf = CFrame.new(ox, oy, 0) * CFrame.Angles(0, 0, math.rad(roll))
	end

	-- 5. Apply Dutch Tilt + Shake cleanly onto camera CFrame
	if math.abs(currentTiltDeg) > 0.05 or shakeRemaining > 0 then
		camera.CFrame = camera.CFrame
			* CFrame.Angles(0, 0, math.rad(currentTiltDeg))
			* shakeOffsetCf
	end
end

local CameraEngine = {
	Order = 52,
}

function CameraEngine.SetTelemetry(
	inPupuMode: boolean,
	state: ParkourState,
	speed: number,
	flowTier: number,
	wallSide: number
)
	activeInPupu = inPupuMode
	targetState = state
	targetSpeed = speed
	targetFlowTier = flowTier
	targetWallSide = wallSide
end

-- Eases the camera toward `look` (unit vector) until called with nil. A higher rate turns faster.
function CameraEngine.SetFollowLook(look: Vector3?, rate: number?)
	followLook = look
	followLookRate = rate or FOLLOW_LOOK_RATE
end

function CameraEngine.TriggerShake(intensity: number, duration: number?)
	if not SettingsController.AllowsShake() then
		return
	end
	-- What is left of the running shake, not its start value: a small shake after a big one stays small
	local current = if shakeRemaining > 0
		then shakeIntensity * shakeRemaining / math.max(0.05, shakeDuration)
		else 0
	shakeIntensity = math.max(current, math.clamp(intensity, 0.1, 2.5))
	shakeDuration = math.clamp(duration or 0.25, 0.08, 0.8)
	shakeRemaining = shakeDuration
end

-- [DEV 1] Brief cinematic FOV punch for Clutch Steal / Intercept impact
function CameraEngine.TriggerFovPunch(bonusFov: number, duration: number?)
	fovPunchBonus = math.clamp(bonusFov, -12, 18)
	fovPunchDuration = math.clamp(duration or 0.35, 0.1, 1.0)
	fovPunchRemaining = fovPunchDuration
end

function CameraEngine.Init()
	if initialized then
		return
	end
	initialized = true
end

function CameraEngine.Start()
	globalJanitor:Add(localPlayer.CharacterAdded:Connect(bindCharacter))
	globalJanitor:Add(localPlayer.CharacterRemoving:Connect(function()
		cachedHumanoid = nil
	end))
	if localPlayer.Character then
		task.spawn(bindCharacter, localPlayer.Character)
	end

	-- Listen for CarrotBat impact / Shield break feedback for punchy camera shake
	local combatRemote = Remotes.WaitForEvent(Remotes.EventNames.CombatFeedback, 10)
	if combatRemote then
		globalJanitor:Add(combatRemote.OnClientEvent:Connect(function(payload: any)
			if typeof(payload) ~= "table" then
				return
			end
			local kind = payload.Kind
			if kind == "ShieldBreak" or kind == "EggDropped" or kind == "EggConfiscated" then
				CameraEngine.TriggerShake(1.15, 0.34)
			elseif kind == "HitConfirmed" or kind == "CarrotBatSwing" then
				CameraEngine.TriggerShake(0.45, 0.16)
			end
		end))
	end

	RunService:BindToRenderStep(
		RENDER_STEP_NAME,
		Enum.RenderPriority.Camera.Value + 5,
		onRenderStep
	)
	globalJanitor:Add(function()
		RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
	end)
end

function CameraEngine.Cleanup()
	globalJanitor:Cleanup()
	activeInPupu = false
	followLook = nil
	cachedHumanoid = nil
end

return table.freeze(CameraEngine)
