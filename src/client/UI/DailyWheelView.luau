--!strict
-- [DEV 1] M15-05: The prize wheel window. PrizeWheel draws and animates the wheel; this module lays
-- the window out for the screen, starts spins and reacts to the prize.
--
-- The server pays the prize before the wheel knows where to stop. That is why the scrim is almost
-- opaque (it hides the HUD) and the balance in the window stands still until the prize is shown.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local UtilsFolder = Shared:WaitForChild("Utils")
local DailyRewards =
	require(Shared:WaitForChild("Data"):WaitForChild("DailyRewards") :: ModuleScript)
local DevProductConfig = require(ConfigFolder:WaitForChild("DevProductConfig") :: ModuleScript)
local EggModelFactory = require(UtilsFolder:WaitForChild("EggModelFactory") :: ModuleScript)
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)

local LivePrice = require(script.Parent:WaitForChild("LivePrice") :: ModuleScript)
local MonetizationUi = require(script.Parent:WaitForChild("MonetizationUi") :: ModuleScript)
local PrizeWheel = require(script.Parent:WaitForChild("PrizeWheel") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

type Sector = DailyRewards.WheelSectorDef
type SpinState = "Idle" | "Waiting" | "Landing"
type Piece = { Frame: Frame, Position: Vector2, Velocity: Vector2, Spin: number }
type RobuxOffer = {
	Cell: Frame,
	Pack: RobuxPack,
	Button: TextButton,
	Label: TextLabel,
	Tag: TextLabel?,
}

type Window = {
	Gui: ScreenGui,
	Frame: Frame,
	Scale: UIScale,
	Rays: ImageLabel,
	Wheel: PrizeWheel.PrizeWheel,
	Panel: Frame,
	HeaderContent: Frame,
	Quote: TextLabel,
	Balance: TextLabel,
	Odds: Frame,
	OddsGrid: UIGridLayout,
	RowStrokes: { UIStroke },
	SpinButton: TextButton,
	SpinLabel: TextLabel,
	Offers: Frame,
	PaidOffer: TextButton,
	RobuxOffers: { RobuxOffer },
	Confetti: { Piece },
}

local SPIN_INTERVAL = 1.9 -- the server silently drops requests that arrive within 1.5 s
local RESPONSE_TIMEOUT = 5
local NOTE_SECONDS = 8

local LANDSCAPE_SIZE = Vector2.new(1060, 580)
local PORTRAIT_SIZE = Vector2.new(520, 900)
local MAX_SCALE = 1.4
local MARGIN = 8
local PADDING = 14
local GAP = 8
local ROW_GAP = 5
local TOUCH = 52 -- smallest comfortable touch target
local HEADER_HEIGHT = 60
local MIN_CONTROLS_HEIGHT = 235
local MAX_CONTROLS_HEIGHT = 340
local STACKED_CONTROLS_HEIGHT = 205 -- below this the spin button and the offers share a row
local WHEEL_ASPECT = 1.03 -- the pointer and the ribbon stick out a little

local WHITE = Color3.fromRGB(255, 255, 255)
local INK = Theme.Palette.OutlineBlack
local GOLD = Theme.Palette.GoldTop

local PATRIK_IDLE = "Spin. Or don't."
local PATRIK_WAITING = "..."
local PATRIK_JACKPOT = "*blank stare* ...Respect."
local PATRIK_REACTIONS: { [string]: string } = {
	JumpPower = "Legs. Good.",
	Heat = "Warm.",
	Egg = "*ear twitch* Egg.",
}

-- Prizes that deserve a pile of icons instead of one
local PILE_AMOUNTS: { [string]: number } = { Cash = 1000, Coins = 400, JumpPower = 75 }
local ICON_BY_KIND: { [string]: string } = {
	Cash = Theme.Assets.CashStack,
	Coins = Theme.Assets.CashStack,
	JumpPower = Theme.Assets.Sneaker,
	Turbo = Theme.Assets.StarWheel,
}
local ICON_BY_CATEGORY: { [string]: string } = {
	Pet = Theme.Assets.PetBunny,
	Shoe = Theme.Assets.Sneaker,
	Weapon = Theme.Assets.GearBat,
}

type RobuxPack = {
	Id: DevProductConfig.DevProductId,
	Text: string,
	Tone: MonetizationUi.ButtonTone,
	ShowTag: boolean,
}
local ROBUX_PACKS: { RobuxPack } = {
	{ Id = "ExtraSpin1", Text = "+1 SPIN", Tone = "Cyan", ShowTag = false },
	{ Id = "ExtraSpin5", Text = "+5 SPINS", Tone = "Purple", ShowTag = true },
}

local CONFETTI_COUNT = 44
local CONFETTI_SECONDS = 2.2
local CONFETTI_COLORS = {
	Color3.fromRGB(255, 212, 62),
	Color3.fromRGB(64, 224, 255),
	Color3.fromRGB(255, 82, 134),
	Color3.fromRGB(68, 238, 128),
	Color3.fromRGB(186, 104, 255),
}

local localPlayer = Players.LocalPlayer
local rng = Random.new()
local janitor = Janitor.new()

local window: Window? = nil
local stepConnection: RBXScriptConnection? = nil
local tickSound: Sound? = nil
local winSound: Sound? = nil
local onSpinCallback: ((usePaidSpin: boolean) -> ())? = nil
local onCloseCallback: (() -> ())? = nil

local isPupuMode = false
local spinState: SpinState = "Idle"
local nextFreeAt = 0
local lastRequestAt = 0
local noteExpiresAt = 0
local shownBalance = 0
local confettiLeft = 0

local DailyWheelView = {}

-- Player state

local function getBonusSpins(): number
	local spins = localPlayer:GetAttribute("BonusWheelSpins")
	return if isPupuMode and typeof(spins) == "number" then spins else 0
end

local function hasSpinLeft(): boolean
	return os.time() >= nextFreeAt or getBonusSpins() > 0
end

local function getBalance(): number
	local stats = localPlayer:FindFirstChild("leaderstats")
	local stat = stats and stats:FindFirstChild(if isPupuMode then "Cash" else "Coins")
	return if stat and stat:IsA("IntValue") then stat.Value else 0
end

local function formatBalance(amount: number): string
	return if isPupuMode
		then PetMutationConfig.FormatCash(amount)
		else string.format("%d Coins", amount)
end

local function formatCountdown(seconds: number): string
	return string.format("%02d:%02d:%02d", seconds // 3600, seconds % 3600 // 60, seconds % 60)
end

-- "JACKPOT: Legendary Egg!" -> "Legendary Egg", true
local function parseLabel(label: string): (string, boolean)
	local name, jackpots = string.gsub(label, "^JACKPOT: ", "")
	return (string.gsub(name, "!$", "")), jackpots > 0
end

-- Feedback

local function newSound(id: string, volume: number): Sound
	local sound = Instance.new("Sound")
	sound.Name = "PrizeWheelSound"
	sound.SoundId = id
	sound.Volume = volume
	sound.Parent = SoundService
	return janitor:Add(sound)
end

local function playSound(sound: Sound?, speed: number)
	if sound and localPlayer:GetAttribute("SfxMuted") ~= true then
		sound.PlaybackSpeed = speed
		sound:Play()
	end
end

local function setQuote(view: Window, line: string)
	view.Quote.Text = string.format('<font color="#FFE98A">Patrik:</font> "%s"', line)
end

local function showNote(view: Window, text: string, color: Color3)
	view.Wheel.Ribbon.Text = text
	view.Wheel.Ribbon.TextColor3 = color
	noteExpiresAt = os.clock() + NOTE_SECONDS
end

local function highlightRow(view: Window, winner: number?)
	for index, stroke in view.RowStrokes do
		stroke.Color = if index == winner then GOLD else INK
	end
end

local function burstConfetti(view: Window)
	local center = view.Wheel.Frame.Position
	for _, piece in view.Confetti do
		local angle = rng:NextNumber(0, 2 * math.pi)
		local speed = rng:NextNumber(240, 900)
		piece.Position = Vector2.new(center.X.Offset, center.Y.Offset)
		piece.Velocity = Vector2.new(math.cos(angle), math.sin(angle)) * speed - Vector2.new(0, 280)
		piece.Spin = rng:NextNumber(-540, 540)
		piece.Frame.Visible = true
	end
	confettiLeft = CONFETTI_SECONDS
end

local function stepConfetti(view: Window, deltaTime: number)
	if confettiLeft <= 0 then
		return
	end
	confettiLeft -= deltaTime
	local drag = math.exp(-1.5 * deltaTime)
	for _, piece in view.Confetti do
		piece.Velocity = piece.Velocity * drag + Vector2.new(0, 900 * deltaTime)
		piece.Position += piece.Velocity * deltaTime
		piece.Frame.Position = UDim2.fromOffset(piece.Position.X, piece.Position.Y)
		piece.Frame.Rotation += piece.Spin * deltaTime
		piece.Frame.BackgroundTransparency = math.clamp(1 - confettiLeft / 0.6, 0, 1)
		piece.Frame.Visible = confettiLeft > 0
	end
end

local function paint(button: TextButton, toneName: Theme.ToneName)
	local tone = Theme.Tones[toneName]
	local gradient = button:FindFirstChildOfClass("UIGradient")
	if gradient then
		gradient.Color = ColorSequence.new(tone.Top, tone.Bottom)
	end
	local lip = button:FindFirstChild("Lip")
	if lip and lip:IsA("UIShadow") then
		lip.Color = tone.Lip
	end
end

local function refresh()
	local view = window
	if not view then
		return
	end
	local idle = spinState == "Idle"
	local wait = nextFreeAt - os.time()
	local bonusSpins = getBonusSpins()
	local ready = idle and hasSpinLeft()

	view.SpinLabel.Text = if not idle
		then "SPINNING..."
		elseif wait <= 0 then "FREE SPIN!"
		elseif bonusSpins > 0 then string.format("BONUS SPIN (%d LEFT)", bonusSpins)
		else "NEXT FREE SPIN " .. formatCountdown(wait)
	paint(view.SpinButton, if ready then "Lime" else "Grey")
	view.Wheel.SetHubGlow(ready)
	view.Wheel.HubLabel.Text = if spinState == "Landing" then "SKIP" else "SPIN"

	local canBuy = idle and not hasSpinLeft() and getBalance() >= DailyRewards.PaidSpinCost
	paint(view.PaidOffer, if canBuy then "Gold" else "Grey")
	-- The server refuses these for players whose region restricts paid random items
	local robuxAllowed = isPupuMode
		and localPlayer:GetAttribute("PaidRandomItemsRestricted") == false
	for _, offer in view.RobuxOffers do
		offer.Cell.Visible = robuxAllowed
		if robuxAllowed then
			local available = LivePrice.IsAvailable(offer.Pack.Id)
			offer.Label.Text = offer.Pack.Text .. "\n" .. LivePrice.GetText(offer.Pack.Id)
			paint(offer.Button, if available then offer.Pack.Tone else "Grey")
			if offer.Tag then
				local saving = if offer.Pack.Id == "ExtraSpin5"
					then LivePrice.GetSaving("ExtraSpin5", "ExtraSpin1", 5)
					else nil
				offer.Tag.Visible = available and saving ~= nil
				if saving then
					offer.Tag.Text = string.format("SAVE %d%%", saving)
				end
			end
		end
	end

	if os.clock() >= noteExpiresAt then
		view.Wheel.Ribbon.TextColor3 = WHITE
		view.Wheel.Ribbon.Text = if not idle
			then "GOOD LUCK!"
			elseif wait <= 0 then "FREE SPIN READY!"
			elseif bonusSpins > 0 then "BONUS SPIN READY!"
			else "SPIN TO WIN!"
	end
end

-- Spinning

local function requestSpin(view: Window, usePaidSpin: boolean)
	spinState = "Waiting"
	noteExpiresAt = 0
	if usePaidSpin then
		shownBalance -= DailyRewards.PaidSpinCost
		view.Balance.Text = formatBalance(shownBalance)
	end
	highlightRow(view, nil)
	setQuote(view, PATRIK_WAITING)
	view.Wheel.Start()
	refresh()

	local waitSeconds = math.max(0, lastRequestAt + SPIN_INTERVAL - os.clock())
	lastRequestAt = os.clock() + waitSeconds
	task.delay(waitSeconds, function()
		if onSpinCallback then
			onSpinCallback(usePaidSpin)
		end
	end)
end

local function failSpin(view: Window, message: string)
	if spinState == "Waiting" then
		spinState = "Idle"
		view.Wheel.Brake()
		setQuote(view, PATRIK_IDLE)
	end
	showNote(view, message, GOLD)
	refresh()
end

local function onPrizeShown(view: Window, sector: Sector, rewardLabel: string, isJackpot: boolean)
	spinState = "Idle"
	-- Legacy worlds say in the label what happened to an item the player already owned
	local note = if not isPupuMode
		then rewardLabel
		elseif sector.Kind == "Egg" then "SENT TO YOUR PLOT!"
		elseif sector.Kind == "Heat" then string.format(
			"ON FOR %d MINUTES!",
			sector.Amount // 60
		)
		else "ALL YOURS!"
	showNote(view, note, WHITE)
	setQuote(
		view,
		if isJackpot then PATRIK_JACKPOT else PATRIK_REACTIONS[sector.Kind] or "Adequate."
	)
	highlightRow(view, sector.Index)
	burstConfetti(view)
	playSound(winSound, if isJackpot then 0.85 else 1.25)
	refresh()
end

local function pressSpin()
	local view = window
	if not view then
		return
	end
	if spinState == "Landing" then
		view.Wheel.Finish()
	elseif spinState == "Idle" and hasSpinLeft() then
		requestSpin(view, false)
	elseif spinState == "Idle" then
		view.Wheel.HidePrize()
		showNote(view, "NO FREE SPINS LEFT", GOLD)
	end
end

local function pressPaidSpin()
	local view = window
	if not view or spinState ~= "Idle" then
		return
	end
	if hasSpinLeft() then
		showNote(view, "YOU STILL HAVE A SPIN!", GOLD)
	elseif getBalance() < DailyRewards.PaidSpinCost then
		showNote(view, "YOU NEED " .. formatBalance(DailyRewards.PaidSpinCost), GOLD)
	else
		requestSpin(view, true)
	end
end

-- The first press during a landing skips to the prize, so nobody misses what they won.
local function pressClose()
	local view = window
	if view and spinState == "Landing" then
		view.Wheel.Finish()
	elseif spinState == "Idle" then
		DailyWheelView.Close()
		if onCloseCallback then
			onCloseCallback()
		end
	end
end

local function step(deltaTime: number)
	local view = window
	if not view then
		return
	end
	view.Wheel.Step(deltaTime)
	view.Rays.Rotation = (view.Rays.Rotation + 8 * deltaTime) % 360
	stepConfetti(view, deltaTime)

	if spinState == "Waiting" and os.clock() > lastRequestAt + RESPONSE_TIMEOUT then
		failSpin(view, "NO ANSWER. TRY AGAIN")
	end
	local balance = getBalance()
	if spinState == "Idle" and shownBalance ~= balance then
		shownBalance += (balance - shownBalance) * (1 - math.exp(-9 * deltaTime))
		if math.abs(balance - shownBalance) < 1 then
			shownBalance = balance
		end
		view.Balance.Text = formatBalance(shownBalance)
	end
end

-- Building

local function newFrame(parent: Instance, name: string, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	frame.Parent = parent
	return frame
end

local function newImage(parent: Instance, image: string, size: number, position: UDim2): ImageLabel
	local label = Instance.new("ImageLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = position
	label.Size = UDim2.fromScale(size, size)
	label.BackgroundTransparency = 1
	label.Image = image
	label.Parent = parent
	return label
end

-- TextScaled label with a ceiling
local function newLabel(
	parent: Instance,
	maxTextSize: number,
	props: MonetizationUi.LabelProps
): TextLabel
	props.TextSize = maxTextSize
	return MonetizationUi.Label(parent, props)
end

local function buildEggIcon(holder: Frame, rarity: string)
	local viewport = Instance.new("ViewportFrame")
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(215, 225, 240)
	viewport.LightColor = Color3.fromRGB(255, 252, 245)
	viewport.LightDirection = Vector3.new(-0.5, -1, -1)
	viewport.Parent = holder
	local camera = Instance.new("Camera")
	camera.FieldOfView = 36
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 0.4, 6.4), Vector3.new(0, 0.2, 0))
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local egg = EggModelFactory.BuildEggModel(rarity :: any, {
		Scale = 0.98,
		CFrame = CFrame.Angles(0, math.rad(18), 0),
		Anchored = true,
		AllowTouch = false,
		IncludeGlow = false,
	})
	egg.Model.Parent = viewport
end

local function buildIcon(holder: Frame, sector: Sector)
	if sector.Kind == "Egg" and sector.EggRarity then
		buildEggIcon(holder, sector.EggRarity)
		return
	elseif sector.Kind == "Heat" then
		Theme.CreateIcon(holder, "Flame", UDim2.fromScale(1, 1))
		return
	end
	local image = if sector.Category
		then ICON_BY_CATEGORY[sector.Category]
		else ICON_BY_KIND[sector.Kind]
	local pileAmount = PILE_AMOUNTS[sector.Kind]
	if pileAmount and sector.Amount >= pileAmount then
		newImage(holder, image, 0.7, UDim2.fromScale(0.5, 0.26))
		newImage(holder, image, 0.7, UDim2.fromScale(0.22, 0.66))
		newImage(holder, image, 0.7, UDim2.fromScale(0.78, 0.66))
	else
		newImage(holder, image, 1, UDim2.fromScale(0.5, 0.5))
	end
end

local function buildWheel(parent: Instance, sectors: { Sector }): PrizeWheel.PrizeWheel
	local slices: { PrizeWheel.Slice } = {}
	for index, sector in sectors do
		slices[index] = {
			Color = sector.Color,
			Text = sector.ShortLabel,
			BuildIcon = function(holder: Frame)
				buildIcon(holder, sector)
			end,
		}
	end
	local wheel = PrizeWheel.new(parent, slices, function()
		playSound(tickSound, rng:NextNumber(0.95, 1.1))
	end)
	wheel.Hub.Activated:Connect(pressSpin)
	return wheel
end

local function buildHeader(panel: Frame): (Frame, TextLabel, TextLabel)
	local band = newFrame(panel, "Header", 2)
	band.Size = UDim2.new(1, 0, 0, HEADER_HEIGHT)
	band.BackgroundTransparency = 0
	Theme.AddCorner(band, 14)
	Theme.AddGradient(band, Theme.Palette.GoldTop, Theme.Palette.GoldBottom, 90)
	Theme.AddBorderStroke(band, INK, 4, 0)
	Theme.AddStudSurface(band, 14, 0.5, 22, true)

	local content = newFrame(panel, "HeaderContent", 5)
	newLabel(content, 34, {
		Text = "PRIZE WHEEL",
		Size = UDim2.new(1, -200, 0, 34),
		Position = UDim2.fromOffset(0, 4),
		AlignX = Enum.TextXAlignment.Left,
		Outline = 3.4,
	})
	local quote = newLabel(content, 17, {
		Text = "",
		Size = UDim2.new(1, -200, 0, 18),
		Position = UDim2.fromOffset(0, 37),
		AlignX = Enum.TextXAlignment.Left,
		Outline = 2.4,
	})
	quote.RichText = true

	local chip = newFrame(content, "Balance", 5)
	chip.AnchorPoint = Vector2.new(1, 0.5)
	chip.Position = UDim2.new(1, -TOUCH - 10, 0.5, 0)
	chip.Size = UDim2.fromOffset(126, 38)
	chip.BackgroundTransparency = 0.1
	chip.BackgroundColor3 = Theme.Palette.ModalBg
	Theme.AddCorner(chip, 19)
	Theme.AddBorderStroke(chip, INK, 3, 0)
	local icon = newImage(chip, Theme.Assets.CashStack, 1, UDim2.new(0, 20, 0.5, 0))
	icon.Size = UDim2.fromOffset(38, 38)
	icon.ZIndex = 6
	local balance = newLabel(chip, 21, {
		Text = "",
		Size = UDim2.new(1, -50, 1, -8),
		Position = UDim2.fromOffset(40, 4),
		Color = Theme.Palette.CashNeonGreen,
	})

	MonetizationUi.Button(content, {
		Text = "X",
		Tone = "Red",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(TOUCH, TOUCH),
		OnActivated = pressClose,
	})
	return content, quote, balance
end

local function buildOdds(panel: Frame, sectors: { Sector }): (Frame, UIGridLayout, { UIStroke })
	local odds = newFrame(panel, "Odds", 3)
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(ROW_GAP, ROW_GAP)
	grid.FillDirectionMaxCells = 2
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = odds

	local totalWeight = 0
	for _, sector in sectors do
		totalWeight += sector.Weight
	end
	local strokes: { UIStroke } = {}
	for index, sector in sectors do
		local row = newFrame(odds, sector.Id, 3)
		row.LayoutOrder = index
		row.BackgroundTransparency = 0
		row.BackgroundColor3 = Theme.Palette.CardBgTop
		Theme.AddCorner(row, 8)
		strokes[index] = Theme.AddBorderStroke(row, INK, 2.6, 0)

		local swatch = newFrame(row, "Swatch", 4)
		swatch.Position = UDim2.fromOffset(6, 5)
		swatch.Size = UDim2.new(0, 9, 1, -10)
		swatch.BackgroundTransparency = 0
		swatch.BackgroundColor3 = sector.Color
		Theme.AddCorner(swatch, 4)
		newLabel(row, 20, {
			Text = (parseLabel(sector.Label)),
			Size = UDim2.new(1, -66, 1, -4),
			Position = UDim2.fromOffset(20, 2),
			AlignX = Enum.TextXAlignment.Left,
		})
		newLabel(row, 20, {
			Text = string.format("%g%%", sector.Weight / totalWeight * 100),
			Size = UDim2.new(0, 38, 1, -4),
			Position = UDim2.new(1, -44, 0, 2),
			AlignX = Enum.TextXAlignment.Right,
			Color = GOLD,
		})
	end
	return odds, grid, strokes
end

-- The list lays out the cells, so a button can grow from its middle on hover without moving others.
local function newOffer(
	offers: Frame,
	order: number,
	text: string,
	tone: MonetizationUi.ButtonTone,
	onActivated: () -> ()
): (Frame, TextButton, TextLabel)
	local cell = newFrame(offers, "Offer", 3)
	cell.LayoutOrder = order
	cell.Size = UDim2.new(0, 60, 1, 0)
	local button, label = MonetizationUi.Button(cell, {
		Text = text,
		Tone = tone,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		OnActivated = onActivated,
	})
	return cell, button, label
end

local function buildOffers(panel: Frame): (Frame, TextButton, { RobuxOffer })
	local offers = newFrame(panel, "Offers", 6) -- the price tag overlaps the spin button
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalFlex = Enum.UIFlexAlignment.Fill
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 12)
	list.Parent = offers

	local paidText = "+1 SPIN\n" .. formatBalance(DailyRewards.PaidSpinCost)
	local _, paidOffer = newOffer(offers, 1, paidText, "Gold", pressPaidSpin)

	local robuxOffers: { RobuxOffer } = {}
	for index, pack in ROBUX_PACKS do
		local def = DevProductConfig.GetById(pack.Id)
		if not def then
			continue
		end
		local text = pack.Text .. "\n" .. LivePrice.GetText(pack.Id)
		local cell, button, label = newOffer(offers, 1 + index, text, pack.Tone, function()
			LivePrice.Buy(pack.Id)
		end)
		local tag: TextLabel? = nil
		if pack.ShowTag then
			local createdTag = newLabel(button, 12, {
				Text = "",
				Size = UDim2.fromOffset(66, 17),
				Position = UDim2.new(1, 8, 0, -12),
				AnchorPoint = Vector2.new(1, 0),
				Outline = 1.8,
				ZIndex = 10,
			})
			createdTag.BackgroundTransparency = 0
			createdTag.BackgroundColor3 = Theme.Palette.RedTop
			createdTag.Rotation = 4
			createdTag.Visible = false
			Theme.AddCorner(createdTag, 7)
			Theme.AddBorderStroke(createdTag, INK, 2.4, 0)
			tag = createdTag
		end
		table.insert(robuxOffers, {
			Cell = cell,
			Pack = pack,
			Button = button,
			Label = label,
			Tag = tag,
		})
	end
	return offers, paidOffer, robuxOffers
end

local function buildConfetti(parent: Instance): { Piece }
	local pieces: { Piece } = {}
	for index = 1, CONFETTI_COUNT do
		local frame = newFrame(parent, "Confetti", 9)
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Size = UDim2.fromOffset(if index % 2 == 0 then 8 else 12, 14)
		frame.BackgroundColor3 = CONFETTI_COLORS[index % #CONFETTI_COLORS + 1]
		frame.Visible = false
		Theme.AddCorner(frame, 3)
		pieces[index] = {
			Frame = frame,
			Position = Vector2.zero,
			Velocity = Vector2.zero,
			Spin = 0,
		}
	end
	return pieces
end

-- Clicks on empty parts of the window reach the scrim too, and must not close anything.
local function isInsideWindow(view: Window, point: Vector2): boolean
	for _, area in { view.Panel, view.Wheel.Frame } :: { GuiObject } do
		local offset = point - area.AbsolutePosition
		local size = area.AbsoluteSize
		if offset.X >= 0 and offset.Y >= 0 and offset.X <= size.X and offset.Y <= size.Y then
			return true
		end
	end
	return false
end

local function buildWindow(): Window
	local sectors = DailyRewards.GetActiveWheelSectors(isPupuMode)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PatrykDailyWheelGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ClipToDeviceSafeArea = false -- the rays run to the edge beside a phone's notch
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 28 -- above the HUD, below purchase windows
	gui.Enabled = false
	janitor:Add(gui)

	local scrim = Instance.new("TextButton")
	scrim.Name = "Scrim"
	-- Oversized so the dimming also covers the safe-area margins
	scrim.AnchorPoint = Vector2.new(0.5, 0.5)
	scrim.Position = UDim2.fromScale(0.5, 0.5)
	scrim.Size = UDim2.fromScale(1.5, 1.5)
	scrim.BackgroundColor3 = Color3.fromRGB(10, 8, 26)
	scrim.BackgroundTransparency = 0.06
	scrim.Text = ""
	scrim.AutoButtonColor = false
	scrim.Parent = gui

	local frame = newFrame(gui, "Window", 2)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	local rays = newImage(frame, Theme.Assets.SunburstRays, 1, UDim2.new())
	rays.ImageColor3 = GOLD
	rays.ImageTransparency = 0.55

	local panel = Theme.CreateDarkModal(frame, "Panel", UDim2.new())
	panel.AnchorPoint = Vector2.zero
	panel.ZIndex = 2
	local headerContent, quote, balance = buildHeader(panel)
	local odds, oddsGrid, rowStrokes = buildOdds(panel, sectors)
	local spinButton, spinLabel = MonetizationUi.Button(panel, {
		Text = "",
		Tone = "Lime",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.new(),
		OnActivated = pressSpin,
	})
	local spinTextLimit = spinLabel:FindFirstChildOfClass("UITextSizeConstraint")
	if spinTextLimit then
		spinTextLimit.MaxTextSize = 34
	end
	local offers, paidOffer, robuxOffers = buildOffers(panel)

	local view: Window = {
		Gui = gui,
		Frame = frame,
		Scale = scale,
		Rays = rays,
		Wheel = buildWheel(frame, sectors),
		Panel = panel,
		HeaderContent = headerContent,
		Quote = quote,
		Balance = balance,
		Odds = odds,
		OddsGrid = oddsGrid,
		RowStrokes = rowStrokes,
		SpinButton = spinButton,
		SpinLabel = spinLabel,
		Offers = offers,
		PaidOffer = paidOffer,
		RobuxOffers = robuxOffers,
		Confetti = buildConfetti(frame),
	}
	scrim.Activated:Connect(function(input: InputObject)
		if not isInsideWindow(view, Vector2.new(input.Position.X, input.Position.Y)) then
			pressClose()
		end
	end)
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	return view
end

-- Layout

local function place(object: GuiObject, x: number, y: number, width: number, height: number)
	local anchor = object.AnchorPoint
	object.Position = UDim2.fromOffset(x + width * anchor.X, y + height * anchor.Y)
	object.Size = UDim2.fromOffset(width, height)
end

-- Odds on top, then the big spin button and the offers.
local function layoutControls(view: Window, x: number, y: number, width: number, height: number)
	local offerHeight = math.clamp(height * 0.16, TOUCH, 70)
	local spinHeight = math.clamp(height * 0.18, TOUCH, 80)
	local gap = math.clamp(height * 0.035, GAP, 16)
	local offersTop = y + height - offerHeight
	local oddsHeight = height - offerHeight - gap
	if height >= STACKED_CONTROLS_HEIGHT then
		oddsHeight -= spinHeight + gap
		place(view.SpinButton, x, offersTop - gap - spinHeight, width, spinHeight)
		place(view.Offers, x, offersTop, width, offerHeight)
	else
		oddsHeight -= ROW_GAP -- the price tag sticks out above the offers
		local spinWidth = width * 0.38
		place(view.SpinButton, x, offersTop, spinWidth, offerHeight)
		place(view.Offers, x + spinWidth + gap, offersTop, width - spinWidth - gap, offerHeight)
	end

	local rows = math.ceil(#view.RowStrokes / 2)
	local rowHeight = math.min(54, (oddsHeight + ROW_GAP) / rows - ROW_GAP)
	place(view.Odds, x, y, width, rows * (rowHeight + ROW_GAP) - ROW_GAP)
	view.OddsGrid.CellSize = UDim2.fromOffset((width - ROW_GAP) // 2, rowHeight)
end

-- Fits the window to the screen and returns its scale. Phones keep a scale of 1 so buttons stay
-- thumb-sized: there the wheel and the rows shrink instead.
local function layoutWindow(view: Window): number
	local available = view.Gui.AbsoluteSize
	local portrait = available.X < available.Y * 1.15
	local design = if portrait then PORTRAIT_SIZE else LANDSCAPE_SIZE
	local scale = math.clamp(math.min(available.X / design.X, available.Y / design.Y), 1, MAX_SCALE)
	local width = math.min(design.X, available.X / scale - 2 * MARGIN)
	local height = math.min(design.Y, available.Y / scale - 2 * MARGIN)

	local diameter: number
	local wheelPosition: UDim2
	local inset = PADDING
	if portrait then
		local wheelSpace = height - HEADER_HEIGHT - MIN_CONTROLS_HEIGHT - 2 * GAP - PADDING
		diameter = math.min(width - 2 * MARGIN, wheelSpace / WHEEL_ASPECT)
		local controlsTop = HEADER_HEIGHT + 2 * GAP + diameter * WHEEL_ASPECT
		height = math.min(height, controlsTop + MAX_CONTROLS_HEIGHT + PADDING)
		wheelPosition = UDim2.fromOffset(width / 2, (HEADER_HEIGHT + controlsTop) / 2)
		place(view.Panel, 0, 0, width, height)
		layoutControls(
			view,
			PADDING,
			controlsTop,
			width - 2 * PADDING,
			height - controlsTop - PADDING
		)
	else
		-- The wheel hangs over the left edge of the panel
		diameter = math.min(height / WHEEL_ASPECT, width * 0.5)
		wheelPosition = UDim2.fromOffset(diameter / 2, height / 2)
		local panelLeft = diameter * 0.6
		local panelWidth = width - panelLeft
		local panelHeight = math.max(height * 0.92, math.min(height, 380))
		inset = diameter - panelLeft + 18
		place(view.Panel, panelLeft, (height - panelHeight) / 2, panelWidth, panelHeight)
		local controlsTop = HEADER_HEIGHT + PADDING
		layoutControls(
			view,
			inset,
			controlsTop,
			panelWidth - inset - PADDING,
			panelHeight - controlsTop - PADDING
		)
	end

	view.Frame.Size = UDim2.fromOffset(width, height)
	view.HeaderContent.Position = UDim2.fromOffset(inset, 0)
	view.HeaderContent.Size = UDim2.new(1, -inset - 5, 0, HEADER_HEIGHT)
	view.Wheel.SetDiameter(diameter)
	view.Wheel.Frame.Position = wheelPosition
	view.Rays.Position = wheelPosition
	view.Rays.Size = UDim2.fromOffset(diameter * 2, diameter * 2)
	view.Scale.Scale = scale
	return scale
end

local function getWindow(): Window
	if window then
		return window
	end
	tickSound = newSound("rbxasset://sounds/volume_slider.ogg", 0.5)
	winSound = newSound("rbxasset://sounds/impact_explosion_03.mp3", 0.5)
	local view = buildWindow()
	window = view

	janitor:Add(view.Gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		layoutWindow(view)
	end))
	janitor:Add(LivePrice.Observe(refresh))
	for _, attribute in { "BonusWheelSpins", "PaidRandomItemsRestricted" } do
		janitor:Add(localPlayer:GetAttributeChangedSignal(attribute):Connect(refresh))
	end
	janitor:Add(localPlayer:GetAttributeChangedSignal("InRunZone"):Connect(function()
		if localPlayer:GetAttribute("InRunZone") == true then
			DailyWheelView.Close()
		end
	end))
	if isPupuMode then
		-- Answers to the Robux offers; the HUD's own banner is behind the scrim
		local notice = Remotes.GetEvent(Remotes.EventNames.DevProductNotice)
		janitor:Add(notice.OnClientEvent:Connect(function(payload: unknown)
			local message = if typeof(payload) == "table" then (payload :: any).Message else nil
			if typeof(message) == "string" and spinState == "Idle" then
				showNote(view, message, WHITE)
			end
		end))
	end
	return view
end

-- Public API

function DailyWheelView.Init()
	isPupuMode = Workspace:FindFirstChild("World") ~= nil
end

function DailyWheelView.SetCallbacks(onSpin: (boolean) -> (), onClose: () -> ())
	onSpinCallback = onSpin
	onCloseCallback = onClose
end

function DailyWheelView.UpdateCooldown(nextFreeSpinAt: number)
	nextFreeAt = nextFreeSpinAt
	refresh()
end

function DailyWheelView.ShowError(message: string)
	if window then
		failSpin(window, message)
	end
end

function DailyWheelView.IsOpen(): boolean
	return window ~= nil and window.Gui.Enabled
end

function DailyWheelView.Open(nextFreeSpinAt: number)
	nextFreeAt = nextFreeSpinAt
	if DailyWheelView.IsOpen() then
		refresh()
		return
	end
	local view = getWindow()
	-- A spin that was still running when the window closed simply continues
	if spinState == "Idle" then
		view.Wheel.HidePrize()
		highlightRow(view, nil)
		setQuote(view, PATRIK_IDLE)
		noteExpiresAt = 0
		shownBalance = getBalance()
		view.Balance.Text = formatBalance(shownBalance)
	end
	view.Gui.Enabled = true
	MonetizationUi.SetPlayerListHidden(view.Gui, true)
	local scale = layoutWindow(view)
	view.Scale.Scale = scale * 0.85
	TweenService:Create(
		view.Scale,
		TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = scale }
	):Play()
	refresh()
	stepConnection = RunService.PreRender:Connect(step)
end

function DailyWheelView.Close()
	if stepConnection then
		stepConnection:Disconnect()
		stepConnection = nil
	end
	if window then
		window.Gui.Enabled = false
		MonetizationUi.SetPlayerListHidden(window.Gui, false)
	end
end

function DailyWheelView.PlaySpinResult(
	sectorIndex: number,
	rewardLabel: string,
	nextFreeSpinAt: number
)
	nextFreeAt = nextFreeSpinAt
	local view = window
	local sector = DailyRewards.GetActiveWheelSectors(isPupuMode)[sectorIndex]
	if not view or not sector then
		return
	end
	local name, isJackpot = parseLabel(sector.Label)
	spinState = "Landing"
	view.Wheel.LandOn({
		Index = sectorIndex,
		Title = if isJackpot then "JACKPOT!" else "YOU WON",
		Text = name,
		OnShown = function()
			onPrizeShown(view, sector, rewardLabel, isJackpot)
		end,
	})
	refresh()
end

function DailyWheelView.Destroy()
	DailyWheelView.Close()
	janitor:Cleanup()
	window = nil
	spinState = "Idle"
end

return DailyWheelView
