--!strict
-- M11-02: High-Conversion Lobby Central Plaza Redesign & Visual Density Overhaul (Order = 14).
-- Automatically upgrades Workspace/World/Lobby cleanly on server boot (100% preserving Plot_1..8,
-- Dance Pads, Standing Patrik, Shops & ValleyHills!) so every live server & Team Create Playtest
-- immediately gets:
--   1. Stone-paved Central Plaza (R=54 studs) + clean flagstone walkways (replaces noisy polka dots!)
--   2. 10-Second Sightline Conversion Ring right around Spawn & Patrik:
--      - StarterPackPedestal (rotating 3D egg/pet showcase, 75% OFF Starter Pack!)
--      - ServerBoostTotem (2x Server Luck / 2x Server Cash social gift totem at Z=32!)
--      - VipGoldenLounge (visible golden archway, velvet ropes, 15m VIP Chest & 3x VIP Dance Pad!)
--      - PetFuseMachine (5x -> Golden 2.5x, 5x Gold -> Rainbow 5x chamber!)
--      - DailySpinStand (physical 3D Spin Wheel right beside Spawn!)
--      - FreeRewardsChest (12-Step Playtime Gifts chest!)
--      - LobbyLeaderboards (3 Giant 3D Leaderboards + 3-Step Champion Avatar Podium!)
--   3. Warm lantern posts, festive pennant banners & planter bushes (zero empty green void, 60 FPS!).

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local PLAZA_UPGRADE_TAG = "M11_PlazaVersion"
local TARGET_VERSION = 2

local PALETTE = {
	PlazaStone = Color3.fromRGB(232, 228, 218),
	PlazaTrim = Color3.fromRGB(206, 198, 182),
	GoldRoyal = Color3.fromRGB(255, 206, 52),
	GoldGlow = Color3.fromRGB(255, 226, 86),
	Obsidian = Color3.fromRGB(34, 38, 54),
	Marble = Color3.fromRGB(246, 244, 238),
	Crimson = Color3.fromRGB(214, 38, 52),
	CyanGlow = Color3.fromRGB(48, 232, 255),
	LimeGlow = Color3.fromRGB(78, 255, 118),
	MagentaGlow = Color3.fromRGB(255, 84, 232),
	CedarWood = Color3.fromRGB(168, 102, 50),
	CedarDark = Color3.fromRGB(118, 68, 34),
	BushGreenA = Color3.fromRGB(64, 188, 68),
	BushGreenB = Color3.fromRGB(92, 218, 82),
	FlowerPink = Color3.fromRGB(255, 116, 182),
	FlowerYellow = Color3.fromRGB(255, 224, 62),
	LanternWarm = Color3.fromRGB(255, 232, 152),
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

local function createFloatingTitle(
	parent: BasePart,
	offset: Vector3,
	title: string,
	subtitle: string,
	titleColor: Color3,
	scaleW: number?
)
	local bb = Instance.new("BillboardGui")
	bb.Name = "LandmarkTitle"
	bb.Size = UDim2.fromScale(scaleW or 15, 4.4)
	bb.StudsOffset = offset
	bb.AlwaysOnTop = false
	bb.MaxDistance = 175
	bb.Parent = parent

	local tLbl = Instance.new("TextLabel")
	tLbl.Name = "TitleLabel"
	tLbl.Size = UDim2.fromScale(1, 0.58)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.FredokaOne
	tLbl.Text = title
	tLbl.TextColor3 = titleColor
	tLbl.TextStrokeColor3 = Color3.fromRGB(16, 18, 26)
	tLbl.TextStrokeTransparency = 0
	tLbl.TextScaled = true
	tLbl.Parent = bb

	local sLbl = Instance.new("TextLabel")
	sLbl.Name = "SubLabel"
	sLbl.Size = UDim2.fromScale(1, 0.36)
	sLbl.Position = UDim2.fromScale(0, 0.62)
	sLbl.BackgroundTransparency = 1
	sLbl.Font = Enum.Font.FredokaOne
	sLbl.Text = subtitle
	sLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	sLbl.TextStrokeColor3 = Color3.fromRGB(16, 18, 26)
	sLbl.TextStrokeTransparency = 0.05
	sLbl.TextScaled = true
	sLbl.Parent = bb
end

local function addPrompt(
	parent: BasePart,
	name: string,
	actionText: string,
	objectText: string,
	keyCode: Enum.KeyCode?,
	maxDist: number?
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
	prompt.Parent = parent
	return prompt
end

local function buildPavedPath(
	parent: Instance,
	name: string,
	pA: Vector3,
	pB: Vector3,
	width: number
)
	local delta = pB - pA
	local len = delta.Magnitude
	if len < 1 then
		return
	end
	local mid = (pA + pB) * 0.5
	local cf = CFrame.lookAt(mid, pB)

	makePart({
		Name = name .. "_Border",
		Size = Vector3.new(width + 2.2, 0.14, len + 1.4),
		CFrame = cf * CFrame.new(0, 0.07, 0),
		Color = PALETTE.PlazaTrim,
		Material = Enum.Material.Cobblestone,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = name .. "_Deck",
		Size = Vector3.new(width, 0.18, len + 0.6),
		CFrame = cf * CFrame.new(0, 0.10, 0),
		Color = PALETTE.PlazaStone,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
end

local function buildLanternPost(parent: Instance, pos: Vector3)
	makePart({
		Name = "LanternBase",
		Size = Vector3.new(1.8, 1.2, 1.8),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.6, 0)),
		Color = PALETTE.Obsidian,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "LanternPole",
		Size = Vector3.new(0.75, 11.5, 0.75),
		CFrame = CFrame.new(pos + Vector3.new(0, 6.2, 0)),
		Color = PALETTE.CedarDark,
		Material = Enum.Material.Wood,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	local bulb = makePart({
		Name = "LanternBulb",
		Size = Vector3.new(1.9, 2.2, 1.9),
		CFrame = CFrame.new(pos + Vector3.new(0, 12.6, 0)),
		Color = PALETTE.LanternWarm,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	makePart({
		Name = "LanternCap",
		Size = Vector3.new(2.6, 0.6, 2.6),
		CFrame = CFrame.new(pos + Vector3.new(0, 13.9, 0)),
		Color = PALETTE.GoldRoyal,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	local light = Instance.new("PointLight")
	light.Color = PALETTE.LanternWarm
	light.Brightness = 0.85
	light.Range = 24
	light.Shadows = false
	light.Parent = bulb
end

local function buildFlowerPlanter(parent: Instance, pos: Vector3, alt: boolean)
	makePart({
		Name = "PlanterBox",
		Size = Vector3.new(5.6, 1.8, 5.6),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.9, 0)),
		Color = PALETTE.CedarWood,
		Material = Enum.Material.Wood,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "BushMain",
		Size = Vector3.new(4.8, 2.6, 4.8),
		CFrame = CFrame.new(pos + Vector3.new(0, 2.6, 0)),
		Color = if alt then PALETTE.BushGreenB else PALETTE.BushGreenA,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "FlowerAccent",
		Size = Vector3.new(1.2, 1.2, 1.2),
		CFrame = CFrame.new(pos + Vector3.new(1.2, 3.6, -1.0)),
		Color = if alt then PALETTE.FlowerPink else PALETTE.FlowerYellow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
end

-- 1. STARTER PACK & EXCLUSIVE EGG 3D PEDESTAL (X = -32, Z = 76 — directly beside Spawn!)
local function buildStarterPackPedestal(parent: Instance, center: Vector3)
	local m = Instance.new("Model")
	m.Name = "StarterPackPedestal"
	m.Parent = parent

	makePart({
		Name = "BaseRing",
		Size = Vector3.new(1.0, 12.6, 12.6),
		CFrame = CFrame.new(center + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.Marble,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	makePart({
		Name = "GoldTrim",
		Size = Vector3.new(0.45, 13.1, 13.1),
		CFrame = CFrame.new(center + Vector3.new(0, 1.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	local plinth = makePart({
		Name = "TopPlinth",
		Size = Vector3.new(2.2, 8.6, 8.6),
		CFrame = CFrame.new(center + Vector3.new(0, 2.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.Obsidian,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	local glowDisc = makePart({
		Name = "ShowcaseAnchor",
		Size = Vector3.new(0.3, 6.8, 6.8),
		CFrame = CFrame.new(center + Vector3.new(0, 3.45, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.CyanGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CastShadow = false,
		Parent = m,
	})
	m.PrimaryPart = plinth

	for _, deg in { 45, 135, 225, 315 } do
		local rad = math.rad(deg)
		local px = center.X + math.cos(rad) * 4.8
		local pz = center.Z + math.sin(rad) * 4.8
		makePart({
			Name = "CornerObelisk",
			Size = Vector3.new(1.1, 4.4, 1.1),
			CFrame = CFrame.new(px, 2.8, pz) * CFrame.Angles(0, rad, 0),
			Color = PALETTE.GoldRoyal,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = m,
		})
		makePart({
			Name = "ObeliskTip",
			Size = Vector3.new(0.95, 0.95, 0.95),
			CFrame = CFrame.new(px, 5.4, pz) * CFrame.Angles(math.rad(45), rad, math.rad(45)),
			Color = PALETTE.LimeGlow,
			Material = Enum.Material.Neon,
			CanCollide = false,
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
	createFloatingTitle(
		glowDisc,
		Vector3.new(0, 7.2, 0),
		"STARTER PACK — 75% OFF!",
		"OP Brainrot + Festive Eggs + $2,500 · 99 R$",
		PALETTE.LimeGlow,
		17
	)
end

-- 2. SOCIAL SERVER BOOST TOTEM (X = 36, Z = 32 — right at the Z=0 Jump/Run gateway!)
local function buildServerBoostTotem(parent: Instance, center: Vector3)
	local m = Instance.new("Model")
	m.Name = "ServerBoostTotem"
	m.Parent = parent

	local base = makePart({
		Name = "TotemBase",
		Size = Vector3.new(9.5, 2.6, 9.5),
		CFrame = CFrame.new(center + Vector3.new(0, 1.3, 0)),
		Color = PALETTE.Obsidian,
		Parent = m,
	})
	makePart({
		Name = "TotemShaft",
		Size = Vector3.new(4.2, 13.5, 4.2),
		CFrame = CFrame.new(center + Vector3.new(0, 9.2, 0)),
		Color = PALETTE.Obsidian,
		Parent = m,
	})
	local core = makePart({
		Name = "TotemCore",
		Size = Vector3.new(2.2, 15.2, 2.2),
		CFrame = CFrame.new(center + Vector3.new(0, 10.2, 0)),
		Color = PALETTE.CyanGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = m,
	})
	for _, ry in { 5.4, 9.6, 13.8 } do
		makePart({
			Name = "TotemRing",
			Size = Vector3.new(6.2, 0.75, 6.2),
			CFrame = CFrame.new(center + Vector3.new(0, ry, 0)),
			Color = if ry == 9.6 then PALETTE.GoldGlow else PALETTE.GoldRoyal,
			Material = if ry == 9.6 then Enum.Material.Neon else Enum.Material.Metal,
			CanCollide = false,
			Parent = m,
		})
	end
	for _, sx in { -1, 1 } do
		makePart({
			Name = "TotemWing",
			Size = Vector3.new(4.2, 6.8, 1.0),
			CFrame = CFrame.new(center + Vector3.new(sx * 4.2, 9.6, 0))
				* CFrame.Angles(0, 0, math.rad(sx * 14)),
			Color = PALETTE.GoldRoyal,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = m,
		})
		makePart({
			Name = "TotemWingGlow",
			Size = Vector3.new(2.8, 4.8, 1.25),
			CFrame = CFrame.new(center + Vector3.new(sx * 4.2, 9.6, 0))
				* CFrame.Angles(0, 0, math.rad(sx * 14)),
			Color = PALETTE.LimeGlow,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
			Parent = m,
		})
	end
	local crystal = makePart({
		Name = "ApexCrystal",
		Size = Vector3.new(3.6, 3.6, 3.6),
		CFrame = CFrame.new(center + Vector3.new(0, 19.2, 0))
			* CFrame.Angles(math.rad(45), math.rad(45), 0),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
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
		16
	)
	CollectionService:AddTag(m, "ServerBoostTotem")
	createFloatingTitle(
		crystal,
		Vector3.new(0, 4.8, 0),
		"SERVER BOOST TOTEM",
		"[E] 2x LUCK (99 R$) · [F] 2x CASH (149 R$)",
		PALETTE.GoldGlow,
		18
	)
end

-- 3. VISIBLE 3D VIP GOLDEN LOUNGE (X = 112, Z = 108 — right off East Central Plaza!)
local function buildVipGoldenLounge(parent: Instance, center: Vector3)
	local m = Instance.new("Model")
	m.Name = "VipGoldenLounge"
	m.Parent = parent

	-- Golden marble patio floor facing West (-X) directly into Central Plaza!
	local patio = makePart({
		Name = "VipPatioFloor",
		Size = Vector3.new(38, 0.5, 36),
		CFrame = CFrame.new(center + Vector3.new(0, 0.25, 0)),
		Color = PALETTE.Marble,
		Material = Enum.Material.Marble,
		Parent = m,
	})
	makePart({
		Name = "VipGoldBorder",
		Size = Vector3.new(40, 0.34, 38),
		CFrame = CFrame.new(center + Vector3.new(0, 0.17, 0)),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = m,
	})
	m.PrimaryPart = patio

	-- Monumental Golden VIP Archway on West entrance (X = center.X - 19)
	local archX = center.X - 19
	for _, sz in { -1, 1 } do
		makePart({
			Name = "ArchPillar",
			Size = Vector3.new(3.2, 14.5, 3.2),
			CFrame = CFrame.new(archX, 7.25, center.Z + sz * 8.2),
			Color = PALETTE.Marble,
			Parent = m,
		})
		makePart({
			Name = "ArchPillarGold",
			Size = Vector3.new(3.6, 1.4, 3.6),
			CFrame = CFrame.new(archX, 14.2, center.Z + sz * 8.2),
			Color = PALETTE.GoldRoyal,
			Material = Enum.Material.Metal,
			Parent = m,
		})
	end
	local archBeam = makePart({
		Name = "ArchBeam",
		Size = Vector3.new(3.2, 2.8, 20.4),
		CFrame = CFrame.new(archX, 15.8, center.Z),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Parent = m,
	})
	makePart({
		Name = "ArchCrimsonInlay",
		Size = Vector3.new(3.5, 1.4, 16.2),
		CFrame = CFrame.new(archX, 15.8, center.Z),
		Color = PALETTE.Crimson,
		CanCollide = false,
		Parent = m,
	})
	makePart({
		Name = "ArchCrown",
		Size = Vector3.new(2.8, 2.8, 4.4),
		CFrame = CFrame.new(archX, 18.4, center.Z),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = m,
	})
	createFloatingTitle(
		archBeam,
		Vector3.new(0, 5.2, 0),
		"VIP GOLDEN LOUNGE",
		"3x VIP Dance Pad · Free VIP Chest every 15m!",
		PALETTE.GoldGlow,
		18
	)

	-- Translucent Golden VIP Gate Barrier (server/client lets VIPs through, prompts non-VIPs!)
	local barrier = makePart({
		Name = "VipGateBarrier",
		Size = Vector3.new(1.4, 14.2, 13.6),
		CFrame = CFrame.new(archX, 7.1, center.Z),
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

	-- Perimeter golden ropes around N / S / E edges of the VIP patio
	makePart({
		Name = "VipFenceNorth",
		Size = Vector3.new(38, 4.2, 1.2),
		CFrame = CFrame.new(center + Vector3.new(0, 2.1, -18)),
		Color = PALETTE.Crimson,
		Parent = m,
	})
	makePart({
		Name = "VipFenceSouth",
		Size = Vector3.new(38, 4.2, 1.2),
		CFrame = CFrame.new(center + Vector3.new(0, 2.1, 18)),
		Color = PALETTE.Crimson,
		Parent = m,
	})
	makePart({
		Name = "VipFenceEast",
		Size = Vector3.new(1.2, 4.2, 36),
		CFrame = CFrame.new(center + Vector3.new(19, 2.1, 0)),
		Color = PALETTE.Crimson,
		Parent = m,
	})

	-- Inside VIP Lounge: 1) VIP Golden Treasure Chest (claimable every 15m!)
	local chestPos = center + Vector3.new(6, 0.5, -8)
	local vipChest = makePart({
		Name = "VipChestBody",
		Size = Vector3.new(5.6, 3.2, 3.8),
		CFrame = CFrame.new(chestPos + Vector3.new(0, 2.0, 0)),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Parent = m,
	})
	makePart({
		Name = "VipChestLid",
		Size = Vector3.new(5.8, 1.4, 4.0),
		CFrame = CFrame.new(chestPos + Vector3.new(0, 4.1, 0)),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = m,
	})
	CollectionService:AddTag(vipChest, "VipDailyChest")
	addPrompt(
		vipChest,
		"VipChestPrompt",
		"Claim VIP Chest",
		"VIP Bonus Cash + 5m 2x Heat (15m cooldown)",
		Enum.KeyCode.E,
		14
	)
	createFloatingTitle(
		vipChest,
		Vector3.new(0, 5.2, 0),
		"VIP GOLDEN CHEST",
		"READY FOR VIPs!",
		PALETTE.GoldGlow,
		14
	)

	-- Inside VIP Lounge: 2) 3x VIP Golden Dance Pad!
	local padPos = center + Vector3.new(4, 0.5, 8)
	local vipPad = makePart({
		Name = "VipDancePadTrigger",
		Size = Vector3.new(0.45, 11.4, 11.4),
		CFrame = CFrame.new(padPos + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CastShadow = false,
		Parent = m,
	})
	CollectionService:AddTag(vipPad, "VipDancePad")
	createFloatingTitle(
		vipPad,
		Vector3.new(0, 5.2, 0),
		"3x VIP DANCE PAD",
		"Step On for 3.0x Jump Power!",
		PALETTE.GoldGlow,
		14
	)
end

-- 4. 3D PET GOLDEN & RAINBOW FUSE MACHINE (X = -112, Z = 98 — West side of Central Plaza!)
local function buildPetFuseMachine(parent: Instance, center: Vector3)
	local m = Instance.new("Model")
	m.Name = "PetFuseMachine"
	m.Parent = parent

	local base = makePart({
		Name = "FuseBase",
		Size = Vector3.new(12.2, 2.4, 10.2),
		CFrame = CFrame.new(center + Vector3.new(0, 1.2, 0)),
		Color = PALETTE.Obsidian,
		Parent = m,
	})
	makePart({
		Name = "FuseTrim",
		Size = Vector3.new(11.0, 0.9, 9.0),
		CFrame = CFrame.new(center + Vector3.new(0, 2.6, 0)),
		Color = PALETTE.CyanGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = m,
	})
	local glass = makePart({
		Name = "FusionChamber",
		Size = Vector3.new(7.4, 6.4, 6.4),
		CFrame = CFrame.new(center + Vector3.new(0, 6.6, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(168, 242, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.42,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	local topCap = makePart({
		Name = "FusionCap",
		Size = Vector3.new(2.0, 8.2, 8.2),
		CFrame = CFrame.new(center + Vector3.new(0, 11.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	makePart({
		Name = "FusionOrb",
		Size = Vector3.new(3.2, 3.2, 3.2),
		CFrame = CFrame.new(center + Vector3.new(0, 13.8, 0)),
		Color = PALETTE.MagentaGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		CastShadow = false,
		Parent = m,
	})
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
		16
	)
	CollectionService:AddTag(m, "PetFuseMachine")
	createFloatingTitle(
		topCap,
		Vector3.new(0, 5.8, 0),
		"PET FUSE MACHINE",
		"[E] 5x -> GOLDEN (2.5x) · [F] 5x Gold -> RAINBOW (5x)",
		PALETTE.MagentaGlow,
		18
	)
end

-- 5. PHYSICAL 3D DAILY SPIN WHEEL STAND (X = 32, Z = 76 — directly across from Starter Pedestal!)
local function buildDailySpinStand(parent: Instance, center: Vector3)
	local m = Instance.new("Model")
	m.Name = "DailySpinStand"
	m.Parent = parent

	local base = makePart({
		Name = "SpinBase",
		Size = Vector3.new(1.4, 9.6, 9.6),
		CFrame = CFrame.new(center + Vector3.new(0, 0.7, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.Obsidian,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	makePart({
		Name = "SpinPost",
		Size = Vector3.new(1.6, 8.2, 1.6),
		CFrame = CFrame.new(center + Vector3.new(0, 4.8, 0.8)),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Parent = m,
	})
	local wheel = makePart({
		Name = "WheelDisc",
		Size = Vector3.new(1.1, 8.8, 8.8),
		CFrame = CFrame.new(center + Vector3.new(0, 7.2, 0)) * CFrame.Angles(0, math.rad(90), 0),
		Color = PALETTE.MagentaGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	makePart({
		Name = "WheelHub",
		Size = Vector3.new(1.5, 2.6, 2.6),
		CFrame = CFrame.new(center + Vector3.new(0, 7.2, 0)) * CFrame.Angles(0, math.rad(90), 0),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CastShadow = false,
		Parent = m,
	})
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
	createFloatingTitle(
		wheel,
		Vector3.new(0, 6.2, 0),
		"DAILY PRIZE WHEEL",
		"FREE Spin · Win Eggs, Cash & 2x Heat!",
		PALETTE.GoldGlow,
		16
	)
end

-- 6. 12-STEP PLAYTIME GIFTS TREASURE CHEST (X = -32, Z = 122 — beside Patrik!)
local function buildFreeRewardsChest(parent: Instance, center: Vector3)
	local m = Instance.new("Model")
	m.Name = "FreeRewardsChest"
	m.Parent = parent

	local plinth = makePart({
		Name = "ChestPlinth",
		Size = Vector3.new(1.8, 9.6, 9.6),
		CFrame = CFrame.new(center + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.PlazaStone,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	local body = makePart({
		Name = "ChestBody",
		Size = Vector3.new(6.2, 3.2, 4.2),
		CFrame = CFrame.new(center + Vector3.new(0, 3.4, 0)),
		Color = PALETTE.CedarWood,
		Material = Enum.Material.Wood,
		Parent = m,
	})
	makePart({
		Name = "ChestLid",
		Size = Vector3.new(6.4, 1.8, 4.4),
		CFrame = CFrame.new(center + Vector3.new(0, 5.6, 0)),
		Color = PALETTE.GoldRoyal,
		Material = Enum.Material.Metal,
		Parent = m,
	})
	makePart({
		Name = "ChestGem",
		Size = Vector3.new(1.2, 1.2, 1.2),
		CFrame = CFrame.new(center + Vector3.new(0, 4.4, -2.2)),
		Color = PALETTE.LimeGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		CastShadow = false,
		Parent = m,
	})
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
	createFloatingTitle(
		body,
		Vector3.new(0, 5.4, 0),
		"FREE PLAYTIME GIFTS!",
		"12 Rewards · Free Brainrot & Creator Eggs!",
		PALETTE.LimeGlow,
		16
	)
end

-- 7. 3 GIANT 3D LEADERBOARDS + 3-STEP CHAMPION AVATAR PODIUM (X = 0, Z = 158!)
local function buildLeaderboardBoard(
	parent: Instance,
	name: string,
	center: Vector3,
	yawDeg: number,
	title: string,
	accent: Color3
)
	local cf = CFrame.new(center) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local board = makePart({
		Name = name,
		Size = Vector3.new(20, 14, 1.6),
		CFrame = cf * CFrame.new(0, 8.8, 0),
		Color = PALETTE.Obsidian,
		Parent = parent,
	})
	makePart({
		Name = name .. "_Frame",
		Size = Vector3.new(21.4, 15.4, 1.2),
		CFrame = cf * CFrame.new(0, 8.8, 0.35),
		Color = accent,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})
	for _, sx in { -1, 1 } do
		makePart({
			Name = name .. "_Post",
			Size = Vector3.new(1.8, 3.0, 1.8),
			CFrame = cf * CFrame.new(sx * 7.5, 1.5, 0),
			Color = PALETTE.Obsidian,
			Parent = parent,
		})
	end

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
	hdr.Size = UDim2.new(1, -16, 0.18, 0)
	hdr.Position = UDim2.fromOffset(8, 6)
	hdr.BackgroundTransparency = 1
	hdr.Font = Enum.Font.FredokaOne
	hdr.Text = title
	hdr.TextColor3 = accent
	hdr.TextScaled = true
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
		row.BackgroundColor3 = if rank == 1
			then Color3.fromRGB(58, 48, 20)
			else Color3.fromRGB(28, 34, 48)
		row.BorderSizePixel = 0
		row.Font = Enum.Font.GothamBold
		row.Text = string.format("#%d  ---", rank)
		row.TextColor3 = if rank == 1 then PALETTE.GoldGlow else Color3.fromRGB(232, 240, 255)
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextScaled = true
		row.Parent = rows
	end
end

local function buildLeaderboardsAndPodium(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "LobbyLeaderboards"
	folder.Parent = parent

	buildLeaderboardBoard(
		folder,
		"Board_TopRichest",
		Vector3.new(-26, 0, 156),
		-16,
		"TOP RICHEST ($CASH)",
		PALETTE.LimeGlow
	)
	buildLeaderboardBoard(
		folder,
		"Board_TopAltitude",
		Vector3.new(0, 0, 162),
		0,
		"HIGHEST SPACE JUMP",
		PALETTE.CyanGlow
	)
	buildLeaderboardBoard(
		folder,
		"Board_TopSupporters",
		Vector3.new(26, 0, 156),
		16,
		"TOP ROBUX SUPPORTERS",
		PALETTE.GoldGlow
	)

	-- 3-Step Champion Avatar Podium right in front of the center board (Z = 148)!
	local podium = Instance.new("Model")
	podium.Name = "ChampionPodium"
	podium.Parent = folder

	local steps = {
		{ Rank = 1, Pos = Vector3.new(0, 2.2, 148), H = 4.4, Col = PALETTE.GoldRoyal },
		{
			Rank = 2,
			Pos = Vector3.new(-6.4, 1.5, 148),
			H = 3.0,
			Col = Color3.fromRGB(206, 218, 236),
		},
		{ Rank = 3, Pos = Vector3.new(6.4, 1.0, 148), H = 2.0, Col = Color3.fromRGB(212, 124, 56) },
	}
	for _, st in steps do
		local block = makePart({
			Name = "PodiumStep_" .. tostring(st.Rank),
			Size = Vector3.new(5.8, st.H, 5.8),
			CFrame = CFrame.new(st.Pos),
			Color = st.Col,
			Material = Enum.Material.Metal,
			Parent = podium,
		})
		block:SetAttribute("Rank", st.Rank)
		block:SetAttribute("StandTopY", st.H)
		if st.Rank == 1 then
			podium.PrimaryPart = block
		end
	end
end

local function upgradeLobby(lobby: Instance)
	if lobby:GetAttribute(PLAZA_UPGRADE_TAG) == TARGET_VERSION then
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

	-- 1. Crisp Stone-Paved Central Plaza (R = 54 studs around Patrik & Spawn!)
	local plazaCenter = Vector3.new(0, 0, 98)
	makePart({
		Name = "CentralPlazaOuterGold",
		Size = Vector3.new(0.16, 112, 112),
		CFrame = CFrame.new(plazaCenter + Vector3.new(0, 0.08, 0))
			* CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldRoyal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		Parent = plaza,
	})
	makePart({
		Name = "CentralPlazaStone",
		Size = Vector3.new(0.22, 108, 108),
		CFrame = CFrame.new(plazaCenter + Vector3.new(0, 0.11, 0))
			* CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.PlazaStone,
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		Parent = plaza,
	})
	makePart({
		Name = "CentralPlazaInnerRing",
		Size = Vector3.new(0.26, 36, 36),
		CFrame = CFrame.new(Vector3.new(0, 0.13, 108)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.PlazaTrim,
		Material = Enum.Material.Cobblestone,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		Parent = plaza,
	})

	-- Clean continuous flagstone walkways (North to Heist Border, West/East to Shops & Plots, South to Leaderboards!)
	buildPavedPath(plaza, "Path_NorthBorder", Vector3.new(0, 0, 48), Vector3.new(0, 0, 4), 16)
	buildPavedPath(plaza, "Path_WestWing", Vector3.new(-48, 0, 98), Vector3.new(-158, 0, 128), 11)
	buildPavedPath(plaza, "Path_EastWing", Vector3.new(48, 0, 98), Vector3.new(158, 0, 128), 11)
	buildPavedPath(plaza, "Path_LegsShop", Vector3.new(-32, 0, 76), Vector3.new(-84, 0, 56), 10)
	buildPavedPath(plaza, "Path_GearShop", Vector3.new(32, 0, 76), Vector3.new(84, 0, 56), 10)
	buildPavedPath(plaza, "Path_SouthPlaza", Vector3.new(0, 0, 144), Vector3.new(0, 0, 166), 16)

	-- 2. All 6 High-Revenue 3D Stations right in the 10-Second Conversion Sightline!
	buildStarterPackPedestal(plaza, Vector3.new(-32, 0, 76))
	buildDailySpinStand(plaza, Vector3.new(32, 0, 76))
	buildFreeRewardsChest(plaza, Vector3.new(-32, 0, 122))
	buildServerBoostTotem(plaza, Vector3.new(36, 0, 32))
	buildVipGoldenLounge(plaza, Vector3.new(112, 0, 108))
	buildPetFuseMachine(plaza, Vector3.new(-112, 0, 98))
	buildLeaderboardsAndPodium(plaza)

	-- 3. Warm Lantern Posts & Decorative Flower Planters ringing the Central Plaza!
	for i = 0, 7 do
		local ang = math.rad(i * 45 + 22.5)
		local lx = plazaCenter.X + math.cos(ang) * 54
		local lz = plazaCenter.Z + math.sin(ang) * 54
		buildLanternPost(plaza, Vector3.new(lx, 0, lz))
		local bx = plazaCenter.X + math.cos(ang + 0.14) * 56
		local bz = plazaCenter.Z + math.sin(ang + 0.14) * 56
		buildFlowerPlanter(plaza, Vector3.new(bx, 0, bz), i % 2 == 0)
	end

	plaza.Parent = lobby
	lobby:SetAttribute(PLAZA_UPGRADE_TAG, TARGET_VERSION)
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
