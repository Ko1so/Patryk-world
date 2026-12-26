--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

local WORLD4_ID = "World4"
local WORLD4_BOSS_ID = "World4PatrikMirror"
local WORLD4_ORIGIN = Vector3.new(-420, 40, 1400)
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
	gui.Size = UDim2.fromScale(12, 3.2)
	gui.StudsOffset = studsOffset
	gui.AlwaysOnTop = false
	gui.MaxDistance = 100
	gui.Parent = parent

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(16, 12, 30)
	frame.BackgroundTransparency = 0.1
	frame.BorderSizePixel = 0
	frame.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 9)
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
	subLabel.TextColor3 = Color3.fromRGB(240, 248, 255)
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

local function addGiantCabbagePlatform(
	parent: Instance,
	name: string,
	topCenter: Vector3,
	diameter: number
): Part
	-- Flat circular cabbage-leaf landing pad with bright emerald rim
	local pad = createPart({
		Name = name,
		Size = Vector3.new(2.8, diameter, diameter),
		CFrame = CFrame.new(topCenter + Vector3.new(0, -1.4, 0))
			* CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(52, 185, 78),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		Parent = parent,
	})
	createPart({
		Name = name .. "_NeonTrim",
		Size = Vector3.new(0.4, diameter + 0.8, diameter + 0.8),
		CFrame = CFrame.new(topCenter + Vector3.new(0, -0.1, 0))
			* CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(105, 255, 125),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Shape = Enum.PartType.Cylinder,
		Parent = pad,
	})
	return pad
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
		Color3.fromRGB(28, 22, 52)
	)
	local pad = createPart({
		Name = string.format("Checkpoint_%d", index),
		Size = Vector3.new(8.5, 0.5, 8.5),
		CFrame = CFrame.new(topCenter + Vector3.new(0, 0.25, 0)),
		Color = Color3.fromRGB(105, 255, 130),
		Material = Enum.Material.Neon,
		Parent = parent,
	})
	pad:SetAttribute("WorldId", WORLD4_ID)
	pad:SetAttribute("CheckpointIndex", index)
	CollectionService:AddTag(pad, Registry.CollectionTags.Checkpoint)
	addSign(
		pad,
		string.format("BASS CP %d", index),
		"Saved respawn point",
		Color3.fromRGB(115, 255, 145),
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
		Color = Color3.fromRGB(0, 240, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = parent,
	})
	pad:SetAttribute("Multiplier", multiplier)
	pad:SetAttribute("Duration", duration)
	CollectionService:AddTag(pad, Registry.CollectionTags.SpeedPad)
	return pad
end

local function addSubwooferBouncePad(
	parent: Instance,
	name: string,
	topCenter: Vector3,
	diameter: number,
	bounceVelocity: number
): Part
	-- Outer dark speaker housing + glowing magenta subwoofer cone
	createPart({
		Name = name .. "_Housing",
		Size = Vector3.new(diameter + 1.4, 1.1, diameter + 1.4),
		CFrame = CFrame.new(topCenter + Vector3.new(0, 0.55, 0)),
		Color = Color3.fromRGB(24, 24, 34),
		CanCollide = false,
		Parent = parent,
	})

	local cone = createPart({
		Name = name,
		Size = Vector3.new(1.0, diameter, diameter),
		CFrame = CFrame.new(topCenter + Vector3.new(0, 1.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 55, 210),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		Parent = parent,
	})
	cone:SetAttribute("BounceVelocity", bounceVelocity)
	CollectionService:AddTag(cone, Registry.CollectionTags.BouncePad)
	addSign(
		cone,
		"BASS BOUNCE ^",
		"Subwoofer launch!",
		Color3.fromRGB(255, 95, 225),
		Vector3.new(0, 4.8, 0)
	)
	return cone
end

local function addCoin(parent: Instance, index: number, pos: Vector3, value: number): Part
	local nodeId = string.format("W4_Coin_%02d", index)
	local coin = createPart({
		Name = nodeId,
		Size = Vector3.new(0.6, 2.5, 2.5),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(255, 220, 55),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Shape = Enum.PartType.Cylinder,
		Parent = parent,
	})
	coin:SetAttribute("WorldId", WORLD4_ID)
	coin:SetAttribute("NodeId", nodeId)
	coin:SetAttribute("Value", value)
	CollectionService:AddTag(coin, Registry.CollectionTags.Coin)
	return coin
end

local function addItemBox(parent: Instance, index: number, pos: Vector3): Part
	local boxId = string.format("W4_Box_%02d", index)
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
	box:SetAttribute("WorldId", WORLD4_ID)
	box:SetAttribute("BoxId", boxId)
	CollectionService:AddTag(box, Registry.CollectionTags.ItemBox)
	return box
end

local function addKapustochka(
	parent: Instance,
	index: number,
	pos: Vector3,
	isGolden: boolean
): Part
	local nodeId = string.format("W4_Kapustochka_%02d", index)
	local coreColor = if isGolden
		then Color3.fromRGB(255, 220, 55)
		else Color3.fromRGB(100, 255, 120)
	local leafColor = if isGolden then Color3.fromRGB(255, 175, 25) else Color3.fromRGB(45, 200, 80)

	local cabbage = createPart({
		Name = nodeId,
		Size = if isGolden then Vector3.new(2.6, 2.4, 2.6) else Vector3.new(2.1, 1.9, 2.1),
		CFrame = CFrame.new(pos),
		Color = coreColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Shape = Enum.PartType.Ball,
		Parent = parent,
	})
	cabbage.CastShadow = false
	cabbage:SetAttribute("WorldId", WORLD4_ID)
	cabbage:SetAttribute("NodeId", nodeId)
	cabbage:SetAttribute("IsGolden", isGolden)
	cabbage:SetAttribute("Value", if isGolden then 3 else 1)
	CollectionService:AddTag(cabbage, "Kapustochka")

	local leafRing = createPart({
		Name = nodeId .. "_LeafRing",
		Size = if isGolden then Vector3.new(0.45, 3.3, 3.3) else Vector3.new(0.35, 2.7, 2.7),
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
		if isGolden then "+3 Bass Cabbage" else "Infinite Cabbage",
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
		Color = Color3.fromRGB(255, 45, 180),
		Material = Enum.Material.Neon,
		Transparency = 0.62,
		CanCollide = false,
		Parent = parent,
	})
	killPart.CastShadow = false
	killPart:SetAttribute("WorldId", WORLD4_ID)
	CollectionService:AddTag(killPart, Registry.CollectionTags.KillBrick)
	return killPart
end

local function addFloatingMemeDecor(decorFolder: Instance, origin: Vector3)
	-- Surreal floating giant Kapustochka spheres & neon bass equalizer pillars along the horizon
	local decorOffsets = {
		{ Pos = Vector3.new(-36, 18, 60), Size = 10, Color = Color3.fromRGB(85, 235, 95) },
		{ Pos = Vector3.new(40, 26, 120), Size = 12, Color = Color3.fromRGB(100, 255, 130) },
		{ Pos = Vector3.new(-42, 34, 210), Size = 14, Color = Color3.fromRGB(255, 215, 55) },
		{ Pos = Vector3.new(44, 42, 310), Size = 11, Color = Color3.fromRGB(85, 235, 95) },
		{ Pos = Vector3.new(-38, 56, 430), Size = 15, Color = Color3.fromRGB(100, 255, 130) },
		{ Pos = Vector3.new(42, 68, 520), Size = 13, Color = Color3.fromRGB(255, 215, 55) },
	}
	for idx, spec in decorOffsets do
		local orb = createPart({
			Name = string.format("FloatingGiantCabbage_%02d", idx),
			Size = Vector3.new(spec.Size, spec.Size * 0.92, spec.Size),
			CFrame = CFrame.new(origin + spec.Pos),
			Color = spec.Color,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Shape = Enum.PartType.Ball,
			Parent = decorFolder,
		})
		orb.CastShadow = false
	end

	-- Giant neon equalizer towers flanking both sides
	local eqColors = {
		Color3.fromRGB(0, 240, 255),
		Color3.fromRGB(255, 55, 210),
		Color3.fromRGB(105, 255, 125),
	}
	for i = 0, 7 do
		local z = 40 + i * 70
		local h = 24 + (i % 3) * 14
		local col = eqColors[(i % #eqColors) + 1]
		createPart({
			Name = string.format("BassTowerL_%02d", i + 1),
			Size = Vector3.new(4, h, 4),
			CFrame = CFrame.new(origin + Vector3.new(-32, h * 0.5 + i * 5, z)),
			Color = col,
			Material = Enum.Material.Neon,
			Transparency = 0.25,
			CanCollide = false,
			Parent = decorFolder,
		})
		createPart({
			Name = string.format("BassTowerR_%02d", i + 1),
			Size = Vector3.new(4, h, 4),
			CFrame = CFrame.new(origin + Vector3.new(32, h * 0.5 + i * 5, z)),
			Color = col,
			Material = Enum.Material.Neon,
			Transparency = 0.25,
			CanCollide = false,
			Parent = decorFolder,
		})
	end
end

local function buildWorld4()
	local worldsFolder = Workspace:FindFirstChild("Worlds")
	if not worldsFolder then
		worldsFolder = Instance.new("Folder")
		worldsFolder.Name = "Worlds"
		worldsFolder.Parent = Workspace
	end
	if worldsFolder:FindFirstChild(WORLD4_ID) then
		return
	end

	local worldFolder = Instance.new("Folder")
	worldFolder.Name = WORLD4_ID
	worldFolder.Parent = worldsFolder

	local parkourFolder = Instance.new("Folder")
	parkourFolder.Name = "Parkour"
	parkourFolder.Parent = worldFolder

	local decorFolder = Instance.new("Folder")
	decorFolder.Name = "MemeDecor"
	decorFolder.Parent = worldFolder

	local bossTrackFolder = Instance.new("Folder")
	bossTrackFolder.Name = "BossTrack"
	bossTrackFolder.Parent = worldFolder

	local O = WORLD4_ORIGIN
	addFloatingMemeDecor(decorFolder, O)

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

	local bassSlate = Color3.fromRGB(26, 20, 48)
	local synthNavy = Color3.fromRGB(34, 28, 66)
	local neonLime = Color3.fromRGB(100, 255, 125)
	local neonPink = Color3.fromRGB(255, 55, 210)
	local neonCyan = Color3.fromRGB(0, 235, 255)

	-- START DECK & LOBBY RETURN PORTAL
	local spawnDeck = addPlatform(worldFolder, "Spawn", O, Vector3.new(26, 3, 22), bassSlate)
	addSign(
		spawnDeck,
		"WORLD 4: INFINITE KAPUSTOCHKA",
		"Bass Dimension · Giant Cabbages, Subwoofer Launches & Mirror Patrik!",
		neonLime,
		Vector3.new(0, 9, -4)
	)

	local lobbyPortal = createPart({
		Name = "LobbyPortal",
		Size = Vector3.new(3, 9, 8),
		CFrame = CFrame.new(O + Vector3.new(-12, 4.5, -2)),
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
	-- SECTION 1: GIANT CABBAGE PADS & RGB EQUALIZER SWEEPS (MP 1–2 -> CP 1)
	-- =========================================================================
	addGiantCabbagePlatform(parkourFolder, "W4_CabbagePad_01", O + Vector3.new(0, 1.5, 23), 13)
	coinRow(O + Vector3.new(0, 4.5, 20), Vector3.new(0, 0, 3), 3, 45)

	addGiantCabbagePlatform(parkourFolder, "W4_CabbagePad_02", O + Vector3.new(-5, 3, 42), 12)
	placeBox(O + Vector3.new(-5, 6, 42))

	addMovingPlatform(
		parkourFolder,
		"W4_Equalizer_01",
		O + Vector3.new(0, 4.5, 62),
		Vector3.new(11, 2, 10),
		Vector3.new(11, 0, 0),
		1.85,
		0,
		neonCyan
	)
	addMovingPlatform(
		parkourFolder,
		"W4_Equalizer_02",
		O + Vector3.new(0, 5.5, 82),
		Vector3.new(11, 2, 10),
		Vector3.new(11, 0, 0),
		1.95,
		math.pi,
		neonPink
	)

	addPlatform(
		parkourFolder,
		"W4_SpeedDeck_01",
		O + Vector3.new(0, 6, 104),
		Vector3.new(14, 2.5, 16),
		synthNavy
	)
	addSpeedPad(
		parkourFolder,
		"W4_SpeedPad_01",
		O + Vector3.new(0, 6, 107),
		Vector3.new(8, 0.35, 10),
		1.75,
		2.5
	)
	placeKapustochka(O + Vector3.new(0, 9.5, 104), false)

	addCheckpoint(parkourFolder, 1, O + Vector3.new(0, 6.5, 132), Vector3.new(20, 3, 16))

	-- =========================================================================
	-- SECTION 2: SUBWOOFER BOUNCE CORRIDOR & BASS SHORTCUT #1 (MP 3–4 -> CP 2)
	-- =========================================================================
	addPlatform(
		parkourFolder,
		"W4_SubDeck_01",
		O + Vector3.new(0, 6.5, 154),
		Vector3.new(14, 2.5, 14),
		bassSlate
	)
	addSubwooferBouncePad(parkourFolder, "W4_SubBounce_01", O + Vector3.new(0, 6.5, 156), 7.5, 96)

	addGiantCabbagePlatform(parkourFolder, "W4_CabbagePad_03", O + Vector3.new(0, 21, 178), 16)
	placeBox(O + Vector3.new(-4, 24, 178))
	placeBox(O + Vector3.new(4, 24, 178))

	addMovingPlatform(
		parkourFolder,
		"W4_Equalizer_03_Ferry",
		O + Vector3.new(0, 22, 204),
		Vector3.new(11, 2, 12),
		Vector3.new(0, 0, 9.5),
		1.7,
		0,
		neonLime
	)
	addMovingPlatform(
		parkourFolder,
		"W4_Equalizer_04_Lift",
		O + Vector3.new(0, 25, 232),
		Vector3.new(11, 2, 11),
		Vector3.new(0, 6.0, 0),
		1.8,
		0.5,
		neonCyan
	)
	addGiantCabbagePlatform(parkourFolder, "W4_CabbagePad_04", O + Vector3.new(0, 29, 256), 14)
	placeKapustochka(O + Vector3.new(0, 32.5, 256), false)

	-- High-Altitude Bass Shortcut #1 (+X side)
	local shortcut1 = addPlatform(
		parkourFolder,
		"W4_BassShortcut_01",
		O + Vector3.new(24, 28, 214),
		Vector3.new(9, 2, 24),
		neonPink,
		Enum.Material.Neon
	)
	addSign(
		shortcut1,
		"BASS SHORTCUT ⚡",
		"Air Dash / BassWalkers (+75 Coins + Golden Kapustochka)",
		Color3.fromRGB(255, 130, 235),
		Vector3.new(0, 5.8, 0)
	)
	coinRow(O + Vector3.new(24, 31, 204), Vector3.new(0, 0, 5), 4, 75)
	placeKapustochka(O + Vector3.new(24, 32.2, 224), true)

	addCheckpoint(parkourFolder, 2, O + Vector3.new(0, 30, 280), Vector3.new(20, 3, 16))

	-- =========================================================================
	-- SECTION 3: DUAL PHONK HIGHWAY & EQUALIZER GAUNTLET (MP 5–6 -> CP 3)
	-- =========================================================================
	addPlatform(
		parkourFolder,
		"W4_PhonkLaneL",
		O + Vector3.new(-8, 30, 314),
		Vector3.new(6, 2.5, 36),
		bassSlate
	)
	addPlatform(
		parkourFolder,
		"W4_PhonkLaneR",
		O + Vector3.new(8, 30, 314),
		Vector3.new(6, 2.5, 36),
		bassSlate
	)
	addPlatform(
		parkourFolder,
		"W4_PhonkCross",
		O + Vector3.new(0, 30, 314),
		Vector3.new(12, 2.5, 8),
		neonLime
	)
	placeBox(O + Vector3.new(0, 33, 314))
	addSpeedPad(
		parkourFolder,
		"W4_SpeedPad_02",
		O + Vector3.new(-8, 30, 325),
		Vector3.new(5, 0.35, 10),
		1.8,
		2.5
	)
	addSpeedPad(
		parkourFolder,
		"W4_SpeedPad_03",
		O + Vector3.new(8, 30, 325),
		Vector3.new(5, 0.35, 10),
		1.8,
		2.5
	)

	addMovingPlatform(
		parkourFolder,
		"W4_Equalizer_05_Sweep",
		O + Vector3.new(0, 31, 352),
		Vector3.new(11, 2, 10),
		Vector3.new(12, 0, 0),
		2.05,
		0.3,
		neonPink
	)
	addMovingPlatform(
		parkourFolder,
		"W4_Equalizer_06_Ferry",
		O + Vector3.new(0, 32, 378),
		Vector3.new(11, 2, 11),
		Vector3.new(0, 0, 9),
		1.85,
		1.4,
		neonCyan
	)
	addGiantCabbagePlatform(parkourFolder, "W4_CabbagePad_05", O + Vector3.new(0, 33, 402), 14)
	coinRow(O + Vector3.new(-3.5, 36, 402), Vector3.new(3.5, 0, 0), 3, 55)

	addCheckpoint(parkourFolder, 3, O + Vector3.new(0, 33, 424), Vector3.new(20, 3, 16))
	placeKapustochka(O + Vector3.new(-6, 36.5, 424), false)

	-- =========================================================================
	-- SECTION 4: ZERO-GRAVITY SUBWOOFER SPIRE & SIGMA SHORTCUT #2 -> CP 4
	-- =========================================================================
	addPlatform(
		parkourFolder,
		"W4_SubDeck_02",
		O + Vector3.new(-5, 35, 446),
		Vector3.new(12, 2.5, 12),
		synthNavy
	)
	placeBox(O + Vector3.new(-5, 38, 446))
	addSubwooferBouncePad(parkourFolder, "W4_SubBounce_02", O + Vector3.new(-5, 35, 448), 7.0, 98)

	addGiantCabbagePlatform(parkourFolder, "W4_CabbagePad_06", O + Vector3.new(0, 50, 470), 16)
	coinRow(O + Vector3.new(0, 53, 466), Vector3.new(0, 0, 4), 3, 60)

	addPlatform(
		parkourFolder,
		"W4_SubDeck_03",
		O + Vector3.new(5, 52, 492),
		Vector3.new(12, 2.5, 12),
		bassSlate
	)
	placeBox(O + Vector3.new(5, 55, 492))
	addSubwooferBouncePad(parkourFolder, "W4_SubBounce_03", O + Vector3.new(5, 52, 494), 7.0, 95)

	addPlatform(
		parkourFolder,
		"W4_SummitRunway",
		O + Vector3.new(0, 64, 520),
		Vector3.new(16, 3, 22),
		synthNavy
	)
	addSpeedPad(
		parkourFolder,
		"W4_SpeedPad_04",
		O + Vector3.new(0, 64, 524),
		Vector3.new(8, 0.35, 10),
		1.75,
		2.2
	)

	local shortcut2 = addPlatform(
		parkourFolder,
		"W4_SigmaShortcut_02",
		O + Vector3.new(-22, 64, 496),
		Vector3.new(9, 2, 22),
		neonLime,
		Enum.Material.Neon
	)
	addSign(
		shortcut2,
		"SIGMA SHORTCUT ⚡",
		"Double Jump + Air Dash (+80 Coins + Golden Kapustochka)",
		Color3.fromRGB(130, 255, 150),
		Vector3.new(0, 5.8, 0)
	)
	coinRow(O + Vector3.new(-22, 67, 488), Vector3.new(0, 0, 5), 4, 80)
	placeKapustochka(O + Vector3.new(-22, 68.2, 506), true)

	addCheckpoint(parkourFolder, 4, O + Vector3.new(0, 64, 550), Vector3.new(24, 3, 18))
	placeKapustochka(O + Vector3.new(7, 67.6, 550), true)

	-- =========================================================================
	-- SECRET BOSS GATE: WORLD4PATRIKMIRROR & LOOPING NEON BASS BOSS TRACK
	-- =========================================================================
	local gateDeck = O + Vector3.new(0, 64, 568)
	addPlatform(bossTrackFolder, "MirrorGateDeck", gateDeck, Vector3.new(28, 3, 18), bassSlate)
	createPart({
		Name = "MirrorArch_L",
		Size = Vector3.new(3.5, 17, 4),
		CFrame = CFrame.new(gateDeck + Vector3.new(-10.5, 8.5, 0)),
		Color = synthNavy,
		Parent = bossTrackFolder,
	})
	createPart({
		Name = "MirrorArch_R",
		Size = Vector3.new(3.5, 17, 4),
		CFrame = CFrame.new(gateDeck + Vector3.new(10.5, 8.5, 0)),
		Color = synthNavy,
		Parent = bossTrackFolder,
	})
	createPart({
		Name = "MirrorArch_Top",
		Size = Vector3.new(24.5, 3.2, 4.5),
		CFrame = CFrame.new(gateDeck + Vector3.new(0, 18.6, 0)),
		Color = neonLime,
		Material = Enum.Material.Neon,
		Parent = bossTrackFolder,
	})

	local bossTrigger = createPart({
		Name = "BossTrigger",
		Size = Vector3.new(17, 15, 3.5),
		CFrame = CFrame.new(gateDeck + Vector3.new(0, 7.5, 0)),
		Color = neonPink,
		Material = Enum.Material.Neon,
		Transparency = 0.34,
		CanCollide = false,
		Parent = bossTrackFolder,
	})
	bossTrigger:SetAttribute("WorldId", WORLD4_ID)
	bossTrigger:SetAttribute("BossId", WORLD4_BOSS_ID)
	CollectionService:AddTag(bossTrigger, Registry.CollectionTags.BossTrigger)
	addSign(
		bossTrigger,
		"SECRET BOSS: MIRROR PATRIK",
		"Ultra-Nonchalant 3-phase bass showdown — enter if you dare!",
		neonLime,
		Vector3.new(0, 12.2, 0)
	)

	-- Looping Bass Boss Runway (spacious 64-stud wide x 312-stud long, arches every 36 studs)
	local trackOrigin = gateDeck + Vector3.new(0, 0, 9)
	local totalLen = 312
	local runwayFloor = createPart({
		Name = "BassRunwayFloor",
		Size = Vector3.new(TRACK_WIDTH, 3, totalLen),
		CFrame = CFrame.new(trackOrigin + Vector3.new(0, -1.5, totalLen * 0.5)),
		Color = bassSlate,
		Parent = bossTrackFolder,
	})
	runwayFloor:SetAttribute("TrackWidth", TRACK_WIDTH)
	runwayFloor:SetAttribute("KapustochkaRainZone", true)
	local railX = TRACK_WIDTH * 0.5 + 0.7
	createPart({
		Name = "BassLeftRail",
		Size = Vector3.new(1.4, 1.5, totalLen),
		CFrame = CFrame.new(trackOrigin + Vector3.new(-railX, 0.75, totalLen * 0.5)),
		Color = neonLime,
		Material = Enum.Material.Neon,
		Parent = bossTrackFolder,
	})
	createPart({
		Name = "BassRightRail",
		Size = Vector3.new(1.4, 1.5, totalLen),
		CFrame = CFrame.new(trackOrigin + Vector3.new(railX, 0.75, totalLen * 0.5)),
		Color = neonPink,
		Material = Enum.Material.Neon,
		Parent = bossTrackFolder,
	})
	createPart({
		Name = "BassCenterLine",
		Size = Vector3.new(1.3, 0.15, totalLen),
		CFrame = CFrame.new(trackOrigin + Vector3.new(0, 0.075, totalLen * 0.5)),
		Color = neonCyan,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = bossTrackFolder,
	})

	local halfW = TRACK_WIDTH * 0.5 + 1.4
	for zOff = 12, 264, 36 do
		local archCol = if (zOff / 36) % 2 == 0 then neonLime else neonPink
		createPart({
			Name = string.format("BassLoopArch_%d_L", zOff),
			Size = Vector3.new(2.6, 18, 3.2),
			CFrame = CFrame.new(trackOrigin + Vector3.new(-halfW, 9, zOff)),
			Color = synthNavy,
			Parent = bossTrackFolder,
		})
		createPart({
			Name = string.format("BassLoopArch_%d_R", zOff),
			Size = Vector3.new(2.6, 18, 3.2),
			CFrame = CFrame.new(trackOrigin + Vector3.new(halfW, 9, zOff)),
			Color = synthNavy,
			Parent = bossTrackFolder,
		})
		createPart({
			Name = string.format("BassLoopArch_%d_Top", zOff),
			Size = Vector3.new(TRACK_WIDTH + 5.5, 2.0, 3.2),
			CFrame = CFrame.new(trackOrigin + Vector3.new(0, 18.5, zOff)),
			Color = archCol,
			Material = Enum.Material.Neon,
			Parent = bossTrackFolder,
		})
		-- Bass Dimension glowing subwoofer halo speakers mounted on pillars
		for _, side in { -1, 1 } do
			local sub = createPart({
				Name = string.format("BassSubwoofer_%d_%s", zOff, if side < 0 then "L" else "R"),
				Size = Vector3.new(1.2, 4.6, 4.6),
				CFrame = CFrame.new(trackOrigin + Vector3.new(side * (halfW - 1.5), 10.5, zOff)),
				Color = archCol,
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
				Parent = bossTrackFolder,
			})
			sub.CastShadow = false
		end
	end

	local loopStart = createPart({
		Name = "BossLoopStart",
		Size = Vector3.new(TRACK_WIDTH, 16, 4),
		CFrame = CFrame.new(trackOrigin + Vector3.new(0, 8, 12)),
		Color = neonCyan,
		Material = Enum.Material.Neon,
		Transparency = 0.88,
		CanCollide = false,
		Parent = bossTrackFolder,
	})
	loopStart:SetAttribute("WorldId", WORLD4_ID)
	loopStart:SetAttribute("BossId", WORLD4_BOSS_ID)
	loopStart:SetAttribute("TrackWidth", TRACK_WIDTH)
	CollectionService:AddTag(loopStart, Registry.CollectionTags.BossLoopStart)

	local loopEnd = createPart({
		Name = "BossLoopEnd",
		Size = Vector3.new(TRACK_WIDTH, 16, 4),
		CFrame = CFrame.new(trackOrigin + Vector3.new(0, 8, 264)),
		Color = neonPink,
		Material = Enum.Material.Neon,
		Transparency = 0.88,
		CanCollide = false,
		Parent = bossTrackFolder,
	})
	loopEnd:SetAttribute("WorldId", WORLD4_ID)
	loopEnd:SetAttribute("BossId", WORLD4_BOSS_ID)
	loopEnd:SetAttribute("TrackWidth", TRACK_WIDTH)
	CollectionService:AddTag(loopEnd, Registry.CollectionTags.BossLoopEnd)

	-- Boss Track obstacles & SpeedPad
	createPart({
		Name = "BassHurdle_01",
		Size = Vector3.new(TRACK_WIDTH - 4, 2.8, 2.4),
		CFrame = CFrame.new(trackOrigin + Vector3.new(0, 1.4, 52)),
		Color = neonPink,
		Material = Enum.Material.Neon,
		Parent = bossTrackFolder,
	})
	createPart({
		Name = "EqualizerPillar_L",
		Size = Vector3.new(6.5, 8, 4.5),
		CFrame = CFrame.new(trackOrigin + Vector3.new(-9.5, 4, 90)),
		Color = synthNavy,
		Parent = bossTrackFolder,
	})
	createPart({
		Name = "EqualizerPillar_R",
		Size = Vector3.new(6.5, 8, 4.5),
		CFrame = CFrame.new(trackOrigin + Vector3.new(9.5, 4, 90)),
		Color = synthNavy,
		Parent = bossTrackFolder,
	})
	addSpeedPad(
		bossTrackFolder,
		"MirrorBossSpeedPad",
		trackOrigin + Vector3.new(0, 0, 126),
		Vector3.new(10, 0.35, 12),
		1.55,
		2.2
	)
	createPart({
		Name = "EqualizerPillar_C",
		Size = Vector3.new(8.5, 8.5, 5),
		CFrame = CFrame.new(trackOrigin + Vector3.new(0, 4.25, 162)),
		Color = synthNavy,
		Parent = bossTrackFolder,
	})
	createPart({
		Name = "BassHurdle_02",
		Size = Vector3.new(TRACK_WIDTH - 4, 2.8, 2.4),
		CFrame = CFrame.new(trackOrigin + Vector3.new(0, 1.4, 196)),
		Color = neonLime,
		Material = Enum.Material.Neon,
		Parent = bossTrackFolder,
	})

	local victoryPortal = createPart({
		Name = "VictoryLobbyPortal",
		Size = Vector3.new(16, 16, 3.5),
		CFrame = CFrame.new(trackOrigin + Vector3.new(0, 8, 294)),
		Color = Color3.fromRGB(255, 220, 65),
		Material = Enum.Material.Neon,
		Transparency = 0.3,
		CanCollide = false,
		Parent = bossTrackFolder,
	})
	victoryPortal:SetAttribute("TargetWorldId", "Lobby")
	CollectionService:AddTag(victoryPortal, Registry.CollectionTags.WorldPortal)
	addSign(
		victoryPortal,
		"BASS DIMENSION CLEARED! -> LOBBY",
		"Patrik nods once. Return to Lobby for mythic loot!",
		Color3.fromRGB(255, 225, 80),
		Vector3.new(0, 11.2, 0)
	)

	-- Neon Bass Void KillBricks across all elevation tiers
	addKillBrick(
		parkourFolder,
		"W4_BassVoid_1",
		O + Vector3.new(0, -14, 80),
		Vector3.new(170, 2, 220)
	)
	addKillBrick(
		parkourFolder,
		"W4_BassVoid_2",
		O + Vector3.new(0, 6, 265),
		Vector3.new(170, 2, 220)
	)
	addKillBrick(
		parkourFolder,
		"W4_BassVoid_3",
		O + Vector3.new(0, 24, 470),
		Vector3.new(170, 2, 230)
	)
	addKillBrick(
		bossTrackFolder,
		"W4_BossBassVoid",
		trackOrigin + Vector3.new(0, -18, totalLen * 0.5),
		Vector3.new(140, 2, totalLen + 60)
	)
end

local World4Builder: Types.ModuleLifecycle = {
	Order = 27,
}

function World4Builder.Init()
	if initialized or workspace:FindFirstChild("World") then
		return
	end
	initialized = true
	buildWorld4()
end

return table.freeze(World4Builder)
