--!strict
-- Lane C (JUOKSU Client): SpeedVFX (Order = 53)
-- Pooled, ZERO hot-path allocation speed & parkour VFX:
--   - Radial Wind Speed Lines (> 48 studs/s) using pre-allocated UI Frame pool
--   - Slide Sparks attached once per character (ParticleEmitter toggled cleanly)
--   - 3x Flow Aura (neon Trail + glowing aura ParticleEmitter + PointLight toggled on FlowTier >= 3)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local SettingsController = require(
	script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("SettingsController") :: ModuleScript
)

type ParkourState = PupupomppuTypes.ParkourState

type WindLineEntry = {
	Frame: Frame,
	AngleRad: number,
	Phase: number,
	Speed: number,
	BaseLength: number,
}

local WIND_LINE_POOL_SIZE = 16
-- [DEV 1] Zero-allocation radial speedlines kick in cleanly past 72 studs/s during Hyper Speed Escalation!
local WIND_SPEED_THRESHOLD = 72
local WIND_MAX_SPEED = 98
local DASH_RING_POOL_SIZE = 3
local HIDDEN_RING_CF = CFrame.new(0, -10000, 0)
local DASH_RING_TWEEN = TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()
local charJanitor = Janitor.new()

local windGui: ScreenGui? = nil
local windLines: { WindLineEntry } = {}
local dashRings: { Part } = {}
local dashRingCursor = 1

local slideSparks: ParticleEmitter? = nil
local flowAuraEmitter: ParticleEmitter? = nil
local flowTrail: Trail? = nil
local flowLight: PointLight? = nil

local activeInPupu = false
local curState: ParkourState = "Lobby"
local curSpeed = 0
local curFlowTier = 1
local initialized = false

local function buildWindLinePool()
	if windGui then
		return
	end
	local pg = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuSpeedLinesVFX"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None -- to the very edge, also beside a phone's notch
	gui.DisplayOrder = 4
	gui.Parent = pg
	windGui = gui
	globalJanitor:Add(gui)

	for i = 1, WIND_LINE_POOL_SIZE do
		local angle = ((i - 1) / WIND_LINE_POOL_SIZE) * math.pi * 2
		local line = Instance.new("Frame")
		line.Name = "WindLine_" .. tostring(i)
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Size = UDim2.fromOffset(110, 2)
		line.BackgroundColor3 = Color3.fromRGB(235, 250, 255)
		line.BackgroundTransparency = 1
		line.BorderSizePixel = 0
		line.Rotation = math.deg(angle)
		line.Visible = false
		line.Parent = gui

		local grad = Instance.new("UIGradient")
		grad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		grad.Parent = line

		table.insert(windLines, {
			Frame = line,
			AngleRad = angle,
			Phase = (i * 0.37) % 1,
			Speed = 2.4 + (i % 4) * 0.45,
			BaseLength = 95 + (i % 3) * 35,
		})
	end
end

local function attachCharacterVfx(character: Model)
	charJanitor:Cleanup()
	slideSparks = nil
	flowAuraEmitter = nil
	flowTrail = nil
	flowLight = nil

	local root = character:WaitForChild("HumanoidRootPart", 5)
	if not root or not root:IsA("BasePart") then
		return
	end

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

local function updateVfx(dt: number)
	local showWind = activeInPupu
		and curState ~= "Lobby"
		and curSpeed > WIND_SPEED_THRESHOLD
		and SettingsController.AllowsSpeedEffects()
	local intensity = if showWind
		then math.clamp(
			(curSpeed - WIND_SPEED_THRESHOLD) / (WIND_MAX_SPEED - WIND_SPEED_THRESHOLD),
			0.15,
			1.0
		)
		else 0

	for _, entry in windLines do
		if not showWind then
			if entry.Frame.Visible then
				entry.Frame.Visible = false
			end
			continue
		end

		entry.Phase = (entry.Phase + dt * entry.Speed * (0.7 + intensity * 0.9)) % 1
		local radius = 0.34 + entry.Phase * 0.28
		local cx = 0.5 + math.cos(entry.AngleRad) * radius
		local cy = 0.5 + math.sin(entry.AngleRad) * radius
		entry.Frame.Position = UDim2.fromScale(cx, cy)
		entry.Frame.Size = UDim2.fromOffset(entry.BaseLength * (0.65 + intensity * 0.8), 2)
		entry.Frame.BackgroundTransparency = math.clamp(0.92 - intensity * 0.58, 0.25, 0.96)
		entry.Frame.BackgroundColor3 = if curFlowTier >= 3
			then Color3.fromRGB(120, 255, 225)
			else Color3.fromRGB(235, 248, 255)
		entry.Frame.Visible = true
	end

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

local function buildDashRingPool()
	local folder = Instance.new("Folder")
	folder.Name = "PupuDashRingPool"
	folder.Parent = Workspace
	globalJanitor:Add(folder)

	table.clear(dashRings)
	for i = 1, DASH_RING_POOL_SIZE do
		local ring = Instance.new("Part")
		ring.Name = "DashRing_" .. tostring(i)
		ring.Shape = Enum.PartType.Cylinder
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanTouch = false
		ring.CanQuery = false
		ring.CastShadow = false
		ring.Material = Enum.Material.Neon
		ring.Color = Color3.fromRGB(64, 232, 255)
		ring.Size = Vector3.new(0.35, 3.2, 3.2)
		ring.Transparency = 1
		ring.CFrame = HIDDEN_RING_CF
		ring.Parent = folder
		dashRings[i] = ring
	end
	dashRingCursor = 1
end

local SpeedVFX = {
	Order = 53,
}

function SpeedVFX.TriggerDashBurst(origin: Vector3, direction: Vector3)
	if #dashRings == 0 then
		return
	end
	local ring = dashRings[dashRingCursor]
	dashRingCursor = (dashRingCursor % #dashRings) + 1

	local flatDir = Vector3.new(direction.X, 0, direction.Z)
	local dir = if flatDir.Magnitude > 1e-3 then flatDir.Unit else Vector3.new(0, 0, -1)
	local lookCf = CFrame.lookAt(origin - dir * 1.2, origin + dir * 4)
	-- Align Cylinder X-axis with dash direction so the sonic ring opens cleanly behind the runner!
	ring.CFrame = lookCf * CFrame.Angles(0, math.rad(90), 0)
	ring.Size = Vector3.new(0.35, 3.0, 3.0)
	ring.Transparency = 0.15

	local tw = TweenService:Create(
		ring,
		DASH_RING_TWEEN,
		{ Size = Vector3.new(0.18, 9.2, 9.2), Transparency = 1 }
	)
	tw.Completed:Once(function()
		if ring.Transparency >= 0.98 then
			ring.CFrame = HIDDEN_RING_CF
		end
	end)
	tw:Play()
end

function SpeedVFX.SetTelemetry(
	inPupuMode: boolean,
	state: ParkourState,
	speed: number,
	flowTier: number
)
	activeInPupu = inPupuMode
	curState = state
	curSpeed = speed
	curFlowTier = flowTier
end

function SpeedVFX.Init()
	if initialized then
		return
	end
	initialized = true
	buildWindLinePool()
	buildDashRingPool()
end

function SpeedVFX.Start()
	globalJanitor:Add(localPlayer.CharacterAdded:Connect(attachCharacterVfx))
	globalJanitor:Add(localPlayer.CharacterRemoving:Connect(function()
		charJanitor:Cleanup()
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
	table.clear(windLines)
	table.clear(dashRings)
end

return table.freeze(SpeedVFX)
