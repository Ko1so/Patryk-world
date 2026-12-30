--!strict
-- M19-24: the four voxel shops of the left wing: INDEX, RESTOCK, GEAR and LEGS (Order = 14.3, after
-- the plaza and before LobbySignService, which writes the word on each booth's SignMount).
-- Places come from LobbyLayoutConfig. Wooden stalls saved in older worlds are removed.
--
-- The station tag sits on the booth's Model and the ProximityPrompt inside it: the client opens the
-- window through StationPromptController. The circle on the ground is only decoration.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LobbyLayoutConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("LobbyLayoutConfig") :: ModuleScript)

local Booths = script.Parent.Parent:WaitForChild("Booths")
local BoothIcons = require(Booths:WaitForChild("BoothIcons") :: ModuleScript)
local BoothProps = require(Booths:WaitForChild("BoothProps") :: ModuleScript)
local BoothShell = require(Booths:WaitForChild("BoothShell") :: ModuleScript)
local VoxelKit = require(Booths:WaitForChild("VoxelKit") :: ModuleScript)

type Paint = VoxelKit.Paint

type Booth = {
	Id: string,
	Station: string, -- key of LobbyLayoutConfig and the CollectionService tag
	PromptName: string,
	Action: string,
	Object: string,
	Theme: BoothShell.Theme,
	PadCore: Paint,
	PadMark: Paint,
}

local paint = VoxelKit.Paint
local NEON = Enum.Material.Neon
local FOLDER_NAME = "Shops"
local PROMPT_SPOT = Vector3.new(0, 4.2, -4.3)
local PROMPT_DISTANCE = 16
local LAMP_SPOT = Vector3.new(0, 8.5, -1.5)
local LAMP_RANGE = 16
local LAMP_BRIGHTNESS = 0.55
local LAMP_COLOR = Color3.fromRGB(255, 240, 214)

local PURPLE = paint("9E64FF")
local BLUE = paint("28A0FF")
local YELLOW = paint("FFD23C")
local GRAPHITE = paint("2B2E36")
local MINT = paint("2EBE96")
local GOLD = paint("FFD24C")
local DARK = paint("23283C")
-- Neon renders lighter than its colour, so these are a step deeper than the lights should look
local PURPLE_LIGHT = paint("B46CFF", NEON)
local BLUE_LIGHT = paint("3CD2FF", NEON)
local YELLOW_LIGHT = paint("FFE650", NEON)
local MINT_LIGHT = paint("3CF5D0", NEON)

local BOOTHS: { Booth } = {
	{
		Id = "INDEX",
		Station = "Board_EggIndex",
		PromptName = "Board_EggIndex_Prompt",
		Action = "Open Egg Index",
		Object = "EGG INDEX",
		Theme = {
			Primary = PURPLE,
			Trim = PURPLE,
			Gable = GOLD,
			Panel = PURPLE,
			Cabinet = paint("7A48D2"),
			Shelf = GOLD,
			Wall = paint("BBA2EA"),
			Neon = PURPLE_LIGHT,
			Gold = GOLD,
			White = paint("F8F8FC"),
			Dark = DARK,
		},
		PadCore = PURPLE,
		PadMark = paint("F8F8FC"),
	},
	{
		Id = "RESTOCK",
		Station = "RestockShopStation",
		PromptName = "RestockShopPrompt",
		Action = "Open Restock Shop",
		Object = "New stock every 5 minutes",
		Theme = {
			Primary = BLUE,
			Trim = BLUE,
			Gable = GOLD,
			Panel = BLUE,
			Cabinet = paint("1C6EC0"),
			Shelf = GOLD,
			Wall = paint("9CC8EE"),
			Neon = BLUE_LIGHT,
			Gold = GOLD,
			White = paint("F8FCFF"),
			Dark = DARK,
		},
		PadCore = paint("F8FCFF"),
		PadMark = paint("1E3C8C"),
	},
	{
		Id = "GEAR",
		Station = "Shop_Gear",
		PromptName = "Shop_Gear_Prompt",
		Action = "Open Gear Shop",
		Object = "TRAILS & GEAR SHOP",
		Theme = {
			Primary = YELLOW,
			Trim = GRAPHITE,
			Gable = YELLOW,
			Panel = paint("E8A81E"),
			Cabinet = paint("D8981C"),
			Shelf = YELLOW,
			Wall = paint("E6CE92"),
			Neon = YELLOW_LIGHT,
			Gold = paint("FFC02C"),
			White = paint("FAFAFA"),
			Dark = GRAPHITE,
			HasFreeWall = true,
		},
		PadCore = GRAPHITE,
		PadMark = paint("FFD83C", NEON),
	},
	{
		Id = "LEGS",
		Station = "Shop_Legs",
		PromptName = "Shop_Legs_Prompt",
		Action = "Open Legs Shop",
		Object = "LEGS SHOP",
		Theme = {
			Primary = MINT,
			Trim = MINT,
			Gable = paint("9CEBCF"),
			Panel = MINT,
			Cabinet = paint("1C8468"),
			Shelf = paint("9CEBCF"),
			Wall = paint("98D6C0"),
			Neon = MINT_LIGHT,
			Gold = GOLD,
			White = paint("F7FFFC"),
			Dark = DARK,
		},
		PadCore = MINT,
		PadMark = paint("F7FFFC"),
	},
}

local ShopBoothService = {
	Order = 14.3,
}

local function getBoothName(booth: Booth): string
	return "ShopBooth_" .. booth.Id
end

local function addInvisible(
	parent: Instance,
	name: string,
	frame: CFrame,
	center: Vector3,
	size: Vector3
): Part
	local part = VoxelKit.Block(parent, frame, center, size, { Color = Color3.new(1, 1, 1) }, name)
	part.Transparency = 1
	part.CastShadow = false
	return part
end

local function addFolder(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function addPrompt(root: BasePart, booth: Booth)
	local spot = Instance.new("Attachment")
	spot.Name = "PromptSpot"
	spot.Position = PROMPT_SPOT - Vector3.new(0, root.Size.Y / 2, 0)
	spot.Parent = root
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = booth.PromptName
	prompt.ActionText = booth.Action
	prompt.ObjectText = booth.Object
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
end

local function buildBooth(booth: Booth): Model
	local frame = LobbyLayoutConfig.GetCFrame(booth.Station)
	local model = Instance.new("Model")
	model.Name = getBoothName(booth)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("ShopId", booth.Id)
	model:SetAttribute("ThemeColor", booth.Theme.Primary.Color)

	local root =
		addInvisible(model, "BoothRoot", frame, Vector3.new(0, 0.1, 0), Vector3.new(14, 0.2, 9))
	root.PivotOffset = CFrame.new(0, -0.1, 0)
	model.PrimaryPart = root
	addPrompt(root, booth)

	local hull = addFolder(model, "CollisionHull")
	for _, box in BoothShell.Hull do
		local part = addInvisible(hull, "Hull", frame, box.Center, box.Size)
		part.CanCollide = true
		part.CanQuery = true
	end

	BoothShell.Build(VoxelKit.Group(model, "Shell", frame), frame, booth.Theme)
	VoxelKit.Block(
		model,
		frame,
		BoothShell.SignCenter,
		BoothShell.SignSize,
		booth.Theme.White,
		"SignMount"
	)
	addInvisible(model, "StatusMount", frame, BoothShell.StatusCenter, Vector3.new(9.4, 1.2, 0.1))
	BoothIcons.BuildRooftop(model, booth.Id, frame, booth.Theme)
	BoothIcons.BuildFloorPad(model, booth.Id, frame, booth.Theme, booth.PadCore, booth.PadMark)
	BoothProps[booth.Id](VoxelKit.Group(model, "Props", frame), frame, booth.Theme)

	local lamp = addInvisible(
		addFolder(model, "Lighting"),
		"Lamp",
		frame,
		LAMP_SPOT,
		Vector3.new(0.2, 0.2, 0.2)
	)
	local light = Instance.new("PointLight")
	light.Range = LAMP_RANGE
	light.Brightness = LAMP_BRIGHTNESS
	light.Color = LAMP_COLOR
	light.Shadows = false
	light.Parent = lamp

	model:AddTag(booth.Station)
	return model
end

-- The booth of a station in LobbyLayoutConfig, for whoever hangs something on it
function ShopBoothService.FindBooth(lobby: Instance, station: string): Instance?
	local shops = lobby:FindFirstChild(FOLDER_NAME)
	for _, booth in BOOTHS do
		if shops and booth.Station == station then
			return shops:FindFirstChild(getBoothName(booth))
		end
	end
	return nil
end

function ShopBoothService.Init()
	local world = Workspace:FindFirstChild("World")
	local lobby = if world then world:FindFirstChild("Lobby") else nil
	if not lobby then
		return
	end
	local shops = lobby:FindFirstChild(FOLDER_NAME) or addFolder(lobby, FOLDER_NAME)
	for _, booth in BOOTHS do
		-- The wooden stall of an older world, or a booth saved with the place by mistake
		for _, name in { booth.Station, getBoothName(booth) } do
			local old = shops:FindFirstChild(name)
			if old then
				old:Destroy()
			end
		end
		buildBooth(booth).Parent = shops
	end
end

return table.freeze(ShopBoothService)
