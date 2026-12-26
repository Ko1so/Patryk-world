--!strict
-- Lane B (HYPPY Client): HeistHudView (Order = 61)
-- Mobile-safe (CoreUISafeInsets) Steal an Egg HUD:
--   - BouncePad timing/charge sweet-spot meter (Space or tap -> RequestBounceLaunch)
--   - Active Carried Egg & Shield indicator strip
--   - Live Top Server Heist Alert Banner (Epic+ pickups, mid-escape steals, Mythic spawns, Extractions)
--   - Ergonomic PC + Mobile Combat Tool buttons (CARROT BAT [F] & CABBAGE TRAP [G]) with cooldown bars
--     positioned cleanly clear of mobile Jump & Slide buttons.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local SkyBiomeConfig = require(ConfigFolder:WaitForChild("SkyBiomeConfig") :: ModuleScript)
local ToolConfig = require(ConfigFolder:WaitForChild("ToolConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local SkyBiomeController = require(
	script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("SkyBiomeController") :: ModuleScript
)

local BOUNCE_PAD_DETECT_RADIUS = 18.5
local CHARGE_SWEEP_SPEED = 2.6

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local screenGui: ScreenGui? = nil
local topBanner: Frame? = nil
local topBannerLabel: TextLabel? = nil
local topBannerStroke: UIStroke? = nil
local bannerGen = 0

local chargeFrame: Frame? = nil
local chargeNeedle: Frame? = nil
local chargeTitle: TextLabel? = nil
local chargeClock = 0
local nearBouncePad = false

local shieldFrame: Frame? = nil
local shieldLabel: TextLabel? = nil
local shieldStroke: UIStroke? = nil

local combatContainer: Frame? = nil
local batSubLabel: TextLabel? = nil
local cabbageSubLabel: TextLabel? = nil

-- Jump Power Passive Pill, Upgradeable Dance Pad & Big Red STOP Sign (M10-04 + M10-05)
local trainDock: Frame? = nil
local trainPowerLabel: TextLabel? = nil
local trainBestLabel: TextLabel? = nil
local passiveUpgradeLabel: TextLabel? = nil
local passiveUpgradeStroke: UIStroke? = nil

local stopPanel: Frame? = nil
local stopPowerLabel: TextLabel? = nil
local danceUpgradeLabel: TextLabel? = nil
local danceUpgradeStroke: UIStroke? = nil
local lastManualTrainAt = 0

-- Live Space-Jump Altitude, Full-Screen Biome Wash & Changing Biome HUD
local biomeVignette: Frame? = nil
local biomeVignetteStroke: UIStroke? = nil
local ascentPanel: Frame? = nil
local ascentStroke: UIStroke? = nil
local ascentAltLabel: TextLabel? = nil
local ascentBiomeLabel: TextLabel? = nil
local ascentNextLabel: TextLabel? = nil
local ascentProgFill: Frame? = nil
local ascentTimingLabel: TextLabel? = nil
local lastFlashedBiomeName: string? = nil

local batReadyAt = 0
local cabbageReadyAt = 0

local requestBounceRemote: RemoteEvent? = nil
local requestTrainRemote: RemoteEvent? = nil
local requestStopTrainRemote: RemoteEvent? = nil
local requestUpgradePadRemote: RemoteEvent? = nil
local requestUseToolRemote: RemoteEvent? = nil

local function getCurrentChargeAlpha(): number
	-- Sweet spot is at center (0.5) -> returns 1.0 at center, tapering down to 0.25 at edges
	local pos = 0.5 + 0.5 * math.sin(chargeClock)
	local distFromCenter = math.abs(pos - 0.5) * 2
	return math.clamp(1.0 - distFromCenter * 0.75, 0.25, 1.0)
end

local function triggerBounceLaunch()
	if not nearBouncePad or not requestBounceRemote or SkyBiomeController.IsSpaceLaunching() then
		return
	end
	local alpha = getCurrentChargeAlpha()
	local label = SkyBiomeConfig.EvaluateTiming(alpha)
	requestBounceRemote:FireServer({
		ChargeAlpha = alpha,
	})
	if chargeTitle then
		chargeTitle.Text = if label == "PERFECT!"
			then "PERFECT LAUNCH! (1.35x)"
			elseif label == "GREAT!" then "GREAT LAUNCH! (1.15x)"
			else "SPACE LAUNCH!"
	end
end

local function triggerTrainPower()
	local now = os.clock()
	if (now - lastManualTrainAt) < 0.34 or not requestTrainRemote then
		return
	end
	if SkyBiomeController.IsSpaceLaunching() then
		return
	end
	if not SkyBiomeController.IsDanceTraining() then
		return
	end
	lastManualTrainAt = now
	requestTrainRemote:FireServer()
end

local function triggerStopTraining()
	if not requestStopTrainRemote or not SkyBiomeController.IsDanceTraining() then
		return
	end
	requestStopTrainRemote:FireServer()
end

local function triggerUpgradeDancePad()
	if not requestUpgradePadRemote then
		return
	end
	requestUpgradePadRemote:FireServer()
end

local function triggerCarrotBat()
	local now = os.clock()
	if now < batReadyAt or not requestUseToolRemote then
		return
	end
	if localPlayer:GetAttribute("InRunZone") ~= true then
		return
	end
	batReadyAt = now + ToolConfig.CarrotBat.CooldownSeconds
	requestUseToolRemote:FireServer({
		ToolId = "CarrotBat",
	})
end

local function triggerStickyCabbage()
	local now = os.clock()
	if now < cabbageReadyAt or not requestUseToolRemote then
		return
	end
	if localPlayer:GetAttribute("InRunZone") ~= true then
		return
	end
	local toolDef = ToolConfig.GetTool("StickyCabbage")
	local cd = if toolDef then toolDef.CooldownSeconds else 4.0
	cabbageReadyAt = now + cd
	requestUseToolRemote:FireServer({
		ToolId = "StickyCabbage",
	})
end

local function showTopBanner(message: string, accent: Color3)
	if not topBanner or not topBannerLabel or not topBannerStroke then
		return
	end
	bannerGen += 1
	local myGen = bannerGen

	topBannerLabel.Text = message
	topBannerLabel.TextColor3 = Color3.fromRGB(255, 252, 244)
	topBannerStroke.Color = accent
	topBanner.Visible = true
	topBanner.Position = UDim2.new(0.5, 0, 0, -48)

	TweenService:Create(
		topBanner,
		TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0, 56) }
	):Play()

	task.delay(4.2, function()
		if bannerGen ~= myGen or not topBanner then
			return
		end
		local outTween = TweenService:Create(
			topBanner,
			TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Position = UDim2.new(0.5, 0, 0, -56) }
		)
		outTween:Play()
		outTween.Completed:Once(function()
			if bannerGen == myGen and topBanner then
				topBanner.Visible = false
			end
		end)
	end)
end

local function buildUi()
	if screenGui then
		return
	end
	local pg = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuHeistHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 14
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = pg
	screenGui = gui
	globalJanitor:Add(gui)

	-- 1. Live Server Heist Top Banner (Modern 2026 Glassmorphic Pill)
	local banner = Instance.new("Frame")
	banner.Name = "HeistTopBanner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 56)
	banner.Size = UDim2.fromOffset(456, 44)
	banner.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	banner.BackgroundTransparency = 0.08
	banner.BorderSizePixel = 0
	banner.Visible = false
	banner.Parent = gui
	topBanner = banner

	local bCorner = Instance.new("UICorner")
	bCorner.CornerRadius = UDim.new(0, 14)
	bCorner.Parent = banner

	local bGrad = Instance.new("UIGradient")
	bGrad.Color = ColorSequence.new(Color3.fromRGB(24, 34, 58), Color3.fromRGB(13, 18, 32))
	bGrad.Rotation = 90
	bGrad.Parent = banner

	local bStroke = Instance.new("UIStroke")
	bStroke.Color = GameConfig.Colors.ExtractionPortal
	bStroke.Thickness = 2.2
	bStroke.Parent = banner
	topBannerStroke = bStroke

	local bLabel = Instance.new("TextLabel")
	bLabel.Size = UDim2.new(1, -18, 1, 0)
	bLabel.Position = UDim2.fromOffset(9, 0)
	bLabel.BackgroundTransparency = 1
	bLabel.Font = Enum.Font.FredokaOne
	bLabel.Text = ""
	bLabel.TextColor3 = Color3.fromRGB(255, 252, 244)
	bLabel.TextScaled = true
	bLabel.Parent = banner
	topBannerLabel = bLabel

	-- 2. BouncePad Sweet-Spot Timing Charge Meter (Bottom-Center)
	local cFrame = Instance.new("Frame")
	cFrame.Name = "BounceChargeBar"
	cFrame.AnchorPoint = Vector2.new(0.5, 1)
	cFrame.Position = UDim2.new(0.5, 0, 1, -118)
	cFrame.Size = UDim2.fromOffset(250, 54)
	cFrame.BackgroundColor3 = Color3.fromRGB(16, 22, 36)
	cFrame.BackgroundTransparency = 0.16
	cFrame.BorderSizePixel = 0
	cFrame.Visible = false
	cFrame.Parent = gui
	chargeFrame = cFrame

	local cCorner = Instance.new("UICorner")
	cCorner.CornerRadius = UDim.new(0, 12)
	cCorner.Parent = cFrame

	local cStroke = Instance.new("UIStroke")
	cStroke.Color = GameConfig.Colors.BouncePad
	cStroke.Thickness = 2.2
	cStroke.Parent = cFrame

	local cTitle = Instance.new("TextLabel")
	cTitle.Size = UDim2.new(1, -12, 0, 22)
	cTitle.Position = UDim2.fromOffset(6, 4)
	cTitle.BackgroundTransparency = 1
	cTitle.Font = Enum.Font.FredokaOne
	cTitle.Text = "SPACE JUMP TIMING [SPACE / TAP]"
	cTitle.TextColor3 = GameConfig.Colors.BouncePad
	cTitle.TextSize = 14
	cTitle.Parent = cFrame
	chargeTitle = cTitle

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -20, 0, 16)
	track.Position = UDim2.fromOffset(10, 30)
	track.BackgroundColor3 = Color3.fromRGB(34, 42, 62)
	track.BorderSizePixel = 0
	track.Parent = cFrame

	local tCorner = Instance.new("UICorner")
	tCorner.CornerRadius = UDim.new(0, 8)
	tCorner.Parent = track

	-- GREAT (1.15x) gold shoulders flanking PERFECT (1.35x) green center!
	local greatZone = Instance.new("Frame")
	greatZone.AnchorPoint = Vector2.new(0.5, 0)
	greatZone.Position = UDim2.fromScale(0.5, 0)
	greatZone.Size = UDim2.fromScale(0.48, 1)
	greatZone.BackgroundColor3 = Color3.fromRGB(255, 205, 55)
	greatZone.BorderSizePixel = 0
	greatZone.Parent = track
	local gCorner = Instance.new("UICorner")
	gCorner.CornerRadius = UDim.new(0, 6)
	gCorner.Parent = greatZone

	local sweetSpot = Instance.new("Frame")
	sweetSpot.AnchorPoint = Vector2.new(0.5, 0)
	sweetSpot.Position = UDim2.fromScale(0.5, 0)
	sweetSpot.Size = UDim2.fromScale(0.18, 1)
	sweetSpot.BackgroundColor3 = Color3.fromRGB(80, 255, 115)
	sweetSpot.BorderSizePixel = 0
	sweetSpot.Parent = track

	local sCorner = Instance.new("UICorner")
	sCorner.CornerRadius = UDim.new(0, 6)
	sCorner.Parent = sweetSpot

	local needle = Instance.new("Frame")
	needle.AnchorPoint = Vector2.new(0.5, 0.5)
	needle.Position = UDim2.fromScale(0.5, 0.5)
	needle.Size = UDim2.new(0, 8, 1, 6)
	needle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	needle.BorderSizePixel = 0
	needle.Parent = track
	chargeNeedle = needle

	local nCorner = Instance.new("UICorner")
	nCorner.CornerRadius = UDim.new(0, 4)
	nCorner.Parent = needle

	-- Tap button overlay on the Bounce Charge Bar for mobile convenience
	local tapBtn = Instance.new("TextButton")
	tapBtn.Size = UDim2.fromScale(1, 1)
	tapBtn.BackgroundTransparency = 1
	tapBtn.Text = ""
	tapBtn.Parent = cFrame
	globalJanitor:Add(tapBtn.Activated:Connect(triggerBounceLaunch))

	-- 3. Active Carrier Shield & Egg Bar (Bottom-Center above Gadget bar)
	local sFrame = Instance.new("Frame")
	sFrame.Name = "CarrierShieldBar"
	sFrame.AnchorPoint = Vector2.new(0.5, 1)
	sFrame.Position = UDim2.new(0.5, 0, 1, -72)
	sFrame.Size = UDim2.fromOffset(290, 38)
	sFrame.BackgroundColor3 = Color3.fromRGB(16, 20, 34)
	sFrame.BackgroundTransparency = 0.14
	sFrame.BorderSizePixel = 0
	sFrame.Visible = false
	sFrame.Parent = gui
	shieldFrame = sFrame

	local shCorner = Instance.new("UICorner")
	shCorner.CornerRadius = UDim.new(0, 10)
	shCorner.Parent = sFrame

	local shStroke = Instance.new("UIStroke")
	shStroke.Color = GameConfig.Colors.ExtractionPortal
	shStroke.Thickness = 2.2
	shStroke.Parent = sFrame
	shieldStroke = shStroke

	local shLabel = Instance.new("TextLabel")
	shLabel.Size = UDim2.new(1, -16, 1, 0)
	shLabel.Position = UDim2.fromOffset(8, 0)
	shLabel.BackgroundTransparency = 1
	shLabel.Font = Enum.Font.FredokaOne
	shLabel.Text = ""
	shLabel.TextColor3 = Color3.fromRGB(255, 240, 165)
	shLabel.TextSize = 15
	shLabel.Parent = sFrame
	shieldLabel = shLabel

	-- 4. Ergonomic PC + Mobile Combat Tool Buttons (clear of mobile Jump & Slide buttons!)
	local cWrap = Instance.new("Frame")
	cWrap.Name = "HeistCombatButtons"
	cWrap.AnchorPoint = Vector2.new(1, 1)
	cWrap.Position = UDim2.new(1, -124, 1, -24)
	cWrap.Size = UDim2.fromOffset(212, 62)
	cWrap.BackgroundTransparency = 1
	cWrap.Visible = false
	cWrap.Parent = gui
	combatContainer = cWrap

	local function makeToolBtn(
		name: string,
		xOffset: number,
		title: string,
		sub: string,
		accent: Color3
	): (TextButton, TextLabel)
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.Position = UDim2.fromOffset(xOffset, 0)
		btn.Size = UDim2.fromOffset(100, 60)
		btn.BackgroundColor3 = Color3.fromRGB(18, 24, 38)
		btn.BackgroundTransparency = 0.14
		btn.Text = ""
		btn.AutoButtonColor = true
		btn.Parent = cWrap

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 12)
		corner.Parent = btn

		local stroke = Instance.new("UIStroke")
		stroke.Color = accent
		stroke.Thickness = 2.2
		stroke.Parent = btn

		local tLbl = Instance.new("TextLabel")
		tLbl.Size = UDim2.new(1, -8, 0, 26)
		tLbl.Position = UDim2.fromOffset(4, 6)
		tLbl.BackgroundTransparency = 1
		tLbl.Font = Enum.Font.FredokaOne
		tLbl.Text = title
		tLbl.TextColor3 = accent
		tLbl.TextSize = 13
		tLbl.Parent = btn

		local sLbl = Instance.new("TextLabel")
		sLbl.Size = UDim2.new(1, -8, 0, 20)
		sLbl.Position = UDim2.fromOffset(4, 34)
		sLbl.BackgroundTransparency = 1
		sLbl.Font = Enum.Font.GothamBold
		sLbl.Text = sub
		sLbl.TextColor3 = Color3.fromRGB(235, 242, 255)
		sLbl.TextSize = 12
		sLbl.Parent = btn

		return btn, sLbl
	end

	local bBtn, bSub =
		makeToolBtn("CarrotBatBtn", 112, "CARROT BAT", "[F] READY", Color3.fromRGB(255, 168, 52))
	batSubLabel = bSub
	globalJanitor:Add(bBtn.Activated:Connect(triggerCarrotBat))

	local cbBtn, cbSub = makeToolBtn(
		"StickyCabbageBtn",
		0,
		"CABBAGE TRAP",
		"[G] READY",
		Color3.fromRGB(95, 242, 118)
	)
	cabbageSubLabel = cbSub
	globalJanitor:Add(cbBtn.Activated:Connect(triggerStickyCabbage))

	-- 5a. Clean Passive Jump Power Glass Card + Quick Dance Pad Upgrade Button (Bottom-Center)
	local tDock = Instance.new("Frame")
	tDock.Name = "LegTrainingDock"
	tDock.AnchorPoint = Vector2.new(0.5, 1)
	tDock.Position = UDim2.new(0.5, 0, 1, -18)
	tDock.Size = UDim2.fromOffset(332, 86)
	tDock.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	tDock.BackgroundTransparency = 0.10
	tDock.BorderSizePixel = 0
	tDock.Visible = false
	tDock.Parent = gui
	trainDock = tDock

	local tdCorner = Instance.new("UICorner")
	tdCorner.CornerRadius = UDim.new(0, 16)
	tdCorner.Parent = tDock

	local tdGrad = Instance.new("UIGradient")
	tdGrad.Color = ColorSequence.new(Color3.fromRGB(24, 34, 58), Color3.fromRGB(12, 18, 32))
	tdGrad.Rotation = 90
	tdGrad.Parent = tDock

	local tdStroke = Instance.new("UIStroke")
	tdStroke.Color = Color3.fromRGB(72, 238, 138)
	tdStroke.Thickness = 2.0
	tdStroke.Transparency = 0.15
	tdStroke.Parent = tDock

	local tpLbl = Instance.new("TextLabel")
	tpLbl.Position = UDim2.fromOffset(12, 5)
	tpLbl.Size = UDim2.new(0.60, 0, 0, 22)
	tpLbl.BackgroundTransparency = 1
	tpLbl.Font = Enum.Font.FredokaOne
	tpLbl.Text = "JUMP POWER: 10"
	tpLbl.TextColor3 = Color3.fromRGB(255, 224, 82)
	tpLbl.TextSize = 16
	tpLbl.TextXAlignment = Enum.TextXAlignment.Left
	tpLbl.Parent = tDock
	trainPowerLabel = tpLbl

	local tbLbl = Instance.new("TextLabel")
	tbLbl.Position = UDim2.new(0.60, 0, 0, 6)
	tbLbl.Size = UDim2.new(0.40, -12, 0, 20)
	tbLbl.BackgroundTransparency = 1
	tbLbl.Font = Enum.Font.GothamBold
	tbLbl.Text = "BEST: 0"
	tbLbl.TextColor3 = Color3.fromRGB(170, 218, 255)
	tbLbl.TextSize = 12
	tbLbl.TextXAlignment = Enum.TextXAlignment.Right
	tbLbl.Parent = tDock
	trainBestLabel = tbLbl

	local tHint = Instance.new("TextLabel")
	tHint.Position = UDim2.fromOffset(12, 26)
	tHint.Size = UDim2.new(1, -24, 0, 16)
	tHint.BackgroundTransparency = 1
	tHint.Font = Enum.Font.GothamBold
	tHint.Text = "Step on your Plot's LEG DANCE PAD to Train!"
	tHint.TextColor3 = Color3.fromRGB(145, 255, 175)
	tHint.TextSize = 11
	tHint.TextXAlignment = Enum.TextXAlignment.Center
	tHint.Parent = tDock

	local pUpBtn = Instance.new("TextButton")
	pUpBtn.Name = "UpgradePadPassiveBtn"
	pUpBtn.Position = UDim2.fromOffset(12, 46)
	pUpBtn.Size = UDim2.new(1, -24, 0, 28)
	pUpBtn.BackgroundColor3 = Color3.fromRGB(26, 38, 58)
	pUpBtn.Text = ""
	pUpBtn.AutoButtonColor = true
	pUpBtn.Parent = tDock
	local puCorner = Instance.new("UICorner")
	puCorner.CornerRadius = UDim.new(0, 8)
	puCorner.Parent = pUpBtn
	local puStroke = Instance.new("UIStroke")
	puStroke.Color = Color3.fromRGB(255, 215, 70)
	puStroke.Thickness = 1.8
	puStroke.Parent = pUpBtn
	passiveUpgradeStroke = puStroke

	local puLbl = Instance.new("TextLabel")
	puLbl.Size = UDim2.fromScale(1, 1)
	puLbl.BackgroundTransparency = 1
	puLbl.Font = Enum.Font.FredokaOne
	puLbl.Text = "UPGRADE DANCE PAD LV.2 ($250 · 1.75x)"
	puLbl.TextColor3 = Color3.fromRGB(255, 232, 115)
	puLbl.TextSize = 13
	puLbl.Parent = pUpBtn
	passiveUpgradeLabel = puLbl
	globalJanitor:Add(pUpBtn.Activated:Connect(triggerUpgradeDancePad))

	-- 5b. BIG ICONIC RED STOP SIGN + IN-DANCE UPGRADE PANEL (Shown while Dance-Training!)
	local sPanel = Instance.new("Frame")
	sPanel.Name = "StopTrainingPanel"
	sPanel.AnchorPoint = Vector2.new(0.5, 1)
	sPanel.Position = UDim2.new(0.5, 0, 1, -20)
	sPanel.Size = UDim2.fromOffset(396, 134)
	sPanel.BackgroundTransparency = 1
	sPanel.Visible = false
	sPanel.Parent = gui
	stopPanel = sPanel

	local spHeader = Instance.new("Frame")
	spHeader.AnchorPoint = Vector2.new(0.5, 0)
	spHeader.Position = UDim2.fromScale(0.5, 0)
	spHeader.Size = UDim2.fromOffset(340, 34)
	spHeader.BackgroundColor3 = Color3.fromRGB(16, 24, 38)
	spHeader.BackgroundTransparency = 0.1
	spHeader.BorderSizePixel = 0
	spHeader.Parent = sPanel
	local sphCorner = Instance.new("UICorner")
	sphCorner.CornerRadius = UDim.new(0, 10)
	sphCorner.Parent = spHeader
	local sphStroke = Instance.new("UIStroke")
	sphStroke.Color = Color3.fromRGB(80, 255, 130)
	sphStroke.Thickness = 2.2
	sphStroke.Parent = spHeader

	local spLbl = Instance.new("TextLabel")
	spLbl.Size = UDim2.new(1, -12, 1, 0)
	spLbl.Position = UDim2.fromOffset(6, 0)
	spLbl.BackgroundTransparency = 1
	spLbl.Font = Enum.Font.FredokaOne
	spLbl.Text = "DANCING! JUMP POWER: 10"
	spLbl.TextColor3 = Color3.fromRGB(80, 255, 130)
	spLbl.TextSize = 16
	spLbl.Parent = spHeader
	stopPowerLabel = spLbl

	-- Big Red STOP Sign Button (left-center)
	local stopBtn = Instance.new("TextButton")
	stopBtn.Name = "StopTrainingButton"
	stopBtn.AnchorPoint = Vector2.new(0, 1)
	stopBtn.Position = UDim2.fromScale(0, 1)
	stopBtn.Size = UDim2.fromOffset(216, 90)
	stopBtn.BackgroundColor3 = Color3.fromRGB(224, 28, 36)
	stopBtn.Text = ""
	stopBtn.AutoButtonColor = true
	stopBtn.Parent = sPanel

	local sbCorner = Instance.new("UICorner")
	sbCorner.CornerRadius = UDim.new(0, 20)
	sbCorner.Parent = stopBtn

	local sbOuterStroke = Instance.new("UIStroke")
	sbOuterStroke.Color = Color3.fromRGB(255, 255, 255)
	sbOuterStroke.Thickness = 4.5
	sbOuterStroke.Parent = stopBtn

	local sbInnerFrame = Instance.new("Frame")
	sbInnerFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	sbInnerFrame.Position = UDim2.fromScale(0.5, 0.5)
	sbInnerFrame.Size = UDim2.new(1, -14, 1, -14)
	sbInnerFrame.BackgroundTransparency = 1
	sbInnerFrame.Parent = stopBtn
	local sbiCorner = Instance.new("UICorner")
	sbiCorner.CornerRadius = UDim.new(0, 14)
	sbiCorner.Parent = sbInnerFrame
	local sbiStroke = Instance.new("UIStroke")
	sbiStroke.Color = Color3.fromRGB(255, 235, 235)
	sbiStroke.Thickness = 2.2
	sbiStroke.Parent = sbInnerFrame

	local stopTitle = Instance.new("TextLabel")
	stopTitle.Position = UDim2.fromOffset(0, 8)
	stopTitle.Size = UDim2.new(1, 0, 0, 48)
	stopTitle.BackgroundTransparency = 1
	stopTitle.Font = Enum.Font.FredokaOne
	stopTitle.Text = "STOP"
	stopTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	stopTitle.TextStrokeColor3 = Color3.fromRGB(90, 0, 0)
	stopTitle.TextStrokeTransparency = 0.2
	stopTitle.TextSize = 42
	stopTitle.Parent = stopBtn

	local stopSub = Instance.new("TextLabel")
	stopSub.Position = UDim2.fromOffset(0, 56)
	stopSub.Size = UDim2.new(1, 0, 0, 20)
	stopSub.BackgroundTransparency = 1
	stopSub.Font = Enum.Font.GothamBlack
	stopSub.Text = "CLICK TO LEAVE PAD"
	stopSub.TextColor3 = Color3.fromRGB(255, 235, 235)
	stopSub.TextSize = 11
	stopSub.Parent = stopBtn

	globalJanitor:Add(stopBtn.Activated:Connect(triggerStopTraining))

	-- Instant Mid-Dance Pad Upgrade Button right next to STOP!
	local dUpBtn = Instance.new("TextButton")
	dUpBtn.Name = "UpgradePadDanceBtn"
	dUpBtn.AnchorPoint = Vector2.new(1, 1)
	dUpBtn.Position = UDim2.fromScale(1, 1)
	dUpBtn.Size = UDim2.fromOffset(168, 90)
	dUpBtn.BackgroundColor3 = Color3.fromRGB(22, 34, 54)
	dUpBtn.Text = ""
	dUpBtn.AutoButtonColor = true
	dUpBtn.Parent = sPanel
	local duCorner = Instance.new("UICorner")
	duCorner.CornerRadius = UDim.new(0, 16)
	duCorner.Parent = dUpBtn
	local duStroke = Instance.new("UIStroke")
	duStroke.Color = Color3.fromRGB(255, 215, 70)
	duStroke.Thickness = 3.2
	duStroke.Parent = dUpBtn
	danceUpgradeStroke = duStroke

	local duLbl = Instance.new("TextLabel")
	duLbl.Position = UDim2.fromOffset(8, 8)
	duLbl.Size = UDim2.new(1, -16, 1, -16)
	duLbl.BackgroundTransparency = 1
	duLbl.Font = Enum.Font.FredokaOne
	duLbl.Text = "UPGRADE PAD\nLV.2 ($250)\n1.75x POWER"
	duLbl.TextColor3 = Color3.fromRGB(255, 232, 115)
	duLbl.TextWrapped = true
	duLbl.TextSize = 15
	duLbl.Parent = dUpBtn
	danceUpgradeLabel = duLbl
	globalJanitor:Add(dUpBtn.Activated:Connect(triggerUpgradeDancePad))

	-- 6a. Full-Screen Biome Background Vignette Wash (showcases active Space Biome around screen edge!)
	local bVig = Instance.new("Frame")
	bVig.Name = "SpaceBiomeVignette"
	bVig.Size = UDim2.fromScale(1, 1)
	bVig.BackgroundColor3 = Color3.fromRGB(75, 225, 255)
	bVig.BackgroundTransparency = 0.90
	bVig.BorderSizePixel = 0
	bVig.Visible = false
	bVig.ZIndex = 0
	bVig.Parent = gui
	biomeVignette = bVig

	local bvStroke = Instance.new("UIStroke")
	bvStroke.Color = Color3.fromRGB(75, 225, 255)
	bvStroke.Thickness = 14
	bvStroke.Transparency = 0.35
	bvStroke.Parent = bVig
	biomeVignetteStroke = bvStroke

	-- 6. Live Space-Jump Altitude & Changing Biome Glass Card (Top-Center during rocket climb!)
	local aPanel = Instance.new("Frame")
	aPanel.Name = "SpaceAscentPanel"
	aPanel.AnchorPoint = Vector2.new(0.5, 0)
	aPanel.Position = UDim2.new(0.5, 0, 0, 106)
	aPanel.Size = UDim2.fromOffset(344, 100)
	aPanel.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	aPanel.BackgroundTransparency = 0.08
	aPanel.BorderSizePixel = 0
	aPanel.Visible = false
	aPanel.Parent = gui
	ascentPanel = aPanel

	local apCorner = Instance.new("UICorner")
	apCorner.CornerRadius = UDim.new(0, 16)
	apCorner.Parent = aPanel

	local apGrad = Instance.new("UIGradient")
	apGrad.Color = ColorSequence.new(Color3.fromRGB(24, 34, 60), Color3.fromRGB(12, 17, 30))
	apGrad.Rotation = 90
	apGrad.Parent = aPanel

	local apStroke = Instance.new("UIStroke")
	apStroke.Color = Color3.fromRGB(75, 225, 255)
	apStroke.Thickness = 2.2
	apStroke.Parent = aPanel
	ascentStroke = apStroke

	local aAlt = Instance.new("TextLabel")
	aAlt.Position = UDim2.fromOffset(14, 6)
	aAlt.Size = UDim2.new(0.62, 0, 0, 32)
	aAlt.BackgroundTransparency = 1
	aAlt.Font = Enum.Font.FredokaOne
	aAlt.Text = "0 STUDS"
	aAlt.TextColor3 = Color3.fromRGB(255, 255, 255)
	aAlt.TextSize = 26
	aAlt.TextXAlignment = Enum.TextXAlignment.Left
	aAlt.Parent = aPanel
	ascentAltLabel = aAlt

	local aTiming = Instance.new("TextLabel")
	aTiming.Position = UDim2.new(0.62, 0, 0, 8)
	aTiming.Size = UDim2.new(0.38, -12, 0, 26)
	aTiming.BackgroundTransparency = 1
	aTiming.Font = Enum.Font.FredokaOne
	aTiming.Text = "PERFECT! 1.35x"
	aTiming.TextColor3 = Color3.fromRGB(80, 255, 130)
	aTiming.TextSize = 15
	aTiming.TextXAlignment = Enum.TextXAlignment.Right
	aTiming.Parent = aPanel
	ascentTimingLabel = aTiming

	local aBiome = Instance.new("TextLabel")
	aBiome.Position = UDim2.fromOffset(14, 40)
	aBiome.Size = UDim2.new(1, -28, 0, 22)
	aBiome.BackgroundTransparency = 1
	aBiome.Font = Enum.Font.FredokaOne
	aBiome.Text = "CLOUD KINGDOM · STAGE I"
	aBiome.TextColor3 = Color3.fromRGB(75, 225, 255)
	aBiome.TextSize = 17
	aBiome.TextXAlignment = Enum.TextXAlignment.Left
	aBiome.Parent = aPanel
	ascentBiomeLabel = aBiome

	local aTrack = Instance.new("Frame")
	aTrack.Position = UDim2.fromOffset(14, 66)
	aTrack.Size = UDim2.new(1, -28, 0, 9)
	aTrack.BackgroundColor3 = Color3.fromRGB(34, 42, 64)
	aTrack.BorderSizePixel = 0
	aTrack.Parent = aPanel
	local atCorner = Instance.new("UICorner")
	atCorner.CornerRadius = UDim.new(0, 5)
	atCorner.Parent = aTrack

	local aFill = Instance.new("Frame")
	aFill.Size = UDim2.fromScale(0.1, 1)
	aFill.BackgroundColor3 = Color3.fromRGB(75, 225, 255)
	aFill.BorderSizePixel = 0
	aFill.Parent = aTrack
	ascentProgFill = aFill
	local afCorner = Instance.new("UICorner")
	afCorner.CornerRadius = UDim.new(0, 5)
	afCorner.Parent = aFill

	local aNext = Instance.new("TextLabel")
	aNext.Position = UDim2.fromOffset(14, 77)
	aNext.Size = UDim2.new(1, -28, 0, 16)
	aNext.BackgroundTransparency = 1
	aNext.Font = Enum.Font.GothamBold
	aNext.Text = "NEXT BIOME: EMERALD SKYLINE (340)"
	aNext.TextColor3 = Color3.fromRGB(205, 222, 248)
	aNext.TextSize = 11
	aNext.TextXAlignment = Enum.TextXAlignment.Left
	aNext.Parent = aPanel
	ascentNextLabel = aNext
end

local function isNearAnyBouncePad(): boolean
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return false
	end
	local pos = root.Position
	for _, inst in CollectionService:GetTagged(Remotes.Tags.BouncePad) do
		local part = if inst:IsA("BasePart")
			then inst
			elseif inst:IsA("Model") then (inst.PrimaryPart or inst:FindFirstChildWhichIsA(
				"BasePart"
			))
			else nil
		if part and part.Parent and (part.Position - pos).Magnitude <= BOUNCE_PAD_DETECT_RADIUS then
			return true
		end
	end
	return false
end

local function stepHud(dt: number)
	local now = os.clock()
	local inRun = localPlayer:GetAttribute("InRunZone") == true

	-- 1. Combat buttons visibility & cooldown labels
	if combatContainer then
		combatContainer.Visible = inRun
	end
	if inRun then
		if batSubLabel then
			local rem = batReadyAt - now
			batSubLabel.Text = if rem > 0.05
				then string.format("%.1fs", rem)
				else (if UserInputService.TouchEnabled then "TAP" else "[F] READY")
		end
		if cabbageSubLabel then
			local rem = cabbageReadyAt - now
			cabbageSubLabel.Text = if rem > 0.05
				then string.format("%.1fs", rem)
				else (if UserInputService.TouchEnabled then "TAP" else "[G] READY")
		end
	end

	-- 2. Active Carrier Shield bar
	local rawRarity = localPlayer:GetAttribute("CarriedEggRarity")
	local hasEgg = EggConfig.IsValidRarity(rawRarity)
	if shieldFrame then
		shieldFrame.Visible = hasEgg
	end
	if hasEgg and shieldLabel and shieldStroke then
		local eggDef = EggConfig.GetByRarity(rawRarity :: string)
		local shields = localPlayer:GetAttribute("CarriedEggShields")
		local maxShields = localPlayer:GetAttribute("CarriedEggMaxShields")
		local sh = if typeof(shields) == "number" then shields else 0
		local msh = if typeof(maxShields) == "number" then maxShields else 1
		local name = if eggDef then eggDef.DisplayName else tostring(rawRarity)

		if sh > 0 then
			shieldLabel.Text = string.format("%s · SHIELDS %d/%d", string.upper(name), sh, msh)
			shieldLabel.TextColor3 = if eggDef
				then eggDef.BeaconColor
				else Color3.fromRGB(255, 224, 72)
			shieldStroke.Color = shieldLabel.TextColor3
		else
			shieldLabel.Text = string.format("%s · EXPOSED! (0 SHIELDS)", string.upper(name))
			shieldLabel.TextColor3 = GameConfig.Colors.BorderDanger
			shieldStroke.Color = GameConfig.Colors.BorderDanger
		end
	end

	-- 3. BouncePad timing charge bar (hidden while launching or carrying egg)
	local launchTel = SkyBiomeController.GetLaunchTelemetry()
	nearBouncePad = (not hasEgg) and not launchTel.IsLaunching and isNearAnyBouncePad()
	if chargeFrame then
		chargeFrame.Visible = nearBouncePad
	end
	if nearBouncePad and chargeNeedle then
		chargeClock += dt * CHARGE_SWEEP_SPEED
		local posX = 0.5 + 0.5 * math.sin(chargeClock)
		chargeNeedle.Position = UDim2.fromScale(posX, 0.5)
	end

	-- 4. Plot-Front Dance-Training STOP Sign + Upgradeable Dance Pad + Passive Power Pill
	local isDancing = SkyBiomeController.IsDanceTraining()
		or localPlayer:GetAttribute("IsDanceTraining") == true
	local inPupuWorld = workspace:FindFirstChild("World") ~= nil
	local jp = localPlayer:GetAttribute("JumpPower")
	local bestAlt = localPlayer:GetAttribute("BestAltitude")
	local rawPadLvl = localPlayer:GetAttribute("DancePadLevel")
	local rawCash = localPlayer:GetAttribute("PupuCash")
	local jpNum = if typeof(jp) == "number" then jp else SkyBiomeConfig.StartingJumpPower
	local bestNum = if typeof(bestAlt) == "number" then bestAlt else 0
	local padLvl = if typeof(rawPadLvl) == "number" then rawPadLvl else 1
	local cashNum = if typeof(rawCash) == "number" then rawCash else 0
	local curPadDef = SkyBiomeConfig.GetDancePadUpgrade(padLvl)
	local nextPadDef = SkyBiomeConfig.GetNextDancePadUpgrade(padLvl)

	if stopPanel then
		stopPanel.Visible = inPupuWorld and isDancing and not launchTel.IsLaunching
	end
	if isDancing and stopPowerLabel then
		stopPowerLabel.Text = string.format(
			"LV.%d (%.2fx) · JUMP POWER: %d",
			curPadDef.Level,
			curPadDef.Multiplier,
			jpNum
		)
	end

	local showPassivePill = inPupuWorld
		and not isDancing
		and not hasEgg
		and not launchTel.IsLaunching
	if trainDock then
		trainDock.Visible = showPassivePill
	end
	if showPassivePill then
		if trainPowerLabel then
			trainPowerLabel.Text = string.format("JUMP POWER: %d", jpNum)
		end
		if trainBestLabel then
			trainBestLabel.Text = string.format("BEST: %d", bestNum)
		end
	end

	-- Update both Dance Pad Upgrade buttons with live affordability highlight
	if showPassivePill or isDancing then
		if nextPadDef then
			local canAfford = cashNum >= nextPadDef.Cost
			local col = if canAfford
				then Color3.fromRGB(80, 255, 130)
				else Color3.fromRGB(190, 200, 220)
			if passiveUpgradeLabel and passiveUpgradeStroke then
				passiveUpgradeLabel.Text = string.format(
					"UPGRADE PAD LV.%d ($%d · %.2fx)",
					nextPadDef.Level,
					nextPadDef.Cost,
					nextPadDef.Multiplier
				)
				passiveUpgradeLabel.TextColor3 = col
				passiveUpgradeStroke.Color = col
			end
			if danceUpgradeLabel and danceUpgradeStroke then
				danceUpgradeLabel.Text = string.format(
					"UPGRADE PAD\nLV.%d ($%d)\n%.2fx POWER",
					nextPadDef.Level,
					nextPadDef.Cost,
					nextPadDef.Multiplier
				)
				danceUpgradeLabel.TextColor3 = col
				danceUpgradeStroke.Color = col
			end
		else
			local maxCol = Color3.fromRGB(255, 95, 245)
			if passiveUpgradeLabel and passiveUpgradeStroke then
				passiveUpgradeLabel.Text = "DANCE PAD MAXED! (LV.6 · 20.0x)"
				passiveUpgradeLabel.TextColor3 = maxCol
				passiveUpgradeStroke.Color = maxCol
			end
			if danceUpgradeLabel and danceUpgradeStroke then
				danceUpgradeLabel.Text = "DANCE PAD\nMAX LEVEL!\n20.0x POWER"
				danceUpgradeLabel.TextColor3 = maxCol
				danceUpgradeStroke.Color = maxCol
			end
		end
	end

	-- 5. Live Space-Jump Altitude, Screen Biome Vignette & Changing Biome HUD
	if ascentPanel then
		ascentPanel.Visible = launchTel.IsLaunching
	end
	if biomeVignette then
		biomeVignette.Visible = launchTel.IsLaunching
		if launchTel.IsLaunching then
			local bCol = launchTel.Biome.AccentColor
			biomeVignette.BackgroundColor3 = launchTel.Biome.SkyColor
			biomeVignette.BackgroundTransparency = if launchTel.Biome.Order >= 4 then 0.84 else 0.90
			if biomeVignetteStroke then
				biomeVignetteStroke.Color = bCol
			end
		end
	end
	if launchTel.IsLaunching then
		local biome = launchTel.Biome
		local stageRoman = SkyBiomeConfig.StageToRoman(launchTel.Stage)
		if ascentStroke then
			ascentStroke.Color = biome.AccentColor
		end
		if ascentAltLabel then
			ascentAltLabel.Text =
				string.format("%d STUDS", math.floor(launchTel.CurrentAltitude + 0.5))
		end
		if ascentTimingLabel then
			ascentTimingLabel.Text =
				string.format("%s %.2fx", launchTel.TimingLabel, launchTel.TimingMultiplier)
			ascentTimingLabel.TextColor3 = if launchTel.TimingLabel == "PERFECT!"
				then Color3.fromRGB(80, 255, 130)
				else Color3.fromRGB(255, 220, 85)
		end
		if ascentBiomeLabel then
			if launchTel.IsAtApex and launchTel.RewardRarity then
				local eggDef = EggConfig.GetByRarity(launchTel.RewardRarity)
				local eggName = if eggDef then eggDef.DisplayName else launchTel.RewardRarity
				local bonusTxt = if launchTel.LuckyUpgrade then " (LUCKY UPGRADE!)" else ""
				ascentBiomeLabel.Text = string.format("APEX! %s%s", string.upper(eggName), bonusTxt)
				ascentBiomeLabel.TextColor3 = if eggDef
					then eggDef.BeaconColor
					else biome.AccentColor
			else
				ascentBiomeLabel.Text =
					string.format("%s · STAGE %s", string.upper(biome.DisplayName), stageRoman)
				ascentBiomeLabel.TextColor3 = biome.AccentColor
			end
		end
		if ascentProgFill then
			local span = math.max(1, biome.MaxY - biome.MinY)
			local pct = math.clamp((launchTel.CurrentAltitude - biome.MinY) / span, 0.04, 1)
			ascentProgFill.Size = UDim2.fromScale(pct, 1)
			ascentProgFill.BackgroundColor3 = biome.AccentColor
		end
		if ascentNextLabel then
			if launchTel.NextBiome then
				ascentNextLabel.Text = string.format(
					"NEXT BIOME: %s (%d STUDS)",
					string.upper(launchTel.NextBiome.DisplayName),
					launchTel.NextBiome.MinY
				)
			else
				ascentNextLabel.Text = "MAX SPACE BIOME REACHED! GUARANTEED MYTHIC!"
			end
		end
		if
			launchTel.NewBiomeFlashName
			and launchTel.NewBiomeFlashColor
			and launchTel.NewBiomeFlashName ~= lastFlashedBiomeName
		then
			lastFlashedBiomeName = launchTel.NewBiomeFlashName
			showTopBanner(
				"ENTERED BIOME: " .. string.upper(launchTel.NewBiomeFlashName) .. "!",
				launchTel.NewBiomeFlashColor
			)
		end
	else
		lastFlashedBiomeName = nil
	end
end

local HeistHudView = {
	Order = 61,
}

function HeistHudView.Init()
	buildUi()
end

function HeistHudView.Start()
	requestBounceRemote = Remotes.WaitForEvent(Remotes.EventNames.RequestBounceLaunch, 10)
	requestTrainRemote = Remotes.WaitForEvent(Remotes.EventNames.RequestTrainPower, 10)
	requestStopTrainRemote = Remotes.WaitForEvent(Remotes.EventNames.RequestStopTraining, 10)
	requestUpgradePadRemote = Remotes.WaitForEvent(Remotes.EventNames.RequestUpgradeDancePad, 10)
	requestUseToolRemote = Remotes.WaitForEvent(Remotes.EventNames.RequestUseTool, 10)

	local alertRemote = Remotes.WaitForEvent(Remotes.EventNames.HeistAlert, 10)
	if alertRemote then
		globalJanitor:Add(alertRemote.OnClientEvent:Connect(function(payload: unknown)
			if typeof(payload) ~= "table" then
				return
			end
			local data = payload :: { [string]: unknown }
			local msg = if typeof(data.Message) == "string" then data.Message :: string else ""
			local col = if typeof(data.AccentColor) == "Color3"
				then data.AccentColor :: Color3
				else GameConfig.Colors.ExtractionPortal
			if #msg > 0 then
				showTopBanner(msg, col)
			end
		end))
	end

	globalJanitor:Add(
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or UserInputService:GetFocusedTextBox() then
				return
			end
			if input.KeyCode == Enum.KeyCode.F then
				triggerCarrotBat()
			elseif input.KeyCode == Enum.KeyCode.G then
				triggerStickyCabbage()
			elseif input.KeyCode == Enum.KeyCode.E then
				triggerTrainPower()
			elseif input.KeyCode == Enum.KeyCode.Space and nearBouncePad then
				triggerBounceLaunch()
			end
		end)
	)

	globalJanitor:Add(RunService.RenderStepped:Connect(stepHud))
end

function HeistHudView.Cleanup()
	globalJanitor:Cleanup()
	screenGui = nil
	topBanner = nil
	topBannerLabel = nil
	topBannerStroke = nil
	chargeFrame = nil
	chargeNeedle = nil
	chargeTitle = nil
	shieldFrame = nil
	shieldLabel = nil
	shieldStroke = nil
	combatContainer = nil
	batSubLabel = nil
	cabbageSubLabel = nil
end

return table.freeze(HeistHudView)
