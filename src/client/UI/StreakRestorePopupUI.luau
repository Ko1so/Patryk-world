--!strict
-- [M15 DEV 3] M17-04: the 12-second offer to buy a lost Hot Streak back (Order = 76). A card at the
-- bottom of the screen with a burning timer. The client never sends prices or streak lengths.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)

local CARD_SIZE = Vector2.new(440, 176)
local BUTTON_HEIGHT = 56
local DEFAULT_SECONDS = 12
local MAX_STACKS = 5 -- the streak bonus stops growing here
local HOME = UDim2.new(0.5, 0, 1, -20)
local HIDDEN = UDim2.new(0.5, 0, 1, 260)
local SHOW_INFO = TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local HIDE_INFO = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

type Popup = {
	Card: Frame,
	Title: TextLabel,
	Detail: TextLabel,
	Bar: UiKit.Bar,
	Restore: UiKit.Button,
}

local janitor = Janitor.new()
local popup: Popup? = nil
-- Counts the offers, so an old timer cannot close a newer one
local offerId = 0
local isOffering = false

local StreakRestorePopupUI = {
	Order = 76,
}

local function hide()
	if not isOffering then
		return
	end
	isOffering = false
	local view = popup
	if view then
		local tween = TweenService:Create(view.Card, HIDE_INFO, { Position = HIDDEN })
		tween.Completed:Once(function()
			if not isOffering then
				view.Card.Visible = false
			end
		end)
		tween:Play()
	end
end

local function build(): Popup
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuStreakRestoreGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 45
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	janitor:Add(gui)

	local card = UiKit.Card(gui, UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y), HIDDEN, nil, nil, 18)
	card.Name = "StreakRestoreCard"
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Visible = false
	local tone = Theme.Tones.Orange
	local gradient = card:FindFirstChildOfClass("UIGradient") :: UIGradient
	gradient.Color = ColorSequence.new(
		tone.Bottom:Lerp(Theme.Palette.WindowBottom, 0.35),
		tone.Lip:Lerp(Theme.Palette.WindowBottom, 0.7)
	)
	local scale = Instance.new("UIScale")
	scale.Parent = card

	local flame = Theme.CreateIcon(
		card,
		"Flame",
		UDim2.fromOffset(104, 104),
		UDim2.fromOffset(-22, -26),
		Vector2.zero,
		8
	)
	flame.Rotation = -8
	local title = UiKit.Text(card, {
		Name = "Title",
		Text = "",
		Size = UDim2.new(1, -96, 0, 34),
		Position = UDim2.fromOffset(82, 8),
		Color = Theme.Palette.TextGold,
		AlignX = Enum.TextXAlignment.Left,
		Max = 27,
	})
	local detail = UiKit.Text(card, {
		Name = "Detail",
		Text = "",
		Size = UDim2.new(1, -96, 0, 20),
		Position = UDim2.fromOffset(82, 43),
		Body = true,
		AlignX = Enum.TextXAlignment.Left,
		Max = 16,
	})
	local bar = UiKit.Bar(card, UDim2.new(1, -28, 0, 26), UDim2.fromOffset(14, 72), "Orange", 17)
	UiKit.Button(card, {
		Name = "DismissButton",
		Text = "No thanks",
		Tone = "Grey",
		Size = UDim2.new(0.34, -8, 0, BUTTON_HEIGHT),
		Position = UDim2.new(0, 14, 1, -BUTTON_HEIGHT - 12),
		Max = 19,
		OnActivated = function()
			if isOffering then
				hide()
				Remotes.GetEvent(Remotes.EventNames.DismissStreakRestore):FireServer()
			end
		end,
	})
	local restore = UiKit.Button(card, {
		Name = "RestoreButton",
		Text = "",
		Tone = "Lime",
		Size = UDim2.new(0.66, -28, 0, BUTTON_HEIGHT),
		Position = UDim2.new(0.34, 14, 1, -BUTTON_HEIGHT - 12),
		Max = 25,
		OnActivated = function()
			if isOffering then
				hide()
				Remotes.GetEvent(Remotes.EventNames.RequestStreakRestorePrompt):FireServer()
			end
		end,
	})
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	HudMode.ObserveScale(gui, function(newScale, screen)
		scale.Scale = math.min(newScale, (screen.X - 24) / CARD_SIZE.X)
	end)
	return { Card = card, Title = title, Detail = detail, Bar = bar, Restore = restore }
end

local function showOffer(payload: any)
	if
		typeof(payload) ~= "table"
		or typeof(payload.LostStreak) ~= "number"
		or typeof(payload.PriceRobux) ~= "number"
	then
		return
	end
	local lostStreak = math.floor(payload.LostStreak)
	local price = math.floor(payload.PriceRobux)
	if lostStreak < 2 or price <= 0 then
		return
	end
	local seconds = if typeof(payload.Duration) == "number" and payload.Duration > 1
		then payload.Duration
		else DEFAULT_SECONDS

	local view = popup or build()
	popup = view
	offerId += 1
	local id = offerId
	isOffering = true
	local stacks = math.min(lostStreak, MAX_STACKS)
	view.Title.Text = string.format("SAVE YOUR %dx STREAK?", lostStreak)
	view.Detail.Text =
		string.format("Keep +%d%% weight and mutation luck, +%d%% XP", stacks * 15, stacks * 20)
	view.Restore.SetText("RESTORE  " .. UiKit.Robux(price))
	view.Card.Visible = true
	view.Card.Position = HIDDEN
	TweenService:Create(view.Card, SHOW_INFO, { Position = HOME }):Play()

	view.Bar.Set(1, "")
	local fill = view.Bar.Fill
	fill.Size = UDim2.fromScale(1, 1)
	local burning = TweenService:Create(
		fill,
		TweenInfo.new(seconds, Enum.EasingStyle.Linear),
		{ Size = UDim2.fromScale(0, 1) }
	)
	burning:Play()
	task.spawn(function()
		local endsAt = os.clock() + seconds
		while isOffering and id == offerId do
			local left = endsAt - os.clock()
			if left <= 0 then
				hide()
				break
			end
			view.Bar.Set(1, string.format("%.1f s", left))
			task.wait(0.1)
		end
		burning:Cancel()
	end)
end

function StreakRestorePopupUI.Start()
	local offer = Remotes.WaitForEvent(Remotes.EventNames.StreakRestoreOfferEvent, 10)
	if offer then
		janitor:Add(offer.OnClientEvent:Connect(showOffer))
	end
end

function StreakRestorePopupUI.Cleanup()
	isOffering = false
	popup = nil
	janitor:Cleanup()
end

return table.freeze(StreakRestorePopupUI)
