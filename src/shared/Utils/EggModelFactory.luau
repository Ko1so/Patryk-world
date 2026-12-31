--!strict
-- Shared 3D Egg Model Factory (M10-22)
-- Builds 5 unmistakable, stylized multi-part 3D egg models (one per EggRarity):
--   - Common:    Cloud Egg (plump sky-blue ovoid, fluffy cloud nest, dewdrop spots & cloud tuft)
--   - Rare:      Emerald Sky Egg (faceted emerald geode ovoid, angled crystal shards, vine band & crystal crown)
--   - Epic:      Storm Volt Egg (cyber-violet ovoid, twin jagged lightning bolt fins, tilted plasma ring & Tesla horns)
--   - Legendary: Sunburst Gold Egg (metallic gold ovoid, royal ruby crown, sunburst wing-rays & diamond belt)
--   - Mythic:    Prismatic Mythic Egg (cosmic iridescent ovoid, twin interlocking gyro rings, cosmic wings & star halo)
-- M16-01: the ten deep-space eggs are Sculta/Blender meshes (see SpaceModels). Until those are
-- uploaded they fall back to the Cosmic part build in the area's own colour.
-- M18: every egg uses its finished hatch pack as soon as that is in the place (HatchModels), then a model file from
-- Shared/Assets/EggModels (DropInModels, docs/HATCH_MODELS.md), and only then the part build below.
-- Works identically on Server (Carried/Sky/Dropped/Incubator) and Client (3D Hatching ViewportFrame).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local SpaceEggConfig = require(ConfigFolder:WaitForChild("SpaceEggConfig") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local DropInModels = require(script.Parent:WaitForChild("DropInModels"))
local HatchModels = require(script.Parent:WaitForChild("HatchModels"))
local SpaceModels = require(script.Parent:WaitForChild("SpaceModels") :: ModuleScript)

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

-- 6. FESTIVE (Christmas): North Pole Egg — crimson & candy-cane ribbons, Santa hat & golden jingle bell!
local function buildFestiveChristmasEgg(ctx: BuilderCtx)
	local santaRed = Color3.fromRGB(224, 34, 48)
	local brightRed = Color3.fromRGB(252, 54, 68)
	local snowWhite = Color3.fromRGB(248, 252, 255)
	local hollyGreen = Color3.fromRGB(42, 206, 86)
	local bellGold = Color3.fromRGB(255, 214, 58)

	addOvoidShell(ctx, santaRed, brightRed, Enum.Material.SmoothPlastic)

	-- Diagonal candy-cane white & holly-green wrap ribbons
	addSegmentedRing(
		ctx,
		"CandyStripeWhite",
		1.28,
		0.20,
		8,
		CFrame.new(0, -0.18, 0) * CFrame.Angles(math.rad(16), 0, math.rad(10)),
		snowWhite,
		Enum.Material.SmoothPlastic
	)
	addSegmentedRing(
		ctx,
		"HollyBeltGreen",
		1.24,
		0.18,
		8,
		CFrame.new(0, 0.16, 0) * CFrame.Angles(math.rad(-14), math.rad(20), 0),
		hollyGreen,
		Enum.Material.Neon
	)

	-- Golden Jingle Bell emblem on front
	addPart(
		ctx,
		"JingleBell",
		Vector3.new(0.68, 0.68, 0.56),
		CFrame.new(0, -0.05, 1.24),
		bellGold,
		Enum.Material.Neon,
		Enum.MeshType.Sphere
	)

	-- Cute tilted Santa Hat on the egg crown (white fur brim + red cone + white pom-pom!)
	addSegmentedRing(
		ctx,
		"SantaBrim",
		0.88,
		0.30,
		8,
		CFrame.new(0, 1.38, 0) * CFrame.Angles(math.rad(-8), 0, math.rad(-10)),
		snowWhite,
		Enum.Material.SmoothPlastic
	)
	addPart(
		ctx,
		"SantaHatMid",
		Vector3.new(1.18, 0.92, 1.18),
		CFrame.new(0.10, 1.76, -0.05) * CFrame.Angles(math.rad(-12), 0, math.rad(-14)),
		santaRed,
		Enum.Material.SmoothPlastic,
		Enum.MeshType.Sphere
	)
	addPart(
		ctx,
		"SantaHatTip",
		Vector3.new(0.68, 0.68, 0.68),
		CFrame.new(0.48, 2.06, -0.12),
		brightRed,
		Enum.Material.SmoothPlastic,
		Enum.MeshType.Sphere
	)
	addPart(
		ctx,
		"SantaPomPom",
		Vector3.new(0.56, 0.56, 0.56),
		CFrame.new(0.84, 2.00, -0.14),
		snowWhite,
		Enum.Material.Neon,
		Enum.MeshType.Sphere
	)
end

-- 7. BRAINROT: Sigma Brainrot Egg — acid-green/purple glitch shell, pixel MLG shades & orbiting glitch cubes!
local function buildBrainrotEgg(ctx: BuilderCtx)
	local acidLime = Color3.fromRGB(116, 248, 48)
	local glitchPurple = Color3.fromRGB(142, 48, 255)
	local hotMagenta = Color3.fromRGB(255, 52, 208)
	local darkShades = Color3.fromRGB(14, 16, 22)
	local pureWhite = Color3.fromRGB(255, 255, 255)
	local sigmaGold = Color3.fromRGB(255, 214, 52)

	addOvoidShell(ctx, glitchPurple, acidLime, Enum.Material.SmoothPlastic)

	-- Iconic 8-bit Pixel Deal-With-It Sunglasses right across the front of the egg!
	addPart(
		ctx,
		"ShadesBar",
		Vector3.new(2.05, 0.34, 0.32),
		CFrame.new(0, 0.32, 1.18),
		darkShades,
		Enum.Material.SmoothPlastic
	)
	addPart(
		ctx,
		"ShadesLensL",
		Vector3.new(0.76, 0.44, 0.34),
		CFrame.new(-0.48, 0.22, 1.22),
		darkShades,
		Enum.Material.SmoothPlastic
	)
	addPart(
		ctx,
		"ShadesLensR",
		Vector3.new(0.76, 0.44, 0.34),
		CFrame.new(0.48, 0.22, 1.22),
		darkShades,
		Enum.Material.SmoothPlastic
	)
	addPart(
		ctx,
		"ShadesGlintL",
		Vector3.new(0.24, 0.16, 0.38),
		CFrame.new(-0.58, 0.26, 1.25),
		pureWhite,
		Enum.Material.Neon
	)
	addPart(
		ctx,
		"ShadesGlintR",
		Vector3.new(0.24, 0.16, 0.38),
		CFrame.new(0.38, 0.26, 1.25),
		pureWhite,
		Enum.Material.Neon
	)

	-- Orbiting neon glitch cubes
	local cubeSpecs = {
		{ Pos = Vector3.new(-1.42, 0.65, 0.35), Col = hotMagenta, S = 0.42 },
		{ Pos = Vector3.new(1.46, 0.18, -0.32), Col = acidLime, S = 0.46 },
		{ Pos = Vector3.new(-1.32, -0.62, -0.58), Col = acidLime, S = 0.36 },
		{ Pos = Vector3.new(1.36, -0.52, 0.56), Col = hotMagenta, S = 0.38 },
	}
	for idx, cs in cubeSpecs do
		addPart(
			ctx,
			"GlitchCube_" .. tostring(idx),
			Vector3.new(cs.S, cs.S, cs.S),
			CFrame.new(cs.Pos) * CFrame.Angles(math.rad(25 * idx), math.rad(35 * idx), 0),
			cs.Col,
			Enum.Material.Neon
		)
	end

	-- Tilted neon Sigma Crown on top
	addSegmentedRing(
		ctx,
		"SigmaRing",
		0.76,
		0.18,
		6,
		CFrame.new(0, 1.66, 0) * CFrame.Angles(0, 0, math.rad(8)),
		sigmaGold,
		Enum.Material.Neon
	)
end

-- 8. CREATOR (YouTuber & Streamer): PlayButton Egg — crimson shell, Play Button emblem, RGB Headset & Ring-Light!
local function buildCreatorEgg(ctx: BuilderCtx)
	local tubeRed = Color3.fromRGB(232, 32, 48)
	local studioDark = Color3.fromRGB(26, 28, 38)
	local pureWhite = Color3.fromRGB(255, 255, 255)
	local rgbCyan = Color3.fromRGB(48, 232, 255)
	local rgbPink = Color3.fromRGB(255, 72, 198)
	local playGold = Color3.fromRGB(255, 214, 58)

	addOvoidShell(ctx, studioDark, tubeRed, Enum.Material.SmoothPlastic)

	-- Iconic Red & White Play Button plaque on the front face
	addPart(
		ctx,
		"PlayButtonPlate",
		Vector3.new(1.38, 0.96, 0.28),
		CFrame.new(0, 0.10, 1.24),
		tubeRed,
		Enum.Material.Neon
	)
	addPart(
		ctx,
		"PlayButtonTriA",
		Vector3.new(0.46, 0.54, 0.34),
		CFrame.new(-0.08, 0.10, 1.28),
		pureWhite,
		Enum.Material.Neon
	)
	addPart(
		ctx,
		"PlayButtonTriB",
		Vector3.new(0.32, 0.30, 0.34),
		CFrame.new(0.18, 0.10, 1.28),
		pureWhite,
		Enum.Material.Neon
	)

	-- RGB Gaming Headset earcups + overhead arch band
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		addPart(
			ctx,
			"HeadsetCup_" .. tag,
			Vector3.new(0.46, 1.10, 0.92),
			CFrame.new(side * 1.32, 0.25, 0),
			studioDark,
			Enum.Material.SmoothPlastic
		)
		addPart(
			ctx,
			"HeadsetRgb_" .. tag,
			Vector3.new(0.52, 0.72, 0.58),
			CFrame.new(side * 1.36, 0.25, 0),
			if side < 0 then rgbCyan else rgbPink,
			Enum.Material.Neon
		)
	end
	addPart(
		ctx,
		"HeadsetBandTop",
		Vector3.new(2.74, 0.28, 0.42),
		CFrame.new(0, 1.72, 0),
		studioDark,
		Enum.Material.SmoothPlastic
	)
	addPart(
		ctx,
		"HeadsetBandGlow",
		Vector3.new(2.20, 0.14, 0.46),
		CFrame.new(0, 1.82, 0),
		playGold,
		Enum.Material.Neon
	)

	-- Glowing Studio Ring-Light halo floating behind the egg!
	addSegmentedRing(
		ctx,
		"StudioRingLight",
		1.42,
		0.14,
		10,
		CFrame.new(0, 0.45, -0.95) * CFrame.Angles(math.rad(90), 0, 0),
		pureWhite,
		Enum.Material.Neon
	)
end

-- 9. COSMIC (Multiverse Secret): Multiverse Cosmic Egg — deep galaxy core, twin Saturn rings & orbiting moons!
local function buildCosmicEgg(ctx: BuilderCtx)
	local voidIndigo = Color3.fromRGB(22, 16, 56)
	local nebulaBlue = Color3.fromRGB(48, 38, 128)
	local starCyan = Color3.fromRGB(78, 242, 255)
	local nebulaPink = Color3.fromRGB(255, 76, 232)
	local starGold = Color3.fromRGB(255, 226, 86)

	addOvoidShell(ctx, voidIndigo, nebulaBlue, Enum.Material.SmoothPlastic)

	-- Wide angled Saturn Galaxy Rings
	addSegmentedRing(
		ctx,
		"SaturnRingOuter",
		2.08,
		0.16,
		12,
		CFrame.new(0, 0.08, 0) * CFrame.Angles(math.rad(22), 0, math.rad(-18)),
		starCyan,
		Enum.Material.Neon
	)
	addSegmentedRing(
		ctx,
		"SaturnRingInner",
		1.64,
		0.14,
		10,
		CFrame.new(0, 0.08, 0) * CFrame.Angles(math.rad(22), 0, math.rad(-18)),
		nebulaPink,
		Enum.Material.Neon
	)

	-- Orbiting glowing star-moons + astral diamond crest
	local moons = {
		{ Pos = Vector3.new(-1.82, 0.68, 0.55), Col = starGold, S = 0.44 },
		{ Pos = Vector3.new(1.88, -0.35, -0.45), Col = starCyan, S = 0.48 },
		{ Pos = Vector3.new(0.25, 1.15, 1.38), Col = nebulaPink, S = 0.34 },
	}
	for idx, m in moons do
		addPart(
			ctx,
			"CosmicMoon_" .. tostring(idx),
			Vector3.new(m.S, m.S, m.S),
			CFrame.new(m.Pos),
			m.Col,
			Enum.Material.Neon,
			Enum.MeshType.Sphere
		)
	end
	addPart(
		ctx,
		"AstralDiamond",
		Vector3.new(0.58, 0.92, 0.58),
		CFrame.new(0, 2.22, 0) * CFrame.Angles(0, math.rad(45), 0),
		starCyan,
		Enum.Material.Neon
	)
end

-- The meshes stand on the floor, while every egg is built around its centre
local SPACE_EGG_CENTER = CFrame.new(0, -1.65, 0)

-- M18: the egg of the hatch show. All eggs get about the same size, whatever ornaments they have.
local HATCH_EGG_HEIGHT = 3.5
local HATCH_EGG_WIDTH = 3.4
local DROP_IN_EGG = Vector3.new(HATCH_EGG_WIDTH, HATCH_EGG_HEIGHT, HATCH_EGG_WIDTH)

local function buildHatchEgg(ctx: BuilderCtx, def: HatchModels.ModelDef)
	local fit = math.min(HATCH_EGG_HEIGHT / def.Size.Y, HATCH_EGG_WIDTH / def.Size.X)
	-- The meshes face -Z. Everything that shows an egg looks from +Z, but a carried egg faces away from the player.
	local turn = if ctx.IsCarried then CFrame.identity else CFrame.Angles(0, math.pi, 0)
	local floor = scaleCFrame(SPACE_EGG_CENTER, ctx.Scale) * turn
	for _, mesh in def.Meshes do
		local part = HatchModels.CloneMesh(mesh)
		if not part then
			continue
		end
		local place =
			Vector3.new(mesh.Offset.X - def.Center.X, mesh.Offset.Y, mesh.Offset.Z - def.Center.Z)
		local offset = floor * CFrame.new(place * fit * ctx.Scale)
		part.Name = mesh.Part
		part.Size = mesh.Size * fit * ctx.Scale
		part.CFrame = ctx.BaseCf * offset
		part.Anchored = ctx.Anchored
		part.CastShadow = false
		if ctx.IsCarried then
			part:SetAttribute("IsCarriedEggVisual", true)
		end
		part.Parent = ctx.Model
		if not ctx.Anchored then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = ctx.Core
			weld.Part1 = part
			weld.Parent = part
		end
		table.insert(ctx.SubParts, { Part = part, Offset = offset })
	end
end

-- A model that somebody put into Assets/EggModels
local function buildDropInEgg(ctx: BuilderCtx, copy: DropInModels.Copy)
	-- Turned like the egg of a hatch pack
	local turn = if ctx.IsCarried then CFrame.identity else CFrame.Angles(0, math.pi, 0)
	local floor = scaleCFrame(SPACE_EGG_CENTER, ctx.Scale) * turn
	for _, piece in copy.Pieces do
		local part = piece.Part
		local offset = floor * piece.Offset
		part.CFrame = ctx.BaseCf * offset
		part.Anchored = ctx.Anchored
		if ctx.IsCarried then
			part:SetAttribute("IsCarriedEggVisual", true)
		end
		part.Parent = ctx.Model
		if not ctx.Anchored then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = ctx.Core
			weld.Part1 = part
			weld.Parent = part
		end
		table.insert(ctx.SubParts, { Part = part, Offset = offset })
	end
	ctx.Model:SetAttribute("ShellColor", copy.Template:GetAttribute("ShellColor"))
end

local function buildSpaceEgg(ctx: BuilderCtx, area: SpaceEggConfig.SpaceAreaDef)
	local slots = SpaceModels.Copy(area.EggModel, ctx.Scale)
	if not slots then
		buildCosmicEgg(ctx)
		for _, sub in ctx.SubParts do
			local part = sub.Part
			if part == ctx.Core then
				continue
			end
			local _, _, value = part.Color:ToHSV()
			part.Color = if part.Material == Enum.Material.Neon
				then area.Color:Lerp(Color3.new(1, 1, 1), 0.25)
				else area.Color:Lerp(Color3.new(0, 0, 0), 0.6 - 0.45 * value)
		end
		return
	end
	local center = scaleCFrame(SPACE_EGG_CENTER, ctx.Scale)
	for _, slot in slots do
		local part = slot.Part
		local offset = center * slot.Offset
		part.CFrame = ctx.BaseCf * offset
		part.Anchored = ctx.Anchored
		if ctx.IsCarried then
			part:SetAttribute("IsCarriedEggVisual", true)
		end
		part.Parent = ctx.Model
		if not ctx.Anchored then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = ctx.Core
			weld.Part1 = part
			weld.Parent = part
		end
		table.insert(ctx.SubParts, { Part = part, Offset = offset })
	end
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

	local spaceArea = SpaceEggConfig.GetByRarity(rarity)
	local isTopTier = EggConfig.IsAtLeast(rarity, "Mythic")
	local hatchEgg = HatchModels.Find(rarity, "egg")
	local dropIn = if hatchEgg then nil else DropInModels.Find("EggModels", rarity)
	local dropInCopy = if dropIn then DropInModels.Copy(dropIn, DROP_IN_EGG, scale) else nil
	if hatchEgg then
		buildHatchEgg(ctx, hatchEgg)
	elseif dropInCopy then
		buildDropInEgg(ctx, dropInCopy)
	elseif spaceArea then
		buildSpaceEgg(ctx, spaceArea)
	elseif rarity == "Cosmic" then
		buildCosmicEgg(ctx)
	elseif rarity == "Mythic" then
		buildMythicPrismaticEgg(ctx)
	elseif rarity == "Creator" then
		buildCreatorEgg(ctx)
	elseif rarity == "Legendary" then
		buildLegendarySunburstEgg(ctx)
	elseif rarity == "Brainrot" then
		buildBrainrotEgg(ctx)
	elseif rarity == "Epic" then
		buildEpicStormVoltEgg(ctx)
	elseif rarity == "Festive" then
		buildFestiveChristmasEgg(ctx)
	elseif rarity == "Rare" then
		buildRareEmeraldEgg(ctx)
	else
		buildCommonCloudEgg(ctx)
	end

	if includeGlow then
		local light = Instance.new("PointLight")
		light.Color = glowColor
		light.Brightness = if isCarried then 0.85 elseif isTopTier then 1.85 else 1.4
		light.Range = if isCarried then 14 elseif isTopTier then 30 else 24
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
