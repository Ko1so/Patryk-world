--!strict
-- Ambient Water, Waterfall, Lava, Toxic & Void VFX Controller (Order = 58).
-- Automatically discovers water, waterfall, river, lava, toxic, and mist parts anywhere under
-- Workspace.World (Lobby, Space Launch Terrace, and all 10 Escape Track biomes) without editing
-- saved world geometry. Designed for locked 60 FPS on PC & Mobile:
--   * Layered scrolling Textures on waterfalls, rivers, pools, lava flows & toxic puddles
--   * Animated 3D foam streaks, bubbling foam clusters & drifting river/harbor mist
--   * Distance-culled ParticleEmitters (waterfall mist/spray, rising lava heat steam, glowing
--     embers, lava bubble pops, toxic acid fumes & phantom wisps)
--   * Respects SettingsController "LowDetail" (disables heavy particles while keeping subtle flow)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local SettingsController = require(
	ClientRoot:WaitForChild("Controllers"):WaitForChild("SettingsController") :: ModuleScript
)
local Theme = require(ClientRoot:WaitForChild("UI"):WaitForChild("CartoonUiTheme") :: ModuleScript)

type LiquidKind = "Water" | "Lava" | "Toxic" | "Void"

type ScrollEntry = {
	Part: BasePart,
	TexA: Texture,
	TexB: Texture?,
	SpeedU: number,
	SpeedV: number,
	SpeedB: number,
	TileU: number,
	TileV: number,
	TileB: number,
	OriginPos: Vector3,
	MaxDistSq: number,
}

type FallRibbonEntry = {
	SourcePart: BasePart,
	Ribbon: Part,
	OriginPos: Vector3,
	BaseCFrame: CFrame,
	LocalOffset: Vector3,
	FallHeight: number,
	RibbonLen: number,
	RibbonThick: number,
	RibbonWidth: number,
	Speed: number,
	Phase: number,
	MaxDistSq: number,
}

type PulseEntry = {
	Part: BasePart,
	BaseColor: Color3,
	PeakColor: Color3,
	Speed: number,
	Phase: number,
}

type StreakEntry = {
	Part: BasePart,
	BaseTransparency: number,
	Speed: number,
	Phase: number,
}

type FoamEntry = {
	Part: BasePart,
	BaseCFrame: CFrame,
	BaseSize: Vector3,
	AmpY: number,
	AmpScale: number,
	Speed: number,
	Phase: number,
}

type MistEntry = {
	Part: BasePart,
	BaseCFrame: CFrame,
	BaseTransparency: number,
	DriftX: number,
	DriftY: number,
	Speed: number,
	Phase: number,
}

type EmitterEntry = {
	Part: BasePart,
	Emitter: ParticleEmitter,
	MaxDistSq: number,
	OriginPos: Vector3,
}

local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"
local SPARK_TEX = "rbxasset://textures/particles/sparkles_main.dds"
local STRIPE_TEX = Theme.Assets.StripeTile
local STUD_TEX = Theme.Assets.StudTile

local SCROLL_LOD_DIST = 280
local SCROLL_LOD_DIST_SQ = SCROLL_LOD_DIST * SCROLL_LOD_DIST
local PARTICLE_LOD_DIST = 230
local FOAM_LOD_DIST = 210
local FOAM_LOD_DIST_SQ = FOAM_LOD_DIST * FOAM_LOD_DIST
local LOD_REFRESH_SECONDS = 0.25

local WHITE = Color3.fromRGB(255, 255, 255)
local WATER_FOAM = Color3.fromRGB(238, 252, 255)
local WATER_AQUA = Color3.fromRGB(130, 238, 255)
local WATER_SPRAY = Color3.fromRGB(178, 242, 255)
local LAVA_HOT = Color3.fromRGB(255, 242, 134)
local LAVA_EMBER = Color3.fromRGB(255, 138, 36)
local LAVA_STEAM_BRIGHT = Color3.fromRGB(255, 206, 134)
local LAVA_SMOKE_WARM = Color3.fromRGB(255, 134, 62)
local LAVA_SMOKE_DARK = Color3.fromRGB(162, 92, 76)
local TOXIC_GLOW = Color3.fromRGB(146, 255, 86)
local TOXIC_FUME = Color3.fromRGB(92, 224, 68)
local VOID_GLOW = Color3.fromRGB(204, 128, 255)
local PHANTOM_GLOW = Color3.fromRGB(94, 255, 214)

local janitor = Janitor.new()
local worldJanitor = Janitor.new()

local processedParts: { [BasePart]: boolean } = {}
local createdInstances: { [BasePart]: { Instance } } = {}
local scrollEntries: { ScrollEntry } = {}
local ribbonEntries: { FallRibbonEntry } = {}
local pulseEntries: { PulseEntry } = {}
local streakEntries: { StreakEntry } = {}
local foamEntries: { FoamEntry } = {}
local mistEntries: { MistEntry } = {}
local emitterEntries: { EmitterEntry } = {}

local lowDetailEnabled = false
local animClock = 0
local lodAccum = 0
local initialized = false

local EnvironmentMotionController = {
	Order = 58,
}

local function trackCreated(part: BasePart, inst: Instance)
	local bucket = createdInstances[part]
	if not bucket then
		bucket = {}
		createdInstances[part] = bucket
	end
	table.insert(bucket, inst)
end

-- Deterministic hash from world position so adjacent foam/streaks never pulse in lockstep
local function phaseFromPos(pos: Vector3): number
	return (pos.X * 0.17 + pos.Y * 0.11 + pos.Z * 0.13) % (math.pi * 2)
end

-- Finds which local face of `part` points closest to world +Y (handles upright rotated Cylinders!)
local function getWorldUpFace(part: BasePart): Enum.NormalId
	local cf = part.CFrame
	local candidates: { { Face: Enum.NormalId, Dot: number } } = {
		{ Face = Enum.NormalId.Top, Dot = cf.UpVector.Y },
		{ Face = Enum.NormalId.Bottom, Dot = -cf.UpVector.Y },
		{ Face = Enum.NormalId.Right, Dot = cf.RightVector.Y },
		{ Face = Enum.NormalId.Left, Dot = -cf.RightVector.Y },
		{ Face = Enum.NormalId.Front, Dot = cf.LookVector.Y },
		{ Face = Enum.NormalId.Back, Dot = -cf.LookVector.Y },
	}
	local bestFace = Enum.NormalId.Top
	local bestDot = -2
	for _, entry in candidates do
		if entry.Dot > bestDot then
			bestDot = entry.Dot
			bestFace = entry.Face
		end
	end
	return bestFace
end

-- Finds the two broad vertical faces of a waterfall slab so scrolling textures wrap both visible sides
local function getBroadSideFaces(part: BasePart): { Enum.NormalId }
	local size = part.Size
	if size.X <= size.Z then
		return { Enum.NormalId.Left, Enum.NormalId.Right }
	end
	return { Enum.NormalId.Front, Enum.NormalId.Back }
end

local function classifyLiquidColor(name: string, color: Color3): LiquidKind
	local lower = string.lower(name)
	if string.find(lower, "lava", 1, true) or string.find(lower, "magma", 1, true) then
		return "Lava"
	end
	if
		string.find(lower, "toxic", 1, true)
		or string.find(lower, "sludge", 1, true)
		or string.find(lower, "nuclear", 1, true)
	then
		return "Toxic"
	end
	if string.find(lower, "hell", 1, true) then
		return "Lava"
	end
	if string.find(lower, "shadow", 1, true) or string.find(lower, "phantom", 1, true) then
		return "Void"
	end
	-- Color-based detection for generic WallFallSheet / WallFallPoolTop / GroundRiver parts
	local r, g, b = color.R, color.G, color.B
	if r > 0.72 and r > b * 2.1 and g < 0.65 then
		return "Lava"
	end
	if g > 0.52 and g > r * 1.35 and g > b * 1.35 then
		return "Toxic"
	end
	if (r > 0.32 and b > 0.48 and g < 0.25) or (r < 0.16 and g > 0.32 and b < 0.42) then
		return "Void"
	end
	return "Water"
end

local function addTexture(
	part: BasePart,
	face: Enum.NormalId,
	image: string,
	color: Color3,
	transparency: number,
	tileU: number,
	tileV: number
): Texture
	local tex = Instance.new("Texture")
	tex.Name = "EnvFlowTex_" .. face.Name
	tex.Face = face
	tex.Texture = image
	tex.Color3 = color
	tex.Transparency = transparency
	tex.StudsPerTileU = tileU
	tex.StudsPerTileV = tileV
	tex.Parent = part
	trackCreated(part, tex)
	return tex
end

local function addEmitter(
	part: BasePart,
	parentInst: Instance,
	config: {
		Name: string,
		Texture: string,
		Color: ColorSequence,
		Size: NumberSequence,
		Transparency: NumberSequence,
		Lifetime: NumberRange,
		Rate: number,
		Speed: NumberRange,
		SpreadAngle: Vector2,
		Acceleration: Vector3,
		Drag: number?,
		RotSpeed: NumberRange?,
		LightEmission: number?,
		LightInfluence: number?,
		EmissionDirection: Enum.NormalId?,
		MaxDistSq: number?,
	}
): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = config.Name
	emitter.Texture = config.Texture
	emitter.Color = config.Color
	emitter.Size = config.Size
	emitter.Transparency = config.Transparency
	emitter.Lifetime = config.Lifetime
	emitter.Rate = config.Rate
	emitter.Speed = config.Speed
	emitter.SpreadAngle = config.SpreadAngle
	emitter.Acceleration = config.Acceleration
	emitter.Drag = config.Drag or 0
	emitter.RotSpeed = config.RotSpeed or NumberRange.new(-30, 30)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.LightEmission = config.LightEmission or 0
	emitter.LightInfluence = if config.LightInfluence ~= nil then config.LightInfluence else 0.7
	emitter.EmissionDirection = config.EmissionDirection or Enum.NormalId.Top
	emitter.Enabled = false
	emitter.Parent = parentInst
	trackCreated(part, emitter)

	local halfSpan = math.max(part.Size.X, part.Size.Y, part.Size.Z) * 0.5
	local defaultDist = PARTICLE_LOD_DIST + halfSpan
	table.insert(emitterEntries, {
		Part = part,
		Emitter = emitter,
		MaxDistSq = config.MaxDistSq or (defaultDist * defaultDist),
		OriginPos = part.Position,
	})
	return emitter
end

local function addWaterfallParticles(part: BasePart, kind: LiquidKind)
	-- Push the splash attachment slightly outward toward the river/center so mist billows in front of the cliff
	local pushX = 0
	local pushZ = 0
	if part.Size.X <= part.Size.Z then
		local towardCenterX = if part.Position.X < 0 then 1 else -1
		pushX = towardCenterX * (part.Size.X * 0.5 + 1.6)
	else
		local towardCenterZ = if part.Position.Z < 0 then 1 else -1
		pushZ = towardCenterZ * (part.Size.Z * 0.5 + 1.6)
	end
	local bottomAtt = Instance.new("Attachment")
	bottomAtt.Name = "EnvFallSplashAtt"
	bottomAtt.Position = Vector3.new(pushX, -part.Size.Y * 0.46, pushZ)
	bottomAtt.Parent = part
	trackCreated(part, bottomAtt)

	local widthScale = math.clamp(math.max(part.Size.X, part.Size.Z) / 13, 0.8, 2.2)

	if kind == "Lava" then
		-- Rich rising glowing heat steam + embers from the lavafall base
		addEmitter(part, bottomAtt, {
			Name = "LavaFallSteam",
			Texture = SMOKE_TEX,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, LAVA_STEAM_BRIGHT),
				ColorSequenceKeypoint.new(0.4, LAVA_SMOKE_WARM),
				ColorSequenceKeypoint.new(1, LAVA_SMOKE_DARK),
			}),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 3.0 * widthScale),
				NumberSequenceKeypoint.new(0.55, 7.6 * widthScale),
				NumberSequenceKeypoint.new(1, 11.2 * widthScale),
			}),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.16, 0.24),
				NumberSequenceKeypoint.new(0.7, 0.54),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Lifetime = NumberRange.new(2.0, 3.4),
			Rate = math.round(16 * widthScale),
			Speed = NumberRange.new(8, 15),
			SpreadAngle = Vector2.new(44, 44),
			Acceleration = Vector3.new(0, 4.5, 0),
			Drag = 0.4,
			LightEmission = 0.58,
			LightInfluence = 0.35,
			EmissionDirection = Enum.NormalId.Top,
		})
		addEmitter(part, bottomAtt, {
			Name = "LavaFallEmbers",
			Texture = SPARK_TEX,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, LAVA_HOT),
				ColorSequenceKeypoint.new(0.5, LAVA_EMBER),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 42, 16)),
			}),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.95),
				NumberSequenceKeypoint.new(0.65, 0.52),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.02),
				NumberSequenceKeypoint.new(0.8, 0.2),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Lifetime = NumberRange.new(1.6, 2.8),
			Rate = math.round(22 * widthScale),
			Speed = NumberRange.new(13, 25),
			SpreadAngle = Vector2.new(48, 48),
			Acceleration = Vector3.new(0, 6.5, 0),
			Drag = 0.35,
			RotSpeed = NumberRange.new(-140, 140),
			LightEmission = 1,
			LightInfluence = 0,
			EmissionDirection = Enum.NormalId.Top,
		})
		return
	end

	local mistColor = if kind == "Toxic"
		then TOXIC_FUME
		elseif kind == "Void" then VOID_GLOW
		else WHITE
	local sprayColor = if kind == "Toxic"
		then TOXIC_GLOW
		elseif kind == "Void" then PHANTOM_GLOW
		else WATER_SPRAY
	local emitGlow = if kind == "Water" then 0.65 else 0.85

	-- Lush crisp white splash mist billowing at the waterfall base
	addEmitter(part, bottomAtt, {
		Name = "WaterfallMist",
		Texture = SMOKE_TEX,
		Color = ColorSequence.new(mistColor, WATER_FOAM),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2.6 * widthScale),
			NumberSequenceKeypoint.new(0.5, 6.2 * widthScale),
			NumberSequenceKeypoint.new(1, 9.0 * widthScale),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.16, 0.16),
			NumberSequenceKeypoint.new(0.68, 0.48),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(1.3, 2.4),
		Rate = math.round(18 * widthScale),
		Speed = NumberRange.new(4.5, 9.5),
		SpreadAngle = Vector2.new(66, 66),
		Acceleration = Vector3.new(0, 2.2, 0),
		Drag = 0.75,
		LightEmission = emitGlow,
		LightInfluence = if kind == "Water" then 0.25 else 0.15,
		EmissionDirection = Enum.NormalId.Top,
	})
	-- Energetic arcing white-aqua splash droplets
	addEmitter(part, bottomAtt, {
		Name = "WaterfallSpray",
		Texture = SPARK_TEX,
		Color = ColorSequence.new(WHITE, sprayColor),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.92),
			NumberSequenceKeypoint.new(0.65, 0.55),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.04),
			NumberSequenceKeypoint.new(0.75, 0.22),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(0.75, 1.3),
		Rate = math.round(24 * widthScale),
		Speed = NumberRange.new(11, 21),
		SpreadAngle = Vector2.new(56, 56),
		Acceleration = Vector3.new(0, -28, 0),
		Drag = 0.18,
		LightEmission = if kind == "Water" then 0.65 else 0.95,
		LightInfluence = if kind == "Water" then 0.2 else 0,
		EmissionDirection = Enum.NormalId.Top,
	})
end

local function attachFallRibbons(part: BasePart, kind: LiquidKind)
	local fallH = part.Size.Y
	if fallH < 6 then
		return
	end
	local broadZ = part.Size.X <= part.Size.Z
	local span = if broadZ then part.Size.Z else part.Size.X
	local thick = if broadZ then part.Size.X else part.Size.Z
	local towardSide = if broadZ
		then (if part.Position.X < 0 then 1 else -1)
		else (if part.Position.Z < 0 then 1 else -1)

	local ribbonColor = if kind == "Lava"
		then LAVA_HOT
		elseif kind == "Toxic" then TOXIC_GLOW
		elseif kind == "Void" then VOID_GLOW
		else WHITE
	local ribbonSpeed = if kind == "Lava" then 14 elseif kind == "Toxic" then 17 else 24
	local ribbonLen = math.clamp(fallH * 0.24, 3.2, 8.5)
	local ribbonWidth = math.clamp(span * 0.12, 0.65, 1.55)
	local halfSpan = math.max(part.Size.X, part.Size.Y, part.Size.Z) * 0.5
	local maxDist = FOAM_LOD_DIST + halfSpan
	local maxDistSq = maxDist * maxDist

	local lanes = { -0.32, 0, 0.32 }
	for i, frac in lanes do
		local ribbon = Instance.new("Part")
		ribbon.Name = "EnvFallRibbon_" .. tostring(i)
		ribbon.Anchored = true
		ribbon.CanCollide = false
		ribbon.CanQuery = false
		ribbon.CanTouch = false
		ribbon.CastShadow = false
		ribbon.Material = Enum.Material.Neon
		ribbon.Color = ribbonColor
		ribbon.Transparency = if kind == "Lava" then 0.22 else 0.28
		ribbon.Size = if broadZ
			then Vector3.new(0.28, ribbonLen, ribbonWidth)
			else Vector3.new(ribbonWidth, ribbonLen, 0.28)
		ribbon.Parent = part
		trackCreated(part, ribbon)

		local lateral = frac * span
		local proud = towardSide * (thick * 0.5 + 0.16)
		local localOff = if broadZ
			then Vector3.new(proud, 0, lateral)
			else Vector3.new(lateral, 0, proud)

		table.insert(ribbonEntries, {
			SourcePart = part,
			Ribbon = ribbon,
			OriginPos = part.Position,
			BaseCFrame = part.CFrame,
			LocalOffset = localOff,
			FallHeight = fallH,
			RibbonLen = ribbonLen,
			RibbonThick = 0.28,
			RibbonWidth = ribbonWidth,
			Speed = ribbonSpeed * (0.9 + (i % 2) * 0.2),
			Phase = (phaseFromPos(part.Position) + i * 0.37) % 1,
			MaxDistSq = maxDistSq,
		})
	end
end

local function attachWaterfall(part: BasePart, kind: LiquidKind)
	local faces = getBroadSideFaces(part)
	local flowColor = if kind == "Lava"
		then LAVA_HOT
		elseif kind == "Toxic" then TOXIC_GLOW
		elseif kind == "Void" then VOID_GLOW
		else WHITE
	local flowColorB = if kind == "Lava"
		then LAVA_EMBER
		elseif kind == "Water" then WATER_AQUA
		else flowColor
	local flowSpeed = if kind == "Lava" then 11.5 elseif kind == "Toxic" then 14.0 else 22.0
	local transA = if kind == "Lava" then 0.28 else 0.26
	local transB = if kind == "Lava" then 0.46 else 0.46
	local halfSpan = math.max(part.Size.X, part.Size.Y, part.Size.Z) * 0.5
	local maxDist = SCROLL_LOD_DIST + halfSpan
	local maxDistSq = maxDist * maxDist

	for _, face in faces do
		-- High-contrast dual-speed scrolling textures for unmistakable rushing cascade motion
		local texA = addTexture(part, face, STRIPE_TEX, flowColor, transA, 6, 12)
		local texB = addTexture(part, face, STUD_TEX, flowColorB, transB, 8, 16)
		table.insert(scrollEntries, {
			Part = part,
			TexA = texA,
			TexB = texB,
			SpeedU = 0,
			SpeedV = -flowSpeed,
			SpeedB = -flowSpeed * 0.58,
			TileU = 6,
			TileV = 12,
			TileB = 16,
			OriginPos = part.Position,
			MaxDistSq = maxDistSq,
		})
	end

	attachFallRibbons(part, kind)

	if kind == "Lava" then
		table.insert(pulseEntries, {
			Part = part,
			BaseColor = part.Color,
			PeakColor = part.Color:Lerp(LAVA_HOT, 0.45),
			Speed = 2.6,
			Phase = phaseFromPos(part.Position),
		})
	end

	addWaterfallParticles(part, kind)
end

local function attachLavaParticles(part: BasePart, areaScale: number, upFace: Enum.NormalId)
	local clamped = math.clamp(areaScale, 0.7, 3.6)
	-- Lush glowing heat steam & volcanic vapor plumes rising across the lava surface
	addEmitter(part, part, {
		Name = "LavaHeatSteam",
		Texture = SMOKE_TEX,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, LAVA_STEAM_BRIGHT),
			ColorSequenceKeypoint.new(0.35, LAVA_SMOKE_WARM),
			ColorSequenceKeypoint.new(1, LAVA_SMOKE_DARK),
		}),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 3.4 * math.sqrt(clamped)),
			NumberSequenceKeypoint.new(0.55, 8.8 * math.sqrt(clamped)),
			NumberSequenceKeypoint.new(1, 13.5 * math.sqrt(clamped)),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.15, 0.26),
			NumberSequenceKeypoint.new(0.68, 0.54),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(2.4, 4.2),
		Rate = math.max(6, math.round(14 * clamped)),
		Speed = NumberRange.new(8.0, 16.0),
		SpreadAngle = Vector2.new(26, 26),
		Acceleration = Vector3.new(0, 3.6, 0),
		Drag = 0.3,
		RotSpeed = NumberRange.new(-35, 35),
		LightEmission = 0.58,
		LightInfluence = 0.35,
		EmissionDirection = upFace,
	})
	-- Rising fiery embers
	addEmitter(part, part, {
		Name = "LavaEmbers",
		Texture = SPARK_TEX,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, LAVA_HOT),
			ColorSequenceKeypoint.new(0.5, LAVA_EMBER),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(210, 38, 18)),
		}),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.95),
			NumberSequenceKeypoint.new(0.65, 0.5),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.02),
			NumberSequenceKeypoint.new(0.75, 0.18),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(1.8, 3.4),
		Rate = math.max(10, math.round(22 * clamped)),
		Speed = NumberRange.new(10.0, 22.0),
		SpreadAngle = Vector2.new(32, 32),
		Acceleration = Vector3.new(0, 5.0, 0),
		Drag = 0.25,
		RotSpeed = NumberRange.new(-150, 150),
		LightEmission = 1,
		LightInfluence = 0,
		EmissionDirection = upFace,
	})
	-- Visibly popping molten lava bubbles
	addEmitter(part, part, {
		Name = "LavaBubblePops",
		Texture = SPARK_TEX,
		Color = ColorSequence.new(LAVA_HOT, LAVA_EMBER),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.75),
			NumberSequenceKeypoint.new(0.45, 1.75),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(0.7, 0.28),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(0.6, 1.05),
		Rate = math.max(5, math.round(10 * clamped)),
		Speed = NumberRange.new(7.5, 14.0),
		SpreadAngle = Vector2.new(28, 28),
		Acceleration = Vector3.new(0, -24, 0),
		LightEmission = 1,
		LightInfluence = 0,
		EmissionDirection = upFace,
	})
end

local function attachToxicParticles(part: BasePart, areaScale: number, upFace: Enum.NormalId)
	local clamped = math.clamp(areaScale, 0.5, 2.2)
	addEmitter(part, part, {
		Name = "ToxicFumes",
		Texture = SMOKE_TEX,
		Color = ColorSequence.new(TOXIC_GLOW, TOXIC_FUME),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2.0 * math.sqrt(clamped)),
			NumberSequenceKeypoint.new(0.6, 5.2 * math.sqrt(clamped)),
			NumberSequenceKeypoint.new(1, 7.6 * math.sqrt(clamped)),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.52),
			NumberSequenceKeypoint.new(0.75, 0.78),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(2.0, 3.4),
		Rate = math.max(3, math.round(5 * clamped)),
		Speed = NumberRange.new(3.5, 7.5),
		SpreadAngle = Vector2.new(25, 25),
		Acceleration = Vector3.new(0, 2.0, 0),
		Drag = 0.4,
		LightEmission = 0.55,
		LightInfluence = 0.35,
		EmissionDirection = upFace,
	})
	addEmitter(part, part, {
		Name = "ToxicBubbles",
		Texture = SPARK_TEX,
		Color = ColorSequence.new(WHITE, TOXIC_GLOW),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.5, 0.85),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(0.8, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(0.8, 1.5),
		Rate = math.max(3, math.round(6 * clamped)),
		Speed = NumberRange.new(3.5, 7.5),
		SpreadAngle = Vector2.new(22, 22),
		Acceleration = Vector3.new(0, 1.5, 0),
		LightEmission = 0.9,
		LightInfluence = 0,
		EmissionDirection = upFace,
	})
end

local function attachVoidParticles(
	part: BasePart,
	areaScale: number,
	upFace: Enum.NormalId,
	isPhantom: boolean
)
	local clamped = math.clamp(areaScale, 0.5, 2.0)
	local mainColor = if isPhantom then PHANTOM_GLOW else VOID_GLOW
	addEmitter(part, part, {
		Name = "VoidMist",
		Texture = SMOKE_TEX,
		Color = ColorSequence.new(mainColor, part.Color),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2.5 * math.sqrt(clamped)),
			NumberSequenceKeypoint.new(0.6, 6.0 * math.sqrt(clamped)),
			NumberSequenceKeypoint.new(1, 8.8 * math.sqrt(clamped)),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.58),
			NumberSequenceKeypoint.new(0.75, 0.82),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(2.2, 3.8),
		Rate = math.max(3, math.round(4.5 * clamped)),
		Speed = NumberRange.new(3.0, 6.5),
		SpreadAngle = Vector2.new(26, 26),
		Acceleration = Vector3.new(0, 1.4, 0),
		Drag = 0.4,
		LightEmission = 0.55,
		LightInfluence = 0.25,
		EmissionDirection = upFace,
	})
end

local function attachWaterSparkles(part: BasePart, areaScale: number, upFace: Enum.NormalId)
	local clamped = math.clamp(areaScale, 0.4, 1.6)
	addEmitter(part, part, {
		Name = "WaterShimmers",
		Texture = SPARK_TEX,
		Color = ColorSequence.new(WHITE, WATER_SPRAY),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.4, 0.72),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.35, 0.22),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(0.9, 1.6),
		Rate = math.max(3, math.round(5.5 * clamped)),
		Speed = NumberRange.new(0.6, 2.0),
		SpreadAngle = Vector2.new(35, 35),
		Acceleration = Vector3.new(0, 0.8, 0),
		LightEmission = 0.6,
		LightInfluence = 0.2,
		EmissionDirection = upFace,
	})
end

local function attachSurfaceLiquid(
	part: BasePart,
	kind: LiquidKind,
	isWideRiver: boolean,
	flowDirX: number,
	flowDirZ: number
)
	local upFace = getWorldUpFace(part)
	local tileSize = if isWideRiver then 24 else 12
	local flowColor = if kind == "Lava"
		then LAVA_HOT
		elseif kind == "Toxic" then TOXIC_GLOW
		elseif kind == "Void" then VOID_GLOW
		else WATER_FOAM
	local baseSpeed = if kind == "Lava"
		then 3.4
		elseif kind == "Toxic" then 3.6
		elseif kind == "Void" then 3.8
		else 7.8
	local transA = if kind == "Lava" then 0.42 elseif kind == "Water" then 0.36 else 0.46
	local transB = if kind == "Lava" then 0.58 elseif kind == "Water" then 0.52 else 0.64
	local secondColor = if kind == "Water" then WATER_AQUA else WHITE
	local halfSpan = math.max(part.Size.X, part.Size.Y, part.Size.Z) * 0.5
	local maxDist = SCROLL_LOD_DIST + halfSpan
	local maxDistSq = maxDist * maxDist

	local texA = addTexture(part, upFace, STRIPE_TEX, flowColor, transA, tileSize, tileSize)
	local texB =
		addTexture(part, upFace, STUD_TEX, secondColor, transB, tileSize * 1.35, tileSize * 1.35)
	table.insert(scrollEntries, {
		Part = part,
		TexA = texA,
		TexB = texB,
		SpeedU = flowDirX * baseSpeed,
		SpeedV = flowDirZ * baseSpeed,
		SpeedB = baseSpeed * 0.58,
		TileU = tileSize,
		TileV = tileSize,
		TileB = tileSize * 1.35,
		OriginPos = part.Position,
		MaxDistSq = maxDistSq,
	})

	local areaScale = math.sqrt(math.max(1, part.Size.X * part.Size.Z)) / 24
	if kind == "Lava" then
		table.insert(pulseEntries, {
			Part = part,
			BaseColor = part.Color,
			PeakColor = part.Color:Lerp(LAVA_HOT, 0.36),
			Speed = 2.1,
			Phase = phaseFromPos(part.Position),
		})
		attachLavaParticles(part, areaScale, upFace)
	elseif kind == "Toxic" then
		table.insert(pulseEntries, {
			Part = part,
			BaseColor = part.Color,
			PeakColor = part.Color:Lerp(TOXIC_GLOW, 0.32),
			Speed = 2.4,
			Phase = phaseFromPos(part.Position),
		})
		attachToxicParticles(part, areaScale, upFace)
	elseif kind == "Void" then
		local isPhantom = string.find(string.lower(part.Name), "phantom", 1, true) ~= nil
		attachVoidParticles(part, areaScale, upFace, isPhantom)
	else
		attachWaterSparkles(part, areaScale, upFace)
	end
end

local function attachLavaFeature(part: BasePart)
	local upFace = getWorldUpFace(part)
	local halfSpan = math.max(part.Size.X, part.Size.Y, part.Size.Z) * 0.5
	local maxDist = SCROLL_LOD_DIST + halfSpan
	local texA = addTexture(part, upFace, STRIPE_TEX, LAVA_HOT, 0.36, 10, 10)
	table.insert(scrollEntries, {
		Part = part,
		TexA = texA,
		TexB = nil,
		SpeedU = 0,
		SpeedV = -6.5,
		SpeedB = 0,
		TileU = 10,
		TileV = 10,
		TileB = 10,
		OriginPos = part.Position,
		MaxDistSq = maxDist * maxDist,
	})
	table.insert(pulseEntries, {
		Part = part,
		BaseColor = part.Color,
		PeakColor = part.Color:Lerp(LAVA_HOT, 0.45),
		Speed = 2.8,
		Phase = phaseFromPos(part.Position),
	})
	local areaScale = math.max(0.6, math.min(1.6, part.Size.Magnitude / 26))
	attachLavaParticles(part, areaScale, upFace)
end

local function registerPart(inst: Instance)
	if not inst:IsA("BasePart") or processedParts[inst] then
		return
	end
	local name = inst.Name
	local kind: LiquidKind? = nil

	-- 1. Waterfalls & Lavafalls
	if
		name == "CascadeSheet"
		or name == "CanyonFall"
		or name == "PalaceWaterfall"
		or name == "WallFallSheet"
	then
		processedParts[inst] = true
		attachWaterfall(inst, classifyLiquidColor(name, inst.Color))
		return
	end

	-- 2. Waterfall white/glowing streaks
	if name == "CascadeStreak" or name == "PalaceWaterStreak" or name == "WallFallStreak" then
		processedParts[inst] = true
		table.insert(streakEntries, {
			Part = inst,
			BaseTransparency = inst.Transparency,
			Speed = 5.4,
			Phase = phaseFromPos(inst.Position),
		})
		return
	end

	-- 3. Waterfall base foam bubbles
	if name == "CascadeFoam" or name == "PalaceFoam" or name == "WallFallFoam" then
		processedParts[inst] = true
		table.insert(foamEntries, {
			Part = inst,
			BaseCFrame = inst.CFrame,
			BaseSize = inst.Size,
			AmpY = 0.28,
			AmpScale = 0.11,
			Speed = 3.8,
			Phase = phaseFromPos(inst.Position),
		})
		return
	end

	-- 4. Drifting river & harbor mist clouds
	if name == "RiverMist" or name == "HarborMist" then
		processedParts[inst] = true
		table.insert(mistEntries, {
			Part = inst,
			BaseCFrame = inst.CFrame,
			BaseTransparency = inst.Transparency,
			DriftX = 4.5,
			DriftY = 0.75,
			Speed = 0.55,
			Phase = phaseFromPos(inst.Position),
		})
		return
	end

	-- 5. Rivers, channels, pools, toxic puddles & ground rivers
	if name == "CanyonRiver" then
		processedParts[inst] = true
		attachSurfaceLiquid(inst, "Water", true, 1, 0.25)
		return
	end
	if name == "CascadeChannel" or name == "CanyonFallChannel" then
		processedParts[inst] = true
		local flowX = if inst.Position.X < 0 then 1 else -1
		attachSurfaceLiquid(inst, "Water", false, flowX, 0)
		return
	end
	if name == "PoolWater" or name == "PalaceBasinWater" or name == "WallFallPoolTop" then
		processedParts[inst] = true
		kind = classifyLiquidColor(name, inst.Color)
		attachSurfaceLiquid(inst, kind :: LiquidKind, false, 0.45, 0.45)
		return
	end
	if name == "ToxicPuddle" or name == "OutfallSludge" then
		processedParts[inst] = true
		attachSurfaceLiquid(inst, "Toxic", false, 0.4, 0.4)
		return
	end
	if string.sub(name, -12) == "_GroundRiver" then
		processedParts[inst] = true
		kind = classifyLiquidColor(name, inst.Color)
		attachSurfaceLiquid(inst, kind :: LiquidKind, true, 0, -1)
		return
	end

	-- 6. Volcano lava streams & Hell wall lava seams
	if name == "VolcanoLava" or name == "HellLavaSeam" then
		processedParts[inst] = true
		attachLavaFeature(inst)
		return
	end
end

local function unregisterPart(inst: Instance)
	if not inst:IsA("BasePart") or not processedParts[inst] then
		return
	end
	processedParts[inst] = nil
	local bucket = createdInstances[inst]
	if bucket then
		for _, item in bucket do
			item:Destroy()
		end
		createdInstances[inst] = nil
	end
end

local function pruneDestroyed()
	for i = #scrollEntries, 1, -1 do
		if scrollEntries[i].Part.Parent == nil then
			table.remove(scrollEntries, i)
		end
	end
	for i = #ribbonEntries, 1, -1 do
		if ribbonEntries[i].SourcePart.Parent == nil or ribbonEntries[i].Ribbon.Parent == nil then
			table.remove(ribbonEntries, i)
		end
	end
	for i = #pulseEntries, 1, -1 do
		if pulseEntries[i].Part.Parent == nil then
			table.remove(pulseEntries, i)
		end
	end
	for i = #streakEntries, 1, -1 do
		if streakEntries[i].Part.Parent == nil then
			table.remove(streakEntries, i)
		end
	end
	for i = #foamEntries, 1, -1 do
		if foamEntries[i].Part.Parent == nil then
			table.remove(foamEntries, i)
		end
	end
	for i = #mistEntries, 1, -1 do
		if mistEntries[i].Part.Parent == nil then
			table.remove(mistEntries, i)
		end
	end
	for i = #emitterEntries, 1, -1 do
		if emitterEntries[i].Part.Parent == nil or emitterEntries[i].Emitter.Parent == nil then
			table.remove(emitterEntries, i)
		end
	end
end

local function updateEmitterLod(camPos: Vector3)
	for _, entry in emitterEntries do
		if entry.Part.Parent == nil or entry.Emitter.Parent == nil then
			continue
		end
		if lowDetailEnabled then
			entry.Emitter.Enabled = false
		else
			local delta = entry.OriginPos - camPos
			local distSq = delta.X * delta.X + delta.Y * delta.Y + delta.Z * delta.Z
			entry.Emitter.Enabled = distSq <= entry.MaxDistSq
		end
	end
end

local function stepFrame(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local camPos = camera.CFrame.Position
	animClock += dt
	lodAccum += dt

	if lodAccum >= LOD_REFRESH_SECONDS then
		lodAccum = 0
		pruneDestroyed()
		updateEmitterLod(camPos)
	end

	-- 1. Scroll nearby liquid textures (cheap UV offset updates only)
	for _, entry in scrollEntries do
		if entry.Part.Parent == nil then
			continue
		end
		local d = entry.OriginPos - camPos
		if d.X * d.X + d.Y * d.Y + d.Z * d.Z > entry.MaxDistSq then
			continue
		end
		if entry.SpeedU ~= 0 then
			entry.TexA.OffsetStudsU = (entry.TexA.OffsetStudsU + entry.SpeedU * dt) % entry.TileU
		end
		if entry.SpeedV ~= 0 then
			entry.TexA.OffsetStudsV = (entry.TexA.OffsetStudsV + entry.SpeedV * dt) % entry.TileV
		end
		if entry.TexB then
			if entry.SpeedV ~= 0 then
				entry.TexB.OffsetStudsV = (entry.TexB.OffsetStudsV + entry.SpeedB * dt)
					% entry.TileB
			else
				entry.TexB.OffsetStudsU = (entry.TexB.OffsetStudsU + entry.SpeedB * dt)
					% entry.TileB
			end
		end
	end

	-- 1b. Slide falling foam/magma ribbons continuously down every waterfall face
	for _, entry in ribbonEntries do
		if entry.SourcePart.Parent == nil or entry.Ribbon.Parent == nil then
			continue
		end
		local d = entry.OriginPos - camPos
		if d.X * d.X + d.Y * d.Y + d.Z * d.Z > entry.MaxDistSq then
			continue
		end
		local travel = math.max(1, entry.FallHeight - entry.RibbonLen)
		local progress = (entry.Phase + animClock * (entry.Speed / entry.FallHeight)) % 1
		local localY = (travel * 0.5) - progress * travel
		-- Soft fade-in at top lip and fade-out into splash foam at bottom
		local edgeFade = math.min(progress * 5, (1 - progress) * 5, 1)
		entry.Ribbon.Transparency = 1 - 0.72 * edgeFade
		entry.Ribbon.CFrame = entry.BaseCFrame
			* CFrame.new(entry.LocalOffset.X, localY, entry.LocalOffset.Z)
	end

	if lowDetailEnabled then
		return
	end

	-- 2. Subtle heat/radioactive glow pulse on lava & toxic surfaces
	for _, entry in pulseEntries do
		if entry.Part.Parent == nil then
			continue
		end
		local d = entry.Part.Position - camPos
		if d.X * d.X + d.Y * d.Y + d.Z * d.Z > SCROLL_LOD_DIST_SQ then
			continue
		end
		local alpha = 0.5 + 0.5 * math.sin(animClock * entry.Speed + entry.Phase)
		entry.Part.Color = entry.BaseColor:Lerp(entry.PeakColor, alpha)
	end

	-- 3. Animated waterfall foam streaks (shimmering falling transparency)
	for _, entry in streakEntries do
		if entry.Part.Parent == nil then
			continue
		end
		local d = entry.Part.Position - camPos
		if d.X * d.X + d.Y * d.Y + d.Z * d.Z > FOAM_LOD_DIST_SQ then
			continue
		end
		local wave = 0.5 + 0.5 * math.sin(animClock * entry.Speed + entry.Phase)
		entry.Part.Transparency = math.clamp(entry.BaseTransparency + 0.38 * wave, 0, 0.85)
	end

	-- 4. Bubbling waterfall base foam & drifting mist clouds
	for _, entry in foamEntries do
		if entry.Part.Parent == nil then
			continue
		end
		local d = entry.BaseCFrame.Position - camPos
		if d.X * d.X + d.Y * d.Y + d.Z * d.Z > FOAM_LOD_DIST_SQ then
			continue
		end
		local wave = math.sin(animClock * entry.Speed + entry.Phase)
		local scale = 1 + entry.AmpScale * wave
		entry.Part.Size = entry.BaseSize * scale
		entry.Part.CFrame = entry.BaseCFrame * CFrame.new(0, entry.AmpY * wave, 0)
	end

	for _, entry in mistEntries do
		if entry.Part.Parent == nil then
			continue
		end
		local d = entry.BaseCFrame.Position - camPos
		if d.X * d.X + d.Y * d.Y + d.Z * d.Z > SCROLL_LOD_DIST_SQ then
			continue
		end
		local wave = math.sin(animClock * entry.Speed + entry.Phase)
		entry.Part.CFrame = entry.BaseCFrame
			* CFrame.new(
				entry.DriftX * wave,
				entry.DriftY * math.cos(animClock * entry.Speed + entry.Phase),
				0
			)
		entry.Part.Transparency = math.clamp(entry.BaseTransparency + 0.14 * wave, 0.25, 0.85)
	end
end

local function bindWorld(world: Instance)
	worldJanitor:Cleanup()
	for _, desc in world:GetDescendants() do
		registerPart(desc)
	end
	worldJanitor:Add(world.DescendantAdded:Connect(registerPart))
	worldJanitor:Add(world.DescendantRemoving:Connect(unregisterPart))
end

function EnvironmentMotionController.Init()
	if initialized then
		return
	end
	initialized = true
	SettingsController.Observe("LowDetail", function(value: any)
		lowDetailEnabled = value == true
		local camera = Workspace.CurrentCamera
		if camera then
			updateEmitterLod(camera.CFrame.Position)
		end
	end)
end

function EnvironmentMotionController.Start()
	local world = Workspace:FindFirstChild("World")
	if world then
		bindWorld(world)
	end
	janitor:Add(Workspace.ChildAdded:Connect(function(child: Instance)
		if child.Name == "World" then
			bindWorld(child)
		end
	end))
	janitor:Add(RunService.RenderStepped:Connect(stepFrame))
end

function EnvironmentMotionController.Cleanup()
	janitor:Cleanup()
	worldJanitor:Cleanup()
	for part, bucket in createdInstances do
		for _, item in bucket do
			item:Destroy()
		end
		createdInstances[part] = nil
	end
	table.clear(processedParts)
	table.clear(scrollEntries)
	table.clear(ribbonEntries)
	table.clear(pulseEntries)
	table.clear(streakEntries)
	table.clear(foamEntries)
	table.clear(mistEntries)
	table.clear(emitterEntries)
end

return table.freeze(EnvironmentMotionController)
