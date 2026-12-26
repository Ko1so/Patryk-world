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
	Yaw: number,
	CourseLength: number,
	HazardY: number,
	BottomY: number,
	Biome: BiomeDef,
	WorldFolder: Folder,
	CourseFolder: Folder,
	PropsFolder: Folder,
	CollectiblesFolder: Folder,
	CheckpointCount: number,
	CoinCount: number,
	BoxCount: number,
	KapustochkaCount: number,
	MovingCount: number,
	MinX: number,
	MaxX: number,
	MinZ: number,
	MaxZ: number,
}

type SegmentSpec = {
	Kind: "WideRamp"
		| "MomentumGap"
		| "CurveSection"
		| "SplitBeam"
		| "CheckpointDeck"
		| "MovingBridge",
	Length: number?,
	Width: number?,
	DeltaY: number?,
	GapMultiplier: number?,
	TurnDegrees: number?,
	Steps: number?,
	SpeedPad: boolean?,
	BouncePad: boolean?,
	HasItemBox: boolean?,
	HasKapustochkaArc: boolean?,
	IsGoldenArc: boolean?,
}

local TAG_HAZARD_FLOOR = "StageHazardFloor"
local TAG_FINISH_PORTAL = "StageFinishPortal"
local TAG_KAPUSTOCHKA = "Kapustochka"
local HAZARD_DROP_BELOW_ORIGIN = 26
local CLIFF_DEPTH_BELOW_HAZARD = 8
local CRUST_THICKNESS = 2.0

local initialized = false

local function forwardFromYaw(yaw: number): Vector3
	return Vector3.new(math.sin(yaw), 0, math.cos(yaw))
end

local function rightFromYaw(yaw: number): Vector3
	return Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
end

local function segmentCFrame(center: Vector3, yaw: number): CFrame
	local fwd = forwardFromYaw(yaw)
	return CFrame.lookAt(center, center + fwd)
end

local function expandBounds(cursor: CourseCursor, pos: Vector3, pad: number)
	if pos.X - pad < cursor.MinX then
		cursor.MinX = pos.X - pad
	end
	if pos.X + pad > cursor.MaxX then
		cursor.MaxX = pos.X + pad
	end
	if pos.Z - pad < cursor.MinZ then
		cursor.MinZ = pos.Z - pad
	end
	if pos.Z + pad > cursor.MaxZ then
		cursor.MaxZ = pos.Z + pad
	end
end

local function addOutlineIfVoid(part: BasePart, biome: BiomeDef)
	if not biome.Palette.UseOutlineSelectionBox then
		return
	end
	local box = Instance.new("SelectionBox")
	box.Name = "VoidOutline"
	box.Adornee = part
	box.Color3 = biome.Palette.OutlineColor
	box.LineThickness = 0.08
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
	gui.Size = UDim2.fromScale(12.5, 3.3)
	gui.StudsOffset = studsOffset
	gui.AlwaysOnTop = false
	gui.MaxDistance = 120
	gui.Parent = parent

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	frame.BackgroundTransparency = 0.12
	frame.BorderSizePixel = 0
	frame.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 9)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = accentColor
	stroke.Thickness = 2.2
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

-- Grounded Speed Run 4 Terrain Volume: overhanging top crust + 2-stratum monolithic cliff
local function buildGroundedBlock(
	cursor: CourseCursor,
	name: string,
	topCenter: Vector3,
	width: number,
	length: number,
	yaw: number,
	overrideTopColor: Color3?,
	overrideTopMat: Enum.Material?
): Part
	local pal = cursor.Biome.Palette
	local crustTopY = topCenter.Y
	local crustCenter = Vector3.new(topCenter.X, crustTopY - CRUST_THICKNESS * 0.5, topCenter.Z)

	-- Slight overhang lip on nature/industrial biomes gives authentic Speed Run 4 turf depth
	local overhang = if pal.UseOutlineSelectionBox then 0 else 0.5
	local topPart = createPart({
		Name = name,
		Size = Vector3.new(width + overhang, CRUST_THICKNESS, length),
		CFrame = segmentCFrame(crustCenter, yaw),
		Color = overrideTopColor or pal.TopColor,
		Material = overrideTopMat or pal.TopMaterial,
		Parent = cursor.CourseFolder,
	})
	addOutlineIfVoid(topPart, cursor.Biome)

	local cliffTopY = crustTopY - CRUST_THICKNESS
	local totalCliffH = math.max(6, cliffTopY - cursor.BottomY)
	local upperH = math.min(11, totalCliffH * 0.42)
	local lowerH = math.max(4, totalCliffH - upperH)

	-- Upper soil / sandstone / steel stratum
	createPart({
		Name = name .. "_CliffUpper",
		Size = Vector3.new(math.max(2, width - 0.16), upperH, math.max(2, length - 0.16)),
		CFrame = segmentCFrame(
			Vector3.new(topCenter.X, cliffTopY - upperH * 0.5, topCenter.Z),
			yaw
		),
		Color = pal.CliffColor,
		Material = pal.CliffMaterial,
		Parent = cursor.CourseFolder,
	})

	-- Deeper darker bedrock stratum plunging below the hazard floor
	local bedrockColor = pal.CliffColor:Lerp(Color3.fromRGB(24, 26, 34), 0.34)
	createPart({
		Name = name .. "_CliffBedrock",
		Size = Vector3.new(math.max(2, width - 1.1), lowerH, math.max(2, length - 0.6)),
		CFrame = segmentCFrame(
			Vector3.new(topCenter.X, cliffTopY - upperH - lowerH * 0.5, topCenter.Z),
			yaw
		),
		Color = bedrockColor,
		Material = pal.CliffMaterial,
		Parent = cursor.CourseFolder,
	})

	expandBounds(cursor, topCenter, math.max(width, length) * 0.6 + 24)
	return topPart
end

local function buildCheckeredStrip(
	parent: Instance,
	centerPos: Vector3,
	yaw: number,
	width: number,
	colorA: Color3,
	colorB: Color3,
	prefix: string
)
	local tileCount = math.max(6, math.floor(width / 3))
	local tileW = width / tileCount
	local right = rightFromYaw(yaw)
	local startOffset = -width * 0.5 + tileW * 0.5
	for i = 0, tileCount - 1 do
		local tilePos = centerPos + right * (startOffset + i * tileW)
		local tile = createPart({
			Name = string.format("%s_%d", prefix, i + 1),
			Size = Vector3.new(tileW - 0.04, 0.18, 2.8),
			CFrame = segmentCFrame(tilePos, yaw),
			Color = if (i % 2) == 0 then colorA else colorB,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
		tile.CastShadow = false
	end
end

-- Overhead scenic biome archways framing checkpoints & long straightaways
local function buildBiomeOverheadArch(
	cursor: CourseCursor,
	centerPos: Vector3,
	yaw: number,
	spanWidth: number,
	seed: number
)
	local biome = cursor.Biome
	local pal = biome.Palette
	local props = cursor.PropsFolder
	local right = rightFromYaw(yaw)
	local halfSpan = spanWidth * 0.5 + 2.2
	local archH = 19

	local leftBase = centerPos - right * halfSpan
	local rightBase = centerPos + right * halfSpan

	local pL = createPart({
		Name = "OverheadArchL_" .. tostring(seed),
		Size = Vector3.new(3.4, archH, 3.6),
		CFrame = segmentCFrame(leftBase + Vector3.new(0, archH * 0.5, 0), yaw),
		Color = pal.ArchColor,
		Material = pal.ArchMaterial,
		CanCollide = false,
		CanQuery = false,
		Parent = props,
	})
	local pR = createPart({
		Name = "OverheadArchR_" .. tostring(seed),
		Size = Vector3.new(3.4, archH, 3.6),
		CFrame = segmentCFrame(rightBase + Vector3.new(0, archH * 0.5, 0), yaw),
		Color = pal.ArchColor,
		Material = pal.ArchMaterial,
		CanCollide = false,
		CanQuery = false,
		Parent = props,
	})
	local topBeam = createPart({
		Name = "OverheadArchTop_" .. tostring(seed),
		Size = Vector3.new(spanWidth + 8.4, 3.2, 4.0),
		CFrame = segmentCFrame(centerPos + Vector3.new(0, archH + 1.4, 0), yaw),
		Color = pal.ArchColor,
		Material = pal.ArchMaterial,
		CanCollide = false,
		CanQuery = false,
		Parent = props,
	})
	addOutlineIfVoid(pL, biome)
	addOutlineIfVoid(pR, biome)
	addOutlineIfVoid(topBeam, biome)

	if biome.Id == "CabbageAcidFactory" then
		-- Industrial yellow/black warning beam under factory steel gantry
		buildCheckeredStrip(
			props,
			centerPos + Vector3.new(0, archH - 0.15, 0),
			yaw,
			spanWidth + 2,
			Color3.fromRGB(255, 210, 35),
			Color3.fromRGB(24, 26, 30),
			"HazardGantry_" .. tostring(seed)
		)
	elseif biome.Id == "PatrikDarkVoid" then
		-- Glowing neon phonk ring suspended above the void arch
		local ring = createPart({
			Name = "VoidArchHalo_" .. tostring(seed),
			Size = Vector3.new(0.9, 10, 10),
			CFrame = segmentCFrame(centerPos + Vector3.new(0, archH + 7.2, 0), yaw)
				* CFrame.Angles(0, math.rad(90), 0),
			Color = if (seed % 2) == 0
				then Color3.fromRGB(0, 240, 255)
				else Color3.fromRGB(255, 55, 210),
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			Shape = Enum.PartType.Cylinder,
			Parent = props,
		})
		ring.CastShadow = false
	end
end

-- Distant dramatic horizon megastructures (mountains, desert pyramids, factory stacks, void monoliths)
local function buildBiomeHorizonVistas(cursor: CourseCursor)
	local biome = cursor.Biome
	local props = cursor.PropsFolder
	local centerX = (cursor.MinX + cursor.MaxX) * 0.5
	local midZ = (cursor.MinZ + cursor.MaxZ) * 0.5
	local spanZ = math.max(300, cursor.MaxZ - cursor.MinZ)

	if biome.Id == "GrassyKapustochkaHills" then
		-- Distant sculpted green & snow-capped alpine peaks framing the valley
		for i = 0, 5 do
			local side = if (i % 2) == 0 then -1 else 1
			local z = cursor.MinZ + (i / 5) * spanZ
			local x = centerX + side * (125 + (i % 3) * 28)
			local peakH = 85 + (i % 3) * 32
			createPart({
				Name = "AlpinePeak_" .. tostring(i + 1),
				Size = Vector3.new(64, peakH, 64),
				CFrame = CFrame.new(x, cursor.HazardY + peakH * 0.5 - 8, z)
					* CFrame.Angles(0, math.rad(i * 18), 0),
				Color = Color3.fromRGB(92, 112, 98),
				Material = Enum.Material.Slate,
				CanCollide = false,
				CanQuery = false,
				Parent = props,
			})
			createPart({
				Name = "AlpineSnowCap_" .. tostring(i + 1),
				Size = Vector3.new(34, 18, 34),
				CFrame = CFrame.new(x, cursor.HazardY + peakH - 6, z)
					* CFrame.Angles(0, math.rad(i * 18 + 20), 0),
				Color = Color3.fromRGB(242, 248, 255),
				Material = Enum.Material.Snow,
				CanCollide = false,
				CanQuery = false,
				Parent = props,
			})
		end
	elseif biome.Id == "SlavicDesertCanyon" then
		-- Stepped golden sandstone pyramids rising along the desert horizon
		for i = 0, 3 do
			local side = if (i % 2) == 0 then -1 else 1
			local x = centerX + side * (135 + (i % 2) * 32)
			local z = cursor.MinZ + ((i + 0.5) / 4) * spanZ
			local tiers = { 76, 56, 38, 20 }
			for tierIdx, tierW in tiers do
				createPart({
					Name = string.format("DesertPyramid_%d_%d", i + 1, tierIdx),
					Size = Vector3.new(tierW, 18, tierW),
					CFrame = CFrame.new(x, cursor.HazardY + (tierIdx - 1) * 18 + 5, z),
					Color = Color3.fromRGB(222 - tierIdx * 8, 174 - tierIdx * 8, 102 - tierIdx * 6),
					Material = Enum.Material.Sandstone,
					CanCollide = false,
					CanQuery = false,
					Parent = props,
				})
			end
		end
	elseif biome.Id == "CabbageAcidFactory" then
		-- Colossal distant refinery smokestacks & glowing green chemical vats
		for i = 0, 5 do
			local side = if (i % 2) == 0 then -1 else 1
			local x = centerX + side * (115 + (i % 3) * 20)
			local z = cursor.MinZ + (i / 5) * spanZ
			local stackH = 95 + (i % 2) * 30
			createPart({
				Name = "RefineryStack_" .. tostring(i + 1),
				Size = Vector3.new(18, stackH, 18),
				CFrame = CFrame.new(x, cursor.HazardY + stackH * 0.5 - 6, z),
				Color = Color3.fromRGB(52, 58, 66),
				Material = Enum.Material.Concrete,
				CanCollide = false,
				CanQuery = false,
				Parent = props,
			})
			createPart({
				Name = "RefineryAcidRing_" .. tostring(i + 1),
				Size = Vector3.new(20, 4, 20),
				CFrame = CFrame.new(x, cursor.HazardY + stackH - 14, z),
				Color = Color3.fromRGB(100, 255, 72),
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				Parent = props,
			})
		end
	elseif biome.Id == "PatrikDarkVoid" then
		-- Towering wireframe pitch-black obelisks surrounding the dark void
		for i = 0, 5 do
			local side = if (i % 2) == 0 then -1 else 1
			local x = centerX + side * (110 + (i % 2) * 30)
			local z = midZ + (i - 2.5) * (spanZ * 0.22)
			local obelisk = createPart({
				Name = "VoidHorizonObelisk_" .. tostring(i + 1),
				Size = Vector3.new(22, 110 + (i % 3) * 25, 22),
				CFrame = CFrame.new(x, cursor.HazardY + 45, z)
					* CFrame.Angles(math.rad(side * 6), math.rad(i * 25), math.rad(side * -8)),
				Color = Color3.fromRGB(10, 12, 18),
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				CanQuery = false,
				Parent = props,
			})
			addOutlineIfVoid(obelisk, biome)
		end
	end
end

local function spawnCoin(cursor: CourseCursor, pos: Vector3, value: number)
	cursor.CoinCount += 1
	local nodeId = string.format("%s_Coin_%02d", cursor.Biome.WorldId, cursor.CoinCount)
	local coin = createPart({
		Name = nodeId,
		Size = Vector3.new(0.6, 2.4, 2.4),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(255, 215, 45),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Shape = Enum.PartType.Cylinder,
		Parent = cursor.CollectiblesFolder,
	})
	coin.CastShadow = false
	coin:SetAttribute("WorldId", cursor.Biome.WorldId)
	coin:SetAttribute("NodeId", nodeId)
	coin:SetAttribute("Value", value)
	CollectionService:AddTag(coin, Registry.CollectionTags.Coin)
end

local function spawnItemBox(cursor: CourseCursor, pos: Vector3)
	cursor.BoxCount += 1
	local boxId = string.format("%s_Box_%02d", cursor.Biome.WorldId, cursor.BoxCount)
	local box = createPart({
		Name = boxId,
		Size = Vector3.new(2.8, 2.8, 2.8),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(45), 0),
		Color = Color3.fromRGB(255, 145, 30),
		Material = Enum.Material.Neon,
		Transparency = 0.08,
		CanCollide = false,
		Parent = cursor.CollectiblesFolder,
	})
	box.CastShadow = false
	box:SetAttribute("WorldId", cursor.Biome.WorldId)
	box:SetAttribute("BoxId", boxId)
	CollectionService:AddTag(box, Registry.CollectionTags.ItemBox)
end

local function spawnKapustochka(cursor: CourseCursor, pos: Vector3, isGolden: boolean)
	cursor.KapustochkaCount += 1
	local nodeId =
		string.format("%s_Kapustochka_%02d", cursor.Biome.WorldId, cursor.KapustochkaCount)
	local coreColor = if isGolden
		then Color3.fromRGB(255, 218, 55)
		else Color3.fromRGB(92, 240, 102)
	local leafColor = if isGolden then Color3.fromRGB(255, 172, 28) else Color3.fromRGB(48, 188, 68)

	local cabbage = createPart({
		Name = nodeId,
		Size = if isGolden then Vector3.new(2.4, 2.2, 2.4) else Vector3.new(1.9, 1.75, 1.9),
		CFrame = CFrame.new(pos),
		Color = coreColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Shape = Enum.PartType.Ball,
		Parent = cursor.CollectiblesFolder,
	})
	cabbage.CastShadow = false
	cabbage:SetAttribute("WorldId", cursor.Biome.WorldId)
	cabbage:SetAttribute("NodeId", nodeId)
	cabbage:SetAttribute("IsGolden", isGolden)
	cabbage:SetAttribute("Value", if isGolden then 3 else 1)
	CollectionService:AddTag(cabbage, TAG_KAPUSTOCHKA)

	local leafRing = createPart({
		Name = nodeId .. "_Leaves",
		Size = if isGolden then Vector3.new(0.4, 3.1, 3.1) else Vector3.new(0.32, 2.5, 2.5),
		CFrame = CFrame.new(pos + Vector3.new(0, -0.22, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = leafColor,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		Shape = Enum.PartType.Cylinder,
		Parent = cabbage,
	})
	leafRing.CastShadow = false
end

-- Places Kapustochka collectibles in a smooth parabolic sightline arc across jumps & ramps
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

local function spawnSpeedPad(cursor: CourseCursor, topPos: Vector3, yaw: number, width: number)
	local pad = createPart({
		Name = "SpeedPad_" .. tostring(math.floor(cursor.CourseLength)),
		Size = Vector3.new(math.min(width - 4, 11), 0.35, 12),
		CFrame = segmentCFrame(topPos + Vector3.new(0, 0.18, 0), yaw),
		Color = Color3.fromRGB(0, 228, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = cursor.CourseFolder,
	})
	pad.CastShadow = false
	pad:SetAttribute("Multiplier", 1.48)
	pad:SetAttribute("Duration", 2.4)
	CollectionService:AddTag(pad, Registry.CollectionTags.SpeedPad)
end

local function spawnBouncePad(cursor: CourseCursor, topPos: Vector3, yaw: number, velocity: number)
	local pad = createPart({
		Name = "BouncePad_" .. tostring(math.floor(cursor.CourseLength)),
		Size = Vector3.new(8.5, 0.75, 8.5),
		CFrame = segmentCFrame(topPos + Vector3.new(0, 0.38, 0), yaw),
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
-- BIOME-SPECIFIC MONUMENTAL PROPS (CanCollide = false, CanQuery = false)
-- =============================================================================
local function spawnBiomeLandmark(
	cursor: CourseCursor,
	basePos: Vector3,
	sideSign: number,
	seed: number
)
	local biome = cursor.Biome
	local pal = biome.Palette
	local props = cursor.PropsFolder

	if biome.Id == "GrassyKapustochkaHills" then
		-- Stylized Speed Run 4 rolling pine / blocky tree + grounded hill pillar
		local hillTopY = basePos.Y - 2 + (seed % 3) * 4
		local hillH = math.max(12, hillTopY - cursor.BottomY)
		createPart({
			Name = "ScenicHill_" .. tostring(seed),
			Size = Vector3.new(26, hillH, 26),
			CFrame = CFrame.new(basePos.X, hillTopY - hillH * 0.5, basePos.Z),
			Color = pal.CliffColor,
			Material = pal.CliffMaterial,
			CanCollide = false,
			CanQuery = false,
			Parent = props,
		})
		createPart({
			Name = "ScenicHillCap_" .. tostring(seed),
			Size = Vector3.new(26.4, 2.2, 26.4),
			CFrame = CFrame.new(basePos.X, hillTopY + 1.1, basePos.Z),
			Color = pal.TopColor,
			Material = pal.TopMaterial,
			CanCollide = false,
			CanQuery = false,
			Parent = props,
		})
		local trunkH = 10 + (seed % 2) * 3
		createPart({
			Name = "TreeTrunk_" .. tostring(seed),
			Size = Vector3.new(2.2, trunkH, 2.2),
			CFrame = CFrame.new(basePos.X, hillTopY + 2.2 + trunkH * 0.5, basePos.Z),
			Color = pal.PropPrimaryColor,
			Material = Enum.Material.Wood,
			CanCollide = false,
			CanQuery = false,
			Parent = props,
		})
		createPart({
			Name = "TreeLeafLower_" .. tostring(seed),
			Size = Vector3.new(11, 5.5, 11),
			CFrame = CFrame.new(basePos.X, hillTopY + 2.2 + trunkH + 1.5, basePos.Z),
			Color = pal.PropSecondaryColor,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			Parent = props,
		})
		createPart({
			Name = "TreeLeafUpper_" .. tostring(seed),
			Size = Vector3.new(7.2, 4.8, 7.2),
			CFrame = CFrame.new(basePos.X, hillTopY + 2.2 + trunkH + 5.8, basePos.Z),
			Color = pal.TopColor,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			Parent = props,
		})
	elseif biome.Id == "SlavicDesertCanyon" then
		-- Grounded sandstone canyon mesa + stylized saguaro cactus
		local mesaTopY = basePos.Y + 4 + (seed % 3) * 6
		local mesaH = math.max(18, mesaTopY - cursor.BottomY)
		createPart({
			Name = "CanyonMesa_" .. tostring(seed),
			Size = Vector3.new(24, mesaH, 24),
			CFrame = CFrame.new(basePos.X, mesaTopY - mesaH * 0.5, basePos.Z),
			Color = pal.CliffColor,
			Material = pal.CliffMaterial,
			CanCollide = false,
			CanQuery = false,
			Parent = props,
		})
		createPart({
			Name = "CanyonCap_" .. tostring(seed),
			Size = Vector3.new(24.6, 2.4, 24.6),
			CFrame = CFrame.new(basePos.X, mesaTopY + 1.2, basePos.Z),
			Color = pal.TopColor,
			Material = pal.TopMaterial,
			CanCollide = false,
			CanQuery = false,
			Parent = props,
		})
		-- Cactus prop on mesa top
		local cactusY = mesaTopY + 2.4
		createPart({
			Name = "CactusMain_" .. tostring(seed),
			Size = Vector3.new(2.0, 9.5, 2.0),
			CFrame = CFrame.new(basePos.X, cactusY + 4.75, basePos.Z),
			Color = pal.PropPrimaryColor,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			Parent = props,
		})
		createPart({
			Name = "CactusArm_" .. tostring(seed),
			Size = Vector3.new(3.6, 1.6, 1.6),
			CFrame = CFrame.new(basePos.X + sideSign * 2.2, cactusY + 5.4, basePos.Z),
			Color = pal.PropPrimaryColor,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			Parent = props,
		})
		createPart({
			Name = "CactusArmUp_" .. tostring(seed),
			Size = Vector3.new(1.6, 4.2, 1.6),
			CFrame = CFrame.new(basePos.X + sideSign * 3.4, cactusY + 7.2, basePos.Z),
			Color = pal.PropPrimaryColor,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			Parent = props,
		})
	elseif biome.Id == "CabbageAcidFactory" then
		-- Industrial concrete support tower + glowing neon-green acid spill pipe
		local towerTopY = basePos.Y + 18 + (seed % 3) * 8
		local towerH = math.max(24, towerTopY - cursor.BottomY)
		createPart({
			Name = "FactoryTower_" .. tostring(seed),
			Size = Vector3.new(18, towerH, 18),
			CFrame = CFrame.new(basePos.X, towerTopY - towerH * 0.5, basePos.Z),
			Color = pal.PropPrimaryColor,
			Material = Enum.Material.Concrete,
			CanCollide = false,
			CanQuery = false,
			Parent = props,
		})
		-- Horizontal pipe pouring glowing green acid into the acid sea below
		local pipeY = basePos.Y + 10
		createPart({
			Name = "AcidPipe_" .. tostring(seed),
			Size = Vector3.new(8, 3.2, 3.2),
			CFrame = CFrame.new(basePos.X - sideSign * 10, pipeY, basePos.Z),
			Color = Color3.fromRGB(48, 54, 62),
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
			Shape = Enum.PartType.Cylinder,
			Parent = props,
		})
		local spillH = math.max(12, pipeY - cursor.HazardY)
		local spill = createPart({
			Name = "AcidWaterfall_" .. tostring(seed),
			Size = Vector3.new(2.4, spillH, 2.4),
			CFrame = CFrame.new(basePos.X - sideSign * 13.5, pipeY - spillH * 0.5, basePos.Z),
			Color = pal.PropSecondaryColor,
			Material = Enum.Material.Neon,
			Transparency = 0.15,
			CanCollide = false,
			CanQuery = false,
			Parent = props,
		})
		spill.CastShadow = false
	elseif biome.Id == "PatrikDarkVoid" then
		-- Floating geometric black monolith with crisp high-contrast white/cyan SelectionBox outline
		local monoH = 26 + (seed % 3) * 14
		local mono = createPart({
			Name = "VoidMonolith_" .. tostring(seed),
			Size = Vector3.new(12, monoH, 12),
			CFrame = CFrame.new(basePos.X, basePos.Y + 6 + (seed % 2) * 8, basePos.Z)
				* CFrame.Angles(0, math.rad(seed * 22), math.rad(sideSign * 6)),
			Color = pal.PropPrimaryColor,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			Parent = props,
		})
		addOutlineIfVoid(mono, biome)
	end
end

-- =============================================================================
-- PARAMETRIC SPEED RUN 4 SEGMENT BUILDERS
-- =============================================================================
local function buildStartPlatform(cursor: CourseCursor)
	local O = cursor.Pos
	local startW = 30
	local startL = 28
	local deckCenter = O + forwardFromYaw(cursor.Yaw) * (startL * 0.5)

	local startDeck = buildGroundedBlock(cursor, "Spawn", deckCenter, startW, startL, cursor.Yaw)
	startDeck:SetAttribute("WorldId", cursor.Biome.WorldId)
	startDeck:SetAttribute("BiomeId", cursor.Biome.Id)

	-- Iconic Speed Run 4 checkered black-and-yellow Start Line strip at the forward edge
	local startLinePos = O + forwardFromYaw(cursor.Yaw) * (startL - 2.2) + Vector3.new(0, 0.1, 0)
	buildCheckeredStrip(
		cursor.CourseFolder,
		startLinePos,
		cursor.Yaw,
		startW - 2,
		Color3.fromRGB(255, 222, 42),
		Color3.fromRGB(24, 26, 32),
		"StartCheck"
	)

	-- Scenic Kapustochka cluster beside Patrik at the Start Zone
	for cIdx = 0, 2 do
		local patchPos = deckCenter
			+ rightFromYaw(cursor.Yaw) * (startW * 0.5 - 3.0)
			+ forwardFromYaw(cursor.Yaw) * (-5 + cIdx * 3.2)
		createPart({
			Name = "StartCabbageDecor_" .. tostring(cIdx + 1),
			Size = Vector3.new(1.8, 1.6, 1.8),
			CFrame = CFrame.new(patchPos + Vector3.new(0, 0.85, 0)),
			Color = Color3.fromRGB(82, 218, 86),
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			Parent = cursor.PropsFolder,
		})
	end

	addSign(
		startDeck,
		string.upper(cursor.Biome.DisplayName),
		string.format("%s · WalkSpeed %d", cursor.Biome.Subtitle, cursor.Biome.WalkSpeed),
		cursor.Biome.Palette.AccentColor,
		Vector3.new(0, 9.5, 0)
	)

	-- Lobby Return Portal on the left edge of the wide safe Start Zone
	local leftPortalPos = deckCenter
		- rightFromYaw(cursor.Yaw) * (startW * 0.5 - 2.5)
		+ Vector3.new(0, 4.5, 0)
	local lobbyPortal = createPart({
		Name = "LobbyPortal",
		Size = Vector3.new(3, 9, 8),
		CFrame = segmentCFrame(leftPortalPos, cursor.Yaw),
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
		Vector3.new(0, 7, 0)
	)

	-- Patrik NPC Hub Anchor right on the right side of the Start Zone overlooking the first ramp!
	local patrikPos = deckCenter + rightFromYaw(cursor.Yaw) * (startW * 0.5 - 5.5)
	local patrikAnchor = createPart({
		Name = "PatrikAnchor",
		Size = Vector3.new(2, 0.5, 2),
		CFrame = segmentCFrame(patrikPos, cursor.Yaw + math.rad(-135)),
		Color = cursor.Biome.Palette.AccentColor,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Parent = cursor.WorldFolder,
	})
	patrikAnchor.CastShadow = false

	-- Advance cursor to the exact forward exit edge of the Start Zone
	cursor.Pos = O + forwardFromYaw(cursor.Yaw) * startL
	cursor.CourseLength += startL
end

-- Flush WedgePart climb or descent + flat crest landing + grounded cliff foundation
local function buildWideRamp(cursor: CourseCursor, spec: SegmentSpec)
	local pal = cursor.Biome.Palette
	local width = spec.Width or 20
	local rampLen = spec.Length or 36
	local deltaY = spec.DeltaY or 10
	local crestLen = 18

	local fwd = forwardFromYaw(cursor.Yaw)
	local startPos = cursor.Pos
	local rampCenterXZ = startPos + fwd * (rampLen * 0.5)

	if math.abs(deltaY) >= 0.5 then
		local absH = math.abs(deltaY)
		local isUphill = deltaY > 0
		local wedgeCenterY = if isUphill then startPos.Y + absH * 0.5 else startPos.Y - absH * 0.5
		local wedgeCf =
			segmentCFrame(Vector3.new(rampCenterXZ.X, wedgeCenterY, rampCenterXZ.Z), cursor.Yaw)
		if isUphill then
			-- Low edge at entry (+Z local), high edge at exit (-Z local / LookVector)
			wedgeCf = wedgeCf * CFrame.Angles(0, math.pi, 0)
		end

		local wedge = createWedge({
			Name = "WideRamp_" .. tostring(math.floor(cursor.CourseLength)),
			Size = Vector3.new(width, absH, rampLen),
			CFrame = wedgeCf,
			Color = pal.RampColor,
			Material = pal.RampMaterial,
			Parent = cursor.CourseFolder,
		})
		addOutlineIfVoid(wedge, cursor.Biome)

		-- Deep grounded foundation directly underneath the lowest edge of the wedge
		local baseTopY = math.min(startPos.Y, startPos.Y + deltaY)
		local baseH = math.max(4, baseTopY - cursor.BottomY)
		createPart({
			Name = "WideRamp_Foundation_" .. tostring(math.floor(cursor.CourseLength)),
			Size = Vector3.new(math.max(2, width - 0.16), baseH, math.max(2, rampLen - 0.16)),
			CFrame = segmentCFrame(
				Vector3.new(rampCenterXZ.X, baseTopY - baseH * 0.5, rampCenterXZ.Z),
				cursor.Yaw
			),
			Color = pal.CliffColor,
			Material = pal.CliffMaterial,
			Parent = cursor.CourseFolder,
		})
	else
		buildGroundedBlock(
			cursor,
			"WideRunway_" .. tostring(math.floor(cursor.CourseLength)),
			Vector3.new(rampCenterXZ.X, startPos.Y, rampCenterXZ.Z),
			width,
			rampLen,
			cursor.Yaw
		)
	end

	local rampExitPos =
		Vector3.new(startPos.X + fwd.X * rampLen, startPos.Y + deltaY, startPos.Z + fwd.Z * rampLen)

	-- Guide player eyes up/down the ramp with coins or Kapustochka along the crest
	if spec.HasKapustochkaArc then
		spawnKapustochkaArc(cursor, startPos, rampExitPos, 1.5, 2, spec.IsGoldenArc == true)
	else
		for i = 1, 3 do
			local t = i / 4
			spawnCoin(
				cursor,
				startPos:Lerp(rampExitPos, t) + Vector3.new(0, 3.0, 0),
				15 * cursor.Biome.Order
			)
		end
	end

	-- Flat landing crest flush with the ramp exit
	local crestCenter = rampExitPos + fwd * (crestLen * 0.5)
	buildGroundedBlock(
		cursor,
		"RampCrest_" .. tostring(math.floor(cursor.CourseLength)),
		crestCenter,
		width,
		crestLen,
		cursor.Yaw
	)

	if spec.SpeedPad then
		spawnSpeedPad(cursor, crestCenter, cursor.Yaw, width)
	end
	if spec.HasItemBox then
		spawnItemBox(cursor, crestCenter + Vector3.new(0, 3.2, 0))
	end

	cursor.Pos = rampExitPos + fwd * crestLen
	cursor.CourseLength += rampLen + crestLen
end

-- Momentum Jump Gap calculated mathematically from biome WalkSpeed & JumpHeight
local function buildMomentumGap(cursor: CourseCursor, spec: SegmentSpec)
	local fwd = forwardFromYaw(cursor.Yaw)
	local startPos = cursor.Pos
	local width = spec.Width or 20
	local islandLen = spec.Length or 30
	local deltaY = spec.DeltaY or 0
	local speedMult = spec.GapMultiplier or 1.0

	-- Optional BouncePad launch on the takeoff lip for dramatic vertical climbs
	if spec.BouncePad then
		local launchPos = startPos - fwd * 4.5
		spawnBouncePad(cursor, launchPos, cursor.Yaw, 96)
	end

	local safeGap = BiomeConfig.ComputeSafeGap(cursor.Biome, speedMult)
	-- Shorten gap gently on uphill jumps so jumps are never frustrating
	if deltaY > 2 and not spec.BouncePad then
		safeGap = math.max(10, safeGap - deltaY * 0.85)
	end

	local landingEdge =
		Vector3.new(startPos.X + fwd.X * safeGap, startPos.Y + deltaY, startPos.Z + fwd.Z * safeGap)
	local landingCenter = landingEdge + fwd * (islandLen * 0.5)

	buildGroundedBlock(
		cursor,
		"MomentumIsland_" .. tostring(math.floor(cursor.CourseLength)),
		landingCenter,
		width,
		islandLen,
		cursor.Yaw
	)

	-- Parabolic Kapustochka or Coin jump-arc over the gap to visually lead the jump!
	if spec.HasKapustochkaArc then
		spawnKapustochkaArc(
			cursor,
			startPos,
			landingEdge,
			math.max(4.5, cursor.Biome.JumpHeight * 0.65),
			3,
			spec.IsGoldenArc == true
		)
	else
		for i = 1, 3 do
			local t = i / 4
			local p = startPos:Lerp(landingEdge, t)
			local arc = 4 * t * (1 - t) * (cursor.Biome.JumpHeight * 0.55)
			spawnCoin(cursor, p + Vector3.new(0, arc + 2.6, 0), 15 * cursor.Biome.Order)
		end
	end

	if spec.SpeedPad then
		spawnSpeedPad(cursor, landingCenter, cursor.Yaw, width)
	end
	if spec.HasItemBox then
		spawnItemBox(cursor, landingCenter + Vector3.new(0, 3.2, 0))
	end

	cursor.Pos = landingEdge + fwd * islandLen
	cursor.CourseLength += safeGap + islandLen
end

-- Sweeping multi-segment curved highway (eliminates boring straight-line obby feel!)
local function buildCurveSection(cursor: CourseCursor, spec: SegmentSpec)
	local steps = spec.Steps or 5
	local totalTurnDeg = spec.TurnDegrees or 35
	local width = spec.Width or 20
	local segLen = (spec.Length or 75) / steps
	local stepRad = math.rad(totalTurnDeg / steps)
	local overlap = width * math.tan(math.abs(stepRad) * 0.5) + 0.8

	for i = 1, steps do
		cursor.Yaw += stepRad
		local fwd = forwardFromYaw(cursor.Yaw)
		local effectiveLen = segLen + overlap
		local segCenter = cursor.Pos + fwd * (segLen * 0.5 - overlap * 0.25)
		-- Tiny 0.005 stud Y alternation completely prevents coplanar Z-fighting on joints
		local zFightOffset = if (i % 2) == 0 then 0.005 else 0

		buildGroundedBlock(
			cursor,
			string.format("Curve_%d_%d", math.floor(cursor.CourseLength), i),
			Vector3.new(segCenter.X, cursor.Pos.Y + zFightOffset, segCenter.Z),
			width,
			effectiveLen,
			cursor.Yaw
		)

		if i == math.ceil(steps * 0.5) and spec.HasItemBox then
			spawnItemBox(cursor, segCenter + Vector3.new(0, 3.2, 0))
		else
			spawnCoin(cursor, segCenter + Vector3.new(0, 3.0, 0), 15 * cursor.Biome.Order)
		end

		cursor.Pos = cursor.Pos + fwd * segLen
		cursor.CourseLength += segLen
	end
end

-- Dual narrow parallel speed beams over the hazard floor (risk/reward tension!)
local function buildSplitBeam(cursor: CourseCursor, spec: SegmentSpec)
	local pal = cursor.Biome.Palette
	local fwd = forwardFromYaw(cursor.Yaw)
	local right = rightFromYaw(cursor.Yaw)
	local length = spec.Length or 56
	local beamW = 6.2
	local lateralOffset = 8.5

	local midPos = cursor.Pos + fwd * (length * 0.5)
	for _, side in { -1, 1 } do
		local laneCenter = midPos + right * (side * lateralOffset)
		local beam = createPart({
			Name = string.format(
				"SplitBeam_%d_%s",
				math.floor(cursor.CourseLength),
				if side < 0 then "L" else "R"
			),
			Size = Vector3.new(beamW, 2.2, length),
			CFrame = segmentCFrame(laneCenter - Vector3.new(0, 1.1, 0), cursor.Yaw),
			Color = pal.BeamColor,
			Material = pal.BeamMaterial,
			Parent = cursor.CourseFolder,
		})
		addOutlineIfVoid(beam, cursor.Biome)

		-- Deep vertical support piers anchoring each beam into the hazard floor (no floating slivers!)
		for _, frac in { 0.2, 0.8 } do
			local pierPos = cursor.Pos + fwd * (length * frac) + right * (side * lateralOffset)
			local pierTopY = pierPos.Y - 2.2
			local pierH = math.max(6, pierTopY - cursor.BottomY)
			createPart({
				Name = "BeamPier",
				Size = Vector3.new(beamW * 0.72, pierH, 5.5),
				CFrame = segmentCFrame(
					Vector3.new(pierPos.X, pierTopY - pierH * 0.5, pierPos.Z),
					cursor.Yaw
				),
				Color = pal.CliffColor,
				Material = pal.CliffMaterial,
				Parent = cursor.CourseFolder,
			})
		end
	end

	-- Reward right lane with a Golden Kapustochka, left lane with crisp Coins
	spawnKapustochka(cursor, midPos + right * lateralOffset + Vector3.new(0, 3.0, 0), true)
	for i = 1, 3 do
		local t = i / 4
		local p = cursor.Pos + fwd * (length * t) - right * lateralOffset
		spawnCoin(cursor, p + Vector3.new(0, 3.0, 0), 20 * cursor.Biome.Order)
	end

	-- Wide reunion landing deck
	local exitLen = 20
	local exitCenter = cursor.Pos + fwd * (length + exitLen * 0.5)
	buildGroundedBlock(
		cursor,
		"SplitExitDeck_" .. tostring(math.floor(cursor.CourseLength)),
		exitCenter,
		24,
		exitLen,
		cursor.Yaw
	)

	cursor.Pos = cursor.Pos + fwd * (length + exitLen)
	cursor.CourseLength += length + exitLen
end

-- Grounded Checkpoint Deck
local function buildCheckpointDeck(cursor: CourseCursor, spec: SegmentSpec)
	local fwd = forwardFromYaw(cursor.Yaw)
	local width = spec.Width or 24
	local length = spec.Length or 24
	local center = cursor.Pos + fwd * (length * 0.5)

	buildGroundedBlock(
		cursor,
		string.format("CheckpointDeck_%d", cursor.CheckpointCount + 1),
		center,
		width,
		length,
		cursor.Yaw
	)

	cursor.CheckpointCount += 1
	local pad = createPart({
		Name = string.format("Checkpoint_%d", cursor.CheckpointCount),
		Size = Vector3.new(10, 0.45, 8),
		CFrame = segmentCFrame(center + Vector3.new(0, 0.225, 0), cursor.Yaw),
		Color = cursor.Biome.Palette.AccentColor,
		Material = Enum.Material.Neon,
		CanCollide = true,
		Parent = cursor.CourseFolder,
	})
	pad.CastShadow = false
	pad:SetAttribute("WorldId", cursor.Biome.WorldId)
	pad:SetAttribute("CheckpointIndex", cursor.CheckpointCount)
	CollectionService:AddTag(pad, Registry.CollectionTags.Checkpoint)

	addSign(
		pad,
		string.format("CHECKPOINT %d", cursor.CheckpointCount),
		"Saved respawn point",
		cursor.Biome.Palette.AccentColor,
		Vector3.new(0, 6.0, 0)
	)

	if spec.HasItemBox then
		spawnItemBox(cursor, center + fwd * 5 + Vector3.new(0, 3.2, 0))
	end

	-- Sculpted biome overhead arch framing every Checkpoint for instant sightline readability
	buildBiomeOverheadArch(cursor, center, cursor.Yaw, width, cursor.CheckpointCount)

	cursor.Pos = cursor.Pos + fwd * length
	cursor.CourseLength += length
end

-- MovingPlatform bridge section (uses ParkourService BulkMoveTo contract!)
local function buildMovingBridge(cursor: CourseCursor, spec: SegmentSpec)
	local fwd = forwardFromYaw(cursor.Yaw)
	local right = rightFromYaw(cursor.Yaw)
	local gap = math.min(13, BiomeConfig.ComputeSafeGap(cursor.Biome, 0.9))
	local platLen = 14
	local platW = 14

	for i = 1, 2 do
		cursor.MovingCount += 1
		local center = cursor.Pos + fwd * (gap * i + platLen * (i - 0.5))
		local moving = createPart({
			Name = string.format("MovingPlatform_%02d", cursor.MovingCount),
			Size = Vector3.new(platW, 2.2, platLen),
			CFrame = segmentCFrame(center - Vector3.new(0, 1.1, 0), cursor.Yaw),
			Color = cursor.Biome.Palette.AccentColor,
			Material = if cursor.Biome.Id == "PatrikDarkVoid"
				then Enum.Material.SmoothPlastic
				else Enum.Material.Metal,
			Parent = cursor.CourseFolder,
		})
		addOutlineIfVoid(moving, cursor.Biome)
		moving:SetAttribute("MoveOffset", right * 10)
		moving:SetAttribute("Speed", 1.55 + (cursor.Biome.Order * 0.12))
		moving:SetAttribute("PhaseOffset", if i == 1 then 0 else math.pi)
		CollectionService:AddTag(moving, Registry.CollectionTags.MovingPlatform)
	end

	local totalSpan = gap * 3 + platLen * 2
	local landLen = 20
	local landCenter = cursor.Pos + fwd * (totalSpan + landLen * 0.5)
	buildGroundedBlock(
		cursor,
		"MovingBridgeLanding_" .. tostring(math.floor(cursor.CourseLength)),
		landCenter,
		22,
		landLen,
		cursor.Yaw
	)

	if spec.HasKapustochkaArc then
		spawnKapustochka(cursor, landCenter + Vector3.new(0, 3.2, 0), spec.IsGoldenArc == true)
	end

	cursor.Pos = cursor.Pos + fwd * (totalSpan + landLen)
	cursor.CourseLength += totalSpan + landLen
end

-- Monumental Finish Island + Finish Archway Portal (`StageFinishPortal` + `BossTrigger`)
local function buildFinishIsland(cursor: CourseCursor)
	-- Align final island cleanly back to Yaw = 0 (+Z) so BossTrack continues straight!
	cursor.Yaw = 0
	local fwd = forwardFromYaw(0)
	local pal = cursor.Biome.Palette
	local width = 32
	local length = 30
	local center = cursor.Pos + fwd * (length * 0.5)

	buildGroundedBlock(cursor, "FinishIslandDeck", center, width, length, 0)

	-- Crisp black-and-white checkered Finish Line right before the monumental archway
	buildCheckeredStrip(
		cursor.CourseFolder,
		center - fwd * 5 + Vector3.new(0, 0.1, 0),
		0,
		width - 2,
		Color3.fromRGB(246, 248, 255),
		Color3.fromRGB(22, 24, 30),
		"FinishCheck"
	)

	local archPos = center + fwd * 6
	-- Monumental Finish Archway Pillars, Glowing Beacons & Golden Crown
	local archL = createPart({
		Name = "FinishArch_Left",
		Size = Vector3.new(4.4, 22, 4.8),
		CFrame = CFrame.new(archPos + Vector3.new(-11.5, 11, 0)),
		Color = pal.ArchColor,
		Material = pal.ArchMaterial,
		Parent = cursor.CourseFolder,
	})
	local archR = createPart({
		Name = "FinishArch_Right",
		Size = Vector3.new(4.4, 22, 4.8),
		CFrame = CFrame.new(archPos + Vector3.new(11.5, 11, 0)),
		Color = pal.ArchColor,
		Material = pal.ArchMaterial,
		Parent = cursor.CourseFolder,
	})
	local archTop = createPart({
		Name = "FinishArch_Top",
		Size = Vector3.new(28, 4.2, 5.4),
		CFrame = CFrame.new(archPos + Vector3.new(0, 23.6, 0)),
		Color = pal.ArchColor,
		Material = pal.ArchMaterial,
		Parent = cursor.CourseFolder,
	})
	addOutlineIfVoid(archL, cursor.Biome)
	addOutlineIfVoid(archR, cursor.Biome)
	addOutlineIfVoid(archTop, cursor.Biome)

	-- Twin beacon orbs + golden trophy crown visible from 300+ studs away
	for _, xSide in { -11.5, 11.5 } do
		local orb = createPart({
			Name = "FinishBeaconOrb",
			Size = Vector3.new(3.6, 3.6, 3.6),
			CFrame = CFrame.new(archPos + Vector3.new(xSide, 27.6, 0)),
			Color = pal.AccentColor,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			Shape = Enum.PartType.Ball,
			Parent = cursor.PropsFolder,
		})
		orb.CastShadow = false
	end
	local crown = createPart({
		Name = "FinishGoldenCrown",
		Size = Vector3.new(4.8, 4.2, 4.8),
		CFrame = CFrame.new(archPos + Vector3.new(0, 28.0, 0)),
		Color = Color3.fromRGB(255, 215, 55),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		Shape = Enum.PartType.Ball,
		Parent = cursor.PropsFolder,
	})
	crown.CastShadow = false

	-- Glowing Finish Portal Gate (triggers StageService completion AND BossService Boss Fight!)
	local finishPortal = createPart({
		Name = "BossTrigger",
		Size = Vector3.new(18, 16, 4),
		CFrame = CFrame.new(archPos + Vector3.new(0, 8, 0)),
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
		"FINISH ARCHWAY & BOSS GATE",
		string.format("Clear %s & challenge %s!", cursor.Biome.DisplayName, cursor.Biome.BossId),
		pal.AccentColor,
		Vector3.new(0, 12.8, 0)
	)

	cursor.Pos = cursor.Pos + fwd * length
	cursor.CourseLength += length

	cursor.WorldFolder:SetAttribute("BossTrackOrigin", cursor.Pos)
	cursor.WorldFolder:SetAttribute("CourseLengthStuds", math.floor(cursor.CourseLength))
end

-- Biome-themed looping Boss Track for Worlds 2, 3, and 4 (World 1 uses World1BossTrackBuilder)
local function buildBiomeBossTrack(cursor: CourseCursor)
	if cursor.Biome.WorldId == "World1" then
		-- World1BossTrackBuilder (Order = 22) builds the Dragon Boss track seamlessly from BossTrackOrigin!
		return
	end

	local bossFolder = Instance.new("Folder")
	bossFolder.Name = "BossTrack"
	bossFolder.Parent = cursor.WorldFolder

	local O = cursor.Pos
	local pal = cursor.Biome.Palette
	local width = 30
	local totalLen = 252
	local floorTopY = O.Y
	local cliffH = math.max(8, floorTopY - CRUST_THICKNESS - cursor.BottomY)

	-- Grounded Boss Runway Deck + Deep Foundation
	local runway = createPart({
		Name = "BossRunwayFloor",
		Size = Vector3.new(width, CRUST_THICKNESS, totalLen),
		CFrame = CFrame.new(O + Vector3.new(0, -CRUST_THICKNESS * 0.5, totalLen * 0.5)),
		Color = pal.TopColor,
		Material = pal.TopMaterial,
		Parent = bossFolder,
	})
	addOutlineIfVoid(runway, cursor.Biome)

	createPart({
		Name = "BossRunwayCliff",
		Size = Vector3.new(width - 0.2, cliffH, totalLen - 0.2),
		CFrame = CFrame.new(O + Vector3.new(0, -CRUST_THICKNESS - cliffH * 0.5, totalLen * 0.5)),
		Color = pal.CliffColor,
		Material = pal.CliffMaterial,
		Parent = bossFolder,
	})

	-- Repeating arches every 36 studs for seamless visual loop
	local halfW = width * 0.5 + 1.5
	for zOff = 12, 228, 36 do
		createPart({
			Name = string.format("BossArch_%d_L", zOff),
			Size = Vector3.new(2.8, 17, 3.2),
			CFrame = CFrame.new(O + Vector3.new(-halfW, 8.5, zOff)),
			Color = pal.ArchColor,
			Material = pal.ArchMaterial,
			Parent = bossFolder,
		})
		createPart({
			Name = string.format("BossArch_%d_R", zOff),
			Size = Vector3.new(2.8, 17, 3.2),
			CFrame = CFrame.new(O + Vector3.new(halfW, 8.5, zOff)),
			Color = pal.ArchColor,
			Material = pal.ArchMaterial,
			Parent = bossFolder,
		})
		createPart({
			Name = string.format("BossArch_%d_Top", zOff),
			Size = Vector3.new(width + 5.8, 2.2, 3.4),
			CFrame = CFrame.new(O + Vector3.new(0, 17.6, zOff)),
			Color = pal.AccentColor,
			Material = Enum.Material.Neon,
			Parent = bossFolder,
		})
	end

	local loopStart = createPart({
		Name = "BossLoopStart",
		Size = Vector3.new(width, 15, 4),
		CFrame = CFrame.new(O + Vector3.new(0, 7.5, 12)),
		Color = pal.AccentColor,
		Material = Enum.Material.Neon,
		Transparency = 0.88,
		CanCollide = false,
		Parent = bossFolder,
	})
	loopStart:SetAttribute("WorldId", cursor.Biome.WorldId)
	loopStart:SetAttribute("BossId", cursor.Biome.BossId)
	CollectionService:AddTag(loopStart, Registry.CollectionTags.BossLoopStart)

	local loopEnd = createPart({
		Name = "BossLoopEnd",
		Size = Vector3.new(width, 15, 4),
		CFrame = CFrame.new(O + Vector3.new(0, 7.5, 228)),
		Color = pal.AccentColor,
		Material = Enum.Material.Neon,
		Transparency = 0.88,
		CanCollide = false,
		Parent = bossFolder,
	})
	loopEnd:SetAttribute("WorldId", cursor.Biome.WorldId)
	loopEnd:SetAttribute("BossId", cursor.Biome.BossId)
	CollectionService:AddTag(loopEnd, Registry.CollectionTags.BossLoopEnd)

	-- Dodge hurdles & mid-track SpeedPad
	createPart({
		Name = "BossHurdle_01",
		Size = Vector3.new(width - 4, 2.8, 2.4),
		CFrame = CFrame.new(O + Vector3.new(0, 1.4, 54)),
		Color = pal.BeamColor,
		Material = pal.BeamMaterial,
		Parent = bossFolder,
	})
	spawnSpeedPad(cursor, O + Vector3.new(0, 0, 126), 0, width)
	createPart({
		Name = "BossHurdle_02",
		Size = Vector3.new(width - 4, 2.8, 2.4),
		CFrame = CFrame.new(O + Vector3.new(0, 1.4, 188)),
		Color = pal.BeamColor,
		Material = pal.BeamMaterial,
		Parent = bossFolder,
	})

	-- Victory Return Portal past BossLoopEnd
	local victoryPortal = createPart({
		Name = "VictoryLobbyPortal",
		Size = Vector3.new(14, 15, 3),
		CFrame = CFrame.new(O + Vector3.new(0, 7.5, 246)),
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
		Vector3.new(0, 11, 0)
	)

	expandBounds(cursor, O + Vector3.new(0, 0, totalLen), 50)
end

-- Continuous themed Hazard Floor (Water / Acid / Lava / Dark Void) spanning under entire stage
local function buildHazardFloor(cursor: CourseCursor)
	local pal = cursor.Biome.Palette
	local margin = 120
	local sizeX = (cursor.MaxX - cursor.MinX) + margin * 2
	local sizeZ = (cursor.MaxZ - cursor.MinZ) + margin * 2
	local centerX = (cursor.MinX + cursor.MaxX) * 0.5
	local centerZ = (cursor.MinZ + cursor.MaxZ) * 0.5

	local hazard = createPart({
		Name = "HazardFloor_" .. cursor.Biome.HazardType,
		Size = Vector3.new(sizeX, 3.0, sizeZ),
		CFrame = CFrame.new(centerX, cursor.HazardY - 1.5, centerZ),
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
-- 4 UNIQUE SPEED RUN 4 STAGE BLUEPRINTS
-- =============================================================================
local BLUEPRINTS: { [string]: { SegmentSpec } } = {
	GrassyKapustochkaHills = {
		{ Kind = "WideRamp", Width = 24, Length = 42, DeltaY = 10, SpeedPad = true },
		{
			Kind = "MomentumGap",
			Width = 22,
			Length = 30,
			DeltaY = 0,
			GapMultiplier = 1.2,
			HasKapustochkaArc = true,
		},
		{
			Kind = "CurveSection",
			Width = 20,
			Length = 76,
			TurnDegrees = 32,
			Steps = 5,
			HasItemBox = true,
		},
		{ Kind = "CheckpointDeck", Width = 24, Length = 22 },
		{ Kind = "WideRamp", Width = 20, Length = 36, DeltaY = -8, SpeedPad = true },
		{ Kind = "SplitBeam", Length = 52 },
		{
			Kind = "CurveSection",
			Width = 20,
			Length = 72,
			TurnDegrees = -32,
			Steps = 5,
			HasItemBox = true,
		},
		{ Kind = "CheckpointDeck", Width = 24, Length = 22 },
		{
			Kind = "MomentumGap",
			Width = 22,
			Length = 28,
			DeltaY = 12,
			BouncePad = true,
			HasKapustochkaArc = true,
			IsGoldenArc = true,
		},
		{
			Kind = "WideRamp",
			Width = 22,
			Length = 40,
			DeltaY = 8,
			SpeedPad = true,
			HasItemBox = true,
		},
		{
			Kind = "MomentumGap",
			Width = 24,
			Length = 28,
			DeltaY = 0,
			GapMultiplier = 1.25,
			HasKapustochkaArc = true,
		},
	},
	SlavicDesertCanyon = {
		{ Kind = "WideRamp", Width = 22, Length = 38, DeltaY = 12, SpeedPad = true },
		{
			Kind = "CurveSection",
			Width = 20,
			Length = 74,
			TurnDegrees = -36,
			Steps = 5,
			HasItemBox = true,
		},
		{
			Kind = "MomentumGap",
			Width = 20,
			Length = 28,
			DeltaY = -4,
			GapMultiplier = 1.2,
			HasKapustochkaArc = true,
		},
		{ Kind = "CheckpointDeck", Width = 24, Length = 22 },
		{ Kind = "MovingBridge", HasKapustochkaArc = true },
		{ Kind = "SplitBeam", Length = 56 },
		{
			Kind = "CurveSection",
			Width = 20,
			Length = 74,
			TurnDegrees = 36,
			Steps = 5,
			HasItemBox = true,
		},
		{ Kind = "CheckpointDeck", Width = 24, Length = 22 },
		{
			Kind = "MomentumGap",
			Width = 20,
			Length = 28,
			DeltaY = 14,
			BouncePad = true,
			HasKapustochkaArc = true,
			IsGoldenArc = true,
		},
		{ Kind = "WideRamp", Width = 20, Length = 38, DeltaY = 10, SpeedPad = true },
		{
			Kind = "MomentumGap",
			Width = 22,
			Length = 28,
			DeltaY = 0,
			GapMultiplier = 1.3,
			HasKapustochkaArc = true,
		},
	},
	CabbageAcidFactory = {
		{ Kind = "WideRamp", Width = 20, Length = 38, DeltaY = 10, SpeedPad = true },
		{ Kind = "SplitBeam", Length = 58 },
		{
			Kind = "CurveSection",
			Width = 18,
			Length = 72,
			TurnDegrees = 38,
			Steps = 5,
			HasItemBox = true,
		},
		{ Kind = "CheckpointDeck", Width = 22, Length = 22 },
		{ Kind = "MovingBridge", HasKapustochkaArc = true, IsGoldenArc = true },
		{ Kind = "WideRamp", Width = 18, Length = 38, DeltaY = -10, SpeedPad = true },
		{
			Kind = "MomentumGap",
			Width = 18,
			Length = 26,
			DeltaY = 0,
			GapMultiplier = 1.3,
			HasKapustochkaArc = true,
		},
		{
			Kind = "CurveSection",
			Width = 18,
			Length = 72,
			TurnDegrees = -38,
			Steps = 5,
			HasItemBox = true,
		},
		{ Kind = "CheckpointDeck", Width = 22, Length = 22 },
		{
			Kind = "MomentumGap",
			Width = 20,
			Length = 26,
			DeltaY = 14,
			BouncePad = true,
			HasKapustochkaArc = true,
			IsGoldenArc = true,
		},
		{ Kind = "WideRamp", Width = 20, Length = 36, DeltaY = 10, SpeedPad = true },
	},
	PatrikDarkVoid = {
		{ Kind = "WideRamp", Width = 20, Length = 42, DeltaY = 14, SpeedPad = true },
		{
			Kind = "MomentumGap",
			Width = 18,
			Length = 28,
			DeltaY = 0,
			GapMultiplier = 1.35,
			HasKapustochkaArc = true,
		},
		{
			Kind = "CurveSection",
			Width = 18,
			Length = 76,
			TurnDegrees = -40,
			Steps = 5,
			HasItemBox = true,
		},
		{ Kind = "CheckpointDeck", Width = 22, Length = 22 },
		{ Kind = "SplitBeam", Length = 62 },
		{ Kind = "MovingBridge", HasKapustochkaArc = true, IsGoldenArc = true },
		{
			Kind = "CurveSection",
			Width = 18,
			Length = 76,
			TurnDegrees = 40,
			Steps = 5,
			HasItemBox = true,
		},
		{ Kind = "CheckpointDeck", Width = 22, Length = 22 },
		{ Kind = "WideRamp", Width = 18, Length = 40, DeltaY = -12, SpeedPad = true },
		{
			Kind = "MomentumGap",
			Width = 20,
			Length = 28,
			DeltaY = 16,
			BouncePad = true,
			HasKapustochkaArc = true,
			IsGoldenArc = true,
		},
		{ Kind = "WideRamp", Width = 20, Length = 40, DeltaY = 12, SpeedPad = true },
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

-- Hybrid Studio-First Check: NEVER overwrite handcrafted maps placed in ServerStorage/Worlds/<WorldId>!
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

	-- 1) Prioritize handcrafted Studio maps in ServerStorage/Worlds/<WorldId>
	if tryLoadHandcraftedMap(biome, worldsFolder) then
		return
	end

	-- 2) Otherwise generate a grounded Speed Run 4 macro course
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
		Yaw = 0,
		CourseLength = 0,
		HazardY = hazardY,
		BottomY = hazardY - CLIFF_DEPTH_BELOW_HAZARD,
		Biome = biome,
		WorldFolder = worldFolder,
		CourseFolder = courseFolder,
		PropsFolder = propsFolder,
		CollectiblesFolder = collectiblesFolder,
		CheckpointCount = 0,
		CoinCount = 0,
		BoxCount = 0,
		KapustochkaCount = 0,
		MovingCount = 0,
		MinX = origin.X - 40,
		MaxX = origin.X + 40,
		MinZ = origin.Z - 40,
		MaxZ = origin.Z + 40,
	}

	buildStartPlatform(cursor)

	local blueprint = BLUEPRINTS[biome.Id] or BLUEPRINTS.GrassyKapustochkaHills
	for idx, spec in blueprint do
		if spec.Kind == "WideRamp" then
			buildWideRamp(cursor, spec)
		elseif spec.Kind == "MomentumGap" then
			buildMomentumGap(cursor, spec)
		elseif spec.Kind == "CurveSection" then
			buildCurveSection(cursor, spec)
		elseif spec.Kind == "SplitBeam" then
			buildSplitBeam(cursor, spec)
		elseif spec.Kind == "CheckpointDeck" then
			buildCheckpointDeck(cursor, spec)
		elseif spec.Kind == "MovingBridge" then
			buildMovingBridge(cursor, spec)
		end

		-- Flank course with grounded monumental biome landmarks (non-collidable vista props)
		local rightVec = rightFromYaw(cursor.Yaw)
		local lateralDist = 36 + (idx % 3) * 8
		local sideSign = if (idx % 2) == 0 then 1 else -1
		spawnBiomeLandmark(cursor, cursor.Pos + rightVec * (sideSign * lateralDist), sideSign, idx)
	end

	buildFinishIsland(cursor)
	buildBiomeBossTrack(cursor)
	buildBiomeHorizonVistas(cursor)
	buildHazardFloor(cursor)
end

local SpeedRunMapBuilder: Types.ModuleLifecycle = {
	Order = 19,
}

function SpeedRunMapBuilder.Init()
	if initialized then
		return
	end
	initialized = true

	local worldsFolder = getOrCreateWorldsFolder()
	for _, biome in BiomeConfig.List do
		buildBiomeStage(biome, worldsFolder)
	end
end

return table.freeze(SpeedRunMapBuilder)
