--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

local LOBBY_ORIGIN = Vector3.new(0, 0, 0)
local FLOOR_SIZE = Vector3.new(88, 4, 88)

local initialized = false

local function createPart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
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
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		part.Shape = props.Shape
	end
	part.Parent = props.Parent
	return part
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
	billboard.Size = UDim2.fromScale(12, 3.4)
	billboard.StudsOffset = studsOffset
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 95
	billboard.Parent = parent

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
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
	subLabel.TextColor3 = Color3.fromRGB(235, 240, 250)
	subLabel.TextScaled = true
	subLabel.Parent = card
end

local function buildPortalArch(
	decorFolder: Instance,
	centerPos: Vector3,
	width: number,
	height: number,
	frameColor: Color3,
	trimColor: Color3,
	namePrefix: string
)
	local halfWidth = width * 0.5 + 1.25
	createPart({
		Name = namePrefix .. "_LeftPillar",
		Size = Vector3.new(2.5, height, 3),
		CFrame = CFrame.new(centerPos + Vector3.new(-halfWidth, height * 0.5, 0)),
		Color = frameColor,
		Material = Enum.Material.SmoothPlastic,
		Parent = decorFolder,
	})
	createPart({
		Name = namePrefix .. "_RightPillar",
		Size = Vector3.new(2.5, height, 3),
		CFrame = CFrame.new(centerPos + Vector3.new(halfWidth, height * 0.5, 0)),
		Color = frameColor,
		Material = Enum.Material.SmoothPlastic,
		Parent = decorFolder,
	})
	createPart({
		Name = namePrefix .. "_TopBeam",
		Size = Vector3.new(width + 5, 2.5, 3.5),
		CFrame = CFrame.new(centerPos + Vector3.new(0, height + 1.25, 0)),
		Color = trimColor,
		Material = Enum.Material.Neon,
		Parent = decorFolder,
	})
end

local function buildReservationZone(
	parent: Instance,
	name: string,
	position: Vector3,
	size: Vector3,
	color: Color3,
	title: string,
	subtitle: string
)
	local pad = createPart({
		Name = name,
		Size = size,
		CFrame = CFrame.new(position + Vector3.new(0, size.Y * 0.5, 0)),
		Color = color,
		Material = Enum.Material.SmoothPlastic,
		Parent = parent,
	})

	local outline = createPart({
		Name = name .. "_Accent",
		Size = Vector3.new(size.X + 0.6, 0.25, size.Z + 0.6),
		CFrame = CFrame.new(position + Vector3.new(0, 0.125, 0)),
		Color = Color3.fromRGB(255, 255, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.35,
		CanCollide = false,
		Parent = parent,
	})
	outline.CastShadow = false

	addBillboardSign(pad, title, subtitle, color, Vector3.new(0, 6.5, 0))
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

local function buildLobby()
	if Workspace:FindFirstChild("Lobby") then
		return
	end

	hideDefaultTemplateParts()

	local lobbyFolder = Instance.new("Folder")
	lobbyFolder.Name = "Lobby"
	lobbyFolder.Parent = Workspace

	local decorFolder = Instance.new("Folder")
	decorFolder.Name = "Decor"
	decorFolder.Parent = lobbyFolder

	local reservedFolder = Instance.new("Folder")
	reservedFolder.Name = "ReservedSlots"
	reservedFolder.Parent = lobbyFolder

	-- Main plaza floor (top surface at Y = 0)
	createPart({
		Name = "PlazaFloor",
		Size = FLOOR_SIZE,
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, -FLOOR_SIZE.Y * 0.5, 0)),
		Color = Color3.fromRGB(78, 168, 96),
		Material = Enum.Material.SmoothPlastic,
		Parent = decorFolder,
	})

	-- Center stone inlay plaza
	createPart({
		Name = "CenterInlay",
		Size = Vector3.new(44, 0.2, 44),
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, 0.1, 0)),
		Color = Color3.fromRGB(218, 224, 232),
		Material = Enum.Material.SmoothPlastic,
		Parent = decorFolder,
	})

	-- Guiding walkway strips to portals & shops
	createPart({
		Name = "NorthWalkway",
		Size = Vector3.new(10, 0.25, 42),
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, 0.125, -4)),
		Color = Color3.fromRGB(242, 200, 75),
		Material = Enum.Material.SmoothPlastic,
		Parent = decorFolder,
	})
	createPart({
		Name = "CrossWalkway",
		Size = Vector3.new(54, 0.25, 8),
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, 0.125, 4)),
		Color = Color3.fromRGB(190, 202, 218),
		Material = Enum.Material.SmoothPlastic,
		Parent = decorFolder,
	})

	-- Low perimeter border curbs
	local borderOffset = FLOOR_SIZE.X * 0.5 - 1
	local borderSpecs = {
		{
			Name = "NorthCurb",
			Size = Vector3.new(FLOOR_SIZE.X, 1.5, 2),
			Pos = Vector3.new(0, 0.75, -borderOffset),
		},
		{
			Name = "SouthCurb",
			Size = Vector3.new(FLOOR_SIZE.X, 1.5, 2),
			Pos = Vector3.new(0, 0.75, borderOffset),
		},
		{
			Name = "WestCurb",
			Size = Vector3.new(2, 1.5, FLOOR_SIZE.Z),
			Pos = Vector3.new(-borderOffset, 0.75, 0),
		},
		{
			Name = "EastCurb",
			Size = Vector3.new(2, 1.5, FLOOR_SIZE.Z),
			Pos = Vector3.new(borderOffset, 0.75, 0),
		},
	}
	for _, spec in borderSpecs do
		createPart({
			Name = spec.Name,
			Size = spec.Size,
			CFrame = CFrame.new(LOBBY_ORIGIN + spec.Pos),
			Color = Color3.fromRGB(58, 66, 82),
			Material = Enum.Material.SmoothPlastic,
			Parent = decorFolder,
		})
	end

	-- Decorative corner beacons
	local cornerDist = 36
	local cornerOffsets = {
		Vector3.new(-cornerDist, 0, -cornerDist),
		Vector3.new(cornerDist, 0, -cornerDist),
		Vector3.new(-cornerDist, 0, cornerDist),
		Vector3.new(cornerDist, 0, cornerDist),
	}
	for idx, offset in cornerOffsets do
		createPart({
			Name = string.format("CornerPillar_%d", idx),
			Size = Vector3.new(4, 14, 4),
			CFrame = CFrame.new(LOBBY_ORIGIN + offset + Vector3.new(0, 7, 0)),
			Color = Color3.fromRGB(54, 62, 78),
			Material = Enum.Material.SmoothPlastic,
			Parent = decorFolder,
		})
		createPart({
			Name = string.format("CornerLamp_%d", idx),
			Size = Vector3.new(4.4, 1.8, 4.4),
			CFrame = CFrame.new(LOBBY_ORIGIN + offset + Vector3.new(0, 14.9, 0)),
			Color = Color3.fromRGB(80, 220, 255),
			Material = Enum.Material.Neon,
			Parent = decorFolder,
		})
	end

	-- Main Lobby SpawnLocation
	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Name = "SpawnLocation"
	spawnLocation.Size = Vector3.new(12, 1, 12)
	spawnLocation.CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, 0.5, 22))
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
		"PATRYK WORLD LOBBY",
		"Parkour · PvP-häirintä · Boss Rush — Astu World 1 -portaaliin!",
		Color3.fromRGB(90, 220, 255),
		Vector3.new(0, 9, 0)
	)

	-- World 1 Portal (tagged WorldPortal, TargetWorldId = "World1")
	local portalBasePos = LOBBY_ORIGIN + Vector3.new(0, 0, -28)
	buildPortalArch(
		decorFolder,
		portalBasePos,
		10,
		12,
		Color3.fromRGB(48, 56, 72),
		Color3.fromRGB(65, 235, 130),
		"World1Arch"
	)

	local world1Portal = createPart({
		Name = "World1Portal",
		Size = Vector3.new(10, 12, 2.5),
		CFrame = CFrame.new(portalBasePos + Vector3.new(0, 6, 0)),
		Color = Color3.fromRGB(55, 230, 140),
		Material = Enum.Material.Neon,
		Transparency = 0.35,
		CanCollide = false,
		Parent = lobbyFolder,
	})
	world1Portal:SetAttribute("TargetWorldId", "World1")
	CollectionService:AddTag(world1Portal, Registry.CollectionTags.WorldPortal)

	local world1Prompt = Instance.new("ProximityPrompt")
	world1Prompt.Name = "EnterWorld1Prompt"
	world1Prompt.ActionText = "Astu sisään"
	world1Prompt.ObjectText = "World 1: Dragon Peak Parkour"
	world1Prompt.HoldDuration = 0
	world1Prompt.MaxActivationDistance = 14
	world1Prompt.RequiresLineOfSight = false
	world1Prompt.Parent = world1Portal

	addBillboardSign(
		world1Portal,
		"WORLD 1: DRAGON PEAK",
		"AVOINNA! Astu portaaliin aloittaaksesi parkour-radan",
		Color3.fromRGB(80, 255, 150),
		Vector3.new(0, 10.8, 0)
	)

	-- Reserved spaces for Sprint 2 shops, World 2 Portal, and Boss Rush Portal (S2-03)
	buildReservationZone(
		reservedFolder,
		"Reserved_ShoeShop",
		LOBBY_ORIGIN + Vector3.new(-28, 0, -10),
		Vector3.new(12, 1, 10),
		Color3.fromRGB(65, 175, 255),
		"KENKÄKAUPPA",
		"Tilavaraus — Kengät & Liikekyvyt (Sprintti 2)"
	)
	buildReservationZone(
		reservedFolder,
		"Reserved_WeaponShop",
		LOBBY_ORIGIN + Vector3.new(-28, 0, 12),
		Vector3.new(12, 1, 10),
		Color3.fromRGB(255, 110, 85),
		"ASEKAUPPA",
		"Tilavaraus — Blasterit & PvP-aseet (Sprintti 2)"
	)
	buildReservationZone(
		reservedFolder,
		"Reserved_PetShop",
		LOBBY_ORIGIN + Vector3.new(28, 0, -10),
		Vector3.new(12, 1, 10),
		Color3.fromRGB(255, 200, 65),
		"PET-KAUPPA",
		"Tilavaraus — Petit & Boss-apu-DPS (Sprintti 2)"
	)
	buildReservationZone(
		reservedFolder,
		"Reserved_BossRushPortal",
		LOBBY_ORIGIN + Vector3.new(28, 0, 12),
		Vector3.new(12, 1, 10),
		Color3.fromRGB(210, 80, 255),
		"BOSS RUSH -PORTAALI",
		"Tilavaraus — Gauntlet & Boss-farmi (Sprintti 2–3)"
	)
	buildReservationZone(
		reservedFolder,
		"Reserved_World2Portal",
		LOBBY_ORIGIN + Vector3.new(22, 0, -28),
		Vector3.new(12, 1, 8),
		Color3.fromRGB(0, 225, 255),
		"WORLD 2: CYBER NEON",
		"Tilavaraus — Aukeaa World 1 Bossin kaadosta"
	)

	-- Safety KillBrick catch plane under the lobby in case a player jumps off the edge
	local safetyKill = createPart({
		Name = "LobbyKillBrick",
		Size = Vector3.new(180, 2, 180),
		CFrame = CFrame.new(LOBBY_ORIGIN + Vector3.new(0, -28, 0)),
		Color = Color3.fromRGB(220, 45, 45),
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
