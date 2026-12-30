--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

export type ParkourMoveState =
	"None"
	| "WallRunL"
	| "WallRunR"
	| "Slide"
	| "Vault"
	| "SwingBar"
	| "Roll"

local CAMERA_BIND_NAME = "TachyonParkourCameraTilt"
local SWING_BAR_TAG = "ParkourSwingBar"
local WALL_RUN_TAG = "ParkourWallRun"
local VAULT_TAG = "ParkourVault"

-- Movement tuning constants (Tachyon Flow momentum-first feel)
local WALL_RAY_DIST = 3.6
local WALL_MIN_SPEED = 17
local WALL_MAX_DURATION = 1.65
local WALL_SAME_SIDE_COOLDOWN = 0.42
local WALL_JUMP_OUT_SPEED = 34
local WALL_JUMP_UP_SPEED = 56
local WALL_MAX_FORWARD_SPEED = 74

local SLIDE_MIN_SPEED = 14
local SLIDE_DURATION = 0.65
local SLIDE_COOLDOWN = 0.55
local SLIDE_MAX_SPEED = 80
local SLIDE_HIP_DROP = 1.8

local ROLL_FALL_THRESHOLD = -36
local ROLL_BUFFER_SECONDS = 0.34
local ROLL_DURATION = 0.38

local VAULT_MIN_SPEED = 14
local VAULT_PROBE_DIST = 3.8
local VAULT_COOLDOWN = 0.42
local VAULT_DURATION = 0.28

local SWING_GRAB_RADIUS = 7.2
local SWING_ARC_DURATION = 0.17
local SWING_BAR_COOLDOWN = 0.65

local localPlayer = Players.LocalPlayer

local currentHum: Humanoid? = nil
local currentRoot: BasePart? = nil
local rootJoint: Motor6D? = nil
local origRootC0: CFrame = CFrame.identity
local origHipHeight = 2.0

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

-- Active parkour state machine
local moveState: ParkourMoveState = "None"
local stateStartedAt = 0

-- Wall-run state
local wallNormal = Vector3.zero
local lastWallNormal = Vector3.zero
local lastWallEndedAt = -10

-- Slide state
local slideDir = Vector3.new(0, 0, -1)
local slideSpeed = 0
local slideEndsAt = 0
local lastSlideAt = -10

-- Roll state
local rollBufferedUntil = 0
local wasAirborne = false
local minAirVelY = 0

-- Vault state
local lastVaultAt = -10

-- Swing bar state
local activeSwingBar: BasePart? = nil
local swingExitDir = Vector3.new(0, 0, 1)
local swingLaunchSpeed = 76
local barCooldowns: { [Instance]: number } = {}

-- Procedural camera & body pose springs
local currentCamRoll = 0
local currentBodyPitch = 0
local currentBodyRoll = 0
local currentBodyDropY = 0
local lastLookDir = Vector3.new(0, 0, -1)

-- Minimalist move feedback HUD & mobile Slide/Roll button
local hudGui: ScreenGui? = nil
local moveBanner: Frame? = nil
local moveLabel: TextLabel? = nil
local moveStroke: UIStroke? = nil
local bannerFadeGen = 0
local mobileSlideBtn: TextButton? = nil

local connections: { RBXScriptConnection } = {}
local cameraBound = false

-- ParkourEngine owns movement and camera whenever the World track exists (single owner, M12-13)
local function isParkourEngineActive(): boolean
	return Workspace:FindFirstChild("World") ~= nil
end

local function setMoveState(newState: ParkourMoveState)
	if moveState == newState then
		return
	end
	moveState = newState
	stateStartedAt = os.clock()
	localPlayer:SetAttribute("ParkourMoveState", newState)
end

local function spawnActionRing(worldPos: Vector3, color: Color3, endDiameter: number)
	local parent: Instance = Workspace.CurrentCamera or Workspace
	local ring = Instance.new("Part")
	ring.Name = "TachyonActionRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.22, 1.8, 1.8)
	ring.CFrame = CFrame.new(worldPos) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = color
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.18
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Parent = parent

	local tween = TweenService:Create(
		ring,
		TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = Vector3.new(0.08, endDiameter, endDiameter),
			Transparency = 1,
		}
	)
	tween:Play()
	task.delay(0.35, function()
		if ring.Parent then
			ring:Destroy()
		end
	end)
end

local function showMoveFeedback(text: string, accent: Color3)
	if not moveBanner or not moveLabel or not moveStroke then
		return
	end
	bannerFadeGen += 1
	local myGen = bannerFadeGen

	moveLabel.Text = text
	moveLabel.TextColor3 = accent
	moveStroke.Color = accent
	moveBanner.Visible = true
	moveBanner.BackgroundTransparency = 0.2
	moveLabel.TextTransparency = 0

	task.delay(0.95, function()
		if bannerFadeGen ~= myGen or not moveBanner or not moveLabel then
			return
		end
		local t1 = TweenService:Create(
			moveBanner,
			TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ BackgroundTransparency = 1 }
		)
		local t2 = TweenService:Create(
			moveLabel,
			TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ TextTransparency = 1 }
		)
		t1:Play()
		t2:Play()
		t1.Completed:Once(function()
			if bannerFadeGen == myGen and moveBanner then
				moveBanner.Visible = false
			end
		end)
	end)
end

local function buildHud()
	if hudGui then
		return
	end
	local pg = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "TachyonParkourHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = pg
	hudGui = gui

	-- Crisp action pill above bottom-left Flow meter
	local pill = Instance.new("Frame")
	pill.Name = "MoveActionPill"
	pill.Position = UDim2.new(0, 14, 1, -104)
	pill.Size = UDim2.fromOffset(176, 32)
	pill.BackgroundColor3 = Color3.fromRGB(14, 18, 30)
	pill.BackgroundTransparency = 0.2
	pill.BorderSizePixel = 0
	pill.Visible = false
	pill.Parent = gui
	moveBanner = pill

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 9)
	corner.Parent = pill

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(0, 240, 255)
	stroke.Thickness = 2
	stroke.Parent = pill
	moveStroke = stroke

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -12, 1, 0)
	lbl.Position = UDim2.fromOffset(6, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.Text = "WALL RUN"
	lbl.TextColor3 = Color3.fromRGB(0, 240, 255)
	lbl.TextSize = 15
	lbl.TextXAlignment = Enum.TextXAlignment.Center
	lbl.Parent = pill
	moveLabel = lbl

	-- Touch-friendly Slide / Roll button on mobile devices
	if UserInputService.TouchEnabled then
		local btn = Instance.new("TextButton")
		btn.Name = "MobileSlideRollBtn"
		btn.AnchorPoint = Vector2.new(1, 1)
		btn.Position = UDim2.new(1, -24, 1, -142)
		btn.Size = UDim2.fromOffset(76, 56)
		btn.BackgroundColor3 = Color3.fromRGB(16, 24, 38)
		btn.BackgroundTransparency = 0.15
		btn.Font = Enum.Font.GothamBlack
		btn.Text = "SLIDE\nROLL"
		btn.TextColor3 = Color3.fromRGB(95, 245, 255)
		btn.TextSize = 14
		btn.AutoButtonColor = true
		btn.Parent = gui

		local bCorner = Instance.new("UICorner")
		bCorner.CornerRadius = UDim.new(0, 14)
		bCorner.Parent = btn

		local bStroke = Instance.new("UIStroke")
		bStroke.Color = Color3.fromRGB(0, 228, 255)
		bStroke.Thickness = 2
		bStroke.Parent = btn

		mobileSlideBtn = btn
	end
end

local function restoreHipHeight()
	if currentHum and currentHum.Parent then
		currentHum.HipHeight = origHipHeight
	end
end

local function stopSlide(force: boolean): boolean
	if moveState ~= "Slide" then
		return true
	end
	local root = currentRoot
	if not force and root and root.Parent then
		-- Ceiling clearance check: stay sliding if still under a low slide gate!
		local ceilHit = Workspace:Raycast(root.Position, Vector3.new(0, 3.6, 0), rayParams)
		if ceilHit and ceilHit.Instance and ceilHit.Instance.CanCollide then
			return false
		end
	end
	restoreHipHeight()
	setMoveState("None")
	return true
end

local function stopWallRun()
	if moveState ~= "WallRunL" and moveState ~= "WallRunR" then
		return
	end
	lastWallNormal = wallNormal
	lastWallEndedAt = os.clock()
	setMoveState("None")
end

local function findRootMotor(character: Model): Motor6D?
	-- R15: LowerTorso.Root ; R6: HumanoidRootPart.RootJoint
	local lowerTorso = character:FindFirstChild("LowerTorso")
	if lowerTorso then
		local r15Root = lowerTorso:FindFirstChild("Root")
		if r15Root and r15Root:IsA("Motor6D") then
			return r15Root
		end
	end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp then
		local r6Root = hrp:FindFirstChild("RootJoint")
		if r6Root and r6Root:IsA("Motor6D") then
			return r6Root
		end
	end
	return nil
end

local function bindCharacter(character: Model)
	currentHum = nil
	currentRoot = nil
	rootJoint = nil
	moveState = "None"
	localPlayer:SetAttribute("ParkourMoveState", "None")
	wasAirborne = false
	minAirVelY = 0
	activeSwingBar = nil
	currentBodyPitch = 0
	currentBodyRoll = 0
	currentBodyDropY = 0

	local hum = character:WaitForChild("Humanoid", 5)
	local root = character:WaitForChild("HumanoidRootPart", 5)
	if not hum or not hum:IsA("Humanoid") or not root or not root:IsA("BasePart") then
		return
	end

	currentHum = hum
	currentRoot = root
	origHipHeight = hum.HipHeight
	rayParams.FilterDescendantsInstances = { character }

	local motor = findRootMotor(character)
	if motor then
		rootJoint = motor
		origRootC0 = motor.C0
	end
end

local function triggerSlideOrRoll()
	if isParkourEngineActive() then
		return
	end
	local hum = currentHum
	local root = currentRoot
	if not hum or not hum.Parent or not root or not root.Parent or hum.Health <= 0 then
		return
	end
	if moveState == "SwingBar" or moveState == "Vault" or moveState == "Roll" then
		return
	end

	local now = os.clock()
	local grounded = hum.FloorMaterial ~= Enum.Material.Air

	if not grounded then
		-- Arm Timed Landing Roll buffer for upcoming touchdown!
		rollBufferedUntil = now + ROLL_BUFFER_SECONDS
		return
	end

	if moveState == "Slide" then
		stopSlide(false)
		return
	end

	if now - lastSlideAt < SLIDE_COOLDOWN then
		return
	end

	local vel = root.AssemblyLinearVelocity
	local horiz = Vector3.new(vel.X, 0, vel.Z)
	local moveDir = hum.MoveDirection
	local flatDir = if horiz.Magnitude >= 8
		then horiz.Unit
		elseif moveDir.Magnitude > 0.1 then Vector3.new(moveDir.X, 0, moveDir.Z).Unit
		else Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit

	if horiz.Magnitude < SLIDE_MIN_SPEED and moveDir.Magnitude < 0.2 then
		return
	end

	lastSlideAt = now
	slideDir = flatDir
	slideSpeed = math.clamp(
		math.max(horiz.Magnitude * 1.2, hum.WalkSpeed * 1.32),
		SLIDE_MIN_SPEED + 12,
		SLIDE_MAX_SPEED
	)
	slideEndsAt = now + SLIDE_DURATION
	hum.HipHeight = math.max(0.2, origHipHeight - SLIDE_HIP_DROP)
	root.AssemblyLinearVelocity =
		Vector3.new(slideDir.X * slideSpeed, vel.Y, slideDir.Z * slideSpeed)

	setMoveState("Slide")
	showMoveFeedback("SLIDE BOOST!", Color3.fromRGB(0, 232, 255))
	spawnActionRing(root.Position - Vector3.new(0, 2.2, 0), Color3.fromRGB(0, 228, 255), 7.5)
end

local function tryVault(root: BasePart, hum: Humanoid): boolean
	local now = os.clock()
	if now - lastVaultAt < VAULT_COOLDOWN then
		return false
	end
	if moveState == "WallRunL" or moveState == "WallRunR" or moveState == "SwingBar" then
		return false
	end

	local vel = root.AssemblyLinearVelocity
	local horiz = Vector3.new(vel.X, 0, vel.Z)
	local fwd = if horiz.Magnitude >= VAULT_MIN_SPEED
		then horiz.Unit
		elseif hum.MoveDirection.Magnitude > 0.2 then Vector3.new(
			hum.MoveDirection.X,
			0,
			hum.MoveDirection.Z
		).Unit
		else Vector3.zero

	if fwd.Magnitude < 0.1 then
		return false
	end

	-- Probe waist/chest height for a vaultable obstacle
	local lowHit = Workspace:Raycast(
		root.Position + Vector3.new(0, -0.4, 0),
		fwd * VAULT_PROBE_DIST,
		rayParams
	)
	if not lowHit or not lowHit.Instance or not lowHit.Instance.CanCollide then
		return false
	end
	local hitPart = lowHit.Instance
	if not hitPart:IsA("BasePart") then
		return false
	end

	-- Must be a vertical face (not a walkable ramp)
	if math.abs(lowHit.Normal.Y) > 0.35 then
		return false
	end

	-- Verify overhead clearance so we don't vault into tall solid walls
	local highHit = Workspace:Raycast(
		root.Position + Vector3.new(0, 2.7, 0),
		fwd * (VAULT_PROBE_DIST + 1.2),
		rayParams
	)
	if highHit and highHit.Instance and highHit.Instance.CanCollide then
		return false
	end

	local obstacleTopY = hitPart.Position.Y + hitPart.Size.Y * 0.5
	local feetY = root.Position.Y - (origHipHeight + 1.0)
	local hDiff = obstacleTopY - feetY
	local isTaggedVault = CollectionService:HasTag(hitPart, VAULT_TAG)

	if not isTaggedVault and (hDiff < 1.8 or hDiff > 5.6) then
		return false
	end

	lastVaultAt = now
	if moveState == "Slide" then
		stopSlide(true)
	end

	local vaultSpeed = math.clamp(math.max(horiz.Magnitude * 1.15, hum.WalkSpeed * 1.25), 34, 76)
	local vaultUp = math.clamp(30 + hDiff * 4.5, 34, 52)
	hum:ChangeState(Enum.HumanoidStateType.Jumping)
	root.AssemblyLinearVelocity = Vector3.new(fwd.X * vaultSpeed, vaultUp, fwd.Z * vaultSpeed)

	setMoveState("Vault")
	showMoveFeedback("SPEED VAULT!", Color3.fromRGB(95, 255, 145))
	spawnActionRing(root.Position, Color3.fromRGB(95, 255, 145), 8.2)
	return true
end

local function onJumpRequest()
	if isParkourEngineActive() then
		return
	end
	local hum = currentHum
	local root = currentRoot
	if not hum or not hum.Parent or not root or not root.Parent or hum.Health <= 0 then
		return
	end

	-- 1) Wall-Jump off an active Wall-Run!
	if moveState == "WallRunL" or moveState == "WallRunR" then
		local vel = root.AssemblyLinearVelocity
		local tangent = wallNormal:Cross(Vector3.new(0, 1, 0))
		local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if tangent.Magnitude > 0.01 then
			tangent = tangent.Unit
			if look.Magnitude > 0.01 and tangent:Dot(look) < 0 then
				tangent = -tangent
			end
		else
			tangent = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, 1)
		end

		local horizSpeed = math.clamp(
			math.max(Vector3.new(vel.X, 0, vel.Z).Magnitude * 1.14, hum.WalkSpeed * 1.24),
			38,
			WALL_MAX_FORWARD_SPEED
		)
		local jumpVec = tangent * horizSpeed
			+ wallNormal * WALL_JUMP_OUT_SPEED
			+ Vector3.new(0, WALL_JUMP_UP_SPEED, 0)

		stopWallRun()
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
		root.AssemblyLinearVelocity = jumpVec
		showMoveFeedback("WALL JUMP!", Color3.fromRGB(255, 218, 62))
		spawnActionRing(root.Position, Color3.fromRGB(255, 218, 62), 10.0)
		return
	end

	-- 2) Slide-Jump (Momentum Bunny-Hop Cancel!)
	if moveState == "Slide" then
		local boostSpeed = math.clamp(slideSpeed * 1.12, 36, SLIDE_MAX_SPEED)
		local upSpeed = math.sqrt(2 * Workspace.Gravity * math.max(6, hum.JumpHeight)) * 1.05
		stopSlide(true)
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
		root.AssemblyLinearVelocity =
			Vector3.new(slideDir.X * boostSpeed, upSpeed, slideDir.Z * boostSpeed)
		showMoveFeedback("SLIDE JUMP!", Color3.fromRGB(0, 240, 255))
		spawnActionRing(root.Position - Vector3.new(0, 1.8, 0), Color3.fromRGB(0, 240, 255), 9.0)
		return
	end

	-- 3) Vault over waist-high rail / hurdle right in front of the player!
	tryVault(root, hum)
end

local function checkSwingBars(root: BasePart, hum: Humanoid, now: number): boolean
	local bars = CollectionService:GetTagged(SWING_BAR_TAG)
	if #bars == 0 then
		return false
	end

	local rootPos = root.Position
	for _, inst in bars do
		local bar = if inst:IsA("BasePart") then inst else inst:FindFirstChildWhichIsA("BasePart")
		if not bar or not bar.Parent then
			continue
		end
		if now < (barCooldowns[bar] or 0) then
			continue
		end
		if (bar.Position - rootPos).Magnitude <= SWING_GRAB_RADIUS then
			barCooldowns[bar] = now + SWING_BAR_COOLDOWN
			activeSwingBar = bar

			local vel = root.AssemblyLinearVelocity
			local horiz = Vector3.new(vel.X, 0, vel.Z)
			local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
			local rawDir = bar:GetAttribute("LaunchDir")
			if typeof(rawDir) == "Vector3" and (rawDir :: Vector3).Magnitude > 0.1 then
				swingExitDir = Vector3.new((rawDir :: Vector3).X, 0, (rawDir :: Vector3).Z).Unit
			elseif horiz.Magnitude > 8 then
				swingExitDir = horiz.Unit
			elseif look.Magnitude > 0.1 then
				swingExitDir = look.Unit
			else
				swingExitDir = Vector3.new(0, 0, 1)
			end

			swingLaunchSpeed =
				math.clamp(math.max(horiz.Magnitude * 1.25, hum.WalkSpeed * 1.65), 68, 96)
			stopWallRun()
			stopSlide(true)
			setMoveState("SwingBar")
			showMoveFeedback("SWING LAUNCH!", Color3.fromRGB(255, 168, 48))
			spawnActionRing(bar.Position, Color3.fromRGB(255, 198, 62), 11.0)
			return true
		end
	end
	return false
end

local function tryStartWallRun(root: BasePart, now: number)
	local vel = root.AssemblyLinearVelocity
	local horiz = Vector3.new(vel.X, 0, vel.Z)
	if horiz.Magnitude < WALL_MIN_SPEED or vel.Y < -44 then
		return
	end

	local rightVec = root.CFrame.RightVector
	for _, side in { -1, 1 } do
		local hit = Workspace:Raycast(root.Position, rightVec * (side * WALL_RAY_DIST), rayParams)
		if not hit or not hit.Instance or not hit.Instance.CanCollide then
			continue
		end
		local part = hit.Instance
		if not part:IsA("BasePart") then
			continue
		end
		-- Must be nearly vertical wall, tall enough to wall-run (or explicitly tagged)
		if math.abs(hit.Normal.Y) > 0.25 then
			continue
		end
		if part.Size.Y < 5.5 and not CollectionService:HasTag(part, WALL_RUN_TAG) then
			continue
		end
		-- Prevent immediate re-stick on the exact same wall plane right after wall-jumping
		if
			now - lastWallEndedAt < WALL_SAME_SIDE_COOLDOWN
			and hit.Normal:Dot(lastWallNormal) > 0.85
		then
			continue
		end

		wallNormal = Vector3.new(hit.Normal.X, 0, hit.Normal.Z).Unit
		setMoveState(if side < 0 then "WallRunL" else "WallRunR")
		showMoveFeedback("WALL RUN", Color3.fromRGB(0, 240, 255))
		return
	end
end

local function stepMovement(dt: number)
	if isParkourEngineActive() then
		return
	end
	local hum = currentHum
	local root = currentRoot
	if not hum or not hum.Parent or not root or not root.Parent or hum.Health <= 0 then
		return
	end

	local now = os.clock()
	local grounded = hum.FloorMaterial ~= Enum.Material.Air
	local vel = root.AssemblyLinearVelocity
	local horiz = Vector3.new(vel.X, 0, vel.Z)

	-- Track high falls for Timed Landing Roll
	if not grounded then
		wasAirborne = true
		if vel.Y < minAirVelY then
			minAirVelY = vel.Y
		end
	elseif wasAirborne then
		wasAirborne = false
		stopWallRun()
		if minAirVelY <= ROLL_FALL_THRESHOLD and now <= rollBufferedUntil then
			-- PERFECT TIMED LANDING ROLL: 100% momentum kept + speed burst!
			rollBufferedUntil = 0
			local rollDir = if horiz.Magnitude > 6
				then horiz.Unit
				else Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
			local boost = math.clamp(math.max(horiz.Magnitude * 1.18, hum.WalkSpeed * 1.35), 38, 80)
			root.AssemblyLinearVelocity = Vector3.new(rollDir.X * boost, vel.Y, rollDir.Z * boost)
			setMoveState("Roll")
			showMoveFeedback("PERFECT ROLL! +SPEED", Color3.fromRGB(255, 224, 68))
			spawnActionRing(
				root.Position - Vector3.new(0, 2.0, 0),
				Color3.fromRGB(255, 224, 68),
				11.0
			)
		end
		minAirVelY = 0
	end

	-- Active state stepping
	if moveState == "SwingBar" then
		local elapsed = now - stateStartedAt
		local bar = activeSwingBar
		if not bar or not bar.Parent or elapsed >= SWING_ARC_DURATION then
			activeSwingBar = nil
			setMoveState("None")
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
			root.AssemblyLinearVelocity = swingExitDir * swingLaunchSpeed + Vector3.new(0, 52, 0)
		else
			local alpha = elapsed / SWING_ARC_DURATION
			local arcPos = bar.Position
				+ Vector3.new(0, -3.0 + alpha * 1.8, 0)
				+ swingExitDir * (alpha * 5.0 - 2.0)
			root.AssemblyLinearVelocity = (arcPos - root.Position) / math.max(dt, 0.016)
		end
	elseif moveState == "Roll" then
		if now - stateStartedAt >= ROLL_DURATION then
			setMoveState("None")
		end
	elseif moveState == "Vault" then
		if now - stateStartedAt >= VAULT_DURATION then
			setMoveState("None")
		end
	elseif moveState == "Slide" then
		if not grounded then
			stopSlide(true)
		else
			-- Check downhill slope acceleration during slide!
			local downHit = Workspace:Raycast(root.Position, Vector3.new(0, -5.0, 0), rayParams)
			if downHit and downHit.Normal:Dot(slideDir) > 0.08 then
				slideSpeed = math.min(SLIDE_MAX_SPEED, slideSpeed + 38 * dt)
				slideEndsAt = math.max(slideEndsAt, now + 0.12)
			else
				slideSpeed = math.max(SLIDE_MIN_SPEED, slideSpeed - 24 * dt)
			end
			root.AssemblyLinearVelocity =
				Vector3.new(slideDir.X * slideSpeed, vel.Y, slideDir.Z * slideSpeed)
			if now >= slideEndsAt then
				stopSlide(false)
			end
		end
	elseif moveState == "WallRunL" or moveState == "WallRunR" then
		local elapsed = now - stateStartedAt
		local checkHit =
			Workspace:Raycast(root.Position, -wallNormal * (WALL_RAY_DIST + 0.8), rayParams)
		if
			grounded
			or elapsed >= WALL_MAX_DURATION
			or not checkHit
			or not checkHit.Instance.CanCollide
		then
			stopWallRun()
		else
			wallNormal = Vector3.new(checkHit.Normal.X, 0, checkHit.Normal.Z).Unit
			local tangent = wallNormal:Cross(Vector3.new(0, 1, 0)).Unit
			local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
			if look.Magnitude > 0.01 and tangent:Dot(look) < 0 then
				tangent = -tangent
			end

			local targetSpd = math.clamp(
				math.max(horiz.Magnitude, hum.WalkSpeed * 1.18),
				36,
				WALL_MAX_FORWARD_SPEED
			)
			-- Smooth Tachyon Flow wall-glide vertical curve (slight lift at start, gentle sink at end)
			local targetY = if elapsed < 0.25
				then math.max(vel.Y, 6)
				else math.clamp(vel.Y - 9 * dt, -4, 14)
			root.AssemblyLinearVelocity = tangent * targetSpd
				- wallNormal * 4.5
				+ Vector3.new(0, targetY, 0)
		end
	else
		-- Free state: check Swing Bars (airborne) and Wall-Run entry (airborne)
		if not grounded then
			if not checkSwingBars(root, hum, now) then
				tryStartWallRun(root, now)
			end
		else
			-- Auto-Vault when sprinting straight into an explicitly tagged ParkourVault hurdle
			if horiz.Magnitude >= VAULT_MIN_SPEED + 4 then
				local lowHit = Workspace:Raycast(
					root.Position + Vector3.new(0, -0.4, 0),
					horiz.Unit * 2.6,
					rayParams
				)
				if
					lowHit
					and lowHit.Instance
					and CollectionService:HasTag(lowHit.Instance, VAULT_TAG)
				then
					tryVault(root, hum)
				end
			end
		end
	end

	-- Procedural body pose (R15 & R6 compatible Motor6D C0 lean/slide/roll/vault)
	local targetPitch = 0
	local targetRoll = 0
	local targetDropY = 0

	if moveState == "WallRunL" then
		targetRoll = math.rad(-18)
	elseif moveState == "WallRunR" then
		targetRoll = math.rad(18)
	elseif moveState == "Slide" then
		targetPitch = math.rad(46)
		targetDropY = -0.85
	elseif moveState == "Vault" then
		targetPitch = math.rad(-32)
		targetDropY = 0.25
	elseif moveState == "SwingBar" then
		targetPitch = math.rad(-26)
	elseif moveState == "Roll" then
		local t = math.clamp((now - stateStartedAt) / ROLL_DURATION, 0, 1)
		targetPitch = -t * math.pi * 2
		targetDropY = -0.55 * math.sin(t * math.pi)
	else
		-- Subtle natural sprinting lean & turn banking
		local curLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if curLook.Magnitude > 0.01 then
			curLook = curLook.Unit
			local turnCross = lastLookDir:Cross(curLook).Y
			lastLookDir = curLook
			if horiz.Magnitude > 14 then
				targetRoll = math.clamp(turnCross * 2.4, -math.rad(10), math.rad(10))
				targetPitch = math.rad(-math.clamp((horiz.Magnitude - 14) * 0.25, 0, 9))
			end
		end
	end

	local joint = rootJoint
	if joint and joint.Parent then
		if moveState == "Roll" then
			currentBodyPitch = targetPitch
		else
			local alpha = math.min(1, dt * 14)
			currentBodyPitch += (targetPitch - currentBodyPitch) * alpha
		end
		local alpha2 = math.min(1, dt * 14)
		currentBodyRoll += (targetRoll - currentBodyRoll) * alpha2
		currentBodyDropY += (targetDropY - currentBodyDropY) * alpha2

		joint.C0 = origRootC0
			* CFrame.new(0, currentBodyDropY, 0)
			* CFrame.Angles(currentBodyPitch, 0, currentBodyRoll)
	end
end

local function stepCameraTilt(dt: number)
	if isParkourEngineActive() then
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end

	local targetRoll = 0
	if moveState == "WallRunL" then
		targetRoll = math.rad(-11.5)
	elseif moveState == "WallRunR" then
		targetRoll = math.rad(11.5)
	elseif moveState == "Slide" then
		targetRoll = math.rad(2.5)
	end

	local alpha = math.min(1, dt * 10)
	currentCamRoll += (targetRoll - currentCamRoll) * alpha

	if math.abs(currentCamRoll) > 0.001 then
		cam.CFrame = cam.CFrame * CFrame.Angles(0, 0, currentCamRoll)
	end
end

local TachyonParkourController = {
	Order = 69,
}

function TachyonParkourController.GetMoveState(): ParkourMoveState
	return moveState
end

function TachyonParkourController.Init()
	if not isParkourEngineActive() then
		buildHud()
	end
	if localPlayer.Character then
		task.spawn(bindCharacter, localPlayer.Character)
	end
end

function TachyonParkourController.Start()
	table.insert(connections, localPlayer.CharacterAdded:Connect(bindCharacter))
	table.insert(connections, UserInputService.JumpRequest:Connect(onJumpRequest))
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or UserInputService:GetFocusedTextBox() then
				return
			end
			if
				input.KeyCode == Enum.KeyCode.C
				or input.KeyCode == Enum.KeyCode.LeftControl
				or input.KeyCode == Enum.KeyCode.ButtonB
			then
				triggerSlideOrRoll()
			end
		end)
	)

	if mobileSlideBtn then
		table.insert(connections, mobileSlideBtn.Activated:Connect(triggerSlideOrRoll))
	end

	table.insert(connections, RunService.Heartbeat:Connect(stepMovement))

	if not cameraBound then
		cameraBound = true
		RunService:BindToRenderStep(
			CAMERA_BIND_NAME,
			Enum.RenderPriority.Camera.Value + 5,
			stepCameraTilt
		)
	end
end

function TachyonParkourController.Cleanup()
	if cameraBound then
		cameraBound = false
		RunService:UnbindFromRenderStep(CAMERA_BIND_NAME)
	end
	restoreHipHeight()
	if rootJoint and rootJoint.Parent then
		rootJoint.C0 = origRootC0
	end
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	if hudGui then
		hudGui:Destroy()
		hudGui = nil
	end
	moveBanner = nil
	moveLabel = nil
	moveStroke = nil
	mobileSlideBtn = nil
end

return table.freeze(TachyonParkourController)
