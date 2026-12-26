--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

local WORLD_ID = "World1"
local BOSS_ID = "World1Dragon"
local WORLD_ORIGIN = Vector3.new(0, 24, 260)

-- Physics-calibrated platform layout for BaseWalkSpeed = 18, BaseJumpHeight = 7.2:
-- Max flat base jump reach is ~9.7 studs, max vertical climb ~7.2 studs.
-- Main path uses 5.5–7.5 stud edge-to-edge gaps and <= 4 stud climbs.
-- SpeedPad gaps use 10–11 stud gaps (1.5x speed = ~14.5 stud reach).
-- BouncePad leaps climb +12–13 studs (BounceVelocity 85–90 = ~18–20 stud apex).
-- Shoe Shortcut paths use 10.5–12 stud gaps / +7.5 stud ledges for upgraded shoes.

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
	gui.Size = UDim2.fromScale(10, 2.8)
	gui.StudsOffset = studsOffset
	gui.AlwaysOnTop = false
	gui.MaxDistance = 90
	gui.Parent = parent

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(22, 26, 36)
	frame.BackgroundTransparency = 0.14
	frame.BorderSizePixel = 0
	frame.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 9)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = accentColor
	stroke.Thickness = 2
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
	subLabel.TextColor3 = Color3.fromRGB(235, 240, 250)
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

local function addCheckpoint(
	parent: Instance,
	index: number,
	topCenter: Vector3,
	deckSize: Vector3
): Part
	-- Support deck
	addPlatform(
		parent,
		string.format("CheckpointDeck_%d", index),
		topCenter,
		deckSize,
		Color3.fromRGB(224, 232, 242),
		Enum.Material.SmoothPlastic
	)

	-- Glowing checkpoint plate on top
	local pad = createPart({
		Name = string.format("Checkpoint_%d", index),
		Size = Vector3.new(8, 0.5, 8),
		CFrame = CFrame.new(topCenter + Vector3.new(0, 0.25, 0)),
		Color = Color3.fromRGB(70, 235, 130),
		Material = Enum.Material.Neon,
		CanCollide = true,
		Parent = parent,
	})
	pad:SetAttribute("WorldId", WORLD_ID)
	pad:SetAttribute("CheckpointIndex", index)
	CollectionService:AddTag(pad, Registry.CollectionTags.Checkpoint)

	addSign(
		pad,
		string.format("CHECKPOINT %d", index),
		"Saved respawn point",
		Color3.fromRGB(85, 255, 145),
		Vector3.new(0, 5.5, 0)
	)

	return pad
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
		Color = Color3.fromRGB(0, 225, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = parent,
	})
	pad:SetAttribute("Multiplier", multiplier)
	pad:SetAttribute("Duration", duration)
	CollectionService:AddTag(pad, Registry.CollectionTags.SpeedPad)

	addSign(
		pad,
		"SPEED PAD >>",
		string.format("%.1fx Speed Boost!", multiplier),
		Color3.fromRGB(0, 235, 255),
		Vector3.new(0, 4, 0)
	)
	return pad
end

local function addBouncePad(
	parent: Instance,
	name: string,
	topCenter: Vector3,
	radiusSize: Vector3,
	bounceVelocity: number
): Part
	local pad = createPart({
		Name = name,
		Size = radiusSize,
		CFrame = CFrame.new(topCenter + Vector3.new(0, radiusSize.Y * 0.5, 0)),
		Color = Color3.fromRGB(255, 95, 210),
		Material = Enum.Material.Neon,
		CanCollide = true,
		Parent = parent,
	})
	pad:SetAttribute("BounceVelocity", bounceVelocity)
	CollectionService:AddTag(pad, Registry.CollectionTags.BouncePad)

	addSign(
		pad,
		"BOUNCE PAD ^",
		"Launch to the upper deck!",
		Color3.fromRGB(255, 115, 225),
		Vector3.new(0, 4.5, 0)
	)
	return pad
end

local function addCoin(parent: Instance, coinIndex: number, worldPos: Vector3, value: number): Part
	local nodeId = string.format("W1_Coin_%02d", coinIndex)
	local coin = createPart({
		Name = nodeId,
		Size = Vector3.new(0.6, 2.4, 2.4),
		CFrame = CFrame.new(worldPos) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(255, 210, 45),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Shape = Enum.PartType.Cylinder,
		Parent = parent,
	})
	coin:SetAttribute("WorldId", WORLD_ID)
	coin:SetAttribute("NodeId", nodeId)
	coin:SetAttribute("Value", value)
	CollectionService:AddTag(coin, Registry.CollectionTags.Coin)
	return coin
end

local function addItemBox(parent: Instance, boxIndex: number, worldPos: Vector3): Part
	local boxId = string.format("W1_Box_%02d", boxIndex)
	local box = createPart({
		Name = boxId,
		Size = Vector3.new(2.8, 2.8, 2.8),
		CFrame = CFrame.new(worldPos) * CFrame.Angles(0, math.rad(45), 0),
		Color = Color3.fromRGB(255, 145, 25),
		Material = Enum.Material.Neon,
		Transparency = 0.1,
		CanCollide = false,
		Parent = parent,
	})
	box:SetAttribute("WorldId", WORLD_ID)
	box:SetAttribute("BoxId", boxId)
	CollectionService:AddTag(box, Registry.CollectionTags.ItemBox)

	addSign(
		box,
		"? ITEM BOX ?",
		"Turbo / Banana / Gadgets",
		Color3.fromRGB(255, 190, 50),
		Vector3.new(0, 3.2, 0)
	)
	return box
end

local function addKapustochka(
	parent: Instance,
	index: number,
	worldPos: Vector3,
	isGolden: boolean
): Part
	local nodeId = string.format("W1_Kapustochka_%02d", index)
	local coreColor = if isGolden then Color3.fromRGB(255, 215, 55) else Color3.fromRGB(85, 235, 95)
	local leafColor = if isGolden then Color3.fromRGB(255, 180, 30) else Color3.fromRGB(45, 185, 65)

	local cabbage = createPart({
		Name = nodeId,
		Size = if isGolden then Vector3.new(2.4, 2.2, 2.4) else Vector3.new(1.9, 1.75, 1.9),
		CFrame = CFrame.new(worldPos),
		Color = coreColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Shape = Enum.PartType.Ball,
		Parent = parent,
	})
	cabbage.CastShadow = false
	cabbage:SetAttribute("WorldId", WORLD_ID)
	cabbage:SetAttribute("NodeId", nodeId)
	cabbage:SetAttribute("IsGolden", isGolden)
	cabbage:SetAttribute("Value", if isGolden then 3 else 1)
	CollectionService:AddTag(cabbage, "Kapustochka")

	-- Crisp decorative outer leaf ring so it reads unmistakably as a stylized cabbage
	local leafRing = createPart({
		Name = nodeId .. "_LeafRing",
		Size = if isGolden then Vector3.new(0.45, 3.1, 3.1) else Vector3.new(0.35, 2.5, 2.5),
		CFrame = CFrame.new(worldPos + Vector3.new(0, -0.25, 0))
			* CFrame.Angles(0, 0, math.rad(90)),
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

local function addKillBrick(parent: Instance, name: string, center: Vector3, size: Vector3): Part
	local killPart = createPart({
		Name = name,
		Size = size,
		CFrame = CFrame.new(center),
		Color = Color3.fromRGB(235, 65, 35),
		Material = Enum.Material.Neon,
		Transparency = 0.55,
		CanCollide = false,
		Parent = parent,
	})
	killPart.CastShadow = false
	killPart:SetAttribute("WorldId", WORLD_ID)
	CollectionService:AddTag(killPart, Registry.CollectionTags.KillBrick)
	return killPart
end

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

local function buildWorld1Parkour()
	local worldsFolder = getOrCreateWorldsFolder()
	if worldsFolder:FindFirstChild(WORLD_ID) then
		return
	end

	local worldFolder = Instance.new("Folder")
	worldFolder.Name = WORLD_ID
	worldFolder.Parent = worldsFolder

	local parkourFolder = Instance.new("Folder")
	parkourFolder.Name = "Parkour"
	parkourFolder.Parent = worldFolder

	local coinsFolder = Instance.new("Folder")
	coinsFolder.Name = "Coins"
	coinsFolder.Parent = parkourFolder

	local boxesFolder = Instance.new("Folder")
	boxesFolder.Name = "ItemBoxes"
	boxesFolder.Parent = parkourFolder

	local shortcutsFolder = Instance.new("Folder")
	shortcutsFolder.Name = "ShoeShortcuts"
	shortcutsFolder.Parent = parkourFolder

	local kapustochkaFolder = Instance.new("Folder")
	kapustochkaFolder.Name = "Kapustochkas"
	kapustochkaFolder.Parent = parkourFolder

	local hazardsFolder = Instance.new("Folder")
	hazardsFolder.Name = "KillBricks"
	hazardsFolder.Parent = parkourFolder

	local bossTrackFolder = Instance.new("Folder")
	bossTrackFolder.Name = "BossTrack"
	bossTrackFolder.Parent = worldFolder

	local coinCounter = 0
	local function spawnCoinRow(startPos: Vector3, step: Vector3, count: number, value: number)
		for i = 0, count - 1 do
			coinCounter += 1
			addCoin(coinsFolder, coinCounter, startPos + step * i, value)
		end
	end

	local boxCounter = 0
	local function spawnBox(pos: Vector3)
		boxCounter += 1
		addItemBox(boxesFolder, boxCounter, pos)
	end

	local kapCounter = 0
	local function spawnKapustochka(pos: Vector3, isGolden: boolean)
		kapCounter += 1
		addKapustochka(kapustochkaFolder, kapCounter, pos, isGolden)
	end

	local O = WORLD_ORIGIN

	-- =========================================================================
	-- START DECK & LOBBY RETURN PORTAL (Z = 0 relative to O)
	-- =========================================================================
	local spawnDeck = addPlatform(
		worldFolder,
		"Spawn",
		O,
		Vector3.new(22, 3, 20),
		Color3.fromRGB(95, 195, 105),
		Enum.Material.SmoothPlastic
	)
	spawnDeck:SetAttribute("WorldId", WORLD_ID)
	addSign(
		spawnDeck,
		"WORLD 1: DRAGON PEAK",
		"Run, grab Item Boxes & challenge the Dragon Boss!",
		Color3.fromRGB(115, 255, 140),
		Vector3.new(0, 8, -4)
	)

	-- Return portal back to Lobby on the left side of the start deck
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

	-- =========================================================================
	-- SECTION 1: WARM-UP STEPS & SPEEDPAD RUNWAY (Platforms 1–5 -> Checkpoint 1)
	-- =========================================================================
	-- Platform 1: Z=16..26 (gap 6 from Spawn Z=10)
	addPlatform(
		parkourFolder,
		"Platform_01",
		O + Vector3.new(0, 1, 21),
		Vector3.new(12, 2.5, 10),
		Color3.fromRGB(245, 185, 70)
	)
	spawnCoinRow(O + Vector3.new(0, 4, 18), Vector3.new(0, 0, 3), 3, 10)

	-- Platform 2: Z=32.5..42.5 (gap 6.5)
	addPlatform(
		parkourFolder,
		"Platform_02",
		O + Vector3.new(-4, 2.5, 37.5),
		Vector3.new(11, 2.5, 10),
		Color3.fromRGB(245, 145, 65)
	)
	spawnBox(O + Vector3.new(-4, 5.5, 37.5))

	-- Platform 3: Z=49..59 (gap 6.5)
	addPlatform(
		parkourFolder,
		"Platform_03",
		O + Vector3.new(3, 4, 54),
		Vector3.new(11, 2.5, 10),
		Color3.fromRGB(245, 185, 70)
	)
	spawnCoinRow(O + Vector3.new(3, 7, 51), Vector3.new(0, 0, 3), 3, 10)

	-- Platform 4: SpeedPad runway Z=65..91 (gap 6)
	addPlatform(
		parkourFolder,
		"Platform_04_SpeedRunway",
		O + Vector3.new(0, 4, 78),
		Vector3.new(12, 2.5, 26),
		Color3.fromRGB(70, 95, 130)
	)
	addSpeedPad(
		parkourFolder,
		"SpeedPad_01",
		O + Vector3.new(0, 4, 83),
		Vector3.new(8, 0.4, 12),
		1.55,
		2.5
	)
	spawnCoinRow(O + Vector3.new(0, 7, 74), Vector3.new(0, 0, 4), 4, 10)

	-- Platform 5: Speed-boosted landing deck Z=99.5..113.5 (8.5-stud gap, extra thrilling at 1.55x speed)
	addPlatform(
		parkourFolder,
		"Platform_05_SpeedLanding",
		O + Vector3.new(0, 3.5, 106.5),
		Vector3.new(16, 2.5, 14),
		Color3.fromRGB(95, 195, 105)
	)
	spawnKapustochka(O + Vector3.new(0, 6.8, 106.5), false)

	-- Checkpoint 1: Z=121..137 (gap 7.5)
	addCheckpoint(parkourFolder, 1, O + Vector3.new(0, 4, 129), Vector3.new(18, 3, 16))

	-- =========================================================================
	-- SECTION 2: BOUNCE RIDGE & SHOE SHORTCUT #1 (Platforms 6–9 -> Checkpoint 2)
	-- =========================================================================
	-- Platform 6: Bounce pad launch deck Z=143..157 (gap 6)
	addPlatform(
		parkourFolder,
		"Platform_06_BounceLaunch",
		O + Vector3.new(0, 4, 150),
		Vector3.new(14, 2.5, 14),
		Color3.fromRGB(90, 82, 130)
	)
	addBouncePad(
		parkourFolder,
		"BouncePad_01",
		O + Vector3.new(0, 4, 152),
		Vector3.new(7, 0.8, 7),
		85
	)

	-- Platform 7: Upper Cliff Deck after BouncePad (+12Y climb, Z=163..181)
	addPlatform(
		parkourFolder,
		"Platform_07_UpperDeck",
		O + Vector3.new(0, 16, 172),
		Vector3.new(18, 3, 18),
		Color3.fromRGB(110, 175, 240)
	)
	spawnBox(O + Vector3.new(-4, 19, 172))
	spawnBox(O + Vector3.new(4, 19, 172))

	-- Platform 8: Main path island left Z=187.5..199.5 (gap 6.5)
	addPlatform(
		parkourFolder,
		"Platform_08",
		O + Vector3.new(-5, 17, 193.5),
		Vector3.new(11, 2.5, 12),
		Color3.fromRGB(245, 165, 70)
	)
	spawnCoinRow(O + Vector3.new(-5, 20, 190), Vector3.new(0, 0, 3.5), 3, 10)

	-- Platform 9: Main path island right Z=206..218 (gap 6.5)
	addPlatform(
		parkourFolder,
		"Platform_09",
		O + Vector3.new(4, 18, 212),
		Vector3.new(11, 2.5, 12),
		Color3.fromRGB(245, 130, 75)
	)
	spawnCoinRow(O + Vector3.new(4, 21, 208.5), Vector3.new(0, 0, 3.5), 3, 10)

	-- Shoe Shortcut #1 (High-speed / JumpHeight / DoubleJump express route on +X side)
	local shortcut1Start = addPlatform(
		shortcutsFolder,
		"ShoeShortcut_01_A",
		O + Vector3.new(20, 22, 188),
		Vector3.new(8, 2, 10),
		Color3.fromRGB(50, 230, 220)
	)
	addSign(
		shortcut1Start,
		"SHOE SHORTCUT ⚡",
		"Upgraded shoes straight to CP 2 (+20 Coins)",
		Color3.fromRGB(70, 245, 235),
		Vector3.new(0, 5.5, 0)
	)
	addPlatform(
		shortcutsFolder,
		"ShoeShortcut_01_B",
		O + Vector3.new(20, 22, 209),
		Vector3.new(8, 2, 10),
		Color3.fromRGB(50, 230, 220)
	)
	spawnCoinRow(O + Vector3.new(20, 25, 185), Vector3.new(0, 0, 3), 3, 20)
	spawnCoinRow(O + Vector3.new(20, 25, 206), Vector3.new(0, 0, 3), 3, 20)
	spawnKapustochka(O + Vector3.new(20, 25.8, 209), true)
	spawnKapustochka(O + Vector3.new(-5, 20.5, 193.5), false)

	-- Checkpoint 2: Z=224.5..240.5 (gap 6.5)
	addCheckpoint(parkourFolder, 2, O + Vector3.new(0, 18, 232.5), Vector3.new(20, 3, 16))

	-- =========================================================================
	-- SECTION 3: PvP GAUNTLET BRIDGE & SPEED/BOUNCE COMBO (Platforms 10–13 -> CP 3)
	-- =========================================================================
	-- Platform 10: Dual-lane PvP Gauntlet Bridge Z=247..283 (gap 6.5)
	addPlatform(
		parkourFolder,
		"Platform_10_PvpBridgeLeft",
		O + Vector3.new(-7, 18, 265),
		Vector3.new(6, 2.5, 36),
		Color3.fromRGB(235, 110, 90)
	)
	addPlatform(
		parkourFolder,
		"Platform_10_PvpBridgeRight",
		O + Vector3.new(7, 18, 265),
		Vector3.new(6, 2.5, 36),
		Color3.fromRGB(235, 110, 90)
	)
	-- Mid crossover slab connecting both PvP lanes
	addPlatform(
		parkourFolder,
		"Platform_10_CrossOver",
		O + Vector3.new(0, 18, 265),
		Vector3.new(10, 2.5, 8),
		Color3.fromRGB(250, 205, 75)
	)
	spawnBox(O + Vector3.new(0, 21, 265))
	addSpeedPad(
		parkourFolder,
		"SpeedPad_02",
		O + Vector3.new(-7, 18, 275),
		Vector3.new(5, 0.4, 10),
		1.6,
		2.5
	)
	addSpeedPad(
		parkourFolder,
		"SpeedPad_03",
		O + Vector3.new(7, 18, 275),
		Vector3.new(5, 0.4, 10),
		1.6,
		2.5
	)

	-- Platform 11: Wide landing after bridge Z=291.5..305.5 (8.5-stud speed gap)
	addPlatform(
		parkourFolder,
		"Platform_11",
		O + Vector3.new(0, 18, 298.5),
		Vector3.new(18, 2.5, 14),
		Color3.fromRGB(115, 205, 120)
	)
	spawnCoinRow(O + Vector3.new(-4, 21, 298.5), Vector3.new(4, 0, 0), 3, 10)

	-- Platform 12: Stepping stone to BouncePad #2 Z=312.5..324.5 (gap 6.5)
	addPlatform(
		parkourFolder,
		"Platform_12_BounceLaunch2",
		O + Vector3.new(0, 19, 318.5),
		Vector3.new(12, 2.5, 12),
		Color3.fromRGB(95, 85, 140)
	)
	addBouncePad(
		parkourFolder,
		"BouncePad_02",
		O + Vector3.new(0, 19, 320),
		Vector3.new(7, 0.8, 7),
		90
	)

	-- Platform 13: Dragon Ridge Landing (+13Y climb, Z=331..347)
	addPlatform(
		parkourFolder,
		"Platform_13_DragonRidge",
		O + Vector3.new(0, 32, 339),
		Vector3.new(16, 3, 16),
		Color3.fromRGB(165, 110, 225)
	)
	spawnBox(O + Vector3.new(0, 35, 339))
	spawnKapustochka(O + Vector3.new(5.5, 35.5, 339), false)

	-- Checkpoint 3: Z=353.5..369.5 (gap 6.5)
	addCheckpoint(parkourFolder, 3, O + Vector3.new(0, 32, 361.5), Vector3.new(18, 3, 16))

	-- =========================================================================
	-- SECTION 4: DRAGON PEAK ASCENT & BOSS GATE (Platforms 14–16 -> CP 4 -> BossTrigger)
	-- =========================================================================
	-- Platform 14: Z=376..386 (gap 6.5, +2Y)
	addPlatform(
		parkourFolder,
		"Platform_14",
		O + Vector3.new(-4, 34, 381),
		Vector3.new(10, 2.5, 10),
		Color3.fromRGB(245, 155, 65)
	)
	spawnCoinRow(O + Vector3.new(-4, 37, 378), Vector3.new(0, 0, 3), 3, 10)

	-- Platform 15: Z=392.5..402.5 (gap 6.5, +2.5Y)
	addPlatform(
		parkourFolder,
		"Platform_15",
		O + Vector3.new(4, 36.5, 397.5),
		Vector3.new(10, 2.5, 10),
		Color3.fromRGB(240, 115, 65)
	)
	spawnBox(O + Vector3.new(4, 39.5, 397.5))

	-- Platform 16: Final SpeedPad ascent runway Z=409..429 (gap 6.5, +2.5Y)
	addPlatform(
		parkourFolder,
		"Platform_16_SummitRunway",
		O + Vector3.new(0, 39, 419),
		Vector3.new(12, 2.5, 20),
		Color3.fromRGB(80, 95, 130)
	)
	addSpeedPad(
		parkourFolder,
		"SpeedPad_04",
		O + Vector3.new(0, 39, 422),
		Vector3.new(8, 0.4, 10),
		1.5,
		2.0
	)

	-- Shoe Shortcut #2 on -X side (high jump straight to Summit)
	local shortcut2 = addPlatform(
		shortcutsFolder,
		"ShoeShortcut_02_Express",
		O + Vector3.new(-19, 39, 394),
		Vector3.new(9, 2, 16),
		Color3.fromRGB(50, 230, 220)
	)
	addSign(
		shortcut2,
		"SHOE SHORTCUT ⚡",
		"Double Jump / Super Shoes (+25 Coins)",
		Color3.fromRGB(70, 245, 235),
		Vector3.new(0, 5.5, 0)
	)
	spawnCoinRow(O + Vector3.new(-19, 42, 389), Vector3.new(0, 0, 4), 3, 25)
	spawnKapustochka(O + Vector3.new(-19, 42.8, 399), true)
	spawnKapustochka(O + Vector3.new(0, 42.4, 444), false)

	-- Checkpoint 4 (Summit Terrace): Z=437.5..457.5 (8.5-stud speed gap from Platform 16)
	addCheckpoint(parkourFolder, 4, O + Vector3.new(0, 39, 447.5), Vector3.new(22, 3, 20))

	-- =========================================================================
	-- BOSS TRIGGER GATE AT THE END OF PARKOUR COURSE (Z = 467.5 relative to O)
	-- =========================================================================
	local bossDeckCenter = O + Vector3.new(0, 39, 467.5)
	addPlatform(
		bossTrackFolder,
		"BossGateDeck",
		bossDeckCenter,
		Vector3.new(22, 3, 20),
		Color3.fromRGB(68, 42, 56)
	)

	-- Dramatic archway pillars for the Dragon Boss entrance
	createPart({
		Name = "BossArch_Left",
		Size = Vector3.new(3, 14, 3.5),
		CFrame = CFrame.new(bossDeckCenter + Vector3.new(-9, 7, 0)),
		Color = Color3.fromRGB(48, 32, 42),
		Material = Enum.Material.SmoothPlastic,
		Parent = bossTrackFolder,
	})
	createPart({
		Name = "BossArch_Right",
		Size = Vector3.new(3, 14, 3.5),
		CFrame = CFrame.new(bossDeckCenter + Vector3.new(9, 7, 0)),
		Color = Color3.fromRGB(48, 32, 42),
		Material = Enum.Material.SmoothPlastic,
		Parent = bossTrackFolder,
	})
	createPart({
		Name = "BossArch_Top",
		Size = Vector3.new(21, 3, 4),
		CFrame = CFrame.new(bossDeckCenter + Vector3.new(0, 15.5, 0)),
		Color = Color3.fromRGB(255, 85, 45),
		Material = Enum.Material.Neon,
		Parent = bossTrackFolder,
	})

	-- Tagged BossTrigger volume (WorldId = "World1", BossId = "World1Dragon")
	local bossTrigger = createPart({
		Name = "BossTrigger",
		Size = Vector3.new(15, 13, 3.5),
		CFrame = CFrame.new(bossDeckCenter + Vector3.new(0, 6.5, 0)),
		Color = Color3.fromRGB(255, 70, 40),
		Material = Enum.Material.Neon,
		Transparency = 0.4,
		CanCollide = false,
		Parent = bossTrackFolder,
	})
	bossTrigger:SetAttribute("WorldId", WORLD_ID)
	bossTrigger:SetAttribute("BossId", BOSS_ID)
	CollectionService:AddTag(bossTrigger, Registry.CollectionTags.BossTrigger)

	addSign(
		bossTrigger,
		"BOSS FIGHT: DRAGON BOSS",
		"Enter the gate to start the Running Boss Fight!",
		Color3.fromRGB(255, 110, 60),
		Vector3.new(0, 10, 0)
	)

	-- Anchor attribute for S2-03 World1BossTrackBuilder to continue seamlessly along +Z
	worldFolder:SetAttribute("BossTrackOrigin", bossDeckCenter + Vector3.new(0, 0, 10))

	-- =========================================================================
	-- KILLBRICK CHASMS (catch falls quickly across every elevation tier)
	-- =========================================================================
	-- Section 1–2 lower chasm (covers Z = -20 .. 165)
	addKillBrick(
		hazardsFolder,
		"KillBrick_Section1",
		O + Vector3.new(0, -14, 72),
		Vector3.new(140, 2, 200)
	)
	-- Section 2–3 mid-elevation chasm (covers Z = 165 .. 335)
	addKillBrick(
		hazardsFolder,
		"KillBrick_Section2",
		O + Vector3.new(0, 1, 250),
		Vector3.new(140, 2, 180)
	)
	-- Section 4 summit chasm (covers Z = 335 .. 500)
	addKillBrick(
		hazardsFolder,
		"KillBrick_Section3",
		O + Vector3.new(0, 14, 418),
		Vector3.new(140, 2, 175)
	)
end

local World1ParkourBuilder: Types.ModuleLifecycle = {
	Order = 21,
}

function World1ParkourBuilder.Init()
	if initialized or workspace:FindFirstChild("World") then
		return
	end
	initialized = true
	buildWorld1Parkour()
end

return table.freeze(World1ParkourBuilder)
