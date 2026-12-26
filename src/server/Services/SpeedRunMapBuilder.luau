--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local BiomeConfig = require(ConfigFolder:WaitForChild("BiomeConfig") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

type BiomeDef = BiomeConfig.BiomeDef

type CourseCursor = {
	Pos: Vector3,
	CourseLength: number,
	HazardY: number,
	BottomY: number,
	Biome: BiomeDef,
	WorldFolder: Folder,
	CourseFolder: Folder,
	PropsFolder: Folder,
	CollectiblesFolder: Folder,
	CoinCount: number,
	BoxCount: number,
	KapustochkaCount: number,
	MovingCount: number,
	MinX: number,
	MaxX: number,
	MinZ: number,
	MaxZ: number,
	PathAnchors: { Vector3 },
}

type SegmentSpec = {
	Kind: "MegaRamp"
		| "SlalomPlateau"
		| "WideSwitchback"
		| "TriplePeninsula"
		| "WideToNarrowGauntlet"
		| "SteppedTerraceCascade"
		| "MovingBridge"
		| "SonicLaunchRamp"
		| "WallRunCanyon"
		| "SlideAndVaultGauntlet"
		| "SwingBarChasm",
	Length: number?,
	Width: number?,
	DeltaY: number?,
	ShiftX: number?,
	Steps: number?,
	GapMultiplier: number?,
	SpeedPad: boolean?,
	BouncePad: boolean?,
	HasItemBox: boolean?,
	HasKapustochkaArc: boolean?,
	IsGoldenArc: boolean?,
}

local TAG_HAZARD_FLOOR = "StageHazardFloor"
local TAG_FINISH_PORTAL = "StageFinishPortal"
local TAG_KAPUSTOCHKA = "Kapustochka"

local HAZARD_DROP_BELOW_ORIGIN = 28
local CLIFF_DEPTH_BELOW_HAZARD = 10
local CRUST_THICKNESS = 2.4

local initialized = false

local function expandBounds(cursor: CourseCursor, pos: Vector3, padX: number, padZ: number)
	if pos.X - padX < cursor.MinX then
		cursor.MinX = pos.X - padX
	end
	if pos.X + padX > cursor.MaxX then
		cursor.MaxX = pos.X + padX
	end
	if pos.Z - padZ < cursor.MinZ then
		cursor.MinZ = pos.Z - padZ
	end
	if pos.Z + padZ > cursor.MaxZ then
		cursor.MaxZ = pos.Z + padZ
	end
end

local function recordAnchor(cursor: CourseCursor, pos: Vector3)
	table.insert(cursor.PathAnchors, pos)
end

local function addOutlineIfVoid(part: BasePart, biome: BiomeDef, overrideColor: Color3?)
	if not biome.Palette.UseOutlineSelectionBox then
		return
	end
	local box = Instance.new("SelectionBox")
	box.Name = "VoidOutline"
	box.Adornee = part
	box.Color3 = overrideColor or biome.Palette.OutlineColor
	box.LineThickness = 0.11
	box.SurfaceTransparency = 1
	box.Parent = part
end

local function createPart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	CanQuery: boolean?,
	Shape: Enum.PartType?,
	Parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.Anchored = true
	part.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	part.CanQuery = if props.CanQuery ~= nil then props.CanQuery else true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		part.Shape = props.Shape
	end
	part.Parent = props.Parent
	return part
end

local function createWedge(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material,
	Parent: Instance,
}): WedgePart
	local wedge = Instance.new("WedgePart")
	wedge.Name = props.Name
	wedge.Size = props.Size
	wedge.CFrame = props.CFrame
	wedge.Color = props.Color
	wedge.Material = props.Material
	wedge.Anchored = true
	wedge.CanCollide = true
	wedge.TopSurface = Enum.SurfaceType.Smooth
	wedge.BottomSurface = Enum.SurfaceType.Smooth
	wedge.Parent = props.Parent
	return wedge
end

local function addSign(
	parent: BasePart,
	title: string,
	subtitle: string,
	accentColor: Color3,
	studsOffset: Vector3
)
	local gui = Instance.new("BillboardGui")
	gui.Name = "SignGui"
	gui.Size = UDim2.fromScale(14, 3.6)
	gui.StudsOffset = studsOffset
	gui.AlwaysOnTop = false
	gui.MaxDistance = 140
	gui.Parent = parent

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	frame.BackgroundTransparency = 0.12
	frame.BorderSizePixel = 0
	frame.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = accentColor
	stroke.Thickness = 2.4
	stroke.Parent = frame

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(1, -10, 0.56, 0)
	titleLabel.Position = UDim2.fromOffset(5, 3)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.FredokaOne
	titleLabel.Text = title
	titleLabel.TextColor3 = accentColor
	titleLabel.TextScaled = true
	titleLabel.Parent = frame

	local subLabel = Instance.new("TextLabel")
	subLabel.Size = UDim2.new(1, -10, 0.36, 0)
	subLabel.Position = UDim2.new(0, 5, 0.58, 0)
	subLabel.BackgroundTransparency = 1
	subLabel.Font = Enum.Font.GothamBold
	subLabel.Text = subtitle
	subLabel.TextColor3 = Color3.fromRGB(238, 244, 255)
	subLabel.TextScaled = true
	subLabel.Parent = frame
end

-- =============================================================================
-- GROUNDED EXPANSIVE TERRAIN VOLUME (Overhanging Crust + 2-Stratum Deep Cliffs)
-- =============================================================================
local function buildGroundedSlab(
	cursor: CourseCursor,
	name: string,
	topCenter: Vector3,
	sizeX: number,
	sizeZ: number,
	overrideColor: Color3?,
	overrideMat: Enum.Material?,
	skipCliffBase: boolean?
): Part
	local pal = cursor.Biome.Palette
	local crustTopY = topCenter.Y
	local overhang = if pal.UseOutlineSelectionBox or skipCliffBase then 0 else 0.6

	local topPart = createPart({
		Name = name,
		Size = Vector3.new(sizeX + overhang, CRUST_THICKNESS, sizeZ + overhang),
		CFrame = CFrame.new(topCenter.X, crustTopY - CRUST_THICKNESS * 0.5, topCenter.Z),
		Color = overrideColor or pal.TopColor,
		Material = overrideMat or pal.TopMaterial,
		Parent = cursor.CourseFolder,
	})
	addOutlineIfVoid(topPart, cursor.Biome)

	if not skipCliffBase and not pal.UseOutlineSelectionBox then
		local cliffTopY = crustTopY - CRUST_THICKNESS
		local totalH = math.max(8, cliffTopY - cursor.BottomY)
		local upperH = math.min(13, totalH * 0.45)
		local lowerH = math.max(4, totalH - upperH)

		createPart({
			Name = name .. "_CliffUpper",
			Size = Vector3.new(math.max(2, sizeX - 0.16), upperH, math.max(2, sizeZ - 0.16)),
			CFrame = CFrame.new(topCenter.X, cliffTopY - upperH * 0.5, topCenter.Z),
			Color = pal.CliffColor,
			Material = pal.CliffMaterial,
			Parent = cursor.CourseFolder,
		})
		createPart({
			Name = name .. "_CliffBedrock",
			Size = Vector3.new(math.max(2, sizeX - 1.2), lowerH, math.max(2, sizeZ - 1.2)),
			CFrame = CFrame.new(topCenter.X, cliffTopY - upperH - lowerH * 0.5, topCenter.Z),
			Color = pal.CliffColor:Lerp(Color3.fromRGB(22, 24, 30), 0.32),
			Material = pal.CliffMaterial,
			Parent = cursor.CourseFolder,
		})
	end

	expandBounds(cursor, topCenter, sizeX * 0.5 + 30, sizeZ * 0.5 + 30)
	return topPart
end

-- =============================================================================
-- COLLECTIBLES & INTERACTIVE PADS (Parabolic Kapustochka Lines, Coins, Pads)
-- =============================================================================
local function spawnCoin(cursor: CourseCursor, pos: Vector3, value: number)
	cursor.CoinCount += 1
	local nodeId = string.format("%s_Coin_%02d", cursor.Biome.WorldId, cursor.CoinCount)
	local cf = CFrame.new(pos)

	-- Invisible generous touch hitbox root (preserves exact Touched & CollectionService contracts)
	local coin = createPart({
		Name = nodeId,
		Size = Vector3.new(3.2, 3.2, 3.2),
		CFrame = cf,
		Color = Color3.fromRGB(255, 215, 45),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 1,
		CanCollide = false,
		Parent = cursor.CollectiblesFolder,
	})
	coin.CastShadow = false
	coin:SetAttribute("WorldId", cursor.Biome.WorldId)
	coin:SetAttribute("NodeId", nodeId)
	coin:SetAttribute("Value", value)
	coin:SetAttribute("CollectibleKind", "Coin")
	CollectionService:AddTag(coin, Registry.CollectionTags.Coin)

	-- Detailed minted gold coin geometry (beveled metallic rim + satin face + embossed glowing star crest)
	local rim = createPart({
		Name = "CoinOuterRim",
		Size = Vector3.new(0.55, 2.85, 2.85),
		CFrame = cf * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(228, 166, 26),
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		Shape = Enum.PartType.Cylinder,
		Parent = coin,
	})
	rim.CastShadow = false

	local innerFace = createPart({
		Name = "CoinInnerFace",
		Size = Vector3.new(0.64, 2.22, 2.22),
		CFrame = cf * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(255, 214, 56),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		Shape = Enum.PartType.Cylinder,
		Parent = coin,
	})
	innerFace.CastShadow = false

	local emblemDiamond = createPart({
		Name = "CoinEmblemDiamond",
		Size = Vector3.new(1.05, 1.05, 0.74),
		CFrame = cf * CFrame.Angles(0, 0, math.rad(45)),
		Color = Color3.fromRGB(255, 244, 150),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		Parent = coin,
	})
	emblemDiamond.CastShadow = false

	local emblemBar = createPart({
		Name = "CoinEmblemBar",
		Size = Vector3.new(0.36, 1.55, 0.78),
		CFrame = cf,
		Color = Color3.fromRGB(245, 186, 38),
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		Parent = coin,
	})
	emblemBar.CastShadow = false

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 218, 78)
	light.Brightness = 0.75
	light.Range = 10
	light.Shadows = false
	light.Parent = emblemDiamond
end

local function spawnItemBox(cursor: CourseCursor, pos: Vector3)
	cursor.BoxCount += 1
	local boxId = string.format("%s_Box_%02d", cursor.Biome.WorldId, cursor.BoxCount)
	local cf = CFrame.new(pos)

	-- Invisible generous pickup hitbox root
	local box = createPart({
		Name = boxId,
		Size = Vector3.new(4.2, 4.2, 4.2),
		CFrame = cf,
		Color = Color3.fromRGB(255, 155, 35),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 1,
		CanCollide = false,
		Parent = cursor.CollectiblesFolder,
	})
	box.CastShadow = false
	box:SetAttribute("WorldId", cursor.Biome.WorldId)
	box:SetAttribute("BoxId", boxId)
	box:SetAttribute("CollectibleKind", "ItemBox")
	CollectionService:AddTag(box, Registry.CollectionTags.ItemBox)

	-- Inner glowing diamond energy core
	local core = createPart({
		Name = "PowerupEnergyCore",
		Size = Vector3.new(1.95, 1.95, 1.95),
		CFrame = cf * CFrame.Angles(math.rad(45), math.rad(45), 0),
		Color = Color3.fromRGB(255, 152, 28),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		Parent = box,
	})
	core.CastShadow = false

	-- Translucent golden energy containment shell
	local shell = createPart({
		Name = "PowerupGlassShell",
		Size = Vector3.new(3.15, 3.15, 3.15),
		CFrame = cf,
		Color = Color3.fromRGB(255, 198, 68),
		Material = Enum.Material.Glass,
		Transparency = 0.42,
		CanCollide = false,
		CanQuery = false,
		Parent = box,
	})
	shell.CastShadow = false

	-- 8 armored dark-steel corner brackets framing the mystery powerup crate
	local bracketCol = Color3.fromRGB(46, 52, 66)
	for _, sx in { -1.32, 1.32 } do
		for _, sy in { -1.32, 1.32 } do
			for _, sz in { -1.32, 1.32 } do
				local cornerCap = createPart({
					Name = "PowerupCornerBracket",
					Size = Vector3.new(0.88, 0.88, 0.88),
					CFrame = cf * CFrame.new(sx, sy, sz),
					Color = bracketCol,
					Material = Enum.Material.Metal,
					CanCollide = false,
					CanQuery = false,
					Parent = box,
				})
				cornerCap.CastShadow = false
			end
		end
	end

	-- Glowing "?" emblem floating inside the crate
	local qGui = Instance.new("BillboardGui")
	qGui.Name = "PowerupQuestionGui"
	qGui.Size = UDim2.fromScale(2.7, 2.7)
	qGui.AlwaysOnTop = false
	qGui.MaxDistance = 120
	qGui.Parent = box

	local qText = Instance.new("TextLabel")
	qText.Size = UDim2.fromScale(1, 1)
	qText.BackgroundTransparency = 1
	qText.Font = Enum.Font.FredokaOne
	qText.Text = "?"
	qText.TextColor3 = Color3.fromRGB(255, 248, 196)
	qText.TextStrokeColor3 = Color3.fromRGB(165, 68, 12)
	qText.TextStrokeTransparency = 0.15
	qText.TextScaled = true
	qText.Parent = qGui

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 178, 52)
	light.Brightness = 1.15
	light.Range = 14
	light.Shadows = false
	light.Parent = core
end

local function spawnKapustochka(cursor: CourseCursor, pos: Vector3, isGolden: boolean)
	cursor.KapustochkaCount += 1
	local nodeId =
		string.format("%s_Kapustochka_%02d", cursor.Biome.WorldId, cursor.KapustochkaCount)
	local cf = CFrame.new(pos)
	local scale = if isGolden then 1.25 else 1.0

	local coreColor = if isGolden
		then Color3.fromRGB(255, 224, 64)
		else Color3.fromRGB(122, 248, 128)
	local leafDark = if isGolden then Color3.fromRGB(218, 152, 24) else Color3.fromRGB(42, 162, 58)
	local leafLight = if isGolden then Color3.fromRGB(255, 212, 72) else Color3.fromRGB(92, 218, 96)
	local leafMat = if isGolden then Enum.Material.Metal else Enum.Material.LeafyGrass

	-- Invisible generous touch hitbox root
	local cabbage = createPart({
		Name = nodeId,
		Size = Vector3.new(3.4 * scale, 3.4 * scale, 3.4 * scale),
		CFrame = cf,
		Color = coreColor,
		Material = Enum.Material.SmoothPlastic,
		Transparency = 1,
		CanCollide = false,
		Parent = cursor.CollectiblesFolder,
	})
	cabbage.CastShadow = false
	cabbage:SetAttribute("WorldId", cursor.Biome.WorldId)
	cabbage:SetAttribute("NodeId", nodeId)
	cabbage:SetAttribute("IsGolden", isGolden)
	cabbage:SetAttribute("Value", if isGolden then 3 else 1)
	cabbage:SetAttribute("CollectibleKind", if isGolden then "GoldenKapustochka" else "Kapustochka")
	CollectionService:AddTag(cabbage, TAG_KAPUSTOCHKA)

	-- Inner glowing crisp cabbage heart
	local heart = createPart({
		Name = "CabbageHeart",
		Size = Vector3.new(1.75 * scale, 1.7 * scale, 1.75 * scale),
		CFrame = cf,
		Color = coreColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		Shape = Enum.PartType.Ball,
		Parent = cabbage,
	})
	heart.CastShadow = false

	-- 6 sculpted overlapping outer cabbage leaves cupped around the heart
	for leafIdx = 0, 5 do
		local yaw = math.rad(leafIdx * 60)
		local col = if (leafIdx % 2) == 0 then leafDark else leafLight
		local leafCf = cf
			* CFrame.Angles(0, yaw, 0)
			* CFrame.new(0, -0.08 * scale, 0.72 * scale)
			* CFrame.Angles(math.rad(-20), 0, 0)
		local leaf = createPart({
			Name = "CabbageLeaf_" .. tostring(leafIdx + 1),
			Size = Vector3.new(1.38 * scale, 1.68 * scale, 0.62 * scale),
			CFrame = leafCf,
			Color = col,
			Material = leafMat,
			CanCollide = false,
			CanQuery = false,
			Shape = Enum.PartType.Ball,
			Parent = cabbage,
		})
		leaf.CastShadow = false
	end

	-- Crisp pale stem stalk at bottom of the cabbage
	local stem = createPart({
		Name = "CabbageStem",
		Size = Vector3.new(0.42 * scale, 0.85 * scale, 0.85 * scale),
		CFrame = cf * CFrame.new(0, -0.98 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = if isGolden then Color3.fromRGB(255, 240, 168) else Color3.fromRGB(214, 242, 182),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		Shape = Enum.PartType.Cylinder,
		Parent = cabbage,
	})
	stem.CastShadow = false

	-- Radiant crown crest for Golden Kapustochka
	if isGolden then
		local halo = createPart({
			Name = "GoldenCabbageHalo",
			Size = Vector3.new(0.24, 3.6, 3.6),
			CFrame = cf * CFrame.new(0, 1.45, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 236, 98),
			Material = Enum.Material.Neon,
			Transparency = 0.28,
			CanCollide = false,
			CanQuery = false,
			Shape = Enum.PartType.Cylinder,
			Parent = cabbage,
		})
		halo.CastShadow = false

		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 224, 72)
		light.Brightness = 1.2
		light.Range = 16
		light.Shadows = false
		light.Parent = heart
	end
end

local function spawnKapustochkaArc(
	cursor: CourseCursor,
	startPos: Vector3,
	endPos: Vector3,
	arcHeight: number,
	count: number,
	isGolden: boolean
)
	for i = 1, count do
		local t = i / (count + 1)
		local linear = startPos:Lerp(endPos, t)
		local parabola = 4 * t * (1 - t) * arcHeight
		spawnKapustochka(cursor, linear + Vector3.new(0, parabola + 2.8, 0), isGolden)
	end
end

local function spawnSpeedPad(cursor: CourseCursor, topPos: Vector3, width: number)
	local pad = createPart({
		Name = "SpeedPad_" .. tostring(math.floor(cursor.CourseLength)),
		Size = Vector3.new(math.min(width - 6, 14), 0.35, 14),
		CFrame = CFrame.new(topPos + Vector3.new(0, 0.18, 0)),
		Color = Color3.fromRGB(0, 228, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = cursor.CourseFolder,
	})
	pad.CastShadow = false
	pad:SetAttribute("Multiplier", 1.48)
	pad:SetAttribute("Duration", 2.5)
	CollectionService:AddTag(pad, Registry.CollectionTags.SpeedPad)
end

local function spawnBouncePad(cursor: CourseCursor, topPos: Vector3, velocity: number)
	local pad = createPart({
		Name = "BouncePad_" .. tostring(math.floor(cursor.CourseLength)),
		Size = Vector3.new(11, 0.75, 11),
		CFrame = CFrame.new(topPos + Vector3.new(0, 0.38, 0)),
		Color = cursor.Biome.Palette.AccentColor,
		Material = Enum.Material.Neon,
		CanCollide = true,
		Parent = cursor.CourseFolder,
	})
	pad.CastShadow = false
	pad:SetAttribute("BounceVelocity", velocity)
	CollectionService:AddTag(pad, Registry.CollectionTags.BouncePad)
end

-- =============================================================================
-- ON-TERRAIN BIOME SLALOM PROPS (Trees, Desert Cacti, Factory Blocks, Void Gates)
-- =============================================================================
local function spawnSlalomObstacle(cursor: CourseCursor, basePos: Vector3, idx: number)
	local biome = cursor.Biome
	local pal = biome.Palette

	if biome.Id == "GrassyKapustochkaHills" then
		-- Handcrafted multi-tier stylized conifer pine with flared wooden roots & layered foliage
		local trunkH = 10.5 + (idx % 2) * 2.5
		local darkLeaf = pal.PropSecondaryColor:Lerp(Color3.fromRGB(18, 48, 28), 0.32)
		local brightLeaf = pal.TopColor:Lerp(Color3.fromRGB(165, 232, 138), 0.25)

		createPart({
			Name = "MeadowTreeTrunk_" .. tostring(idx),
			Size = Vector3.new(2.5, trunkH, 2.5),
			CFrame = CFrame.new(basePos + Vector3.new(0, trunkH * 0.5, 0)),
			Color = pal.PropPrimaryColor,
			Material = Enum.Material.Wood,
			Parent = cursor.PropsFolder,
		})
		createPart({
			Name = "MeadowTreeBaseRoot_" .. tostring(idx),
			Size = Vector3.new(4.2, 1.8, 4.2),
			CFrame = CFrame.new(basePos + Vector3.new(0, 0.9, 0))
				* CFrame.Angles(0, math.rad(35 + idx * 17), 0),
			Color = pal.PropPrimaryColor:Lerp(Color3.fromRGB(58, 38, 22), 0.2),
			Material = Enum.Material.Wood,
			CanCollide = false,
			CanQuery = false,
			Parent = cursor.PropsFolder,
		})
		local tiers = {
			{ Y = trunkH * 0.65, W = 12.2, H = 4.0, Yaw = 12 + idx * 11, Col = darkLeaf },
			{
				Y = trunkH * 0.96,
				W = 9.4,
				H = 3.8,
				Yaw = 46 + idx * 11,
				Col = pal.PropSecondaryColor,
			},
			{ Y = trunkH * 1.24, W = 6.6, H = 3.4, Yaw = 20 + idx * 11, Col = pal.TopColor },
			{ Y = trunkH * 1.48, W = 3.6, H = 3.0, Yaw = 52 + idx * 11, Col = brightLeaf },
		}
		for tIdx, tier in tiers do
			createPart({
				Name = string.format("MeadowTreeTier_%d_%d", idx, tIdx),
				Size = Vector3.new(tier.W, tier.H, tier.W),
				CFrame = CFrame.new(basePos + Vector3.new(0, tier.Y, 0))
					* CFrame.Angles(0, math.rad(tier.Yaw), 0),
				Color = tier.Col,
				Material = Enum.Material.LeafyGrass,
				CanCollide = false,
				CanQuery = false,
				Parent = cursor.PropsFolder,
			})
		end
	elseif biome.Id == "SlavicDesertCanyon" then
		-- Sculpted multi-arm desert saguaro cactus with warm desert flower cap & sandstone boulders
		local armSide = if (idx % 2) == 0 then 1 else -1
		createPart({
			Name = "CactusRockBase_" .. tostring(idx),
			Size = Vector3.new(4.6, 1.5, 4.2),
			CFrame = CFrame.new(basePos + Vector3.new(0.4, 0.75, 0))
				* CFrame.Angles(0, math.rad(22 * idx), 0),
			Color = pal.CliffColor,
			Material = Enum.Material.Sandstone,
			CanCollide = false,
			CanQuery = false,
			Parent = cursor.PropsFolder,
		})
		local cactus = createPart({
			Name = "DesertCactus_" .. tostring(idx),
			Size = Vector3.new(2.4, 10.2, 2.4),
			CFrame = CFrame.new(basePos + Vector3.new(0, 5.1, 0)),
			Color = pal.PropPrimaryColor,
			Material = Enum.Material.Grass,
			Parent = cursor.CourseFolder,
		})
		createPart({
			Name = "CactusArmH",
			Size = Vector3.new(3.8, 1.6, 1.6),
			CFrame = CFrame.new(basePos + Vector3.new(armSide * 2.3, 5.4, 0)),
			Color = pal.PropPrimaryColor,
			Material = Enum.Material.Grass,
			CanCollide = false,
			CanQuery = false,
			Parent = cactus,
		})
		createPart({
			Name = "CactusArmV",
			Size = Vector3.new(1.6, 4.2, 1.6),
			CFrame = CFrame.new(basePos + Vector3.new(armSide * 3.5, 7.2, 0)),
			Color = pal.PropPrimaryColor,
			Material = Enum.Material.Grass,
			CanCollide = false,
			CanQuery = false,
			Parent = cactus,
		})
		createPart({
			Name = "CactusArm2H",
			Size = Vector3.new(3.2, 1.4, 1.4),
			CFrame = CFrame.new(basePos + Vector3.new(-armSide * 2.0, 3.8, 0.2)),
			Color = pal.PropPrimaryColor,
			Material = Enum.Material.Grass,
			CanCollide = false,
			CanQuery = false,
			Parent = cactus,
		})
		createPart({
			Name = "CactusArm2V",
			Size = Vector3.new(1.4, 3.0, 1.4),
			CFrame = CFrame.new(basePos + Vector3.new(-armSide * 3.1, 5.1, 0.2)),
			Color = pal.PropPrimaryColor,
			Material = Enum.Material.Grass,
			CanCollide = false,
			CanQuery = false,
			Parent = cactus,
		})
		-- Warm golden desert bloom bud on top
		local bloomBud = createPart({
			Name = "CactusFlower",
			Size = Vector3.new(1.2, 0.9, 1.2),
			CFrame = CFrame.new(basePos + Vector3.new(0, 10.55, 0)),
			Color = Color3.fromRGB(255, 198, 72),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			Parent = cactus,
		})
		bloomBud.CastShadow = false
	elseif biome.Id == "CabbageAcidFactory" then
		-- Riveted industrial steel machinery crate with hazard collar & glowing acid core
		createPart({
			Name = "FactoryCrate_" .. tostring(idx),
			Size = Vector3.new(6.8, 7.8, 6.8),
			CFrame = CFrame.new(basePos + Vector3.new(0, 3.9, 0)),
			Color = Color3.fromRGB(68, 74, 84),
			Material = Enum.Material.DiamondPlate,
			Parent = cursor.CourseFolder,
		})
		createPart({
			Name = "FactoryHazardTrim_" .. tostring(idx),
			Size = Vector3.new(7.2, 0.85, 7.2),
			CFrame = CFrame.new(basePos + Vector3.new(0, 1.2, 0)),
			Color = Color3.fromRGB(224, 172, 42),
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
			Parent = cursor.PropsFolder,
		})
		local acidCore = createPart({
			Name = "FactoryAcidCore_" .. tostring(idx),
			Size = Vector3.new(4.4, 1.6, 4.4),
			CFrame = CFrame.new(basePos + Vector3.new(0, 8.5, 0)),
			Color = pal.AccentColor,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			Parent = cursor.PropsFolder,
		})
		acidCore.CastShadow = false
	elseif biome.Id == "PatrikDarkVoid" then
		-- Sleek pitch-black wireframe monolith pillar with bright white/cyan outline
		local pillar = createPart({
			Name = "VoidSlalomPillar_" .. tostring(idx),
			Size = Vector3.new(4.8, 12.0, 4.8),
			CFrame = CFrame.new(basePos + Vector3.new(0, 6.0, 0)),
			Color = Color3.fromRGB(12, 14, 22),
			Material = Enum.Material.SmoothPlastic,
			Parent = cursor.CourseFolder,
		})
		addOutlineIfVoid(pillar, biome, Color3.fromRGB(255, 255, 255))
	end
end

-- =============================================================================
-- EXPANSIVE SPEED RUN 4 SEGMENT BUILDERS (ZERO CHECKPOINTS, ZERO SAWTOOTH SEAMS!)
-- =============================================================================

-- 1) Huge Wide Start Plaza (58 x 46) with iconic solid yellow Speed Run 4 Start Line
local function buildStartPlaza(cursor: CourseCursor)
	local O = cursor.Pos
	local startW = 58
	local startL = 46
	local center = Vector3.new(O.X, O.Y, O.Z + startL * 0.5)

	local startDeck = buildGroundedSlab(cursor, "Spawn", center, startW, startL)
	-- Keep Spawn directly under WorldFolder & rotated to face +Z (straight down the course!)
	startDeck.CFrame = startDeck.CFrame * CFrame.Angles(0, math.pi, 0)
	startDeck.Parent = cursor.WorldFolder
	startDeck:SetAttribute("WorldId", cursor.Biome.WorldId)
	startDeck:SetAttribute("BiomeId", cursor.Biome.Id)

	-- Iconic classic Speed Run 4 bold solid yellow START line spanning the entire runway width
	local startLine = createPart({
		Name = "StartLineYellow",
		Size = Vector3.new(startW - 1.5, 0.22, 3.6),
		CFrame = CFrame.new(O.X, O.Y + 0.11, O.Z + startL - 3.2),
		Color = Color3.fromRGB(255, 224, 38),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		Parent = cursor.CourseFolder,
	})
	startLine.CastShadow = false

	addSign(
		startDeck,
		string.upper(cursor.Biome.DisplayName),
		string.format(
			"NO CHECKPOINTS · WalkSpeed %d · Run to the Finish Arch!",
			cursor.Biome.WalkSpeed
		),
		cursor.Biome.Palette.AccentColor,
		Vector3.new(0, 10.5, 0)
	)

	-- Lobby Return Portal on far left edge of the spacious Start Plaza
	local lobbyPortal = createPart({
		Name = "LobbyPortal",
		Size = Vector3.new(3.2, 9.5, 9),
		CFrame = CFrame.new(O.X - startW * 0.5 + 3.2, O.Y + 4.75, O.Z + startL * 0.45),
		Color = Color3.fromRGB(70, 175, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.32,
		CanCollide = false,
		Parent = cursor.WorldFolder,
	})
	lobbyPortal:SetAttribute("TargetWorldId", "Lobby")
	CollectionService:AddTag(lobbyPortal, Registry.CollectionTags.WorldPortal)
	addSign(
		lobbyPortal,
		"<- LOBBY",
		"Return to Patrik Hub",
		Color3.fromRGB(90, 210, 255),
		Vector3.new(0, 7.2, 0)
	)

	-- Warm handcrafted lantern posts framing the Start Line gate (high readability & cozy atmosphere)
	if not cursor.Biome.Palette.UseOutlineSelectionBox then
		for _, side in { -1, 1 } do
			local postPos = Vector3.new(O.X + side * (startW * 0.5 - 3.5), O.Y, O.Z + startL - 4.0)
			createPart({
				Name = "StartLanternPlinth",
				Size = Vector3.new(2.8, 1.5, 2.8),
				CFrame = CFrame.new(postPos + Vector3.new(0, 0.75, 0)),
				Color = cursor.Biome.Palette.ArchColor,
				Material = Enum.Material.Cobblestone,
				CanCollide = false,
				CanQuery = false,
				Parent = cursor.PropsFolder,
			})
			createPart({
				Name = "StartLanternPost",
				Size = Vector3.new(1.1, 11.5, 1.1),
				CFrame = CFrame.new(postPos + Vector3.new(0, 6.6, 0)),
				Color = Color3.fromRGB(82, 54, 34),
				Material = Enum.Material.Wood,
				CanCollide = false,
				CanQuery = false,
				Parent = cursor.PropsFolder,
			})
			local lantern = createPart({
				Name = "StartLanternGlow",
				Size = Vector3.new(1.7, 2.1, 1.7),
				CFrame = CFrame.new(postPos + Vector3.new(-side * 1.6, 11.2, 0)),
				Color = Color3.fromRGB(255, 208, 115),
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				Parent = cursor.PropsFolder,
			})
			lantern.CastShadow = false
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(255, 208, 122)
			pl.Brightness = 1.9
			pl.Range = 36
			pl.Shadows = false
			pl.Parent = lantern
		end
	end

	-- Standing Patrik Anchor on the right side of the Start Plaza overlooking the entire valley!
	local patrikAnchor = createPart({
		Name = "PatrikAnchor",
		Size = Vector3.new(2, 0.5, 2),
		CFrame = CFrame.new(O.X + startW * 0.5 - 8.5, O.Y, O.Z + startL * 0.52)
			* CFrame.Angles(0, math.rad(-135), 0),
		Color = cursor.Biome.Palette.AccentColor,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Parent = cursor.WorldFolder,
	})
	patrikAnchor.CastShadow = false

	-- Scenic Kapustochka cluster beside Patrik
	for cIdx = 0, 2 do
		createPart({
			Name = "StartCabbage_" .. tostring(cIdx + 1),
			Size = Vector3.new(2.0, 1.8, 2.0),
			CFrame = CFrame.new(
				O.X + startW * 0.5 - 4.0,
				O.Y + 0.9,
				O.Z + startL * 0.35 + cIdx * 3.8
			),
			Color = Color3.fromRGB(82, 224, 88),
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			Parent = cursor.PropsFolder,
		})
	end

	recordAnchor(cursor, center)
	cursor.Pos = Vector3.new(O.X, O.Y, O.Z + startL)
	cursor.CourseLength += startL
end

-- 2) MegaRamp: Expansive 44–54 stud wide flush WedgePart climb/descent + huge crest plateau
local function buildMegaRamp(cursor: CourseCursor, spec: SegmentSpec)
	local pal = cursor.Biome.Palette
	local width = spec.Width or 48
	local rampLen = spec.Length or 50
	local deltaY = spec.DeltaY or 12
	local crestLen = 36
	local startPos = cursor.Pos

	local rampCenterZ = startPos.Z + rampLen * 0.5

	if math.abs(deltaY) >= 0.5 then
		local absH = math.abs(deltaY)
		local isUphill = deltaY > 0
		local wedgeCenterY = if isUphill then startPos.Y + absH * 0.5 else startPos.Y - absH * 0.5
		-- Along +Z: unrotated WedgePart has low edge at -Z (entry!) and high edge at +Z (exit!) -> UPHILL!
		-- Rotated 180° around Y: high edge at -Z (entry!) and low edge at +Z (exit!) -> DOWNHILL!
		local wedgeCf = CFrame.new(startPos.X, wedgeCenterY, rampCenterZ)
		if not isUphill then
			wedgeCf = wedgeCf * CFrame.Angles(0, math.pi, 0)
		end

		local wedge = createWedge({
			Name = "MegaRamp_" .. tostring(math.floor(cursor.CourseLength)),
			Size = Vector3.new(width, absH, rampLen),
			CFrame = wedgeCf,
			Color = pal.RampColor,
			Material = pal.RampMaterial,
			Parent = cursor.CourseFolder,
		})
		addOutlineIfVoid(wedge, cursor.Biome)

		if not pal.UseOutlineSelectionBox then
			local baseTopY = math.min(startPos.Y, startPos.Y + deltaY)
			local baseH = math.max(8, baseTopY - cursor.BottomY)
			createPart({
				Name = "MegaRamp_Foundation_" .. tostring(math.floor(cursor.CourseLength)),
				Size = Vector3.new(width - 0.16, baseH, rampLen - 0.16),
				CFrame = CFrame.new(startPos.X, baseTopY - baseH * 0.5, rampCenterZ),
				Color = pal.CliffColor,
				Material = pal.CliffMaterial,
				Parent = cursor.CourseFolder,
			})
		end
	else
		buildGroundedSlab(
			cursor,
			"MegaRunway_" .. tostring(math.floor(cursor.CourseLength)),
			Vector3.new(startPos.X, startPos.Y, rampCenterZ),
			width,
			rampLen
		)
	end

	local rampExit = Vector3.new(startPos.X, startPos.Y + deltaY, startPos.Z + rampLen)
	if spec.HasKapustochkaArc then
		spawnKapustochkaArc(cursor, startPos, rampExit, 1.5, 3, spec.IsGoldenArc == true)
	else
		for i = 1, 4 do
			local t = i / 5
			spawnCoin(
				cursor,
				startPos:Lerp(rampExit, t) + Vector3.new(0, 3.0, 0),
				15 * cursor.Biome.Order
			)
		end
	end

	-- Huge wide landing crest plateau
	local crestCenter = Vector3.new(rampExit.X, rampExit.Y, rampExit.Z + crestLen * 0.5)
	buildGroundedSlab(
		cursor,
		"RampCrest_" .. tostring(math.floor(cursor.CourseLength)),
		crestCenter,
		width + 4,
		crestLen
	)

	if spec.SpeedPad then
		spawnSpeedPad(cursor, crestCenter, width)
	end
	if spec.HasItemBox then
		spawnItemBox(cursor, crestCenter + Vector3.new(-10, 3.2, 0))
		spawnItemBox(cursor, crestCenter + Vector3.new(10, 3.2, 0))
	end

	recordAnchor(cursor, crestCenter)
	cursor.Pos = Vector3.new(rampExit.X, rampExit.Y, rampExit.Z + crestLen)
	cursor.CourseLength += rampLen + crestLen
end

-- 2b) SonicLaunchRamp: High-velocity Sonic-style boost ramp catapulting players across a huge scenic gap!
local function buildSonicLaunchRamp(cursor: CourseCursor, spec: SegmentSpec)
	local startPos = cursor.Pos
	local deckW = spec.Width or 46
	local entryLen = 22
	local rampLen = 22
	local rampH = 8.0
	local deltaY = spec.DeltaY or 8
	local chasmGap = 54
	local landLen = 62
	local accent = cursor.Biome.Palette.AccentColor

	-- Approach launch deck
	local entryCenter = Vector3.new(startPos.X, startPos.Y, startPos.Z + entryLen * 0.5)
	buildGroundedSlab(
		cursor,
		"SonicApproach_" .. tostring(math.floor(cursor.CourseLength)),
		entryCenter,
		deckW,
		entryLen
	)

	-- Sleek angled Sonic Launch Ramp wedge rising flush from the approach deck (-Z low -> +Z high!)
	local rampStartZ = startPos.Z + entryLen
	local rampCenterZ = rampStartZ + rampLen * 0.5
	local rampW = 24
	local rampWedge = createWedge({
		Name = "SonicRampBody_" .. tostring(math.floor(cursor.CourseLength)),
		Size = Vector3.new(rampW, rampH, rampLen),
		CFrame = CFrame.new(startPos.X, startPos.Y + rampH * 0.5, rampCenterZ),
		Color = Color3.fromRGB(36, 44, 62),
		Material = Enum.Material.Metal,
		Parent = cursor.CourseFolder,
	})
	addOutlineIfVoid(rampWedge, cursor.Biome, Color3.fromRGB(0, 240, 255))

	-- Twin glowing Sonic turbo side rails + ascending glowing chevron boost strips
	local slopeAng = math.atan2(rampH, rampLen)
	local slopeLen = math.sqrt(rampLen * rampLen + rampH * rampH)
	for _, side in { -1, 1 } do
		local rail = createPart({
			Name = "SonicRampRail",
			Size = Vector3.new(1.1, 1.2, slopeLen),
			CFrame = CFrame.new(
				startPos.X + side * (rampW * 0.5 + 0.5),
				startPos.Y + rampH * 0.5 + 0.5,
				rampCenterZ
			) * CFrame.Angles(-slopeAng, 0, 0),
			Color = Color3.fromRGB(0, 228, 255),
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			Parent = cursor.CourseFolder,
		})
		rail.CastShadow = false
	end
	for cIdx = 1, 3 do
		local frac = cIdx / 4
		local chev = createPart({
			Name = "SonicRampChevron_" .. tostring(cIdx),
			Size = Vector3.new(rampW - 4.5, 0.35, 2.2),
			CFrame = CFrame.new(
				startPos.X,
				startPos.Y + rampH * frac + 0.22,
				rampStartZ + rampLen * frac
			) * CFrame.Angles(-slopeAng, 0, 0),
			Color = if (cIdx % 2) == 1 then Color3.fromRGB(255, 212, 48) else accent,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			Parent = cursor.CourseFolder,
		})
		chev.CastShadow = false
	end

	-- Invisible Sonic Launch Trigger spanning the ramp surface
	local launchFwd = 108 + (if deltaY > 10 then 8 else 0)
	local launchUp = 68 + math.max(0, deltaY * 0.75)
	local trigger = createPart({
		Name = "SonicLaunchTrigger_" .. tostring(math.floor(cursor.CourseLength)),
		Size = Vector3.new(rampW + 2, 5.5, slopeLen),
		CFrame = CFrame.new(startPos.X, startPos.Y + rampH * 0.5 + 2.2, rampCenterZ)
			* CFrame.Angles(-slopeAng, 0, 0),
		Color = Color3.fromRGB(0, 228, 255),
		Material = Enum.Material.Neon,
		Transparency = 1,
		CanCollide = false,
		Parent = cursor.CourseFolder,
	})
	trigger.CastShadow = false
	trigger:SetAttribute("LaunchForward", launchFwd)
	trigger:SetAttribute("LaunchUp", launchUp)
	trigger:SetAttribute("LaunchDir", Vector3.new(0, 0, 1))
	CollectionService:AddTag(trigger, "SonicLaunchRamp")

	-- Towering parabolic Kapustochka / Golden Kapustochka arc suspended along the mid-air Sonic trajectory!
	local lipPos = Vector3.new(startPos.X, startPos.Y + rampH, rampStartZ + rampLen)
	local landStartZ = rampStartZ + rampLen + chasmGap
	local landEdge = Vector3.new(startPos.X, startPos.Y + deltaY, landStartZ)
	spawnKapustochkaArc(
		cursor,
		lipPos,
		landEdge + Vector3.new(0, 2.0, 18),
		14.5,
		5,
		spec.IsGoldenArc == true
	)

	-- Huge forgiving landing plateau catching the Sonic launch cleanly
	local landCenter = Vector3.new(startPos.X, startPos.Y + deltaY, landStartZ + landLen * 0.5)
	buildGroundedSlab(
		cursor,
		"SonicLanding_" .. tostring(math.floor(cursor.CourseLength)),
		landCenter,
		deckW + 8,
		landLen
	)

	if spec.HasItemBox then
		spawnItemBox(cursor, landCenter + Vector3.new(0, 3.2, 8))
	end
	if spec.SpeedPad then
		spawnSpeedPad(cursor, landCenter + Vector3.new(0, 0, 14), deckW)
	end

	recordAnchor(cursor, landCenter)
	cursor.Pos = Vector3.new(startPos.X, startPos.Y + deltaY, landStartZ + landLen)
	cursor.CourseLength += entryLen + rampLen + chasmGap + landLen
end

-- 2c) WallRunCanyon: Alternating Tachyon Flow Wall-Run Panels + high-reward Golden Kapustochka lines + safe backup beam!
local function buildWallRunCanyon(cursor: CourseCursor, spec: SegmentSpec)
	local startPos = cursor.Pos
	local deckW = spec.Width or 46
	local entryLen = 24
	local canyonLen = 84
	local landLen = 30
	local exitY = startPos.Y + (spec.DeltaY or 4)
	local pal = cursor.Biome.Palette

	local entryCenter = Vector3.new(startPos.X, startPos.Y, startPos.Z + entryLen * 0.5)
	buildGroundedSlab(
		cursor,
		"WallRunEntry_" .. tostring(math.floor(cursor.CourseLength)),
		entryCenter,
		deckW,
		entryLen
	)
	spawnSpeedPad(cursor, entryCenter, deckW)

	local canyonStartZ = startPos.Z + entryLen
	-- Safe lower narrow center bridge so players learning Wall-Run can still recover cleanly
	local safeBeamCenter = Vector3.new(startPos.X, startPos.Y - 3.0, canyonStartZ + canyonLen * 0.5)
	buildGroundedSlab(
		cursor,
		"WallRunSafeBeam_" .. tostring(math.floor(cursor.CourseLength)),
		safeBeamCenter,
		11,
		canyonLen,
		pal.BeamColor,
		pal.BeamMaterial
	)

	-- Two alternating giant Wall-Run panels (Left wall first, then Right wall!)
	local wallSpecs = {
		{ Side = -1, Z0 = 6, Len = 36, YOff = 7.5 },
		{ Side = 1, Z0 = 42, Len = 38, YOff = 9.5 },
	}
	for wIdx, ws in wallSpecs do
		local wallX = startPos.X + ws.Side * 13.5
		local wallZ = canyonStartZ + ws.Z0 + ws.Len * 0.5
		local wallY = startPos.Y + ws.YOff
		local wallPanel = createPart({
			Name = string.format("WallRunPanel_%d_%d", math.floor(cursor.CourseLength), wIdx),
			Size = Vector3.new(2.4, 15.0, ws.Len),
			CFrame = CFrame.new(wallX, wallY, wallZ),
			Color = Color3.fromRGB(36, 44, 62),
			Material = Enum.Material.Metal,
			Parent = cursor.CourseFolder,
		})
		CollectionService:AddTag(wallPanel, "ParkourWallRun")
		addOutlineIfVoid(wallPanel, cursor.Biome, Color3.fromRGB(0, 240, 255))

		-- Bright cyan Wall-Run directional runner stripes on the inner face!
		local innerX = wallX - ws.Side * 1.28
		for _, yStripe in { -2.2, 2.2 } do
			local stripe = createPart({
				Name = "WallRunStripe",
				Size = Vector3.new(0.24, 0.65, ws.Len - 2.0),
				CFrame = CFrame.new(innerX, wallY + yStripe, wallZ),
				Color = Color3.fromRGB(0, 236, 255),
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				Parent = wallPanel,
			})
			stripe.CastShadow = false
		end

		if wIdx == 1 then
			addSign(
				wallPanel,
				"WALL RUN -> WALL JUMP!",
				"Jump alongside glowing cyan walls & press Space to chain!",
				Color3.fromRGB(0, 240, 255),
				Vector3.new(0, 10.5, 0)
			)
		end

		-- High-reward Golden Kapustochka line hugging the Wall-Run face
		for kIdx = 1, 3 do
			local frac = kIdx / 4
			spawnKapustochka(
				cursor,
				Vector3.new(
					wallX - ws.Side * 3.2,
					wallY - 0.5,
					canyonStartZ + ws.Z0 + ws.Len * frac
				),
				spec.IsGoldenArc == true or wIdx == 2
			)
		end
	end

	-- Wide elevated exit landing deck
	local landStartZ = canyonStartZ + canyonLen
	local landCenter = Vector3.new(startPos.X, exitY, landStartZ + landLen * 0.5)
	buildGroundedSlab(
		cursor,
		"WallRunLanding_" .. tostring(math.floor(cursor.CourseLength)),
		landCenter,
		deckW + 4,
		landLen
	)
	if spec.HasItemBox then
		spawnItemBox(cursor, landCenter + Vector3.new(0, 3.2, 0))
	end

	recordAnchor(cursor, landCenter)
	cursor.Pos = Vector3.new(startPos.X, exitY, landStartZ + landLen)
	cursor.CourseLength += entryLen + canyonLen + landLen
end

-- 2d) SlideAndVaultGauntlet: High-speed Mirror's Edge / Tachyon Flow Vault Rails & Low Slide Gates!
local function buildSlideAndVaultGauntlet(cursor: CourseCursor, spec: SegmentSpec)
	local startPos = cursor.Pos
	local width = spec.Width or 44
	local length = spec.Length or 98
	local center = Vector3.new(startPos.X, startPos.Y, startPos.Z + length * 0.5)

	local deck = buildGroundedSlab(
		cursor,
		"SlideVaultDeck_" .. tostring(math.floor(cursor.CourseLength)),
		center,
		width,
		length
	)
	-- Protect gauntlet deck from random sawblade spawns inside slide gates
	CollectionService:AddTag(deck, "ParkourSlideGate")
	spawnSpeedPad(cursor, Vector3.new(startPos.X, startPos.Y, startPos.Z + 11), width)

	local function buildVaultRail(zOff: number, idx: number)
		local zPos = startPos.Z + zOff
		local rail = createPart({
			Name = string.format("VaultRail_%d_%d", math.floor(cursor.CourseLength), idx),
			Size = Vector3.new(width - 4, 3.1, 1.8),
			CFrame = CFrame.new(startPos.X, startPos.Y + 1.55, zPos),
			Color = Color3.fromRGB(48, 56, 70),
			Material = Enum.Material.Metal,
			Parent = cursor.CourseFolder,
		})
		CollectionService:AddTag(rail, "ParkourVault")

		local topGlow = createPart({
			Name = "VaultTopGlow",
			Size = Vector3.new(width - 3.6, 0.45, 2.0),
			CFrame = CFrame.new(startPos.X, startPos.Y + 3.18, zPos),
			Color = Color3.fromRGB(95, 255, 138),
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			Parent = rail,
		})
		topGlow.CastShadow = false

		if idx == 1 then
			addSign(
				rail,
				"SPEED VAULT [SPACE]",
				"Sprint or jump into emerald rails to vault at full speed!",
				Color3.fromRGB(95, 255, 145),
				Vector3.new(0, 6.2, 0)
			)
		end
	end

	local function buildSlideGate(zOff: number, idx: number)
		local zPos = startPos.Z + zOff
		local clearanceY = 4.2 -- Standing head (~5.2) blocked; Sliding head (~3.4) glides cleanly under!
		local beamH = 7.5
		local gateBeam = createPart({
			Name = string.format("SlideGate_%d_%d", math.floor(cursor.CourseLength), idx),
			Size = Vector3.new(width + 2, beamH, 3.2),
			CFrame = CFrame.new(startPos.X, startPos.Y + clearanceY + beamH * 0.5, zPos),
			Color = Color3.fromRGB(36, 42, 56),
			Material = Enum.Material.DiamondPlate,
			Parent = cursor.CourseFolder,
		})
		CollectionService:AddTag(gateBeam, "ParkourSlideGate")

		-- Side support columns outside the runway edges
		for _, side in { -1, 1 } do
			createPart({
				Name = "SlideGateColumn",
				Size = Vector3.new(3.2, clearanceY + beamH, 3.8),
				CFrame = CFrame.new(
					startPos.X + side * (width * 0.5 + 1.4),
					startPos.Y + (clearanceY + beamH) * 0.5,
					zPos
				),
				Color = Color3.fromRGB(52, 58, 72),
				Material = Enum.Material.Slate,
				Parent = cursor.CourseFolder,
			})
		end

		-- Bright cyan bottom warning lip marking the slide clearance
		local lip = createPart({
			Name = "SlideGateLip",
			Size = Vector3.new(width, 0.55, 3.45),
			CFrame = CFrame.new(startPos.X, startPos.Y + clearanceY + 0.25, zPos),
			Color = Color3.fromRGB(0, 232, 255),
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			Parent = gateBeam,
		})
		lip.CastShadow = false

		-- Coins tucked right underneath the slide gate to reward sliding!
		for _, xOff in { -8, 0, 8 } do
			spawnCoin(
				cursor,
				Vector3.new(startPos.X + xOff, startPos.Y + 1.8, zPos),
				20 * cursor.Biome.Order
			)
		end

		if idx == 1 then
			addSign(
				gateBeam,
				"SLIDE UNDER [C / CTRL]",
				"Press C / Ctrl to slide under & press Space to Slide-Jump!",
				Color3.fromRGB(0, 240, 255),
				Vector3.new(0, 6.2, 0)
			)
		end
	end

	-- Rhythm sequence: Vault -> Slide -> Vault -> Slide!
	buildVaultRail(24, 1)
	buildSlideGate(48, 1)
	buildVaultRail(68, 2)
	buildSlideGate(86, 2)

	if spec.HasItemBox then
		spawnItemBox(cursor, Vector3.new(startPos.X, startPos.Y + 3.2, startPos.Z + 58))
	end

	recordAnchor(cursor, center)
	cursor.Pos = Vector3.new(startPos.X, startPos.Y, startPos.Z + length)
	cursor.CourseLength += length
end

-- 2e) SwingBarChasm: Twin Glowing Overhead Tachyon Flow Swing Bars chaining across a sky chasm!
local function buildSwingBarChasm(cursor: CourseCursor, spec: SegmentSpec)
	local startPos = cursor.Pos
	local deckW = spec.Width or 46
	local entryLen = 22
	local chasmLen = 68
	local landLen = 48
	local exitY = startPos.Y + 12
	local pal = cursor.Biome.Palette

	-- Launch approach deck with SpeedPad
	local entryCenter = Vector3.new(startPos.X, startPos.Y, startPos.Z + entryLen * 0.5)
	buildGroundedSlab(
		cursor,
		"SwingEntry_" .. tostring(math.floor(cursor.CourseLength)),
		entryCenter,
		deckW,
		entryLen
	)
	spawnSpeedPad(cursor, entryCenter, deckW)

	local chasmStartZ = startPos.Z + entryLen
	local barSpecs = {
		{ Z = 20, Y = 13.5 },
		{ Z = 52, Y = 19.5 },
	}
	local barWidth = 28
	for bIdx, bs in barSpecs do
		local barPos = Vector3.new(startPos.X, startPos.Y + bs.Y, chasmStartZ + bs.Z)

		-- Glowing golden-amber overhead Swing Bar (horizontal cylinder along X!)
		local bar = createPart({
			Name = string.format("SwingBar_%d_%d", math.floor(cursor.CourseLength), bIdx),
			Size = Vector3.new(barWidth, 1.35, 1.35),
			CFrame = CFrame.new(barPos),
			Color = Color3.fromRGB(255, 198, 52),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Shape = Enum.PartType.Cylinder,
			Parent = cursor.CourseFolder,
		})
		bar.CastShadow = false
		bar:SetAttribute("LaunchDir", Vector3.new(0, 0, 1))
		CollectionService:AddTag(bar, "ParkourSwingBar")

		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 204, 72)
		light.Brightness = 1.6
		light.Range = 28
		light.Shadows = false
		light.Parent = bar

		-- Wide architectural support towers flanking outside the flight path
		for _, side in { -1, 1 } do
			local pylonX = startPos.X + side * (barWidth * 0.5 + 1.8)
			local pylonH = (barPos.Y - cursor.BottomY) + 4
			createPart({
				Name = "SwingPylon",
				Size = Vector3.new(3.4, pylonH, 3.8),
				CFrame = CFrame.new(pylonX, cursor.BottomY + pylonH * 0.5, barPos.Z),
				Color = pal.ArchColor,
				Material = pal.ArchMaterial,
				CanCollide = false,
				CanQuery = false,
				Parent = cursor.PropsFolder,
			})
			createPart({
				Name = "SwingEndCap",
				Size = Vector3.new(1.8, 2.4, 2.4),
				CFrame = CFrame.new(startPos.X + side * (barWidth * 0.5), barPos.Y, barPos.Z),
				Color = Color3.fromRGB(48, 54, 68),
				Material = Enum.Material.Metal,
				CanCollide = false,
				CanQuery = false,
				Parent = cursor.PropsFolder,
			})
		end

		if bIdx == 1 then
			addSign(
				bar,
				"SWING BAR LAUNCH!",
				"Jump into glowing gold bars to catapult across the sky!",
				Color3.fromRGB(255, 212, 68),
				Vector3.new(0, 6.2, 0)
			)
		end

		-- Golden Kapustochka right along the bar launch apex!
		spawnKapustochka(cursor, barPos + Vector3.new(0, 4.5, 14), true)
	end

	-- Generous elevated landing plateau catching Swing Bar 2's parabolic flight cleanly
	local landStartZ = chasmStartZ + chasmLen
	local landCenter = Vector3.new(startPos.X, exitY, landStartZ + landLen * 0.5)
	buildGroundedSlab(
		cursor,
		"SwingLanding_" .. tostring(math.floor(cursor.CourseLength)),
		landCenter,
		deckW + 8,
		landLen
	)
	if spec.HasItemBox then
		spawnItemBox(cursor, landCenter + Vector3.new(0, 3.2, 4))
	end
	if spec.SpeedPad then
		spawnSpeedPad(cursor, landCenter + Vector3.new(0, 0, 12), deckW)
	end

	recordAnchor(cursor, landCenter)
	cursor.Pos = Vector3.new(startPos.X, exitY, landStartZ + landLen)
	cursor.CourseLength += entryLen + chasmLen + landLen
end

-- 3) SlalomPlateau: Massive 54 x 76 open biome meadow/dune with scattered slalom obstacles ON it!
local function buildSlalomPlateau(cursor: CourseCursor, spec: SegmentSpec)
	local width = spec.Width or 54
	local length = spec.Length or 74
	local gapMult = spec.GapMultiplier or 1.0
	local deltaY = spec.DeltaY or 0
	local startPos = cursor.Pos

	if spec.BouncePad then
		spawnBouncePad(cursor, Vector3.new(startPos.X, startPos.Y, startPos.Z - 5.5), 98)
	end

	local safeGap = BiomeConfig.ComputeSafeGap(cursor.Biome, gapMult)
	if deltaY > 2 and not spec.BouncePad then
		safeGap = math.max(12, safeGap - deltaY * 0.75)
	end

	local landEdge = Vector3.new(startPos.X, startPos.Y + deltaY, startPos.Z + safeGap)
	local center = Vector3.new(landEdge.X, landEdge.Y, landEdge.Z + length * 0.5)

	buildGroundedSlab(
		cursor,
		"SlalomPlateau_" .. tostring(math.floor(cursor.CourseLength)),
		center,
		width,
		length
	)

	-- Parabolic Kapustochka or Coin arc across the entry jump!
	if spec.HasKapustochkaArc then
		spawnKapustochkaArc(
			cursor,
			startPos,
			landEdge,
			math.max(5.0, cursor.Biome.JumpHeight * 0.65),
			3,
			spec.IsGoldenArc == true
		)
	else
		for i = 1, 3 do
			local t = i / 4
			local p = startPos:Lerp(landEdge, t)
			local arc = 4 * t * (1 - t) * (cursor.Biome.JumpHeight * 0.55)
			spawnCoin(cursor, p + Vector3.new(0, arc + 2.8, 0), 15 * cursor.Biome.Order)
		end
	end

	-- Scatter 5 readable biome slalom obstacles across the wide meadow (trees, cacti, factory crates, void pillars)
	local slalomOffsets = {
		Vector3.new(-width * 0.28, 0, -length * 0.28),
		Vector3.new(width * 0.26, 0, -length * 0.14),
		Vector3.new(-width * 0.14, 0, length * 0.04),
		Vector3.new(width * 0.28, 0, length * 0.18),
		Vector3.new(-width * 0.26, 0, length * 0.30),
	}
	for idx, off in slalomOffsets do
		spawnSlalomObstacle(cursor, center + off, idx + math.floor(cursor.CourseLength))
	end

	if spec.SpeedPad then
		spawnSpeedPad(cursor, center + Vector3.new(0, 0, -length * 0.24), width)
	end
	if spec.HasItemBox then
		spawnItemBox(cursor, center + Vector3.new(0, 3.2, 0))
	end

	-- Line of guiding coins weaving cleanly through the slalom center
	for i = 0, 3 do
		local zOff = -length * 0.22 + i * (length * 0.16)
		local xWave = if (i % 2) == 0 then 6 else -6
		spawnCoin(cursor, center + Vector3.new(xWave, 3.0, zOff), 15 * cursor.Biome.Order)
	end

	recordAnchor(cursor, center)
	cursor.Pos = Vector3.new(landEdge.X, landEdge.Y, landEdge.Z + length)
	cursor.CourseLength += safeGap + length
end

-- 4) WideSwitchback: Flush massive corner plaza turning smoothly left/right (ZERO sawtooth curve notches!)
local function buildWideSwitchback(cursor: CourseCursor, spec: SegmentSpec)
	local startPos = cursor.Pos
	local shiftX = spec.ShiftX or 58
	local plazaSize = spec.Width or 48
	local sideSign = if shiftX >= 0 then 1 else -1
	local absShift = math.abs(shiftX)

	-- Entry wide corner plaza flush with cursor exit
	local entryCenter = Vector3.new(startPos.X, startPos.Y, startPos.Z + plazaSize * 0.5)
	buildGroundedSlab(
		cursor,
		"SwitchbackEntry_" .. tostring(math.floor(cursor.CourseLength)),
		entryCenter,
		plazaSize,
		plazaSize
	)

	-- Wide lateral speed highway spanning cleanly across to the shifted lane (0.004 stud offset = zero Z-fighting!)
	local spanW = math.max(12, absShift - plazaSize)
	if spanW > 2 then
		local bridgeCenterX = startPos.X + sideSign * (plazaSize * 0.5 + spanW * 0.5)
		buildGroundedSlab(
			cursor,
			"SwitchbackSpan_" .. tostring(math.floor(cursor.CourseLength)),
			Vector3.new(bridgeCenterX, startPos.Y - 0.004, entryCenter.Z),
			spanW + 0.4,
			plazaSize - 8
		)
	end

	-- Exit wide corner plaza at the new X lane
	local exitX = startPos.X + shiftX
	local exitCenter = Vector3.new(exitX, startPos.Y, entryCenter.Z + plazaSize * 0.35)
	buildGroundedSlab(
		cursor,
		"SwitchbackExit_" .. tostring(math.floor(cursor.CourseLength)),
		exitCenter,
		plazaSize,
		plazaSize * 1.1
	)

	-- Guiding curve of golden coins & optional Kapustochka leading the player's eye through the turn!
	for i = 0, 4 do
		local t = i / 4
		local cx = startPos.X + shiftX * t
		local cz = entryCenter.Z + (t * plazaSize * 0.25)
		spawnCoin(cursor, Vector3.new(cx, startPos.Y + 3.0, cz), 20 * cursor.Biome.Order)
	end
	if spec.HasKapustochkaArc then
		spawnKapustochka(
			cursor,
			Vector3.new(startPos.X + shiftX * 0.5, startPos.Y + 3.4, entryCenter.Z),
			spec.IsGoldenArc == true
		)
	end
	if spec.HasItemBox then
		spawnItemBox(cursor, Vector3.new(exitX, startPos.Y + 3.2, exitCenter.Z))
	end
	if spec.SpeedPad then
		spawnSpeedPad(cursor, Vector3.new(exitX, startPos.Y, exitCenter.Z + 8), plazaSize)
	end

	-- Place a landmark obstacle on the outside corner to frame the turn
	spawnSlalomObstacle(
		cursor,
		Vector3.new(
			startPos.X - sideSign * (plazaSize * 0.32),
			startPos.Y,
			entryCenter.Z + plazaSize * 0.3
		),
		math.floor(cursor.CourseLength)
	)

	recordAnchor(cursor, Vector3.new(startPos.X + shiftX * 0.5, startPos.Y, entryCenter.Z))
	cursor.Pos = Vector3.new(exitX, startPos.Y, exitCenter.Z + plazaSize * 0.55)
	cursor.CourseLength += plazaSize + absShift
end

-- 5) TriplePeninsula (Inspired directly by Speed Run 4 sb_4 tile 1!):
-- 3 huge parallel grounded terrain fingers separated by glowing water/acid/void channels!
local function buildTriplePeninsula(cursor: CourseCursor, spec: SegmentSpec)
	local startPos = cursor.Pos
	local length = spec.Length or 84
	local laneW = 16
	local channelGap = 10
	local laneSpacing = laneW + channelGap
	local safeGap = BiomeConfig.ComputeSafeGap(cursor.Biome, 0.9)

	local laneStartZ = startPos.Z + safeGap
	local laneMidZ = laneStartZ + length * 0.5

	for laneIdx = -1, 1 do
		local laneX = startPos.X + laneIdx * laneSpacing
		buildGroundedSlab(
			cursor,
			string.format("Peninsula_%d_%d", math.floor(cursor.CourseLength), laneIdx + 2),
			Vector3.new(laneX, startPos.Y, laneMidZ),
			laneW,
			length
		)

		if laneIdx == -1 then
			-- Left lane: clean coin highway
			for i = 0, 4 do
				spawnCoin(
					cursor,
					Vector3.new(laneX, startPos.Y + 3.0, laneStartZ + 12 + i * 15),
					20 * cursor.Biome.Order
				)
			end
		elseif laneIdx == 0 then
			-- Center lane: turbo SpeedPad expressway + ItemBox
			spawnSpeedPad(cursor, Vector3.new(laneX, startPos.Y, laneStartZ + 18), laneW)
			spawnItemBox(cursor, Vector3.new(laneX, startPos.Y + 3.2, laneMidZ + 10))
		else
			-- Right lane: Golden Kapustochka & slalom tree/cactus
			spawnKapustochka(cursor, Vector3.new(laneX, startPos.Y + 3.2, laneMidZ), true)
			spawnSlalomObstacle(
				cursor,
				Vector3.new(laneX, startPos.Y, laneStartZ + 20),
				math.floor(cursor.CourseLength) + 7
			)
		end
	end

	-- Massive 68-stud wide reunion plaza catching all 3 peninsulas!
	local landGap = BiomeConfig.ComputeSafeGap(cursor.Biome, 1.0)
	local reunionLen = 34
	local reunionEdgeZ = laneStartZ + length + landGap
	local reunionCenter = Vector3.new(startPos.X, startPos.Y, reunionEdgeZ + reunionLen * 0.5)
	buildGroundedSlab(
		cursor,
		"PeninsulaReunion_" .. tostring(math.floor(cursor.CourseLength)),
		reunionCenter,
		68,
		reunionLen
	)

	recordAnchor(cursor, Vector3.new(startPos.X, startPos.Y, laneMidZ))
	cursor.Pos = Vector3.new(startPos.X, startPos.Y, reunionEdgeZ + reunionLen)
	cursor.CourseLength += safeGap + length + landGap + reunionLen
end

-- 6) WideToNarrowGauntlet (Inspired directly by Poison Factory sb_2 tile 3–5 & Black Void sb_4 tile 2–4!)
-- Dramatic wide slab -> sleek high-tension narrow speed beam over hazard -> wide landing meadow!
local function buildWideToNarrowGauntlet(cursor: CourseCursor, spec: SegmentSpec)
	local pal = cursor.Biome.Palette
	local startPos = cursor.Pos
	local beamLen = spec.Length or 66
	local beamW = 11.5
	local gap = BiomeConfig.ComputeSafeGap(cursor.Biome, 0.95)

	local beamStartZ = startPos.Z + gap
	local beamCenterZ = beamStartZ + beamLen * 0.5

	local beam = createPart({
		Name = "TensionBeam_" .. tostring(math.floor(cursor.CourseLength)),
		Size = Vector3.new(beamW, 2.8, beamLen),
		CFrame = CFrame.new(startPos.X, startPos.Y - 1.4, beamCenterZ),
		Color = pal.BeamColor,
		Material = pal.BeamMaterial,
		Parent = cursor.CourseFolder,
	})
	addOutlineIfVoid(beam, cursor.Biome, Color3.fromRGB(0, 240, 255))

	-- Grounded deep piers under the beam (except in Black Void where sleek floating slabs shine!)
	if not pal.UseOutlineSelectionBox then
		local pierTopY = startPos.Y - 2.8
		local pierH = math.max(8, pierTopY - cursor.BottomY)
		for _, frac in { 0.18, 0.82 } do
			createPart({
				Name = "TensionBeamPier",
				Size = Vector3.new(beamW * 0.75, pierH, 7.5),
				CFrame = CFrame.new(
					startPos.X,
					pierTopY - pierH * 0.5,
					beamStartZ + beamLen * frac
				),
				Color = pal.CliffColor,
				Material = pal.CliffMaterial,
				Parent = cursor.CourseFolder,
			})
		end
	end

	-- Parabolic Kapustochka arc onto the beam + crisp SpeedPad along the middle
	if spec.HasKapustochkaArc then
		spawnKapustochkaArc(
			cursor,
			startPos,
			Vector3.new(startPos.X, startPos.Y, beamStartZ),
			5.0,
			2,
			spec.IsGoldenArc == true
		)
	end
	if spec.SpeedPad then
		spawnSpeedPad(cursor, Vector3.new(startPos.X, startPos.Y, beamCenterZ), beamW + 2)
	end

	-- Wide 52-stud landing meadow opening back up dramatically!
	local exitGap = BiomeConfig.ComputeSafeGap(cursor.Biome, if spec.SpeedPad then 1.25 else 1.0)
	local landLen = 38
	local landEdgeZ = beamStartZ + beamLen + exitGap
	local landCenter = Vector3.new(startPos.X, startPos.Y, landEdgeZ + landLen * 0.5)
	buildGroundedSlab(
		cursor,
		"GauntletLanding_" .. tostring(math.floor(cursor.CourseLength)),
		landCenter,
		52,
		landLen
	)

	if spec.HasItemBox then
		spawnItemBox(cursor, landCenter + Vector3.new(0, 3.2, 0))
	end

	recordAnchor(cursor, Vector3.new(startPos.X, startPos.Y, beamCenterZ))
	cursor.Pos = Vector3.new(startPos.X, startPos.Y, landEdgeZ + landLen)
	cursor.CourseLength += gap + beamLen + exitGap + landLen
end

-- 7) SteppedTerraceCascade: 3 massive wide stair-stepped terrain islands (ascending or descending!)
local function buildSteppedTerraceCascade(cursor: CourseCursor, spec: SegmentSpec)
	local steps = spec.Steps or 3
	local stepDeltaY = spec.DeltaY or 7
	local width = spec.Width or 46
	local islandLen = 34

	for s = 1, steps do
		local startPos = cursor.Pos
		local useBounce = stepDeltaY > 9
		if useBounce then
			spawnBouncePad(cursor, Vector3.new(startPos.X, startPos.Y, startPos.Z - 5.5), 98)
		end

		local safeGap =
			BiomeConfig.ComputeSafeGap(cursor.Biome, if stepDeltaY < 0 then 1.25 else 0.95)
		if stepDeltaY > 2 and not useBounce then
			safeGap = math.max(12, safeGap - stepDeltaY * 0.7)
		end

		local xShift = if (s % 2) == 1 then 10 else -10
		local landEdge =
			Vector3.new(startPos.X + xShift, startPos.Y + stepDeltaY, startPos.Z + safeGap)
		local center = Vector3.new(landEdge.X, landEdge.Y, landEdge.Z + islandLen * 0.5)

		buildGroundedSlab(
			cursor,
			string.format("Terrace_%d_%d", math.floor(cursor.CourseLength), s),
			center,
			width,
			islandLen
		)

		if spec.HasKapustochkaArc and s == 2 then
			spawnKapustochkaArc(cursor, startPos, landEdge, 5.5, 3, spec.IsGoldenArc == true)
		else
			for i = 1, 3 do
				local t = i / 4
				local p = startPos:Lerp(landEdge, t)
				local arc = 4 * t * (1 - t) * 5.0
				spawnCoin(cursor, p + Vector3.new(0, arc + 2.8, 0), 15 * cursor.Biome.Order)
			end
		end

		recordAnchor(cursor, center)
		cursor.Pos = Vector3.new(landEdge.X, landEdge.Y, landEdge.Z + islandLen)
		cursor.CourseLength += safeGap + islandLen
	end
end

-- 8) MovingBridge: Wide synchronized MovingPlatforms over open water/acid/void
local function buildMovingBridge(cursor: CourseCursor, spec: SegmentSpec)
	local startPos = cursor.Pos
	local gap = math.min(15, BiomeConfig.ComputeSafeGap(cursor.Biome, 0.9))
	local platW = 20
	local platL = 18

	for i = 1, 2 do
		cursor.MovingCount += 1
		local centerZ = startPos.Z + gap * i + platL * (i - 0.5)
		local moving = createPart({
			Name = string.format("MovingPlatform_%02d", cursor.MovingCount),
			Size = Vector3.new(platW, 2.4, platL),
			CFrame = CFrame.new(startPos.X, startPos.Y - 1.2, centerZ),
			Color = if cursor.Biome.Palette.UseOutlineSelectionBox
				then Color3.fromRGB(16, 18, 28)
				else cursor.Biome.Palette.AccentColor,
			Material = if cursor.Biome.Palette.UseOutlineSelectionBox
				then Enum.Material.SmoothPlastic
				else Enum.Material.Metal,
			Parent = cursor.CourseFolder,
		})
		addOutlineIfVoid(moving, cursor.Biome, Color3.fromRGB(0, 240, 255))
		moving:SetAttribute("MoveOffset", Vector3.new(16, 0, 0))
		moving:SetAttribute("Speed", 1.45 + cursor.Biome.Order * 0.1)
		moving:SetAttribute("PhaseOffset", if i == 1 then 0 else math.pi)
		CollectionService:AddTag(moving, Registry.CollectionTags.MovingPlatform)
	end

	local totalSpan = gap * 3 + platL * 2
	local landLen = 36
	local landCenter = Vector3.new(startPos.X, startPos.Y, startPos.Z + totalSpan + landLen * 0.5)
	buildGroundedSlab(
		cursor,
		"MovingBridgeLanding_" .. tostring(math.floor(cursor.CourseLength)),
		landCenter,
		50,
		landLen
	)

	if spec.HasKapustochkaArc then
		spawnKapustochka(cursor, landCenter + Vector3.new(0, 3.2, 0), spec.IsGoldenArc == true)
	end

	recordAnchor(cursor, landCenter)
	cursor.Pos = Vector3.new(startPos.X, startPos.Y, startPos.Z + totalSpan + landLen)
	cursor.CourseLength += totalSpan + landLen
end

-- 9) FinishPlateau: Massive 58 x 46 plateau + Classic Speed Run 4 Finish Archway Portal
local function buildFinishPlateau(cursor: CourseCursor)
	local startPos = cursor.Pos
	local pal = cursor.Biome.Palette
	local width = 58
	local length = 46
	local center = Vector3.new(startPos.X, startPos.Y, startPos.Z + length * 0.5)

	buildGroundedSlab(cursor, "FinishPlateauDeck", center, width, length)

	-- Classic Speed Run 4 Stone/Themed Finish Archway Portal (unmistakable landmark!)
	local archZ = startPos.Z + length - 12
	local archPos = Vector3.new(startPos.X, startPos.Y, archZ)

	local archL = createPart({
		Name = "FinishArch_Left",
		Size = Vector3.new(5.0, 24, 5.4),
		CFrame = CFrame.new(archPos + Vector3.new(-13, 12, 0)),
		Color = pal.ArchColor,
		Material = pal.ArchMaterial,
		Parent = cursor.CourseFolder,
	})
	local archR = createPart({
		Name = "FinishArch_Right",
		Size = Vector3.new(5.0, 24, 5.4),
		CFrame = CFrame.new(archPos + Vector3.new(13, 12, 0)),
		Color = pal.ArchColor,
		Material = pal.ArchMaterial,
		Parent = cursor.CourseFolder,
	})
	local archTop = createPart({
		Name = "FinishArch_Top",
		Size = Vector3.new(31.5, 4.6, 6.0),
		CFrame = CFrame.new(archPos + Vector3.new(0, 25.8, 0)),
		Color = pal.ArchColor,
		Material = pal.ArchMaterial,
		Parent = cursor.CourseFolder,
	})
	addOutlineIfVoid(archL, cursor.Biome, Color3.fromRGB(255, 255, 255))
	addOutlineIfVoid(archR, cursor.Biome, Color3.fromRGB(255, 255, 255))
	addOutlineIfVoid(archTop, cursor.Biome, Color3.fromRGB(0, 240, 255))

	-- Stepped stone plinths & warm glowing lantern sconces on the Finish Archway
	if not pal.UseOutlineSelectionBox then
		for _, side in { -1, 1 } do
			createPart({
				Name = "FinishArch_Plinth",
				Size = Vector3.new(7.4, 3.2, 7.6),
				CFrame = CFrame.new(archPos + Vector3.new(side * 13, 1.6, 0)),
				Color = pal.ArchColor:Lerp(Color3.fromRGB(48, 52, 62), 0.2),
				Material = Enum.Material.Cobblestone,
				CanCollide = false,
				CanQuery = false,
				Parent = cursor.PropsFolder,
			})
			local finishLantern = createPart({
				Name = "FinishArch_Lantern",
				Size = Vector3.new(2.0, 2.6, 2.0),
				CFrame = CFrame.new(archPos + Vector3.new(side * 10.2, 16.5, -2.2)),
				Color = Color3.fromRGB(255, 212, 118),
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				Parent = cursor.PropsFolder,
			})
			finishLantern.CastShadow = false
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(255, 208, 120)
			pl.Brightness = 2.0
			pl.Range = 42
			pl.Shadows = false
			pl.Parent = finishLantern
		end
	end

	local finishPortal = createPart({
		Name = "BossTrigger",
		Size = Vector3.new(21, 21, 4.5),
		CFrame = CFrame.new(archPos + Vector3.new(0, 10.5, 0)),
		Color = pal.AccentColor,
		Material = Enum.Material.Neon,
		Transparency = 0.34,
		CanCollide = false,
		Parent = cursor.WorldFolder,
	})
	finishPortal.CastShadow = false
	finishPortal:SetAttribute("WorldId", cursor.Biome.WorldId)
	finishPortal:SetAttribute("BiomeId", cursor.Biome.Id)
	finishPortal:SetAttribute("BossId", cursor.Biome.BossId)
	CollectionService:AddTag(finishPortal, TAG_FINISH_PORTAL)
	CollectionService:AddTag(finishPortal, Registry.CollectionTags.BossTrigger)

	addSign(
		finishPortal,
		"FINISH ARCHWAY",
		string.format("Clear %s & enter Boss Showdown!", cursor.Biome.DisplayName),
		pal.AccentColor,
		Vector3.new(0, 16.5, 0)
	)

	recordAnchor(cursor, center)
	cursor.Pos = Vector3.new(startPos.X, startPos.Y, startPos.Z + length)
	cursor.CourseLength += length

	cursor.WorldFolder:SetAttribute("BossTrackOrigin", cursor.Pos)
	cursor.WorldFolder:SetAttribute("CourseLengthStuds", math.floor(cursor.CourseLength))
end

-- =============================================================================
-- ENCLOSED MONUMENTAL BIOME VALLEY / CANYON / FACTORY / VOID FRAMING
-- Straight from ROBLOX Speed Run 4 All Levels 0-45 (CENgZw-JQzM)!
-- =============================================================================
local function buildBiomeValleyEnclosure(cursor: CourseCursor)
	local biome = cursor.Biome
	local pal = biome.Palette
	local props = cursor.PropsFolder

	local minX = cursor.MinX
	local maxX = cursor.MaxX
	local minZ = cursor.MinZ
	local maxZ = cursor.MaxZ
	local spanZ = math.max(400, maxZ - minZ)
	local wallSegments = 12
	local segZ = spanZ / wallSegments

	for i = 0, wallSegments - 1 do
		local zMid = minZ + (i + 0.5) * segZ
		local leftWallX = minX - 46 - (i % 3) * 16
		local rightWallX = maxX + 46 + ((i + 1) % 3) * 16

		if biome.Id == "GrassyKapustochkaHills" then
			-- Towering terraced emerald hills & distant alpine mountains enclosing the green valley!
			for _, side in { -1, 1 } do
				local xPos = if side < 0 then leftWallX else rightWallX
				local h = 48 + ((i * 13 + (if side > 0 then 7 else 0)) % 36)
				local w = 52 + (i % 2) * 18
				createPart({
					Name = "ValleyCliff_" .. tostring(i),
					Size = Vector3.new(w, h, segZ + 6),
					CFrame = CFrame.new(xPos, cursor.BottomY + h * 0.5, zMid),
					Color = pal.CliffColor,
					Material = pal.CliffMaterial,
					CanCollide = false,
					CanQuery = false,
					Parent = props,
				})
				createPart({
					Name = "ValleyGrassTop_" .. tostring(i),
					Size = Vector3.new(w + 1.5, 3.0, segZ + 7),
					CFrame = CFrame.new(xPos, cursor.BottomY + h + 1.5, zMid),
					Color = pal.TopColor,
					Material = pal.TopMaterial,
					CanCollide = false,
					CanQuery = false,
					Parent = props,
				})
				-- Stylized trees perched high along the valley cliff ridges + distant alpine spires
				if (i % 2) == 0 then
					local treeTop = Vector3.new(xPos - side * 12, cursor.BottomY + h + 3.0, zMid)
					spawnSlalomObstacle(cursor, treeTop, 900 + i * 2 + (if side > 0 then 1 else 0))
				end
				if (i % 3) == 1 then
					local peakH = 115 + (i % 3) * 28
					local peakX = xPos + side * 66
					createWedge({
						Name = "AlpineSpire_" .. tostring(i),
						Size = Vector3.new(46, peakH, 58),
						CFrame = CFrame.new(peakX, cursor.BottomY + peakH * 0.5, zMid)
							* CFrame.Angles(0, if side > 0 then math.rad(90) else math.rad(-90), 0),
						Color = Color3.fromRGB(98, 114, 148),
						Material = Enum.Material.Slate,
						Parent = props,
					})
				end
			end
		elseif biome.Id == "SlavicDesertCanyon" then
			-- Massive towering warm sandstone canyon walls & distant golden pyramids!
			for _, side in { -1, 1 } do
				local xPos = if side < 0 then leftWallX else rightWallX
				local h = 58 + ((i * 17 + (if side > 0 then 9 else 0)) % 42)
				local w = 54
				createPart({
					Name = "DesertCanyonWall_" .. tostring(i),
					Size = Vector3.new(w, h, segZ + 6),
					CFrame = CFrame.new(xPos, cursor.BottomY + h * 0.5, zMid),
					Color = pal.CliffColor,
					Material = pal.CliffMaterial,
					CanCollide = false,
					CanQuery = false,
					Parent = props,
				})
				createPart({
					Name = "DesertCanyonCap_" .. tostring(i),
					Size = Vector3.new(w + 1.6, 3.0, segZ + 7),
					CFrame = CFrame.new(xPos, cursor.BottomY + h + 1.5, zMid),
					Color = pal.TopColor,
					Material = pal.TopMaterial,
					CanCollide = false,
					CanQuery = false,
					Parent = props,
				})
			end
			-- Stepped Golden Sandstone Pyramids rising behind the canyon walls
			if (i % 4) == 1 then
				local pyrSide = if (i % 8) == 1 then -1 else 1
				local px = (if pyrSide < 0 then leftWallX - 75 else rightWallX + 75)
				for tier = 1, 4 do
					local tw = 96 - (tier - 1) * 22
					createPart({
						Name = "DesertPyramidTier",
						Size = Vector3.new(tw, 20, tw),
						CFrame = CFrame.new(px, cursor.HazardY + (tier - 1) * 20 + 6, zMid),
						Color = Color3.fromRGB(224 - tier * 8, 178 - tier * 8, 108 - tier * 6),
						Material = Enum.Material.Sandstone,
						CanCollide = false,
						CanQuery = false,
						Parent = props,
					})
				end
			end
		elseif biome.Id == "CabbageAcidFactory" then
			-- Colossal enclosed industrial grey concrete factory hall + tall glowing acid waterfalls!
			local wallH = 125
			for _, side in { -1, 1 } do
				local xPos = if side < 0 then minX - 42 else maxX + 42
				createPart({
					Name = "FactoryHallWall_" .. tostring(i),
					Size = Vector3.new(26, wallH, segZ + 4),
					CFrame = CFrame.new(xPos, cursor.BottomY + wallH * 0.5, zMid),
					Color = Color3.fromRGB(168, 174, 180),
					Material = Enum.Material.Concrete,
					CanCollide = false,
					CanQuery = false,
					Parent = props,
				})
				-- Tall vertical glowing green Acid Waterfalls pouring down into the glowing Acid sea!
				if (i % 2) == 0 then
					local fallX = xPos - side * 18
					local fallH = 95
					local acidFall = createPart({
						Name = "AcidWaterfall_" .. tostring(i),
						Size = Vector3.new(4.2, fallH, 4.2),
						CFrame = CFrame.new(fallX, cursor.HazardY + fallH * 0.5, zMid),
						Color = Color3.fromRGB(92, 255, 62),
						Material = Enum.Material.Neon,
						Transparency = 0.14,
						CanCollide = false,
						CanQuery = false,
						Parent = props,
					})
					acidFall.CastShadow = false
				end
			end
			-- Massive overhead steel factory roof girders spanning the entire hall
			if (i % 2) == 0 then
				local spanX = (maxX - minX) + 95
				createPart({
					Name = "FactoryRoofGirder_" .. tostring(i),
					Size = Vector3.new(spanX, 5.5, 6.5),
					CFrame = CFrame.new((minX + maxX) * 0.5, cursor.BottomY + wallH - 12, zMid),
					Color = Color3.fromRGB(76, 82, 90),
					Material = Enum.Material.Metal,
					CanCollide = false,
					CanQuery = false,
					Parent = props,
				})
			end
		elseif biome.Id == "PatrikDarkVoid" then
			-- Towering pitch-black wireframe city monoliths & glowing white diamond crystals!
			for _, side in { -1, 1 } do
				local xPos = if side < 0 then leftWallX - 8 else rightWallX + 8
				local monoH = 75 + ((i * 23 + (if side > 0 then 11 else 0)) % 65)
				local mono = createPart({
					Name = "VoidSkyscraper_" .. tostring(i),
					Size = Vector3.new(28, monoH, 28),
					CFrame = CFrame.new(xPos, cursor.HazardY + monoH * 0.45, zMid),
					Color = Color3.fromRGB(6, 7, 12),
					Material = Enum.Material.SmoothPlastic,
					CanCollide = false,
					CanQuery = false,
					Parent = props,
				})
				addOutlineIfVoid(
					mono,
					biome,
					if (i % 3) == 0
						then Color3.fromRGB(0, 240, 255)
						else Color3.fromRGB(255, 255, 255)
				)
				-- Iconic Speed Run 4 Level 14 glowing white tilted diamond crystal hovering in the void!
				if (i % 2) == 1 then
					local diamond = createPart({
						Name = "VoidDiamond_" .. tostring(i),
						Size = Vector3.new(12, 12, 12),
						CFrame = CFrame.new(
							xPos - side * 26,
							cursor.HazardY + 42 + (i % 3) * 10,
							zMid
						) * CFrame.Angles(math.rad(45), math.rad(45), 0),
						Color = Color3.fromRGB(255, 255, 255),
						Material = Enum.Material.Neon,
						CanCollide = false,
						CanQuery = false,
						Parent = props,
					})
					diamond.CastShadow = false
				end
			end
		end
	end
end

-- =============================================================================
-- BIOME-THEMED OPEN-SKY LONG BOSS TRACK (Worlds 2–4; 3x longer 960-stud runway, ZERO pillars/roof!)
-- =============================================================================
local function buildBiomeBossTrack(cursor: CourseCursor)
	if cursor.Biome.WorldId == "World1" then
		return
	end

	local bossFolder = Instance.new("Folder")
	bossFolder.Name = "BossTrack"
	bossFolder.Parent = cursor.WorldFolder

	local O = cursor.Pos
	local pal = cursor.Biome.Palette
	local width = 64
	local totalLen = 960

	local runway = createPart({
		Name = "BossRunwayFloor",
		Size = Vector3.new(width, CRUST_THICKNESS, totalLen),
		CFrame = CFrame.new(O + Vector3.new(0, -CRUST_THICKNESS * 0.5, totalLen * 0.5)),
		Color = pal.TopColor,
		Material = pal.TopMaterial,
		Parent = bossFolder,
	})
	runway:SetAttribute("TrackWidth", width)
	runway:SetAttribute("KapustochkaRainZone", true)
	addOutlineIfVoid(runway, cursor.Biome)

	if not pal.UseOutlineSelectionBox then
		local cliffH = math.max(10, O.Y - CRUST_THICKNESS - cursor.BottomY)
		createPart({
			Name = "BossRunwayCliff",
			Size = Vector3.new(width - 0.2, cliffH, totalLen - 0.2),
			CFrame = CFrame.new(
				O + Vector3.new(0, -CRUST_THICKNESS - cliffH * 0.5, totalLen * 0.5)
			),
			Color = pal.CliffColor,
			Material = pal.CliffMaterial,
			Parent = bossFolder,
		})
	end

	-- Low open-sky runway edge beacons every 60 studs (ZERO tall pillars or overhead ceiling beams!)
	local halfW = width * 0.5 + 1.4
	for zOff = 12, 900, 60 do
		for _, side in { -1, 1 } do
			local bollard = createPart({
				Name = string.format("BossBollard_%d_%s", zOff, if side < 0 then "L" else "R"),
				Size = Vector3.new(2.2, 2.6, 2.2),
				CFrame = CFrame.new(O + Vector3.new(side * halfW, 1.3, zOff)),
				Color = pal.ArchColor,
				Material = pal.ArchMaterial,
				Parent = bossFolder,
			})
			addOutlineIfVoid(bollard, cursor.Biome)

			local beacon = createPart({
				Name = string.format("BossBeacon_%d_%s", zOff, if side < 0 then "L" else "R"),
				Size = Vector3.new(1.5, 1.2, 1.5),
				CFrame = CFrame.new(O + Vector3.new(side * halfW, 3.1, zOff)),
				Color = pal.AccentColor,
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = bossFolder,
			})
			beacon.CastShadow = false
			if (zOff % 120) == 12 then
				local pl = Instance.new("PointLight")
				pl.Color = pal.AccentColor
				pl.Brightness = 1.25
				pl.Range = 42
				pl.Shadows = false
				pl.Parent = beacon
			end
		end
	end

	local loopStart = createPart({
		Name = "BossLoopStart",
		Size = Vector3.new(width, 18, 4),
		CFrame = CFrame.new(O + Vector3.new(0, 9, 12)),
		Color = pal.AccentColor,
		Material = Enum.Material.Neon,
		Transparency = 0.88,
		CanCollide = false,
		Parent = bossFolder,
	})
	loopStart:SetAttribute("WorldId", cursor.Biome.WorldId)
	loopStart:SetAttribute("BossId", cursor.Biome.BossId)
	loopStart:SetAttribute("TrackWidth", width)
	CollectionService:AddTag(loopStart, Registry.CollectionTags.BossLoopStart)

	local loopEnd = createPart({
		Name = "BossLoopEnd",
		Size = Vector3.new(width, 18, 4),
		CFrame = CFrame.new(O + Vector3.new(0, 9, 900)),
		Color = pal.AccentColor,
		Material = Enum.Material.Neon,
		Transparency = 0.88,
		CanCollide = false,
		Parent = bossFolder,
	})
	loopEnd:SetAttribute("WorldId", cursor.Biome.WorldId)
	loopEnd:SetAttribute("BossId", cursor.Biome.BossId)
	loopEnd:SetAttribute("TrackWidth", width)
	CollectionService:AddTag(loopEnd, Registry.CollectionTags.BossLoopEnd)

	-- Evenly spaced jump hurdles & SpeedPads along the epic 900-stud open boss straightaway
	for idx, zHurdle in { 96, 260, 440, 620, 790 } do
		createPart({
			Name = string.format("BossHurdle_%02d", idx),
			Size = Vector3.new(width - 12, 2.8, 2.6),
			CFrame = CFrame.new(O + Vector3.new(0, 1.4, zHurdle)),
			Color = pal.BeamColor,
			Material = pal.BeamMaterial,
			Parent = bossFolder,
		})
	end
	for _, zSpeed in { 180, 520, 720 } do
		spawnSpeedPad(cursor, O + Vector3.new(0, 0, zSpeed), width)
	end

	local victoryPortal = createPart({
		Name = "VictoryLobbyPortal",
		Size = Vector3.new(18, 18, 3.8),
		CFrame = CFrame.new(O + Vector3.new(0, 9, 936)),
		Color = Color3.fromRGB(255, 215, 65),
		Material = Enum.Material.Neon,
		Transparency = 0.3,
		CanCollide = false,
		Parent = bossFolder,
	})
	victoryPortal:SetAttribute("TargetWorldId", "Lobby")
	CollectionService:AddTag(victoryPortal, Registry.CollectionTags.WorldPortal)
	addSign(
		victoryPortal,
		"VICTORY! -> LOBBY",
		"Return to Lobby for loot & next biome",
		Color3.fromRGB(255, 220, 75),
		Vector3.new(0, 11.5, 0)
	)

	expandBounds(cursor, O + Vector3.new(0, 0, totalLen), 50, 50)
end

-- Continuous themed Hazard Floor (Water / Acid / Void) spanning under entire stage & walls
local function buildHazardFloor(cursor: CourseCursor)
	local pal = cursor.Biome.Palette
	local margin = 160
	local sizeX = (cursor.MaxX - cursor.MinX) + margin * 2
	local sizeZ = (cursor.MaxZ - cursor.MinZ) + margin * 2
	local centerX = (cursor.MinX + cursor.MaxX) * 0.5
	local centerZ = (cursor.MinZ + cursor.MaxZ) * 0.5

	local hazard = createPart({
		Name = "HazardFloor_" .. cursor.Biome.HazardType,
		Size = Vector3.new(sizeX, 3.5, sizeZ),
		CFrame = CFrame.new(centerX, cursor.HazardY - 1.75, centerZ),
		Color = pal.HazardColor,
		Material = pal.HazardMaterial,
		Transparency = pal.HazardTransparency,
		CanCollide = false,
		Parent = cursor.WorldFolder,
	})
	hazard.CastShadow = false
	hazard:SetAttribute("WorldId", cursor.Biome.WorldId)
	hazard:SetAttribute("HazardType", cursor.Biome.HazardType)
	CollectionService:AddTag(hazard, TAG_HAZARD_FLOOR)
	CollectionService:AddTag(hazard, Registry.CollectionTags.KillBrick)
end

-- =============================================================================
-- 4 EXPANSIVE, LONG & VERTICAL SPEED RUN 4 + SONIC LAUNCH STAGE BLUEPRINTS (~1,750–2,050 STUDS!)
-- =============================================================================
local BLUEPRINTS: { [string]: { SegmentSpec } } = {
	GrassyKapustochkaHills = {
		{
			Kind = "MegaRamp",
			Width = 50,
			Length = 54,
			DeltaY = 18,
			SpeedPad = true,
			HasKapustochkaArc = true,
		},
		{ Kind = "SlideAndVaultGauntlet", Width = 46, Length = 98, HasItemBox = true },
		{
			Kind = "SlalomPlateau",
			Width = 54,
			Length = 82,
			GapMultiplier = 1.18,
			HasItemBox = true,
			HasKapustochkaArc = true,
		},
		{ Kind = "SonicLaunchRamp", Width = 48, DeltaY = 10, SpeedPad = true, HasItemBox = true },
		{ Kind = "WallRunCanyon", Width = 46, DeltaY = 4, HasItemBox = true, IsGoldenArc = true },
		{ Kind = "WideSwitchback", Width = 48, ShiftX = 64, SpeedPad = true, HasItemBox = true },
		{
			Kind = "SteppedTerraceCascade",
			Steps = 4,
			Width = 46,
			DeltaY = 9,
			HasKapustochkaArc = true,
			IsGoldenArc = true,
		},
		{ Kind = "SwingBarChasm", Width = 46, SpeedPad = true, HasItemBox = true },
		{ Kind = "TriplePeninsula", Length = 96 },
		{ Kind = "MegaRamp", Width = 48, Length = 58, DeltaY = -22, SpeedPad = true },
		{ Kind = "MovingBridge", HasKapustochkaArc = true, IsGoldenArc = true },
		{
			Kind = "SonicLaunchRamp",
			Width = 46,
			DeltaY = 12,
			SpeedPad = true,
			IsGoldenArc = true,
		},
		{
			Kind = "WideToNarrowGauntlet",
			Length = 74,
			SpeedPad = true,
			HasKapustochkaArc = true,
			IsGoldenArc = true,
		},
		{
			Kind = "WideSwitchback",
			Width = 48,
			ShiftX = -64,
			HasItemBox = true,
			HasKapustochkaArc = true,
		},
		{ Kind = "WallRunCanyon", Width = 46, DeltaY = 6, IsGoldenArc = true },
		{
			Kind = "SlalomPlateau",
			Width = 52,
			Length = 80,
			DeltaY = -12,
			GapMultiplier = 1.22,
			SpeedPad = true,
			HasItemBox = true,
		},
		{
			Kind = "SonicLaunchRamp",
			Width = 48,
			DeltaY = 6,
			SpeedPad = true,
			IsGoldenArc = true,
		},
		{
			Kind = "MegaRamp",
			Width = 48,
			Length = 52,
			DeltaY = 14,
			SpeedPad = true,
			HasKapustochkaArc = true,
		},
	},
	SlavicDesertCanyon = {
		{
			Kind = "MegaRamp",
			Width = 48,
			Length = 56,
			DeltaY = 20,
			SpeedPad = true,
			HasKapustochkaArc = true,
		},
		{ Kind = "SlideAndVaultGauntlet", Width = 46, Length = 98, HasItemBox = true },
		{
			Kind = "SlalomPlateau",
			Width = 52,
			Length = 84,
			GapMultiplier = 1.25,
			HasItemBox = true,
			HasKapustochkaArc = true,
		},
		{ Kind = "SonicLaunchRamp", Width = 46, DeltaY = 12, SpeedPad = true, HasItemBox = true },
		{ Kind = "WallRunCanyon", Width = 46, DeltaY = 6, HasItemBox = true, IsGoldenArc = true },
		{ Kind = "WideSwitchback", Width = 46, ShiftX = -70, SpeedPad = true, HasItemBox = true },
		{
			Kind = "SteppedTerraceCascade",
			Steps = 4,
			Width = 44,
			DeltaY = -9,
			HasKapustochkaArc = true,
		},
		{ Kind = "SwingBarChasm", Width = 46, SpeedPad = true, HasItemBox = true },
		{ Kind = "MovingBridge", HasKapustochkaArc = true, IsGoldenArc = true },
		{ Kind = "TriplePeninsula", Length = 98 },
		{
			Kind = "SonicLaunchRamp",
			Width = 46,
			DeltaY = 14,
			SpeedPad = true,
			IsGoldenArc = true,
		},
		{
			Kind = "WideToNarrowGauntlet",
			Length = 80,
			SpeedPad = true,
			HasKapustochkaArc = true,
			IsGoldenArc = true,
		},
		{ Kind = "MegaRamp", Width = 46, Length = 56, DeltaY = -20, SpeedPad = true },
		{ Kind = "WideSwitchback", Width = 46, ShiftX = 70, HasItemBox = true },
		{ Kind = "WallRunCanyon", Width = 46, DeltaY = 6, IsGoldenArc = true },
		{ Kind = "MovingBridge", HasKapustochkaArc = true, IsGoldenArc = true },
		{
			Kind = "SonicLaunchRamp",
			Width = 46,
			DeltaY = 8,
			SpeedPad = true,
			HasItemBox = true,
			IsGoldenArc = true,
		},
		{ Kind = "MegaRamp", Width = 46, Length = 54, DeltaY = 16, SpeedPad = true },
	},
	CabbageAcidFactory = {
		{
			Kind = "MegaRamp",
			Width = 44,
			Length = 56,
			DeltaY = 20,
			SpeedPad = true,
			HasKapustochkaArc = true,
		},
		{ Kind = "SlideAndVaultGauntlet", Width = 44, Length = 98, HasItemBox = true },
		{
			Kind = "WideToNarrowGauntlet",
			Length = 80,
			SpeedPad = true,
			HasItemBox = true,
			HasKapustochkaArc = true,
		},
		{ Kind = "SonicLaunchRamp", Width = 44, DeltaY = 12, SpeedPad = true, HasItemBox = true },
		{ Kind = "WallRunCanyon", Width = 44, DeltaY = 6, HasItemBox = true, IsGoldenArc = true },
		{ Kind = "WideSwitchback", Width = 44, ShiftX = 68, HasItemBox = true },
		{
			Kind = "SlalomPlateau",
			Width = 48,
			Length = 84,
			GapMultiplier = 1.32,
			SpeedPad = true,
			HasKapustochkaArc = true,
		},
		{ Kind = "SwingBarChasm", Width = 44, SpeedPad = true, HasItemBox = true },
		{ Kind = "MovingBridge", HasKapustochkaArc = true, IsGoldenArc = true },
		{ Kind = "TriplePeninsula", Length = 100 },
		{ Kind = "MegaRamp", Width = 44, Length = 58, DeltaY = -22, SpeedPad = true },
		{
			Kind = "SonicLaunchRamp",
			Width = 44,
			DeltaY = 14,
			SpeedPad = true,
			IsGoldenArc = true,
		},
		{ Kind = "SlideAndVaultGauntlet", Width = 44, Length = 98 },
		{ Kind = "WideSwitchback", Width = 44, ShiftX = -68, SpeedPad = true, HasItemBox = true },
		{ Kind = "WallRunCanyon", Width = 44, DeltaY = 8, IsGoldenArc = true },
		{
			Kind = "SonicLaunchRamp",
			Width = 44,
			DeltaY = 10,
			SpeedPad = true,
			IsGoldenArc = true,
		},
		{
			Kind = "SteppedTerraceCascade",
			Steps = 4,
			Width = 42,
			DeltaY = 12,
			HasKapustochkaArc = true,
			IsGoldenArc = true,
		},
	},
	PatrikDarkVoid = {
		{
			Kind = "MegaRamp",
			Width = 44,
			Length = 58,
			DeltaY = 22,
			SpeedPad = true,
			HasKapustochkaArc = true,
		},
		{ Kind = "SlideAndVaultGauntlet", Width = 44, Length = 98, HasItemBox = true },
		{ Kind = "SonicLaunchRamp", Width = 44, DeltaY = 14, SpeedPad = true, HasItemBox = true },
		{ Kind = "WallRunCanyon", Width = 44, DeltaY = 6, HasItemBox = true, IsGoldenArc = true },
		{ Kind = "WideSwitchback", Width = 44, ShiftX = -72, SpeedPad = true, HasItemBox = true },
		{
			Kind = "WideToNarrowGauntlet",
			Length = 86,
			SpeedPad = true,
			HasKapustochkaArc = true,
			IsGoldenArc = true,
		},
		{ Kind = "SwingBarChasm", Width = 44, SpeedPad = true, HasItemBox = true },
		{ Kind = "MovingBridge", HasKapustochkaArc = true, IsGoldenArc = true },
		{
			Kind = "SonicLaunchRamp",
			Width = 44,
			DeltaY = 14,
			SpeedPad = true,
			IsGoldenArc = true,
		},
		{ Kind = "TriplePeninsula", Length = 102 },
		{ Kind = "MegaRamp", Width = 44, Length = 58, DeltaY = -24, SpeedPad = true },
		{ Kind = "WallRunCanyon", Width = 44, DeltaY = 8, IsGoldenArc = true },
		{ Kind = "WideSwitchback", Width = 44, ShiftX = 72, SpeedPad = true, HasItemBox = true },
		{ Kind = "SlideAndVaultGauntlet", Width = 44, Length = 98, HasItemBox = true },
		{ Kind = "SwingBarChasm", Width = 46, SpeedPad = true, HasItemBox = true },
		{
			Kind = "SonicLaunchRamp",
			Width = 46,
			DeltaY = 12,
			SpeedPad = true,
			HasItemBox = true,
			IsGoldenArc = true,
		},
		{
			Kind = "MegaRamp",
			Width = 46,
			Length = 56,
			DeltaY = 18,
			SpeedPad = true,
			HasKapustochkaArc = true,
		},
	},
}

local function getOrCreateWorldsFolder(): Folder
	local existing = Workspace:FindFirstChild("Worlds")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "Worlds"
	folder.Parent = Workspace
	return folder
end

local function tryLoadHandcraftedMap(biome: BiomeDef, worldsFolder: Folder): boolean
	local storageWorlds = ServerStorage:FindFirstChild("Worlds")
	if not storageWorlds then
		return false
	end

	local template = storageWorlds:FindFirstChild(biome.WorldId)
		or storageWorlds:FindFirstChild(biome.Id)
	if not template then
		return false
	end

	local cloned = template:Clone()
	cloned.Name = biome.WorldId
	cloned:SetAttribute("BiomeId", biome.Id)
	cloned:SetAttribute("IsHandcrafted", true)
	cloned.Parent = worldsFolder
	return true
end

local function buildBiomeStage(biome: BiomeDef, worldsFolder: Folder)
	if worldsFolder:FindFirstChild(biome.WorldId) then
		return
	end

	if tryLoadHandcraftedMap(biome, worldsFolder) then
		return
	end

	local worldFolder = Instance.new("Folder")
	worldFolder.Name = biome.WorldId
	worldFolder:SetAttribute("BiomeId", biome.Id)
	worldFolder:SetAttribute("DisplayName", biome.DisplayName)
	worldFolder.Parent = worldsFolder

	local courseFolder = Instance.new("Folder")
	courseFolder.Name = "Parkour"
	courseFolder.Parent = worldFolder

	local propsFolder = Instance.new("Folder")
	propsFolder.Name = "BiomeProps"
	propsFolder.Parent = worldFolder

	local collectiblesFolder = Instance.new("Folder")
	collectiblesFolder.Name = "Collectibles"
	collectiblesFolder.Parent = worldFolder

	local origin = biome.Origin
	local hazardY = origin.Y - HAZARD_DROP_BELOW_ORIGIN

	local cursor: CourseCursor = {
		Pos = origin,
		CourseLength = 0,
		HazardY = hazardY,
		BottomY = hazardY - CLIFF_DEPTH_BELOW_HAZARD,
		Biome = biome,
		WorldFolder = worldFolder,
		CourseFolder = courseFolder,
		PropsFolder = propsFolder,
		CollectiblesFolder = collectiblesFolder,
		CoinCount = 0,
		BoxCount = 0,
		KapustochkaCount = 0,
		MovingCount = 0,
		MinX = origin.X - 50,
		MaxX = origin.X + 50,
		MinZ = origin.Z - 50,
		MaxZ = origin.Z + 50,
		PathAnchors = {},
	}

	buildStartPlaza(cursor)

	local blueprint = BLUEPRINTS[biome.Id] or BLUEPRINTS.GrassyKapustochkaHills
	for _, spec in blueprint do
		if spec.Kind == "MegaRamp" then
			buildMegaRamp(cursor, spec)
		elseif spec.Kind == "SlalomPlateau" then
			buildSlalomPlateau(cursor, spec)
		elseif spec.Kind == "WideSwitchback" then
			buildWideSwitchback(cursor, spec)
		elseif spec.Kind == "TriplePeninsula" then
			buildTriplePeninsula(cursor, spec)
		elseif spec.Kind == "WideToNarrowGauntlet" then
			buildWideToNarrowGauntlet(cursor, spec)
		elseif spec.Kind == "SteppedTerraceCascade" then
			buildSteppedTerraceCascade(cursor, spec)
		elseif spec.Kind == "MovingBridge" then
			buildMovingBridge(cursor, spec)
		elseif spec.Kind == "SonicLaunchRamp" then
			buildSonicLaunchRamp(cursor, spec)
		elseif spec.Kind == "WallRunCanyon" then
			buildWallRunCanyon(cursor, spec)
		elseif spec.Kind == "SlideAndVaultGauntlet" then
			buildSlideAndVaultGauntlet(cursor, spec)
		elseif spec.Kind == "SwingBarChasm" then
			buildSwingBarChasm(cursor, spec)
		end
	end

	buildFinishPlateau(cursor)
	buildBiomeBossTrack(cursor)
	buildBiomeValleyEnclosure(cursor)
	buildHazardFloor(cursor)
end

local SpeedRunMapBuilder: Types.ModuleLifecycle = {
	Order = 19,
}

function SpeedRunMapBuilder.Init()
	if initialized or workspace:FindFirstChild("World") then
		return
	end
	initialized = true

	local worldsFolder = getOrCreateWorldsFolder()
	for _, biome in BiomeConfig.List do
		buildBiomeStage(biome, worldsFolder)
	end
end

return table.freeze(SpeedRunMapBuilder)
