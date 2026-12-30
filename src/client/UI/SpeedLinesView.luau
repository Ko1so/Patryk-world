--!strict

local Players = game:GetService("Players")

type SpeedLineSlot = {
	Frame: Frame,
	AngleRad: number,
	BaseRadius: number,
	BaseLength: number,
	BaseThickness: number,
	Phase: number,
	JitterSpeed: number,
}

local LINE_COUNT = 24
local NORMAL_COLOR = Color3.fromRGB(245, 250, 255)
local TURBO_COLOR_A = Color3.fromRGB(80, 235, 255)
local TURBO_COLOR_B = Color3.fromRGB(255, 214, 70)

local screenGui: ScreenGui? = nil
local lines: { SpeedLineSlot } = {}
local animClock = 0
local currentIntensity = 0

local SpeedLinesView = {}

function SpeedLinesView.Init()
	if screenGui then
		return
	end

	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "PatrykSpeedLines"
	gui.ScreenInsets = Enum.ScreenInsets.None -- to the very edge, also beside a phone's notch
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2
	gui.Enabled = false
	gui.Parent = playerGui
	screenGui = gui

	local container = Instance.new("Frame")
	container.Name = "LinesContainer"
	container.Size = UDim2.fromScale(1, 1)
	container.BackgroundTransparency = 1
	container.ClipsDescendants = true
	container.Parent = gui

	table.clear(lines)
	for i = 1, LINE_COUNT do
		local frac = (i - 1) / LINE_COUNT
		local angleDeg = frac * 360
		local angleRad = math.rad(angleDeg)

		local line = Instance.new("Frame")
		line.Name = "SpeedLine_" .. tostring(i)
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BorderSizePixel = 0
		line.BackgroundColor3 = NORMAL_COLOR
		line.BackgroundTransparency = 1
		line.Rotation = angleDeg

		local grad = Instance.new("UIGradient")
		grad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.35, 0.3),
			NumberSequenceKeypoint.new(1, 0),
		})
		grad.Parent = line

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = line

		line.Parent = container

		local odd = (i % 2) == 1
		table.insert(lines, {
			Frame = line,
			AngleRad = angleRad,
			BaseRadius = if odd then 0.56 else 0.52,
			BaseLength = if odd then 0.24 else 0.18,
			BaseThickness = if odd then 3 else 2,
			Phase = i * 1.37,
			JitterSpeed = 14 + (i % 5) * 3.2,
		})
	end
end

function SpeedLinesView.Update(targetIntensity: number, dt: number, isTurbo: boolean)
	local gui = screenGui
	if not gui then
		return
	end

	local clampedTarget = math.clamp(targetIntensity, 0, 1)
	local blend = math.clamp(dt * 10, 0, 1)
	currentIntensity += (clampedTarget - currentIntensity) * blend

	if currentIntensity <= 0.015 then
		if gui.Enabled then
			gui.Enabled = false
		end
		return
	end

	if not gui.Enabled then
		gui.Enabled = true
	end

	animClock += dt * (if isTurbo then 1.65 else 1.0)

	for i = 1, #lines do
		local slot = lines[i]
		local wave = math.sin(animClock * slot.JitterSpeed + slot.Phase)
		local pulse = 0.5 + 0.5 * wave

		-- Pull lines slightly inward as speed increases, leaving screen center crisp & clear
		local radius = slot.BaseRadius - currentIntensity * 0.09 + wave * 0.028
		local cx = 0.5 + math.cos(slot.AngleRad) * radius
		local cy = 0.5 + math.sin(slot.AngleRad) * radius

		local lenScale = slot.BaseLength * (0.65 + currentIntensity * 0.75 + pulse * 0.25)
		local thickness =
			math.max(1, math.round(slot.BaseThickness * (0.8 + currentIntensity * 0.9)))
		local alpha = math.clamp(1 - currentIntensity * (0.48 + pulse * 0.42), 0.12, 0.98)

		local frame = slot.Frame
		frame.Position = UDim2.fromScale(cx, cy)
		frame.Size = UDim2.new(lenScale, 0, 0, thickness)
		frame.BackgroundTransparency = alpha

		if isTurbo then
			frame.BackgroundColor3 = if (i % 3) == 0 then TURBO_COLOR_B else TURBO_COLOR_A
		else
			frame.BackgroundColor3 = NORMAL_COLOR
		end
	end
end

function SpeedLinesView.GetIntensity(): number
	return currentIntensity
end

function SpeedLinesView.Destroy()
	if screenGui then
		screenGui:Destroy()
		screenGui = nil
	end
	table.clear(lines)
	currentIntensity = 0
end

return SpeedLinesView
