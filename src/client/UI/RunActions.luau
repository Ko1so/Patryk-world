--!strict
-- M16-04, M17-01: the run's action buttons (TRAP, BAT, SLIDE, DASH). Pure helper (no Init/Start).
-- With a keyboard they sit in one row with key caps. On touch they wrap around Roblox's jump button.
-- M17-06: the gamepad presses the same buttons, and only during a run: in the lobby X uses stations.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)

export type ActionId = "Trap" | "Bat" | "Slide" | "Dash"

export type ActionSpec = {
	Id: ActionId,
	Label: string,
	Key: string,
	Icon: string,
	Tone: Theme.ToneName,
	OnActivated: () -> (),
}

export type Action = {
	-- Dark cover that drains away; the button pops when it is ready again
	SetCooldown: (remaining: number, total: number) -> (),
}

local BUTTON_SIZE = 78
local BUTTON_GAP = 14
local EDGE = 24
local ROW: { ActionId } = { "Trap", "Bat", "Slide", "Dash" }
-- Roblox's own jump button: small below 500 px on the short side
local SMALL_SCREEN = 500
local JUMP_SMALL = table.freeze({ Size = 70, Right = 25, Bottom = 20 })
local JUMP_BIG = table.freeze({ Size = 120, Right = 50, Bottom = 90 })
local TOUCH_GAP = 10
local TOUCH_SIZE_SMALL = 58
local TOUCH_SIZE_MIN = 52
-- Shorter cooldowns are over before a number could be read
local COUNTDOWN_FROM_SECONDS = 2
local READY_INFO = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

-- A is the jump. Dash and slide are next to it, the tools are on the triggers.
local PAD_BUTTONS = table.freeze({
	Dash = Enum.KeyCode.ButtonX,
	Slide = Enum.KeyCode.ButtonB,
	Bat = Enum.KeyCode.ButtonR2,
	Trap = Enum.KeyCode.ButtonL2,
} :: { [ActionId]: Enum.KeyCode })
local PAD_KEY_SIZE = 34

local holder: Frame? = nil
local padContext: InputContext? = nil
local buttons: { [string]: TextButton } = {}
local keyCaps: { [string]: TextLabel } = {}

local RunActions = {
	PadButtons = PAD_BUTTONS,
}

local function layOut(scale: number, screen: Vector2)
	local hasKeyboard = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	for _, cap in keyCaps do
		cap.Visible = hasKeyboard
	end

	local function place(id: ActionId, right: number, bottom: number, size: number)
		local button = buttons[id]
		if button then
			button.Size = UDim2.fromOffset(size, size)
			button.Position = UDim2.new(1, -right - size / 2, 1, -bottom - size / 2)
		end
	end

	if not HudMode.IsTouch() then
		local size = BUTTON_SIZE * scale
		for index, id in ROW do
			local fromRight = #ROW - index
			place(id, (EDGE + fromRight * (BUTTON_SIZE + BUTTON_GAP)) * scale, EDGE * scale, size)
		end
		return
	end
	local small = math.min(screen.X, screen.Y) <= SMALL_SCREEN
	local jump = if small then JUMP_SMALL else JUMP_BIG
	local wanted = (if small then TOUCH_SIZE_SMALL else BUTTON_SIZE) * HudMode.GetUserScale()
	local size = math.max(TOUCH_SIZE_MIN, wanted)
	local besideJump = jump.Right + jump.Size + TOUCH_GAP
	-- The two moves used all the time are closest to the thumb
	place("Dash", besideJump, jump.Bottom, size)
	place("Slide", jump.Right + (jump.Size - size) / 2, jump.Bottom + jump.Size + TOUCH_GAP, size)
	place("Bat", besideJump, jump.Bottom + size + TOUCH_GAP, size)
	place("Trap", besideJump + size + TOUCH_GAP, jump.Bottom, size)
end

local function build(): Frame
	if holder then
		return holder
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuRunActions"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 14
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local frame = Instance.new("Frame")
	frame.Name = "Actions"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	frame.Parent = gui
	holder = frame
	HudMode.CreateSlide(frame, UDim2.fromOffset(0, 260), function(mode)
		return mode == "Run"
	end)
	HudMode.ObserveScale(gui, layOut)
	local context = Instance.new("InputContext")
	context.Name = "RunPad"
	context.Parent = gui
	padContext = context
	HudMode.Observe(function(mode)
		context.Enabled = mode == "Run"
	end)
	return frame
end

local function bindPad(spec: ActionSpec)
	local action = Instance.new("InputAction")
	action.Name = spec.Id
	local binding = Instance.new("InputBinding")
	binding.KeyCode = PAD_BUTTONS[spec.Id]
	binding.Parent = action
	action.Pressed:Connect(spec.OnActivated)
	action.Parent = padContext
end

-- Everything inside a button is sized as a share of it, because the button itself changes size
function RunActions.Add(spec: ActionSpec): Action
	local parent = build()
	local gui = parent.Parent :: ScreenGui
	local tone = Theme.Tones[spec.Tone]
	local button = Instance.new("TextButton")
	button.Name = spec.Id .. "Button"
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Text = ""
	button.Parent = parent
	Theme.StyleStudButton(button, tone.Top, tone.Bottom, nil, 20, 0.5)
	buttons[spec.Id] = button
	local scale = button:FindFirstChildOfClass("UIScale") :: UIScale

	Theme.CreateIcon(
		button,
		spec.Icon,
		UDim2.fromScale(0.7, 0.7),
		UDim2.fromScale(0.5, 0.4),
		Vector2.new(0.5, 0.5),
		4
	)
	UiKit.Text(button, {
		Name = "Title",
		Text = spec.Label,
		Size = UDim2.new(1, -4, 0.3, 0),
		Position = UDim2.new(0.5, 0, 1, -7),
		Anchor = Vector2.new(0.5, 1),
		Max = 21,
		Wrap = false,
		ZIndex = 5,
	})

	local cap = Instance.new("TextLabel")
	cap.Name = "KeyCap"
	cap.AnchorPoint = Vector2.new(0.5, 0.5)
	cap.Position = UDim2.fromScale(0.5, 0)
	cap.Size = UDim2.fromOffset(28, 25)
	cap.BackgroundColor3 = Color3.new(1, 1, 1)
	cap.BorderSizePixel = 0
	cap.Font = Theme.Fonts.Title
	cap.Text = spec.Key
	cap.TextColor3 = Theme.Palette.Ink
	cap.TextSize = 15
	cap.ZIndex = 9
	cap.Parent = button
	Theme.AddCorner(cap, 8)
	Theme.AddBorderStroke(cap, nil, 2.8)
	keyCaps[spec.Id] = cap

	local padKey = UiKit.PadKey(button, PAD_BUTTONS[spec.Id], PAD_KEY_SIZE)
	padKey.AnchorPoint = Vector2.new(0.5, 0.5)
	padKey.Position = UDim2.fromScale(0.5, 0)
	padKey.ZIndex = 9
	bindPad(spec)

	local clip = Instance.new("CanvasGroup")
	clip.Name = "Cooldown"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	clip.Visible = false
	clip.ZIndex = 7
	clip.Parent = button
	Theme.AddCorner(clip, 20)
	local cover = Instance.new("Frame")
	cover.AnchorPoint = Vector2.new(0, 1)
	cover.Position = UDim2.fromScale(0, 1)
	cover.BackgroundColor3 = Theme.Palette.Ink
	cover.BackgroundTransparency = 0.3
	cover.BorderSizePixel = 0
	cover.Parent = clip
	local countdown = UiKit.Text(clip, {
		Name = "Seconds",
		Text = "",
		Size = UDim2.fromScale(1, 0.6),
		Position = UDim2.fromScale(0.5, 0.46),
		Anchor = Vector2.new(0.5, 0.5),
		Max = 40,
	})

	button.Activated:Connect(spec.OnActivated)
	layOut(HudMode.GetScale(gui.AbsoluteSize), gui.AbsoluteSize)

	local wasCooling = false
	local shownSeconds = 0
	return {
		SetCooldown = function(remaining: number, total: number)
			local cooling = remaining > 0.02
			if cooling then
				cover.Size = UDim2.fromScale(1, math.clamp(remaining / total, 0, 1))
				local seconds = if total >= COUNTDOWN_FROM_SECONDS then math.ceil(remaining) else 0
				if seconds ~= shownSeconds then
					shownSeconds = seconds
					countdown.Text = if seconds > 0 then tostring(seconds) else ""
				end
			end
			if cooling == wasCooling then
				return
			end
			wasCooling = cooling
			clip.Visible = cooling
			if not cooling then
				scale.Scale = 1.16
				TweenService:Create(scale, READY_INFO, { Scale = 1 }):Play()
			end
		end,
	}
end

return table.freeze(RunActions)
