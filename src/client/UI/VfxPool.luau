--!strict

local TweenService = game:GetService("TweenService")

export type VfxKind =
	"Hit"
	| "Disruption"
	| "Slip"
	| "BossAttack"
	| "Purchase"
	| "Victory"
	| "Boost"

type VfxSpec = {
	Color: Color3,
	SecondaryColor: Color3,
	ParticleCount: number,
	ParticleSpeed: NumberRange,
	RingStartSize: Vector3,
	RingEndSize: Vector3,
	RingDuration: number,
	LightRange: number,
	LightBrightness: number,
}

type PoolSlot = {
	Anchor: Part,
	Emitter: ParticleEmitter,
	Ring: Part,
	Light: PointLight,
	Generation: number,
}

local POOL_SIZE = 10
local HIDDEN_CFRAME = CFrame.new(0, -5000, 0)

local VFX_SPECS: { [VfxKind]: VfxSpec } = table.freeze({
	Hit = table.freeze({
		Color = Color3.fromRGB(255, 168, 56),
		SecondaryColor = Color3.fromRGB(255, 232, 120),
		ParticleCount = 12,
		ParticleSpeed = NumberRange.new(10, 22),
		RingStartSize = Vector3.new(0.2, 1.2, 1.2),
		RingEndSize = Vector3.new(0.15, 6.0, 6.0),
		RingDuration = 0.24,
		LightRange = 12,
		LightBrightness = 2.2,
	}),
	Disruption = table.freeze({
		Color = Color3.fromRGB(255, 76, 88),
		SecondaryColor = Color3.fromRGB(255, 142, 72),
		ParticleCount = 18,
		ParticleSpeed = NumberRange.new(12, 26),
		RingStartSize = Vector3.new(0.25, 1.6, 1.6),
		RingEndSize = Vector3.new(0.18, 9.5, 9.5),
		RingDuration = 0.32,
		LightRange = 16,
		LightBrightness = 2.8,
	}),
	Slip = table.freeze({
		Color = Color3.fromRGB(255, 224, 68),
		SecondaryColor = Color3.fromRGB(255, 174, 42),
		ParticleCount = 14,
		ParticleSpeed = NumberRange.new(8, 18),
		RingStartSize = Vector3.new(0.2, 1.4, 1.4),
		RingEndSize = Vector3.new(0.14, 7.2, 7.2),
		RingDuration = 0.3,
		LightRange = 12,
		LightBrightness = 2.0,
	}),
	BossAttack = table.freeze({
		Color = Color3.fromRGB(220, 62, 255),
		SecondaryColor = Color3.fromRGB(255, 72, 118),
		ParticleCount = 20,
		ParticleSpeed = NumberRange.new(14, 30),
		RingStartSize = Vector3.new(0.3, 2.2, 2.2),
		RingEndSize = Vector3.new(0.2, 12.0, 12.0),
		RingDuration = 0.36,
		LightRange = 20,
		LightBrightness = 3.2,
	}),
	Purchase = table.freeze({
		Color = Color3.fromRGB(56, 224, 255),
		SecondaryColor = Color3.fromRGB(255, 212, 72),
		ParticleCount = 18,
		ParticleSpeed = NumberRange.new(10, 20),
		RingStartSize = Vector3.new(0.22, 1.5, 1.5),
		RingEndSize = Vector3.new(0.16, 8.2, 8.2),
		RingDuration = 0.34,
		LightRange = 16,
		LightBrightness = 2.6,
	}),
	Victory = table.freeze({
		Color = Color3.fromRGB(255, 212, 56),
		SecondaryColor = Color3.fromRGB(72, 240, 148),
		ParticleCount = 28,
		ParticleSpeed = NumberRange.new(14, 32),
		RingStartSize = Vector3.new(0.3, 2.0, 2.0),
		RingEndSize = Vector3.new(0.2, 15.0, 15.0),
		RingDuration = 0.48,
		LightRange = 24,
		LightBrightness = 3.5,
	}),
	Boost = table.freeze({
		Color = Color3.fromRGB(56, 212, 255),
		SecondaryColor = Color3.fromRGB(168, 245, 255),
		ParticleCount = 14,
		ParticleSpeed = NumberRange.new(10, 24),
		RingStartSize = Vector3.new(0.2, 1.4, 1.4),
		RingEndSize = Vector3.new(0.14, 7.6, 7.6),
		RingDuration = 0.28,
		LightRange = 14,
		LightBrightness = 2.4,
	}),
})

local container: Folder? = nil
local slots: { PoolSlot } = {}
local nextSlotIndex = 1
local totalPlayed = 0

local function ensureContainerParent()
	if not container then
		return
	end
	local targetParent: Instance = workspace.CurrentCamera or workspace
	if container.Parent ~= targetParent then
		container.Parent = targetParent
	end
end

local VfxPool = {}

function VfxPool.Init()
	if container then
		ensureContainerParent()
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "_FeedbackVfxPool"
	folder.Parent = workspace.CurrentCamera or workspace
	container = folder

	table.clear(slots)
	for i = 1, POOL_SIZE do
		local anchor = Instance.new("Part")
		anchor.Name = string.format("VfxAnchor_%d", i)
		anchor.Size = Vector3.new(0.5, 0.5, 0.5)
		anchor.Transparency = 1
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor.CastShadow = false
		anchor.CFrame = HIDDEN_CFRAME
		anchor.Parent = folder

		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "BurstEmitter"
		emitter.Enabled = false
		emitter.Rate = 0
		emitter.Lifetime = NumberRange.new(0.26, 0.55)
		emitter.Speed = NumberRange.new(10, 22)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Drag = 4.5
		emitter.LightEmission = 0.85
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.72),
			NumberSequenceKeypoint.new(0.6, 0.42),
			NumberSequenceKeypoint.new(1, 0),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.75, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Parent = anchor

		local light = Instance.new("PointLight")
		light.Name = "FlashLight"
		light.Enabled = false
		light.Range = 14
		light.Brightness = 0
		light.Parent = anchor

		local ring = Instance.new("Part")
		ring.Name = string.format("VfxRing_%d", i)
		ring.Shape = Enum.PartType.Cylinder
		ring.Material = Enum.Material.Neon
		ring.Size = Vector3.new(0.2, 1.4, 1.4)
		ring.Transparency = 1
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.CastShadow = false
		ring.CFrame = HIDDEN_CFRAME
		ring.Parent = folder

		table.insert(slots, {
			Anchor = anchor,
			Emitter = emitter,
			Ring = ring,
			Light = light,
			Generation = 0,
		})
	end
end

function VfxPool.Play(kind: VfxKind, worldPosition: Vector3)
	if #slots == 0 then
		VfxPool.Init()
	end
	if #slots == 0 then
		return
	end

	ensureContainerParent()

	local spec = VFX_SPECS[kind] or VFX_SPECS.Hit
	local slot = slots[nextSlotIndex]
	nextSlotIndex = (nextSlotIndex % #slots) + 1
	slot.Generation += 1
	local playGen = slot.Generation
	totalPlayed += 1

	-- Position pooled anchor and emit particles without any Instance.new/Destroy
	slot.Anchor.CFrame = CFrame.new(worldPosition)
	slot.Emitter.Color = ColorSequence.new(spec.Color, spec.SecondaryColor)
	slot.Emitter.Speed = spec.ParticleSpeed
	slot.Emitter:Emit(spec.ParticleCount)

	-- Brief flash light
	slot.Light.Color = spec.Color
	slot.Light.Range = spec.LightRange
	slot.Light.Brightness = spec.LightBrightness
	slot.Light.Enabled = true

	-- Expanding neon ring pop (horizontal cylinder oriented along Y axis)
	slot.Ring.Color = spec.Color
	slot.Ring.Size = spec.RingStartSize
	slot.Ring.Transparency = 0.18
	slot.Ring.CFrame = CFrame.new(worldPosition) * CFrame.Angles(0, 0, math.rad(90))

	local ringTween = TweenService:Create(
		slot.Ring,
		TweenInfo.new(spec.RingDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = spec.RingEndSize,
			Transparency = 1,
		}
	)
	ringTween.Completed:Once(function()
		if slot.Generation == playGen then
			slot.Ring.CFrame = HIDDEN_CFRAME
		end
	end)
	ringTween:Play()

	task.delay(0.14, function()
		if slot.Generation == playGen then
			slot.Light.Enabled = false
		end
	end)

	task.delay(0.65, function()
		if slot.Generation == playGen then
			slot.Anchor.CFrame = HIDDEN_CFRAME
		end
	end)
end

function VfxPool.GetPoolSize(): number
	return #slots
end

function VfxPool.GetTotalPlayed(): number
	return totalPlayed
end

function VfxPool.Destroy()
	for _, slot in slots do
		slot.Generation += 1
	end
	table.clear(slots)
	if container then
		container:Destroy()
		container = nil
	end
	nextSlotIndex = 1
end

return table.freeze(VfxPool)
