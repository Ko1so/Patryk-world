--!strict
-- M12-12: 2D layer for the climb of the Space-Launch (no Init/Start: built by EggGambleController).
-- Huge rolling altitude counter, launch grade, biome stamp and the wind that rushes down past the egg.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local SettingsController = require(
	script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("SettingsController") :: ModuleScript
)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local WindParticles = require(script.Parent:WaitForChild("WindParticles") :: ModuleScript)

export type SkyAscentView = {
	Begin: (timing: string, multiplier: number, color: Color3) -> (),
	SetAltitude: (studs: number, color: Color3) -> (),
	StampBiome: (name: string, color: Color3) -> (),
	StepWind: (strength: number, color: Color3, dt: number) -> (),
	Hide: () -> (),
	Destroy: () -> (),
}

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

	local wind = WindParticles.new()

	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuAscentHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 18
	gui.Parent = playerGui

	local altitude, altitudeScale =
		makeLabel(gui, "Altitude", UDim2.fromScale(0.5, 0.13), UDim2.fromScale(0.8, 0.17), 112, 6)
	local unit =
		makeLabel(gui, "Unit", UDim2.fromScale(0.5, 0.235), UDim2.fromScale(0.5, 0.055), 30, 3)
	local timingLabel, timingScale =
		makeLabel(gui, "Timing", UDim2.fromScale(0.5, 0.33), UDim2.fromScale(0.7, 0.1), 56, 4)
	local stamp, stampScale =
		makeLabel(gui, "Biome", UDim2.fromScale(0.5, 0.33), UDim2.fromScale(0.86, 0.13), 72, 5)

	local token = 0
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

	function view.StepWind(strength: number, color: Color3, dt: number)
		local shown = if SettingsController.AllowsSpeedEffects() then strength else 0
		local tint = color:Lerp(Color3.new(1, 1, 1), 0.45)
		wind.Step(shown, Vector3.yAxis, Color3.new(1, 1, 1), tint, dt)
	end

	function view.Hide()
		token += 1
		wind.Step(0, Vector3.zero, Color3.new(1, 1, 1), Color3.new(1, 1, 1), 1)
		altitude.Visible = false
		unit.Visible = false
		timingLabel.Visible = false
		stamp.Visible = false
	end

	function view.Destroy()
		wind.Destroy()
		gui:Destroy()
	end

	return view
end

return table.freeze(SkyAscentView)
