--!strict

local GuiService = game:GetService("GuiService")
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
local WeaponsData = require(DataFolder:WaitForChild("Weapons") :: ModuleScript)

local HudController = require(script.Parent:WaitForChild("HudController") :: ModuleScript)
local StateController = require(script.Parent:WaitForChild("StateController") :: ModuleScript)

export type BossTargetProvider = () -> BasePart?
export type WeaponFireListener = (origin: Vector3, hitPosition: Vector3, hitTarget: boolean) -> ()

type LockedTarget = {
	TargetType: "Player" | "Boss",
	Player: Player?,
	Part: BasePart,
}

local BOLT_POOL_SIZE = 8
local BOLT_DURATION_SECONDS = 0.12
local BOLT_FADE_INFO =
	TweenInfo.new(BOLT_DURATION_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local AUTO_AIM_MIN_DOT = 0.35
local FREE_AIM_ASSIST_RADIUS = 3.5
local HIDDEN_CFRAME = CFrame.new(0, -10000, 0)

local localPlayer = Players.LocalPlayer

local requestFireRemote: RemoteEvent? = nil
local bossTargetProvider: BossTargetProvider? = nil

local currentGameState: StateController.ClientGameState = StateController.GetGameState()
local currentWeaponDef: Types.WeaponDef = WeaponsData.GetById(WeaponsData.DefaultId)
	or WeaponsData.List[1]

local lockedTarget: LockedTarget? = nil
local isTriggerHeld = false
local lastFiredAt = 0

-- Cached UI & pooled VFX instances (zero per-frame Instance.new/Destroy)
local lockOnBillboard: BillboardGui? = nil
local lockOnLabel: TextLabel? = nil
local aimHudGui: ScreenGui? = nil
local freeAimCrosshair: Frame? = nil
local mobileFireButton: TextButton? = nil
local mobileFireStroke: UIStroke? = nil

local boltPoolFolder: Folder? = nil
local boltPool: { Part } = {}
local boltPoolCursor = 1
local raycastParams = RaycastParams.new()
raycastParams.FilterType = Enum.RaycastFilterType.Exclude

local connections: { RBXScriptConnection } = {}
local aimLoopConnection: RBXScriptConnection? = nil
local unsubscribeState: (() -> ())? = nil

local fireListeners: { [number]: WeaponFireListener } = {}
local nextListenerId = 0

local function isCombatState(state: Types.PlayerGameState): boolean
	return state == "Parkour" or state == "BossFight" or state == "BossRush"
end

local function getCharacterRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function getMuzzlePosition(root: BasePart): Vector3
	return root.Position
		+ root.CFrame.LookVector * 2.2
		+ root.CFrame.RightVector * 0.9
		+ Vector3.new(0, 0.6, 0)
end

local function resolveBossPart(): BasePart?
	if bossTargetProvider then
		local provided = bossTargetProvider()
		if provided and provided.Parent ~= nil then
			return provided
		end
	end

	-- Fallback lookup if BossClientController places a local boss under CurrentCamera or Workspace
	local camera = workspace.CurrentCamera
	if camera then
		local localBoss = camera:FindFirstChild("LocalBossModel")
		if localBoss and localBoss:IsA("Model") then
			return localBoss.PrimaryPart or localBoss:FindFirstChildWhichIsA("BasePart")
		end
	end

	local wsBoss = workspace:FindFirstChild("LocalBossModel")
	if wsBoss and wsBoss:IsA("Model") then
		return wsBoss.PrimaryPart or wsBoss:FindFirstChildWhichIsA("BasePart")
	end

	return nil
end

local function initBoltPool()
	local parent: Instance = workspace.CurrentCamera or workspace
	local existing = parent:FindFirstChild("ClientWeaponBoltPool")
	if existing then
		existing:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "ClientWeaponBoltPool"
	folder.Parent = parent
	boltPoolFolder = folder

	table.clear(boltPool)
	for index = 1, BOLT_POOL_SIZE do
		local bolt = Instance.new("Part")
		bolt.Name = "Bolt_" .. tostring(index)
		bolt.Anchored = true
		bolt.CanCollide = false
		bolt.CanQuery = false
		bolt.CanTouch = false
		bolt.CastShadow = false
		bolt.Material = Enum.Material.Neon
		bolt.Color = UIConfig.Colors.AccentCyan
		bolt.Size = Vector3.new(0.24, 0.24, 1)
		bolt.Transparency = 1
		bolt.CFrame = HIDDEN_CFRAME
		bolt.Parent = folder
		boltPool[index] = bolt
	end
	boltPoolCursor = 1
end

local function spawnBoltVfx(origin: Vector3, targetPos: Vector3, hitTarget: boolean)
	if #boltPool == 0 then
		return
	end

	local delta = targetPos - origin
	local length = math.clamp(delta.Magnitude, 1, 160)
	local midPoint = origin + delta.Unit * (length * 0.5)

	local bolt = boltPool[boltPoolCursor]
	boltPoolCursor = (boltPoolCursor % #boltPool) + 1

	bolt.Color = if hitTarget then UIConfig.Colors.AccentGold else UIConfig.Colors.AccentCyan
	bolt.Size = Vector3.new(0.24, 0.24, length)
	bolt.CFrame = CFrame.lookAt(midPoint, targetPos)
	bolt.Transparency = 0.08

	local tween = TweenService:Create(bolt, BOLT_FADE_INFO, { Transparency = 1 })
	tween.Completed:Once(function()
		if bolt.Transparency >= 0.99 then
			bolt.CFrame = HIDDEN_CFRAME
		end
	end)
	tween:Play()
end

local function buildAimUi()
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	local existingGui = playerGui:FindFirstChild("WeaponAimGui")
	if existingGui then
		existingGui:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "WeaponAimGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = UIConfig.Layout.HudDisplayOrder + 1
	gui.Parent = playerGui
	aimHudGui = gui

	-- Free Aim reticle (follows cursor on desktop when Free Aim is enabled)
	local crosshair = Instance.new("Frame")
	crosshair.Name = "FreeAimReticle"
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Size = UDim2.fromOffset(22, 22)
	crosshair.BackgroundTransparency = 1
	crosshair.Visible = false
	crosshair.Parent = gui

	local crossCorner = Instance.new("UICorner")
	crossCorner.CornerRadius = UIConfig.CornerRadius.Pill
	crossCorner.Parent = crosshair

	local crossStroke = Instance.new("UIStroke")
	crossStroke.Color = UIConfig.Colors.AccentPurple
	crossStroke.Thickness = 2
	crossStroke.Parent = crosshair

	local centerDot = Instance.new("Frame")
	centerDot.Name = "CenterDot"
	centerDot.AnchorPoint = Vector2.new(0.5, 0.5)
	centerDot.Position = UDim2.fromScale(0.5, 0.5)
	centerDot.Size = UDim2.fromOffset(4, 4)
	centerDot.BackgroundColor3 = UIConfig.Colors.AccentPurple
	centerDot.BorderSizePixel = 0
	centerDot.Parent = crosshair

	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UIConfig.CornerRadius.Pill
	dotCorner.Parent = centerDot
	freeAimCrosshair = crosshair

	-- Touch / Mobile Fire button (positioned cleanly above Roblox's bottom-right Jump button)
	local fireBtn = Instance.new("TextButton")
	fireBtn.Name = "MobileFireButton"
	fireBtn.AnchorPoint = Vector2.new(1, 1)
	fireBtn.Position = UDim2.new(1, -24, 1, -168)
	fireBtn.Size = UDim2.fromOffset(78, 78)
	fireBtn.BackgroundColor3 = UIConfig.Colors.PanelBgLight
	fireBtn.BackgroundTransparency = 0.08
	fireBtn.AutoButtonColor = true
	fireBtn.Font = UIConfig.Fonts.Title
	fireBtn.Text = "FIRE"
	fireBtn.TextColor3 = UIConfig.Colors.AccentOrange
	fireBtn.TextSize = 18
	fireBtn.Visible = false
	fireBtn.Parent = gui

	local fireCorner = Instance.new("UICorner")
	fireCorner.CornerRadius = UIConfig.CornerRadius.Pill
	fireCorner.Parent = fireBtn

	local fireStroke = Instance.new("UIStroke")
	fireStroke.Color = UIConfig.Colors.AccentOrange
	fireStroke.Thickness = UIConfig.StrokeThickness.Thick
	fireStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	fireStroke.Parent = fireBtn

	mobileFireButton = fireBtn
	mobileFireStroke = fireStroke

	-- Lock-On marker billboard (reused & reparented via Adornee, zero churn)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "AutoAimLockMarker"
	billboard.Size = UDim2.fromOffset(46, 46)
	billboard.AlwaysOnTop = true
	billboard.Enabled = false
	billboard.Parent = gui

	local ring = Instance.new("Frame")
	ring.Name = "LockRing"
	ring.Size = UDim2.fromScale(1, 1)
	ring.BackgroundTransparency = 1
	ring.Parent = billboard

	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UIConfig.CornerRadius.Pill
	ringCorner.Parent = ring

	local ringStroke = Instance.new("UIStroke")
	ringStroke.Color = UIConfig.Colors.AccentCyan
	ringStroke.Thickness = 3
	ringStroke.Parent = ring

	local markerLabel = Instance.new("TextLabel")
	markerLabel.Name = "LockTag"
	markerLabel.Size = UDim2.fromScale(1, 1)
	markerLabel.BackgroundTransparency = 1
	markerLabel.Font = UIConfig.Fonts.Heading
	markerLabel.Text = "◎"
	markerLabel.TextColor3 = UIConfig.Colors.AccentCyan
	markerLabel.TextSize = 22
	markerLabel.Parent = ring

	lockOnBillboard = billboard
	lockOnLabel = markerLabel

	table.insert(
		connections,
		fireBtn.MouseButton1Down:Connect(function()
			isTriggerHeld = true
		end)
	)
	table.insert(
		connections,
		fireBtn.MouseButton1Up:Connect(function()
			isTriggerHeld = false
		end)
	)
	table.insert(
		connections,
		fireBtn.MouseLeave:Connect(function()
			isTriggerHeld = false
		end)
	)
end

local function updateLockMarker(target: LockedTarget?)
	if not lockOnBillboard then
		return
	end

	if not target or target.Part.Parent == nil then
		lockOnBillboard.Enabled = false
		lockOnBillboard.Adornee = nil
		return
	end

	lockOnBillboard.Adornee = target.Part
	lockOnBillboard.Enabled = true
	if lockOnLabel then
		lockOnLabel.Text = if target.TargetType == "Boss" then "★" else "◎"
	end
end

local function findAutoAimTarget(): LockedTarget?
	local state = currentGameState.State
	if state == "BossFight" or state == "BossRush" then
		local bossPart = resolveBossPart()
		if bossPart then
			return {
				TargetType = "Boss",
				Player = nil,
				Part = bossPart,
			}
		end
		return nil
	end

	if state ~= "Parkour" then
		return nil
	end

	local myRoot = getCharacterRoot(localPlayer)
	local camera = workspace.CurrentCamera
	if not myRoot or not camera then
		return nil
	end

	local lookDir = camera.CFrame.LookVector
	local myWorldId = currentGameState.WorldId
	local maxRange = currentWeaponDef.RangeStuds

	local bestTarget: LockedTarget? = nil
	local bestScore = math.huge

	for _, other in Players:GetPlayers() do
		if other == localPlayer then
			continue
		end

		local otherState = other:GetAttribute("GameState")
		if otherState ~= "Parkour" then
			continue
		end
		local otherWorld = other:GetAttribute("CurrentWorldId")
		if otherWorld ~= myWorldId then
			continue
		end

		local otherRoot = getCharacterRoot(other)
		if not otherRoot then
			continue
		end

		local delta = otherRoot.Position - myRoot.Position
		local dist = delta.Magnitude
		if dist <= 0.5 or dist > maxRange then
			continue
		end

		local dir = delta / dist
		local dot = lookDir:Dot(dir)
		if dot < AUTO_AIM_MIN_DOT then
			continue
		end

		-- Lower score is better: favors closer enemies nearer screen center
		local score = dist * (1.35 - dot)
		if score < bestScore then
			bestScore = score
			bestTarget = {
				TargetType = "Player",
				Player = other,
				Part = otherRoot,
			}
		end
	end

	return bestTarget
end

local function resolveFreeAimShot(
	origin: Vector3,
	maxRange: number
): ("Player" | "Boss" | nil, number?, Vector3, Vector3)
	local camera = workspace.CurrentCamera
	if not camera then
		return nil, nil, Vector3.new(0, 0, -1), origin + Vector3.new(0, 0, -maxRange)
	end

	local mousePos = UserInputService:GetMouseLocation()
	local unitRay = camera:ViewportPointToRay(mousePos.X, mousePos.Y)
	local rayDir = unitRay.Direction.Unit

	local filterList: { Instance } = {}
	if localPlayer.Character then
		table.insert(filterList, localPlayer.Character)
	end
	if boltPoolFolder then
		table.insert(filterList, boltPoolFolder)
	end
	raycastParams.FilterDescendantsInstances = filterList

	local result = workspace:Raycast(unitRay.Origin, rayDir * maxRange, raycastParams)
	local hitPos = if result then result.Position else unitRay.Origin + rayDir * maxRange
	local shotDir = (hitPos - origin)
	local aimDir = if shotDir.Magnitude > 0.01 then shotDir.Unit else rayDir

	if currentGameState.State == "BossFight" or currentGameState.State == "BossRush" then
		return "Boss", nil, aimDir, hitPos
	end

	-- Direct hit on another player's character
	if result and result.Instance then
		local hitModel = result.Instance:FindFirstAncestorOfClass("Model")
		if hitModel then
			local hitPlayer = Players:GetPlayerFromCharacter(hitModel)
			if
				hitPlayer
				and hitPlayer ~= localPlayer
				and hitPlayer:GetAttribute("GameState") == "Parkour"
				and hitPlayer:GetAttribute("CurrentWorldId") == currentGameState.WorldId
			then
				return "Player", hitPlayer.UserId, aimDir, hitPos
			end
		end
	end

	-- Generous near-ray assist for fast-moving parkour targets
	local bestPlayer: Player? = nil
	local bestDistAlong = maxRange + 1
	local bestPoint = hitPos

	for _, other in Players:GetPlayers() do
		if other == localPlayer then
			continue
		end
		if other:GetAttribute("GameState") ~= "Parkour" then
			continue
		end
		if other:GetAttribute("CurrentWorldId") ~= currentGameState.WorldId then
			continue
		end

		local otherRoot = getCharacterRoot(other)
		if not otherRoot then
			continue
		end

		local toEnemy = otherRoot.Position - unitRay.Origin
		local proj = toEnemy:Dot(rayDir)
		if proj <= 0 or proj > maxRange then
			continue
		end

		local closestPoint = unitRay.Origin + rayDir * proj
		local perpDist = (otherRoot.Position - closestPoint).Magnitude
		if perpDist <= FREE_AIM_ASSIST_RADIUS and proj < bestDistAlong then
			bestDistAlong = proj
			bestPlayer = other
			bestPoint = otherRoot.Position
		end
	end

	if bestPlayer then
		local dirToBest = bestPoint - origin
		local finalDir = if dirToBest.Magnitude > 0.01 then dirToBest.Unit else aimDir
		return "Player", bestPlayer.UserId, finalDir, bestPoint
	end

	return nil, nil, aimDir, hitPos
end

local function notifyFireListeners(origin: Vector3, hitPos: Vector3, hitTarget: boolean)
	for _, listener in fireListeners do
		task.spawn(listener, origin, hitPos, hitTarget)
	end
end

local function tryFireWeapon(): boolean
	if not isCombatState(currentGameState.State) then
		return false
	end

	local now = os.clock()
	local minInterval = 1 / math.max(0.5, currentWeaponDef.FireRate)
	if now - lastFiredAt < minInterval then
		return false
	end

	local myRoot = getCharacterRoot(localPlayer)
	if not myRoot then
		return false
	end

	lastFiredAt = now
	local muzzleOrigin = getMuzzlePosition(myRoot)
	local maxRange = currentWeaponDef.RangeStuds
	local aimMode = currentGameState.AimMode

	local targetType: ("Player" | "Boss")? = nil
	local targetUserId: number? = nil
	local aimDir: Vector3 = myRoot.CFrame.LookVector
	local visualEndPos: Vector3 = muzzleOrigin + aimDir * math.min(maxRange, 75)

	if aimMode == "Auto" then
		local target = lockedTarget or findAutoAimTarget()
		if target and target.Part.Parent ~= nil then
			targetType = target.TargetType
			targetUserId = if target.Player then target.Player.UserId else nil
			visualEndPos = target.Part.Position
			local delta = visualEndPos - muzzleOrigin
			if delta.Magnitude > 0.01 then
				aimDir = delta.Unit
			end
		elseif currentGameState.State == "BossFight" or currentGameState.State == "BossRush" then
			-- Allow firing forward during boss phases even before a local boss model is attached
			targetType = "Boss"
			local camera = workspace.CurrentCamera
			if camera then
				aimDir = camera.CFrame.LookVector
				visualEndPos = muzzleOrigin + aimDir * 70
			end
		else
			local camera = workspace.CurrentCamera
			if camera then
				aimDir = camera.CFrame.LookVector
				visualEndPos = muzzleOrigin + aimDir * 60
			end
		end
	else
		targetType, targetUserId, aimDir, visualEndPos = resolveFreeAimShot(muzzleOrigin, maxRange)
	end

	local hitConfirmed = targetType ~= nil
	spawnBoltVfx(muzzleOrigin, visualEndPos, hitConfirmed)
	notifyFireListeners(muzzleOrigin, visualEndPos, hitConfirmed)

	if targetType ~= nil and not currentGameState.MockEnabled and requestFireRemote then
		local payload: Types.FireWeaponPayload = {
			TargetType = targetType,
			TargetUserId = targetUserId,
			AimOrigin = muzzleOrigin,
			AimDirection = aimDir,
		}
		requestFireRemote:FireServer(payload)
	end

	return true
end

local function updateVisibility()
	local combat = isCombatState(currentGameState.State)
	if mobileFireButton then
		mobileFireButton.Visible = combat and UserInputService.TouchEnabled
	end
	if mobileFireStroke then
		mobileFireStroke.Color = if currentGameState.AimMode == "Auto"
			then UIConfig.Colors.AccentCyan
			else UIConfig.Colors.AccentPurple
	end
	if freeAimCrosshair then
		freeAimCrosshair.Visible = combat
			and currentGameState.AimMode == "Free"
			and not UserInputService.TouchEnabled
	end
	if not combat then
		isTriggerHeld = false
		lockedTarget = nil
		updateLockMarker(nil)
	end
end

local function onStateSnapshot(snapshot: StateController.StateSnapshot)
	currentGameState = snapshot.GameState
	local def = WeaponsData.GetById(snapshot.Profile.EquippedWeapon)
	if def then
		currentWeaponDef = def
	end
	updateVisibility()
end

local function onRenderStepped()
	if not isCombatState(currentGameState.State) then
		return
	end

	if currentGameState.AimMode == "Auto" then
		lockedTarget = findAutoAimTarget()
		updateLockMarker(lockedTarget)
	else
		if lockedTarget ~= nil then
			lockedTarget = nil
			updateLockMarker(nil)
		end
		if freeAimCrosshair and freeAimCrosshair.Visible then
			local mousePos = UserInputService:GetMouseLocation()
			local inset = GuiService:GetGuiInset()
			freeAimCrosshair.Position = UDim2.fromOffset(mousePos.X - inset.X, mousePos.Y - inset.Y)
		end
	end

	if isTriggerHeld then
		tryFireWeapon()
	end
end

local function onInputBegan(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end

	if input.KeyCode == Enum.KeyCode.E then
		HudController.TriggerUseGadget()
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if isCombatState(currentGameState.State) then
			isTriggerHeld = true
			tryFireWeapon()
		end
	end
end

local function onInputEnded(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		isTriggerHeld = false
	end
end

local WeaponAndAimController = {
	Order = 52,
}

function WeaponAndAimController.RegisterBossTargetProvider(provider: BossTargetProvider?)
	bossTargetProvider = provider
end

function WeaponAndAimController.GetLockedTargetPart(): BasePart?
	return if lockedTarget then lockedTarget.Part else nil
end

function WeaponAndAimController.FireOnce(): boolean
	return tryFireWeapon()
end

function WeaponAndAimController.SubscribeFire(listener: WeaponFireListener): () -> ()
	nextListenerId += 1
	local id = nextListenerId
	fireListeners[id] = listener

	return function()
		fireListeners[id] = nil
	end
end

function WeaponAndAimController.Init()
	buildAimUi()
	initBoltPool()
end

function WeaponAndAimController.Start()
	requestFireRemote = Registry.WaitForEvent(Registry.RemoteNames.RequestFireWeapon, 10)
	if not requestFireRemote then
		warn("[WeaponAndAimController] Timed out waiting for RequestFireWeapon remote")
	end

	unsubscribeState = StateController.Subscribe(onStateSnapshot)
	onStateSnapshot(StateController.GetSnapshot())

	table.insert(connections, UserInputService.InputBegan:Connect(onInputBegan))
	table.insert(connections, UserInputService.InputEnded:Connect(onInputEnded))
	table.insert(
		connections,
		workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			initBoltPool()
		end)
	)

	aimLoopConnection = RunService.RenderStepped:Connect(onRenderStepped)
end

function WeaponAndAimController.Cleanup()
	isTriggerHeld = false
	lockedTarget = nil

	if aimLoopConnection then
		aimLoopConnection:Disconnect()
		aimLoopConnection = nil
	end

	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)

	if unsubscribeState then
		unsubscribeState()
		unsubscribeState = nil
	end

	if aimHudGui then
		aimHudGui:Destroy()
		aimHudGui = nil
		freeAimCrosshair = nil
		mobileFireButton = nil
		mobileFireStroke = nil
		lockOnBillboard = nil
		lockOnLabel = nil
	end

	if boltPoolFolder then
		boltPoolFolder:Destroy()
		boltPoolFolder = nil
	end
	table.clear(boltPool)
	table.clear(fireListeners)
end

return table.freeze(WeaponAndAimController)
