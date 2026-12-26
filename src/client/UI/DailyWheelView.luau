--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DataFolder = Shared:WaitForChild("Data")
local DailyRewards = require(DataFolder:WaitForChild("DailyRewards") :: ModuleScript)

local CONFETTI_COUNT = 16
local CONFETTI_COLORS = {
	Color3.fromRGB(255, 210, 55),
	Color3.fromRGB(70, 235, 255),
	Color3.fromRGB(255, 85, 130),
	Color3.fromRGB(90, 240, 120),
	Color3.fromRGB(185, 100, 255),
}

local rng = Random.new()

local screenGui: ScreenGui? = nil
local wheelRotor: Frame? = nil
local freeBtn: TextButton? = nil
local paidBtn: TextButton? = nil
local resultLabel: TextLabel? = nil
local confettiContainer: Frame? = nil
local confettiPieces: { Frame } = {}

local onSpinCallback: ((usePaidSpin: boolean) -> ())? = nil
local onCloseCallback: (() -> ())? = nil
local isSpinning = false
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

local function makeStroke(parent: GuiObject, color: Color3, thickness: number)
	local st = Instance.new("UIStroke")
	st.Color = color
	st.Thickness = thickness
	st.Parent = parent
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
		fBtn.Text = "Pyörii..."
		fBtn.BackgroundColor3 = Color3.fromRGB(70, 75, 90)
		pBtn.Active = false
		pBtn.BackgroundColor3 = Color3.fromRGB(70, 75, 90)
	elseif remaining > 0 then
		fBtn.Active = false
		fBtn.Text = "Ilmainen: " .. formatCountdown(remaining)
		fBtn.BackgroundColor3 = Color3.fromRGB(60, 66, 82)
		pBtn.Active = true
		pBtn.Text = string.format("LISÄSPINNI (%d)", DailyRewards.PaidSpinCost)
		pBtn.BackgroundColor3 = Color3.fromRGB(235, 165, 35)
	else
		fBtn.Active = true
		fBtn.Text = "ILMAINEN SPINNI!"
		fBtn.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
		pBtn.Active = true
		pBtn.Text = string.format("LISÄSPINNI (%d)", DailyRewards.PaidSpinCost)
		pBtn.BackgroundColor3 = Color3.fromRGB(235, 165, 35)
	end
end

local function playConfettiBurst()
	if not confettiContainer then
		return
	end
	for i = 1, #confettiPieces do
		local piece = confettiPieces[i]
		piece.Visible = true
		piece.Position = UDim2.fromScale(0.5, 0.45)
		piece.Rotation = rng:NextNumber(0, 360)
		piece.BackgroundTransparency = 0

		local targetX = 0.5 + rng:NextNumber(-0.42, 0.42)
		local targetY = 0.45 + rng:NextNumber(-0.35, 0.42)
		local tween = TweenService:Create(
			piece,
			TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				Position = UDim2.fromScale(targetX, targetY),
				Rotation = piece.Rotation + rng:NextNumber(-240, 240),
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

	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "PatrykDailyWheelGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 15
	gui.Enabled = false
	gui.Parent = playerGui
	screenGui = gui

	local backdrop = Instance.new("Frame")
	backdrop.Name = "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(10, 12, 20)
	backdrop.BackgroundTransparency = 0.45
	backdrop.BorderSizePixel = 0
	backdrop.Parent = gui

	local card = Instance.new("Frame")
	card.Name = "WheelCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(440, 500)
	card.BackgroundColor3 = Color3.fromRGB(22, 26, 40)
	card.BorderSizePixel = 0
	card.Parent = backdrop
	makeCorner(card, 18)
	makeStroke(card, Color3.fromRGB(80, 210, 255), 2.5)

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, -60, 0, 44)
	title.Position = UDim2.fromOffset(20, 10)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.Text = "PÄIVÄN ONNENPYÖRÄ"
	title.TextColor3 = Color3.fromRGB(255, 224, 90)
	title.TextSize = 26
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = card

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseButton"
	closeBtn.Size = UDim2.fromOffset(36, 36)
	closeBtn.Position = UDim2.new(1, -46, 0, 14)
	closeBtn.BackgroundColor3 = Color3.fromRGB(220, 60, 75)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.TextSize = 18
	closeBtn.Parent = card
	makeCorner(closeBtn, 10)
	closeBtn.Activated:Connect(function()
		DailyWheelView.Close()
		if onCloseCallback then
			onCloseCallback()
		end
	end)

	-- Wheel area
	local wheelBox = Instance.new("Frame")
	wheelBox.Name = "WheelArea"
	wheelBox.AnchorPoint = Vector2.new(0.5, 0)
	wheelBox.Position = UDim2.new(0.5, 0, 0, 66)
	wheelBox.Size = UDim2.fromOffset(290, 290)
	wheelBox.BackgroundTransparency = 1
	wheelBox.Parent = card

	local rotor = Instance.new("Frame")
	rotor.Name = "WheelRotor"
	rotor.AnchorPoint = Vector2.new(0.5, 0.5)
	rotor.Position = UDim2.fromScale(0.5, 0.5)
	rotor.Size = UDim2.fromOffset(276, 276)
	rotor.BackgroundColor3 = Color3.fromRGB(32, 38, 56)
	rotor.BorderSizePixel = 0
	rotor.Parent = wheelBox
	makeCorner(rotor, 138)
	makeStroke(rotor, Color3.fromRGB(255, 214, 70), 4)
	wheelRotor = rotor

	local sectors = DailyRewards.WheelSectors
	local sectorStep = 360 / math.max(1, #sectors)
	for i, sector in sectors do
		local deg = (i - 1) * sectorStep
		local rad = math.rad(deg - 90)
		local r = 92
		local cx = 138 + math.cos(rad) * r
		local cy = 138 + math.sin(rad) * r

		local badge = Instance.new("Frame")
		badge.Name = "Sector_" .. tostring(sector.Index)
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		badge.Position = UDim2.fromOffset(cx, cy)
		badge.Size = UDim2.fromOffset(72, 46)
		badge.Rotation = deg
		badge.BackgroundColor3 = sector.Color
		badge.BorderSizePixel = 0
		badge.Parent = rotor
		makeCorner(badge, 10)
		makeStroke(badge, Color3.fromRGB(18, 22, 34), 2)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -6, 1, -4)
		lbl.Position = UDim2.fromOffset(3, 2)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBold
		lbl.Text = sector.Label
		lbl.TextColor3 = Color3.fromRGB(16, 18, 26)
		lbl.TextWrapped = true
		lbl.TextScaled = true
		lbl.Parent = badge
	end

	local centerHub = Instance.new("Frame")
	centerHub.Name = "CenterHub"
	centerHub.AnchorPoint = Vector2.new(0.5, 0.5)
	centerHub.Position = UDim2.fromScale(0.5, 0.5)
	centerHub.Size = UDim2.fromOffset(54, 54)
	centerHub.BackgroundColor3 = Color3.fromRGB(255, 214, 70)
	centerHub.BorderSizePixel = 0
	centerHub.ZIndex = 4
	centerHub.Parent = rotor
	makeCorner(centerHub, 27)
	makeStroke(centerHub, Color3.fromRGB(22, 26, 40), 3)

	-- Fixed top pointer
	local pointer = Instance.new("TextLabel")
	pointer.Name = "TopPointer"
	pointer.AnchorPoint = Vector2.new(0.5, 0)
	pointer.Position = UDim2.new(0.5, 0, 0, -6)
	pointer.Size = UDim2.fromOffset(36, 30)
	pointer.BackgroundTransparency = 1
	pointer.Font = Enum.Font.FredokaOne
	pointer.Text = "▼"
	pointer.TextColor3 = Color3.fromRGB(255, 65, 90)
	pointer.TextSize = 28
	pointer.ZIndex = 6
	pointer.Parent = wheelBox

	-- Result banner
	local resLbl = Instance.new("TextLabel")
	resLbl.Name = "ResultLabel"
	resLbl.Size = UDim2.new(1, -36, 0, 34)
	resLbl.Position = UDim2.fromOffset(18, 368)
	resLbl.BackgroundColor3 = Color3.fromRGB(30, 36, 54)
	resLbl.Font = Enum.Font.GothamBold
	resLbl.Text = "Pyöräytä ja nappaa palkinto!"
	resLbl.TextColor3 = Color3.fromRGB(220, 232, 255)
	resLbl.TextSize = 15
	resLbl.Parent = card
	makeCorner(resLbl, 10)
	resultLabel = resLbl

	-- Action buttons
	local freeButton = Instance.new("TextButton")
	freeButton.Name = "FreeSpinButton"
	freeButton.Size = UDim2.new(0.5, -24, 0, 50)
	freeButton.Position = UDim2.new(0, 18, 1, -68)
	freeButton.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
	freeButton.Font = Enum.Font.FredokaOne
	freeButton.Text = "ILMAINEN SPINNI!"
	freeButton.TextColor3 = Color3.fromRGB(255, 255, 255)
	freeButton.TextSize = 18
	freeButton.Parent = card
	makeCorner(freeButton, 12)
	freeBtn = freeButton

	freeButton.Activated:Connect(function()
		if isSpinning then
			return
		end
		if os.time() < lastNextFreeAt then
			return
		end
		if onSpinCallback then
			onSpinCallback(false)
		end
	end)

	local paidButton = Instance.new("TextButton")
	paidButton.Name = "PaidSpinButton"
	paidButton.Size = UDim2.new(0.5, -24, 0, 50)
	paidButton.Position = UDim2.new(0.5, 6, 1, -68)
	paidButton.BackgroundColor3 = Color3.fromRGB(235, 165, 35)
	paidButton.Font = Enum.Font.FredokaOne
	paidButton.Text = string.format("LISÄSPINNI (%d)", DailyRewards.PaidSpinCost)
	paidButton.TextColor3 = Color3.fromRGB(20, 22, 32)
	paidButton.TextSize = 18
	paidButton.Parent = card
	makeCorner(paidButton, 12)
	paidBtn = paidButton

	paidButton.Activated:Connect(function()
		if isSpinning then
			return
		end
		if onSpinCallback then
			onSpinCallback(true)
		end
	end)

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

function DailyWheelView.Open(nextFreeSpinAt: number)
	lastNextFreeAt = nextFreeSpinAt
	updateButtons()
	if screenGui then
		screenGui.Enabled = true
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
		resultLabel.Text = "Pyörä pyörii..."
		resultLabel.TextColor3 = Color3.fromRGB(255, 224, 90)
	end

	local sectorCount = math.max(1, #DailyRewards.WheelSectors)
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

	tween.Completed:Connect(function(playbackState: Enum.PlaybackState)
		if activeTween == tween then
			activeTween = nil
		end
		currentRotation = finalRotation % 360
		rotor.Rotation = currentRotation
		isSpinning = false
		updateButtons()

		if playbackState == Enum.PlaybackState.Completed then
			if resultLabel then
				resultLabel.Text = "VOITIT: " .. rewardLabel .. "!"
				resultLabel.TextColor3 = Color3.fromRGB(90, 245, 145)
			end
			playConfettiBurst()
		end
	end)

	tween:Play()
end

function DailyWheelView.Destroy()
	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end
	if screenGui then
		screenGui:Destroy()
		screenGui = nil
	end
	table.clear(confettiPieces)
	wheelRotor = nil
	freeBtn = nil
	paidBtn = nil
	resultLabel = nil
	confettiContainer = nil
	isSpinning = false
end

return DailyWheelView
