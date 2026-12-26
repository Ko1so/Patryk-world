--!strict

-- High-detail layered procedural boss rigs & per-frame zero-allocation animations (S6-02)

export type FlashPartEntry = {
	Part: BasePart,
	BaseColor: Color3,
}

export type StaticPartEntry = {
	Part: BasePart,
	Offset: CFrame,
}

export type AnimatedPartEntry = {
	Part: BasePart,
	Kind: "DragonWing" | "MechaCannon" | "OrbitShard" | "BassRing" | "ReactorSpin" | "TailSway",
	BaseOffset: CFrame,
	Side: number,
	Index: number,
}

export type BossRig = {
	BossId: string,
	Model: Model,
	CorePart: BasePart,
	FlashParts: { FlashPartEntry },
	StaticParts: { StaticPartEntry },
	AnimatedParts: { AnimatedPartEntry },
	ChargePart: BasePart?,
	ChargeBaseColor: Color3,
	ChargeHotColor: Color3,
	AuraLight: PointLight?,
	Clock: number,
	BulkParts: { BasePart },
	BulkCFrames: { CFrame },
}

local BossModelFactory = {}

local function makePart(props: {
	Name: string,
	Size: Vector3,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	Shape: Enum.PartType?,
	CanQuery: boolean?,
	Parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Size = props.Size
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = if props.CanQuery ~= nil then props.CanQuery else true
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		part.Shape = props.Shape
	end
	part.Parent = props.Parent
	return part
end

local function createRigShell(
	bossId: string,
	_parent: Instance,
	core: BasePart,
	auraColor: Color3
): BossRig
	local model = core.Parent :: Model
	model.PrimaryPart = core

	local aura = Instance.new("PointLight")
	aura.Name = "BossAuraLight"
	aura.Color = auraColor
	aura.Brightness = 1.6
	aura.Range = 36
	aura.Shadows = false
	aura.Parent = core

	return {
		BossId = bossId,
		Model = model,
		CorePart = core,
		FlashParts = {},
		StaticParts = {},
		AnimatedParts = {},
		ChargePart = nil,
		ChargeBaseColor = auraColor,
		ChargeHotColor = Color3.fromRGB(255, 255, 255),
		AuraLight = aura,
		Clock = 0,
		BulkParts = {},
		BulkCFrames = {},
	}
end

local function addStatic(
	rig: BossRig,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?,
	flash: boolean?,
	shape: Enum.PartType?,
	transparency: number?
): Part
	local p = makePart({
		Name = name,
		Size = size,
		Color = color,
		Material = material,
		Shape = shape,
		Transparency = transparency,
		Parent = rig.Model,
	})
	table.insert(rig.StaticParts, { Part = p, Offset = offset })
	if flash then
		table.insert(rig.FlashParts, { Part = p, BaseColor = color })
	end
	return p
end

local function addAnimated(
	rig: BossRig,
	name: string,
	size: Vector3,
	kind: "DragonWing" | "MechaCannon" | "OrbitShard" | "BassRing" | "ReactorSpin" | "TailSway",
	baseOffset: CFrame,
	side: number,
	index: number,
	color: Color3,
	material: Enum.Material?,
	flash: boolean?,
	shape: Enum.PartType?,
	transparency: number?
): Part
	local p = makePart({
		Name = name,
		Size = size,
		Color = color,
		Material = material,
		Shape = shape,
		Transparency = transparency,
		Parent = rig.Model,
	})
	table.insert(rig.AnimatedParts, {
		Part = p,
		Kind = kind,
		BaseOffset = baseOffset,
		Side = side,
		Index = index,
	})
	if flash then
		table.insert(rig.FlashParts, { Part = p, BaseColor = color })
	end
	return p
end

-- =============================================================================
-- 1) WORLD 1: HIGH-DETAIL KAPUSTOCHKA DRAGON RIG
-- =============================================================================
local function buildDragonRig(parent: Instance): BossRig
	local model = Instance.new("Model")
	model.Name = "LocalBossModel"
	model.Parent = parent

	local crimson = Color3.fromRGB(198, 34, 46)
	local darkScale = Color3.fromRGB(78, 22, 34)
	local gold = Color3.fromRGB(248, 192, 52)
	local ivory = Color3.fromRGB(244, 236, 212)
	local flame = Color3.fromRGB(255, 118, 28)
	local eyeGlow = Color3.fromRGB(255, 242, 92)
	local membrane = Color3.fromRGB(240, 88, 26)

	local core = makePart({
		Name = "BossCore",
		Size = Vector3.new(8.2, 6.8, 9.8),
		Color = crimson,
		Parent = model,
	})
	local rig = createRigShell("World1Dragon", parent, core, flame)
	table.insert(rig.FlashParts, { Part = core, BaseColor = crimson })

	-- Layered golden belly plates & shoulder pauldrons
	addStatic(
		rig,
		"BellyPlate1",
		Vector3.new(6.2, 1.8, 2.0),
		CFrame.new(0, -2.2, -4.4),
		gold,
		Enum.Material.Metal,
		true
	)
	addStatic(
		rig,
		"BellyPlate2",
		Vector3.new(6.6, 1.8, 2.0),
		CFrame.new(0, -0.3, -4.6),
		gold,
		Enum.Material.Metal,
		true
	)
	addStatic(
		rig,
		"BellyPlate3",
		Vector3.new(6.0, 1.6, 2.0),
		CFrame.new(0, 1.5, -4.4),
		gold,
		Enum.Material.Metal,
		true
	)
	addStatic(
		rig,
		"ChestCoreOrb",
		Vector3.new(2.4, 2.4, 1.4),
		CFrame.new(0, 0.2, -5.2),
		flame,
		Enum.Material.Neon,
		false,
		Enum.PartType.Ball
	)
	addStatic(
		rig,
		"PauldronL",
		Vector3.new(3.2, 2.8, 4.4),
		CFrame.new(-4.8, 2.6, -1.6) * CFrame.Angles(0, 0, math.rad(14)),
		gold,
		Enum.Material.Metal,
		true
	)
	addStatic(
		rig,
		"PauldronR",
		Vector3.new(3.2, 2.8, 4.4),
		CFrame.new(4.8, 2.6, -1.6) * CFrame.Angles(0, 0, math.rad(-14)),
		gold,
		Enum.Material.Metal,
		true
	)

	-- Neck, sculpted head, snout ridge, fiery maw, fangs, brow & horns
	addStatic(
		rig,
		"NeckSeg",
		Vector3.new(4.4, 4.2, 4.0),
		CFrame.new(0, 3.0, -4.6) * CFrame.Angles(math.rad(-18), 0, 0),
		crimson,
		nil,
		true
	)
	addStatic(
		rig,
		"DragonHead",
		Vector3.new(5.6, 4.4, 5.8),
		CFrame.new(0, 4.8, -7.2),
		crimson,
		nil,
		true
	)
	addStatic(
		rig,
		"SnoutUpper",
		Vector3.new(4.0, 2.0, 3.8),
		CFrame.new(0, 4.8, -10.6),
		crimson,
		nil,
		true
	)
	addStatic(
		rig,
		"BrowCrest",
		Vector3.new(5.8, 1.0, 1.8),
		CFrame.new(0, 6.7, -8.2),
		gold,
		Enum.Material.Metal,
		true
	)
	local jaw = addStatic(
		rig,
		"DragonJawGlow",
		Vector3.new(3.4, 1.5, 3.4),
		CFrame.new(0, 3.1, -9.8) * CFrame.Angles(math.rad(12), 0, 0),
		flame,
		Enum.Material.Neon,
		false
	)
	rig.ChargePart = jaw
	rig.ChargeBaseColor = flame
	rig.ChargeHotColor = Color3.fromRGB(255, 252, 165)

	addStatic(rig, "FangL", Vector3.new(0.45, 1.2, 0.45), CFrame.new(-1.3, 3.8, -11.6), ivory)
	addStatic(rig, "FangR", Vector3.new(0.45, 1.2, 0.45), CFrame.new(1.3, 3.8, -11.6), ivory)
	addStatic(
		rig,
		"EyeL",
		Vector3.new(1.2, 0.85, 0.9),
		CFrame.new(-2.2, 5.6, -9.6),
		eyeGlow,
		Enum.Material.Neon
	)
	addStatic(
		rig,
		"EyeR",
		Vector3.new(1.2, 0.85, 0.9),
		CFrame.new(2.2, 5.6, -9.6),
		eyeGlow,
		Enum.Material.Neon
	)
	addStatic(
		rig,
		"HornL",
		Vector3.new(1.0, 4.4, 1.1),
		CFrame.new(-2.1, 8.2, -5.6) * CFrame.Angles(math.rad(36), 0, math.rad(16)),
		ivory
	)
	addStatic(
		rig,
		"HornR",
		Vector3.new(1.0, 4.4, 1.1),
		CFrame.new(2.1, 8.2, -5.6) * CFrame.Angles(math.rad(36), 0, math.rad(-16)),
		ivory
	)
	addStatic(
		rig,
		"CheekSpikeL",
		Vector3.new(0.7, 2.2, 0.7),
		CFrame.new(-3.2, 4.4, -6.2) * CFrame.Angles(math.rad(45), 0, math.rad(48)),
		ivory
	)
	addStatic(
		rig,
		"CheekSpikeR",
		Vector3.new(0.7, 2.2, 0.7),
		CFrame.new(3.2, 4.4, -6.2) * CFrame.Angles(math.rad(45), 0, math.rad(-48)),
		ivory
	)

	-- Dorsal crest spines along spine
	for i = 1, 4 do
		addStatic(
			rig,
			"DorsalSpine_" .. tostring(i),
			Vector3.new(0.8, 2.4 - i * 0.2, 1.3),
			CFrame.new(0, 4.4 - i * 0.35, -3.2 + i * 2.5) * CFrame.Angles(math.rad(22), 0, 0),
			ivory
		)
	end

	-- Articulated flapping wings (spar + glowing membrane + wingtip claw per side)
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		addAnimated(
			rig,
			"WingSpar_" .. tag,
			Vector3.new(11.5, 1.2, 1.5),
			"DragonWing",
			CFrame.new(side * 5.6, 0.4, -0.6),
			side,
			1,
			darkScale,
			Enum.Material.Metal,
			true
		)
		addAnimated(
			rig,
			"WingMembrane_" .. tag,
			Vector3.new(12.2, 0.45, 7.6),
			"DragonWing",
			CFrame.new(side * 6.4, -0.2, 2.2),
			side,
			2,
			membrane,
			Enum.Material.Neon,
			false,
			nil,
			0.14
		)
		addAnimated(
			rig,
			"WingClaw_" .. tag,
			Vector3.new(1.2, 2.2, 1.2),
			"DragonWing",
			CFrame.new(side * 10.6, 1.4, -1.0) * CFrame.Angles(0, 0, side * math.rad(-25)),
			side,
			3,
			ivory,
			nil,
			false
		)
	end

	-- Articulated swaying tail + golden spear blade
	addAnimated(
		rig,
		"TailSeg1",
		Vector3.new(3.6, 3.0, 6.2),
		"TailSway",
		CFrame.new(0, -0.8, 7.4),
		1,
		1,
		crimson,
		nil,
		true
	)
	addAnimated(
		rig,
		"TailBlade",
		Vector3.new(3.8, 0.65, 3.8),
		"TailSway",
		CFrame.new(0, -1.0, 11.4) * CFrame.Angles(0, math.rad(45), 0),
		1,
		2,
		gold,
		Enum.Material.Metal,
		true
	)

	return rig
end

-- =============================================================================
-- 2) WORLD 2: HIGH-DETAIL MECHA OVERLORD RIG
-- =============================================================================
local function buildMechaRig(parent: Instance): BossRig
	local model = Instance.new("Model")
	model.Name = "LocalBossModel"
	model.Parent = parent

	local gunmetal = Color3.fromRGB(28, 34, 52)
	local steel = Color3.fromRGB(132, 148, 174)
	local cyan = Color3.fromRGB(48, 232, 255)
	local magenta = Color3.fromRGB(255, 58, 208)

	local core = makePart({
		Name = "BossCore",
		Size = Vector3.new(9.6, 8.8, 7.6),
		Color = gunmetal,
		Material = Enum.Material.Metal,
		Parent = model,
	})
	local rig = createRigShell("World2Mecha", parent, core, cyan)
	table.insert(rig.FlashParts, { Part = core, BaseColor = gunmetal })

	-- Layered chest armor plates + cyan vent slits + collar
	addStatic(
		rig,
		"ChestPlateL",
		Vector3.new(3.0, 5.2, 1.6),
		CFrame.new(-3.2, 0.4, -4.0),
		gunmetal,
		Enum.Material.Metal,
		true
	)
	addStatic(
		rig,
		"ChestPlateR",
		Vector3.new(3.0, 5.2, 1.6),
		CFrame.new(3.2, 0.4, -4.0),
		gunmetal,
		Enum.Material.Metal,
		true
	)
	addStatic(
		rig,
		"ChestVentL",
		Vector3.new(1.8, 0.55, 0.5),
		CFrame.new(-3.2, 1.6, -4.8),
		cyan,
		Enum.Material.Neon
	)
	addStatic(
		rig,
		"ChestVentR",
		Vector3.new(1.8, 0.55, 0.5),
		CFrame.new(3.2, 1.6, -4.8),
		cyan,
		Enum.Material.Neon
	)
	addStatic(
		rig,
		"ArmoredCollar",
		Vector3.new(6.8, 1.6, 5.0),
		CFrame.new(0, 4.8, -0.4),
		steel,
		Enum.Material.Metal,
		true
	)

	-- Head, scanning visor, crest & twin comms antennae
	addStatic(
		rig,
		"MechaHead",
		Vector3.new(5.2, 3.6, 4.8),
		CFrame.new(0, 7.2, -0.8),
		gunmetal,
		Enum.Material.Metal,
		true
	)
	addStatic(
		rig,
		"MechaCrest",
		Vector3.new(1.1, 1.4, 4.6),
		CFrame.new(0, 9.4, -0.6),
		steel,
		Enum.Material.Metal,
		true
	)
	addStatic(
		rig,
		"MechaVisor",
		Vector3.new(4.6, 1.15, 0.8),
		CFrame.new(0, 7.3, -3.2),
		cyan,
		Enum.Material.Neon
	)
	addStatic(
		rig,
		"AntennaL",
		Vector3.new(0.32, 3.4, 0.32),
		CFrame.new(-2.4, 9.8, 0.6) * CFrame.Angles(0, 0, math.rad(15)),
		steel,
		Enum.Material.Metal
	)
	addStatic(
		rig,
		"AntennaR",
		Vector3.new(0.32, 3.4, 0.32),
		CFrame.new(2.4, 9.8, 0.6) * CFrame.Angles(0, 0, math.rad(-15)),
		steel,
		Enum.Material.Metal
	)

	-- Tiered shoulder pauldrons + missile pods + magenta trim
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		addStatic(
			rig,
			"Pauldron_" .. tag,
			Vector3.new(4.2, 4.4, 5.4),
			CFrame.new(side * 6.8, 3.2, -0.2),
			gunmetal,
			Enum.Material.Metal,
			true
		)
		addStatic(
			rig,
			"PauldronTrim_" .. tag,
			Vector3.new(4.4, 0.65, 0.7),
			CFrame.new(side * 6.8, 4.0, -2.9),
			magenta,
			Enum.Material.Neon
		)
		addStatic(
			rig,
			"MissilePod_" .. tag,
			Vector3.new(3.0, 2.4, 3.6),
			CFrame.new(side * 7.2, 6.2, 0.2),
			steel,
			Enum.Material.Metal,
			true
		)
		addStatic(
			rig,
			"WarheadA_" .. tag,
			Vector3.new(0.85, 0.85, 0.6),
			CFrame.new(side * 6.5, 6.2, -1.7),
			magenta,
			Enum.Material.Neon,
			false,
			Enum.PartType.Ball
		)
		addStatic(
			rig,
			"WarheadB_" .. tag,
			Vector3.new(0.85, 0.85, 0.6),
			CFrame.new(side * 7.8, 6.2, -1.7),
			magenta,
			Enum.Material.Neon,
			false,
			Enum.PartType.Ball
		)
	end

	-- Spinning reactor core + containment frame
	local reactor = addAnimated(
		rig,
		"ReactorCore",
		Vector3.new(3.8, 3.8, 1.8),
		"ReactorSpin",
		CFrame.new(0, 0.4, -4.4),
		1,
		1,
		cyan,
		Enum.Material.Neon,
		false,
		Enum.PartType.Ball
	)
	addAnimated(
		rig,
		"ReactorCross",
		Vector3.new(4.6, 0.65, 0.65),
		"ReactorSpin",
		CFrame.new(0, 0.4, -4.9),
		1,
		2,
		steel,
		Enum.Material.Metal
	)
	rig.ChargePart = reactor
	rig.ChargeBaseColor = cyan
	rig.ChargeHotColor = magenta

	-- Recoiling twin-barrel forearm plasma cannons
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		addAnimated(
			rig,
			"CannonBody_" .. tag,
			Vector3.new(2.8, 3.0, 5.8),
			"MechaCannon",
			CFrame.new(side * 7.4, -1.4, -2.4),
			side,
			1,
			gunmetal,
			Enum.Material.Metal,
			true
		)
		addAnimated(
			rig,
			"BarrelTop_" .. tag,
			Vector3.new(0.95, 0.95, 5.4),
			"MechaCannon",
			CFrame.new(side * 7.0, -0.7, -6.2),
			side,
			2,
			steel,
			Enum.Material.Metal
		)
		addAnimated(
			rig,
			"BarrelBot_" .. tag,
			Vector3.new(0.95, 0.95, 5.4),
			"MechaCannon",
			CFrame.new(side * 7.9, -1.9, -6.2),
			side,
			3,
			steel,
			Enum.Material.Metal
		)
		addAnimated(
			rig,
			"MuzzleGlow_" .. tag,
			Vector3.new(2.1, 2.1, 0.65),
			"MechaCannon",
			CFrame.new(side * 7.4, -1.3, -9.0),
			side,
			4,
			cyan,
			Enum.Material.Neon
		)
		addAnimated(
			rig,
			"SideCoil_" .. tag,
			Vector3.new(0.45, 0.85, 3.8),
			"MechaCannon",
			CFrame.new(side * 8.9, -1.4, -2.6),
			side,
			5,
			magenta,
			Enum.Material.Neon
		)
	end

	-- Rear booster thrusters
	addStatic(
		rig,
		"ThrusterL",
		Vector3.new(2.2, 2.2, 2.8),
		CFrame.new(-2.4, -0.8, 5.0),
		steel,
		Enum.Material.Metal
	)
	addStatic(
		rig,
		"ThrusterR",
		Vector3.new(2.2, 2.2, 2.8),
		CFrame.new(2.4, -0.8, 5.0),
		steel,
		Enum.Material.Metal
	)
	addStatic(
		rig,
		"ThrusterGlowL",
		Vector3.new(1.7, 1.7, 0.5),
		CFrame.new(-2.4, -0.8, 6.5),
		magenta,
		Enum.Material.Neon
	)
	addStatic(
		rig,
		"ThrusterGlowR",
		Vector3.new(1.7, 1.7, 0.5),
		CFrame.new(2.4, -0.8, 6.5),
		magenta,
		Enum.Material.Neon
	)

	return rig
end

-- =============================================================================
-- 3) WORLD 3: HIGH-DETAIL COSMIC LAVA TITAN RIG
-- =============================================================================
local function buildTitanRig(parent: Instance): BossRig
	local model = Instance.new("Model")
	model.Name = "LocalBossModel"
	model.Parent = parent

	local obsidian = Color3.fromRGB(32, 22, 42)
	local magma = Color3.fromRGB(255, 98, 22)
	local gold = Color3.fromRGB(255, 206, 56)
	local crystal = Color3.fromRGB(178, 64, 255)

	local core = makePart({
		Name = "BossCore",
		Size = Vector3.new(10.8, 9.6, 8.2),
		Color = obsidian,
		Material = Enum.Material.Slate,
		Parent = model,
	})
	local rig = createRigShell("World3Titan", parent, core, magma)
	table.insert(rig.FlashParts, { Part = core, BaseColor = obsidian })

	-- Cracked obsidian torso + pulsing magma heart + golden containment ring + lava fissures
	local heart = addStatic(
		rig,
		"MagmaHeart",
		Vector3.new(4.8, 4.8, 2.2),
		CFrame.new(0, 0.4, -4.2),
		magma,
		Enum.Material.Neon,
		false,
		Enum.PartType.Ball
	)
	rig.ChargePart = heart
	rig.ChargeBaseColor = magma
	rig.ChargeHotColor = Color3.fromRGB(255, 244, 145)

	addStatic(
		rig,
		"MagmaCrackL",
		Vector3.new(2.8, 0.65, 0.6),
		CFrame.new(-3.4, 1.6, -4.3) * CFrame.Angles(0, 0, math.rad(28)),
		magma,
		Enum.Material.Neon
	)
	addStatic(
		rig,
		"MagmaCrackR",
		Vector3.new(2.8, 0.65, 0.6),
		CFrame.new(3.4, 1.6, -4.3) * CFrame.Angles(0, 0, math.rad(-28)),
		magma,
		Enum.Material.Neon
	)
	addStatic(
		rig,
		"TitanBelt",
		Vector3.new(11.2, 1.5, 8.6),
		CFrame.new(0, -4.6, 0),
		gold,
		Enum.Material.Metal,
		true
	)

	-- Armored helm, jaw guard, glowing molten eyes & 5-point golden crown
	addStatic(
		rig,
		"TitanHelm",
		Vector3.new(5.4, 4.8, 5.2),
		CFrame.new(0, 7.2, -0.4),
		obsidian,
		Enum.Material.Slate,
		true
	)
	addStatic(
		rig,
		"TitanJawGuard",
		Vector3.new(4.6, 1.8, 2.2),
		CFrame.new(0, 5.4, -2.6),
		obsidian,
		Enum.Material.Metal,
		true
	)
	addStatic(
		rig,
		"TitanEyeL",
		Vector3.new(1.3, 0.75, 0.6),
		CFrame.new(-1.3, 7.6, -3.1),
		magma,
		Enum.Material.Neon
	)
	addStatic(
		rig,
		"TitanEyeR",
		Vector3.new(1.3, 0.75, 0.6),
		CFrame.new(1.3, 7.6, -3.1),
		magma,
		Enum.Material.Neon
	)
	addStatic(
		rig,
		"CrownBand",
		Vector3.new(5.8, 1.1, 5.6),
		CFrame.new(0, 9.8, -0.4),
		gold,
		Enum.Material.Metal,
		true
	)
	addStatic(
		rig,
		"CrownSpireC",
		Vector3.new(1.0, 2.8, 1.0),
		CFrame.new(0, 11.4, -2.6),
		gold,
		Enum.Material.Metal
	)
	addStatic(
		rig,
		"CrownSpireL",
		Vector3.new(0.85, 2.2, 0.85),
		CFrame.new(-2.2, 11.0, -1.6),
		gold,
		Enum.Material.Metal
	)
	addStatic(
		rig,
		"CrownSpireR",
		Vector3.new(0.85, 2.2, 0.85),
		CFrame.new(2.2, 11.0, -1.6),
		gold,
		Enum.Material.Metal
	)

	-- Massive volcanic pauldrons + cosmic violet crystal spikes + magma gauntlets
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		addStatic(
			rig,
			"TitanPauldron_" .. tag,
			Vector3.new(5.2, 5.2, 5.8),
			CFrame.new(side * 7.8, 3.6, 0),
			obsidian,
			Enum.Material.Slate,
			true
		)
		addStatic(
			rig,
			"CrystalSpikeA_" .. tag,
			Vector3.new(1.5, 4.8, 1.5),
			CFrame.new(side * 8.4, 7.8, 0) * CFrame.Angles(0, 0, side * math.rad(-22)),
			crystal,
			Enum.Material.Neon
		)
		addStatic(
			rig,
			"CrystalSpikeB_" .. tag,
			Vector3.new(1.1, 3.6, 1.1),
			CFrame.new(side * 9.8, 6.2, 0.8) * CFrame.Angles(0, 0, side * math.rad(-42)),
			crystal,
			Enum.Material.Neon
		)
		addAnimated(
			rig,
			"MagmaGauntlet_" .. tag,
			Vector3.new(3.8, 4.2, 4.4),
			"MechaCannon",
			CFrame.new(side * 8.2, -2.8, -2.2),
			side,
			1,
			obsidian,
			Enum.Material.Slate,
			true
		)
		addAnimated(
			rig,
			"FistLava_" .. tag,
			Vector3.new(2.8, 2.4, 1.8),
			"MechaCannon",
			CFrame.new(side * 8.2, -2.8, -4.4),
			side,
			2,
			magma,
			Enum.Material.Neon
		)
	end

	-- 4 Orbiting floating crown/magma crystal shards
	for i = 1, 4 do
		addAnimated(
			rig,
			"OrbitCrystal_" .. tostring(i),
			Vector3.new(1.6, 2.8, 1.6),
			"OrbitShard",
			CFrame.new(0, 9.6, 0),
			1,
			i,
			if i % 2 == 0 then magma else crystal,
			Enum.Material.Neon
		)
	end

	return rig
end

-- =============================================================================
-- 4) WORLD 4: HIGH-DETAIL ULTRA-NONCHALANT MIRROR PATRIK RIG
-- =============================================================================
local function buildMirrorPatrikRig(parent: Instance): BossRig
	local model = Instance.new("Model")
	model.Name = "LocalBossModel"
	model.Parent = parent

	local chrome = Color3.fromRGB(220, 228, 242)
	local silver = Color3.fromRGB(168, 178, 200)
	local obsidian = Color3.fromRGB(16, 18, 28)
	local gold = Color3.fromRGB(255, 214, 64)
	local lime = Color3.fromRGB(86, 246, 122)
	local magenta = Color3.fromRGB(248, 66, 255)
	local cyan = Color3.fromRGB(56, 238, 255)

	-- Rigid upright standing hare torso (~16 studs total silhouette)
	local core = makePart({
		Name = "BossCore",
		Size = Vector3.new(5.4, 7.8, 3.8),
		Color = chrome,
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})
	local rig = createRigShell("World4PatrikMirror", parent, core, lime)
	table.insert(rig.FlashParts, { Part = core, BaseColor = chrome })

	-- Pulsing emerald Kapustochka chest crest + golden belt & collar
	local crest = addStatic(
		rig,
		"KapustochkaCore",
		Vector3.new(3.0, 3.0, 1.1),
		CFrame.new(0, 0.5, -2.0),
		lime,
		Enum.Material.Neon,
		false,
		Enum.PartType.Ball
	)
	rig.ChargePart = crest
	rig.ChargeBaseColor = lime
	rig.ChargeHotColor = gold

	addStatic(
		rig,
		"GoldenBelt",
		Vector3.new(5.8, 0.9, 4.1),
		CFrame.new(0, -3.2, 0),
		gold,
		Enum.Material.Metal,
		true
	)
	addStatic(
		rig,
		"MirrorCollar",
		Vector3.new(4.2, 0.9, 3.4),
		CFrame.new(0, 4.1, 0),
		silver,
		Enum.Material.Metal,
		true
	)

	-- Stiff unbothered arms with obsidian cuffs & standing legs
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		addStatic(
			rig,
			"MirrorShoulder_" .. tag,
			Vector3.new(2.2, 2.0, 2.4),
			CFrame.new(side * 3.4, 2.6, 0),
			chrome,
			nil,
			true
		)
		addStatic(
			rig,
			"MirrorArm_" .. tag,
			Vector3.new(1.35, 5.4, 1.35),
			CFrame.new(side * 3.5, -0.4, 0),
			silver,
			nil,
			true
		)
		addStatic(
			rig,
			"MirrorCuff_" .. tag,
			Vector3.new(1.65, 0.75, 1.65),
			CFrame.new(side * 3.5, -2.5, 0),
			obsidian,
			Enum.Material.Metal
		)
		addStatic(
			rig,
			"MirrorLeg_" .. tag,
			Vector3.new(1.85, 3.8, 2.3),
			CFrame.new(side * 1.45, -5.6, 0),
			silver,
			nil,
			true
		)
		addStatic(
			rig,
			"MirrorFoot_" .. tag,
			Vector3.new(2.1, 1.0, 3.4),
			CFrame.new(side * 1.45, -7.6, -0.5),
			chrome,
			nil,
			true
		)
	end
	addStatic(
		rig,
		"MirrorTail",
		Vector3.new(1.6, 1.6, 1.6),
		CFrame.new(0, -2.8, 2.2),
		chrome,
		nil,
		false,
		Enum.PartType.Ball
	)

	-- Lean upright hare head, snout, dark nose, tall dark-tipped ears & golden Kapustochka crown
	addStatic(
		rig,
		"MirrorHead",
		Vector3.new(4.4, 4.2, 4.6),
		CFrame.new(0, 6.2, -0.2),
		chrome,
		nil,
		true
	)
	addStatic(
		rig,
		"MirrorSnout",
		Vector3.new(2.4, 1.7, 1.8),
		CFrame.new(0, 5.6, -2.8),
		chrome,
		nil,
		true
	)
	addStatic(rig, "MirrorNose", Vector3.new(0.75, 0.5, 0.5), CFrame.new(0, 5.9, -3.8), obsidian)

	-- Golden Kapustochka Crown sitting cleanly between the tall upright ears
	addStatic(
		rig,
		"CrownBase",
		Vector3.new(2.0, 0.7, 2.0),
		CFrame.new(0, 8.6, -0.2),
		gold,
		Enum.Material.Metal
	)
	addStatic(
		rig,
		"CrownGem",
		Vector3.new(0.9, 1.3, 0.9),
		CFrame.new(0, 9.4, -0.2),
		lime,
		Enum.Material.Neon
	)

	-- Sigma Neon Sunglasses with bridge + temple arms + split cyan/magenta glowing lenses
	addStatic(
		rig,
		"ShadesFrame",
		Vector3.new(4.8, 1.35, 0.75),
		CFrame.new(0, 6.6, -2.6),
		obsidian,
		Enum.Material.Metal
	)
	addStatic(
		rig,
		"ShadesTempleL",
		Vector3.new(0.35, 0.45, 2.8),
		CFrame.new(-2.35, 6.6, -1.2),
		obsidian,
		Enum.Material.Metal
	)
	addStatic(
		rig,
		"ShadesTempleR",
		Vector3.new(0.35, 0.45, 2.8),
		CFrame.new(2.35, 6.6, -1.2),
		obsidian,
		Enum.Material.Metal
	)
	addStatic(
		rig,
		"NeonLensL",
		Vector3.new(1.85, 0.92, 0.22),
		CFrame.new(-1.18, 6.6, -3.02),
		magenta,
		Enum.Material.Neon
	)
	addStatic(
		rig,
		"NeonLensR",
		Vector3.new(1.85, 0.92, 0.22),
		CFrame.new(1.18, 6.6, -3.02),
		cyan,
		Enum.Material.Neon
	)

	-- Tall upright beveled ears with obsidian tips
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		addStatic(
			rig,
			"MirrorEar_" .. tag,
			Vector3.new(1.05, 5.4, 0.85),
			CFrame.new(side * 1.35, 10.6, 0.1) * CFrame.Angles(0, 0, side * math.rad(-5)),
			chrome,
			nil,
			true
		)
		addStatic(
			rig,
			"MirrorEarTip_" .. tag,
			Vector3.new(1.1, 1.3, 0.9),
			CFrame.new(side * 1.55, 13.4, 0.1) * CFrame.Angles(0, 0, side * math.rad(-5)),
			obsidian
		)
	end

	-- Dual counter-rotating RGB neon bass subwoofer halo rings behind Mirror Patrik
	addAnimated(
		rig,
		"BassRingOuter",
		Vector3.new(0.6, 15.2, 15.2),
		"BassRing",
		CFrame.new(0, 1.4, 4.2),
		1,
		1,
		cyan,
		Enum.Material.Neon,
		false,
		Enum.PartType.Cylinder,
		0.24
	)
	addAnimated(
		rig,
		"BassRingInner",
		Vector3.new(0.6, 10.8, 10.8),
		"BassRing",
		CFrame.new(0, 1.4, 3.2),
		-1,
		2,
		magenta,
		Enum.Material.Neon,
		false,
		Enum.PartType.Cylinder,
		0.2
	)

	return rig
end

function BossModelFactory.BuildRig(bossId: string, parent: Instance): BossRig
	if bossId == "World4PatrikMirror" then
		return buildMirrorPatrikRig(parent)
	elseif bossId == "World2Mecha" then
		return buildMechaRig(parent)
	elseif bossId == "World3Titan" then
		return buildTitanRig(parent)
	else
		return buildDragonRig(parent)
	end
end

function BossModelFactory.UpdateRig(
	rig: BossRig,
	baseCFrame: CFrame,
	dt: number,
	phase: number,
	hitFlash: boolean,
	charging: boolean
)
	local speedScale = if phase >= 3 then 1.55 elseif phase == 2 then 1.25 else 1.0
	rig.Clock += dt * speedScale
	local t = rig.Clock

	local parts = rig.BulkParts
	local cframes = rig.BulkCFrames
	table.clear(parts)
	table.clear(cframes)

	local writeIdx = 1
	parts[writeIdx] = rig.CorePart
	cframes[writeIdx] = baseCFrame

	for _, entry in rig.StaticParts do
		writeIdx += 1
		parts[writeIdx] = entry.Part
		cframes[writeIdx] = baseCFrame * entry.Offset
	end

	for _, entry in rig.AnimatedParts do
		local cf: CFrame
		if entry.Kind == "DragonWing" then
			local flap = math.sin(t * 6.4) * 0.42
			local hinge = baseCFrame
				* CFrame.new(entry.Side * 3.8, 1.6, 0.2)
				* CFrame.Angles(0, 0, entry.Side * -flap)
			cf = hinge * entry.BaseOffset
		elseif entry.Kind == "TailSway" then
			local wag = math.sin(t * 4.2 + entry.Index * 0.5) * 0.22
			cf = baseCFrame * CFrame.Angles(0, wag, 0) * entry.BaseOffset
		elseif entry.Kind == "MechaCannon" then
			local bob = math.sin(t * 4.8 + (if entry.Side < 0 then 0 else math.pi)) * 0.7
			cf = baseCFrame * CFrame.new(0, bob, 0) * entry.BaseOffset
		elseif entry.Kind == "ReactorSpin" then
			cf = baseCFrame * entry.BaseOffset * CFrame.Angles(0, 0, t * 3.6)
		elseif entry.Kind == "OrbitShard" then
			local angle = t * 2.2 + (entry.Index - 1) * (math.pi * 0.5)
			local radius = 6.2
			local bobY = math.sin(t * 4.0 + entry.Index) * 0.85
			cf = baseCFrame
				* CFrame.new(math.cos(angle) * radius, 9.8 + bobY, math.sin(angle) * radius)
				* CFrame.Angles(t * 1.8, angle, math.rad(35))
		else
			-- BassRing counter-rotating neon halo
			local pulse = 1 + 0.14 * math.abs(math.sin(t * 7.2))
			local baseDiam = if entry.Index == 1 then 15.2 else 10.8
			entry.Part.Size = Vector3.new(0.6, baseDiam * pulse, baseDiam * pulse)
			cf = baseCFrame
				* entry.BaseOffset
				* CFrame.Angles(
					math.sin(t * 2.2) * 0.18 * entry.Side,
					math.rad(90),
					t * 1.8 * entry.Side
				)
		end

		writeIdx += 1
		parts[writeIdx] = entry.Part
		cframes[writeIdx] = cf
	end

	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)

	-- Hit flash tint + attack charge telegraph + phase aura intensity
	for _, entry in rig.FlashParts do
		entry.Part.Color = if hitFlash then Color3.fromRGB(255, 255, 255) else entry.BaseColor
	end
	if rig.ChargePart then
		rig.ChargePart.Color = if charging then rig.ChargeHotColor else rig.ChargeBaseColor
	end
	if rig.AuraLight then
		rig.AuraLight.Brightness = if phase >= 3 then 2.8 elseif phase == 2 then 2.2 else 1.5
	end
end

function BossModelFactory.HideRig(rig: BossRig, hiddenCFrame: CFrame)
	local parts = rig.BulkParts
	local cframes = rig.BulkCFrames
	table.clear(parts)
	table.clear(cframes)

	local writeIdx = 1
	parts[writeIdx] = rig.CorePart
	cframes[writeIdx] = hiddenCFrame
	for _, entry in rig.StaticParts do
		writeIdx += 1
		parts[writeIdx] = entry.Part
		cframes[writeIdx] = hiddenCFrame
	end
	for _, entry in rig.AnimatedParts do
		writeIdx += 1
		parts[writeIdx] = entry.Part
		cframes[writeIdx] = hiddenCFrame
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

function BossModelFactory.DestroyRig(rig: BossRig)
	if rig.Model.Parent then
		rig.Model:Destroy()
	end
	table.clear(rig.FlashParts)
	table.clear(rig.StaticParts)
	table.clear(rig.AnimatedParts)
	table.clear(rig.BulkParts)
	table.clear(rig.BulkCFrames)
end

return table.freeze(BossModelFactory)
