--!strict
-- Lane C (JUOKSU Client): SpeedVFX (Order = 53)
-- Pooled, ZERO hot-path allocation speed & parkour VFX:
--   - Wind rushing past a fast runner (WindParticles), and a ring of air behind every dash
--   - Slide Sparks attached once per character (ParticleEmitter toggled cleanly)
--   - 3x Flow Aura (neon Trail + glowing aura ParticleEmitter + PointLight toggled on FlowTier >= 3)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local SettingsController = require(
	script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("SettingsController") :: ModuleScript
)
local WindParticles =
	require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("WindParticles") :: ModuleScript)

type ParkourState = PupupomppuTypes.ParkourState

-- A breeze from a brisk run, a storm at top speed
local WIND_START_SPEED = 22
local WIND_FULL_SPEED = 96
local WIND_COLOR = Color3.fromRGB(245, 250, 255)
local WIND_FLOW_COLOR = Color3.fromRGB(150, 255, 230)
local WIND_TURBO_TO = Color3.fromRGB(120, 238, 255)
local WIND_TURBO_FROM = Color3.fromRGB(255, 222, 110)

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()
local charJanitor = Janitor.new()

local wind: WindParticles.WindParticles? = nil
local currentRoot: BasePart? = nil
local lastRootPosition: Vector3? = nil
local dashHolder: Part? = nil
local dashRing: ParticleEmitter? = nil
local dashAir: ParticleEmitter? = nil

local slideSparks: ParticleEmitter? = nil
local flowAuraEmitter: ParticleEmitter? = nil
local flowTrail: Trail? = nil
local flowLight: PointLight? = nil

local activeInPupu = false
local curState: ParkourState = "Lobby"
local curFlowTier = 1
local initialized = false

local function attachCharacterVfx(character: Model)
	charJanitor:Cleanup()
	currentRoot = nil
	slideSparks = nil
	flowAuraEmitter = nil
	flowTrail = nil
	flowLight = nil

	local root = character:WaitForChild("HumanoidRootPart", 5)
	if not root or not root:IsA("BasePart") then
		return
	end

	currentRoot = root

	-- 1. Slide Sparks attachment at foot level (reused, never re-created!)
	local footAtt = Instance.new("Attachment")
	footAtt.Name = "PupuSlideSparkAtt"
	footAtt.Position = Vector3.new(0, -2.5, 0.4)
	footAtt.Parent = root
	charJanitor:Add(footAtt)

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "PupuSlideSparks"
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 225, 80), Color3.fromRGB(0, 225, 255))
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Lifetime = NumberRange.new(0.18, 0.34)
	sparks.Rate = 42
	sparks.Speed = NumberRange.new(10, 22)
	sparks.SpreadAngle = Vector2.new(35, 25)
	sparks.LightEmission = 1
	sparks.Enabled = false
	sparks.Parent = footAtt
	slideSparks = sparks
	charJanitor:Add(sparks)

	-- 2. 3x Flow Aura (neon Trail + sparkling aura + soft glow)
	local topAtt = Instance.new("Attachment")
	topAtt.Name = "PupuFlowTop"
	topAtt.Position = Vector3.new(0, 1.3, 0.3)
	topAtt.Parent = root
	charJanitor:Add(topAtt)

	local botAtt = Instance.new("Attachment")
	botAtt.Name = "PupuFlowBot"
	botAtt.Position = Vector3.new(0, -1.3, 0.3)
	botAtt.Parent = root
	charJanitor:Add(botAtt)

	local trail = Instance.new("Trail")
	trail.Name = "PupuFlow3xTrail"
	trail.Attachment0 = topAtt
	trail.Attachment1 = botAtt
	trail.Lifetime = 0.36
	trail.MinLength = 0.2
	trail.LightEmission = 1
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 235, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 255, 130)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 215, 80)),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Enabled = false
	trail.Parent = root
	flowTrail = trail
	charJanitor:Add(trail)

	local aura = Instance.new("ParticleEmitter")
	aura.Name = "PupuFlow3xAura"
	aura.Color = ColorSequence.new(Color3.fromRGB(0, 225, 255), Color3.fromRGB(255, 220, 90))
	aura.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(1, 0),
	})
	aura.Lifetime = NumberRange.new(0.22, 0.45)
	aura.Rate = 30
	aura.Speed = NumberRange.new(4, 9)
	aura.SpreadAngle = Vector2.new(180, 180)
	aura.LightEmission = 1
	aura.Enabled = false
	aura.Parent = root
	flowAuraEmitter = aura
	charJanitor:Add(aura)

	local light = Instance.new("PointLight")
	light.Name = "PupuFlow3xLight"
	light.Color = Color3.fromRGB(0, 230, 255)
	light.Brightness = 1.6
	light.Range = 16
	light.Shadows = false
	light.Enabled = false
	light.Parent = root
	flowLight = light
	charJanitor:Add(light)
end

local function stepWind(dt: number)
	if not wind then
		return
	end
	local root = currentRoot
	local travel = Vector3.zero
	local strength = 0
	local turbo = localPlayer:GetAttribute("TurboActive") == true
	if root and root.Parent and SettingsController.AllowsSpeedEffects() then
		-- A jump does not bend the wind, only the long drop onto the track does. The drop moves the
		-- character by CFrame with no velocity, so there the speed comes from the distance covered.
		if curState == "SkyDrop" then
			travel = (root.Position - (lastRootPosition or root.Position)) / math.max(dt, 1e-3)
		else
			travel = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		end
		strength = math.clamp(
			(travel.Magnitude - WIND_START_SPEED) / (WIND_FULL_SPEED - WIND_START_SPEED),
			0,
			1
		)
		if turbo then
			strength = math.max(strength, 0.85)
		end
	end
	lastRootPosition = if root then root.Position else nil
	local from, to = WIND_COLOR, WIND_COLOR
	if turbo then
		from, to = WIND_TURBO_FROM, WIND_TURBO_TO
	elseif curFlowTier >= 3 then
		from, to = WIND_COLOR, WIND_FLOW_COLOR
	end
	wind.Step(strength, travel, from, to, dt)
end

local function updateVfx(dt: number)
	stepWind(dt)

	-- Toggle Slide Sparks (zero allocations!)
	local isSliding = activeInPupu and curState == "Slide"
	if slideSparks then
		slideSparks.Enabled = isSliding
	end

	-- Toggle 3x Flow Aura / Dash Burst Trail (zero allocations!)
	local hasFlow3x = activeInPupu and curState ~= "Lobby" and curFlowTier >= 3
	if flowTrail then
		flowTrail.Enabled = hasFlow3x or curState == "SkyDrop" or curState == "Dash"
	end
	if flowAuraEmitter then
		flowAuraEmitter.Enabled = hasFlow3x
	end
	if flowLight then
		flowLight.Enabled = hasFlow3x or curState == "Dash"
	end
end

-- One invisible holder in the world: a dash moves it and lets out a ring and a puff of air
local function buildDashAir()
	local holder = Instance.new("Part")
	holder.Name = "PupuDashAir"
	holder.Size = Vector3.one
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.CFrame = CFrame.identity
	holder.Parent = Workspace
	globalJanitor:Add(holder)
	dashHolder = holder

	local attachment = Instance.new("Attachment")
	attachment.Parent = holder

	local ring = Instance.new("ParticleEmitter")
	ring.Name = "DashRing"
	ring.Enabled = false
	ring.Texture = "rbxasset://textures/particles/explosion01_shockwave_main.dds"
	ring.EmissionDirection = Enum.NormalId.Back
	ring.Speed = NumberRange.new(3)
	ring.Lifetime = NumberRange.new(0.32)
	ring.Size = NumberSequence.new(2.5, 10)
	ring.Transparency = NumberSequence.new(0, 1)
	ring.Color = ColorSequence.new(Color3.fromRGB(225, 248, 255))
	ring.Parent = attachment
	dashRing = ring

	local air = Instance.new("ParticleEmitter")
	air.Name = "DashAir"
	air.Enabled = false
	air.Texture = "rbxasset://textures/particles/smoke_main.dds"
	air.EmissionDirection = Enum.NormalId.Back
	air.Speed = NumberRange.new(8, 20)
	air.SpreadAngle = Vector2.new(38, 38)
	air.Drag = 5
	air.Lifetime = NumberRange.new(0.25, 0.45)
	air.Rotation = NumberRange.new(0, 360)
	air.Size = NumberSequence.new(0.8, 2.6)
	air.Transparency = NumberSequence.new(0.55, 1)
	air.Color = ColorSequence.new(Color3.fromRGB(240, 250, 255))
	air.LightEmission = 0.2
	air.Parent = attachment
	dashAir = air
end

local SpeedVFX = {
	Order = 53,
}

function SpeedVFX.TriggerDashBurst(origin: Vector3, direction: Vector3)
	if not dashHolder or not dashRing or not dashAir then
		return
	end
	local flatDir = Vector3.new(direction.X, 0, direction.Z)
	local dir = if flatDir.Magnitude > 1e-3 then flatDir.Unit else -Vector3.zAxis
	dashHolder.CFrame = CFrame.lookAlong(origin - dir * 1.2, dir)
	dashRing:Emit(3) -- one alone is too faint
	dashAir:Emit(9)
end

function SpeedVFX.SetTelemetry(inPupuMode: boolean, state: ParkourState, flowTier: number)
	activeInPupu = inPupuMode
	curState = state
	curFlowTier = flowTier
end

function SpeedVFX.Init()
	if initialized then
		return
	end
	initialized = true
	local built = WindParticles.new()
	globalJanitor:Add(built)
	wind = built
	buildDashAir()
end

function SpeedVFX.Start()
	globalJanitor:Add(localPlayer.CharacterAdded:Connect(attachCharacterVfx))
	globalJanitor:Add(localPlayer.CharacterRemoving:Connect(function()
		charJanitor:Cleanup()
		currentRoot = nil
		slideSparks = nil
		flowAuraEmitter = nil
		flowTrail = nil
		flowLight = nil
	end))
	if localPlayer.Character then
		task.spawn(attachCharacterVfx, localPlayer.Character)
	end

	globalJanitor:Add(RunService.RenderStepped:Connect(updateVfx))
end

function SpeedVFX.Cleanup()
	globalJanitor:Cleanup()
	charJanitor:Cleanup()
	wind = nil
	currentRoot = nil
	dashHolder = nil
	dashRing = nil
	dashAir = nil
end

return table.freeze(SpeedVFX)
