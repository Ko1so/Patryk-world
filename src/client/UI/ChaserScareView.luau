--!strict
-- M12-12: 2D layer of the Nightmare Hare chase (no Init/Start: built by ChaserScareController).
-- Rear-view mirror with the live monster, danger vignette, "DASH!" cue, and the capture curtain.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local SettingsController = require(
	script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("SettingsController") :: ModuleScript
)
local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

export type ChaserScareView = {
	MirrorWorld: WorldModel,
	SetMirror: (shown: boolean, view: CFrame, distance: number, danger: number) -> (),
	SetDanger: (danger: number, pulse: number) -> (),
	ShowCue: (text: string, color: Color3, seconds: number, height: number?) -> (),
	Flash: (color: Color3, strength: number) -> (),
	SetCaptureBars: (shown: boolean) -> (),
	SetCurtain: (closed: boolean) -> (),
	Reset: () -> (),
	Destroy: () -> (),
}

local DANGER_RED = Color3.fromRGB(255, 34, 30)
local MIRROR_MAX_SIZE = Vector2.new(200, 84)
local MIRROR_MAX_SIZE_LOW = Vector2.new(150, 62)
local MIRROR_SIZE = UDim2.fromScale(0.26, 0.17)
-- Far away only the distance shows: a full mirror would hide the next obstacle
local MIRROR_OPEN_DISTANCE = 60
local FAR_TAG_HEIGHT = 28
local CUE_HEIGHT = 0.43
local BAR_HEIGHT = 0.1
local VIGNETTE_DEPTH = 0.3

local ChaserScareView = {}

local function makeGui(
	name: string,
	order: number,
	insets: Enum.ScreenInsets,
	parent: Instance
): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = insets
	gui.DisplayOrder = order
	gui.Parent = parent
	return gui
end

function ChaserScareView.new(): ChaserScareView
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- Under the HUD, so buttons stay readable while the screen edges burn
	local dangerGui = makeGui("PupuChaserDanger", 4, Enum.ScreenInsets.None, playerGui)
	local gui = makeGui("PupuChaserHud", 16, Enum.ScreenInsets.CoreUISafeInsets, playerGui)
	local coverGui = makeGui("PupuChaserCover", 40, Enum.ScreenInsets.None, playerGui)

	local edges: { Frame } = {}
	local function makeEdge(position: UDim2, anchor: Vector2, size: UDim2, rotation: number)
		local edge = Instance.new("Frame")
		edge.AnchorPoint = anchor
		edge.Position = position
		edge.Size = size
		edge.BackgroundColor3 = DANGER_RED
		edge.BackgroundTransparency = 1
		edge.BorderSizePixel = 0
		edge.Parent = dangerGui
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = rotation
		gradient.Transparency = NumberSequence.new(0, 1)
		gradient.Parent = edge
		table.insert(edges, edge)
	end
	local depth = VIGNETTE_DEPTH
	makeEdge(UDim2.fromScale(0, 0), Vector2.zero, UDim2.fromScale(depth * 0.7, 1), 0)
	makeEdge(UDim2.fromScale(1, 0), Vector2.new(1, 0), UDim2.fromScale(depth * 0.7, 1), 180)
	makeEdge(UDim2.fromScale(0, 1), Vector2.new(0, 1), UDim2.fromScale(1, depth), 270)

	-- The hunter is always behind the camera, so the player needs a mirror to see it coming
	local mirror = Instance.new("Frame")
	mirror.Name = "RearMirror"
	mirror.AnchorPoint = Vector2.new(0.5, 0)
	-- Right under the gate bar
	mirror.Position = UDim2.new(0.5, 0, 0, 74)
	mirror.Size = MIRROR_SIZE
	mirror.BackgroundColor3 = Color3.fromRGB(38, 8, 16)
	mirror.BorderSizePixel = 0
	mirror.Visible = false
	mirror.Parent = gui
	local mirrorLimit = Instance.new("UISizeConstraint")
	mirrorLimit.MaxSize = MIRROR_MAX_SIZE
	mirrorLimit.Parent = mirror
	HudMode.ObserveScale(gui, function(_, screen)
		mirrorLimit.MaxSize = if HudMode.IsLow(screen) then MIRROR_MAX_SIZE_LOW else MIRROR_MAX_SIZE
	end)
	Theme.AddCorner(mirror, 14)
	local mirrorStroke = Theme.AddBorderStroke(mirror, DANGER_RED, 4)
	local sky = Instance.new("UIGradient")
	sky.Rotation = 90
	sky.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 70, 70))
	sky.Parent = mirror

	local viewport = Instance.new("ViewportFrame")
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(150, 110, 150)
	viewport.LightColor = Color3.fromRGB(255, 150, 140)
	viewport.LightDirection = Vector3.new(-0.4, -1, 0.5)
	viewport.Parent = mirror
	Theme.AddCorner(viewport, 14)
	local mirrorCamera = Instance.new("Camera")
	mirrorCamera.FieldOfView = 34
	mirrorCamera.Parent = viewport
	viewport.CurrentCamera = mirrorCamera
	local mirrorWorld = Instance.new("WorldModel")
	mirrorWorld.Parent = viewport

	local distanceLabel = Instance.new("TextLabel")
	distanceLabel.AnchorPoint = Vector2.new(0.5, 1)
	distanceLabel.Position = UDim2.fromScale(0.5, 0.98)
	distanceLabel.Size = UDim2.fromScale(0.9, 0.27)
	distanceLabel.BackgroundTransparency = 1
	distanceLabel.Font = Theme.Fonts.Title
	distanceLabel.TextColor3 = Color3.new(1, 1, 1)
	distanceLabel.TextScaled = true
	distanceLabel.ZIndex = 3
	distanceLabel.Parent = mirror
	Theme.AddTextOutline(distanceLabel, 3)

	local cue = Instance.new("TextLabel")
	cue.Name = "Cue"
	cue.AnchorPoint = Vector2.new(0.5, 0.5)
	cue.Position = UDim2.fromScale(0.5, CUE_HEIGHT)
	cue.Size = UDim2.fromScale(0.6, 0.11)
	cue.BackgroundTransparency = 1
	cue.Font = Theme.Fonts.Title
	cue.TextScaled = true
	cue.Visible = false
	cue.Parent = gui
	Theme.AddTextOutline(cue, 5)
	local cueLimit = Instance.new("UITextSizeConstraint")
	cueLimit.MaxTextSize = 58
	cueLimit.Parent = cue
	local cueScale = Instance.new("UIScale")
	cueScale.Parent = cue

	local function makeCover(name: string, color: Color3, zIndex: number): Frame
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = color
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.ZIndex = zIndex
		frame.Parent = coverGui
		return frame
	end
	local flash = makeCover("Flash", DANGER_RED, 3)

	-- Two jaws: slim letterbox bars during the grab, slammed shut on the bite
	local topJaw = makeCover("TopJaw", Color3.new(0, 0, 0), 2)
	topJaw.BackgroundTransparency = 0
	topJaw.Size = UDim2.fromScale(1, 0)
	local bottomJaw = makeCover("BottomJaw", Color3.new(0, 0, 0), 2)
	bottomJaw.BackgroundTransparency = 0
	bottomJaw.AnchorPoint = Vector2.new(0, 1)
	bottomJaw.Position = UDim2.fromScale(0, 1)
	bottomJaw.Size = UDim2.fromScale(1, 0)

	local function moveJaws(height: number, seconds: number, style: Enum.EasingStyle)
		local info = TweenInfo.new(seconds, style, Enum.EasingDirection.Out)
		local size = UDim2.fromScale(1, height)
		TweenService:Create(topJaw, info, { Size = size }):Play()
		TweenService:Create(bottomJaw, info, { Size = size }):Play()
	end

	local cueToken = 0
	local lastDistance = -1
	local isOpen = true
	local view = {} :: ChaserScareView
	view.MirrorWorld = mirrorWorld

	function view.SetMirror(shown: boolean, camera: CFrame, distance: number, danger: number)
		mirror.Visible = shown
		if not shown then
			return
		end
		mirrorCamera.CFrame = camera
		mirrorStroke.Color = Color3.fromRGB(70, 20, 30):Lerp(DANGER_RED, danger)
		local open = distance <= MIRROR_OPEN_DISTANCE
		if open ~= isOpen then
			isOpen = open
			viewport.Visible = open
			mirror.Size = if open
				then MIRROR_SIZE
				else UDim2.new(MIRROR_SIZE.X.Scale, 0, 0, FAR_TAG_HEIGHT)
			distanceLabel.Size = UDim2.fromScale(0.9, if open then 0.27 else 0.74)
			distanceLabel.Position = UDim2.fromScale(0.5, if open then 0.98 else 0.87)
		end
		local rounded = math.floor(distance + 0.5)
		if rounded ~= lastDistance then
			lastDistance = rounded
			distanceLabel.Text = string.format("%dm BEHIND YOU", rounded)
		end
	end

	function view.SetDanger(danger: number, pulse: number)
		local strength = math.clamp(danger * (0.5 + 0.35 * pulse), 0, 0.85)
		for _, edge in edges do
			edge.BackgroundTransparency = 1 - strength
		end
	end

	function view.ShowCue(text: string, color: Color3, seconds: number, height: number?)
		cueToken += 1
		local token = cueToken
		cue.Text = text
		cue.Position = UDim2.fromScale(0.5, height or CUE_HEIGHT)
		cue.TextColor3 = color
		cue.Visible = true
		cueScale.Scale = 1.8
		TweenService:Create(
			cueScale,
			TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		):Play()
		task.delay(seconds, function()
			if token == cueToken then
				cue.Visible = false
			end
		end)
	end

	function view.Flash(color: Color3, strength: number)
		local alpha = if SettingsController.AllowsFlashes() then strength else strength * 0.2
		flash.BackgroundColor3 = color
		flash.BackgroundTransparency = 1 - math.clamp(alpha, 0, 1)
		TweenService:Create(flash, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
	end

	function view.SetCaptureBars(shown: boolean)
		moveJaws(if shown then BAR_HEIGHT else 0, 0.25, Enum.EasingStyle.Quad)
	end

	function view.SetCurtain(closed: boolean)
		if closed then
			-- Slight overlap so no gap shows at any resolution
			moveJaws(0.51, 0.07, Enum.EasingStyle.Quad)
		else
			moveJaws(0, 0.5, Enum.EasingStyle.Quad)
		end
	end

	function view.Reset()
		cueToken += 1
		cue.Visible = false
		mirror.Visible = false
		view.SetDanger(0, 0)
	end

	function view.Destroy()
		dangerGui:Destroy()
		gui:Destroy()
		coverGui:Destroy()
	end

	return view
end

return table.freeze(ChaserScareView)
