--!strict
-- Lane B (HYPPY): Deterministic 3D builder for Workspace/World/SkyRings (8 sky biomes, X = 0, Z = -45).
-- The ground below (BorderAndJumpZone) is built by LaunchTerraceBuilder.luau (M15-01).
-- Zero Z-fighting, zero runtime scripts placed inside Workspace.

local CollectionService = game:GetService("CollectionService")

local SKY_CENTER_X = 0
local SKY_CENTER_Z = -45

local PALETTE = {
	TierCommon = Color3.fromRGB(75, 225, 255),
	TierRare = Color3.fromRGB(75, 245, 115),
	TierEpic = Color3.fromRGB(180, 95, 255),
	TierMoon = Color3.fromRGB(182, 216, 255),
	TierLegendary = Color3.fromRGB(255, 205, 50),
	TierCrimson = Color3.fromRGB(255, 65, 118),
	TierMythic = Color3.fromRGB(255, 85, 240),
	CloudWhite = Color3.fromRGB(246, 250, 255),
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
	Shape: Enum.PartType?,
	CollisionGroup: string?,
	CastShadow: boolean?,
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
	if props.CastShadow ~= nil then
		part.CastShadow = props.CastShadow
	end
	if props.CollisionGroup then
		pcall(function()
			part.CollisionGroup = props.CollisionGroup :: string
		end)
	end
	part.Parent = props.Parent
	return part
end

local function addPadSign(
	parent: BasePart,
	title: string,
	subtitle: string,
	accent: Color3,
	yOffset: number
)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PadBillboard"
	gui.Size = UDim2.fromScale(11.5, 3.0)
	gui.StudsOffset = Vector3.new(0, yOffset, 0)
	gui.MaxDistance = 120
	gui.AlwaysOnTop = false
	gui.Parent = parent

	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
	card.BackgroundTransparency = 0.14
	card.BorderSizePixel = 0
	card.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = accent
	stroke.Thickness = 2.4
	stroke.Parent = card

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -10, 0.56, 0)
	titleLbl.Position = UDim2.fromOffset(5, 2)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.Text = title
	titleLbl.TextColor3 = accent
	titleLbl.TextScaled = true
	titleLbl.Parent = card

	local subLbl = Instance.new("TextLabel")
	subLbl.Size = UDim2.new(1, -10, 0.36, 0)
	subLbl.Position = UDim2.new(0, 5, 0.58, 0)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.GothamBold
	subLbl.Text = subtitle
	subLbl.TextColor3 = Color3.fromRGB(238, 244, 255)
	subLbl.TextScaled = true
	subLbl.Parent = card
end

local function buildSkyRingTier(
	parent: Folder,
	name: string,
	rarity: string,
	tierIndex: number,
	altitudeY: number,
	radius: number,
	ringColor: Color3,
	anchorCount: number,
	includeSkyPillar: boolean
)
	local tierFolder = Instance.new("Folder")
	tierFolder.Name = name
	tierFolder:SetAttribute("Rarity", rarity)
	tierFolder:SetAttribute("TierIndex", tierIndex)
	tierFolder:SetAttribute("AltitudeY", altitudeY)
	tierFolder:SetAttribute("Radius", radius)
	tierFolder.Parent = parent

	local center = Vector3.new(SKY_CENTER_X, altitudeY, SKY_CENTER_Z)
	local segmentCount = 20
	local segAngle = (math.pi * 2) / segmentCount
	local chordLen = 2 * radius * math.sin(segAngle * 0.5) + 0.85

	-- Monumental hollow ring made of 20 clean segments (players bounce UP through the center!)
	for i = 0, segmentCount - 1 do
		local theta = i * segAngle
		local segPos = center + Vector3.new(math.cos(theta) * radius, 0, math.sin(theta) * radius)
		local cf = CFrame.lookAt(segPos, center)

		makePart({
			Name = string.format("RingSeg_%02d", i + 1),
			Size = Vector3.new(chordLen, 4.2, 8.5),
			CFrame = cf,
			Color = PALETTE.CloudWhite,
			Material = Enum.Material.SmoothPlastic,
			Parent = tierFolder,
		})
		makePart({
			Name = string.format("RingGlow_%02d", i + 1),
			Size = Vector3.new(chordLen + 0.1, 1.1, 9.1),
			CFrame = cf * CFrame.new(0, 1.85, 0),
			Color = ringColor,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = tierFolder,
		})
	end

	-- EggSpawnAnchors evenly distributed around the ring (or center pedestal for Mythic!)
	if anchorCount == 1 then
		-- Mythic central floating pedestal suspended inside the ring
		makePart({
			Name = "MythicPedestal",
			Size = Vector3.new(2.2, 22, 22),
			CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)),
			Color = PALETTE.CloudWhite,
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Cylinder,
			Parent = tierFolder,
		})
		makePart({
			Name = "MythicPedestalGlow",
			Size = Vector3.new(0.6, 23.4, 23.4),
			CFrame = CFrame.new(center + Vector3.new(0, 1.1, 0))
				* CFrame.Angles(0, 0, math.rad(90)),
			Color = ringColor,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = tierFolder,
		})

		local anchor = makePart({
			Name = string.format("%s_Anchor_1", rarity),
			Size = Vector3.new(3.0, 1.0, 3.0),
			CFrame = CFrame.new(center + Vector3.new(0, 2.2, 0)),
			Color = ringColor,
			Material = Enum.Material.Neon,
			Transparency = 0.65,
			CanCollide = false,
			CastShadow = false,
			Parent = tierFolder,
		})
		anchor:SetAttribute("Rarity", rarity)
		anchor:SetAttribute("TierIndex", tierIndex)
		anchor:SetAttribute("AnchorIndex", 1)
		anchor:SetAttribute("MinY", altitudeY)
		CollectionService:AddTag(anchor, "EggSpawnAnchor")

		addPadSign(
			anchor,
			"TIER 4: MYTHIC RING (Y=1650)",
			"Global Shared Mythic Egg · 2 Shields · Maximum Payout!",
			ringColor,
			9.5
		)
	else
		for aIdx = 1, anchorCount do
			local ang = ((aIdx - 1) / anchorCount) * math.pi * 2
			local aPos = center + Vector3.new(math.cos(ang) * radius, 3.2, math.sin(ang) * radius)
			local anchor = makePart({
				Name = string.format("%s_Anchor_%d", rarity, aIdx),
				Size = Vector3.new(2.8, 0.8, 2.8),
				CFrame = CFrame.new(aPos),
				Color = ringColor,
				Material = Enum.Material.Neon,
				Transparency = 0.65,
				CanCollide = false,
				CastShadow = false,
				Parent = tierFolder,
			})
			anchor:SetAttribute("Rarity", rarity)
			anchor:SetAttribute("TierIndex", tierIndex)
			anchor:SetAttribute("AnchorIndex", aIdx)
			anchor:SetAttribute("MinY", altitudeY)
			CollectionService:AddTag(anchor, "EggSpawnAnchor")
		end
	end

	-- Iconic Mythic Sky Pillar visible all the way from the Safe Home Lobby promenade!
	if includeSkyPillar then
		local pillarH = altitudeY + 260
		makePart({
			Name = "MythicSkyPillar",
			Size = Vector3.new(pillarH, 9.5, 9.5),
			CFrame = CFrame.new(SKY_CENTER_X, pillarH * 0.5, SKY_CENTER_Z)
				* CFrame.Angles(0, 0, math.rad(90)),
			Color = ringColor,
			Material = Enum.Material.Neon,
			Transparency = 0.72,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = tierFolder,
		})
		makePart({
			Name = "MythicSkyPillarCore",
			Size = Vector3.new(pillarH, 3.2, 3.2),
			CFrame = CFrame.new(SKY_CENTER_X, pillarH * 0.5, SKY_CENTER_Z)
				* CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 238, 255),
			Material = Enum.Material.Neon,
			Transparency = 0.45,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = tierFolder,
		})
	end
end

local function addBiomeDecor(
	tierFolder: Folder,
	center: Vector3,
	radius: number,
	biomeStyle: string,
	accentColor: Color3
)
	local count = 8
	for i = 1, count do
		local ang = ((i - 1) / count) * math.pi * 2 + 0.35
		local dist = radius + 16 + (i % 2) * 8
		local p = center
			+ Vector3.new(math.cos(ang) * dist, ((i % 3) - 1) * 9, math.sin(ang) * dist)

		if biomeStyle == "Clouds" then
			makePart({
				Name = "CloudPuff_" .. tostring(i),
				Size = Vector3.new(16, 7.5, 12),
				CFrame = CFrame.new(p),
				Color = PALETTE.CloudWhite,
				Material = Enum.Material.SmoothPlastic,
				Shape = Enum.PartType.Ball,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = tierFolder,
			})
		elseif biomeStyle == "Crystals" then
			makePart({
				Name = "EmeraldCrystal_" .. tostring(i),
				Size = Vector3.new(4.2, 16, 4.2),
				CFrame = CFrame.new(p) * CFrame.Angles(math.rad(16), ang, math.rad(-14)),
				Color = accentColor,
				Material = Enum.Material.Neon,
				Transparency = 0.25,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = tierFolder,
			})
		elseif biomeStyle == "Moon" then
			local moonSize = if i == 1 then 34 else 11 + (i % 3) * 4
			makePart({
				Name = "MoonRock_" .. tostring(i),
				Size = Vector3.new(moonSize, moonSize, moonSize),
				CFrame = CFrame.new(p),
				Color = if i == 1
					then Color3.fromRGB(218, 226, 240)
					else Color3.fromRGB(152, 164, 186),
				Material = Enum.Material.Slate,
				Shape = Enum.PartType.Ball,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = tierFolder,
			})
		elseif biomeStyle == "Sun" then
			local flareSize = if i == 1 then 38 else 12 + (i % 3) * 4
			makePart({
				Name = "SolarFlareOrb_" .. tostring(i),
				Size = Vector3.new(flareSize, flareSize, flareSize),
				CFrame = CFrame.new(p),
				Color = if i % 2 == 0
					then Color3.fromRGB(255, 130, 32)
					else Color3.fromRGB(255, 220, 75),
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = tierFolder,
			})
		elseif biomeStyle == "Crimson" then
			makePart({
				Name = "CrimsonStar_" .. tostring(i),
				Size = Vector3.new(7, 22, 7),
				CFrame = CFrame.new(p) * CFrame.Angles(ang, ang * 0.5, math.rad(35)),
				Color = accentColor,
				Material = Enum.Material.Neon,
				Transparency = 0.18,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = tierFolder,
			})
		elseif biomeStyle == "Aurora" then
			makePart({
				Name = "AuroraRibbon_" .. tostring(i),
				Size = Vector3.new(2.2, 46, 28),
				CFrame = CFrame.lookAt(p, center),
				Color = if i % 2 == 0
					then Color3.fromRGB(70, 245, 255)
					else Color3.fromRGB(255, 95, 248),
				Material = Enum.Material.Neon,
				Transparency = 0.42,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = tierFolder,
			})
		end
	end
end

local function buildSkyRings(worldRoot: Folder)
	local existing = worldRoot:FindFirstChild("SkyRings")
	if existing then
		existing:Destroy()
	end

	local ringsFolder = Instance.new("Folder")
	ringsFolder.Name = "SkyRings"
	ringsFolder.Parent = worldRoot

	-- Full 8-Biome Sky & Space Tower along the vertical launch column (X=0, Z=-45):
	-- Cloud Kingdom -> Emerald Skyline -> Edge of Space -> The Moon -> The Sun -> Crimson Nebula -> The Multiverse!
	buildSkyRingTier(
		ringsFolder,
		"Tier1_Common",
		"Common",
		1,
		150,
		46,
		PALETTE.TierCommon,
		6,
		false
	)
	local t1 = ringsFolder:FindFirstChild("Tier1_Common")
	if t1 and t1:IsA("Folder") then
		addBiomeDecor(
			t1,
			Vector3.new(SKY_CENTER_X, 150, SKY_CENTER_Z),
			46,
			"Clouds",
			PALETTE.TierCommon
		)
	end

	buildSkyRingTier(ringsFolder, "Tier2_Rare", "Rare", 2, 380, 54, PALETTE.TierRare, 3, false)
	local t2 = ringsFolder:FindFirstChild("Tier2_Rare")
	if t2 and t2:IsA("Folder") then
		addBiomeDecor(
			t2,
			Vector3.new(SKY_CENTER_X, 380, SKY_CENTER_Z),
			54,
			"Crystals",
			PALETTE.TierRare
		)
	end

	buildSkyRingTier(ringsFolder, "Tier2_Epic", "Epic", 3, 640, 60, PALETTE.TierEpic, 2, false)

	buildSkyRingTier(ringsFolder, "Biome_TheMoon", "Epic", 4, 920, 64, PALETTE.TierMoon, 0, false)
	local tMoon = ringsFolder:FindFirstChild("Biome_TheMoon")
	if tMoon and tMoon:IsA("Folder") then
		addBiomeDecor(
			tMoon,
			Vector3.new(SKY_CENTER_X, 920, SKY_CENTER_Z),
			64,
			"Moon",
			PALETTE.TierMoon
		)
	end

	buildSkyRingTier(
		ringsFolder,
		"Tier3_Legendary",
		"Legendary",
		5,
		1220,
		68,
		PALETTE.TierLegendary,
		2,
		false
	)
	local tSun = ringsFolder:FindFirstChild("Tier3_Legendary")
	if tSun and tSun:IsA("Folder") then
		addBiomeDecor(
			tSun,
			Vector3.new(SKY_CENTER_X, 1220, SKY_CENTER_Z),
			68,
			"Sun",
			PALETTE.TierLegendary
		)
	end

	buildSkyRingTier(
		ringsFolder,
		"Biome_CrimsonNebula",
		"Legendary",
		6,
		1520,
		64,
		PALETTE.TierCrimson,
		0,
		false
	)
	local tCrim = ringsFolder:FindFirstChild("Biome_CrimsonNebula")
	if tCrim and tCrim:IsA("Folder") then
		addBiomeDecor(
			tCrim,
			Vector3.new(SKY_CENTER_X, 1520, SKY_CENTER_Z),
			64,
			"Crimson",
			PALETTE.TierCrimson
		)
	end

	buildSkyRingTier(
		ringsFolder,
		"Tier4_Mythic",
		"Mythic",
		7,
		1850,
		46,
		PALETTE.TierMythic,
		1,
		true
	)
	local tMyth = ringsFolder:FindFirstChild("Tier4_Mythic")
	if tMyth and tMyth:IsA("Folder") then
		addBiomeDecor(
			tMyth,
			Vector3.new(SKY_CENTER_X, 1850, SKY_CENTER_Z),
			46,
			"Aurora",
			PALETTE.TierMythic
		)
	end
end

local JumpAndSkyWorldBuilder = {}

function JumpAndSkyWorldBuilder.Build(worldRoot: Folder)
	buildSkyRings(worldRoot)
end

return table.freeze(JumpAndSkyWorldBuilder)
