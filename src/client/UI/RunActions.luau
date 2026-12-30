--!strict
-- M16-04: the run's action buttons (TRAP, BAT, SLIDE, DASH). Pure helper (no Init/Start).
-- With a keyboard they sit in one row with key caps. On touch they wrap around Roblox's jump button.
-- Layout follows the Figma frames "Run / Desktop" and "Run / Phone".

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

export type ActionId = "Trap" | "Bat" | "Slide" | "Dash"

export type ActionSpec = {
	Id: ActionId,
	Label: string,
	Key: string,
	TopColor: Color3,
	BottomColor: Color3,
	OnActivated: () -> (),
}

export type Action = {
	-- Dark cover that drains away; the button pops when it is ready again
	SetCooldown: (remaining: number, total: number) -> (),
}

local BUTTON_SIZE = 74
local BUTTON_GAP = 14
local EDGE = 24
local ROW: { ActionId } = { "Trap", "Bat", "Slide", "Dash" }
-- Roblox's own jump button: small below 500 px on the short side
local SMALL_SCREEN = 500
local JUMP_SMALL = table.freeze({ Size = 70, Right = 25, Bottom = 20 })
local JUMP_BIG = table.freeze({ Size = 120, Right = 50, Bottom = 90 })
local TOUCH_GAP = 10
local TOUCH_SIZE_SMALL = 58

local holder: Frame? = nil
local buttons: { [string]: TextButton } = {}
local keyCaps: { [string]: TextLabel } = {}

local RunActions = {}

local function isTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function layOut()
	local frame = holder
	if not frame then
		return
	end
	local screen = frame.AbsoluteSize
	local touch = isTouch()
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

	if not touch then
		for index, id in ROW do
			local fromRight = #ROW - index
			place(id, EDGE + fromRight * (BUTTON_SIZE + BUTTON_GAP), EDGE, BUTTON_SIZE)
		end
		return
	end
	local small = math.min(screen.X, screen.Y) <= SMALL_SCREEN
	local jump = if small then JUMP_SMALL else JUMP_BIG
	local size = if small then TOUCH_SIZE_SMALL else BUTTON_SIZE
	local besideJump = jump.Right + jump.Size + TOUCH_GAP
	-- The two moves used all the time are closest to the thumb
	place("Dash", besideJump, jump.Bottom, size)
	place("Slide", jump.Right + (jump.Size - size) / 2, jump.Bottom + jump.Size + TOUCH_GAP, size)
	place("Bat", besideJump, jump.Bottom + size + TOUCH_GAP, size)
	place("Trap", besideJump + size + TOUCH_GAP, jump.Bottom, size)
end

local function build()
	if holder then
		return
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
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layOut)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layOut)
end

function RunActions.Add(spec: ActionSpec): Action
	build()
	local button = Instance.new("TextButton")
	button.Name = spec.Id .. "Button"
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Text = ""
	button.Parent = holder
	Theme.StyleStudButton(button, spec.TopColor, spec.BottomColor, nil, 20, 0.82)
	buttons[spec.Id] = button
	local scale = button:FindFirstChildOfClass("UIScale") :: UIScale

	local label = Instance.new("TextLabel")
	label.Name = "Title"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.52)
	label.Size = UDim2.new(1, -8, 0.36, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = spec.Label
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.ZIndex = 6
	label.Parent = button
	Theme.AddTextOutline(label, 3)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 21
	limit.Parent = label

	local cap = Instance.new("TextLabel")
	cap.Name = "KeyCap"
	cap.AnchorPoint = Vector2.new(0.5, 0.5)
	cap.Position = UDim2.new(0.5, 0, 0, 1)
	cap.Size = UDim2.fromOffset(26, 22)
	cap.BackgroundColor3 = Color3.new(1, 1, 1)
	cap.BorderSizePixel = 0
	cap.Font = Enum.Font.FredokaOne
	cap.Text = spec.Key
	cap.TextColor3 = Theme.Palette.OutlineBlack
	cap.TextSize = 14
	cap.ZIndex = 7
	cap.Parent = button
	Theme.AddCorner(cap, 8)
	Theme.AddBorderStroke(cap, nil, 2.6)
	keyCaps[spec.Id] = cap

	local clip = Instance.new("CanvasGroup")
	clip.Name = "Cooldown"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	clip.Visible = false
	clip.ZIndex = 5
	clip.Parent = button
	Theme.AddCorner(clip, 20)
	local cover = Instance.new("Frame")
	cover.AnchorPoint = Vector2.new(0, 1)
	cover.Position = UDim2.fromScale(0, 1)
	cover.BackgroundColor3 = Color3.new(0, 0, 0)
	cover.BackgroundTransparency = 0.4
	cover.BorderSizePixel = 0
	cover.Parent = clip

	button.Activated:Connect(function()
		spec.OnActivated()
	end)
	layOut()

	local wasCooling = false
	return {
		SetCooldown = function(remaining: number, total: number)
			local cooling = remaining > 0.02
			if cooling then
				cover.Size = UDim2.fromScale(1, math.clamp(remaining / total, 0, 1))
			end
			if cooling == wasCooling then
				return
			end
			wasCooling = cooling
			clip.Visible = cooling
			if not cooling then
				scale.Scale = 1.16
				TweenService:Create(
					scale,
					TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ Scale = 1 }
				):Play()
			end
		end,
	}
end

return table.freeze(RunActions)
