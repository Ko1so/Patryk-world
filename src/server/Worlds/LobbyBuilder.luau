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
	local trunkH = 7.5 * scale
	createPart({
		Name = "LobbyTreeTrunk",
		Size = Vector3.new(1.7 * scale, trunkH, 1.7 * scale),
		CFrame = CFrame.new(pos + Vector3.new(0, trunkH * 0.5, 0)),
		Color = Color3.fromRGB(112, 74, 44),
		Material = Enum.Material.Wood,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	createPart({
		Name = "LobbyTreeLeaf1",
		Size = Vector3.new(7.4 * scale, 3.8 * scale, 7.4 * scale),
		CFrame = CFrame.new(pos + Vector3.new(0, trunkH + 1.0 * scale, 0)),
		Color = leafColor,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	createPart({
		Name = "LobbyTreeLeaf2",
		Size = Vector3.new(5.2 * scale, 3.4 * scale, 5.2 * scale),
		CFrame = CFrame.new(pos + Vector3.new(0, trunkH + 4.1 * scale, 0))
			* CFrame.Angles(0, math.rad(25), 0),
		Color = leafColor:Lerp(Color3.fromRGB(110, 220, 95), 0.3),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
end

local function buildLampPost(parent: Instance, pos: Vector3)
	createPart({
		Name = "LampBase",
		Size = Vector3.new(1.6, 1.0, 1.6),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.5, 0)),
		Color = Color3.fromRGB(72, 78, 90),
		Material = Enum.Material.Slate,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	createPart({
		Name = "LampPole",
		Size = Vector3.new(0.55, 8.5, 0.55),
		CFrame = CFrame.new(pos + Vector3.new(0, 5.2, 0)),
		Color = Color3.fromRGB(48, 54, 66),
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	local lantern = createPart({
		Name = "LampGlow",
		Size = Vector3.new(1.5, 1.8, 1.5),
		CFrame = CFrame.new(pos + Vector3.new(0, 9.8, 0)),
		Color = Color3.fromRGB(255, 232, 155),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 234, 175)
	light.Brightness = 1.4
	light.Range = 28
	light.Shadows = false
	light.Parent = lantern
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

	createPart({
		Name = name .. "_Base",
		Size = Vector3.new(12, 1, 10),
		CFrame = baseCf * CFrame.new(0, 0.5, 0),
		Color = Color3.fromRGB(82, 88, 100),
		Material = Enum.Material.Cobblestone,
		Parent = decorFolder,
	})
	createPart({
		Name = name .. "_PillarL",
		Size = Vector3.new(1.2, 8, 1.2),
		CFrame = baseCf * CFrame.new(-4.8, 5, -3.5),
		Color = Color3.fromRGB(112, 76, 48),
		Material = Enum.Material.Wood,
		Parent = decorFolder,
	})
	createPart({
		Name = name .. "_PillarR",
		Size = Vector3.new(1.2, 8, 1.2),
		CFrame = baseCf * CFrame.new(4.8, 5, -3.5),
		Color = Color3.fromRGB(112, 76, 48),
		Material = Enum.Material.Wood,
		Parent = decorFolder,
	})
	createPart({
		Name = name .. "_Roof",
		Size = Vector3.new(12.6, 1.4, 9.6),
		CFrame = baseCf * CFrame.new(0, 9.5, -0.5),
		Color = accentColor,
		Material = Enum.Material.SmoothPlastic,
		Parent = decorFolder,
	})

	local counter = createPart({
		Name = name,
		Size = Vector3.new(9.5, 3.6, 3.2),
		CFrame = baseCf * CFrame.new(0, 2.8, -1.2),
		Color = Color3.fromRGB(128, 88, 56),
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

	addBillboardSign(counter, title, subtitle, accentColor, Vector3.new(0, 9.4, 0))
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
		Color = Color3.fromRGB(76, 174, 68),
		Material = Enum.Material.Grass,
		Parent = decorFolder,
	})
	-- Stepped earthen & slate cliff strata plunging deep into the ocean sea
	createPart({
		Name = "IslandSoilStratum",
		Size = Vector3.new(160, 14, 160),
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, -10.4, 0)),
		Color = Color3.fromRGB(124, 86, 54),
		Material = Enum.Material.Slate,
		CanCollide = false,
		CanQuery = false,
		Parent = decorFolder,
	})
	createPart({
		Name = "IslandBedrockStratum",
		Size = Vector3.new(148, 26, 148),
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, -29, 0)),
		Color = Color3.fromRGB(72, 78, 90),
		Material = Enum.Material.Slate,
		CanCollide = false,
		CanQuery = false,
		Parent = decorFolder,
	})
	-- Sparkling turquoise ocean surrounding the Hub Island
	local lobbySea = createPart({
		Name = "LobbyOceanSea",
		Size = Vector3.new(560, 3, 560),
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, -24, 0)),
		Color = Color3.fromRGB(34, 152, 232),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.16,
		CanCollide = false,
		CanQuery = false,
		Parent = decorFolder,
	})
	lobbySea.CastShadow = false

	-- Grand Circular Cobblestone Center Plaza + Wide Radiating Stone Promenades
	createPart({
		Name = "CenterPlazaDisk",
		Size = Vector3.new(0.24, 76, 76),
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, 0.12, 4))
			* CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(196, 202, 210),
		Material = Enum.Material.Cobblestone,
		Shape = Enum.PartType.Cylinder,
		Parent = decorFolder,
	})
	createPart({
		Name = "NorthSouthWalkway",
		Size = Vector3.new(16, 0.22, 126),
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, 0.11, 5)),
		Color = Color3.fromRGB(214, 194, 152),
		Material = Enum.Material.Sandstone,
		Parent = decorFolder,
	})
	createPart({
		Name = "EastWestWalkway",
		Size = Vector3.new(116, 0.22, 14),
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, 0.11, 4)),
		Color = Color3.fromRGB(204, 210, 218),
		Material = Enum.Material.Cobblestone,
		Parent = decorFolder,
	})

	-- Wooden perimeter fence posts & low stone curbs framing the cliff edge
	local edgeDist = ISLAND_SIZE.X * 0.5 - 1.5
	local curbSpecs = {
		{
			Name = "NorthCurb",
			Size = Vector3.new(ISLAND_SIZE.X, 1.4, 2.2),
			Pos = Vector3.new(0, 0.7, -edgeDist),
		},
		{
			Name = "SouthCurb",
			Size = Vector3.new(ISLAND_SIZE.X, 1.4, 2.2),
			Pos = Vector3.new(0, 0.7, edgeDist),
		},
		{
			Name = "WestCurb",
			Size = Vector3.new(2.2, 1.4, ISLAND_SIZE.Z),
			Pos = Vector3.new(-edgeDist, 0.7, 0),
		},
		{
			Name = "EastCurb",
			Size = Vector3.new(2.2, 1.4, ISLAND_SIZE.Z),
			Pos = Vector3.new(edgeDist, 0.7, 0),
		},
	}
	for _, spec in curbSpecs do
		createPart({
			Name = spec.Name,
			Size = spec.Size,
			CFrame = CFrame.new(LOBBY_ORIGIN + spec.Pos),
			Color = Color3.fromRGB(108, 76, 48),
			Material = Enum.Material.WoodPlanks,
			Parent = decorFolder,
		})
	end

	-- Stylized Trees & Warm Lantern Posts framing the expansive Lobby island perimeter
	local treeSpots = {
		{ Pos = Vector3.new(-68, 0, -68), Scale = 1.45, Col = Color3.fromRGB(52, 162, 62) },
		{ Pos = Vector3.new(68, 0, -68), Scale = 1.50, Col = Color3.fromRGB(64, 178, 68) },
		{ Pos = Vector3.new(-68, 0, 68), Scale = 1.35, Col = Color3.fromRGB(58, 172, 65) },
		{ Pos = Vector3.new(68, 0, 68), Scale = 1.40, Col = Color3.fromRGB(48, 154, 58) },
		{ Pos = Vector3.new(-68, 0, 0), Scale = 1.15, Col = Color3.fromRGB(70, 184, 72) },
		{ Pos = Vector3.new(68, 0, 0), Scale = 1.15, Col = Color3.fromRGB(56, 168, 64) },
		{ Pos = Vector3.new(-58, 0, -44), Scale = 1.05, Col = Color3.fromRGB(62, 176, 66) },
		{ Pos = Vector3.new(58, 0, -44), Scale = 1.05, Col = Color3.fromRGB(54, 166, 62) },
	}
	for _, spot in treeSpots do
		buildStylizedTree(decorFolder, LOBBY_ORIGIN + spot.Pos, spot.Scale, spot.Col)
	end

	local lampSpots = {
		Vector3.new(-20, 0, 26),
		Vector3.new(20, 0, 26),
		Vector3.new(-20, 0, -24),
		Vector3.new(20, 0, -24),
		Vector3.new(-44, 0, -2),
		Vector3.new(44, 0, -2),
		Vector3.new(-44, 0, 42),
		Vector3.new(44, 0, 42),
	}
	for _, lp in lampSpots do
		buildLampPost(decorFolder, LOBBY_ORIGIN + lp)
	end

	-- Iconic Vintage Sofa Monument behind Standing Patrik (Patrik stands at Z=8, sofa sits at Z=-8)
	buildPatrikSofaMonument(decorFolder, LOBBY_ORIGIN + Vector3.new(0, 0, -8))

	-- Main Lobby SpawnLocation (spacious entry deck)
	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Name = "SpawnLocation"
	spawnLocation.Size = Vector3.new(16, 1, 16)
	spawnLocation.CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, 0.5, 32))
	spawnLocation.Anchored = true
	spawnLocation.Neutral = true
	spawnLocation.Duration = 0
	spawnLocation.Color = Color3.fromRGB(64, 180, 255)
	spawnLocation.Material = Enum.Material.SmoothPlastic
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
		-90,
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
		-90,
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
		90,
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
	initialized = true
	buildLobby()
end

return table.freeze(LobbyBuilder)
