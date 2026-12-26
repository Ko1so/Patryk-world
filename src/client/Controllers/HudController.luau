--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local ConfigFolder = Shared:WaitForChild("Config")
local BiomeConfig = require(ConfigFolder:WaitForChild("BiomeConfig") :: ModuleScript)
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local GadgetsData = require(DataFolder:WaitForChild("Gadgets") :: ModuleScript)
local WorldsData = require(DataFolder:WaitForChild("Worlds") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local UIFolder = ClientRoot:WaitForChild("UI")
local ToastView = require(UIFolder:WaitForChild("ToastView") :: ModuleScript)
local StateController = require(script.Parent:WaitForChild("StateController") :: ModuleScript)

local localPlayer = Players.LocalPlayer

local COIN_POP_UP = TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local COIN_POP_DOWN = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local STATE_LABELS: { [Types.PlayerGameState]: string } = {
	Lobby = "LOBBY",
	Parkour = "PARKOUR",
	BossFight = "BOSS FIGHT",
	BossRush = "BOSS RUSH",
}

local screenGui: ScreenGui? = nil
local hudRoot: Frame? = nil
local hudScale: UIScale? = nil
local toastView: ToastView.ToastViewInstance? = nil

-- Cached UI references (zero hot-path FindFirstChild calls)
local coinValueLabel: TextLabel? = nil
local coinCardScale: UIScale? = nil
local kapValueLabel: TextLabel? = nil
local kapCardScale: UIScale? = nil
local kapNotifyDot: Frame? = nil
local stateBadgeLabel: TextLabel? = nil
local stateBadgeStroke: UIStroke? = nil
local timerFrame: Frame? = nil
local timerValueLabel: TextLabel? = nil
local aimToggleButton: TextButton? = nil
local aimToggleStroke: UIStroke? = nil
local lobbyButton: TextButton? = nil
local lobbyButtonStroke: UIStroke? = nil
local audioMuteButton: TextButton? = nil
local audioMuteStroke: UIStroke? = nil
local gadgetButton: TextButton? = nil
local gadgetStroke: UIStroke? = nil
local gadgetBadgeLabel: TextLabel? = nil
local gadgetNameLabel: TextLabel? = nil
local gadgetHintLabel: TextLabel? = nil

local requestTeleportRemote: RemoteEvent? = nil
local requestUseGadgetRemote: RemoteEvent? = nil
local audioMuteCallback: (() -> ())? = nil
local kapustochkaClickCallback: (() -> ())? = nil

local lastDisplayedCoins = -1
local lastDisplayedKapustochka = -1
local lastTeleportClickAt = 0
local lastGadgetClickAt = 0
local activeRunStartTime: number? = nil

local timerConnection: RBXScriptConnection? = nil
local viewportConnection: RBXScriptConnection? = nil
local connections: { RBXScriptConnection } = {}
local unsubscribeState: (() -> ())? = nil
local unsubscribeToast: (() -> ())? = nil

local function formatCoins(amount: number): string
	local rounded = math.max(0, math.floor(amount))
	local str = tostring(rounded)
	local formatted = str
	while true do
		local nextStr, count = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1 %2")
		formatted = nextStr
		if count == 0 then
			break
		end
	end
	return formatted
end

local function formatTimer(elapsedSeconds: number): string
	local clamped = math.max(0, elapsedSeconds)
	local minutes = math.floor(clamped / 60)
	local seconds = math.floor(clamped % 60)
	local centiseconds = math.floor((clamped - math.floor(clamped)) * 100)
	return string.format("%02d:%02d.%02d", minutes, seconds, centiseconds)
end

local function createCorner(parent: Instance, radius: UDim): UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = parent
	return corner
end

local function createStroke(parent: Instance, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

local function applyLayoutForViewport(viewportSize: Vector2, isTouch: boolean)
	local isCompact = isTouch
		or (viewportSize.X > 0 and viewportSize.X < UIConfig.Layout.MobileBreakpointWidth)

	-- Keep ActiveGadgetButton strictly clear of left mobile thumbstick & right bottom Jump button
	if gadgetButton then
		if isCompact then
			gadgetButton.Position = UDim2.new(0.5, 0, 1, -14)
			gadgetButton.Size = UDim2.fromOffset(196, 54)
		else
			gadgetButton.Position = UDim2.new(0.5, 0, 1, -18)
			gadgetButton.Size = UDim2.fromOffset(232, 62)
		end
	end
end

local function applyScaleToRoot(scale: number)
	local clamped = math.clamp(scale, 0.5, 1.25)
	if hudScale then
		hudScale.Scale = clamped
	end
	if hudRoot then
		local inv = 1 / clamped
		hudRoot.Size = UDim2.fromScale(inv, inv)
	end
end

local function updateResponsiveScale()
	if not hudScale then
		return
	end

	local camera = workspace.CurrentCamera
	if not camera then
		return
	end

	local width = camera.ViewportSize.X
	local height = camera.ViewportSize.Y
	local isTouch = UserInputService.TouchEnabled
	local scale = UIConfig.Layout.DesktopScale
	if width > 0 and (width < 720 or height < 410) then
		scale = 0.72
	elseif width > 0 and (width < UIConfig.Layout.MobileBreakpointWidth or height < 520) then
		scale = 0.82
	elseif width > 0 and (width < 1150 or (isTouch and width < 1280)) then
		scale = 0.90
	end

	applyScaleToRoot(scale)
	applyLayoutForViewport(camera.ViewportSize, isTouch)
end

local function stopTimerLoop()
	if timerConnection then
		timerConnection:Disconnect()
		timerConnection = nil
	end
end

local function startTimerLoop()
	if timerConnection then
		return
	end

	timerConnection = RunService.RenderStepped:Connect(function()
		local startAt = activeRunStartTime
		if startAt == nil or not timerValueLabel then
			return
		end
		timerValueLabel.Text = formatTimer(os.clock() - startAt)
	end)
end

local function playCoinPop()
	if not coinCardScale then
		return
	end

	local upTween = TweenService:Create(coinCardScale, COIN_POP_UP, { Scale = 1.09 })
	local downTween = TweenService:Create(coinCardScale, COIN_POP_DOWN, { Scale = 1.0 })
	upTween.Completed:Once(function()
		downTween:Play()
	end)
	upTween:Play()
end

local function playKapustochkaPop()
	if not kapCardScale then
		return
	end

	local upTween = TweenService:Create(kapCardScale, COIN_POP_UP, { Scale = 1.12 })
	local downTween = TweenService:Create(kapCardScale, COIN_POP_DOWN, { Scale = 1.0 })
	upTween.Completed:Once(function()
		downTween:Play()
	end)
	upTween:Play()
end

local function getLocationText(gameState: StateController.ClientGameState): string
	local stateLabel = STATE_LABELS[gameState.State] or string.upper(gameState.State)
	local prefix = if gameState.MockEnabled then "[MOCK] " else ""

	if gameState.State == "Lobby" then
		return prefix .. "LOBBY"
	end

	local biomeDef = BiomeConfig.GetById(gameState.WorldId)
	local worldDef = WorldsData.GetById(gameState.WorldId)
	local worldTag = if biomeDef
		then string.upper(biomeDef.DisplayName)
		elseif worldDef then string.upper(worldDef.Id)
		else string.upper(gameState.WorldId)
	return string.format("%s%s • %s", prefix, worldTag, stateLabel)
end

local function renderSnapshot(snapshot: StateController.StateSnapshot)
	local profile = snapshot.Profile
	local gameState = snapshot.GameState

	-- Coins
	if coinValueLabel then
		coinValueLabel.Text = formatCoins(profile.Coins)
		if lastDisplayedCoins >= 0 and profile.Coins > lastDisplayedCoins then
			playCoinPop()
		end
		lastDisplayedCoins = profile.Coins
	end

	-- State / World pill
	if stateBadgeLabel and stateBadgeStroke then
		stateBadgeLabel.Text = getLocationText(gameState)
		if gameState.State == "BossFight" or gameState.State == "BossRush" then
			stateBadgeStroke.Color = UIConfig.Colors.AccentRed
		elseif gameState.State == "Parkour" then
			stateBadgeStroke.Color = UIConfig.Colors.AccentCyan
		else
			stateBadgeStroke.Color = UIConfig.Colors.PanelStroke
		end
	end

	-- Speedrun timer (visible only during Parkour)
	if timerFrame and timerValueLabel then
		local showTimer = gameState.State == "Parkour" and gameState.RunStartTime ~= nil
		timerFrame.Visible = showTimer
		if showTimer then
			activeRunStartTime = gameState.RunStartTime
			timerValueLabel.Text = formatTimer(os.clock() - (gameState.RunStartTime :: number))
			startTimerLoop()
		else
			activeRunStartTime = nil
			stopTimerLoop()
		end
	end

	-- Aim mode toggle
	if aimToggleButton and aimToggleStroke then
		if gameState.AimMode == "Auto" then
			aimToggleButton.Text = "AUTO AIM"
			aimToggleButton.BackgroundColor3 = UIConfig.Colors.PanelBgLight
			aimToggleButton.TextColor3 = UIConfig.Colors.AccentCyan
			aimToggleStroke.Color = UIConfig.Colors.AccentCyan
		else
			aimToggleButton.Text = "FREE AIM"
			aimToggleButton.BackgroundColor3 = UIConfig.Colors.PanelBgLight
			aimToggleButton.TextColor3 = UIConfig.Colors.AccentPurple
			aimToggleStroke.Color = UIConfig.Colors.AccentPurple
		end
	end

	-- Lobby quick button
	if lobbyButton and lobbyButtonStroke then
		local inLobby = gameState.State == "Lobby"
		if inLobby then
			lobbyButton.Text = "LOBBY"
			lobbyButton.BackgroundColor3 = UIConfig.Colors.PanelBgDark
			lobbyButton.TextColor3 = UIConfig.Colors.TextMuted
			lobbyButtonStroke.Color = UIConfig.Colors.PanelStroke
		else
			lobbyButton.Text = "↩ LOBBY"
			lobbyButton.BackgroundColor3 = UIConfig.Colors.PanelBgLight
			lobbyButton.TextColor3 = UIConfig.Colors.AccentGold
			lobbyButtonStroke.Color = UIConfig.Colors.AccentGold
		end
	end

	-- Active gadget slot
	if
		gadgetButton
		and gadgetStroke
		and gadgetBadgeLabel
		and gadgetNameLabel
		and gadgetHintLabel
	then
		local activeId = gameState.ActiveGadget
		local touchHint = if UserInputService.TouchEnabled then "TAP TO USE" else "[E] USE"

		if activeId then
			local visual = UIConfig.GadgetVisuals[activeId]
			local def = GadgetsData.GetById(activeId)
			local accent = if visual then visual.AccentColor else UIConfig.Colors.AccentOrange

			gadgetButton.BackgroundColor3 = UIConfig.Colors.PanelBgLight
			gadgetStroke.Color = accent
			gadgetBadgeLabel.BackgroundColor3 = accent
			gadgetBadgeLabel.Text = if visual then visual.BadgeText else "★"
			gadgetBadgeLabel.TextColor3 = UIConfig.Colors.TextDark
			gadgetNameLabel.Text = if visual
				then visual.ShortLabel
				elseif def then def.DisplayName
				else activeId
			gadgetNameLabel.TextColor3 = UIConfig.Colors.TextPrimary
			gadgetHintLabel.Text = touchHint
			gadgetHintLabel.TextColor3 = accent
		else
			gadgetButton.BackgroundColor3 = UIConfig.Colors.PanelBg
			gadgetStroke.Color = UIConfig.Colors.PanelStroke
			gadgetBadgeLabel.BackgroundColor3 = UIConfig.Colors.PanelBgDark
			gadgetBadgeLabel.Text = "—"
			gadgetBadgeLabel.TextColor3 = UIConfig.Colors.TextMuted
			gadgetNameLabel.Text = "No Gadget"
			gadgetNameLabel.TextColor3 = UIConfig.Colors.TextMuted
			gadgetHintLabel.Text = "Grab an ItemBox"
			gadgetHintLabel.TextColor3 = UIConfig.Colors.TextMuted
		end
	end
end

local function handleLobbyButtonActivated()
	local now = os.clock()
	if now - lastTeleportClickAt < Config.TeleportCooldownSeconds then
		return
	end
	lastTeleportClickAt = now

	local gameState = StateController.GetGameState()
	if gameState.MockEnabled then
		if gameState.State == "Lobby" then
			StateController.UpdateMockState({
				State = "Parkour",
				WorldId = "World1",
				ActiveGadget = "TurboBoost",
				ResetRunTimer = true,
			})
			StateController.PushLocalToast("Info", "Mock: Entered World 1 Parkour")
		else
			StateController.UpdateMockState({
				State = "Lobby",
				WorldId = "Lobby",
				ClearGadget = true,
			})
			StateController.PushLocalToast("Info", "Mock: Returned to Lobby")
		end
		return
	end

	if gameState.State == "Lobby" then
		StateController.PushLocalToast("Info", "Already in Lobby.")
		return
	end

	if requestTeleportRemote then
		local payload: Types.TeleportPayload = {
			Destination = "Lobby",
		}
		requestTeleportRemote:FireServer(payload)
	end
end

local function handleUseGadgetActivated()
	local now = os.clock()
	if now - lastGadgetClickAt < Config.DefaultActionCooldownSeconds then
		return
	end
	lastGadgetClickAt = now

	local gameState = StateController.GetGameState()
	if not gameState.ActiveGadget then
		return
	end

	if gameState.MockEnabled then
		local def = GadgetsData.GetById(gameState.ActiveGadget)
		local name = if def then def.DisplayName else gameState.ActiveGadget
		StateController.UpdateMockState({ ClearGadget = true })
		StateController.PushLocalToast("Reward", string.format("Mock: Used %s!", name))
		return
	end

	if requestUseGadgetRemote then
		local payload: Types.UseGadgetPayload = {}
		requestUseGadgetRemote:FireServer(payload)
	end
end

local function handleAimToggleActivated()
	local nextMode = StateController.ToggleAimMode()
	local label = if nextMode == "Auto" then "Auto-Aim" else "Free Aim"
	StateController.PushLocalToast("Info", string.format("Aim Mode: %s", label))
end

local function buildHud()
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	local existing = playerGui:FindFirstChild("MainHud")
	if existing then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "MainHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = UIConfig.Layout.HudDisplayOrder
	gui.Parent = playerGui
	screenGui = gui

	local rootFrame = Instance.new("Frame")
	rootFrame.Name = "HudRoot"
	rootFrame.Size = UDim2.fromScale(1, 1)
	rootFrame.BackgroundTransparency = 1
	rootFrame.BorderSizePixel = 0
	rootFrame.Parent = gui
	hudRoot = rootFrame

	local scaleObj = Instance.new("UIScale")
	scaleObj.Name = "HudScale"
	scaleObj.Scale = UIConfig.Layout.DesktopScale
	scaleObj.Parent = rootFrame
	hudScale = scaleObj

	local pad = UIConfig.Layout.HudEdgePadding

	-- 1) Top-Left: Coins + Kapustochka pill + State badge
	local topLeft = Instance.new("Frame")
	topLeft.Name = "TopLeftCluster"
	topLeft.Position = UDim2.fromOffset(pad, pad)
	topLeft.Size = UDim2.fromOffset(312, 96)
	topLeft.BackgroundTransparency = 1
	topLeft.Parent = rootFrame

	local topLeftLayout = Instance.new("UIListLayout")
	topLeftLayout.FillDirection = Enum.FillDirection.Vertical
	topLeftLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	topLeftLayout.Padding = UDim.new(0, 8)
	topLeftLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topLeftLayout.Parent = topLeft

	local currencyRow = Instance.new("Frame")
	currencyRow.Name = "CurrencyRow"
	currencyRow.Size = UDim2.fromOffset(308, 46)
	currencyRow.BackgroundTransparency = 1
	currencyRow.LayoutOrder = 1
	currencyRow.Parent = topLeft

	local currencyLayout = Instance.new("UIListLayout")
	currencyLayout.FillDirection = Enum.FillDirection.Horizontal
	currencyLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	currencyLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	currencyLayout.Padding = UDim.new(0, 8)
	currencyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	currencyLayout.Parent = currencyRow

	local coinCard = Instance.new("Frame")
	coinCard.Name = "CoinCard"
	coinCard.Size = UDim2.fromOffset(176, 46)
	coinCard.BackgroundColor3 = UIConfig.Colors.PanelBg
	coinCard.BackgroundTransparency = 0.08
	coinCard.BorderSizePixel = 0
	coinCard.LayoutOrder = 1
	coinCard.Parent = currencyRow
	createCorner(coinCard, UIConfig.CornerRadius.Large)
	createStroke(coinCard, UIConfig.Colors.AccentGold, UIConfig.StrokeThickness.Medium)

	local cScale = Instance.new("UIScale")
	cScale.Scale = 1
	cScale.Parent = coinCard
	coinCardScale = cScale

	local coinIcon = Instance.new("TextLabel")
	coinIcon.Name = "CoinIcon"
	coinIcon.AnchorPoint = Vector2.new(0, 0.5)
	coinIcon.Position = UDim2.new(0, 10, 0.5, 0)
	coinIcon.Size = UDim2.fromOffset(28, 28)
	coinIcon.BackgroundColor3 = UIConfig.Colors.AccentGold
	coinIcon.Font = UIConfig.Fonts.Title
	coinIcon.Text = "C"
	coinIcon.TextColor3 = UIConfig.Colors.TextDark
	coinIcon.TextSize = 18
	coinIcon.Parent = coinCard
	createCorner(coinIcon, UIConfig.CornerRadius.Pill)
	createStroke(coinIcon, UIConfig.Colors.AccentGoldDark, UIConfig.StrokeThickness.Thin)

	local coinValue = Instance.new("TextLabel")
	coinValue.Name = "CoinValue"
	coinValue.Position = UDim2.fromOffset(48, 0)
	coinValue.Size = UDim2.new(1, -56, 1, 0)
	coinValue.BackgroundTransparency = 1
	coinValue.Font = UIConfig.Fonts.Title
	coinValue.Text = "0"
	coinValue.TextColor3 = UIConfig.Colors.AccentGold
	coinValue.TextSize = 24
	coinValue.TextXAlignment = Enum.TextXAlignment.Left
	coinValue.Parent = coinCard
	coinValueLabel = coinValue

	local kapCard = Instance.new("TextButton")
	kapCard.Name = "KapustochkaCard"
	kapCard.Size = UDim2.fromOffset(96, 46)
	kapCard.BackgroundColor3 = UIConfig.Colors.PanelBg
	kapCard.BackgroundTransparency = 0.08
	kapCard.AutoButtonColor = true
	kapCard.Text = ""
	kapCard.BorderSizePixel = 0
	kapCard.LayoutOrder = 2
	kapCard.Parent = currencyRow
	createCorner(kapCard, UIConfig.CornerRadius.Large)
	createStroke(kapCard, UIConfig.Colors.AccentGreen, UIConfig.StrokeThickness.Medium)

	local kScale = Instance.new("UIScale")
	kScale.Scale = 1
	kScale.Parent = kapCard
	kapCardScale = kScale

	local kapIcon = Instance.new("TextLabel")
	kapIcon.Name = "KapIcon"
	kapIcon.AnchorPoint = Vector2.new(0, 0.5)
	kapIcon.Position = UDim2.new(0, 9, 0.5, 0)
	kapIcon.Size = UDim2.fromOffset(28, 28)
	kapIcon.BackgroundColor3 = UIConfig.Colors.AccentGreen
	kapIcon.Font = UIConfig.Fonts.Title
	kapIcon.Text = "K"
	kapIcon.TextColor3 = UIConfig.Colors.TextDark
	kapIcon.TextSize = 17
	kapIcon.Parent = kapCard
	createCorner(kapIcon, UIConfig.CornerRadius.Pill)

	local kapVal = Instance.new("TextLabel")
	kapVal.Name = "KapValue"
	kapVal.Position = UDim2.fromOffset(44, 0)
	kapVal.Size = UDim2.new(1, -50, 1, 0)
	kapVal.BackgroundTransparency = 1
	kapVal.Font = UIConfig.Fonts.Title
	kapVal.Text = "0"
	kapVal.TextColor3 = UIConfig.Colors.AccentGreen
	kapVal.TextSize = 22
	kapVal.TextXAlignment = Enum.TextXAlignment.Left
	kapVal.Parent = kapCard
	kapValueLabel = kapVal

	local kDot = Instance.new("Frame")
	kDot.Name = "KapNotifyDot"
	kDot.AnchorPoint = Vector2.new(0.5, 0.5)
	kDot.Position = UDim2.new(1, -4, 0, 4)
	kDot.Size = UDim2.fromOffset(12, 12)
	kDot.BackgroundColor3 = UIConfig.Colors.AccentGold
	kDot.BorderSizePixel = 0
	kDot.Visible = false
	kDot.Parent = kapCard
	createCorner(kDot, UIConfig.CornerRadius.Pill)
	kapNotifyDot = kDot

	table.insert(
		connections,
		kapCard.Activated:Connect(function()
			if kapustochkaClickCallback then
				kapustochkaClickCallback()
			end
		end)
	)

	local stateBadge = Instance.new("Frame")
	stateBadge.Name = "StateBadge"
	stateBadge.Size = UDim2.fromOffset(268, 28)
	stateBadge.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	stateBadge.BackgroundTransparency = 0.15
	stateBadge.BorderSizePixel = 0
	stateBadge.LayoutOrder = 2
	stateBadge.Parent = topLeft
	createCorner(stateBadge, UIConfig.CornerRadius.Small)
	stateBadgeStroke =
		createStroke(stateBadge, UIConfig.Colors.PanelStroke, UIConfig.StrokeThickness.Thin)

	local stateLabel = Instance.new("TextLabel")
	stateLabel.Name = "StateText"
	stateLabel.Position = UDim2.fromOffset(6, 0)
	stateLabel.Size = UDim2.new(1, -12, 1, 0)
	stateLabel.BackgroundTransparency = 1
	stateLabel.Font = UIConfig.Fonts.Heading
	stateLabel.Text = "LOBBY"
	stateLabel.TextColor3 = UIConfig.Colors.TextSecondary
	stateLabel.TextSize = 12
	stateLabel.TextTruncate = Enum.TextTruncate.AtEnd
	stateLabel.Parent = stateBadge
	stateBadgeLabel = stateLabel

	-- 2) Top-Center: Speedrun Timer (visible in Parkour state)
	local timer = Instance.new("Frame")
	timer.Name = "SpeedrunTimer"
	timer.AnchorPoint = Vector2.new(0.5, 0)
	timer.Position = UDim2.new(0.5, 0, 0, pad)
	timer.Size = UDim2.fromOffset(176, 44)
	timer.BackgroundColor3 = UIConfig.Colors.PanelBg
	timer.BackgroundTransparency = 0.08
	timer.BorderSizePixel = 0
	timer.Visible = false
	timer.Parent = rootFrame
	createCorner(timer, UIConfig.CornerRadius.Large)
	createStroke(timer, UIConfig.Colors.AccentCyan, UIConfig.StrokeThickness.Medium)
	timerFrame = timer

	local timerVal = Instance.new("TextLabel")
	timerVal.Name = "TimerValue"
	timerVal.Size = UDim2.fromScale(1, 1)
	timerVal.BackgroundTransparency = 1
	timerVal.Font = UIConfig.Fonts.Mono
	timerVal.Text = "00:00.00"
	timerVal.TextColor3 = UIConfig.Colors.TextPrimary
	timerVal.TextSize = 22
	timerVal.Parent = timer
	timerValueLabel = timerVal

	-- 3) Top-Right: Gear (attached by Shop), Aim Mode Toggle, Lobby Quick Button, Audio Mute Toggle
	local topRight = Instance.new("Frame")
	topRight.Name = "TopRightCluster"
	topRight.AnchorPoint = Vector2.new(1, 0)
	topRight.Position = UDim2.new(1, -pad, 0, pad)
	topRight.Size = UDim2.fromOffset(0, 44)
	topRight.AutomaticSize = Enum.AutomaticSize.X
	topRight.BackgroundTransparency = 1
	topRight.Parent = rootFrame

	local topRightLayout = Instance.new("UIListLayout")
	topRightLayout.FillDirection = Enum.FillDirection.Horizontal
	topRightLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	topRightLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topRightLayout.Padding = UDim.new(0, 8)
	topRightLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topRightLayout.Parent = topRight

	local aimBtn = Instance.new("TextButton")
	aimBtn.Name = "AimModeToggle"
	aimBtn.Size = UDim2.fromOffset(102, 42)
	aimBtn.BackgroundColor3 = UIConfig.Colors.PanelBgLight
	aimBtn.BackgroundTransparency = 0.08
	aimBtn.AutoButtonColor = true
	aimBtn.Font = UIConfig.Fonts.Heading
	aimBtn.Text = "AUTO AIM"
	aimBtn.TextColor3 = UIConfig.Colors.AccentCyan
	aimBtn.TextSize = 13
	aimBtn.LayoutOrder = 1
	aimBtn.Parent = topRight
	createCorner(aimBtn, UIConfig.CornerRadius.Medium)
	aimToggleStroke =
		createStroke(aimBtn, UIConfig.Colors.AccentCyan, UIConfig.StrokeThickness.Medium)
	aimToggleButton = aimBtn

	local lobbyBtn = Instance.new("TextButton")
	lobbyBtn.Name = "LobbyQuickButton"
	lobbyBtn.Size = UDim2.fromOffset(88, 42)
	lobbyBtn.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	lobbyBtn.BackgroundTransparency = 0.08
	lobbyBtn.AutoButtonColor = true
	lobbyBtn.Font = UIConfig.Fonts.Heading
	lobbyBtn.Text = "LOBBY"
	lobbyBtn.TextColor3 = UIConfig.Colors.TextMuted
	lobbyBtn.TextSize = 13
	lobbyBtn.LayoutOrder = 2
	lobbyBtn.Parent = topRight
	createCorner(lobbyBtn, UIConfig.CornerRadius.Medium)
	lobbyButtonStroke =
		createStroke(lobbyBtn, UIConfig.Colors.PanelStroke, UIConfig.StrokeThickness.Medium)
	lobbyButton = lobbyBtn

	local muteBtn = Instance.new("TextButton")
	muteBtn.Name = "AudioMuteButton"
	muteBtn.Size = UDim2.fromOffset(70, 42)
	muteBtn.BackgroundColor3 = UIConfig.Colors.PanelBgLight
	muteBtn.BackgroundTransparency = 0.08
	muteBtn.AutoButtonColor = true
	muteBtn.Font = UIConfig.Fonts.Heading
	muteBtn.Text = "♪ ON"
	muteBtn.TextColor3 = UIConfig.Colors.AccentGreen
	muteBtn.TextSize = 13
	muteBtn.LayoutOrder = 3
	muteBtn.Parent = topRight
	createCorner(muteBtn, UIConfig.CornerRadius.Medium)
	audioMuteStroke =
		createStroke(muteBtn, UIConfig.Colors.AccentGreen, UIConfig.StrokeThickness.Medium)
	audioMuteButton = muteBtn

	-- 4) Bottom-Center: Active Gadget Slot + Touch Button (clear of mobile thumbstick & jump button)
	local gadgetBtn = Instance.new("TextButton")
	gadgetBtn.Name = "ActiveGadgetButton"
	gadgetBtn.AnchorPoint = Vector2.new(0.5, 1)
	gadgetBtn.Position = UDim2.new(0.5, 0, 1, -18)
	gadgetBtn.Size = UDim2.fromOffset(232, 62)
	gadgetBtn.BackgroundColor3 = UIConfig.Colors.PanelBg
	gadgetBtn.BackgroundTransparency = 0.08
	gadgetBtn.AutoButtonColor = true
	gadgetBtn.Text = ""
	gadgetBtn.Parent = rootFrame
	createCorner(gadgetBtn, UIConfig.CornerRadius.Large)
	gadgetStroke =
		createStroke(gadgetBtn, UIConfig.Colors.PanelStroke, UIConfig.StrokeThickness.Medium)
	gadgetButton = gadgetBtn

	local gBadge = Instance.new("TextLabel")
	gBadge.Name = "GadgetBadge"
	gBadge.AnchorPoint = Vector2.new(0, 0.5)
	gBadge.Position = UDim2.new(0, 10, 0.5, 0)
	gBadge.Size = UDim2.fromOffset(42, 42)
	gBadge.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	gBadge.Font = UIConfig.Fonts.Title
	gBadge.Text = "—"
	gBadge.TextColor3 = UIConfig.Colors.TextMuted
	gBadge.TextSize = 22
	gBadge.Parent = gadgetBtn
	createCorner(gBadge, UIConfig.CornerRadius.Medium)
	gadgetBadgeLabel = gBadge

	local gName = Instance.new("TextLabel")
	gName.Name = "GadgetName"
	gName.Position = UDim2.fromOffset(62, 10)
	gName.Size = UDim2.new(1, -72, 0, 22)
	gName.BackgroundTransparency = 1
	gName.Font = UIConfig.Fonts.Heading
	gName.Text = "No Gadget"
	gName.TextColor3 = UIConfig.Colors.TextMuted
	gName.TextSize = 15
	gName.TextXAlignment = Enum.TextXAlignment.Left
	gName.Parent = gadgetBtn
	gadgetNameLabel = gName

	local gHint = Instance.new("TextLabel")
	gHint.Name = "GadgetHint"
	gHint.Position = UDim2.fromOffset(62, 34)
	gHint.Size = UDim2.new(1, -72, 0, 18)
	gHint.BackgroundTransparency = 1
	gHint.Font = UIConfig.Fonts.Body
	gHint.Text = "Grab an ItemBox"
	gHint.TextColor3 = UIConfig.Colors.TextMuted
	gHint.TextSize = 12
	gHint.TextXAlignment = Enum.TextXAlignment.Left
	gHint.Parent = gadgetBtn
	gadgetHintLabel = gHint

	-- 5) Toast notification stack
	toastView = ToastView.new(rootFrame)

	-- Wire button interactions
	table.insert(connections, aimBtn.Activated:Connect(handleAimToggleActivated))
	table.insert(connections, lobbyBtn.Activated:Connect(handleLobbyButtonActivated))
	table.insert(connections, gadgetBtn.Activated:Connect(handleUseGadgetActivated))
	table.insert(
		connections,
		muteBtn.Activated:Connect(function()
			if audioMuteCallback then
				audioMuteCallback()
			end
		end)
	)

	-- Responsive viewport scaling
	local function bindCameraViewport()
		if viewportConnection then
			viewportConnection:Disconnect()
			viewportConnection = nil
		end
		local camera = workspace.CurrentCamera
		if camera then
			viewportConnection =
				camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
			updateResponsiveScale()
		end
	end

	table.insert(
		connections,
		workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCameraViewport)
	)
	bindCameraViewport()
end

local HudController = {
	Order = 45,
}

function HudController.GetScreenGui(): ScreenGui?
	return screenGui
end

function HudController.GetHudScale(): UIScale?
	return hudScale
end

function HudController.SetResponsiveScale(scale: number, viewportSize: Vector2, isTouch: boolean)
	applyScaleToRoot(scale)
	applyLayoutForViewport(viewportSize, isTouch)
end

function HudController.TriggerUseGadget()
	handleUseGadgetActivated()
end

function HudController.BindAudioMuteToggle(callback: () -> ()): () -> ()
	audioMuteCallback = callback
	return function()
		if audioMuteCallback == callback then
			audioMuteCallback = nil
		end
	end
end

function HudController.BindKapustochkaClick(callback: () -> ()): () -> ()
	kapustochkaClickCallback = callback
	return function()
		if kapustochkaClickCallback == callback then
			kapustochkaClickCallback = nil
		end
	end
end

function HudController.SetKapustochkaStatus(heldCount: number, showAlertDot: boolean)
	local rounded = math.max(0, math.floor(heldCount))
	if kapValueLabel then
		kapValueLabel.Text = tostring(rounded)
		if lastDisplayedKapustochka >= 0 and rounded > lastDisplayedKapustochka then
			playKapustochkaPop()
		end
		lastDisplayedKapustochka = rounded
	end
	if kapNotifyDot then
		kapNotifyDot.Visible = showAlertDot
	end
end

function HudController.SetAudioMuteMode(mode: "On" | "MusicOff" | "Muted")
	if not audioMuteButton or not audioMuteStroke then
		return
	end
	if mode == "On" then
		audioMuteButton.Text = "♪ ON"
		audioMuteButton.BackgroundColor3 = UIConfig.Colors.PanelBgLight
		audioMuteButton.TextColor3 = UIConfig.Colors.AccentGreen
		audioMuteStroke.Color = UIConfig.Colors.AccentGreen
	elseif mode == "MusicOff" then
		audioMuteButton.Text = "SFX ONLY"
		audioMuteButton.BackgroundColor3 = UIConfig.Colors.PanelBgLight
		audioMuteButton.TextColor3 = UIConfig.Colors.AccentGold
		audioMuteStroke.Color = UIConfig.Colors.AccentGold
	else
		audioMuteButton.Text = "♪ MUTE"
		audioMuteButton.BackgroundColor3 = UIConfig.Colors.PanelBgDark
		audioMuteButton.TextColor3 = UIConfig.Colors.AccentRed
		audioMuteStroke.Color = UIConfig.Colors.AccentRed
	end
end

function HudController.Init()
	if workspace:FindFirstChild("World") then
		return
	end
	buildHud()
end

function HudController.Start()
	if workspace:FindFirstChild("World") then
		return
	end
	requestTeleportRemote = Registry.WaitForEvent(Registry.RemoteNames.RequestTeleport, 10)
	requestUseGadgetRemote = Registry.WaitForEvent(Registry.RemoteNames.RequestUseGadget, 10)

	unsubscribeState = StateController.Subscribe(renderSnapshot)
	unsubscribeToast = StateController.SubscribeToast(function(payload: Types.ToastPayload)
		if toastView then
			toastView:Push(payload)
		end
	end)

	renderSnapshot(StateController.GetSnapshot())
end

function HudController.Cleanup()
	stopTimerLoop()

	if viewportConnection then
		viewportConnection:Disconnect()
		viewportConnection = nil
	end

	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)

	if unsubscribeState then
		unsubscribeState()
		unsubscribeState = nil
	end

	if unsubscribeToast then
		unsubscribeToast()
		unsubscribeToast = nil
	end

	if toastView then
		toastView:Destroy()
		toastView = nil
	end

	if screenGui then
		screenGui:Destroy()
		screenGui = nil
	end
end

return table.freeze(HudController)
