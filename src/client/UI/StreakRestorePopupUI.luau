--!strict
-- [M15 DEV 3] StreakRestorePopupUI (Order = 76)
-- Displays the 12-second shrinking fire-bar Robux Streak Restore offer whenever a player
-- loses a 2+ Hot Streak. Mobile-friendly (>=54px touch CTA), zero-trust (only fires
-- RequestStreakRestorePrompt / DismissStreakRestore without passing prices or tiers).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local screenGui: ScreenGui? = nil
local rootFrame: Frame? = nil
local rootScale: UIScale? = nil
local titleLabel: TextLabel? = nil
local subLabel: TextLabel? = nil
local timerFill: Frame? = nil
local timerLabel: TextLabel? = nil
local restoreBtnLabel: TextLabel? = nil

local requestPromptRemote: RemoteEvent? = nil
local dismissRemote: RemoteEvent? = nil

local offerActive = false
local offerStartedAt = 0
local offerDuration = 12
local renderConn: RBXScriptConnection? = nil
local initialized = false

local function updateResponsiveScale()
	local scale = rootScale
	local cam = Workspace.CurrentCamera
	if not scale or not cam then
		return
	end
	scale.Scale = math.clamp(cam.ViewportSize.Y / 820, 0.78, 1.0)
end

local function hidePopup(sendDismiss: boolean)
	if not offerActive then
		return
	end
	offerActive = false
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	local frame = rootFrame
	if frame then
		TweenService:Create(
			frame,
			TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Position = UDim2.new(0.5, 0, 1, 220) }
		):Play()
		task.delay(0.24, function()
			if not offerActive and frame then
				frame.Visible = false
			end
		end)
	end
	if sendDismiss and dismissRemote then
		dismissRemote:FireServer()
	end
end

local function ensureGui()
	if screenGui and screenGui.Parent then
		return
	end
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuStreakRestoreGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 45
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	screenGui = gui
	globalJanitor:Add(gui)

	local frame = Instance.new("Frame")
	frame.Name = "StreakRestoreCard"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, 220)
	frame.Size = UDim2.fromOffset(396, 178)
	frame.Visible = false
	frame.Parent = gui
	Theme.AddCorner(frame, 20)
	Theme.AddGradient(frame, Color3.fromRGB(48, 22, 26), Color3.fromRGB(24, 14, 22), 90)
	Theme.AddBorderStroke(frame, Color3.fromRGB(255, 152, 42), 4)
	rootFrame = frame

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = frame
	rootScale = scale
	updateResponsiveScale()

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, -28, 0, 34)
	title.Position = UDim2.fromOffset(14, 10)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.Text = "SAVE YOUR 5x STREAK?!"
	title.TextColor3 = Color3.fromRGB(255, 218, 68)
	title.TextScaled = true
	title.Parent = frame
	Theme.AddTextOutline(title, 3.0, Theme.Palette.OutlineBlack)
	titleLabel = title

	local sub = Instance.new("TextLabel")
	sub.Name = "Subtitle"
	sub.Size = UDim2.new(1, -28, 0, 22)
	sub.Position = UDim2.fromOffset(14, 44)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.GothamBold
	sub.Text = "Keep your Weight/Mutation Luck & XP bonus!"
	sub.TextColor3 = Color3.fromRGB(255, 232, 212)
	sub.TextScaled = true
	sub.Parent = frame
	subLabel = sub

	-- Shrinking 12s fire countdown bar
	local barBg = Instance.new("Frame")
	barBg.Name = "TimerBarBg"
	barBg.Size = UDim2.new(1, -36, 0, 18)
	barBg.Position = UDim2.fromOffset(18, 72)
	barBg.BackgroundColor3 = Color3.fromRGB(24, 16, 20)
	barBg.BorderSizePixel = 0
	barBg.ClipsDescendants = true
	barBg.Parent = frame
	Theme.AddCorner(barBg, 9)
	Theme.AddBorderStroke(barBg, Theme.Palette.OutlineBlack, 2.2)

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	fill.Parent = barBg
	Theme.AddCorner(fill, 9)
	Theme.AddGradient(fill, Color3.fromRGB(255, 212, 54), Color3.fromRGB(255, 74, 42), 0)
	timerFill = fill

	local tLbl = Instance.new("TextLabel")
	tLbl.Name = "CountdownText"
	tLbl.Size = UDim2.fromScale(1, 1)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.FredokaOne
	tLbl.Text = "12.0s"
	tLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	tLbl.TextScaled = true
	tLbl.ZIndex = 2
	tLbl.Parent = barBg
	Theme.AddTextOutline(tLbl, 2.0, Theme.Palette.OutlineBlack)
	timerLabel = tLbl

	-- Mobile-friendly >= 54px green Restore CTA button
	local btn = Instance.new("TextButton")
	btn.Name = "RestoreButton"
	btn.AnchorPoint = Vector2.new(0.5, 0)
	btn.Position = UDim2.new(0.5, 0, 0, 98)
	btn.Size = UDim2.fromOffset(296, 54)
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.Parent = frame
	Theme.AddCorner(btn, 14)
	Theme.AddGradient(btn, Theme.Palette.LimeTop, Theme.Palette.LimeBottom, 90)
	Theme.AddBorderStroke(btn, Theme.Palette.OutlineGreen, 3.5)

	local btnLbl = Instance.new("TextLabel")
	btnLbl.Name = "Label"
	btnLbl.Size = UDim2.new(1, -16, 1, -8)
	btnLbl.Position = UDim2.fromOffset(8, 4)
	btnLbl.BackgroundTransparency = 1
	btnLbl.Font = Enum.Font.FredokaOne
	btnLbl.Text = "RESTORE (99 R$)"
	btnLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	btnLbl.TextScaled = true
	btnLbl.Parent = btn
	Theme.AddTextOutline(btnLbl, 2.8, Theme.Palette.OutlineBlack)
	restoreBtnLabel = btnLbl

	globalJanitor:Add(btn.Activated:Connect(function()
		if not offerActive then
			return
		end
		if requestPromptRemote then
			requestPromptRemote:FireServer()
		end
		hidePopup(false)
	end))

	local dismissBtn = Instance.new("TextButton")
	dismissBtn.Name = "DismissLink"
	dismissBtn.AnchorPoint = Vector2.new(0.5, 1)
	dismissBtn.Position = UDim2.new(0.5, 0, 1, -4)
	dismissBtn.Size = UDim2.fromOffset(140, 20)
	dismissBtn.BackgroundTransparency = 1
	dismissBtn.Font = Enum.Font.GothamBold
	dismissBtn.Text = "No thanks"
	dismissBtn.TextColor3 = Color3.fromRGB(190, 178, 188)
	dismissBtn.TextSize = 13
	dismissBtn.Parent = frame

	globalJanitor:Add(dismissBtn.Activated:Connect(function()
		hidePopup(true)
	end))
end

local function showOffer(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local lostStreak = if typeof(payload.LostStreak) == "number"
		then math.floor(payload.LostStreak)
		else 0
	local priceRobux = if typeof(payload.PriceRobux) == "number"
		then math.floor(payload.PriceRobux)
		else 0
	local duration = if typeof(payload.Duration) == "number" and payload.Duration > 1
		then payload.Duration
		else 12
	if lostStreak < 2 or priceRobux <= 0 then
		return
	end

	ensureGui()
	updateResponsiveScale()

	if titleLabel then
		titleLabel.Text = string.format("SAVE YOUR %dx STREAK?!", lostStreak)
	end
	if subLabel then
		local stacks = math.min(lostStreak, 5)
		subLabel.Text =
			string.format("Keep +%d%% Weight/Mutation Luck & +%d%% XP!", stacks * 15, stacks * 20)
	end
	if restoreBtnLabel then
		restoreBtnLabel.Text = string.format("RESTORE (%d R$)", priceRobux)
	end
	if timerFill then
		timerFill.Size = UDim2.fromScale(1, 1)
	end

	offerActive = true
	offerStartedAt = os.clock()
	offerDuration = duration

	local frame = rootFrame
	if frame then
		frame.Visible = true
		frame.Position = UDim2.new(0.5, 0, 1, 220)
		TweenService:Create(
			frame,
			TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Position = UDim2.new(0.5, 0, 1, -24) }
		):Play()
	end

	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	renderConn = RunService.RenderStepped:Connect(function()
		if not offerActive then
			return
		end
		local elapsed = os.clock() - offerStartedAt
		local remaining = math.max(0, offerDuration - elapsed)
		local frac = math.clamp(remaining / math.max(0.1, offerDuration), 0, 1)
		if timerFill then
			timerFill.Size = UDim2.fromScale(frac, 1)
		end
		if timerLabel then
			timerLabel.Text = string.format("%.1fs", remaining)
		end
		if remaining <= 0 then
			hidePopup(false)
		end
	end)
end

local StreakRestorePopupUI = {
	Order = 76,
}

function StreakRestorePopupUI.Init()
	if initialized then
		return
	end
	initialized = true
end

function StreakRestorePopupUI.Start()
	local cam = Workspace.CurrentCamera
	if cam then
		globalJanitor:Add(
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
		)
	end

	-- Listen asynchronously so this UI works cleanly before and after M15-03 merges!
	task.spawn(function()
		requestPromptRemote = Remotes.WaitForEvent("RequestStreakRestorePrompt", 20)
		dismissRemote = Remotes.WaitForEvent("DismissStreakRestore", 20)
		local offerRemote = Remotes.WaitForEvent("StreakRestoreOfferEvent", 20)
		if offerRemote then
			globalJanitor:Add(offerRemote.OnClientEvent:Connect(showOffer))
		end
	end)
end

return table.freeze(StreakRestorePopupUI)
