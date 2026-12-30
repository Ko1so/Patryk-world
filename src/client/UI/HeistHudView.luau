--!strict
-- Lane B (HYPPY Client): HeistHudView (Order = 61)
--   - Server news, shown in the lobby only so it never covers a run
--   - The INTERCEPT button when somebody else carries a good egg
--   - The timing meter next to the space jump pad (Space, gamepad A or a tap on the meter)
--   - BAT [F] and TRAP [G] in the shared run button cluster (RunActions)
-- The dance pad has its own panels in DancePadView.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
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
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local SkyBiomeController = require(
	script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("SkyBiomeController") :: ModuleScript
)
local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local Portraits = require(script.Parent:WaitForChild("Portraits") :: ModuleScript)
local RunActions = require(script.Parent:WaitForChild("RunActions") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local Toasts = require(script.Parent:WaitForChild("Toasts") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity

type Intercept = {
	Holder: Frame,
	Scale: UIScale,
	Gradient: UIGradient,
	Lip: UIShadow,
	Egg: Frame,
	Title: TextLabel,
	Detail: TextLabel,
	Timer: Frame,
}
type Meter = { Frame: Frame, Title: TextLabel, Needle: Frame }

local WHITE = Color3.new(1, 1, 1)
local BOUNCE_PAD_DETECT_RADIUS = 18.5
local PAD_CHECK_SECONDS = 0.1
local CHARGE_SWEEP_SPEED = 2.6
-- Shares of the meter that SkyBiomeConfig.EvaluateTiming rates GREAT and PERFECT
local GREAT_SHARE = 0.46
local PERFECT_SHARE = 0.17
local INTERCEPT_SIZE = Vector2.new(430, 86)
-- Phones: the free space between the side menus
local INTERCEPT_LOW_WIDTH_SHARE = 0.38
local INTERCEPT_TOP = 96
local INTERCEPT_MESSAGE_GAP = 12
local INTERCEPT_PAD_BUTTON = Enum.KeyCode.ButtonY
local METER_SIZE = Vector2.new(330, 78)
local METER_BOTTOM = 116
local POP_INFO = TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local screenGui: ScreenGui? = nil
local hudScale = 1

-- Live PvP alert: one at a time, a better egg replaces a lesser one
local intercept: Intercept? = nil
local interceptTargetId: number? = nil
local interceptRank = 0
local interceptStartedAt = 0
local interceptExpiresAt = 0

local meter: Meter? = nil
local chargeClock = 0
local nearBouncePad = false
local isAtBouncePad = false
local nextPadCheckAt = 0

local batAction: RunActions.Action? = nil
local trapAction: RunActions.Action? = nil
local trapDef = ToolConfig.GetTool("StickyCabbage")
local TRAP_COOLDOWN_SECONDS = if trapDef then trapDef.CooldownSeconds else 4
local batReadyAt = 0
local trapReadyAt = 0

local requestBounceRemote: RemoteEvent? = nil
local requestUseToolRemote: RemoteEvent? = nil
local requestInterceptRemote: RemoteEvent? = nil

-- The needle's distance from the middle: 1.0 in the centre, down to 0.25 at the ends
local function getCurrentChargeAlpha(): number
	local position = 0.5 + 0.5 * math.sin(chargeClock)
	local fromCenter = math.abs(position - 0.5) * 2
	return math.clamp(1.0 - fromCenter * 0.75, 0.25, 1.0)
end

local function triggerBounceLaunch()
	if not nearBouncePad or not requestBounceRemote or SkyBiomeController.IsSpaceLaunching() then
		return
	end
	local alpha = getCurrentChargeAlpha()
	requestBounceRemote:FireServer({
		ChargeAlpha = alpha,
	})
	if meter then
		meter.Title.Text = (SkyBiomeConfig.EvaluateTiming(alpha))
	end
end

local function hideIntercept()
	interceptTargetId = nil
	interceptRank = 0
	interceptExpiresAt = 0
	if intercept then
		intercept.Holder.Visible = false
	end
	Toasts.KeepBelow(nil)
end

local function showIntercept(payload: { [string]: unknown })
	if
		localPlayer:GetAttribute("IsInFTUE") == true
		or localPlayer:GetAttribute("CarriedEggRarity") ~= nil
	then
		return
	end
	local rarity: EggRarity = if EggConfig.IsValidRarity(payload.Rarity)
		then payload.Rarity :: EggRarity
		else "Epic"
	local rank = table.find(EggConfig.Order, rarity) or 1
	local now = os.clock()
	if interceptTargetId and now < interceptExpiresAt and rank < interceptRank then
		return
	end
	local targetId = if typeof(payload.TargetUserId) == "number"
		then math.floor(payload.TargetUserId :: number)
		else nil
	local view = intercept
	if not view or not targetId or targetId == localPlayer.UserId then
		return
	end

	local distance = if typeof(payload.DistanceStuds) == "number"
		then math.max(0, math.floor(payload.DistanceStuds :: number))
		else 0
	local duration = if typeof(payload.DurationSeconds) == "number"
		then math.clamp(payload.DurationSeconds :: number, 1.5, 8.0)
		else GameConfig.InterceptAlertDurationSeconds
	local accent = if typeof(payload.AccentColor) == "Color3"
		then payload.AccentColor :: Color3
		else Theme.Tones.Orange.Bottom
	local targetName = if typeof(payload.TargetName) == "string"
		then payload.TargetName :: string
		else "a runner"

	interceptTargetId = targetId
	interceptRank = rank
	interceptStartedAt = now
	interceptExpiresAt = now + duration

	view.Title.Text = string.format("STEAL THE %s EGG!", string.upper(rarity))
	view.Detail.Text = string.format("%s has it, %d m away", targetName, distance)
	view.Gradient.Color = ColorSequence.new(accent:Lerp(WHITE, 0.3), accent)
	view.Lip.Color = accent:Lerp(Theme.Palette.Ink, 0.55)
	UiKit.Clear(view.Egg)
	Portraits.Egg(view.Egg, rarity)
	view.Holder.Visible = true
	Toasts.KeepBelow((INTERCEPT_TOP + INTERCEPT_SIZE.Y + INTERCEPT_MESSAGE_GAP) * hudScale)
end

local function onInterceptClicked()
	local targetId = interceptTargetId
	if not targetId or not requestInterceptRemote then
		return
	end
	hideIntercept()
	-- Zero client trust: send ONLY target userId (NEVER coordinates!)
	requestInterceptRemote:FireServer({
		TargetUserId = targetId,
	})
end

local function useTool(toolId: string): boolean
	if localPlayer:GetAttribute("InRunZone") ~= true or not requestUseToolRemote then
		return false
	end
	requestUseToolRemote:FireServer({
		ToolId = toolId,
	})
	return true
end

local function triggerCarrotBat()
	local now = os.clock()
	if now >= batReadyAt and useTool("CarrotBat") then
		batReadyAt = now + ToolConfig.CarrotBat.CooldownSeconds
	end
end

local function triggerStickyCabbage()
	local now = os.clock()
	if now >= trapReadyAt and useTool("StickyCabbage") then
		trapReadyAt = now + TRAP_COOLDOWN_SECONDS
	end
end

local function buildIntercept(gui: ScreenGui): Intercept
	local holder = Instance.new("Frame")
	holder.Name = "InterceptAlert"
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Size = UDim2.fromOffset(INTERCEPT_SIZE.X, INTERCEPT_SIZE.Y)
	holder.BackgroundTransparency = 1
	holder.Visible = false
	holder.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = holder

	local button = Instance.new("TextButton")
	button.Name = "InterceptButton"
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(0.5, 0.5)
	button.Size = UDim2.fromScale(1, 1)
	button.Text = ""
	button.Parent = holder
	Theme.StyleStudButton(button, Theme.Tones.Orange.Top, Theme.Tones.Orange.Bottom, nil, 18, 0.5)
	button.Activated:Connect(onInterceptClicked)
	local padKey = UiKit.PadKey(button, INTERCEPT_PAD_BUTTON, 40)
	padKey.AnchorPoint = Vector2.new(0.5, 0.5)
	padKey.Position = UDim2.new(1, -2, 0, 2)
	padKey.ZIndex = 9

	local egg = Instance.new("Frame")
	egg.Name = "Egg"
	egg.AnchorPoint = Vector2.new(0, 0.5)
	egg.Position = UDim2.new(0, -14, 0.5, -8)
	egg.Size = UDim2.fromOffset(104, 104)
	egg.BackgroundTransparency = 1
	egg.ZIndex = 6
	egg.Parent = button
	local title = UiKit.Text(button, {
		Name = "Title",
		Text = "",
		Size = UDim2.new(1, -104, 0, 34),
		Position = UDim2.fromOffset(90, 7),
		AlignX = Enum.TextXAlignment.Left,
		Max = 27,
		Wrap = false,
	})
	local detail = UiKit.Text(button, {
		Name = "Detail",
		Text = "",
		Size = UDim2.new(1, -104, 0, 20),
		Position = UDim2.fromOffset(90, 40),
		AlignX = Enum.TextXAlignment.Left,
		Max = 16,
		Wrap = false,
	})
	-- Time left to decide
	local track = UiKit.Well(
		button,
		UDim2.new(1, -108, 0, 8),
		UDim2.new(0, 92, 1, -17),
		Vector2.new(0, 0.5),
		4
	)
	local timer = Instance.new("Frame")
	timer.Name = "TimeLeft"
	timer.BackgroundColor3 = WHITE
	timer.BorderSizePixel = 0
	timer.Size = UDim2.fromScale(1, 1)
	timer.ZIndex = 6
	timer.Parent = track
	Theme.AddCorner(timer, 4)
	return {
		Holder = holder,
		Scale = scale,
		Gradient = button:FindFirstChildOfClass("UIGradient") :: UIGradient,
		Lip = button:FindFirstChild("Lip") :: UIShadow,
		Egg = egg,
		Title = title,
		Detail = detail,
		Timer = timer,
	}
end

local function buildMeter(gui: ScreenGui): (Meter, UIScale)
	local frame = Instance.new("TextButton")
	frame.Name = "LaunchMeter"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Size = UDim2.fromOffset(METER_SIZE.X, METER_SIZE.Y)
	frame.BackgroundTransparency = 1
	frame.Text = ""
	frame.Visible = false
	frame.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	frame.Activated:Connect(triggerBounceLaunch)

	local title = UiKit.Text(frame, {
		Name = "Title",
		Text = "",
		Size = UDim2.new(1, 0, 0, 32),
		Max = 25,
		Wrap = false,
	})
	local track = UiKit.Well(frame, UDim2.new(1, 0, 0, 34), UDim2.fromOffset(0, 38), nil, 12)
	local function addZone(share: number, tone: Theme.ToneName, zIndex: number)
		local def = Theme.Tones[tone]
		local zone = Instance.new("Frame")
		zone.Name = tone
		zone.AnchorPoint = Vector2.new(0.5, 0)
		zone.Position = UDim2.fromScale(0.5, 0)
		zone.Size = UDim2.fromScale(share, 1)
		zone.BorderSizePixel = 0
		zone.ZIndex = zIndex
		Theme.AddCorner(zone, 6)
		Theme.AddGradient(zone, def.Top, def.Bottom)
		Theme.AddBevel(zone, def.Lip, 5, 0.4)
		zone.Parent = track
	end
	addZone(GREAT_SHARE, "Gold", 6)
	addZone(PERFECT_SHARE, "Lime", 7)
	local needle = Instance.new("Frame")
	needle.Name = "Needle"
	needle.AnchorPoint = Vector2.new(0.5, 0.5)
	needle.Position = UDim2.fromScale(0.5, 0.5)
	needle.Size = UDim2.new(0, 13, 1, 14)
	needle.BorderSizePixel = 0
	needle.ZIndex = 9
	Theme.AddCorner(needle, 6)
	Theme.AddGradient(needle, WHITE, Color3.fromRGB(206, 218, 242))
	Theme.AddBorderStroke(needle, nil, 3)
	needle.Parent = track
	return { Frame = frame, Title = title, Needle = needle }, scale
end

local function buildUi()
	if screenGui then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuHeistHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 14
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	screenGui = gui
	globalJanitor:Add(gui)

	local alert = buildIntercept(gui)
	intercept = alert
	local newMeter, meterScale = buildMeter(gui)
	meter = newMeter
	local function place()
		local screen = gui.AbsoluteSize
		local scale = HudMode.GetScale(screen)
		hudScale = scale
		meterScale.Scale = scale
		-- The lobby's menus are wider on the left; during a run the middle is free
		local center = if HudMode.Get() == "Run" then 0.5 else HudMode.GetLobbyCenter(screen)
		newMeter.Frame.Position = UDim2.new(center, 0, 1, -METER_BOTTOM * scale)
		alert.Holder.Position = UDim2.new(center, 0, 0, INTERCEPT_TOP * scale)
		local width = if HudMode.IsLow(screen)
			then math.min(INTERCEPT_SIZE.X, screen.X * INTERCEPT_LOW_WIDTH_SHARE / scale)
			else INTERCEPT_SIZE.X
		alert.Holder.Size = UDim2.fromOffset(width, INTERCEPT_SIZE.Y)
	end
	HudMode.ObserveScale(gui, place)
	globalJanitor:Add(HudMode.Observe(place))

	-- Combat tools join SLIDE and DASH in the run button cluster
	batAction = RunActions.Add({
		Id = "Bat",
		Label = "BAT",
		Key = "F",
		Icon = "Bat",
		Tone = "Red",
		OnActivated = triggerCarrotBat,
	})
	trapAction = RunActions.Add({
		Id = "Trap",
		Label = "TRAP",
		Key = "G",
		Icon = "Trap",
		Tone = "Lime",
		OnActivated = triggerStickyCabbage,
	})
end

local function getMeterHint(): string
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		return "TAP IN THE GREEN!"
	elseif UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		-- "ButtonA" on Xbox, "ButtonCross" on PlayStation
		local name = UserInputService:GetStringForKeyCode(Enum.KeyCode.ButtonA)
		return "PRESS " .. string.upper((string.gsub(name, "Button", ""))) .. " IN THE GREEN!"
	end
	return "PRESS SPACE IN THE GREEN!"
end

local function isNearBouncePad(): boolean
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return false
	end
	for _, inst in CollectionService:GetTagged(Remotes.Tags.BouncePad) do
		local part = if inst:IsA("BasePart")
			then inst
			elseif inst:IsA("Model") then (inst.PrimaryPart or inst:FindFirstChildWhichIsA(
				"BasePart"
			))
			else nil
		if
			part
			and part.Parent
			and (part.Position - root.Position).Magnitude <= BOUNCE_PAD_DETECT_RADIUS
		then
			return true
		end
	end
	return false
end

local function stepMeter(now: number, dt: number, hasEgg: boolean)
	if now >= nextPadCheckAt then
		nextPadCheckAt = now + PAD_CHECK_SECONDS
		isAtBouncePad = isNearBouncePad()
	end
	local view = meter
	local wasNear = nearBouncePad
	nearBouncePad = isAtBouncePad and not hasEgg and not SkyBiomeController.IsSpaceLaunching()
	if not view then
		return
	end
	if nearBouncePad ~= wasNear then
		view.Frame.Visible = nearBouncePad
		view.Title.Text = getMeterHint()
	end
	if nearBouncePad then
		chargeClock += dt * CHARGE_SWEEP_SPEED
		view.Needle.Position = UDim2.fromScale(0.5 + 0.5 * math.sin(chargeClock), 0.5)
	end
end

local function stepIntercept(now: number, hasEgg: boolean)
	local view = intercept
	if not view or not interceptTargetId then
		return
	end
	if now >= interceptExpiresAt or hasEgg or localPlayer:GetAttribute("IsInFTUE") == true then
		hideIntercept()
		return
	end
	local total = interceptExpiresAt - interceptStartedAt
	view.Timer.Size = UDim2.fromScale(math.clamp((interceptExpiresAt - now) / total, 0, 1), 1)
	local age = now - interceptStartedAt
	local entrance = TweenService:GetValue(
		math.min(1, age / POP_INFO.Time),
		POP_INFO.EasingStyle,
		POP_INFO.EasingDirection
	)
	view.Scale.Scale = hudScale * math.max(0.2, entrance) * (1 + 0.035 * math.sin(age * 11))
end

local function stepHud(dt: number)
	local now = os.clock()
	if localPlayer:GetAttribute("InRunZone") == true then
		if batAction then
			batAction.SetCooldown(batReadyAt - now, ToolConfig.CarrotBat.CooldownSeconds)
		end
		if trapAction then
			trapAction.SetCooldown(trapReadyAt - now, TRAP_COOLDOWN_SECONDS)
		end
	end
	local hasEgg = EggConfig.IsValidRarity(localPlayer:GetAttribute("CarriedEggRarity"))
	stepMeter(now, dt, hasEgg)
	stepIntercept(now, hasEgg)
end

local function onNews(payload: unknown)
	if typeof(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: unknown }
	if typeof(data.Message) ~= "string" or data.Message == "" then
		return
	end
	-- Server banners call it Color
	local accent = data.AccentColor or data.Color
	local color = if typeof(accent) == "Color3" then accent :: Color3 else nil
	if data.Personal == true then
		Toasts.Show(data.Message :: string, color)
	elseif HudMode.Get() == "Lobby" then
		Toasts.News(data.Message :: string, color)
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
	requestInterceptRemote = Remotes.WaitForEvent(Remotes.EventNames.RequestIntercept, 10)

	local interceptAlertRemote = Remotes.WaitForEvent(Remotes.EventNames.InterceptAlert, 10)
	if interceptAlertRemote then
		globalJanitor:Add(interceptAlertRemote.OnClientEvent:Connect(function(payload: unknown)
			if typeof(payload) == "table" then
				showIntercept(payload :: { [string]: unknown })
			end
		end))
	end
	local alertRemote = Remotes.WaitForEvent(Remotes.EventNames.HeistAlert, 10)
	if alertRemote then
		globalJanitor:Add(alertRemote.OnClientEvent:Connect(onNews))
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
			elseif input.KeyCode == INTERCEPT_PAD_BUTTON then
				-- While a window is open the card is behind it
				if not GuiService.SelectedObject then
					onInterceptClicked()
				end
			elseif
				nearBouncePad
				and (input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA)
			then
				triggerBounceLaunch()
			end
		end)
	)

	-- Picking up or putting down a gamepad on the launch pad
	globalJanitor:Add(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		if meter then
			meter.Title.Text = getMeterHint()
		end
	end))
	globalJanitor:Add(RunService.RenderStepped:Connect(stepHud))
end

function HeistHudView.Cleanup()
	globalJanitor:Cleanup()
	screenGui = nil
	intercept = nil
	meter = nil
	batAction = nil
	trapAction = nil
end

return table.freeze(HeistHudView)
