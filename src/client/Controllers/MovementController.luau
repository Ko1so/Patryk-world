--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

export type DisruptionListener = (payload: Types.DisruptionPayload) -> ()

local VALID_DISRUPTION_KINDS: { [string]: boolean } = {
	Knockback = true,
	BananaSlip = true,
	Slow = true,
	Shockwave = true,
	SmokeBlind = true,
}

local MAX_HORIZONTAL_SPEED = 95
local MAX_VERTICAL_SPEED = 55
local SLIP_SPIN_DURATION = 0.48
local SLIP_TOTAL_RADIANS = math.rad(360)
local SMOKE_TWEEN_IN = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SMOKE_TWEEN_OUT = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local localPlayer = Players.LocalPlayer

local disruptionListeners: { [number]: DisruptionListener } = {}
local nextListenerId = 0

local connections: { RBXScriptConnection } = {}
local slipSpinConnection: RBXScriptConnection? = nil
local slipEndThread: thread? = nil
local smokeFadeThread: thread? = nil
local smokeOverlayGui: ScreenGui? = nil
local smokeOverlayFrame: Frame? = nil
local activeSmokeTween: Tween? = nil

local isDisrupted = false
local disruptedUntil = 0

local function isFiniteNumber(value: unknown): boolean
	return typeof(value) == "number" and value == value and math.abs(value) < math.huge
end

local function isFiniteVector3(value: unknown): boolean
	if typeof(value) ~= "Vector3" then
		return false
	end
	local v = value :: Vector3
	return isFiniteNumber(v.X) and isFiniteNumber(v.Y) and isFiniteNumber(v.Z)
end

local function getCharacterParts(): (Humanoid?, BasePart?)
	local character = localPlayer.Character
	if not character then
		return nil, nil
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return nil, nil
	end

	return humanoid, root
end

local function clampImpulse(impulse: Vector3): Vector3
	local horiz = Vector3.new(impulse.X, 0, impulse.Z)
	if horiz.Magnitude > MAX_HORIZONTAL_SPEED then
		horiz = horiz.Unit * MAX_HORIZONTAL_SPEED
	end
	local y = math.clamp(impulse.Y, -MAX_VERTICAL_SPEED, MAX_VERTICAL_SPEED)
	return Vector3.new(horiz.X, y, horiz.Z)
end

local function stopSlipSpin(restoreAutoRotate: boolean)
	if slipSpinConnection then
		slipSpinConnection:Disconnect()
		slipSpinConnection = nil
	end
	if slipEndThread then
		local t = slipEndThread
		slipEndThread = nil
		if coroutine.running() ~= t then
			task.cancel(t)
		end
	end
	if restoreAutoRotate then
		local humanoid = getCharacterParts()
		if humanoid then
			humanoid.AutoRotate = true
		end
	end
end

local function ensureSmokeOverlay(): Frame?
	if smokeOverlayFrame and smokeOverlayFrame.Parent ~= nil then
		return smokeOverlayFrame
	end

	local playerGui = localPlayer:FindFirstChild("PlayerGui")
	if not playerGui then
		return nil
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "DisruptionEffectsGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.Parent = playerGui
	smokeOverlayGui = gui

	local frame = Instance.new("Frame")
	frame.Name = "SmokeBlindOverlay"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(32, 36, 46)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = gui

	local label = Instance.new("TextLabel")
	label.Name = "SmokeHint"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.35)
	label.Size = UDim2.fromOffset(300, 40)
	label.BackgroundTransparency = 1
	label.Font = UIConfig.Fonts.Title
	label.Text = "SAVUPOMMI!"
	label.TextColor3 = UIConfig.Colors.TextSecondary
	label.TextSize = 26
	label.TextTransparency = 0.25
	label.Parent = frame

	smokeOverlayFrame = frame
	return frame
end

local function applySmokeBlind(duration: number)
	local frame = ensureSmokeOverlay()
	if not frame then
		return
	end

	if smokeFadeThread then
		local t = smokeFadeThread
		smokeFadeThread = nil
		if coroutine.running() ~= t then
			task.cancel(t)
		end
	end
	if activeSmokeTween then
		activeSmokeTween:Cancel()
		activeSmokeTween = nil
	end

	frame.Visible = true
	local inTween = TweenService:Create(frame, SMOKE_TWEEN_IN, { BackgroundTransparency = 0.28 })
	activeSmokeTween = inTween
	inTween:Play()

	local holdDuration = math.clamp(duration, 0.4, 5.0)
	smokeFadeThread = task.delay(holdDuration, function()
		smokeFadeThread = nil
		if frame.Parent == nil then
			return
		end
		local outTween = TweenService:Create(frame, SMOKE_TWEEN_OUT, { BackgroundTransparency = 1 })
		activeSmokeTween = outTween
		outTween.Completed:Once(function()
			if frame.BackgroundTransparency >= 0.99 then
				frame.Visible = false
			end
		end)
		outTween:Play()
	end)
end

local function applyVelocityImpulse(root: BasePart, humanoid: Humanoid, impulse: Vector3)
	local safeImpulse = clampImpulse(impulse)
	local currentVel = root.AssemblyLinearVelocity
	-- Preserve slight forward momentum while letting the knockback feel crisp and controllable
	local blendedX = currentVel.X * 0.25 + safeImpulse.X
	local blendedZ = currentVel.Z * 0.25 + safeImpulse.Z
	local blendedY = math.max(currentVel.Y * 0.2, 0) + safeImpulse.Y

	local horiz = Vector3.new(blendedX, 0, blendedZ)
	if horiz.Magnitude > MAX_HORIZONTAL_SPEED then
		horiz = horiz.Unit * MAX_HORIZONTAL_SPEED
	end
	local finalY = math.clamp(blendedY, -MAX_VERTICAL_SPEED, MAX_VERTICAL_SPEED)

	-- Ensure character never gets stuck in PlatformStand or Sit
	humanoid.PlatformStand = false
	if humanoid.Sit then
		humanoid.Sit = false
	end

	root.AssemblyLinearVelocity = Vector3.new(horiz.X, finalY, horiz.Z)
end

local function applyBananaSlip(
	root: BasePart,
	humanoid: Humanoid,
	impulse: Vector3,
	duration: number
)
	stopSlipSpin(true)
	applyVelocityImpulse(root, humanoid, impulse)

	-- Controlled cosmetic spin + slide without ragdolling or jamming character controls
	humanoid.AutoRotate = false
	local spinDuration = math.min(SLIP_SPIN_DURATION, math.max(0.25, duration * 0.45))
	local startedAt = os.clock()
	local prevAngle = 0

	slipSpinConnection = RunService.RenderStepped:Connect(function()
		local curHumanoid, curRoot = getCharacterParts()
		if not curHumanoid or not curRoot or curRoot ~= root then
			stopSlipSpin(true)
			return
		end

		local alpha = math.clamp((os.clock() - startedAt) / spinDuration, 0, 1)
		-- Ease-out quadratic spin
		local eased = 1 - (1 - alpha) * (1 - alpha)
		local targetAngle = eased * SLIP_TOTAL_RADIANS
		local deltaAngle = targetAngle - prevAngle
		prevAngle = targetAngle

		if math.abs(deltaAngle) > 0.0001 then
			curRoot.CFrame = curRoot.CFrame * CFrame.Angles(0, deltaAngle, 0)
		end

		if alpha >= 1 then
			stopSlipSpin(true)
		end
	end)

	-- Failsafe restoration in case RenderStepped is paused or interrupted
	slipEndThread = task.delay(spinDuration + 0.15, function()
		slipEndThread = nil
		stopSlipSpin(true)
	end)
end

local function notifyListeners(payload: Types.DisruptionPayload)
	for _, listener in disruptionListeners do
		task.spawn(listener, payload)
	end
end

local function applyDisruption(payload: Types.DisruptionPayload)
	local duration = math.clamp(payload.Duration, 0.1, 6.0)
	local now = os.clock()
	isDisrupted = true
	disruptedUntil = math.max(disruptedUntil, now + duration)

	task.delay(duration, function()
		if os.clock() >= disruptedUntil - 0.01 then
			isDisrupted = false
		end
	end)

	if payload.Kind == "SmokeBlind" then
		applySmokeBlind(duration)
		notifyListeners(payload)
		return
	end

	local humanoid, root = getCharacterParts()
	if not humanoid or not root then
		notifyListeners(payload)
		return
	end

	if payload.Kind == "BananaSlip" then
		applyBananaSlip(root, humanoid, payload.Impulse, duration)
	elseif payload.Kind == "Knockback" or payload.Kind == "Shockwave" then
		applyVelocityImpulse(root, humanoid, payload.Impulse)
	elseif payload.Kind == "Slow" then
		-- Gentle horizontal damp to complement server StatService WalkSpeed slow
		local vel = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(vel.X * 0.6, vel.Y, vel.Z * 0.6)
	end

	notifyListeners(payload)
end

local function onApplyDisruption(raw: unknown)
	if typeof(raw) ~= "table" then
		return
	end

	local data = raw :: { [string]: unknown }
	local rawKind = data.Kind
	if typeof(rawKind) ~= "string" or not VALID_DISRUPTION_KINDS[rawKind] then
		return
	end

	local rawImpulse = data.Impulse
	local impulse = if isFiniteVector3(rawImpulse) then rawImpulse :: Vector3 else Vector3.zero

	local rawDuration = data.Duration
	local duration = if isFiniteNumber(rawDuration) then rawDuration :: number else 0.6

	applyDisruption({
		Kind = rawKind :: Types.DisruptionKind,
		Impulse = impulse,
		Duration = duration,
	})
end

local function onCharacterAdded(character: Model)
	stopSlipSpin(false)
	isDisrupted = false
	disruptedUntil = 0

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.AutoRotate = true
	end
end

local MovementController = {
	Order = 50,
}

function MovementController.IsDisrupted(): boolean
	return isDisrupted and os.clock() < disruptedUntil
end

function MovementController.SubscribeDisruption(listener: DisruptionListener): () -> ()
	nextListenerId += 1
	local id = nextListenerId
	disruptionListeners[id] = listener

	return function()
		disruptionListeners[id] = nil
	end
end

function MovementController.SimulateDisruption(
	kind: Types.DisruptionKind,
	impulse: Vector3,
	duration: number
)
	if not VALID_DISRUPTION_KINDS[kind] then
		return
	end
	applyDisruption({
		Kind = kind,
		Impulse = impulse,
		Duration = duration,
	})
end

function MovementController.Init()
	table.insert(connections, localPlayer.CharacterAdded:Connect(onCharacterAdded))
end

function MovementController.Start()
	local disruptionRemote = Registry.WaitForEvent(Registry.RemoteNames.ApplyDisruption, 10)
	if disruptionRemote then
		table.insert(connections, disruptionRemote.OnClientEvent:Connect(onApplyDisruption))
	else
		warn("[MovementController] Timed out waiting for ApplyDisruption remote")
	end
end

function MovementController.Cleanup()
	stopSlipSpin(true)

	if smokeFadeThread then
		task.cancel(smokeFadeThread)
		smokeFadeThread = nil
	end
	if activeSmokeTween then
		activeSmokeTween:Cancel()
		activeSmokeTween = nil
	end
	if smokeOverlayGui then
		smokeOverlayGui:Destroy()
		smokeOverlayGui = nil
		smokeOverlayFrame = nil
	end

	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	table.clear(disruptionListeners)
end

return table.freeze(MovementController)
