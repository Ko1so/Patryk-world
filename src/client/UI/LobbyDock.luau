--!strict
-- M16-04: the lobby's menu tiles (left grid, right column) and the notice pills at the top.
-- Pure helper (no Init/Start): each menu adds its own tile, this module owns where they go.
-- Layout follows the Figma frames "Lobby / Desktop" and "Lobby / Phone".

local Players = game:GetService("Players")

local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

export type Tile = {
	Button: TextButton,
	-- nil hides the badge
	SetBadge: (text: string?, color: Color3?) -> (),
	SetDimmed: (dimmed: boolean) -> (),
}

export type TileSpec = {
	Side: "Left" | "Right",
	Name: string,
	Label: string,
	Icon: string,
	TopColor: Color3,
	BottomColor: Color3,
	Order: number,
	HideInTutorial: boolean?,
	OnActivated: () -> (),
}

local TILE_SIZE = 66
local TILE_GAP = 10
local LEFT_TILES = 6
local LEFT_COLUMNS = 2
-- Phones are too low for three rows above the money counters
local LEFT_COLUMNS_SHORT = 3
local EDGE = 16
-- Clear of the player level card in the top-left corner
local MIN_TOP = 104
-- The grid sits a little above the middle so the money counters fit below it
local CENTER_LIFT = 40
local MONEY_CORNER_HEIGHT = 100
local PILL_TOP = 12
local PILL_HEIGHT = 32

local LobbyDock = {}

local leftGrid: Frame? = nil
local rightGrid: Frame? = nil
local pillStack: Frame? = nil

local function tilesLength(count: number): number
	return count * (TILE_SIZE + TILE_GAP) - TILE_GAP
end

local function makeGrid(parent: ScreenGui, name: string): (Frame, UIGridLayout, UIScale)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Parent = parent
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(TILE_SIZE, TILE_SIZE)
	layout.CellPadding = UDim2.fromOffset(TILE_GAP, TILE_GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	return frame, layout, scale
end

local function build()
	if leftGrid then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuLobbyDock"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	-- Under the shop window and its dimming (12)
	gui.DisplayOrder = 11
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local left, leftLayout, leftScale = makeGrid(gui, "LeftTiles")
	local right, rightLayout, rightScale = makeGrid(gui, "RightTiles")
	rightLayout.FillDirectionMaxCells = 1
	right.AnchorPoint = Vector2.new(1, 0)
	leftGrid = left
	rightGrid = right

	local pills = Instance.new("Frame")
	pills.Name = "NoticePills"
	pills.AnchorPoint = Vector2.new(0.5, 0)
	pills.Position = UDim2.new(0.5, 0, 0, PILL_TOP)
	pills.Size = UDim2.new(0.6, 0, 0, 3 * PILL_HEIGHT)
	pills.BackgroundTransparency = 1
	pills.Parent = gui
	local pillLayout = Instance.new("UIListLayout")
	pillLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	pillLayout.Padding = UDim.new(0, 6)
	pillLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pillLayout.Parent = pills
	local pillScale = Instance.new("UIScale")
	pillScale.Parent = pills
	pillStack = pills

	local function isLobby(mode: HudMode.Mode): boolean
		return mode == "Lobby"
	end
	local leftSlide = HudMode.CreateSlide(left, UDim2.fromOffset(-220, 0), isLobby)
	local rightSlide = HudMode.CreateSlide(right, UDim2.fromOffset(140, 0), isLobby)
	HudMode.CreateSlide(pills, UDim2.fromOffset(0, -140), function(mode, inTutorial)
		return mode == "Lobby" and not inTutorial
	end)

	local function fit()
		local screen = gui.AbsoluteSize
		local scale = HudMode.GetScale(screen)
		leftScale.Scale = scale
		rightScale.Scale = scale
		pillScale.Scale = scale
		local columns = LEFT_COLUMNS
		local height = tilesLength(LEFT_TILES / columns) * scale
		if MIN_TOP + height > screen.Y - MONEY_CORNER_HEIGHT then
			columns = LEFT_COLUMNS_SHORT
			height = tilesLength(LEFT_TILES / columns) * scale
		end
		leftLayout.FillDirectionMaxCells = columns
		left.Size = UDim2.fromOffset(tilesLength(columns), height / scale)
		right.Size = UDim2.fromOffset(TILE_SIZE, height / scale)
		local top = math.max(MIN_TOP, (screen.Y - height) / 2 - CENTER_LIFT)
		leftSlide.SetHome(UDim2.fromOffset(EDGE, top))
		rightSlide.SetHome(UDim2.new(1, -EDGE, 0, top))
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
end

function LobbyDock.AddTile(spec: TileSpec): Tile
	build()
	local button = Instance.new("TextButton")
	button.Name = spec.Name
	button.LayoutOrder = spec.Order
	button.Text = ""
	button.Parent = if spec.Side == "Left" then leftGrid else rightGrid
	Theme.StyleStudButton(button, spec.TopColor, spec.BottomColor, nil, 16, 0.8)

	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 5)
	icon.Size = UDim2.fromOffset(40, 40)
	icon.BackgroundTransparency = 1
	icon.Image = spec.Icon
	icon.ScaleType = Enum.ScaleType.Fit
	icon.ZIndex = 4
	icon.Parent = button

	local label = Instance.new("TextLabel")
	label.Name = "Title"
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 1, -4)
	label.Size = UDim2.new(1, -4, 0, 17)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = spec.Label
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = 15
	label.ZIndex = 5
	label.Parent = button
	Theme.AddTextOutline(label, 2.6)

	local badge = Instance.new("TextLabel")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.new(1, -7, 0, 6)
	badge.Size = UDim2.fromOffset(20, 20)
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.BackgroundColor3 = Theme.Palette.RedTop
	badge.BorderSizePixel = 0
	badge.Font = Enum.Font.FredokaOne
	badge.Text = ""
	badge.TextColor3 = Color3.new(1, 1, 1)
	badge.TextSize = 13
	badge.Visible = false
	badge.ZIndex = 8
	badge.Parent = button
	local badgePadding = Instance.new("UIPadding")
	badgePadding.PaddingLeft = UDim.new(0, 5)
	badgePadding.PaddingRight = UDim.new(0, 5)
	badgePadding.Parent = badge
	Theme.AddCorner(badge, 10)
	Theme.AddBorderStroke(badge, nil, 2.4)
	Theme.AddTextOutline(badge, 1.8)

	button.Activated:Connect(function()
		spec.OnActivated()
	end)
	if spec.HideInTutorial then
		local stop = HudMode.Observe(function(_, inTutorial)
			button.Visible = not inTutorial
		end)
		button.Destroying:Once(stop)
	end

	return {
		Button = button,
		SetBadge = function(text: string?, color: Color3?)
			badge.Visible = text ~= nil
			if text then
				badge.Text = text
				badge.BackgroundColor3 = color or Theme.Palette.RedTop
			end
		end,
		SetDimmed = function(dimmed: boolean)
			icon.ImageTransparency = if dimmed then 0.55 else 0
		end,
	}
end

-- One slim line of news at the top of the lobby. Hidden pills leave no gap.
function LobbyDock.AddPill(
	name: string,
	order: number,
	accent: Color3
): (Frame, TextLabel, UIStroke)
	build()
	local pill = Instance.new("Frame")
	pill.Name = name
	pill.LayoutOrder = order
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.Size = UDim2.fromOffset(0, PILL_HEIGHT)
	pill.BackgroundColor3 = Theme.Palette.ModalBg
	pill.BackgroundTransparency = 0.2
	pill.BorderSizePixel = 0
	pill.Visible = false
	pill.Parent = pillStack
	Theme.AddCorner(pill, PILL_HEIGHT / 2)
	local stroke = Theme.AddBorderStroke(pill, accent, 2.4)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 16)
	padding.PaddingRight = UDim.new(0, 16)
	padding.Parent = pill

	local label = Instance.new("TextLabel")
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = ""
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = 17
	label.Parent = pill
	Theme.AddTextOutline(label, 2.2)
	return pill, label, stroke
end

return table.freeze(LobbyDock)
