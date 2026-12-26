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

	-- Raised stone plinth
	createPart({
		Name = name .. "_Base",
		Size = Vector3.new(12, 1, 10),
		CFrame = baseCf * CFrame.new(0, 0.5, 0),
		Color = Color3.fromRGB(54, 60, 74),
		Parent = decorFolder,
	})

	-- Canopy pillars & roof awning
	createPart({
		Name = name .. "_PillarL",
		Size = Vector3.new(1.2, 8, 1.2),
		CFrame = baseCf * CFrame.new(-4.8, 5, -3.5),
		Color = Color3.fromRGB(46, 52, 66),
		Parent = decorFolder,
	})
	createPart({
		Name = name .. "_PillarR",
		Size = Vector3.new(1.2, 8, 1.2),
		CFrame = baseCf * CFrame.new(4.8, 5, -3.5),
		Color = Color3.fromRGB(46, 52, 66),
		Parent = decorFolder,
	})
	createPart({
		Name = name .. "_Roof",
		Size = Vector3.new(12.5, 1.4, 9.5),
		CFrame = baseCf * CFrame.new(0, 9.5, -0.5),
		Color = accentColor,
		Parent = decorFolder,
	})
	createPart({
		Name = name .. "_RoofTrim",
		Size = Vector3.new(12.8, 0.5, 9.8),
		CFrame = baseCf * CFrame.new(0, 8.8, -0.5),
		Color = Color3.fromRGB(245, 248, 255),
		Material = Enum.Material.Neon,
		Parent = decorFolder,
	})

	-- Interactive counter part (tagged with ShoeShop / WeaponShop / PetShop)
	local counter = createPart({
		Name = name,
		Size = Vector3.new(9.5, 3.6, 3.2),
		CFrame = baseCf * CFrame.new(0, 2.8, -1.2),
		Color = accentColor,
		Material = Enum.Material.SmoothPlastic,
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
		"PATRIK WORLD LOBBY",
		"Parkour · PvP · Boss Rush — Talk to Patrik or enter World 1!",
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
	world1Prompt.ActionText = "Enter"
	world1Prompt.ObjectText = "World 1: Dragon Peak Parkour"
	world1Prompt.HoldDuration = 0
	world1Prompt.MaxActivationDistance = 14
	world1Prompt.RequiresLineOfSight = false
	world1Prompt.Parent = world1Portal

	addBillboardSign(
		world1Portal,
		"WORLD 1: DRAGON PEAK",
		"OPEN! Step inside to start the parkour run",
		Color3.fromRGB(80, 255, 150),
		Vector3.new(0, 10.8, 0)
	)

	-- Interactive Gear Shop Kiosks (ShoeShop, WeaponShop, PetShop)
	buildShopKiosk(
		lobbyFolder,
		decorFolder,
		"ShoeShop",
		Registry.CollectionTags.ShoeShop,
		LOBBY_ORIGIN + Vector3.new(-28, 0, -10),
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
		LOBBY_ORIGIN + Vector3.new(-28, 0, 12),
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
		LOBBY_ORIGIN + Vector3.new(28, 0, -10),
		90,
		Color3.fromRGB(255, 200, 65),
		"PET SHOP",
		"Collect & equip up to 3 pets (Coins + Boss DPS)",
		"Open",
		"Pet Shop"
	)

	-- World 2 Portal (tagged WorldPortal, TargetWorldId = "World2")
	local w2PortalPos = LOBBY_ORIGIN + Vector3.new(22, 0, -28)
	buildPortalArch(
		decorFolder,
		w2PortalPos,
		10,
		12,
		Color3.fromRGB(36, 44, 64),
		Color3.fromRGB(0, 225, 255),
		"World2Arch"
	)

	local world2Portal = createPart({
		Name = "World2Portal",
		Size = Vector3.new(10, 12, 2.5),
		CFrame = CFrame.new(w2PortalPos + Vector3.new(0, 6, 0)),
		Color = Color3.fromRGB(0, 215, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.35,
		CanCollide = false,
		Parent = lobbyFolder,
	})
	world2Portal:SetAttribute("TargetWorldId", "World2")
	CollectionService:AddTag(world2Portal, Registry.CollectionTags.WorldPortal)

	local world2Prompt = Instance.new("ProximityPrompt")
	world2Prompt.Name = "EnterWorld2Prompt"
	world2Prompt.ActionText = "Enter"
	world2Prompt.ObjectText = "World 2: Cyber Neon Arena"
	world2Prompt.HoldDuration = 0
	world2Prompt.MaxActivationDistance = 14
	world2Prompt.RequiresLineOfSight = false
	world2Prompt.Parent = world2Portal

	addBillboardSign(
		world2Portal,
		"WORLD 2: CYBER NEON",
		"Unlocks after defeating the World 1 Dragon Boss!",
		Color3.fromRGB(0, 235, 255),
		Vector3.new(0, 10.8, 0)
	)

	-- Boss Rush Portal (tagged BossRushPortal + ProximityPrompt)
	local rushPos = LOBBY_ORIGIN + Vector3.new(28, 0, 12)
	local rushFrameCf = CFrame.new(rushPos) * CFrame.Angles(0, math.rad(90), 0)
	createPart({
		Name = "BossRushArch_Left",
		Size = Vector3.new(2.4, 12, 3),
		CFrame = rushFrameCf * CFrame.new(-6, 6, 0),
		Color = Color3.fromRGB(48, 34, 68),
		Parent = decorFolder,
	})
	createPart({
		Name = "BossRushArch_Right",
		Size = Vector3.new(2.4, 12, 3),
		CFrame = rushFrameCf * CFrame.new(6, 6, 0),
		Color = Color3.fromRGB(48, 34, 68),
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

	-- World 4 Portal: Infinite Kapustochka / Bass Dimension (south promenade facing Spawn)
	local w4PortalPos = LOBBY_ORIGIN + Vector3.new(0, 0, 37)
	buildPortalArch(
		decorFolder,
		w4PortalPos,
		11,
		13,
		Color3.fromRGB(24, 18, 44),
		Color3.fromRGB(105, 255, 115),
		"World4Arch"
	)
	-- Giant hovering neon Kapustochka emblem crowning the World 4 arch
	local w4Emblem = createPart({
		Name = "World4Arch_KapustochkaCrown",
		Size = Vector3.new(3.2, 3.0, 3.2),
		CFrame = CFrame.new(w4PortalPos + Vector3.new(0, 16.4, 0)),
		Color = Color3.fromRGB(95, 255, 110),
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
		Color = Color3.fromRGB(255, 55, 205),
		Material = Enum.Material.Neon,
		Transparency = 0.34,
		CanCollide = false,
		Parent = lobbyFolder,
	})
	world4Portal:SetAttribute("TargetWorldId", "World4")
	CollectionService:AddTag(world4Portal, Registry.CollectionTags.WorldPortal)

	local world4Prompt = Instance.new("ProximityPrompt")
	world4Prompt.Name = "EnterWorld4Prompt"
	world4Prompt.ActionText = "Enter"
	world4Prompt.ObjectText = "World 4: Infinite Kapustochka"
	world4Prompt.HoldDuration = 0
	world4Prompt.MaxActivationDistance = 14
	world4Prompt.RequiresLineOfSight = false
	world4Prompt.Parent = world4Portal

	addBillboardSign(
		world4Portal,
		"WORLD 4: INFINITE KAPUSTOCHKA",
		"Bass Dimension — Unlocks after defeating World 3 Titan!",
		Color3.fromRGB(110, 255, 130),
		Vector3.new(0, 11.8, 0)
	)

	-- CraftRebirthStand: Pet Fusion (Shiny/Golden) + Rebirth & Trails Kiosk
	local craftPos = LOBBY_ORIGIN + Vector3.new(15, 0, 1)
	local craftCf = CFrame.new(craftPos) * CFrame.Angles(0, math.rad(-35), 0)
	createPart({
		Name = "CraftRebirth_Base",
		Size = Vector3.new(1.2, 8.8, 8.8),
		CFrame = craftCf * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(36, 26, 58),
		Shape = Enum.PartType.Cylinder,
		Parent = decorFolder,
	})
	createPart({
		Name = "CraftRebirth_Rim",
		Size = Vector3.new(0.35, 9.4, 9.4),
		CFrame = craftCf * CFrame.new(0, 1.25, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 195, 55),
		Material = Enum.Material.Neon,
		CanCollide = false,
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
