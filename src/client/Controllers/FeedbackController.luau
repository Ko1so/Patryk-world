--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local UIFolder = ClientRoot:WaitForChild("UI")
local VfxPool = require(UIFolder:WaitForChild("VfxPool") :: ModuleScript)

local HudController = require(script.Parent:WaitForChild("HudController") :: ModuleScript)
local MovementController = require(script.Parent:WaitForChild("MovementController") :: ModuleScript)
local PhonkAudioController =
	require(script.Parent:WaitForChild("PhonkAudioController") :: ModuleScript)
local StateController = require(script.Parent:WaitForChild("StateController") :: ModuleScript)

local localPlayer = Players.LocalPlayer
local rng = Random.new()

local BASE_FOV = 70
local MAX_SPEED_FOV = 82
local TURBO_FOV = 84
local BASS_PULSE_MAX_FOV = 2.0
local SPEED_FOV_START_STUDS = 22
local SPEED_FOV_FULL_STUDS = 50
local FOV_LERP_SPEED = 8.0
local SFX_POOL_SIZE = 8
local RENDER_STEP_NAME = "FeedbackControllerFov"

local sfxFolder: Folder? = nil
local sfxPool: { Sound } = {}
local nextSfxIndex = 1
local lastPlayedSfxKey = ""

local currentTargetFov = BASE_FOV
local activeUiScale = UIConfig.Layout.DesktopScale
local fovPulseUntil = 0

local cachedRoot: BasePart? = nil

-- Track previous profile metrics to fire Purchase / Victory / Coin feedback cleanly
local prevInitialized = false
local prevCoins = 0
local prevOwnedGearCount = 0
local prevDefeatedBossTotal = 0
local prevUnlockedWorldsCount = 0
local prevBossActive = false
local prevBossPhase = 1

local connections: { RBXScriptConnection } = {}
local viewportConnection: RBXScriptConnection? = nil
local unsubscribeState: (() -> ())? = nil
local unsubscribeToast: (() -> ())? = nil
local unsubscribeAbility: (() -> ())? = nil
local renderBound = false

local function countMapKeys(map: { [string]: any }): number
	local count = 0
	for _ in map do
		count += 1
	end
	return count
end

local function sumNumberMap(map: { [string]: number }): number
	local total = 0
	for _, value in map do
		total += value
	end
	return total
end

local function countOwnedGear(profile: Types.PlayerProfile): number
	return countMapKeys(profile.OwnedShoes)
		+ countMapKeys(profile.OwnedWeapons)
		+ #profile.OwnedPets
end

local function getPlayerWorldPosition(): Vector3
	local root = cachedRoot
	if root and root.Parent then
		return root.Position
	end
	local char = localPlayer.Character
	if char then
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			cachedRoot = hrp
			return hrp.Position
		end
	end
	return Vector3.zero
end

local function bindCharacter(character: Model)
	cachedRoot = nil

	local root = character:WaitForChild("HumanoidRootPart", 5)
	if root and root:IsA("BasePart") then
		cachedRoot = root
	end
end

local function initSfxPool()
	if sfxFolder then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "_FeedbackSfxPool"
	folder.Parent = SoundService
	sfxFolder = folder

	table.clear(sfxPool)
	for i = 1, SFX_POOL_SIZE do
		local sound = Instance.new("Sound")
		sound.Name = string.format("PooledSfx_%d", i)
		sound.Volume = 0.5
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.Parent = folder
		table.insert(sfxPool, sound)
	end
end

local function playSfxInternal(sfxKey: string)
	local def = UIConfig.Sfx[sfxKey]
	if not def then
		return
	end

	lastPlayedSfxKey = sfxKey
	localPlayer:SetAttribute("LastFeedbackSfx", sfxKey)

	if localPlayer:GetAttribute("SfxMuted") == true then
		return
	end

	-- Skip playback cleanly until Asphalt SoundId assets are assigned (avoids invalid ContentId warnings)
	if def.SoundId == "" or #sfxPool == 0 then
		return
	end

	local sound = sfxPool[nextSfxIndex]
	nextSfxIndex = (nextSfxIndex % #sfxPool) + 1

	sound:Stop()
	sound.SoundId = def.SoundId
	sound.Volume = def.Volume
	sound.PlaybackSpeed = def.PlaybackSpeed * rng:NextNumber(0.96, 1.04)
	sound:Play()
end

local function computeScale(viewportSize: Vector2, isTouch: boolean): number
	local w = viewportSize.X
	local h = viewportSize.Y
	if w <= 0 or h <= 0 then
		return UIConfig.Layout.DesktopScale
	end

	-- Compact phones (landscape/portrait)
	if w < 720 or h < 410 then
		return 0.72
	end
	-- Standard phones
	if w < UIConfig.Layout.MobileBreakpointWidth or h < 520 then
		return 0.82
	end
	-- Tablets & medium touch screens
	if w < 1150 or (isTouch and w < 1280) then
		return 0.90
	end
	return UIConfig.Layout.DesktopScale
end

local function applyResponsiveScale()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end

	local isTouch = UserInputService.TouchEnabled
	local newScale = computeScale(camera.ViewportSize, isTouch)
	activeUiScale = newScale

	HudController.SetResponsiveScale(newScale, camera.ViewportSize, isTouch)
	localPlayer:SetAttribute("FeedbackUiScale", newScale)
end

local function bindCameraViewport()
	if viewportConnection then
		viewportConnection:Disconnect()
		viewportConnection = nil
	end

	local camera = workspace.CurrentCamera
	if camera then
		viewportConnection =
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(applyResponsiveScale)
		applyResponsiveScale()
	end
end

-- Unified Camera.FieldOfView target: blends Sprint speed, FlowMomentum, Turbo/AirDash & subtle Phonk Bass pulse
local function computeTargetFov(): number
	local now = os.clock()
	local isTurbo = localPlayer:GetAttribute("TurboActive") == true
	local isPulse = now < fovPulseUntil

	local rawFlow = localPlayer:GetAttribute("FlowMomentum")
	local flow = if typeof(rawFlow) == "number" then math.clamp(rawFlow, 0, 1) else 0

	local horizSpeed = 0
	if cachedRoot and cachedRoot.Parent then
		local vel = cachedRoot.AssemblyLinearVelocity
		horizSpeed = math.sqrt(vel.X * vel.X + vel.Z * vel.Z)
	end

	local speedRatio = math.clamp(
		(horizSpeed - SPEED_FOV_START_STUDS) / (SPEED_FOV_FULL_STUDS - SPEED_FOV_START_STUDS),
		0,
		1
	)

	local target = BASE_FOV + math.max(speedRatio, flow * 0.75) * (MAX_SPEED_FOV - BASE_FOV)
	if isTurbo or isPulse then
		target = math.max(target, TURBO_FOV)
	end

	-- Subtle beat-synced phonk bass FOV thump when actively sprinting in Flow / Turbo
	if (isTurbo or flow > 0.25) and horizSpeed > 14 and not PhonkAudioController.IsMusicMuted() then
		local bassPulse = PhonkAudioController.GetBassPulse()
		local strength = if isTurbo then BASS_PULSE_MAX_FOV else BASS_PULSE_MAX_FOV * flow
		target += bassPulse * strength
	end

	return math.clamp(target, BASE_FOV, TURBO_FOV + BASS_PULSE_MAX_FOV)
end

local function onRenderStepFov(dt: number)
	-- ParkourEngine.CameraEngine owns FieldOfView whenever the World track exists (M12-13)
	if workspace:FindFirstChild("World") ~= nil then
		return
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end

	local target = computeTargetFov()
	currentTargetFov = target

	local alpha = math.clamp(dt * FOV_LERP_SPEED, 0, 1)
	camera.FieldOfView += (target - camera.FieldOfView) * alpha
end

local function onStateSnapshot(snapshot: StateController.StateSnapshot)
	local profile = snapshot.Profile
	local ownedCount = countOwnedGear(profile)
	local bossKills = sumNumberMap(profile.DefeatedBosses)
	local unlockedCount = countMapKeys(profile.UnlockedWorlds)

	if not prevInitialized then
		prevInitialized = true
		prevCoins = profile.Coins
		prevOwnedGearCount = ownedCount
		prevDefeatedBossTotal = bossKills
		prevUnlockedWorldsCount = unlockedCount
		return
	end

	local pos = getPlayerWorldPosition()

	if ownedCount > prevOwnedGearCount then
		VfxPool.Play("Purchase", pos + Vector3.new(0, 1.5, 0))
		playSfxInternal("ShopBuy")
	elseif bossKills > prevDefeatedBossTotal or unlockedCount > prevUnlockedWorldsCount then
		VfxPool.Play("Victory", pos + Vector3.new(0, 2.2, 0))
		playSfxInternal("BossDefeat")
	elseif profile.Coins > prevCoins then
		playSfxInternal("CoinPickup")
	end

	prevCoins = profile.Coins
	prevOwnedGearCount = ownedCount
	prevDefeatedBossTotal = bossKills
	prevUnlockedWorldsCount = unlockedCount
end

local function onToast(payload: Types.ToastPayload)
	if payload.Kind == "Reward" then
		playSfxInternal("ToastReward")
	elseif payload.Kind == "Unlock" then
		playSfxInternal("ToastUnlock")
	elseif payload.Kind == "Error" then
		playSfxInternal("ToastError")
	else
		playSfxInternal("ToastInfo")
	end
end

local function onDisruption(raw: unknown)
	if typeof(raw) ~= "table" then
		return
	end

	local data = raw :: { [string]: unknown }
	local kind = data.Kind
	local pos = getPlayerWorldPosition()

	if kind == "BananaSlip" then
		VfxPool.Play("Slip", pos + Vector3.new(0, -1.6, 0))
	else
		VfxPool.Play("Disruption", pos + Vector3.new(0, 0.5, 0))
	end
	playSfxInternal("Disruption")
end

local function onBossStateSync(raw: unknown)
	if typeof(raw) ~= "table" then
		return
	end

	local data = raw :: { [string]: unknown }
	local active = data.Active == true
	local phase = if typeof(data.Phase) == "number" then data.Phase else 1
	local hp = if typeof(data.Hp) == "number" then data.Hp else 0
	local pos = getPlayerWorldPosition()

	if active and not prevBossActive then
		VfxPool.Play("BossAttack", pos + Vector3.new(0, 2, -10))
		playSfxInternal("BossWarning")
	elseif active and phase > prevBossPhase then
		VfxPool.Play("BossAttack", pos + Vector3.new(0, 2.5, -10))
		playSfxInternal("BossWarning")
	elseif not active and prevBossActive and hp <= 0 then
		VfxPool.Play("Victory", pos + Vector3.new(0, 2.5, 0))
		playSfxInternal("BossDefeat")
	end

	prevBossActive = active
	prevBossPhase = phase
end

local FeedbackController = {
	Order = 65,
}

function FeedbackController.PlaySfx(sfxKey: string)
	playSfxInternal(sfxKey)
end

function FeedbackController.PlayEffect(kind: VfxPool.VfxKind, worldPos: Vector3?, sfxKey: string?)
	VfxPool.Play(kind, worldPos or getPlayerWorldPosition())
	if sfxKey then
		playSfxInternal(sfxKey)
	end
end

function FeedbackController.TriggerTurboFovPulse(durationSeconds: number)
	if durationSeconds <= 0 or durationSeconds ~= durationSeconds then
		return
	end
	fovPulseUntil = math.max(fovPulseUntil, os.clock() + durationSeconds)
end

function FeedbackController.GetCurrentTargetFov(): number
	return currentTargetFov
end

function FeedbackController.GetActiveUiScale(): number
	return activeUiScale
end

function FeedbackController.GetLastPlayedSfx(): string
	return lastPlayedSfxKey
end

function FeedbackController.ComputeResponsiveScale(viewportSize: Vector2, isTouch: boolean): number
	return computeScale(viewportSize, isTouch)
end

function FeedbackController.Init()
	VfxPool.Init()
	initSfxPool()
end

function FeedbackController.Start()
	if localPlayer.Character then
		task.spawn(bindCharacter, localPlayer.Character)
	end
	table.insert(connections, localPlayer.CharacterAdded:Connect(bindCharacter))

	-- Turbo attribute bursts & FOV cue
	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("TurboActive"):Connect(function()
			if localPlayer:GetAttribute("TurboActive") == true then
				VfxPool.Play("Boost", getPlayerWorldPosition())
				playSfxInternal("GadgetUse")
			end
		end)
	)

	-- Shoe ability feedback (DoubleJump / AirDash)
	unsubscribeAbility = MovementController.SubscribeAbilityUsed(
		function(kind: "DoubleJump" | "AirDash")
			VfxPool.Play("Boost", getPlayerWorldPosition())
			if kind == "AirDash" then
				FeedbackController.TriggerTurboFovPulse(0.45)
				playSfxInternal("GadgetUse")
			else
				playSfxInternal("ButtonClick")
			end
		end
	)

	unsubscribeState = StateController.Subscribe(onStateSnapshot)
	unsubscribeToast = StateController.SubscribeToast(onToast)
	onStateSnapshot(StateController.GetSnapshot())

	-- Bind camera viewport scaling & post-camera FOV stretch
	table.insert(
		connections,
		workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCameraViewport)
	)
	bindCameraViewport()

	if not renderBound then
		renderBound = true
		RunService:BindToRenderStep(
			RENDER_STEP_NAME,
			Enum.RenderPriority.Camera.Value + 5,
			onRenderStepFov
		)
	end

	-- Network feedback listeners
	task.spawn(function()
		local disruptRemote = Registry.WaitForEvent(Registry.RemoteNames.ApplyDisruption, 10)
		if disruptRemote then
			table.insert(connections, disruptRemote.OnClientEvent:Connect(onDisruption))
		end

		local bossSyncRemote = Registry.WaitForEvent(Registry.RemoteNames.BossStateSync, 10)
		if bossSyncRemote then
			table.insert(connections, bossSyncRemote.OnClientEvent:Connect(onBossStateSync))
		end
	end)
end

function FeedbackController.Cleanup()
	if renderBound then
		renderBound = false
		RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
	end

	if viewportConnection then
		viewportConnection:Disconnect()
		viewportConnection = nil
	end

	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)

	if unsubscribeState then
		unsubscribeState()
		unsubscribeState = nil
	end
	if unsubscribeToast then
		unsubscribeToast()
		unsubscribeToast = nil
	end
	if unsubscribeAbility then
		unsubscribeAbility()
		unsubscribeAbility = nil
	end

	VfxPool.Destroy()
	if sfxFolder then
		sfxFolder:Destroy()
		sfxFolder = nil
	end
	table.clear(sfxPool)
end

return table.freeze(FeedbackController)
