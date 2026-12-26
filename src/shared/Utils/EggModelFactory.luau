--!strict
-- Shared 3D Egg Model Factory (M10-22)
-- Builds 5 unmistakable, stylized multi-part 3D egg models (one per EggRarity):
--   - Common:    Cloud Egg (plump sky-blue ovoid, fluffy cloud nest, dewdrop spots & cloud tuft)
--   - Rare:      Emerald Sky Egg (faceted emerald geode ovoid, angled crystal shards, vine band & crystal crown)
--   - Epic:      Storm Volt Egg (cyber-violet ovoid, twin jagged lightning bolt fins, tilted plasma ring & Tesla horns)
--   - Legendary: Sunburst Gold Egg (metallic gold ovoid, royal ruby crown, sunburst wing-rays & diamond belt)
--   - Mythic:    Prismatic Mythic Egg (cosmic iridescent ovoid, twin interlocking gyro rings, cosmic wings & star halo)
-- Works identically on Server (Carried/Sky/Dropped/Incubator) and Client (3D Hatching ViewportFrame).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity

export type EggBuildOptions = {
	Scale: number?,
	CFrame: CFrame?,
	Anchored: boolean?,
	AllowTouch: boolean?,
	IsCarried: boolean?,
	IncludeGlow: boolean?,
	Name: string?,
}

export type EggSubPartOffset = {
	Part: BasePart,
	Offset: CFrame,
}

export type BuiltEgg = {
	Model: Model,
	Core: Part,
	SubParts: { EggSubPartOffset },
}

type BuilderCtx = {
	Model: Model,
	Core: Part,
	BaseCf: CFrame,
	Scale: number,
	Anchored: boolean,
	IsCarried: boolean,
	SubParts: { EggSubPartOffset },
}

local function scaleCFrame(cf: CFrame, s: number): CFrame
	local p = cf.Position * s
	return CFrame.new(p) * cf.Rotation
end

local function addPart(
	ctx: BuilderCtx,
	name: string,
	size: Vector3,
	localCf: CFrame,
	color: Color3,
	material: Enum.Material?,
	meshType: Enum.MeshType?,
	transparency: number?
): Part
	local scaledCf = scaleCFrame(localCf, ctx.Scale)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size * ctx.Scale
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.Anchored = ctx.Anchored
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if ctx.IsCarried then
		p:SetAttribute("IsCarriedEggVisual", true)
	end

	if meshType then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = meshType
		mesh.Parent = p
	end

	p.CFrame = ctx.BaseCf * scaledCf
	p.Parent = ctx.Model

	if not ctx.Anchored then
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = ctx.Core
		weld.Part1 = p
		weld.Parent = p
	end

	table.insert(ctx.SubParts, {
		Part = p,
		Offset = scaledCf,
	})
	return p
end

-- Builds a true tapered ovoid egg silhouette (plump rounded base + narrower upper dome)
local function addOvoidShell(
	ctx: BuilderCtx,
	baseColor: Color3,
	topColor: Color3,
	material: Enum.Material
)
	addPart(
		ctx,
		"ShellLower",
		Vector3.new(2.45, 2.55, 2.45),
		CFrame.new(0, -0.24, 0),
		baseColor,
		material,
		Enum.MeshType.Sphere
	)
	addPart(
		ctx,
		"ShellUpper",
		Vector3.new(2.02, 2.38, 2.02),
		CFrame.new(0, 0.44, 0),
		topColor,
		material,
		Enum.MeshType.Sphere
	)
end

-- Adds a clean faceted polygonal ring (zero cylinder axis/scaling distortion, crisp neon look!)
local function addSegmentedRing(
	ctx: BuilderCtx,
	prefix: string,
	radius: number,
	thickness: number,
	segments: number,
	ringCf: CFrame,
	color: Color3,
	material: Enum.Material
)
	local segLen = (2 * math.pi * radius / segments) * 1.12
	for i = 1, segments do
		local theta = ((i - 1) / segments) * math.pi * 2
		local segLocal = ringCf * CFrame.Angles(0, theta, 0) * CFrame.new(0, 0, radius)
		addPart(
			ctx,
			string.format("%s_%d", prefix, i),
			Vector3.new(segLen, thickness, thickness),
			segLocal,
			color,
			material
		)
	end
end

-- 1. COMMON: Cloud Egg — plump sky-blue egg nestled in fluffy white clouds with glowing dew spots
local function buildCommonCloudEgg(ctx: BuilderCtx)
	local skyMain = Color3.fromRGB(108, 222, 255)
	local skyTop = Color3.fromRGB(145, 236, 255)
	local cloudWhite = Color3.fromRGB(248, 252, 255)
	local dewCyan = Color3.fromRGB(210, 252, 255)

	addOvoidShell(ctx, skyMain, skyTop, Enum.Material.SmoothPlastic)

	-- Soft glowing sky-waist band
	addPart(
		ctx,
		"SkyWaistBand",
		Vector3.new(2.52, 0.42, 2.52),
		CFrame.new(0, -0.18, 0),
		dewCyan,
		Enum.Material.Neon,
		Enum.MeshType.Sphere
	)

	-- 6 fluffy white cloud puffs cradling the base of the egg
	local cloudSpecs = {
		{ Angle = 0, Radius = 1.05, Y = -1.18, Size = 0.96 },
		{ Angle = 60, Radius = 1.08, Y = -1.12, Size = 0.86 },
		{ Angle = 120, Radius = 1.04, Y = -1.20, Size = 0.98 },
		{ Angle = 180, Radius = 1.06, Y = -1.14, Size = 0.90 },
		{ Angle = 240, Radius = 1.05, Y = -1.18, Size = 0.95 },
		{ Angle = 300, Radius = 1.07, Y = -1.12, Size = 0.88 },
	}
	for idx, spec in cloudSpecs do
		local rad = math.rad(spec.Angle)
		local pos = Vector3.new(math.cos(rad) * spec.Radius, spec.Y, math.sin(rad) * spec.Radius)
		addPart(
			ctx,
			"CloudPuff_" .. tostring(idx),
			Vector3.new(spec.Size, spec.Size * 0.82, spec.Size),
			CFrame.new(pos),
			cloudWhite,
			Enum.Material.SmoothPlastic,
			Enum.MeshType.Sphere
		)
	end

	-- Cute 3-puff cloud tuft on top
	addPart(
		ctx,
		"CloudCrownCenter",
		Vector3.new(0.76, 0.56, 0.76),
		CFrame.new(0, 1.66, 0),
		cloudWhite,
		Enum.Material.SmoothPlastic,
		Enum.MeshType.Sphere
	)
	addPart(
		ctx,
		"CloudCrownL",
		Vector3.new(0.54, 0.42, 0.54),
		CFrame.new(-0.36, 1.56, 0.04),
		cloudWhite,
		Enum.Material.SmoothPlastic,
		Enum.MeshType.Sphere
	)
	addPart(
		ctx,
		"CloudCrownR",
		Vector3.new(0.52, 0.40, 0.52),
		CFrame.new(0.36, 1.54, -0.04),
		cloudWhite,
		Enum.Material.SmoothPlastic,
		Enum.MeshType.Sphere
	)

	-- Iconic sky polka-dot dew spots
	local spots = {
		{ Pos = Vector3.new(-0.62, 0.46, 0.84), Size = 0.52 },
		{ Pos = Vector3.new(0.74, 0.14, 0.86), Size = 0.44 },
		{ Pos = Vector3.new(0.10, 0.88, 0.78), Size = 0.38 },
		{ Pos = Vector3.new(-0.68, 0.32, -0.82), Size = 0.48 },
		{ Pos = Vector3.new(0.62, 0.62, -0.76), Size = 0.42 },
	}
	for idx, sp in spots do
		addPart(
			ctx,
			"DewSpot_" .. tostring(idx),
			Vector3.new(sp.Size, sp.Size, sp.Size),
			CFrame.new(sp.Pos),
			cloudWhite,
			Enum.Material.Neon,
			Enum.MeshType.Sphere
		)
	end
end

-- 2. RARE: Emerald Sky Egg — crystal geode shell with angled emerald shards & glowing mint crest
local function buildRareEmeraldEgg(ctx: BuilderCtx)
	local emeraldDeep = Color3.fromRGB(28, 178, 92)
	local emeraldBright = Color3.fromRGB(56, 224, 126)
	local crystalNeon = Color3.fromRGB(108, 255, 168)
	local vineDark = Color3.fromRGB(18, 112, 58)

	addOvoidShell(ctx, emeraldDeep, emeraldBright, Enum.Material.SmoothPlastic)

	-- Twin diagonal emerald vine bands around the waist
	addSegmentedRing(
		ctx,
		"VineBandA",
		1.26,
		0.20,
		8,
		CFrame.new(0, -0.16, 0) * CFrame.Angles(math.rad(14), 0, math.rad(10)),
		vineDark,
		Enum.Material.SmoothPlastic
	)
	addSegmentedRing(
		ctx,
		"MintCoreGlow",
		1.24,
		0.14,
		8,
		CFrame.new(0, 0.12, 0) * CFrame.Angles(math.rad(-12), math.rad(22), 0),
		crystalNeon,
		Enum.Material.Neon
	)

	-- 6 sprouting emerald crystal shards around the lower flanks & shoulders
	local shardSpecs = {
		{
			Pos = Vector3.new(-1.12, -0.58, 0.42),
			Rot = Vector3.new(12, 18, 38),
			Size = Vector3.new(0.42, 1.25, 0.42),
		},
		{
			Pos = Vector3.new(1.12, -0.58, 0.42),
			Rot = Vector3.new(12, -18, -38),
			Size = Vector3.new(0.42, 1.25, 0.42),
		},
		{
			Pos = Vector3.new(-1.06, -0.54, -0.52),
			Rot = Vector3.new(-16, -20, 34),
			Size = Vector3.new(0.38, 1.12, 0.38),
		},
		{
			Pos = Vector3.new(1.06, -0.54, -0.52),
			Rot = Vector3.new(-16, 20, -34),
			Size = Vector3.new(0.38, 1.12, 0.38),
		},
		{
			Pos = Vector3.new(0, -0.68, 1.12),
			Rot = Vector3.new(34, 0, 0),
			Size = Vector3.new(0.36, 0.98, 0.36),
		},
		{
			Pos = Vector3.new(0, -0.68, -1.12),
			Rot = Vector3.new(-34, 0, 0),
			Size = Vector3.new(0.36, 0.98, 0.36),
		},
	}
	for idx, sh in shardSpecs do
		addPart(
			ctx,
			"EmeraldShard_" .. tostring(idx),
			sh.Size,
			CFrame.new(sh.Pos)
				* CFrame.Angles(math.rad(sh.Rot.X), math.rad(sh.Rot.Y), math.rad(sh.Rot.Z)),
			if idx % 2 == 1 then crystalNeon else emeraldBright,
			if idx % 2 == 1 then Enum.Material.Neon else Enum.Material.Glass
		)
	end

	-- Crown crystal spire cluster on top
	addPart(
		ctx,
		"CrownCrystalCenter",
		Vector3.new(0.46, 1.05, 0.46),
		CFrame.new(0, 1.82, 0) * CFrame.Angles(0, math.rad(45), 0),
		crystalNeon,
		Enum.Material.Neon
	)
	addPart(
		ctx,
		"CrownCrystalL",
		Vector3.new(0.32, 0.72, 0.32),
		CFrame.new(-0.34, 1.62, 0) * CFrame.Angles(0, math.rad(25), math.rad(26)),
		emeraldBright,
		Enum.Material.Glass
	)
	addPart(
		ctx,
		"CrownCrystalR",
		Vector3.new(0.32, 0.72, 0.32),
		CFrame.new(0.34, 1.62, 0) * CFrame.Angles(0, math.rad(-25), math.rad(-26)),
		emeraldBright,
		Enum.Material.Glass
	)
end

-- 3. EPIC: Storm Volt Egg — cyber-violet shell, twin jagged lightning bolt fins, tilted plasma orbit & Tesla horns
local function buildEpicStormVoltEgg(ctx: BuilderCtx)
	local stormBody = Color3.fromRGB(84, 34, 168)
	local stormTop = Color3.fromRGB(102, 44, 192)
	local voltCyan = Color3.fromRGB(72, 240, 255)
	local voltPurple = Color3.fromRGB(205, 110, 255)

	addOvoidShell(ctx, stormBody, stormTop, Enum.Material.SmoothPlastic)

	-- Glowing vertical electric seam ribs
	addPart(
		ctx,
		"VoltSeamFront",
		Vector3.new(0.24, 2.35, 2.32),
		CFrame.new(0, 0.08, 0),
		voltPurple,
		Enum.Material.Neon,
		Enum.MeshType.Sphere
	)

	-- Tilted neon high-voltage plasma orbit ring
	addSegmentedRing(
		ctx,
		"VoltOrbitRing",
		1.58,
		0.17,
		8,
		CFrame.new(0, 0.14, 0) * CFrame.Angles(math.rad(24), 0, math.rad(-22)),
		voltCyan,
		Enum.Material.Neon
	)

	-- Twin jagged 2-segment Lightning Bolt fins on left & right flanks
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		addPart(
			ctx,
			"BoltUpper_" .. tag,
			Vector3.new(0.26, 1.15, 0.34),
			CFrame.new(side * 1.44, 0.62, 0) * CFrame.Angles(0, 0, math.rad(-side * 28)),
			voltCyan,
			Enum.Material.Neon
		)
		addPart(
			ctx,
			"BoltLower_" .. tag,
			Vector3.new(0.24, 1.05, 0.30),
			CFrame.new(side * 1.38, -0.32, 0) * CFrame.Angles(0, 0, math.rad(side * 24)),
			voltPurple,
			Enum.Material.Neon
		)
	end

	-- Twin Tesla spark horns + glowing energy orb at the apex
	addPart(
		ctx,
		"TeslaHornL",
		Vector3.new(0.22, 0.92, 0.22),
		CFrame.new(-0.42, 1.72, 0) * CFrame.Angles(0, 0, math.rad(24)),
		voltPurple,
		Enum.Material.Metal
	)
	addPart(
		ctx,
		"TeslaHornR",
		Vector3.new(0.22, 0.92, 0.22),
		CFrame.new(0.42, 1.72, 0) * CFrame.Angles(0, 0, math.rad(-24)),
		voltPurple,
		Enum.Material.Metal
	)
	addPart(
		ctx,
		"TeslaArcOrb",
		Vector3.new(0.48, 0.48, 0.48),
		CFrame.new(0, 2.02, 0),
		voltCyan,
		Enum.Material.Neon,
		Enum.MeshType.Sphere
	)
end

-- 4. LEGENDARY: Sunburst Gold Egg — gleaming metallic gold shell, royal ruby crown & sunburst wing-rays
local function buildLegendarySunburstEgg(ctx: BuilderCtx)
	local goldDeep = Color3.fromRGB(238, 168, 22)
	local goldBright = Color3.fromRGB(255, 214, 62)
	local sunNeon = Color3.fromRGB(255, 232, 118)
	local rubyRed = Color3.fromRGB(255, 58, 86)

	addOvoidShell(ctx, goldDeep, goldBright, Enum.Material.Metal)

	-- Ornate golden equatorial filigree belt + 4 glowing solar diamond studs
	addSegmentedRing(
		ctx,
		"SolarBelt",
		1.32,
		0.22,
		8,
		CFrame.new(0, -0.10, 0),
		sunNeon,
		Enum.Material.Neon
	)
	for i = 0, 3 do
		local theta = math.rad(i * 90)
		addPart(
			ctx,
			"SolarGem_" .. tostring(i + 1),
			Vector3.new(0.36, 0.36, 0.36),
			CFrame.new(math.cos(theta) * 1.32, -0.10, math.sin(theta) * 1.32)
				* CFrame.Angles(math.rad(45), theta, math.rad(45)),
			rubyRed,
			Enum.Material.Neon
		)
	end

	-- Radiating Sunburst Wing-Rays fanning out on both sides
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local raySpecs = {
			{ Y = 0.78, X = 1.42, Tilt = -48, Len = 1.15 },
			{ Y = 0.22, X = 1.56, Tilt = -76, Len = 1.32 },
			{ Y = -0.34, X = 1.44, Tilt = -104, Len = 1.05 },
		}
		for idx, ray in raySpecs do
			addPart(
				ctx,
				string.format("SunRay_%s_%d", tag, idx),
				Vector3.new(0.24, ray.Len, 0.36),
				CFrame.new(side * ray.X, ray.Y, -0.08)
					* CFrame.Angles(0, math.rad(-side * 12), math.rad(side * ray.Tilt)),
				if idx == 2 then sunNeon else goldBright,
				if idx == 2 then Enum.Material.Neon else Enum.Material.Metal
			)
		end
	end

	-- Royal 4-point Golden Crown perched on top + glowing Crimson Ruby jewel!
	addSegmentedRing(
		ctx,
		"CrownBand",
		0.66,
		0.24,
		6,
		CFrame.new(0, 1.56, 0),
		goldBright,
		Enum.Material.Metal
	)
	for i = 0, 3 do
		local theta = math.rad(i * 90 + 45)
		addPart(
			ctx,
			"CrownSpike_" .. tostring(i + 1),
			Vector3.new(0.24, 0.56, 0.24),
			CFrame.new(math.cos(theta) * 0.58, 1.88, math.sin(theta) * 0.58)
				* CFrame.Angles(0, -theta, 0),
			goldBright,
			Enum.Material.Metal
		)
	end
	addPart(
		ctx,
		"CrownRuby",
		Vector3.new(0.46, 0.54, 0.46),
		CFrame.new(0, 1.86, 0) * CFrame.Angles(0, math.rad(45), 0),
		rubyRed,
		Enum.Material.Neon
	)
end

-- 5. MYTHIC: Prismatic Mythic Egg — cosmic iridescent shell, twin gyro rings, cosmic wings & floating star halo
local function buildMythicPrismaticEgg(ctx: BuilderCtx)
	local cosmicBase = Color3.fromRGB(230, 56, 232)
	local cosmicTop = Color3.fromRGB(246, 86, 244)
	local prismCyan = Color3.fromRGB(72, 252, 255)
	local prismGold = Color3.fromRGB(255, 226, 92)
	local pureWhite = Color3.fromRGB(255, 250, 255)

	addOvoidShell(ctx, cosmicBase, cosmicTop, Enum.Material.SmoothPlastic)

	-- Luminous white-prismatic vertical core flare
	addPart(
		ctx,
		"PrismCoreStripe",
		Vector3.new(0.32, 2.55, 2.38),
		CFrame.new(0, 0.08, 0),
		pureWhite,
		Enum.Material.Neon,
		Enum.MeshType.Sphere
	)

	-- Twin interlocking celestial gyro rings!
	addSegmentedRing(
		ctx,
		"GyroRingCyan",
		1.72,
		0.16,
		8,
		CFrame.new(0, 0.10, 0) * CFrame.Angles(math.rad(32), 0, math.rad(28)),
		prismCyan,
		Enum.Material.Neon
	)
	addSegmentedRing(
		ctx,
		"GyroRingGold",
		1.64,
		0.15,
		8,
		CFrame.new(0, 0.10, 0) * CFrame.Angles(math.rad(-32), math.rad(22), math.rad(-28)),
		prismGold,
		Enum.Material.Neon
	)

	-- Stylized sweeping Cosmic Angel Wings on left & right sides
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		addPart(
			ctx,
			"CosmicWingTop_" .. tag,
			Vector3.new(1.38, 0.34, 0.24),
			CFrame.new(side * 1.56, 0.72, 0.26)
				* CFrame.Angles(math.rad(-10), math.rad(-side * 24), math.rad(side * 26)),
			pureWhite,
			Enum.Material.Neon
		)
		addPart(
			ctx,
			"CosmicWingMid_" .. tag,
			Vector3.new(1.18, 0.28, 0.22),
			CFrame.new(side * 1.48, 0.26, 0.30)
				* CFrame.Angles(math.rad(-8), math.rad(-side * 22), math.rad(side * 10)),
			prismCyan,
			Enum.Material.Neon
		)
		addPart(
			ctx,
			"CosmicWingLow_" .. tag,
			Vector3.new(0.92, 0.24, 0.20),
			CFrame.new(side * 1.32, -0.18, 0.28)
				* CFrame.Angles(math.rad(-6), math.rad(-side * 18), math.rad(-side * 8)),
			cosmicTop,
			Enum.Material.Neon
		)
	end

	-- Floating Celestial Halo & 4-Point Prismatic Star Crystal above the apex!
	addSegmentedRing(
		ctx,
		"MythicHalo",
		0.74,
		0.14,
		6,
		CFrame.new(0, 1.98, 0),
		prismGold,
		Enum.Material.Neon
	)
	addPart(
		ctx,
		"MythicStarVert",
		Vector3.new(0.28, 0.96, 0.28),
		CFrame.new(0, 2.28, 0) * CFrame.Angles(0, math.rad(45), 0),
		pureWhite,
		Enum.Material.Neon
	)
	addPart(
		ctx,
		"MythicStarHoriz",
		Vector3.new(0.86, 0.26, 0.26),
		CFrame.new(0, 2.28, 0),
		prismCyan,
		Enum.Material.Neon
	)
end

local EggModelFactory = {}

function EggModelFactory.BuildEggModel(rarity: EggRarity, options: EggBuildOptions?): BuiltEgg
	local opts = options or {} :: EggBuildOptions
	local scale = if typeof(opts.Scale) == "number" and opts.Scale > 0 then opts.Scale else 1.0
	local baseCf = opts.CFrame or CFrame.identity
	local anchored = if opts.Anchored ~= nil then opts.Anchored else true
	local allowTouch = opts.AllowTouch == true
	local isCarried = opts.IsCarried == true
	local includeGlow = opts.IncludeGlow == true

	local eggDef = EggConfig.GetByRarity(rarity)
	local glowColor = if eggDef then eggDef.BeaconColor else Color3.fromRGB(255, 255, 255)

	local model = Instance.new("Model")
	model.Name = opts.Name or ("EggModel_" .. rarity)
	model:SetAttribute("Rarity", rarity)
	if isCarried then
		model:SetAttribute("IsCarriedEggVisual", true)
	end

	-- Invisible centered Core part used as PrimaryPart, touch hitbox & single WeldConstraint anchor
	local core = Instance.new("Part")
	core.Name = if isCarried then "CarriedEggVisual" else "EggCore"
	core.Size = Vector3.new(2.5, 3.25, 2.5) * scale
	core.Transparency = 1
	core.Anchored = anchored
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = allowTouch
	core.Massless = true
	core.CastShadow = false
	core.CFrame = baseCf
	core:SetAttribute("Rarity", rarity)
	if isCarried then
		core:SetAttribute("IsCarriedEggVisual", true)
	end
	core.Parent = model
	model.PrimaryPart = core

	local subParts: { EggSubPartOffset } = {
		{ Part = core, Offset = CFrame.identity },
	}

	local ctx: BuilderCtx = {
		Model = model,
		Core = core,
		BaseCf = baseCf,
		Scale = scale,
		Anchored = anchored,
		IsCarried = isCarried,
		SubParts = subParts,
	}

	if rarity == "Mythic" then
		buildMythicPrismaticEgg(ctx)
	elseif rarity == "Legendary" then
		buildLegendarySunburstEgg(ctx)
	elseif rarity == "Epic" then
		buildEpicStormVoltEgg(ctx)
	elseif rarity == "Rare" then
		buildRareEmeraldEgg(ctx)
	else
		buildCommonCloudEgg(ctx)
	end

	if includeGlow then
		local light = Instance.new("PointLight")
		light.Color = glowColor
		light.Brightness = if isCarried then 0.85 elseif rarity == "Mythic" then 1.8 else 1.4
		light.Range = if isCarried then 14 elseif rarity == "Mythic" then 30 else 24
		light.Shadows = false
		light.Parent = core
	end

	return {
		Model = model,
		Core = core,
		SubParts = subParts,
	}
end

return table.freeze(EggModelFactory)
