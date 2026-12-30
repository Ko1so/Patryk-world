--!strict
-- [DEV 3] M17-04: the Forever Pack (Order = 68). The next five steps side by side; only the first one
-- can be taken. Some steps are free, the rest cost Robux, and the row never ends.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ForeverPackConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("ForeverPackConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local LivePrice = require(script.Parent:WaitForChild("LivePrice") :: ModuleScript)
local RewardArt = require(script.Parent:WaitForChild("RewardArt") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)
local WindowKit = require(script.Parent:WaitForChild("WindowKit") :: ModuleScript)

local CARD_COUNT = ForeverPackConfig.VisibleCards
local CARD_GAP = 12
local FOOTER_HEIGHT = 34
local BUTTON_HEIGHT = 54
local ART_SHARE = 0.4

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local window: WindowKit.Window? = nil
local row: Frame? = nil
local timerLabel: TextLabel? = nil
local currentStep = 1
local resetsAt = 0

local ForeverPackView = {
	Order = 68,
}

local function requestStep()
	Remotes.GetEvent(Remotes.EventNames.RequestForeverPackStep):FireServer()
end

local function buildStep(parent: Frame, index: number, restricted: boolean)
	local def, cycle = ForeverPackConfig.Resolve(currentStep + index)
	local rewards = ForeverPackConfig.GetRewards(def, cycle, restricted)
	local isNext = index == 0
	local isFree = def.ProductKey == nil
	local accent = RewardArt.GetAccent(rewards[1])

	local card = UiKit.Card(
		parent,
		UDim2.new(1 / CARD_COUNT, -CARD_GAP, 1, -14),
		UDim2.new(index / CARD_COUNT, CARD_GAP / 2, 0, 10),
		if isNext then Color3.new(1, 1, 1) else nil
	)
	card.Name = "Step"
	local gradient = card:FindFirstChildOfClass("UIGradient") :: UIGradient
	gradient.Color = ColorSequence.new(
		accent:Lerp(Theme.Palette.WindowBottom, if isNext then 0.15 else 0.4),
		accent:Lerp(Theme.Palette.WindowBottom, if isNext then 0.6 else 0.82)
	)

	local art = Instance.new("Frame")
	art.Name = "Art"
	art.Position = UDim2.fromOffset(6, 16)
	art.Size = UDim2.new(1, -12, ART_SHARE, 0)
	art.BackgroundTransparency = 1
	art.ClipsDescendants = true
	art.ZIndex = 5
	art.Parent = card
	local rays = UiKit.Rays(art, Color3.new(1, 1, 1), 0.55, UDim2.fromScale(1.6, 1.6))
	rays.SizeConstraint = Enum.SizeConstraint.RelativeXX
	if isNext then
		UiKit.Spin(rays, 18)
	end
	for rewardIndex, reward in rewards do
		local slot = Instance.new("Frame")
		slot.Name = "Reward"
		slot.Position = UDim2.fromScale((rewardIndex - 1) / #rewards, 0)
		slot.Size = UDim2.fromScale(1 / #rewards, 1)
		slot.BackgroundTransparency = 1
		slot.ZIndex = 5
		slot.Parent = art
		RewardArt.Draw(slot, reward)
	end

	-- Scaled, never cut off: this text is what the player pays for
	local lines: { string } = {}
	for _, reward in rewards do
		table.insert(lines, reward.Label)
	end
	UiKit.Text(card, {
		Name = "Rewards",
		Text = table.concat(lines, "\n+ "),
		Size = UDim2.new(1, -14, 1 - ART_SHARE, -BUTTON_HEIGHT - 32),
		Position = UDim2.new(0, 7, ART_SHARE, 18),
		Max = 20,
	})

	local productKey = def.ProductKey
	local price = if isFree
		then "FREE!"
		elseif productKey then LivePrice.GetText(productKey)
		else UiKit.Robux(def.RobuxPrice)
	local place = UDim2.new(0.5, 0, 1, -10)
	if isNext then
		local button = UiKit.Button(card, {
			Text = price,
			Tone = if isFree then "Lime" else "Gold",
			Size = UDim2.new(1, -16, 0, BUTTON_HEIGHT),
			Position = place,
			Anchor = Vector2.new(0.5, 1),
			Max = 28,
			OnActivated = function()
				if productKey and not LivePrice.CanBuy(productKey) then
					return
				end
				requestStep()
			end,
		})
		if productKey then
			LivePrice.Bind(button, productKey, { Tone = "Gold" })
		end
		UiKit.Ribbon(card, "NEXT!", "Red")
	else
		local well = UiKit.Well(
			card,
			UDim2.new(1, -20, 0, BUTTON_HEIGHT - 10),
			place,
			Vector2.new(0.5, 1),
			12
		)
		Theme.CreateIcon(
			well,
			"Lock",
			UDim2.fromOffset(38, 38),
			UDim2.new(0, 4, 0.5, -1),
			Vector2.new(0, 0.5),
			6
		)
		UiKit.Text(well, {
			Text = price,
			Size = UDim2.new(1, -50, 1, -8),
			Position = UDim2.fromOffset(44, 4),
			Color = if isFree then Theme.Tones.Lime.Top else Theme.Palette.TextGold,
			Max = 21,
		})
	end
end

local function rebuild()
	local parent = row
	if not parent or not window or not window.IsOpen() then
		return
	end
	UiKit.Clear(parent)
	local restricted = localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false
	for index = 0, CARD_COUNT - 1 do
		buildStep(parent, index, restricted)
	end
end

local function showTime()
	if timerLabel then
		timerLabel.Text = "Starts over in "
			.. UiKit.FormatTime(resetsAt - Workspace:GetServerTimeNow())
	end
end

function ForeverPackView.Open()
	if window then
		window.SetOpen(true)
	end
end

function ForeverPackView.Init()
	local created = WindowKit.Create({
		Name = "PupuForeverPackGui",
		Title = "FOREVER PACK",
		Icon = "Box",
		Tone = "Orange",
		Size = Vector2.new(900, 430),
	})
	window = created
	janitor:Add(created.Gui)
	local cards = Instance.new("Frame")
	cards.Name = "Steps"
	cards.Size = UDim2.new(1, 0, 1, -FOOTER_HEIGHT)
	cards.BackgroundTransparency = 1
	cards.ZIndex = 3
	cards.Parent = created.Content
	row = cards
	timerLabel = UiKit.Text(created.Content, {
		Name = "Timer",
		Text = "",
		Size = UDim2.new(1, 0, 0, FOOTER_HEIGHT - 8),
		Position = UDim2.new(0, 0, 1, -FOOTER_HEIGHT),
		Color = Theme.Palette.TextSoft,
		Max = 17,
	})
	created.OnOpenChanged(function(open)
		if open then
			rebuild()
			showTime()
		end
	end)
end

function ForeverPackView.Start()
	janitor:Add(task.spawn(function()
		while true do
			task.wait(1)
			if window and window.IsOpen() then
				showTime()
			end
		end
	end))
	janitor:Add(LivePrice.Observe(function()
		if window and window.IsOpen() then
			rebuild()
		end
	end))
	janitor:Add(localPlayer:GetAttributeChangedSignal("PaidRandomItemsRestricted"):Connect(rebuild))
	local remote = Remotes.WaitForEvent(Remotes.EventNames.ForeverPackSync, 10)
	if remote then
		janitor:Add(remote.OnClientEvent:Connect(function(payload: any)
			currentStep = payload.Step
			resetsAt = payload.ResetsAt
			rebuild()
		end))
	end
end

function ForeverPackView.Cleanup()
	janitor:Cleanup()
end

return table.freeze(ForeverPackView)
