--!strict
-- M17-01: the lobby's menu buttons and the notice pills at the top. Pure helper (no Init/Start).
-- Each menu adds its own tile; this module owns where they go: one wide tile and two columns on the
-- left, one column on the right. Phones are too low for that, so there the tiles sit in two rows.

local Players = game:GetService("Players")

local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)

export type Tile = {
	Button: TextButton,
	-- nil hides the badge
	SetBadge: (text: string?, tone: Theme.ToneName?) -> (),
}

export type TileSpec = {
	Side: "Left" | "Right",
	Name: string,
	Label: string,
	Icon: string,
	Tone: Theme.ToneName,
	Order: number,
	-- Takes the width of two tiles
	Wide: boolean?,
	HideInTutorial: boolean?,
	OnActivated: () -> (),
}

type PlacedTile = { Button: TextButton, Order: number, Span: number, HideInTutorial: boolean }

local TILE_WIDTH = 78
local TILE_HEIGHT = 74
local TILE_GAP = 11
local COLUMNS = table.freeze({ Left = 2, Right = 1 })
local COLUMNS_SHORT = table.freeze({ Left = 4, Right = 2 })
local EDGE = 16
-- Clear of the player level card in the top-left corner. Touch screens have the money under it.
local MIN_TOP = 92
local MIN_TOP_TOUCH = 120
-- The grid sits a little above the middle so the money counters (or the thumbstick) fit below it
local CENTER_LIFT = 24
local BOTTOM_CORNER_HEIGHT = 110
local PILL_TOP = 10
local PILL_HEIGHT = 34

local LobbyDock = {}

local screenGui: ScreenGui? = nil
local grids: { [string]: Frame } = {}
local tiles: { [string]: { PlacedTile } } = { Left = {}, Right = {} }
local pillStack: Frame? = nil
local layOut: () -> () = function() end

-- Puts the tiles of one side in reading order and returns the size they take
local function placeTiles(side: string, columns: number): Vector2
	local column, row, widest = 0, 0, 0
	for _, tile in tiles[side] do
		local shown = not (tile.HideInTutorial and HudMode.IsInTutorial())
		tile.Button.Visible = shown
		if not shown then
			continue
		end
		local span = math.min(tile.Span, columns)
		if column + span > columns then
			column = 0
			row += 1
		end
		-- Anchored in the middle so the press bounce scales around the centre
		local width = span * (TILE_WIDTH + TILE_GAP) - TILE_GAP
		tile.Button.Size = UDim2.fromOffset(width, TILE_HEIGHT)
		tile.Button.Position = UDim2.fromOffset(
			column * (TILE_WIDTH + TILE_GAP) + width / 2,
			row * (TILE_HEIGHT + TILE_GAP) + TILE_HEIGHT / 2
		)
		column += span
		widest = math.max(widest, column)
	end
	return Vector2.new(
		math.max(1, widest * (TILE_WIDTH + TILE_GAP) - TILE_GAP),
		(row + 1) * (TILE_HEIGHT + TILE_GAP) - TILE_GAP
	)
end

local function makeGrid(parent: ScreenGui, name: string): (Frame, UIScale)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Parent = parent
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	return frame, scale
end

local function build(): ScreenGui
	if screenGui then
		return screenGui
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuLobbyDock"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 11
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	screenGui = gui

	local left, leftScale = makeGrid(gui, "LeftTiles")
	local right, rightScale = makeGrid(gui, "RightTiles")
	right.AnchorPoint = Vector2.new(1, 0)
	grids.Left = left
	grids.Right = right

	local pills, pillScale = makeGrid(gui, "NoticePills")
	pills.AnchorPoint = Vector2.new(0.5, 0)
	pills.Position = UDim2.new(0.5, 0, 0, PILL_TOP)
	pills.Size = UDim2.new(0.6, 0, 0, 3 * PILL_HEIGHT)
	UiKit.List(pills, 7, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Center)
	pillStack = pills

	local function isLobby(mode: HudMode.Mode): boolean
		return mode == "Lobby"
	end
	local leftSlide = HudMode.CreateSlide(left, UDim2.fromOffset(-460, 0), isLobby)
	local rightSlide = HudMode.CreateSlide(right, UDim2.fromOffset(260, 0), isLobby)
	HudMode.CreateSlide(pills, UDim2.fromOffset(0, -160), function(mode, inTutorial)
		return mode == "Lobby" and not inTutorial
	end)

	layOut = function()
		local screen = gui.AbsoluteSize
		local scale = HudMode.GetScale(screen)
		leftScale.Scale = scale
		rightScale.Scale = scale
		pillScale.Scale = scale
		-- The money counters and the level card scale with everything else
		local minTop = (if HudMode.IsTouch() then MIN_TOP_TOUCH else MIN_TOP) * scale
		local room = screen.Y - minTop - BOTTOM_CORNER_HEIGHT * scale
		local leftSize = placeTiles("Left", COLUMNS.Left)
		local rightSize = placeTiles("Right", COLUMNS.Right)
		if math.max(leftSize.Y, rightSize.Y) * scale > room then
			leftSize = placeTiles("Left", COLUMNS_SHORT.Left)
			rightSize = placeTiles("Right", COLUMNS_SHORT.Right)
		end
		left.Size = UDim2.fromOffset(leftSize.X, leftSize.Y)
		right.Size = UDim2.fromOffset(rightSize.X, rightSize.Y)
		local function topFor(height: number): number
			return math.max(minTop, (screen.Y - height * scale) / 2 - CENTER_LIFT * scale)
		end
		leftSlide.SetHome(UDim2.fromOffset(EDGE, topFor(leftSize.Y)))
		rightSlide.SetHome(UDim2.new(1, -EDGE, 0, topFor(rightSize.Y)))
	end
	HudMode.ObserveScale(gui, layOut)
	HudMode.Observe(layOut)
	return gui
end

function LobbyDock.AddTile(spec: TileSpec): Tile
	build()
	local button = UiKit.Button(grids[spec.Side], {
		Name = spec.Name,
		Text = if spec.Wide then string.upper(spec.Label) else spec.Label,
		Icon = spec.Icon,
		Tone = spec.Tone,
		Size = UDim2.fromOffset(TILE_WIDTH, TILE_HEIGHT),
		Anchor = Vector2.new(0.5, 0.5),
		Radius = 16,
		Max = if spec.Wide then 32 else 17,
		Stacked = not spec.Wide,
		IconSize = if spec.Wide then 64 else 54,
		OnActivated = spec.OnActivated,
	})
	button.Label.TextWrapped = false
	local badge = UiKit.Badge(button.Instance, UDim2.new(1, 7, 0, 5))
	-- Grows to the left, so a word like FREE never runs off the edge of the screen
	badge.Instance.AnchorPoint = Vector2.new(1, 0.5)

	local side = tiles[spec.Side]
	table.insert(side, {
		Button = button.Instance,
		Order = spec.Order,
		Span = if spec.Wide then 2 else 1,
		HideInTutorial = spec.HideInTutorial == true,
	})
	table.sort(side, function(a, b)
		return a.Order < b.Order
	end)
	layOut()
	return { Button = button.Instance, SetBadge = badge.Set }
end

-- One slim line of news at the top of the lobby. Hidden pills leave no gap.
function LobbyDock.AddPill(
	name: string,
	order: number,
	accent: Color3
): (Frame, TextLabel, UIStroke)
	build()
	local pill = UiKit.Pill(pillStack :: Frame, PILL_HEIGHT, accent)
	pill.Instance.Name = name
	pill.Instance.LayoutOrder = order
	pill.Instance.Visible = false
	return pill.Instance, pill.Label, pill.Stroke
end

return table.freeze(LobbyDock)
