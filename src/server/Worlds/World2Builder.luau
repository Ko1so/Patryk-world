--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

local WORLD2_ID = "World2"
local WORLD2_BOSS_ID = "World2Mecha"
local WORLD2_ORIGIN = Vector3.new(420, 28, 260)

local RUSH_WORLD_ID = "BossRushArena"
local RUSH_ORIGIN = Vector3.new(-420, 32, 260)

local TRACK_WIDTH = 64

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

local function addSign(
	parent: BasePart,
	title: string,
	subtitle: string,
	accentColor: Color3,
	studsOffset: Vector3
)
	local gui = Instance.new("BillboardGui")
	gui.Name = "SignGui"
	gui.Size = UDim2.fromScale(11, 3.0)
	gui.StudsOffset = studsOffset
	gui.AlwaysOnTop = false
	gui.MaxDistance = 95
	gui.Parent = parent

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(16, 20, 34)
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
	subLabel.TextColor3 = Color3.fromRGB(235, 244, 255)
	subLabel.TextScaled = true
	subLabel.Parent = frame
end

local function addPlatform(
	parent: Instance,
	name: string,
	topCenter: Vector3,
	size: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	return createPart({
		Name = name,
		Size = size,
		CFrame = CFrame.new(topCenter + Vector3.new(0, -size.Y * 0.5, 0)),
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
		Parent = parent,
	})
end

local function addMovingPlatform(
	parent: Instance,
	name: string,
	topCenter: Vector3,
	size: Vector3,
	moveOffset: Vector3,
	speed: number,
	phaseOffset: number,
	color: Color3
): Part
	local part = addPlatform(parent, name, topCenter, size, color, Enum.Material.Neon)
	part:SetAttribute("MoveOffset", moveOffset)
	part:SetAttribute("Speed", speed)
	part:SetAttribute("PhaseOffset", phaseOffset)
	CollectionService:AddTag(part, Registry.CollectionTags.MovingPlatform)
	return part
end

local function addCheckpoint(
	parent: Instance,
	worldId: string,
	index: number,
	topCenter: Vector3,
	deckSize: Vector3
): Part
	addPlatform(
		parent,
		string.format("CheckpointDeck_%d", index),
		topCenter,
		deckSize,
		Color3.fromRGB(34, 42, 66)
	)
	local pad = createPart({
		Name = string.format("Checkpoint_%d", index),
		Size = Vector3.new(8, 0.5, 8),
		CFrame = CFrame.new(topCenter + Vector3.new(0, 0.25, 0)),
		Color = Color3.fromRGB(0, 235, 255),
		Material = Enum.Material.Neon,
		Parent = parent,
	})
	pad:SetAttribute("WorldId", worldId)
	pad:SetAttribute("CheckpointIndex", index)
	CollectionService:AddTag(pad, Registry.CollectionTags.Checkpoint)

	addSign(
		pad,
		string.format("CYBER CP %d", index),
		"Saved respawn point",
		Color3.fromRGB(0, 235, 255),
		Vector3.new(0, 5.5, 0)
	)
	return pad
end

local function addKapustochka(
	parent: Instance,
	index: number,
	pos: Vector3,
	isGolden: boolean
): Part
	local nodeId = string.format("W2_Kapustochka_%02d", index)
	local coreColor = if isGolden
		then Color3.fromRGB(255, 215, 55)
		else Color3.fromRGB(85, 255, 130)
	local leafColor = if isGolden then Color3.fromRGB(255, 175, 25) else Color3.fromRGB(40, 200, 95)

	local cabbage = createPart({
		Name = nodeId,
		Size = if isGolden then Vector3.new(2.4, 2.2, 2.4) else Vector3.new(1.9, 1.75, 1.9),
		CFrame = CFrame.new(pos),
		Color = coreColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Shape = Enum.PartType.Ball,
		Parent = parent,
	})
	cabbage.CastShadow = false
	cabbage:SetAttribute("WorldId", WORLD2_ID)
	cabbage:SetAttribute("NodeId", nodeId)
	cabbage:SetAttribute("IsGolden", isGolden)
	cabbage:SetAttribute("Value", if isGolden then 3 else 1)
	CollectionService:AddTag(cabbage, "Kapustochka")

	local leafRing = createPart({
		Name = nodeId .. "_LeafRing",
		Size = if isGolden then Vector3.new(0.45, 3.1, 3.1) else Vector3.new(0.35, 2.5, 2.5),
		CFrame = CFrame.new(pos + Vector3.new(0, -0.25, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = leafColor,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Shape = Enum.PartType.Cylinder,
		Parent = cabbage,
	})
	leafRing.CastShadow = false

	addSign(
		cabbage,
		if isGolden then "GOLDEN KAPUSTOCHKA" else "KAPUSTOCHKA",
		if isGolden then "+3 Rare Cabbage" else "Bring to Patrik",
		coreColor,
		Vector3.new(0, 3.2, 0)
	)
	return cabbage
end

local function addSpeedPad(
	parent: Instance,
	name: string,
	topCenter: Vector3,
	size: Vector3,
	multiplier: number,
	duration: number
): Part
	local pad = createPart({
		Name = name,
		Size = size,
		CFrame = CFrame.new(topCenter + Vector3.new(0, size.Y * 0.5, 0)),
		Color = Color3.fromRGB(80, 255, 165),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = parent,
	})
	pad:SetAttribute("Multiplier", multiplier)
	pad:SetAttribute("Duration", duration)
	CollectionService:AddTag(pad, Registry.CollectionTags.SpeedPad)
	return pad
end

local function addBouncePad(
	parent: Instance,
	name: string,
	topCenter: Vector3,
	size: Vector3,
	bounceVelocity: number
): Part
	local pad = createPart({
		Name = name,
		Size = size,
		CFrame = CFrame.new(topCenter + Vector3.new(0, size.Y * 0.5, 0)),
		Color = Color3.fromRGB(255, 65, 215),
		Material = Enum.Material.Neon,
		Parent = parent,
	})
	pad:SetAttribute("BounceVelocity", bounceVelocity)
	CollectionService:AddTag(pad, Registry.CollectionTags.BouncePad)
	return pad
end

local function addCoin(
	parent: Instance,
	worldId: string,
	prefix: string,
	index: number,
	pos: Vector3,
	value: number
): Part
	local nodeId = string.format("%s_Coin_%02d", prefix, index)
	local coin = createPart({
		Name = nodeId,
		Size = Vector3.new(0.6, 2.4, 2.4),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(255, 215, 50),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Shape = Enum.PartType.Cylinder,
		Parent = parent,
	})
	coin:SetAttribute("WorldId", worldId)
	coin:SetAttribute("NodeId", nodeId)
	coin:SetAttribute("Value", value)
	CollectionService:AddTag(coin, Registry.CollectionTags.Coin)
	return coin
end

local function addItemBox(
	parent: Instance,
	worldId: string,
	prefix: string,
	index: number,
	pos: Vector3
): Part
	local boxId = string.format("%s_Box_%02d", prefix, index)
	local box = createPart({
		Name = boxId,
		Size = Vector3.new(2.8, 2.8, 2.8),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(45), 0),
		Color = Color3.fromRGB(255, 130, 40),
		Material = Enum.Material.Neon,
		Transparency = 0.1,
		CanCollide = false,
		Parent = parent,
	})
	box:SetAttribute("WorldId", worldId)
	box:SetAttribute("BoxId", boxId)
	CollectionService:AddTag(box, Registry.CollectionTags.ItemBox)
	return box
end

local function addKillBrick(
	parent: Instance,
	worldId: string,
	name: string,
	center: Vector3,
	size: Vector3,
	color: Color3
): Part
	local killPart = createPart({
		Name = name,
		Size = size,
		CFrame = CFrame.new(center),
		Color = color,
		Material = Enum.Material.Neon,
		Transparency = 0.6,
		CanCollide = false,
		Parent = parent,
	})
	killPart.CastShadow = false
	killPart:SetAttribute("WorldId", worldId)
	CollectionService:AddTag(killPart, Registry.CollectionTags.KillBrick)
	return killPart
end

local function addLoopingRunway(
	parent: Instance,
	origin: Vector3,
	worldId: string,
	bossId: string,
	width: number,
	floorColor: Color3,
	railColor: Color3,
	archAccent: Color3,
	pillarColor: Color3
)
	local totalLen = 960
	local floor = createPart({
		Name = "RunwayFloor",
		Size = Vector3.new(width, 3, totalLen),
		CFrame = CFrame.new(origin + Vector3.new(0, -1.5, totalLen * 0.5)),
		Color = floorColor,
		Parent = parent,
	})
	floor:SetAttribute("TrackWidth", width)
	floor:SetAttribute("KapustochkaRainZone", true)

	local railX = width * 0.5 + 0.6
	createPart({
		Name = "LeftRail",
		Size = Vector3.new(1.2, 1.4, totalLen),
		CFrame = CFrame.new(origin + Vector3.new(-railX, 0.7, totalLen * 0.5)),
		Color = railColor,
		Material = Enum.Material.Neon,
		Parent = parent,
	})
	createPart({
		Name = "RightRail",
		Size = Vector3.new(1.2, 1.4, totalLen),
		CFrame = CFrame.new(origin + Vector3.new(railX, 0.7, totalLen * 0.5)),
		Color = railColor,
		Material = Enum.Material.Neon,
		Parent = parent,
	})
	createPart({
		Name = "CenterGuide",
		Size = Vector3.new(1.1, 0.15, totalLen),
		CFrame = CFrame.new(origin + Vector3.new(0, 0.075, totalLen * 0.5)),
		Color = archAccent,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = parent,
	})

	-- Clean open-sky low edge beacons every 60 studs (ZERO tall pillars or overhead ceiling beams!)
	local halfW = width * 0.5 + 1.4
	for zOff = 12, 900, 60 do
		for _, side in { -1, 1 } do
			createPart({
				Name = string.format("Bollard_%d_%s", zOff, if side < 0 then "L" else "R"),
				Size = Vector3.new(2.2, 2.4, 2.2),
				CFrame = CFrame.new(origin + Vector3.new(side * halfW, 1.2, zOff)),
				Color = pillarColor,
				Parent = parent,
			})
			createPart({
				Name = string.format("Beacon_%d_%s", zOff, if side < 0 then "L" else "R"),
				Size = Vector3.new(1.5, 1.2, 1.5),
				CFrame = CFrame.new(origin + Vector3.new(side * halfW, 3.0, zOff)),
				Color = archAccent,
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = parent,
			})
		end
	end

	local loopStart = createPart({
		Name = "BossLoopStart",
		Size = Vector3.new(width, 16, 4),
		CFrame = CFrame.new(origin + Vector3.new(0, 8, 12)),
		Color = archAccent,
		Material = Enum.Material.Neon,
		Transparency = 0.88,
		CanCollide = false,
		Parent = parent,
	})
	loopStart:SetAttribute("WorldId", worldId)
	loopStart:SetAttribute("BossId", bossId)
	loopStart:SetAttribute("TrackWidth", width)
	CollectionService:AddTag(loopStart, Registry.CollectionTags.BossLoopStart)

	local loopEnd = createPart({
		Name = "BossLoopEnd",
		Size = Vector3.new(width, 16, 4),
		CFrame = CFrame.new(origin + Vector3.new(0, 8, 900)),
		Color = railColor,
		Material = Enum.Material.Neon,
		Transparency = 0.88,
		CanCollide = false,
		Parent = parent,
	})
	loopEnd:SetAttribute("WorldId", worldId)
	loopEnd:SetAttribute("BossId", bossId)
	loopEnd:SetAttribute("TrackWidth", width)
	CollectionService:AddTag(loopEnd, Registry.CollectionTags.BossLoopEnd)

	-- Spacious dodge hurdles, cover blocks & 3 SpeedPads spaced across the full 900-stud Boss Rush arena
	for idx, zHurdle in { 88, 260, 440, 620, 790 } do
		createPart({
			Name = string.format("CyberHurdle_%02d", idx),
			Size = Vector3.new(width - 10, 2.7, 2.2),
			CFrame = CFrame.new(origin + Vector3.new(0, 1.35, zHurdle)),
			Color = railColor,
			Material = Enum.Material.Neon,
			Parent = parent,
		})
	end
	for idx, zCover in { 150, 350, 540, 710 } do
		createPart({
			Name = string.format("CoverBlock_%02dL", idx),
			Size = Vector3.new(8, 5.5, 4.5),
			CFrame = CFrame.new(origin + Vector3.new(-20, 2.75, zCover)),
			Color = pillarColor,
			Parent = parent,
		})
		createPart({
			Name = string.format("CoverBlock_%02dR", idx),
			Size = Vector3.new(8, 5.5, 4.5),
			CFrame = CFrame.new(origin + Vector3.new(20, 2.75, zCover)),
			Color = pillarColor,
			Parent = parent,
		})
	end
	for idx, zSpeed in { 200, 490, 750 } do
		addSpeedPad(
			parent,
			string.format("BossSpeedPad_%02d", idx),
			origin + Vector3.new(0, 0, zSpeed),
			Vector3.new(18, 0.35, 14),
			1.4,
			2.2
		)
	end
	for idx, zCenter in { 300, 660 } do
		createPart({
			Name = string.format("CoverBlock_%02dCenter", idx),
			Size = Vector3.new(10, 6.0, 5),
			CFrame = CFrame.new(origin + Vector3.new(0, 3.0, zCenter)),
			Color = pillarColor,
			Parent = parent,
		})
	end

	addKillBrick(
		parent,
		worldId,
		"RunwayKillBrick",
		origin + Vector3.new(0, -18, totalLen * 0.5),
		Vector3.new(width + 120, 2, totalLen + 80),
		railColor
	)
end

local function buildWorld2()
	local worldsFolder = Workspace:FindFirstChild("Worlds")
	if not worldsFolder then
		worldsFolder = Instance.new("Folder")
		worldsFolder.Name = "Worlds"
		worldsFolder.Parent = Workspace
	end

	if worldsFolder:FindFirstChild(WORLD2_ID) then
		return
	end

	local worldFolder = Instance.new("Folder")
	worldFolder.Name = WORLD2_ID
	worldFolder.Parent = worldsFolder

	local parkourFolder = Instance.new("Folder")
	parkourFolder.Name = "Parkour"
	parkourFolder.Parent = worldFolder

	local bossTrackFolder = Instance.new("Folder")
	bossTrackFolder.Name = "BossTrack"
	bossTrackFolder.Parent = worldFolder

	local O = WORLD2_ORIGIN
	local coinIdx = 0
	local function coinRow(startPos: Vector3, step: Vector3, count: number, value: number)
		for i = 0, count - 1 do
			coinIdx += 1
			addCoin(parkourFolder, WORLD2_ID, "W2", coinIdx, startPos + step * i, value)
		end
	end

	local boxIdx = 0
	local function placeBox(pos: Vector3)
		boxIdx += 1
		addItemBox(parkourFolder, WORLD2_ID, "W2", boxIdx, pos)
	end

	local kapIdx = 0
	local function placeKapustochka(pos: Vector3, isGolden: boolean)
		kapIdx += 1
		addKapustochka(parkourFolder, kapIdx, pos, isGolden)
	end

	-- Start Deck + Lobby Return Portal
	local spawnDeck =
		addPlatform(worldFolder, "Spawn", O, Vector3.new(22, 3, 20), Color3.fromRGB(26, 32, 54))
	addSign(
		spawnDeck,
		"WORLD 2: CYBER NEON ARENA",
		"Moving platforms, Double Jump shortcuts & Mecha Overlord!",
		Color3.fromRGB(0, 235, 255),
		Vector3.new(0, 8, -4)
	)

	local lobbyPortal = createPart({
		Name = "LobbyPortal",
		Size = Vector3.new(3, 9, 8),
		CFrame = CFrame.new(O + Vector3.new(-10, 4.5, -2)),
		Color = Color3.fromRGB(70, 175, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.35,
		CanCollide = false,
		Parent = worldFolder,
	})
	lobbyPortal:SetAttribute("TargetWorldId", "Lobby")
	CollectionService:AddTag(lobbyPortal, Registry.CollectionTags.WorldPortal)
	addSign(
		lobbyPortal,
		"<- LOBBY",
		"Return to Lobby",
		Color3.fromRGB(90, 210, 255),
		Vector3.new(0, 7, 0)
	)

	-- SECTION 1: Moving Lateral Cyber Decks (MovingPlatforms 1 & 2 -> Checkpoint 1)
	addPlatform(
		parkourFolder,
		"W2_Plat_01",
		O + Vector3.new(0, 1, 21),
		Vector3.new(12, 2.5, 10),
		Color3.fromRGB(36, 46, 78)
	)
	coinRow(O + Vector3.new(0, 4, 18), Vector3.new(0, 0, 3), 3, 20)

	addMovingPlatform(
		parkourFolder,
		"MovingPlatform_01_Lateral",
		O + Vector3.new(0, 2, 39),
		Vector3.new(11, 2, 10),
		Vector3.new(9, 0, 0),
		1.5,
		0,
		Color3.fromRGB(0, 210, 255)
	)
	addMovingPlatform(
		parkourFolder,
		"MovingPlatform_02_Lateral",
		O + Vector3.new(0, 3, 57),
		Vector3.new(11, 2, 10),
		Vector3.new(9, 0, 0),
		1.65,
		math.pi,
		Color3.fromRGB(255, 65, 210)
	)

	addPlatform(
		parkourFolder,
		"W2_Plat_02",
		O + Vector3.new(0, 3, 76),
		Vector3.new(14, 2.5, 12),
		Color3.fromRGB(36, 46, 78)
	)
	placeBox(O + Vector3.new(0, 6, 76))
	addSpeedPad(
		parkourFolder,
		"W2_SpeedPad_01",
		O + Vector3.new(0, 3, 78),
		Vector3.new(8, 0.35, 8),
		1.6,
		2.5
	)

	addCheckpoint(parkourFolder, WORLD2_ID, 1, O + Vector3.new(0, 3.5, 98), Vector3.new(18, 3, 16))
	placeKapustochka(O + Vector3.new(5.5, 6.8, 98), false)

	-- SECTION 2: Cyber Ferry & Bounce Tower + Air Dash Shortcut #1 (MovingPlatforms 3 & 4 -> CP 2)
	addMovingPlatform(
		parkourFolder,
		"MovingPlatform_03_Ferry",
		O + Vector3.new(0, 4, 122),
		Vector3.new(12, 2, 12),
		Vector3.new(0, 0, 8),
		1.45,
		0,
		Color3.fromRGB(80, 255, 175)
	)
	addPlatform(
		parkourFolder,
		"W2_Plat_03",
		O + Vector3.new(0, 4.5, 146),
		Vector3.new(14, 2.5, 12),
		Color3.fromRGB(40, 48, 82)
	)
	placeBox(O + Vector3.new(-3.5, 7.5, 146))
	placeBox(O + Vector3.new(3.5, 7.5, 146))
	addBouncePad(
		parkourFolder,
		"W2_BouncePad_01",
		O + Vector3.new(0, 4.5, 149),
		Vector3.new(7, 0.8, 7),
		90
	)

	addPlatform(
		parkourFolder,
		"W2_Plat_04_HighDeck",
		O + Vector3.new(0, 17, 168),
		Vector3.new(16, 3, 14),
		Color3.fromRGB(48, 42, 88)
	)
	coinRow(O + Vector3.new(-4, 20, 168), Vector3.new(4, 0, 0), 3, 20)

	addMovingPlatform(
		parkourFolder,
		"MovingPlatform_04_Vertical",
		O + Vector3.new(0, 20, 187),
		Vector3.new(11, 2, 11),
		Vector3.new(0, 5.0, 0),
		1.6,
		0.5,
		Color3.fromRGB(0, 215, 255)
	)

	-- Double Jump / Air Dash Shortcut #1 on +X side
	local dashShortcut1 = addPlatform(
		parkourFolder,
		"W2_DashShortcut_01",
		O + Vector3.new(22, 17, 144),
		Vector3.new(9, 2, 18),
		Color3.fromRGB(255, 70, 220),
		Enum.Material.Neon
	)
	addSign(
		dashShortcut1,
		"AIR DASH SHORTCUT ⚡",
		"Double Jump / Air Dash (+35 Coins)",
		Color3.fromRGB(255, 110, 235),
		Vector3.new(0, 5.5, 0)
	)
	coinRow(O + Vector3.new(22, 20, 138), Vector3.new(0, 0, 5), 3, 35)
	placeKapustochka(O + Vector3.new(22, 21.0, 151), true)
	placeKapustochka(O + Vector3.new(0, 20.5, 168), false)

	addCheckpoint(parkourFolder, WORLD2_ID, 2, O + Vector3.new(0, 23, 208), Vector3.new(18, 3, 16))

	-- SECTION 3: Neon PvP Dual Highway & Moving Gauntlet (MovingPlatforms 5 & 6 -> CP 3)
	addPlatform(
		parkourFolder,
		"W2_PvpLaneL",
		O + Vector3.new(-7.5, 23, 240),
		Vector3.new(6, 2.5, 34),
		Color3.fromRGB(36, 48, 86)
	)
	addPlatform(
		parkourFolder,
		"W2_PvpLaneR",
		O + Vector3.new(7.5, 23, 240),
		Vector3.new(6, 2.5, 34),
		Color3.fromRGB(36, 48, 86)
	)
	addPlatform(
		parkourFolder,
		"W2_PvpCross",
		O + Vector3.new(0, 23, 240),
		Vector3.new(11, 2.5, 8),
		Color3.fromRGB(255, 65, 210)
	)
	placeBox(O + Vector3.new(0, 26, 240))
	addSpeedPad(
		parkourFolder,
		"W2_SpeedPad_02",
		O + Vector3.new(-7.5, 23, 250),
		Vector3.new(5, 0.35, 10),
		1.65,
		2.5
	)
	addSpeedPad(
		parkourFolder,
		"W2_SpeedPad_03",
		O + Vector3.new(7.5, 23, 250),
		Vector3.new(5, 0.35, 10),
		1.65,
		2.5
	)

	addMovingPlatform(
		parkourFolder,
		"MovingPlatform_05_Sweep",
		O + Vector3.new(0, 24, 274),
		Vector3.new(12, 2, 10),
		Vector3.new(11, 0, 0),
		1.85,
		0.4,
		Color3.fromRGB(0, 225, 255)
	)
	addMovingPlatform(
		parkourFolder,
		"MovingPlatform_06_Ferry",
		O + Vector3.new(0, 25, 298),
		Vector3.new(11, 2, 11),
		Vector3.new(0, 0, 8),
		1.7,
		1.5,
		Color3.fromRGB(80, 255, 175)
	)
	coinRow(O + Vector3.new(0, 28, 294), Vector3.new(0, 0, 4), 3, 25)

	addCheckpoint(parkourFolder, WORLD2_ID, 3, O + Vector3.new(0, 26, 322), Vector3.new(18, 3, 16))
	placeKapustochka(O + Vector3.new(-5.5, 29.4, 322), false)

	-- SECTION 4: Cyber Tower Ascent + Dash Shortcut #2 -> Checkpoint 4 -> Mecha Boss Trigger
	addPlatform(
		parkourFolder,
		"W2_Plat_05",
		O + Vector3.new(-5, 28, 342),
		Vector3.new(11, 2.5, 11),
		Color3.fromRGB(48, 56, 98)
	)
	placeBox(O + Vector3.new(-5, 31, 342))
	addBouncePad(
		parkourFolder,
		"W2_BouncePad_02",
		O + Vector3.new(-5, 28, 344),
		Vector3.new(6.5, 0.8, 6.5),
		90
	)

	addPlatform(
		parkourFolder,
		"W2_Plat_06",
		O + Vector3.new(0, 40, 364),
		Vector3.new(16, 3, 14),
		Color3.fromRGB(48, 56, 98)
	)
	coinRow(O + Vector3.new(0, 43, 360), Vector3.new(0, 0, 4), 3, 25)
	placeBox(O + Vector3.new(4, 43, 364))

	local dashShortcut2 = addPlatform(
		parkourFolder,
		"W2_DashShortcut_02",
		O + Vector3.new(20, 40, 348),
		Vector3.new(9, 2, 16),
		Color3.fromRGB(0, 235, 255),
		Enum.Material.Neon
	)
	addSign(
		dashShortcut2,
		"CYBER SHORTCUT ⚡",
		"Air Dash straight to the summit (+35 Coins)",
		Color3.fromRGB(0, 240, 255),
		Vector3.new(0, 5.5, 0)
	)
	coinRow(O + Vector3.new(20, 43, 344), Vector3.new(0, 0, 4), 3, 35)
	placeKapustochka(O + Vector3.new(20, 43.8, 354), true)
	placeKapustochka(O + Vector3.new(-5, 43.5, 364), false)

	addCheckpoint(parkourFolder, WORLD2_ID, 4, O + Vector3.new(0, 41, 388), Vector3.new(22, 3, 18))

	-- Boss Trigger Gate (World2Mecha)
	local gateDeck = O + Vector3.new(0, 41, 406)
	addPlatform(
		bossTrackFolder,
		"MechaGateDeck",
		gateDeck,
		Vector3.new(24, 3, 18),
		Color3.fromRGB(28, 34, 58)
	)
	createPart({
		Name = "MechaArch_L",
		Size = Vector3.new(3, 15, 3.5),
		CFrame = CFrame.new(gateDeck + Vector3.new(-9, 7.5, 0)),
		Color = Color3.fromRGB(30, 36, 56),
		Parent = bossTrackFolder,
	})
	createPart({
		Name = "MechaArch_R",
		Size = Vector3.new(3, 15, 3.5),
		CFrame = CFrame.new(gateDeck + Vector3.new(9, 7.5, 0)),
		Color = Color3.fromRGB(30, 36, 56),
		Parent = bossTrackFolder,
	})
	createPart({
		Name = "MechaArch_Top",
		Size = Vector3.new(21, 3, 4),
		CFrame = CFrame.new(gateDeck + Vector3.new(0, 16.5, 0)),
		Color = Color3.fromRGB(0, 230, 255),
		Material = Enum.Material.Neon,
		Parent = bossTrackFolder,
	})

	local bossTrigger = createPart({
		Name = "BossTrigger",
		Size = Vector3.new(15, 13, 3.5),
		CFrame = CFrame.new(gateDeck + Vector3.new(0, 6.5, 0)),
		Color = Color3.fromRGB(255, 65, 210),
		Material = Enum.Material.Neon,
		Transparency = 0.38,
		CanCollide = false,
		Parent = bossTrackFolder,
	})
	bossTrigger:SetAttribute("WorldId", WORLD2_ID)
	bossTrigger:SetAttribute("BossId", WORLD2_BOSS_ID)
	CollectionService:AddTag(bossTrigger, Registry.CollectionTags.BossTrigger)
	addSign(
		bossTrigger,
		"BOSS FIGHT: MECHA OVERLORD",
		"Step in — dodge vertical lasers & energy orbs!",
		Color3.fromRGB(0, 240, 255),
		Vector3.new(0, 10.5, 0)
	)

	-- World 2 Looping Boss Track starting right past MechaGateDeck
	local trackOrigin = gateDeck + Vector3.new(0, 0, 9)
	addLoopingRunway(
		bossTrackFolder,
		trackOrigin,
		WORLD2_ID,
		WORLD2_BOSS_ID,
		TRACK_WIDTH,
		Color3.fromRGB(24, 30, 50),
		Color3.fromRGB(255, 65, 210),
		Color3.fromRGB(0, 230, 255),
		Color3.fromRGB(38, 46, 74)
	)

	-- Victory Return Portal at end of World 2 Boss Track
	local exitPortal = createPart({
		Name = "VictoryLobbyPortal",
		Size = Vector3.new(12, 13, 3),
		CFrame = CFrame.new(trackOrigin + Vector3.new(0, 6.5, 246)),
		Color = Color3.fromRGB(70, 235, 150),
		Material = Enum.Material.Neon,
		Transparency = 0.35,
		CanCollide = false,
		Parent = bossTrackFolder,
	})
	exitPortal:SetAttribute("TargetWorldId", "Lobby")
	CollectionService:AddTag(exitPortal, Registry.CollectionTags.WorldPortal)
	addSign(
		exitPortal,
		"VICTORY! -> LOBBY",
		"Return to Lobby & Boss Rush",
		Color3.fromRGB(90, 255, 165),
		Vector3.new(0, 10, 0)
	)

	-- KillBricks beneath World 2 Parkour tiers
	addKillBrick(
		parkourFolder,
		WORLD2_ID,
		"W2_KillBrick_1",
		O + Vector3.new(0, -14, 80),
		Vector3.new(150, 2, 200),
		Color3.fromRGB(255, 55, 165)
	)
	addKillBrick(
		parkourFolder,
		WORLD2_ID,
		"W2_KillBrick_2",
		O + Vector3.new(0, 4, 240),
		Vector3.new(150, 2, 180),
		Color3.fromRGB(255, 55, 165)
	)
	addKillBrick(
		parkourFolder,
		WORLD2_ID,
		"W2_KillBrick_3",
		O + Vector3.new(0, 18, 370),
		Vector3.new(150, 2, 130),
		Color3.fromRGB(255, 55, 165)
	)
end

local function buildBossRushArena()
	if Workspace:FindFirstChild(RUSH_WORLD_ID) then
		return
	end

	local arenaFolder = Instance.new("Folder")
	arenaFolder.Name = RUSH_WORLD_ID
	arenaFolder.Parent = Workspace

	local O = RUSH_ORIGIN

	-- Spacious Arena Spawn Deck
	local spawnDeck =
		addPlatform(arenaFolder, "Spawn", O, Vector3.new(54, 3, 28), Color3.fromRGB(46, 30, 68))
	addSign(
		spawnDeck,
		"BOSS RUSH ARENA",
		"Wide 64-stud Gauntlet Arena · Rising loot multiplier every wave!",
		Color3.fromRGB(220, 110, 255),
		Vector3.new(0, 8, -3)
	)

	-- Quick Lobby exit portal behind Spawn
	local lobbyPortal = createPart({
		Name = "LobbyPortal",
		Size = Vector3.new(3, 9, 10),
		CFrame = CFrame.new(O + Vector3.new(-24, 4.5, -2)),
		Color = Color3.fromRGB(70, 175, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.35,
		CanCollide = false,
		Parent = arenaFolder,
	})
	lobbyPortal:SetAttribute("TargetWorldId", "Lobby")
	CollectionService:AddTag(lobbyPortal, Registry.CollectionTags.WorldPortal)
	addSign(
		lobbyPortal,
		"<- LOBBY",
		"Exit Boss Rush",
		Color3.fromRGB(90, 210, 255),
		Vector3.new(0, 7, 0)
	)

	-- Giant 64-stud Wide Infinite-Loop Boss Rush Straightaway
	addLoopingRunway(
		arenaFolder,
		O + Vector3.new(0, 0, 14),
		RUSH_WORLD_ID,
		"BossRush",
		TRACK_WIDTH,
		Color3.fromRGB(36, 26, 56),
		Color3.fromRGB(210, 75, 255),
		Color3.fromRGB(255, 200, 65),
		Color3.fromRGB(54, 38, 78)
	)
end

local World2Builder: Types.ModuleLifecycle = {
	Order = 23,
}

function World2Builder.Init()
	if initialized or workspace:FindFirstChild("World") then
		return
	end
	initialized = true
	buildWorld2()
	buildBossRushArena()
end

return table.freeze(World2Builder)
