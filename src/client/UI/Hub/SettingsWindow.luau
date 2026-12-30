--!strict
-- M17-02: the SETTINGS window. Every row comes from SettingsConfig, so a new setting needs no UI code.
-- The last tab lists the controls of the device the player is holding right now.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local SettingsConfig = require(ConfigFolder:WaitForChild("SettingsConfig") :: ModuleScript)

local UIFolder = script.Parent.Parent
local SettingsController = require(
	UIFolder.Parent:WaitForChild("Controllers"):WaitForChild("SettingsController") :: ModuleScript
)
local HubWindow = require(script.Parent:WaitForChild("HubWindow") :: ModuleScript)
local RunActions = require(UIFolder:WaitForChild("RunActions") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)
local Toasts = require(UIFolder:WaitForChild("Toasts") :: ModuleScript)
local UiKit = require(UIFolder:WaitForChild("UiKit") :: ModuleScript)

type Control = {
	Icon: string,
	Label: string,
	-- Empty: no key for it, so the keyboard shows the Touch text too
	Keys: { string },
	-- nil: a gamepad has no button for it, so it shows the Touch text
	Pad: Enum.KeyCode?,
	Touch: string,
}

local ROW_HEIGHT = 84
local CONTROL_WIDTH = 270
local CONTROL_ROW_HEIGHT = 62
local CONFIRM_SECONDS = 3

local CONTROLS: { Control } = {
	{
		Icon = "Sneaker",
		Label = "Move",
		Keys = { "W", "A", "S", "D" },
		Pad = Enum.KeyCode.Thumbstick1,
		Touch = "Left thumb",
	},
	{
		Icon = "Rocket",
		Label = "Jump and wall jump",
		Keys = { "SPACE" },
		Pad = Enum.KeyCode.ButtonA,
		Touch = "Jump button",
	},
	{
		Icon = "Dash",
		Label = "Dash",
		Keys = { "Q" },
		Pad = RunActions.PadButtons.Dash,
		Touch = "DASH button",
	},
	{
		Icon = "Slide",
		Label = "Slide",
		Keys = { "C", "CTRL" },
		Pad = RunActions.PadButtons.Slide,
		Touch = "SLIDE button",
	},
	{
		Icon = "Bat",
		Label = "Swing the bat",
		Keys = { "F" },
		Pad = RunActions.PadButtons.Bat,
		Touch = "BAT button",
	},
	{
		Icon = "Trap",
		Label = "Drop a trap",
		Keys = { "G" },
		Pad = RunActions.PadButtons.Trap,
		Touch = "TRAP button",
	},
	{
		Icon = "Egg",
		Label = "Steal an egg",
		Keys = {},
		Pad = Enum.KeyCode.ButtonY,
		Touch = "Press the card",
	},
	{
		Icon = "Hand",
		Label = "Use and train",
		Keys = { "E" },
		Pad = Enum.KeyCode.ButtonX,
		Touch = "Tap the bubble",
	},
	{
		Icon = "Music",
		Label = "Mute the music",
		Keys = { "M" },
		Touch = "Sound tab here",
	},
}

local SettingsWindow = {}

local function makeRow(parent: Instance, icon: string, height: number, order: number): Frame
	local card = UiKit.Card(parent, UDim2.new(1, 0, 0, height))
	card.Name = "Row"
	card.LayoutOrder = order
	local size = height - 24
	Theme.CreateIcon(
		card,
		icon,
		UDim2.fromOffset(size, size),
		UDim2.new(0, 12, 0.5, -2),
		Vector2.new(0, 0.5)
	)
	return card
end

local function buildSetting(parent: Instance, def: SettingsConfig.SettingDef, order: number)
	local card = makeRow(parent, def.Icon, ROW_HEIGHT, order)
	card.Name = def.Id
	local controlWidth = if def.Kind == "Toggle" then 92 else CONTROL_WIDTH
	local textLeft = 84
	local textWidth = UDim2.new(1, -textLeft - controlWidth - 26, 0, 28)
	UiKit.Text(card, {
		Text = def.Label,
		Size = textWidth,
		Position = UDim2.fromOffset(textLeft, 11),
		AlignX = Enum.TextXAlignment.Left,
		Max = 22,
	})
	UiKit.Text(card, {
		Text = def.Detail,
		Size = UDim2.new(1, -textLeft - controlWidth - 26, 0, 34),
		Position = UDim2.fromOffset(textLeft, 40),
		Color = Theme.Palette.TextSoft,
		Body = true,
		AlignX = Enum.TextXAlignment.Left,
		AlignY = Enum.TextYAlignment.Top,
		Max = 14,
	})
	local place = UDim2.new(1, -14, 0.5, -2)
	local anchor = Vector2.new(1, 0.5)
	local initial = SettingsController.Get(def.Id)
	local function set(value: SettingsConfig.SettingValue)
		SettingsController.Set(def.Id, value)
	end
	local control: { Set: (any) -> () }
	if def.Kind == "Toggle" then
		control = UiKit.Toggle(card, place, anchor, initial, set)
	elseif def.Kind == "Slider" then
		control = UiKit.Slider(
			card,
			UDim2.fromOffset(controlWidth, 52),
			place,
			anchor,
			"Lime",
			initial,
			function(value)
				return if value <= 0 then "OFF" else string.format("%d%%", math.round(value * 100))
			end,
			function(value)
				set(value)
			end
		)
	else
		control = UiKit.Segmented(
			card,
			UDim2.fromOffset(controlWidth, 52),
			place,
			anchor,
			def.Options or {},
			initial,
			set
		)
	end
	SettingsController.Observe(def.Id, control.Set)
end

local function buildReset(parent: Instance, order: number)
	local confirmUntil = 0
	local button: UiKit.Button
	button = UiKit.Button(parent, {
		Text = "RESET ALL SETTINGS",
		Tone = "Grey",
		Size = UDim2.fromOffset(270, 52),
		Order = order,
		Max = 18,
		OnActivated = function()
			if os.clock() < confirmUntil then
				confirmUntil = 0
				SettingsController.Reset()
				Toasts.Show("Settings are back to normal", Theme.Tones.Lime.Top)
			else
				confirmUntil = os.clock() + CONFIRM_SECONDS
				task.delay(CONFIRM_SECONDS + 0.05, function()
					if os.clock() >= confirmUntil then
						button.SetText("RESET ALL SETTINGS")
						button.SetTone("Grey")
					end
				end)
			end
			local isAsking = confirmUntil > 0
			button.SetText(if isAsking then "SURE? TAP AGAIN" else "RESET ALL SETTINGS")
			button.SetTone(if isAsking then "Red" else "Grey")
		end,
	})
end

local function makeSettingsPage(tab: string): HubWindow.Builder
	return function(context)
		local order = 0
		for _, def in SettingsConfig.List do
			if def.Tab == tab then
				order += 1
				buildSetting(context.Scroll, def, order)
			end
		end
		buildReset(context.Scroll, order + 1)
		return { Update = function() end }
	end
end

local function addKeyCap(parent: Instance, text: string, order: number): TextLabel
	local cap = Instance.new("TextLabel")
	cap.Name = "Key"
	cap.LayoutOrder = order
	cap.AutomaticSize = Enum.AutomaticSize.X
	cap.Size = UDim2.fromOffset(40, 38)
	cap.Font = Theme.Fonts.Title
	cap.Text = text
	cap.TextColor3 = Theme.Palette.Ink
	cap.TextSize = 17
	cap.ZIndex = 6
	cap.BackgroundColor3 = Color3.new(1, 1, 1)
	cap.BorderSizePixel = 0
	Theme.AddCorner(cap, 9)
	Theme.AddBorderStroke(cap, nil, 2.8)
	Theme.AddBevel(cap, Theme.Tones.Grey.Top, 5, 1)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 11)
	padding.PaddingRight = UDim.new(0, 11)
	padding.PaddingBottom = UDim.new(0, 4)
	padding.Parent = cap
	cap.Parent = parent
	return cap
end

local function buildControls(context: HubWindow.PageContext): HubWindow.Page
	local keyRows: { Frame } = {}
	local keyCaps: { TextLabel } = {}
	local touchLabels: { TextLabel } = {}
	for index, control in CONTROLS do
		local card = makeRow(context.Scroll, control.Icon, CONTROL_ROW_HEIGHT, index)
		UiKit.Text(card, {
			Text = control.Label,
			Size = UDim2.new(1, -300, 1, -10),
			Position = UDim2.fromOffset(66, 3),
			AlignX = Enum.TextXAlignment.Left,
			Max = 20,
		})
		local keys = Instance.new("Frame")
		keys.Name = "Keys"
		keys.AnchorPoint = Vector2.new(1, 0.5)
		keys.Position = UDim2.new(1, -14, 0.5, -2)
		keys.Size = UDim2.fromOffset(220, 40)
		keys.BackgroundTransparency = 1
		keys.ZIndex = 5
		keys.Parent = card
		local layout =
			UiKit.List(keys, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right)
		layout.VerticalAlignment = Enum.VerticalAlignment.Center
		for keyIndex, key in control.Keys do
			table.insert(keyCaps, addKeyCap(keys, key, keyIndex))
		end
		if control.Pad then
			UiKit.PadKey(keys, control.Pad, 42)
		end
		table.insert(keyRows, keys)
		table.insert(
			touchLabels,
			UiKit.Text(card, {
				Text = control.Touch,
				Size = UDim2.new(0, 210, 1, -10),
				Position = UDim2.new(1, -14, 0, 3),
				Anchor = Vector2.new(1, 0),
				Color = Theme.Palette.TextGold,
				AlignX = Enum.TextXAlignment.Right,
				Max = 18,
			})
		)
	end
	local function showDevice()
		local input = UserInputService.PreferredInput
		local isPad = input == Enum.PreferredInput.Gamepad
		for index, keys in keyRows do
			local control = CONTROLS[index]
			local hasButton = if isPad then control.Pad ~= nil else #control.Keys > 0
			local showText = input == Enum.PreferredInput.Touch or not hasButton
			keys.Visible = not showText
			touchLabels[index].Visible = showText
		end
		for _, cap in keyCaps do
			cap.Visible = not isPad
		end
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(showDevice)
	return { Update = showDevice }
end

function SettingsWindow.Create(): HubWindow.HubWindow
	local title = "SETTINGS"
	return HubWindow.Create({
		Name = "PupuSettingsGui",
		Title = title,
		Icon = "Gear",
		Tone = "Blue",
		Size = Vector2.new(780, 520),
		Tabs = {
			{ Id = "Sound", Label = "Sound", Icon = "Speaker", Tone = "Blue", Title = title },
			{ Id = "Screen", Label = "Screen", Icon = "Screen", Tone = "Purple", Title = title },
			{ Id = "Game", Label = "Game", Icon = "Flag", Tone = "Orange", Title = title },
			{ Id = "Controls", Label = "Controls", Icon = "Gamepad", Tone = "Cyan" },
		},
	}, {
		Sound = makeSettingsPage("Sound"),
		Screen = makeSettingsPage("Screen"),
		Game = makeSettingsPage("Game"),
		Controls = buildControls,
	})
end

return table.freeze(SettingsWindow)
