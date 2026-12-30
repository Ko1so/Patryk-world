--!strict
-- Lane B (HYPPY Client): SkyBiomeController (Order = 57)
-- Jump-Into-Space vertical rocket ascent, live dynamic Lighting/Atmosphere biome crossfading
-- across all 8 Sky & Space Biomes (Sunny Meadow -> The Multiverse), and Jump Power training VFX!
-- Zero per-frame allocations in RenderStepped; cleans up cleanly via Janitor.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DanceConfig = require(ConfigFolder:WaitForChild("DanceConfig") :: ModuleScript)
local SkyBiomeConfig = require(ConfigFolder:WaitForChild("SkyBiomeConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local CameraEngine = require(
	script.Parent.Parent:WaitForChild("ParkourEngine"):WaitForChild("CameraEngine") :: ModuleScript
)
local EggGambleController =
	require(script.Parent:WaitForChild("EggGambleController") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type SkyBiomeDef = PupupomppuTypes.SkyBiomeDef
type SkyLaunchApprovedPayload = PupupomppuTypes.SkyLaunchApprovedPayload

export type ActiveLaunchTelemetry = {
	IsLaunching: boolean,
	IsAtApex: boolean,
	CurrentAltitude: number,
	TargetApexY: number,
	ProgressAlpha: number,
	TimingLabel: string,
	TimingMultiplier: number,
	Biome: SkyBiomeDef,
	Stage: number,
	NextBiome: SkyBiomeDef?,
	RewardRarity: EggRarity?,
	LuckyUpgrade: boolean,
	NewBiomeFlashName: string?,
	NewBiomeFlashColor: Color3?,
	NewBiomeFlashUntil: number,
}

type ActiveLaunch = {
	LaunchId: number,
	StartPos: Vector3,
	ColumnCenter: Vector3,
	TargetApexY: number,
	Duration: number,
	StartedAt: number,
	ApexHoldEndsAt: number?,
	ClaimSent: boolean,
	TimingLabel: string,
	TimingMultiplier: number,
	RewardRarity: EggRarity,
	LuckyUpgrade: boolean,
	LastBiomeId: string,
}

-- Safety margin past the egg gamble before the claim is sent no matter what
local APEX_CLAIM_GRACE_SECONDS = 0.3
local LIGHTING_LERP_RATE = 4.5

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()
local charJanitor = Janitor.new()

local cachedRoot: BasePart? = nil
local cachedHum: Humanoid? = nil
local rocketTrail: Trail? = nil
local rocketSparks: ParticleEmitter? = nil

-- Plot-front Dance-Training Pad state & AnimationConstraint/Motor6D Transform cache (2026 AJU + R15/R6 compatible!)
local isDanceTraining = false
local dancePadCFrame: CFrame? = nil
local danceBeat = 0
local lastDanceWholeBeat = -1
local activeDanceId = DanceConfig.DefaultId
local danceRingToggle = false
local danceMusicSound: Sound? = nil
local danceJoints: { [string]: Motor6D | AnimationConstraint } = {}

-- M11-10: Super Saiyan Blue 2x Dance Overdrive state (replicated across all dancing players!)
local DANCE_OVERDRIVE_SPEED_MULT = 1.85
local localOverdriveUntil = 0
local localOverdriveCombo = 0
local overdriveExpiryByUserId: { [number]: number } = {}
local activeSsbCharacters: { [number]: Model } = {}

local activeLaunch: ActiveLaunch? = nil
local claimApexRemote: RemoteEvent? = nil

local newBiomeFlashName: string? = nil
local newBiomeFlashColor: Color3? = nil
local newBiomeFlashUntil = 0

-- Cached lighting & dynamic 3D Space Biome Backdrop (zero FindFirstChild spam in RenderStepped)
local cachedAtmosphere: Atmosphere? = nil
local cachedColorCorrection: ColorCorrectionEffect? = nil
local cachedBloom: BloomEffect? = nil
local cachedSky: Sky? = nil

local backdropRingA: Part? = nil
local backdropRingB: Part? = nil
local backdropParticles: ParticleEmitter? = nil
local backdropAnchor: Part? = nil
local lastShockwaveAt = 0
local ascentClock = 0
local initialized = false

local function smoothExp(cur: number, target: number, rate: number, dt: number): number
	local alpha = 1 - math.exp(-rate * math.min(dt, 0.1))
	return cur + (target - cur) * alpha
end

local function refreshLightingRefs()
	cachedAtmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	cachedColorCorrection = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	cachedBloom = Lighting:FindFirstChildOfClass("BloomEffect")
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if not sky then
		sky = Instance.new("Sky")
		sky.Name = "PupuDynamicSky"
		sky.CelestialBodiesShown = true
		sky.StarCount = 1500
		sky.Parent = Lighting
	end
	cachedSky = sky
end

local function ensureSpaceBackdrop()
	if backdropAnchor and backdropAnchor.Parent then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "ClientSpaceBiomeBackdrop"
	folder.Parent = Workspace
	globalJanitor:Add(folder)

	local anchor = Instance.new("Part")
	anchor.Name = "BiomeParticleEmitterAnchor"
	anchor.Size = Vector3.new(2, 2, 2)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Parent = folder
	backdropAnchor = anchor

	-- High-speed vertical biome streaks whipping past the ascending player!
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "BiomeRushParticles"
	pe.Color = ColorSequence.new(Color3.fromRGB(160, 235, 255), Color3.fromRGB(255, 255, 255))
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.4),
		NumberSequenceKeypoint.new(0.5, 2.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Lifetime = NumberRange.new(0.45, 0.85)
	pe.Rate = 95
	pe.Speed = NumberRange.new(95, 165)
	pe.EmissionDirection = Enum.NormalId.Bottom
	pe.SpreadAngle = Vector2.new(22, 22)
	pe.Shape = Enum.ParticleEmitterShape.Cylinder
	pe.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	pe.LightEmission = 1
	pe.Enabled = false
	pe.Parent = anchor
	backdropParticles = pe

	-- Huge translucent Biome Aura Rings surrounding the ascending player to showcase the active Biome!
	local ringA = Instance.new("Part")
	ringA.Name = "BiomeAuraDomeOuter"
	ringA.Shape = Enum.PartType.Cylinder
	ringA.Size = Vector3.new(240, 260, 260)
	ringA.Color = Color3.fromRGB(75, 225, 255)
	ringA.Material = Enum.Material.ForceField
	ringA.Transparency = 1
	ringA.Anchored = true
	ringA.CanCollide = false
	ringA.CanQuery = false
	ringA.CanTouch = false
	ringA.CastShadow = false
	ringA.Parent = folder
	backdropRingA = ringA

	local ringB = Instance.new("Part")
	ringB.Name = "BiomeAuraHalo"
	ringB.Shape = Enum.PartType.Cylinder
	ringB.Size = Vector3.new(12, 130, 130)
	ringB.Color = Color3.fromRGB(255, 215, 80)
	ringB.Material = Enum.Material.Neon
	ringB.Transparency = 1
	ringB.Anchored = true
	ringB.CanCollide = false
	ringB.CanQuery = false
	ringB.CanTouch = false
	ringB.CastShadow = false
	ringB.Parent = folder
	backdropRingB = ringB
end

local function spawnSonicRing(
	pos: Vector3,
	color: Color3,
	startDiam: number,
	endDiam: number,
	dur: number
)
	local ring = Instance.new("Part")
	ring.Name = "SpaceSonicRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.6, startDiam, startDiam)
	ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = color
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.15
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Parent = Workspace

	local tw = TweenService:Create(
		ring,
		TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.25, endDiam, endDiam), Transparency = 1 }
	)
	tw:Play()
	tw.Completed:Once(function()
		ring:Destroy()
	end)
end

local function spawnTakeoffExplosion(pos: Vector3, timingLabel: string)
	local accent = if timingLabel == "PERFECT!"
		then Color3.fromRGB(80, 255, 130)
		else Color3.fromRGB(255, 210, 60)
	spawnSonicRing(pos + Vector3.new(0, 1, 0), accent, 6, 46, 0.52)
	spawnSonicRing(pos + Vector3.new(0, 4, 0), Color3.fromRGB(75, 230, 255), 4, 34, 0.42)
	CameraEngine.TriggerShake(if timingLabel == "PERFECT!" then 1.2 else 0.75, 0.36)
end

local function getEquippedDanceDef(): DanceConfig.DanceDef
	local attr = localPlayer:GetAttribute("EquippedDance")
	if typeof(attr) == "string" then
		local found = DanceConfig.GetById(attr)
		if found then
			return found
		end
	end
	return DanceConfig.GetById(DanceConfig.DefaultId) :: DanceConfig.DanceDef
end

local function stopDanceMusic()
	if danceMusicSound and danceMusicSound.IsPlaying then
		danceMusicSound:Stop()
	end
end

local function syncDanceMusic(danceDef: DanceConfig.DanceDef)
	if not isDanceTraining or localPlayer:GetAttribute("MusicMuted") == true then
		stopDanceMusic()
		return
	end
	local assetId = danceDef.MusicAssetId
	if typeof(assetId) ~= "string" or #assetId == 0 then
		stopDanceMusic()
		return
	end
	if not danceMusicSound or not danceMusicSound.Parent then
		local snd = Instance.new("Sound")
		snd.Name = "PupuDancePadMusic"
		snd.Looped = true
		snd.Volume = 0.42
		-- Follows the music slider, not the sound effect one
		snd:SetAttribute("IsMusic", true)
		snd.Parent = SoundService
		danceMusicSound = snd
		globalJanitor:Add(snd)
	end
	local snd = danceMusicSound :: Sound
	if snd.SoundId ~= assetId then
		snd:Stop()
		snd.SoundId = assetId
	end
	if not snd.IsPlaying then
		snd:Play()
	end
end

local function resetJointsToRest()
	for _, joint in danceJoints do
		if joint.Parent then
			joint.Transform = CFrame.identity
		end
	end
end

local function restoreDanceMotors()
	resetJointsToRest()
	table.clear(danceJoints)
end

local function captureDanceMotors(character: Model)
	restoreDanceMotors()
	for _, desc in character:GetDescendants() do
		if desc:IsA("Motor6D") or desc:IsA("AnimationConstraint") then
			local n = desc.Name
			if
				n == "Root"
				or n == "RootJoint"
				or n == "Waist"
				or n == "Neck"
				or n == "LeftHip"
				or n == "RightHip"
				or n == "LeftKnee"
				or n == "RightKnee"
				or n == "LeftAnkle"
				or n == "RightAnkle"
				or n == "LeftShoulder"
				or n == "RightShoulder"
				or n == "LeftElbow"
				or n == "RightElbow"
				or n == "LeftWrist"
				or n == "RightWrist"
				or n == "Left Hip"
				or n == "Right Hip"
				or n == "Left Shoulder"
				or n == "Right Shoulder"
			then
				danceJoints[n] = desc
			end
		end
	end
end

local function isLocalOverdriveActive(): boolean
	return os.clock() < localOverdriveUntil
end

local function setCharacterSuperSaiyanAura(character: Model, enabled: boolean)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end

	local flames = root:FindFirstChild("PupuSSBFlames")
	local sparks = root:FindFirstChild("PupuSSBSparks")
	local light = root:FindFirstChild("PupuSSBLight")
	local lowAtt = root:FindFirstChild("PupuSSBLowAtt")
	local motes = if lowAtt then lowAtt:FindFirstChild("PupuSSBMotes") else nil
	local hl = character:FindFirstChild("PupuSSBHighlight")

	if enabled then
		if not flames or not flames:IsA("ParticleEmitter") then
			local pe = Instance.new("ParticleEmitter")
			pe.Name = "PupuSSBFlames"
			pe.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(220, 252, 255)),
				ColorSequenceKeypoint.new(0.32, Color3.fromRGB(28, 226, 255)),
				ColorSequenceKeypoint.new(0.72, Color3.fromRGB(16, 118, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(12, 54, 220)),
			})
			pe.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.5),
				NumberSequenceKeypoint.new(0.3, 2.9),
				NumberSequenceKeypoint.new(0.8, 1.9),
				NumberSequenceKeypoint.new(1, 0),
			})
			pe.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.12),
				NumberSequenceKeypoint.new(0.7, 0.35),
				NumberSequenceKeypoint.new(1, 1),
			})
			pe.Lifetime = NumberRange.new(0.32, 0.58)
			pe.Rate = 115
			pe.Speed = NumberRange.new(13, 26)
			pe.EmissionDirection = Enum.NormalId.Top
			pe.SpreadAngle = Vector2.new(34, 34)
			pe.Acceleration = Vector3.new(0, 26, 0)
			pe.LightEmission = 1
			pe.Parent = root
			flames = pe
		end
		(flames :: ParticleEmitter).Enabled = true

		if not sparks or not sparks:IsA("ParticleEmitter") then
			local sp = Instance.new("ParticleEmitter")
			sp.Name = "PupuSSBSparks"
			sp.Color =
				ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(54, 228, 255))
			sp.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.55),
				NumberSequenceKeypoint.new(0.4, 0.9),
				NumberSequenceKeypoint.new(1, 0),
			})
			sp.Lifetime = NumberRange.new(0.18, 0.36)
			sp.Rate = 80
			sp.Speed = NumberRange.new(16, 36)
			sp.SpreadAngle = Vector2.new(180, 180)
			sp.Drag = 3
			sp.LightEmission = 1
			sp.Parent = root
			sparks = sp
		end
		(sparks :: ParticleEmitter).Enabled = true

		if not lowAtt or not lowAtt:IsA("Attachment") then
			local att = Instance.new("Attachment")
			att.Name = "PupuSSBLowAtt"
			att.Position = Vector3.new(0, -2.5, 0)
			att.Parent = root
			lowAtt = att
		end
		if not motes or not motes:IsA("ParticleEmitter") then
			local mt = Instance.new("ParticleEmitter")
			mt.Name = "PupuSSBMotes"
			mt.Color =
				ColorSequence.new(Color3.fromRGB(92, 240, 255), Color3.fromRGB(255, 255, 255))
			mt.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.45),
				NumberSequenceKeypoint.new(0.5, 0.28),
				NumberSequenceKeypoint.new(1, 0),
			})
			mt.Lifetime = NumberRange.new(0.55, 1.05)
			mt.Rate = 42
			mt.Speed = NumberRange.new(8, 18)
			mt.EmissionDirection = Enum.NormalId.Top
			mt.SpreadAngle = Vector2.new(58, 58)
			mt.Acceleration = Vector3.new(0, 14, 0)
			mt.LightEmission = 0.95
			mt.Parent = lowAtt
			motes = mt
		end
		(motes :: ParticleEmitter).Enabled = true

		if not light or not light:IsA("PointLight") then
			local pl = Instance.new("PointLight")
			pl.Name = "PupuSSBLight"
			pl.Color = Color3.fromRGB(48, 224, 255)
			pl.Brightness = 4.8
			pl.Range = 30
			pl.Shadows = false
			pl.Parent = root
			light = pl
		end
		(light :: PointLight).Enabled = true

		if not hl or not hl:IsA("Highlight") then
			local h = Instance.new("Highlight")
			h.Name = "PupuSSBHighlight"
			h.FillColor = Color3.fromRGB(36, 206, 255)
			h.FillTransparency = 0.72
			h.OutlineColor = Color3.fromRGB(150, 248, 255)
			h.OutlineTransparency = 0.04
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			h.Parent = character
			hl = h
		end
		(hl :: Highlight).Enabled = true
	else
		if flames and flames:IsA("ParticleEmitter") then
			flames.Enabled = false
		end
		if sparks and sparks:IsA("ParticleEmitter") then
			sparks.Enabled = false
		end
		if motes and motes:IsA("ParticleEmitter") then
			motes.Enabled = false
		end
		if light and light:IsA("PointLight") then
			light.Enabled = false
		end
		if hl and hl:IsA("Highlight") then
			hl.Enabled = false
		end
	end
end

local function spawnSuperSaiyanActivationBurst(pos: Vector3, combo: number, isLocal: boolean)
	-- Twin explosive electric-cyan + white shockwave rings!
	spawnSonicRing(pos + Vector3.new(0, -1.8, 0), Color3.fromRGB(32, 228, 255), 4, 34, 0.44)
	spawnSonicRing(pos + Vector3.new(0, 1.2, 0), Color3.fromRGB(255, 255, 255), 3, 24, 0.34)
	if isLocal then
		CameraEngine.TriggerShake(0.95, 0.30)
	end

	-- Rising 3D "SUPER SAIYAN 2x!" world banner above the character
	local anchor = Instance.new("Part")
	anchor.Name = "SSBPopBanner"
	anchor.Size = Vector3.new(0.5, 0.5, 0.5)
	anchor.CFrame = CFrame.new(pos + Vector3.new(0, 4.6, 0))
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Parent = Workspace

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(10.5, 2.8)
	bb.AlwaysOnTop = true
	bb.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.Text = if combo > 1
		then string.format("SUPER SAIYAN 2x! (COMBO x%d)", combo)
		else "SUPER SAIYAN 2x BOOST!"
	lbl.TextColor3 = Color3.fromRGB(80, 242, 255)
	lbl.TextStrokeColor3 = Color3.fromRGB(10, 24, 64)
	lbl.TextStrokeTransparency = 0
	lbl.TextScaled = true
	lbl.Parent = bb

	local tw = TweenService:Create(
		anchor,
		TweenInfo.new(0.95, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ CFrame = anchor.CFrame + Vector3.new(0, 5.2, 0) }
	)
	tw:Play()
	tw.Completed:Once(function()
		anchor:Destroy()
	end)
end

local function stepOverdriveAuras(dt: number)
	local now = os.clock()
	for userId, expAt in overdriveExpiryByUserId do
		if now >= expAt then
			overdriveExpiryByUserId[userId] = nil
			local ch = activeSsbCharacters[userId]
			if ch and ch.Parent then
				setCharacterSuperSaiyanAura(ch, false)
			end
			activeSsbCharacters[userId] = nil
		end
	end
	-- Smoothly kick dance music PlaybackSpeed up to 1.14x during Super Saiyan Blue Overdrive!
	if danceMusicSound and danceMusicSound.Parent and danceMusicSound.IsPlaying then
		local targetPitch = if isLocalOverdriveActive() then 1.14 else 1.0
		danceMusicSound.PlaybackSpeed =
			smoothExp(danceMusicSound.PlaybackSpeed, targetPitch, 7.5, dt)
	end
end

local function spawnDanceBeatRing(pos: Vector3)
	local danceDef = getEquippedDanceDef()
	danceRingToggle = not danceRingToggle
	local overdrive = isLocalOverdriveActive()
	local ringColor = if overdrive
		then (if danceRingToggle
			then Color3.fromRGB(48, 236, 255)
			else Color3.fromRGB(220, 252, 255))
		else (if danceRingToggle then danceDef.RingColorA else danceDef.RingColorB)

	local ring = Instance.new("Part")
	ring.Name = "DanceBeatRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.25, 4.0, 4.0)
	ring.CFrame = CFrame.new(pos + Vector3.new(0, -2.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = ringColor
	ring.Material = Enum.Material.Neon
	ring.Transparency = if overdrive then 0.08 else 0.22
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Parent = Workspace

	local endSize = if overdrive then 21.0 else 13.5
	local tw = TweenService:Create(
		ring,
		TweenInfo.new(
			if overdrive then 0.34 else 0.42,
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.Out
		),
		{ Size = Vector3.new(0.15, endSize, endSize), Transparency = 1 }
	)
	tw:Play()
	tw.Completed:Once(function()
		ring:Destroy()
	end)
end

local function setDanceMotor(name: string, offset: CFrame)
	local joint = danceJoints[name]
	if joint and joint.Parent then
		joint.Transform = offset
	end
end

local function applyPadRootTransform(
	root: BasePart,
	offsetPos: Vector3,
	yawRad: number,
	pitchRad: number?,
	rollRad: number?
)
	if dancePadCFrame then
		root.CFrame = dancePadCFrame
			* CFrame.new(offsetPos)
			* CFrame.Angles(pitchRad or 0, yawRad, rollRad or 0)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
end

local function stepBunnyBounce(root: BasePart, beatCount: number)
	local phase = beatCount * math.pi
	local beat = math.sin(phase)
	local doubleBeat = math.abs(math.sin(phase))
	local oppBeat = math.sin(phase + math.pi)

	applyPadRootTransform(
		root,
		Vector3.new(beat * 0.55, doubleBeat * 0.55, 0),
		math.sin(phase * 0.5) * math.rad(14)
	)

	local leftLift = math.max(0, beat)
	local rightLift = math.max(0, oppBeat)

	setDanceMotor(
		"Root",
		CFrame.new(0, doubleBeat * 0.32, 0) * CFrame.Angles(0, 0, beat * math.rad(8))
	)
	setDanceMotor(
		"RootJoint",
		CFrame.new(0, 0, doubleBeat * 0.3) * CFrame.Angles(0, beat * math.rad(8), 0)
	)
	setDanceMotor(
		"Waist",
		CFrame.Angles(
			math.rad(-8) + doubleBeat * math.rad(10),
			beat * math.rad(14),
			-beat * math.rad(10)
		)
	)
	setDanceMotor(
		"Neck",
		CFrame.Angles(doubleBeat * math.rad(12), -beat * math.rad(10), beat * math.rad(8))
	)
	setDanceMotor(
		"LeftHip",
		CFrame.Angles(
			leftLift * math.rad(68) - rightLift * math.rad(18),
			0,
			math.rad(-8) * leftLift
		)
	)
	setDanceMotor(
		"RightHip",
		CFrame.Angles(
			rightLift * math.rad(68) - leftLift * math.rad(18),
			0,
			math.rad(8) * rightLift
		)
	)
	setDanceMotor("LeftKnee", CFrame.Angles(-leftLift * math.rad(82), 0, 0))
	setDanceMotor("RightKnee", CFrame.Angles(-rightLift * math.rad(82), 0, 0))
	setDanceMotor(
		"LeftShoulder",
		CFrame.Angles(
			math.rad(35) + rightLift * math.rad(65),
			0,
			math.rad(-18) - doubleBeat * math.rad(16)
		)
	)
	setDanceMotor(
		"RightShoulder",
		CFrame.Angles(
			math.rad(35) + leftLift * math.rad(65),
			0,
			math.rad(18) + doubleBeat * math.rad(16)
		)
	)
	setDanceMotor("LeftElbow", CFrame.Angles(math.rad(32) + rightLift * math.rad(28), 0, 0))
	setDanceMotor("RightElbow", CFrame.Angles(math.rad(32) + leftLift * math.rad(28), 0, 0))

	-- R6 fallback
	setDanceMotor("Left Hip", CFrame.Angles(0, 0, -leftLift * math.rad(55)))
	setDanceMotor("Right Hip", CFrame.Angles(0, 0, rightLift * math.rad(55)))
	setDanceMotor("Left Shoulder", CFrame.Angles(0, 0, math.rad(-40) - rightLift * math.rad(45)))
	setDanceMotor("Right Shoulder", CFrame.Angles(0, 0, math.rad(40) + leftLift * math.rad(45)))
end

-- Iconic 4-phase 16-beat JoJo Part 5 "Torture Dance" (Golden Wind Groove) choreography!
local function stepGoldenWindDance(root: BasePart, beatCount: number)
	local loopBeat = beatCount % 16
	local phase = beatCount * math.pi
	local s = math.sin(phase)
	local c = math.cos(phase)
	local pulse = math.abs(math.sin(phase))

	if loopBeat < 4 then
		-- Phase 1 (Beats 0..4): Signature Side-Step Lean & Double Arm Wave
		local side = math.sin(loopBeat * math.pi * 0.5)
		local dip = -0.35 + pulse * 0.42
		applyPadRootTransform(
			root,
			Vector3.new(side * 1.15, math.max(0, dip + 0.25), 0),
			side * math.rad(22)
		)

		setDanceMotor(
			"Root",
			CFrame.new(0, dip * 0.45, 0)
				* CFrame.Angles(math.rad(8), side * math.rad(16), -side * math.rad(10))
		)
		setDanceMotor(
			"Waist",
			CFrame.Angles(
				math.rad(12) + pulse * math.rad(6),
				-side * math.rad(22),
				side * math.rad(22)
			)
		)
		setDanceMotor(
			"Neck",
			CFrame.Angles(math.rad(-10), side * math.rad(16), -side * math.rad(18))
		)
		-- Dramatic asymmetric JoJo wave arms
		setDanceMotor(
			"LeftShoulder",
			CFrame.Angles(
				math.rad(78) + s * math.rad(24),
				math.rad(18),
				math.rad(-32) - side * math.rad(24)
			)
		)
		setDanceMotor("LeftElbow", CFrame.Angles(math.rad(72) + pulse * math.rad(18), 0, 0))
		setDanceMotor(
			"RightShoulder",
			CFrame.Angles(
				math.rad(18) - s * math.rad(36),
				math.rad(-14),
				math.rad(46) - side * math.rad(20)
			)
		)
		setDanceMotor("RightElbow", CFrame.Angles(math.rad(42) + pulse * math.rad(26), 0, 0))

		local lPop = math.max(0, side)
		local rPop = math.max(0, -side)
		setDanceMotor(
			"LeftHip",
			CFrame.Angles(math.rad(24) + lPop * math.rad(34), 0, math.rad(-16))
		)
		setDanceMotor(
			"RightHip",
			CFrame.Angles(math.rad(24) + rPop * math.rad(34), 0, math.rad(16))
		)
		setDanceMotor("LeftKnee", CFrame.Angles(math.rad(-34) - lPop * math.rad(44), 0, 0))
		setDanceMotor("RightKnee", CFrame.Angles(math.rad(-34) - rPop * math.rad(44), 0, 0))

		setDanceMotor("Left Hip", CFrame.Angles(0, 0, -lPop * math.rad(46)))
		setDanceMotor("Right Hip", CFrame.Angles(0, 0, rPop * math.rad(46)))
		setDanceMotor("Left Shoulder", CFrame.Angles(0, 0, math.rad(-95) - s * math.rad(25)))
		setDanceMotor("Right Shoulder", CFrame.Angles(0, 0, math.rad(55) - s * math.rad(30)))
	elseif loopBeat < 8 then
		-- Phase 2 (Beats 4..8): Diagonal "Vocal Percussion" Arm Points + Alternating Knee Pops!
		local snap = if math.floor(loopBeat) % 2 == 0 then 1 else -1
		local bounce = math.sin((loopBeat % 1) * math.pi)
		applyPadRootTransform(root, Vector3.new(snap * 0.7, bounce * 0.35, 0), snap * math.rad(26))

		setDanceMotor(
			"Root",
			CFrame.new(0, bounce * 0.25, 0)
				* CFrame.Angles(0, snap * math.rad(14), -snap * math.rad(12))
		)
		setDanceMotor(
			"Waist",
			CFrame.Angles(
				math.rad(-10) + bounce * math.rad(14),
				snap * math.rad(28),
				-snap * math.rad(18)
			)
		)
		setDanceMotor("Neck", CFrame.Angles(math.rad(8), -snap * math.rad(22), snap * math.rad(16)))

		-- High diagonal arm punch vs low opposite slice!
		if snap > 0 then
			setDanceMotor("RightShoulder", CFrame.Angles(math.rad(126), 0, math.rad(38)))
			setDanceMotor("RightElbow", CFrame.Angles(math.rad(18), 0, 0))
			setDanceMotor("LeftShoulder", CFrame.Angles(math.rad(-38), 0, math.rad(-32)))
			setDanceMotor("LeftElbow", CFrame.Angles(math.rad(34), 0, 0))
			setDanceMotor("LeftHip", CFrame.Angles(math.rad(72) * bounce, 0, math.rad(-14)))
			setDanceMotor("LeftKnee", CFrame.Angles(math.rad(-84) * bounce, 0, 0))
			setDanceMotor("RightHip", CFrame.Angles(math.rad(-14), 0, math.rad(8)))
			setDanceMotor("RightKnee", CFrame.Angles(math.rad(-16), 0, 0))
		else
			setDanceMotor("LeftShoulder", CFrame.Angles(math.rad(126), 0, math.rad(-38)))
			setDanceMotor("LeftElbow", CFrame.Angles(math.rad(18), 0, 0))
			setDanceMotor("RightShoulder", CFrame.Angles(math.rad(-38), 0, math.rad(32)))
			setDanceMotor("RightElbow", CFrame.Angles(math.rad(34), 0, 0))
			setDanceMotor("RightHip", CFrame.Angles(math.rad(72) * bounce, 0, math.rad(14)))
			setDanceMotor("RightKnee", CFrame.Angles(math.rad(-84) * bounce, 0, 0))
			setDanceMotor("LeftHip", CFrame.Angles(math.rad(-14), 0, math.rad(-8)))
			setDanceMotor("LeftKnee", CFrame.Angles(math.rad(-16), 0, 0))
		end

		setDanceMotor(
			"Left Hip",
			CFrame.Angles(0, 0, if snap > 0 then -math.rad(54) * bounce else 0)
		)
		setDanceMotor(
			"Right Hip",
			CFrame.Angles(0, 0, if snap < 0 then math.rad(54) * bounce else 0)
		)
		setDanceMotor(
			"Left Shoulder",
			CFrame.Angles(0, 0, if snap < 0 then math.rad(-135) else math.rad(25))
		)
		setDanceMotor(
			"Right Shoulder",
			CFrame.Angles(0, 0, if snap > 0 then math.rad(135) else math.rad(-25))
		)
	elseif loopBeat < 12 then
		-- Phase 3 (Beats 8..12): Low Groovy Squat Shimmy & Crossover Arm Sweep
		local squat = -0.52 + pulse * 0.45
		local shimmy = math.sin(phase * 2)
		applyPadRootTransform(
			root,
			Vector3.new(s * 0.45, math.max(0, 0.25 + squat), 0),
			shimmy * math.rad(14)
		)

		setDanceMotor(
			"Root",
			CFrame.new(0, squat * 0.6, 0) * CFrame.Angles(math.rad(-10), 0, shimmy * math.rad(8))
		)
		setDanceMotor(
			"Waist",
			CFrame.Angles(math.rad(-14), shimmy * math.rad(22), -shimmy * math.rad(12))
		)
		setDanceMotor(
			"Neck",
			CFrame.Angles(math.rad(16), -shimmy * math.rad(14), shimmy * math.rad(14))
		)

		local cross = math.max(0, c)
		setDanceMotor(
			"LeftShoulder",
			CFrame.Angles(math.rad(68), math.rad(36) * cross, math.rad(-54) + cross * math.rad(74))
		)
		setDanceMotor("LeftElbow", CFrame.Angles(math.rad(78) * cross + math.rad(20), 0, 0))
		setDanceMotor(
			"RightShoulder",
			CFrame.Angles(math.rad(68), math.rad(-36) * cross, math.rad(54) - cross * math.rad(74))
		)
		setDanceMotor("RightElbow", CFrame.Angles(math.rad(78) * cross + math.rad(20), 0, 0))

		setDanceMotor(
			"LeftHip",
			CFrame.Angles(math.rad(46) - pulse * math.rad(16), math.rad(12), math.rad(-24))
		)
		setDanceMotor(
			"RightHip",
			CFrame.Angles(math.rad(46) - pulse * math.rad(16), math.rad(-12), math.rad(24))
		)
		setDanceMotor("LeftKnee", CFrame.Angles(math.rad(-68) + pulse * math.rad(24), 0, 0))
		setDanceMotor("RightKnee", CFrame.Angles(math.rad(-68) + pulse * math.rad(24), 0, 0))

		setDanceMotor("Left Hip", CFrame.Angles(0, 0, -math.rad(28)))
		setDanceMotor("Right Hip", CFrame.Angles(0, 0, math.rad(28)))
		setDanceMotor("Left Shoulder", CFrame.Angles(0, 0, math.rad(-75) + cross * math.rad(45)))
		setDanceMotor("Right Shoulder", CFrame.Angles(0, 0, math.rad(75) - cross * math.rad(45)))
	else
		-- Phase 4 (Beats 12..16): 360 Spin Flourish -> Iconic JoJo Back-Arch Power Freeze!
		local sub = loopBeat - 12
		if sub < 1.8 then
			local t = math.clamp(sub / 1.8, 0, 1)
			local eased = 1 - math.pow(1 - t, 3)
			local hop = math.sin(t * math.pi) * 0.9
			applyPadRootTransform(root, Vector3.new(0, hop, 0), eased * math.pi * 2)

			setDanceMotor("Root", CFrame.Angles(math.rad(-8), 0, 0))
			setDanceMotor("Waist", CFrame.Angles(math.rad(6), 0, 0))
			setDanceMotor("Neck", CFrame.Angles(0, 0, 0))
			setDanceMotor("LeftShoulder", CFrame.Angles(math.rad(40), 0, math.rad(-78)))
			setDanceMotor("RightShoulder", CFrame.Angles(math.rad(40), 0, math.rad(78)))
			setDanceMotor("LeftElbow", CFrame.Angles(math.rad(18), 0, 0))
			setDanceMotor("RightElbow", CFrame.Angles(math.rad(18), 0, 0))
			setDanceMotor("LeftHip", CFrame.Angles(math.rad(32), 0, math.rad(-14)))
			setDanceMotor("RightHip", CFrame.Angles(math.rad(-22), 0, math.rad(14)))
			setDanceMotor("LeftKnee", CFrame.Angles(math.rad(-48), 0, 0))
			setDanceMotor("RightKnee", CFrame.Angles(math.rad(-28), 0, 0))
		else
			-- Dramatic JoJo Power Freeze! (Hand framing face, torso arched back, knee popped!)
			local vibe = math.sin(sub * math.pi * 2) * math.rad(3)
			applyPadRootTransform(root, Vector3.new(0.35, 0.1, 0), math.rad(-22))

			setDanceMotor(
				"Root",
				CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(10), math.rad(12), math.rad(-10))
			)
			setDanceMotor("Waist", CFrame.Angles(math.rad(24) + vibe, math.rad(-24), math.rad(-14)))
			setDanceMotor("Neck", CFrame.Angles(math.rad(-18), math.rad(18), math.rad(22)))
			setDanceMotor(
				"RightShoulder",
				CFrame.Angles(math.rad(132), math.rad(-24), math.rad(26))
			)
			setDanceMotor("RightElbow", CFrame.Angles(math.rad(108), 0, 0))
			setDanceMotor("LeftShoulder", CFrame.Angles(math.rad(48), 0, math.rad(-68)))
			setDanceMotor("LeftElbow", CFrame.Angles(math.rad(22), 0, 0))
			setDanceMotor("RightHip", CFrame.Angles(math.rad(48), 0, math.rad(14)))
			setDanceMotor("RightKnee", CFrame.Angles(math.rad(-56), 0, 0))
			setDanceMotor("LeftHip", CFrame.Angles(math.rad(-20), 0, math.rad(-12)))
			setDanceMotor("LeftKnee", CFrame.Angles(math.rad(-14), 0, 0))

			setDanceMotor("Right Shoulder", CFrame.Angles(0, 0, math.rad(145)))
			setDanceMotor("Left Shoulder", CFrame.Angles(0, 0, math.rad(-75)))
			setDanceMotor("Right Hip", CFrame.Angles(0, 0, math.rad(42)))
			setDanceMotor("Left Hip", CFrame.Angles(0, 0, math.rad(12)))
		end
	end
end

local function stepCabbageShuffle(root: BasePart, beatCount: number)
	local phase = beatCount * math.pi * 2
	local s = math.sin(phase)
	local c = math.cos(phase)
	local hop = math.abs(math.sin(phase))

	applyPadRootTransform(
		root,
		Vector3.new(math.sin(beatCount * math.pi * 0.5) * 1.1, hop * 0.36, 0),
		c * math.rad(18)
	)
	setDanceMotor(
		"Root",
		CFrame.new(0, hop * 0.22, 0) * CFrame.Angles(math.rad(-8), s * math.rad(12), 0)
	)
	setDanceMotor("Waist", CFrame.Angles(math.rad(-6), -s * math.rad(18), s * math.rad(8)))
	setDanceMotor("Neck", CFrame.Angles(hop * math.rad(14), 0, 0))

	-- Rapid Melbourne Shuffle heel-toe stride!
	setDanceMotor("LeftHip", CFrame.Angles(s * math.rad(56), 0, math.rad(-8)))
	setDanceMotor("RightHip", CFrame.Angles(-s * math.rad(56), 0, math.rad(8)))
	setDanceMotor("LeftKnee", CFrame.Angles(-math.max(0, -s) * math.rad(72) - math.rad(12), 0, 0))
	setDanceMotor("RightKnee", CFrame.Angles(-math.max(0, s) * math.rad(72) - math.rad(12), 0, 0))

	setDanceMotor("LeftShoulder", CFrame.Angles(math.rad(42) - s * math.rad(48), 0, math.rad(-22)))
	setDanceMotor("RightShoulder", CFrame.Angles(math.rad(42) + s * math.rad(48), 0, math.rad(22)))
	setDanceMotor("LeftElbow", CFrame.Angles(math.rad(64), 0, 0))
	setDanceMotor("RightElbow", CFrame.Angles(math.rad(64), 0, 0))

	setDanceMotor("Left Hip", CFrame.Angles(0, 0, -s * math.rad(48)))
	setDanceMotor("Right Hip", CFrame.Angles(0, 0, -s * math.rad(48)))
	setDanceMotor("Left Shoulder", CFrame.Angles(0, 0, math.rad(-45) + s * math.rad(40)))
	setDanceMotor("Right Shoulder", CFrame.Angles(0, 0, math.rad(45) + s * math.rad(40)))
end

local function stepBreakSpin(root: BasePart, beatCount: number)
	local loopBeat = beatCount % 8
	if loopBeat < 4 then
		-- Top-rock street kicks!
		local phase = loopBeat * math.pi
		local s = math.sin(phase)
		local hop = math.abs(s)
		applyPadRootTransform(root, Vector3.new(s * 0.9, hop * 0.48, 0), s * math.rad(28))

		setDanceMotor("Root", CFrame.new(0, hop * 0.25, 0) * CFrame.Angles(0, 0, -s * math.rad(12)))
		setDanceMotor("Waist", CFrame.Angles(math.rad(8), s * math.rad(22), s * math.rad(14)))
		setDanceMotor("Neck", CFrame.Angles(math.rad(-6), -s * math.rad(16), 0))
		setDanceMotor(
			"LeftShoulder",
			CFrame.Angles(math.rad(36), 0, math.rad(-54) - hop * math.rad(24))
		)
		setDanceMotor(
			"RightShoulder",
			CFrame.Angles(math.rad(36), 0, math.rad(54) + hop * math.rad(24))
		)
		setDanceMotor("LeftElbow", CFrame.Angles(math.rad(48), 0, 0))
		setDanceMotor("RightElbow", CFrame.Angles(math.rad(48), 0, 0))
		setDanceMotor("LeftHip", CFrame.Angles(math.max(0, s) * math.rad(78), 0, math.rad(-14)))
		setDanceMotor("RightHip", CFrame.Angles(math.max(0, -s) * math.rad(78), 0, math.rad(14)))
		setDanceMotor("LeftKnee", CFrame.Angles(-math.max(0, s) * math.rad(42), 0, 0))
		setDanceMotor("RightKnee", CFrame.Angles(-math.max(0, -s) * math.rad(42), 0, 0))
	else
		-- High-speed 720 airborne windmill spin -> power pop!
		local t = (loopBeat - 4) / 4
		local spinYaw = t * math.pi * 4
		local lift = math.sin(t * math.pi) * 1.35
		applyPadRootTransform(
			root,
			Vector3.new(0, lift, 0),
			spinYaw,
			math.rad(-26) * math.sin(t * math.pi),
			0
		)

		setDanceMotor("Root", CFrame.Angles(math.rad(24), 0, 0))
		setDanceMotor("Waist", CFrame.Angles(math.rad(-18), 0, 0))
		setDanceMotor("Neck", CFrame.Angles(math.rad(-10), 0, 0))
		setDanceMotor("LeftShoulder", CFrame.Angles(math.rad(20), 0, math.rad(-82)))
		setDanceMotor("RightShoulder", CFrame.Angles(math.rad(20), 0, math.rad(82)))
		setDanceMotor("LeftElbow", CFrame.Angles(math.rad(24), 0, 0))
		setDanceMotor("RightElbow", CFrame.Angles(math.rad(24), 0, 0))
		setDanceMotor("LeftHip", CFrame.Angles(math.rad(24), 0, math.rad(-44)))
		setDanceMotor("RightHip", CFrame.Angles(math.rad(-18), 0, math.rad(44)))
		setDanceMotor("LeftKnee", CFrame.Angles(math.rad(-26), 0, 0))
		setDanceMotor("RightKnee", CFrame.Angles(math.rad(-54), 0, 0))
	end
end

local function stepSigmaMoonwalk(root: BasePart, beatCount: number)
	local phase = beatCount * math.pi
	local glideX = math.sin(beatCount * math.pi * 0.25) * 1.45
	local glideZ = math.sin(beatCount * math.pi * 0.5) * 0.55
	local step = math.sin(phase)
	local pop = math.abs(math.cos(phase))

	applyPadRootTransform(
		root,
		Vector3.new(glideX, 0.08 + pop * 0.14, glideZ),
		math.rad(24) * math.cos(beatCount * math.pi * 0.25)
	)

	setDanceMotor("Root", CFrame.Angles(math.rad(-6), 0, math.rad(5) * step))
	setDanceMotor("Waist", CFrame.Angles(math.rad(-8), math.rad(16) * step, math.rad(-8) * step))
	-- Smooth sunglasses/hat tip & deadpan head tilt
	setDanceMotor(
		"Neck",
		CFrame.Angles(math.rad(-10) + pop * math.rad(8), math.rad(-14), math.rad(10) * step)
	)
	setDanceMotor(
		"RightShoulder",
		CFrame.Angles(math.rad(118) + pop * math.rad(12), math.rad(-18), math.rad(16))
	)
	setDanceMotor("RightElbow", CFrame.Angles(math.rad(96), 0, 0))
	setDanceMotor(
		"LeftShoulder",
		CFrame.Angles(math.rad(18) - step * math.rad(28), 0, math.rad(-26))
	)
	setDanceMotor("LeftElbow", CFrame.Angles(math.rad(32), 0, 0))

	-- Silky moonwalk alternating knee pop & drag!
	setDanceMotor(
		"LeftHip",
		CFrame.Angles(math.rad(26) * math.max(0, step) - math.rad(16) * math.max(0, -step), 0, 0)
	)
	setDanceMotor(
		"RightHip",
		CFrame.Angles(math.rad(26) * math.max(0, -step) - math.rad(16) * math.max(0, step), 0, 0)
	)
	setDanceMotor("LeftKnee", CFrame.Angles(-math.max(0, step) * math.rad(52), 0, 0))
	setDanceMotor("RightKnee", CFrame.Angles(-math.max(0, -step) * math.rad(52), 0, 0))

	setDanceMotor("Right Shoulder", CFrame.Angles(0, 0, math.rad(132)))
	setDanceMotor("Left Shoulder", CFrame.Angles(0, 0, math.rad(-28) - step * math.rad(22)))
	setDanceMotor("Left Hip", CFrame.Angles(0, 0, -step * math.rad(24)))
	setDanceMotor("Right Hip", CFrame.Angles(0, 0, -step * math.rad(24)))
end

local function stepLegDanceAnimation(dt: number)
	if not isDanceTraining then
		return
	end
	local root = cachedRoot
	local hum = cachedHum
	if not root or not root.Parent or not hum or hum.Health <= 0 then
		return
	end

	local danceDef = getEquippedDanceDef()
	if danceDef.Id ~= activeDanceId then
		activeDanceId = danceDef.Id
		danceBeat = 0
		syncDanceMusic(danceDef)
	end

	-- Re-capture joints lazily if character finished loading after session started
	if next(danceJoints) == nil and localPlayer.Character then
		captureDanceMotors(localPlayer.Character)
	end

	-- Clear all joint Transforms first so Roblox's default Idle animation never fights our dance!
	resetJointsToRest()

	local overdrive = isLocalOverdriveActive()
	local speedMult = if overdrive then DANCE_OVERDRIVE_SPEED_MULT else 1.0
	danceBeat += dt * (danceDef.Bpm / 60) * speedMult

	-- Rhythmic Bass-Drop Screen Shakes & Epic Anime Power-Up Tremors on Beat Drops!
	local wholeBeat = math.floor(danceBeat)
	if wholeBeat ~= lastDanceWholeBeat then
		lastDanceWholeBeat = wholeBeat
		if overdrive then
			-- Intense Super Saiyan Blue beat-drop shake + electric shockwave pulse on EVERY beat!
			CameraEngine.TriggerShake(0.46, 0.15)
			spawnDanceBeatRing(root.Position)
			if wholeBeat % 2 == 0 then
				spawnSonicRing(
					root.Position + Vector3.new(0, -2.0, 0),
					Color3.fromRGB(32, 224, 255),
					5,
					24,
					0.32
				)
			end
		elseif wholeBeat % 2 == 0 then
			-- Punchy bass-drop micro-shake every 2nd beat during normal dancing!
			CameraEngine.TriggerShake(0.22, 0.11)
		end
	end

	if danceDef.Id == "GoldenWind" then
		stepGoldenWindDance(root, danceBeat)
	elseif danceDef.Id == "CabbageShuffle" then
		stepCabbageShuffle(root, danceBeat)
	elseif danceDef.Id == "BreakSpin" then
		stepBreakSpin(root, danceBeat)
	elseif danceDef.Id == "SigmaMoonwalk" then
		stepSigmaMoonwalk(root, danceBeat)
	else
		stepBunnyBounce(root, danceBeat)
	end
end

local function bindCharacter(character: Model)
	charJanitor:Cleanup()
	restoreDanceMotors()
	isDanceTraining = false
	dancePadCFrame = nil
	cachedRoot = nil
	cachedHum = nil
	rocketTrail = nil
	rocketSparks = nil
	activeLaunch = nil

	local root = character:WaitForChild("HumanoidRootPart", 5)
	local hum = character:WaitForChild("Humanoid", 5)
	if not root or not root:IsA("BasePart") or not hum or not hum:IsA("Humanoid") then
		return
	end
	cachedRoot = root
	cachedHum = hum

	-- Reusable vertical rocket-jump Trail & Boost Sparks (toggled cleanly, 0 hot-path allocations!)
	local attL = Instance.new("Attachment")
	attL.Position = Vector3.new(-1.1, -1.6, 0)
	attL.Parent = root
	charJanitor:Add(attL)

	local attR = Instance.new("Attachment")
	attR.Position = Vector3.new(1.1, -1.6, 0)
	attR.Parent = root
	charJanitor:Add(attR)

	local trail = Instance.new("Trail")
	trail.Name = "PupuSpaceRocketTrail"
	trail.Attachment0 = attL
	trail.Attachment1 = attR
	trail.Lifetime = 0.45
	trail.LightEmission = 1
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 225, 80)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(75, 235, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 95, 245)),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Enabled = false
	trail.Parent = root
	rocketTrail = trail
	charJanitor:Add(trail)

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "PupuSpaceRocketSparks"
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 230, 95), Color3.fromRGB(255, 110, 245))
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Lifetime = NumberRange.new(0.25, 0.5)
	sparks.Rate = 55
	sparks.Speed = NumberRange.new(14, 28)
	sparks.SpreadAngle = Vector2.new(45, 45)
	sparks.EmissionDirection = Enum.NormalId.Bottom
	sparks.LightEmission = 1
	sparks.Enabled = false
	sparks.Parent = root
	rocketSparks = sparks
	charJanitor:Add(sparks)
end

local function spawnTrainPopupVfx(gain: number, onGymPad: boolean, isOverdrive: boolean)
	local root = cachedRoot
	if not root or not root.Parent then
		return
	end

	-- Floating "+X JUMP POWER!" world billboard rising cleanly above the player
	local anchor = Instance.new("Part")
	anchor.Name = "PowerGainPop"
	anchor.Size = Vector3.new(0.5, 0.5, 0.5)
	anchor.CFrame = CFrame.new(
		root.Position + Vector3.new((math.random() - 0.5) * 3.6, 3.2, (math.random() - 0.5) * 2.4)
	)
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Parent = Workspace

	local bb = Instance.new("BillboardGui")
	bb.Size = if isOverdrive then UDim2.fromScale(7.8, 2.2) else UDim2.fromScale(6.2, 1.8)
	bb.AlwaysOnTop = true
	bb.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.Text = if isOverdrive
		then string.format("+%d POWER! 2x OVERDRIVE!", gain)
		elseif onGymPad then string.format("+%d JUMP POWER! (2x GYM)", gain)
		else string.format("+%d JUMP POWER!", gain)
	lbl.TextColor3 = if isOverdrive
		then Color3.fromRGB(72, 242, 255)
		elseif onGymPad then Color3.fromRGB(80, 255, 130)
		else Color3.fromRGB(255, 225, 85)
	lbl.TextStrokeColor3 = if isOverdrive
		then Color3.fromRGB(10, 26, 72)
		else Color3.fromRGB(0, 0, 0)
	lbl.TextStrokeTransparency = if isOverdrive then 0 else 0.2
	lbl.TextScaled = true
	lbl.Parent = bb

	local rise = TweenService:Create(
		anchor,
		TweenInfo.new(0.68, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CFrame = anchor.CFrame + Vector3.new(0, 4.8, 0) }
	)
	rise:Play()
	rise.Completed:Once(function()
		anchor:Destroy()
	end)

	-- Crisp mini squat-hop pulse when grounded (skip velocity shove if already dance-locked)
	local hum = cachedHum
	if isDanceTraining then
		spawnDanceBeatRing(root.Position)
	elseif hum and hum.FloorMaterial ~= Enum.Material.Air then
		local curVel = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(curVel.X, math.max(curVel.Y, 16), curVel.Z)
	end
end

local function updateBiomeLighting(altitudeY: number, dt: number)
	if Workspace:FindFirstChild("World") == nil then
		return
	end
	if
		not cachedAtmosphere
		or not cachedAtmosphere.Parent
		or not cachedSky
		or not cachedSky.Parent
	then
		refreshLightingRefs()
	end

	ascentClock += dt
	local biome = SkyBiomeConfig.GetBiomeForAltitude(altitudeY)
	local alpha = 1 - math.exp(-LIGHTING_LERP_RATE * math.min(dt, 0.1))

	local inSpace = activeLaunch ~= nil or altitudeY > 125

	-- On the ground the lighting belongs to VisualAtmosphereController. Easing towards the lobby biome
	-- here as well moved the sun by a different amount every frame, so the shadows trembled.
	if inSpace then
		Lighting.Brightness =
			smoothExp(Lighting.Brightness, biome.Brightness, LIGHTING_LERP_RATE, dt)
		Lighting.ClockTime = smoothExp(Lighting.ClockTime, biome.ClockTime, LIGHTING_LERP_RATE, dt)
		Lighting.Ambient = Lighting.Ambient:Lerp(biome.AmbientColor, alpha)
		Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(biome.OutdoorAmbient, alpha)
	end

	-- Dynamic Sky celestial showcase (stars, giant Moon in The Moon, blazing Sun in The Sun!)
	if cachedSky then
		local targetStars = if biome.Order >= 4 then 5000 elseif biome.Order == 3 then 1200 else 0
		cachedSky.StarCount = targetStars
		cachedSky.MoonAngularSize = if biome.Id == "TheMoon" then 36 else 11
		cachedSky.SunAngularSize = if biome.Id == "TheSun" then 42 else 14
	end

	-- The rarer the egg being revealed, the more the area's haze gives way to black space
	local haze = 1 - EggGambleController.GetVoidAmount()
	if inSpace and cachedAtmosphere then
		cachedAtmosphere.Color = cachedAtmosphere.Color:Lerp(biome.SkyColor, alpha)
		cachedAtmosphere.Decay = cachedAtmosphere.Decay:Lerp(biome.DecayColor, alpha)
		cachedAtmosphere.Density = smoothExp(
			cachedAtmosphere.Density,
			biome.AtmosphereDensity * haze,
			LIGHTING_LERP_RATE,
			dt
		)
		cachedAtmosphere.Haze = smoothExp(
			cachedAtmosphere.Haze,
			(if biome.Order >= 2 then 2.2 else 0.65) * haze,
			LIGHTING_LERP_RATE,
			dt
		)
	end
	if inSpace and cachedColorCorrection then
		cachedColorCorrection.TintColor = cachedColorCorrection.TintColor:Lerp(
			Color3.new(1, 1, 1):Lerp(biome.TintColor, haze),
			alpha
		)
		cachedColorCorrection.Saturation = smoothExp(
			cachedColorCorrection.Saturation,
			if biome.Order >= 2 then 0.30 else 0.14,
			LIGHTING_LERP_RATE,
			dt
		)
	end
	if inSpace and cachedBloom then
		cachedBloom.Intensity = smoothExp(
			cachedBloom.Intensity,
			if biome.Order >= 6 then 0.72 elseif biome.Order >= 2 then 0.45 else 0.28,
			LIGHTING_LERP_RATE,
			dt
		)
	end

	-- Update 3D Space Biome Backdrop Dome & Rushing Biome Particles around ascending player!
	ensureSpaceBackdrop()
	local root = cachedRoot
	if inSpace and root and root.Parent then
		local pos = root.Position
		-- Prismatic rainbow shifting color in The Multiverse!
		local displayColor = if biome.Id == "TheMultiverse"
			then Color3.fromHSV((ascentClock * 0.28) % 1, 0.82, 1.0)
			else biome.AccentColor

		if backdropAnchor then
			backdropAnchor.CFrame = CFrame.new(pos + Vector3.new(0, 68, 0))
		end
		if backdropParticles then
			backdropParticles.Color = ColorSequence.new(displayColor, Color3.fromRGB(255, 255, 255))
			backdropParticles.Enabled = activeLaunch ~= nil
		end
		if backdropRingA then
			backdropRingA.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
			backdropRingA.Color = backdropRingA.Color:Lerp(biome.SkyColor, alpha)
			backdropRingA.Transparency = smoothExp(backdropRingA.Transparency, 0.76, 5, dt)
		end
		if backdropRingB then
			local bobOffset = math.sin(ascentClock * 3.5) * 18
			backdropRingB.CFrame = CFrame.new(pos + Vector3.new(0, bobOffset - 22, 0))
				* CFrame.Angles(0, ascentClock * 0.9, math.rad(90))
			backdropRingB.Color = backdropRingB.Color:Lerp(displayColor, alpha)
			-- The halo is a bright neon disc: fade it out while the egg gamble is on stage
			local atApex = activeLaunch ~= nil and activeLaunch.ApexHoldEndsAt ~= nil
			backdropRingB.Transparency =
				smoothExp(backdropRingB.Transparency, if atApex then 1 else 0.58, 5, dt)
		end
	else
		if backdropParticles then
			backdropParticles.Enabled = false
		end
		if backdropRingA and backdropRingA.Transparency < 0.99 then
			backdropRingA.Transparency = smoothExp(backdropRingA.Transparency, 1, 8, dt)
		end
		if backdropRingB and backdropRingB.Transparency < 0.99 then
			backdropRingB.Transparency = smoothExp(backdropRingB.Transparency, 1, 8, dt)
		end
	end
end

local function onPreSimulation()
	local launch = activeLaunch
	local root = cachedRoot
	if not launch or not root or not root.Parent then
		if rocketTrail then
			rocketTrail.Enabled = false
		end
		if rocketSparks then
			rocketSparks.Enabled = false
		end
		return
	end

	local now = os.clock()
	local t = math.clamp((now - launch.StartedAt) / launch.Duration, 0, 1)
	-- Fast explosive launch tapering smoothly into dramatic apex hang-time!
	local easedY = 1 - math.pow(1 - t, 2.35)
	local horizontalAlpha = math.clamp(t * 2.4, 0, 1)

	local curX = launch.StartPos.X + (launch.ColumnCenter.X - launch.StartPos.X) * horizontalAlpha
	local curZ = launch.StartPos.Z + (launch.ColumnCenter.Z - launch.StartPos.Z) * horizontalAlpha
	-- Endless jumps have no height limit, but the character never flies so far up that rendering and
	-- physics lose their precision. The HUD still counts up to the real height.
	local flownApexY = math.min(launch.TargetApexY, SkyBiomeConfig.MaxVisualApexY)
	local curY = launch.StartPos.Y + (flownApexY - launch.StartPos.Y) * easedY

	-- Heroic rocket-bunny upward climb pose transitioning into celebratory flip at apex!
	local spinAngle = if t < 0.82 then t * math.pi * 2.5 else (t - 0.82) * math.pi * 14
	local pitchTilt = if t < 0.85 then math.rad(-14) else math.rad((t - 0.85) * 720)
	if launch.ApexHoldEndsAt then
		-- Hover upright facing the cinematic camera while the egg gamble plays
		local hoverPos = Vector3.new(curX, curY + math.sin(now * 2.6) * 0.35, curZ)
		local upright = CFrame.lookAt(hoverPos, hoverPos + EggGambleController.GetFacing())
		root.CFrame = CFrame.new(hoverPos) * root.CFrame.Rotation:Lerp(upright.Rotation, 0.16)
	else
		root.CFrame = CFrame.new(curX, curY, curZ) * CFrame.Angles(pitchTilt, spinAngle, 0)
	end
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero

	if rocketTrail then
		rocketTrail.Enabled = t < 0.98
	end
	if rocketSparks then
		rocketSparks.Enabled = t < 0.92
	end

	-- Periodic Mach-cone sonic rings colored by active Biome!
	local curBiome = SkyBiomeConfig.GetBiomeForAltitude(curY)
	if t < 0.92 and (now - lastShockwaveAt) >= 0.24 then
		lastShockwaveAt = now
		spawnSonicRing(Vector3.new(curX, curY - 3, curZ), curBiome.AccentColor, 5, 32, 0.42)
	end

	-- Detect crossing into a new Sky/Space Biome for juicy HUD flash + milestone boom!
	if curBiome.Id ~= launch.LastBiomeId and curBiome.Order >= 2 then
		launch.LastBiomeId = curBiome.Id
		newBiomeFlashName = curBiome.DisplayName
		newBiomeFlashColor = curBiome.AccentColor
		newBiomeFlashUntil = now + 1.45
		spawnSonicRing(Vector3.new(curX, curY, curZ), curBiome.AccentColor, 10, 56, 0.55)
		EggGambleController.EnterBiome(
			curBiome.RewardRarity,
			curBiome.DisplayName,
			curBiome.AccentColor
		)
	end

	-- Reached Peak Altitude! Play the egg gamble, then claim & Sky-Drop!
	if t >= 1 then
		if not launch.ApexHoldEndsAt then
			launch.ApexHoldEndsAt = now
				+ EggGambleController.GetApexHoldSeconds()
				+ APEX_CLAIM_GRACE_SECONDS
			EggGambleController.ReachApex()
		end

		local gambleDone = not EggGambleController.IsPlaying()
			or now >= (launch.ApexHoldEndsAt :: number)
		if gambleDone and not launch.ClaimSent then
			launch.ClaimSent = true
			if claimApexRemote then
				claimApexRemote:FireServer({
					LaunchId = launch.LaunchId,
				})
			end
			-- End vertical launch cleanly so SkyDropApproved Bezier plunge takes over immediately!
			activeLaunch = nil
			if rocketTrail then
				rocketTrail.Enabled = false
			end
			if rocketSparks then
				rocketSparks.Enabled = false
			end
		end
	end
end

local SkyBiomeController = {
	Order = 57,
}

function SkyBiomeController.IsSpaceLaunching(): boolean
	return activeLaunch ~= nil
end

function SkyBiomeController.IsDanceTraining(): boolean
	return isDanceTraining
end

function SkyBiomeController.GetDanceOverdriveState(): (boolean, number, number)
	local rem = math.max(0, localOverdriveUntil - os.clock())
	return rem > 0, rem, if rem > 0 then localOverdriveCombo else 0
end

function SkyBiomeController.GetLaunchTelemetry(): ActiveLaunchTelemetry
	local root = cachedRoot
	local curY = if root and root.Parent then math.max(0, root.Position.Y) else 0
	local biome, stage, nextBiome = SkyBiomeConfig.GetBiomeForAltitude(curY)
	local now = os.clock()

	local launch = activeLaunch
	if launch then
		local prog = math.clamp((now - launch.StartedAt) / launch.Duration, 0, 1)
		return {
			IsLaunching = true,
			IsAtApex = launch.ApexHoldEndsAt ~= nil,
			CurrentAltitude = curY
				* math.max(1, launch.TargetApexY / SkyBiomeConfig.MaxVisualApexY),
			TargetApexY = launch.TargetApexY,
			ProgressAlpha = prog,
			TimingLabel = launch.TimingLabel,
			TimingMultiplier = launch.TimingMultiplier,
			Biome = biome,
			Stage = stage,
			NextBiome = nextBiome,
			RewardRarity = if EggGambleController.IsRevealed() then launch.RewardRarity else nil,
			LuckyUpgrade = launch.LuckyUpgrade,
			NewBiomeFlashName = if now < newBiomeFlashUntil then newBiomeFlashName else nil,
			NewBiomeFlashColor = if now < newBiomeFlashUntil then newBiomeFlashColor else nil,
			NewBiomeFlashUntil = newBiomeFlashUntil,
		}
	end

	return {
		IsLaunching = false,
		IsAtApex = false,
		CurrentAltitude = curY,
		TargetApexY = 0,
		ProgressAlpha = 0,
		TimingLabel = "",
		TimingMultiplier = 1,
		Biome = biome,
		Stage = stage,
		NextBiome = nextBiome,
		RewardRarity = nil,
		LuckyUpgrade = false,
		NewBiomeFlashName = nil,
		NewBiomeFlashColor = nil,
		NewBiomeFlashUntil = 0,
	}
end

function SkyBiomeController.Init()
	if initialized then
		return
	end
	initialized = true
	refreshLightingRefs()
end

function SkyBiomeController.Start()
	claimApexRemote = Remotes.WaitForEvent(Remotes.EventNames.RequestClaimApexEgg, 10)

	local launchRemote = Remotes.WaitForEvent(Remotes.EventNames.SkyLaunchApproved, 10)
	if launchRemote then
		globalJanitor:Add(launchRemote.OnClientEvent:Connect(function(payload: any)
			if typeof(payload) ~= "table" then
				return
			end
			local p = payload :: SkyLaunchApprovedPayload
			if typeof(p.LaunchId) ~= "number" or typeof(p.TargetApexY) ~= "number" then
				return
			end
			local startPos = if typeof(p.StartPos) == "Vector3"
				then p.StartPos
				elseif cachedRoot then cachedRoot.Position
				else Vector3.new(0, 4, -45)
			local colCenter = if typeof(p.ColumnCenter) == "Vector3"
				then p.ColumnCenter
				else Vector3.new(0, 0, -45)

			activeLaunch = {
				LaunchId = p.LaunchId,
				StartPos = startPos,
				ColumnCenter = colCenter,
				TargetApexY = p.TargetApexY,
				Duration = math.clamp(p.Duration or 3.0, 1.5, 6.5),
				StartedAt = os.clock(),
				ApexHoldEndsAt = nil,
				ClaimSent = false,
				TimingLabel = p.TimingLabel or "GOOD",
				TimingMultiplier = p.TimingMultiplier or 1.0,
				RewardRarity = p.RewardRarity or "Common",
				LuckyUpgrade = p.LuckyUpgrade == true,
				LastBiomeId = "SunnyMeadow",
			}
			lastShockwaveAt = 0
			if cachedRoot then
				EggGambleController.Begin({
					Root = cachedRoot,
					StartPos = startPos,
					ColumnCenter = colCenter,
					ApexY = p.TargetApexY,
					TimingLabel = p.TimingLabel or "GOOD",
					TimingMultiplier = p.TimingMultiplier or 1.0,
					Duration = math.clamp(p.Duration or 3.0, 1.5, 6.5),
					BaseRarity = p.BaseRarity or p.RewardRarity or "Common",
					UpgradeRarity = p.UpgradeRarity,
					UpgradeChance = p.UpgradeChance or 0,
					RewardRarity = p.RewardRarity or "Common",
					LuckyUpgrade = p.LuckyUpgrade == true,
				})
			end
			spawnTakeoffExplosion(startPos, p.TimingLabel or "GOOD")
		end))
	end

	-- Clear any pending launch cleanly when SkyDropApproved takes over
	local skyDropRemote = Remotes.WaitForEvent(Remotes.EventNames.SkyDropApproved, 10)
	if skyDropRemote then
		globalJanitor:Add(skyDropRemote.OnClientEvent:Connect(function()
			activeLaunch = nil
			EggGambleController.Abort()
			if rocketTrail then
				rocketTrail.Enabled = false
			end
			if rocketSparks then
				rocketSparks.Enabled = false
			end
		end))
	end

	local powerTrainedRemote = Remotes.WaitForEvent(Remotes.EventNames.PowerTrained, 10)
	if powerTrainedRemote then
		globalJanitor:Add(powerTrainedRemote.OnClientEvent:Connect(function(payload: any)
			if typeof(payload) ~= "table" then
				return
			end
			local gain = if typeof(payload.Gain) == "number" then payload.Gain else 1
			spawnTrainPopupVfx(gain, payload.OnGymPad == true, payload.Overdrive == true)
		end))
	end

	local danceOverdriveRemote = Remotes.WaitForEvent(Remotes.EventNames.DanceOverdriveSync, 10)
	if danceOverdriveRemote then
		globalJanitor:Add(danceOverdriveRemote.OnClientEvent:Connect(function(payload: any)
			if typeof(payload) ~= "table" then
				return
			end
			local uid = if typeof(payload.UserId) == "number" then payload.UserId else 0
			local active = payload.Active == true
			local dur = if typeof(payload.Duration) == "number" then payload.Duration else 4.5
			local combo = if typeof(payload.Combo) == "number" then payload.Combo else 1
			local targetPlayer = Players:GetPlayerByUserId(uid)
			local char = if targetPlayer then targetPlayer.Character else nil

			if uid == localPlayer.UserId then
				if active then
					localOverdriveUntil = os.clock() + dur
					localOverdriveCombo = combo
				else
					localOverdriveUntil = 0
					localOverdriveCombo = 0
				end
			end

			if active and char and char.Parent then
				overdriveExpiryByUserId[uid] = os.clock() + dur + 0.15
				activeSsbCharacters[uid] = char
				setCharacterSuperSaiyanAura(char, true)
				local r = char:FindFirstChild("HumanoidRootPart")
				if r and r:IsA("BasePart") then
					spawnSuperSaiyanActivationBurst(r.Position, combo, uid == localPlayer.UserId)
				end
			else
				overdriveExpiryByUserId[uid] = nil
				local prevChar = activeSsbCharacters[uid] or char
				if prevChar and prevChar.Parent then
					setCharacterSuperSaiyanAura(prevChar, false)
				end
				activeSsbCharacters[uid] = nil
			end
		end))
	end

	local trainingSessionRemote =
		Remotes.WaitForEvent(Remotes.EventNames.TrainingSessionChanged, 10)
	if trainingSessionRemote then
		globalJanitor:Add(trainingSessionRemote.OnClientEvent:Connect(function(payload: any)
			if typeof(payload) ~= "table" then
				return
			end
			if payload.Active == true then
				isDanceTraining = true
				danceBeat = 0
				lastDanceWholeBeat = -1
				local danceDef = getEquippedDanceDef()
				activeDanceId = danceDef.Id
				dancePadCFrame = if typeof(payload.PadCFrame) == "CFrame"
					then payload.PadCFrame
					else (if cachedRoot then cachedRoot.CFrame else nil)
				if localPlayer.Character then
					captureDanceMotors(localPlayer.Character)
				end
				syncDanceMusic(danceDef)
			else
				isDanceTraining = false
				dancePadCFrame = nil
				lastDanceWholeBeat = -1
				localOverdriveUntil = 0
				localOverdriveCombo = 0
				if localPlayer.Character then
					setCharacterSuperSaiyanAura(localPlayer.Character, false)
				end
				stopDanceMusic()
				restoreDanceMotors()
			end
		end))
	end

	globalJanitor:Add(localPlayer.CharacterAdded:Connect(bindCharacter))
	globalJanitor:Add(localPlayer:GetAttributeChangedSignal("MusicMuted"):Connect(function()
		syncDanceMusic(getEquippedDanceDef())
	end))

	globalJanitor:Add(localPlayer.CharacterRemoving:Connect(function()
		charJanitor:Cleanup()
		restoreDanceMotors()
		isDanceTraining = false
		dancePadCFrame = nil
		cachedRoot = nil
		cachedHum = nil
		activeLaunch = nil
		EggGambleController.Abort()
	end))
	if localPlayer.Character then
		task.spawn(bindCharacter, localPlayer.Character)
	end

	globalJanitor:Add(RunService.PreSimulation:Connect(function(dt: number)
		onPreSimulation()
		-- Apply AnimationConstraint/Motor6D.Transform dance poses right after Animator in PreSimulation!
		stepLegDanceAnimation(dt)
	end))
	globalJanitor:Add(RunService.RenderStepped:Connect(function(dt: number)
		stepOverdriveAuras(dt)
		local root = cachedRoot
		local altY = if root and root.Parent then math.max(0, root.Position.Y) else 0
		updateBiomeLighting(altY, dt)
	end))
end

function SkyBiomeController.Cleanup()
	stopDanceMusic()
	restoreDanceMotors()
	globalJanitor:Cleanup()
	charJanitor:Cleanup()
	isDanceTraining = false
	dancePadCFrame = nil
	activeLaunch = nil
end

return table.freeze(SkyBiomeController)
