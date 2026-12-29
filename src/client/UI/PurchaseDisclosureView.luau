--!strict
-- [DEV 3] Shows the numeric odds of a random or luck-changing item before the Roblox checkout
-- (Order = 67). The server only opens the checkout after the player confirms here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PaidOddsConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("PaidOddsConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)
local MonetizationUi = require(script.Parent:WaitForChild("MonetizationUi") :: ModuleScript)

local janitor = Janitor.new()
local modal: MonetizationUi.Modal? = nil
local pendingId: string? = nil

local GOLD = Color3.fromRGB(255, 226, 84)
local SOFT = Color3.fromRGB(214, 226, 244)

local PurchaseDisclosureView = {
	Order = 67,
}

local function show(id: string, displayName: string, robuxPrice: number)
	local window = modal
	local disclosure = PaidOddsConfig.GetDisclosure(id)
	if not window or not disclosure then
		return
	end
	pendingId = id
	window.TitleLabel.Text = "ODDS: " .. string.upper(displayName)
	MonetizationUi.Clear(window.Body)

	local list = MonetizationUi.Scroller(
		window.Body,
		UDim2.new(1, 0, 1, -62),
		UDim2.new(),
		Enum.FillDirection.Vertical
	)
	local listLayout = list:FindFirstChildOfClass("UIListLayout")
	if listLayout then
		listLayout.Padding = UDim.new(0, 5) -- compact, so phones show every row of a short table
	end
	local note = MonetizationUi.Label(list, {
		Text = disclosure.Note,
		Size = UDim2.fromScale(1, 0),
		Color = SOFT,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		AlignX = Enum.TextXAlignment.Left,
		LayoutOrder = 0,
		Outline = 0,
	})
	note.AutomaticSize = Enum.AutomaticSize.Y
	local order = 0
	for _, section in disclosure.Sections do
		order += 1
		MonetizationUi.Label(list, {
			Text = section.Title,
			Size = UDim2.new(1, 0, 0, 24),
			Color = GOLD,
			TextSize = 19,
			AlignX = Enum.TextXAlignment.Left,
			LayoutOrder = order,
		})
		for _, row in section.Rows do
			order += 1
			local label = MonetizationUi.Label(list, {
				Text = row,
				Size = UDim2.fromScale(1, 0),
				Font = Enum.Font.GothamBold,
				TextSize = 15,
				AlignX = Enum.TextXAlignment.Left,
				LayoutOrder = order,
				Outline = 0,
			})
			label.AutomaticSize = Enum.AutomaticSize.Y
		end
	end

	MonetizationUi.Label(list, {
		Text = PaidOddsConfig.RoundingNote,
		Size = UDim2.new(1, 0, 0, 28),
		LayoutOrder = order + 1,
		Color = SOFT,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		Outline = 0,
	})
	MonetizationUi.Button(window.Body, {
		Text = "CANCEL",
		Tone = "Grey",
		Size = UDim2.new(0.4, -6, 0, 52),
		Position = UDim2.new(0, 0, 1, -54),
		OnActivated = function()
			window.SetOpen(false)
		end,
	})
	MonetizationUi.Button(window.Body, {
		Text = string.format("CONTINUE · R$ %d", robuxPrice),
		Tone = "Lime",
		Size = UDim2.new(0.6, -6, 0, 52),
		Position = UDim2.new(0.4, 6, 1, -54),
		OnActivated = function()
			local confirmedId = pendingId
			window.SetOpen(false)
			if confirmedId then
				Remotes.GetEvent(Remotes.EventNames.ConfirmDisclosedPurchase)
					:FireServer(confirmedId)
			end
		end,
	})
	window.SetOpen(true)
end

function PurchaseDisclosureView.Init()
	local created = MonetizationUi.CreateModal(
		"PupuPurchaseDisclosureGui",
		"ODDS",
		Vector2.new(560, 520),
		"Gold",
		40,
		214
	)
	modal = created
	janitor:Add(created.Gui)
end

function PurchaseDisclosureView.Start()
	local remote = Remotes.WaitForEvent(Remotes.EventNames.PurchaseDisclosure, 10)
	if remote then
		janitor:Add(remote.OnClientEvent:Connect(function(payload: any)
			show(payload.Id, payload.DisplayName, payload.RobuxPrice)
		end))
	end
end

function PurchaseDisclosureView.Cleanup()
	janitor:Cleanup()
end

return table.freeze(PurchaseDisclosureView)
