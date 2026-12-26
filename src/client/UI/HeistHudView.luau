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
local ToolConfig = require(ConfigFolder:WaitForChild("ToolConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local BOUNCE_PAD_DETECT_RADIUS = 13.5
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

local batReadyAt = 0
local cabbageReadyAt = 0

local requestBounceRemote: RemoteEvent? = nil
local requestUseToolRemote: RemoteEvent? = nil

local function getCurrentChargeAlpha(): number
	-- Sweet spot is at center (0.5) -> returns 1.0 at center, tapering down to 0.25 at edges
	local pos = 0.5 + 0.5 * math.sin(chargeClock)
	local distFromCenter = math.abs(pos - 0.5) * 2
	return math.clamp(1.0 - distFromCenter * 0.75, 0.25, 1.0)
end

local function triggerBounceLaunch()
	if not nearBouncePad or not requestBounceRemote then
		return
	end
	local alpha = getCurrentChargeAlpha()
	requestBounceRemote:FireServer({
		ChargeAlpha = alpha,
	})
	if chargeTitle then
		chargeTitle.Text = if alpha >= 0.85 then "PERFECT BOUNCE! (1.25x)" else "BOUNCE LAUNCH!"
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
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = pg
	screenGui = gui
	globalJanitor:Add(gui)

	-- 1. Live Server Heist Top Banner
	local banner = Instance.new("Frame")
	banner.Name = "HeistTopBanner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 56)
	banner.Size = UDim2.fromOffset(440, 40)
	banner.BackgroundColor3 = Color3.fromRGB(16, 20, 34)
	banner.BackgroundTransparency = 0.12
	banner.BorderSizePixel = 0
	banner.Visible = false
	banner.Parent = gui
	topBanner = banner

	local bCorner = Instance.new("UICorner")
	bCorner.CornerRadius = UDim.new(0, 12)
	bCorner.Parent = banner

	local bStroke = Instance.new("UIStroke")
	bStroke.Color = GameConfig.Colors.ExtractionPortal
	bStroke.Thickness = 2.6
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
	cTitle.Text = "BOUNCE TIMING [SPACE / TAP]"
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

	local sweetSpot = Instance.new("Frame")
	sweetSpot.AnchorPoint = Vector2.new(0.5, 0)
	sweetSpot.Position = UDim2.fromScale(0.5, 0)
	sweetSpot.Size = UDim2.fromScale(0.24, 1)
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

	-- 3. BouncePad timing charge bar
	nearBouncePad = isNearAnyBouncePad()
	if chargeFrame then
		chargeFrame.Visible = nearBouncePad
	end
	if nearBouncePad and chargeNeedle then
		chargeClock += dt * CHARGE_SWEEP_SPEED
		local posX = 0.5 + 0.5 * math.sin(chargeClock)
		chargeNeedle.Position = UDim2.fromScale(posX, 0.5)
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
