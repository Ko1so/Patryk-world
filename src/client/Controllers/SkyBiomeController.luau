--!strict
-- Lane B (HYPPY Client): SkyBiomeController (Order = 57)
-- Jump-Into-Space vertical rocket ascent, live dynamic Lighting/Atmosphere biome crossfading
-- across all 8 Sky & Space Biomes (Sunny Meadow -> The Multiverse), and Jump Power training VFX!
-- Zero per-frame allocations in RenderStepped; cleans up cleanly via Janitor.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local SkyBiomeConfig = require(ConfigFolder:WaitForChild("SkyBiomeConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local CameraEngine = require(
	script.Parent.Parent:WaitForChild("ParkourEngine"):WaitForChild("CameraEngine") :: ModuleScript
)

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

local APEX_HOLD_SECONDS = 0.55
local LIGHTING_LERP_RATE = 4.5

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()
local charJanitor = Janitor.new()

local cachedRoot: BasePart? = nil
local cachedHum: Humanoid? = nil
local rocketTrail: Trail? = nil
local rocketSparks: ParticleEmitter? = nil

-- Plot-front Dance-Training Pad state & Motor6D animation cache (R15 + R6 compatible!)
local isDanceTraining = false
local dancePadCFrame: CFrame? = nil
local dancePhase = 0
local savedMotorC0: { [Motor6D]: CFrame } = {}
local danceMotors: { [string]: Motor6D } = {}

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

local function restoreDanceMotors()
	for motor, origC0 in savedMotorC0 do
		if motor.Parent then
			motor.C0 = origC0
		end
	end
	table.clear(savedMotorC0)
	table.clear(danceMotors)
end

local function captureDanceMotors(character: Model)
	restoreDanceMotors()
	for _, desc in character:GetDescendants() do
		if desc:IsA("Motor6D") then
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
				or n == "LeftShoulder"
				or n == "RightShoulder"
				or n == "Left Hip"
				or n == "Right Hip"
				or n == "Left Shoulder"
				or n == "Right Shoulder"
			then
				savedMotorC0[desc] = desc.C0
				danceMotors[n] = desc
			end
		end
	end
end

local function spawnDanceBeatRing(pos: Vector3)
	local ring = Instance.new("Part")
	ring.Name = "DanceBeatRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.25, 4.0, 4.0)
	ring.CFrame = CFrame.new(pos + Vector3.new(0, -2.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = Color3.fromRGB(80, 255, 130)
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.25
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Parent = Workspace

	local tw = TweenService:Create(
		ring,
		TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.15, 13.5, 13.5), Transparency = 1 }
	)
	tw:Play()
	tw.Completed:Once(function()
		ring:Destroy()
	end)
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

	dancePhase += dt * 10.8
	local beat = math.sin(dancePhase)
	local doubleBeat = math.abs(math.sin(dancePhase))
	local oppBeat = math.sin(dancePhase + math.pi)

	-- Keep character planted & bouncing rhythmically on the center of their Plot Training Pad!
	if dancePadCFrame then
		local hopY = doubleBeat * 0.55
		local swayX = beat * 0.55
		local grooveYaw = math.sin(dancePhase * 0.5) * math.rad(14)
		root.CFrame = dancePadCFrame * CFrame.new(swayX, hopY, 0) * CFrame.Angles(0, grooveYaw, 0)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end

	-- Energetic R15 Bunny Leg-Training Dance (high knees, calf pumps, hip groove & arm pumps!)
	local function setMotor(name: string, offset: CFrame)
		local m = danceMotors[name]
		local orig = if m then savedMotorC0[m] else nil
		if m and orig and m.Parent then
			m.C0 = orig * offset
		end
	end

	local leftLift = math.max(0, beat)
	local rightLift = math.max(0, oppBeat)

	setMotor("Root", CFrame.new(0, doubleBeat * 0.32, 0) * CFrame.Angles(0, 0, beat * math.rad(8)))
	setMotor(
		"RootJoint",
		CFrame.new(0, 0, doubleBeat * 0.3) * CFrame.Angles(0, beat * math.rad(8), 0)
	)
	setMotor(
		"Waist",
		CFrame.Angles(
			math.rad(-8) + doubleBeat * math.rad(10),
			beat * math.rad(14),
			-beat * math.rad(10)
		)
	)
	setMotor(
		"Neck",
		CFrame.Angles(doubleBeat * math.rad(12), -beat * math.rad(10), beat * math.rad(8))
	)

	-- Alternating high-knee leg kicks & deep knee bends (R15)
	setMotor(
		"LeftHip",
		CFrame.Angles(
			leftLift * math.rad(68) - rightLift * math.rad(18),
			0,
			math.rad(-8) * leftLift
		)
	)
	setMotor(
		"RightHip",
		CFrame.Angles(
			rightLift * math.rad(68) - leftLift * math.rad(18),
			0,
			math.rad(8) * rightLift
		)
	)
	setMotor("LeftKnee", CFrame.Angles(-leftLift * math.rad(82), 0, 0))
	setMotor("RightKnee", CFrame.Angles(-rightLift * math.rad(82), 0, 0))

	-- Pumping arms synced to leg kicks (R15)
	setMotor(
		"LeftShoulder",
		CFrame.Angles(
			math.rad(35) + rightLift * math.rad(65),
			0,
			math.rad(-18) - doubleBeat * math.rad(16)
		)
	)
	setMotor(
		"RightShoulder",
		CFrame.Angles(
			math.rad(35) + leftLift * math.rad(65),
			0,
			math.rad(18) + doubleBeat * math.rad(16)
		)
	)

	-- R6 fallback joints
	setMotor("Left Hip", CFrame.Angles(0, 0, -leftLift * math.rad(55)))
	setMotor("Right Hip", CFrame.Angles(0, 0, rightLift * math.rad(55)))
	setMotor("Left Shoulder", CFrame.Angles(0, 0, math.rad(-40) - rightLift * math.rad(45)))
	setMotor("Right Shoulder", CFrame.Angles(0, 0, math.rad(40) + leftLift * math.rad(45)))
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

local function spawnTrainPopupVfx(gain: number, onGymPad: boolean)
	local root = cachedRoot
	if not root or not root.Parent then
		return
	end

	-- Floating "+X JUMP POWER!" world billboard rising cleanly above the player
	local anchor = Instance.new("Part")
	anchor.Name = "PowerGainPop"
	anchor.Size = Vector3.new(0.5, 0.5, 0.5)
	anchor.CFrame = CFrame.new(
		root.Position + Vector3.new((math.random() - 0.5) * 3.2, 3.2, (math.random() - 0.5) * 2.2)
	)
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Parent = Workspace

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(6.2, 1.8)
	bb.AlwaysOnTop = true
	bb.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = if onGymPad
		then string.format("+%d JUMP POWER! (2x GYM)", gain)
		else string.format("+%d JUMP POWER!", gain)
	lbl.TextColor3 = if onGymPad then Color3.fromRGB(80, 255, 130) else Color3.fromRGB(255, 225, 85)
	lbl.TextStrokeTransparency = 0.2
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

local function spawnApexBurstVfx(pos: Vector3, rarity: EggRarity)
	local eggDef = EggConfig.GetByRarity(rarity)
	local accent = if eggDef then eggDef.BeaconColor else Color3.fromRGB(255, 215, 80)

	CameraEngine.TriggerShake(1.1, 0.38)
	spawnSonicRing(pos, accent, 6, 64, 0.62)
	spawnSonicRing(pos + Vector3.new(0, 3, 0), Color3.fromRGB(255, 255, 255), 4, 48, 0.48)

	-- Giant glowing 3D Reveal Egg bursting cleanly above the player at the peak!
	local revealEgg = Instance.new("Part")
	revealEgg.Name = "ApexRevealEgg"
	revealEgg.Shape = Enum.PartType.Ball
	revealEgg.Size = Vector3.new(2.4, 3.2, 2.4)
	revealEgg.CFrame = CFrame.new(pos + Vector3.new(0, 4.5, 0))
	revealEgg.Color = accent
	revealEgg.Material = Enum.Material.Neon
	revealEgg.Transparency = 0.08
	revealEgg.Anchored = true
	revealEgg.CanCollide = false
	revealEgg.CanQuery = false
	revealEgg.CanTouch = false
	revealEgg.CastShadow = false
	revealEgg.Parent = Workspace

	local light = Instance.new("PointLight")
	light.Color = accent
	light.Brightness = 4
	light.Range = 45
	light.Shadows = false
	light.Parent = revealEgg

	local popTw = TweenService:Create(
		revealEgg,
		TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Size = Vector3.new(8.5, 11.2, 8.5), CFrame = CFrame.new(pos + Vector3.new(0, 10, 0)) }
	)
	popTw:Play()
	popTw.Completed:Once(function()
		local fadeTw = TweenService:Create(
			revealEgg,
			TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Size = Vector3.new(1.5, 2, 1.5), Transparency = 1 }
		)
		fadeTw:Play()
		fadeTw.Completed:Once(function()
			revealEgg:Destroy()
		end)
	end)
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

	Lighting.Brightness = smoothExp(Lighting.Brightness, biome.Brightness, LIGHTING_LERP_RATE, dt)
	Lighting.ClockTime = smoothExp(Lighting.ClockTime, biome.ClockTime, LIGHTING_LERP_RATE, dt)
	Lighting.Ambient = Lighting.Ambient:Lerp(biome.AmbientColor, alpha)
	Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(biome.OutdoorAmbient, alpha)

	-- Dynamic Sky celestial showcase (stars, giant Moon in The Moon, blazing Sun in The Sun!)
	if cachedSky then
		local targetStars = if biome.Order >= 4 then 5000 elseif biome.Order == 3 then 1200 else 0
		cachedSky.StarCount = targetStars
		cachedSky.MoonAngularSize = if biome.Id == "TheMoon" then 36 else 11
		cachedSky.SunAngularSize = if biome.Id == "TheSun" then 42 else 14
	end

	if cachedAtmosphere then
		cachedAtmosphere.Color = cachedAtmosphere.Color:Lerp(biome.SkyColor, alpha)
		cachedAtmosphere.Decay = cachedAtmosphere.Decay:Lerp(biome.DecayColor, alpha)
		cachedAtmosphere.Density =
			smoothExp(cachedAtmosphere.Density, biome.AtmosphereDensity, LIGHTING_LERP_RATE, dt)
		cachedAtmosphere.Haze = smoothExp(
			cachedAtmosphere.Haze,
			if biome.Order >= 2 then 2.2 else 0.65,
			LIGHTING_LERP_RATE,
			dt
		)
	end
	if cachedColorCorrection then
		cachedColorCorrection.TintColor =
			cachedColorCorrection.TintColor:Lerp(biome.TintColor, alpha)
		cachedColorCorrection.Saturation = smoothExp(
			cachedColorCorrection.Saturation,
			if biome.Order >= 2 then 0.30 else 0.14,
			LIGHTING_LERP_RATE,
			dt
		)
	end
	if cachedBloom then
		cachedBloom.Intensity = smoothExp(
			cachedBloom.Intensity,
			if biome.Order >= 6 then 0.72 elseif biome.Order >= 2 then 0.45 else 0.28,
			LIGHTING_LERP_RATE,
			dt
		)
	end

	-- Update 3D Space Biome Backdrop Dome & Rushing Biome Particles around ascending player!
	ensureSpaceBackdrop()
	local showBackdrop = activeLaunch ~= nil or altitudeY > 125
	local root = cachedRoot
	if showBackdrop and root and root.Parent then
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
			backdropRingB.Transparency = smoothExp(backdropRingB.Transparency, 0.58, 5, dt)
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
	local curY = launch.StartPos.Y + (launch.TargetApexY - launch.StartPos.Y) * easedY

	-- Heroic rocket-bunny upward climb pose transitioning into celebratory flip at apex!
	local spinAngle = if t < 0.82 then t * math.pi * 2.5 else (t - 0.82) * math.pi * 14
	local pitchTilt = if t < 0.85 then math.rad(-14) else math.rad((t - 0.85) * 720)
	root.CFrame = CFrame.new(curX, curY, curZ) * CFrame.Angles(pitchTilt, spinAngle, 0)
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
		CameraEngine.TriggerShake(0.65, 0.24)
	end

	-- Reached Peak Altitude! Hold briefly for apex egg celebration, then claim & Sky-Drop!
	if t >= 1 then
		if not launch.ApexHoldEndsAt then
			launch.ApexHoldEndsAt = now + APEX_HOLD_SECONDS
			spawnApexBurstVfx(Vector3.new(curX, curY, curZ), launch.RewardRarity)
		end

		if now >= (launch.ApexHoldEndsAt :: number) and not launch.ClaimSent then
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
			CurrentAltitude = curY,
			TargetApexY = launch.TargetApexY,
			ProgressAlpha = prog,
			TimingLabel = launch.TimingLabel,
			TimingMultiplier = launch.TimingMultiplier,
			Biome = biome,
			Stage = stage,
			NextBiome = nextBiome,
			RewardRarity = launch.RewardRarity,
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
			spawnTakeoffExplosion(startPos, p.TimingLabel or "GOOD")
		end))
	end

	-- Clear any pending launch cleanly when SkyDropApproved takes over
	local skyDropRemote = Remotes.WaitForEvent(Remotes.EventNames.SkyDropApproved, 10)
	if skyDropRemote then
		globalJanitor:Add(skyDropRemote.OnClientEvent:Connect(function()
			activeLaunch = nil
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
			spawnTrainPopupVfx(gain, payload.OnGymPad == true)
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
				dancePhase = 0
				dancePadCFrame = if typeof(payload.PadCFrame) == "CFrame"
					then payload.PadCFrame
					else (if cachedRoot then cachedRoot.CFrame else nil)
				if localPlayer.Character then
					captureDanceMotors(localPlayer.Character)
				end
			else
				isDanceTraining = false
				dancePadCFrame = nil
				restoreDanceMotors()
			end
		end))
	end

	globalJanitor:Add(localPlayer.CharacterAdded:Connect(bindCharacter))
	globalJanitor:Add(localPlayer.CharacterRemoving:Connect(function()
		charJanitor:Cleanup()
		restoreDanceMotors()
		isDanceTraining = false
		dancePadCFrame = nil
		cachedRoot = nil
		cachedHum = nil
		activeLaunch = nil
	end))
	if localPlayer.Character then
		task.spawn(bindCharacter, localPlayer.Character)
	end

	globalJanitor:Add(RunService.PreSimulation:Connect(onPreSimulation))
	globalJanitor:Add(RunService.RenderStepped:Connect(function(dt: number)
		stepLegDanceAnimation(dt)
		local root = cachedRoot
		local altY = if root and root.Parent then math.max(0, root.Position.Y) else 0
		updateBiomeLighting(altY, dt)
	end))
end

function SkyBiomeController.Cleanup()
	restoreDanceMotors()
	globalJanitor:Cleanup()
	charJanitor:Cleanup()
	isDanceTraining = false
	dancePadCFrame = nil
	activeLaunch = nil
end

return table.freeze(SkyBiomeController)
