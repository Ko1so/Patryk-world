--!strict
-- [M12-22] Detail kit for the escape track: supports that carry every road, arch and wall down to
-- the world floor, themed props on roadside brackets, and the themed obstacles of the side routes.
-- Everything here is decoration without collisions, except the obstacle bodies.

local CollectionService = game:GetService("CollectionService")

local DECK_THICKNESS = 2.6
local WORLD_FLOOR_Y = -36
local GATE_CLEARANCE = 4.2
local HURDLE_HEIGHT = 2.8
local JUMP_ORANGE = Color3.fromRGB(255, 92, 28)
local SLIDE_YELLOW = Color3.fromRGB(255, 210, 0)

local MAT = Enum.Material
local NEON = Enum.Material.Neon
local UPRIGHT = CFrame.Angles(0, 0, math.pi * 0.5)

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local function v3(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

-- =============================================================================
-- PART MAKER: places parts relative to one frame
-- =============================================================================
local function makeMaker(parent: Instance, origin: CFrame)
	local M = {}
	local function finish(part: Part | WedgePart, name: string, size: Vector3, cf: CFrame)
		part.Name = name
		part.Size = size
		part.CFrame = cf
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CastShadow = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
	end
	function M.box(
		name: string,
		pos: Vector3,
		size: Vector3,
		color: Color3,
		mat: Enum.Material?,
		rot: CFrame?,
		shape: Enum.PartType?
	): Part
		local part = Instance.new("Part")
		finish(part, name, size, origin * CFrame.new(pos) * (rot or CFrame.identity))
		part.Color = color
		part.Material = mat or MAT.SmoothPlastic
		if shape then
			part.Shape = shape
		end
		part.Parent = parent
		return part
	end
	-- Upright cylinder centered on `pos`
	function M.cyl(
		name: string,
		pos: Vector3,
		height: number,
		dia: number,
		color: Color3,
		mat: Enum.Material?,
		rot: CFrame?
	): Part
		return M.box(
			name,
			pos,
			v3(height, dia, dia),
			color,
			mat,
			(rot or CFrame.identity) * UPRIGHT,
			Enum.PartType.Cylinder
		)
	end
	function M.ball(
		name: string,
		pos: Vector3,
		dia: number,
		color: Color3,
		mat: Enum.Material?
	): Part
		return M.box(name, pos, v3(dia, dia, dia), color, mat, nil, Enum.PartType.Ball)
	end
	-- Square bar from `a` to `b`
	function M.beam(
		name: string,
		a: Vector3,
		b: Vector3,
		thick: number,
		color: Color3,
		mat: Enum.Material?
	): Part
		local up = if math.abs((b - a).Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
		local part = M.box(name, v3(0, 0, 0), v3(thick, thick, (b - a).Magnitude), color, mat)
		part.CFrame = origin * CFrame.lookAt((a + b) * 0.5, b, up)
		return part
	end
	-- Pointed shard standing on `pos`: two wedges back to back
	function M.spike(
		name: string,
		pos: Vector3,
		height: number,
		width: number,
		depth: number,
		color: Color3,
		mat: Enum.Material?,
		rot: CFrame?
	)
		local pivot = CFrame.new(pos) * (rot or CFrame.identity)
		for _, s in { -1, 1 } do
			local turn = if s > 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
			local wedge = Instance.new("WedgePart")
			finish(
				wedge,
				name,
				v3(depth, height, width * 0.5),
				origin * pivot * CFrame.new(0, height * 0.5, s * width * 0.25) * turn
			)
			wedge.Color = color
			wedge.Material = mat or MAT.SmoothPlastic
			wedge.Parent = parent
		end
	end
	return M
end

type Maker = typeof(makeMaker((nil :: any) :: Instance, CFrame.identity))

-- =============================================================================
-- BIOME STYLES
-- =============================================================================
type Style = {
	Body: Color3,
	BodyMat: Enum.Material,
	Dark: Color3,
	DarkMat: Enum.Material,
	Trim: Color3,
	TrimMat: Enum.Material,
	Glow: Color3,
	Round: boolean, -- round shafts instead of square ones
	ArchPostX: number, -- where the arch's feet stand, measured from its side line
	ArchPostSize: number,
	Props: { (M: Maker) -> () }, -- small set pieces that fit a 2.6-stud bracket
}

local function crystals(
	M: Maker,
	main: Color3,
	second: Color3,
	base: Color3,
	baseMat: Enum.Material
)
	M.box("CrystalRock", v3(0, 0.4, 0), v3(2.4, 0.9, 2.2), base, baseMat)
	M.spike("CrystalShard", v3(0, 0.6, 0), 4.6, 1.3, 1.1, main, NEON)
	M.spike(
		"CrystalShard",
		v3(0.6, 0.6, 0.5),
		2.8,
		0.9,
		0.8,
		second,
		NEON,
		CFrame.Angles(0.35, 0, -0.35)
	)
	M.spike(
		"CrystalShard",
		v3(-0.6, 0.6, -0.4),
		2.4,
		0.9,
		0.8,
		second,
		NEON,
		CFrame.Angles(-0.4, 0, 0.35)
	)
end

local function lantern(M: Maker, post: Color3, postMat: Enum.Material, cap: Color3, glow: Color3)
	M.cyl("LanternPost", v3(0, 2.4, 0), 4.8, 0.5, post, postMat)
	M.box("LanternFoot", v3(0, 0.25, 0), v3(1.4, 0.5, 1.4), post, postMat)
	M.box("LanternGlow", v3(0, 5.4, 0), v3(1.1, 1.3, 1.1), glow, NEON)
	M.box("LanternTray", v3(0, 4.75, 0), v3(1.6, 0.25, 1.6), cap, MAT.Metal)
	M.box("LanternCap", v3(0, 6.15, 0), v3(1.7, 0.35, 1.7), cap, MAT.Metal)
end

local function barrel(
	M: Maker,
	body: Color3,
	mat: Enum.Material,
	band: Color3,
	top: Color3,
	neonTop: boolean
)
	M.cyl("BarrelBody", v3(0, 1.4, 0), 2.8, 2.1, body, mat)
	M.cyl("BarrelBand", v3(0, 0.7, 0), 0.3, 2.3, band, MAT.Metal)
	M.cyl("BarrelBand", v3(0, 2.1, 0), 0.3, 2.3, band, MAT.Metal)
	M.cyl("BarrelTop", v3(0, 2.85, 0), 0.2, 1.7, top, if neonTop then NEON else mat)
end

local STYLES: { [string]: Style } = {
	Winter = {
		Body = rgb(150, 190, 220),
		BodyMat = MAT.Ice,
		Dark = rgb(92, 128, 164),
		DarkMat = MAT.Slate,
		Trim = rgb(246, 251, 255),
		TrimMat = MAT.Snow,
		Glow = rgb(140, 242, 255),
		Round = false,
		ArchPostX = 4.7,
		ArchPostSize = 3.0,
		Props = {
			function(M)
				crystals(M, rgb(150, 240, 255), rgb(206, 250, 255), rgb(240, 248, 255), MAT.Snow)
			end,
			function(M)
				M.cyl("PineTrunk", v3(0, 0.8, 0), 1.6, 0.7, rgb(110, 76, 52), MAT.Wood)
				for k = 0, 2 do
					M.cyl(
						"PineLayer",
						v3(0, 1.9 + k * 1.3, 0),
						1.0,
						2.8 - k * 0.8,
						rgb(48, 124, 92)
					)
					M.cyl(
						"PineSnow",
						v3(0, 2.5 + k * 1.3, 0),
						0.4,
						2.4 - k * 0.75,
						rgb(248, 252, 255),
						MAT.Snow
					)
				end
			end,
			function(M)
				lantern(M, rgb(96, 70, 54), MAT.Wood, rgb(246, 251, 255), rgb(255, 208, 120))
				M.box("LanternSnow", v3(0, 6.4, 0), v3(1.5, 0.3, 1.5), rgb(250, 253, 255), MAT.Snow)
			end,
		},
	},
	PrehistoricForest = {
		Body = rgb(126, 88, 56),
		BodyMat = MAT.Wood,
		Dark = rgb(84, 60, 42),
		DarkMat = MAT.Wood,
		Trim = rgb(96, 176, 72),
		TrimMat = MAT.Grass,
		Glow = rgb(140, 255, 104),
		Round = true,
		ArchPostX = -0.25,
		ArchPostSize = 3.0,
		Props = {
			function(M)
				for _, p in { { 0, 2.6, 2.5, 0 }, { 0.8, 1.5, 1.5, 0.6 }, { -0.8, 1.2, 1.2, -0.6 } } do
					M.cyl("MushroomStem", v3(p[1], p[2] * 0.5, p[4]), p[2], 0.6, rgb(244, 232, 208))
					M.cyl("MushroomCap", v3(p[1], p[2], p[4]), 0.7, p[3], rgb(226, 72, 62))
					M.cyl(
						"MushroomSpot",
						v3(p[1], p[2] + 0.4, p[4]),
						0.2,
						p[3] * 0.4,
						rgb(255, 246, 230)
					)
				end
			end,
			function(M)
				M.cyl("NestRing", v3(0, 0.4, 0), 0.8, 2.7, rgb(142, 104, 62), MAT.Wood)
				M.ball("DinoEgg", v3(0.45, 1.3, 0.3), 1.5, rgb(236, 224, 180))
				M.ball("DinoEgg", v3(-0.55, 1.2, -0.3), 1.3, rgb(122, 204, 168))
				M.ball("DinoEggSpot", v3(0.75, 1.7, 0.1), 0.6, rgb(210, 142, 84))
			end,
			function(M)
				M.cyl("FernPot", v3(0, 0.3, 0), 0.6, 1.4, rgb(98, 70, 46), MAT.Ground)
				for k = 0, 4 do
					local a = k * math.pi * 0.4
					M.beam(
						"FernLeaf",
						v3(0, 0.4, 0),
						v3(math.cos(a) * 1.7, 2.5 + k % 2, math.sin(a) * 1.7),
						0.5,
						if k % 2 == 0 then rgb(66, 172, 66) else rgb(112, 210, 78),
						MAT.Grass
					)
				end
			end,
		},
	},
	DeepWaters = {
		Body = rgb(54, 112, 142),
		BodyMat = MAT.Rock,
		Dark = rgb(26, 70, 104),
		DarkMat = MAT.Slate,
		Trim = rgb(255, 140, 156),
		TrimMat = MAT.SmoothPlastic,
		Glow = rgb(84, 246, 255),
		Round = true,
		ArchPostX = 2.8,
		ArchPostSize = 2.8,
		Props = {
			function(M)
				M.box("CoralRock", v3(0, 0.4, 0), v3(2.4, 0.9, 2.2), rgb(74, 126, 150), MAT.Rock)
				for k, p in { { -0.8, 3.0, 0.4 }, { 0, 4.0, -0.2 }, { 0.8, 2.7, 0.3 } } do
					local color = if k == 2 then rgb(255, 112, 150) else rgb(255, 158, 92)
					local tip = v3(p[1] * 1.5, p[2], p[3] * 2)
					M.beam("CoralBranch", v3(p[1] * 0.4, 0.5, p[3]), tip, 0.6, color)
					M.ball("CoralTip", tip, 1.0, color:Lerp(rgb(255, 255, 255), 0.35))
				end
			end,
			function(M)
				M.cyl("ClamSand", v3(0, 0.2, 0), 0.4, 2.6, rgb(232, 214, 168), MAT.Sand)
				M.box("ClamShellLow", v3(0, 0.7, 0), v3(2.5, 0.6, 2.0), rgb(240, 170, 206))
				M.box(
					"ClamShellTop",
					v3(0, 1.6, 0.7),
					v3(2.5, 0.5, 2.1),
					rgb(250, 196, 222),
					nil,
					CFrame.Angles(-0.9, 0, 0)
				)
				M.ball("ClamPearl", v3(0, 1.3, -0.2), 1.0, rgb(250, 252, 255), NEON)
			end,
			function(M)
				M.box("KelpRock", v3(0, 0.3, 0), v3(2.0, 0.7, 2.0), rgb(60, 108, 132), MAT.Rock)
				for k, p in { { -0.6, 5.0 }, { 0.1, 6.4 }, { 0.7, 4.2 } } do
					local bend = if k % 2 == 0 then 0.5 else -0.5
					local mid = v3(p[1] + bend, p[2] * 0.5, 0.3 * k - 0.6)
					M.beam("KelpStem", v3(p[1], 0.4, 0.3 * k - 0.6), mid, 0.45, rgb(48, 168, 112))
					M.beam("KelpLeaf", mid, v3(p[1], p[2], 0.3 * k - 0.6), 0.45, rgb(96, 214, 126))
				end
			end,
		},
	},
	Hell = {
		Body = rgb(58, 40, 44),
		BodyMat = MAT.Basalt,
		Dark = rgb(34, 24, 28),
		DarkMat = MAT.Slate,
		Trim = rgb(110, 48, 40),
		TrimMat = MAT.Basalt,
		Glow = rgb(255, 104, 28),
		Round = false,
		ArchPostX = -0.13,
		ArchPostSize = 3.4,
		Props = {
			function(M)
				M.box("SkullJaw", v3(0, 0.5, -0.1), v3(1.6, 0.8, 1.6), rgb(214, 200, 180))
				M.ball("SkullHead", v3(0, 1.9, 0), 2.5, rgb(236, 224, 204))
				for _, s in { -1, 1 } do
					M.ball("SkullEye", v3(s * 0.55, 1.9, 0.95), 0.75, rgb(255, 104, 28), NEON)
					M.spike(
						"SkullHorn",
						v3(s * 0.9, 2.5, 0),
						1.8,
						0.8,
						0.7,
						rgb(86, 34, 34),
						nil,
						CFrame.Angles(0, 0, -s * 0.5)
					)
				end
			end,
			function(M)
				M.cyl("FireBowlStem", v3(0, 0.9, 0), 1.8, 0.8, rgb(48, 34, 38), MAT.Metal)
				M.cyl("FireBowl", v3(0, 2.1, 0), 0.9, 2.4, rgb(70, 44, 44), MAT.Metal)
				M.spike("FireFlame", v3(0, 2.4, 0), 2.8, 1.5, 1.3, rgb(255, 112, 30), NEON)
				M.spike("FireFlameCore", v3(0, 2.4, 0), 1.9, 0.8, 1.5, rgb(255, 214, 90), NEON)
			end,
			function(M)
				M.box("LavaRock", v3(0, 0.6, 0), v3(2.4, 1.3, 2.2), rgb(44, 30, 34), MAT.Basalt)
				M.box("LavaCrack", v3(0, 0.7, 0), v3(2.5, 0.25, 1.2), rgb(255, 96, 24), NEON)
				M.spike("LavaSpike", v3(0.4, 1.2, 0.2), 3.0, 1.2, 1.1, rgb(38, 26, 30), MAT.Basalt)
				M.spike(
					"LavaSpike",
					v3(-0.7, 1.2, -0.3),
					2.0,
					0.9,
					0.9,
					rgb(66, 34, 36),
					MAT.Basalt
				)
			end,
		},
	},
	AncientRuins = {
		Body = rgb(196, 180, 144),
		BodyMat = MAT.Sandstone,
		Dark = rgb(146, 130, 100),
		DarkMat = MAT.Cobblestone,
		Trim = rgb(224, 208, 170),
		TrimMat = MAT.Limestone,
		Glow = rgb(82, 238, 224),
		Round = false,
		ArchPostX = 0.8,
		ArchPostSize = 3.2,
		Props = {
			function(M)
				M.box(
					"BrazierFoot",
					v3(0, 0.3, 0),
					v3(1.8, 0.6, 1.8),
					rgb(168, 150, 116),
					MAT.Sandstone
				)
				M.cyl("BrazierStem", v3(0, 1.4, 0), 1.8, 0.8, rgb(196, 180, 144), MAT.Sandstone)
				M.cyl("BrazierBowl", v3(0, 2.5, 0), 0.7, 2.2, rgb(206, 158, 66), MAT.Metal)
				M.spike("BrazierFlame", v3(0, 2.7, 0), 2.2, 1.2, 1.1, rgb(255, 156, 54), NEON)
			end,
			function(M)
				M.box(
					"ColumnFoot",
					v3(0, 0.3, 0),
					v3(2.4, 0.6, 2.4),
					rgb(168, 150, 116),
					MAT.Sandstone
				)
				M.cyl("ColumnDrum", v3(0, 1.5, 0), 1.9, 1.8, rgb(214, 198, 160), MAT.Sandstone)
				M.cyl(
					"ColumnBroken",
					v3(0.1, 3.0, 0),
					1.4,
					1.7,
					rgb(196, 180, 144),
					MAT.Sandstone,
					CFrame.Angles(0.16, 0, 0.12)
				)
				M.box(
					"ColumnMoss",
					v3(-0.5, 0.8, 0.5),
					v3(1.2, 0.5, 1.4),
					rgb(98, 148, 72),
					MAT.Grass
				)
			end,
			function(M)
				M.cyl("UrnFoot", v3(0, 0.25, 0), 0.5, 1.2, rgb(150, 84, 52))
				M.ball("UrnBody", v3(0, 1.5, 0), 2.3, rgb(196, 112, 66))
				M.cyl("UrnBand", v3(0, 1.6, 0), 0.4, 2.35, rgb(82, 238, 224), NEON)
				M.cyl("UrnNeck", v3(0, 2.9, 0), 0.9, 0.9, rgb(196, 112, 66))
				M.cyl("UrnLip", v3(0, 3.4, 0), 0.3, 1.4, rgb(150, 84, 52))
			end,
		},
	},
	MythicalParadise = {
		Body = rgb(244, 240, 232),
		BodyMat = MAT.Marble,
		Dark = rgb(206, 190, 160),
		DarkMat = MAT.Marble,
		Trim = rgb(255, 210, 78),
		TrimMat = MAT.Metal,
		Glow = rgb(140, 226, 255),
		Round = true,
		ArchPostX = 0.8,
		ArchPostSize = 2.8,
		Props = {
			function(M)
				M.cyl("BlossomUrn", v3(0, 0.7, 0), 1.4, 1.7, rgb(250, 246, 240), MAT.Marble)
				M.cyl("BlossomUrnRim", v3(0, 1.4, 0), 0.3, 2.1, rgb(255, 210, 78), MAT.Metal)
				M.cyl("BlossomTrunk", v3(0, 2.3, 0), 1.8, 0.5, rgb(122, 82, 74), MAT.Wood)
				M.ball("BlossomCrown", v3(0, 3.9, 0), 2.5, rgb(255, 176, 214))
				M.ball("BlossomCrown", v3(0.8, 3.3, 0.5), 1.6, rgb(255, 206, 230))
				M.ball("BlossomCrown", v3(-0.8, 3.4, -0.4), 1.7, rgb(255, 152, 200))
			end,
			function(M)
				M.box("OrbPlinth", v3(0, 0.3, 0), v3(2.0, 0.6, 2.0), rgb(255, 210, 78), MAT.Metal)
				M.cyl("OrbColumn", v3(0, 1.8, 0), 2.5, 1.2, rgb(250, 246, 240), MAT.Marble)
				M.cyl("OrbCapital", v3(0, 3.2, 0), 0.4, 1.8, rgb(255, 210, 78), MAT.Metal)
				M.ball("OrbGlow", v3(0, 4.1, 0), 1.6, rgb(140, 226, 255), NEON)
			end,
			function(M)
				M.cyl("FountainBowl", v3(0, 0.4, 0), 0.8, 2.6, rgb(250, 246, 240), MAT.Marble)
				M.cyl("FountainWater", v3(0, 0.85, 0), 0.2, 2.2, rgb(110, 210, 255), NEON)
				M.cyl("FountainStem", v3(0, 1.6, 0), 1.8, 0.6, rgb(255, 210, 78), MAT.Metal)
				M.cyl("FountainTop", v3(0, 2.5, 0), 0.3, 1.5, rgb(250, 246, 240), MAT.Marble)
				M.ball("FountainSpray", v3(0, 2.9, 0), 0.9, rgb(176, 236, 255), NEON)
			end,
		},
	},
	ShadowRealm = {
		Body = rgb(44, 34, 66),
		BodyMat = MAT.Slate,
		Dark = rgb(24, 18, 38),
		DarkMat = MAT.Slate,
		Trim = rgb(92, 56, 140),
		TrimMat = MAT.Metal,
		Glow = rgb(206, 92, 255),
		Round = false,
		ArchPostX = 1.0,
		ArchPostSize = 2.8,
		Props = {
			function(M)
				crystals(M, rgb(190, 84, 255), rgb(255, 92, 214), rgb(34, 26, 52), MAT.Slate)
			end,
			function(M)
				M.box("EyePedestal", v3(0, 0.8, 0), v3(1.5, 1.7, 1.5), rgb(34, 26, 52), MAT.Slate)
				M.box(
					"EyePedestalTrim",
					v3(0, 1.7, 0),
					v3(2.0, 0.3, 2.0),
					rgb(92, 56, 140),
					MAT.Metal
				)
				M.ball("EyeOrb", v3(0, 2.8, 0), 2.1, rgb(238, 226, 255))
				M.ball("EyeIris", v3(0, 2.8, 0.65), 1.2, rgb(190, 84, 255), NEON)
				M.ball("EyePupil", v3(0, 2.8, 1.1), 0.55, rgb(14, 10, 22))
			end,
			function(M)
				lantern(M, rgb(44, 34, 66), MAT.Metal, rgb(92, 56, 140), rgb(206, 92, 255))
			end,
		},
	},
	HarvestFields = {
		Body = rgb(150, 98, 54),
		BodyMat = MAT.WoodPlanks,
		Dark = rgb(104, 66, 38),
		DarkMat = MAT.Wood,
		Trim = rgb(178, 48, 42),
		TrimMat = MAT.WoodPlanks,
		Glow = rgb(255, 190, 84),
		Round = false,
		ArchPostX = 0.6,
		ArchPostSize = 2.4,
		Props = {
			function(M)
				M.ball("PumpkinSide", v3(-0.5, 1.0, 0), 1.9, rgb(232, 116, 26))
				M.ball("PumpkinSide", v3(0.5, 1.0, 0), 1.9, rgb(232, 116, 26))
				M.ball("PumpkinCore", v3(0, 1.05, 0.1), 2.1, rgb(255, 142, 36))
				M.cyl("PumpkinStem", v3(0, 2.2, 0), 0.7, 0.4, rgb(92, 134, 58), MAT.Wood)
				M.box("PumpkinSmile", v3(0, 0.8, 1.05), v3(1.0, 0.3, 0.3), rgb(255, 224, 110), NEON)
				for _, s in { -1, 1 } do
					M.box(
						"PumpkinEye",
						v3(s * 0.38, 1.4, 1.0),
						v3(0.35, 0.35, 0.3),
						rgb(255, 224, 110),
						NEON
					)
				end
			end,
			function(M)
				M.box("HayBale", v3(0, 0.9, 0), v3(2.6, 1.8, 2.0), rgb(236, 192, 88), MAT.Grass)
				for _, x in { -0.7, 0.7 } do
					M.box("HayRope", v3(x, 0.9, 0), v3(0.2, 1.9, 2.1), rgb(150, 98, 54), MAT.Fabric)
				end
				M.box(
					"HayBaleTop",
					v3(0.2, 2.4, 0),
					v3(1.8, 1.3, 1.6),
					rgb(248, 208, 108),
					MAT.Grass
				)
			end,
			function(M)
				lantern(M, rgb(120, 78, 44), MAT.Wood, rgb(178, 48, 42), rgb(255, 200, 96))
			end,
		},
	},
	PhantomHarbor = {
		Body = rgb(92, 72, 56),
		BodyMat = MAT.Wood,
		Dark = rgb(56, 44, 38),
		DarkMat = MAT.Wood,
		Trim = rgb(196, 168, 120),
		TrimMat = MAT.Fabric,
		Glow = rgb(78, 255, 186),
		Round = true,
		ArchPostX = -0.24,
		ArchPostSize = 2.4,
		Props = {
			function(M)
				barrel(M, rgb(128, 88, 56), MAT.Wood, rgb(70, 78, 82), rgb(96, 66, 44), false)
			end,
			function(M)
				lantern(M, rgb(74, 56, 44), MAT.Wood, rgb(60, 70, 74), rgb(78, 255, 186))
			end,
			function(M)
				M.box(
					"CrateBig",
					v3(-0.2, 1.0, 0),
					v3(2.0, 2.0, 2.0),
					rgb(140, 100, 64),
					MAT.WoodPlanks
				)
				M.box("CrateBand", v3(-0.2, 1.0, 0), v3(2.1, 0.3, 2.1), rgb(74, 56, 44), MAT.Wood)
				M.cyl("RopeCoil", v3(-0.2, 2.2, 0), 0.5, 1.6, rgb(206, 178, 128), MAT.Fabric)
				M.cyl("RopeCoil", v3(-0.2, 2.6, 0), 0.4, 1.2, rgb(186, 158, 110), MAT.Fabric)
			end,
		},
	},
	NuclearWasteland = {
		Body = rgb(92, 98, 104),
		BodyMat = MAT.Concrete,
		Dark = rgb(52, 58, 64),
		DarkMat = MAT.Metal,
		Trim = rgb(255, 206, 40),
		TrimMat = MAT.Metal,
		Glow = rgb(96, 255, 70),
		Round = false,
		ArchPostX = 0.8,
		ArchPostSize = 2.6,
		Props = {
			function(M)
				barrel(M, rgb(236, 188, 36), MAT.Metal, rgb(36, 40, 44), rgb(96, 255, 70), true)
				M.box("BarrelOoze", v3(0.5, 1.7, 0.85), v3(0.6, 2.2, 0.5), rgb(96, 255, 70), NEON)
			end,
			function(M)
				M.cyl("SignPost", v3(0, 1.8, 0), 3.6, 0.4, rgb(120, 126, 132), MAT.Metal)
				M.box(
					"SignPlate",
					v3(0, 4.2, 0),
					v3(2.0, 2.0, 0.3),
					rgb(255, 206, 40),
					MAT.Metal,
					CFrame.Angles(0, 0, math.pi * 0.25)
				)
				M.cyl(
					"SignSymbol",
					v3(0, 4.2, 0.1),
					0.4,
					1.2,
					rgb(28, 30, 34),
					nil,
					CFrame.Angles(math.pi * 0.5, 0, 0)
				)
				M.box("SignFoot", v3(0, 0.25, 0), v3(1.4, 0.5, 1.4), rgb(92, 98, 104), MAT.Concrete)
			end,
			function(M)
				M.cyl("VentPipe", v3(0, 1.5, 0), 3.0, 1.3, rgb(120, 126, 132), MAT.Metal)
				M.cyl("VentFlange", v3(0, 0.3, 0), 0.6, 2.0, rgb(150, 86, 50), MAT.CorrodedMetal)
				M.box(
					"VentElbow",
					v3(0, 3.2, 0.5),
					v3(1.3, 1.3, 2.2),
					rgb(120, 126, 132),
					MAT.Metal
				)
				M.box("VentGlow", v3(0, 3.2, 1.6), v3(0.9, 0.9, 0.2), rgb(96, 255, 70), NEON)
			end,
		},
	},
}

local Kit = {}

local function styleOf(themeId: string): Style
	return assert(STYLES[themeId], "[TrackDetailKit] No style for biome " .. themeId)
end

local function shaft(M: Maker, S: Style, name: string, pos: Vector3, h: number, w: number)
	local part = if S.Round
		then M.cyl(name, pos, h, w * 1.1, S.Body, S.BodyMat)
		else M.box(name, pos, v3(w, h, w), S.Body, S.BodyMat)
	part.CastShadow = true
end

local function flatFrame(at: Vector3, look: Vector3): CFrame
	local flat = Vector3.new(look.X, 0, look.Z)
	return CFrame.lookAt(at, at + (if flat.Magnitude > 1e-3 then flat else -Vector3.zAxis))
end

function Kit.AddProp(parent: Instance, themeId: string, cf: CFrame, variant: number)
	local props = styleOf(themeId).Props
	props[(variant - 1) % #props + 1](makeMaker(parent, cf))
end

-- =============================================================================
-- SUPPORTS
-- =============================================================================

-- Carries a road from its underside down to `footY` (the world floor unless given).
-- `top` is the center of the deck's underside.
function Kit.AddPier(
	parent: Instance,
	themeId: string,
	top: Vector3,
	look: Vector3,
	width: number,
	length: number,
	footY: number?
)
	local S = styleOf(themeId)
	local M = makeMaker(parent, flatFrame(top, look))
	local h = top.Y - (footY or (WORLD_FLOOR_Y - 2))
	if h < 5 then
		return
	end
	local isShort = footY ~= nil

	if width > 40 then
		-- Plaza: a colonnade under two long girders
		local lx, lz = width * 0.38, length * 0.3
		M.box("PierCap", v3(0, -0.8, 0), v3(width - 2, 1.6, length * 0.82), S.Dark, S.DarkMat)
		for _, z in { -lz, lz } do
			M.box("PierGirder", v3(0, -2.6, z), v3(width - 6, 2.2, 3.4), S.Trim, S.TrimMat)
			for _, x in { -lx, 0, lx } do
				shaft(M, S, "PierShaft", v3(x, -h * 0.5 - 1.6, z), h - 3.2, 4.6)
				M.box("PierCapital", v3(x, -4.4, z), v3(6.4, 1.6, 6.4), S.Body, S.BodyMat)
				M.box("PierBand", v3(x, -h * 0.55, z), v3(6, 1.2, 6), S.Trim, S.TrimMat)
				M.box("PierFoot", v3(x, -h + 2.2, z), v3(8, 4.4, 8), S.Dark, S.DarkMat)
			end
		end
	elseif width >= 13 then
		-- Main road: twin legs with a cross tie and knee braces
		local lx = width * 0.5 - 2.4
		M.box("PierCap", v3(0, -0.8, 0), v3(width + 1.2, 1.7, 4.4), S.Dark, S.DarkMat)
		M.box("PierGirder", v3(0, -2.2, 0), v3(width - 1, 1.2, 3.2), S.Trim, S.TrimMat)
		local tieY = -math.min(h * 0.5, 17)
		M.box("PierTie", v3(0, tieY, 0), v3(lx * 2, 1.5, 1.5), S.Dark, S.DarkMat)
		for _, s in { -1, 1 } do
			shaft(M, S, "PierShaft", v3(s * lx, -h * 0.5 - 1.2, 0), h - 2.4, 2.6)
			M.box("PierBand", v3(s * lx, tieY, 0), v3(3.7, 2.2, 3.7), S.Trim, S.TrimMat)
			M.box("PierFoot", v3(s * lx, -h + 2, 0), v3(5, 4, 5), S.Dark, S.DarkMat)
			M.beam("PierBrace", v3(s * lx, -9.5, 0), v3(s * 1.2, -2.6, 0), 1.1, S.Body, S.BodyMat)
		end
	else
		-- Side road: one mast with a spreading head
		M.box("PierCap", v3(0, -0.6, 0), v3(width + 0.8, 1.3, 3.4), S.Dark, S.DarkMat)
		shaft(M, S, "PierShaft", v3(0, -h * 0.5 - 0.5, 0), h - 1, 2.6)
		for _, s in { -1, 1 } do
			M.beam(
				"PierBrace",
				v3(0, -math.min(7, h * 0.7), 0),
				v3(s * width * 0.42, -1, 0),
				1,
				S.Body,
				S.BodyMat
			)
		end
		if not isShort then
			M.box(
				"PierBand",
				v3(0, -math.min(h * 0.4, 14), 0),
				v3(3.7, 1.4, 3.7),
				S.Trim,
				S.TrimMat
			)
			M.box("PierFoot", v3(0, -h + 2, 0), v3(5.4, 4, 5.4), S.Dark, S.DarkMat)
		end
	end
end

-- Stepped tower under a landing pad
function Kit.AddPedestal(
	parent: Instance,
	themeId: string,
	top: Vector3,
	width: number,
	length: number
)
	local S = styleOf(themeId)
	local M = makeMaker(parent, CFrame.new(top))
	local h = top.Y - (WORLD_FLOOR_Y - 2)
	M.box("PadCapital", v3(0, -0.7, 0), v3(width + 1, 1.5, length * 0.9), S.Trim, S.TrimMat)
	M.box("PadNeck", v3(0, -2.4, 0), v3(width * 0.82, 2.2, length * 0.68), S.Dark, S.DarkMat)
	local body = M.box(
		"PadShaft",
		v3(0, -h * 0.5 - 1.5, 0),
		v3(width * 0.6, h - 3, length * 0.46),
		S.Body,
		S.BodyMat
	)
	body.CastShadow = true
	for _, f in { 0.32, 0.64 } do
		M.box(
			"PadBand",
			v3(0, -h * f, 0),
			v3(width * 0.6 + 1.1, 1.3, length * 0.46 + 1.1),
			S.Trim,
			S.TrimMat
		)
	end
	M.box(
		"PadGlowBand",
		v3(0, -5.2, 0),
		v3(width * 0.6 + 0.3, 0.5, length * 0.46 + 0.3),
		S.Glow,
		NEON
	)
	M.box("PadFoot", v3(0, -h + 2.4, 0), v3(width * 0.86, 4.8, length * 0.66), S.Dark, S.DarkMat)
end

-- One mast that carries two narrow roads side by side
function Kit.AddTwinSupport(
	parent: Instance,
	themeId: string,
	top: Vector3,
	halfGap: number,
	width: number,
	footY: number?
)
	local S = styleOf(themeId)
	local M = makeMaker(parent, CFrame.new(top))
	local h = top.Y - (footY or (WORLD_FLOOR_Y - 2))
	if h < 2 then
		return
	end
	M.box("PierCap", v3(0, -0.6, 0), v3(halfGap * 2 + width, 1.3, 2.8), S.Dark, S.DarkMat)
	shaft(M, S, "PierShaft", v3(0, -h * 0.5 - 0.5, 0), h - 1, 2.8)
	for _, s in { -1, 1 } do
		M.box("PierSaddle", v3(s * halfGap, -0.2, 0), v3(width + 0.9, 0.9, 3.8), S.Trim, S.TrimMat)
		if h > 9 then
			M.beam("PierBrace", v3(0, -8, 0), v3(s * halfGap, -1, 0), 1, S.Body, S.BodyMat)
		end
	end
	if not footY then
		M.box("PierBand", v3(0, -h * 0.4, 0), v3(4, 1.4, 4), S.Trim, S.TrimMat)
		M.box("PierFoot", v3(0, -h + 2, 0), v3(6, 4, 6), S.Dark, S.DarkMat)
	end
end

-- Brackets under posts that stand just outside the deck edge
function Kit.AddOutrigger(
	parent: Instance,
	themeId: string,
	cf: CFrame,
	halfW: number,
	postX: number,
	depth: number
)
	local S = styleOf(themeId)
	local M = makeMaker(parent, cf)
	M.box(
		"BracketBeam",
		v3(0, -DECK_THICKNESS - 0.5, 0),
		v3(postX * 2 + 1.6, 1.1, depth * 0.7),
		S.Dark,
		S.DarkMat
	)
	local reach = postX + 1.7 - halfW
	for _, s in { -1, 1 } do
		M.box(
			"BracketBlock",
			v3(s * (halfW + reach * 0.5), -1.35, 0),
			v3(reach, 2.7, depth),
			S.Body,
			S.BodyMat
		)
		M.beam(
			"BracketBrace",
			v3(s * (postX + 0.6), -3.2, 0),
			v3(s * math.max(0.5, postX - 4.5), -6.2, 0),
			0.9,
			S.Trim,
			S.TrimMat
		)
		M.beam(
			"BracketBrace",
			v3(s * math.max(0.5, postX - 4.5), -6.2, 0),
			v3(s * math.max(0.5, postX - 4.5), -2.8, 0),
			0.9,
			S.Trim,
			S.TrimMat
		)
	end
end

-- Pylons and cross bracing that carry a WallRun wall over its chasm
function Kit.AddWallRunSupports(
	parent: Instance,
	themeId: string,
	cf: CFrame,
	length: number,
	height: number,
	side: number,
	laneHalfW: number
)
	local S = styleOf(themeId)
	local wallX = side * (laneHalfW + 1.2)
	local postX = side * (laneHalfW + 4.8)
	local count = math.clamp(math.round(length / 19), 3, 4)
	local heads: { Vector3 } = {}
	for i = 1, count do
		local z = length * 0.43 - (i - 1) / (count - 1) * length * 0.86
		local at = (cf * CFrame.new(postX, 0, z)).Position
		table.insert(heads, at)
		local M = makeMaker(parent, flatFrame(at, cf.LookVector))
		local topY = height * 0.74
		local footY = WORLD_FLOOR_Y - 2 - at.Y
		shaft(M, S, "WallPylon", v3(0, (topY + footY) * 0.5, 0), topY - footY, 2.5)
		M.box("WallPylonFoot", v3(0, footY + 2, 0), v3(5.6, 4, 5.6), S.Dark, S.DarkMat)
		M.box("WallPylonCollar", v3(0, -1.2, 0), v3(3.8, 1.8, 3.8), S.Trim, S.TrimMat)
		M.box("WallPylonCap", v3(0, topY + 0.4, 0), v3(3.4, 1, 3.4), S.Trim, S.TrimMat)
		M.box("WallPylonGlow", v3(0, topY + 1.2, 0), v3(1.4, 0.9, 1.4), S.Glow, NEON)
		local inward = wallX - postX
		for _, y in { 1.2, height * 0.66 } do
			M.box(
				"WallPylonArm",
				v3(inward * 0.5, y, 0),
				v3(math.abs(inward), 1.5, 1.9),
				S.Dark,
				S.DarkMat
			)
		end
		M.beam("WallPylonBrace", v3(0, -10, 0), v3(inward, 0.4, 0), 1.3, S.Body, S.BodyMat)
	end
	local W = makeMaker(parent, CFrame.identity)
	for i = 1, count - 1 do
		local a, b = heads[i], heads[i + 1]
		W.beam("WallCrossTie", a - v3(0, 5, 0), b - v3(0, 5, 0), 1.2, S.Dark, S.DarkMat)
		W.beam("WallCrossBrace", a - v3(0, 5, 0), b - v3(0, 19, 0), 0.9, S.Trim, S.TrimMat)
		W.beam("WallCrossBrace", b - v3(0, 5, 0), a - v3(0, 19, 0), 0.9, S.Trim, S.TrimMat)
	end
	-- Set pieces along the top edge
	for i = 1, count do
		local z = length * 0.34 - (i - 1) / (count - 1) * length * 0.68
		Kit.AddProp(parent, themeId, cf * CFrame.new(wallX, height - 0.1, z), i)
	end
end

-- =============================================================================
-- ARCHES
-- =============================================================================

-- What each biome adds on top of its plain arch. `side` = arch post line, `top` side by side.
local ARCH_DETAIL: { [string]: (M: Maker, S: Style, sideX: number) -> () } = {
	Winter = function(M, S, sideX)
		for _, s in { -1, 1 } do
			for k, p in { { 3.0, 7, 0.5 }, { 6.0, 5, 0.75 }, { 9.4, 4, 0.95 } } do
				local lean = CFrame.Angles(0, 0, s * p[3])
				local x = s * (sideX + 4.4 - p[1] * 0.44)
				M.spike(
					"GlacierShard",
					v3(x, p[1], if k % 2 == 0 then 0.7 else -0.7),
					p[2],
					1.6,
					1.4,
					S.Glow,
					MAT.Ice,
					lean
				)
			end
			M.box(
				"GlacierSnow",
				v3(s * (sideX - 2.1), 15.2, 0),
				v3(2.8, 0.9, 2.9),
				S.Trim,
				S.TrimMat,
				CFrame.Angles(0, 0, s * 0.42)
			)
			M.ball("GlacierDrift", v3(s * (sideX + 4.7), 1.7, 0.9), 2.8, S.Trim, S.TrimMat)
		end
	end,
	PrehistoricForest = function(M, _S, sideX)
		local leaf, vine = rgb(74, 172, 62), rgb(52, 128, 56)
		for _, s in { -1, 1 } do
			for k = 0, 2 do
				M.ball(
					"DinoRibKnuckle",
					v3(s * (sideX + 0.1 + k * 0.85), 2.6 + k * 4.0, 0),
					2.9,
					rgb(222, 212, 184)
				)
			end
			M.beam(
				"RibVine",
				v3(s * (sideX + 1.4), 10.6, 1.2),
				v3(s * (sideX + 1.8), 3.4, 1.2),
				0.5,
				vine
			)
			M.ball("RibLeaves", v3(s * (sideX + 1.2), 11.4, 0.4), 3.0, leaf, MAT.Grass)
			M.ball(
				"RibLeaves",
				v3(s * (sideX - 0.4), 13.0, -0.4),
				2.2,
				rgb(116, 206, 78),
				MAT.Grass
			)
			M.spike(
				"DinoRibTip",
				v3(s * (sideX - 6.2), 18.4, 0),
				3.4,
				1.5,
				1.5,
				rgb(236, 228, 206),
				nil,
				CFrame.Angles(0, 0, s * 1.0)
			)
		end
	end,
	DeepWaters = function(M, S, sideX)
		local r = sideX + 2.8
		local pink, orange = rgb(255, 116, 152), rgb(255, 164, 96)
		for _, s in { -1, 1 } do
			M.cyl("CoralArchLeg", v3(s * r, 2.4, 0), 5.2, 2.4, S.Body, S.BodyMat)
			M.cyl("CoralArchCollar", v3(s * r, 4.4, 0), 0.9, 3.1, S.Trim, S.TrimMat)
			for k, p in { { 5.4, 8.4, 2.2 }, { 8.2, 12.0, 2.4 } } do
				local color = if k == 1 then orange else pink
				local tip = v3(s * (r + p[3]), p[2], 0.8)
				M.beam("CoralArchBranch", v3(s * (r - (k - 1) * 0.9), p[1], 0), tip, 0.9, color)
				M.ball("CoralArchTip", tip, 1.5, color:Lerp(rgb(255, 255, 255), 0.3))
			end
			M.ball("CoralArchBarnacle", v3(s * r, 1.6, 1.1), 1.4, rgb(238, 226, 200))
			M.beam(
				"CoralArchKelp",
				v3(s * r * 0.5, r * 0.866 + 3.2, 0.9),
				v3(s * r * 0.5, r * 0.866 - 0.8, 0.9),
				0.5,
				rgb(58, 180, 120)
			)
		end
		M.box("CoralArchShell", v3(0, r + 4.6, 0), v3(3.8, 2.4, 1.6), rgb(250, 196, 222))
		M.ball("CoralArchPearl", v3(0, r + 4.8, 0.9), 1.7, rgb(250, 252, 255), NEON)
	end,
	Hell = function(M, S, sideX)
		for _, s in { -1, 1 } do
			for k = 0, 2 do
				local y = 2.6 + k * 3.6
				M.box(
					"HellHornRing",
					v3(s * (sideX + 0.3 + k * 0.63), y, 0),
					v3(3.3, 0.8, 3.3),
					S.Trim,
					S.TrimMat,
					CFrame.Angles(0, 0, s * -0.17)
				)
				M.spike(
					"HellHornThorn",
					v3(s * (sideX + 1.4 + k * 0.63), y, 0),
					2.8,
					1.2,
					1.1,
					S.Dark,
					S.DarkMat,
					CFrame.Angles(0, 0, s * -1.0)
				)
			end
			M.box(
				"HellHornVein",
				v3(s * (sideX + 0.4), 6.2, 1.25),
				v3(0.5, 11, 0.5),
				S.Glow,
				NEON,
				CFrame.Angles(0, 0, s * -0.17)
			)
			-- A chain across the gate
			M.beam(
				"HellChain",
				v3(s * (sideX + 1.8), 11.8, 0),
				v3(s * sideX * 0.4, 9.6, 0),
				0.6,
				rgb(78, 70, 74),
				MAT.Metal
			)
		end
		M.beam(
			"HellChain",
			v3(-sideX * 0.4, 9.6, 0),
			v3(sideX * 0.4, 9.6, 0),
			0.6,
			rgb(78, 70, 74),
			MAT.Metal
		)
		M.ball("HellGateSkull", v3(0, 9.7, 0), 2.6, rgb(236, 224, 204))
		for _, s in { -1, 1 } do
			M.ball("HellGateSkullEye", v3(s * 0.55, 9.9, 1.0), 0.75, S.Glow, NEON)
		end
	end,
	AncientRuins = function(M, S, sideX)
		for _, s in { -1, 1 } do
			local x = s * (sideX + 0.8)
			M.box("TempleCapital", v3(x, 15.6, 0), v3(4.6, 1.2, 4.6), S.Trim, S.TrimMat)
			M.box("TempleCapital", v3(x, 14.7, 0), v3(3.9, 0.8, 3.9), S.Dark, S.DarkMat)
			for _, y in { 4.2, 9.6 } do
				M.box("TempleBand", v3(x, y, 0), v3(3.5, 0.6, 3.5), S.Dark, S.DarkMat)
			end
			M.box("TempleGlyph", v3(x, 7, 0), v3(1.2, 3.2, 3.4), S.Glow, NEON)
			M.box(
				"TempleVine",
				v3(s * (sideX - 0.6), 14, 1.7),
				v3(0.9, 5.4, 0.5),
				rgb(86, 140, 66),
				MAT.Grass
			)
			M.box(
				"TempleVine",
				v3(s * sideX * 0.6, 14.9, 1.8),
				v3(0.7, 3.6, 0.5),
				rgb(104, 158, 76),
				MAT.Grass
			)
			M.box("TempleMoss", v3(x, 2, s * 0.6), v3(3.7, 1.4, 3.2), rgb(98, 148, 72), MAT.Grass)
		end
		M.box("TempleCornice", v3(0, 19.6, 0), v3(sideX * 1.9, 1, 4.6), S.Trim, S.TrimMat)
		M.box("TempleStep", v3(0, 20.7, 0), v3(sideX * 1.3, 1.4, 3.6), S.Body, S.BodyMat)
		M.box("TempleStep", v3(0, 22, 0), v3(sideX * 0.7, 1.4, 2.8), S.Trim, S.TrimMat)
		M.box(
			"TempleSunDisc",
			v3(0, 20.6, 0),
			v3(5, 3.6, 3.6),
			rgb(255, 206, 90),
			MAT.Metal,
			CFrame.Angles(0, math.pi * 0.5, 0),
			Enum.PartType.Cylinder
		)
		M.box(
			"TempleSunCore",
			v3(0, 20.6, 0),
			v3(5.3, 1.8, 1.8),
			S.Glow,
			NEON,
			CFrame.Angles(0, math.pi * 0.5, 0),
			Enum.PartType.Cylinder
		)
	end,
	MythicalParadise = function(M, S, sideX)
		for _, s in { -1, 1 } do
			local x = s * (sideX + 0.8)
			for _, y in { 2.4, 8, 13.6 } do
				M.cyl("RoyalColumnRing", v3(x, y, 0), 0.7, 3.1, S.Trim, S.TrimMat)
			end
			M.box("RoyalCapital", v3(x, 15, 0), v3(4, 1.1, 4), S.Trim, S.TrimMat)
			M.beam(
				"RoyalSwag",
				v3(s * sideX, 15.4, 1.5),
				v3(s * sideX * 0.45, 13.6, 1.5),
				0.8,
				rgb(66, 104, 222),
				MAT.Fabric
			)
			M.beam(
				"RoyalSwag",
				v3(s * sideX * 0.45, 13.6, 1.5),
				v3(0, 15.4, 1.5),
				0.8,
				rgb(66, 104, 222),
				MAT.Fabric
			)
			M.ball("RoyalBlossom", v3(x, 17.6, 0), 2.8, rgb(255, 176, 214))
			M.ball("RoyalBlossom", v3(x - s * 1.4, 17.9, 0.5), 1.9, rgb(255, 206, 230))
			M.spike("RoyalCrownPoint", v3(s * 1.5, 20, 0), 2.2, 1.1, 1.0, S.Trim, S.TrimMat)
		end
		M.ball("RoyalCrownGem", v3(0, 20.6, 0), 1.7, S.Glow, NEON)
	end,
	ShadowRealm = function(M, S, sideX)
		local h = sideX + 9
		for _, s in { -1, 1 } do
			local x = s * (sideX + 1)
			M.box("ShadowPylon", v3(x, h * 0.5, 0), v3(2.3, h, 2.3), S.Body, S.BodyMat)
			M.spike("ShadowPylonTip", v3(x, h, 0), 5, 2.3, 2.3, S.Dark, S.DarkMat)
			for _, f in { 0.25, 0.6 } do
				M.box("ShadowPylonBand", v3(x, h * f, 0), v3(2.9, 0.7, 2.9), S.Trim, S.TrimMat)
			end
			M.box("ShadowPylonRune", v3(x, h * 0.42, 0), v3(0.8, 4, 2.5), S.Glow, NEON)
			M.spike(
				"ShadowPylonShard",
				v3(x, 5, 0),
				4.6,
				1.3,
				1.2,
				S.Glow,
				NEON,
				CFrame.Angles(0, 0, s * -0.7)
			)
		end
	end,
	HarvestFields = function(M, S, sideX)
		for _, s in { -1, 1 } do
			local x = s * (sideX + 0.6)
			M.beam(
				"BarnBrace",
				v3(x, 8.6, 0),
				v3(s * (sideX - 4), 13.4, 0),
				1.1,
				rgb(246, 238, 222),
				MAT.WoodPlanks
			)
			M.box("BarnTrim", v3(x, 6.8, 0), v3(0.7, 10, 2.5), rgb(246, 238, 222), MAT.WoodPlanks)
			M.box(
				"BarnShingle",
				v3(s * sideX * 0.54, 17, 0),
				v3(sideX + 4.6, 0.8, 3.6),
				S.Dark,
				MAT.WoodPlanks,
				CFrame.Angles(0, 0, s * -0.419)
			)
			M.box("BarnHay", v3(x, 1.5, 0.9), v3(3.0, 1.8, 2.4), rgb(236, 192, 88), MAT.Grass)
			M.beam(
				"BarnLampRope",
				v3(s * sideX * 0.45, 13.6, 0),
				v3(s * sideX * 0.45, 11.6, 0),
				0.25,
				S.Dark,
				MAT.Fabric
			)
			M.box("BarnLamp", v3(s * sideX * 0.45, 11, 0), v3(1.1, 1.4, 1.1), S.Glow, NEON)
		end
		M.box(
			"BarnTieBeam",
			v3(0, 13.4, 0),
			v3(sideX * 2 + 2, 1.2, 1.6),
			rgb(246, 238, 222),
			MAT.WoodPlanks
		)
		M.box("BarnKingPost", v3(0, 15.6, 0), v3(1.2, 5, 1.5), rgb(246, 238, 222), MAT.WoodPlanks)
		M.box(
			"BarnCrest",
			v3(0, 18.4, 0),
			v3(2.6, 2.6, 2.9),
			S.Trim,
			S.TrimMat,
			CFrame.Angles(0, 0, math.pi * 0.25)
		)
	end,
	PhantomHarbor = function(M, S, sideX)
		for _, s in { -1, 1 } do
			for _, y in { 3.2, 9, 14 } do
				M.cyl(
					"RiggingRope",
					v3(s * (sideX - 0.2 + y * 0.12), y, 0),
					0.9,
					2.5,
					S.Trim,
					S.TrimMat
				)
			end
			M.beam(
				"RiggingShroud",
				v3(s * (sideX + 1.7), 15.6, 0),
				v3(s * (sideX - 4.4), 15.6, 0) - v3(0, 5.2, 0),
				0.4,
				S.Trim,
				S.TrimMat
			)
			M.beam(
				"RiggingShroud",
				v3(s * (sideX - 4.4), 10.4, 0),
				v3(s * sideX * 0.5, 15.8, 0),
				0.4,
				S.Trim,
				S.TrimMat
			)
			M.beam(
				"LampChain",
				v3(s * sideX * 0.65, 16, 0),
				v3(s * sideX * 0.65, 14.6, 0),
				0.35,
				S.Dark,
				MAT.Metal
			)
			M.box("LampCap", v3(s * sideX * 0.65, 14.9, 0), v3(2.3, 0.4, 2.3), S.Dark, MAT.Metal)
			M.box("LampTray", v3(s * sideX * 0.65, 12.3, 0), v3(2.3, 0.4, 2.3), S.Dark, MAT.Metal)
		end
		M.box(
			"RiggingSail",
			v3(0, 13.4, 0.5),
			v3(sideX * 0.9, 4.4, 0.3),
			rgb(152, 172, 166),
			MAT.Fabric
		)
		M.ball("RiggingSkull", v3(0, 13.5, 0.7), 1.9, rgb(226, 236, 226))
		M.cyl(
			"RiggingWheel",
			v3(0, 17.2, 0),
			0.6,
			3.6,
			S.Body,
			S.BodyMat,
			CFrame.Angles(math.pi * 0.5, 0, 0)
		)
		M.ball("RiggingWheelHub", v3(0, 17.2, 0), 1.3, S.Glow, NEON)
	end,
	NuclearWasteland = function(M, S, sideX)
		for _, s in { -1, 1 } do
			local x = s * (sideX + 0.8)
			for k = 0, 3 do
				M.box(
					"HazardPillarStripe",
					v3(x, 3 + k * 2.4, 0),
					v3(2.4, 1.1, 2.4),
					if k % 2 == 0 then S.Trim else rgb(26, 28, 32),
					MAT.Metal
				)
			end
			M.beam("HazardBrace", v3(x, 11, 0), v3(s * (sideX - 4), 15.4, 0), 1, S.Dark, S.DarkMat)
			M.cyl(
				"HazardPipe",
				v3(s * (sideX + 2.4), 7.6, 0.6),
				15,
				0.9,
				rgb(150, 86, 50),
				MAT.CorrodedMetal
			)
			M.cyl("HazardSiren", v3(x, 17.7, 0), 1.3, 1.6, rgb(255, 72, 58), NEON)
			M.box("HazardSirenBase", v3(x, 17, 0), v3(2.4, 0.5, 2.4), S.Dark, S.DarkMat)
			M.box("HazardDrip", v3(s * sideX * 0.45, 13.4, 1.1), v3(0.8, 2.4, 0.6), S.Glow, NEON)
		end
		M.cyl(
			"HazardSign",
			v3(0, 16, 0),
			3.1,
			4.4,
			rgb(26, 28, 32),
			MAT.Metal,
			CFrame.Angles(math.pi * 0.5, 0, 0)
		)
		M.cyl(
			"HazardSignFace",
			v3(0, 16, 0),
			3.4,
			3.6,
			S.Trim,
			S.TrimMat,
			CFrame.Angles(math.pi * 0.5, 0, 0)
		)
		for k = 0, 2 do
			local a = k * math.pi * 2 / 3 + math.pi * 0.5
			M.ball(
				"HazardSignMark",
				v3(math.cos(a) * 1.05, 16 + math.sin(a) * 1.05, 1.5),
				1.1,
				rgb(26, 28, 32)
			)
		end
	end,
}

-- Foundation and themed ornaments for an arch whose side line is `sideX` studs from the center
function Kit.AddArchDetail(
	parent: Instance,
	themeId: string,
	cf: CFrame,
	laneHalfW: number,
	sideX: number
)
	local S = styleOf(themeId)
	local M = makeMaker(parent, cf)
	local postX, size = sideX + S.ArchPostX, S.ArchPostSize
	M.box(
		"ArchCrossbeam",
		v3(0, -DECK_THICKNESS - 0.8, 0),
		v3((postX + 1) * 2, 1.7, 3),
		S.Dark,
		S.DarkMat
	)
	M.box("ArchKingPost", v3(0, -7, 0), v3(1.5, 6, 1.5), S.Dark, S.DarkMat)
	for _, s in { -1, 1 } do
		-- The plinth's inner edge stops at the rail, so the lane keeps its full width
		local inner = laneHalfW + 0.1
		local outer = postX + size * 0.5 + 0.9
		M.box(
			"ArchPlinth",
			v3(s * (inner + outer) * 0.5, -1.6, 0),
			v3(outer - inner, 3.6, size + 2),
			S.Body,
			S.BodyMat
		)
		local stepIn = math.max(laneHalfW + 0.7, postX - size * 0.5 - 0.4)
		M.box(
			"ArchPlinthStep",
			v3(s * (stepIn + outer - 0.4) * 0.5, 0.7, 0),
			v3(outer - 0.4 - stepIn, 1.3, size + 1),
			S.Trim,
			S.TrimMat
		)
		M.beam("ArchTruss", v3(s * postX, -4.2, 0), v3(0, -9.4, 0), 1.2, S.Body, S.BodyMat)
	end
	local detail = ARCH_DETAIL[themeId]
	if detail then
		detail(M, S, sideX)
	end
end

-- =============================================================================
-- ROAD DRESSING
-- =============================================================================

function Kit.AddCurb(parent: Instance, themeId: string, cf: CFrame, width: number, length: number)
	local S = styleOf(themeId)
	local M = makeMaker(parent, cf)
	for _, s in { -1, 1 } do
		M.box(
			"RoadCurb",
			v3(s * (width * 0.5 + 0.35), -0.3, 0),
			v3(0.9, 1.3, length),
			S.Trim,
			S.TrimMat
		)
	end
end

-- Flat band across the deck with a stud at both ends
function Kit.AddDeckInlay(parent: Instance, themeId: string, cf: CFrame, width: number)
	local S = styleOf(themeId)
	local M = makeMaker(parent, cf)
	M.box("DeckInlay", v3(0, 0.02, 0), v3(width - 1, 0.1, 0.55), S.Dark, S.DarkMat)
	if width >= 13 then
		for _, s in { -1, 1 } do
			M.box(
				"DeckInlayPlate",
				v3(s * (width * 0.5 - 1.3), 0.03, 0),
				v3(1.3, 0.14, 1.3),
				S.Trim,
				S.TrimMat,
				CFrame.Angles(0, math.pi * 0.25, 0)
			)
		end
	end
end

-- Bracket on the deck's side with a set piece on it. The set piece faces the arriving runner.
function Kit.AddRoadsideProp(
	parent: Instance,
	themeId: string,
	cf: CFrame,
	halfW: number,
	side: number,
	variant: number
)
	local S = styleOf(themeId)
	local M = makeMaker(parent, cf)
	M.box("PropShelf", v3(side * (halfW + 1.9), -0.6, 0), v3(3.6, 1, 3), S.Trim, S.TrimMat)
	M.box("PropCorbel", v3(side * (halfW + 0.6), -1.7, 0), v3(3.4, 1.4, 1.9), S.Dark, S.DarkMat)
	Kit.AddProp(parent, themeId, cf * CFrame.new(side * (halfW + 2.2), -0.1, 0), variant)
end

-- =============================================================================
-- SIDE-ROUTE OBSTACLES (jump over orange, slide under yellow)
-- =============================================================================

-- Jump block. A block narrower than the road can be passed on either side as well.
function Kit.AddHurdle(parent: Instance, themeId: string, cf: CFrame, width: number)
	local S = styleOf(themeId)
	local M = makeMaker(parent, cf)
	local body = M.box(
		"VaultBlock",
		v3(0, HURDLE_HEIGHT * 0.5, 0),
		v3(width, HURDLE_HEIGHT, 2.4),
		S.Body,
		S.BodyMat
	)
	body.CanCollide = true
	body.CanQuery = true
	body.CastShadow = true
	CollectionService:AddTag(body, "VaultBlock")
	M.box("HurdleFoot", v3(0, 0.3, 0), v3(width + 0.4, 0.7, 3.1), S.Dark, S.DarkMat)
	M.box("HurdleTop", v3(0, HURDLE_HEIGHT, 0), v3(width + 0.3, 0.4, 2.8), S.Trim, S.TrimMat)
	M.box("HurdleWarning", v3(0, 1.8, 0), v3(width - 0.4, 0.5, 2.7), JUMP_ORANGE, NEON)
	for _, s in { -1, 1 } do
		M.box(
			"HurdlePost",
			v3(s * (width * 0.5 - 0.3), 1.6, 0),
			v3(0.9, 3.3, 3.0),
			S.Dark,
			S.DarkMat
		)
		M.ball("HurdleLamp", v3(s * (width * 0.5 - 0.3), 3.5, 0), 0.9, JUMP_ORANGE, NEON)
	end
end

-- Slide bar between two themed posts
function Kit.AddSlideBar(parent: Instance, themeId: string, cf: CFrame, width: number)
	local S = styleOf(themeId)
	local M = makeMaker(parent, cf)
	local barH = 3.6
	local topY = GATE_CLEARANCE + barH
	local postX = width * 0.5 + 0.9
	local bar = M.box(
		"SlideGate",
		v3(0, GATE_CLEARANCE + barH * 0.5, 0),
		v3(width + 0.8, barH, 2.2),
		S.Body,
		S.BodyMat
	)
	bar.CanCollide = true
	bar.CanQuery = true
	bar.CastShadow = true
	CollectionService:AddTag(bar, "SlideGate")
	M.box(
		"SlideBarWarning",
		v3(0, GATE_CLEARANCE + 0.35, 0),
		v3(width + 0.6, 0.6, 2.5),
		SLIDE_YELLOW,
		NEON
	)
	M.box("SlideBarCap", v3(0, topY + 0.3, 0), v3(width + 4, 0.9, 3), S.Trim, S.TrimMat)
	for _, s in { -1, 1 } do
		M.box("SlideBarPost", v3(s * postX, topY * 0.5, 0), v3(1.6, topY, 2.6), S.Dark, S.DarkMat)
		M.box("SlideBarFoot", v3(s * postX, 0.5, 0), v3(2.2, 1.2, 3.4), S.Trim, S.TrimMat)
		-- "v" arrow: slide under
		M.beam(
			"SlideBarArrow",
			v3(s * 1.5, topY - 0.7, 1.15),
			v3(0, GATE_CLEARANCE + 1.3, 1.15),
			0.45,
			SLIDE_YELLOW,
			NEON
		)
	end
	Kit.AddProp(parent, themeId, cf * CFrame.new(postX - 0.2, topY + 0.7, 0), 1)
	Kit.AddProp(parent, themeId, cf * CFrame.new(-postX + 0.2, topY + 0.7, 0), 2)
	Kit.AddOutrigger(parent, themeId, cf, width * 0.5, postX, 2.6)
end

return table.freeze(Kit)
