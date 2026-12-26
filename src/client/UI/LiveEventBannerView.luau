--!strict

-- Top-center countdown banner for server-wide Live Events (Kapustochka Rain / 2x Phonk Fever)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)

export type LiveEventPayload = {
	Active: boolean,
	EventId: string,
	Title: string,
	Subtitle: string,
	RemainingSeconds: number,
	DurationSeconds: number,
	NextEventInSeconds: number,
	CoinMultiplier: number,
}

export type LiveEventBannerInstance = {
	Update: (self: LiveEventBannerInstance, payload: LiveEventPayload) -> (),
	TickCountdown: (self: LiveEventBannerInstance) -> (),
	SetSuppressed: (self: LiveEventBannerInstance, suppressed: boolean) -> (),
	Destroy: (self: LiveEventBannerInstance) -> (),
}

type BannerInternal = LiveEventBannerInstance & {
	_root: Frame,
	_stroke: UIStroke,
	_badgeLabel: TextLabel,
	_titleLabel: TextLabel,
	_timerLabel: TextLabel,
	_subLabel: TextLabel,
	_active: boolean,
	_suppressed: boolean,
	_endsAt: number,
	_destroyed: boolean,
}

local LiveEventBannerView = {}
LiveEventBannerView.__index = LiveEventBannerView

local RAIN_COLOR = Color3.fromRGB(95, 255, 130)
local PHONK_COLOR = Color3.fromRGB(255, 72, 220)

local function formatClock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local m = math.floor(s / 60)
	local rem = s % 60
	return string.format("%02d:%02d", m, rem)
end

function LiveEventBannerView.new(parent: Instance): LiveEventBannerInstance
	local root = Instance.new("Frame")
	root.Name = "LiveEventBanner"
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Position = UDim2.new(0.5, 0, 0, 10)
	root.Size = UDim2.fromOffset(390, 52)
	root.BackgroundColor3 = UIConfig.Colors.PanelBg
	root.BackgroundTransparency = 0.08
	root.BorderSizePixel = 0
	root.Visible = false
	root.ZIndex = 18
	root.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UIConfig.CornerRadius.Medium
	corner.Parent = root

	local stroke = Instance.new("UIStroke")
	stroke.Color = RAIN_COLOR
	stroke.Thickness = 2.4
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = root

	local badge = Instance.new("TextLabel")
	badge.Name = "LiveTag"
	badge.Position = UDim2.fromOffset(10, 7)
	badge.Size = UDim2.fromOffset(58, 18)
	badge.BackgroundColor3 = RAIN_COLOR
	badge.Font = UIConfig.Fonts.Heading
	badge.Text = "LIVE"
	badge.TextColor3 = Color3.fromRGB(12, 16, 22)
	badge.TextSize = 11
	badge.ZIndex = 19
	badge.Parent = root

	local badgeCorner = Instance.new("UICorner")
	badgeCorner.CornerRadius = UIConfig.CornerRadius.Small
	badgeCorner.Parent = badge

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "EventTitle"
	titleLabel.Position = UDim2.fromOffset(76, 5)
	titleLabel.Size = UDim2.new(1, -150, 0, 22)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = UIConfig.Fonts.Title
	titleLabel.Text = "KAPUSTOCHKA RAIN"
	titleLabel.TextColor3 = RAIN_COLOR
	titleLabel.TextSize = 16
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.ZIndex = 19
	titleLabel.Parent = root

	local timerLabel = Instance.new("TextLabel")
	timerLabel.Name = "Timer"
	timerLabel.AnchorPoint = Vector2.new(1, 0)
	timerLabel.Position = UDim2.new(1, -12, 0, 6)
	timerLabel.Size = UDim2.fromOffset(64, 20)
	timerLabel.BackgroundTransparency = 1
	timerLabel.Font = UIConfig.Fonts.Mono
	timerLabel.Text = "01:30"
	timerLabel.TextColor3 = UIConfig.Colors.AccentGold
	timerLabel.TextSize = 15
	timerLabel.TextXAlignment = Enum.TextXAlignment.Right
	timerLabel.ZIndex = 19
	timerLabel.Parent = root

	local subLabel = Instance.new("TextLabel")
	subLabel.Name = "Subtitle"
	subLabel.Position = UDim2.fromOffset(10, 29)
	subLabel.Size = UDim2.new(1, -20, 0, 18)
	subLabel.BackgroundTransparency = 1
	subLabel.Font = UIConfig.Fonts.Body
	subLabel.Text = "Golden Kapustochka drops across Lobby & Worlds!"
	subLabel.TextColor3 = UIConfig.Colors.TextSecondary
	subLabel.TextSize = 12
	subLabel.TextXAlignment = Enum.TextXAlignment.Left
	subLabel.TextTruncate = Enum.TextTruncate.AtEnd
	subLabel.ZIndex = 19
	subLabel.Parent = root

	local self: BannerInternal = setmetatable({
		_root = root,
		_stroke = stroke,
		_badgeLabel = badge,
		_titleLabel = titleLabel,
		_timerLabel = timerLabel,
		_subLabel = subLabel,
		_active = false,
		_suppressed = false,
		_endsAt = 0,
		_destroyed = false,
	}, LiveEventBannerView) :: any

	return self
end

local function refreshVisibility(internal: BannerInternal)
	internal._root.Visible = internal._active and not internal._suppressed
end

function LiveEventBannerView.Update(self: LiveEventBannerInstance, payload: LiveEventPayload)
	local internal = self :: BannerInternal
	if internal._destroyed then
		return
	end

	local wasActive = internal._active
	internal._active = payload.Active == true

	if internal._active then
		local accent = if payload.EventId == "PhonkFever2x" then PHONK_COLOR else RAIN_COLOR
		internal._stroke.Color = accent
		internal._badgeLabel.BackgroundColor3 = accent
		internal._titleLabel.TextColor3 = accent
		internal._titleLabel.Text = if payload.Title ~= "" then payload.Title else "LIVE EVENT"
		internal._subLabel.Text = payload.Subtitle or ""

		local rem = math.max(0, payload.RemainingSeconds or 0)
		internal._endsAt = os.clock() + rem
		internal._timerLabel.Text = formatClock(rem)

		if not wasActive then
			internal._root.Position = UDim2.new(0.5, 0, 0, -60)
			refreshVisibility(internal)
			TweenService:Create(
				internal._root,
				TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Position = UDim2.new(0.5, 0, 0, 10) }
			):Play()
		else
			refreshVisibility(internal)
		end
	else
		internal._endsAt = 0
		refreshVisibility(internal)
	end
end

function LiveEventBannerView.TickCountdown(self: LiveEventBannerInstance)
	local internal = self :: BannerInternal
	if internal._destroyed or not internal._active then
		return
	end
	local rem = math.max(0, internal._endsAt - os.clock())
	internal._timerLabel.Text = formatClock(rem)
	if rem <= 0 then
		internal._active = false
		refreshVisibility(internal)
	end
end

function LiveEventBannerView.SetSuppressed(self: LiveEventBannerInstance, suppressed: boolean)
	local internal = self :: BannerInternal
	if internal._destroyed then
		return
	end
	internal._suppressed = suppressed
	refreshVisibility(internal)
end

function LiveEventBannerView.Destroy(self: LiveEventBannerInstance)
	local internal = self :: BannerInternal
	if internal._destroyed then
		return
	end
	internal._destroyed = true
	if internal._root.Parent then
		internal._root:Destroy()
	end
end

return table.freeze(LiveEventBannerView)
