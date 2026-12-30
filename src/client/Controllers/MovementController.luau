--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local ShoesData = require(DataFolder:WaitForChild("Shoes") :: ModuleScript)

local StateController = require(script.Parent:WaitForChild("StateController") :: ModuleScript)

export type DisruptionListener = (payload: Types.DisruptionPayload) -> ()
export type AbilityUsedListener = (abilityKind: "DoubleJump" | "AirDash") -> ()

local VALID_DISRUPTION_KINDS: { [string]: boolean } = {
	Knockback = true,
	BananaSlip = true,
	Slow = true,
	Shockwave = true,
	SmokeBlind = true,
}

local MAX_HORIZONTAL_SPEED = 175
local MAX_VERTICAL_SPEED = 90
local SLIP_SPIN_DURATION = 0.48
local SLIP_TOTAL_RADIANS = math.rad(360)
local SMOKE_TWEEN_IN = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SMOKE_TWEEN_OUT = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local DOUBLE_JUMP_AIR_DELAY = 0.12
local AIR_DASH_COOLDOWN_SECONDS = 1.5
local AIR_DASH_SPEED = 66
local AIR_DASH_LIFT = 14
local RING_POOL_SIZE = 4
local RING_TWEEN_INFO = TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local HIDDEN_CFRAME = CFrame.new(0, -10000, 0)

local localPlayer = Players.LocalPlayer

local disruptionListeners: { [number]: DisruptionListener } = {}
local abilityListeners: { [number]: AbilityUsedListener } = {}
local nextListenerId = 0

local connections: { RBXScriptConnection } = {}
local characterStateConn: RBXScriptConnection? = nil
local unsubscribeState: (() -> ())? = nil
local slipSpinConnection: RBXScriptConnection? = nil
local slipEndThread: thread? = nil
local smokeFadeThread: thread? = nil
local smokeOverlayGui: ScreenGui? = nil
local smokeOverlayFrame: Frame? = nil
local activeSmokeTween: Tween? = nil

-- Shoe ability runtime state
local equippedAbility: Types.ShoeAbility = "None"
local isGrounded = true
local leftGroundAt = 0
local airJumpsRemaining = 0
local airDashUsedInAir = false
local lastAirDashAt = -10

-- Dash HUD button & pooled ring VFX
local dashButtonGui: ScreenGui? = nil
local dashButton: TextButton? = nil
local dashButtonStroke: UIStroke? = nil
local ringPoolFolder: Folder? = nil
local ringPool: { Part } = {}
local ringCursor = 1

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

local function hasDoubleJump(): boolean
	return equippedAbility == "DoubleJump" or equippedAbility == "DoubleJumpAirDash"
end

local function hasAirDash(): boolean
	return equippedAbility == "DoubleJumpAirDash"
end

local function initRingPool()
	local parent: Instance = workspace.CurrentCamera or workspace
	local existing = parent:FindFirstChild("ClientMovementRings")
	if existing then
		existing:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "ClientMovementRings"
	folder.Parent = parent
	ringPoolFolder = folder

	table.clear(ringPool)
	for index = 1, RING_POOL_SIZE do
		local ring = Instance.new("Part")
		ring.Name = "AbilityRing_" .. tostring(index)
		ring.Shape = Enum.PartType.Cylinder
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanTouch = false
		ring.CanQuery = false
		ring.CastShadow = false
		ring.Material = Enum.Material.Neon
		ring.Color = UIConfig.Colors.AccentCyan
		ring.Size = Vector3.new(0.25, 2.5, 2.5)
		ring.Transparency = 1
		ring.CFrame = HIDDEN_CFRAME
		ring.Parent = folder
		ringPool[index] = ring
	end
	ringCursor = 1
end

local function playAbilityRing(pos: Vector3, color: Color3)
	if #ringPool == 0 then
		return
	end

	local ring = ringPool[ringCursor]
	ringCursor = (ringCursor % #ringPool) + 1

	ring.Color = color
	ring.Size = Vector3.new(0.25, 2.2, 2.2)
	ring.Transparency = 0.15
	ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))

	local tween = TweenService:Create(
		ring,
		RING_TWEEN_INFO,
		{ Size = Vector3.new(0.12, 7.2, 7.2), Transparency = 1 }
	)
	tween.Completed:Once(function()
		if ring.Transparency >= 0.99 then
			ring.CFrame = HIDDEN_CFRAME
		end
	end)
	tween:Play()
end

local function notifyAbilityListeners(abilityKind: "DoubleJump" | "AirDash")
	for _, listener in abilityListeners do
		task.spawn(listener, abilityKind)
	end
end

local function updateDashButtonVisual()
	if not dashButton or not dashButtonStroke then
		return
	end

	if workspace:FindFirstChild("World") ~= nil then
		dashButton.Visible = false
		return
	end

	local show = hasAirDash()
	dashButton.Visible = show
	if not show then
		return
	end

	local remaining = AIR_DASH_COOLDOWN_SECONDS - (os.clock() - lastAirDashAt)
	if remaining > 0 then
		dashButton.Text = string.format("%.1fs", remaining)
		dashButton.TextColor3 = UIConfig.Colors.TextMuted
		dashButtonStroke.Color = UIConfig.Colors.PanelStroke
	else
		dashButton.Text = if UserInputService.TouchEnabled then "DASH" else "DASH\n[Q]"
		dashButton.TextColor3 = UIConfig.Colors.AccentCyan
		dashButtonStroke.Color = UIConfig.Colors.AccentCyan
	end
end

local function triggerAirDash(): boolean
	if workspace:FindFirstChild("World") ~= nil then
		return false
	end
	if not hasAirDash() then
		return false
	end

	local now = os.clock()
	if now - lastAirDashAt < AIR_DASH_COOLDOWN_SECONDS then
		return false
	end
	if not isGrounded and airDashUsedInAir then
		return false
	end

	local humanoid, root = getCharacterParts()
	if not humanoid or not root then
		return false
	end

	lastAirDashAt = now
	if not isGrounded then
		airDashUsedInAir = true
	end

	local moveDir = humanoid.MoveDirection
	local flatDir = Vector3.new(moveDir.X, 0, moveDir.Z)
	if flatDir.Magnitude < 0.1 then
		local look = root.CFrame.LookVector
		flatDir = Vector3.new(look.X, 0, look.Z)
	end
	local dashDir = if flatDir.Magnitude > 0.01 then flatDir.Unit else Vector3.new(0, 0, -1)

	root.AssemblyLinearVelocity = dashDir * AIR_DASH_SPEED + Vector3.new(0, AIR_DASH_LIFT, 0)
	playAbilityRing(root.Position, UIConfig.Colors.AccentGold)
	notifyAbilityListeners("AirDash")
	updateDashButtonVisual()

	task.delay(AIR_DASH_COOLDOWN_SECONDS + 0.03, updateDashButtonVisual)
	return true
end

local function buildDashButtonUi()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("MovementAbilityGui")
	if existing then
		existing:Destroy()
	end
	-- Pupupomppu uses FlowParkourHudView's modern DASH [Q] / SLIDE [C / CTRL] buttons (M10-17)
	if workspace:FindFirstChild("World") ~= nil then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "MovementAbilityGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = UIConfig.Layout.HudDisplayOrder + 1
	gui.Parent = playerGui
	dashButtonGui = gui

	-- Positioned cleanly to the left of the MobileFireButton, well above Roblox's bottom-right Jump button
	local btn = Instance.new("TextButton")
	btn.Name = "AirDashButton"
	btn.AnchorPoint = Vector2.new(1, 1)
	btn.Position = UDim2.new(1, -114, 1, -168)
	btn.Size = UDim2.fromOffset(72, 72)
	btn.BackgroundColor3 = UIConfig.Colors.PanelBgLight
	btn.BackgroundTransparency = 0.08
	btn.AutoButtonColor = true
	btn.Font = UIConfig.Fonts.Heading
	btn.Text = "DASH\n[Q]"
	btn.TextColor3 = UIConfig.Colors.AccentCyan
	btn.TextSize = 13
	btn.Visible = false
	btn.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UIConfig.CornerRadius.Pill
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = UIConfig.Colors.AccentCyan
	stroke.Thickness = UIConfig.StrokeThickness.Medium
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = btn

	dashButton = btn
	dashButtonStroke = stroke

	table.insert(
		connections,
		btn.Activated:Connect(function()
			triggerAirDash()
		end)
	)
end

local function onJumpRequest()
	if not hasDoubleJump() then
		return
	end
	if isGrounded or airJumpsRemaining <= 0 then
		return
	end
	if os.clock() - leftGroundAt < DOUBLE_JUMP_AIR_DELAY then
		return
	end

	local humanoid, root = getCharacterParts()
	if not humanoid or not root then
		return
	end

	airJumpsRemaining -= 1
	local jumpHeight = math.max(5.0, humanoid.JumpHeight)
	local jumpVelocity = math.sqrt(2 * workspace.Gravity * jumpHeight) * 1.02
	local curVel = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(curVel.X, jumpVelocity, curVel.Z)
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)

	playAbilityRing(root.Position - Vector3.new(0, 2.4, 0), UIConfig.Colors.AccentCyan)
	notifyAbilityListeners("DoubleJump")
end

local function bindHumanoidGroundTracking(humanoid: Humanoid)
	if characterStateConn then
		characterStateConn:Disconnect()
		characterStateConn = nil
	end

	isGrounded = true
	airJumpsRemaining = if hasDoubleJump() then 1 else 0
	airDashUsedInAir = false

	characterStateConn = humanoid.StateChanged:Connect(function(_oldState, newState)
		if
			newState == Enum.HumanoidStateType.Landed
			or newState == Enum.HumanoidStateType.Running
			or newState == Enum.HumanoidStateType.RunningNoPhysics
			or newState == Enum.HumanoidStateType.Climbing
			or newState == Enum.HumanoidStateType.Swimming
		then
			isGrounded = true
			airJumpsRemaining = if hasDoubleJump() then 1 else 0
			airDashUsedInAir = false
		elseif
			newState == Enum.HumanoidStateType.Jumping
			or newState == Enum.HumanoidStateType.Freefall
		then
			if isGrounded then
				isGrounded = false
				leftGroundAt = os.clock()
				airJumpsRemaining = if hasDoubleJump() then 1 else 0
			end
		end
	end)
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
	gui.ScreenInsets = Enum.ScreenInsets.None -- to the very edge, also beside a phone's notch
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
	label.Text = "SMOKE BOMB!"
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
		if payload.Impulse.Magnitude >= 85 then
			-- Heavy sawblade / obstacle ricochet: pure fling velocity + dramatic tumble spin off-course!
			humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
			root.AssemblyLinearVelocity = clampImpulse(payload.Impulse)
			applyBananaSlip(root, humanoid, payload.Impulse, duration)
		else
			applyVelocityImpulse(root, humanoid, payload.Impulse)
		end
	elseif payload.Kind == "Slow" then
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

	local humanoid = character:WaitForChild("Humanoid", 5)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.AutoRotate = true
		bindHumanoidGroundTracking(humanoid)
	end
end

local function syncEquippedShoeAbility(profile: Types.PlayerProfile)
	local def = ShoesData.GetById(profile.EquippedShoe)
	equippedAbility = if def then def.Ability else "None"
	if isGrounded then
		airJumpsRemaining = if hasDoubleJump() then 1 else 0
	end
	updateDashButtonVisual()
end

local MovementController = {
	Order = 50,
}

function MovementController.IsDisrupted(): boolean
	return isDisrupted and os.clock() < disruptedUntil
end

function MovementController.GetEquippedShoeAbility(): Types.ShoeAbility
	return equippedAbility
end

function MovementController.TriggerAirDash(): boolean
	return triggerAirDash()
end

function MovementController.SubscribeDisruption(listener: DisruptionListener): () -> ()
	nextListenerId += 1
	local id = nextListenerId
	disruptionListeners[id] = listener

	return function()
		disruptionListeners[id] = nil
	end
end

function MovementController.SubscribeAbilityUsed(listener: AbilityUsedListener): () -> ()
	nextListenerId += 1
	local id = nextListenerId
	abilityListeners[id] = listener

	return function()
		abilityListeners[id] = nil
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
	buildDashButtonUi()
	initRingPool()
	table.insert(connections, localPlayer.CharacterAdded:Connect(onCharacterAdded))
	if localPlayer.Character then
		onCharacterAdded(localPlayer.Character)
	end
end

function MovementController.Start()
	local disruptionRemote = Registry.WaitForEvent(Registry.RemoteNames.ApplyDisruption, 10)
	if disruptionRemote then
		table.insert(connections, disruptionRemote.OnClientEvent:Connect(onApplyDisruption))
	else
		warn("[MovementController] Timed out waiting for ApplyDisruption remote")
	end

	unsubscribeState = StateController.Subscribe(function(snapshot: StateController.StateSnapshot)
		syncEquippedShoeAbility(snapshot.Profile)
	end)
	syncEquippedShoeAbility(StateController.GetProfile())

	table.insert(connections, UserInputService.JumpRequest:Connect(onJumpRequest))
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or workspace:FindFirstChild("World") ~= nil then
				return
			end
			if input.KeyCode == Enum.KeyCode.Q then
				triggerAirDash()
			end
		end)
	)
	table.insert(
		connections,
		workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			initRingPool()
		end)
	)
end

function MovementController.Cleanup()
	stopSlipSpin(true)

	if characterStateConn then
		characterStateConn:Disconnect()
		characterStateConn = nil
	end
	if unsubscribeState then
		unsubscribeState()
		unsubscribeState = nil
	end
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
	if dashButtonGui then
		dashButtonGui:Destroy()
		dashButtonGui = nil
		dashButton = nil
		dashButtonStroke = nil
	end
	if ringPoolFolder then
		ringPoolFolder:Destroy()
		ringPoolFolder = nil
	end
	table.clear(ringPool)

	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	table.clear(disruptionListeners)
	table.clear(abilityListeners)
end

return table.freeze(MovementController)
