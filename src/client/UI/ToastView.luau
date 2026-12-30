--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)

export type ToastViewInstance = {
	Push: (self: ToastViewInstance, payload: Types.ToastPayload) -> (),
	Clear: (self: ToastViewInstance) -> (),
	Destroy: (self: ToastViewInstance) -> (),
}

type ActiveToast = {
	Frame: Frame,
	Scale: UIScale,
	Stroke: UIStroke,
	AccentBar: Frame,
	Badge: TextLabel,
	Message: TextLabel,
	DismissThread: thread?,
	ActiveTweens: { Tween },
	Dismissing: boolean,
}

type ToastViewInternal = ToastViewInstance & {
	_container: Frame,
	_activeToasts: { ActiveToast },
	_layoutOrderCounter: number,
	_destroyed: boolean,
	_stopObserving: () -> (),
}

local LOBBY_POSITION = UDim2.new(0.5, 0, 0, 74)
local RUN_POSITION = UDim2.fromOffset(14, 74)
local RUN_SCALE = 0.7

local TWEEN_IN_INFO = TweenInfo.new(
	UIConfig.Layout.ToastTweenSeconds,
	Enum.EasingStyle.Back,
	Enum.EasingDirection.Out
)
local TWEEN_OUT_INFO =
	TweenInfo.new(UIConfig.Layout.ToastTweenSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local ToastView = {}
ToastView.__index = ToastView

local function cancelTweens(entry: ActiveToast)
	for _, tween in entry.ActiveTweens do
		tween:Cancel()
	end
	table.clear(entry.ActiveTweens)
end

local function removeFromList(list: { ActiveToast }, target: ActiveToast)
	local idx = table.find(list, target)
	if idx then
		table.remove(list, idx)
	end
end

local function dismissToast(self: ToastViewInternal, entry: ActiveToast, immediate: boolean)
	if entry.Dismissing then
		return
	end
	entry.Dismissing = true

	if entry.DismissThread then
		local threadToCancel = entry.DismissThread
		entry.DismissThread = nil
		if coroutine.running() ~= threadToCancel then
			task.cancel(threadToCancel)
		end
	end

	cancelTweens(entry)
	removeFromList(self._activeToasts, entry)

	if immediate or self._destroyed or entry.Frame.Parent == nil then
		entry.Frame:Destroy()
		return
	end

	local scaleTween = TweenService:Create(entry.Scale, TWEEN_OUT_INFO, { Scale = 0.85 })
	local frameTween =
		TweenService:Create(entry.Frame, TWEEN_OUT_INFO, { BackgroundTransparency = 1 })
	local strokeTween = TweenService:Create(entry.Stroke, TWEEN_OUT_INFO, { Transparency = 1 })
	local barTween =
		TweenService:Create(entry.AccentBar, TWEEN_OUT_INFO, { BackgroundTransparency = 1 })
	local badgeTween = TweenService:Create(
		entry.Badge,
		TWEEN_OUT_INFO,
		{ BackgroundTransparency = 1, TextTransparency = 1 }
	)
	local msgTween = TweenService:Create(entry.Message, TWEEN_OUT_INFO, { TextTransparency = 1 })

	table.insert(entry.ActiveTweens, scaleTween)
	table.insert(entry.ActiveTweens, frameTween)
	table.insert(entry.ActiveTweens, strokeTween)
	table.insert(entry.ActiveTweens, barTween)
	table.insert(entry.ActiveTweens, badgeTween)
	table.insert(entry.ActiveTweens, msgTween)

	frameTween.Completed:Once(function()
		if entry.Frame.Parent ~= nil then
			entry.Frame:Destroy()
		end
	end)

	scaleTween:Play()
	frameTween:Play()
	strokeTween:Play()
	barTween:Play()
	badgeTween:Play()
	msgTween:Play()
end

function ToastView.new(parent: Instance): ToastViewInstance
	local container = Instance.new("Frame")
	container.Name = "ToastStack"
	container.AnchorPoint = Vector2.new(0.5, 0)
	container.Position = LOBBY_POSITION
	container.Size = UDim2.fromOffset(380, 190)
	container.BackgroundTransparency = 1
	container.BorderSizePixel = 0
	container.ZIndex = 30
	container.Parent = parent

	local listLayout = Instance.new("UIListLayout")
	listLayout.FillDirection = Enum.FillDirection.Vertical
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0, 8)
	listLayout.Parent = container

	local scale = Instance.new("UIScale")
	scale.Parent = container

	-- The run's progress bar and mirror own the top centre, so toasts shrink into the empty corner
	local stopObserving = HudMode.Observe(function(mode)
		local inRun = mode == "Run"
		container.AnchorPoint = Vector2.new(if inRun then 0 else 0.5, 0)
		container.Position = if inRun then RUN_POSITION else LOBBY_POSITION
		scale.Scale = if inRun then RUN_SCALE else 1
	end)
	local self: ToastViewInternal = setmetatable({
		_container = container,
		_activeToasts = {},
		_layoutOrderCounter = 0,
		_destroyed = false,
		_stopObserving = stopObserving,
	}, ToastView) :: any

	return self
end

function ToastView.Push(self: ToastViewInstance, payload: Types.ToastPayload)
	local internal = self :: ToastViewInternal
	if internal._destroyed then
		return
	end

	local maxToasts = UIConfig.Layout.MaxToasts
	while #internal._activeToasts >= maxToasts do
		local oldest = internal._activeToasts[1]
		if oldest then
			dismissToast(internal, oldest, false)
		else
			break
		end
	end

	internal._layoutOrderCounter += 1

	local accentColor = UIConfig.ToastColors[payload.Kind] or UIConfig.Colors.ToastInfo
	local badgeText = UIConfig.ToastBadges[payload.Kind] or "i"

	local toastFrame = Instance.new("Frame")
	toastFrame.Name = "ToastCard_" .. tostring(internal._layoutOrderCounter)
	toastFrame.Size = UDim2.new(1, 0, 0, 48)
	toastFrame.AutomaticSize = Enum.AutomaticSize.Y
	toastFrame.BackgroundColor3 = UIConfig.Colors.PanelBg
	toastFrame.BackgroundTransparency = 1
	toastFrame.BorderSizePixel = 0
	toastFrame.LayoutOrder = internal._layoutOrderCounter
	toastFrame.ClipsDescendants = true
	toastFrame.ZIndex = 31

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UIConfig.CornerRadius.Medium
	corner.Parent = toastFrame

	local stroke = Instance.new("UIStroke")
	stroke.Color = accentColor
	stroke.Thickness = UIConfig.StrokeThickness.Medium
	stroke.Transparency = 1
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = toastFrame

	local scale = Instance.new("UIScale")
	scale.Scale = 0.85
	scale.Parent = toastFrame

	local accentBar = Instance.new("Frame")
	accentBar.Name = "AccentBar"
	accentBar.Size = UDim2.new(0, 6, 1, 0)
	accentBar.Position = UDim2.new(0, 0, 0, 0)
	accentBar.BackgroundColor3 = accentColor
	accentBar.BackgroundTransparency = 1
	accentBar.BorderSizePixel = 0
	accentBar.ZIndex = 32
	accentBar.Parent = toastFrame

	local badge = Instance.new("TextLabel")
	badge.Name = "KindBadge"
	badge.AnchorPoint = Vector2.new(0, 0.5)
	badge.Position = UDim2.new(0, 16, 0.5, 0)
	badge.Size = UDim2.fromOffset(26, 26)
	badge.BackgroundColor3 = accentColor
	badge.BackgroundTransparency = 1
	badge.Font = UIConfig.Fonts.Heading
	badge.Text = badgeText
	badge.TextColor3 = UIConfig.Colors.TextDark
	badge.TextSize = 15
	badge.TextTransparency = 1
	badge.ZIndex = 32
	badge.Parent = toastFrame

	local badgeCorner = Instance.new("UICorner")
	badgeCorner.CornerRadius = UIConfig.CornerRadius.Pill
	badgeCorner.Parent = badge

	local message = Instance.new("TextLabel")
	message.Name = "Message"
	message.Position = UDim2.fromOffset(52, 0)
	message.Size = UDim2.new(1, -64, 0, 48)
	message.AutomaticSize = Enum.AutomaticSize.Y
	message.BackgroundTransparency = 1
	message.Font = UIConfig.Fonts.Heading
	message.Text = payload.Text
	message.TextColor3 = UIConfig.Colors.TextPrimary
	message.TextSize = 15
	message.TextTransparency = 1
	message.TextWrapped = true
	message.TextXAlignment = Enum.TextXAlignment.Left
	message.TextYAlignment = Enum.TextYAlignment.Center
	message.ZIndex = 32
	message.Parent = toastFrame

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 10)
	padding.PaddingBottom = UDim.new(0, 10)
	padding.Parent = message

	toastFrame.Parent = internal._container

	local entry: ActiveToast = {
		Frame = toastFrame,
		Scale = scale,
		Stroke = stroke,
		AccentBar = accentBar,
		Badge = badge,
		Message = message,
		DismissThread = nil,
		ActiveTweens = {},
		Dismissing = false,
	}

	table.insert(internal._activeToasts, entry)

	-- Animate in
	local scaleTween = TweenService:Create(scale, TWEEN_IN_INFO, { Scale = 1 })
	local frameTween =
		TweenService:Create(toastFrame, TWEEN_IN_INFO, { BackgroundTransparency = 0.08 })
	local strokeTween = TweenService:Create(stroke, TWEEN_IN_INFO, { Transparency = 0.1 })
	local barTween = TweenService:Create(accentBar, TWEEN_IN_INFO, { BackgroundTransparency = 0 })
	local badgeTween = TweenService:Create(
		badge,
		TWEEN_IN_INFO,
		{ BackgroundTransparency = 0, TextTransparency = 0 }
	)
	local msgTween = TweenService:Create(message, TWEEN_IN_INFO, { TextTransparency = 0 })

	table.insert(entry.ActiveTweens, scaleTween)
	table.insert(entry.ActiveTweens, frameTween)
	table.insert(entry.ActiveTweens, strokeTween)
	table.insert(entry.ActiveTweens, barTween)
	table.insert(entry.ActiveTweens, badgeTween)
	table.insert(entry.ActiveTweens, msgTween)

	scaleTween:Play()
	frameTween:Play()
	strokeTween:Play()
	barTween:Play()
	badgeTween:Play()
	msgTween:Play()

	entry.DismissThread = task.delay(UIConfig.Layout.ToastDurationSeconds, function()
		entry.DismissThread = nil
		dismissToast(internal, entry, false)
	end)
end

function ToastView.Clear(self: ToastViewInstance)
	local internal = self :: ToastViewInternal
	local snapshot = table.clone(internal._activeToasts)
	for _, entry in snapshot do
		dismissToast(internal, entry, true)
	end
end

function ToastView.Destroy(self: ToastViewInstance)
	local internal = self :: ToastViewInternal
	if internal._destroyed then
		return
	end
	internal._destroyed = true
	internal._stopObserving()
	ToastView.Clear(self)
	if internal._container.Parent ~= nil then
		internal._container:Destroy()
	end
end

return table.freeze(ToastView)
