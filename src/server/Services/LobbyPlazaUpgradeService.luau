--!strict
-- Lobby plaza, its stations and its framing, built once on server boot (Order = 14, M19-02).
-- Every place, path, pad and planter comes from LobbyLayoutConfig. A builder gets the CFrame of the
-- station's floor (front = local -Z) and places all its parts relative to it, so a station can be moved
-- or turned in the config alone.
-- LobbyStationsService (14.2) adds the remaining machines and the hero meshes on top of these.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LobbyLayoutConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("LobbyLayoutConfig") :: ModuleScript)

local PLAZA_UPGRADE_TAG = "M11_PlazaVersion"
-- Middle of a 0.18 thick deck whose top is level with the central plaza (0.22)
local DECK_Y = 0.13
-- Between the plot paths, which the wings overlap
local WING_LIFT = 0.005
local SIGN_FONT = Enum.Font.GothamBlack
local SIGN_OUTLINE = Color3.fromRGB(16, 18, 26)

local PALETTE = {
	PlazaStone = Color3.fromRGB(175, 168, 158),
	PlazaTrim = Color3.fromRGB(115, 110, 105),
	GrassLight = Color3.fromRGB(92, 178, 86),
	GrassDark = Color3.fromRGB(82, 166, 78),
	RockWarmA = Color3.fromRGB(142, 116, 92),
	RockWarmB = Color3.fromRGB(118, 98, 82),
	RockSlate = Color3.fromRGB(104, 102, 108),
	CloudWhite = Color3.fromRGB(246, 250, 255),
	CloudShade = Color3.fromRGB(214, 228, 246),
	MoonGlow = Color3.fromRGB(244, 236, 206),
	GoldRoyal = Color3.fromRGB(255, 204, 48),
	GoldDeep = Color3.fromRGB(208, 152, 28),
	GoldGlow = Color3.fromRGB(255, 228, 86),
	Obsidian = Color3.fromRGB(34, 40, 56),
	ObsidianDark = Color3.fromRGB(22, 26, 38),
	Marble = Color3.fromRGB(246, 244, 238),
	Crimson = Color3.fromRGB(210, 34, 52),
	CrimsonDark = Color3.fromRGB(148, 20, 34),
	CyanGlow = Color3.fromRGB(48, 232, 255),
	LimeGlow = Color3.fromRGB(78, 255, 118),
	MagentaGlow = Color3.fromRGB(255, 84, 232),
	PurpleDeep = Color3.fromRGB(122, 54, 230),
	PurpleNight = Color3.fromRGB(58, 30, 120),
	OrangeGlow = Color3.fromRGB(255, 148, 36),
	RubyGlow = Color3.fromRGB(255, 52, 92),
	SapphireGlow = Color3.fromRGB(58, 142, 255),
	CedarWood = Color3.fromRGB(168, 102, 50),
	CedarDark = Color3.fromRGB(110, 62, 30),
	SoilDark = Color3.fromRGB(82, 52, 34),
	BushGreenA = Color3.fromRGB(58, 184, 66),
	BushGreenB = Color3.fromRGB(88, 216, 80),
	BushGreenC = Color3.fromRGB(44, 152, 54),
	FlowerPink = Color3.fromRGB(255, 116, 182),
	FlowerYellow = Color3.fromRGB(255, 224, 62),
	FlowerCyan = Color3.fromRGB(74, 228, 255),
	LanternWarm = Color3.fromRGB(255, 234, 156),
}

local function makePart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	CanQuery: boolean?,
	CastShadow: boolean?,
	Shape: Enum.PartType?,
	Parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.Name
	p.Size = props.Size
	p.CFrame = props.CFrame
	p.Color = props.Color
	p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Transparency = props.Transparency or 0
	p.Anchored = true
	p.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	p.CanQuery = if props.CanQuery ~= nil then props.CanQuery else true
	if props.CastShadow ~= nil then
		p.CastShadow = props.CastShadow
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		p.Shape = props.Shape
	end
	p.Parent = props.Parent
	return p
end

local function styleSignText(label: TextLabel, outline: number)
	label.Font = SIGN_FONT
	label.TextScaled = true
	label.BackgroundTransparency = 1
	local stroke = Instance.new("UIStroke")
	stroke.Color = SIGN_OUTLINE
	stroke.Thickness = outline
	stroke.Parent = label
end

-- Small name tag for the things inside the VIP lounge; the stations get theirs from LobbySignService
local function createFloatingTitle(
	parent: BasePart,
	height: number,
	title: string,
	subtitle: string,
	titleColor: Color3
)
	local bb = Instance.new("BillboardGui")
	bb.Name = "LandmarkTitle"
	bb.Size = UDim2.fromScale(9, 2.6)
	bb.StudsOffset = Vector3.new(0, height, 0)
	bb.MaxDistance = 30
	bb.LightInfluence = 0
	bb.Parent = parent

	for _, line in
		{
			{ Name = "TitleLabel", Text = title, Color = titleColor, Y = 0, Height = 0.58 },
			{
				Name = "SubLabel",
				Text = subtitle,
				Color = Color3.new(1, 1, 1),
				Y = 0.6,
				Height = 0.38,
			},
		}
	do
		local label = Instance.new("TextLabel")
		label.Name = line.Name
		label.Size = UDim2.fromScale(1, line.Height)
		label.Position = UDim2.fromScale(0, line.Y)
		label.Text = line.Text
		label.TextColor3 = line.Color
		styleSignText(label, 2)
		label.Parent = bb
	end
end

local function addPrompt(
	parent: BasePart,
	name: string,
	actionText: string,
	objectText: string,
	keyCode: Enum.KeyCode?,
	maxDist: number?,
	gamepadKeyCode: Enum.KeyCode?
): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = maxDist or 14
	prompt.RequiresLineOfSight = false
	if keyCode then
		prompt.KeyboardKeyCode = keyCode
	end
	if gamepadKeyCode then
		prompt.GamepadKeyCode = gamepadKeyCode
	end
	prompt.Parent = parent
	return prompt
end

-- All decks share one height and colour, so crossing paths melt together without a seam. Only the
-- borders use the config's lift; they stay below every deck.
local function buildPaving(
	parent: Instance,
	name: string,
	floor: CFrame,
	width: number,
	depth: number,
	lift: number
)
	makePart({
		Name = name .. "_Border",
		Size = Vector3.new(width + 2.4, 0.12, depth + 2.4),
		CFrame = floor * CFrame.new(0, 0.065 + lift, 0),
		Color = PALETTE.PlazaTrim,
		Material = Enum.Material.Cobblestone,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = name .. "_Deck",
		Size = Vector3.new(width, 0.18, depth),
		CFrame = floor * CFrame.new(0, DECK_Y, 0),
		Color = PALETTE.PlazaStone,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
end

-- Detailed Wrought-Iron & Gold Street Lantern Post
local function buildLanternPost(parent: Instance, pos: Vector3)
	local cf = CFrame.new(pos)
	-- Stepped stone & dark-iron pedestal base
	makePart({
		Name = "LanternFoot",
		Size = Vector3.new(2.2, 0.65, 2.2),
		CFrame = cf * CFrame.new(0, 0.33, 0),
		Color = PALETTE.ObsidianDark,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "LanternBase",
		Size = Vector3.new(1.55, 1.4, 1.55),
		CFrame = cf * CFrame.new(0, 1.35, 0),
		Color = PALETTE.Obsidian,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "LanternCollarLow",
		Size = Vector3.new(0.28, 1.75, 1.75),
		CFrame = cf * CFrame.new(0, 2.15, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "LanternPole",
		Size = Vector3.new(9.2, 0.72, 0.72),
		CFrame = cf * CFrame.new(0, 6.8, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.Obsidian,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	-- Decorative gold cross-bar & lantern tray
	makePart({
		Name = "LanternCrossBar",
		Size = Vector3.new(2.3, 0.28, 0.28),
		CFrame = cf * CFrame.new(0, 10.6, 0),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "LanternTray",
		Size = Vector3.new(2.1, 0.42, 2.1),
		CFrame = cf * CFrame.new(0, 11.45, 0),
		Color = PALETTE.Obsidian,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	-- Warm glowing bulb inside 4-post wrought-iron lantern cage
	local bulb = makePart({
		Name = "LanternBulb",
		Size = Vector3.new(1.55, 2.05, 1.55),
		CFrame = cf * CFrame.new(0, 12.65, 0),
		Color = PALETTE.LanternWarm,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	for _, sx in { -0.88, 0.88 } do
		for _, sz in { -0.88, 0.88 } do
			makePart({
				Name = "LanternCageRib",
				Size = Vector3.new(0.18, 2.25, 0.18),
				CFrame = cf * CFrame.new(sx, 12.68, sz),
				Color = PALETTE.ObsidianDark,
				Material = Enum.Material.Metal,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
		end
	end
	makePart({
		Name = "LanternCap",
		Size = Vector3.new(2.55, 0.42, 2.55),
		CFrame = cf * CFrame.new(0, 13.9, 0),
		Color = PALETTE.Obsidian,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "LanternCapTop",
		Size = Vector3.new(1.55, 0.48, 1.55),
		CFrame = cf * CFrame.new(0, 14.32, 0),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "LanternFinial",
		Size = Vector3.new(0.55, 0.55, 0.55),
		CFrame = cf * CFrame.new(0, 14.8, 0),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	local light = Instance.new("PointLight")
	light.Color = PALETTE.LanternWarm
	light.Brightness = 0.85
	light.Range = 26
	light.Shadows = false
	light.Parent = bulb
end

-- Detailed Cedar Planter Box with Layered Shrubs & Blossom Cluster
local function buildFlowerPlanter(parent: Instance, pos: Vector3, alt: boolean)
	local cf = CFrame.new(pos)
	makePart({
		Name = "PlanterBaseRim",
		Size = Vector3.new(6.1, 0.45, 6.1),
		CFrame = cf * CFrame.new(0, 0.22, 0),
		Color = PALETTE.CedarDark,
		Material = Enum.Material.Wood,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "PlanterBox",
		Size = Vector3.new(5.6, 1.65, 5.6),
		CFrame = cf * CFrame.new(0, 1.15, 0),
		Color = PALETTE.CedarWood,
		Material = Enum.Material.Wood,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "PlanterTopLip",
		Size = Vector3.new(6.05, 0.36, 6.05),
		CFrame = cf * CFrame.new(0, 2.02, 0),
		Color = PALETTE.CedarDark,
		Material = Enum.Material.Wood,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "PlanterSoil",
		Size = Vector3.new(5.1, 0.22, 5.1),
		CFrame = cf * CFrame.new(0, 2.12, 0),
		Color = PALETTE.SoilDark,
		Material = Enum.Material.Ground,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	-- Gold corner brackets
	for _, sx in { -2.8, 2.8 } do
		for _, sz in { -2.8, 2.8 } do
			makePart({
				Name = "PlanterCorner",
				Size = Vector3.new(0.45, 1.85, 0.45),
				CFrame = cf * CFrame.new(sx, 1.15, sz),
				Color = PALETTE.GoldRoyal,
				Material = Enum.Material.Metal,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
		end
	end
	-- Multi-puff sculpted foliage
	makePart({
		Name = "BushMain",
		Size = Vector3.new(4.2, 3.0, 4.2),
		CFrame = cf * CFrame.new(0, 3.15, 0),
		Color = if alt then PALETTE.BushGreenB else PALETTE.BushGreenA,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "BushSideA",
		Size = Vector3.new(2.7, 2.2, 2.7),
		CFrame = cf * CFrame.new(1.5, 2.85, 0.8),
		Color = PALETTE.BushGreenC,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "BushSideB",
		Size = Vector3.new(2.5, 2.1, 2.5),
		CFrame = cf * CFrame.new(-1.45, 2.8, -0.75),
		Color = if alt then PALETTE.BushGreenA else PALETTE.BushGreenB,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	-- 3 glowing blossom buds
	local flowerOffsets = {
		{
			Pos = Vector3.new(1.1, 4.35, -0.7),
			Col = if alt then PALETTE.FlowerPink else PALETTE.FlowerYellow,
		},
		{
			Pos = Vector3.new(-1.25, 3.85, 0.65),
			Col = if alt then PALETTE.FlowerYellow else PALETTE.FlowerCyan,
		},
		{
			Pos = Vector3.new(0.25, 4.55, 1.05),
			Col = if alt then PALETTE.FlowerCyan else PALETTE.FlowerPink,
		},
	}
	for idx, fl in flowerOffsets do
		makePart({
			Name = "FlowerAccent_" .. tostring(idx),
			Size = Vector3.new(0.85, 0.85, 0.85),
			CFrame = cf * CFrame.new(fl.Pos),
			Color = fl.Col,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end
end

-- Helper: Reusable Deluxe Arcade / DJ Dance Stage (used for the 3x VIP Golden Lounge Dance Stage!)
local function buildDeluxeVipDanceStage(parent: Instance, originCf: CFrame): Part
	-- Outer glowing royal-gold aura ring
	makePart({
		Name = "VipDanceOuterGlow",
		Size = Vector3.new(0.18, 15.8, 15.8),
		CFrame = originCf * CFrame.new(0, 0.09, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	-- Stepped dark obsidian + gold bevel base plinth
	makePart({
		Name = "VipDanceBasePlinth",
		Size = Vector3.new(0.62, 15.0, 15.0),
		CFrame = originCf * CFrame.new(0, 0.31, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.Obsidian,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = parent,
	})
	makePart({
		Name = "VipDanceGoldTrim",
		Size = Vector3.new(0.28, 14.1, 14.1),
		CFrame = originCf * CFrame.new(0, 0.64, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = parent,
	})

	-- 4 Chamfered Corner Stage Bumpers with glowing gold accent strips
	for _, deg in { 45, 135, 225, 315 } do
		local bumperCf = originCf * CFrame.Angles(0, math.rad(deg), 0)
		makePart({
			Name = "VipStageBumper_" .. tostring(deg),
			Size = Vector3.new(4.2, 0.85, 1.35),
			CFrame = bumperCf * CFrame.new(0, 0.44, 7.25),
			Color = PALETTE.ObsidianDark,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = parent,
		})
		makePart({
			Name = "VipStageBumperTrim_" .. tostring(deg),
			Size = Vector3.new(3.2, 0.2, 0.24),
			CFrame = bumperCf * CFrame.new(0, 0.88, 7.45),
			Color = PALETTE.GoldGlow,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end

	-- Main glowing golden dance floor disc (preserved tag & name for VipLoungeService!)
	local vipPad = makePart({
		Name = "VipDancePadTrigger",
		Size = Vector3.new(0.24, 12.6, 12.6),
		CFrame = originCf * CFrame.new(0, 0.78, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})
	makePart({
		Name = "VipDanceInnerRing",
		Size = Vector3.new(0.26, 6.4, 6.4),
		CFrame = originCf * CFrame.new(0, 0.82, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.Crimson,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	makePart({
		Name = "VipDanceCenterStar",
		Size = Vector3.new(0.28, 3.6, 3.6),
		CFrame = originCf * CFrame.new(0, 0.85, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})

	-- 4 Illuminated DDR Arrow Pads (N / S / E / W) around center ring
	local arrowDefs = {
		{ Name = "ArrowF", Ang = 0, Col = PALETTE.RubyGlow },
		{ Name = "ArrowB", Ang = 180, Col = PALETTE.CyanGlow },
		{ Name = "ArrowL", Ang = 90, Col = PALETTE.LimeGlow },
		{ Name = "ArrowR", Ang = -90, Col = PALETTE.MagentaGlow },
	}
	for _, arr in arrowDefs do
		local tileCf = originCf
			* CFrame.Angles(0, math.rad(arr.Ang), 0)
			* CFrame.new(0, 0.88, -4.65)
		makePart({
			Name = "Vip" .. arr.Name .. "_Tile",
			Size = Vector3.new(2.25, 0.14, 2.25),
			CFrame = tileCf,
			Color = PALETTE.ObsidianDark,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
		makePart({
			Name = "Vip" .. arr.Name .. "_Left",
			Size = Vector3.new(0.32, 0.16, 1.05),
			CFrame = tileCf * CFrame.new(-0.34, 0.04, 0.05) * CFrame.Angles(0, math.rad(-38), 0),
			Color = arr.Col,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
		makePart({
			Name = "Vip" .. arr.Name .. "_Right",
			Size = Vector3.new(0.32, 0.16, 1.05),
			CFrame = tileCf * CFrame.new(0.34, 0.04, 0.05) * CFrame.Angles(0, math.rad(38), 0),
			Color = arr.Col,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end

	-- Twin Rear-Corner Golden VIP Subwoofer Speaker Towers
	for _, side in { -1, 1 } do
		local spkCf = originCf
			* CFrame.new(side * 5.6, 0, 5.2)
			* CFrame.Angles(0, math.rad(side * -24), 0)
		makePart({
			Name = "VipSpeakerCabinet_" .. tostring(side),
			Size = Vector3.new(2.5, 5.2, 2.1),
			CFrame = spkCf * CFrame.new(0, 2.95, 0),
			Color = PALETTE.ObsidianDark,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = parent,
		})
		makePart({
			Name = "VipSpeakerGoldCap_" .. tostring(side),
			Size = Vector3.new(2.7, 0.36, 2.3),
			CFrame = spkCf * CFrame.new(0, 5.68, 0),
			Color = PALETTE.GoldRoyal,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = parent,
		})
		makePart({
			Name = "VipSpeakerEqBar_" .. tostring(side),
			Size = Vector3.new(2.1, 0.34, 0.45),
			CFrame = spkCf * CFrame.new(0, 6.02, -0.6),
			Color = PALETTE.GoldGlow,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
		-- Lower Subwoofer + Upper Tweeter facing -Z (front of stage)
		for _, cone in
			{
				{ Y = 2.0, Diam = 1.75, Col = PALETTE.RubyGlow },
				{ Y = 4.15, Diam = 1.25, Col = PALETTE.GoldGlow },
			}
		do
			makePart({
				Name = "VipSpeakerRing",
				Size = Vector3.new(0.24, cone.Diam, cone.Diam),
				CFrame = spkCf * CFrame.new(0, cone.Y, -1.04) * CFrame.Angles(0, math.rad(90), 0),
				Color = cone.Col,
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = parent,
			})
			makePart({
				Name = "VipSpeakerCone",
				Size = Vector3.new(0.28, cone.Diam * 0.56, cone.Diam * 0.56),
				CFrame = spkCf * CFrame.new(0, cone.Y, -1.08) * CFrame.Angles(0, math.rad(90), 0),
				Color = PALETTE.Obsidian,
				Material = Enum.Material.SmoothPlastic,
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
		end
	end

	-- Twin Front-Corner Angled VIP Stage Spotlights
	for _, side in { -1, 1 } do
		local spotCf = originCf
			* CFrame.new(side * 6.0, 0.9, -4.8)
			* CFrame.Angles(math.rad(28), math.rad(side * 38), 0)
		makePart({
			Name = "VipStageSpotBody_" .. tostring(side),
			Size = Vector3.new(1.15, 0.95, 1.45),
			CFrame = spotCf,
			Color = PALETTE.GoldRoyal,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = parent,
		})
		makePart({
			Name = "VipStageSpotLens_" .. tostring(side),
			Size = Vector3.new(0.85, 0.7, 0.16),
			CFrame = spotCf * CFrame.new(0, 0, 0.74),
			Color = PALETTE.GoldGlow,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end

	return vipPad
end

-- 1. Starter Pack pedestal with the 3D showcase egg
local function buildStarterPackPedestal(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "StarterPackPedestal"
	m.Parent = parent

	-- Floor cyan aura ring + stepped marble/gold circular base
	makePart({
		Name = "FloorGlowRing",
		Size = Vector3.new(0.22, 14.2, 14.2),
		CFrame = cf * CFrame.new(0, 0.11, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.CyanGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})
	makePart({
		Name = "BaseRing",
		Size = Vector3.new(1.1, 13.4, 13.4),
		CFrame = cf * CFrame.new(0, 0.55, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.Marble,
		Material = Enum.Material.Marble,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	makePart({
		Name = "GoldTrim",
		Size = Vector3.new(0.42, 13.85, 13.85),
		CFrame = cf * CFrame.new(0, 1.18, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	makePart({
		Name = "MidStep",
		Size = Vector3.new(0.9, 10.6, 10.6),
		CFrame = cf * CFrame.new(0, 1.72, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.Obsidian,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	local plinth = makePart({
		Name = "TopPlinth",
		Size = Vector3.new(1.4, 8.2, 8.2),
		CFrame = cf * CFrame.new(0, 2.75, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.ObsidianDark,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	makePart({
		Name = "PlinthGoldRim",
		Size = Vector3.new(0.32, 8.65, 8.65),
		CFrame = cf * CFrame.new(0, 3.38, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = m,
	})
	-- ShowcaseAnchor preserved for LobbyConversionController rotating 3D egg showcase!
	local glowDisc = makePart({
		Name = "ShowcaseAnchor",
		Size = Vector3.new(0.3, 6.4, 6.4),
		CFrame = cf * CFrame.new(0, 3.55, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.CyanGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CastShadow = false,
		Parent = m,
	})
	m.PrimaryPart = plinth

	-- Angled Front Offer Kiosk Console facing Spawn
	local consoleCf = cf * CFrame.new(0, 2.1, -5.85) * CFrame.Angles(math.rad(-24), 0, 0)
	makePart({
		Name = "StarterConsoleHousing",
		Size = Vector3.new(3.8, 2.2, 1.15),
		CFrame = consoleCf,
		Color = PALETTE.ObsidianDark,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = m,
	})
	makePart({
		Name = "StarterConsoleBorder",
		Size = Vector3.new(4.05, 2.42, 0.3),
		CFrame = consoleCf * CFrame.new(0, 0, -0.45),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = m,
	})
	makePart({
		Name = "StarterConsoleScreen",
		Size = Vector3.new(3.2, 1.05, 0.14),
		CFrame = consoleCf * CFrame.new(0, 0.34, -0.62),
		Color = PALETTE.LimeGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})
	for b = 1, 3 do
		makePart({
			Name = "StarterConsoleLED_" .. tostring(b),
			Size = Vector3.new(0.7, 0.28, 0.14),
			CFrame = consoleCf * CFrame.new((b - 2) * 0.95, -0.58, -0.62),
			Color = if b == 2 then PALETTE.GoldGlow else PALETTE.CyanGlow,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
	end

	-- 4 Sculpted Corner Buttress Pillars with Glowing Diamond Beacons & Inward Braces
	for _, deg in { 45, 135, 225, 315 } do
		local pCf = cf * CFrame.Angles(0, math.rad(deg), 0)
		makePart({
			Name = "CornerPillarFoot_" .. tostring(deg),
			Size = Vector3.new(1.85, 1.1, 1.85),
			CFrame = pCf * CFrame.new(0, 1.65, 5.2),
			Color = PALETTE.Obsidian,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = m,
		})
		makePart({
			Name = "CornerObelisk_" .. tostring(deg),
			Size = Vector3.new(1.15, 4.8, 1.15),
			CFrame = pCf * CFrame.new(0, 4.2, 5.2),
			Color = PALETTE.GoldRoyal,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = m,
		})
		makePart({
			Name = "CornerEnergyStrip_" .. tostring(deg),
			Size = Vector3.new(0.28, 3.8, 0.28),
			CFrame = pCf * CFrame.new(0, 4.2, 4.65),
			Color = PALETTE.CyanGlow,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
		makePart({
			Name = "CornerInwardFin_" .. tostring(deg),
			Size = Vector3.new(0.45, 0.65, 1.8),
			CFrame = pCf * CFrame.new(0, 6.25, 4.4) * CFrame.Angles(math.rad(-22), 0, 0),
			Color = PALETTE.GoldDeep,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = m,
		})
		makePart({
			Name = "ObeliskTip_" .. tostring(deg),
			Size = Vector3.new(1.1, 1.1, 1.1),
			CFrame = pCf * CFrame.new(0, 7.2, 5.2) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
			Color = PALETTE.LimeGlow,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
			Parent = m,
		})
	end

	-- Floating Octagonal Golden Halo Crown Ring framing the 3D Showcase Egg
	for i = 0, 7 do
		local ang = math.rad(i * 45)
		local segCf = cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, 8.6, 4.5)
		makePart({
			Name = "HaloCrownSeg_" .. tostring(i),
			Size = Vector3.new(3.55, 0.36, 0.42),
			CFrame = segCf,
			Color = if i % 2 == 0 then PALETTE.GoldGlow else PALETTE.GoldRoyal,
			Material = if i % 2 == 0 then Enum.Material.Neon else Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
	end

	addPrompt(
		glowDisc,
		"StarterPackPrompt",
		"Buy Starter Pack (99 R$)",
		"75% OFF — Brainrot + Festive Eggs + $2.5K",
		Enum.KeyCode.E,
		15
	)
	CollectionService:AddTag(m, "StarterPackPedestal")
end

-- 2. Server Boost totem
local function buildServerBoostTotem(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "ServerBoostTotem"
	m.Parent = parent

	-- Floor radiant ring + tiered octagonal cyber-temple base
	makePart({
		Name = "TotemFloorAura",
		Size = Vector3.new(0.24, 14.4, 14.4),
		CFrame = cf * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})
	local base = makePart({
		Name = "TotemBase",
		Size = Vector3.new(11.4, 2.0, 11.4),
		CFrame = cf * CFrame.new(0, 1.0, 0),
		Color = PALETTE.Obsidian,
		Material = Enum.Material.Metal,
		Parent = m,
	})
	makePart({
		Name = "TotemBaseDiag",
		Size = Vector3.new(11.4, 1.95, 11.4),
		CFrame = cf * CFrame.new(0, 1.0, 0) * CFrame.Angles(0, math.rad(45), 0),
		Color = PALETTE.ObsidianDark,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = m,
	})
	makePart({
		Name = "TotemStepTier",
		Size = Vector3.new(8.2, 1.4, 8.2),
		CFrame = cf * CFrame.new(0, 2.55, 0),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Parent = m,
	})

	-- Dual Angled Front Control Consoles (Left = 2x LUCK Cyan, Right = 2x CASH Gold)
	for _, spec in
		{
			{ X = -3.4, Col = PALETTE.CyanGlow, Name = "LuckConsole" },
			{ X = 3.4, Col = PALETTE.GoldGlow, Name = "CashConsole" },
		}
	do
		local cCf = cf
			* CFrame.new(spec.X, 2.8, -5.6)
			* CFrame.Angles(math.rad(-22), math.rad(if spec.X < 0 then 14 else -14), 0)
		makePart({
			Name = spec.Name .. "_Body",
			Size = Vector3.new(2.8, 2.1, 1.15),
			CFrame = cCf,
			Color = PALETTE.ObsidianDark,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = m,
		})
		makePart({
			Name = spec.Name .. "_Screen",
			Size = Vector3.new(2.25, 1.15, 0.14),
			CFrame = cCf * CFrame.new(0, 0.25, -0.58),
			Color = spec.Col,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
		makePart({
			Name = spec.Name .. "_Ped",
			Size = Vector3.new(1.3, 2.2, 1.1),
			CFrame = cf * CFrame.new(spec.X, 1.1, -5.3),
			Color = PALETTE.Obsidian,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = m,
		})
	end

	-- Armored Central Spire + 4 Vertical Neon Power Conduits
	makePart({
		Name = "TotemShaft",
		Size = Vector3.new(4.8, 13.8, 4.8),
		CFrame = cf * CFrame.new(0, 10.0, 0),
		Color = PALETTE.Obsidian,
		Material = Enum.Material.Metal,
		Parent = m,
	})
	local core = makePart({
		Name = "TotemCore",
		Size = Vector3.new(2.6, 15.6, 2.6),
		CFrame = cf * CFrame.new(0, 10.8, 0),
		Color = PALETTE.CyanGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = m,
	})
	for _, deg in { 45, 135, 225, 315 } do
		local rCf = cf * CFrame.Angles(0, math.rad(deg), 0)
		makePart({
			Name = "TotemConduit_" .. tostring(deg),
			Size = Vector3.new(0.55, 13.4, 0.55),
			CFrame = rCf * CFrame.new(0, 10.0, 3.25),
			Color = PALETTE.CyanGlow,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
		makePart({
			Name = "TotemRib_" .. tostring(deg),
			Size = Vector3.new(0.95, 13.9, 0.75),
			CFrame = rCf * CFrame.new(0, 10.0, 2.85),
			Color = PALETTE.GoldDeep,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = m,
		})
	end

	-- 3 Tiered Gilded Energy Collar Rings with Glowing Corner Rune Nodes
	for idx, ry in { 5.8, 10.2, 14.6 } do
		makePart({
			Name = "TotemRing_" .. tostring(idx),
			Size = Vector3.new(7.4 - idx * 0.45, 0.9, 7.4 - idx * 0.45),
			CFrame = cf * CFrame.new(0, ry, 0),
			Color = if idx == 2 then PALETTE.GoldGlow else PALETTE.GoldRoyal,
			Material = if idx == 2 then Enum.Material.Neon else Enum.Material.Metal,
			CanCollide = false,
			Parent = m,
		})
		for _, deg in { 0, 90, 180, 270 } do
			local nCf = cf * CFrame.Angles(0, math.rad(deg), 0)
			makePart({
				Name = "TotemRuneNode",
				Size = Vector3.new(0.75, 0.75, 0.75),
				CFrame = nCf * CFrame.new(0, ry, 3.85 - idx * 0.2),
				Color = if idx == 2 then PALETTE.LimeGlow else PALETTE.CyanGlow,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = m,
			})
		end
	end

	-- Articulated Multi-Feather Golden Lightning Wings (3 layered plumes per side!)
	for _, sx in { -1, 1 } do
		for fIdx, feather in
			{
				{ X = 4.6, Y = 12.6, W = 5.4, H = 1.65, Roll = 28, Col = PALETTE.LimeGlow },
				{ X = 5.2, Y = 10.2, W = 6.2, H = 1.65, Roll = 18, Col = PALETTE.CyanGlow },
				{ X = 4.4, Y = 7.8, W = 4.8, H = 1.5, Roll = 10, Col = PALETTE.GoldGlow },
			}
		do
			local wCf = cf
				* CFrame.new(sx * feather.X, feather.Y, 0.35)
				* CFrame.Angles(0, 0, math.rad(sx * feather.Roll))
			makePart({
				Name = "TotemWingFeather_" .. tostring(sx) .. "_" .. tostring(fIdx),
				Size = Vector3.new(feather.W, feather.H, 0.85),
				CFrame = wCf,
				Color = PALETTE.GoldRoyal,
				Material = Enum.Material.Metal,
				CanCollide = false,
				Parent = m,
			})
			makePart({
				Name = "TotemWingCore_" .. tostring(sx) .. "_" .. tostring(fIdx),
				Size = Vector3.new(feather.W - 1.1, feather.H * 0.45, 1.05),
				CFrame = wCf,
				Color = feather.Col,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = m,
			})
		end
	end

	-- Crown Prong Cradle + Floating Twin-Diamond Apex Crystal & Orbit Ring
	for _, deg in { 45, 135, 225, 315 } do
		local pCf = cf * CFrame.Angles(0, math.rad(deg), 0)
		makePart({
			Name = "ApexProng_" .. tostring(deg),
			Size = Vector3.new(0.7, 3.2, 0.7),
			CFrame = pCf * CFrame.new(0, 17.6, 2.3) * CFrame.Angles(math.rad(-22), 0, 0),
			Color = PALETTE.GoldRoyal,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = m,
		})
	end
	makePart({
		Name = "ApexCrystal",
		Size = Vector3.new(3.8, 3.8, 3.8),
		CFrame = cf * CFrame.new(0, 20.0, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = m,
	})
	makePart({
		Name = "ApexCrystalInner",
		Size = Vector3.new(2.2, 5.4, 2.2),
		CFrame = cf * CFrame.new(0, 20.0, 0) * CFrame.Angles(0, math.rad(45), 0),
		Color = PALETTE.CyanGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})
	makePart({
		Name = "ApexHalo",
		Size = Vector3.new(0.28, 7.6, 7.6),
		CFrame = cf * CFrame.new(0, 20.0, 0) * CFrame.Angles(math.rad(18), 0, math.rad(90)),
		Color = PALETTE.LimeGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		Transparency = 0.25,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})
	m.PrimaryPart = base

	addPrompt(
		base,
		"BoostLuckPrompt",
		"Gift 2x Server Luck (99 R$)",
		"15m Server-Wide Egg Luck + Shoutout",
		Enum.KeyCode.E,
		16
	)
	addPrompt(
		core,
		"BoostCashPrompt",
		"Gift 2x Server Cash (149 R$)",
		"15m Server-Wide Pet Cash + Fireworks",
		Enum.KeyCode.F,
		16,
		Enum.KeyCode.ButtonR1
	)
	CollectionService:AddTag(m, "ServerBoostTotem")
end

-- 3. VIP Golden Lounge
local function buildVipGoldenLounge(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "VipGoldenLounge"
	m.Parent = parent

	-- The lounge is laid out with its entrance towards -X
	local frame = cf * CFrame.Angles(0, math.rad(-90), 0)
	local archX = -19

	-- Stepped gold & white marble patio
	makePart({
		Name = "VipGoldBorder",
		Size = Vector3.new(41.2, 0.36, 39.2),
		CFrame = frame * CFrame.new(0, 0.18, 0),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = m,
	})
	local patio = makePart({
		Name = "VipPatioFloor",
		Size = Vector3.new(38.6, 0.56, 36.6),
		CFrame = frame * CFrame.new(0, 0.28, 0),
		Color = PALETTE.Marble,
		Material = Enum.Material.Marble,
		Parent = m,
	})
	-- Subtle golden perimeter floor inlay + plush Red Carpet Runner from entrance!
	makePart({
		Name = "VipFloorNeonTrim",
		Size = Vector3.new(39.4, 0.18, 37.4),
		CFrame = frame * CFrame.new(0, 0.44, 0),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})
	makePart({
		Name = "VipRedCarpetGoldEdge",
		Size = Vector3.new(26.0, 0.12, 9.6),
		CFrame = frame * CFrame.new(-10.5, 0.58, 0),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		Parent = m,
	})
	makePart({
		Name = "VipRedCarpet",
		Size = Vector3.new(25.8, 0.16, 8.2),
		CFrame = frame * CFrame.new(-10.5, 0.61, 0),
		Color = PALETTE.Crimson,
		Material = Enum.Material.Fabric,
		CanCollide = false,
		CanQuery = false,
		Parent = m,
	})
	m.PrimaryPart = patio

	-- Royal golden archway over the entrance
	for _, sz in { -1, 1 } do
		local colZ = sz * 8.4
		-- Stepped column pedestal
		makePart({
			Name = "ArchPillarPedestal",
			Size = Vector3.new(4.8, 1.8, 4.8),
			CFrame = frame * CFrame.new(archX, 1.15, colZ),
			Color = PALETTE.Obsidian,
			Material = Enum.Material.Metal,
			Parent = m,
		})
		makePart({
			Name = "ArchPillarPedTrim",
			Size = Vector3.new(5.1, 0.45, 5.1),
			CFrame = frame * CFrame.new(archX, 2.2, colZ),
			Color = PALETTE.GoldRoyal,
			Material = Enum.Material.Metal,
			Parent = m,
		})
		-- Fluted cylindrical marble column + gold collars + vertical neon light strip
		makePart({
			Name = "ArchPillar",
			Size = Vector3.new(12.2, 3.3, 3.3),
			CFrame = frame * CFrame.new(archX, 8.45, colZ) * CFrame.Angles(0, 0, math.rad(90)),
			Color = PALETTE.Marble,
			Material = Enum.Material.Marble,
			Shape = Enum.PartType.Cylinder,
			Parent = m,
		})
		for _, ry in { 5.2, 8.6, 12.0 } do
			makePart({
				Name = "ArchPillarBand",
				Size = Vector3.new(0.42, 3.65, 3.65),
				CFrame = frame * CFrame.new(archX, ry, colZ) * CFrame.Angles(0, 0, math.rad(90)),
				Color = PALETTE.GoldRoyal,
				Material = Enum.Material.Metal,
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
				Parent = m,
			})
		end
		makePart({
			Name = "ArchPillarGlow",
			Size = Vector3.new(0.32, 11.0, 0.45),
			CFrame = frame * CFrame.new(archX - 1.65, 8.45, colZ),
			Color = PALETTE.GoldGlow,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
		-- Ornate column capital
		makePart({
			Name = "ArchPillarGold",
			Size = Vector3.new(4.4, 1.35, 4.4),
			CFrame = frame * CFrame.new(archX, 14.8, colZ),
			Color = PALETTE.GoldRoyal,
			Material = Enum.Material.Metal,
			Parent = m,
		})
		-- Glowing Royal Golden Brazier Flame atop outer pilaster extension
		makePart({
			Name = "ArchBrazierBowl",
			Size = Vector3.new(1.1, 2.2, 2.2),
			CFrame = frame
				* CFrame.new(archX, 18.0, colZ + sz * 1.4)
				* CFrame.Angles(0, 0, math.rad(90)),
			Color = PALETTE.GoldDeep,
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = m,
		})
		makePart({
			Name = "ArchBrazierFlame",
			Size = Vector3.new(1.35, 1.65, 1.35),
			CFrame = frame
				* CFrame.new(archX, 19.25, colZ + sz * 1.4)
				* CFrame.Angles(math.rad(45), math.rad(45), 0),
			Color = PALETTE.GoldGlow,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
	end

	-- Multi-Tiered Royal Arch Lintel with Crimson Velvet Fascia & Gold Studs
	makePart({
		Name = "ArchBeam",
		Size = Vector3.new(3.8, 3.1, 22.8),
		CFrame = frame * CFrame.new(archX, 16.6, 0),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Parent = m,
	})
	makePart({
		Name = "ArchCorniceTop",
		Size = Vector3.new(4.4, 0.72, 24.0),
		CFrame = frame * CFrame.new(archX, 18.4, 0),
		Color = PALETTE.Obsidian,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = m,
	})
	makePart({
		Name = "ArchCrimsonInlay",
		Size = Vector3.new(4.05, 1.65, 17.6),
		CFrame = frame * CFrame.new(archX, 16.6, 0),
		Color = PALETTE.Crimson,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = m,
	})
	for idx = -3, 3 do
		makePart({
			Name = "ArchMarqueeBulb_" .. tostring(idx),
			Size = Vector3.new(0.45, 0.45, 0.45),
			CFrame = frame * CFrame.new(archX - 2.02, 17.75, idx * 2.4),
			Color = PALETTE.GoldGlow,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
	end

	-- Sculptural 5-Point 3D Golden Royal Crown with Ruby & Emerald Jewels atop the Arch!
	local crownBaseY = 19.35
	makePart({
		Name = "ArchCrown",
		Size = Vector3.new(2.2, 1.45, 6.2),
		CFrame = frame * CFrame.new(archX, crownBaseY, 0),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = m,
	})
	makePart({
		Name = "CrownVelvetCore",
		Size = Vector3.new(1.5, 1.9, 4.8),
		CFrame = frame * CFrame.new(archX, crownBaseY + 1.0, 0),
		Color = PALETTE.Crimson,
		Material = Enum.Material.Fabric,
		CanCollide = false,
		Parent = m,
	})
	for _, pt in
		{
			{ Z = -2.4, H = 2.1, Tilt = -14, GemCol = PALETTE.SapphireGlow },
			{ Z = -1.2, H = 2.6, Tilt = -7, GemCol = PALETTE.LimeGlow },
			{ Z = 0, H = 3.2, Tilt = 0, GemCol = PALETTE.RubyGlow },
			{ Z = 1.2, H = 2.6, Tilt = 7, GemCol = PALETTE.LimeGlow },
			{ Z = 2.4, H = 2.1, Tilt = 14, GemCol = PALETTE.SapphireGlow },
		}
	do
		makePart({
			Name = "CrownSpike",
			Size = Vector3.new(1.4, pt.H, 0.95),
			CFrame = frame
				* CFrame.new(archX, crownBaseY + 0.6 + pt.H * 0.5, pt.Z)
				* CFrame.Angles(math.rad(pt.Tilt), 0, 0),
			Color = PALETTE.GoldGlow,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
			Parent = m,
		})
		makePart({
			Name = "CrownJewel",
			Size = Vector3.new(0.68, 0.68, 0.68),
			CFrame = frame * CFrame.new(archX - 0.9, crownBaseY, pt.Z),
			Color = pt.GemCol,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
		makePart({
			Name = "CrownTipOrb",
			Size = Vector3.new(0.65, 0.65, 0.65),
			CFrame = frame * CFrame.new(archX, crownBaseY + 0.8 + pt.H, pt.Z),
			Color = PALETTE.GoldGlow,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
	end

	-- Translucent Golden VIP Gate Barrier (VipLoungeService listens to VipGateBarrier tag + VipGatePrompt!)
	local barrier = makePart({
		Name = "VipGateBarrier",
		Size = Vector3.new(1.4, 14.2, 13.6),
		CFrame = frame * CFrame.new(archX, 7.1, 0),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.ForceField,
		Transparency = 0.45,
		CanCollide = false,
		CastShadow = false,
		Parent = m,
	})
	CollectionService:AddTag(barrier, "VipGateBarrier")
	addPrompt(
		barrier,
		"VipGatePrompt",
		"Enter / Unlock VIP Crown",
		"VIP Golden Lounge (1.5x Cash & Power + 3x VIP Pad!)",
		Enum.KeyCode.E,
		14
	)

	-- Brass stanchions with velvet ropes around the patio, from one arch pillar to the other
	local corners = {
		Vector3.new(archX, 0, -10.6),
		Vector3.new(-18.5, 0, -17.8),
		Vector3.new(18.5, 0, -17.8),
		Vector3.new(18.5, 0, 17.8),
		Vector3.new(-18.5, 0, 17.8),
		Vector3.new(archX, 0, 10.6),
	}
	local function buildPost(at: Vector3)
		local postCf = frame * CFrame.new(at)
		makePart({
			Name = "VipRopePostBase",
			Size = Vector3.new(0.28, 1.35, 1.35),
			CFrame = postCf * CFrame.new(0, 0.68, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = PALETTE.GoldDeep,
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			CanQuery = false,
			Parent = m,
		})
		makePart({
			Name = "VipRopePost",
			Size = Vector3.new(3.2, 0.36, 0.36),
			CFrame = postCf * CFrame.new(0, 2.25, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = PALETTE.GoldRoyal,
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			CanQuery = false,
			Parent = m,
		})
		makePart({
			Name = "VipRopeFinial",
			Size = Vector3.new(0.68, 0.68, 0.68),
			CFrame = postCf * CFrame.new(0, 4.05, 0),
			Color = PALETTE.GoldGlow,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
	end
	for index = 1, #corners - 1 do
		local pStart, pEnd = corners[index], corners[index + 1]
		local length = (pEnd - pStart).Magnitude
		local sideCf = frame * CFrame.lookAt((pStart + pEnd) / 2, pEnd)
		-- Invisible fence so nobody jumps over the ropes
		makePart({
			Name = "VipRopeGuard",
			Size = Vector3.new(1.2, 10.0, length),
			CFrame = sideCf * CFrame.new(0, 5.2, 0),
			Color = PALETTE.Crimson,
			Transparency = 1,
			CanCollide = true,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
		for _, ropeY in { 2.0, 3.15 } do
			makePart({
				Name = "VipRope",
				Size = Vector3.new(length, 0.34, 0.34),
				CFrame = sideCf * CFrame.new(0, ropeY, 0) * CFrame.Angles(0, math.rad(90), 0),
				Color = PALETTE.Crimson,
				Material = Enum.Material.Fabric,
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
				CanQuery = false,
				Parent = m,
			})
		end
		-- The next side starts with this side's last post
		local segments = math.max(2, math.floor(length / 6.2 + 0.5))
		for i = if index == 1 then 0 else 1, segments do
			buildPost(pStart:Lerp(pEnd, i / segments))
		end
	end

	-- Inside: the VIP chest, facing the entrance
	local chestCf = frame * CFrame.new(7, 0.56, -8.5) * CFrame.Angles(0, math.rad(90), 0)
	makePart({
		Name = "VipChestAura",
		Size = Vector3.new(0.2, 10.2, 10.2),
		CFrame = chestCf * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})
	makePart({
		Name = "VipChestDais",
		Size = Vector3.new(0.75, 9.2, 9.2),
		CFrame = chestCf * CFrame.new(0, 0.38, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.Obsidian,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	local vipChest = makePart({
		Name = "VipChestBody",
		Size = Vector3.new(6.2, 3.0, 4.0),
		CFrame = chestCf * CFrame.new(0, 2.25, 0),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Parent = m,
	})
	-- Crimson velvet side panels & heavy dark-gold strap bands
	makePart({
		Name = "VipChestVelvetInlay",
		Size = Vector3.new(5.2, 2.1, 4.18),
		CFrame = chestCf * CFrame.new(0, 2.25, 0),
		Color = PALETTE.CrimsonDark,
		Material = Enum.Material.Fabric,
		CanCollide = false,
		Parent = m,
	})
	for _, bx in { -2.2, 0, 2.2 } do
		makePart({
			Name = "VipChestBand",
			Size = Vector3.new(0.55, 3.15, 4.3),
			CFrame = chestCf * CFrame.new(bx, 2.25, 0),
			Color = PALETTE.GoldGlow,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = m,
		})
	end
	-- Domed barrel chest lid
	makePart({
		Name = "VipChestLid",
		Size = Vector3.new(6.4, 3.9, 3.9),
		CFrame = chestCf * CFrame.new(0, 3.85, 0),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = m,
	})
	makePart({
		Name = "VipChestLidGlow",
		Size = Vector3.new(6.55, 0.45, 4.25),
		CFrame = chestCf * CFrame.new(0, 3.78, 0),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})
	-- Front ornate lockplate + glowing ruby clasp
	makePart({
		Name = "VipChestLockPlate",
		Size = Vector3.new(1.35, 1.55, 0.35),
		CFrame = chestCf * CFrame.new(0, 3.35, -2.18),
		Color = PALETTE.ObsidianDark,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = m,
	})
	makePart({
		Name = "VipChestRubyClasp",
		Size = Vector3.new(0.85, 0.85, 0.85),
		CFrame = chestCf * CFrame.new(0, 3.4, -2.35) * CFrame.Angles(0, 0, math.rad(45)),
		Color = PALETTE.RubyGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})
	-- Gleaming gold coin stacks & gems scattered on the dais
	for idx, pile in
		{
			{ Pos = Vector3.new(-3.4, 1.05, -1.6), H = 0.65, Col = PALETTE.GoldGlow },
			{ Pos = Vector3.new(-2.8, 0.95, -2.4), H = 0.45, Col = PALETTE.GoldRoyal },
			{ Pos = Vector3.new(3.3, 1.15, -1.4), H = 0.85, Col = PALETTE.GoldGlow },
			{ Pos = Vector3.new(2.7, 0.95, -2.3), H = 0.45, Col = PALETTE.RubyGlow },
		}
	do
		makePart({
			Name = "VipCoinStack_" .. tostring(idx),
			Size = Vector3.new(pile.H, 0.95, 0.95),
			CFrame = chestCf * CFrame.new(pile.Pos) * CFrame.Angles(0, 0, math.rad(90)),
			Color = pile.Col,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
	end
	CollectionService:AddTag(vipChest, "VipDailyChest")
	addPrompt(
		vipChest,
		"VipChestPrompt",
		"Claim VIP Chest",
		"VIP Bonus Cash + 5m 2x Heat (15m cooldown)",
		Enum.KeyCode.E,
		14
	)
	createFloatingTitle(vipChest, 5, "VIP CHEST", "Free every 15 minutes", PALETTE.GoldGlow)

	-- Inside: the 3x dance stage, facing the entrance
	local padCf = frame * CFrame.new(4.5, 0.56, 7.5) * CFrame.Angles(0, math.rad(90), 0)
	local vipPad = buildDeluxeVipDanceStage(m, padCf)
	CollectionService:AddTag(vipPad, "VipDancePad")
	createFloatingTitle(vipPad, 6.2, "VIP DANCE PAD", "3x Jump Power", PALETTE.GoldGlow)
end

-- 4. Pet Fuse machine
local function buildPetFuseMachine(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "PetFuseMachine"
	m.Parent = parent

	-- Floor magenta/cyan neon aura + stepped industrial sci-fi reactor platform
	makePart({
		Name = "FuseFloorAura",
		Size = Vector3.new(19.6, 0.24, 12.6),
		CFrame = cf * CFrame.new(0, 0.12, 0),
		Color = PALETTE.MagentaGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})
	local base = makePart({
		Name = "FuseBase",
		Size = Vector3.new(18.6, 1.9, 11.4),
		CFrame = cf * CFrame.new(0, 0.95, 0),
		Color = PALETTE.PurpleDeep,
		Material = Enum.Material.SmoothPlastic,
		Parent = m,
	})
	makePart({
		Name = "FuseTrim",
		Size = Vector3.new(17.8, 0.38, 10.6),
		CFrame = cf * CFrame.new(0, 2.02, 0),
		Color = PALETTE.CyanGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})
	makePart({
		Name = "FuseCenterPlinth",
		Size = Vector3.new(1.2, 8.8, 8.8),
		CFrame = cf * CFrame.new(0, 2.7, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.Marble,
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	makePart({
		Name = "FuseChamberNest",
		Size = Vector3.new(0.32, 5.4, 5.4),
		CFrame = cf * CFrame.new(0, 3.38, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})

	-- Central Crystal Fusion Chamber + Swirling Plasma Core + 4 Armored Containment Ribs
	local glass = makePart({
		Name = "FusionChamber",
		Size = Vector3.new(7.4, 6.6, 6.6),
		CFrame = cf * CFrame.new(0, 7.1, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(168, 242, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.62,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	-- A solid back makes the glass and neon readable against the boards and the launch terrace
	makePart({
		Name = "FuseBackPanel",
		Size = Vector3.new(17.8, 9.4, 0.7),
		CFrame = cf * CFrame.new(0, 6.6, 4.9),
		Color = PALETTE.PurpleNight,
		CanCollide = false,
		Parent = m,
	})
	local plasma = makePart({
		Name = "FusionPlasmaCore",
		Size = Vector3.new(2.6, 2.6, 2.6),
		CFrame = cf * CFrame.new(0, 7.1, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0),
		Color = PALETTE.MagentaGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 190, 245)
	glow.Brightness = 1
	glow.Range = 18
	glow.Parent = plasma
	for _, deg in { 45, 135, 225, 315 } do
		local rCf = cf * CFrame.Angles(0, math.rad(deg), 0)
		makePart({
			Name = "FuseRib_" .. tostring(deg),
			Size = Vector3.new(0.68, 7.8, 0.85),
			CFrame = rCf * CFrame.new(0, 7.1, 3.65),
			Color = PALETTE.Marble,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Parent = m,
		})
		makePart({
			Name = "FuseRibGlow_" .. tostring(deg),
			Size = Vector3.new(0.24, 6.8, 0.24),
			CFrame = rCf * CFrame.new(0, 7.1, 3.3),
			Color = PALETTE.CyanGlow,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
	end

	-- Dual Flanking Input Capsules (Left = GOLDEN 2.5x Pod, Right = RAINBOW 5.0x Pod) + Overhead Feed Pipes!
	for _, pod in
		{
			{
				X = -6.6,
				CoreCol = PALETTE.GoldGlow,
				TrimCol = PALETTE.GoldRoyal,
				Name = "GoldenPod",
			},
			{
				X = 6.6,
				CoreCol = PALETTE.MagentaGlow,
				TrimCol = PALETTE.CyanGlow,
				Name = "RainbowPod",
			},
		}
	do
		makePart({
			Name = pod.Name .. "_Base",
			Size = Vector3.new(1.1, 4.4, 4.4),
			CFrame = cf * CFrame.new(pod.X, 2.65, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = PALETTE.Marble,
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = m,
		})
		makePart({
			Name = pod.Name .. "_Glass",
			Size = Vector3.new(4.6, 3.4, 3.4),
			CFrame = cf * CFrame.new(pod.X, 5.45, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(185, 244, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.58,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = m,
		})
		makePart({
			Name = pod.Name .. "_Core",
			Size = Vector3.new(3.8, 1.85, 1.85),
			CFrame = cf * CFrame.new(pod.X, 5.45, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = pod.CoreCol,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
		makePart({
			Name = pod.Name .. "_Cap",
			Size = Vector3.new(0.85, 4.1, 4.1),
			CFrame = cf * CFrame.new(pod.X, 8.1, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = pod.TrimCol,
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = m,
		})
		-- Vertical riser + horizontal elbow conduit feeding into the central reactor crown
		makePart({
			Name = pod.Name .. "_PipeUp",
			Size = Vector3.new(3.2, 0.9, 0.9),
			CFrame = cf * CFrame.new(pod.X, 9.9, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = PALETTE.GoldDeep,
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = m,
		})
		makePart({
			Name = pod.Name .. "_PipeElbow",
			Size = Vector3.new(1.35, 1.35, 1.35),
			CFrame = cf * CFrame.new(pod.X, 11.4, 0),
			Color = pod.CoreCol,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
		makePart({
			Name = pod.Name .. "_PipeCross",
			Size = Vector3.new(math.abs(pod.X) - 2.6, 0.85, 0.85),
			CFrame = cf * CFrame.new(pod.X * 0.5 + (if pod.X < 0 then 1.2 else -1.2), 11.4, 0),
			Color = PALETTE.GoldRoyal,
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = m,
		})
	end

	-- Angled Front Control Terminal with Rainbow Fusion Meter LEDs
	local termCf = cf * CFrame.new(0, 2.55, -5.25) * CFrame.Angles(math.rad(-22), 0, 0)
	makePart({
		Name = "FuseConsoleHousing",
		Size = Vector3.new(4.8, 2.25, 1.15),
		CFrame = termCf,
		Color = PALETTE.ObsidianDark,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = m,
	})
	makePart({
		Name = "FuseConsoleScreen",
		Size = Vector3.new(4.1, 1.0, 0.14),
		CFrame = termCf * CFrame.new(0, 0.35, -0.58),
		Color = PALETTE.CyanGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})
	local meterCols = {
		PALETTE.RubyGlow,
		PALETTE.OrangeGlow,
		PALETTE.GoldGlow,
		PALETTE.LimeGlow,
		PALETTE.MagentaGlow,
	}
	for i = 1, 5 do
		makePart({
			Name = "FuseMeterLED_" .. tostring(i),
			Size = Vector3.new(0.62, 0.32, 0.14),
			CFrame = termCf * CFrame.new((i - 3) * 0.78, -0.52, -0.58),
			Color = meterCols[i],
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
	end

	-- Heavy Multi-Tier Reactor Crown Cap + Floating Ringed Prismatic Fusion Orb
	makePart({
		Name = "FusionCap",
		Size = Vector3.new(1.85, 8.6, 8.6),
		CFrame = cf * CFrame.new(0, 11.45, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	makePart({
		Name = "FusionCapCrown",
		Size = Vector3.new(0.95, 6.2, 6.2),
		CFrame = cf * CFrame.new(0, 12.75, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.Obsidian,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = m,
	})
	makePart({
		Name = "FusionOrb",
		Size = Vector3.new(3.1, 3.1, 3.1),
		CFrame = cf * CFrame.new(0, 13.9, 0),
		Color = PALETTE.MagentaGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		CastShadow = false,
		Parent = m,
	})
	-- Dual crossed tilted energy rings around the Fusion Orb
	for _, tilt in
		{ { X = 26, Z = 22, Col = PALETTE.CyanGlow }, { X = -26, Z = -22, Col = PALETTE.GoldGlow } }
	do
		makePart({
			Name = "FusionOrbRing",
			Size = Vector3.new(0.24, 5.4, 5.4),
			CFrame = cf
				* CFrame.new(0, 13.9, 0)
				* CFrame.Angles(math.rad(tilt.X), 0, math.rad(90 + tilt.Z)),
			Color = tilt.Col,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			Transparency = 0.2,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
	end
	m.PrimaryPart = base

	addPrompt(
		glass,
		"FuseGoldenPrompt",
		"Fuse 5x Pets -> GOLDEN (2.5x!)",
		"Pet Golden Fuse Machine",
		Enum.KeyCode.E,
		16
	)
	addPrompt(
		base,
		"FuseRainbowPrompt",
		"Fuse 5x Golden -> RAINBOW (5.0x!)",
		"Pet Rainbow Fuse Machine",
		Enum.KeyCode.F,
		16,
		Enum.KeyCode.ButtonR1
	)
	CollectionService:AddTag(m, "PetFuseMachine")
end

-- 5. Daily prize wheel
local function buildDailySpinStand(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "DailySpinStand"
	m.Parent = parent

	-- Carnival stage circular base + golden rim + floor glow
	makePart({
		Name = "SpinFloorGlow",
		Size = Vector3.new(0.2, 11.4, 11.4),
		CFrame = cf * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.MagentaGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})
	local base = makePart({
		Name = "SpinBase",
		Size = Vector3.new(1.3, 10.6, 10.6),
		CFrame = cf * CFrame.new(0, 0.65, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.Obsidian,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	makePart({
		Name = "SpinBaseTrim",
		Size = Vector3.new(0.38, 9.8, 9.8),
		CFrame = cf * CFrame.new(0, 1.4, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = m,
	})

	-- Twin A-frame Golden Support Struts + Rear Cabinet Backing
	for _, side in { -1, 1 } do
		makePart({
			Name = "SpinStrut_" .. tostring(side),
			Size = Vector3.new(1.05, 8.2, 1.2),
			CFrame = cf
				* CFrame.new(side * 2.5, 4.6, 1.35)
				* CFrame.Angles(0, 0, math.rad(side * 16)),
			Color = PALETTE.GoldRoyal,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = m,
		})
	end
	makePart({
		Name = "SpinPost",
		Size = Vector3.new(1.8, 8.4, 1.5),
		CFrame = cf * CFrame.new(0, 5.2, 1.45),
		Color = PALETTE.ObsidianDark,
		Material = Enum.Material.Metal,
		Parent = m,
	})

	-- Carnival Wheel Backing Rim + Main WheelDisc (LobbyConversionController binds DailySpinPrompt!)
	local wheelCenterCf = cf * CFrame.new(0, 7.6, 0.25)
	makePart({
		Name = "WheelOuterRim",
		Size = Vector3.new(1.25, 10.1, 10.1),
		CFrame = wheelCenterCf * CFrame.new(0, 0, 0.15) * CFrame.Angles(0, math.rad(90), 0),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = m,
	})
	local wheel = makePart({
		Name = "WheelDisc",
		Size = Vector3.new(0.85, 9.2, 9.2),
		CFrame = wheelCenterCf * CFrame.Angles(0, math.rad(90), 0),
		Color = PALETTE.ObsidianDark,
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})

	-- 8 Colorful Carnival Prize Slices radiating around the front face of the wheel!
	local sliceColors = {
		PALETTE.GoldGlow,
		PALETTE.CyanGlow,
		PALETTE.LimeGlow,
		PALETTE.MagentaGlow,
		PALETTE.OrangeGlow,
		PALETTE.PurpleDeep,
		PALETTE.RubyGlow,
		PALETTE.SapphireGlow,
	}
	for i = 1, 8 do
		local ang = math.rad((i - 1) * 45)
		local spokeCf = wheelCenterCf * CFrame.Angles(0, 0, ang)
		-- Colored pie panel strip
		makePart({
			Name = "WheelSlice_" .. tostring(i),
			Size = Vector3.new(1.45, 3.65, 0.24),
			CFrame = spokeCf * CFrame.new(0, 2.35, -0.46),
			Color = sliceColors[i],
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
		-- Dark divider spoke
		makePart({
			Name = "WheelDivider_" .. tostring(i),
			Size = Vector3.new(0.22, 4.45, 0.28),
			CFrame = wheelCenterCf
				* CFrame.Angles(0, 0, ang + math.rad(22.5))
				* CFrame.new(0, 2.25, -0.48),
			Color = PALETTE.ObsidianDark,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
			Parent = m,
		})
	end

	-- 16 Gleaming Golden Carnival Rim Pegs around the perimeter
	for i = 1, 16 do
		local ang = math.rad((i - 1) * 22.5)
		local pegCf = wheelCenterCf * CFrame.Angles(0, 0, ang) * CFrame.new(0, 4.72, -0.58)
		makePart({
			Name = "WheelPeg_" .. tostring(i),
			Size = Vector3.new(0.36, 0.36, 0.36),
			CFrame = pegCf,
			Color = if i % 2 == 0 then PALETTE.GoldGlow else PALETTE.Marble,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
	end

	-- Center Glowing Star Hub Cap
	makePart({
		Name = "WheelHubRim",
		Size = Vector3.new(0.65, 2.8, 2.8),
		CFrame = wheelCenterCf * CFrame.new(0, 0, -0.42) * CFrame.Angles(0, math.rad(90), 0),
		Color = PALETTE.ObsidianDark,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = m,
	})
	makePart({
		Name = "WheelHub",
		Size = Vector3.new(0.85, 2.15, 2.15),
		CFrame = wheelCenterCf * CFrame.new(0, 0, -0.48) * CFrame.Angles(0, math.rad(90), 0),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CastShadow = false,
		Parent = m,
	})

	-- Top Red & Gold Prize Flapper Pointer Arrow pointing down at the top wedge
	makePart({
		Name = "WheelPointerMount",
		Size = Vector3.new(1.75, 1.1, 1.35),
		CFrame = wheelCenterCf * CFrame.new(0, 5.45, -0.15),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = m,
	})
	makePart({
		Name = "WheelPointerArrow",
		Size = Vector3.new(1.15, 1.15, 0.45),
		CFrame = wheelCenterCf * CFrame.new(0, 4.75, -0.68) * CFrame.Angles(0, 0, math.rad(45)),
		Color = PALETTE.RubyGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})

	-- Twin Front Carnival Stage Spotlights on the circular base
	for _, side in { -1, 1 } do
		local spotCf = cf
			* CFrame.new(side * 3.4, 1.75, -3.5)
			* CFrame.Angles(math.rad(34), math.rad(side * 24), 0)
		makePart({
			Name = "SpinSpotBody_" .. tostring(side),
			Size = Vector3.new(1.0, 0.85, 1.3),
			CFrame = spotCf,
			Color = PALETTE.ObsidianDark,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = m,
		})
		makePart({
			Name = "SpinSpotLens_" .. tostring(side),
			Size = Vector3.new(0.76, 0.6, 0.16),
			CFrame = spotCf * CFrame.new(0, 0, 0.66),
			Color = PALETTE.GoldGlow,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
	end
	m.PrimaryPart = base

	addPrompt(
		wheel,
		"DailySpinPrompt",
		"Spin Daily Prize Wheel!",
		"FREE Daily Spin + Extra Spin Packs",
		Enum.KeyCode.E,
		15
	)
	CollectionService:AddTag(m, "DailySpinStand")
end

-- 6. Playtime Gifts chest
local function buildFreeRewardsChest(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "FreeRewardsChest"
	m.Parent = parent

	-- Radiant lime floor ring + stepped stone & gold pedestal dais
	makePart({
		Name = "ChestFloorAura",
		Size = Vector3.new(0.22, 11.4, 11.4),
		CFrame = cf * CFrame.new(0, 0.11, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.LimeGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})
	local plinth = makePart({
		Name = "ChestPlinth",
		Size = Vector3.new(1.2, 10.6, 10.6),
		CFrame = cf * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.Marble,
		Material = Enum.Material.Marble,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	makePart({
		Name = "ChestPlinthGoldTrim",
		Size = Vector3.new(0.36, 10.95, 10.95),
		CFrame = cf * CFrame.new(0, 1.28, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = m,
	})
	makePart({
		Name = "ChestPlinthTop",
		Size = Vector3.new(0.65, 8.6, 8.6),
		CFrame = cf * CFrame.new(0, 1.65, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.Obsidian,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})

	-- Ornate Banded Wood & Gold Treasure Chest with Domed Barrel Lid
	local body = makePart({
		Name = "ChestBody",
		Size = Vector3.new(6.4, 3.1, 4.2),
		CFrame = cf * CFrame.new(0, 3.5, 0),
		Color = PALETTE.CedarWood,
		Material = Enum.Material.Wood,
		Parent = m,
	})
	-- Gold structural bands & corner trim
	for _, bx in { -2.4, 0, 2.4 } do
		makePart({
			Name = "ChestStrap",
			Size = Vector3.new(0.55, 3.25, 4.42),
			CFrame = cf * CFrame.new(bx, 3.5, 0),
			Color = PALETTE.GoldRoyal,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = m,
		})
	end
	makePart({
		Name = "ChestBottomTrim",
		Size = Vector3.new(6.7, 0.45, 4.5),
		CFrame = cf * CFrame.new(0, 2.15, 0),
		Color = PALETTE.GoldDeep,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = m,
	})
	-- Curved domed barrel lid + glowing lime treasure seam
	makePart({
		Name = "ChestLid",
		Size = Vector3.new(6.55, 4.1, 4.1),
		CFrame = cf * CFrame.new(0, 5.15, 0),
		Color = PALETTE.CedarDark,
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = m,
	})
	for _, bx in { -2.4, 0, 2.4 } do
		makePart({
			Name = "ChestLidBand",
			Size = Vector3.new(0.58, 4.28, 4.28),
			CFrame = cf * CFrame.new(bx, 5.15, 0),
			Color = PALETTE.GoldRoyal,
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = m,
		})
	end
	makePart({
		Name = "ChestTreasureGlowSeam",
		Size = Vector3.new(6.65, 0.34, 4.42),
		CFrame = cf * CFrame.new(0, 5.02, 0),
		Color = PALETTE.LimeGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})
	-- Front Brass Lockplate & Glowing Emerald Gem
	makePart({
		Name = "ChestLockPlate",
		Size = Vector3.new(1.4, 1.65, 0.36),
		CFrame = cf * CFrame.new(0, 4.65, -2.26),
		Color = PALETTE.ObsidianDark,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = m,
	})
	makePart({
		Name = "ChestGem",
		Size = Vector3.new(0.95, 0.95, 0.95),
		CFrame = cf * CFrame.new(0, 4.68, -2.45) * CFrame.Angles(0, 0, math.rad(45)),
		Color = PALETTE.LimeGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = m,
	})
	-- Side golden ring handles
	for _, side in { -1, 1 } do
		makePart({
			Name = "ChestHandle_" .. tostring(side),
			Size = Vector3.new(0.28, 1.25, 1.25),
			CFrame = cf * CFrame.new(side * 3.35, 3.65, 0),
			Color = PALETTE.GoldGlow,
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = m,
		})
	end

	-- 4 Colorful Wrapped Gift Boxes flanking the chest on the pedestal!
	local giftBoxes = {
		{
			Pos = Vector3.new(-3.6, 2.2, -1.9),
			S = 1.45,
			Yaw = 18,
			Box = PALETTE.RubyGlow,
			Rib = PALETTE.GoldGlow,
		},
		{
			Pos = Vector3.new(3.5, 2.1, -2.1),
			S = 1.25,
			Yaw = -22,
			Box = PALETTE.CyanGlow,
			Rib = PALETTE.Marble,
		},
		{
			Pos = Vector3.new(-3.8, 1.85, 2.2),
			S = 1.35,
			Yaw = -12,
			Box = PALETTE.PurpleDeep,
			Rib = PALETTE.LimeGlow,
		},
		{
			Pos = Vector3.new(3.8, 1.95, 2.0),
			S = 1.5,
			Yaw = 28,
			Box = PALETTE.OrangeGlow,
			Rib = PALETTE.GoldGlow,
		},
	}
	for idx, g in giftBoxes do
		local gCf = cf * CFrame.new(g.Pos) * CFrame.Angles(0, math.rad(g.Yaw), 0)
		makePart({
			Name = "MiniGiftBox_" .. tostring(idx),
			Size = Vector3.new(g.S, g.S, g.S),
			CFrame = gCf,
			Color = g.Box,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Parent = m,
		})
		makePart({
			Name = "MiniGiftRibbonA_" .. tostring(idx),
			Size = Vector3.new(g.S + 0.08, g.S + 0.08, g.S * 0.24),
			CFrame = gCf,
			Color = g.Rib,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
		makePart({
			Name = "MiniGiftRibbonB_" .. tostring(idx),
			Size = Vector3.new(g.S * 0.24, g.S + 0.08, g.S + 0.08),
			CFrame = gCf,
			Color = g.Rib,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
	end
	m.PrimaryPart = plinth

	addPrompt(
		body,
		"PlaytimeChestPrompt",
		"Open Playtime Gifts!",
		"12 Free Timed Rewards (Eggs, Cash & Spins!)",
		Enum.KeyCode.E,
		15
	)
	CollectionService:AddTag(m, "PlaytimeGiftChest")
end

-- 7. Three leaderboards on tall posts and the champion podium on the launch gate
local function buildLeaderboardBoard(parent: Instance, name: string, title: string, accent: Color3)
	local cf = LobbyLayoutConfig.GetCFrame(name)
	local lift = cf.Position.Y

	-- Side columns reach the ground, so a raised board stands on its own feet
	for _, sx in { -1, 1 } do
		makePart({
			Name = name .. "_Foot",
			Size = Vector3.new(3.2, 1.0, 3.2),
			CFrame = cf * CFrame.new(sx * 9.8, 0.5 - lift, 0.2),
			Color = PALETTE.ObsidianDark,
			Material = Enum.Material.Metal,
			Parent = parent,
		})
		makePart({
			Name = name .. "_Post",
			Size = Vector3.new(1.85, 16.6 + lift, 1.85),
			CFrame = cf * CFrame.new(sx * 9.8, 8.8 - lift / 2, 0.2),
			Color = PALETTE.Obsidian,
			Material = Enum.Material.Metal,
			Parent = parent,
		})
		makePart({
			Name = name .. "_PostStrip",
			Size = Vector3.new(0.32, 14.4, 0.32),
			CFrame = cf * CFrame.new(sx * 9.8, 8.8, -0.78),
			Color = accent,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
		makePart({
			Name = name .. "_PostCap",
			Size = Vector3.new(2.2, 0.65, 2.2),
			CFrame = cf * CFrame.new(sx * 9.8, 17.35, 0.2),
			Color = PALETTE.GoldRoyal,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = parent,
		})
	end

	-- Screen housing with a glowing rim; the rim is thinner than the housing, so the back stays dark
	local board = makePart({
		Name = name,
		Size = Vector3.new(20, 14, 1.6),
		CFrame = cf * CFrame.new(0, 9.2, 0),
		Color = PALETTE.ObsidianDark,
		Material = Enum.Material.Metal,
		Parent = parent,
	})
	makePart({
		Name = name .. "_Frame",
		Size = Vector3.new(21.4, 15.2, 1.15),
		CFrame = cf * CFrame.new(0, 9.2, 0),
		Color = accent,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})

	-- Overhead Stadium Spotlight Bar + 3 Angled Lamps + Top Crest Emblem
	makePart({
		Name = name .. "_LightBar",
		Size = Vector3.new(18.6, 0.55, 0.7),
		CFrame = cf * CFrame.new(0, 17.25, -1.65),
		Color = PALETTE.Obsidian,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = parent,
	})
	for _, lx in { -6.5, 0, 6.5 } do
		makePart({
			Name = name .. "_LightArm",
			Size = Vector3.new(0.42, 0.42, 2.0),
			CFrame = cf * CFrame.new(lx, 17.25, -0.8),
			Color = PALETTE.ObsidianDark,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = parent,
		})
		makePart({
			Name = name .. "_Lamp",
			Size = Vector3.new(1.5, 0.55, 0.9),
			CFrame = cf * CFrame.new(lx, 16.95, -1.85) * CFrame.Angles(math.rad(28), 0, 0),
			Color = accent,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end
	makePart({
		Name = name .. "_Crest",
		Size = Vector3.new(4.4, 1.4, 0.65),
		CFrame = cf * CFrame.new(0, 17.3, 0.25),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = parent,
	})

	local gui = Instance.new("SurfaceGui")
	gui.Name = "BoardSurface"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 34
	gui.LightInfluence = 0.15
	gui.Parent = board

	local bg = Instance.new("Frame")
	bg.Name = "Bg"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local hdr = Instance.new("TextLabel")
	hdr.Name = "Header"
	hdr.Size = UDim2.new(1, -72, 0.18, 0)
	hdr.Position = UDim2.fromOffset(36, 6)
	hdr.Text = title
	hdr.TextColor3 = accent
	styleSignText(hdr, 3)
	hdr.Parent = bg

	local rows = Instance.new("Frame")
	rows.Name = "Rows"
	rows.Size = UDim2.new(1, -24, 0.78, 0)
	rows.Position = UDim2.new(0, 12, 0.20, 0)
	rows.BackgroundTransparency = 1
	rows.Parent = bg

	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 4)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = rows

	for rank = 1, 8 do
		local row = Instance.new("TextLabel")
		row.Name = "Row_" .. tostring(rank)
		row.LayoutOrder = rank
		row.Size = UDim2.fromScale(1, 0.11)
		styleSignText(row, 2)
		row.BackgroundTransparency = 0
		row.BackgroundColor3 = if rank == 1
			then Color3.fromRGB(58, 48, 20)
			else Color3.fromRGB(28, 34, 48)
		row.BorderSizePixel = 0
		row.Text = string.format("#%d  ---", rank)
		row.TextColor3 = if rank == 1 then PALETTE.GoldGlow else Color3.fromRGB(232, 240, 255)
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.Parent = rows
	end
end

local function buildGoldenTrophyCup(parent: Instance, cf: CFrame)
	makePart({
		Name = "TrophyBase",
		Size = Vector3.new(2.2, 0.75, 2.2),
		CFrame = cf * CFrame.new(0, 0.38, 0),
		Color = PALETTE.ObsidianDark,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = parent,
	})
	makePart({
		Name = "TrophyStem",
		Size = Vector3.new(1.2, 0.7, 0.7),
		CFrame = cf * CFrame.new(0, 1.35, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = parent,
	})
	makePart({
		Name = "TrophyBowl",
		Size = Vector3.new(1.9, 2.05, 2.05),
		CFrame = cf * CFrame.new(0, 2.8, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})
	for _, sx in { -1.2, 1.2 } do
		makePart({
			Name = "TrophyEar",
			Size = Vector3.new(0.35, 1.2, 0.35),
			CFrame = cf * CFrame.new(sx, 2.9, 0),
			Color = PALETTE.GoldRoyal,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = parent,
		})
	end
end

local function buildLeaderboardsAndPodium(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "LobbyLeaderboards"
	folder.Parent = parent

	buildLeaderboardBoard(folder, "Board_TopRichest", "TOP RICHEST ($CASH)", PALETTE.LimeGlow)
	buildLeaderboardBoard(folder, "Board_TopAltitude", "HIGHEST SPACE JUMP", PALETTE.CyanGlow)
	buildLeaderboardBoard(folder, "Board_TopSupporters", "TOP ROBUX SUPPORTERS", PALETTE.GoldGlow)

	-- The podium is the crown of the launch gate: as deep as the gate's caps, with slopes on both sides
	-- that lead down to them (see buildNorthSpaceHeistGateway)
	local podium = Instance.new("Model")
	podium.Name = "ChampionPodium"
	podium.Parent = folder

	local cf = LobbyLayoutConfig.GetCFrame("ChampionPodium")
	makePart({
		Name = "PodiumBaseSlab",
		Size = Vector3.new(28.4, 0.45, 6.4),
		CFrame = cf * CFrame.new(0, 0.22, 0),
		Color = PALETTE.Marble,
		Material = Enum.Material.Marble,
		CanCollide = false,
		Parent = podium,
	})
	makePart({
		Name = "PodiumCarpetLip",
		Size = Vector3.new(27.4, 0.14, 5.8),
		CFrame = cf * CFrame.new(0, 0.48, 0),
		Color = PALETTE.Crimson,
		Material = Enum.Material.Fabric,
		CanCollide = false,
		CanQuery = false,
		Parent = podium,
	})

	local steps = {
		{
			Rank = 1,
			X = 0,
			H = 4.8,
			Col = PALETTE.GoldRoyal,
			Glow = PALETTE.GoldGlow,
			Label = "#1",
		},
		{
			Rank = 2,
			X = -7.4,
			H = 3.6,
			Col = Color3.fromRGB(206, 218, 236),
			Glow = PALETTE.CyanGlow,
			Label = "#2",
		},
		{
			Rank = 3,
			X = 7.4,
			H = 2.8,
			Col = Color3.fromRGB(212, 124, 56),
			Glow = PALETTE.OrangeGlow,
			Label = "#3",
		},
	}
	for _, st in steps do
		local block = makePart({
			Name = "PodiumStep_" .. tostring(st.Rank),
			Size = Vector3.new(6.8, st.H, 5.2),
			CFrame = cf * CFrame.new(st.X, st.H / 2, 0),
			Color = st.Col,
			Material = Enum.Material.Metal,
			Parent = podium,
		})
		block:SetAttribute("Rank", st.Rank)
		block:SetAttribute("StandTopY", st.H)

		-- Neon rim and the rank plaque on the front
		makePart({
			Name = "PodiumTopTrim_" .. tostring(st.Rank),
			Size = Vector3.new(7.05, 0.24, 5.45),
			CFrame = cf * CFrame.new(st.X, st.H - 0.14, 0),
			Color = st.Glow,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = podium,
		})
		local plaque = makePart({
			Name = "PodiumPlaque_" .. tostring(st.Rank),
			Size = Vector3.new(3.2, math.min(2.2, st.H - 0.45), 0.24),
			CFrame = cf * CFrame.new(st.X, st.H * 0.5, -2.65),
			Color = PALETTE.ObsidianDark,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = podium,
		})
		local pGui = Instance.new("SurfaceGui")
		pGui.Face = Enum.NormalId.Front
		pGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		pGui.PixelsPerStud = 42
		pGui.LightInfluence = 0.1
		pGui.Parent = plaque
		local pLbl = Instance.new("TextLabel")
		pLbl.Size = UDim2.fromScale(1, 1)
		pLbl.Text = st.Label
		pLbl.TextColor3 = st.Glow
		styleSignText(pLbl, 4)
		pLbl.Parent = pGui

		if st.Rank == 1 then
			podium.PrimaryPart = block
		end
	end

	buildGoldenTrophyCup(podium, cf * CFrame.new(-12.6, 0.45, 0))
	buildGoldenTrophyCup(podium, cf * CFrame.new(12.6, 0.45, 0))
end

-- [DEV 1] M13-02: Normalize static BillboardGuis across Lobby & Plots (AlwaysOnTop=false, stud-based, MaxDistance 75/32)
local function normalizeBillboardGui(bb: BillboardGui, maxDist: number, forceStudSize: UDim2?)
	bb.AlwaysOnTop = false
	bb.MaxDistance = maxDist
	if forceStudSize then
		bb.Size = forceStudSize
	elseif bb.Size.X.Offset > 0 or bb.Size.Y.Offset > 0 then
		-- Convert any fixed-pixel billboard cleanly to perspective-friendly stud sizing
		local sx = math.clamp(bb.Size.X.Offset / 24, 4.5, 14)
		local sy = math.clamp(bb.Size.Y.Offset / 24, 1.6, 4.2)
		bb.Size = UDim2.fromScale(sx, sy)
	end

	-- Ensure every TextLabel inside is daylight-readable with UITextSizeConstraint
	for _, desc in bb:GetDescendants() do
		if desc:IsA("TextLabel") then
			desc.TextScaled = true
			if not desc:FindFirstChildOfClass("UITextSizeConstraint") then
				local c = Instance.new("UITextSizeConstraint")
				c.MinTextSize = 8
				c.MaxTextSize = 32
				c.Parent = desc
			end
		elseif desc:IsA("Frame") and (desc.Name == "Card" or desc.Name == "Pill") then
			desc.BackgroundTransparency = 0.22
		end
	end
end

local function upgradeLobbyPaletteAndPlots(lobby: Instance)
	-- 1. Deepen neon-lime lawn checkerboard to rich emerald green (M13-04)
	local baseDeck = lobby:FindFirstChild("LobbyBaseDeck")
	if baseDeck and baseDeck:IsA("BasePart") then
		baseDeck.Color = PALETTE.GrassDark
		baseDeck.Reflectance = 0
	end
	local checkered = lobby:FindFirstChild("CheckeredGrass")
	if checkered then
		for _, tile in checkered:GetChildren() do
			if tile:IsA("BasePart") then
				tile.Color = PALETTE.GrassLight
				tile.Reflectance = 0
			end
		end
	end

	-- 2. Normalize Plaza / Shop / Monument landmark billboards (MaxDistance = 75, AlwaysOnTop = false)
	for _, folderName in { "Shops", "HeroBunnyMonument" } do
		local container = lobby:FindFirstChild(folderName)
		if container then
			for _, desc in container:GetDescendants() do
				if desc:IsA("BillboardGui") then
					normalizeBillboardGui(desc, 75, nil)
				elseif desc:IsA("BasePart") and desc.Name == "StandRingInner" then
					desc.Color = PALETTE.GrassLight
				end
			end
		end
	end

	-- 3. Reposition CashCollector clear of PlotTrainingPad & SAFE HOME + enforce Plot Billboard MaxDistance = 32 (M13-02)
	local plots = lobby:FindFirstChild("Plots")
	if plots then
		for _, plotModel in plots:GetChildren() do
			if not plotModel:IsA("Model") then
				continue
			end
			local plotFloor = plotModel:FindFirstChild("PlotFloor")
			if plotFloor and plotFloor:IsA("BasePart") then
				plotFloor.Color = PALETTE.GrassLight
				plotFloor.Reflectance = 0

				-- Move CashCollector to front-left open corner (-17.5, 0.2, -15.5), >=19 studs from Incubators & >=40 from Dance Mat!
				local collector = plotModel:FindFirstChild("CashCollector")
				if collector and collector:IsA("Model") then
					local originCf = plotFloor.CFrame * CFrame.new(0, -0.12, 0)
					local targetPadCf = originCf
						* CFrame.new(-17.5, 0.41, -15.5)
						* CFrame.Angles(0, 0, math.rad(90))
					local pad = collector:FindFirstChild("CollectPad")
					if pad and pad:IsA("BasePart") then
						collector.PrimaryPart = pad
						collector:PivotTo(targetPadCf)
					end
					local chest = collector:FindFirstChild("ChestBody")
					local cGui = if chest then chest:FindFirstChild("CollectorGui") else nil
					if cGui and cGui:IsA("BillboardGui") then
						cGui.StudsOffset = Vector3.new(0, 3.6, 0)
						normalizeBillboardGui(cGui, 32, UDim2.fromScale(9.5, 2.8))
					end
				end
			end

			for _, desc in plotModel:GetDescendants() do
				if desc:IsA("BillboardGui") then
					normalizeBillboardGui(desc, 32, nil)
				end
			end
		end
	end
end

-- [DEV 1] M13-04: Layered Canyon Boulders, Stylized Trees, Shrubs & World-Edge Framing
local function buildCanyonAndEdgeFraming(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "CanyonAndEdgeFraming"
	folder.Parent = parent

	local function addRockCluster(pos: Vector3, scale: number, yawDeg: number, alt: boolean)
		local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
		local colA = if alt then PALETTE.RockWarmB else PALETTE.RockWarmA
		local colB = if alt then PALETTE.RockSlate else PALETTE.RockWarmB
		makePart({
			Name = "CanyonBoulderMain",
			Size = Vector3.new(9.5, 7.2, 8.4) * scale,
			CFrame = cf
				* CFrame.new(0, 3.2 * scale, 0)
				* CFrame.Angles(math.rad(6), 0, math.rad(-8)),
			Color = colA,
			Material = Enum.Material.Slate,
			CanCollide = false,
			CanQuery = false,
			Parent = folder,
		})
		makePart({
			Name = "CanyonBoulderSide",
			Size = Vector3.new(6.8, 4.8, 6.2) * scale,
			CFrame = cf
				* CFrame.new(4.8 * scale, 2.1 * scale, 2.2 * scale)
				* CFrame.Angles(math.rad(-10), math.rad(28), math.rad(12)),
			Color = colB,
			Material = Enum.Material.Slate,
			CanCollide = false,
			CanQuery = false,
			Parent = folder,
		})
		makePart({
			Name = "CanyonBoulderCap",
			Size = Vector3.new(5.4, 3.6, 5.0) * scale,
			CFrame = cf
				* CFrame.new(-3.6 * scale, 1.8 * scale, -2.4 * scale)
				* CFrame.Angles(math.rad(8), math.rad(-24), math.rad(-14)),
			Color = PALETTE.RockWarmA,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			Parent = folder,
		})
	end

	local function addShrubAndCabbage(pos: Vector3, scale: number)
		local cf = CFrame.new(pos)
		makePart({
			Name = "MeadowShrubA",
			Size = Vector3.new(4.8, 3.2, 4.8) * scale,
			CFrame = cf * CFrame.new(0, 1.5 * scale, 0),
			Color = PALETTE.BushGreenA,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			Parent = folder,
		})
		makePart({
			Name = "MeadowShrubB",
			Size = Vector3.new(3.4, 2.6, 3.4) * scale,
			CFrame = cf * CFrame.new(2.2 * scale, 1.2 * scale, 1.1 * scale),
			Color = PALETTE.BushGreenC,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			Parent = folder,
		})
		makePart({
			Name = "DecorKapustochka",
			Size = Vector3.new(1.5, 1.35, 1.5) * scale,
			CFrame = cf * CFrame.new(-1.8 * scale, 0.7 * scale, -1.4 * scale),
			Color = PALETTE.BushGreenB,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			Parent = folder,
		})
	end

	-- Multi-layer canyon rock clusters breaking up flat brown cliff walls (West, East & South backings)
	local boulderSpecs = {
		{ Pos = Vector3.new(-244, 0, 18), Scale = 1.15, Yaw = 18 },
		{ Pos = Vector3.new(-244, 0, 92), Scale = 1.25, Yaw = -14 },
		{ Pos = Vector3.new(-244, 0, 164), Scale = 1.20, Yaw = 26 },
		{ Pos = Vector3.new(-244, 0, 232), Scale = 1.35, Yaw = -32 },
		{ Pos = Vector3.new(244, 0, 18), Scale = 1.15, Yaw = -22 },
		{ Pos = Vector3.new(244, 0, 92), Scale = 1.25, Yaw = 16 },
		{ Pos = Vector3.new(244, 0, 164), Scale = 1.20, Yaw = -28 },
		{ Pos = Vector3.new(244, 0, 232), Scale = 1.35, Yaw = 30 },
		{ Pos = Vector3.new(-130, 0, 236), Scale = 1.40, Yaw = 12 },
		{ Pos = Vector3.new(0, 0, 236), Scale = 1.45, Yaw = -8 },
		{ Pos = Vector3.new(130, 0, 236), Scale = 1.40, Yaw = 22 },
		-- Upper-tier angled ridge rocks breaking the flat cliff silhouette
		{ Pos = Vector3.new(-258, 17, 62), Scale = 1.10, Yaw = 40 },
		{ Pos = Vector3.new(-258, 17, 150), Scale = 1.25, Yaw = -35 },
		{ Pos = Vector3.new(258, 17, 62), Scale = 1.10, Yaw = -42 },
		{ Pos = Vector3.new(258, 17, 150), Scale = 1.25, Yaw = 38 },
		{ Pos = Vector3.new(-86, 17, 250), Scale = 1.30, Yaw = 15 },
		{ Pos = Vector3.new(86, 17, 250), Scale = 1.30, Yaw = -15 },
	}
	for idx, b in boulderSpecs do
		addRockCluster(b.Pos, b.Scale, b.Yaw, idx % 2 == 0)
	end

	-- Low decorative shrubs & cabbages tucked cleanly into plot alleys (all walkways & plot interiors 100% clear!)
	local shrubCoords = {
		Vector3.new(-234, 0, 92),
		Vector3.new(-234, 0, 164),
		Vector3.new(234, 0, 92),
		Vector3.new(234, 0, 164),
		Vector3.new(-118, 0, 224),
		Vector3.new(0, 0, 224),
		Vector3.new(118, 0, 224),
		Vector3.new(-152, 0, 22),
		Vector3.new(152, 0, 22),
	}
	for idx, p in shrubCoords do
		addShrubAndCabbage(p, if idx % 2 == 0 then 1.05 else 0.92)
	end

	-- World-Edge Perimeter Cedar Railings & Cliff Stone Coping along exposed North-West & North-East edges (Z = 1.5)
	for _, side in { -1, 1 } do
		local xStart = side * 145
		local xEnd = side * 252
		local xMid = (xStart + xEnd) * 0.5
		local span = math.abs(xEnd - xStart)
		makePart({
			Name = "EdgeStoneCoping",
			Size = Vector3.new(span, 1.4, 3.2),
			CFrame = CFrame.new(xMid, 0.7, 1.5),
			Color = PALETTE.PlazaTrim,
			Material = Enum.Material.Cobblestone,
			Parent = folder,
		})
		makePart({
			Name = "EdgeRailTop",
			Size = Vector3.new(span, 0.45, 0.45),
			CFrame = CFrame.new(xMid, 4.1, 1.5),
			Color = PALETTE.CedarWood,
			Material = Enum.Material.Wood,
			Parent = folder,
		})
		makePart({
			Name = "EdgeRailMid",
			Size = Vector3.new(span, 0.40, 0.40),
			CFrame = CFrame.new(xMid, 2.5, 1.5),
			Color = PALETTE.CedarWood,
			Material = Enum.Material.Wood,
			Parent = folder,
		})
		for p = 0, 8 do
			local px = xStart + (xEnd - xStart) * (p / 8)
			makePart({
				Name = "EdgeRailPost",
				Size = Vector3.new(0.85, 4.8, 0.85),
				CFrame = CFrame.new(px, 2.4, 1.5),
				Color = PALETTE.CedarDark,
				Material = Enum.Material.Wood,
				Parent = folder,
			})
		end
	end
end

-- [DEV 1] M13-04: Weightless "WOW" Sky Vista above Space Jump Launch Pad (Y = 180 .. 900)
-- Every single part is Anchored, CanCollide=false, CanTouch=false, CanQuery=false, CastShadow=false!
local function buildSkyVista(parent: Instance)
	local vista = Instance.new("Folder")
	vista.Name = "SkyVista"
	vista.Parent = parent

	local function vistaPart(
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		material: Enum.Material?,
		shape: Enum.PartType?,
		transparency: number?
	): Part
		local p = makePart({
			Name = name,
			Size = size,
			CFrame = cf,
			Color = color,
			Material = material or Enum.Material.SmoothPlastic,
			Transparency = transparency or 0,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Shape = shape,
			Parent = vista,
		})
		p.CanTouch = false
		p.Reflectance = 0
		return p
	end

	-- 1. 5 Stylized Floating Cloud Islands flanking the Space Jump ascent column (zero flight collision!)
	local islands = {
		{ Pos = Vector3.new(-92, 210, -82), Scale = 1.25 },
		{ Pos = Vector3.new(98, 310, -96), Scale = 1.35 },
		{ Pos = Vector3.new(-118, 460, -130), Scale = 1.50 },
		{ Pos = Vector3.new(124, 620, -145), Scale = 1.45 },
		{ Pos = Vector3.new(-88, 790, -175), Scale = 1.65 },
	}
	for idx, isl in islands do
		local s = isl.Scale
		local cf = CFrame.new(isl.Pos)
		-- Fluffy cloud puffs underneath
		vistaPart(
			"CloudBaseCenter_" .. tostring(idx),
			Vector3.new(26, 11, 22) * s,
			cf * CFrame.new(0, -3 * s, 0),
			PALETTE.CloudWhite,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Ball
		)
		vistaPart(
			"CloudBaseL_" .. tostring(idx),
			Vector3.new(16, 8, 15) * s,
			cf * CFrame.new(-12 * s, -4.5 * s, 2 * s),
			PALETTE.CloudShade,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Ball
		)
		vistaPart(
			"CloudBaseR_" .. tostring(idx),
			Vector3.new(17, 8.5, 15) * s,
			cf * CFrame.new(12 * s, -4 * s, -2 * s),
			PALETTE.CloudWhite,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Ball
		)
		-- Stylized emerald island cap + miniature stylized tree silhouette
		vistaPart(
			"CloudTurf_" .. tostring(idx),
			Vector3.new(3.2, 22, 22) * s,
			cf * CFrame.new(0, 2.2 * s, 0) * CFrame.Angles(0, 0, math.rad(90)),
			PALETTE.GrassLight,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Cylinder
		)
		vistaPart(
			"CloudTreeTrunk_" .. tostring(idx),
			Vector3.new(2.0, 8.5, 2.0) * s,
			cf * CFrame.new(2.5 * s, 7.5 * s, 0),
			PALETTE.CedarDark,
			Enum.Material.Wood
		)
		vistaPart(
			"CloudTreeCanopy_" .. tostring(idx),
			Vector3.new(9.5, 6.8, 9.5) * s,
			cf * CFrame.new(2.5 * s, 13.5 * s, 0),
			PALETTE.BushGreenB,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Ball
		)
	end

	-- 2. 3 Glowing Golden Altitude Rings framing the sky climb (R = 64..84 studs around (0, Y, -45))
	local ringHeights = {
		{ Y = 240, Radius = 64, Color = PALETTE.GoldGlow },
		{ Y = 500, Radius = 74, Color = PALETTE.CyanGlow },
		{ Y = 780, Radius = 84, Color = PALETTE.GoldRoyal },
	}
	local ringSegs = 20
	for rIdx, rSpec in ringHeights do
		local segLen = (2 * math.pi * rSpec.Radius / ringSegs) * 0.92
		for i = 1, ringSegs do
			local ang = ((i - 1) / ringSegs) * math.pi * 2
			local rx = math.cos(ang) * rSpec.Radius
			local rz = -45 + math.sin(ang) * rSpec.Radius
			local segCf = CFrame.new(rx, rSpec.Y, rz) * CFrame.Angles(0, -ang, 0)
			vistaPart(
				string.format("SkyAltitudeRing_%d_%d", rIdx, i),
				Vector3.new(1.8, 1.8, segLen),
				segCf,
				rSpec.Color,
				Enum.Material.Neon,
				nil,
				0.18
			)
		end
	end

	-- 3. Distant Iconic Moon & Ringed Cosmic Planet Silhouette high on the North Sky Horizon!
	local moonPos = Vector3.new(64, 860, -360)
	vistaPart(
		"SkyVistaMoon",
		Vector3.new(92, 92, 92),
		CFrame.new(moonPos),
		PALETTE.MoonGlow,
		Enum.Material.Neon,
		Enum.PartType.Ball,
		0.10
	)
	local planetPos = Vector3.new(-148, 720, -320)
	vistaPart(
		"SkyVistaPlanet",
		Vector3.new(54, 54, 54),
		CFrame.new(planetPos),
		Color3.fromRGB(168, 118, 255),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball,
		0.05
	)
	-- Tilted cosmic ring around the distant planet
	local planetRingTilt = CFrame.new(planetPos) * CFrame.Angles(math.rad(22), 0, math.rad(-18))
	for i = 1, 16 do
		local ang = ((i - 1) / 16) * math.pi * 2
		local r = 46
		local segCf = planetRingTilt * CFrame.Angles(0, ang, 0) * CFrame.new(r, 0, 0)
		vistaPart(
			"SkyVistaPlanetRing_" .. tostring(i),
			Vector3.new(3.8, 1.4, 17.5),
			segCf,
			PALETTE.GoldGlow,
			Enum.Material.Neon,
			nil,
			0.22
		)
	end
end

local function buildPavedPad(
	parent: Instance,
	name: string,
	center: Vector3,
	radius: number,
	lift: number
)
	local diameter = radius * 2
	local flat = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90))
	makePart({
		Name = name .. "_Curb",
		Size = Vector3.new(0.12, diameter + 3, diameter + 3),
		CFrame = flat + Vector3.new(0, 0.065 + lift, 0),
		Color = PALETTE.PlazaTrim,
		Material = Enum.Material.Cobblestone,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = name .. "_Stone",
		Size = Vector3.new(0.18, diameter, diameter),
		CFrame = flat + Vector3.new(0, DECK_Y, 0),
		Color = PALETTE.PlazaStone,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
end

-- [DEV 1] M14-02: Grand North "SPACE HEIST" Gateway Arch & Floor Chevron Guide Arrows (Z = 5 -> Space Jump Pad!)
local function buildNorthSpaceHeistGateway(parent: Instance)
	local arch = Instance.new("Model")
	arch.Name = "NorthSpaceHeistGateway"
	arch.Parent = parent

	local zArch = LobbyLayoutConfig.Gate.Z
	for _, side in { -1, 1 } do
		local px = side * 24
		-- Stepped dark stone & gold-trimmed gateway pylons
		makePart({
			Name = "ArchBase",
			Size = Vector3.new(6.8, 2.2, 6.8),
			CFrame = CFrame.new(px, 1.1, zArch),
			Color = PALETTE.ObsidianDark,
			Material = Enum.Material.Metal,
			Parent = arch,
		})
		makePart({
			Name = "ArchPylon",
			Size = Vector3.new(4.8, 23.0, 4.8),
			CFrame = CFrame.new(px, 13.7, zArch),
			Color = PALETTE.Obsidian,
			Material = Enum.Material.SmoothPlastic,
			Parent = arch,
		})
		makePart({
			Name = "ArchCollarMid",
			Size = Vector3.new(5.6, 1.1, 5.6),
			CFrame = CFrame.new(px, 13.5, zArch),
			Color = PALETTE.GoldRoyal,
			Material = Enum.Material.Metal,
			Parent = arch,
		})
		makePart({
			Name = "ArchNeonStrip",
			Size = Vector3.new(0.55, 19.5, 0.55),
			CFrame = CFrame.new(px - side * 2.45, 13.6, zArch),
			Color = PALETTE.CyanGlow,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = arch,
		})
		makePart({
			Name = "ArchCap",
			Size = Vector3.new(6.2, 1.4, 6.2),
			CFrame = CFrame.new(px, 25.8, zArch),
			Color = PALETTE.GoldRoyal,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = arch,
		})
		local orb = makePart({
			Name = "ArchFinialOrb",
			Size = Vector3.new(2.8, 2.8, 2.8),
			CFrame = CFrame.new(px, 28.0, zArch),
			Color = PALETTE.GoldGlow,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = arch,
		})
		orb.CanTouch = false
	end

	-- Overhead Marquee Beam with double-sided crisp SurfaceGui
	local beam = makePart({
		Name = "ArchMarquee",
		Size = Vector3.new(50, 5.8, 3.2),
		CFrame = CFrame.new(0, 23.4, zArch),
		Color = PALETTE.ObsidianDark,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = arch,
	})
	makePart({
		Name = "ArchTrimTop",
		Size = Vector3.new(51.4, 0.65, 4.9),
		CFrame = CFrame.new(0, 26.5, zArch),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = arch,
	})
	makePart({
		Name = "ArchTrimBottom",
		Size = Vector3.new(47.2, 0.45, 3.5),
		CFrame = CFrame.new(0, 20.3, zArch),
		Color = PALETTE.CyanGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = arch,
	})

	-- Slopes from the champion podium down to the caps
	for _, side in { -1, 1 } do
		makePart({
			Name = "ArchCrownSlope",
			Size = Vector3.new(4.2, 2.3, 6.7),
			CFrame = CFrame.new(side * 17.5, 27.95, zArch)
				* CFrame.Angles(0, math.rad(side * -90), 0),
			Color = PALETTE.Obsidian,
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Wedge,
			CanCollide = false,
			Parent = arch,
		})
	end

	-- The pylons cover the ends of the beam, so the text keeps to the opening between them
	for _, face in { Enum.NormalId.Back, Enum.NormalId.Front } do
		local sg = Instance.new("SurfaceGui")
		sg.Name = "GatewaySign_" .. face.Name
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 34
		sg.LightInfluence = 0.1
		sg.Parent = beam

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(16, 22, 36)
		bg.BorderSizePixel = 0
		bg.Parent = sg

		local title = Instance.new("TextLabel")
		title.Size = UDim2.fromScale(0.82, 0.54)
		title.Position = UDim2.fromScale(0.09, 0.07)
		title.Text = "SPACE HEIST & EGG RUN!"
		title.TextColor3 = PALETTE.GoldGlow
		styleSignText(title, 4)
		title.Parent = bg

		local sub = Instance.new("TextLabel")
		sub.Size = UDim2.fromScale(0.82, 0.29)
		sub.Position = UDim2.fromScale(0.09, 0.64)
		sub.Text = LobbyLayoutConfig.GateSubtitle
		sub.TextColor3 = PALETTE.CyanGlow
		styleSignText(sub, 3)
		sub.Parent = bg
	end

	-- Floor chevrons on the gate path; their tips point at the gate
	for idx, zPos in { 42, 35, 28, 21, 14, 7 } do
		local col = if idx % 2 == 1 then PALETTE.GoldRoyal else PALETTE.CyanGlow
		for _, side in { -1, 1 } do
			local chev = makePart({
				Name = string.format("NorthFloorChevron_%d_%s", idx, if side < 0 then "L" else "R"),
				Size = Vector3.new(4.2, 0.08, 1.15),
				CFrame = CFrame.new(side * 1.45, 0.22, zPos)
					* CFrame.Angles(0, math.rad(side * -34), 0),
				Color = col,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = arch,
			})
			chev.CanTouch = false
		end
	end
end

-- [DEV 1] M14-04: Hero Standing Patrik Courtyard Stage & Canonical Vintage Slavic Sofa Backdrop (PATRYK_STUDY.md!)
local function buildPatrikHeroStageAndSofa(parent: Instance)
	local stage = Instance.new("Model")
	stage.Name = "PatrikHeroCourtyardStage"
	stage.Parent = parent

	-- 4 Sculpted Golden Corner Brazier Posts framing Standing Patrik at (0, 0, 108)
	for _, ox in { -13.5, 13.5 } do
		for _, oz in { -10.5, 10.5 } do
			local bPos = Vector3.new(ox, 0, 108 + oz)
			makePart({
				Name = "HeroBrazierBase",
				Size = Vector3.new(2.4, 0.8, 2.4),
				CFrame = CFrame.new(bPos + Vector3.new(0, 0.4, 0)),
				Color = PALETTE.ObsidianDark,
				Material = Enum.Material.Metal,
				CanCollide = false,
				Parent = stage,
			})
			makePart({
				Name = "HeroBrazierStem",
				Size = Vector3.new(1.5, 3.2, 1.5),
				CFrame = CFrame.new(bPos + Vector3.new(0, 2.4, 0)),
				Color = PALETTE.GoldRoyal,
				Material = Enum.Material.Metal,
				CanCollide = false,
				Parent = stage,
			})
			local flame = makePart({
				Name = "HeroBrazierOrb",
				Size = Vector3.new(1.4, 1.4, 1.4),
				CFrame = CFrame.new(bPos + Vector3.new(0, 4.7, 0)),
				Color = PALETTE.LimeGlow,
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = stage,
			})
			flame.CanTouch = false
		end
	end

	-- Canonical Vintage Slavic Patterned Sofa Backdrop cleanly behind Patrik (Z = 123.5, facing North -Z!)
	-- Patrik himself remains standing rigidly upright on his pedestal (100% faithful to docs/PATRYK_STUDY.md!)
	local sofaCf = CFrame.new(0, 0.2, 123.5)
	local burgundy = Color3.fromRGB(132, 38, 46)
	local terracotta = Color3.fromRGB(186, 98, 56)
	local patternGold = Color3.fromRGB(224, 184, 92)

	makePart({
		Name = "SofaPlinth",
		Size = Vector3.new(14.6, 0.55, 6.2),
		CFrame = sofaCf * CFrame.new(0, 0.28, 0),
		Color = PALETTE.CedarDark,
		Material = Enum.Material.Wood,
		Parent = stage,
	})
	makePart({
		Name = "SofaSeat",
		Size = Vector3.new(12.2, 2.0, 4.6),
		CFrame = sofaCf * CFrame.new(0, 1.55, -0.3),
		Color = burgundy,
		Material = Enum.Material.Fabric,
		Parent = stage,
	})
	makePart({
		Name = "SofaBackrest",
		Size = Vector3.new(13.4, 4.4, 1.5),
		CFrame = sofaCf * CFrame.new(0, 3.6, 2.0),
		Color = burgundy,
		Material = Enum.Material.Fabric,
		Parent = stage,
	})
	-- Vintage Slavic geometric woven accent strip along backrest
	makePart({
		Name = "SofaPatternBand",
		Size = Vector3.new(12.4, 0.85, 0.22),
		CFrame = sofaCf * CFrame.new(0, 4.4, 1.18),
		Color = terracotta,
		Material = Enum.Material.Fabric,
		CanCollide = false,
		Parent = stage,
	})
	for i = -4, 4 do
		makePart({
			Name = "SofaDiamond_" .. tostring(i),
			Size = Vector3.new(0.55, 0.55, 0.14),
			CFrame = sofaCf * CFrame.new(i * 1.35, 4.4, 1.04) * CFrame.Angles(0, 0, math.rad(45)),
			Color = patternGold,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			Parent = stage,
		})
	end
	for _, side in { -1, 1 } do
		makePart({
			Name = "SofaArm_" .. (if side < 0 then "L" else "R"),
			Size = Vector3.new(1.5, 3.2, 5.2),
			CFrame = sofaCf * CFrame.new(side * 6.4, 2.15, 0),
			Color = PALETTE.CedarWood,
			Material = Enum.Material.Wood,
			Parent = stage,
		})
	end
	-- Little crisp glowing Kapustochka resting on Patrik's sofa!
	makePart({
		Name = "SofaKapustochka",
		Size = Vector3.new(1.75, 1.55, 1.75),
		CFrame = sofaCf * CFrame.new(3.2, 3.2, -0.3),
		Color = Color3.fromRGB(96, 232, 92),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		Parent = stage,
	})
end

local function buildCornerBenches(parent: Instance)
	local polish = Instance.new("Folder")
	polish.Name = "ThemeParkPolish"
	polish.Parent = parent

	local cornerNooks = {
		{ Pos = Vector3.new(-132, 0, 162), Yaw = 35 },
		{ Pos = Vector3.new(132, 0, 162), Yaw = -35 },
		{ Pos = Vector3.new(-132, 0, 28), Yaw = 145 },
		{ Pos = Vector3.new(132, 0, 28), Yaw = -145 },
	}
	for idx, nook in cornerNooks do
		local cf = CFrame.new(nook.Pos) * CFrame.Angles(0, math.rad(nook.Yaw), 0)
		makePart({
			Name = "ParkBenchSeat_" .. tostring(idx),
			Size = Vector3.new(7.4, 0.48, 2.2),
			CFrame = cf * CFrame.new(0, 1.8, 0),
			Color = PALETTE.CedarWood,
			Material = Enum.Material.Wood,
			Parent = polish,
		})
		makePart({
			Name = "ParkBenchBack_" .. tostring(idx),
			Size = Vector3.new(7.4, 1.8, 0.38),
			CFrame = cf * CFrame.new(0, 2.9, 1.0) * CFrame.Angles(math.rad(-10), 0, 0),
			Color = PALETTE.CedarWood,
			Material = Enum.Material.Wood,
			CanCollide = false,
			Parent = polish,
		})
		for _, sx in { -2.8, 2.8 } do
			makePart({
				Name = "ParkBenchLeg",
				Size = Vector3.new(0.45, 1.8, 2.0),
				CFrame = cf * CFrame.new(sx, 0.9, 0),
				Color = PALETTE.ObsidianDark,
				Material = Enum.Material.Metal,
				CanCollide = false,
				Parent = polish,
			})
		end
		buildFlowerPlanter(polish, (cf * CFrame.new(6.4, 0, 0.6)).Position, idx % 2 == 0)
	end
end

local STATION_BUILDERS: { [string]: (Instance, CFrame) -> () } = {
	StarterPackPedestal = buildStarterPackPedestal,
	DailySpinStand = buildDailySpinStand,
	FreeRewardsChest = buildFreeRewardsChest,
	ServerBoostTotem = buildServerBoostTotem,
	VipGoldenLounge = buildVipGoldenLounge,
	PetFuseMachine = buildPetFuseMachine,
}

local function upgradeLobby(lobby: Instance)
	if lobby:GetAttribute(PLAZA_UPGRADE_TAG) == LobbyLayoutConfig.Version then
		return
	end

	-- Remove noisy scattered white polka-dot stepping stones cleanly!
	local oldStones = lobby:FindFirstChild("SteppingStones")
	if oldStones then
		oldStones:Destroy()
	end
	local oldPlaza = lobby:FindFirstChild("M11_ConversionPlaza")
	if oldPlaza then
		oldPlaza:Destroy()
	end

	local plaza = Instance.new("Folder")
	plaza.Name = "M11_ConversionPlaza"

	-- 1. Warm Mid-Tone 60-30-10 Central Plaza (R = 54 studs around Patrik & Spawn, Reflectance = 0!)
	local plazaCenter = LobbyLayoutConfig.PlazaCenter
	local outerCurb = makePart({
		Name = "CentralPlazaOuterCurb",
		Size = Vector3.new(0.16, 113, 113),
		CFrame = CFrame.new(plazaCenter + Vector3.new(0, 0.08, 0))
			* CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.PlazaTrim,
		Material = Enum.Material.Cobblestone,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		Parent = plaza,
	})
	outerCurb.Reflectance = 0
	-- Turned, because the seam in a cylinder's cap would otherwise draw a line from the spawn to the gate
	local mainStone = makePart({
		Name = "CentralPlazaStone",
		Size = Vector3.new(0.22, 108, 108),
		CFrame = CFrame.new(plazaCenter + Vector3.new(0, 0.11, 0))
			* CFrame.Angles(0, math.rad(100), math.rad(90)),
		Color = PALETTE.PlazaStone,
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		Parent = plaza,
	})
	mainStone.Reflectance = 0
	local innerRing = makePart({
		Name = "CentralPlazaInnerRing",
		Size = Vector3.new(0.26, 38, 38),
		CFrame = CFrame.new(Vector3.new(0, 0.13, 108)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.PlazaTrim,
		Material = Enum.Material.Cobblestone,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		Parent = plaza,
	})
	innerRing.Reflectance = 0
	-- Thin matte golden accent ring framing Standing Patrik (Reflectance = 0, never blows out!)
	local patrikGoldOuter = makePart({
		Name = "PatrikGoldenAccentRing",
		Size = Vector3.new(0.27, 31.6, 31.6),
		CFrame = CFrame.new(Vector3.new(0, 0.135, 108)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		Parent = plaza,
	})
	patrikGoldOuter.Reflectance = 0
	local patrikGoldInner = makePart({
		Name = "PatrikGoldenAccentCore",
		Size = Vector3.new(0.28, 29.2, 29.2),
		CFrame = CFrame.new(Vector3.new(0, 0.14, 108)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.PlazaStone,
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		Parent = plaza,
	})
	patrikGoldInner.Reflectance = 0

	for _, path in LobbyLayoutConfig.Paths do
		local delta = path.To - path.From
		buildPaving(
			plaza,
			path.Name,
			CFrame.lookAt((path.From + path.To) / 2, path.To),
			path.Width,
			delta.Magnitude,
			path.Lift
		)
	end
	for _, wing in LobbyLayoutConfig.Wings do
		local floor = CFrame.new(wing.Center) * CFrame.Angles(0, math.rad(wing.Yaw), 0)
		buildPaving(plaza, wing.Name, floor, wing.Width, wing.Depth, WING_LIFT)
	end
	for _, pad in LobbyLayoutConfig.Pads do
		buildPavedPad(plaza, pad.Name, pad.Center, pad.Radius, pad.Lift)
	end

	for name, build in STATION_BUILDERS do
		build(plaza, LobbyLayoutConfig.GetCFrame(name))
	end
	buildLeaderboardsAndPodium(plaza)

	for _, position in LobbyLayoutConfig.Lanterns do
		buildLanternPost(plaza, position)
	end
	for index, position in LobbyLayoutConfig.Planters do
		buildFlowerPlanter(plaza, position, index % 2 == 0)
	end

	buildCanyonAndEdgeFraming(plaza)
	buildSkyVista(plaza)
	buildNorthSpaceHeistGateway(plaza)
	buildPatrikHeroStageAndSofa(plaza)
	buildCornerBenches(plaza)

	plaza.Parent = lobby
	upgradeLobbyPaletteAndPlots(lobby)
	lobby:SetAttribute(PLAZA_UPGRADE_TAG, LobbyLayoutConfig.Version)
end

local LobbyPlazaUpgradeService = {
	Order = 14,
}

function LobbyPlazaUpgradeService.Init()
	local world = Workspace:FindFirstChild("World")
	local lobby = if world then world:FindFirstChild("Lobby") else nil
	if lobby then
		upgradeLobby(lobby)
	end
end

function LobbyPlazaUpgradeService.Start()
	local world = Workspace:FindFirstChild("World")
	local lobby = if world then world:FindFirstChild("Lobby") else nil
	if lobby then
		upgradeLobby(lobby)
	end
end

return table.freeze(LobbyPlazaUpgradeService)
