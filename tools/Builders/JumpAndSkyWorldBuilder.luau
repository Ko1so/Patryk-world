--!strict
-- Lane B (HYPPY): Deterministic 3D builder for Workspace/World/BorderAndJumpZone & Workspace/World/SkyRings.
-- Sunny Cloud Canyon aesthetic matching LobbyWorldBuilder:
--   - Z = 0 Border Line ("SAFE HOME | HEIST & RUN ZONE") + 45-stud transparent OneWayReturnWall
--   - Jump Zone (Z = -85..0, X = -180..+180): 8 gold BouncePads, 2 blue EmptyReturnPads, 3 orange ChaserInterceptPads
--   - SkyRings (center X = 0, Z = -45): Tier1_Common (Y=150, 6 anchors), Tier2_Rare (Y=420, 3 anchors),
--     Tier2_Epic (Y=660, 2 anchors), Tier3_Legendary (Y=900, 2 anchors), Tier4_Mythic (Y=1650, 1 anchor + Sky Pillar)
-- Zero Z-fighting, zero runtime scripts placed inside Workspace.

local CollectionService = game:GetService("CollectionService")

local SKY_CENTER_X = 0
local SKY_CENTER_Z = -45

local PALETTE = {
	JumpSurface = Color3.fromRGB(236, 228, 210),
	JumpAccent = Color3.fromRGB(214, 200, 174),
	CliffUpper = Color3.fromRGB(220, 194, 160),
	CliffDeep = Color3.fromRGB(178, 154, 128),
	BorderSafe = Color3.fromRGB(255, 215, 0),
	BorderDanger = Color3.fromRGB(255, 68, 68),
	OneWayGlass = Color3.fromRGB(255, 110, 90),
	BounceGold = Color3.fromRGB(255, 205, 55),
	BounceRim = Color3.fromRGB(72, 62, 54),
	ReturnBlue = Color3.fromRGB(70, 175, 255),
	InterceptOrange = Color3.fromRGB(255, 130, 30),
	TierCommon = Color3.fromRGB(75, 225, 255),
	TierRare = Color3.fromRGB(75, 245, 115),
	TierEpic = Color3.fromRGB(180, 95, 255),
	TierLegendary = Color3.fromRGB(255, 205, 50),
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

local function buildBorderAndJumpZone(worldRoot: Folder)
	local existing = worldRoot:FindFirstChild("BorderAndJumpZone")
	if existing then
		existing:Destroy()
	end

	local zoneFolder = Instance.new("Folder")
	zoneFolder.Name = "BorderAndJumpZone"
	zoneFolder.Parent = worldRoot

	-- 1. Grounded Jump Zone Terrace (X = -180..+180, Z = -85..0, top Y = 0)
	makePart({
		Name = "JumpZoneDeck",
		Size = Vector3.new(360, 4, 85),
		CFrame = CFrame.new(0, -2, -42.5),
		Color = PALETTE.JumpSurface,
		Material = Enum.Material.SmoothPlastic,
		Parent = zoneFolder,
	})
	makePart({
		Name = "JumpZoneCliffUpper",
		Size = Vector3.new(356, 18, 82),
		CFrame = CFrame.new(0, -13, -42.5),
		Color = PALETTE.CliffUpper,
		Material = Enum.Material.Sandstone,
		CanCollide = false,
		CanQuery = false,
		Parent = zoneFolder,
	})
	makePart({
		Name = "JumpZoneCliffDeep",
		Size = Vector3.new(344, 34, 74),
		CFrame = CFrame.new(0, -39, -42.5),
		Color = PALETTE.CliffDeep,
		Material = Enum.Material.Slate,
		CanCollide = false,
		CanQuery = false,
		Parent = zoneFolder,
	})

	-- Decorative circular arena inlay directly beneath the SkyRings center (X = 0, Z = -45)
	makePart({
		Name = "SkyTargetInlayOuter",
		Size = Vector3.new(0.14, 118, 118),
		CFrame = CFrame.new(SKY_CENTER_X, 0.07, SKY_CENTER_Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.JumpAccent,
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		Parent = zoneFolder,
	})
	makePart({
		Name = "SkyTargetInlayInner",
		Size = Vector3.new(0.18, 64, 64),
		CFrame = CFrame.new(SKY_CENTER_X, 0.09, SKY_CENTER_Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.CloudWhite,
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		Parent = zoneFolder,
	})

	-- 2. Glowing Yellow-Red Border Line at Z = 0 + 45-stud OneWayReturnWall
	local borderFolder = Instance.new("Folder")
	borderFolder.Name = "BorderLine"
	borderFolder.Parent = zoneFolder

	makePart({
		Name = "BorderSafeStrip",
		Size = Vector3.new(360, 0.22, 1.4),
		CFrame = CFrame.new(0, 0.11, 0.72),
		Color = PALETTE.BorderSafe,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = borderFolder,
	})
	makePart({
		Name = "BorderDangerStrip",
		Size = Vector3.new(360, 0.22, 1.4),
		CFrame = CFrame.new(0, 0.11, -0.72),
		Color = PALETTE.BorderDanger,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = borderFolder,
	})

	-- 45-stud tall one-way return barrier along Z = 0 (SafeZone passes freely, InRun blocked!)
	local oneWayWall = makePart({
		Name = "OneWayReturnWall",
		Size = Vector3.new(360, 45, 2.2),
		CFrame = CFrame.new(0, 22.5, 0),
		Color = PALETTE.OneWayGlass,
		Material = Enum.Material.ForceField,
		Transparency = 0.86,
		CanCollide = true,
		CanQuery = false,
		CastShadow = false,
		CollisionGroup = "OneWayReturnWall",
		Parent = borderFolder,
	})
	CollectionService:AddTag(oneWayWall, "OneWayWall")

	-- Framing border pylons & clear readable warning banner above the Z = 0 border
	for _, xPost in { -140, -70, 70, 140 } do
		makePart({
			Name = "BorderPylon",
			Size = Vector3.new(2.8, 12, 2.8),
			CFrame = CFrame.new(xPost, 6, 0),
			Color = Color3.fromRGB(48, 54, 68),
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
			Parent = borderFolder,
		})
		makePart({
			Name = "BorderPylonBeacon",
			Size = Vector3.new(2.2, 2.2, 2.2),
			CFrame = CFrame.new(xPost, 13.1, 0),
			Color = PALETTE.BorderDanger,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = borderFolder,
		})
	end

	local borderSignAnchor = makePart({
		Name = "BorderSignAnchor",
		Size = Vector3.new(2, 2, 2),
		CFrame = CFrame.new(0, 12, 0),
		Color = PALETTE.BorderSafe,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = borderFolder,
	})
	addPadSign(
		borderSignAnchor,
		"SAFE HOME  |  HEIST & RUN ZONE",
		"One-Way Border · Grab Sky Eggs & Escape via Extraction Portals!",
		PALETTE.BorderSafe,
		2.5
	)

	-- 3. 8 Golden BouncePads (Z = -75..-12, X = -105..+105)
	local bounceFolder = Instance.new("Folder")
	bounceFolder.Name = "BouncePads"
	bounceFolder.Parent = zoneFolder

	local bounceCoords = {
		Vector3.new(-82, 0, -24),
		Vector3.new(-34, 0, -22),
		Vector3.new(34, 0, -22),
		Vector3.new(82, 0, -24),
		Vector3.new(-66, 0, -56),
		Vector3.new(-22, 0, -48),
		Vector3.new(22, 0, -48),
		Vector3.new(66, 0, -56),
	}
	for idx, pos in bounceCoords do
		local padModel = Instance.new("Model")
		padModel.Name = string.format("BouncePad_%d", idx)
		padModel.Parent = bounceFolder

		makePart({
			Name = "PadBase",
			Size = Vector3.new(1.1, 13.4, 13.4),
			CFrame = CFrame.new(pos + Vector3.new(0, 0.55, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = PALETTE.BounceRim,
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			Parent = padModel,
		})
		local padTop = makePart({
			Name = "BouncePad",
			Size = Vector3.new(0.7, 11.2, 11.2),
			CFrame = CFrame.new(pos + Vector3.new(0, 1.25, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = PALETTE.BounceGold,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			CastShadow = false,
			Parent = padModel,
		})
		padTop:SetAttribute("PadIndex", idx)
		CollectionService:AddTag(padTop, "BouncePad")
		padModel.PrimaryPart = padTop

		local pl = Instance.new("PointLight")
		pl.Color = PALETTE.BounceGold
		pl.Brightness = 1.4
		pl.Range = 22
		pl.Shadows = false
		pl.Parent = padTop

		if idx == 2 or idx == 3 then
			addPadSign(
				padTop,
				"SKY BOUNCE PAD",
				"Step on & time Space for Max Altitude!",
				PALETTE.BounceGold,
				5.2
			)
		end
	end

	-- 4. 2 Blue EmptyReturnPads (X = +-95, Z = -20) — returns non-carriers safely to Lobby
	local returnFolder = Instance.new("Folder")
	returnFolder.Name = "EmptyReturnPads"
	returnFolder.Parent = zoneFolder

	for idx, xPos in { -95, 95 } do
		local pos = Vector3.new(xPos, 0, -20)
		makePart({
			Name = string.format("EmptyReturnBase_%d", idx),
			Size = Vector3.new(1.0, 12.2, 12.2),
			CFrame = CFrame.new(pos + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(36, 52, 78),
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			Parent = returnFolder,
		})
		local retPad = makePart({
			Name = string.format("EmptyReturnPad_%d", idx),
			Size = Vector3.new(0.65, 10.2, 10.2),
			CFrame = CFrame.new(pos + Vector3.new(0, 1.15, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = PALETTE.ReturnBlue,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			CastShadow = false,
			Parent = returnFolder,
		})
		retPad:SetAttribute("PadIndex", idx)
		CollectionService:AddTag(retPad, "EmptyReturnPad")

		addPadSign(
			retPad,
			"EMPTY RETURN PAD",
			"Return to Safe Home (No Egg Carried!)",
			PALETTE.ReturnBlue,
			5.4
		)
	end

	-- 5. 3 Orange ChaserInterceptPads (RGB 255, 130, 30; TargetSector = 1 or 3)
	local interceptFolder = Instance.new("Folder")
	interceptFolder.Name = "ChaserInterceptPads"
	interceptFolder.Parent = zoneFolder

	local interceptSpecs = {
		{ Pos = Vector3.new(-62, 0, -72), TargetSector = 1, Label = "SECTOR 1" },
		{ Pos = Vector3.new(0, 0, -74), TargetSector = 1, Label = "SECTOR 1" },
		{ Pos = Vector3.new(62, 0, -72), TargetSector = 3, Label = "SECTOR 3" },
	}
	for idx, spec in interceptSpecs do
		makePart({
			Name = string.format("InterceptBase_%d", idx),
			Size = Vector3.new(12.5, 1.1, 12.5),
			CFrame = CFrame.new(spec.Pos + Vector3.new(0, 0.55, 0)),
			Color = Color3.fromRGB(58, 42, 34),
			Material = Enum.Material.Metal,
			Parent = interceptFolder,
		})
		local pad = makePart({
			Name = string.format("ChaserInterceptPad_%d", idx),
			Size = Vector3.new(10.5, 0.7, 10.5),
			CFrame = CFrame.new(spec.Pos + Vector3.new(0, 1.25, 0)),
			Color = PALETTE.InterceptOrange,
			Material = Enum.Material.Neon,
			CastShadow = false,
			Parent = interceptFolder,
		})
		pad:SetAttribute("PadIndex", idx)
		pad:SetAttribute("TargetSector", spec.TargetSector)
		CollectionService:AddTag(pad, "ChaserInterceptPad")

		addPadSign(
			pad,
			"INTERCEPT -> " .. spec.Label,
			"Chasers Only (No Egg) · Cut Off Carriers!",
			PALETTE.InterceptOrange,
			5.6
		)
	end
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

local function buildSkyRings(worldRoot: Folder)
	local existing = worldRoot:FindFirstChild("SkyRings")
	if existing then
		existing:Destroy()
	end

	local ringsFolder = Instance.new("Folder")
	ringsFolder.Name = "SkyRings"
	ringsFolder.Parent = worldRoot

	-- 4 Primary Sky Ring Tiers (+ Epic mid-tier ring matching EggConfig.MinY = 660)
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
	buildSkyRingTier(ringsFolder, "Tier2_Rare", "Rare", 2, 420, 56, PALETTE.TierRare, 3, false)
	buildSkyRingTier(ringsFolder, "Tier2_Epic", "Epic", 2, 660, 62, PALETTE.TierEpic, 2, false)
	buildSkyRingTier(
		ringsFolder,
		"Tier3_Legendary",
		"Legendary",
		3,
		900,
		68,
		PALETTE.TierLegendary,
		2,
		false
	)
	buildSkyRingTier(
		ringsFolder,
		"Tier4_Mythic",
		"Mythic",
		4,
		1650,
		42,
		PALETTE.TierMythic,
		1,
		true
	)
end

local JumpAndSkyWorldBuilder = {}

function JumpAndSkyWorldBuilder.Build(worldRoot: Folder)
	buildBorderAndJumpZone(worldRoot)
	buildSkyRings(worldRoot)
end

return table.freeze(JumpAndSkyWorldBuilder)
