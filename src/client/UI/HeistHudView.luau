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
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

local BOUNCE_PAD_DETECT_RADIUS = 18.5
local CHARGE_SWEEP_SPEED = 2.6

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local screenGui: ScreenGui? = nil
local topBanner: Frame? = nil
local topBannerLabel: TextLabel? = nil
local topBannerStroke: UIStroke? = nil
local bannerGen = 0

-- [DEV 1] Live PvP "INTERCEPT ALERT!" Pulsing Clickable Banner Button (4.5s, max 1, higher rarity wins!)
local interceptBtn: TextButton? = nil
local interceptBtnScale: UIScale? = nil
local interceptBtnLabel: TextLabel? = nil
local interceptBtnSub: TextLabel? = nil
local interceptBtnStroke: UIStroke? = nil
local interceptActiveTargetId: number? = nil
local interceptActiveRarityRank = 0
local interceptExpiresAt = 0
local requestLiveInterceptRemote: RemoteEvent? = nil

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

-- M11-10: Dance Pad ×2 Pop-Up Speed Boost Circle & Super Saiyan Blue Overdrive Meter!
local BOOST_POPUP_LIFETIME = 1.25
local BOOST_POPUP_FIRST_DELAY = 1.15
local BOOST_POPUP_MIN_INTERVAL = 2.15
local BOOST_POPUP_MAX_INTERVAL = 3.35

local boostPopupBtn: TextButton? = nil
local boostPopupScale: UIScale? = nil
local boostPopupTimerFill: Frame? = nil
local boostPopupActive = false
local boostPopupExpiresAt = 0
local boostPopupSpawnedAt = 0
local nextBoostPopupAt = 0
local wasDancingLastFrame = false
local boostRng = Random.new()

local overdriveBarFrame: Frame? = nil
local overdriveBarFill: Frame? = nil
local overdriveBarLabel: TextLabel? = nil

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
local requestDanceBoostRemote: RemoteEvent? = nil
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

local function hideInterceptAlert()
	interceptActiveTargetId = nil
	interceptActiveRarityRank = 0
	interceptExpiresAt = 0
	if interceptBtn then
		interceptBtn.Visible = false
	end
end

local function showInterceptAlert(payload: { [string]: unknown })
	if localPlayer:GetAttribute("IsInFTUE") == true then
		return
	end
	if localPlayer:GetAttribute("CarriedEggRarity") ~= nil then
		return
	end
	local rarity = if typeof(payload.Rarity) == "string" then payload.Rarity :: string else "Epic"
	local rank = table.find(EggConfig.Order, rarity :: any) or 1
	local now = os.clock()
	if
		interceptBtn
		and interceptBtn.Visible
		and now < interceptExpiresAt
		and rank < interceptActiveRarityRank
	then
		-- Max 1 banner at a time; lower rarity does NOT override higher rarity!
		return
	end
	local targetId = if typeof(payload.TargetUserId) == "number"
		then math.floor(payload.TargetUserId :: number)
		else nil
	if not targetId or targetId == localPlayer.UserId then
		return
	end

	local dist = if typeof(payload.DistanceStuds) == "number"
		then math.max(0, math.floor(payload.DistanceStuds :: number))
		else 0
	local dur = if typeof(payload.DurationSeconds) == "number"
		then math.clamp(payload.DurationSeconds :: number, 1.5, 8.0)
		else GameConfig.InterceptAlertDurationSeconds
	local accent = if typeof(payload.AccentColor) == "Color3"
		then payload.AccentColor :: Color3
		else Color3.fromRGB(255, 130, 30)
	local targetName = if typeof(payload.TargetName) == "string"
		then payload.TargetName :: string
		else "RUNNER"

	interceptActiveTargetId = targetId
	interceptActiveRarityRank = rank
	interceptExpiresAt = now + dur

	if interceptBtn and interceptBtnLabel and interceptBtnSub and interceptBtnStroke then
		interceptBtnLabel.Text = string.format("STEAL %s EGG! — %dm", string.upper(rarity), dist)
		interceptBtnSub.Text =
			string.format("CLICK TO INTERCEPT %s AHEAD!", string.upper(targetName))
		interceptBtnStroke.Color = accent
		interceptBtn.BackgroundColor3 = accent
		interceptBtn.Visible = true
		if interceptBtnScale then
			interceptBtnScale.Scale = 0.25
			TweenService:Create(
				interceptBtnScale,
				TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1.0 }
			):Play()
		end
	end
end

local function onInterceptAlertClicked()
	local targetId = interceptActiveTargetId
	if not targetId or not requestLiveInterceptRemote then
		return
	end
	hideInterceptAlert()
	-- Zero client trust: send ONLY target userId (NEVER coordinates!)
	requestLiveInterceptRemote:FireServer({
		TargetUserId = targetId,
	})
end

local function hideBoostPopup(immediate: boolean)
	boostPopupActive = false
	local btn = boostPopupBtn
	local sc = boostPopupScale
	if not btn then
		return
	end
	if immediate then
		btn.Visible = false
		return
	end
	if sc then
		local tw = TweenService:Create(
			sc,
			TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.In),
			{ Scale = 0.05 }
		)
		tw:Play()
		tw.Completed:Once(function()
			if not boostPopupActive and boostPopupBtn then
				boostPopupBtn.Visible = false
			end
		end)
	else
		btn.Visible = false
	end
end

local function spawnClickBurstAt(pos: UDim2)
	local gui = screenGui
	if not gui then
		return
	end
	local burst = Instance.new("TextLabel")
	burst.Name = "DanceBoostBurst"
	burst.AnchorPoint = Vector2.new(0.5, 0.5)
	burst.Position = pos
	burst.Size = UDim2.fromOffset(270, 54)
	burst.BackgroundTransparency = 1
	burst.Font = Enum.Font.FredokaOne
	burst.Text = "2x SUPER SAIYAN!"
	burst.TextColor3 = Color3.fromRGB(80, 244, 255)
	burst.TextScaled = true
	burst.ZIndex = 26
	burst.Parent = gui
	Theme.AddTextOutline(burst, 3.6, Color3.fromRGB(10, 24, 68))

	local ring = Instance.new("Frame")
	ring.Name = "DanceBoostRingFlash"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = pos
	ring.Size = UDim2.fromOffset(110, 110)
	ring.BackgroundColor3 = Color3.fromRGB(72, 240, 255)
	ring.BackgroundTransparency = 0.35
	ring.BorderSizePixel = 0
	ring.ZIndex = 24
	ring.Parent = gui
	Theme.AddCorner(ring, 999)
	local rStroke = Theme.AddBorderStroke(ring, Color3.fromRGB(255, 255, 255), 4.5, 0)

	TweenService:Create(
		ring,
		TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = UDim2.fromOffset(230, 230), BackgroundTransparency = 1 }
	):Play()
	TweenService:Create(
		rStroke,
		TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Transparency = 1 }
	):Play()

	local riseTw = TweenService:Create(
		burst,
		TweenInfo.new(0.65, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.new(pos.X.Scale, pos.X.Offset, pos.Y.Scale - 0.08, pos.Y.Offset) }
	)
	riseTw:Play()
	task.delay(0.55, function()
		if burst.Parent then
			TweenService:Create(burst, TweenInfo.new(0.22), { TextTransparency = 1 }):Play()
		end
	end)
	task.delay(0.82, function()
		if burst.Parent then
			burst:Destroy()
		end
		if ring.Parent then
			ring:Destroy()
		end
	end)
end

local function spawnDanceBoostPopup()
	local btn = boostPopupBtn
	local sc = boostPopupScale
	if not btn or not sc then
		return
	end
	local now = os.clock()
	boostPopupActive = true
	boostPopupSpawnedAt = now
	boostPopupExpiresAt = now + BOOST_POPUP_LIFETIME

	-- Safe play-area scatter (clear of left HUD rail, top banner & bottom STOP panel!)
	local rx = boostRng:NextNumber(0.24, 0.76)
	local ry = boostRng:NextNumber(0.18, 0.52)
	btn.Position = UDim2.fromScale(rx, ry)
	btn.Visible = true
	sc.Scale = 0.15
	if boostPopupTimerFill then
		boostPopupTimerFill.Size = UDim2.fromScale(1, 1)
	end

	TweenService:Create(
		sc,
		TweenInfo.new(0.20, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1.0 }
	):Play()
end

local function handleDanceBoostPopupClick()
	if not boostPopupActive then
		return
	end
	local clickPos = if boostPopupBtn then boostPopupBtn.Position else UDim2.fromScale(0.5, 0.35)
	hideBoostPopup(true)
	nextBoostPopupAt = os.clock()
		+ boostRng:NextNumber(BOOST_POPUP_MIN_INTERVAL, BOOST_POPUP_MAX_INTERVAL)
	spawnClickBurstAt(clickPos)
	if requestDanceBoostRemote then
		requestDanceBoostRemote:FireServer()
	end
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

	-- 1. Live Server Heist Top Banner (Studded Cartoon Simulator Style)
	local banner = Instance.new("Frame")
	banner.Name = "HeistTopBanner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 56)
	banner.Size = UDim2.fromOffset(472, 48)
	banner.BackgroundColor3 = Theme.Palette.ModalBg
	banner.BackgroundTransparency = 0.06
	banner.BorderSizePixel = 0
	banner.Visible = false
	banner.Parent = gui
	topBanner = banner
	Theme.AddCorner(banner, 12)
	topBannerStroke = Theme.AddBorderStroke(banner, GameConfig.Colors.ExtractionPortal, 3.6, 0)
	Theme.AddStudSurface(banner, 12, 0.72, 24, false)

	local bLabel = Instance.new("TextLabel")
	bLabel.Size = UDim2.new(1, -20, 1, -6)
	bLabel.Position = UDim2.fromOffset(10, 3)
	bLabel.BackgroundTransparency = 1
	bLabel.Font = Enum.Font.FredokaOne
	bLabel.Text = ""
	bLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	bLabel.TextScaled = true
	bLabel.ZIndex = 4
	bLabel.Parent = banner
	Theme.AddTextOutline(bLabel, 2.8, Theme.Palette.OutlineBlack)
	topBannerLabel = bLabel

	-- 1b. [DEV 1] Live PvP INTERCEPT ALERT! Pulsing Action Banner Button (4.5s)
	local iBtn = Instance.new("TextButton")
	iBtn.Name = "InterceptAlertButton"
	iBtn.AnchorPoint = Vector2.new(0.5, 0)
	iBtn.Position = UDim2.new(0.5, 0, 0, 112)
	iBtn.Size = UDim2.fromOffset(396, 62)
	iBtn.BackgroundColor3 = Color3.fromRGB(255, 110, 42)
	iBtn.Text = ""
	iBtn.AutoButtonColor = false
	iBtn.BorderSizePixel = 0
	iBtn.Visible = false
	iBtn.ZIndex = 18
	iBtn.Parent = gui
	interceptBtn = iBtn
	Theme.AddCorner(iBtn, 14)
	interceptBtnStroke = Theme.AddBorderStroke(iBtn, Color3.fromRGB(255, 232, 85), 4.2, 0)
	Theme.AddStudSurface(iBtn, 14, 0.52, 22, false)

	local iScale = Instance.new("UIScale")
	iScale.Scale = 1
	iScale.Parent = iBtn
	interceptBtnScale = iScale

	local iTitle = Instance.new("TextLabel")
	iTitle.Name = "AlertTitle"
	iTitle.Position = UDim2.fromOffset(12, 5)
	iTitle.Size = UDim2.new(1, -24, 0, 30)
	iTitle.BackgroundTransparency = 1
	iTitle.Font = Enum.Font.FredokaOne
	iTitle.Text = "STEAL MYTHIC EGG! — 120m"
	iTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	iTitle.TextScaled = true
	iTitle.ZIndex = 20
	iTitle.Parent = iBtn
	Theme.AddTextOutline(iTitle, 3.0, Theme.Palette.OutlineBlack)
	interceptBtnLabel = iTitle

	local iSub = Instance.new("TextLabel")
	iSub.Name = "AlertSub"
	iSub.Position = UDim2.fromOffset(12, 37)
	iSub.Size = UDim2.new(1, -24, 0, 19)
	iSub.BackgroundTransparency = 1
	iSub.Font = Enum.Font.FredokaOne
	iSub.Text = "CLICK TO INTERCEPT AHEAD!"
	iSub.TextColor3 = Color3.fromRGB(255, 248, 175)
	iSub.TextScaled = true
	iSub.ZIndex = 20
	iSub.Parent = iBtn
	Theme.AddTextOutline(iSub, 2.2, Theme.Palette.OutlineBlack)
	interceptBtnSub = iSub

	globalJanitor:Add(iBtn.Activated:Connect(onInterceptAlertClicked))

	-- 2. BouncePad Sweet-Spot Timing Charge Meter (Bottom-Center)
	local cFrame = Instance.new("Frame")
	cFrame.Name = "BounceChargeBar"
	cFrame.AnchorPoint = Vector2.new(0.5, 1)
	cFrame.Position = UDim2.new(0.5, 0, 1, -118)
	cFrame.Size = UDim2.fromOffset(278, 60)
	cFrame.BackgroundColor3 = Theme.Palette.ModalBg
	cFrame.BackgroundTransparency = 0.08
	cFrame.BorderSizePixel = 0
	cFrame.Visible = false
	cFrame.Parent = gui
	chargeFrame = cFrame
	Theme.AddCorner(cFrame, 12)
	Theme.AddBorderStroke(cFrame, Theme.Palette.OutlineBlack, 3.6, 0)
	Theme.AddStudSurface(cFrame, 12, 0.72, 22, false)

	local cTitle = Instance.new("TextLabel")
	cTitle.Size = UDim2.new(1, -12, 0, 24)
	cTitle.Position = UDim2.fromOffset(6, 4)
	cTitle.BackgroundTransparency = 1
	cTitle.Font = Enum.Font.FredokaOne
	cTitle.Text = "SPACE JUMP TIMING [SPACE / TAP]"
	cTitle.TextColor3 = Theme.Palette.GoldTop
	cTitle.TextSize = 15
	cTitle.ZIndex = 4
	cTitle.Parent = cFrame
	Theme.AddTextOutline(cTitle, 2.4, Theme.Palette.OutlineBlack)
	chargeTitle = cTitle

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -22, 0, 20)
	track.Position = UDim2.fromOffset(11, 32)
	track.BackgroundColor3 = Color3.fromRGB(24, 28, 36)
	track.BorderSizePixel = 0
	track.ZIndex = 4
	track.Parent = cFrame
	Theme.AddCorner(track, 8)
	Theme.AddBorderStroke(track, Theme.Palette.OutlineBlack, 2.6, 0)

	local greatZone = Instance.new("Frame")
	greatZone.AnchorPoint = Vector2.new(0.5, 0)
	greatZone.Position = UDim2.fromScale(0.5, 0)
	greatZone.Size = UDim2.fromScale(0.48, 1)
	greatZone.BackgroundColor3 = Theme.Palette.GoldTop
	greatZone.BorderSizePixel = 0
	greatZone.ZIndex = 5
	greatZone.Parent = track
	Theme.AddCorner(greatZone, 6)

	local sweetSpot = Instance.new("Frame")
	sweetSpot.AnchorPoint = Vector2.new(0.5, 0)
	sweetSpot.Position = UDim2.fromScale(0.5, 0)
	sweetSpot.Size = UDim2.fromScale(0.18, 1)
	sweetSpot.BackgroundColor3 = Theme.Palette.LimeTop
	sweetSpot.BorderSizePixel = 0
	sweetSpot.ZIndex = 6
	sweetSpot.Parent = track
	Theme.AddCorner(sweetSpot, 6)

	local needle = Instance.new("Frame")
	needle.AnchorPoint = Vector2.new(0.5, 0.5)
	needle.Position = UDim2.fromScale(0.5, 0.5)
	needle.Size = UDim2.new(0, 10, 1, 8)
	needle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	needle.BorderSizePixel = 0
	needle.ZIndex = 7
	needle.Parent = track
	Theme.AddCorner(needle, 4)
	Theme.AddBorderStroke(needle, Theme.Palette.OutlineBlack, 2.2, 0)
	chargeNeedle = needle

	local tapBtn = Instance.new("TextButton")
	tapBtn.Size = UDim2.fromScale(1, 1)
	tapBtn.BackgroundTransparency = 1
	tapBtn.Text = ""
	tapBtn.ZIndex = 8
	tapBtn.Parent = cFrame
	globalJanitor:Add(tapBtn.Activated:Connect(triggerBounceLaunch))

	-- 3. Active Carrier Shield & Egg Bar (Studded Cartoon Pill)
	local sFrame = Instance.new("Frame")
	sFrame.Name = "CarrierShieldBar"
	sFrame.AnchorPoint = Vector2.new(0.5, 1)
	sFrame.Position = UDim2.new(0.5, 0, 1, -72)
	sFrame.Size = UDim2.fromOffset(312, 42)
	sFrame.BackgroundColor3 = Theme.Palette.ModalBg
	sFrame.BackgroundTransparency = 0.06
	sFrame.BorderSizePixel = 0
	sFrame.Visible = false
	sFrame.Parent = gui
	shieldFrame = sFrame
	Theme.AddCorner(sFrame, 12)
	shieldStroke = Theme.AddBorderStroke(sFrame, GameConfig.Colors.ExtractionPortal, 3.4, 0)
	Theme.AddStudSurface(sFrame, 12, 0.70, 22, false)

	local shLabel = Instance.new("TextLabel")
	shLabel.Size = UDim2.new(1, -18, 1, 0)
	shLabel.Position = UDim2.fromOffset(9, 0)
	shLabel.BackgroundTransparency = 1
	shLabel.Font = Enum.Font.FredokaOne
	shLabel.Text = ""
	shLabel.TextColor3 = Color3.fromRGB(255, 240, 115)
	shLabel.TextSize = 17
	shLabel.ZIndex = 4
	shLabel.Parent = sFrame
	Theme.AddTextOutline(shLabel, 2.6, Theme.Palette.OutlineBlack)
	shieldLabel = shLabel

	-- 4. Studded Cartoon Combat Tool Buttons (CARROT BAT [F] & CABBAGE TRAP [G])
	local cWrap = Instance.new("Frame")
	cWrap.Name = "HeistCombatButtons"
	cWrap.AnchorPoint = Vector2.new(1, 1)
	cWrap.Position = UDim2.new(1, -130, 1, -24)
	cWrap.Size = UDim2.fromOffset(224, 64)
	cWrap.BackgroundTransparency = 1
	cWrap.Visible = false
	cWrap.Parent = gui
	combatContainer = cWrap

	local function makeToolBtn(
		name: string,
		xOffset: number,
		title: string,
		sub: string,
		topCol: Color3,
		botCol: Color3,
		borderCol: Color3
	): (TextButton, TextLabel)
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.Position = UDim2.fromOffset(xOffset, 0)
		btn.Size = UDim2.fromOffset(106, 60)
		btn.Text = ""
		btn.ZIndex = 2
		btn.Parent = cWrap
		Theme.StyleStudButton(btn, topCol, botCol, borderCol, 11, 0.44)

		local tLbl = Instance.new("TextLabel")
		tLbl.Size = UDim2.new(1, -8, 0, 26)
		tLbl.Position = UDim2.fromOffset(4, 5)
		tLbl.BackgroundTransparency = 1
		tLbl.Font = Enum.Font.FredokaOne
		tLbl.Text = title
		tLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		tLbl.TextScaled = true
		tLbl.ZIndex = 5
		tLbl.Parent = btn
		Theme.AddTextOutline(tLbl, 2.6, Theme.Palette.OutlineBlack)

		local sLbl = Instance.new("TextLabel")
		sLbl.Size = UDim2.new(1, -8, 0, 20)
		sLbl.Position = UDim2.fromOffset(4, 34)
		sLbl.BackgroundTransparency = 1
		sLbl.Font = Enum.Font.FredokaOne
		sLbl.Text = sub
		sLbl.TextColor3 = Color3.fromRGB(255, 248, 185)
		sLbl.TextSize = 13
		sLbl.ZIndex = 5
		sLbl.Parent = btn
		Theme.AddTextOutline(sLbl, 2.2, Theme.Palette.OutlineBlack)

		return btn, sLbl
	end

	local bBtn, bSub = makeToolBtn(
		"CarrotBatBtn",
		116,
		"CARROT BAT",
		"[F] READY",
		Theme.Palette.OrangeTop,
		Theme.Palette.OrangeBottom,
		Theme.Palette.OutlineOrange
	)
	batSubLabel = bSub
	globalJanitor:Add(bBtn.Activated:Connect(triggerCarrotBat))

	local cbBtn, cbSub = makeToolBtn(
		"StickyCabbageBtn",
		0,
		"CABBAGE TRAP",
		"[G] READY",
		Theme.Palette.LimeTop,
		Theme.Palette.LimeBottom,
		Theme.Palette.OutlineGreen
	)
	cabbageSubLabel = cbSub
	globalJanitor:Add(cbBtn.Activated:Connect(triggerStickyCabbage))

	-- 5a. Studded Cartoon Passive Jump Power Dock + Upgrade Dance Pad CTA
	local tDock = Instance.new("Frame")
	tDock.Name = "LegTrainingDock"
	tDock.AnchorPoint = Vector2.new(0.5, 1)
	tDock.Position = UDim2.new(0.5, 0, 1, -18)
	tDock.Size = UDim2.fromOffset(350, 96)
	tDock.BackgroundColor3 = Theme.Palette.ModalBg
	tDock.BackgroundTransparency = 0.08
	tDock.BorderSizePixel = 0
	tDock.Visible = false
	tDock.Parent = gui
	trainDock = tDock
	Theme.AddCorner(tDock, 14)
	Theme.AddBorderStroke(tDock, Theme.Palette.OutlineBlack, 3.8, 0)
	Theme.AddStudSurface(tDock, 14, 0.72, 24, false)

	local tpLbl = Instance.new("TextLabel")
	tpLbl.Position = UDim2.fromOffset(14, 6)
	tpLbl.Size = UDim2.new(0.60, 0, 0, 24)
	tpLbl.BackgroundTransparency = 1
	tpLbl.Font = Enum.Font.FredokaOne
	tpLbl.Text = "JUMP POWER: 10"
	tpLbl.TextColor3 = Theme.Palette.GoldTop
	tpLbl.TextSize = 18
	tpLbl.TextXAlignment = Enum.TextXAlignment.Left
	tpLbl.ZIndex = 4
	tpLbl.Parent = tDock
	Theme.AddTextOutline(tpLbl, 2.4, Theme.Palette.OutlineBlack)
	trainPowerLabel = tpLbl

	local tbLbl = Instance.new("TextLabel")
	tbLbl.Position = UDim2.new(0.60, 0, 0, 7)
	tbLbl.Size = UDim2.new(0.40, -14, 0, 22)
	tbLbl.BackgroundTransparency = 1
	tbLbl.Font = Enum.Font.FredokaOne
	tbLbl.Text = "BEST: 0"
	tbLbl.TextColor3 = Theme.Palette.CyanTop
	tbLbl.TextSize = 14
	tbLbl.TextXAlignment = Enum.TextXAlignment.Right
	tbLbl.ZIndex = 4
	tbLbl.Parent = tDock
	Theme.AddTextOutline(tbLbl, 2.2, Theme.Palette.OutlineBlack)
	trainBestLabel = tbLbl

	local tHint = Instance.new("TextLabel")
	tHint.Position = UDim2.fromOffset(12, 30)
	tHint.Size = UDim2.new(1, -24, 0, 16)
	tHint.BackgroundTransparency = 1
	tHint.Font = Enum.Font.GothamBold
	tHint.Text = "Step on your Plot's LEG DANCE PAD to Train!"
	tHint.TextColor3 = Color3.fromRGB(220, 240, 255)
	tHint.TextSize = 11
	tHint.TextXAlignment = Enum.TextXAlignment.Center
	tHint.ZIndex = 4
	tHint.Parent = tDock

	local pUpBtn = Instance.new("TextButton")
	pUpBtn.Name = "UpgradePadPassiveBtn"
	pUpBtn.Position = UDim2.fromOffset(12, 50)
	pUpBtn.Size = UDim2.new(1, -24, 0, 36)
	pUpBtn.Text = ""
	pUpBtn.ZIndex = 4
	pUpBtn.Parent = tDock
	Theme.StyleStudButton(
		pUpBtn,
		Theme.Palette.GoldTop,
		Theme.Palette.GoldBottom,
		Theme.Palette.OutlineGold,
		9,
		0.45
	)
	passiveUpgradeStroke = pUpBtn:FindFirstChildOfClass("UIStroke")

	local puLbl = Instance.new("TextLabel")
	puLbl.Size = UDim2.fromScale(1, 1)
	puLbl.BackgroundTransparency = 1
	puLbl.Font = Enum.Font.FredokaOne
	puLbl.Text = "UPGRADE DANCE PAD LV.2 ($250 · 1.75x)"
	puLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	puLbl.TextSize = 15
	puLbl.ZIndex = 7
	puLbl.Parent = pUpBtn
	Theme.AddTextOutline(puLbl, 2.4, Theme.Palette.OutlineBlack)
	passiveUpgradeLabel = puLbl
	globalJanitor:Add(pUpBtn.Activated:Connect(triggerUpgradeDancePad))

	-- 5b. BIG STUDDED RED STOP SIGN + STUDDED GOLD UPGRADE PANEL (While Dance-Training!)
	local sPanel = Instance.new("Frame")
	sPanel.Name = "StopTrainingPanel"
	sPanel.AnchorPoint = Vector2.new(0.5, 1)
	sPanel.Position = UDim2.new(0.5, 0, 1, -20)
	sPanel.Size = UDim2.fromOffset(406, 140)
	sPanel.BackgroundTransparency = 1
	sPanel.Visible = false
	sPanel.Parent = gui
	stopPanel = sPanel

	local spHeader = Instance.new("Frame")
	spHeader.AnchorPoint = Vector2.new(0.5, 0)
	spHeader.Position = UDim2.fromScale(0.5, 0)
	spHeader.Size = UDim2.fromOffset(354, 38)
	spHeader.BackgroundColor3 = Theme.Palette.ModalBg
	spHeader.BackgroundTransparency = 0.06
	spHeader.BorderSizePixel = 0
	spHeader.Parent = sPanel
	Theme.AddCorner(spHeader, 10)
	Theme.AddBorderStroke(spHeader, Theme.Palette.LimeTop, 3.2, 0)
	Theme.AddStudSurface(spHeader, 10, 0.72, 22, false)

	local spLbl = Instance.new("TextLabel")
	spLbl.Size = UDim2.new(1, -12, 1, 0)
	spLbl.Position = UDim2.fromOffset(6, 0)
	spLbl.BackgroundTransparency = 1
	spLbl.Font = Enum.Font.FredokaOne
	spLbl.Text = "DANCING! JUMP POWER: 10"
	spLbl.TextColor3 = Theme.Palette.LimeTop
	spLbl.TextSize = 18
	spLbl.ZIndex = 4
	spLbl.Parent = spHeader
	Theme.AddTextOutline(spLbl, 2.6, Theme.Palette.OutlineBlack)
	stopPowerLabel = spLbl

	local stopBtn = Instance.new("TextButton")
	stopBtn.Name = "StopTrainingButton"
	stopBtn.AnchorPoint = Vector2.new(0, 1)
	stopBtn.Position = UDim2.fromScale(0, 1)
	stopBtn.Size = UDim2.fromOffset(220, 92)
	stopBtn.Text = ""
	stopBtn.ZIndex = 3
	stopBtn.Parent = sPanel
	Theme.StyleStudButton(
		stopBtn,
		Theme.Palette.RedTop,
		Theme.Palette.RedBottom,
		Theme.Palette.OutlineBlack,
		16,
		0.45
	)

	local stopTitle = Instance.new("TextLabel")
	stopTitle.Position = UDim2.fromOffset(0, 8)
	stopTitle.Size = UDim2.new(1, 0, 0, 50)
	stopTitle.BackgroundTransparency = 1
	stopTitle.Font = Enum.Font.FredokaOne
	stopTitle.Text = "STOP"
	stopTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	stopTitle.TextSize = 44
	stopTitle.ZIndex = 6
	stopTitle.Parent = stopBtn
	Theme.AddTextOutline(stopTitle, 4.0, Theme.Palette.OutlineBlack)

	local stopSub = Instance.new("TextLabel")
	stopSub.Position = UDim2.fromOffset(0, 58)
	stopSub.Size = UDim2.new(1, 0, 0, 22)
	stopSub.BackgroundTransparency = 1
	stopSub.Font = Enum.Font.FredokaOne
	stopSub.Text = "CLICK TO LEAVE PAD"
	stopSub.TextColor3 = Color3.fromRGB(255, 238, 238)
	stopSub.TextSize = 13
	stopSub.ZIndex = 6
	stopSub.Parent = stopBtn
	Theme.AddTextOutline(stopSub, 2.2, Theme.Palette.OutlineBlack)

	globalJanitor:Add(stopBtn.Activated:Connect(triggerStopTraining))

	local dUpBtn = Instance.new("TextButton")
	dUpBtn.Name = "UpgradePadDanceBtn"
	dUpBtn.AnchorPoint = Vector2.new(1, 1)
	dUpBtn.Position = UDim2.fromScale(1, 1)
	dUpBtn.Size = UDim2.fromOffset(174, 92)
	dUpBtn.Text = ""
	dUpBtn.ZIndex = 3
	dUpBtn.Parent = sPanel
	Theme.StyleStudButton(
		dUpBtn,
		Theme.Palette.GoldTop,
		Theme.Palette.GoldBottom,
		Theme.Palette.OutlineGold,
		14,
		0.45
	)
	danceUpgradeStroke = dUpBtn:FindFirstChildOfClass("UIStroke")

	local duLbl = Instance.new("TextLabel")
	duLbl.Position = UDim2.fromOffset(8, 8)
	duLbl.Size = UDim2.new(1, -16, 1, -16)
	duLbl.BackgroundTransparency = 1
	duLbl.Font = Enum.Font.FredokaOne
	duLbl.Text = "UPGRADE PAD\nLV.2 ($250)\n1.75x POWER"
	duLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	duLbl.TextWrapped = true
	duLbl.TextSize = 16
	duLbl.ZIndex = 6
	duLbl.Parent = dUpBtn
	Theme.AddTextOutline(duLbl, 2.6, Theme.Palette.OutlineBlack)
	danceUpgradeLabel = duLbl
	globalJanitor:Add(dUpBtn.Activated:Connect(triggerUpgradeDancePad))

	-- 5c. M11-10 Super Saiyan Blue 2x Overdrive Live Energy Bar (right above STOP panel!)
	local odFrame = Instance.new("Frame")
	odFrame.Name = "DanceOverdriveBar"
	odFrame.AnchorPoint = Vector2.new(0.5, 1)
	odFrame.Position = UDim2.new(0.5, 0, 1, -168)
	odFrame.Size = UDim2.fromOffset(376, 40)
	odFrame.BackgroundColor3 = Color3.fromRGB(10, 22, 48)
	odFrame.BackgroundTransparency = 0.06
	odFrame.BorderSizePixel = 0
	odFrame.Visible = false
	odFrame.ZIndex = 12
	odFrame.Parent = gui
	overdriveBarFrame = odFrame
	Theme.AddCorner(odFrame, 12)
	Theme.AddBorderStroke(odFrame, Color3.fromRGB(72, 240, 255), 3.6, 0)

	local odFill = Instance.new("Frame")
	odFill.Name = "Fill"
	odFill.Size = UDim2.fromScale(1, 1)
	odFill.BorderSizePixel = 0
	odFill.ZIndex = 13
	odFill.Parent = odFrame
	Theme.AddCorner(odFill, 10)
	Theme.AddGradient(odFill, Color3.fromRGB(56, 238, 255), Color3.fromRGB(18, 114, 255), 0)
	overdriveBarFill = odFill

	local odLbl = Instance.new("TextLabel")
	odLbl.Size = UDim2.new(1, -14, 1, 0)
	odLbl.Position = UDim2.fromOffset(7, 0)
	odLbl.BackgroundTransparency = 1
	odLbl.Font = Enum.Font.FredokaOne
	odLbl.Text = "SUPER SAIYAN 2x OVERDRIVE! · 4.5s"
	odLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	odLbl.TextScaled = true
	odLbl.ZIndex = 15
	odLbl.Parent = odFrame
	Theme.AddTextOutline(odLbl, 2.8, Color3.fromRGB(8, 20, 56))
	overdriveBarLabel = odLbl

	-- 5d. M11-10 Reference-Image Glossy Purple/Gold Circular "×2" Click Pop-Up Button!
	local popBtn = Instance.new("TextButton")
	popBtn.Name = "DanceBoostPopupBtn"
	popBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	popBtn.Position = UDim2.fromScale(0.5, 0.35)
	popBtn.Size = UDim2.fromOffset(128, 128)
	popBtn.BackgroundColor3 = Color3.fromRGB(255, 224, 52)
	popBtn.Text = ""
	popBtn.AutoButtonColor = false
	popBtn.BorderSizePixel = 0
	popBtn.Visible = false
	popBtn.ZIndex = 20
	popBtn.Parent = gui
	boostPopupBtn = popBtn
	Theme.AddCorner(popBtn, 999)
	Theme.AddBorderStroke(popBtn, Theme.Palette.OutlineBlack, 5.0, 0)

	local pScale = Instance.new("UIScale")
	pScale.Scale = 1
	pScale.Parent = popBtn
	boostPopupScale = pScale

	-- Inner vibrant purple-magenta glossy orb
	local innerOrb = Instance.new("Frame")
	innerOrb.Name = "InnerOrb"
	innerOrb.AnchorPoint = Vector2.new(0.5, 0.5)
	innerOrb.Position = UDim2.fromScale(0.5, 0.5)
	innerOrb.Size = UDim2.new(1, -14, 1, -14)
	innerOrb.BorderSizePixel = 0
	innerOrb.ZIndex = 21
	innerOrb.Parent = popBtn
	Theme.AddCorner(innerOrb, 999)
	Theme.AddGradient(innerOrb, Color3.fromRGB(246, 86, 255), Color3.fromRGB(142, 26, 226), 90)
	Theme.AddBorderStroke(innerOrb, Theme.Palette.OutlineBlack, 3.6, 0)

	-- Top white curved glossy shine crescent
	local gloss = Instance.new("Frame")
	gloss.Name = "GlossShine"
	gloss.AnchorPoint = Vector2.new(0.5, 0)
	gloss.Position = UDim2.new(0.5, 0, 0, 5)
	gloss.Size = UDim2.fromScale(0.70, 0.34)
	gloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	gloss.BackgroundTransparency = 0.68
	gloss.BorderSizePixel = 0
	gloss.ZIndex = 22
	gloss.Parent = innerOrb
	Theme.AddCorner(gloss, 999)

	-- Cartoon White Pointing Hand Icon (exact match to user's reference image!)
	local handIcon = Instance.new("ImageLabel")
	handIcon.Name = "HandIcon"
	handIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	handIcon.Position = UDim2.fromScale(0.46, 0.48)
	handIcon.Size = UDim2.fromOffset(78, 78)
	handIcon.BackgroundTransparency = 1
	handIcon.Image = Theme.Assets.TapHand
	handIcon.ScaleType = Enum.ScaleType.Fit
	handIcon.Rotation = -6
	handIcon.ZIndex = 23
	handIcon.Parent = innerOrb

	-- Bold Comic "×2" Badge at Bottom-Right Corner
	local x2Lbl = Instance.new("TextLabel")
	x2Lbl.Name = "MultBadge"
	x2Lbl.AnchorPoint = Vector2.new(1, 1)
	x2Lbl.Position = UDim2.new(1, 8, 1, 6)
	x2Lbl.Size = UDim2.fromOffset(66, 46)
	x2Lbl.BackgroundTransparency = 1
	x2Lbl.Font = Enum.Font.FredokaOne
	x2Lbl.Text = "×2"
	x2Lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	x2Lbl.TextScaled = true
	x2Lbl.ZIndex = 25
	x2Lbl.Parent = popBtn
	Theme.AddTextOutline(x2Lbl, 4.4, Theme.Palette.OutlineBlack)

	-- Urgent Golden Countdown Drain Bar right below the ×2 circle
	local tTrack = Instance.new("Frame")
	tTrack.Name = "TimerTrack"
	tTrack.AnchorPoint = Vector2.new(0.5, 0)
	tTrack.Position = UDim2.new(0.5, 0, 1, 8)
	tTrack.Size = UDim2.fromOffset(96, 11)
	tTrack.BackgroundColor3 = Color3.fromRGB(20, 22, 30)
	tTrack.BorderSizePixel = 0
	tTrack.ZIndex = 22
	tTrack.Parent = popBtn
	Theme.AddCorner(tTrack, 6)
	Theme.AddBorderStroke(tTrack, Theme.Palette.OutlineBlack, 2.4, 0)

	local tFill = Instance.new("Frame")
	tFill.Name = "TimerFill"
	tFill.Size = UDim2.fromScale(1, 1)
	tFill.BackgroundColor3 = Color3.fromRGB(255, 224, 52)
	tFill.BorderSizePixel = 0
	tFill.ZIndex = 23
	tFill.Parent = tTrack
	Theme.AddCorner(tFill, 5)
	boostPopupTimerFill = tFill

	globalJanitor:Add(popBtn.Activated:Connect(handleDanceBoostPopupClick))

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

	-- 4. Plot-Front Dance-Training STOP Sign + Upgradeable Dance Pad + Passive Power Pill + M11-10 ×2 Pop-Up!
	local isDancing = SkyBiomeController.IsDanceTraining()
		or localPlayer:GetAttribute("IsDanceTraining") == true
	local onVipPad = localPlayer:GetAttribute("OnVipDancePad") == true
	local canSpawnDancePopup = (isDancing or onVipPad) and not launchTel.IsLaunching and not inRun
	local inPupuWorld = workspace:FindFirstChild("World") ~= nil

	-- Update ×2 Click Pop-Up lifecycle while dancing
	if canSpawnDancePopup then
		if not wasDancingLastFrame then
			wasDancingLastFrame = true
			nextBoostPopupAt = now + BOOST_POPUP_FIRST_DELAY
		end
		if boostPopupActive then
			local rem = boostPopupExpiresAt - now
			if rem <= 0 then
				hideBoostPopup(false)
				nextBoostPopupAt = now
					+ boostRng:NextNumber(BOOST_POPUP_MIN_INTERVAL, BOOST_POPUP_MAX_INTERVAL)
			else
				if boostPopupTimerFill then
					local frac = math.clamp(rem / BOOST_POPUP_LIFETIME, 0, 1)
					boostPopupTimerFill.Size = UDim2.fromScale(frac, 1)
					boostPopupTimerFill.BackgroundColor3 = if frac < 0.35
						then Color3.fromRGB(255, 76, 76)
						else Color3.fromRGB(255, 224, 52)
				end
				if boostPopupScale and (now - boostPopupSpawnedAt) > 0.22 then
					boostPopupScale.Scale = 1.0 + 0.06 * math.sin((now - boostPopupSpawnedAt) * 16)
				end
			end
		elseif now >= nextBoostPopupAt then
			spawnDanceBoostPopup()
		end
	else
		wasDancingLastFrame = false
		if boostPopupActive then
			hideBoostPopup(true)
		end
	end

	-- Update Super Saiyan Blue 2x Overdrive Energy Meter Bar
	local odActive, odRem, odCombo = SkyBiomeController.GetDanceOverdriveState()
	if overdriveBarFrame then
		overdriveBarFrame.Visible = inPupuWorld and odActive and not launchTel.IsLaunching
	end
	if odActive then
		if overdriveBarFill then
			overdriveBarFill.Size = UDim2.fromScale(math.clamp(odRem / 4.5, 0.03, 1), 1)
		end
		if overdriveBarLabel then
			local comboTxt = if odCombo > 1 then string.format(" · COMBO x%d", odCombo) else ""
			overdriveBarLabel.Text =
				string.format("SUPER SAIYAN 2x SPEED!%s · %.1fs", comboTxt, odRem)
		end
	end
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
		local rawPartyPct = localPlayer:GetAttribute("DancePartyBonusPct")
		local partyPct = if typeof(rawPartyPct) == "number" then rawPartyPct else 0
		local partySuffix = if partyPct > 0 then string.format(" · PARTY +%d%%!", partyPct) else ""
		stopPowerLabel.Text = string.format(
			"LV.%d (%.2fx) · POWER: %d%s",
			curPadDef.Level,
			curPadDef.Multiplier,
			jpNum,
			partySuffix
		)
	end

	-- [DEV 1] Live INTERCEPT ALERT! countdown & energetic pulse
	if interceptBtn and interceptBtn.Visible then
		if now >= interceptExpiresAt or hasEgg or localPlayer:GetAttribute("IsInFTUE") == true then
			hideInterceptAlert()
		elseif interceptBtnScale then
			interceptBtnScale.Scale = 1.0 + 0.045 * math.sin(now * 14)
		end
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
		-- The egg gamble owns the screen at the apex
		ascentPanel.Visible = launchTel.IsLaunching and not launchTel.IsAtApex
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
				ascentNextLabel.Text = string.format(
					"MAX SPACE AREA REACHED! GUARANTEED %s OR BETTER!",
					string.upper(launchTel.Biome.RewardRarity)
				)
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
	requestDanceBoostRemote = Remotes.WaitForEvent(Remotes.EventNames.RequestDanceBoostClick, 10)
	requestUseToolRemote = Remotes.WaitForEvent(Remotes.EventNames.RequestUseTool, 10)
	requestLiveInterceptRemote = Remotes.WaitForEvent(Remotes.EventNames.RequestIntercept, 10)

	local interceptAlertRemote = Remotes.WaitForEvent(Remotes.EventNames.InterceptAlert, 10)
	if interceptAlertRemote then
		globalJanitor:Add(interceptAlertRemote.OnClientEvent:Connect(function(payload: unknown)
			if typeof(payload) == "table" then
				showInterceptAlert(payload :: { [string]: unknown })
			end
		end))
	end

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
