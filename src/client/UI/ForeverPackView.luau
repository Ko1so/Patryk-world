--!strict
-- [DEV 3] Forever Pack screen (Order = 68): the next five rewards as a row of cards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ForeverPackConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("ForeverPackConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)
local MonetizationUi = require(script.Parent:WaitForChild("MonetizationUi") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

local CARD_GAP = 10

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local modal: MonetizationUi.Modal? = nil
local cardRow: Frame? = nil
local timerLabel: TextLabel? = nil
local currentStep = 1
local resetsAt = 0

local ForeverPackView = {
	Order = 68,
}

local function requestStep()
	Remotes.GetEvent(Remotes.EventNames.RequestForeverPackStep):FireServer()
end

local function rebuild()
	local row = cardRow
	if not row then
		return
	end
	MonetizationUi.Clear(row)
	local restricted = localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false

	for index = 0, ForeverPackConfig.VisibleCards - 1 do
		local def, cycle = ForeverPackConfig.Resolve(currentStep + index)
		local isNext = index == 0
		local isFree = def.ProductKey == nil
		local accent = if isNext
			then Theme.Palette.LimeTop
			elseif isFree then Theme.Palette.CyanTop
			else Theme.Palette.GoldTop
		local card = MonetizationUi.Card(
			row,
			UDim2.new(1 / ForeverPackConfig.VisibleCards, -CARD_GAP, 1, -8),
			accent
		)
		card.Position = UDim2.new(index / ForeverPackConfig.VisibleCards, CARD_GAP / 2, 0, 4)

		MonetizationUi.Label(card, {
			Text = if isNext then "NEXT" else string.format("STEP %d", currentStep + index),
			Size = UDim2.new(1, -12, 0, 26),
			Position = UDim2.fromOffset(6, 8),
			Color = accent,
		})
		local lines: { string } = {}
		for _, reward in ForeverPackConfig.GetRewards(def, cycle, restricted) do
			table.insert(lines, reward.Label)
		end
		-- Scaled, never cut off: this text is what the player pays for
		local rewardLabel = MonetizationUi.Label(card, {
			Text = table.concat(lines, "\n+ "),
			Size = UDim2.new(1, -14, 1, -112),
			Position = UDim2.fromOffset(7, 40),
		})
		local rewardLimit = Instance.new("UITextSizeConstraint")
		rewardLimit.MaxTextSize = 20
		rewardLimit.Parent = rewardLabel
		local priceText = if isFree then "FREE!" else string.format("R$ %d", def.RobuxPrice)
		if isNext then
			MonetizationUi.Button(card, {
				Text = if isFree then "CLAIM FREE!" else priceText,
				Tone = if isFree then "Lime" else "Gold",
				Size = UDim2.new(1, -16, 0, 52),
				Position = UDim2.new(0, 8, 1, -60),
				OnActivated = requestStep,
			})
		else
			MonetizationUi.Label(card, {
				Text = "🔒 " .. priceText,
				Size = UDim2.new(1, -16, 0, 34),
				Position = UDim2.new(0, 8, 1, -50),
				Color = accent,
			})
		end
	end
end

function ForeverPackView.Open()
	if modal then
		modal.SetOpen(true)
	end
end

function ForeverPackView.Init()
	local created = MonetizationUi.CreateModal(
		"PupuForeverPackGui",
		"FOREVER PACK · REWARDS NEVER END!",
		Vector2.new(796, 380),
		"Gold",
		30,
		200
	)
	modal = created
	janitor:Add(created.Gui)

	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 1, -36)
	row.BackgroundTransparency = 1
	row.ZIndex = 3
	row.Parent = created.Body
	cardRow = row
	timerLabel = MonetizationUi.Label(created.Body, {
		Text = "",
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.new(0, 0, 1, -26),
		Color = Color3.fromRGB(214, 226, 244),
	})
	created.OnOpenChanged(function(open: boolean)
		if open then
			rebuild()
		end
	end)
end

function ForeverPackView.Start()
	janitor:Add(task.spawn(function()
		while true do
			local window, label = modal, timerLabel
			if window and window.IsOpen() and label then
				label.Text = "Steps reset in "
					.. MonetizationUi.FormatTime(resetsAt - Workspace:GetServerTimeNow())
			end
			task.wait(1)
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
