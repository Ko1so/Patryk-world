--!strict
-- M17-01: short messages in the middle of the screen, above every window. Pure helper (no Init/Start).
-- Outlined text on a dark see-through plate: the newest line pops in at the bottom, older ones fade out.
-- During a run the top centre belongs to the progress bar, so messages move to the top-left corner.
-- News about others never covers a window: the latest one waits until the last window closes.
-- In the lobby the messages can be kept below another card (KeepBelow).

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local WindowKit = require(script.Parent:WaitForChild("WindowKit") :: ModuleScript)

type Line = {
	Plate: Frame,
	Label: TextLabel,
	Scale: UIScale,
	Stroke: UIStroke,
	-- The text without its numbers: "Cabbage! +$35, 7 for Patrik" replaces the one that said 6
	Kind: string,
	Color: Color3?,
	IsNews: boolean,
	ShownAt: number,
	Until: number,
}

type WaitingNews = { Text: string, Color: Color3?, Until: number }

local MAX_LINES = 3
local MAX_RUN_LINES = 2
local SHOW_SECONDS = 3.4
-- Longer sentences stay a little longer
local LONG_TEXT = 40
local SECONDS_PER_EXTRA_LETTER = 0.045
local FADE_SECONDS = 0.25
-- News that has waited this long behind a window is too old to show
local NEWS_WAIT_SECONDS = 30
-- News that was on the screen this long has been read
local NEWS_READ_SECONDS = 2
local TEXT_SIZE = 24
local NEWS_TEXT_SIZE = 19
local RUN_TEXT_SIZE = 18
local LOBBY_WIDTH = 620
local LOBBY_WIDTH_SHARE = 0.62
-- Below the notice pills (LobbyDock)
local LOBBY_TOP = 92
-- Touch screens have the money row near the top (LobbyStats)
local LOBBY_TOP_TOUCH = 122
local LOW_TOP = 56
local LOW_WIDTH_SHARE = 0.38
local RUN_BAR_HALF_WIDTH = 210 -- the run progress bar plus a gap
local POP_INFO = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local FADE_INFO = TweenInfo.new(FADE_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local WHITE = Color3.new(1, 1, 1)
-- World signs behind the text must not mix with it
local PLATE_TRANSPARENCY = 0.3
local PLATE_PADDING_X = 16
local PLATE_PADDING_Y = 6

local screen: ScreenGui? = nil
local stack: Frame? = nil
local stackLayout: UIListLayout? = nil
local lines: { Line } = {}
local nextOrder = 0
local isWindowOpen = false
local waitingNews: WaitingNews? = nil
local keepBelowY = 0

local Toasts = {}

local function getAlignment(): Enum.TextXAlignment
	return if HudMode.Get() == "Run" then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
end

local function place()
	local gui, frame, layout = screen, stack, stackLayout
	if not gui or not frame or not layout then
		return
	end
	local size = gui.AbsoluteSize
	local width = size.X
	if HudMode.Get() == "Run" then
		frame.AnchorPoint = Vector2.zero
		frame.Position = UDim2.fromOffset(16, 14)
		frame.Size = UDim2.fromOffset(math.clamp(width / 2 - RUN_BAR_HALF_WIDTH, 170, 320), 130)
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	else
		local low = HudMode.IsLow(size)
		local top = if low then LOW_TOP elseif HudMode.IsTouch() then LOBBY_TOP_TOUCH else LOBBY_TOP
		local share = if low then LOW_WIDTH_SHARE else LOBBY_WIDTH_SHARE
		frame.AnchorPoint = Vector2.new(0.5, 0)
		frame.Position = UDim2.new(
			HudMode.GetLobbyCenter(size),
			0,
			0,
			math.max(top * HudMode.GetScale(size), keepBelowY)
		)
		frame.Size = UDim2.fromOffset(math.min(LOBBY_WIDTH, width * share), 150)
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	end
	for _, line in lines do
		line.Label.TextXAlignment = getAlignment()
	end
end

local function build(): Frame
	if stack then
		return stack
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuToasts"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 80
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen = gui
	local frame = Instance.new("Frame")
	frame.Name = "Lines"
	frame.BackgroundTransparency = 1
	frame.Parent = gui
	stack = frame
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = frame
	stackLayout = layout
	HudMode.ObserveScale(gui, place)
	HudMode.Observe(place)
	return frame
end

local function remove(line: Line)
	local index = table.find(lines, line)
	if not index then
		return
	end
	table.remove(lines, index)
	TweenService:Create(line.Plate, FADE_INFO, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(line.Label, FADE_INFO, { TextTransparency = 1 }):Play()
	local fade = TweenService:Create(line.Stroke, FADE_INFO, { Transparency = 1 })
	fade.Completed:Once(function()
		line.Plate:Destroy()
	end)
	fade:Play()
end

local function keepUntilDone(line: Line)
	task.delay(line.Until - os.clock(), function()
		if os.clock() >= line.Until - 0.02 then
			remove(line)
		else
			keepUntilDone(line)
		end
	end)
end

local function getTextSize(isNews: boolean): number
	if HudMode.Get() == "Run" then
		return RUN_TEXT_SIZE
	end
	local size = if isNews then NEWS_TEXT_SIZE else TEXT_SIZE
	local scale = if screen then HudMode.GetScale(screen.AbsoluteSize) else 1
	return math.round(size * math.min(scale, 1))
end

local function show(text: string, color: Color3?, isNews: boolean)
	local frame = build()
	local shownFor = SHOW_SECONDS + math.max(0, #text - LONG_TEXT) * SECONDS_PER_EXTRA_LETTER
	local kind = string.gsub(text, "%d+", "#")
	for _, line in lines do
		if line.Kind == kind then
			line.Label.Text = text
			line.ShownAt = os.clock()
			line.Until = os.clock() + shownFor
			line.Scale.Scale = 1.12
			TweenService:Create(line.Scale, POP_INFO, { Scale = 1 }):Play()
			return
		end
	end
	if isNews then
		for _, line in table.clone(lines) do
			if line.IsNews then
				remove(line)
			end
		end
	end
	local inRun = HudMode.Get() == "Run"
	while #lines >= (if inRun then MAX_RUN_LINES else MAX_LINES) do
		remove(lines[1])
	end
	nextOrder += 1
	local plate = Instance.new("Frame")
	plate.Name = "Toast"
	plate.LayoutOrder = nextOrder
	plate.AutomaticSize = Enum.AutomaticSize.XY
	plate.BackgroundColor3 = Theme.Palette.Ink
	plate.BackgroundTransparency = PLATE_TRANSPARENCY
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = plate
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, PLATE_PADDING_X)
	padding.PaddingRight = UDim.new(0, PLATE_PADDING_X)
	padding.PaddingTop = UDim.new(0, PLATE_PADDING_Y)
	padding.PaddingBottom = UDim.new(0, PLATE_PADDING_Y)
	padding.Parent = plate
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.AutomaticSize = Enum.AutomaticSize.XY
	label.BackgroundTransparency = 1
	label.Font = Theme.Fonts.Title
	label.Text = text
	-- Accents are often deep colours; a bit of white keeps them readable on any background
	label.TextColor3 = (color or WHITE):Lerp(WHITE, 0.25)
	label.TextSize = getTextSize(isNews)
	label.TextWrapped = true
	label.TextXAlignment = getAlignment()
	local stroke = Theme.AddTextOutline(label, if inRun then 2.4 else 3)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(math.max(120, frame.Size.X.Offset - PLATE_PADDING_X * 2), math.huge)
	limit.Parent = label
	label.Parent = plate
	local scale = Instance.new("UIScale")
	scale.Scale = 0.6
	scale.Parent = plate
	plate.Parent = frame
	TweenService:Create(scale, POP_INFO, { Scale = 1 }):Play()
	local line: Line = {
		Plate = plate,
		Label = label,
		Scale = scale,
		Stroke = stroke,
		Kind = kind,
		Color = color,
		IsNews = isNews,
		ShownAt = os.clock(),
		Until = os.clock() + shownFor,
	}
	table.insert(lines, line)
	keepUntilDone(line)
end

local function keepNews(text: string, color: Color3?)
	waitingNews = { Text = text, Color = color, Until = os.clock() + NEWS_WAIT_SECONDS }
end

local function onWindowsChanged(isOpen: boolean)
	isWindowOpen = isOpen
	if isOpen then
		for _, line in table.clone(lines) do
			if line.IsNews then
				if os.clock() - line.ShownAt < NEWS_READ_SECONDS then
					keepNews(line.Label.Text, line.Color)
				end
				remove(line)
			end
		end
		return
	end
	local news = waitingNews
	waitingNews = nil
	if news and os.clock() < news.Until and HudMode.Get() == "Lobby" then
		show(news.Text, news.Color, true)
	end
end

-- Something the player did or got
function Toasts.Show(text: string, color: Color3?)
	show(text, color, false)
end

-- What happens to others: smaller, only the latest one stays, and never on top of a window
function Toasts.News(text: string, color: Color3?)
	if isWindowOpen then
		keepNews(text, color)
	else
		show(text, color, true)
	end
end

-- Lobby messages start at this height or lower (pixels) until called with nil
function Toasts.KeepBelow(bottom: number?)
	keepBelowY = bottom or 0
	place()
end

function Toasts.Error(text: string)
	Toasts.Show(text, Theme.Tones.Red.Top)
	Theme.PlayClick(0.7)
end

WindowKit.ObserveAnyOpen(onWindowsChanged)

return table.freeze(Toasts)
