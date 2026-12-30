--!strict
-- M19-04: one big word above every lobby station (Order = 14.6, after the stations are standing).
-- Words, colours, sizes and places come from LobbyLayoutConfig.Signs.
--
-- Every sign part has the tag "StationSign" and the attribute "Station". Its guis hold a "Word" and a
-- hidden "Status" pill; StationStatusController fills the pill for each player on the client. A list
-- layout stacks the two, so the word makes room by itself when the pill appears.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LobbyLayoutConfig = require(
	ReplicatedStorage:WaitForChild("Shared")
		:WaitForChild("Config")
		:WaitForChild("LobbyLayoutConfig") :: ModuleScript
)

local FOLDER_NAME = "StationSigns"
local SIGN_TAG = "StationSign"
local FONT = Enum.Font.GothamBlack
local WHITE = Color3.fromRGB(255, 255, 255)
local INK = Color3.fromRGB(20, 18, 28)
local TIMBER = Color3.fromRGB(96, 60, 34)
-- Share of the letter height, so the outline looks the same from every distance
local OUTLINE = 0.1
local STATUS_OUTLINE = 0.07

-- Studs
local BOARD_HEIGHT = 4.1
local BOARD_FRAME = 0.2
local BOARD_POST = Vector3.new(0.5, 3, 0.5)
local BOARD_PIXELS_PER_STUD = 50
local WORD_HEIGHT = 2.4
local STATUS_HEIGHT = 1.75
local LINE_GAP = 0.14
-- Short words still need room for the status line below them
local MIN_WORD_WIDTH = 15
-- Towards the camera, so the top of the machine never covers its own sign
local WORD_FORWARD = 4

local LobbySignService = {
	Order = 14.6,
}

local function addPart(parent: Instance, name: string, size: Vector3, cframe: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function addText(parent: Instance, name: string, text: string, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.Parent = parent
	local outline = Instance.new("UIStroke")
	outline.Color = INK
	outline.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
	outline.Thickness = OUTLINE
	outline.Parent = label
	return label
end

-- `height` is the height of the gui in studs
local function addLines(
	gui: LayerCollector,
	sign: LobbyLayoutConfig.Sign,
	height: number
): TextLabel
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(LINE_GAP / height, 0)
	layout.Parent = gui

	local word = addText(gui, "Word", sign.Text, if sign.Kind == "Plank" then WHITE else sign.Color)
	word.LayoutOrder = 1

	local status = Instance.new("Frame")
	status.Name = "Status"
	status.LayoutOrder = 2
	status.Size = UDim2.fromScale(1, STATUS_HEIGHT / height)
	status.BackgroundColor3 = INK
	status.BorderSizePixel = 0
	status.Visible = false
	status.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = status
	local border = Instance.new("UIStroke")
	border.Color = WHITE
	border.Transparency = 0.45
	border.Thickness = 2
	border.Parent = status
	-- The client sets the ratio from the length of the text; the pill never gets wider than the sign
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.DominantAxis = Enum.DominantAxis.Height
	ratio.Parent = status
	local text = addText(status, "Text", "", WHITE)
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.Position = UDim2.fromScale(0.5, 0.5)
	text.Size = UDim2.fromScale(0.94, 0.92)
	local textStroke = text:FindFirstChildOfClass("UIStroke")
	if textStroke then
		textStroke.Thickness = STATUS_OUTLINE
	end
	return word
end

local function buildPlank(parent: Instance, station: string, sign: LobbyLayoutConfig.Sign): BasePart
	local center = LobbyLayoutConfig.GetCFrame(station) * CFrame.new(0, sign.Height, -sign.Forward)
	local size = Vector3.new(sign.Width, BOARD_HEIGHT, 0.5)
	local back = addPart(parent, station .. "Frame", size, center)
	back.Color = TIMBER
	back.Material = Enum.Material.Wood
	for _, side in { -1, 1 } do
		local post = addPart(
			parent,
			station .. "Post",
			BOARD_POST,
			center * CFrame.new(side * sign.Width * 0.32, -BOARD_HEIGHT / 2, 0.5)
		)
		post.Color = TIMBER
		post.Material = Enum.Material.Wood
	end

	local faceSize = size - Vector3.new(BOARD_FRAME * 2, BOARD_FRAME * 2, -0.1)
	local face = addPart(parent, station, faceSize, center)
	face.Color = sign.Color
	for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = side.Name
		gui.Face = side
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = BOARD_PIXELS_PER_STUD
		gui.LightInfluence = 0
		gui.Parent = face
		local word = addLines(gui, sign, faceSize.Y)
		word.Size = UDim2.fromScale(0.95, 0)
		local fill = Instance.new("UIFlexItem")
		fill.FlexMode = Enum.UIFlexMode.Fill
		fill.Parent = word
		-- Four boards in a row: short words must not get bigger letters than long ones
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = WORD_HEIGHT * BOARD_PIXELS_PER_STUD
		limit.Parent = word
	end
	return face
end

local function buildWord(parent: Instance, station: string, sign: LobbyLayoutConfig.Sign): BasePart
	local width = math.max(sign.Width, MIN_WORD_WIDTH)
	local height = WORD_HEIGHT + LINE_GAP + STATUS_HEIGHT
	-- The word alone sits at the configured height; with a status it moves up, never into the machine
	local lift = (height - WORD_HEIGHT) / 2
	local anchor = addPart(
		parent,
		station,
		Vector3.new(0.2, 0.2, 0.2),
		LobbyLayoutConfig.GetCFrame(station) * CFrame.new(0, sign.Height + lift, -sign.Forward)
	)
	anchor.Transparency = 1
	local gui = Instance.new("BillboardGui")
	gui.Name = "Billboard"
	gui.Size = UDim2.fromScale(width, height)
	gui.StudsOffset = Vector3.new(0, 0, WORD_FORWARD)
	gui.LightInfluence = 0
	gui.MaxDistance = sign.MaxDistance or math.huge
	gui.Parent = anchor
	local word = addLines(gui, sign, height)
	word.Size = UDim2.fromScale(sign.Width / width, WORD_HEIGHT / height)
	local layout = gui:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	return anchor
end

function LobbySignService.Init()
	local world = Workspace:FindFirstChild("World")
	local lobby = if world then world:FindFirstChild("Lobby") else nil
	if not lobby or lobby:FindFirstChild(FOLDER_NAME) then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for station, sign in LobbyLayoutConfig.Signs do
		local build = if sign.Kind == "Plank" then buildPlank else buildWord
		local part = build(folder, station, sign)
		part:SetAttribute("Station", station)
		CollectionService:AddTag(part, SIGN_TAG)
	end
	folder.Parent = lobby
end

return table.freeze(LobbySignService)
