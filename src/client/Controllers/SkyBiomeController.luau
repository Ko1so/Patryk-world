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

local activeLaunch: ActiveLaunch? = nil
local claimApexRemote: RemoteEvent? = nil

local newBiomeFlashName: string? = nil
local newBiomeFlashColor: Color3? = nil
local newBiomeFlashUntil = 0

-- Cached lighting instances (zero FindFirstChild spam in RenderStepped)
local cachedAtmosphere: Atmosphere? = nil
local cachedColorCorrection: ColorCorrectionEffect? = nil
local initialized = false

local function smoothExp(cur: number, target: number, rate: number, dt: number): number
	local alpha = 1 - math.exp(-rate * math.min(dt, 0.1))
	return cur + (target - cur) * alpha
end

local function refreshLightingRefs()
	cachedAtmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	cachedColorCorrection = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
end

local function bindCharacter(character: Model)
	charJanitor:Cleanup()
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

	-- Crisp mini squat-hop pulse when grounded
	local hum = cachedHum
	if hum and hum.FloorMaterial ~= Enum.Material.Air then
		local curVel = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(curVel.X, math.max(curVel.Y, 16), curVel.Z)
	end
end

local function spawnApexBurstVfx(pos: Vector3, rarity: EggRarity)
	local eggDef = EggConfig.GetByRarity(rarity)
	local accent = if eggDef then eggDef.BeaconColor else Color3.fromRGB(255, 215, 80)

	local ring = Instance.new("Part")
	ring.Name = "ApexEggBurstRing"
	ring.Shape = Enum.PartType.Ball
	ring.Size = Vector3.new(4, 4, 4)
	ring.CFrame = CFrame.new(pos)
	ring.Color = accent
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.2
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Parent = Workspace

	local tw = TweenService:Create(
		ring,
		TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(44, 44, 44), Transparency = 1 }
	)
	tw:Play()
	tw.Completed:Once(function()
		ring:Destroy()
	end)
end

local function updateBiomeLighting(altitudeY: number, dt: number)
	if Workspace:FindFirstChild("World") == nil then
		return
	end
	if not cachedAtmosphere or not cachedAtmosphere.Parent then
		refreshLightingRefs()
	end

	local biome = SkyBiomeConfig.GetBiomeForAltitude(altitudeY)
	local alpha = 1 - math.exp(-LIGHTING_LERP_RATE * math.min(dt, 0.1))

	Lighting.Brightness = smoothExp(Lighting.Brightness, biome.Brightness, LIGHTING_LERP_RATE, dt)
	Lighting.ClockTime = smoothExp(Lighting.ClockTime, biome.ClockTime, LIGHTING_LERP_RATE, dt)
	Lighting.Ambient = Lighting.Ambient:Lerp(biome.AmbientColor, alpha)
	Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(biome.OutdoorAmbient, alpha)

	if cachedAtmosphere then
		cachedAtmosphere.Color = cachedAtmosphere.Color:Lerp(biome.SkyColor, alpha)
		cachedAtmosphere.Decay = cachedAtmosphere.Decay:Lerp(biome.DecayColor, alpha)
		cachedAtmosphere.Density =
			smoothExp(cachedAtmosphere.Density, biome.AtmosphereDensity, LIGHTING_LERP_RATE, dt)
	end
	if cachedColorCorrection then
		cachedColorCorrection.TintColor =
			cachedColorCorrection.TintColor:Lerp(biome.TintColor, alpha)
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

	-- Energetic celebratory vertical spin during rocket climb
	local spinAngle = (1 - t) * math.pi * 4
	root.CFrame = CFrame.new(curX, curY, curZ) * CFrame.Angles(0, spinAngle, 0)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero

	if rocketTrail then
		rocketTrail.Enabled = t < 0.98
	end
	if rocketSparks then
		rocketSparks.Enabled = t < 0.92
	end

	-- Detect crossing into a new Sky/Space Biome for juicy HUD flash!
	local curBiome = SkyBiomeConfig.GetBiomeForAltitude(curY)
	if curBiome.Id ~= launch.LastBiomeId and curBiome.Order >= 2 then
		launch.LastBiomeId = curBiome.Id
		newBiomeFlashName = curBiome.DisplayName
		newBiomeFlashColor = curBiome.AccentColor
		newBiomeFlashUntil = now + 1.45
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

	globalJanitor:Add(localPlayer.CharacterAdded:Connect(bindCharacter))
	globalJanitor:Add(localPlayer.CharacterRemoving:Connect(function()
		charJanitor:Cleanup()
		cachedRoot = nil
		cachedHum = nil
		activeLaunch = nil
	end))
	if localPlayer.Character then
		task.spawn(bindCharacter, localPlayer.Character)
	end

	globalJanitor:Add(RunService.PreSimulation:Connect(onPreSimulation))
	globalJanitor:Add(RunService.RenderStepped:Connect(function(dt: number)
		local root = cachedRoot
		local altY = if root and root.Parent then math.max(0, root.Position.Y) else 0
		updateBiomeLighting(altY, dt)
	end))
end

function SkyBiomeController.Cleanup()
	globalJanitor:Cleanup()
	charJanitor:Cleanup()
	activeLaunch = nil
end

return table.freeze(SkyBiomeController)
