--!strict
-- M16-04: decides what the HUD is for right now, so every HUD piece follows the same rule.
--   Lobby : menus, money, offers
--   Launch: the egg cinematic owns the whole screen
--   Run   : only what helps you run
-- Pure helper (no Init/Start). HUD modules ask it for a Slide and never check attributes themselves.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

export type Mode = "Lobby" | "Launch" | "Run"

export type Slide = {
	-- The element is on screen only in its own modes and while it is wanted
	SetWanted: (wanted: boolean) -> (),
	-- New resting place after a layout change
	SetHome: (home: UDim2) -> (),
	Destroy: () -> (),
}

type Callback = (mode: Mode, inTutorial: boolean) -> ()

local SHOW_INFO = TweenInfo.new(0.36, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local HIDE_INFO = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
-- The design size every HUD piece is drawn for (Figma: Run / Desktop, Lobby / Desktop)
local DESIGN_HEIGHT = 720
-- Below this, touch targets would get smaller than a thumb
local MIN_SCALE = 0.8

local localPlayer = Players.LocalPlayer
local callbacks: { [number]: Callback } = {}
local nextCallbackId = 0
local isLaunching = false
local mode: Mode = "Lobby"
local inTutorial = false

local function resolveMode(): Mode
	if isLaunching then
		return "Launch"
	end
	return if localPlayer:GetAttribute("InRunZone") == true then "Run" else "Lobby"
end

local function refresh()
	local newMode = resolveMode()
	local newTutorial = localPlayer:GetAttribute("IsInFTUE") == true
	if newMode == mode and newTutorial == inTutorial then
		return
	end
	mode = newMode
	inTutorial = newTutorial
	for _, callback in callbacks do
		callback(mode, inTutorial)
	end
end

local HudMode = {}

function HudMode.Get(): Mode
	return mode
end

function HudMode.IsInTutorial(): boolean
	return inTutorial
end

-- Called by the egg cinematic when it takes over the screen and when it gives it back
function HudMode.SetLaunching(launching: boolean)
	isLaunching = launching
	refresh()
end

-- Runs now and on every change. Returns the function that stops it.
function HudMode.Observe(callback: Callback): () -> ()
	nextCallbackId += 1
	local id = nextCallbackId
	callbacks[id] = callback
	callback(mode, inTutorial)
	return function()
		callbacks[id] = nil
	end
end

function HudMode.GetScale(screen: Vector2): number
	return math.clamp(screen.Y / DESIGN_HEIGHT, MIN_SCALE, 1)
end

-- Slides an element in from `hiddenOffset` when its mode starts and back out when it ends
function HudMode.CreateSlide(
	object: GuiObject,
	hiddenOffset: UDim2,
	isAllowed: (mode: Mode, inTutorial: boolean) -> boolean,
	startWanted: boolean?
): Slide
	local home = object.Position
	local wanted = startWanted ~= false
	local shown = false
	local moving: Tween? = nil
	object.Visible = false
	object.Position = home + hiddenOffset

	local function apply()
		local shouldShow = wanted and isAllowed(mode, inTutorial)
		if shouldShow == shown then
			return
		end
		shown = shouldShow
		if moving then
			moving:Cancel()
			moving = nil
		end
		local target = if shown then home else home + hiddenOffset
		if shown then
			object.Visible = true
		end
		if GuiService.ReducedMotionEnabled then
			object.Position = target
			object.Visible = shown
			return
		end
		local tween = TweenService:Create(
			object,
			if shown then SHOW_INFO else HIDE_INFO,
			{ Position = target }
		)
		moving = tween
		tween.Completed:Once(function()
			if moving == tween then
				moving = nil
				object.Visible = shown
			end
		end)
		tween:Play()
	end

	local stopObserving = HudMode.Observe(apply)
	return {
		SetWanted = function(newWanted: boolean)
			if newWanted ~= wanted then
				wanted = newWanted
				apply()
			end
		end,
		SetHome = function(newHome: UDim2)
			home = newHome
			if moving then
				moving:Cancel()
				moving = nil
			end
			object.Position = if shown then home else home + hiddenOffset
			object.Visible = shown
		end,
		Destroy = stopObserving,
	}
end

-- For screens that do not know about modes yet: shown in the lobby only
function HudMode.KeepGuiInLobby(guiName: string)
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local function bind(gui: Instance)
		if gui.Name == guiName and gui:IsA("ScreenGui") then
			local stop = HudMode.Observe(function(newMode)
				gui.Enabled = newMode == "Lobby"
			end)
			gui.Destroying:Once(stop)
		end
	end
	for _, child in playerGui:GetChildren() do
		bind(child)
	end
	playerGui.ChildAdded:Connect(bind)
end

localPlayer:GetAttributeChangedSignal("InRunZone"):Connect(refresh)
localPlayer:GetAttributeChangedSignal("IsInFTUE"):Connect(refresh)
refresh()

return table.freeze(HudMode)
