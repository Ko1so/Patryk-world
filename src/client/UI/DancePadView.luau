--!strict
-- M17-01: everything on screen around the dance pad (Order = 62). Moved out of HeistHudView.
--   - Next to a pad: one button that upgrades it
--   - While dancing: jump power, STOP, the upgrade, and x2 circles to hit for a double-power combo

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local SkyBiomeConfig = require(ConfigFolder:WaitForChild("SkyBiomeConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local SkyBiomeController = require(
	script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("SkyBiomeController") :: ModuleScript
)
local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)

type Circle = { Button: TextButton, Scale: UIScale, Timer: Frame }

local WHITE = Color3.new(1, 1, 1)
local PAD_RADIUS = 26
-- Texts and pad checks; only the circle moves every frame
local REFRESH_SECONDS = 0.1
local TRAIN_COOLDOWN_SECONDS = 0.34
-- The same button that uses the lobby's stations
local PAD_TRAIN_BUTTON = Enum.KeyCode.ButtonX
local PANEL_SIZE = Vector2.new(430, 142)
local PANEL_BOTTOM = 20
-- Circles stay clear of the side menus, the news at the top and the STOP panel
local CIRCLE_SPREAD = 0.18
local CIRCLE_SPREAD_LOW = 0.09
local CIRCLE_TOP = 0.24
local CIRCLE_BOTTOM = 0.48

local CIRCLE_SIZE = 128
local CIRCLE_SECONDS = 1.25
local CIRCLE_FIRST_DELAY = 1.15
local CIRCLE_MIN_INTERVAL = 2.15
local CIRCLE_MAX_INTERVAL = 3.35
local COMBO_SECONDS = 4.5
local POP_IN = TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local POP_OUT = TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.In)
local BURST_INFO = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local RISE_INFO = TweenInfo.new(0.65, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local FADE_INFO = TweenInfo.new(0.22)

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local rng = Random.new()

local screenGui: ScreenGui? = nil
local hudScale = 1
local nearSlide: HudMode.Slide? = nil
local nearButton: UiKit.Button? = nil
local panel: Frame? = nil
local powerPill: UiKit.Pill? = nil
local upgradeButton: UiKit.Button? = nil
local comboBar: UiKit.Bar? = nil
local circle: Circle? = nil

local circleShownAt = 0
local circleIsUp = false
local nextCircleAt = 0
local wasDancing = false
local lastTrainAt = 0
local nextRefreshAt = 0

local function fire(eventName: string)
	Remotes.GetEvent(eventName):FireServer()
end

local function readNumber(attribute: string, fallback: number): number
	local value = localPlayer:GetAttribute(attribute)
	return if typeof(value) == "number" then value else fallback
end

local function isDancing(): boolean
	return SkyBiomeController.IsDanceTraining()
		or localPlayer:GetAttribute("IsDanceTraining") == true
end

local function isNearPad(): boolean
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return false
	end
	for _, inst in CollectionService:GetTagged(Remotes.Tags.PlotTrainingPad) do
		local part = if inst:IsA("BasePart")
			then inst
			elseif inst:IsA("Model") then (inst.PrimaryPart or inst:FindFirstChildWhichIsA(
				"BasePart"
			))
			else nil
		if part and part.Parent and (part.Position - root.Position).Magnitude <= PAD_RADIUS then
			return true
		end
	end
	return false
end

local function hideCircle(instantly: boolean)
	circleIsUp = false
	local view = circle
	if not view then
		return
	end
	if instantly then
		view.Button.Visible = false
		return
	end
	local shrink = TweenService:Create(view.Scale, POP_OUT, { Scale = 0.05 })
	shrink.Completed:Once(function()
		if not circleIsUp then
			view.Button.Visible = false
		end
	end)
	shrink:Play()
end

local function showCircle(now: number)
	local view = circle
	if not view then
		return
	end
	circleIsUp = true
	circleShownAt = now
	local size = if screenGui then screenGui.AbsoluteSize else Vector2.new(1280, 720)
	local spread = if HudMode.IsLow(size) then CIRCLE_SPREAD_LOW else CIRCLE_SPREAD
	view.Button.Position = UDim2.fromScale(
		HudMode.GetLobbyCenter(size) + rng:NextNumber(-spread, spread),
		rng:NextNumber(CIRCLE_TOP, CIRCLE_BOTTOM)
	)
	view.Button.Visible = true
	view.Timer.Size = UDim2.fromScale(1, 1)
	view.Scale.Scale = 0.15 * hudScale
	TweenService:Create(view.Scale, POP_IN, { Scale = hudScale }):Play()
end

local function scheduleCircle(now: number)
	nextCircleAt = now + rng:NextNumber(CIRCLE_MIN_INTERVAL, CIRCLE_MAX_INTERVAL)
end

local function burstAt(position: UDim2)
	local gui = screenGui
	if not gui then
		return
	end
	local text = UiKit.Text(gui, {
		Name = "Burst",
		Text = "2x POWER!",
		Size = UDim2.fromOffset(280 * hudScale, 56 * hudScale),
		Position = position,
		Anchor = Vector2.new(0.5, 0.5),
		Color = Theme.Tones.Cyan.Top,
		Max = 46,
		ZIndex = 26,
	})
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = position
	ring.Size = UDim2.fromOffset(110 * hudScale, 110 * hudScale)
	ring.BackgroundColor3 = Theme.Tones.Cyan.Top
	ring.BackgroundTransparency = 0.35
	ring.BorderSizePixel = 0
	ring.ZIndex = 24
	ring.Parent = gui
	Theme.AddCorner(ring, 999)
	local ringStroke = Theme.AddBorderStroke(ring, WHITE, 4.5)
	TweenService:Create(ring, BURST_INFO, {
		Size = UDim2.fromOffset(230 * hudScale, 230 * hudScale),
		BackgroundTransparency = 1,
	}):Play()
	TweenService:Create(ringStroke, BURST_INFO, { Transparency = 1 }):Play()
	TweenService:Create(text, RISE_INFO, { Position = position - UDim2.fromScale(0, 0.08) }):Play()
	task.delay(0.55, function()
		TweenService:Create(text, FADE_INFO, { TextTransparency = 1 }):Play()
		local outline = text:FindFirstChildOfClass("UIStroke")
		if outline then
			TweenService:Create(outline, FADE_INFO, { Transparency = 1 }):Play()
		end
	end)
	task.delay(0.82, function()
		text:Destroy()
		ring:Destroy()
	end)
end

local function onCircleClicked()
	local view = circle
	if not view or not circleIsUp then
		return
	end
	hideCircle(true)
	scheduleCircle(os.clock())
	burstAt(view.Button.Position)
	fire(Remotes.EventNames.RequestDanceBoostClick)
end

local function buildCircle(gui: ScreenGui): Circle
	local button = Instance.new("TextButton")
	button.Name = "DoublePowerCircle"
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Size = UDim2.fromOffset(CIRCLE_SIZE, CIRCLE_SIZE)
	button.Text = ""
	button.AutoButtonColor = false
	button.BorderSizePixel = 0
	button.Visible = false
	button.ZIndex = 20
	button.Parent = gui
	Theme.AddCorner(button, CIRCLE_SIZE)
	Theme.AddGradient(button, Theme.Tones.Gold.Top, Theme.Tones.Gold.Bottom)
	Theme.AddBorderStroke(button, nil, 5)
	local scale = Instance.new("UIScale")
	scale.Parent = button

	local orb = Instance.new("Frame")
	orb.Name = "Orb"
	orb.AnchorPoint = Vector2.new(0.5, 0.5)
	orb.Position = UDim2.fromScale(0.5, 0.5)
	orb.Size = UDim2.new(1, -18, 1, -18)
	orb.BorderSizePixel = 0
	orb.ZIndex = 21
	orb.Parent = button
	Theme.AddCorner(orb, CIRCLE_SIZE)
	Theme.AddGradient(orb, Theme.Tones.Pink.Top, Theme.Tones.Purple.Bottom)
	Theme.AddBorderStroke(orb, nil, 3.6)
	Theme.AddBevel(orb, Theme.Tones.Purple.Lip, 8, 0.3)
	Theme.CreateIcon(
		orb,
		Theme.Assets.TapHand,
		UDim2.fromScale(0.76, 0.76),
		UDim2.fromScale(0.46, 0.48),
		Vector2.new(0.5, 0.5),
		23
	).Rotation =
		-6
	UiKit.Text(button, {
		Text = "x2",
		Size = UDim2.fromOffset(74, 50),
		Position = UDim2.new(1, 10, 1, 8),
		Anchor = Vector2.new(1, 1),
		Max = 46,
		ZIndex = 25,
	})

	local padKey = UiKit.PadKey(button, PAD_TRAIN_BUTTON, 46)
	padKey.AnchorPoint = Vector2.new(0.5, 0.5)
	padKey.Position = UDim2.fromScale(0.5, 0)
	padKey.ZIndex = 26

	local track = UiKit.Well(
		button,
		UDim2.fromOffset(100, 13),
		UDim2.new(0.5, 0, 1, 10),
		Vector2.new(0.5, 0),
		7
	)
	track.ZIndex = 22
	local timer = Instance.new("Frame")
	timer.Name = "TimeLeft"
	timer.BorderSizePixel = 0
	timer.BackgroundColor3 = Theme.Tones.Gold.Top
	timer.Size = UDim2.fromScale(1, 1)
	timer.ZIndex = 23
	timer.Parent = track
	Theme.AddCorner(timer, 7)
	button.Activated:Connect(onCircleClicked)
	return { Button = button, Scale = scale, Timer = timer }
end

local function buildPanel(gui: ScreenGui): (Frame, UIScale)
	local frame = Instance.new("Frame")
	frame.Name = "DancePanel"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -PANEL_BOTTOM)
	frame.Size = UDim2.fromOffset(PANEL_SIZE.X, PANEL_SIZE.Y)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	local pill = UiKit.Pill(frame, 40, nil, "Sneaker")
	pill.Instance.AnchorPoint = Vector2.new(0.5, 0)
	pill.Instance.Position = UDim2.new(0.5, 8, 0, 0)
	powerPill = pill
	UiKit.Button(frame, {
		Name = "StopButton",
		Text = "STOP",
		Tone = "Red",
		Size = UDim2.fromOffset(172, 84),
		Position = UDim2.new(0, 86, 1, -42),
		Anchor = Vector2.new(0.5, 0.5),
		Radius = 18,
		Max = 42,
		OnActivated = function()
			if SkyBiomeController.IsDanceTraining() then
				fire(Remotes.EventNames.RequestStopTraining)
			end
		end,
	})
	upgradeButton = UiKit.Button(frame, {
		Name = "UpgradeButton",
		Text = "",
		Icon = "Evolve",
		IconSize = 56,
		Tone = "Gold",
		Size = UDim2.new(1, -184, 0, 84),
		Position = UDim2.new(0.5, 92, 1, -42),
		Anchor = Vector2.new(0.5, 0.5),
		Radius = 18,
		Max = 23,
		OnActivated = function()
			fire(Remotes.EventNames.RequestUpgradeDancePad)
		end,
	})
	-- Above the panel while a combo runs
	local bar =
		UiKit.Bar(frame, UDim2.fromOffset(330, 34), UDim2.new(0.5, -165, 0, -44), "Cyan", 19)
	bar.Instance.Visible = false
	comboBar = bar
	return frame, scale
end

local function buildUi()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuDancePad"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 14
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	screenGui = gui
	janitor:Add(gui)

	local holder = Instance.new("Frame")
	holder.Name = "NearPad"
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.new(0.5, 0, 1, -18)
	holder.Size = UDim2.fromOffset(330, 60)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	local holderScale = Instance.new("UIScale")
	holderScale.Parent = holder
	nearButton = UiKit.Button(holder, {
		Name = "UpgradeButton",
		Text = "",
		Icon = "Evolve",
		IconSize = 46,
		Tone = "Gold",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(0.5, 0.5),
		Anchor = Vector2.new(0.5, 0.5),
		Radius = 16,
		Max = 20,
		OnActivated = function()
			fire(Remotes.EventNames.RequestUpgradeDancePad)
		end,
	})
	local slide = HudMode.CreateSlide(holder, UDim2.fromOffset(0, 140), function(mode)
		return mode == "Lobby"
	end, false)
	janitor:Add(slide.Destroy)
	nearSlide = slide

	local newPanel, panelScale = buildPanel(gui)
	panel = newPanel
	circle = buildCircle(gui)
	HudMode.ObserveScale(gui, function(scale, screen)
		hudScale = scale
		holderScale.Scale = scale
		panelScale.Scale = scale
		newPanel.Position = UDim2.new(HudMode.GetLobbyCenter(screen), 0, 1, -PANEL_BOTTOM * scale)
	end)
end

local function refreshUpgrade(button: UiKit.Button?, next: any, cash: number)
	if not button then
		return
	end
	if next then
		button.SetText(
			string.format(
				"UPGRADE PAD\n%s for %.3gx",
				PetMutationConfig.FormatCash(next.Cost),
				next.Multiplier
			)
		)
		button.SetTone(if cash >= next.Cost then "Gold" else "Grey")
	else
		button.SetText("PAD IS MAXED!")
		button.SetTone("Purple")
	end
end

-- Ten times a second: what is visible and what it says
local function refresh(dancing: boolean, launching: boolean)
	local padLevel = readNumber("DancePadLevel", 1)
	local cash = readNumber("PupuCash", 0)
	local current = SkyBiomeConfig.GetDancePadUpgrade(padLevel)
	local next = SkyBiomeConfig.GetNextDancePadUpgrade(padLevel)
	local hasEgg = EggConfig.IsValidRarity(localPlayer:GetAttribute("CarriedEggRarity"))
	local offersUpgrade = not dancing and not hasEgg and next ~= nil and isNearPad()
	if nearSlide then
		nearSlide.SetWanted(offersUpgrade)
	end
	if offersUpgrade then
		refreshUpgrade(nearButton, next, cash)
	end
	if panel then
		panel.Visible = dancing and not launching
	end
	if dancing then
		refreshUpgrade(upgradeButton, next, cash)
		local party = readNumber("DancePartyBonusPct", 0)
		if powerPill then
			powerPill.Label.Text = string.format(
				"POWER %s  %.3gx%s",
				PetMutationConfig.FormatNumber(
					readNumber("JumpPower", SkyBiomeConfig.StartingJumpPower)
				),
				current.Multiplier,
				if party > 0 then string.format("  PARTY +%d%%", party) else ""
			)
		end
	end
	local comboActive, comboLeft, combo = SkyBiomeController.GetDanceOverdriveState()
	if comboBar then
		comboBar.Instance.Visible = comboActive
		if comboActive then
			comboBar.Set(
				comboLeft / COMBO_SECONDS,
				if combo > 1 then string.format("2x POWER!  COMBO %d", combo) else "2x POWER!"
			)
		end
	end
end

local function stepCircle(now: number, canShow: boolean)
	if not canShow then
		wasDancing = false
		if circleIsUp then
			hideCircle(true)
		end
		return
	end
	if not wasDancing then
		wasDancing = true
		nextCircleAt = now + CIRCLE_FIRST_DELAY
	end
	local view = circle
	if not circleIsUp or not view then
		if now >= nextCircleAt then
			showCircle(now)
		end
		return
	end
	local age = now - circleShownAt
	if age >= CIRCLE_SECONDS then
		hideCircle(false)
		scheduleCircle(now)
		return
	end
	local left = 1 - age / CIRCLE_SECONDS
	view.Timer.Size = UDim2.fromScale(left, 1)
	view.Timer.BackgroundColor3 = if left < 0.35 then Theme.Tones.Red.Top else Theme.Tones.Gold.Top
	if age > POP_IN.Time then
		view.Scale.Scale = hudScale * (1 + 0.06 * math.sin(age * 16))
	end
end

local function step()
	local now = os.clock()
	local dancing = isDancing()
	local launching = SkyBiomeController.IsSpaceLaunching()
	local onPad = dancing or localPlayer:GetAttribute("OnVipDancePad") == true
	stepCircle(now, onPad and not launching and HudMode.Get() == "Lobby")
	if now >= nextRefreshAt then
		nextRefreshAt = now + REFRESH_SECONDS
		refresh(dancing, launching)
	end
end

local DancePadView = {
	Order = 62,
}

function DancePadView.Start()
	if not Workspace:FindFirstChild("World") then
		return
	end
	buildUi()
	janitor:Add(
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			local isPad = input.KeyCode == PAD_TRAIN_BUTTON
			if
				gameProcessed
				or not (isPad or input.KeyCode == Enum.KeyCode.E)
				or UserInputService:GetFocusedTextBox()
			then
				return
			end
			-- A gamepad has no pointer to hit the circle with
			if isPad and circleIsUp then
				onCircleClicked()
				return
			end
			local now = os.clock()
			if
				now - lastTrainAt >= TRAIN_COOLDOWN_SECONDS and SkyBiomeController.IsDanceTraining()
			then
				lastTrainAt = now
				fire(Remotes.EventNames.RequestTrainPower)
			end
		end)
	)
	janitor:Add(RunService.RenderStepped:Connect(step))
end

function DancePadView.Cleanup()
	janitor:Cleanup()
	screenGui = nil
end

return table.freeze(DancePadView)
