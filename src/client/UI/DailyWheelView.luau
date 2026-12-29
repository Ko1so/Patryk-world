--!strict
-- Modern 2026 Glassmorphic Daily Wheel View (M10-07).
-- Automatically displays Pupupomppu rewards (Cash, Jump Power, 2x Heat, Rare/Epic/Legendary Eggs)
-- when Workspace.World is present, and legacy rewards otherwise.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DataFolder = Shared:WaitForChild("Data")
local DailyRewards = require(DataFolder:WaitForChild("DailyRewards") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

local CONFETTI_COUNT = 20
local CONFETTI_COLORS = {
	Color3.fromRGB(255, 212, 62),
	Color3.fromRGB(64, 224, 255),
	Color3.fromRGB(255, 82, 134),
	Color3.fromRGB(68, 238, 128),
	Color3.fromRGB(186, 104, 255),
}

local rng = Random.new()

local screenGui: ScreenGui? = nil
local cardScale: UIScale? = nil
local wheelRotor: Frame? = nil
local freeBtn: TextButton? = nil
local paidBtn: TextButton? = nil
local resultLabel: TextLabel? = nil
local resultStroke: UIStroke? = nil
local confettiContainer: Frame? = nil
local confettiPieces: { Frame } = {}
local connections: { RBXScriptConnection } = {}

local onSpinCallback: ((usePaidSpin: boolean) -> ())? = nil
local onCloseCallback: (() -> ())? = nil
local isSpinning = false
local isPupuMode = false
local lastNextFreeAt = 0
local currentRotation = 0
local activeTween: Tween? = nil

local function formatCountdown(remainingSeconds: number): string
	local sec = math.max(0, math.floor(remainingSeconds))
	local h = math.floor(sec / 3600)
	local m = math.floor((sec % 3600) / 60)
	local s = sec % 60
	return string.format("%02d:%02d:%02d", h, m, s)
end

local function makeCorner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function makeStroke(
	parent: GuiObject,
	color: Color3,
	thickness: number,
	transparency: number?
): UIStroke
	local st = Instance.new("UIStroke")
	st.Color = color
	st.Thickness = thickness
	st.Transparency = transparency or 0
	st.Parent = parent
	return st
end

local function addGradient(parent: GuiObject, topColor: Color3, bottomColor: Color3, rot: number?)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(topColor, bottomColor)
	grad.Rotation = rot or 90
	grad.Parent = parent
end

local function getPaidSpinLabel(): string
	if isPupuMode then
		return string.format("EXTRA SPIN ($%d)", DailyRewards.PaidSpinCost)
	end
	return string.format("EXTRA SPIN (%d)", DailyRewards.PaidSpinCost)
end

local function setStudButtonTone(btn: TextButton, topCol: Color3, botCol: Color3)
	btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	local grad = btn:FindFirstChildOfClass("UIGradient")
	if grad then
		grad.Color = ColorSequence.new(topCol, botCol)
	end
end

-- [DEV 3] Spins from Robux packs; the server uses one when the free spin is on cooldown
local function getBonusSpins(): number
	local spins = Players.LocalPlayer:GetAttribute("BonusWheelSpins")
	return if typeof(spins) == "number" then spins else 0
end

local function updateButtons()
	local fBtn = freeBtn
	local pBtn = paidBtn
	if not fBtn or not pBtn then
		return
	end

	local remaining = lastNextFreeAt - os.time()
	if isSpinning then
		fBtn.Active = false
		fBtn.Text = "SPINNING..."
		setStudButtonTone(fBtn, Color3.fromRGB(108, 118, 134), Color3.fromRGB(72, 80, 94))
		pBtn.Active = false
		pBtn.Text = "GOOD LUCK!"
		setStudButtonTone(pBtn, Color3.fromRGB(108, 118, 134), Color3.fromRGB(72, 80, 94))
	elseif remaining > 0 and getBonusSpins() > 0 then
		fBtn.Active = true
		fBtn.Text = string.format("BONUS SPIN (%d LEFT)", getBonusSpins())
		setStudButtonTone(fBtn, Theme.Palette.LimeTop, Theme.Palette.LimeBottom)
		pBtn.Active = true
		pBtn.Text = getPaidSpinLabel()
		setStudButtonTone(pBtn, Theme.Palette.GoldTop, Theme.Palette.GoldBottom)
	elseif remaining > 0 then
		fBtn.Active = false
		fBtn.Text = "FREE IN " .. formatCountdown(remaining)
		setStudButtonTone(fBtn, Color3.fromRGB(102, 112, 128), Color3.fromRGB(68, 76, 90))
		pBtn.Active = true
		pBtn.Text = getPaidSpinLabel()
		setStudButtonTone(pBtn, Theme.Palette.GoldTop, Theme.Palette.GoldBottom)
	else
		fBtn.Active = true
		fBtn.Text = "FREE SPIN!"
		setStudButtonTone(fBtn, Theme.Palette.LimeTop, Theme.Palette.LimeBottom)
		pBtn.Active = true
		pBtn.Text = getPaidSpinLabel()
		setStudButtonTone(pBtn, Theme.Palette.GoldTop, Theme.Palette.GoldBottom)
	end
end

local function playConfettiBurst()
	if not confettiContainer then
		return
	end
	for i = 1, #confettiPieces do
		local piece = confettiPieces[i]
		piece.Visible = true
		piece.Position = UDim2.fromScale(0.5, 0.44)
		piece.Rotation = rng:NextNumber(0, 360)
		piece.BackgroundTransparency = 0

		local targetX = 0.5 + rng:NextNumber(-0.44, 0.44)
		local targetY = 0.44 + rng:NextNumber(-0.36, 0.44)
		local tween = TweenService:Create(
			piece,
			TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				Position = UDim2.fromScale(targetX, targetY),
				Rotation = piece.Rotation + rng:NextNumber(-260, 260),
				BackgroundTransparency = 1,
			}
		)
		tween:Play()
	end
end

local DailyWheelView = {}

function DailyWheelView.Init()
	if screenGui then
		return
	end

	isPupuMode = Workspace:FindFirstChild("World") ~= nil

	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "PatrykDailyWheelGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 18
	gui.Enabled = false
	gui.Parent = playerGui
	screenGui = gui

	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(6, 10, 20)
	backdrop.BackgroundTransparency = 0.42
	backdrop.BorderSizePixel = 0
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Parent = gui
	table.insert(
		connections,
		backdrop.Activated:Connect(function()
			if not isSpinning then
				DailyWheelView.Close()
				if onCloseCallback then
					onCloseCallback()
				end
			end
		end)
	)

	local card = Theme.CreateDarkModal(gui, "WheelCard", UDim2.fromOffset(476, 548))
	card.ZIndex = 2

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = card
	cardScale = scale

	-- Studded diagonal-striped golden Wheel header + chunky red X close button
	Theme.CreateStudHeader(
		card,
		"Daily Wheel",
		Theme.Palette.GoldTop,
		Theme.Palette.GoldBottom,
		function()
			DailyWheelView.Close()
			if onCloseCallback then
				onCloseCallback()
			end
		end
	)

	-- Wheel area
	local wheelBox = Instance.new("Frame")
	wheelBox.Name = "WheelArea"
	wheelBox.AnchorPoint = Vector2.new(0.5, 0)
	wheelBox.Position = UDim2.new(0.5, 0, 0, 72)
	wheelBox.Size = UDim2.fromOffset(312, 312)
	wheelBox.BackgroundTransparency = 1
	wheelBox.ZIndex = 3
	wheelBox.Parent = card

	local outerGlow = Instance.new("Frame")
	outerGlow.Name = "OuterHalo"
	outerGlow.AnchorPoint = Vector2.new(0.5, 0.5)
	outerGlow.Position = UDim2.fromScale(0.5, 0.5)
	outerGlow.Size = UDim2.fromOffset(304, 304)
	outerGlow.BackgroundColor3 = Color3.fromRGB(34, 40, 52)
	outerGlow.BorderSizePixel = 0
	outerGlow.ZIndex = 3
	outerGlow.Parent = wheelBox
	makeCorner(outerGlow, 152)
	Theme.AddBorderStroke(outerGlow, Theme.Palette.OutlineBlack, 4.5, 0)

	local rotor = Instance.new("Frame")
	rotor.Name = "WheelRotor"
	rotor.AnchorPoint = Vector2.new(0.5, 0.5)
	rotor.Position = UDim2.fromScale(0.5, 0.5)
	rotor.Size = UDim2.fromOffset(286, 286)
	rotor.BackgroundColor3 = Color3.fromRGB(26, 31, 42)
	rotor.BorderSizePixel = 0
	rotor.ZIndex = 4
	rotor.Parent = wheelBox
	makeCorner(rotor, 143)
	Theme.AddBorderStroke(rotor, Theme.Palette.GoldTop, 3.6, 0)
	wheelRotor = rotor

	local sectors = DailyRewards.GetActiveWheelSectors(isPupuMode)
	local sectorStep = 360 / math.max(1, #sectors)
	for i, sector in sectors do
		local deg = (i - 1) * sectorStep
		local rad = math.rad(deg - 90)
		local r = 97
		local cx = 143 + math.cos(rad) * r
		local cy = 143 + math.sin(rad) * r

		local badge = Instance.new("Frame")
		badge.Name = "Sector_" .. tostring(sector.Index)
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		badge.Position = UDim2.fromOffset(cx, cy)
		badge.Size = UDim2.fromOffset(78, 50)
		badge.Rotation = deg
		badge.BackgroundColor3 = sector.Color
		badge.BorderSizePixel = 0
		badge.Parent = rotor
		makeCorner(badge, 12)
		makeStroke(badge, Color3.fromRGB(16, 22, 36), 2.2)
		addGradient(badge, Color3.fromRGB(255, 255, 255), Color3.fromRGB(218, 226, 240), 90)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -8, 1, -6)
		lbl.Position = UDim2.fromOffset(4, 3)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.FredokaOne
		lbl.Text = sector.Label
		lbl.TextColor3 = Color3.fromRGB(14, 18, 28)
		lbl.TextWrapped = true
		lbl.TextScaled = true
		lbl.Parent = badge
	end

	local centerHub = Instance.new("Frame")
	centerHub.Name = "CenterHub"
	centerHub.AnchorPoint = Vector2.new(0.5, 0.5)
	centerHub.Position = UDim2.fromScale(0.5, 0.5)
	centerHub.Size = UDim2.fromOffset(62, 62)
	centerHub.BackgroundColor3 = Color3.fromRGB(255, 212, 66)
	centerHub.BorderSizePixel = 0
	centerHub.ZIndex = 4
	centerHub.Parent = rotor
	makeCorner(centerHub, 31)
	makeStroke(centerHub, Color3.fromRGB(18, 24, 38), 3.5)
	addGradient(centerHub, Color3.fromRGB(255, 236, 125), Color3.fromRGB(242, 162, 32), 90)

	local hubLbl = Instance.new("TextLabel")
	hubLbl.Size = UDim2.fromScale(1, 1)
	hubLbl.BackgroundTransparency = 1
	hubLbl.Font = Enum.Font.FredokaOne
	hubLbl.Text = "SPIN"
	hubLbl.TextColor3 = Color3.fromRGB(20, 24, 36)
	hubLbl.TextSize = 17
	hubLbl.ZIndex = 5
	hubLbl.Parent = centerHub

	-- Fixed top pointer
	local pointer = Instance.new("TextLabel")
	pointer.Name = "TopPointer"
	pointer.AnchorPoint = Vector2.new(0.5, 0)
	pointer.Position = UDim2.new(0.5, 0, 0, -10)
	pointer.Size = UDim2.fromOffset(42, 34)
	pointer.BackgroundTransparency = 1
	pointer.Font = Enum.Font.FredokaOne
	pointer.Text = "▼"
	pointer.TextColor3 = Color3.fromRGB(255, 76, 102)
	pointer.TextStrokeColor3 = Color3.fromRGB(255, 255, 255)
	pointer.TextStrokeTransparency = 0.2
	pointer.TextSize = 32
	pointer.ZIndex = 6
	pointer.Parent = wheelBox

	-- Result pill banner
	local resLbl = Instance.new("TextLabel")
	resLbl.Name = "ResultLabel"
	resLbl.Size = UDim2.new(1, -36, 0, 42)
	resLbl.Position = UDim2.fromOffset(18, 396)
	resLbl.BackgroundColor3 = Color3.fromRGB(34, 40, 52)
	resLbl.BorderSizePixel = 0
	resLbl.Font = Enum.Font.FredokaOne
	resLbl.Text = "Spin for Cash, Jump Power, 2x Heat & Eggs!"
	resLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	resLbl.TextSize = 16
	resLbl.ZIndex = 4
	resLbl.Parent = card
	makeCorner(resLbl, 10)
	resultStroke = Theme.AddBorderStroke(resLbl, Theme.Palette.OutlineBlack, 3.0, 0)
	Theme.AddTextOutline(resLbl, 2.2, Theme.Palette.OutlineBlack)
	resultLabel = resLbl

	-- Action buttons (Studded Cartoon Simulator Style!)
	local freeButton = Instance.new("TextButton")
	freeButton.Name = "FreeSpinButton"
	freeButton.Size = UDim2.new(0.5, -24, 0, 56)
	freeButton.Position = UDim2.new(0, 18, 1, -74)
	freeButton.Font = Enum.Font.FredokaOne
	freeButton.Text = "FREE SPIN!"
	freeButton.TextColor3 = Color3.fromRGB(255, 255, 255)
	freeButton.TextSize = 21
	freeButton.ZIndex = 4
	freeButton.Parent = card
	Theme.StyleStudButton(
		freeButton,
		Theme.Palette.LimeTop,
		Theme.Palette.LimeBottom,
		Theme.Palette.OutlineGreen,
		11,
		0.45
	)
	Theme.AddTextOutline(freeButton, 3.0, Theme.Palette.OutlineBlack)
	freeBtn = freeButton

	table.insert(
		connections,
		freeButton.Activated:Connect(function()
			if isSpinning then
				return
			end
			if os.time() < lastNextFreeAt and getBonusSpins() <= 0 then
				return
			end
			if onSpinCallback then
				onSpinCallback(false)
			end
		end)
	)

	local paidButton = Instance.new("TextButton")
	paidButton.Name = "PaidSpinButton"
	paidButton.Size = UDim2.new(0.5, -24, 0, 56)
	paidButton.Position = UDim2.new(0.5, 6, 1, -74)
	paidButton.Font = Enum.Font.FredokaOne
	paidButton.Text = getPaidSpinLabel()
	paidButton.TextColor3 = Color3.fromRGB(255, 255, 255)
	paidButton.TextSize = 19
	paidButton.ZIndex = 4
	paidButton.Parent = card
	Theme.StyleStudButton(
		paidButton,
		Theme.Palette.GoldTop,
		Theme.Palette.GoldBottom,
		Theme.Palette.OutlineGold,
		11,
		0.45
	)
	Theme.AddTextOutline(paidButton, 3.0, Theme.Palette.OutlineBlack)
	paidBtn = paidButton

	table.insert(
		connections,
		paidButton.Activated:Connect(function()
			if isSpinning then
				return
			end
			if onSpinCallback then
				onSpinCallback(true)
			end
		end)
	)

	table.insert(
		connections,
		Players.LocalPlayer:GetAttributeChangedSignal("BonusWheelSpins"):Connect(updateButtons)
	)

	-- Pre-allocated confetti layer
	local cLayer = Instance.new("Frame")
	cLayer.Name = "ConfettiLayer"
	cLayer.Size = UDim2.fromScale(1, 1)
	cLayer.BackgroundTransparency = 1
	cLayer.ZIndex = 10
	cLayer.Parent = card
	confettiContainer = cLayer

	table.clear(confettiPieces)
	for i = 1, CONFETTI_COUNT do
		local piece = Instance.new("Frame")
		piece.Name = "Confetti_" .. tostring(i)
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.Size = UDim2.fromOffset(10, 10)
		piece.BackgroundColor3 = CONFETTI_COLORS[((i - 1) % #CONFETTI_COLORS) + 1]
		piece.BorderSizePixel = 0
		piece.Visible = false
		piece.ZIndex = 11
		piece.Parent = cLayer
		makeCorner(piece, 3)
		table.insert(confettiPieces, piece)
	end
end

function DailyWheelView.SetCallbacks(onSpin: (boolean) -> (), onClose: () -> ())
	onSpinCallback = onSpin
	onCloseCallback = onClose
end

function DailyWheelView.UpdateCooldown(nextFreeSpinAt: number)
	lastNextFreeAt = nextFreeSpinAt
	updateButtons()
end

function DailyWheelView.ShowError(message: string)
	if resultLabel then
		resultLabel.Text = message
		resultLabel.TextColor3 = Color3.fromRGB(255, 118, 128)
	end
	if resultStroke then
		resultStroke.Color = Color3.fromRGB(255, 92, 108)
	end
end

function DailyWheelView.Open(nextFreeSpinAt: number)
	lastNextFreeAt = nextFreeSpinAt
	updateButtons()
	if screenGui then
		screenGui.Enabled = true
	end
	if cardScale then
		cardScale.Scale = 0.9
		TweenService:Create(
			cardScale,
			TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		):Play()
	end
end

function DailyWheelView.Close()
	if screenGui then
		screenGui.Enabled = false
	end
end

function DailyWheelView.IsOpen(): boolean
	return screenGui ~= nil and screenGui.Enabled
end

function DailyWheelView.PlaySpinResult(
	sectorIndex: number,
	rewardLabel: string,
	nextFreeSpinAt: number
)
	lastNextFreeAt = nextFreeSpinAt
	local rotor = wheelRotor
	if not rotor then
		return
	end

	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end

	isSpinning = true
	updateButtons()
	if resultLabel then
		resultLabel.Text = "Spinning the wheel..."
		resultLabel.TextColor3 = Color3.fromRGB(255, 224, 90)
	end
	if resultStroke then
		resultStroke.Color = Color3.fromRGB(255, 214, 70)
	end

	local sectors = DailyRewards.GetActiveWheelSectors(isPupuMode)
	local sectorCount = math.max(1, #sectors)
	local step = 360 / sectorCount
	local clampedIndex = math.clamp(math.floor(sectorIndex), 1, sectorCount)
	local targetMod = (360 - ((clampedIndex - 1) * step)) % 360
	local currentMod = currentRotation % 360
	local delta = (targetMod - currentMod) % 360
	local finalRotation = currentRotation + 1440 + delta

	local tween = TweenService:Create(
		rotor,
		TweenInfo.new(4.0, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Rotation = finalRotation }
	)
	activeTween = tween

	tween.Completed:Once(function(playbackState: Enum.PlaybackState)
		if activeTween == tween then
			activeTween = nil
		end
		currentRotation = finalRotation % 360
		rotor.Rotation = currentRotation
		isSpinning = false
		updateButtons()

		if playbackState == Enum.PlaybackState.Completed then
			if resultLabel then
				resultLabel.Text = "WON: " .. rewardLabel .. "!"
				resultLabel.TextColor3 = Color3.fromRGB(82, 248, 145)
			end
			if resultStroke then
				resultStroke.Color = Color3.fromRGB(72, 238, 136)
			end
			playConfettiBurst()
		end
	end)

	tween:Play()
end

function DailyWheelView.Destroy()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end
	if screenGui then
		screenGui:Destroy()
		screenGui = nil
	end
	table.clear(confettiPieces)
	cardScale = nil
	wheelRotor = nil
	freeBtn = nil
	paidBtn = nil
	resultLabel = nil
	resultStroke = nil
	confettiContainer = nil
	isSpinning = false
end

return DailyWheelView
