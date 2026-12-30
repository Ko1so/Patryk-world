--!strict
-- M17-01: the player's money and jump power in the bottom-left corner of the lobby. On a touch screen
-- the thumbstick is there, so the numbers make one row under the level card instead.
-- Pure helper (no Init/Start). Big slanted numbers straight on the world, no panel behind them.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)

export type Stats = {
	SetCash: (cash: number, text: string) -> (),
	SetIncome: (text: string) -> (),
	SetPower: (power: number, text: string) -> (),
	-- A small sticker above the numbers; nil text hides it
	SetSticker: (id: string, text: string?, tone: Theme.ToneName) -> (),
	Destroy: () -> (),
}

type Counter = {
	Set: (value: number, text: string) -> (),
	SetSize: (row: number, icon: number, text: number) -> (),
	Row: Frame,
}

local ROW_HEIGHT = 46
local ICON_SIZE = 54
local TOUCH_ROW_HEIGHT = 36
local TOUCH_ICON_SIZE = 42
-- Right below the level card (PlayerLevelHudUI)
local TOUCH_TOP = 76
-- Only a gain this big is worth a bounce: pets add a little all the time
local BOUNCE_SHARE = 0.04
local BOUNCE_INFO = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local LobbyStats = {}

local function makeRow(parent: Instance, order: number): Frame
	local row = Instance.new("Frame")
	row.LayoutOrder = order
	row.AutomaticSize = Enum.AutomaticSize.X
	row.Size = UDim2.fromOffset(0, ROW_HEIGHT)
	row.BackgroundTransparency = 1
	row.Parent = parent
	local layout = UiKit.List(row, 6, Enum.FillDirection.Horizontal)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	return row
end

local function makeNumber(parent: Instance, size: number, color: Color3, order: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = "Value"
	label.LayoutOrder = order
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, ROW_HEIGHT)
	label.BackgroundTransparency = 1
	label.FontFace = Theme.Fonts.Number
	label.Text = ""
	label.TextColor3 = color
	label.TextSize = size
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	Theme.AddTextOutline(label, math.clamp(size * 0.12, 2, 4.5))
	return label
end

local function makeCounter(
	parent: Instance,
	name: string,
	icon: string,
	color: Color3,
	size: number,
	order: number
): Counter
	local row = makeRow(parent, order)
	row.Name = name
	local image = Theme.CreateIcon(row, icon, UDim2.fromOffset(ICON_SIZE, ICON_SIZE))
	image.LayoutOrder = 1
	local iconScale = Instance.new("UIScale")
	iconScale.Parent = image
	local label = makeNumber(row, size, color, 2)
	local last: number? = nil
	return {
		Row = row,
		SetSize = function(rowHeight: number, iconSize: number, textSize: number)
			row.Size = UDim2.fromOffset(0, rowHeight)
			image.Size = UDim2.fromOffset(iconSize, iconSize)
			label.TextSize = textSize
		end,
		Set = function(value: number, text: string)
			label.Text = text
			if last and value > last * (1 + BOUNCE_SHARE) then
				iconScale.Scale = 1.35
				TweenService:Create(iconScale, BOUNCE_INFO, { Scale = 1 }):Play()
			end
			last = value
		end,
	}
end

function LobbyStats.new(): Stats
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuLobbyStats"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 10
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local stack = Instance.new("Frame")
	stack.Name = "Stats"
	stack.BackgroundTransparency = 1
	stack.Parent = gui
	local layout = UiKit.List(stack, 2)
	local scale = Instance.new("UIScale")
	scale.Parent = stack

	local stickers = makeRow(stack, 1)
	stickers.Name = "Stickers"
	local stickerPadding = Instance.new("UIPadding")
	stickerPadding.PaddingLeft = UDim.new(0, 8)
	stickerPadding.Parent = stickers
	local badges: { [string]: UiKit.Badge } = {}

	local power = makeCounter(stack, "Power", "Sneaker", Color3.new(1, 1, 1), 28, 2)
	local cash = makeCounter(stack, "Cash", "Cash", Theme.Palette.CashNeonGreen, 38, 3)
	local income = makeNumber(cash.Row, 18, Theme.Palette.TextSoft, 3)
	income.Name = "Income"

	local slide = HudMode.CreateSlide(stack, UDim2.fromOffset(-420, 0), function(mode)
		return mode == "Lobby"
	end)
	HudMode.ObserveScale(gui, function(newScale)
		local touch = HudMode.IsTouch()
		scale.Scale = newScale
		stack.AnchorPoint = Vector2.new(0, if touch then 0 else 1)
		stack.Size = if touch
			then UDim2.fromOffset(560, TOUCH_ROW_HEIGHT)
			else UDim2.fromOffset(340, 140)
		layout.FillDirection = if touch
			then Enum.FillDirection.Horizontal
			else Enum.FillDirection.Vertical
		layout.VerticalAlignment = if touch
			then Enum.VerticalAlignment.Center
			else Enum.VerticalAlignment.Bottom
		layout.Padding = UDim.new(0, if touch then 14 else 2)
		-- In one row the money comes first, in a stack it is the bottom line
		cash.Row.LayoutOrder = if touch then 1 else 3
		stickers.LayoutOrder = if touch then 3 else 1
		stickers.Size = UDim2.fromOffset(0, if touch then TOUCH_ROW_HEIGHT else 30)
		if touch then
			power.SetSize(TOUCH_ROW_HEIGHT, TOUCH_ICON_SIZE, 22)
			cash.SetSize(TOUCH_ROW_HEIGHT, TOUCH_ICON_SIZE, 29)
			slide.SetHome(UDim2.fromOffset(12, 8 + (TOUCH_TOP - 8) * newScale))
		else
			power.SetSize(ROW_HEIGHT, ICON_SIZE, 28)
			cash.SetSize(ROW_HEIGHT, ICON_SIZE, 38)
			slide.SetHome(UDim2.new(0, 12, 1, -8))
		end
	end)

	return {
		SetCash = cash.Set,
		SetIncome = function(text: string)
			income.Text = text
		end,
		SetPower = power.Set,
		SetSticker = function(id: string, text: string?, tone: Theme.ToneName)
			local badge = badges[id]
			if not badge then
				if not text then
					return
				end
				badge = UiKit.Badge(stickers)
				badges[id] = badge
			end
			badge.Set(text, tone)
		end,
		Destroy = function()
			slide.Destroy()
			gui:Destroy()
		end,
	}
end

return table.freeze(LobbyStats)
