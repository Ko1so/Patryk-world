--!strict
-- M16-03: the screen itself breaks for the rarest egg rolls (client-only, no Init/Start: pure helper).
-- Driven by EggGambleController during the "Break" phase:
--   Crack   : jagged cracks spread over the screen in three hits (level 10)
--   Blackout: everything goes dark and only the real chance counts up, digit by digit (level 9+)
--   Shatter : the cracked screen falls apart and shows the reveal behind it (level 10)
-- Everything is built once while the player is still climbing, then only moved.

local Players = game:GetService("Players")

local SettingsController = require(
	script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("SettingsController") :: ModuleScript
)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

export type RealityBreakView = {
	-- 0 = whole, 1 = cracked from edge to edge
	SetCracks: (amount: number) -> (),
	SetBlackout: (alpha: number) -> (),
	-- share 0..1 of the way from "1 IN 1" to the real number
	SetCounter: (share: number, color: Color3) -> (),
	HideCounter: () -> (),
	Shatter: (accent: Color3) -> (),
	Step: (dt: number) -> (),
	Destroy: () -> (),
}

type Crack = { Frame: Frame, ShowAt: number }
type Shard = {
	Frame: Frame,
	Position: Vector2,
	Velocity: Vector2,
	Spin: number,
	Rotation: number,
}

local CRACK_LINES = 11
local CRACK_SEGMENTS = 6
local SHARD_COUNT = 30
local SHATTER_SECONDS = 1.25
local SHARD_GRAVITY = 1500
local TAU = math.pi * 2
local WHITE = Color3.new(1, 1, 1)

local RealityBreakView = {}

local function groupDigits(value: number): string
	local digits = string.format("%.0f", math.floor(value + 0.5))
	local grouped = string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")
	return (string.gsub(string.reverse(grouped), "^,", ""))
end

function RealityBreakView.new(level: number, chance: number): RealityBreakView
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuRealityBreak"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.None
	-- Between the flash layer (17) and the titles and SKIP button (19)
	gui.DisplayOrder = 18
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local rng = Random.new()
	local shattersScreen = level >= 10 and SettingsController.AllowsFlashes()
	local viewport = gui.AbsoluteSize
	local center = viewport / 2
	local reach = math.max(viewport.X, viewport.Y) * 0.62

	local cracks: { Crack } = {}
	local shards: { Shard } = {}
	local shatterAge = -1

	local function addCrack(from: Vector2, to: Vector2, width: number, showAt: number)
		local delta = to - from
		local line = Instance.new("Frame")
		line.Name = "Crack"
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = UDim2.fromOffset((from.X + to.X) / 2, (from.Y + to.Y) / 2)
		line.Size = UDim2.fromOffset(delta.Magnitude + width, width)
		line.Rotation = math.deg(math.atan2(delta.Y, delta.X))
		line.BackgroundColor3 = WHITE
		line.BorderSizePixel = 0
		line.Visible = false
		line.Parent = gui
		local glow = Instance.new("UIStroke")
		glow.Color = Color3.fromRGB(150, 110, 255)
		glow.Thickness = 2
		glow.Transparency = 0.45
		glow.Parent = line
		table.insert(cracks, { Frame = line, ShowAt = showAt })
	end

	if shattersScreen then
		local previous: { Vector2 }? = nil
		for i = 1, CRACK_LINES do
			local angle = i / CRACK_LINES * TAU + rng:NextNumber(-0.18, 0.18)
			local points: { Vector2 } = { center }
			for j = 1, CRACK_SEGMENTS do
				local along = j / CRACK_SEGMENTS
				local bent = angle + rng:NextNumber(-0.16, 0.16)
				local point = center
					+ Vector2.new(math.cos(bent), math.sin(bent)) * reach * along ^ 1.25
				addCrack(points[j], point, 1.5 + 4 * (1 - along), along * 0.92)
				points[j + 1] = point
				-- A few cross cracks join neighbouring lines into a web
				if previous and (i + j) % 3 == 0 then
					addCrack(previous[j + 1], point, 1.5, math.min(1, along * 0.92 + 0.1))
				end
			end
			previous = points
		end
		for _ = 1, SHARD_COUNT do
			local size = rng:NextNumber(90, 230)
			local piece = Instance.new("Frame")
			piece.Name = "Shard"
			piece.AnchorPoint = Vector2.new(0.5, 0.5)
			piece.Size = UDim2.fromOffset(size, size)
			piece.BackgroundColor3 = WHITE
			piece.BorderSizePixel = 0
			piece.Visible = false
			piece.ZIndex = 3
			piece.Parent = gui
			-- Hard edge across the diagonal turns the square into a triangle of glass
			local cut = Instance.new("UIGradient")
			cut.Rotation = 45
			cut.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, rng:NextNumber(0.05, 0.3)),
				NumberSequenceKeypoint.new(0.499, rng:NextNumber(0.3, 0.6)),
				NumberSequenceKeypoint.new(0.5, 1),
				NumberSequenceKeypoint.new(1, 1),
			})
			cut.Parent = piece
			local position = Vector2.new(
				rng:NextNumber(0, math.max(1, viewport.X)),
				rng:NextNumber(0, math.max(1, viewport.Y))
			)
			table.insert(shards, {
				Frame = piece,
				Position = position,
				Velocity = (position - center) * rng:NextNumber(1, 2.4)
					+ Vector2.new(0, -rng:NextNumber(120, 460)),
				Spin = rng:NextNumber(-300, 300),
				Rotation = rng:NextNumber(0, 360),
			})
		end
	end

	local blackout = Instance.new("Frame")
	blackout.Name = "Blackout"
	blackout.Size = UDim2.fromScale(1, 1)
	blackout.BackgroundColor3 = Color3.new(0, 0, 0)
	blackout.BackgroundTransparency = 1
	blackout.BorderSizePixel = 0
	blackout.ZIndex = 4
	blackout.Parent = gui

	local counter = Instance.new("TextLabel")
	counter.Name = "Counter"
	counter.AnchorPoint = Vector2.new(0.5, 0.5)
	counter.Position = UDim2.fromScale(0.5, 0.5)
	counter.Size = UDim2.fromScale(0.9, 0.2)
	counter.BackgroundTransparency = 1
	counter.Font = Theme.Fonts.Title
	counter.Text = ""
	counter.TextScaled = true
	counter.TextColor3 = WHITE
	counter.Visible = false
	counter.ZIndex = 5
	counter.Parent = gui
	Theme.AddTextOutline(counter, 4)
	local counterLimit = Instance.new("UITextSizeConstraint")
	counterLimit.MaxTextSize = 110
	counterLimit.Parent = counter
	local counterScale = Instance.new("UIScale")
	counterScale.Parent = counter

	local oneIn = 1 / math.clamp(chance, 1e-300, 1)
	local view = {} :: RealityBreakView

	function view.SetCracks(amount: number)
		for _, crack in cracks do
			crack.Frame.Visible = amount > 0 and crack.ShowAt <= amount
		end
	end

	function view.SetBlackout(alpha: number)
		blackout.BackgroundTransparency = 1 - math.clamp(alpha, 0, 1)
	end

	function view.SetCounter(share: number, color: Color3)
		local t = math.clamp(share, 0, 1)
		counter.Visible = true
		counter.Text = "1 IN " .. groupDigits(oneIn ^ t)
		counter.TextColor3 = WHITE:Lerp(color, t)
		counterScale.Scale = 0.55 + 0.45 * t
	end

	function view.HideCounter()
		counter.Visible = false
	end

	function view.Shatter(accent: Color3)
		view.SetCracks(0)
		if shattersScreen and shatterAge < 0 then
			shatterAge = 0
			for i, shard in shards do
				shard.Frame.BackgroundColor3 = if i % 3 == 0 then accent else WHITE
				shard.Frame.Visible = true
			end
		end
	end

	function view.Step(dt: number)
		if shatterAge < 0 then
			return
		end
		shatterAge += dt
		local t = shatterAge / SHATTER_SECONDS
		if t >= 1 then
			shatterAge = -1
			for _, shard in shards do
				shard.Frame.Visible = false
			end
			return
		end
		for _, shard in shards do
			shard.Velocity += Vector2.new(0, SHARD_GRAVITY * dt)
			shard.Position += shard.Velocity * dt
			shard.Rotation += shard.Spin * dt
			shard.Frame.Position = UDim2.fromOffset(shard.Position.X, shard.Position.Y)
			shard.Frame.Rotation = shard.Rotation
			shard.Frame.BackgroundTransparency = t * t
		end
	end

	function view.Destroy()
		gui:Destroy()
	end

	return view
end

return table.freeze(RealityBreakView)
