--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

local WORLD3_ID = "World3"
local WORLD3_BOSS_ID = "World3Titan"
local WORLD3_ORIGIN = Vector3.new(0, 36, 1400)
local TRACK_WIDTH = 64

local TAG_DAILY_WHEEL = "DailyWheelStand"
local TAG_LEADERBOARD = "LeaderboardBoard"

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
	gui.Size = UDim2.fromScale(11.5, 3.1)
	gui.StudsOffset = studsOffset
	gui.AlwaysOnTop = false
	gui.MaxDistance = 95
	gui.Parent = parent

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(22, 14, 34)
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
	subLabel.TextColor3 = Color3.fromRGB(245, 240, 255)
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
	index: number,
	topCenter: Vector3,
	deckSize: Vector3
): Part
	addPlatform(
		parent,
		string.format("CheckpointDeck_%d", index),
		topCenter,
		deckSize,
		Color3.fromRGB(44, 24, 62)
	)
	local pad = createPart({
		Name = string.format("Checkpoint_%d", index),
		Size = Vector3.new(8, 0.5, 8),
		CFrame = CFrame.new(topCenter + Vector3.new(0, 0.25, 0)),
		Color = Color3.fromRGB(255, 165, 45),
		Material = Enum.Material.Neon,
		Parent = parent,
	})
	pad:SetAttribute("WorldId", WORLD3_ID)
	pad:SetAttribute("CheckpointIndex", index)
	CollectionService:AddTag(pad, Registry.CollectionTags.Checkpoint)
	addSign(
		pad,
		string.format("CITADEL CP %d", index),
		"Saved respawn point",
		Color3.fromRGB(255, 185, 65),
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
	local nodeId = string.format("W3_Kapustochka_%02d", index)
	local coreColor = if isGolden
		then Color3.fromRGB(255, 215, 55)
		else Color3.fromRGB(95, 245, 115)
	local leafColor = if isGolden then Color3.fromRGB(255, 170, 25) else Color3.fromRGB(50, 190, 75)

	local cabbage = createPart({
		Name = nodeId,
		Size = if isGolden then Vector3.new(2.5, 2.3, 2.5) else Vector3.new(2.0, 1.85, 2.0),
		CFrame = CFrame.new(pos),
		Color = coreColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Shape = Enum.PartType.Ball,
		Parent = parent,
	})
	cabbage.CastShadow = false
	cabbage:SetAttribute("WorldId", WORLD3_ID)
	cabbage:SetAttribute("NodeId", nodeId)
	cabbage:SetAttribute("IsGolden", isGolden)
	cabbage:SetAttribute("Value", if isGolden then 3 else 1)
	CollectionService:AddTag(cabbage, "Kapustochka")

	local leafRing = createPart({
		Name = nodeId .. "_LeafRing",
		Size = if isGolden then Vector3.new(0.45, 3.2, 3.2) else Vector3.new(0.35, 2.6, 2.6),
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
		Color = Color3.fromRGB(255, 125, 35),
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
		Color = Color3.fromRGB(195, 70, 255),
		Material = Enum.Material.Neon,
		Parent = parent,
	})
	pad:SetAttribute("BounceVelocity", bounceVelocity)
	CollectionService:AddTag(pad, Registry.CollectionTags.BouncePad)
	return pad
end

local function addCoin(parent: Instance, index: number, pos: Vector3, value: number): Part
	local nodeId = string.format("W3_Coin_%02d", index)
	local coin = createPart({
		Name = nodeId,
		Size = Vector3.new(0.6, 2.5, 2.5),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(255, 215, 50),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Shape = Enum.PartType.Cylinder,
		Parent = parent,
	})
	coin:SetAttribute("WorldId", WORLD3_ID)
	coin:SetAttribute("NodeId", nodeId)
	coin:SetAttribute("Value", value)
	CollectionService:AddTag(coin, Registry.CollectionTags.Coin)
	return coin
end

local function addItemBox(parent: Instance, index: number, pos: Vector3): Part
	local boxId = string.format("W3_Box_%02d", index)
	local box = createPart({
		Name = boxId,
		Size = Vector3.new(2.8, 2.8, 2.8),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(45), 0),
		Color = Color3.fromRGB(255, 130, 35),
		Material = Enum.Material.Neon,
		Transparency = 0.1,
		CanCollide = false,
		Parent = parent,
	})
	box:SetAttribute("WorldId", WORLD3_ID)
	box:SetAttribute("BoxId", boxId)
	CollectionService:AddTag(box, Registry.CollectionTags.ItemBox)
	return box
end

local function addKillBrick(parent: Instance, name: string, center: Vector3, size: Vector3): Part
	local killPart = createPart({
		Name = name,
		Size = size,
		CFrame = CFrame.new(center),
		Color = Color3.fromRGB(255, 75, 25),
		Material = Enum.Material.Neon,
		Transparency = 0.55,
		CanCollide = false,
		Parent = parent,
	})
	killPart.CastShadow = false
	killPart:SetAttribute("WorldId", WORLD3_ID)
	CollectionService:AddTag(killPart, Registry.CollectionTags.KillBrick)
	return killPart
end

local function buildWorld3()
	local worldsFolder = Workspace:FindFirstChild("Worlds")
	if not worldsFolder then
		worldsFolder = Instance.new("Folder")
		worldsFolder.Name = "Worlds"
		worldsFolder.Parent = Workspace
	end
	if worldsFolder:FindFirstChild(WORLD3_ID) then
		return
	end

	local worldFolder = Instance.new("Folder")
	worldFolder.Name = WORLD3_ID
	worldFolder.Parent = worldsFolder

	local parkourFolder = Instance.new("Folder")
	parkourFolder.Name = "Parkour"
	parkourFolder.Parent = worldFolder

	local bossTrackFolder = Instance.new("Folder")
	bossTrackFolder.Name = "BossTrack"
	bossTrackFolder.Parent = worldFolder

	local O = WORLD3_ORIGIN
	local coinIdx = 0
	local function coinRow(startPos: Vector3, step: Vector3, count: number, value: number)
		for i = 0, count - 1 do
			coinIdx += 1
			addCoin(parkourFolder, coinIdx, startPos + step * i, value)
		end
	end

	local boxIdx = 0
	local function placeBox(pos: Vector3)
		boxIdx += 1
		addItemBox(parkourFolder, boxIdx, pos)
	end

	local kapIdx = 0
	local function placeKapustochka(pos: Vector3, isGolden: boolean)
		kapIdx += 1
		addKapustochka(parkourFolder, kapIdx, pos, isGolden)
	end

	local obsidian = Color3.fromRGB(38, 26, 52)
	local basalt = Color3.fromRGB(58, 32, 68)
	local magmaTrim = Color3.fromRGB(255, 95, 30)
	local cosmicViolet = Color3.fromRGB(185, 75, 255)

	-- Start Deck + Lobby Return Portal
	local spawnDeck = addPlatform(worldFolder, "Spawn", O, Vector3.new(24, 3, 20), obsidian)
	addSign(
		spawnDeck,
		"WORLD 3: COSMIC LAVA CITADEL",
		"Extreme parkour, moving lava platforms & 3-phase Titan Boss!",
		Color3.fromRGB(255, 145, 55),
		Vector3.new(0, 8.5, -4)
	)

	local lobbyPortal = createPart({
		Name = "LobbyPortal",
		Size = Vector3.new(3, 9, 8),
		CFrame = CFrame.new(O + Vector3.new(-11, 4.5, -2)),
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

	-- SECTION 1: Molten Stepping Stones & Lateral Magma Platforms (Plats 1–4 + MP 1–2 -> CP 1)
	addPlatform(
		parkourFolder,
		"W3_Plat_01",
		O + Vector3.new(0, 1, 21),
		Vector3.new(12, 2.5, 10),
		basalt
	)
	coinRow(O + Vector3.new(0, 4, 18), Vector3.new(0, 0, 3), 3, 30)

	addPlatform(
		parkourFolder,
		"W3_Plat_02",
		O + Vector3.new(-5, 2.5, 38),
		Vector3.new(11, 2.5, 10),
		obsidian
	)
	placeBox(O + Vector3.new(-5, 5.5, 38))

	addMovingPlatform(
		parkourFolder,
		"W3_MovingPlatform_01",
		O + Vector3.new(0, 3.5, 56),
		Vector3.new(11, 2, 10),
		Vector3.new(10, 0, 0),
		1.65,
		0,
		magmaTrim
	)
	addMovingPlatform(
		parkourFolder,
		"W3_MovingPlatform_02",
		O + Vector3.new(0, 4.5, 74),
		Vector3.new(11, 2, 10),
		Vector3.new(10, 0, 0),
		1.8,
		math.pi,
		cosmicViolet
	)

	addPlatform(
		parkourFolder,
		"W3_Plat_03",
		O + Vector3.new(0, 5, 92),
		Vector3.new(14, 2.5, 12),
		basalt
	)
	addSpeedPad(
		parkourFolder,
		"W3_SpeedPad_01",
		O + Vector3.new(0, 5, 94),
		Vector3.new(8, 0.35, 8),
		1.65,
		2.5
	)
	addPlatform(
		parkourFolder,
		"W3_Plat_04",
		O + Vector3.new(0, 5.5, 114),
		Vector3.new(14, 2.5, 12),
		obsidian
	)
	coinRow(O + Vector3.new(-3, 8.5, 114), Vector3.new(3, 0, 0), 3, 30)

	addCheckpoint(parkourFolder, 1, O + Vector3.new(0, 6, 136), Vector3.new(18, 3, 16))
	placeKapustochka(O + Vector3.new(5.5, 9.5, 136), false)

	-- SECTION 2: Cosmic Bounce Spire, Ferry & Air Dash Shortcut #1 (Plats 5–8 + MP 3–4 -> CP 2)
	addPlatform(
		parkourFolder,
		"W3_Plat_05",
		O + Vector3.new(0, 6, 156),
		Vector3.new(13, 2.5, 12),
		basalt
	)
	addBouncePad(
		parkourFolder,
		"W3_BouncePad_01",
		O + Vector3.new(0, 6, 158),
		Vector3.new(7, 0.8, 7),
		92
	)

	addPlatform(
		parkourFolder,
		"W3_Plat_06",
		O + Vector3.new(0, 19, 178),
		Vector3.new(16, 3, 14),
		obsidian
	)
	placeBox(O + Vector3.new(-4, 22, 178))
	placeBox(O + Vector3.new(4, 22, 178))

	addMovingPlatform(
		parkourFolder,
		"W3_MovingPlatform_03_Ferry",
		O + Vector3.new(0, 20, 202),
		Vector3.new(11, 2, 11),
		Vector3.new(0, 0, 9),
		1.55,
		0,
		magmaTrim
	)
	addPlatform(
		parkourFolder,
		"W3_Plat_07",
		O + Vector3.new(0, 21, 226),
		Vector3.new(13, 2.5, 12),
		basalt
	)
	coinRow(O + Vector3.new(0, 24, 222), Vector3.new(0, 0, 4), 3, 30)

	addMovingPlatform(
		parkourFolder,
		"W3_MovingPlatform_04_Lift",
		O + Vector3.new(0, 24, 245),
		Vector3.new(11, 2, 11),
		Vector3.new(0, 5.5, 0),
		1.7,
		0.4,
		cosmicViolet
	)
	addPlatform(
		parkourFolder,
		"W3_Plat_08",
		O + Vector3.new(0, 27, 265),
		Vector3.new(14, 2.5, 12),
		obsidian
	)

	-- Double Jump / Air Dash Cosmic Shortcut #1 on +X
	local shortcut1 = addPlatform(
		parkourFolder,
		"W3_CosmicShortcut_01",
		O + Vector3.new(23, 26, 216),
		Vector3.new(9, 2, 22),
		Color3.fromRGB(255, 130, 40),
		Enum.Material.Neon
	)
	addSign(
		shortcut1,
		"COSMIC SHORTCUT ⚡",
		"Air Dash / TitanStriders (+50 Coins)",
		Color3.fromRGB(255, 190, 75),
		Vector3.new(0, 5.5, 0)
	)
	coinRow(O + Vector3.new(23, 29, 208), Vector3.new(0, 0, 5), 4, 50)
	placeKapustochka(O + Vector3.new(23, 30.0, 225), true)
	placeKapustochka(O + Vector3.new(0, 22.5, 178), false)

	addCheckpoint(parkourFolder, 2, O + Vector3.new(0, 28, 286), Vector3.new(18, 3, 16))

	-- SECTION 3: Twin Lava Bridges & Dual Moving Gauntlet (Plats 9–12 + MP 5–6 -> CP 3)
	addPlatform(
		parkourFolder,
		"W3_Plat_09_BridgeL",
		O + Vector3.new(-8, 28, 318),
		Vector3.new(6, 2.5, 34),
		obsidian
	)
	addPlatform(
		parkourFolder,
		"W3_Plat_10_BridgeR",
		O + Vector3.new(8, 28, 318),
		Vector3.new(6, 2.5, 34),
		obsidian
	)
	addPlatform(
		parkourFolder,
		"W3_Plat_11_Cross",
		O + Vector3.new(0, 28, 318),
		Vector3.new(12, 2.5, 8),
		magmaTrim
	)
	placeBox(O + Vector3.new(0, 31, 318))
	addSpeedPad(
		parkourFolder,
		"W3_SpeedPad_02",
		O + Vector3.new(-8, 28, 328),
		Vector3.new(5, 0.35, 10),
		1.7,
		2.5
	)
	addSpeedPad(
		parkourFolder,
		"W3_SpeedPad_03",
		O + Vector3.new(8, 28, 328),
		Vector3.new(5, 0.35, 10),
		1.7,
		2.5
	)

	addMovingPlatform(
		parkourFolder,
		"W3_MovingPlatform_05_Sweep",
		O + Vector3.new(0, 29, 352),
		Vector3.new(11, 2, 10),
		Vector3.new(11, 0, 0),
		1.95,
		0.2,
		cosmicViolet
	)
	addMovingPlatform(
		parkourFolder,
		"W3_MovingPlatform_06_Ferry",
		O + Vector3.new(0, 30, 376),
		Vector3.new(11, 2, 11),
		Vector3.new(0, 0, 8.5),
		1.75,
		1.4,
		magmaTrim
	)
	addPlatform(
		parkourFolder,
		"W3_Plat_12",
		O + Vector3.new(0, 31, 398),
		Vector3.new(14, 2.5, 12),
		basalt
	)
	coinRow(O + Vector3.new(-3, 34, 398), Vector3.new(3, 0, 0), 3, 35)

	addCheckpoint(parkourFolder, 3, O + Vector3.new(0, 31, 419), Vector3.new(18, 3, 16))
	placeKapustochka(O + Vector3.new(-5.5, 34.4, 419), false)

	-- SECTION 4: Citadel Spire Climb & Shortcut #2 (Plats 13–16 -> CP 4 -> BossTrigger)
	addPlatform(
		parkourFolder,
		"W3_Plat_13",
		O + Vector3.new(-5, 33, 439),
		Vector3.new(11, 2.5, 11),
		obsidian
	)
	placeBox(O + Vector3.new(-5, 36, 439))
	addBouncePad(
		parkourFolder,
		"W3_BouncePad_02",
		O + Vector3.new(-5, 33, 441),
		Vector3.new(6.5, 0.8, 6.5),
		92
	)

	addPlatform(
		parkourFolder,
		"W3_Plat_14",
		O + Vector3.new(0, 46, 461),
		Vector3.new(16, 3, 14),
		basalt
	)
	coinRow(O + Vector3.new(0, 49, 457), Vector3.new(0, 0, 4), 3, 35)

	addPlatform(
		parkourFolder,
		"W3_Plat_15",
		O + Vector3.new(5, 48, 480),
		Vector3.new(11, 2.5, 11),
		obsidian
	)
	placeBox(O + Vector3.new(5, 51, 480))
	addBouncePad(
		parkourFolder,
		"W3_BouncePad_03",
		O + Vector3.new(5, 48, 482),
		Vector3.new(6.5, 0.8, 6.5),
		88
	)

	addPlatform(
		parkourFolder,
		"W3_Plat_16_SummitRunway",
		O + Vector3.new(0, 58, 506),
		Vector3.new(14, 3, 20),
		basalt
	)
	addSpeedPad(
		parkourFolder,
		"W3_SpeedPad_04",
		O + Vector3.new(0, 58, 510),
		Vector3.new(8, 0.35, 10),
		1.6,
		2.2
	)

	local shortcut2 = addPlatform(
		parkourFolder,
		"W3_CosmicShortcut_02",
		O + Vector3.new(-21, 58, 484),
		Vector3.new(9, 2, 20),
		cosmicViolet,
		Enum.Material.Neon
	)
	addSign(
		shortcut2,
		"TITAN SHORTCUT ⚡",
		"Double Jump + Air Dash (+50 Coins)",
		Color3.fromRGB(220, 130, 255),
		Vector3.new(0, 5.5, 0)
	)
	coinRow(O + Vector3.new(-21, 61, 476), Vector3.new(0, 0, 5), 4, 50)
	placeKapustochka(O + Vector3.new(-21, 62.0, 492), true)
	placeKapustochka(O + Vector3.new(0, 49.5, 461), false)

	addCheckpoint(parkourFolder, 4, O + Vector3.new(0, 58, 534), Vector3.new(22, 3, 18))

	-- WORLD 3 TITAN BOSS GATE & LOOPING BOSS TRACK
	local gateDeck = O + Vector3.new(0, 58, 552)
	addPlatform(bossTrackFolder, "TitanGateDeck", gateDeck, Vector3.new(26, 3, 18), obsidian)
	createPart({
		Name = "TitanArch_L",
		Size = Vector3.new(3.5, 16, 4),
		CFrame = CFrame.new(gateDeck + Vector3.new(-10, 8, 0)),
		Color = obsidian,
		Parent = bossTrackFolder,
	})
	createPart({
		Name = "TitanArch_R",
		Size = Vector3.new(3.5, 16, 4),
		CFrame = CFrame.new(gateDeck + Vector3.new(10, 8, 0)),
		Color = obsidian,
		Parent = bossTrackFolder,
	})
	createPart({
		Name = "TitanArch_Top",
		Size = Vector3.new(23.5, 3.2, 4.5),
		CFrame = CFrame.new(gateDeck + Vector3.new(0, 17.6, 0)),
		Color = magmaTrim,
		Material = Enum.Material.Neon,
		Parent = bossTrackFolder,
	})

	local bossTrigger = createPart({
		Name = "BossTrigger",
		Size = Vector3.new(16, 14, 3.5),
		CFrame = CFrame.new(gateDeck + Vector3.new(0, 7, 0)),
		Color = magmaTrim,
		Material = Enum.Material.Neon,
		Transparency = 0.36,
		CanCollide = false,
		Parent = bossTrackFolder,
	})
	bossTrigger:SetAttribute("WorldId", WORLD3_ID)
	bossTrigger:SetAttribute("BossId", WORLD3_BOSS_ID)
	CollectionService:AddTag(bossTrigger, Registry.CollectionTags.BossTrigger)
	addSign(
		bossTrigger,
		"BOSS FIGHT: COSMIC LAVA TITAN",
		"3-phase showdown — dodge lava pillars & meteors!",
		Color3.fromRGB(255, 155, 55),
		Vector3.new(0, 11.5, 0)
	)

	-- Looping Boss Runway (252 studs long, arches every 36 studs)
	local trackOrigin = gateDeck + Vector3.new(0, 0, 9)
	local totalLen = 252
	createPart({
		Name = "TitanRunwayFloor",
		Size = Vector3.new(TRACK_WIDTH, 3, totalLen),
		CFrame = CFrame.new(trackOrigin + Vector3.new(0, -1.5, totalLen * 0.5)),
		Color = obsidian,
		Parent = bossTrackFolder,
	})
	local railX = TRACK_WIDTH * 0.5 + 0.7
	createPart({
		Name = "TitanLeftRail",
		Size = Vector3.new(1.4, 1.5, totalLen),
		CFrame = CFrame.new(trackOrigin + Vector3.new(-railX, 0.75, totalLen * 0.5)),
		Color = magmaTrim,
		Material = Enum.Material.Neon,
		Parent = bossTrackFolder,
	})
	createPart({
		Name = "TitanRightRail",
		Size = Vector3.new(1.4, 1.5, totalLen),
		CFrame = CFrame.new(trackOrigin + Vector3.new(railX, 0.75, totalLen * 0.5)),
		Color = magmaTrim,
		Material = Enum.Material.Neon,
		Parent = bossTrackFolder,
	})
	createPart({
		Name = "TitanCenterLine",
		Size = Vector3.new(1.2, 0.15, totalLen),
		CFrame = CFrame.new(trackOrigin + Vector3.new(0, 0.075, totalLen * 0.5)),
		Color = cosmicViolet,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = bossTrackFolder,
	})

	local halfW = TRACK_WIDTH * 0.5 + 1.4
	for zOff = 12, 228, 36 do
		createPart({
			Name = string.format("TitanLoopArch_%d_L", zOff),
			Size = Vector3.new(2.6, 17, 3.2),
			CFrame = CFrame.new(trackOrigin + Vector3.new(-halfW, 8.5, zOff)),
			Color = basalt,
			Parent = bossTrackFolder,
		})
		createPart({
			Name = string.format("TitanLoopArch_%d_R", zOff),
			Size = Vector3.new(2.6, 17, 3.2),
			CFrame = CFrame.new(trackOrigin + Vector3.new(halfW, 8.5, zOff)),
			Color = basalt,
			Parent = bossTrackFolder,
		})
		createPart({
			Name = string.format("TitanLoopArch_%d_Top", zOff),
			Size = Vector3.new(TRACK_WIDTH + 5.5, 2.0, 3.2),
			CFrame = CFrame.new(trackOrigin + Vector3.new(0, 17.5, zOff)),
			Color = cosmicViolet,
			Material = Enum.Material.Neon,
			Parent = bossTrackFolder,
		})
	end

	local loopStart = createPart({
		Name = "BossLoopStart",
		Size = Vector3.new(TRACK_WIDTH, 15, 4),
		CFrame = CFrame.new(trackOrigin + Vector3.new(0, 7.5, 12)),
		Color = cosmicViolet,
		Material = Enum.Material.Neon,
		Transparency = 0.88,
		CanCollide = false,
		Parent = bossTrackFolder,
	})
	loopStart:SetAttribute("WorldId", WORLD3_ID)
	loopStart:SetAttribute("BossId", WORLD3_BOSS_ID)
	loopStart:SetAttribute("TrackWidth", TRACK_WIDTH)
	CollectionService:AddTag(loopStart, Registry.CollectionTags.BossLoopStart)

	local loopEnd = createPart({
		Name = "BossLoopEnd",
		Size = Vector3.new(TRACK_WIDTH, 15, 4),
		CFrame = CFrame.new(trackOrigin + Vector3.new(0, 7.5, 228)),
		Color = magmaTrim,
		Material = Enum.Material.Neon,
		Transparency = 0.88,
		CanCollide = false,
		Parent = bossTrackFolder,
	})
	loopEnd:SetAttribute("WorldId", WORLD3_ID)
	loopEnd:SetAttribute("BossId", WORLD3_BOSS_ID)
	loopEnd:SetAttribute("TrackWidth", TRACK_WIDTH)
	CollectionService:AddTag(loopEnd, Registry.CollectionTags.BossLoopEnd)

	-- Boss track obstacles & SpeedPad
	createPart({
		Name = "MagmaHurdle_01",
		Size = Vector3.new(TRACK_WIDTH - 4, 2.8, 2.4),
		CFrame = CFrame.new(trackOrigin + Vector3.new(0, 1.4, 52)),
		Color = magmaTrim,
		Material = Enum.Material.Neon,
		Parent = bossTrackFolder,
	})
	createPart({
		Name = "ObsidianMonolith_L",
		Size = Vector3.new(6.5, 7.5, 4.5),
		CFrame = CFrame.new(trackOrigin + Vector3.new(-9, 3.75, 90)),
		Color = basalt,
		Parent = bossTrackFolder,
	})
	createPart({
		Name = "ObsidianMonolith_R",
		Size = Vector3.new(6.5, 7.5, 4.5),
		CFrame = CFrame.new(trackOrigin + Vector3.new(9, 3.75, 90)),
		Color = basalt,
		Parent = bossTrackFolder,
	})
	addSpeedPad(
		bossTrackFolder,
		"TitanBossSpeedPad",
		trackOrigin + Vector3.new(0, 0, 126),
		Vector3.new(10, 0.35, 12),
		1.45,
		2.2
	)
	createPart({
		Name = "ObsidianMonolith_C",
		Size = Vector3.new(8.5, 8, 5),
		CFrame = CFrame.new(trackOrigin + Vector3.new(0, 4, 162)),
		Color = basalt,
		Parent = bossTrackFolder,
	})
	createPart({
		Name = "MagmaHurdle_02",
		Size = Vector3.new(TRACK_WIDTH - 4, 2.8, 2.4),
		CFrame = CFrame.new(trackOrigin + Vector3.new(0, 1.4, 196)),
		Color = magmaTrim,
		Material = Enum.Material.Neon,
		Parent = bossTrackFolder,
	})

	local victoryPortal = createPart({
		Name = "VictoryLobbyPortal",
		Size = Vector3.new(13, 14, 3),
		CFrame = CFrame.new(trackOrigin + Vector3.new(0, 7, 246)),
		Color = Color3.fromRGB(255, 200, 65),
		Material = Enum.Material.Neon,
		Transparency = 0.32,
		CanCollide = false,
		Parent = bossTrackFolder,
	})
	victoryPortal:SetAttribute("TargetWorldId", "Lobby")
	CollectionService:AddTag(victoryPortal, Registry.CollectionTags.WorldPortal)
	addSign(
		victoryPortal,
		"CITADEL CONQUERED! -> LOBBY",
		"Return to Lobby for loot & Boss Rush!",
		Color3.fromRGB(255, 215, 80),
		Vector3.new(0, 10.5, 0)
	)

	-- Lava sea KillBricks across all elevation tiers
	addKillBrick(
		parkourFolder,
		"W3_LavaSea_1",
		O + Vector3.new(0, -14, 80),
		Vector3.new(160, 2, 210)
	)
	addKillBrick(
		parkourFolder,
		"W3_LavaSea_2",
		O + Vector3.new(0, 6, 260),
		Vector3.new(160, 2, 220)
	)
	addKillBrick(
		parkourFolder,
		"W3_LavaSea_3",
		O + Vector3.new(0, 22, 460),
		Vector3.new(160, 2, 220)
	)
	addKillBrick(
		bossTrackFolder,
		"W3_BossLavaSea",
		trackOrigin + Vector3.new(0, -18, totalLen * 0.5),
		Vector3.new(130, 2, totalLen + 60)
	)
end

local function upgradeLobbyForSprint4()
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby then
		return
	end

	local decorFolder = lobby:FindFirstChild("Decor") or lobby

	-- 1) World3Portal on the north-west side (-22, 0, -28), mirroring World2Portal (+22, 0, -28)
	if not lobby:FindFirstChild("World3Portal") then
		local w3Pos = Vector3.new(-22, 0, -28)
		createPart({
			Name = "World3Arch_LeftPillar",
			Size = Vector3.new(2.5, 12, 3),
			CFrame = CFrame.new(w3Pos + Vector3.new(-6.25, 6, 0)),
			Color = Color3.fromRGB(42, 24, 56),
			Parent = decorFolder,
		})
		createPart({
			Name = "World3Arch_RightPillar",
			Size = Vector3.new(2.5, 12, 3),
			CFrame = CFrame.new(w3Pos + Vector3.new(6.25, 6, 0)),
			Color = Color3.fromRGB(42, 24, 56),
			Parent = decorFolder,
		})
		createPart({
			Name = "World3Arch_TopBeam",
			Size = Vector3.new(15, 2.5, 3.5),
			CFrame = CFrame.new(w3Pos + Vector3.new(0, 13.25, 0)),
			Color = Color3.fromRGB(255, 105, 35),
			Material = Enum.Material.Neon,
			Parent = decorFolder,
		})

		local world3Portal = createPart({
			Name = "World3Portal",
			Size = Vector3.new(10, 12, 2.5),
			CFrame = CFrame.new(w3Pos + Vector3.new(0, 6, 0)),
			Color = Color3.fromRGB(255, 95, 35),
			Material = Enum.Material.Neon,
			Transparency = 0.35,
			CanCollide = false,
			Parent = lobby,
		})
		world3Portal:SetAttribute("TargetWorldId", WORLD3_ID)
		CollectionService:AddTag(world3Portal, Registry.CollectionTags.WorldPortal)

		local w3Prompt = Instance.new("ProximityPrompt")
		w3Prompt.Name = "EnterWorld3Prompt"
		w3Prompt.ActionText = "Enter"
		w3Prompt.ObjectText = "World 3: Cosmic Lava Citadel"
		w3Prompt.HoldDuration = 0
		w3Prompt.MaxActivationDistance = 14
		w3Prompt.RequiresLineOfSight = false
		w3Prompt.Parent = world3Portal

		addSign(
			world3Portal,
			"WORLD 3: LAVA CITADEL",
			"Unlocks by defeating World 2 Mecha Overlord!",
			Color3.fromRGB(255, 135, 50),
			Vector3.new(0, 10.8, 0)
		)
	end

	-- 2) DailyWheelStand in spacious South-West Lobby Plaza (-28, 0, 44)
	if not lobby:FindFirstChild("DailyWheelStand") then
		local wheelPos = Vector3.new(-28, 0, 44)
		local wheelCf = CFrame.new(wheelPos) * CFrame.Angles(0, math.rad(25), 0)

		-- Base plinth (tagged DailyWheelStand + ProximityPrompt)
		local wheelStand = createPart({
			Name = "DailyWheelStand",
			Size = Vector3.new(8, 2.2, 5),
			CFrame = wheelCf * CFrame.new(0, 1.1, 0),
			Color = Color3.fromRGB(52, 34, 78),
			Parent = lobby,
		})
		CollectionService:AddTag(wheelStand, TAG_DAILY_WHEEL)

		local wheelPrompt = Instance.new("ProximityPrompt")
		wheelPrompt.Name = "SpinDailyWheelPrompt"
		wheelPrompt.ActionText = "Spin Daily Wheel"
		wheelPrompt.ObjectText = "Daily Wheel & Quests"
		wheelPrompt.HoldDuration = 0
		wheelPrompt.MaxActivationDistance = 14
		wheelPrompt.RequiresLineOfSight = false
		wheelPrompt.Parent = wheelStand

		-- Decorative support columns & bright prize wheel disc
		createPart({
			Name = "DailyWheel_PostL",
			Size = Vector3.new(0.8, 6.2, 0.8),
			CFrame = wheelCf * CFrame.new(-3.2, 4.8, 0),
			Color = Color3.fromRGB(255, 200, 55),
			Parent = decorFolder,
		})
		createPart({
			Name = "DailyWheel_PostR",
			Size = Vector3.new(0.8, 6.2, 0.8),
			CFrame = wheelCf * CFrame.new(3.2, 4.8, 0),
			Color = Color3.fromRGB(255, 200, 55),
			Parent = decorFolder,
		})
		createPart({
			Name = "DailyWheel_Disc",
			Size = Vector3.new(0.7, 6.2, 6.2),
			CFrame = wheelCf * CFrame.new(0, 5.8, 0) * CFrame.Angles(0, math.rad(90), 0),
			Color = Color3.fromRGB(255, 175, 45),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			Parent = decorFolder,
		})
		createPart({
			Name = "DailyWheel_Hub",
			Size = Vector3.new(1.1, 1.6, 1.6),
			CFrame = wheelCf * CFrame.new(0, 5.8, 0) * CFrame.Angles(0, math.rad(90), 0),
			Color = Color3.fromRGB(255, 70, 195),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			Parent = decorFolder,
		})
		createPart({
			Name = "DailyWheel_Pointer",
			Size = Vector3.new(0.9, 1.4, 0.9),
			CFrame = wheelCf * CFrame.new(0, 9.3, -0.3),
			Color = Color3.fromRGB(255, 65, 65),
			Material = Enum.Material.Neon,
			Parent = decorFolder,
		})

		addSign(
			wheelStand,
			"DAILY WHEEL & QUESTS",
			"Free daily spin & bonus coins!",
			Color3.fromRGB(255, 210, 65),
			Vector3.new(0, 10.2, 0)
		)
	end

	-- 3) LeaderboardBoard in spacious South-East Lobby Plaza (28, 0, 44)
	if not lobby:FindFirstChild("LeaderboardBoard") then
		local lbPos = Vector3.new(28, 0, 44)
		local lbCf = CFrame.new(lbPos) * CFrame.Angles(0, math.rad(-25), 0)

		createPart({
			Name = "Leaderboard_Pedestal",
			Size = Vector3.new(13, 1.6, 3.5),
			CFrame = lbCf * CFrame.new(0, 0.8, 0),
			Color = Color3.fromRGB(46, 54, 72),
			Parent = decorFolder,
		})

		local board = createPart({
			Name = "LeaderboardBoard",
			Size = Vector3.new(12, 9.5, 1.2),
			CFrame = lbCf * CFrame.new(0, 6.4, 0),
			Color = Color3.fromRGB(22, 26, 40),
			Parent = lobby,
		})
		CollectionService:AddTag(board, TAG_LEADERBOARD)

		createPart({
			Name = "Leaderboard_TopTrim",
			Size = Vector3.new(12.6, 0.7, 1.5),
			CFrame = lbCf * CFrame.new(0, 11.4, 0),
			Color = Color3.fromRGB(0, 230, 255),
			Material = Enum.Material.Neon,
			Parent = decorFolder,
		})

		local lbPrompt = Instance.new("ProximityPrompt")
		lbPrompt.Name = "OpenLeaderboardPrompt"
		lbPrompt.ActionText = "View Top 10"
		lbPrompt.ObjectText = "Speedrun & Boss Rush Records"
		lbPrompt.HoldDuration = 0
		lbPrompt.MaxActivationDistance = 14
		lbPrompt.RequiresLineOfSight = false
		lbPrompt.Parent = board

		local surfaceGui = Instance.new("SurfaceGui")
		surfaceGui.Name = "LeaderboardSurfaceGui"
		surfaceGui.Face = Enum.NormalId.Front
		surfaceGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		surfaceGui.PixelsPerStud = 40
		surfaceGui.Parent = board

		local bg = Instance.new("Frame")
		bg.Name = "Container"
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(16, 20, 34)
		bg.BorderSizePixel = 0
		bg.Parent = surfaceGui

		local header = Instance.new("TextLabel")
		header.Name = "Header"
		header.Size = UDim2.fromScale(1, 0.16)
		header.BackgroundColor3 = Color3.fromRGB(26, 36, 62)
		header.BorderSizePixel = 0
		header.Font = Enum.Font.FredokaOne
		header.Text = "TOP 10 LEADERBOARD"
		header.TextColor3 = Color3.fromRGB(0, 235, 255)
		header.TextScaled = true
		header.Parent = bg

		local listFrame = Instance.new("Frame")
		listFrame.Name = "Rows"
		listFrame.Size = UDim2.fromScale(0.94, 0.80)
		listFrame.Position = UDim2.fromScale(0.03, 0.18)
		listFrame.BackgroundTransparency = 1
		listFrame.Parent = bg

		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, 4)
		layout.Parent = listFrame

		for rank = 1, 10 do
			local row = Instance.new("TextLabel")
			row.Name = string.format("Row_%d", rank)
			row.LayoutOrder = rank
			row.Size = UDim2.fromScale(1, 0.088)
			row.BackgroundColor3 = if rank % 2 == 0
				then Color3.fromRGB(24, 30, 48)
				else Color3.fromRGB(30, 38, 58)
			row.BorderSizePixel = 0
			row.Font = Enum.Font.GothamBold
			row.TextXAlignment = Enum.TextXAlignment.Left
			row.Text = string.format("  #%d  —  Waiting for records...", rank)
			row.TextColor3 = if rank == 1
				then Color3.fromRGB(255, 215, 65)
				else Color3.fromRGB(225, 235, 250)
			row.TextScaled = true
			row.Parent = listFrame
		end
	end
end

local World3Builder: Types.ModuleLifecycle = {
	Order = 25,
}

function World3Builder.Init()
	if initialized or workspace:FindFirstChild("World") then
		return
	end
	initialized = true
	buildWorld3()
	upgradeLobbyForSprint4()
end

return table.freeze(World3Builder)
