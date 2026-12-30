--!strict
-- M17-01: every window in the game. Pure helper (no Init/Start).
-- One window is open at a time. It dims and blurs the world, hides Roblox's player list, closes from
-- its X, from outside, with the gamepad's B button and when a run starts. On small screens the window
-- shrinks a little and then lets its content scroll, so buttons stay thumb-sized.

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local SettingsController = require(
	script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("SettingsController") :: ModuleScript
)
local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)

export type TabSpec = {
	Id: string,
	Label: string,
	Icon: string,
	Tone: Theme.ToneName,
	-- Heading while this tab is open; omitted = the label
	Title: string?,
}

export type WindowSpec = {
	Name: string,
	Title: string,
	Icon: string,
	Tone: Theme.ToneName,
	-- Design size in pixels
	Size: Vector2,
	DisplayOrder: number?,
	Tabs: { TabSpec }?,
	ShowCash: boolean?,
}

export type Window = {
	Gui: ScreenGui,
	Frame: Frame,
	-- Everything below the header and beside the tabs
	Content: Frame,
	TitleLabel: TextLabel,
	SetOpen: (open: boolean) -> (),
	IsOpen: () -> boolean,
	Toggle: () -> (),
	OnOpenChanged: (callback: (open: boolean) -> ()) -> (),
	-- Runs whenever the window's size changes, with the content size in design pixels
	OnFit: (callback: (contentSize: Vector2) -> ()) -> (),
	SelectTab: (id: string) -> (),
	GetTab: () -> string,
	OnTabChanged: (callback: (id: string) -> ()) -> (),
	SetTabBadge: (id: string, text: string?, tone: Theme.ToneName?) -> (),
}

local HEADER_HEIGHT = 64
local RAIL_WIDTH = 92
-- Tabs shrink a little before the list of tabs has to scroll
local TAB_HEIGHT = 76
local MIN_TAB_HEIGHT = 62
local TAB_GAP = 8
local RAIL_PADDING = 28
local EDGE = 12
local FILL_X = 0.95
local FILL_Y = 0.93
local MIN_SCALE = 0.85
local MAX_SCALE = 1.25
-- The header's icon stands out over the window's top edge
local ICON_OVERHANG = 14
local BLUR_SIZE = 14
local OPEN_INFO = TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local CLOSE_INFO = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local FADE_INFO = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SCRIM_TRANSPARENCY = 0.45

local localPlayer = Players.LocalPlayer
local openWindow: Window? = nil
local cashLabels: { TextLabel } = {}
local cashText = "$0"
local blur: BlurEffect? = nil
-- Every open window, also the ones that are not made here (the prize wheel)
local playerListHiders: { [ScreenGui]: boolean } = {}
local isAnyOpen = false
local anyOpenCallbacks: { (isOpen: boolean) -> () } = {}

local WindowKit = {}

local function setBlur(on: boolean)
	local effect = blur
	if not effect then
		if not on then
			return
		end
		local created = Instance.new("BlurEffect")
		created.Name = "WindowBlur"
		created.Size = 0
		created.Parent = Lighting
		blur = created
		effect = created
	end
	TweenService:Create(effect :: BlurEffect, FADE_INFO, {
		Size = if on then BLUR_SIZE else 0,
	}):Play()
end

local function refreshAnyOpen()
	local open = next(playerListHiders) ~= nil
	if open == isAnyOpen then
		return
	end
	isAnyOpen = open
	for _, callback in anyOpenCallbacks do
		callback(open)
	end
end

-- Runs now, when the first window opens and when the last one closes. One window replacing another
-- does not count as closing.
function WindowKit.ObserveAnyOpen(callback: (isOpen: boolean) -> ())
	table.insert(anyOpenCallbacks, callback)
	callback(isAnyOpen)
end

-- Roblox draws its player list above every ScreenGui, where it would cover the right side of a wide
-- window (and its close button). Windows hide the list for as long as they are open.
function WindowKit.SetPlayerListHidden(gui: ScreenGui, hidden: boolean)
	playerListHiders[gui] = if hidden then true else nil
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, next(playerListHiders) == nil)
	-- Deferred: the next window opens right after the last one closed
	task.defer(refreshAnyOpen)
end

-- The money shown in the header of every shop window
function WindowKit.SetCash(text: string)
	cashText = text
	for _, label in cashLabels do
		label.Text = text
	end
end

function WindowKit.CloseAll()
	if openWindow then
		openWindow.SetOpen(false)
	end
end

local function buildCashChip(header: Frame): Frame
	local chip = UiKit.Well(
		header,
		UDim2.fromOffset(152, 40),
		UDim2.new(1, -70, 0.5, -2),
		Vector2.new(1, 0.5),
		12
	)
	chip.Name = "CashChip"
	Theme.CreateIcon(
		chip,
		"Cash",
		UDim2.fromOffset(48, 48),
		UDim2.new(0, -14, 0.5, -1),
		Vector2.new(0, 0.5),
		8
	)
	local label = UiKit.Text(chip, {
		Text = cashText,
		Size = UDim2.new(1, -44, 1, -6),
		Position = UDim2.fromOffset(36, 2),
		Color = Theme.Palette.CashNeonGreen,
		Max = 21,
	})
	table.insert(cashLabels, label)
	return chip
end

type TabEntry = {
	Button: UiKit.Button,
	Icon: ImageLabel,
	Badge: UiKit.Badge,
	Spec: TabSpec,
}

function WindowKit.Create(spec: WindowSpec): Window
	local tone = Theme.Tones[spec.Tone]
	local gui = Instance.new("ScreenGui")
	gui.Name = spec.Name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = spec.DisplayOrder or 30
	gui.Enabled = false
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	local scrim = Instance.new("TextButton")
	scrim.Name = "Scrim"
	-- Oversized so the dimming also covers the safe-area margins
	scrim.AnchorPoint = Vector2.new(0.5, 0.5)
	scrim.Position = UDim2.fromScale(0.5, 0.5)
	scrim.Size = UDim2.fromScale(1.6, 1.6)
	scrim.BackgroundColor3 = Theme.Palette.Scrim
	scrim.BackgroundTransparency = 1
	scrim.Text = ""
	scrim.AutoButtonColor = false
	scrim.Selectable = false
	scrim.Parent = gui

	local frame = Theme.CreateDarkModal(gui, "Window", UDim2.fromOffset(spec.Size.X, spec.Size.Y))
	frame.Active = true
	frame.ZIndex = 2
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, HEADER_HEIGHT)
	header.BorderSizePixel = 0
	header.ZIndex = 6
	header.Parent = frame
	Theme.AddCorner(header, 16)
	local headerGradient = Theme.AddGradient(header, tone.Top, tone.Bottom)
	Theme.AddBorderStroke(header, nil, 4)
	Theme.AddStudSurface(header, 16, 0.42, 26)
	local headerLip = Theme.AddBevel(header, tone.Lip, 6, 0.4)

	local icon = Theme.CreateIcon(
		header,
		spec.Icon,
		UDim2.fromOffset(88, 88),
		UDim2.new(0, -ICON_OVERHANG, 0.5, -8),
		Vector2.new(0, 0.5),
		9
	)
	icon.Rotation = -7
	local titleLabel = UiKit.Text(header, {
		Name = "Title",
		Text = spec.Title,
		Size = UDim2.new(1, if spec.ShowCash then -318 else -152, 1, -16),
		Position = UDim2.fromOffset(82, 5),
		AlignX = Enum.TextXAlignment.Left,
		Wrap = false,
		Max = 34,
		ZIndex = 9,
	})
	if spec.ShowCash then
		buildCashChip(header)
	end

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.ZIndex = 3
	content.Parent = frame

	local callbacks: { (boolean) -> () } = {}
	local fitCallbacks: { (Vector2) -> () } = {}
	local tabCallbacks: { (string) -> () } = {}
	local tabs: { [string]: TabEntry } = {}
	local tabSpecs = spec.Tabs
	local currentTab = if tabSpecs then tabSpecs[1].Id else ""
	local isOpen = false
	local window: Window

	local rail: ScrollingFrame? = nil
	if tabSpecs then
		local created = UiKit.Scroll(
			frame,
			UDim2.new(0, RAIL_WIDTH + 8, 1, -HEADER_HEIGHT - 6),
			UDim2.fromOffset(4, HEADER_HEIGHT + 2)
		)
		created.Name = "Tabs"
		created.ScrollBarThickness = 0
		-- A gamepad starts on the first tab, not on the whole rail
		created.Selectable = false
		UiKit.List(created, TAB_GAP)
		rail = created
	end
	local contentLeft = if rail then RAIL_WIDTH + 12 else EDGE
	content.Position = UDim2.fromOffset(contentLeft, HEADER_HEIGHT + 4)
	content.Size = UDim2.new(1, -contentLeft - EDGE + 4, 1, -HEADER_HEIGHT - 10)

	local function fitTabs(railHeight: number)
		if not tabSpecs then
			return
		end
		local share = (railHeight - RAIL_PADDING - TAB_GAP * (#tabSpecs - 1)) / #tabSpecs
		local height = math.clamp(math.floor(share), MIN_TAB_HEIGHT, TAB_HEIGHT)
		for _, entry in tabs do
			entry.Button.Instance.Size = UDim2.new(1, 0, 0, height)
			local iconSize = height - 27
			entry.Icon.Size = UDim2.fromOffset(iconSize, iconSize)
		end
	end

	-- Sizes the window for the current screen and returns the scale it should be shown at
	local function fitWindow(): number
		local camera = Workspace.CurrentCamera
		local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		local topInset = GuiService:GetGuiInset()
		local availableX = viewport.X * FILL_X
		local availableY = (viewport.Y - topInset.Y) * FILL_Y - ICON_OVERHANG
		local room = math.min(availableX / spec.Size.X, availableY / spec.Size.Y)
		local fitted = math.clamp(room, MIN_SCALE, MAX_SCALE) * HudMode.GetUserScale()
		-- Portrait phones are narrower than any window
		fitted = math.min(fitted, math.max(0.55, availableX / math.min(spec.Size.X, 560)))
		local width = math.min(spec.Size.X, availableX / fitted)
		local height = math.min(spec.Size.Y, availableY / fitted)
		frame.Size = UDim2.fromOffset(width, height)
		frame.Position = UDim2.new(0.5, 0, 0.5, ICON_OVERHANG / 2)
		fitTabs(height - HEADER_HEIGHT - 6)
		local contentSize = Vector2.new(width - contentLeft - EDGE + 4, height - HEADER_HEIGHT - 10)
		for _, callback in fitCallbacks do
			callback(contentSize)
		end
		return fitted
	end

	local function setOpen(open: boolean)
		if open == isOpen then
			return
		end
		if open and openWindow and openWindow ~= window then
			openWindow.SetOpen(false)
		end
		isOpen = open
		if open then
			openWindow = window
		elseif openWindow == window then
			openWindow = nil
		end
		WindowKit.SetPlayerListHidden(gui, open)
		setBlur(openWindow ~= nil)
		if open then
			gui.Enabled = true
			local target = fitWindow()
			scale.Scale = target * 0.82
			scrim.BackgroundTransparency = 1
			TweenService:Create(scale, OPEN_INFO, { Scale = target }):Play()
			TweenService:Create(scrim, FADE_INFO, {
				BackgroundTransparency = SCRIM_TRANSPARENCY,
			}):Play()
			if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				GuiService:Select(frame)
			end
		else
			GuiService.SelectedObject = nil
			TweenService:Create(scrim, CLOSE_INFO, { BackgroundTransparency = 1 }):Play()
			local shrink = TweenService:Create(scale, CLOSE_INFO, { Scale = scale.Scale * 0.88 })
			shrink.Completed:Once(function()
				if not isOpen then
					gui.Enabled = false
				end
			end)
			shrink:Play()
		end
		for _, callback in callbacks do
			callback(open)
		end
	end

	local function showTab()
		for id, entry in tabs do
			local chosen = id == currentTab
			entry.Button.SetTone(if chosen then entry.Spec.Tone else "Navy")
			entry.Button.Label.TextColor3 = if chosen
				then Color3.new(1, 1, 1)
				else Theme.Palette.TextSoft
			if chosen then
				local def = Theme.Tones[entry.Spec.Tone]
				titleLabel.Text = entry.Spec.Title or string.upper(entry.Spec.Label)
				Theme.SetIcon(icon, entry.Spec.Icon)
				headerGradient.Color = ColorSequence.new(def.Top, def.Bottom)
				headerLip.Color = def.Lip
			end
		end
	end

	local function selectTab(id: string)
		if not tabs[id] or id == currentTab then
			return
		end
		currentTab = id
		showTab()
		for _, callback in tabCallbacks do
			callback(id)
		end
	end

	if rail and tabSpecs then
		for index, tab in tabSpecs do
			local button = UiKit.Button(rail, {
				Name = "Tab_" .. tab.Id,
				Text = tab.Label,
				Icon = tab.Icon,
				Tone = "Navy",
				Size = UDim2.new(1, 0, 0, TAB_HEIGHT),
				Order = index,
				Max = 13,
				Stacked = true,
				IconSize = 48,
				OnActivated = function()
					selectTab(tab.Id)
				end,
			})
			tabs[tab.Id] = {
				Button = button,
				Icon = button.Instance:FindFirstChild("Icon", true) :: ImageLabel,
				Badge = UiKit.Badge(button.Instance, UDim2.new(1, -8, 0, 6)),
				Spec = tab,
			}
		end
		showTab()
	end

	window = {
		Gui = gui,
		Frame = frame,
		Content = content,
		TitleLabel = titleLabel,
		SetOpen = setOpen,
		IsOpen = function(): boolean
			return isOpen
		end,
		Toggle = function()
			setOpen(not isOpen)
		end,
		OnOpenChanged = function(callback: (boolean) -> ())
			table.insert(callbacks, callback)
		end,
		OnFit = function(callback: (Vector2) -> ())
			table.insert(fitCallbacks, callback)
		end,
		SelectTab = selectTab,
		GetTab = function(): string
			return currentTab
		end,
		OnTabChanged = function(callback: (string) -> ())
			table.insert(tabCallbacks, callback)
		end,
		SetTabBadge = function(id: string, text: string?, badgeTone: Theme.ToneName?)
			local entry = tabs[id]
			if entry then
				entry.Badge.Set(text, badgeTone)
			end
		end,
	}

	local close = UiKit.Button(header, {
		Name = "CloseButton",
		Text = "X",
		Tone = "Red",
		Anchor = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(62, 62),
		Position = UDim2.new(1, -28, 0.5, -4),
		Max = 32,
		ZIndex = 9,
		OnActivated = function()
			setOpen(false)
		end,
	})
	close.Instance.SelectionOrder = 1000

	scrim.Activated:Connect(function(input: InputObject)
		-- Clicks on empty parts of the window fall through to the scrim and must not close it
		local offset = Vector2.new(input.Position.X, input.Position.Y) - frame.AbsolutePosition
		local windowSize = frame.AbsoluteSize
		local inside = offset.X >= 0
			and offset.Y >= 0
			and offset.X <= windowSize.X
			and offset.Y <= windowSize.Y
		if not inside then
			setOpen(false)
		end
	end)

	local function refit()
		if isOpen then
			scale.Scale = fitWindow()
		end
	end
	SettingsController.Observe("HudSize", refit)
	local camera = Workspace.CurrentCamera
	if camera then
		local connection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(refit)
		gui.Destroying:Once(function()
			connection:Disconnect()
			if openWindow == window then
				openWindow = nil
				setBlur(false)
			end
			playerListHiders[gui] = nil
			task.defer(refreshAnyOpen)
		end)
	end
	return window
end

-- A run or a launch never starts behind an open window
HudMode.Observe(function(mode)
	if mode ~= "Lobby" then
		WindowKit.CloseAll()
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.ButtonB and openWindow then
		openWindow.SetOpen(false)
	end
end)

return table.freeze(WindowKit)
