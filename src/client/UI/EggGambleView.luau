--!strict
-- M12-08: 2D overlay for the Space-Launch Egg Gamble (no Init/Start: built by EggGambleController).
-- Letterbox bars, real "1 IN N" chips, the climbing rarity title, reveal slam, flash and SKIP button.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local SettingsController = require(
	script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("SettingsController") :: ModuleScript
)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

export type OddsChip = {
	Rarity: string,
	Color: Color3,
	Odds: string,
}

export type EggGambleView = {
	PopEvolve: (rarity: string, color: Color3) -> (),
	ShowOdds: (chips: { OddsChip }) -> (),
	HighlightOdds: (rarity: string) -> (),
	HideOdds: () -> (),
	ShowClimb: (title: string, color: Color3, punch: number) -> (),
	SetClimbOdds: (text: string) -> (),
	ShowReveal: (
		rarity: string,
		eggName: string,
		tag: string,
		color: Color3,
		isLucky: boolean,
		power: number
	) -> (),
	HideTitles: () -> (),
	SetTitleColor: (color: Color3) -> (),
	Flash: (color: Color3, strength: number) -> (),
	-- power 0..1 closes the bars further
	SetCinematicBars: (shown: boolean, power: number?) -> (),
	SetSkipVisible: (visible: boolean) -> (),
	Reset: () -> (),
	Destroy: () -> (),
}

local BAR_HEIGHT = 0.06
local MAX_EXTRA_BAR_HEIGHT = 0.05
local CHIP_COUNT = 3
-- Full-screen flashes are kept under three per second for photosensitive players
local MIN_FLASH_INTERVAL = 0.36
local REDUCED_FLASH_SCALE = 0.25

local EggGambleView = {}

local function makeLabel(
	parent: GuiObject | ScreenGui,
	name: string,
	position: UDim2,
	size: UDim2,
	maxTextSize: number,
	outline: number
): (TextLabel, UIScale)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = position
	label.Size = size
	label.BackgroundTransparency = 1
	label.Font = Theme.Fonts.Title
	label.Text = ""
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Visible = false
	label.Parent = parent
	Theme.AddTextOutline(label, outline)

	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxTextSize
	limit.Parent = label

	local scale = Instance.new("UIScale")
	scale.Parent = label
	return label, scale
end

local function popScale(scale: UIScale, from: number, seconds: number)
	scale.Scale = from
	TweenService:Create(
		scale,
		TweenInfo.new(seconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
end

function EggGambleView.new(onSkip: () -> ()): EggGambleView
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Full-bleed layer: bars and flash intentionally cover the whole screen
	local bleedGui = Instance.new("ScreenGui")
	bleedGui.Name = "PupuEggGambleBleed"
	bleedGui.ResetOnSpawn = false
	bleedGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	bleedGui.ScreenInsets = Enum.ScreenInsets.None
	bleedGui.DisplayOrder = 17
	bleedGui.Parent = playerGui

	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuEggGamble"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 19
	gui.Parent = playerGui

	local function makeBar(name: string, anchorY: number): Frame
		local bar = Instance.new("Frame")
		bar.Name = name
		bar.AnchorPoint = Vector2.new(0, anchorY)
		bar.Position = UDim2.fromScale(0, anchorY)
		bar.Size = UDim2.fromScale(1, 0)
		bar.BackgroundColor3 = Color3.new(0, 0, 0)
		bar.BorderSizePixel = 0
		bar.Parent = bleedGui
		return bar
	end
	local topBar = makeBar("TopBar", 0)
	local bottomBar = makeBar("BottomBar", 1)

	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.ZIndex = 5
	flash.Parent = bleedGui

	local evolveLabel, evolveScale = makeLabel(
		gui,
		"EvolveLabel",
		UDim2.fromScale(0.5, 0.92),
		UDim2.fromScale(0.7, 0.1),
		44,
		3.5
	)
	local titleLabel, titleScale = makeLabel(
		gui,
		"RarityTitle",
		UDim2.fromScale(0.5, 0.17),
		UDim2.fromScale(0.86, 0.17),
		104,
		5
	)
	local nameLabel, nameScale =
		makeLabel(gui, "EggName", UDim2.fromScale(0.5, 0.29), UDim2.fromScale(0.7, 0.07), 36, 3)
	-- The counting "1 IN N" under the climbing rarity name
	local climbLabel, climbScale =
		makeLabel(gui, "ClimbOdds", UDim2.fromScale(0.5, 0.31), UDim2.fromScale(0.9, 0.1), 60, 4)
	local tagLabel, tagScale = makeLabel(
		gui,
		"ChanceTag",
		UDim2.fromScale(0.5, 0.71),
		UDim2.fromScale(0.7, 0.085),
		38,
		3.2
	)

	-- Odds panel: the sure egg, the next one up and the best one, with the server's real odds
	local oddsRow = Instance.new("Frame")
	oddsRow.Name = "OddsRow"
	oddsRow.AnchorPoint = Vector2.new(0.5, 0.5)
	oddsRow.Position = UDim2.fromScale(0.5, 0.17)
	oddsRow.Size = UDim2.new(0.9, 0, 0, 66)
	oddsRow.BackgroundTransparency = 1
	oddsRow.Visible = false
	oddsRow.Parent = gui
	local oddsLayout = Instance.new("UIListLayout")
	oddsLayout.FillDirection = Enum.FillDirection.Horizontal
	oddsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	oddsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	oddsLayout.Padding = UDim.new(0, 14)
	oddsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	oddsLayout.Parent = oddsRow

	local chipFrames: { Frame } = {}
	local chipLabels: { TextLabel } = {}
	local chipScales: { UIScale } = {}
	local chipRarities: { string } = {}
	for i = 1, CHIP_COUNT do
		local chip = Instance.new("Frame")
		chip.Name = "Chip" .. i
		chip.LayoutOrder = i
		chip.Size = UDim2.new(1 / CHIP_COUNT, -10, 1, 0)
		chip.BorderSizePixel = 0
		chip.Parent = oddsRow
		local limit = Instance.new("UISizeConstraint")
		limit.MaxSize = Vector2.new(240, 66)
		limit.Parent = chip
		Theme.AddCorner(chip, 12)
		Theme.AddBorderStroke(chip, Theme.Palette.OutlineBlack, 4)
		Theme.AddStudSurface(chip, 12, 0.6, 24, false)
		local chipScale = Instance.new("UIScale")
		chipScale.Parent = chip

		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, -16, 1, -14)
		label.Position = UDim2.fromOffset(8, 7)
		label.BackgroundTransparency = 1
		label.Font = Theme.Fonts.Title
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextScaled = true
		label.ZIndex = 4
		label.Parent = chip
		Theme.AddTextOutline(label, 3)

		chipFrames[i] = chip
		chipLabels[i] = label
		chipScales[i] = chipScale
		chipRarities[i] = ""
	end

	local skipButton = Instance.new("TextButton")
	skipButton.Name = "SkipButton"
	skipButton.AnchorPoint = Vector2.new(0.5, 1)
	skipButton.Position = UDim2.new(0.5, 0, 1, -10)
	skipButton.Size = UDim2.fromOffset(132, 52)
	skipButton.Text = ""
	skipButton.Visible = false
	skipButton.Parent = gui
	Theme.StyleStudButton(skipButton, Theme.Palette.CyanTop, Theme.Palette.CyanBottom)
	-- Child label: the stud surface would otherwise draw over the button's own text
	local skipLabel = Instance.new("TextLabel")
	skipLabel.Size = UDim2.fromScale(1, 1)
	skipLabel.BackgroundTransparency = 1
	skipLabel.Font = Theme.Fonts.Title
	skipLabel.Text = "SKIP"
	skipLabel.TextColor3 = Color3.new(1, 1, 1)
	skipLabel.TextSize = 24
	skipLabel.ZIndex = 4
	skipLabel.Parent = skipButton
	Theme.AddTextOutline(skipLabel, 3)
	local skipConnection = skipButton.Activated:Connect(function()
		onSkip()
	end)

	local evolveToken = 0
	local lastFlashAt = 0
	local view = {} :: EggGambleView

	function view.PopEvolve(rarity: string, color: Color3)
		evolveToken += 1
		local token = evolveToken
		evolveLabel.Text = string.format("EGG EVOLVED: %s!", string.upper(rarity))
		evolveLabel.TextColor3 = color
		evolveLabel.Visible = true
		popScale(evolveScale, 1.7, 0.24)
		task.delay(0.8, function()
			if token == evolveToken then
				evolveLabel.Visible = false
			end
		end)
	end

	function view.ShowOdds(chips: { OddsChip })
		evolveToken += 1
		evolveLabel.Visible = false
		for i = 1, CHIP_COUNT do
			local data = chips[i]
			chipFrames[i].Visible = data ~= nil
			chipRarities[i] = if data then data.Rarity else ""
			if data then
				chipFrames[i].BackgroundColor3 = data.Color:Lerp(Color3.new(0, 0, 0), 0.25)
				chipLabels[i].Text = string.upper(data.Rarity) .. "\n" .. data.Odds
			end
		end
		oddsRow.Visible = true
	end

	function view.HighlightOdds(rarity: string)
		for i, chipRarity in chipRarities do
			local active = chipRarity == rarity
			chipScales[i].Scale = if active then 1.12 else 0.92
			chipFrames[i].BackgroundTransparency = if active then 0 else 0.45
		end
	end

	function view.HideOdds()
		oddsRow.Visible = false
	end

	function view.ShowClimb(title: string, color: Color3, punch: number)
		oddsRow.Visible = false
		titleLabel.Text = title
		titleLabel.TextColor3 = color
		titleLabel.Visible = true
		popScale(titleScale, 1 + punch, 0.2)
		popScale(climbScale, 1 + punch * 0.6, 0.2)
	end

	function view.SetClimbOdds(text: string)
		climbLabel.Visible = text ~= ""
		if climbLabel.Text ~= text then
			climbLabel.Text = text
		end
	end

	function view.ShowReveal(
		rarity: string,
		eggName: string,
		tag: string,
		color: Color3,
		isLucky: boolean,
		power: number
	)
		oddsRow.Visible = false
		climbLabel.Visible = false
		titleLabel.Text = string.upper(rarity) .. (if power >= 0.6 then "!!!" else "!")
		titleLabel.TextColor3 = color
		titleLabel.Visible = true
		-- A common egg gets a small pop, a one-in-trillions egg slams into the screen
		popScale(titleScale, 1.2 + 2.6 * power, 0.26 + 0.2 * power)

		nameLabel.Text = string.upper(eggName)
		nameLabel.Visible = true
		popScale(nameScale, 0.1, 0.38)

		tagLabel.Text = tag
		tagLabel.TextColor3 = if isLucky then Theme.Palette.GoldTop else Color3.new(1, 1, 1)
		tagLabel.Visible = true
		popScale(tagScale, if isLucky then 1.15 + 1.6 * power else 0.6, 0.3 + 0.15 * power)
	end

	function view.HideTitles()
		oddsRow.Visible = false
		titleLabel.Visible = false
		nameLabel.Visible = false
		climbLabel.Visible = false
		tagLabel.Visible = false
	end

	function view.SetTitleColor(color: Color3)
		titleLabel.TextColor3 = color
	end

	function view.Flash(color: Color3, strength: number)
		local now = os.clock()
		if now - lastFlashAt < MIN_FLASH_INTERVAL then
			return
		end
		lastFlashAt = now
		local alpha = if SettingsController.AllowsFlashes()
			then strength
			else strength * REDUCED_FLASH_SCALE
		flash.BackgroundColor3 = color
		flash.BackgroundTransparency = 1 - math.clamp(alpha, 0, 1)
		TweenService:Create(
			flash,
			TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ BackgroundTransparency = 1 }
		):Play()
	end

	function view.SetCinematicBars(shown: boolean, power: number?)
		local height = BAR_HEIGHT + MAX_EXTRA_BAR_HEIGHT * (power or 0)
		local size = UDim2.fromScale(1, if shown then height else 0)
		local info = TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(topBar, info, { Size = size }):Play()
		TweenService:Create(bottomBar, info, { Size = size }):Play()
	end

	function view.SetSkipVisible(visible: boolean)
		skipButton.Visible = visible
	end

	function view.Reset()
		evolveToken += 1
		evolveLabel.Visible = false
		view.HideTitles()
		skipButton.Visible = false
		view.SetCinematicBars(false)
	end

	function view.Destroy()
		skipConnection:Disconnect()
		bleedGui:Destroy()
		gui:Destroy()
	end

	return view
end

return table.freeze(EggGambleView)
