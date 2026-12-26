--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

export type BossHudViewInstance = {
	Update: (self: BossHudViewInstance, payload: Types.BossStatePayload, displayName: string) -> (),
	SetVisible: (self: BossHudViewInstance, visible: boolean) -> (),
	Destroy: (self: BossHudViewInstance) -> (),
}

type BossHudInternal = BossHudViewInstance & {
	_root: Frame,
	_nameLabel: TextLabel,
	_phaseBadge: TextLabel,
	_phaseStroke: UIStroke,
	_waveBadge: TextLabel,
	_hpFill: Frame,
	_hpGhost: Frame,
	_hpText: TextLabel,
	_heartLabels: { TextLabel },
	_heartScales: { UIScale },
	_lastPhase: number,
	_lastHearts: number,
	_hpTween: Tween?,
	_ghostTween: Tween?,
	_destroyed: boolean,
}

local HP_TWEEN_INFO = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local GHOST_TWEEN_INFO = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local PULSE_UP_INFO = TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local PULSE_DOWN_INFO = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local HEART_ACTIVE_COLOR = Color3.fromRGB(255, 76, 108)
local HEART_LOST_COLOR = Color3.fromRGB(70, 76, 98)

local BossHudView = {}
BossHudView.__index = BossHudView

local function formatNumber(amount: number): string
	local rounded = math.max(0, math.floor(amount))
	local formatted = tostring(rounded)
	while true do
		local nextStr, count = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1 %2")
		formatted = nextStr
		if count == 0 then
			break
		end
	end
	return formatted
end

local function createCorner(parent: Instance, radius: UDim): UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = parent
	return corner
end

local function createStroke(parent: Instance, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

function BossHudView.new(parent: Instance): BossHudViewInstance
	local root = Instance.new("Frame")
	root.Name = "BossHudPanel"
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Position = UDim2.new(0.5, 0, 0, 14)
	root.Size = UDim2.fromOffset(448, 92)
	root.BackgroundColor3 = UIConfig.Colors.PanelBg
	root.BackgroundTransparency = 0.08
	root.BorderSizePixel = 0
	root.Visible = false
	root.ZIndex = 20
	root.Parent = parent
	createCorner(root, UIConfig.CornerRadius.Large)
	createStroke(root, UIConfig.Colors.AccentRed, UIConfig.StrokeThickness.Medium)

	-- Header row: Boss name + Phase badge + optional Rush wave badge
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Position = UDim2.fromOffset(14, 8)
	header.Size = UDim2.new(1, -28, 0, 24)
	header.BackgroundTransparency = 1
	header.ZIndex = 21
	header.Parent = root

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "BossName"
	nameLabel.Size = UDim2.fromScale(0.62, 1)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = UIConfig.Fonts.Title
	nameLabel.Text = "BOSSI"
	nameLabel.TextColor3 = UIConfig.Colors.TextPrimary
	nameLabel.TextSize = 20
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.ZIndex = 22
	nameLabel.Parent = header

	local phaseBadge = Instance.new("TextLabel")
	phaseBadge.Name = "PhaseBadge"
	phaseBadge.AnchorPoint = Vector2.new(1, 0.5)
	phaseBadge.Position = UDim2.fromScale(1, 0.5)
	phaseBadge.Size = UDim2.fromOffset(82, 22)
	phaseBadge.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	phaseBadge.Font = UIConfig.Fonts.Heading
	phaseBadge.Text = "VAIHE 1"
	phaseBadge.TextColor3 = UIConfig.Colors.AccentOrange
	phaseBadge.TextSize = 12
	phaseBadge.ZIndex = 22
	phaseBadge.Parent = header
	createCorner(phaseBadge, UIConfig.CornerRadius.Small)
	local phaseStroke =
		createStroke(phaseBadge, UIConfig.Colors.AccentOrange, UIConfig.StrokeThickness.Thin)

	local waveBadge = Instance.new("TextLabel")
	waveBadge.Name = "WaveBadge"
	waveBadge.AnchorPoint = Vector2.new(1, 0.5)
	waveBadge.Position = UDim2.new(1, -90, 0.5, 0)
	waveBadge.Size = UDim2.fromOffset(108, 22)
	waveBadge.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	waveBadge.Font = UIConfig.Fonts.Heading
	waveBadge.Text = ""
	waveBadge.TextColor3 = UIConfig.Colors.AccentGold
	waveBadge.TextSize = 12
	waveBadge.Visible = false
	waveBadge.ZIndex = 22
	waveBadge.Parent = header
	createCorner(waveBadge, UIConfig.CornerRadius.Small)
	createStroke(waveBadge, UIConfig.Colors.AccentGold, UIConfig.StrokeThickness.Thin)

	-- HP Bar track
	local hpTrack = Instance.new("Frame")
	hpTrack.Name = "HpTrack"
	hpTrack.Position = UDim2.fromOffset(14, 38)
	hpTrack.Size = UDim2.new(1, -28, 0, 22)
	hpTrack.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	hpTrack.BorderSizePixel = 0
	hpTrack.ClipsDescendants = true
	hpTrack.ZIndex = 21
	hpTrack.Parent = root
	createCorner(hpTrack, UIConfig.CornerRadius.Small)
	createStroke(hpTrack, UIConfig.Colors.PanelStroke, UIConfig.StrokeThickness.Thin)

	local hpGhost = Instance.new("Frame")
	hpGhost.Name = "HpGhostFill"
	hpGhost.Size = UDim2.fromScale(1, 1)
	hpGhost.BackgroundColor3 = UIConfig.Colors.AccentGold
	hpGhost.BackgroundTransparency = 0.25
	hpGhost.BorderSizePixel = 0
	hpGhost.ZIndex = 22
	hpGhost.Parent = hpTrack
	createCorner(hpGhost, UIConfig.CornerRadius.Small)

	local hpFill = Instance.new("Frame")
	hpFill.Name = "HpFill"
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.BackgroundColor3 = UIConfig.Colors.AccentRed
	hpFill.BorderSizePixel = 0
	hpFill.ZIndex = 23
	hpFill.Parent = hpTrack
	createCorner(hpFill, UIConfig.CornerRadius.Small)

	local hpText = Instance.new("TextLabel")
	hpText.Name = "HpText"
	hpText.Size = UDim2.fromScale(1, 1)
	hpText.BackgroundTransparency = 1
	hpText.Font = UIConfig.Fonts.Mono
	hpText.Text = "1 200 / 1 200 HP"
	hpText.TextColor3 = UIConfig.Colors.TextPrimary
	hpText.TextSize = 13
	hpText.ZIndex = 24
	hpText.Parent = hpTrack

	-- Bottom row: Player Hearts (3/3)
	local heartsRow = Instance.new("Frame")
	heartsRow.Name = "HeartsRow"
	heartsRow.Position = UDim2.fromOffset(14, 64)
	heartsRow.Size = UDim2.new(1, -28, 0, 22)
	heartsRow.BackgroundTransparency = 1
	heartsRow.ZIndex = 21
	heartsRow.Parent = root

	local heartsLabel = Instance.new("TextLabel")
	heartsLabel.Name = "HeartsCaption"
	heartsLabel.Size = UDim2.fromOffset(92, 22)
	heartsLabel.BackgroundTransparency = 1
	heartsLabel.Font = UIConfig.Fonts.Heading
	heartsLabel.Text = "SYDÄMET:"
	heartsLabel.TextColor3 = UIConfig.Colors.TextSecondary
	heartsLabel.TextSize = 12
	heartsLabel.TextXAlignment = Enum.TextXAlignment.Left
	heartsLabel.ZIndex = 22
	heartsLabel.Parent = heartsRow

	local heartContainer = Instance.new("Frame")
	heartContainer.Name = "HeartIcons"
	heartContainer.Position = UDim2.fromOffset(88, 0)
	heartContainer.Size = UDim2.fromOffset(120, 22)
	heartContainer.BackgroundTransparency = 1
	heartContainer.ZIndex = 22
	heartContainer.Parent = heartsRow

	local heartLayout = Instance.new("UIListLayout")
	heartLayout.FillDirection = Enum.FillDirection.Horizontal
	heartLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	heartLayout.Padding = UDim.new(0, 6)
	heartLayout.Parent = heartContainer

	local heartLabels: { TextLabel } = {}
	local heartScales: { UIScale } = {}
	for index = 1, Config.DefaultBossHearts do
		local heart = Instance.new("TextLabel")
		heart.Name = "Heart_" .. tostring(index)
		heart.Size = UDim2.fromOffset(22, 22)
		heart.BackgroundTransparency = 1
		heart.Font = UIConfig.Fonts.Title
		heart.Text = "♥"
		heart.TextColor3 = HEART_ACTIVE_COLOR
		heart.TextSize = 20
		heart.ZIndex = 23
		heart.Parent = heartContainer

		local scale = Instance.new("UIScale")
		scale.Scale = 1
		scale.Parent = heart

		heartLabels[index] = heart
		heartScales[index] = scale
	end

	local self: BossHudInternal = setmetatable({
		_root = root,
		_nameLabel = nameLabel,
		_phaseBadge = phaseBadge,
		_phaseStroke = phaseStroke,
		_waveBadge = waveBadge,
		_hpFill = hpFill,
		_hpGhost = hpGhost,
		_hpText = hpText,
		_heartLabels = heartLabels,
		_heartScales = heartScales,
		_lastPhase = 1,
		_lastHearts = Config.DefaultBossHearts,
		_hpTween = nil,
		_ghostTween = nil,
		_destroyed = false,
	}, BossHudView) :: any

	return self
end

function BossHudView.SetVisible(self: BossHudViewInstance, visible: boolean)
	local internal = self :: BossHudInternal
	if internal._destroyed then
		return
	end
	internal._root.Visible = visible
end

local function upperFinnish(text: string): string
	local out = string.upper(text)
	out = string.gsub(out, "ä", "Ä")
	out = string.gsub(out, "ö", "Ö")
	out = string.gsub(out, "å", "Å")
	return out
end

function BossHudView.Update(
	self: BossHudViewInstance,
	payload: Types.BossStatePayload,
	displayName: string
)
	local internal = self :: BossHudInternal
	if internal._destroyed then
		return
	end

	internal._root.Visible = payload.Active
	if not payload.Active then
		internal._lastPhase = 1
		internal._lastHearts = Config.DefaultBossHearts
		return
	end

	internal._nameLabel.Text = upperFinnish(displayName)

	local maxHp = math.max(1, payload.MaxHp)
	local hp = math.clamp(payload.Hp, 0, maxHp)
	local ratio = hp / maxHp

	internal._hpText.Text = string.format("%s / %s HP", formatNumber(hp), formatNumber(maxHp))

	if internal._hpTween then
		internal._hpTween:Cancel()
	end
	if internal._ghostTween then
		internal._ghostTween:Cancel()
	end

	local hpTween =
		TweenService:Create(internal._hpFill, HP_TWEEN_INFO, { Size = UDim2.fromScale(ratio, 1) })
	local ghostTween = TweenService:Create(
		internal._hpGhost,
		GHOST_TWEEN_INFO,
		{ Size = UDim2.fromScale(ratio, 1) }
	)
	internal._hpTween = hpTween
	internal._ghostTween = ghostTween
	hpTween:Play()
	ghostTween:Play()

	-- Phase indicator
	local phase = math.max(1, math.floor(payload.Phase))
	internal._phaseBadge.Text = string.format("VAIHE %d", phase)
	if phase >= 2 then
		internal._phaseBadge.TextColor3 = UIConfig.Colors.AccentRed
		internal._phaseStroke.Color = UIConfig.Colors.AccentRed
		internal._hpFill.BackgroundColor3 = Color3.fromRGB(255, 56, 78)
	else
		internal._phaseBadge.TextColor3 = UIConfig.Colors.AccentOrange
		internal._phaseStroke.Color = UIConfig.Colors.AccentOrange
		internal._hpFill.BackgroundColor3 = UIConfig.Colors.AccentRed
	end
	internal._lastPhase = phase

	-- Optional Boss Rush wave / loot multiplier badge
	if payload.Wave ~= nil then
		local mult = payload.LootMultiplier or 1.0
		internal._waveBadge.Text = string.format("AALTO %d • %.2fx", payload.Wave, mult)
		internal._waveBadge.Visible = true
	else
		internal._waveBadge.Visible = false
	end

	-- Player Hearts
	local hearts = math.clamp(math.floor(payload.PlayerHearts), 0, #internal._heartLabels)
	for index, label in internal._heartLabels do
		local alive = index <= hearts
		label.TextColor3 = if alive then HEART_ACTIVE_COLOR else HEART_LOST_COLOR
		if not alive and index <= internal._lastHearts then
			local scale = internal._heartScales[index]
			if scale then
				local up = TweenService:Create(scale, PULSE_UP_INFO, { Scale = 1.35 })
				local down = TweenService:Create(scale, PULSE_DOWN_INFO, { Scale = 0.85 })
				up.Completed:Once(function()
					down:Play()
				end)
				up:Play()
			end
		else
			local scale = internal._heartScales[index]
			if scale then
				scale.Scale = if alive then 1.0 else 0.85
			end
		end
	end
	internal._lastHearts = hearts
end

function BossHudView.Destroy(self: BossHudViewInstance)
	local internal = self :: BossHudInternal
	if internal._destroyed then
		return
	end
	internal._destroyed = true

	if internal._hpTween then
		internal._hpTween:Cancel()
		internal._hpTween = nil
	end
	if internal._ghostTween then
		internal._ghostTween:Cancel()
		internal._ghostTween = nil
	end
	if internal._root.Parent ~= nil then
		internal._root:Destroy()
	end
end

return table.freeze(BossHudView)
