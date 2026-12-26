--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

local LOBBY_ORIGIN = Vector3.new(0, 0, 0)
local ISLAND_SIZE = Vector3.new(164, 3.6, 164)

local initialized = false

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
	Material: Enum.Material?,
	CanCollide: boolean?,
	CanQuery: boolean?,
	Parent: Instance,
}): WedgePart
	local wedge = Instance.new("WedgePart")
	wedge.Name = props.Name
	wedge.Size = props.Size
	wedge.CFrame = props.CFrame
	wedge.Color = props.Color
	wedge.Material = props.Material or Enum.Material.SmoothPlastic
	wedge.Anchored = true
	wedge.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	wedge.CanQuery = if props.CanQuery ~= nil then props.CanQuery else true
	wedge.TopSurface = Enum.SurfaceType.Smooth
	wedge.BottomSurface = Enum.SurfaceType.Smooth
	wedge.Parent = props.Parent
	return wedge
end

local function addSelectionOutline(part: BasePart, color: Color3)
	local box = Instance.new("SelectionBox")
	box.Name = "VoidOutline"
	box.Adornee = part
	box.Color3 = color
	box.LineThickness = 0.08
	box.SurfaceTransparency = 1
	box.Parent = part
end

local function addBillboardSign(
	parent: BasePart,
	title: string,
	subtitle: string,
	accentColor: Color3,
	studsOffset: Vector3
)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "SignGui"
	billboard.Size = UDim2.fromScale(12.5, 3.4)
	billboard.StudsOffset = studsOffset
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 100
	billboard.Parent = parent

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
	card.BackgroundTransparency = 0.12
	card.BorderSizePixel = 0
	card.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = accentColor
	stroke.Thickness = 2.5
	stroke.Parent = card

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.Size = UDim2.new(1, -12, 0.56, 0)
	titleLabel.Position = UDim2.fromOffset(6, 4)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.FredokaOne
	titleLabel.Text = title
	titleLabel.TextColor3 = accentColor
	titleLabel.TextScaled = true
	titleLabel.Parent = card

	local subLabel = Instance.new("TextLabel")
	subLabel.Name = "Subtitle"
	subLabel.Size = UDim2.new(1, -12, 0.36, 0)
	subLabel.Position = UDim2.new(0, 6, 0.58, 0)
	subLabel.BackgroundTransparency = 1
	subLabel.Font = Enum.Font.GothamBold
	subLabel.Text = subtitle
	subLabel.TextColor3 = Color3.fromRGB(235, 242, 252)
	subLabel.TextScaled = true
	subLabel.Parent = card
end

local function buildStylizedTree(parent: Instance, pos: Vector3, scale: number, leafColor: Color3)
	local trunkH = 10.5 * scale
	local woodCol = Color3.fromRGB(68, 44, 28)
	local darkPine = leafColor:Lerp(Color3.fromRGB(14, 34, 26), 0.55)
	local midPine = leafColor:Lerp(Color3.fromRGB(22, 54, 38), 0.35)
	local frostTip = midPine:Lerp(Color3.fromRGB(162, 194, 212), 0.24)

	-- Flared wooden root buttresses gripping the terrain
	for i = 0, 3 do
		local ang = math.rad(i * 90 + 20)
		createWedge({
			Name = "LobbyTreeRoot",
			Size = Vector3.new(1.3 * scale, 2.8 * scale, 2.8 * scale),
			CFrame = CFrame.new(pos + Vector3.new(0, 1.3 * scale, 0))
				* CFrame.Angles(0, ang, 0)
				* CFrame.new(0, 0, -1.6 * scale),
			Color = woodCol:Lerp(Color3.fromRGB(44, 28, 18), 0.25),
			Material = Enum.Material.Wood,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
	end

	-- Tapered dark-bark trunk
	createPart({
		Name = "LobbyTreeTrunkLower",
		Size = Vector3.new(2.3 * scale, trunkH * 0.65, 2.3 * scale),
		CFrame = CFrame.new(pos + Vector3.new(0, trunkH * 0.325, 0)),
		Color = woodCol,
		Material = Enum.Material.Wood,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	createPart({
		Name = "LobbyTreeTrunkUpper",
		Size = Vector3.new(1.5 * scale, trunkH * 0.65, 1.5 * scale),
		CFrame = CFrame.new(pos + Vector3.new(0, trunkH * 0.72, 0)),
		Color = woodCol,
		Material = Enum.Material.Wood,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})

	-- Multi-tiered sloped stylized conifer pine boughs (4-sided pitched wedge skirts!)
	local tierSpecs = {
		{ Y = trunkH * 0.56, R = 6.4, H = 5.4, Yaw = 12, Col = darkPine },
		{ Y = trunkH * 0.88, R = 5.2, H = 5.0, Yaw = 56, Col = midPine },
		{ Y = trunkH * 1.18, R = 3.9, H = 4.6, Yaw = 24, Col = midPine:Lerp(frostTip, 0.25) },
		{ Y = trunkH * 1.46, R = 2.5, H = 4.2, Yaw = 68, Col = frostTip },
	}
	for idx, tier in tierSpecs do
		local tierBase = pos + Vector3.new(0, tier.Y, 0)
		for side = 0, 3 do
			local ang = math.rad(tier.Yaw + side * 90)
			createWedge({
				Name = string.format("LobbyPineSkirt_%d_%d", idx, side),
				Size = Vector3.new(tier.R * 1.45 * scale, tier.H * scale, tier.R * scale),
				CFrame = CFrame.new(tierBase + Vector3.new(0, tier.H * 0.5 * scale, 0))
					* CFrame.Angles(0, ang, 0)
					* CFrame.new(0, 0, -tier.R * 0.5 * scale),
				Color = tier.Col,
				Material = Enum.Material.Slate,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
		end
	end
end

local function buildLampPost(parent: Instance, pos: Vector3, yawDeg: number?): Vector3
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg or 0), 0)
	local timber = Color3.fromRGB(78, 50, 32)
	local iron = Color3.fromRGB(40, 44, 54)

	-- Stepped stone plinth base
	createPart({
		Name = "LampStoneBase",
		Size = Vector3.new(2.4, 1.2, 2.4),
		CFrame = cf * CFrame.new(0, 0.6, 0),
		Color = Color3.fromRGB(76, 82, 96),
		Material = Enum.Material.Cobblestone,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	-- Heavy rustic timber beam
	createPart({
		Name = "LampTimberPole",
		Size = Vector3.new(0.95, 11.2, 0.95),
		CFrame = cf * CFrame.new(0, 6.2, 0),
		Color = timber,
		Material = Enum.Material.Wood,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	-- Overhanging wooden crossarm & diagonal knee brace
	createPart({
		Name = "LampCrossarm",
		Size = Vector3.new(0.7, 0.75, 4.4),
		CFrame = cf * CFrame.new(0, 11.1, 1.4),
		Color = timber,
		Material = Enum.Material.Wood,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	createWedge({
		Name = "LampBrace",
		Size = Vector3.new(0.55, 2.1, 2.1),
		CFrame = cf * CFrame.new(0, 9.75, 1.25) * CFrame.Angles(math.rad(180), 0, 0),
		Color = timber:Lerp(Color3.fromRGB(48, 30, 18), 0.2),
		Material = Enum.Material.Wood,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	-- Decorative festive Slavic crimson & gold pennants hanging beside the lantern
	createPart({
		Name = "LampPennantA",
		Size = Vector3.new(0.18, 2.6, 1.05),
		CFrame = cf * CFrame.new(0.42, 9.45, 0.85) * CFrame.Angles(0, 0, math.rad(4)),
		Color = Color3.fromRGB(178, 36, 44),
		Material = Enum.Material.Fabric,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	createPart({
		Name = "LampPennantB",
		Size = Vector3.new(0.18, 2.2, 0.95),
		CFrame = cf * CFrame.new(-0.42, 9.65, 1.75) * CFrame.Angles(0, 0, math.rad(-4)),
		Color = Color3.fromRGB(224, 174, 58),
		Material = Enum.Material.Fabric,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	-- Hanging wrought-iron lantern cage + glowing amber glass core
	createPart({
		Name = "LampChain",
		Size = Vector3.new(0.22, 1.1, 0.22),
		CFrame = cf * CFrame.new(0, 10.35, 3.1),
		Color = iron,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	createPart({
		Name = "LampCap",
		Size = Vector3.new(1.75, 0.45, 1.75),
		CFrame = cf * CFrame.new(0, 9.75, 3.1),
		Color = iron,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	local lantern = createPart({
		Name = "LampGlow",
		Size = Vector3.new(1.3, 1.7, 1.3),
		CFrame = cf * CFrame.new(0, 8.8, 3.1),
		Color = Color3.fromRGB(255, 206, 112),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	lantern.CastShadow = false
	createPart({
		Name = "LampBottomCap",
		Size = Vector3.new(1.5, 0.32, 1.5),
		CFrame = cf * CFrame.new(0, 7.85, 3.1),
		Color = iron,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 196, 108)
	light.Brightness = 1.05
	light.Range = 22
	light.Shadows = false
	light.Parent = lantern

	return (cf * CFrame.new(0, 11.4, 0)).Position
end

-- Catenary festoon string lights draped overhead between posts, stalls & giant trees
local function buildStringLights(
	parent: Instance,
	pointA: Vector3,
	pointB: Vector3,
	sag: number,
	bulbCount: number
)
	local bulbPalette = {
		Color3.fromRGB(255, 196, 78), -- warm lantern gold
		Color3.fromRGB(245, 118, 56), -- cozy hearth amber
		Color3.fromRGB(92, 224, 118), -- kapustochka emerald glow
		Color3.fromRGB(255, 222, 134), -- warm candlelight
		Color3.fromRGB(238, 82, 74), -- warm berry crimson
	}

	local segments = bulbCount + 1
	local prevPos = pointA
	for i = 1, segments do
		local t = i / segments
		local nextPos = pointA:Lerp(pointB, t) - Vector3.new(0, 4 * t * (1 - t) * sag, 0)
		local segVec = nextPos - prevPos
		local segLen = segVec.Magnitude
		if segLen > 0.1 then
			local mid = (prevPos + nextPos) * 0.5
			local wire = createPart({
				Name = "FestoonWire",
				Size = Vector3.new(0.12, 0.12, segLen + 0.08),
				CFrame = CFrame.lookAt(mid, nextPos),
				Color = Color3.fromRGB(28, 30, 36),
				Material = Enum.Material.Metal,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
			wire.CastShadow = false
		end

		if i <= bulbCount then
			local col = bulbPalette[((i - 1) % #bulbPalette) + 1]
			local bulb = createPart({
				Name = "FestoonBulb",
				Size = Vector3.new(0.48, 0.48, 0.48),
				CFrame = CFrame.new(nextPos - Vector3.new(0, 0.34, 0)),
				Color = col,
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
			bulb.CastShadow = false
			-- Subtle warm ambient pool at the center of the catenary arc (zero floor blowout)
			if i == math.ceil(bulbCount * 0.5) then
				local glow = Instance.new("PointLight")
				glow.Color = Color3.fromRGB(255, 198, 118)
				glow.Brightness = 0.42
				glow.Range = 16
				glow.Shadows = false
				glow.Parent = bulb
			end
		end
		prevPos = nextPos
	end
end

-- Handcrafted wooden barrels & Kapustochka market crates for environmental storytelling
local function buildBarrelAndCrateCluster(parent: Instance, centerPos: Vector3, yawDeg: number)
	local cf = CFrame.new(centerPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local barrelWood = Color3.fromRGB(98, 62, 38)
	local crateWood = Color3.fromRGB(132, 88, 52)
	local iron = Color3.fromRGB(46, 50, 58)

	local barrelOffsets = {
		Vector3.new(-1.8, 0, 0.5),
		Vector3.new(-0.3, 0, -1.2),
	}
	for _, off in barrelOffsets do
		createPart({
			Name = "WoodenBarrel",
			Size = Vector3.new(3.1, 2.3, 2.3),
			CFrame = cf
				* CFrame.new(off + Vector3.new(0, 1.55, 0))
				* CFrame.Angles(0, 0, math.rad(90)),
			Color = barrelWood,
			Material = Enum.Material.Wood,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
		for _, bandY in { 0.85, 2.25 } do
			createPart({
				Name = "BarrelIronBand",
				Size = Vector3.new(0.24, 2.42, 2.42),
				CFrame = cf
					* CFrame.new(off + Vector3.new(0, bandY, 0))
					* CFrame.Angles(0, 0, math.rad(90)),
				Color = iron,
				Material = Enum.Material.Metal,
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
		end
	end

	-- Wooden crate brimming with fresh green Kapustochka cabbages
	createPart({
		Name = "MarketCrate",
		Size = Vector3.new(3.2, 2.4, 3.2),
		CFrame = cf * CFrame.new(2.0, 1.2, 0.3) * CFrame.Angles(0, math.rad(14), 0),
		Color = crateWood,
		Material = Enum.Material.WoodPlanks,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	for idx, cOff in
		{
			Vector3.new(1.5, 2.65, 0.1),
			Vector3.new(2.5, 2.6, 0.55),
			Vector3.new(2.05, 2.95, -0.3),
		}
	do
		createPart({
			Name = "CrateKapustochka_" .. tostring(idx),
			Size = Vector3.new(1.25, 1.15, 1.25),
			CFrame = cf * CFrame.new(cOff),
			Color = if idx == 3 then Color3.fromRGB(98, 224, 96) else Color3.fromRGB(72, 192, 78),
			Material = Enum.Material.LeafyGrass,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
	end
end

-- Layered stepped rocky cliff outcrops framing the Lobby island corners & vista bluffs
local function buildSteppedRockOutcrop(
	parent: Instance,
	centerPos: Vector3,
	baseSize: Vector3,
	tiers: number,
	yawDeg: number
)
	local rockCol = Color3.fromRGB(76, 84, 102)
	local mossCol = Color3.fromRGB(64, 148, 68)
	local curY = 0
	for t = 1, tiers do
		local ratio = 1 - (t - 1) * 0.24
		local tierH = baseSize.Y * (0.48 - (t - 1) * 0.06)
		local tierW = baseSize.X * ratio
		local tierD = baseSize.Z * ratio
		local cf = CFrame.new(
			centerPos + Vector3.new((t - 1) * 1.4, curY + tierH * 0.5, -(t - 1) * 1.1)
		) * CFrame.Angles(0, math.rad(yawDeg + (t - 1) * 18), 0)
		createPart({
			Name = "SteppedRockTier_" .. tostring(t),
			Size = Vector3.new(tierW, tierH, tierD),
			CFrame = cf,
			Color = rockCol:Lerp(Color3.fromRGB(112, 122, 142), (t - 1) * 0.14),
			Material = Enum.Material.Rock,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
		createPart({
			Name = "SteppedRockCap_" .. tostring(t),
			Size = Vector3.new(tierW + 0.5, 0.75, tierD + 0.5),
			CFrame = cf * CFrame.new(0, tierH * 0.5 + 0.35, 0),
			Color = mossCol:Lerp(Color3.fromRGB(88, 174, 84), (t - 1) * 0.2),
			Material = Enum.Material.LeafyGrass,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
		curY += tierH
	end
end

-- Weathered wooden timber boardwalk / pier with heavy crossbeams, pilings & dock ladder
local function buildTimberBoardwalk(
	parent: Instance,
	centerPos: Vector3,
	width: number,
	length: number,
	withPilings: boolean
)
	local deckWood = Color3.fromRGB(112, 74, 46)
	local beamWood = Color3.fromRGB(72, 46, 28)

	-- Main timber plank deck
	createPart({
		Name = "TimberBoardwalkDeck",
		Size = Vector3.new(width, 0.65, length),
		CFrame = CFrame.new(centerPos + Vector3.new(0, 0.14, 0)),
		Color = deckWood,
		Material = Enum.Material.WoodPlanks,
		Parent = parent,
	})
	-- Chunky dark-timber side stringer beams
	for _, side in { -1, 1 } do
		createPart({
			Name = "TimberEdgeBeam",
			Size = Vector3.new(1.15, 0.95, length + 0.4),
			CFrame = CFrame.new(centerPos + Vector3.new(side * (width * 0.5 - 0.55), 0.28, 0)),
			Color = beamWood,
			Material = Enum.Material.Wood,
			Parent = parent,
		})
	end
	-- Recessed crossbeam ribs & mooring posts along the length
	local stepZ = 10
	local halfL = length * 0.5
	local zOff = -halfL + 4
	while zOff <= halfL - 3 do
		createPart({
			Name = "TimberCrossBeam",
			Size = Vector3.new(width + 0.8, 0.72, 0.95),
			CFrame = CFrame.new(centerPos + Vector3.new(0, -0.05, zOff)),
			Color = beamWood,
			Material = Enum.Material.Wood,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
		if withPilings then
			for _, side in { -1, 1 } do
				createPart({
					Name = "DockPiling",
					Size = Vector3.new(1.5, 28, 1.5),
					CFrame = CFrame.new(
						centerPos + Vector3.new(side * (width * 0.5 + 0.35), -11.8, zOff)
					),
					Color = beamWood:Lerp(Color3.fromRGB(46, 32, 22), 0.25),
					Material = Enum.Material.Wood,
					CanCollide = false,
					CanQuery = false,
					Parent = parent,
				})
			end
		end
		zOff += stepZ
	end
end

-- Cozy background silhouette lodge (Patrik's Grand Kapustochka Timber Lodge) overlooking the North ridge
local function buildPatrikLodgeLandmark(parent: Instance, centerPos: Vector3, yawDeg: number)
	local cf = CFrame.new(centerPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local brickCol = Color3.fromRGB(132, 68, 54)
	local timberCol = Color3.fromRGB(68, 44, 28)
	local roofCol = Color3.fromRGB(44, 52, 68)
	local warmGlow = Color3.fromRGB(255, 212, 122)

	-- Stepped stone foundation bluff plunging to ocean
	createPart({
		Name = "LodgeStoneBluff",
		Size = Vector3.new(44, 34, 30),
		CFrame = cf * CFrame.new(0, -17, 0),
		Color = Color3.fromRGB(70, 78, 94),
		Material = Enum.Material.Rock,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	-- Main brick & half-timbered lodge body
	createPart({
		Name = "LodgeLowerBrick",
		Size = Vector3.new(36, 10, 22),
		CFrame = cf * CFrame.new(0, 5, 0),
		Color = brickCol,
		Material = Enum.Material.Brick,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	createPart({
		Name = "LodgeUpperTimber",
		Size = Vector3.new(38, 8.5, 23.5),
		CFrame = cf * CFrame.new(0, 14.2, 0),
		Color = Color3.fromRGB(118, 82, 54),
		Material = Enum.Material.WoodPlanks,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	-- Heavy dark-timber structural crossbeams & corner posts
	for _, xOff in { -18.8, -6.5, 6.5, 18.8 } do
		createPart({
			Name = "LodgeTimberPost",
			Size = Vector3.new(1.4, 19, 1.4),
			CFrame = cf * CFrame.new(xOff, 9.5, 11.4),
			Color = timberCol,
			Material = Enum.Material.Wood,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
	end
	createPart({
		Name = "LodgeMidBeam",
		Size = Vector3.new(39.4, 1.4, 24.4),
		CFrame = cf * CFrame.new(0, 10.0, 0),
		Color = timberCol,
		Material = Enum.Material.Wood,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	-- Pitched overhanging gabled roof (two WedgePart slopes)
	createWedge({
		Name = "LodgeRoofFront",
		Size = Vector3.new(42, 10.5, 14.5),
		CFrame = cf * CFrame.new(0, 23.6, 7.25) * CFrame.Angles(0, math.pi, 0),
		Color = roofCol,
		Material = Enum.Material.Slate,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	createWedge({
		Name = "LodgeRoofBack",
		Size = Vector3.new(42, 10.5, 14.5),
		CFrame = cf * CFrame.new(0, 23.6, -7.25),
		Color = roofCol,
		Material = Enum.Material.Slate,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	-- Glowing warm mullioned windows along upper & lower stories
	for _, xWin in { -12.5, 0, 12.5 } do
		for _, yWin in { 5.4, 14.2 } do
			local win = createPart({
				Name = "LodgeWarmWindow",
				Size = Vector3.new(5.2, 3.6, 0.5),
				CFrame = cf * CFrame.new(xWin, yWin, 11.75),
				Color = warmGlow,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
			win.CastShadow = false
			-- Window cross mullions
			createPart({
				Name = "WindowMullionV",
				Size = Vector3.new(0.32, 3.8, 0.72),
				CFrame = cf * CFrame.new(xWin, yWin, 11.82),
				Color = timberCol,
				Material = Enum.Material.Wood,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
			createPart({
				Name = "WindowMullionH",
				Size = Vector3.new(5.4, 0.32, 0.72),
				CFrame = cf * CFrame.new(xWin, yWin, 11.82),
				Color = timberCol,
				Material = Enum.Material.Wood,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
		end
	end
	-- Stone chimney with cozy drifting twilight smoke
	local chimney = createPart({
		Name = "LodgeChimney",
		Size = Vector3.new(4.2, 13.5, 4.2),
		CFrame = cf * CFrame.new(13.5, 28.5, -2.5),
		Color = Color3.fromRGB(84, 88, 98),
		Material = Enum.Material.Cobblestone,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "ChimneySmoke"
	smoke.Color = ColorSequence.new(Color3.fromRGB(205, 214, 232))
	smoke.Rate = 4
	smoke.Speed = NumberRange.new(3.5, 5.5)
	smoke.Lifetime = NumberRange.new(4.5, 6.5)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.SpreadAngle = Vector2.new(14, 14)
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.4),
		NumberSequenceKeypoint.new(1, 5.5),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Parent = chimney
end

-- Dramatic distant twilight mountain spires & rocky islets framing the horizon fog
local function buildDistantHorizonSpires(parent: Instance)
	local spireSpecs = {
		{ Pos = Vector3.new(-155, -24, -145), W = 32, H = 128, Yaw = 15 },
		{ Pos = Vector3.new(-112, -24, -172), W = 24, H = 96, Yaw = 40 },
		{ Pos = Vector3.new(118, -24, -168), W = 28, H = 118, Yaw = -22 },
		{ Pos = Vector3.new(162, -24, -134), W = 34, H = 136, Yaw = 12 },
		{ Pos = Vector3.new(-188, -24, -12), W = 30, H = 104, Yaw = 52 },
		{ Pos = Vector3.new(186, -24, 14), W = 32, H = 112, Yaw = -35 },
		{ Pos = Vector3.new(-152, -24, 142), W = 28, H = 94, Yaw = 28 },
		{ Pos = Vector3.new(148, -24, 152), W = 26, H = 88, Yaw = -18 },
		{ Pos = Vector3.new(0, -24, -196), W = 38, H = 148, Yaw = 6 },
	}
	for idx, sp in spireSpecs do
		local spireCol =
			Color3.fromRGB(64 + (idx % 3) * 10, 82 + (idx % 3) * 12, 128 + (idx % 3) * 14)
		local cf = CFrame.new(LOBBY_ORIGIN + sp.Pos + Vector3.new(0, sp.H * 0.5, 0))
			* CFrame.Angles(0, math.rad(sp.Yaw), 0)
		createWedge({
			Name = "HorizonSpireA_" .. tostring(idx),
			Size = Vector3.new(sp.W, sp.H, sp.W * 0.72),
			CFrame = cf * CFrame.new(0, 0, -sp.W * 0.36),
			Color = spireCol,
			Material = Enum.Material.Slate,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
		createWedge({
			Name = "HorizonSpireB_" .. tostring(idx),
			Size = Vector3.new(sp.W, sp.H, sp.W * 0.72),
			CFrame = cf * CFrame.new(0, 0, sp.W * 0.36) * CFrame.Angles(0, math.pi, 0),
			Color = spireCol:Lerp(Color3.fromRGB(40, 52, 86), 0.25),
			Material = Enum.Material.Slate,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
	end
end

-- Iconic Vintage Slavic Sofa Monument placed behind Standing Patrik as a fun lore landmark!
local function buildPatrikSofaMonument(parent: Instance, centerPos: Vector3)
	local cf = CFrame.new(centerPos)
	local burgundy = Color3.fromRGB(132, 42, 48)
	local goldTrim = Color3.fromRGB(218, 174, 78)
	local woodDark = Color3.fromRGB(78, 48, 30)

	-- Raised wooden plinth
	createPart({
		Name = "SofaPlinth",
		Size = Vector3.new(13, 0.8, 6.2),
		CFrame = cf * CFrame.new(0, 0.4, 0),
		Color = woodDark,
		Material = Enum.Material.WoodPlanks,
		Parent = parent,
	})
	-- Vintage burgundy cushioned seat & tall patterned backrest
	createPart({
		Name = "SofaSeat",
		Size = Vector3.new(10.5, 2.0, 4.4),
		CFrame = cf * CFrame.new(0, 1.8, 0.2),
		Color = burgundy,
		Material = Enum.Material.Fabric,
		Parent = parent,
	})
	createPart({
		Name = "SofaBackrest",
		Size = Vector3.new(10.5, 3.8, 1.3),
		CFrame = cf * CFrame.new(0, 3.9, -1.5),
		Color = burgundy,
		Material = Enum.Material.Fabric,
		Parent = parent,
	})
	-- Carved armrests & Slavic gold accent trim
	createPart({
		Name = "SofaArmL",
		Size = Vector3.new(1.5, 2.8, 4.6),
		CFrame = cf * CFrame.new(-5.5, 2.6, 0.1),
		Color = burgundy:Lerp(woodDark, 0.25),
		Material = Enum.Material.Fabric,
		Parent = parent,
	})
	createPart({
		Name = "SofaArmR",
		Size = Vector3.new(1.5, 2.8, 4.6),
		CFrame = cf * CFrame.new(5.5, 2.6, 0.1),
		Color = burgundy:Lerp(woodDark, 0.25),
		Material = Enum.Material.Fabric,
		Parent = parent,
	})
	createPart({
		Name = "SofaGoldTrim",
		Size = Vector3.new(10.8, 0.45, 0.35),
		CFrame = cf * CFrame.new(0, 5.95, -1.5),
		Color = goldTrim,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = parent,
	})
	-- Giant stylized Kapustochka resting on the sofa (since Patrik prefers standing!)
	createPart({
		Name = "SofaKapustochkaProp",
		Size = Vector3.new(2.2, 2.0, 2.2),
		CFrame = cf * CFrame.new(2.4, 3.6, 0.4),
		Color = Color3.fromRGB(82, 212, 86),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		Parent = parent,
	})
end

local function buildBiomePortalArch(
	decorFolder: Instance,
	centerPos: Vector3,
	width: number,
	height: number,
	frameColor: Color3,
	frameMat: Enum.Material,
	accentColor: Color3,
	namePrefix: string,
	useVoidOutline: boolean?
)
	local halfWidth = width * 0.5 + 1.4
	local leftP = createPart({
		Name = namePrefix .. "_LeftPillar",
		Size = Vector3.new(2.8, height, 3.4),
		CFrame = CFrame.new(centerPos + Vector3.new(-halfWidth, height * 0.5, 0)),
		Color = frameColor,
		Material = frameMat,
		Parent = decorFolder,
	})
	local rightP = createPart({
		Name = namePrefix .. "_RightPillar",
		Size = Vector3.new(2.8, height, 3.4),
		CFrame = CFrame.new(centerPos + Vector3.new(halfWidth, height * 0.5, 0)),
		Color = frameColor,
		Material = frameMat,
		Parent = decorFolder,
	})
	local topB = createPart({
		Name = namePrefix .. "_TopBeam",
		Size = Vector3.new(width + 5.8, 2.8, 4.0),
		CFrame = CFrame.new(centerPos + Vector3.new(0, height + 1.4, 0)),
		Color = frameColor,
		Material = frameMat,
		Parent = decorFolder,
	})
	createPart({
		Name = namePrefix .. "_AccentStrip",
		Size = Vector3.new(width + 2.0, 0.65, 4.3),
		CFrame = CFrame.new(centerPos + Vector3.new(0, height + 1.4, 0)),
		Color = accentColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = decorFolder,
	})
	if useVoidOutline then
		addSelectionOutline(leftP, Color3.fromRGB(210, 248, 255))
		addSelectionOutline(rightP, Color3.fromRGB(210, 248, 255))
		addSelectionOutline(topB, Color3.fromRGB(210, 248, 255))
	end
end

local function buildShopKiosk(
	lobbyFolder: Instance,
	decorFolder: Instance,
	name: string,
	tagName: string,
	position: Vector3,
	facingAngleY: number,
	accentColor: Color3,
	title: string,
	subtitle: string,
	promptAction: string,
	promptObject: string
): Part
	local baseCf = CFrame.new(position) * CFrame.Angles(0, math.rad(facingAngleY), 0)
	local darkTimber = Color3.fromRGB(76, 48, 30)
	local plankCol = Color3.fromRGB(122, 82, 50)
	local roofDark = Color3.fromRGB(44, 50, 64)

	-- Stepped cobblestone foundation + timber floor deck
	createPart({
		Name = name .. "_Base",
		Size = Vector3.new(14.4, 1.1, 11.8),
		CFrame = baseCf * CFrame.new(0, 0.55, 0),
		Color = Color3.fromRGB(82, 88, 102),
		Material = Enum.Material.Cobblestone,
		Parent = decorFolder,
	})
	createPart({
		Name = name .. "_FloorDeck",
		Size = Vector3.new(13.2, 0.35, 10.6),
		CFrame = baseCf * CFrame.new(0, 1.15, 0),
		Color = plankCol,
		Material = Enum.Material.WoodPlanks,
		Parent = decorFolder,
	})

	-- 4 heavy dark-timber corner posts + diagonal knee braces
	for _, xOff in { -5.8, 5.8 } do
		for _, zOff in { -4.4, 3.8 } do
			createPart({
				Name = name .. "_Post",
				Size = Vector3.new(1.15, 8.8, 1.15),
				CFrame = baseCf * CFrame.new(xOff, 5.5, zOff),
				Color = darkTimber,
				Material = Enum.Material.Wood,
				Parent = decorFolder,
			})
		end
	end
	-- Top header beam + front awning valence
	createPart({
		Name = name .. "_HeaderBeam",
		Size = Vector3.new(13.2, 0.95, 1.25),
		CFrame = baseCf * CFrame.new(0, 9.6, 3.8),
		Color = darkTimber,
		Material = Enum.Material.Wood,
		Parent = decorFolder,
	})
	createPart({
		Name = name .. "_AccentBanner",
		Size = Vector3.new(11.2, 0.6, 0.45),
		CFrame = baseCf * CFrame.new(0, 9.6, 4.45),
		Color = accentColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = decorFolder,
	})

	-- Cozy rustic brick/wood back wall with warm glowing mullioned cabin window!
	createPart({
		Name = name .. "_BackWall",
		Size = Vector3.new(12.2, 8.4, 1.0),
		CFrame = baseCf * CFrame.new(0, 5.3, -4.4),
		Color = Color3.fromRGB(118, 66, 52),
		Material = Enum.Material.Brick,
		Parent = decorFolder,
	})
	local windowGlow = createPart({
		Name = name .. "_WarmWindow",
		Size = Vector3.new(5.6, 3.2, 0.35),
		CFrame = baseCf * CFrame.new(0, 6.2, -3.85),
		Color = Color3.fromRGB(255, 212, 126),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = decorFolder,
	})
	windowGlow.CastShadow = false
	createPart({
		Name = name .. "_WinMullionV",
		Size = Vector3.new(0.28, 3.3, 0.55),
		CFrame = baseCf * CFrame.new(0, 6.2, -3.78),
		Color = darkTimber,
		Material = Enum.Material.Wood,
		CanCollide = false,
		Parent = decorFolder,
	})
	createPart({
		Name = name .. "_WinMullionH",
		Size = Vector3.new(5.7, 0.28, 0.55),
		CFrame = baseCf * CFrame.new(0, 6.2, -3.78),
		Color = darkTimber,
		Material = Enum.Material.Wood,
		CanCollide = false,
		Parent = decorFolder,
	})

	-- Pitched gabled roof (2 overhanging angled WedgePart slopes + ridge timber beam)
	createWedge({
		Name = name .. "_RoofFront",
		Size = Vector3.new(15.2, 4.2, 6.6),
		CFrame = baseCf * CFrame.new(0, 12.1, 3.0) * CFrame.Angles(0, math.pi, 0),
		Color = roofDark:Lerp(accentColor, 0.22),
		Material = Enum.Material.Slate,
		CanCollide = false,
		Parent = decorFolder,
	})
	createWedge({
		Name = name .. "_RoofBack",
		Size = Vector3.new(15.2, 4.2, 6.6),
		CFrame = baseCf * CFrame.new(0, 12.1, -3.6),
		Color = roofDark:Lerp(accentColor, 0.16),
		Material = Enum.Material.Slate,
		CanCollide = false,
		Parent = decorFolder,
	})
	createPart({
		Name = name .. "_RoofRidge",
		Size = Vector3.new(15.8, 0.85, 0.95),
		CFrame = baseCf * CFrame.new(0, 14.3, -0.3),
		Color = darkTimber,
		Material = Enum.Material.Wood,
		CanCollide = false,
		Parent = decorFolder,
	})

	-- Hanging warm porch lantern illuminating the shop counter
	local porchLantern = createPart({
		Name = name .. "_PorchLantern",
		Size = Vector3.new(1.05, 1.35, 1.05),
		CFrame = baseCf * CFrame.new(0, 8.3, 4.15),
		Color = Color3.fromRGB(255, 212, 118),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = decorFolder,
	})
	porchLantern.CastShadow = false
	local porchLight = Instance.new("PointLight")
	porchLight.Color = Color3.fromRGB(255, 198, 112)
	porchLight.Brightness = 1.15
	porchLight.Range = 22
	porchLight.Shadows = false
	porchLight.Parent = porchLantern

	-- Stacked barrels & fresh Kapustochka crates flanking the stall
	buildBarrelAndCrateCluster(
		decorFolder,
		(baseCf * CFrame.new(-8.6, 0, 1.2)).Position,
		facingAngleY + 18
	)

	local counter = createPart({
		Name = name,
		Size = Vector3.new(10.4, 3.4, 3.2),
		CFrame = baseCf * CFrame.new(0, 2.85, 0.9),
		Color = plankCol,
		Material = Enum.Material.WoodPlanks,
		Parent = lobbyFolder,
	})
	CollectionService:AddTag(counter, tagName)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name .. "Prompt"
	prompt.ActionText = promptAction
	prompt.ObjectText = promptObject
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter

	addBillboardSign(counter, title, subtitle, accentColor, Vector3.new(0, 11.4, 0))
	return counter
end

local function hideDefaultTemplateParts()
	local defaultBaseplate = Workspace:FindFirstChild("Baseplate")
	if defaultBaseplate and defaultBaseplate:IsA("BasePart") then
		defaultBaseplate.Transparency = 1
		defaultBaseplate.CanCollide = false
		defaultBaseplate.CanQuery = false
		defaultBaseplate.CanTouch = false
		defaultBaseplate.CastShadow = false
		for _, child in defaultBaseplate:GetChildren() do
			if child:IsA("Texture") or child:IsA("Decal") then
				child.Transparency = 1
			end
		end
	end

	local defaultSpawn = Workspace:FindFirstChild("SpawnLocation")
	if defaultSpawn and defaultSpawn:IsA("SpawnLocation") then
		defaultSpawn.Enabled = false
		defaultSpawn.Transparency = 1
		defaultSpawn.CanCollide = false
		defaultSpawn.CanQuery = false
		defaultSpawn.CanTouch = false
		defaultSpawn.CastShadow = false
		for _, child in defaultSpawn:GetChildren() do
			if child:IsA("Decal") or child:IsA("Texture") then
				child.Transparency = 1
			end
		end
	end
end

local function ensureCodesAndSkyboard(lobbyFolder: Instance, decorFolder: Instance)
	if not lobbyFolder:FindFirstChild("CodesTitlesStand") then
		-- CodesTitlesStand: Promo Codes & Unlockable Deadpan Titles Kiosk (S6-03)
		local codesPos = LOBBY_ORIGIN + Vector3.new(-28, 0, 4)
		local codesCf = CFrame.new(codesPos) * CFrame.Angles(0, math.rad(35), 0)
		createPart({
			Name = "CodesTitles_Base",
			Size = Vector3.new(1.2, 8.8, 8.8),
			CFrame = codesCf * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(54, 62, 74),
			Material = Enum.Material.Slate,
			Shape = Enum.PartType.Cylinder,
			Parent = decorFolder,
		})
		local codesStand = createPart({
			Name = "CodesTitlesStand",
			Size = Vector3.new(4.2, 3.6, 4.2),
			CFrame = codesCf * CFrame.new(0, 3.0, 0),
			Color = Color3.fromRGB(52, 205, 130),
			Material = Enum.Material.SmoothPlastic,
			Parent = lobbyFolder,
		})
		CollectionService:AddTag(codesStand, "CodesTitlesStand")

		local codesEmblem = createPart({
			Name = "CodesTitles_Emblem",
			Size = Vector3.new(2.0, 2.0, 2.0),
			CFrame = codesCf * CFrame.new(0, 6.3, 0) * CFrame.Angles(0, math.rad(45), math.rad(45)),
			Color = Color3.fromRGB(95, 255, 140),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = decorFolder,
		})
		codesEmblem.CastShadow = false

		local codesPrompt = Instance.new("ProximityPrompt")
		codesPrompt.Name = "OpenCodesTitlesPrompt"
		codesPrompt.ActionText = "Codes & Titles"
		codesPrompt.ObjectText = "Promo Codes & Achievements"
		codesPrompt.HoldDuration = 0
		codesPrompt.MaxActivationDistance = 14
		codesPrompt.RequiresLineOfSight = false
		codesPrompt.Parent = codesStand

		addBillboardSign(
			codesStand,
			"CODES & TITLES",
			"Redeem Launch Codes · Equip Deadpan Titles · Flawless Streak",
			Color3.fromRGB(95, 255, 145),
			Vector3.new(0, 8.2, 0)
		)
	end

	if not decorFolder:FindFirstChild("LiveEventSkyboard") then
		-- Live Event Skyboard (overhead monument above Lobby Plaza)
		local liveBoardPos = LOBBY_ORIGIN + Vector3.new(0, 22, -32)
		local liveBoard = createPart({
			Name = "LiveEventSkyboard",
			Size = Vector3.new(28, 5.5, 1.6),
			CFrame = CFrame.new(liveBoardPos),
			Color = Color3.fromRGB(22, 26, 38),
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = decorFolder,
		})
		CollectionService:AddTag(liveBoard, "LiveEventSkyboard")
		addBillboardSign(
			liveBoard,
			"LIVE EVENTS: KAPUSTOCHKA RAIN & 2x PHONK FEVER",
			"Server-wide events trigger every 8 min! Mystery Pet Eggs spawn in Worlds 1–4!",
			Color3.fromRGB(255, 215, 72),
			Vector3.new(0, 0.4, 0)
		)
	end
end

local function buildLobby()
	local existingLobby = Workspace:FindFirstChild("Lobby")
	if existingLobby then
		local existingDecor = existingLobby:FindFirstChild("Decor") or existingLobby
		ensureCodesAndSkyboard(existingLobby, existingDecor)
		return
	end

	hideDefaultTemplateParts()

	local lobbyFolder = Instance.new("Folder")
	lobbyFolder.Name = "Lobby"
	lobbyFolder.Parent = Workspace

	local decorFolder = Instance.new("Folder")
	decorFolder.Name = "Decor"
	decorFolder.Parent = lobbyFolder

	-- =========================================================================
	-- GROUNDED SPEED RUN 4 HUB ISLAND (Lush Grass + Stepped Bedrock + Turquoise Sea)
	-- =========================================================================
	createPart({
		Name = "PlazaFloor",
		Size = ISLAND_SIZE,
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, -ISLAND_SIZE.Y * 0.5, 0)),
		Color = Color3.fromRGB(46, 94, 54),
		Material = Enum.Material.LeafyGrass,
		Parent = decorFolder,
	})
	-- Stepped earthen & slate cliff strata plunging deep into the ocean sea
	createPart({
		Name = "IslandSoilStratum",
		Size = Vector3.new(160, 14, 160),
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, -10.4, 0)),
		Color = Color3.fromRGB(106, 76, 52),
		Material = Enum.Material.Rock,
		CanCollide = false,
		CanQuery = false,
		Parent = decorFolder,
	})
	createPart({
		Name = "IslandBedrockStratum",
		Size = Vector3.new(148, 26, 148),
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, -29, 0)),
		Color = Color3.fromRGB(58, 66, 84),
		Material = Enum.Material.Slate,
		CanCollide = false,
		CanQuery = false,
		Parent = decorFolder,
	})
	-- Deep twilight sapphire ocean surrounding the Hub Island
	local lobbySea = createPart({
		Name = "LobbyOceanSea",
		Size = Vector3.new(680, 3, 680),
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, -24, 0)),
		Color = Color3.fromRGB(24, 72, 134),
		Material = Enum.Material.Glass,
		Transparency = 0.22,
		CanCollide = false,
		CanQuery = false,
		Parent = decorFolder,
	})
	lobbySea.CastShadow = false

	-- Grand Circular Cobblestone Center Plaza + Weathered Timber Boardwalk Promenades
	createPart({
		Name = "CenterPlazaOuterRim",
		Size = Vector3.new(0.20, 80, 80),
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, 0.10, 4))
			* CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(56, 62, 78),
		Material = Enum.Material.Rock,
		Shape = Enum.PartType.Cylinder,
		Parent = decorFolder,
	})
	createPart({
		Name = "CenterPlazaDisk",
		Size = Vector3.new(0.28, 75, 75),
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, 0.14, 4))
			* CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(84, 92, 110),
		Material = Enum.Material.Cobblestone,
		Shape = Enum.PartType.Cylinder,
		Parent = decorFolder,
	})
	-- Weathered wooden timber boardwalk walkways & overhanging South Viewing Pier!
	buildTimberBoardwalk(decorFolder, LOBBY_ORIGIN + Vector3.new(0, 0, 5), 16, 126, false)
	buildTimberBoardwalk(decorFolder, LOBBY_ORIGIN + Vector3.new(0, 0, 92), 20, 22, true)
	createPart({
		Name = "EastWestWalkway",
		Size = Vector3.new(116, 0.24, 14),
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, 0.12, 4)),
		Color = Color3.fromRGB(78, 86, 102),
		Material = Enum.Material.Cobblestone,
		Parent = decorFolder,
	})

	-- Stepped organic rocky cliff mesas framing all 4 Lobby corners & northern vista
	buildSteppedRockOutcrop(
		decorFolder,
		LOBBY_ORIGIN + Vector3.new(-74, 0, -72),
		Vector3.new(24, 16, 22),
		3,
		18
	)
	buildSteppedRockOutcrop(
		decorFolder,
		LOBBY_ORIGIN + Vector3.new(74, 0, -72),
		Vector3.new(26, 18, 22),
		3,
		-24
	)
	buildSteppedRockOutcrop(
		decorFolder,
		LOBBY_ORIGIN + Vector3.new(-74, 0, 70),
		Vector3.new(22, 13, 20),
		3,
		32
	)
	buildSteppedRockOutcrop(
		decorFolder,
		LOBBY_ORIGIN + Vector3.new(74, 0, 70),
		Vector3.new(22, 14, 20),
		3,
		-15
	)

	-- Cozy Background Silhouette Landmark (Patrik's Grand Timber Lodge) + Twilight Horizon Spires
	buildPatrikLodgeLandmark(decorFolder, LOBBY_ORIGIN + Vector3.new(-42, 4, -108), 16)
	buildPatrikLodgeLandmark(decorFolder, LOBBY_ORIGIN + Vector3.new(54, 2, -104), -18)
	buildDistantHorizonSpires(decorFolder)

	-- Rustic barrel & Kapustochka market crate accents near South Pier & Patrik's Sofa
	buildBarrelAndCrateCluster(decorFolder, LOBBY_ORIGIN + Vector3.new(-14, 0, 48), 22)
	buildBarrelAndCrateCluster(decorFolder, LOBBY_ORIGIN + Vector3.new(15, 0, 46), -30)
	buildBarrelAndCrateCluster(decorFolder, LOBBY_ORIGIN + Vector3.new(-11, 0, -10), 12)

	-- Wooden perimeter timber railing & corner posts framing the cliff edge
	local edgeDist = ISLAND_SIZE.X * 0.5 - 1.5
	local curbSpecs = {
		{
			Name = "NorthCurb",
			Size = Vector3.new(ISLAND_SIZE.X, 1.5, 2.2),
			Pos = Vector3.new(0, 0.75, -edgeDist),
		},
		{
			Name = "SouthCurb",
			Size = Vector3.new(ISLAND_SIZE.X, 1.5, 2.2),
			Pos = Vector3.new(0, 0.75, edgeDist),
		},
		{
			Name = "WestCurb",
			Size = Vector3.new(2.2, 1.5, ISLAND_SIZE.Z),
			Pos = Vector3.new(-edgeDist, 0.75, 0),
		},
		{
			Name = "EastCurb",
			Size = Vector3.new(2.2, 1.5, ISLAND_SIZE.Z),
			Pos = Vector3.new(edgeDist, 0.75, 0),
		},
	}
	for _, spec in curbSpecs do
		createPart({
			Name = spec.Name,
			Size = spec.Size,
			CFrame = CFrame.new(LOBBY_ORIGIN + spec.Pos),
			Color = Color3.fromRGB(82, 54, 34),
			Material = Enum.Material.WoodPlanks,
			Parent = decorFolder,
		})
	end

	-- Multi-Tiered Stylized Conifer & Oak Trees framing the expansive Lobby island perimeter
	local treeSpots = {
		{ Pos = Vector3.new(-64, 0, -64), Scale = 1.65, Col = Color3.fromRGB(46, 132, 62) },
		{ Pos = Vector3.new(64, 0, -64), Scale = 1.72, Col = Color3.fromRGB(54, 144, 68) },
		{ Pos = Vector3.new(-66, 0, 62), Scale = 1.50, Col = Color3.fromRGB(50, 138, 66) },
		{ Pos = Vector3.new(66, 0, 62), Scale = 1.55, Col = Color3.fromRGB(42, 126, 58) },
		{ Pos = Vector3.new(-68, 0, 0), Scale = 1.32, Col = Color3.fromRGB(58, 150, 72) },
		{ Pos = Vector3.new(68, 0, 0), Scale = 1.30, Col = Color3.fromRGB(48, 138, 64) },
		{ Pos = Vector3.new(-56, 0, -44), Scale = 1.18, Col = Color3.fromRGB(52, 142, 66) },
		{ Pos = Vector3.new(56, 0, -44), Scale = 1.22, Col = Color3.fromRGB(46, 134, 62) },
		{ Pos = Vector3.new(-58, 0, 44), Scale = 1.15, Col = Color3.fromRGB(56, 146, 70) },
		{ Pos = Vector3.new(58, 0, 44), Scale = 1.15, Col = Color3.fromRGB(44, 132, 60) },
	}
	for _, spot in treeSpots do
		buildStylizedTree(decorFolder, LOBBY_ORIGIN + spot.Pos, spot.Scale, spot.Col)
	end

	-- Rustic Hanging Lantern Posts with Pennants + Overhead Catenary String-Light Festoons!
	local lampSpecs = {
		{ Pos = Vector3.new(-18, 0, 28), Yaw = 90 }, -- 1: South-West Spawn
		{ Pos = Vector3.new(18, 0, 28), Yaw = -90 }, -- 2: South-East Spawn
		{ Pos = Vector3.new(-22, 0, -24), Yaw = 90 }, -- 3: North-West Plaza
		{ Pos = Vector3.new(22, 0, -24), Yaw = -90 }, -- 4: North-East Plaza
		{ Pos = Vector3.new(-42, 0, -2), Yaw = 90 }, -- 5: West Shops
		{ Pos = Vector3.new(42, 0, -2), Yaw = -90 }, -- 6: East Shops
		{ Pos = Vector3.new(-42, 0, 42), Yaw = 45 }, -- 7: South-West Yard
		{ Pos = Vector3.new(42, 0, 42), Yaw = -45 }, -- 8: South-East Yard
		{ Pos = Vector3.new(-18, 0, 56), Yaw = 90 }, -- 9: South Boardwalk L
		{ Pos = Vector3.new(18, 0, 56), Yaw = -90 }, -- 10: South Boardwalk R
	}
	local lampTops: { Vector3 } = {}
	for _, ls in lampSpecs do
		table.insert(lampTops, buildLampPost(decorFolder, LOBBY_ORIGIN + ls.Pos, ls.Yaw))
	end

	-- Overhead draped catenary string lights connecting the plaza courtyard like a cozy twilight festival!
	local festoonPairs = {
		{ 1, 2, 2.8, 9 },
		{ 3, 4, 3.2, 11 },
		{ 1, 3, 3.4, 12 },
		{ 2, 4, 3.4, 12 },
		{ 3, 5, 2.4, 8 },
		{ 4, 6, 2.4, 8 },
		{ 1, 7, 2.4, 8 },
		{ 2, 8, 2.4, 8 },
		{ 5, 7, 2.8, 10 },
		{ 6, 8, 2.8, 10 },
		{ 1, 9, 2.2, 7 },
		{ 2, 10, 2.2, 7 },
		{ 9, 10, 2.6, 9 },
	}
	for _, pair in festoonPairs do
		buildStringLights(decorFolder, lampTops[pair[1]], lampTops[pair[2]], pair[3], pair[4])
	end

	-- Iconic Vintage Sofa Monument behind Standing Patrik (Patrik stands at Z=8, sofa sits at Z=-8)
	buildPatrikSofaMonument(decorFolder, LOBBY_ORIGIN + Vector3.new(0, 0, -8))

	-- Main Lobby SpawnLocation (stone & timber lantern welcome hearth)
	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Name = "SpawnLocation"
	spawnLocation.Size = Vector3.new(16, 0.7, 16)
	spawnLocation.CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, 0.42, 32))
	spawnLocation.Anchored = true
	spawnLocation.Neutral = true
	spawnLocation.Duration = 0
	spawnLocation.Color = Color3.fromRGB(84, 92, 110)
	spawnLocation.Material = Enum.Material.Cobblestone
	spawnLocation.TopSurface = Enum.SurfaceType.Smooth
	spawnLocation.BottomSurface = Enum.SurfaceType.Smooth
	spawnLocation.Parent = lobbyFolder

	addBillboardSign(
		spawnLocation,
		"PATRIK WORLD HUB",
		"Speed Run 4 Biomes · PvP · Boss Rush — Talk to Patrik or enter World 1!",
		Color3.fromRGB(95, 235, 125),
		Vector3.new(0, 9.2, 0)
	)

	-- =========================================================================
	-- 4 BIOME-MATCHED SPEED RUN 4 WORLD PORTALS
	-- =========================================================================
	-- World 1 Portal: Grassy Kapustochka Hills (North-Center)
	local w1Pos = LOBBY_ORIGIN + Vector3.new(0, 0, -56)
	buildBiomePortalArch(
		decorFolder,
		w1Pos,
		14,
		14,
		Color3.fromRGB(118, 126, 136),
		Enum.Material.Slate,
		Color3.fromRGB(85, 235, 110),
		"World1Arch",
		false
	)
	local world1Portal = createPart({
		Name = "World1Portal",
		Size = Vector3.new(14, 14, 2.8),
		CFrame = CFrame.new(w1Pos + Vector3.new(0, 7, 0)),
		Color = Color3.fromRGB(72, 228, 115),
		Material = Enum.Material.Neon,
		Transparency = 0.34,
		CanCollide = false,
		Parent = lobbyFolder,
	})
	world1Portal:SetAttribute("TargetWorldId", "World1")
	CollectionService:AddTag(world1Portal, Registry.CollectionTags.WorldPortal)

	local world1Prompt = Instance.new("ProximityPrompt")
	world1Prompt.Name = "EnterWorld1Prompt"
	world1Prompt.ActionText = "Enter"
	world1Prompt.ObjectText = "World 1: Grassy Kapustochka Hills"
	world1Prompt.HoldDuration = 0
	world1Prompt.MaxActivationDistance = 14
	world1Prompt.RequiresLineOfSight = false
	world1Prompt.Parent = world1Portal

	addBillboardSign(
		world1Portal,
		"WORLD 1: GRASSY KAPUSTOCHKA HILLS",
		"OPEN! Rolling green ramps, wide jumps & Dragon Boss",
		Color3.fromRGB(95, 245, 120),
		Vector3.new(0, 11.2, 0)
	)

	-- World 2 Portal: Slavic Desert Canyon (North-East)
	local w2Pos = LOBBY_ORIGIN + Vector3.new(38, 0, -54)
	buildBiomePortalArch(
		decorFolder,
		w2Pos,
		10,
		12,
		Color3.fromRGB(192, 128, 72),
		Enum.Material.Sandstone,
		Color3.fromRGB(255, 198, 68),
		"World2Arch",
		false
	)
	local world2Portal = createPart({
		Name = "World2Portal",
		Size = Vector3.new(10, 12, 2.5),
		CFrame = CFrame.new(w2Pos + Vector3.new(0, 6, 0)),
		Color = Color3.fromRGB(255, 185, 58),
		Material = Enum.Material.Neon,
		Transparency = 0.34,
		CanCollide = false,
		Parent = lobbyFolder,
	})
	world2Portal:SetAttribute("TargetWorldId", "World2")
	CollectionService:AddTag(world2Portal, Registry.CollectionTags.WorldPortal)

	local world2Prompt = Instance.new("ProximityPrompt")
	world2Prompt.Name = "EnterWorld2Prompt"
	world2Prompt.ActionText = "Enter"
	world2Prompt.ObjectText = "World 2: Slavic Desert Canyon"
	world2Prompt.HoldDuration = 0
	world2Prompt.MaxActivationDistance = 14
	world2Prompt.RequiresLineOfSight = false
	world2Prompt.Parent = world2Portal

	addBillboardSign(
		world2Portal,
		"WORLD 2: SLAVIC DESERT CANYON",
		"Sandstone mesas & turquoise oasis — Clear World 1 to unlock!",
		Color3.fromRGB(255, 205, 78),
		Vector3.new(0, 11.2, 0)
	)

	-- World 3 Portal: Cabbage Acid Factory (North-West)
	local w3Pos = LOBBY_ORIGIN + Vector3.new(-38, 0, -54)
	buildBiomePortalArch(
		decorFolder,
		w3Pos,
		10,
		12,
		Color3.fromRGB(62, 68, 76),
		Enum.Material.Metal,
		Color3.fromRGB(105, 255, 78),
		"World3Arch",
		false
	)
	local world3Portal = createPart({
		Name = "World3Portal",
		Size = Vector3.new(10, 12, 2.5),
		CFrame = CFrame.new(w3Pos + Vector3.new(0, 6, 0)),
		Color = Color3.fromRGB(95, 255, 70),
		Material = Enum.Material.Neon,
		Transparency = 0.34,
		CanCollide = false,
		Parent = lobbyFolder,
	})
	world3Portal:SetAttribute("TargetWorldId", "World3")
	CollectionService:AddTag(world3Portal, Registry.CollectionTags.WorldPortal)

	local world3Prompt = Instance.new("ProximityPrompt")
	world3Prompt.Name = "EnterWorld3Prompt"
	world3Prompt.ActionText = "Enter"
	world3Prompt.ObjectText = "World 3: Cabbage Acid Factory"
	world3Prompt.HoldDuration = 0
	world3Prompt.MaxActivationDistance = 14
	world3Prompt.RequiresLineOfSight = false
	world3Prompt.Parent = world3Portal

	addBillboardSign(
		world3Portal,
		"WORLD 3: CABBAGE ACID FACTORY",
		"Steel catwalks & neon acid — Clear World 2 to unlock!",
		Color3.fromRGB(110, 255, 85),
		Vector3.new(0, 11.2, 0)
	)

	-- World 4 Portal: Patrik Dark Void (South-Center Promenade)
	local w4PortalPos = LOBBY_ORIGIN + Vector3.new(0, 0, 66)
	buildBiomePortalArch(
		decorFolder,
		w4PortalPos,
		11,
		13,
		Color3.fromRGB(14, 16, 24),
		Enum.Material.SmoothPlastic,
		Color3.fromRGB(0, 240, 255),
		"World4Arch",
		true
	)
	local w4Emblem = createPart({
		Name = "World4Arch_KapustochkaCrown",
		Size = Vector3.new(3.2, 3.0, 3.2),
		CFrame = CFrame.new(w4PortalPos + Vector3.new(0, 17.2, 0)),
		Color = Color3.fromRGB(95, 255, 115),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Shape = Enum.PartType.Ball,
		Parent = decorFolder,
	})
	w4Emblem.CastShadow = false

	local world4Portal = createPart({
		Name = "World4Portal",
		Size = Vector3.new(11, 13, 2.5),
		CFrame = CFrame.new(w4PortalPos + Vector3.new(0, 6.5, 0)),
		Color = Color3.fromRGB(22, 24, 38),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.18,
		CanCollide = false,
		Parent = lobbyFolder,
	})
	addSelectionOutline(world4Portal, Color3.fromRGB(0, 240, 255))
	world4Portal:SetAttribute("TargetWorldId", "World4")
	CollectionService:AddTag(world4Portal, Registry.CollectionTags.WorldPortal)

	local world4Prompt = Instance.new("ProximityPrompt")
	world4Prompt.Name = "EnterWorld4Prompt"
	world4Prompt.ActionText = "Enter"
	world4Prompt.ObjectText = "World 4: Patrik Dark Void"
	world4Prompt.HoldDuration = 0
	world4Prompt.MaxActivationDistance = 14
	world4Prompt.RequiresLineOfSight = false
	world4Prompt.Parent = world4Portal

	addBillboardSign(
		world4Portal,
		"WORLD 4: PATRIK DARK VOID",
		"Pitch-black phonk dimension & Mirror Patrik — Clear World 3!",
		Color3.fromRGB(0, 240, 255),
		Vector3.new(0, 12.2, 0)
	)

	-- =========================================================================
	-- GEAR SHOPS, BOSS RUSH & PET FUSION / REBIRTH FORGE
	-- =========================================================================
	buildShopKiosk(
		lobbyFolder,
		decorFolder,
		"ShoeShop",
		Registry.CollectionTags.ShoeShop,
		LOBBY_ORIGIN + Vector3.new(-54, 0, -18),
		90,
		Color3.fromRGB(65, 175, 255),
		"SHOE SHOP",
		"Buy & equip shoes (Speed · Jump · Double Jump)",
		"Open",
		"Shoe Shop"
	)

	buildShopKiosk(
		lobbyFolder,
		decorFolder,
		"WeaponShop",
		Registry.CollectionTags.WeaponShop,
		LOBBY_ORIGIN + Vector3.new(-54, 0, 18),
		90,
		Color3.fromRGB(255, 110, 85),
		"WEAPON SHOP",
		"Blasters, Boss DPS & PvP knockback gear",
		"Open",
		"Weapon Shop"
	)

	buildShopKiosk(
		lobbyFolder,
		decorFolder,
		"PetShop",
		Registry.CollectionTags.PetShop,
		LOBBY_ORIGIN + Vector3.new(54, 0, -18),
		-90,
		Color3.fromRGB(255, 200, 65),
		"PET SHOP",
		"Collect & equip up to 3 pets (Coins + Boss DPS)",
		"Open",
		"Pet Shop"
	)

	-- Boss Rush Portal (East Promenade)
	local rushPos = LOBBY_ORIGIN + Vector3.new(54, 0, 18)
	local rushFrameCf = CFrame.new(rushPos) * CFrame.Angles(0, math.rad(90), 0)
	createPart({
		Name = "BossRushArch_Left",
		Size = Vector3.new(2.4, 12, 3),
		CFrame = rushFrameCf * CFrame.new(-6, 6, 0),
		Color = Color3.fromRGB(52, 38, 72),
		Material = Enum.Material.Slate,
		Parent = decorFolder,
	})
	createPart({
		Name = "BossRushArch_Right",
		Size = Vector3.new(2.4, 12, 3),
		CFrame = rushFrameCf * CFrame.new(6, 6, 0),
		Color = Color3.fromRGB(52, 38, 72),
		Material = Enum.Material.Slate,
		Parent = decorFolder,
	})
	createPart({
		Name = "BossRushArch_Top",
		Size = Vector3.new(14.5, 2.4, 3.4),
		CFrame = rushFrameCf * CFrame.new(0, 13.2, 0),
		Color = Color3.fromRGB(215, 85, 255),
		Material = Enum.Material.Neon,
		Parent = decorFolder,
	})

	local bossRushPortal = createPart({
		Name = "BossRushPortal",
		Size = Vector3.new(10, 12, 2.5),
		CFrame = rushFrameCf * CFrame.new(0, 6, 0),
		Color = Color3.fromRGB(195, 75, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.35,
		CanCollide = false,
		Parent = lobbyFolder,
	})
	CollectionService:AddTag(bossRushPortal, Registry.CollectionTags.BossRushPortal)

	local rushPrompt = Instance.new("ProximityPrompt")
	rushPrompt.Name = "OpenBossRushPrompt"
	rushPrompt.ActionText = "Open Boss Rush"
	rushPrompt.ObjectText = "Boss Rush Arena"
	rushPrompt.HoldDuration = 0
	rushPrompt.MaxActivationDistance = 14
	rushPrompt.RequiresLineOfSight = false
	rushPrompt.Parent = bossRushPortal

	addBillboardSign(
		bossRushPortal,
		"BOSS RUSH PORTAL",
		"Gauntlet streak & rare boss drop farming!",
		Color3.fromRGB(225, 110, 255),
		Vector3.new(0, 10.8, 0)
	)

	-- CraftRebirthStand: Pet Fusion (Shiny/Golden) + Rebirth & Trails Forge
	local craftPos = LOBBY_ORIGIN + Vector3.new(28, 0, 4)
	local craftCf = CFrame.new(craftPos) * CFrame.Angles(0, math.rad(-35), 0)
	createPart({
		Name = "CraftRebirth_Base",
		Size = Vector3.new(1.2, 8.8, 8.8),
		CFrame = craftCf * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(64, 58, 76),
		Material = Enum.Material.Slate,
		Shape = Enum.PartType.Cylinder,
		Parent = decorFolder,
	})
	local craftStand = createPart({
		Name = "CraftRebirthStand",
		Size = Vector3.new(4.2, 3.6, 4.2),
		CFrame = craftCf * CFrame.new(0, 3.0, 0),
		Color = Color3.fromRGB(165, 70, 255),
		Material = Enum.Material.SmoothPlastic,
		Parent = lobbyFolder,
	})
	CollectionService:AddTag(craftStand, "CraftRebirthStand")

	local craftCrystal = createPart({
		Name = "CraftRebirth_Crystal",
		Size = Vector3.new(2.2, 2.2, 2.2),
		CFrame = craftCf * CFrame.new(0, 6.4, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0),
		Color = Color3.fromRGB(255, 220, 70),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = decorFolder,
	})
	craftCrystal.CastShadow = false

	local craftPrompt = Instance.new("ProximityPrompt")
	craftPrompt.Name = "OpenCraftRebirthPrompt"
	craftPrompt.ActionText = "Pet Fusion & Rebirth"
	craftPrompt.ObjectText = "Fusion Forge & Trails"
	craftPrompt.HoldDuration = 0
	craftPrompt.MaxActivationDistance = 14
	craftPrompt.RequiresLineOfSight = false
	craftPrompt.Parent = craftStand

	addBillboardSign(
		craftStand,
		"PET FUSION & REBIRTH",
		"Craft Shiny/Golden Pets · Rebirth Multipliers · Trails",
		Color3.fromRGB(255, 210, 75),
		Vector3.new(0, 8.2, 0)
	)

	-- =========================================================================
	-- TEST LAB PORTAL (West of Center Plaza — Hub for Blender Pets & Test Assets)
	-- =========================================================================
	local testLabPos = LOBBY_ORIGIN + Vector3.new(-16, 0, 2)
	local testLabCf = CFrame.new(testLabPos) * CFrame.Angles(0, math.rad(35), 0)
	createPart({
		Name = "TestLabPortal_Pad",
		Size = Vector3.new(13, 0.8, 7.5),
		CFrame = testLabCf * CFrame.new(0, 0.4, 0),
		Color = Color3.fromRGB(36, 40, 48),
		Material = Enum.Material.Metal,
		Parent = decorFolder,
	})
	createPart({
		Name = "TestLabArch_Left",
		Size = Vector3.new(2.2, 11.5, 2.8),
		CFrame = testLabCf * CFrame.new(-5.2, 6.2, 0),
		Color = Color3.fromRGB(34, 38, 46),
		Material = Enum.Material.Metal,
		Parent = decorFolder,
	})
	createPart({
		Name = "TestLabArch_Right",
		Size = Vector3.new(2.2, 11.5, 2.8),
		CFrame = testLabCf * CFrame.new(5.2, 6.2, 0),
		Color = Color3.fromRGB(34, 38, 46),
		Material = Enum.Material.Metal,
		Parent = decorFolder,
	})
	createPart({
		Name = "TestLabArch_Top",
		Size = Vector3.new(13.2, 2.2, 3.2),
		CFrame = testLabCf * CFrame.new(0, 12.6, 0),
		Color = Color3.fromRGB(255, 198, 44),
		Material = Enum.Material.SmoothPlastic,
		Parent = decorFolder,
	})
	createPart({
		Name = "TestLabArch_NeonStrip",
		Size = Vector3.new(11.4, 0.55, 3.45),
		CFrame = testLabCf * CFrame.new(0, 12.6, 0),
		Color = Color3.fromRGB(255, 214, 64),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = decorFolder,
	})

	local testLabPortal = createPart({
		Name = "TestLabPortal",
		Size = Vector3.new(8.4, 11.2, 2.2),
		CFrame = testLabCf * CFrame.new(0, 6.2, 0),
		Color = Color3.fromRGB(255, 196, 48),
		Material = Enum.Material.Neon,
		Transparency = 0.34,
		CanCollide = false,
		Parent = lobbyFolder,
	})
	testLabPortal:SetAttribute("TargetWorldId", "TestLab")
	CollectionService:AddTag(testLabPortal, Registry.CollectionTags.WorldPortal)

	local testLabPrompt = Instance.new("ProximityPrompt")
	testLabPrompt.Name = "EnterTestLabPrompt"
	testLabPrompt.ActionText = "Enter Test Lab"
	testLabPrompt.ObjectText = "Test Lab (Blender Pets & Prototypes)"
	testLabPrompt.HoldDuration = 0
	testLabPrompt.MaxActivationDistance = 14
	testLabPrompt.RequiresLineOfSight = false
	testLabPrompt.Parent = testLabPortal

	addBillboardSign(
		testLabPortal,
		"TEST LAB PORTAL",
		"OPEN! Blender Pets · Prototypes · All Test Assets",
		Color3.fromRGB(255, 214, 68),
		Vector3.new(0, 10.6, 0)
	)

	ensureCodesAndSkyboard(lobbyFolder, decorFolder)

	-- Safety KillBrick catch plane under the lobby ocean
	local safetyKill = createPart({
		Name = "LobbyKillBrick",
		Size = Vector3.new(540, 2, 540),
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, -25, 0)),
		Color = Color3.fromRGB(34, 152, 232),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 1,
		CanCollide = false,
		Parent = lobbyFolder,
	})
	safetyKill:SetAttribute("WorldId", "Lobby")
	CollectionService:AddTag(safetyKill, Registry.CollectionTags.KillBrick)
end

local LobbyBuilder: Types.ModuleLifecycle = {
	Order = 20,
}

function LobbyBuilder.Init()
	if initialized then
		return
	end
	if Workspace:FindFirstChild("World") then
		return
	end
	initialized = true
	buildLobby()
end

return table.freeze(LobbyBuilder)
