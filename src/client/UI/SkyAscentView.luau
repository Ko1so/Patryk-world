--!strict
-- M12-12: 2D layer for the climb of the Space-Launch (no Init/Start: built by EggGambleController).
-- Huge rolling altitude counter, launch grade, biome stamp and speed lines at the screen edges.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local SettingsController = require(
	script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("SettingsController") :: ModuleScript
)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

export type SkyAscentView = {
	Begin: (timing: string, multiplier: number, color: Color3) -> (),
	SetAltitude: (studs: number, color: Color3) -> (),
	StampBiome: (name: string, color: Color3) -> (),
	StepSpeedLines: (strength: number, color: Color3, dt: number) -> (),
	Hide: () -> (),
	Destroy: () -> (),
}

local LINE_COUNT = 26
local LINE_SHUFFLE_SECONDS = 0.045

local SkyAscentView = {}

local function commas(value: number): string
	local text = tostring(math.max(0, math.floor(value)))
	local formatted = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (formatted:gsub("^,", ""))
end

local function makeLabel(
	parent: Instance,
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

local function pop(scale: UIScale, from: number)
	scale.Scale = from
	TweenService:Create(
		scale,
		TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
end

function SkyAscentView.new(): SkyAscentView
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local rng = Random.new()

	local lineGui = Instance.new("ScreenGui")
	lineGui.Name = "PupuAscentLines"
	lineGui.ResetOnSpawn = false
	lineGui.ScreenInsets = Enum.ScreenInsets.None
	lineGui.DisplayOrder = 15
	lineGui.Enabled = false
	lineGui.Parent = playerGui

	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuAscentHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 18
	gui.Parent = playerGui

	local lines: { Frame } = {}
	for i = 1, LINE_COUNT do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BorderSizePixel = 0
		line.BackgroundTransparency = 1
		line.Parent = lineGui
		-- Solid at the screen edge, gone toward the middle
		local gradient = Instance.new("UIGradient")
		gradient.Transparency = NumberSequence.new(0, 1)
		gradient.Parent = line
		lines[i] = line
	end

	local altitude, altitudeScale =
		makeLabel(gui, "Altitude", UDim2.fromScale(0.5, 0.13), UDim2.fromScale(0.8, 0.17), 112, 6)
	local unit =
		makeLabel(gui, "Unit", UDim2.fromScale(0.5, 0.235), UDim2.fromScale(0.5, 0.055), 30, 3)
	local timingLabel, timingScale =
		makeLabel(gui, "Timing", UDim2.fromScale(0.5, 0.33), UDim2.fromScale(0.7, 0.1), 56, 4)
	local stamp, stampScale =
		makeLabel(gui, "Biome", UDim2.fromScale(0.5, 0.33), UDim2.fromScale(0.86, 0.13), 72, 5)

	local token = 0
	local shuffleClock = 0
	local lastShown = -1
	local lastHundred = 0

	local view = {} :: SkyAscentView

	function view.Begin(timing: string, multiplier: number, color: Color3)
		token += 1
		local current = token
		lastShown = -1
		lastHundred = 0
		altitude.Visible = true
		unit.Text = "STUDS HIGH"
		unit.Visible = true
		stamp.Visible = false
		timingLabel.Text = string.format("%s %.2fx", timing, multiplier)
		timingLabel.TextColor3 = color
		timingLabel.Visible = true
		pop(altitudeScale, 0.2)
		pop(timingScale, 2.4)
		task.delay(0.75, function()
			if token == current then
				timingLabel.Visible = false
			end
		end)
	end

	function view.SetAltitude(studs: number, color: Color3)
		local rounded = math.floor(studs)
		if rounded == lastShown then
			return
		end
		lastShown = rounded
		altitude.Text = commas(rounded)
		altitude.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.25)
		local hundred = rounded // 100
		if hundred > lastHundred then
			lastHundred = hundred
			altitudeScale.Scale = 1.16
			TweenService:Create(altitudeScale, TweenInfo.new(0.16), { Scale = 1 }):Play()
		end
	end

	function view.StampBiome(name: string, color: Color3)
		token += 1
		local current = token
		timingLabel.Visible = false
		stamp.Text = string.upper(name) .. "!"
		stamp.TextColor3 = color
		stamp.Rotation = rng:NextNumber(-5, 5)
		stamp.Visible = true
		pop(stampScale, 3)
		task.delay(0.6, function()
			if token == current then
				stamp.Visible = false
			end
		end)
	end

	function view.StepSpeedLines(strength: number, color: Color3, dt: number)
		local shown = strength > 0.05 and SettingsController.AllowsSpeedEffects()
		lineGui.Enabled = shown
		if not shown then
			return
		end
		shuffleClock += dt
		if shuffleClock < LINE_SHUFFLE_SECONDS then
			return
		end
		shuffleClock = 0
		local screen = lineGui.AbsoluteSize
		local half = screen / 2
		local reach = half.Magnitude
		for i, line in lines do
			local angle = (i + rng:NextNumber(-0.5, 0.5)) / LINE_COUNT * math.pi * 2
			local length = reach * rng:NextNumber(0.2, 0.34) * (0.6 + 0.4 * strength)
			local distance = reach * rng:NextNumber(0.86, 1.02)
			-- The line's local +X must point at the centre, so rotate by the opposite direction
			line.Position = UDim2.fromOffset(
				half.X + math.cos(angle) * distance,
				half.Y + math.sin(angle) * distance
			)
			line.Size = UDim2.fromOffset(length, rng:NextNumber(3, 9))
			line.Rotation = math.deg(angle) + 180
			line.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), rng:NextNumber(0.35, 0.9))
			line.BackgroundTransparency = 1 - 0.75 * strength
		end
	end

	function view.Hide()
		token += 1
		lineGui.Enabled = false
		altitude.Visible = false
		unit.Visible = false
		timingLabel.Visible = false
		stamp.Visible = false
	end

	function view.Destroy()
		lineGui:Destroy()
		gui:Destroy()
	end

	return view
end

return table.freeze(SkyAscentView)
