--!strict
-- Lane B (HYPPY): Deterministic 3D builder for Workspace/World/BorderAndJumpZone (M15-01).
-- The Space Launch Terrace joins the Lobby lawn (Z = 0) to the edge of the Escape Track (Z = -125):
--   - Terrace (X = -150..+150, Z = -85..0): galaxy launch plaza, launch clamps, egg rockets, pads
--   - Flank hills (|X| = 146..308) close off the empty void on both sides, whatever biome is first
--   - River canyon (Z = -125..-85, Y = -36) separates the terrace from the running route
--   - A clear opening (|X| < 104) keeps the route visible from the Lobby spawn
-- There is no border wall: players walk freely between the Lobby and the terrace.
-- Pad positions, names, tags and attributes are gameplay contracts (docs/CONTRACTS.md).

local CollectionService = game:GetService("CollectionService")

local LAUNCH_CENTER = Vector3.new(0, 0, -45)
local TERRACE_HALF_X = 150
local TERRACE_EDGE_Z = -85
local TRACK_START_Z = -125
local CANYON_FLOOR_Y = -36 -- matches WORLD_FLOOR_Y in EscapeTrackWorldBuilder

local PALETTE = {
	GrassLight = Color3.fromRGB(92, 178, 86),
	GrassDark = Color3.fromRGB(82, 166, 78),
	HillGrass = Color3.fromRGB(92, 194, 58),
	HillGrassTop = Color3.fromRGB(116, 218, 72),
	CliffDirt = Color3.fromRGB(184, 134, 86),
	CliffDeep = Color3.fromRGB(148, 102, 66),
	RockWarm = Color3.fromRGB(142, 116, 92),
	RockSlate = Color3.fromRGB(104, 102, 108),
	PlazaStone = Color3.fromRGB(175, 168, 158),
	PlazaTrim = Color3.fromRGB(115, 110, 105),
	CedarWood = Color3.fromRGB(168, 102, 50),
	CedarDark = Color3.fromRGB(110, 62, 30),
	TreeTrunk = Color3.fromRGB(132, 84, 48),
	TreeLeafA = Color3.fromRGB(74, 188, 62),
	TreeLeafB = Color3.fromRGB(98, 212, 74),
	CabbageOuter = Color3.fromRGB(88, 216, 80),
	CabbageHeart = Color3.fromRGB(190, 242, 140),
	Obsidian = Color3.fromRGB(34, 40, 56),
	ObsidianDark = Color3.fromRGB(22, 26, 38),
	GoldRoyal = Color3.fromRGB(255, 204, 48),
	BounceGold = Color3.fromRGB(255, 205, 55),
	CyanGlow = Color3.fromRGB(48, 232, 255),
	MagentaGlow = Color3.fromRGB(255, 84, 232),
	GalaxyNavy = Color3.fromRGB(26, 28, 72),
	GalaxyIndigo = Color3.fromRGB(46, 36, 104),
	GalaxyViolet = Color3.fromRGB(72, 46, 138),
	StarWhite = Color3.fromRGB(255, 250, 226),
	LanternWarm = Color3.fromRGB(255, 234, 156),
	CloudWhite = Color3.fromRGB(246, 250, 255),
	EggCream = Color3.fromRGB(255, 246, 226),
	Water = Color3.fromRGB(58, 178, 232),
	WaterFall = Color3.fromRGB(116, 214, 250),
	ReturnBlue = Color3.fromRGB(70, 175, 255),
	InterceptOrange = Color3.fromRGB(255, 130, 30),
	FlowerPink = Color3.fromRGB(255, 116, 182),
	FlowerYellow = Color3.fromRGB(255, 224, 62),
}

-- Egg rarity colours, in tier order (same colours as the SkyRings above)
local TIER_COLORS = {
	Color3.fromRGB(75, 225, 255),
	Color3.fromRGB(75, 245, 115),
	Color3.fromRGB(180, 95, 255),
	Color3.fromRGB(255, 205, 50),
	Color3.fromRGB(255, 65, 118),
	Color3.fromRGB(255, 85, 240),
}

local TURF_DROPS = { 3.5, 5.6, 2.8, 6.2, 4.4, 2.5, 5.0 }
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- stands a Cylinder's long axis up

type PartOptions = {
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	Solid: boolean?, -- collides and answers raycasts; decoration by default
	Studs: boolean?,
	NoShadow: boolean?,
	Transparency: number?,
}

local function applyLook(part: BasePart, color: Color3, options: PartOptions)
	local solid = options.Solid == true
	part.Color = color
	part.Material = options.Material or Enum.Material.SmoothPlastic
	part.Transparency = options.Transparency or 0
	part.Anchored = true
	part.CanCollide = solid
	part.CanQuery = solid
	part.CanTouch = solid
	part.CastShadow = options.NoShadow ~= true and part.Material ~= Enum.Material.Neon
	part.TopSurface = if options.Studs then Enum.SurfaceType.Studs else Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	options: PartOptions?
): Part
	local opts: PartOptions = options or {}
	local part = Instance.new("Part")
	part.Name = name
	if opts.Shape then
		part.Shape = opts.Shape
	end
	part.Size = size
	part.CFrame = cf
	applyLook(part, color, opts)
	part.Parent = parent
	return part
end

-- Block given by its min and max corners
local function span(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	color: Color3,
	options: PartOptions?
): Part
	local low, high = a:Min(b), a:Max(b)
	return block(parent, name, high - low, CFrame.new((low + high) * 0.5), color, options)
end

-- Upright round slab standing on `base`
local function disc(
	parent: Instance,
	name: string,
	base: Vector3,
	diameter: number,
	height: number,
	color: Color3,
	options: PartOptions?
): Part
	local opts: PartOptions = table.clone(options or {} :: PartOptions)
	opts.Shape = Enum.PartType.Cylinder
	return block(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		CFrame.new(base + Vector3.new(0, height * 0.5, 0)) * UPRIGHT,
		color,
		opts
	)
end

local function ellipsoid(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	options: PartOptions?
): Part
	local part = block(parent, name, size, cf, color, options)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

local function addPadSign(
	parent: BasePart,
	title: string,
	subtitle: string,
	accent: Color3,
	yOffset: number
)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PadBillboard"
	gui.Size = UDim2.fromScale(11.5, 3.0)
	gui.StudsOffset = Vector3.new(0, yOffset, 0)
	gui.MaxDistance = 120
	gui.AlwaysOnTop = false
	gui.Parent = parent

	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
	card.BackgroundTransparency = 0.14
	card.BorderSizePixel = 0
	card.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = accent
	stroke.Thickness = 2.4
	stroke.Parent = card

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -10, 0.56, 0)
	titleLbl.Position = UDim2.fromOffset(5, 2)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.Text = title
	titleLbl.TextColor3 = accent
	titleLbl.TextScaled = true
	titleLbl.Parent = card

	local subLbl = Instance.new("TextLabel")
	subLbl.Size = UDim2.new(1, -10, 0.36, 0)
	subLbl.Position = UDim2.new(0, 5, 0.58, 0)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.GothamBold
	subLbl.Text = subtitle
	subLbl.TextColor3 = Color3.fromRGB(238, 244, 255)
	subLbl.TextScaled = true
	subLbl.Parent = card
end

local function newFolder(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

-- ---------------------------------------------------------------------------
-- Small scenery pieces
-- ---------------------------------------------------------------------------

local function buildTree(parent: Instance, pos: Vector3, scale: number)
	local trunkH = 9 * scale
	local base = CFrame.new(pos)
	block(
		parent,
		"TreeTrunk",
		Vector3.new(2.2 * scale, trunkH, 2.2 * scale),
		base * CFrame.new(0, trunkH * 0.5, 0),
		PALETTE.TreeTrunk,
		{ Material = Enum.Material.Wood }
	)
	block(
		parent,
		"TreeCanopyLow",
		Vector3.new(9.5, 5.2, 9.5) * scale,
		base * CFrame.new(0, trunkH + 1.6 * scale, 0),
		PALETTE.TreeLeafA,
		{ Studs = true }
	)
	block(
		parent,
		"TreeCanopyTop",
		Vector3.new(6.8, 4.4, 6.8) * scale,
		base * CFrame.new(0, trunkH + 5.6 * scale, 0) * CFrame.Angles(0, math.rad(28), 0),
		PALETTE.TreeLeafB,
		{ Studs = true }
	)
end

-- Kapustochka: a fat cabbage with a pale heart
local function buildCabbage(parent: Instance, pos: Vector3, scale: number)
	ellipsoid(
		parent,
		"GardenKapustochka",
		Vector3.new(4.2, 3.0, 4.2) * scale,
		CFrame.new(pos + Vector3.new(0, 1.2 * scale, 0)),
		PALETTE.CabbageOuter
	)
	ellipsoid(
		parent,
		"GardenKapustochkaHeart",
		Vector3.new(2.7, 2.6, 2.7) * scale,
		CFrame.new(pos + Vector3.new(0, 2.0 * scale, 0)),
		PALETTE.CabbageHeart,
		{ NoShadow = true }
	)
end

local function buildFlowerBed(parent: Instance, pos: Vector3, scale: number, accent: Color3)
	local at = CFrame.new(pos)
	disc(parent, "FlowerBedCurb", pos, 9 * scale, 0.9, PALETTE.PlazaTrim, {
		Material = Enum.Material.Cobblestone,
		Solid = true,
	})
	ellipsoid(
		parent,
		"FlowerBedBush",
		Vector3.new(7.4, 4.6, 7.4) * scale,
		at * CFrame.new(0, 1.2, 0),
		PALETTE.TreeLeafA
	)
	for i = 0, 5 do
		local ang = math.rad(i * 60 + 12)
		local r = (if i % 2 == 0 then 2.6 else 1.5) * scale
		local y = 1.2 + (if i % 2 == 0 then 1.55 else 2.05) * scale
		block(
			parent,
			"FlowerBloom",
			Vector3.one * (0.95 * scale),
			at * CFrame.new(math.cos(ang) * r, y, math.sin(ang) * r),
			if i % 2 == 0 then accent else PALETTE.StarWhite,
			{ Shape = Enum.PartType.Ball, NoShadow = true }
		)
	end
end

local function buildLantern(parent: Instance, pos: Vector3)
	local at = CFrame.new(pos)
	block(
		parent,
		"LanternBase",
		Vector3.new(1.8, 1.4, 1.8),
		at * CFrame.new(0, 0.7, 0),
		PALETTE.ObsidianDark,
		{ Material = Enum.Material.Metal }
	)
	disc(parent, "LanternPole", pos, 0.7, 9.4, PALETTE.Obsidian, { Material = Enum.Material.Metal })
	local bulb = block(
		parent,
		"LanternBulb",
		Vector3.new(1.5, 1.9, 1.5),
		at * CFrame.new(0, 10.3, 0),
		PALETTE.LanternWarm,
		{ Material = Enum.Material.Neon }
	)
	block(
		parent,
		"LanternCap",
		Vector3.new(2.4, 0.5, 2.4),
		at * CFrame.new(0, 11.5, 0),
		PALETTE.GoldRoyal,
		{ Material = Enum.Material.Metal }
	)
	local light = Instance.new("PointLight")
	light.Color = PALETTE.LanternWarm
	light.Brightness = 0.8
	light.Range = 22
	light.Shadows = false
	light.Parent = bulb
end

local function buildRockCluster(parent: Instance, pos: Vector3, scale: number, yawDeg: number)
	local at = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	block(
		parent,
		"CanyonRock",
		Vector3.new(9.5, 8.4, 8.4) * scale,
		at * CFrame.new(0, 2.6 * scale, 0) * CFrame.Angles(math.rad(8), 0, math.rad(-10)),
		PALETTE.RockWarm,
		{ Material = Enum.Material.Slate }
	)
	block(
		parent,
		"CanyonRock",
		Vector3.new(6.6, 5.6, 6.0) * scale,
		at
			* CFrame.new(5.2 * scale, 1.4 * scale, 2.4 * scale)
			* CFrame.Angles(math.rad(-12), math.rad(30), math.rad(14)),
		PALETTE.RockSlate,
		{ Material = Enum.Material.Slate }
	)
end

-- Paved path: cobble border with a stone deck, the same look as the Lobby walkways
local function buildPath(parent: Instance, name: string, a: Vector3, b: Vector3, width: number)
	local length = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) * 0.5, b)
	block(
		parent,
		name .. "_Border",
		Vector3.new(width + 2.4, 0.14, length),
		cf * CFrame.new(0, 0.07, 0),
		PALETTE.PlazaTrim,
		{ Material = Enum.Material.Cobblestone, NoShadow = true }
	)
	block(
		parent,
		name .. "_Deck",
		Vector3.new(width, 0.2, length),
		cf * CFrame.new(0, 0.1, 0),
		PALETTE.PlazaStone,
		{ NoShadow = true }
	)
end

local function buildStationPad(parent: Instance, pos: Vector3, radius: number)
	disc(parent, "StationCurb", pos, radius * 2 + 2.6, 0.26, PALETTE.PlazaTrim, {
		Material = Enum.Material.Cobblestone,
		NoShadow = true,
	})
	disc(parent, "StationStone", pos, radius * 2, 0.34, PALETTE.PlazaStone, { NoShadow = true })
end

-- ---------------------------------------------------------------------------
-- Terrace ground, edge railing and river canyon
-- ---------------------------------------------------------------------------

local function buildGround(zone: Instance)
	local ground = newFolder(zone, "TerraceGround")

	span(
		zone,
		"JumpZoneDeck",
		Vector3.new(-TERRACE_HALF_X, -4, TERRACE_EDGE_Z),
		Vector3.new(TERRACE_HALF_X, 0, 0),
		PALETTE.GrassDark,
		{ Solid = true, Studs = true }
	)
	span(
		zone,
		"JumpZoneCliffUpper",
		Vector3.new(-TERRACE_HALF_X, -20, TERRACE_EDGE_Z + 1.5),
		Vector3.new(TERRACE_HALF_X, -4, -1),
		PALETTE.CliffDirt
	)
	span(
		zone,
		"JumpZoneCliffDeep",
		Vector3.new(-TERRACE_HALF_X, CANYON_FLOOR_Y - 4, TERRACE_EDGE_Z),
		Vector3.new(TERRACE_HALF_X, -20, -1),
		PALETTE.CliffDeep
	)

	-- The Lobby's checkered lawn carries straight on: same 20-stud tiles, same phase
	for row = 1, 4 do
		for col = 0, 14 do
			if (col + row) % 2 == 0 then
				block(
					ground,
					"GrassTile",
					Vector3.new(20, 0.08, 20),
					CFrame.new(-140 + col * 20, 0.04, 10 - row * 20),
					PALETTE.GrassLight,
					{ Studs = true, NoShadow = true }
				)
			end
		end
	end

	-- Walkways: Lobby -> launch plaza, and plaza -> side pads
	buildPath(ground, "LaunchWalkway", Vector3.new(0, 0, 3.7), Vector3.new(0, 0, -12), 16)
	for _, side in { -1, 1 } do
		buildPath(
			ground,
			"ReturnWalkway",
			Vector3.new(side * 30, 0, -37),
			Vector3.new(side * 105, 0, -18),
			7
		)
		buildPath(
			ground,
			"InterceptWalkway",
			Vector3.new(side * 30, 0, -54),
			Vector3.new(side * 76, 0, -68),
			7
		)
	end

	-- Stone promenade along the canyon edge
	span(
		ground,
		"CanyonPromenade",
		Vector3.new(-104, 0, TERRACE_EDGE_Z),
		Vector3.new(104, 0.24, -76.5),
		PALETTE.PlazaStone,
		{ NoShadow = true }
	)
end

local function buildCanyonRailing(zone: Instance)
	local rail = newFolder(zone, "CanyonRailing")
	local z = TERRACE_EDGE_Z + 1.4
	local halfX = 104
	span(
		rail,
		"RailCoping",
		Vector3.new(-halfX, 0, z - 1.3),
		Vector3.new(halfX, 1.2, z + 1.3),
		PALETTE.PlazaTrim,
		{ Material = Enum.Material.Cobblestone, Solid = true }
	)
	for _, y in { 2.4, 3.8 } do
		span(
			rail,
			"RailBar",
			Vector3.new(-halfX, y - 0.22, z - 0.22),
			Vector3.new(halfX, y + 0.22, z + 0.22),
			PALETTE.CedarWood,
			{ Material = Enum.Material.Wood, Solid = true }
		)
	end
	for i = 0, 16 do
		block(
			rail,
			"RailPost",
			Vector3.new(0.9, 4.6, 0.9),
			CFrame.new(-halfX + i * (halfX * 2 / 16), 2.3, z),
			PALETTE.CedarDark,
			{ Material = Enum.Material.Wood }
		)
	end
	for _, x in { -91, -52, 52, 91 } do
		buildLantern(rail, Vector3.new(x, 0.2, -79))
	end

	-- Lookout telescopes aimed at the running route
	for _, side in { -1, 1 } do
		local at = CFrame.new(side * 34, 0.24, -80.5) * CFrame.Angles(0, math.rad(side * -8), 0)
		disc(rail, "TelescopeStand", at.Position, 1.1, 3.8, PALETTE.Obsidian, {
			Material = Enum.Material.Metal,
		})
		local tilt = at * CFrame.new(0, 4.4, 0) * CFrame.Angles(math.rad(8), 0, 0)
		local lengthwise = CFrame.Angles(0, math.rad(90), 0)
		block(
			rail,
			"TelescopeTube",
			Vector3.new(4.4, 1.5, 1.5),
			tilt * lengthwise,
			PALETTE.GoldRoyal,
			{
				Shape = Enum.PartType.Cylinder,
				Material = Enum.Material.Metal,
			}
		)
		block(
			rail,
			"TelescopeLens",
			Vector3.new(0.4, 1.8, 1.8),
			tilt * CFrame.new(0, 0, -2.2) * lengthwise,
			PALETTE.CyanGlow,
			{ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon }
		)
	end
end

local function buildCanyon(zone: Instance)
	local canyon = newFolder(zone, "RiverCanyon")

	span(
		canyon,
		"CanyonFloor",
		Vector3.new(-TERRACE_HALF_X, CANYON_FLOOR_Y - 4, TRACK_START_Z + 4),
		Vector3.new(TERRACE_HALF_X, CANYON_FLOOR_Y, TERRACE_EDGE_Z),
		PALETTE.CliffDeep
	)
	span(
		canyon,
		"CanyonRiver",
		Vector3.new(-104, CANYON_FLOOR_Y, TRACK_START_Z + 2),
		Vector3.new(104, CANYON_FLOOR_Y + 1.9, TERRACE_EDGE_Z),
		PALETTE.Water,
		{ NoShadow = true }
	)

	-- Hanging turf along the terrace lip, seen from the route
	for i = 0, 13 do
		local drop = TURF_DROPS[i % #TURF_DROPS + 1]
		block(
			canyon,
			"TurfOverhang",
			Vector3.new(14.2, drop, 1.2),
			CFrame.new(-97.5 + i * 15, -drop * 0.5, TERRACE_EDGE_Z - 0.55),
			PALETTE.HillGrass,
			{ Studs = true }
		)
	end

	for idx, rock in
		{
			Vector3.new(-82, 0, -92),
			Vector3.new(-46, 0, -114),
			Vector3.new(-14, 0, -93),
			Vector3.new(30, 0, -112),
			Vector3.new(58, 0, -92),
			Vector3.new(86, 0, -115),
		}
	do
		buildRockCluster(
			canyon,
			Vector3.new(rock.X, CANYON_FLOOR_Y, rock.Z),
			1.0 + (idx % 3) * 0.25,
			idx * 47
		)
	end
	for i = 0, 7 do
		ellipsoid(
			canyon,
			"RiverMist",
			Vector3.new(24 + (i % 3) * 5, 5.5, 13),
			CFrame.new(-88 + i * 25, CANYON_FLOOR_Y + 4 + (i % 2) * 2, -106 + (i % 3) * 5),
			PALETTE.CloudWhite,
			{ NoShadow = true, Transparency = 0.45 }
		)
	end
end

-- ---------------------------------------------------------------------------
-- Flank hills: hide the void left and right of the route
-- ---------------------------------------------------------------------------

-- Dirt block with a thick turf cap and hanging turf on the faces players see
local function buildHillTier(
	parent: Instance,
	side: number,
	innerX: number,
	outerX: number,
	backZ: number,
	frontZ: number,
	bottomY: number,
	topY: number,
	alternate: boolean
)
	local capH = 3.6
	local grass = if alternate then PALETTE.HillGrassTop else PALETTE.HillGrass
	span(
		parent,
		"HillDirt",
		Vector3.new(side * innerX, bottomY, backZ),
		Vector3.new(side * outerX, topY - capH, frontZ),
		if alternate then PALETTE.CliffDeep else PALETTE.CliffDirt,
		{ Solid = true }
	)
	span(
		parent,
		"HillGrass",
		Vector3.new(side * (innerX - 1.1), topY - capH, backZ),
		Vector3.new(side * outerX, topY, frontZ + 1.1),
		grass,
		{ Solid = true, Studs = true }
	)

	local turfTop = topY - capH + 0.3
	local maxDrop = (turfTop - math.max(bottomY, 0)) * 0.6
	local function turf(center: Vector3, size: Vector3, index: number)
		local drop = math.min(TURF_DROPS[index % #TURF_DROPS + 1], maxDrop)
		block(
			parent,
			"TurfOverhang",
			Vector3.new(size.X, drop, size.Z),
			CFrame.new(center.X, turfTop - drop * 0.5, center.Z),
			grass,
			{ Studs = true }
		)
	end

	local tooth = 14
	local depth = frontZ - backZ
	local countZ = math.max(1, math.round(depth / tooth))
	for i = 0, countZ - 1 do
		local pitch = depth / countZ
		turf(
			Vector3.new(side * (innerX - 0.55), 0, backZ + (i + 0.5) * pitch),
			Vector3.new(1.2, 0, pitch - 0.6),
			i
		)
	end
	local width = outerX - innerX
	local countX = math.max(1, math.round(width / tooth))
	for i = 0, countX - 1 do
		local pitch = width / countX
		turf(
			Vector3.new(side * (innerX + (i + 0.5) * pitch), 0, frontZ + 0.55),
			Vector3.new(pitch - 0.6, 0, 1.2),
			i + 3
		)
	end
end

local function buildCascade(parent: Instance, side: number)
	local z, width = -56, 13
	-- { inner face X, water top Y, foot Y, how far the channel runs back }
	local falls = {
		{ X = 204, Top = 48, Foot = 30, Back = 22 },
		{ X = 172, Top = 30, Foot = 14, Back = 32 },
		{ X = 146, Top = 14, Foot = 0, Back = 26 },
	}
	for _, fall in falls do
		span(
			parent,
			"CascadeSheet",
			Vector3.new(side * (fall.X - 2.3), fall.Foot, z - width * 0.5),
			Vector3.new(side * (fall.X + 0.5), fall.Top + 0.3, z + width * 0.5),
			PALETTE.WaterFall,
			{ NoShadow = true, Transparency = 0.08 }
		)
		span(
			parent,
			"CascadeChannel",
			Vector3.new(side * (fall.X - 1.2), fall.Top - 0.4, z - width * 0.5),
			Vector3.new(side * (fall.X + fall.Back), fall.Top + 0.25, z + width * 0.5),
			PALETTE.Water,
			{ NoShadow = true }
		)
		for _, streak in { -4.2, -0.6, 3.6 } do
			span(
				parent,
				"CascadeStreak",
				Vector3.new(side * (fall.X - 2.5), fall.Foot, z + streak - 0.45),
				Vector3.new(side * (fall.X - 1.8), fall.Top - 0.6, z + streak + 0.45),
				PALETTE.CloudWhite,
				{ NoShadow = true }
			)
		end
		for i = -1, 1 do
			ellipsoid(
				parent,
				"CascadeFoam",
				Vector3.new(5, 3.4, 6),
				CFrame.new(side * (fall.X - 3.2), fall.Foot + 0.5, z + i * 4.6),
				PALETTE.CloudWhite,
				{ NoShadow = true }
			)
		end
	end

	-- Splash pool on the terrace
	local pool = Vector3.new(side * 136, 0, z)
	disc(parent, "PoolCurb", pool, 27, 1.1, PALETTE.PlazaTrim, {
		Material = Enum.Material.Cobblestone,
		Solid = true,
	})
	disc(parent, "PoolWater", pool, 24, 1.2, PALETTE.Water, { NoShadow = true })
end

local function buildFlankHills(zone: Instance)
	local hills = newFolder(zone, "FlankHills")
	local bottom = CANYON_FLOOR_Y - 4
	for _, side in { -1, 1 } do
		-- Three terraces climbing away from the lawn
		buildHillTier(hills, side, 146, 300, TRACK_START_Z, 0, bottom, 14, false)
		buildHillTier(hills, side, 172, 304, TRACK_START_Z, -16, 10, 30, true)
		buildHillTier(hills, side, 204, 308, TRACK_START_Z, -38, 26, 48, false)
		-- Bluffs that close the gap between the terrace and the biome's side walls
		buildHillTier(hills, side, 104, 146, TRACK_START_Z, -85.5, bottom, 10, true)
		buildHillTier(hills, side, 122, 172, TRACK_START_Z, -99, 8, 26, false)

		buildCascade(hills, side)

		-- Waterfall from the bluff into the canyon river
		span(
			hills,
			"CanyonFall",
			Vector3.new(side * 101.6, CANYON_FLOOR_Y + 1, -112),
			Vector3.new(side * 104.5, 10.3, -99),
			PALETTE.WaterFall,
			{ NoShadow = true, Transparency = 0.08 }
		)
		span(
			hills,
			"CanyonFallChannel",
			Vector3.new(side * 102.8, 9.6, -112),
			Vector3.new(side * 122, 10.25, -99),
			PALETTE.Water,
			{ NoShadow = true }
		)
		for i = -1, 1 do
			ellipsoid(
				hills,
				"CascadeFoam",
				Vector3.new(8, 5, 7),
				CFrame.new(side * 100, CANYON_FLOOR_Y + 2.4, -105.5 + i * 5),
				PALETTE.CloudWhite,
				{ NoShadow = true }
			)
		end

		for _, tree in
			{
				{ X = 160, Y = 14, Z = -84, Scale = 1.35 },
				{ X = 158, Y = 14, Z = -8, Scale = 1.2 },
				{ X = 232, Y = 14, Z = -7, Scale = 1.3 },
				{ X = 186, Y = 30, Z = -27, Scale = 1.45 },
				{ X = 188, Y = 30, Z = -84, Scale = 1.5 },
				{ X = 246, Y = 30, Z = -26, Scale = 1.4 },
				{ X = 218, Y = 48, Z = -48, Scale = 1.6 },
				{ X = 224, Y = 48, Z = -78, Scale = 1.8 },
				{ X = 220, Y = 48, Z = -110, Scale = 1.7 },
				{ X = 262, Y = 48, Z = -52, Scale = 1.7 },
				{ X = 113, Y = 10, Z = -91, Scale = 0.95 },
				{ X = 132, Y = 26, Z = -108, Scale = 1.3 },
				{ X = 160, Y = 26, Z = -110, Scale = 1.4 },
			}
		do
			buildTree(hills, Vector3.new(side * tree.X, tree.Y, tree.Z), tree.Scale)
		end

		-- Kapustochka garden rows on the first terrace, facing the Lobby
		for i = 0, 5 do
			buildCabbage(hills, Vector3.new(side * (172 + i * 9), 14, -7), 1.15)
		end
		for i = 0, 3 do
			buildCabbage(hills, Vector3.new(side * 157, 14, -20 - i * 8), 1.15)
		end
	end
end

-- ---------------------------------------------------------------------------
-- Launch plaza
-- ---------------------------------------------------------------------------

local function buildGalaxyPlaza(zone: Instance)
	local plaza = newFolder(zone, "GalaxyPlaza")
	local solidStep: PartOptions = { Solid = true, NoShadow = true }

	disc(plaza, "PlazaCurb", LAUNCH_CENTER, 74, 0.28, PALETTE.PlazaTrim, {
		Material = Enum.Material.Cobblestone,
		Solid = true,
		NoShadow = true,
	})
	disc(plaza, "PlazaStone", LAUNCH_CENTER, 71, 0.36, PALETTE.PlazaStone, solidStep)
	disc(plaza, "GalaxyGoldRim", LAUNCH_CENTER, 59, 0.44, PALETTE.GoldRoyal, solidStep)
	disc(plaza, "GalaxyFloorOuter", LAUNCH_CENTER, 57, 0.52, PALETTE.GalaxyNavy, solidStep)
	disc(plaza, "OrbitOuter", LAUNCH_CENTER, 48, 0.6, PALETTE.CyanGlow, {
		Material = Enum.Material.Neon,
		Solid = true,
	})
	disc(plaza, "GalaxyFloorMid", LAUNCH_CENTER, 47.2, 0.66, PALETTE.GalaxyIndigo, solidStep)
	disc(plaza, "OrbitInner", LAUNCH_CENTER, 37, 0.72, PALETTE.MagentaGlow, {
		Material = Enum.Material.Neon,
		Solid = true,
	})
	disc(plaza, "GalaxyFloorInner", LAUNCH_CENTER, 36.2, 0.78, PALETTE.GalaxyViolet, solidStep)

	-- Star field inlaid in the two outer bands
	local rng = Random.new(1501)
	for i = 1, 34 do
		local outerBand = i % 2 == 0
		local r = if outerBand then rng:NextNumber(25, 27.4) else rng:NextNumber(19.6, 22.4)
		local ang = math.rad(i * (360 / 34) + rng:NextNumber(-3, 3))
		disc(
			plaza,
			"StarInlay",
			LAUNCH_CENTER + Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r),
			rng:NextNumber(0.45, 1.15),
			if outerBand then 0.58 else 0.7,
			PALETTE.StarWhite,
			{ Material = Enum.Material.Neon }
		)
	end

	-- One planet per egg rarity riding the outer orbit
	for i, color in TIER_COLORS do
		local ang = math.rad(i * 60 + 30)
		local pos = LAUNCH_CENTER + Vector3.new(math.cos(ang) * 23.8, 0, math.sin(ang) * 23.8)
		disc(plaza, "PlanetRim", pos, 4.6, 0.74, PALETTE.GoldRoyal, { NoShadow = true })
		disc(plaza, "PlanetInlay", pos, 3.7, 0.8, color, { NoShadow = true })
	end
end

local function buildSpaceLaunchPad(zone: Instance)
	local padModel = Instance.new("Model")
	padModel.Name = "SpaceLaunchPad"
	padModel.Parent = newFolder(zone, "BouncePads")

	disc(padModel, "LaunchOuterRim", LAUNCH_CENTER, 28, 0.98, PALETTE.Obsidian, {
		Material = Enum.Material.Metal,
		Solid = true,
	})
	disc(padModel, "LaunchCyanRing", LAUNCH_CENTER, 24.5, 1.18, PALETTE.CyanGlow, {
		Material = Enum.Material.Neon,
	})
	local padTop = block(
		padModel,
		"BouncePad",
		Vector3.new(0.85, 21, 21),
		CFrame.new(LAUNCH_CENTER + Vector3.new(0, 1.25, 0)) * UPRIGHT,
		PALETTE.BounceGold,
		{ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Solid = true }
	)
	padTop:SetAttribute("PadIndex", 1)
	CollectionService:AddTag(padTop, "BouncePad")
	padModel.PrimaryPart = padTop

	local light = Instance.new("PointLight")
	light.Color = PALETTE.BounceGold
	light.Brightness = 1.6
	light.Range = 36
	light.Shadows = false
	light.Parent = padTop

	addPadSign(
		padTop,
		"SPACE JUMP LAUNCH PAD",
		"Step On & Hit [SPACE] in the Green Zone to Blast Into Space!",
		PALETTE.BounceGold,
		7.8
	)
end

-- Six curved clamps that lean over the plaza like a rocket gantry. The front and back stay open,
-- so the walkway is clear and the route is visible behind the pad.
local function buildLaunchClamps(zone: Instance)
	local clamps = newFolder(zone, "LaunchClamps")
	local metal = Enum.Material.Metal
	for i, deg in { 0, 38, -38, 180, 142, -142 } do
		local ang = math.rad(deg)
		local foot = LAUNCH_CENTER + Vector3.new(math.cos(ang) * 32.4, 0.3, math.sin(ang) * 32.4)
		local base = CFrame.lookAt(foot, Vector3.new(LAUNCH_CENTER.X, foot.Y, LAUNCH_CENTER.Z))
		local glow = TIER_COLORS[i]

		block(
			clamps,
			"ClampFoot",
			Vector3.new(5.4, 1.4, 5.4),
			base * CFrame.new(0, 0.7, 0),
			PALETTE.ObsidianDark,
			{ Material = metal, Solid = true }
		)
		block(
			clamps,
			"ClampFootTrim",
			Vector3.new(4.6, 0.5, 4.6),
			base * CFrame.new(0, 1.6, 0),
			PALETTE.GoldRoyal,
			{ Material = metal }
		)

		local joint = base * CFrame.new(0, 1.4, 0)
		for _, seg in
			{
				{ Tilt = 4, H = 8.6, W = 3.0, D = 3.6 },
				{ Tilt = 16, H = 7.4, W = 2.6, D = 3.0 },
				{ Tilt = 20, H = 6.0, W = 2.1, D = 2.3 },
			}
		do
			joint *= CFrame.Angles(math.rad(-seg.Tilt), 0, 0)
			block(
				clamps,
				"ClampArm",
				Vector3.new(seg.W, seg.H + 0.5, seg.D),
				joint * CFrame.new(0, seg.H * 0.5, 0),
				PALETTE.Obsidian,
				{ Solid = true }
			)
			block(
				clamps,
				"ClampGlow",
				Vector3.new(seg.W * 0.3, seg.H - 1.4, 0.4),
				joint * CFrame.new(0, seg.H * 0.5, -seg.D * 0.5 - 0.05),
				glow,
				{ Material = Enum.Material.Neon }
			)
			block(
				clamps,
				"ClampCollar",
				Vector3.new(seg.W + 0.7, 0.8, seg.D + 0.7),
				joint * CFrame.new(0, seg.H, 0),
				PALETTE.GoldRoyal,
				{ Material = metal }
			)
			joint *= CFrame.new(0, seg.H, 0)
		end
		block(
			clamps,
			"ClampBeacon",
			Vector3.one * 2.6,
			joint * CFrame.new(0, 1.5, 0),
			glow,
			{ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon }
		)
	end
end

-- Egg-shaped rocket on its own little stand. Part-built twin of assets/sculta/egg_rocket.sculta.
local function buildEggRocket(zone: Instance, pos: Vector3, accent: Color3, fin: Color3)
	local model = Instance.new("Model")
	model.Name = "EggRocket"
	model.Parent = zone
	local metal = Enum.Material.Metal
	local base = CFrame.new(pos)

	buildStationPad(model, pos, 8.5)
	disc(model, "RocketTable", pos, 11, 1.5, PALETTE.Obsidian, { Material = metal, Solid = true })
	disc(model, "RocketTableTrim", pos, 9.6, 1.75, PALETTE.GoldRoyal, { Material = metal })
	disc(
		model,
		"RocketFlame",
		pos + Vector3.new(0, 1.7, 0),
		3.0,
		1.4,
		PALETTE.InterceptOrange,
		{ Material = Enum.Material.Neon }
	)
	disc(model, "RocketNozzle", pos + Vector3.new(0, 2.9, 0), 4.4, 1.9, PALETTE.ObsidianDark, {
		Material = metal,
	})

	-- Two overlapping ovals give the tapered egg silhouette
	local shell = ellipsoid(
		model,
		"RocketShellLower",
		Vector3.new(10.6, 11.4, 10.6),
		base * CFrame.new(0, 9.4, 0),
		PALETTE.EggCream,
		{ Solid = true }
	)
	ellipsoid(
		model,
		"RocketShellUpper",
		Vector3.new(9.0, 11.4, 9.0),
		base * CFrame.new(0, 12.0, 0),
		accent,
		{ Solid = true }
	)
	disc(model, "RocketBelt", pos + Vector3.new(0, 9.4, 0), 11.0, 1.0, PALETTE.GoldRoyal, {
		Material = metal,
	})
	disc(model, "RocketNoseStem", pos + Vector3.new(0, 17.2, 0), 0.8, 2.4, PALETTE.GoldRoyal, {
		Material = metal,
	})
	block(
		model,
		"RocketNoseLight",
		Vector3.one * 1.7,
		base * CFrame.new(0, 20.2, 0),
		accent,
		{ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon }
	)

	-- Porthole faces the Lobby (+Z)
	local facing = CFrame.Angles(0, math.rad(90), 0)
	block(
		model,
		"RocketPortholeRim",
		Vector3.new(1.2, 4.0, 4.0),
		base * CFrame.new(0, 12.9, 4.0) * facing,
		PALETTE.GoldRoyal,
		{ Shape = Enum.PartType.Cylinder, Material = metal }
	)
	block(
		model,
		"RocketPortholeGlass",
		Vector3.new(1.4, 2.9, 2.9),
		base * CFrame.new(0, 12.9, 4.05) * facing,
		PALETTE.CyanGlow,
		{ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon }
	)

	-- Painted egg spots on the cream half
	for i = 0, 5 do
		local ang = math.rad(i * 60 + 30)
		local y = if i % 2 == 0 then 7.6 else 6.4
		local r = 5.3 * math.sqrt(1 - ((y - 9.4) / 5.7) ^ 2)
		local out = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local spot = pos + out * r + Vector3.new(0, y, 0)
		ellipsoid(
			model,
			"RocketSpot",
			Vector3.new(2.0, 2.0, 0.7),
			CFrame.lookAt(spot, spot + out - Vector3.new(0, 0.45, 0)),
			accent,
			{ NoShadow = true }
		)
	end

	for i = 0, 3 do
		local ang = math.rad(i * 90 + 45)
		local out = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local finPos = pos + out * 5.6 + Vector3.new(0, 4.9, 0)
		local wedge = Instance.new("WedgePart")
		wedge.Name = "RocketFin"
		wedge.Size = Vector3.new(1.1, 6.6, 4.8)
		wedge.CFrame = CFrame.lookAt(finPos, finPos + out) -- tall side against the shell
		applyLook(wedge, fin, {})
		wedge.Parent = model
	end

	for i = 0, 5 do
		local ang = math.rad(i * 60)
		ellipsoid(
			model,
			"RocketSmoke",
			Vector3.new(4.4, 2.8, 4.4) * (1 + (i % 2) * 0.25),
			base * CFrame.new(math.cos(ang) * 5.4, 1.5, math.sin(ang) * 5.4),
			PALETTE.CloudWhite,
			{ NoShadow = true }
		)
	end
	model.PrimaryPart = shell
end

-- ---------------------------------------------------------------------------
-- Gameplay side pads (positions, tags and attributes are contracts)
-- ---------------------------------------------------------------------------

local function buildReturnPads(zone: Instance)
	local folder = newFolder(zone, "EmptyReturnPads")
	for idx, x in { -105, 105 } do
		local pos = Vector3.new(x, 0, -18)
		buildStationPad(folder, pos, 9.5)
		disc(folder, "EmptyReturnBase_" .. idx, pos, 12.2, 1.0, PALETTE.Obsidian, {
			Material = Enum.Material.Metal,
			Solid = true,
		})
		local pad = block(
			folder,
			"EmptyReturnPad_" .. idx,
			Vector3.new(0.65, 10.2, 10.2),
			CFrame.new(pos + Vector3.new(0, 1.15, 0)) * UPRIGHT,
			PALETTE.ReturnBlue,
			{ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Solid = true }
		)
		pad:SetAttribute("PadIndex", idx)
		CollectionService:AddTag(pad, "EmptyReturnPad")
		addPadSign(pad, "RETURN TO LOBBY", "Safe Return (No Egg Carried)", PALETTE.ReturnBlue, 5.4)
	end
end

local function buildInterceptPads(zone: Instance)
	local folder = newFolder(zone, "ChaserInterceptPads")
	for idx, spec in { { X = -76, Sector = 1 }, { X = 76, Sector = 3 } } do
		local pos = Vector3.new(spec.X, 0, -68)
		buildStationPad(folder, pos, 9.5)
		block(
			folder,
			"InterceptBase_" .. idx,
			Vector3.new(12.5, 1.1, 12.5),
			CFrame.new(pos + Vector3.new(0, 0.55, 0)),
			PALETTE.Obsidian,
			{ Material = Enum.Material.Metal, Solid = true }
		)
		local pad = block(
			folder,
			"ChaserInterceptPad_" .. idx,
			Vector3.new(10.5, 0.7, 10.5),
			CFrame.new(pos + Vector3.new(0, 1.25, 0)),
			PALETTE.InterceptOrange,
			{ Material = Enum.Material.Neon, Solid = true }
		)
		pad:SetAttribute("PadIndex", idx)
		pad:SetAttribute("TargetSector", spec.Sector)
		CollectionService:AddTag(pad, "ChaserInterceptPad")
		addPadSign(
			pad,
			"INTERCEPT -> SECTOR " .. spec.Sector,
			"Chasers Only · Cut Off Carriers!",
			PALETTE.InterceptOrange,
			5.6
		)
	end
end

local function buildGarden(zone: Instance)
	local garden = newFolder(zone, "TerraceGarden")
	for _, side in { -1, 1 } do
		buildFlowerBed(garden, Vector3.new(side * 46, 0, -13), 1.1, PALETTE.FlowerPink)
		buildFlowerBed(garden, Vector3.new(side * 92, 0, -46), 1.2, PALETTE.FlowerYellow)
		buildFlowerBed(garden, Vector3.new(side * 128, 0, -80), 1.0, PALETTE.FlowerPink)
		buildTree(garden, Vector3.new(side * 128, 0, -32), 1.15)
		buildTree(garden, Vector3.new(side * 112, 0, -74), 1.05)
		for i = 0, 2 do
			buildCabbage(garden, Vector3.new(side * (126 + i * 6), 0, -9 - (i % 2) * 5), 0.95)
		end
	end
end

local LaunchTerraceBuilder = {}

function LaunchTerraceBuilder.Build(worldRoot: Folder)
	-- Build outside the DataModel first, then swap, so the live zone is never half-built
	local zone = Instance.new("Folder")
	zone.Name = "BorderAndJumpZone"

	buildGround(zone)
	buildCanyonRailing(zone)
	buildCanyon(zone)
	buildFlankHills(zone)
	buildGalaxyPlaza(zone)
	buildSpaceLaunchPad(zone)
	buildLaunchClamps(zone)
	buildEggRocket(zone, Vector3.new(-62, 0, -45), TIER_COLORS[1], PALETTE.MagentaGlow)
	buildEggRocket(zone, Vector3.new(62, 0, -45), TIER_COLORS[6], PALETTE.CyanGlow)
	buildReturnPads(zone)
	buildInterceptPads(zone)
	buildGarden(zone)

	local existing = worldRoot:FindFirstChild("BorderAndJumpZone")
	if existing then
		existing:Destroy()
	end
	zone.Parent = worldRoot
end

return table.freeze(LaunchTerraceBuilder)
