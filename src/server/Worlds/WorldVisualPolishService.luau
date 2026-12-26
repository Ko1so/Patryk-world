--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

type WorldPalette = {
	HullColor: Color3,
	HullMaterial: Enum.Material,
	TrimPrimary: Color3,
	TrimSecondary: Color3,
	DeckMaterial: Enum.Material,
}

local PALETTES: { [string]: WorldPalette } = {
	World1 = {
		HullColor = Color3.fromRGB(68, 76, 86),
		HullMaterial = Enum.Material.Slate,
		TrimPrimary = Color3.fromRGB(70, 240, 145),
		TrimSecondary = Color3.fromRGB(255, 205, 65),
		DeckMaterial = Enum.Material.Cobblestone,
	},
	World2 = {
		HullColor = Color3.fromRGB(22, 24, 42),
		HullMaterial = Enum.Material.Metal,
		TrimPrimary = Color3.fromRGB(0, 245, 255),
		TrimSecondary = Color3.fromRGB(255, 55, 205),
		DeckMaterial = Enum.Material.Metal,
	},
	World3 = {
		HullColor = Color3.fromRGB(36, 22, 24),
		HullMaterial = Enum.Material.Basalt,
		TrimPrimary = Color3.fromRGB(255, 115, 25),
		TrimSecondary = Color3.fromRGB(255, 45, 75),
		DeckMaterial = Enum.Material.Basalt,
	},
}

local initialized = false

local function makeDecorPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	shape: Enum.PartType?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Transparency = transparency or 0
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = material ~= Enum.Material.Neon and (transparency or 0) < 0.2
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		part.Shape = shape
	end
	part.Parent = parent
	return part
end

local function addLight(parent: BasePart, color: Color3, brightness: number, range: number)
	if parent:FindFirstChildOfClass("PointLight") then
		return
	end
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Shadows = false
	light.Parent = parent
end

local function addSparkles(
	parent: BasePart,
	color: Color3,
	rate: number,
	speedMin: number,
	speedMax: number,
	sizeStart: number
)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "PolishParticles"
	emitter.Color = ColorSequence.new(color)
	emitter.Rate = rate
	emitter.Speed = NumberRange.new(speedMin, speedMax)
	emitter.Lifetime = NumberRange.new(0.6, 1.3)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(35, 35)
	emitter.LightEmission = 0.85
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, sizeStart),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = parent
end

local function buildStylizedTree(
	parent: Instance,
	basePos: Vector3,
	scale: number,
	leafColor: Color3
)
	local trunkH = 7 * scale
	makeDecorPart(
		parent,
		"TreeTrunk",
		Vector3.new(1.6 * scale, trunkH, 1.6 * scale),
		CFrame.new(basePos + Vector3.new(0, trunkH * 0.5, 0)),
		Color3.fromRGB(108, 72, 46),
		Enum.Material.Wood
	)
	local tiers = {
		{ Y = trunkH * 0.72, Size = 7.5 * scale, H = 4.0 * scale },
		{ Y = trunkH * 1.05, Size = 5.6 * scale, H = 3.6 * scale },
		{ Y = trunkH * 1.35, Size = 3.6 * scale, H = 3.0 * scale },
	}
	for idx, tier in tiers do
		makeDecorPart(
			parent,
			"TreeCanopy_" .. tostring(idx),
			Vector3.new(tier.Size, tier.H, tier.Size),
			CFrame.new(basePos + Vector3.new(0, tier.Y, 0))
				* CFrame.Angles(0, math.rad(idx * 25), 0),
			leafColor,
			Enum.Material.SmoothPlastic
		)
	end
end

local function buildFloatingIsland(
	parent: Instance,
	centerTop: Vector3,
	width: number,
	depth: number,
	grassColor: Color3,
	rockColor: Color3,
	withTree: boolean,
	withWaterfall: boolean
)
	-- Grass top cap
	makeDecorPart(
		parent,
		"IslandGrass",
		Vector3.new(width, 2.4, depth),
		CFrame.new(centerTop + Vector3.new(0, -1.2, 0)),
		grassColor,
		Enum.Material.Grass
	)
	-- Sculpted stepped rocky belly
	makeDecorPart(
		parent,
		"IslandRockUpper",
		Vector3.new(width * 0.84, 5.5, depth * 0.84),
		CFrame.new(centerTop + Vector3.new(0, -5.0, 0)),
		rockColor,
		Enum.Material.Slate
	)
	makeDecorPart(
		parent,
		"IslandRockMid",
		Vector3.new(width * 0.58, 7.0, depth * 0.58),
		CFrame.new(centerTop + Vector3.new(0, -10.8, 0)),
		rockColor:Lerp(Color3.fromRGB(32, 36, 44), 0.25),
		Enum.Material.Slate
	)
	makeDecorPart(
		parent,
		"IslandRockTip",
		Vector3.new(width * 0.28, 6.5, depth * 0.28),
		CFrame.new(centerTop + Vector3.new(0, -17.0, 0)),
		rockColor:Lerp(Color3.fromRGB(22, 26, 34), 0.4),
		Enum.Material.Slate
	)

	if withTree then
		local leafColor = if (math.floor(centerTop.X) % 2) == 0
			then Color3.fromRGB(58, 198, 92)
			else Color3.fromRGB(255, 130, 185)
		buildStylizedTree(
			parent,
			centerTop + Vector3.new(width * 0.16, 0, -depth * 0.12),
			1.15,
			leafColor
		)
		if width >= 22 then
			buildStylizedTree(
				parent,
				centerTop + Vector3.new(-width * 0.22, 0, depth * 0.18),
				0.85,
				Color3.fromRGB(72, 215, 110)
			)
		end
	end

	if withWaterfall then
		local fall = makeDecorPart(
			parent,
			"SkyWaterfall",
			Vector3.new(4.2, 46, 1.4),
			CFrame.new(centerTop + Vector3.new(0, -23, depth * 0.45)),
			Color3.fromRGB(85, 220, 255),
			Enum.Material.Neon,
			0.35
		)
		addSparkles(fall, Color3.fromRGB(200, 245, 255), 8, 2, 5, 1.4)
	end
end

local function buildGrandArch(
	parent: Instance,
	centerBottom: Vector3,
	spanWidth: number,
	height: number,
	pillarColor: Color3,
	trimColor: Color3,
	pillarMat: Enum.Material
)
	local halfSpan = spanWidth * 0.5
	local left = makeDecorPart(
		parent,
		"ArchLeft",
		Vector3.new(3.2, height, 3.6),
		CFrame.new(centerBottom + Vector3.new(-halfSpan, height * 0.5, 0)),
		pillarColor,
		pillarMat
	)
	makeDecorPart(
		parent,
		"ArchRight",
		Vector3.new(3.2, height, 3.6),
		CFrame.new(centerBottom + Vector3.new(halfSpan, height * 0.5, 0)),
		pillarColor,
		pillarMat
	)
	local topBeam = makeDecorPart(
		parent,
		"ArchTop",
		Vector3.new(spanWidth + 6.4, 3.0, 4.0),
		CFrame.new(centerBottom + Vector3.new(0, height + 1.2, 0)),
		pillarColor,
		pillarMat
	)
	-- Glowing inner neon ribs
	makeDecorPart(
		parent,
		"ArchGlowL",
		Vector3.new(0.6, height - 2, 0.8),
		CFrame.new(centerBottom + Vector3.new(-halfSpan + 1.65, height * 0.5, 0)),
		trimColor,
		Enum.Material.Neon
	)
	makeDecorPart(
		parent,
		"ArchGlowR",
		Vector3.new(0.6, height - 2, 0.8),
		CFrame.new(centerBottom + Vector3.new(halfSpan - 1.65, height * 0.5, 0)),
		trimColor,
		Enum.Material.Neon
	)
	makeDecorPart(
		parent,
		"ArchGlowTop",
		Vector3.new(spanWidth + 2, 0.75, 4.3),
		CFrame.new(centerBottom + Vector3.new(0, height + 1.2, 0)),
		trimColor,
		Enum.Material.Neon
	)
	addLight(topBeam, trimColor, 1.8, 42)
	addLight(left, trimColor, 0.9, 24)
end

local function polishPlatformDecks(worldContainer: Instance, worldId: string)
	local palette = PALETTES[worldId]
	if not palette then
		return
	end

	local trimFolder = worldContainer:FindFirstChild("_PlatformPolish")
	if trimFolder then
		return
	end
	trimFolder = Instance.new("Folder")
	trimFolder.Name = "_PlatformPolish"
	trimFolder.Parent = worldContainer

	local tags = Registry.CollectionTags
	local platformCount = 0

	for _, desc in worldContainer:GetDescendants() do
		if not desc:IsA("BasePart") or not desc.CanCollide then
			continue
		end
		if
			CollectionService:HasTag(desc, tags.KillBrick)
			or CollectionService:HasTag(desc, tags.MovingPlatform)
			or CollectionService:HasTag(desc, tags.BouncePad)
			or CollectionService:HasTag(desc, tags.SpeedPad)
			or CollectionService:HasTag(desc, tags.Checkpoint)
			or CollectionService:HasTag(desc, tags.Coin)
			or CollectionService:HasTag(desc, tags.ItemBox)
			or CollectionService:HasTag(desc, tags.WorldPortal)
		then
			continue
		end

		local size = desc.Size
		-- Target horizontal parkour platforms & bridge decks (skip thin fences/walls/pillars)
		if
			size.X >= 4
			and size.Z >= 4
			and size.Y >= 0.8
			and size.Y <= 6.5
			and size.X <= 42
			and size.Z <= 60
		then
			platformCount += 1
			local cf = desc.CFrame
			local trimColor = if (platformCount % 2) == 0
				then palette.TrimPrimary
				else palette.TrimSecondary

			-- Upgrade platform top material slightly while keeping high readability
			if desc.Material == Enum.Material.SmoothPlastic then
				desc.Material = palette.DeckMaterial
			end

			-- Sculpted underside hull for chunky 3D silhouette
			local hullH = math.clamp(size.Y * 1.15, 1.6, 3.8)
			makeDecorPart(
				trimFolder,
				"Hull",
				Vector3.new(size.X * 0.86, hullH, size.Z * 0.86),
				cf * CFrame.new(0, -(size.Y * 0.5 + hullH * 0.45), 0),
				palette.HullColor,
				palette.HullMaterial
			)

			-- Crisp glowing left & right side neon trim strips
			local stripH = 0.32
			local stripW = 0.35
			local yOff = size.Y * 0.5 - 0.12
			makeDecorPart(
				trimFolder,
				"TrimL",
				Vector3.new(stripW, stripH, size.Z + 0.1),
				cf * CFrame.new(-(size.X * 0.5 + 0.08), yOff, 0),
				trimColor,
				Enum.Material.Neon
			)
			makeDecorPart(
				trimFolder,
				"TrimR",
				Vector3.new(stripW, stripH, size.Z + 0.1),
				cf * CFrame.new(size.X * 0.5 + 0.08, yOff, 0),
				trimColor,
				Enum.Material.Neon
			)
		end
	end
end

local function polishInteractiveElements()
	local fxFolder = Workspace:FindFirstChild("_InteractivePolish")
	if fxFolder then
		return
	end
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "_InteractivePolish"
	fxFolder.Parent = Workspace

	local tags = Registry.CollectionTags

	-- BouncePads: glowing spring rings + rising bright emerald particles + point light
	for _, inst in CollectionService:GetTagged(tags.BouncePad) do
		local part = if inst:IsA("BasePart") then inst else inst:FindFirstChildWhichIsA("BasePart")
		if part then
			part.Color = Color3.fromRGB(65, 255, 175)
			part.Material = Enum.Material.Neon
			addLight(part, Color3.fromRGB(80, 255, 185), 2.2, 22)
			addSparkles(part, Color3.fromRGB(110, 255, 210), 14, 12, 20, 0.55)

			-- Outer ring frame around pad
			makeDecorPart(
				fxFolder,
				"BounceRingOuter",
				Vector3.new(part.Size.X + 1.4, 0.45, part.Size.Z + 1.4),
				part.CFrame * CFrame.new(0, -0.22, 0),
				Color3.fromRGB(28, 36, 48),
				Enum.Material.Metal
			)
			-- Floating halo above pad showing upward launch
			makeDecorPart(
				fxFolder,
				"BounceHalo",
				Vector3.new(part.Size.X * 0.72, 0.18, part.Size.Z * 0.72),
				part.CFrame * CFrame.new(0, 1.2, 0),
				Color3.fromRGB(130, 255, 225),
				Enum.Material.Neon,
				0.35
			)
		end
	end

	-- SpeedPads: electric cyan glow + streak particles
	for _, inst in CollectionService:GetTagged(tags.SpeedPad) do
		local part = if inst:IsA("BasePart") then inst else inst:FindFirstChildWhichIsA("BasePart")
		if part then
			part.Color = Color3.fromRGB(30, 215, 255)
			part.Material = Enum.Material.Neon
			addLight(part, Color3.fromRGB(45, 225, 255), 1.8, 20)
			addSparkles(part, Color3.fromRGB(120, 240, 255), 10, 6, 12, 0.45)
		end
	end

	-- Checkpoints: twin glowing beacon posts flanking each checkpoint pad
	for _, inst in CollectionService:GetTagged(tags.Checkpoint) do
		local part = if inst:IsA("BasePart") then inst else inst:FindFirstChildWhichIsA("BasePart")
		if part then
			addLight(part, Color3.fromRGB(85, 255, 145), 1.8, 22)
			addSparkles(part, Color3.fromRGB(120, 255, 175), 8, 5, 10, 0.45)
			local halfX = part.Size.X * 0.5 + 0.8
			for _, side in { -1, 1 } do
				makeDecorPart(
					fxFolder,
					"CheckpointPost",
					Vector3.new(0.8, 6.0, 0.8),
					part.CFrame * CFrame.new(side * halfX, 3.0, 0),
					Color3.fromRGB(42, 48, 62),
					Enum.Material.Metal
				)
				makeDecorPart(
					fxFolder,
					"CheckpointOrb",
					Vector3.new(1.3, 1.3, 1.3),
					part.CFrame * CFrame.new(side * halfX, 6.4, 0),
					Color3.fromRGB(80, 255, 150),
					Enum.Material.Neon,
					0,
					Enum.PartType.Ball
				)
			end
		end
	end

	-- WorldPortals & BossRushPortals: vivid vortex particles + lighting
	for _, tag in { tags.WorldPortal, tags.BossRushPortal } do
		for _, inst in CollectionService:GetTagged(tag) do
			local part = if inst:IsA("BasePart")
				then inst
				else inst:FindFirstChildWhichIsA("BasePart")
			if part then
				addLight(part, part.Color, 2.4, 28)
				addSparkles(part, part.Color, 12, 3, 7, 0.65)
			end
		end
	end

	-- Coins: warm golden shimmer
	for _, inst in CollectionService:GetTagged(tags.Coin) do
		local part = if inst:IsA("BasePart") then inst else inst:FindFirstChildWhichIsA("BasePart")
		if part then
			part.Material = Enum.Material.Neon
			addSparkles(part, Color3.fromRGB(255, 228, 95), 3, 2, 4, 0.32)
		end
	end

	-- ItemBoxes: bright glowing magic crate aura
	for _, inst in CollectionService:GetTagged(tags.ItemBox) do
		local part = if inst:IsA("BasePart") then inst else inst:FindFirstChildWhichIsA("BasePart")
		if part then
			addLight(part, Color3.fromRGB(255, 210, 65), 1.6, 16)
			addSparkles(part, Color3.fromRGB(255, 225, 110), 6, 3, 6, 0.4)
		end
	end

	-- KillBricks: sleek translucent ForceField hazard veil (keeps scenic vistas clean; preserves World3 lava)
	for _, inst in CollectionService:GetTagged(tags.KillBrick) do
		local part = if inst:IsA("BasePart") then inst else inst:FindFirstChildWhichIsA("BasePart")
		if part and part.Material ~= Enum.Material.CrackedLava then
			part.Material = Enum.Material.ForceField
			part.Transparency = 0.82
		end
	end
end

local function buildLobbyVista(parent: Instance)
	-- Sculpted underside island hull for the main Lobby plaza
	makeDecorPart(
		parent,
		"LobbyUndersideUpper",
		Vector3.new(78, 10, 78),
		CFrame.new(0, -9, 0),
		Color3.fromRGB(64, 72, 88),
		Enum.Material.Slate
	)
	makeDecorPart(
		parent,
		"LobbyUndersideMid",
		Vector3.new(54, 14, 54),
		CFrame.new(0, -21, 0),
		Color3.fromRGB(48, 54, 68),
		Enum.Material.Slate
	)
	makeDecorPart(
		parent,
		"LobbyUndersideGoldTrim",
		Vector3.new(90, 1.2, 90),
		CFrame.new(0, -3.6, 0),
		Color3.fromRGB(255, 205, 65),
		Enum.Material.Neon
	)

	-- Floating golden crystals & warm lanterns above Lobby's 4 corners
	local cornerOffsets = {
		Vector3.new(-38, 17.5, -38),
		Vector3.new(38, 17.5, -38),
		Vector3.new(-38, 17.5, 38),
		Vector3.new(38, 17.5, 38),
	}
	for idx, pos in cornerOffsets do
		local crystal = makeDecorPart(
			parent,
			"LobbyCrystal_" .. tostring(idx),
			Vector3.new(3.2, 5.2, 3.2),
			CFrame.new(pos) * CFrame.Angles(math.rad(15), math.rad(45 * idx), math.rad(15)),
			Color3.fromRGB(80, 230, 255),
			Enum.Material.Neon
		)
		addLight(crystal, Color3.fromRGB(100, 230, 255), 2.2, 38)
		addSparkles(crystal, Color3.fromRGB(140, 245, 255), 6, 2, 5, 0.5)
	end

	-- 8 Scenic floating sky-islands encircling the Lobby with trees & waterfalls
	local islands = {
		{ Pos = Vector3.new(-76, 8, -58), W = 28, D = 24, Tree = true, Fall = true },
		{ Pos = Vector3.new(76, 12, -56), W = 26, D = 26, Tree = true, Fall = true },
		{ Pos = Vector3.new(-82, 4, 10), W = 22, D = 22, Tree = true, Fall = false },
		{ Pos = Vector3.new(84, 6, 14), W = 24, D = 20, Tree = true, Fall = false },
		{ Pos = Vector3.new(-64, 10, 74), W = 26, D = 24, Tree = true, Fall = false },
		{ Pos = Vector3.new(66, 9, 72), W = 28, D = 24, Tree = true, Fall = true },
		{ Pos = Vector3.new(0, 18, -96), W = 38, D = 26, Tree = true, Fall = true },
		{ Pos = Vector3.new(0, 14, 96), W = 32, D = 22, Tree = true, Fall = false },
	}
	for _, isl in islands do
		buildFloatingIsland(
			parent,
			isl.Pos,
			isl.W,
			isl.D,
			Color3.fromRGB(76, 196, 98),
			Color3.fromRGB(84, 90, 104),
			isl.Tree,
			isl.Fall
		)
	end
end

local function buildWorld1Vista(parent: Instance)
	-- Flanking floating emerald mountain spires & pine islands along Z = 260..920
	for i = 0, 7 do
		local zPos = 280 + i * 85
		local yBase = 24 + i * 5.2
		local sideSign = if (i % 2) == 0 then 1 else -1

		buildFloatingIsland(
			parent,
			Vector3.new(-58 - (i % 3) * 14, yBase + 6, zPos),
			24 + (i % 2) * 8,
			22,
			Color3.fromRGB(72, 202, 102),
			Color3.fromRGB(86, 94, 106),
			true,
			(i % 3) == 0
		)
		buildFloatingIsland(
			parent,
			Vector3.new(58 + ((i + 1) % 3) * 14, yBase + 4 * sideSign, zPos + 25),
			22 + ((i + 1) % 2) * 10,
			24,
			Color3.fromRGB(82, 210, 112),
			Color3.fromRGB(82, 88, 102),
			true,
			(i % 3) == 1
		)
	end

	-- 5 Grand Dragon Stone Arches framing the World 1 ascent
	for idx = 0, 4 do
		local zPos = 310 + idx * 105
		local yPos = 24 + idx * 8.5
		buildGrandArch(
			parent,
			Vector3.new(0, yPos, zPos),
			34,
			22,
			Color3.fromRGB(74, 82, 96),
			Color3.fromRGB(255, 205, 65),
			Enum.Material.Slate
		)
	end

	-- Soft cloud sea below World 1
	for c = 0, 5 do
		makeDecorPart(
			parent,
			"W1CloudBank_" .. tostring(c),
			Vector3.new(120, 6, 70),
			CFrame.new(Vector3.new((c % 2 == 0 and -25 or 25), -26, 300 + c * 115)),
			Color3.fromRGB(245, 250, 255),
			Enum.Material.SmoothPlastic,
			0.45
		)
	end
end

local function buildWorld2Vista(parent: Instance)
	local baseX = 420
	-- Towering cyberpunk neon skyscrapers flanking World 2 (Z = 270..960)
	for i = 0, 8 do
		local zPos = 275 + i * 82
		for _, side in { -1, 1 } do
			local towerH = 65 + ((i * 19 + (side == 1 and 13 or 0)) % 55)
			local towerX = baseX + side * (52 + (i % 3) * 12)
			local towerY = 12 + towerH * 0.5
			local accent = if ((i + (side == 1 and 1 or 0)) % 2) == 0
				then Color3.fromRGB(0, 245, 255)
				else Color3.fromRGB(255, 50, 205)

			makeDecorPart(
				parent,
				"CyberTower",
				Vector3.new(22, towerH, 22),
				CFrame.new(towerX, towerY, zPos),
				Color3.fromRGB(20, 22, 38),
				Enum.Material.Metal
			)
			-- Glowing vertical neon edge stripes & rooftop crown
			makeDecorPart(
				parent,
				"CyberStripe",
				Vector3.new(1.2, towerH - 4, 1.2),
				CFrame.new(towerX - side * 11.1, towerY, zPos),
				accent,
				Enum.Material.Neon
			)
			local crown = makeDecorPart(
				parent,
				"CyberCrown",
				Vector3.new(23, 1.6, 23),
				CFrame.new(towerX, towerY + towerH * 0.5 + 0.5, zPos),
				accent,
				Enum.Material.Neon
			)
			addLight(crown, accent, 1.5, 45)
		end
	end

	-- 6 Overhead neon synthwave arches
	for idx = 0, 5 do
		local zPos = 310 + idx * 110
		local accent = if (idx % 2) == 0
			then Color3.fromRGB(0, 245, 255)
			else Color3.fromRGB(255, 55, 210)
		buildGrandArch(
			parent,
			Vector3.new(baseX, 28 + idx * 4, zPos),
			36,
			24,
			Color3.fromRGB(24, 26, 46),
			accent,
			Enum.Material.Metal
		)
	end
end

local function buildWorld3Vista(parent: Instance)
	-- Jagged obsidian volcanic spires with magma veins flanking World 3 (Z = 1410..2080)
	for i = 0, 7 do
		local zPos = 1420 + i * 88
		for _, side in { -1, 1 } do
			local spireH = 58 + ((i * 17 + (side == 1 and 11 or 0)) % 48)
			local spireX = side * (50 + (i % 3) * 14)
			local spireY = 18 + spireH * 0.5

			makeDecorPart(
				parent,
				"ObsidianSpire",
				Vector3.new(18, spireH, 18),
				CFrame.new(spireX, spireY, zPos)
					* CFrame.Angles(0, math.rad(i * 18), math.rad(side * -6)),
				Color3.fromRGB(30, 20, 24),
				Enum.Material.Basalt
			)
			local lavaVein = makeDecorPart(
				parent,
				"MagmaVein",
				Vector3.new(2.2, spireH * 0.72, 2.2),
				CFrame.new(spireX - side * 8.5, spireY, zPos),
				Color3.fromRGB(255, 95, 20),
				Enum.Material.CrackedLava
			)
			addLight(lavaVein, Color3.fromRGB(255, 110, 30), 2.0, 42)
			if (i % 2) == 0 then
				addSparkles(lavaVein, Color3.fromRGB(255, 145, 40), 8, 8, 16, 0.75)
			end
		end
	end

	-- 5 Colossal Cosmic Lava Citadel Arches
	for idx = 0, 4 do
		local zPos = 1460 + idx * 125
		buildGrandArch(
			parent,
			Vector3.new(0, 36 + idx * 5, zPos),
			38,
			26,
			Color3.fromRGB(34, 22, 26),
			Color3.fromRGB(255, 95, 25),
			Enum.Material.Basalt
		)
	end
end

local function buildBossRushVista(parent: Instance)
	local baseX = -420
	for i = 0, 4 do
		local zPos = 285 + i * 52
		buildGrandArch(
			parent,
			Vector3.new(baseX, 32, zPos),
			34,
			22,
			Color3.fromRGB(40, 24, 32),
			Color3.fromRGB(255, 195, 45),
			Enum.Material.Metal
		)
	end
end

local WorldVisualPolishService: Types.ModuleLifecycle = {
	Order = 26,
}

function WorldVisualPolishService.Init() end

function WorldVisualPolishService.Start()
	if initialized then
		return
	end
	initialized = true

	-- 1) Polish parkour platforms across Worlds 1, 2, 3
	local worldsFolder = Workspace:FindFirstChild("Worlds")
	if worldsFolder then
		for _, worldId in { "World1", "World2", "World3" } do
			local worldInst = worldsFolder:FindFirstChild(worldId)
			if worldInst then
				polishPlatformDecks(worldInst, worldId)
			end
		end
	end

	-- 2) Polish BouncePads, SpeedPads, Checkpoints, Coins, ItemBoxes & Portals
	polishInteractiveElements()

	-- 3) Build grand scenic vistas around every arena
	if not Workspace:FindFirstChild("_WorldScenicVistas") then
		local vistaRoot = Instance.new("Folder")
		vistaRoot.Name = "_WorldScenicVistas"
		vistaRoot.Parent = Workspace

		buildLobbyVista(vistaRoot)
		buildWorld1Vista(vistaRoot)
		buildWorld2Vista(vistaRoot)
		buildWorld3Vista(vistaRoot)
		buildBossRushVista(vistaRoot)
	end
end

return table.freeze(WorldVisualPolishService)
