--!strict
-- Patrik's comments: a small card with his face that pops up in the lobby and leaves by itself.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared:WaitForChild("Remotes"):WaitForChild("Registry") :: ModuleScript)
local SettingsController = require(
	script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("SettingsController") :: ModuleScript
)
local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local Toasts = require(script.Parent:WaitForChild("Toasts") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)

export type MemeBannerOptions = {
	BannerText: string,
	Quote: string?,
	AccentColor: Color3?,
	FlashStrength: number?,
}

type Banner = {
	Card: Frame,
	Scale: UIScale,
	Gradient: UIGradient,
	Headline: TextLabel,
	Quote: TextLabel,
	Flash: Frame,
	FullScale: number,
}

local DEFAULT_CAPTIONS = {
	"ACCEPTABLE KAPUSTOCHKA.",
	"PATRIK APPROVES (...)",
	"PA-PA-PA-PATRIK!",
	"KA-KA-KAPUSTOCHKA!",
	"*EAR TWITCH* ...GOOD.",
}
local DEFAULT_QUOTE = "Patrik remains completely unbothered."

local CARD_SIZE = Vector2.new(410, 88)
-- Below the toasts
local TOP = 176
local LOW_SCREEN_TOP = 118
local LOW_SCREEN_SHARE = 0.42
local POP_IN_INFO = TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local POP_OUT_INFO = TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.In)
local FLASH_OUT_INFO = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local HOLD_SECONDS = 2.4
-- Longer quotes stay a little longer
local LONG_QUOTE = 30
local SECONDS_PER_EXTRA_LETTER = 0.045
local MIN_TRIGGER_INTERVAL = 0.65
local MAX_FLASH = 0.3
local DEFAULT_FLASH = 0.14
local STRONG_FLASH = 0.24

local GOLD, CYAN, PURPLE, LIME =
	Theme.Tones.Gold.Top, Theme.Tones.Cyan.Top, Theme.Tones.Purple.Top, Theme.Tones.Lime.Top
local KIND_COLORS: { [string]: Color3 } = {
	GoldenKapustochka = GOLD,
	BossDefeat = GOLD,
	WorldUnlock = GOLD,
	Turbo = CYAN,
	Speed = CYAN,
	Rebirth = CYAN,
	PetFusion = PURPLE,
}
local STRONG_KINDS: { [string]: boolean } = {
	BossDefeat = true,
	GoldenKapustochka = true,
	Rebirth = true,
}

local banner: Banner? = nil
local connection: RBXScriptConnection? = nil
local started = false
-- Counts the comments, so an old timer cannot hide a newer one
local shownId = 0
local lastShownAt = 0
local captionIndex = 0

local PatrikMemeBannerView = {}

local function build(): Banner
	local gui = Instance.new("ScreenGui")
	gui.Name = "PatrikMemeBannerGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 26

	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	-- Oversized so it also covers the safe-area margins
	flash.AnchorPoint = Vector2.new(0.5, 0.5)
	flash.Position = UDim2.fromScale(0.5, 0.5)
	flash.Size = UDim2.fromScale(1.6, 1.6)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Parent = gui

	local card = UiKit.Card(gui, UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y), nil, nil, nil, 18)
	card.Name = "MemeBannerCard"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local face = Theme.CreateIcon(
		card,
		"Hare",
		UDim2.fromOffset(98, 98),
		UDim2.new(0, -16, 0.5, -8),
		Vector2.new(0, 0.5),
		7
	)
	face.Rotation = -7
	local headline = UiKit.Text(card, {
		Name = "Headline",
		Text = "",
		Size = UDim2.new(1, -100, 0, 34),
		Position = UDim2.fromOffset(86, 8),
		AlignX = Enum.TextXAlignment.Left,
		Max = 24,
	})
	local quote = UiKit.Text(card, {
		Name = "Quote",
		Text = "",
		Size = UDim2.new(1, -100, 0, 38),
		Position = UDim2.fromOffset(86, 42),
		Body = true,
		Color = Theme.Palette.TextSoft,
		AlignX = Enum.TextXAlignment.Left,
		Max = 16,
	})
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local view: Banner = {
		Card = card,
		Scale = scale,
		Gradient = card:FindFirstChildOfClass("UIGradient") :: UIGradient,
		Headline = headline,
		Quote = quote,
		Flash = flash,
		FullScale = 1,
	}
	HudMode.ObserveScale(gui, function(newScale, screen)
		local isLow = HudMode.IsLow(screen)
		local fits = screen.X * (if isLow then LOW_SCREEN_SHARE else 0.9) / CARD_SIZE.X
		view.FullScale = math.min(newScale, fits)
		scale.Scale = view.FullScale
		card.Position =
			UDim2.new(HudMode.GetLobbyCenter(screen), 0, 0, if isLow then LOW_SCREEN_TOP else TOP)
	end)
	return view
end

-- Returns false when the card stays away
function PatrikMemeBannerView.Show(opts: MemeBannerOptions): boolean
	-- A joke must not cover the track in the middle of a run (the pickup toast tells the reward)
	local now = os.clock()
	if
		HudMode.Get() ~= "Lobby"
		or not SettingsController.Get("MemePopups")
		or now - lastShownAt < MIN_TRIGGER_INTERVAL
	then
		return false
	end
	lastShownAt = now
	shownId += 1
	local id = shownId
	local view = banner or build()
	banner = view

	local accent = opts.AccentColor or LIME
	view.Headline.Text = string.upper(opts.BannerText)
	view.Headline.TextColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.35)
	view.Quote.Text = if opts.Quote and opts.Quote ~= "" then opts.Quote else DEFAULT_QUOTE
	view.Gradient.Color = ColorSequence.new(
		accent:Lerp(Theme.Palette.WindowBottom, 0.6),
		accent:Lerp(Theme.Palette.WindowBottom, 0.88)
	)
	view.Card.Visible = true
	view.Scale.Scale = view.FullScale * 0.4
	TweenService:Create(view.Scale, POP_IN_INFO, { Scale = view.FullScale }):Play()

	if SettingsController.AllowsFlashes() then
		view.Flash.BackgroundColor3 = accent
		view.Flash.BackgroundTransparency = 1
			- math.clamp(opts.FlashStrength or DEFAULT_FLASH, 0, MAX_FLASH)
		TweenService:Create(view.Flash, FLASH_OUT_INFO, { BackgroundTransparency = 1 }):Play()
	end

	local extraLetters = math.max(0, #view.Quote.Text - LONG_QUOTE)
	task.delay(HOLD_SECONDS + extraLetters * SECONDS_PER_EXTRA_LETTER, function()
		if id ~= shownId then
			return
		end
		local leaving = TweenService:Create(view.Scale, POP_OUT_INFO, { Scale = 0 })
		leaving.Completed:Once(function()
			if id == shownId then
				view.Card.Visible = false
			end
		end)
		leaving:Play()
	end)
	return true
end

function PatrikMemeBannerView.HandleRemotePayload(raw: unknown)
	local data: { [string]: unknown } = if typeof(raw) == "table" then raw :: any else {}
	local text: string? = nil
	for _, key in { "BannerText", "Caption", "Text" } do
		local value = data[key]
		if not text and typeof(value) == "string" and value ~= "" then
			text = value
		end
	end
	if not text then
		captionIndex = captionIndex % #DEFAULT_CAPTIONS + 1
		text = DEFAULT_CAPTIONS[captionIndex]
	end
	local kind = if typeof(data.Kind) == "string" then data.Kind else ""
	local accent = KIND_COLORS[kind] or LIME
	local shown = PatrikMemeBannerView.Show({
		BannerText = text :: string,
		Quote = if typeof(data.Quote) == "string" then data.Quote else nil,
		AccentColor = accent,
		FlashStrength = if STRONG_KINDS[kind] then STRONG_FLASH else DEFAULT_FLASH,
	})
	-- News the player must not miss (a reward), for those who turned Patrik's cards off
	if not shown and typeof(data.Fallback) == "string" then
		Toasts.Show(data.Fallback, accent)
	end
end

function PatrikMemeBannerView.Start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		local remote = Registry.WaitForEvent("PatrikMemeEvent", 12)
		if remote and started then
			connection = remote.OnClientEvent:Connect(PatrikMemeBannerView.HandleRemotePayload)
		end
	end)
end

function PatrikMemeBannerView.Destroy()
	started = false
	shownId += 1
	if connection then
		connection:Disconnect()
		connection = nil
	end
	if banner then
		local gui = banner.Card.Parent
		if gui then
			gui:Destroy()
		end
		banner = nil
	end
end

return table.freeze(PatrikMemeBannerView)
