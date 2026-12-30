--!strict
-- [DEV 3] M12-03 plaza additions (Order = 14.2, right after LobbyPlazaUpgradeService).
--   * Four new stations on the sightlines from spawn: Restock Shop, Overclock Breeder, Enchant
--     Overclock and Forever Pack Stand, plus the Global Event Timer under the Mythic timer arch.
--     The breeder keeps the RebirthPedestal tag and rebirth_pedestal model it was built with (M15-04).
--   * Sculta model loader: put an imported .glb (same name as in assets/models) under
--     ReplicatedStorage/Assets/Models or ServerStorage and it replaces the part-built look on the next
--     server start. Prompts, titles and collisions always stay on the part-built version.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

type HeroModel = {
	Station: string,
	Asset: string,
	Height: number,
	Position: Vector3,
	Facing: Vector3,
	OnlyPrefixes: { string }?, -- hide just these parts instead of the whole station
}

local PLAZA_NAME = "M11_ConversionPlaza"
local PLAZA_CENTER = Vector3.new(0, 0, 98)
-- The event timer hangs under the Mythic timer screen, between its pylons
local TIMER_DROP = 8.1
local TIMER_FALLBACK = CFrame.lookAt(Vector3.new(-78, 12.4, 18), Vector3.new(0, 12.4, 98))
local TIMER_SIZE = Vector3.new(29.4, 5.4, 0.6)

local NAVY = Color3.fromRGB(34, 40, 62)
local GOLD = Color3.fromRGB(255, 204, 48)
local MARBLE = Color3.fromRGB(246, 244, 238)
local WOOD = Color3.fromRGB(172, 108, 52)
local CYAN = Color3.fromRGB(48, 216, 255)
local MAGENTA = Color3.fromRGB(255, 92, 230)
local PURPLE = Color3.fromRGB(168, 78, 255)
local STONE_VIOLET = Color3.fromRGB(98, 78, 144)
local PINK = Color3.fromRGB(255, 88, 168)
local LIME = Color3.fromRGB(82, 255, 92)
local WHITE = Color3.fromRGB(255, 255, 255)

local HERO_MODELS: { HeroModel } = {
	{
		Station = "StarterPackPedestal",
		Asset = "starter_egg_pedestal",
		Height = 5.2,
		Position = Vector3.new(-32, 0, 76),
		Facing = Vector3.new(0, 0, 108),
	},
	{
		Station = "ServerBoostTotem",
		Asset = "server_boost_totem",
		Height = 22,
		Position = Vector3.new(36, 0, 32),
		Facing = PLAZA_CENTER,
	},
	{
		Station = "VipGoldenLounge",
		Asset = "vip_golden_arch",
		Height = 18.5,
		Position = Vector3.new(93, 0, 108),
		Facing = Vector3.new(0, 0, 108),
		OnlyPrefixes = { "Arch", "Crown" },
	},
	{
		Station = "PetFuseMachine",
		Asset = "pet_fuse_machine",
		Height = 17,
		Position = Vector3.new(-112, 0, 98),
		Facing = PLAZA_CENTER,
	},
	{
		Station = "ChampionPodium",
		Asset = "leaderboard_trophy_podium",
		Height = 8.75,
		Position = Vector3.new(0, 0, 148),
		Facing = PLAZA_CENTER,
	},
	{
		Station = "FreeRewardsChest",
		Asset = "gift_chest_stand",
		Height = 7.8,
		Position = Vector3.new(-46, 0, 114),
		Facing = Vector3.new(0, 0, 108),
	},
	{
		Station = "RestockShopStation",
		Asset = "restock_shop_stand",
		Height = 13.2,
		Position = Vector3.new(-36, 0, 32),
		Facing = PLAZA_CENTER,
	},
	{
		Station = "RebirthPedestal",
		Asset = "rebirth_pedestal",
		Height = 14.4,
		Position = Vector3.new(78, 0, 142),
		Facing = PLAZA_CENTER,
	},
	{
		Station = "EnchantMachine",
		Asset = "enchant_machine",
		Height = 13.5,
		Position = Vector3.new(-116, 0, 62),
		Facing = PLAZA_CENTER,
	},
	{
		Station = "ForeverPackStand",
		Asset = "forever_pack_stand",
		Height = 11.9,
		Position = Vector3.new(46, 0, 114),
		Facing = Vector3.new(0, 0, 108),
	},
}

-- Tops and offsets of the three steps in leaderboard_trophy_podium.glb at Height = 8.75
local PODIUM_STEPS = table.freeze({
	{ X = 0, Top = 5.9 },
	{ X = -6.17, Top = 4.45 },
	{ X = 6.17, Top = 3.35 },
})

local LobbyStationsService = {
	Order = 14.2,
}

local function addPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local isGlow = material == Enum.Material.Neon
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape or Enum.PartType.Block
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = not isGlow
	part.CanTouch = false
	part.CastShadow = not isGlow
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- Upright cylinder: `bottomY` is measured from the station floor.
local function addDisc(
	parent: Instance,
	name: string,
	diameter: number,
	height: number,
	bottomY: number,
	origin: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	return addPart(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		origin * CFrame.new(0, bottomY + height / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material,
		Enum.PartType.Cylinder
	)
end

-- Upright ring made of short bars, facing the station's front.
local function addRing(
	parent: Instance,
	name: string,
	radius: number,
	thickness: number,
	segments: number,
	center: CFrame,
	color: Color3,
	material: Enum.Material
)
	local length = 2 * radius * math.tan(math.pi / segments) + thickness * 0.3
	for index = 1, segments do
		addPart(
			parent,
			name,
			Vector3.new(length, thickness, thickness),
			center * CFrame.Angles(0, 0, index / segments * math.pi * 2) * CFrame.new(0, radius, 0),
			color,
			material
		)
	end
end

local function addTitle(
	anchor: BasePart,
	height: number,
	title: string,
	subtitle: string,
	color: Color3
)
	-- An upright attachment: billboard offsets turn with the part, and some anchors are lying cylinders
	local mount = Instance.new("Attachment")
	mount.Name = "TitleMount"
	mount.Parent = anchor
	mount.WorldCFrame = CFrame.new(anchor.Position + Vector3.new(0, height, 0))
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "LandmarkTitle"
	billboard.Size = UDim2.fromScale(13, 3.8)
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 75
	billboard.Parent = mount

	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.Size = UDim2.fromScale(1, 1)
	pill.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	pill.BackgroundTransparency = 0.22
	pill.BorderSizePixel = 0
	pill.Parent = billboard
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = pill
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 2.0
	stroke.Parent = pill

	for index, text in { title, subtitle } do
		local label = Instance.new("TextLabel")
		label.Name = if index == 1 then "TitleLabel" else "SubLabel"
		label.Size = UDim2.fromScale(0.92, if index == 1 then 0.54 else 0.34)
		label.Position = UDim2.fromScale(0.04, if index == 1 then 0.04 else 0.60)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.Text = text
		label.TextColor3 = if index == 1 then color else WHITE
		label.TextStrokeColor3 = Color3.fromRGB(16, 18, 26)
		label.TextStrokeTransparency = 0.08
		label.TextScaled = true
		label.Parent = pill
		local c = Instance.new("UITextSizeConstraint")
		c.MinTextSize = 9
		c.MaxTextSize = if index == 1 then 34 else 22
		c.Parent = label
	end
end

local function addPrompt(anchor: BasePart, name: string, action: string, object: string)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor
end

local function buildRestockShop(model: Model, cf: CFrame): BasePart
	local deck =
		addPart(model, "Deck", Vector3.new(14, 0.9, 10.6), cf * CFrame.new(0, 0.45, 0), NAVY)
	addPart(model, "DeckTrim", Vector3.new(13, 0.3, 9.6), cf * CFrame.new(0, 1.05, 0), GOLD)
	local counter = addPart(
		model,
		"Counter",
		Vector3.new(11, 3.3, 2.8),
		cf * CFrame.new(0, 2.8, -1.9),
		WOOD,
		Enum.Material.Wood
	)
	addPart(model, "CounterTop", Vector3.new(12, 0.5, 3.5), cf * CFrame.new(0, 4.6, -1.9), MARBLE)
	addPart(model, "BackWall", Vector3.new(11.8, 10.4, 0.7), cf * CFrame.new(0, 6.3, 3.3), NAVY)
	addPart(model, "Shelf", Vector3.new(10.7, 0.35, 1.7), cf * CFrame.new(0, 6, 2.3), WOOD)
	for index, color in { Color3.fromRGB(140, 216, 255), LIME, PINK } do
		local offset = CFrame.new((index - 2) * 3.4, 7.1, 2.3)
		addPart(
			model,
			"StockEgg",
			Vector3.new(1.8, 1.8, 1.8),
			cf * offset,
			color,
			nil,
			Enum.PartType.Ball
		)
	end
	for _, side in { -1, 1 } do
		addPart(
			model,
			"Post",
			Vector3.new(0.7, 8.8, 0.7),
			cf * CFrame.new(side * 5.6, 5.5, -2.9),
			GOLD
		)
	end
	for index = 1, 6 do
		addPart(
			model,
			"AwningStripe",
			Vector3.new(2.15, 0.45, 8.6),
			cf * CFrame.new((index - 3.5) * 2.15, 10.8, -0.4) * CFrame.Angles(math.rad(12), 0, 0),
			if index % 2 == 0 then CYAN else WHITE
		)
	end
	local clock = cf * CFrame.new(0, 11.1, -4.9)
	local flat = CFrame.Angles(0, math.rad(90), 0)
	addPart(
		model,
		"ClockRing",
		Vector3.new(0.7, 4.2, 4.2),
		clock * flat,
		GOLD,
		nil,
		Enum.PartType.Cylinder
	)
	addPart(
		model,
		"ClockFace",
		Vector3.new(0.8, 3.4, 3.4),
		clock * flat,
		WHITE,
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	addPart(model, "ClockHand", Vector3.new(0.3, 1.4, 0.2), clock * CFrame.new(0, 0.5, -0.5), NAVY)
	addPart(model, "ClockHand", Vector3.new(1, 0.3, 0.2), clock * CFrame.new(-0.4, 0, -0.5), NAVY)
	addPrompt(counter, "RestockShopPrompt", "Open Restock Shop", "New stock every 5 minutes")
	addTitle(counter, 13.4, "RESTOCK SHOP", "New stock every 5 min · Same in every server", CYAN)
	return deck
end

local function buildRebirthPedestal(model: Model, cf: CFrame): BasePart
	local base = addDisc(model, "TierLow", 12, 1.1, 0, cf, MARBLE, Enum.Material.Marble)
	addDisc(model, "TierGlow", 10.8, 0.4, 1.05, cf, PURPLE, Enum.Material.Neon)
	addDisc(model, "TierMid", 9.8, 1.1, 1.4, cf, NAVY)
	local top = addDisc(model, "TierTop", 7.6, 0.9, 2.5, cf, GOLD, Enum.Material.Metal)
	local ring = cf * CFrame.new(0, 8.4, 0)
	addRing(model, "RingGold", 4.1, 1, 18, ring, GOLD, Enum.Material.Metal)
	addRing(model, "RingGlow", 3.4, 0.35, 18, ring, PURPLE, Enum.Material.Neon)
	local neon = Enum.Material.Neon
	addPart(model, "ArrowStem", Vector3.new(1.3, 2.8, 0.8), ring * CFrame.new(0, -1, 0), GOLD, neon)
	for _, side in { -1, 1 } do
		addPart(
			model,
			"ArrowHead",
			Vector3.new(0.95, 2.9, 0.8),
			ring * CFrame.new(side * 0.85, 0.9, 0) * CFrame.Angles(0, 0, math.rad(side * 45)),
			GOLD,
			neon
		)
	end
	addPart(
		model,
		"CrownGem",
		Vector3.new(1.3, 1.3, 1.3),
		ring * CFrame.new(0, 5.4, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
		CYAN,
		neon
	)
	addPrompt(top, "OverclockBreederPrompt", "Open Overclock Breeder", "Evolve pets up to 20x")
	addTitle(top, 13.6, "⚡ OVERCLOCK BREEDER", "Evolve Pets up to 20x!", PURPLE)
	return base
end

local function buildEnchantMachine(model: Model, cf: CFrame): BasePart
	local base =
		addPart(model, "Base", Vector3.new(14, 1.5, 9.6), cf * CFrame.new(0, 0.75, 0), NAVY)
	local neon = Enum.Material.Neon
	addPart(
		model,
		"BaseGlow",
		Vector3.new(12.8, 0.35, 8.4),
		cf * CFrame.new(0, 1.65, 0),
		MAGENTA,
		neon
	)
	addDisc(model, "AltarFoot", 7, 0.8, 1.6, cf, STONE_VIOLET, Enum.Material.Slate)
	addDisc(model, "AltarNeck", 4.8, 2, 2.4, cf, STONE_VIOLET, Enum.Material.Slate)
	local bowl = addDisc(model, "AltarBowl", 6.8, 0.9, 4.4, cf, GOLD, Enum.Material.Metal)
	addPart(
		model,
		"Crystal",
		Vector3.new(2.3, 4.6, 2.3),
		cf * CFrame.new(0, 8.6, 0) * CFrame.Angles(0, math.rad(45), 0),
		CYAN,
		neon
	)
	for index = 1, 4 do
		local turn = cf * CFrame.Angles(0, math.rad(45 + index * 90), 0)
		addPart(
			model,
			"ClawLow",
			Vector3.new(0.6, 3.8, 0.6),
			turn * CFrame.new(0, 6.9, -3) * CFrame.Angles(math.rad(-12), 0, 0),
			GOLD,
			Enum.Material.Metal
		)
		addPart(
			model,
			"ClawTip",
			Vector3.new(0.5, 3, 0.5),
			turn * CFrame.new(0, 9.9, -2.6) * CFrame.Angles(math.rad(32), 0, 0),
			GOLD,
			Enum.Material.Metal
		)
	end
	for _, side in { -1, 1 } do
		local pylon = cf * CFrame.new(side * 5.4, 0, 1.6)
		addPart(
			model,
			"Pylon",
			Vector3.new(1.8, 7.6, 1.8),
			pylon * CFrame.new(0, 5.4, 0),
			STONE_VIOLET,
			Enum.Material.Slate
		)
		for rune = 1, 3 do
			addPart(
				model,
				"Rune",
				Vector3.new(0.8, 1.1, 0.2),
				pylon * CFrame.new(0, 1.6 + rune * 1.9, -0.95),
				MAGENTA,
				neon
			)
		end
		addPart(
			model,
			"PylonOrb",
			Vector3.new(2.1, 2.1, 2.1),
			pylon * CFrame.new(0, 10, 0),
			GOLD,
			neon,
			Enum.PartType.Ball
		)
	end
	addPart(model, "Console", Vector3.new(4.4, 2.5, 1.7), cf * CFrame.new(0, 2.7, -3.9), NAVY)
	addPart(model, "Button", Vector3.new(1.4, 0.4, 1), cf * CFrame.new(0, 4.1, -3.9), LIME, neon)
	addPrompt(bowl, "EnchantPrompt", "Open Enchant Lab", "Roll and overclock pet traits")
	addTitle(bowl, 10.4, "✨ ENCHANT OVERCLOCK", "Upgrade Traits to Tier V!", MAGENTA)
	return base
end

local function buildForeverPackStand(model: Model, cf: CFrame): BasePart
	local base = addDisc(model, "DaisLow", 11.2, 1, 0, cf, MARBLE, Enum.Material.Marble)
	addDisc(model, "DaisGlow", 10, 0.4, 0.95, cf, GOLD, Enum.Material.Neon)
	addDisc(model, "DaisTop", 9.2, 0.8, 1.3, cf, NAVY)
	local box =
		addPart(model, "GiftBox", Vector3.new(5.2, 4.2, 5.2), cf * CFrame.new(0, 4.2, 0), PINK)
	addPart(
		model,
		"GiftLid",
		Vector3.new(5.8, 1.1, 5.8),
		cf * CFrame.new(0, 6.8, 0),
		Color3.fromRGB(226, 52, 142)
	)
	addPart(model, "RibbonA", Vector3.new(5.95, 5.4, 1.1), cf * CFrame.new(0, 4.7, 0), GOLD)
	addPart(model, "RibbonB", Vector3.new(1.1, 5.4, 5.95), cf * CFrame.new(0, 4.7, 0), GOLD)
	for _, side in { -1, 1 } do
		addRing(
			model,
			"InfinityLoop",
			1.65,
			0.75,
			12,
			cf * CFrame.new(side * 1.75, 9.6, 0),
			GOLD,
			Enum.Material.Metal
		)
	end
	addPart(
		model,
		"InfinityKnot",
		Vector3.new(1.5, 1.5, 1.5),
		cf * CFrame.new(0, 9.6, 0),
		WHITE,
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	addPrompt(box, "ForeverPackPrompt", "Open Forever Pack", "Free rewards every day")
	addTitle(box, 9.6, "FOREVER PACK", "FREE rewards · Resets every day", GOLD)
	return base
end

local STATION_BUILDERS: { [string]: (Model, CFrame) -> BasePart } = {
	RestockShopStation = buildRestockShop,
	RebirthPedestal = buildRebirthPedestal,
	EnchantMachine = buildEnchantMachine,
	ForeverPackStand = buildForeverPackStand,
}

local function getEventTimerCFrame(plaza: Instance): CFrame
	local lobby = plaza.Parent
	local mythicBoard = if lobby then lobby:FindFirstChild("GlobalMythicTimer") else nil
	local screen = if mythicBoard then mythicBoard:FindFirstChild("TimerScreen") else nil
	return if screen and screen:IsA("BasePart")
		then screen.CFrame * CFrame.new(0, -TIMER_DROP, 0)
		else TIMER_FALLBACK
end

local function buildEventTimer(plaza: Instance)
	local timerCf = getEventTimerCFrame(plaza)
	local board = Instance.new("Model")
	board.Name = "GlobalEventTimer"
	addPart(
		board,
		"TimerFrame",
		TIMER_SIZE + Vector3.new(0, 0.5, -0.2),
		timerCf,
		GOLD,
		Enum.Material.Metal
	)
	-- One panel per side. The client fills in the labels of every part tagged GlobalEventBoard.
	for _, yaw in { 0, 180 } do
		local panel = addPart(
			board,
			"TimerPanel",
			Vector3.new(TIMER_SIZE.X - 0.6, TIMER_SIZE.Y - 0.6, 0.2),
			timerCf * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.new(0, 0, -TIMER_SIZE.Z / 2),
			NAVY
		)
		local surface = Instance.new("SurfaceGui")
		surface.Face = Enum.NormalId.Front
		surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		surface.PixelsPerStud = 40
		surface.LightInfluence = 0
		surface.Parent = panel
		for _, row in
			{
				{ Name = "Title", Y = 0.03, Height = 0.24 },
				{ Name = "Countdown", Y = 0.28, Height = 0.44 },
				{ Name = "Detail", Y = 0.74, Height = 0.23 },
			}
		do
			local label = Instance.new("TextLabel")
			label.Name = row.Name
			label.Size = UDim2.fromScale(0.96, row.Height)
			label.Position = UDim2.fromScale(0.02, row.Y)
			label.BackgroundTransparency = 1
			label.Font = Enum.Font.FredokaOne
			label.Text = ""
			label.TextColor3 = WHITE
			label.TextScaled = true
			label.Parent = surface
		end
		CollectionService:AddTag(panel, "GlobalEventBoard")
	end
	board.Parent = plaza
end

local function findHeroTemplate(assetName: string): PVInstance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local models = if assets then assets:FindFirstChild("Models") else nil
	local found = (if models then models:FindFirstChild(assetName) else nil)
		or ServerStorage:FindFirstChild(assetName, true)
	return if found and found:IsA("PVInstance") then found else nil
end

local function shouldHide(name: string, prefixes: { string }?): boolean
	if not prefixes then
		return true
	end
	for _, prefix in prefixes do
		if string.sub(name, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

local function fitPodiumSteps(podium: Instance)
	for rank, spec in PODIUM_STEPS do
		local step = podium:FindFirstChild("PodiumStep_" .. tostring(rank))
		if step and step:IsA("BasePart") then
			step.Size = Vector3.new(step.Size.X, spec.Top, step.Size.Z)
			step.CFrame = CFrame.new(spec.X, spec.Top / 2, step.Position.Z)
			step:SetAttribute("StandTopY", spec.Top)
		end
	end
end

local function applyHeroModel(station: Instance, hero: HeroModel)
	local template = findHeroTemplate(hero.Asset)
	if not template then
		return
	end
	local visual = Instance.new("Model")
	visual.Name = "HeroVisual"
	template:Clone().Parent = visual
	for _, item in visual:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanTouch = false
			item.CanQuery = false
		end
	end
	-- Importers disagree about units, so the size comes from Height, not from the file.
	local _, size = visual:GetBoundingBox()
	if size.Y <= 0 then
		warn("[LobbyStationsService] Hero model has no parts: " .. hero.Asset)
		visual:Destroy()
		return
	end
	visual:ScaleTo(hero.Height / size.Y)
	local box, scaledSize = visual:GetBoundingBox()
	local target = CFrame.lookAt(hero.Position, hero.Facing) * CFrame.new(0, scaledSize.Y / 2, 0)
	visual:PivotTo(target * box:ToObjectSpace(visual:GetPivot()))

	for _, item in station:GetDescendants() do
		if item:IsA("BasePart") and shouldHide(item.Name, hero.OnlyPrefixes) then
			item.Transparency = 1
			item.CastShadow = false
		end
	end
	if hero.Station == "ChampionPodium" then
		fitPodiumSteps(station)
	end
	visual.Parent = station
end

local function upgrade()
	local world = Workspace:FindFirstChild("World")
	local lobby = if world then world:FindFirstChild("Lobby") else nil
	local plaza = if lobby then lobby:FindFirstChild(PLAZA_NAME) else nil
	if not plaza or plaza:FindFirstChild("GlobalEventTimer") then
		return
	end
	buildEventTimer(plaza)
	for _, hero in HERO_MODELS do
		local builder = STATION_BUILDERS[hero.Station]
		if builder then
			local model = Instance.new("Model")
			model.Name = hero.Station
			model.PrimaryPart = builder(model, CFrame.lookAt(hero.Position, hero.Facing))
			model.Parent = plaza
			CollectionService:AddTag(model, hero.Station)
		end
		local station = plaza:FindFirstChild(hero.Station, true)
		if station then
			applyHeroModel(station, hero)
		end
	end
end

function LobbyStationsService.Init()
	upgrade()
end

return table.freeze(LobbyStationsService)
