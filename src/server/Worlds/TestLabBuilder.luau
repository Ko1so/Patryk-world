--!strict
-- Dedicated Rewol Studio Test Lab Zone (Workspace.Worlds.TestLab)
-- Houses all Blender pet prototypes, interactive preview pedestals, and test lanes.

local CollectionService = game:GetService("CollectionService")
local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

local PlayerDataService = require(
	script.Parent.Parent:WaitForChild("Services"):WaitForChild("PlayerDataService") :: ModuleScript
)

local TEST_LAB_ORIGIN = Vector3.new(-2200, 16, -2200)
local FLOOR_SIZE = Vector3.new(124, 4, 124)

-- Blender GLB uploaded to Roblox (Model asset, experience has Use permission)
local SIGMA_PET_ASSET_ID = 113839585520240
local SIGMA_PET_TARGET_HEIGHT_STUDS = 2.55

type FloatingFollower = {
	Model: Model,
	CurrentCFrame: CFrame,
}

local initialized = false
local showcaseSpinnerModel: Model? = nil
local showcaseBaseCFrame: CFrame = CFrame.new()
local followerByPlayer: { [Player]: FloatingFollower } = {}
local heartbeatConn: RBXScriptConnection? = nil
local connections: { RBXScriptConnection } = {}

local function createPart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	CanQuery: boolean?,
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
	part.CanQuery = if props.CanQuery ~= nil then props.CanQuery else true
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
	billboard.Size = UDim2.fromScale(13.5, 3.6)
	billboard.StudsOffset = studsOffset
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 110
	billboard.Parent = parent

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
	card.BackgroundTransparency = 0.1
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
	titleLabel.Size = UDim2.new(1, -12, 0.54, 0)
	titleLabel.Position = UDim2.fromOffset(6, 4)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.FredokaOne
	titleLabel.Text = title
	titleLabel.TextColor3 = accentColor
	titleLabel.TextScaled = true
	titleLabel.Parent = card

	local subLabel = Instance.new("TextLabel")
	subLabel.Name = "Subtitle"
	subLabel.Size = UDim2.new(1, -12, 0.38, 0)
	subLabel.Position = UDim2.new(0, 6, 0.56, 0)
	subLabel.BackgroundTransparency = 1
	subLabel.Font = Enum.Font.GothamBold
	subLabel.Text = subtitle
	subLabel.TextColor3 = Color3.fromRGB(238, 244, 252)
	subLabel.TextScaled = true
	subLabel.Parent = card
end

-- Returns the real Blender pet template (ServerStorage.TestAssets.SigmaPatrikTestPet),
-- loading the uploaded GLB asset on first use if it is not stored in the place yet.
local function getImportedPetTemplate(): Model?
	local testAssets = ServerStorage:FindFirstChild("TestAssets")
	local existing = if testAssets then testAssets:FindFirstChild("SigmaPatrikTestPet") else nil
	if existing and existing:IsA("Model") then
		return existing
	end

	local ok, loaded = pcall(function()
		return InsertService:LoadAsset(SIGMA_PET_ASSET_ID)
	end)
	if not ok or not loaded then
		warn("[TestLabBuilder] Could not load Blender pet asset: " .. tostring(loaded))
		return nil
	end

	local model = Instance.new("Model")
	model.Name = "SigmaPatrikTestPet"
	for _, child in (loaded :: Instance):GetChildren() do
		child.Parent = model
	end
	(loaded :: Instance):Destroy()

	local folder = testAssets or Instance.new("Folder")
	folder.Name = "TestAssets"
	folder.Parent = ServerStorage
	model.Parent = folder
	return model
end

-- Builds the "Sigma Patrik Bunny" Test Pet. Uses the real Blender mesh when available,
-- otherwise falls back to a blocky Roblox-part approximation.
local function buildSigmaPatrikPetModel(baseCFrame: CFrame, scale: number, parent: Instance): Model
	local imported = getImportedPetTemplate()
	if imported then
		local clone = imported:Clone()
		for _, desc in clone:GetDescendants() do
			if desc:IsA("BasePart") then
				desc.Anchored = true
				desc.CanCollide = false
				desc.CanQuery = false
				desc.CanTouch = false
			end
		end
		-- Pivot at bottom-center, then scale GLB meters up to Roblox studs (1 stud = 0.28 m)
		local boxCf, boxSize = clone:GetBoundingBox()
		clone.WorldPivot = boxCf * CFrame.new(0, -boxSize.Y * 0.5, 0)
		clone:ScaleTo(scale * SIGMA_PET_TARGET_HEIGHT_STUDS / math.max(boxSize.Y, 0.001))
		clone.Name = "SigmaPatrikTestPet"
		clone.Parent = parent
		clone:PivotTo(baseCFrame)
		return clone
	end

	local model = Instance.new("Model")
	model.Name = "SigmaPatrikTestPet"
	model.Parent = parent

	local charcoal = Color3.fromRGB(36, 38, 43)
	local innerSlate = Color3.fromRGB(82, 86, 94)
	local jetBlack = Color3.fromRGB(16, 16, 19)
	local pureWhite = Color3.fromRGB(246, 248, 252)
	local goldColor = Color3.fromRGB(242, 186, 54)

	local function addPetPart(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material?,
		shape: Enum.PartType?
	): Part
		return createPart({
			Name = name,
			Size = size * scale,
			CFrame = baseCFrame * CFrame.new(offset.Position * scale) * offset.Rotation,
			Color = color,
			Material = material or Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			Shape = shape,
			Parent = model,
		})
	end

	-- Invisible bottom-center pivot root so PivotTo works identically to the Blender GLB
	local pivot = addPetPart(
		"Pivot",
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.new(0, 0.1, 0),
		charcoal,
		Enum.Material.SmoothPlastic,
		nil
	)
	pivot.Transparency = 1
	model.PrimaryPart = pivot

	-- Smooth rounded cube torso (layered core + soft corner cushions)
	addPetPart(
		"BodyCore",
		Vector3.new(1.56, 1.42, 1.46),
		CFrame.new(0, 0.90, 0),
		charcoal,
		Enum.Material.SmoothPlastic,
		nil
	)
	addPetPart(
		"BodyTopCrown",
		Vector3.new(1.32, 0.22, 1.24),
		CFrame.new(0, 1.56, 0),
		charcoal,
		Enum.Material.SmoothPlastic,
		nil
	)

	-- 4 Cute stubby paws grounded at Y = 0
	local pawPositions = {
		{ Name = "PawFL", Pos = Vector3.new(-0.42, 0.14, -0.40) },
		{ Name = "PawFR", Pos = Vector3.new(0.42, 0.14, -0.40) },
		{ Name = "PawBL", Pos = Vector3.new(-0.42, 0.14, 0.40) },
		{ Name = "PawBR", Pos = Vector3.new(0.42, 0.14, 0.40) },
	}
	for _, paw in pawPositions do
		addPetPart(
			paw.Name,
			Vector3.new(0.36, 0.28, 0.38),
			CFrame.new(paw.Pos),
			charcoal,
			Enum.Material.SmoothPlastic,
			nil
		)
	end

	-- Fluffy bunny tail on back (+Z)
	addPetPart(
		"TailMain",
		Vector3.new(0.38, 0.36, 0.36),
		CFrame.new(0, 0.54, 0.78),
		charcoal,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	addPetPart(
		"TailTop",
		Vector3.new(0.26, 0.26, 0.26),
		CFrame.new(0, 0.68, 0.80),
		charcoal,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)

	-- Tall slightly outward-tilted bunny ears with recessed lighter slate inner ear pads
	for _, side in { { Tag = "L", Sign = -1 }, { Tag = "R", Sign = 1 } } do
		local earCf = CFrame.new(side.Sign * 0.38, 1.98, -0.05)
			* CFrame.Angles(math.rad(4), 0, math.rad(-side.Sign * 10))
		addPetPart(
			"EarOuter_" .. side.Tag,
			Vector3.new(0.46, 1.06, 0.24),
			earCf,
			charcoal,
			Enum.Material.SmoothPlastic,
			nil
		)
		addPetPart(
			"EarInner_" .. side.Tag,
			Vector3.new(0.26, 0.76, 0.08),
			earCf * CFrame.new(0, -0.02, -0.10),
			innerSlate,
			Enum.Material.SmoothPlastic,
			nil
		)
	end

	-- Iconic Pixelated "Deal With It" Sunglasses across front face (-Z)
	local px = 0.088
	local zFront = -0.80
	local yTop = 1.24

	-- Full top brow bar
	addPetPart(
		"GlassesBrow",
		Vector3.new(19 * px, px, 0.10),
		CFrame.new(0, yTop, zFront),
		jetBlack,
		Enum.Material.SmoothPlastic,
		nil
	)
	-- Stepped lens rows (left & right lenses)
	local lensRows = {
		{ Row = 1, WidthPx = 7, CenterPx = 5.0 },
		{ Row = 2, WidthPx = 6, CenterPx = 4.5 },
		{ Row = 3, WidthPx = 4, CenterPx = 4.5 },
	}
	for _, lr in lensRows do
		for _, sx in { -1, 1 } do
			addPetPart(
				string.format("Lens_%d_%d", lr.Row, sx),
				Vector3.new(lr.WidthPx * px, px, 0.10),
				CFrame.new(sx * lr.CenterPx * px, yTop - lr.Row * px, zFront),
				jetBlack,
				Enum.Material.SmoothPlastic,
				nil
			)
		end
	end
	-- Side temple arms along head sides
	for _, sx in { -1, 1 } do
		addPetPart(
			"TempleArm_" .. tostring(sx),
			Vector3.new(0.08, 0.09, 0.84),
			CFrame.new(sx * 0.82, yTop, zFront + 0.42),
			jetBlack,
			Enum.Material.SmoothPlastic,
			nil
		)
	end
	-- Crisp white diagonal pixel glint squares on both lenses
	local glints = {
		{ Row = 1, Col = -7 },
		{ Row = 1, Col = -5 },
		{ Row = 2, Col = -6 },
		{ Row = 2, Col = -4 },
		{ Row = 3, Col = -5 },
		{ Row = 1, Col = 3 },
		{ Row = 1, Col = 5 },
		{ Row = 2, Col = 4 },
		{ Row = 2, Col = 6 },
		{ Row = 3, Col = 5 },
	}
	for idx, g in glints do
		addPetPart(
			"Glint_" .. tostring(idx),
			Vector3.new(px * 0.86, px * 0.86, 0.025),
			CFrame.new(g.Col * px, yTop - g.Row * px, zFront - 0.055),
			pureWhite,
			Enum.Material.Neon,
			nil
		)
	end

	-- Cute bunny nose, :3 smile & whiskers
	addPetPart(
		"Nose",
		Vector3.new(0.14, 0.11, 0.08),
		CFrame.new(0, 0.84, -0.75),
		jetBlack,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	addPetPart(
		"SmileStem",
		Vector3.new(0.04, 0.12, 0.04),
		CFrame.new(0, 0.76, -0.74),
		jetBlack,
		Enum.Material.SmoothPlastic,
		nil
	)
	addPetPart(
		"SmileL",
		Vector3.new(0.16, 0.045, 0.04),
		CFrame.new(-0.08, 0.71, -0.74) * CFrame.Angles(0, 0, math.rad(-18)),
		jetBlack,
		Enum.Material.SmoothPlastic,
		nil
	)
	addPetPart(
		"SmileR",
		Vector3.new(0.16, 0.045, 0.04),
		CFrame.new(0.08, 0.71, -0.74) * CFrame.Angles(0, 0, math.rad(18)),
		jetBlack,
		Enum.Material.SmoothPlastic,
		nil
	)
	for _, sx in { -1, 1 } do
		addPetPart(
			"WhiskerTop_" .. tostring(sx),
			Vector3.new(0.18, 0.035, 0.035),
			CFrame.new(sx * 0.45, 0.81, -0.74) * CFrame.Angles(0, 0, math.rad(sx * 10)),
			jetBlack,
			Enum.Material.SmoothPlastic,
			nil
		)
		addPetPart(
			"WhiskerBot_" .. tostring(sx),
			Vector3.new(0.18, 0.035, 0.035),
			CFrame.new(sx * 0.45, 0.72, -0.74) * CFrame.Angles(0, 0, math.rad(sx * -12)),
			jetBlack,
			Enum.Material.SmoothPlastic,
			nil
		)
	end

	-- Chunky metallic gold Cuban-link chain draped in a U-curve across the chest!
	local numLinks = 15
	for i = 0, numLinks - 1 do
		local t = -1 + 2 * (i / (numLinks - 1))
		local ang = t * math.rad(66)
		local lx = math.sin(ang) * 0.84
		local lz = -math.cos(ang) * 0.83
		local ly = 0.42 + (t * t) * 0.32
		local twist = if i % 2 == 0 then math.rad(28) else math.rad(-28)
		local yaw = math.atan2(lx, -lz)
		addPetPart(
			"GoldLink_" .. tostring(i + 1),
			Vector3.new(0.19, 0.12, 0.09),
			CFrame.new(lx, ly, lz) * CFrame.Angles(0, -yaw, twist),
			goldColor,
			Enum.Material.Metal,
			nil
		)
	end

	return model
end

local function removeTestPetFollower(player: Player)
	local existing = followerByPlayer[player]
	if existing then
		if existing.Model.Parent then
			existing.Model:Destroy()
		end
		followerByPlayer[player] = nil
	end
end

local function toggleTestPetFollower(player: Player)
	if followerByPlayer[player] then
		removeTestPetFollower(player)
		PlayerDataService.SendToast(player, "Info", "Test Pet preview unequipped.")
		return
	end

	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local startCf = if root and root:IsA("BasePart")
		then root.CFrame * CFrame.new(3.2, 1.4, 2.8)
		else CFrame.new(TEST_LAB_ORIGIN + Vector3.new(0, 4, 0))

	local petModel = buildSigmaPatrikPetModel(startCf, 1.0, Workspace)
	petModel.Name = "TestPetFollower_" .. player.Name
	followerByPlayer[player] = {
		Model = petModel,
		CurrentCFrame = startCf,
	}
	PlayerDataService.SendToast(
		player,
		"Reward",
		"Equipped Test Pet: Sigma Patrik Bunny! (Blender GLB ready in assets/models/)"
	)
end

local function buildPedestal(
	parent: Instance,
	pos: Vector3,
	accentColor: Color3,
	title: string,
	subtitle: string
): Part
	createPart({
		Name = "PedestalBase",
		Size = Vector3.new(7.4, 1.0, 7.4),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.5, 0)),
		Color = Color3.fromRGB(36, 42, 54),
		Material = Enum.Material.Metal,
		Parent = parent,
	})
	local top = createPart({
		Name = "PedestalTop",
		Size = Vector3.new(5.6, 2.4, 5.6),
		CFrame = CFrame.new(pos + Vector3.new(0, 2.2, 0)),
		Color = Color3.fromRGB(238, 242, 248),
		Material = Enum.Material.SmoothPlastic,
		Parent = parent,
	})
	createPart({
		Name = "PedestalRing",
		Size = Vector3.new(6.1, 0.22, 6.1),
		CFrame = CFrame.new(pos + Vector3.new(0, 3.22, 0)),
		Color = accentColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = parent,
	})
	createPart({
		Name = "PedestalTurntable",
		Size = Vector3.new(5.75, 0.24, 5.75),
		CFrame = CFrame.new(pos + Vector3.new(0, 3.45, 0)),
		Color = Color3.fromRGB(238, 242, 248),
		Material = Enum.Material.SmoothPlastic,
		Parent = parent,
	})

	addBillboardSign(top, title, subtitle, accentColor, Vector3.new(0, 7.8, 0))
	return top
end

local function buildTestLab()
	local worldsFolder = Workspace:FindFirstChild("Worlds")
	if not worldsFolder then
		worldsFolder = Instance.new("Folder")
		worldsFolder.Name = "Worlds"
		worldsFolder.Parent = Workspace
	end

	if worldsFolder:FindFirstChild("TestLab") then
		return
	end

	local labFolder = Instance.new("Folder")
	labFolder.Name = "TestLab"
	labFolder.Parent = worldsFolder

	local decorFolder = Instance.new("Folder")
	decorFolder.Name = "Decor"
	decorFolder.Parent = labFolder

	-- Bright clean studio showroom platform
	createPart({
		Name = "StudioFloor",
		Size = FLOOR_SIZE,
		CFrame = CFrame.new(TEST_LAB_ORIGIN + Vector3.new(0, -FLOOR_SIZE.Y * 0.5, 0)),
		Color = Color3.fromRGB(224, 229, 236),
		Material = Enum.Material.Concrete,
		Parent = decorFolder,
	})
	createPart({
		Name = "StudioUnderBase",
		Size = Vector3.new(FLOOR_SIZE.X - 4, 18, FLOOR_SIZE.Z - 4),
		CFrame = CFrame.new(TEST_LAB_ORIGIN + Vector3.new(0, -13, 0)),
		Color = Color3.fromRGB(48, 54, 66),
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		Parent = decorFolder,
	})

	-- Clean studio walkway stripes guiding eyes from Spawn to Pet Gallery & Test Strip
	createPart({
		Name = "CenterRunway",
		Size = Vector3.new(12, 0.16, 76),
		CFrame = CFrame.new(TEST_LAB_ORIGIN + Vector3.new(0, 0.08, -4)),
		Color = Color3.fromRGB(54, 60, 72),
		Material = Enum.Material.SmoothPlastic,
		Parent = decorFolder,
	})
	createPart({
		Name = "GalleryStrip",
		Size = Vector3.new(72, 0.16, 12),
		CFrame = CFrame.new(TEST_LAB_ORIGIN + Vector3.new(0, 0.08, -16)),
		Color = Color3.fromRGB(64, 72, 86),
		Material = Enum.Material.SmoothPlastic,
		Parent = decorFolder,
	})

	-- Low perimeter safety curbs
	local half = FLOOR_SIZE.X * 0.5 - 1
	local borders = {
		{ Size = Vector3.new(FLOOR_SIZE.X, 1.4, 2), Pos = Vector3.new(0, 0.7, -half) },
		{ Size = Vector3.new(FLOOR_SIZE.X, 1.4, 2), Pos = Vector3.new(0, 0.7, half) },
		{ Size = Vector3.new(2, 1.4, FLOOR_SIZE.Z), Pos = Vector3.new(-half, 0.7, 0) },
		{ Size = Vector3.new(2, 1.4, FLOOR_SIZE.Z), Pos = Vector3.new(half, 0.7, 0) },
	}
	for idx, b in borders do
		createPart({
			Name = "StudioCurb_" .. tostring(idx),
			Size = b.Size,
			CFrame = CFrame.new(TEST_LAB_ORIGIN + b.Pos),
			Color = Color3.fromRGB(255, 196, 48),
			Material = Enum.Material.SmoothPlastic,
			Parent = decorFolder,
		})
	end

	-- TestLab Spawn pad (faces -Z straight toward the Blender Pet Showcase!)
	local spawnPart = createPart({
		Name = "Spawn",
		Size = Vector3.new(12, 1, 12),
		CFrame = CFrame.new(TEST_LAB_ORIGIN + Vector3.new(0, 0.5, 22)),
		Color = Color3.fromRGB(255, 198, 48),
		Material = Enum.Material.SmoothPlastic,
		Parent = labFolder,
	})
	addBillboardSign(
		spawnPart,
		"REWOL STUDIO TEST LAB",
		"All Blender Pets · Prototypes · Mechanics Testing Zone",
		Color3.fromRGB(255, 212, 68),
		Vector3.new(0, 8.8, 0)
	)

	-- Return to Lobby Portal (South behind Spawn)
	local returnPos = TEST_LAB_ORIGIN + Vector3.new(0, 0, 44)
	createPart({
		Name = "ReturnArch_Left",
		Size = Vector3.new(2.4, 11.5, 3),
		CFrame = CFrame.new(returnPos + Vector3.new(-5.6, 5.75, 0)),
		Color = Color3.fromRGB(44, 52, 66),
		Material = Enum.Material.Metal,
		Parent = decorFolder,
	})
	createPart({
		Name = "ReturnArch_Right",
		Size = Vector3.new(2.4, 11.5, 3),
		CFrame = CFrame.new(returnPos + Vector3.new(5.6, 5.75, 0)),
		Color = Color3.fromRGB(44, 52, 66),
		Material = Enum.Material.Metal,
		Parent = decorFolder,
	})
	createPart({
		Name = "ReturnArch_Top",
		Size = Vector3.new(13.6, 2.2, 3.2),
		CFrame = CFrame.new(returnPos + Vector3.new(0, 12.6, 0)),
		Color = Color3.fromRGB(72, 224, 132),
		Material = Enum.Material.Neon,
		Parent = decorFolder,
	})
	local returnPortal = createPart({
		Name = "ReturnToLobbyPortal",
		Size = Vector3.new(8.8, 11.2, 2.4),
		CFrame = CFrame.new(returnPos + Vector3.new(0, 5.6, 0)),
		Color = Color3.fromRGB(72, 224, 132),
		Material = Enum.Material.Neon,
		Transparency = 0.34,
		CanCollide = false,
		Parent = labFolder,
	})
	returnPortal:SetAttribute("TargetWorldId", "Lobby")
	CollectionService:AddTag(returnPortal, Registry.CollectionTags.WorldPortal)

	local returnPrompt = Instance.new("ProximityPrompt")
	returnPrompt.Name = "ReturnLobbyPrompt"
	returnPrompt.ActionText = "Return"
	returnPrompt.ObjectText = "Patrik World Lobby"
	returnPrompt.HoldDuration = 0
	returnPrompt.MaxActivationDistance = 14
	returnPrompt.RequiresLineOfSight = false
	returnPrompt.Parent = returnPortal

	addBillboardSign(
		returnPortal,
		"RETURN TO LOBBY",
		"Walk through or press E to return to Patrik World Hub",
		Color3.fromRGB(92, 240, 142),
		Vector3.new(0, 10.6, 0)
	)

	-- =========================================================================
	-- PEDESTAL #1: SIGMA PATRIK BUNNY TEST PET (Hero Display + Interactive Equip!)
	-- =========================================================================
	local ped1Pos = TEST_LAB_ORIGIN + Vector3.new(-21, 0, -16)
	local ped1Top = buildPedestal(
		decorFolder,
		ped1Pos,
		Color3.fromRGB(255, 202, 58),
		"TEST PET #1: SIGMA PATRIK BUNNY",
		"Blender GLB: test_sigma_patrik_pet.glb · Press E to Equip Preview!"
	)
	showcaseBaseCFrame = CFrame.new(ped1Pos + Vector3.new(0, 3.8, 0))
		* CFrame.Angles(0, math.rad(180), 0)
	showcaseSpinnerModel = buildSigmaPatrikPetModel(showcaseBaseCFrame, 1.85, labFolder)

	local equipPrompt = Instance.new("ProximityPrompt")
	equipPrompt.Name = "EquipSigmaTestPetPrompt"
	equipPrompt.ActionText = "Equip / Unequip"
	equipPrompt.ObjectText = "Sigma Patrik Test Pet"
	equipPrompt.HoldDuration = 0
	equipPrompt.MaxActivationDistance = 14
	equipPrompt.RequiresLineOfSight = false
	equipPrompt.Parent = ped1Top
	table.insert(connections, equipPrompt.Triggered:Connect(toggleTestPetFollower))

	-- =========================================================================
	-- PEDESTALS #2–#4: READY SHOWCASE SLOTS FOR FUTURE BLENDER PETS & ASSETS
	-- =========================================================================
	buildPedestal(
		decorFolder,
		TEST_LAB_ORIGIN + Vector3.new(-7, 0, -16),
		Color3.fromRGB(76, 198, 255),
		"BLENDER PET SLOT #2",
		"Ready for next custom Blender pet prototype"
	)
	buildPedestal(
		decorFolder,
		TEST_LAB_ORIGIN + Vector3.new(7, 0, -16),
		Color3.fromRGB(178, 104, 255),
		"BLENDER PET SLOT #3",
		"Ready for next custom Blender pet prototype"
	)
	buildPedestal(
		decorFolder,
		TEST_LAB_ORIGIN + Vector3.new(21, 0, -16),
		Color3.fromRGB(92, 240, 140),
		"TEST PROP / WEAPON SLOT #4",
		"Ready for future weapons, shoes & gadgets"
	)

	-- =========================================================================
	-- MECHANICS TEST LANE (East Side: Speed Pad, Bounce Pad & Moving Platform)
	-- =========================================================================
	local speedPad = createPart({
		Name = "TestSpeedPad",
		Size = Vector3.new(8, 0.5, 14),
		CFrame = CFrame.new(TEST_LAB_ORIGIN + Vector3.new(36, 0.25, 8)),
		Color = Color3.fromRGB(48, 224, 255),
		Material = Enum.Material.Neon,
		Parent = labFolder,
	})
	speedPad:SetAttribute("Multiplier", 1.65)
	speedPad:SetAttribute("Duration", 2.5)
	CollectionService:AddTag(speedPad, Registry.CollectionTags.SpeedPad)
	addBillboardSign(
		speedPad,
		"SPEED PAD TEST",
		"1.65x Speed Boost (2.5s)",
		Color3.fromRGB(72, 232, 255),
		Vector3.new(0, 5.2, 0)
	)

	local bouncePad = createPart({
		Name = "TestBouncePad",
		Size = Vector3.new(8, 0.7, 8),
		CFrame = CFrame.new(TEST_LAB_ORIGIN + Vector3.new(36, 0.35, -8)),
		Color = Color3.fromRGB(255, 118, 52),
		Material = Enum.Material.Neon,
		Parent = labFolder,
	})
	bouncePad:SetAttribute("BounceVelocity", 95)
	CollectionService:AddTag(bouncePad, Registry.CollectionTags.BouncePad)
	addBillboardSign(
		bouncePad,
		"BOUNCE PAD TEST",
		"Vertical Impulse: 95 studs/s",
		Color3.fromRGB(255, 142, 72),
		Vector3.new(0, 5.2, 0)
	)

	local movingPlat = createPart({
		Name = "TestMovingPlatform",
		Size = Vector3.new(10, 1.4, 10),
		CFrame = CFrame.new(TEST_LAB_ORIGIN + Vector3.new(36, 4.5, -28)),
		Color = Color3.fromRGB(162, 104, 255),
		Material = Enum.Material.SmoothPlastic,
		Parent = labFolder,
	})
	movingPlat:SetAttribute("MoveOffset", Vector3.new(0, 0, 10))
	movingPlat:SetAttribute("Speed", 1.6)
	CollectionService:AddTag(movingPlat, Registry.CollectionTags.MovingPlatform)

	-- Safety void catch plane below TestLab
	local killPlane = createPart({
		Name = "TestLabKillBrick",
		Size = Vector3.new(320, 2, 320),
		CFrame = CFrame.new(TEST_LAB_ORIGIN + Vector3.new(0, -28, 0)),
		Color = Color3.fromRGB(20, 24, 34),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 1,
		CanCollide = false,
		Parent = labFolder,
	})
	killPlane:SetAttribute("WorldId", "TestLab")
	CollectionService:AddTag(killPlane, Registry.CollectionTags.KillBrick)
end

local function onHeartbeat(dt: number)
	local now = os.clock()
	if showcaseSpinnerModel and showcaseSpinnerModel.Parent then
		local bobY = math.sin(now * 2.2) * 0.35
		local spin = CFrame.Angles(0, now * 0.85, 0)
		showcaseSpinnerModel:PivotTo(showcaseBaseCFrame * CFrame.new(0, bobY, 0) * spin)
	end

	local alpha = 1 - math.exp(-7.5 * math.clamp(dt, 0, 0.1))
	for player, entry in followerByPlayer do
		if player.Parent ~= Players or not entry.Model.Parent then
			removeTestPetFollower(player)
			continue
		end
		local char = player.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			local bob = math.sin(now * 3.6) * 0.38
			local targetPos = (root.CFrame * CFrame.new(3.1, 1.4 + bob, 2.6)).Position
			local lookTarget = targetPos + root.CFrame.LookVector * 8
			local targetCf = CFrame.lookAt(targetPos, lookTarget)
			entry.CurrentCFrame = entry.CurrentCFrame:Lerp(targetCf, alpha)
			entry.Model:PivotTo(entry.CurrentCFrame)
		end
	end
end

local TestLabBuilder: Types.ModuleLifecycle = {
	Order = 28,
}

function TestLabBuilder.Init()
	if initialized or workspace:FindFirstChild("World") then
		return
	end
	initialized = true
	buildTestLab()
end

function TestLabBuilder.Start()
	if workspace:FindFirstChild("World") then
		return
	end
	if not heartbeatConn then
		heartbeatConn = RunService.Heartbeat:Connect(onHeartbeat)
	end
end

function TestLabBuilder.OnPlayerRemoving(player: Player)
	removeTestPetFollower(player)
end

function TestLabBuilder.OnShutdown()
	if heartbeatConn then
		heartbeatConn:Disconnect()
		heartbeatConn = nil
	end
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	for player in table.clone(followerByPlayer) do
		removeTestPetFollower(player)
	end
end

return table.freeze(TestLabBuilder)
