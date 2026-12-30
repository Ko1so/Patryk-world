--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)
local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

export type MemeBannerOptions = {
	BannerText: string,
	Quote: string?,
	AccentColor: Color3?,
	FlashStrength: number?,
}

local DEFAULT_CAPTIONS = {
	"ACCEPTABLE KAPUSTOCHKA.",
	"PATRIK APPROVES (...)",
	"PA-PA-PA-PATRIK!",
	"KA-KA-KAPUSTOCHKA!",
	"*EAR TWITCH* ...GOOD.",
}

local POP_IN_INFO = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local FADE_OUT_INFO = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local FLASH_OUT_INFO = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local HOLD_SECONDS = 2.15
local MIN_TRIGGER_INTERVAL = 0.65

local localPlayer = Players.LocalPlayer

local screenGui: ScreenGui? = nil
local flashFrame: Frame? = nil
local bannerFrame: Frame? = nil
local bannerScale: UIScale? = nil
local bannerStroke: UIStroke? = nil
local headlineLabel: TextLabel? = nil
local quoteLabel: TextLabel? = nil

local hideThread: thread? = nil
local activeTweens: { Tween } = {}
local connections: { RBXScriptConnection } = {}
local lastShownAt = 0
local fallbackIdx = 0
local started = false

local function cancelTweens()
	for _, tween in activeTweens do
		tween:Cancel()
	end
	table.clear(activeTweens)
end

local function cancelHideThread()
	if hideThread then
		local t = hideThread
		hideThread = nil
		if coroutine.running() ~= t then
			task.cancel(t)
		end
	end
end

local function resolveAccentForKind(kind: string): Color3
	if kind == "GoldenKapustochka" or kind == "BossDefeat" or kind == "WorldUnlock" then
		return UIConfig.Colors.AccentGold
	elseif kind == "Turbo" or kind == "Speed" or kind == "Rebirth" then
		return UIConfig.Colors.AccentCyan
	elseif kind == "PetFusion" then
		return UIConfig.Colors.AccentPurple
	end
	return UIConfig.Colors.AccentGreen
end

local function ensureGui()
	if screenGui and screenGui.Parent ~= nil then
		return
	end

	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("PatrikMemeBannerGui")
	if existing then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "PatrikMemeBannerGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 26
	gui.Parent = playerGui
	screenGui = gui

	-- Brief subtle sigma contrast flash overlay (non-blocking)
	local flash = Instance.new("Frame")
	flash.Name = "SigmaFlash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.fromRGB(245, 255, 235)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Active = false
	flash.ZIndex = 1
	flash.Parent = gui
	flashFrame = flash

	-- Mobile-safe banner centered below top HUD bar
	local banner = Instance.new("Frame")
	banner.Name = "MemeBannerCard"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 128)
	banner.Size = UDim2.fromOffset(390, 68)
	banner.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	banner.BackgroundTransparency = 1
	banner.BorderSizePixel = 0
	banner.Visible = false
	banner.ZIndex = 5
	banner.Parent = gui
	bannerFrame = banner

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UIConfig.CornerRadius.Large
	corner.Parent = banner

	local stroke = Instance.new("UIStroke")
	stroke.Color = UIConfig.Colors.AccentGreen
	stroke.Thickness = 3
	stroke.Transparency = 1
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = banner
	bannerStroke = stroke

	local scale = Instance.new("UIScale")
	scale.Scale = 0.75
	scale.Parent = banner
	bannerScale = scale

	local badge = Instance.new("TextLabel")
	badge.Name = "PatrikBadge"
	badge.AnchorPoint = Vector2.new(0, 0.5)
	badge.Position = UDim2.new(0, 12, 0.5, 0)
	badge.Size = UDim2.fromOffset(42, 42)
	badge.BackgroundColor3 = Color3.fromRGB(48, 175, 92)
	badge.Font = UIConfig.Fonts.Title
	badge.Text = "P"
	badge.TextColor3 = UIConfig.Colors.TextDark
	badge.TextSize = 24
	badge.ZIndex = 6
	badge.Parent = banner

	local badgeCorner = Instance.new("UICorner")
	badgeCorner.CornerRadius = UIConfig.CornerRadius.Pill
	badgeCorner.Parent = badge

	local headline = Instance.new("TextLabel")
	headline.Name = "Headline"
	headline.Position = UDim2.fromOffset(64, 8)
	headline.Size = UDim2.new(1, -76, 0, 28)
	headline.BackgroundTransparency = 1
	headline.Font = UIConfig.Fonts.Title
	headline.Text = "ACCEPTABLE KAPUSTOCHKA."
	headline.TextColor3 = UIConfig.Colors.AccentGold
	headline.TextSize = 20
	headline.TextScaled = true
	headline.TextXAlignment = Enum.TextXAlignment.Left
	headline.ZIndex = 6
	headline.Parent = banner
	headlineLabel = headline

	local quote = Instance.new("TextLabel")
	quote.Name = "Quote"
	quote.Position = UDim2.fromOffset(64, 38)
	quote.Size = UDim2.new(1, -76, 0, 20)
	quote.BackgroundTransparency = 1
	quote.Font = UIConfig.Fonts.Body
	quote.Text = "*slow blink* ...Good enough."
	quote.TextColor3 = UIConfig.Colors.TextSecondary
	quote.TextSize = 13
	quote.TextTruncate = Enum.TextTruncate.AtEnd
	quote.TextXAlignment = Enum.TextXAlignment.Left
	quote.ZIndex = 6
	quote.Parent = banner
	quoteLabel = quote
end

local PatrikMemeBannerView = {}

function PatrikMemeBannerView.Show(opts: MemeBannerOptions)
	-- A joke must not cover the track in the middle of a run (the pickup toast tells the reward)
	if HudMode.Get() ~= "Lobby" then
		return
	end
	ensureGui()
	local banner = bannerFrame
	local scale = bannerScale
	local stroke = bannerStroke
	local headline = headlineLabel
	local quote = quoteLabel
	if not banner or not scale or not stroke or not headline or not quote then
		return
	end

	local now = os.clock()
	if now - lastShownAt < MIN_TRIGGER_INTERVAL then
		return
	end
	lastShownAt = now

	cancelHideThread()
	cancelTweens()

	local accent = opts.AccentColor or UIConfig.Colors.AccentGreen
	headline.Text = string.upper(opts.BannerText)
	headline.TextColor3 = accent
	if opts.Quote and #opts.Quote > 0 then
		quote.Text = opts.Quote
		quote.Visible = true
	else
		quote.Text = "Patrik remains completely unbothered."
		quote.Visible = true
	end

	stroke.Color = accent
	banner.Visible = true
	banner.BackgroundTransparency = 0.9
	stroke.Transparency = 1
	scale.Scale = 0.72

	local inScale = TweenService:Create(scale, POP_IN_INFO, { Scale = 1.0 })
	local inBg = TweenService:Create(banner, POP_IN_INFO, { BackgroundTransparency = 0.08 })
	local inStroke = TweenService:Create(stroke, POP_IN_INFO, { Transparency = 0.05 })
	table.insert(activeTweens, inScale)
	table.insert(activeTweens, inBg)
	table.insert(activeTweens, inStroke)
	inScale:Play()
	inBg:Play()
	inStroke:Play()

	-- Brief sigma contrast flash
	local flash = flashFrame
	if flash then
		local strength = math.clamp(opts.FlashStrength or 0.16, 0, 0.3)
		if strength > 0.01 then
			flash.BackgroundColor3 = accent
			flash.BackgroundTransparency = 1 - strength
			local flashTween =
				TweenService:Create(flash, FLASH_OUT_INFO, { BackgroundTransparency = 1 })
			table.insert(activeTweens, flashTween)
			flashTween:Play()
		end
	end

	hideThread = task.delay(HOLD_SECONDS, function()
		hideThread = nil
		if not banner.Parent then
			return
		end
		local outScale = TweenService:Create(scale, FADE_OUT_INFO, { Scale = 0.88 })
		local outBg = TweenService:Create(banner, FADE_OUT_INFO, { BackgroundTransparency = 1 })
		local outStroke = TweenService:Create(stroke, FADE_OUT_INFO, { Transparency = 1 })
		table.insert(activeTweens, outScale)
		table.insert(activeTweens, outBg)
		table.insert(activeTweens, outStroke)
		outBg.Completed:Once(function()
			if banner.BackgroundTransparency >= 0.98 then
				banner.Visible = false
			end
		end)
		outScale:Play()
		outBg:Play()
		outStroke:Play()
	end)
end

function PatrikMemeBannerView.HandleRemotePayload(raw: unknown)
	if typeof(raw) ~= "table" then
		fallbackIdx = (fallbackIdx % #DEFAULT_CAPTIONS) + 1
		PatrikMemeBannerView.Show({
			BannerText = DEFAULT_CAPTIONS[fallbackIdx],
		})
		return
	end

	local data = raw :: { [string]: unknown }
	local kind = if typeof(data.Kind) == "string" then data.Kind else "Kapustochka"
	local bannerText = if typeof(data.BannerText) == "string"
			and #(data.BannerText :: string) > 0
		then data.BannerText :: string
		elseif
			typeof(data.Caption) == "string" and #(data.Caption :: string) > 0
		then data.Caption :: string
		elseif typeof(data.Text) == "string" and #(data.Text :: string) > 0 then data.Text :: string
		else nil

	if not bannerText then
		fallbackIdx = (fallbackIdx % #DEFAULT_CAPTIONS) + 1
		bannerText = DEFAULT_CAPTIONS[fallbackIdx]
	end

	local quote = if typeof(data.Quote) == "string" and #(data.Quote :: string) > 0
		then data.Quote :: string
		else nil

	local flashStrength = if kind == "BossDefeat"
			or kind == "GoldenKapustochka"
			or kind == "Rebirth"
		then 0.24
		else 0.14

	PatrikMemeBannerView.Show({
		BannerText = bannerText :: string,
		Quote = quote,
		AccentColor = resolveAccentForKind(kind),
		FlashStrength = flashStrength,
	})
end

function PatrikMemeBannerView.Init()
	ensureGui()
end

function PatrikMemeBannerView.Start()
	if started then
		return
	end
	started = true
	ensureGui()

	task.spawn(function()
		local memeRemote = Registry.WaitForEvent("PatrikMemeEvent", 12)
		if memeRemote then
			table.insert(
				connections,
				memeRemote.OnClientEvent:Connect(PatrikMemeBannerView.HandleRemotePayload)
			)
		end
	end)
end

function PatrikMemeBannerView.Destroy()
	started = false
	cancelHideThread()
	cancelTweens()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	if screenGui then
		screenGui:Destroy()
		screenGui = nil
	end
	flashFrame = nil
	bannerFrame = nil
	bannerScale = nil
	bannerStroke = nil
	headlineLabel = nil
	quoteLabel = nil
end

return table.freeze(PatrikMemeBannerView)
