--!strict
-- [DEV 3] M17-04: the numeric odds of a random or luck-changing item, shown before the Roblox checkout
-- (Order = 67). The server only opens the checkout after the player confirms here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PaidOddsConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("PaidOddsConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local LivePrice = require(script.Parent:WaitForChild("LivePrice") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)
local WindowKit = require(script.Parent:WaitForChild("WindowKit") :: ModuleScript)

local FOOTER_HEIGHT = 66
local BUTTON_HEIGHT = 54
-- Every row reads "<what> — <chance>"
local SEPARATOR = " — "

local janitor = Janitor.new()
local window: WindowKit.Window? = nil
local list: ScrollingFrame? = nil
local priceButton: UiKit.Button? = nil
local pendingId: string? = nil

local PurchaseDisclosureView = {
	Order = 67,
}

local function buildSentence(parent: Instance, text: string, order: number, size: number)
	local label = UiKit.Text(parent, {
		Text = text,
		Size = UDim2.fromScale(1, 0),
		Body = true,
		Fixed = true,
		Max = size,
		Color = Theme.Palette.TextSoft,
		AlignX = Enum.TextXAlignment.Left,
		Order = order,
	})
	label.AutomaticSize = Enum.AutomaticSize.Y
end

local function buildRow(parent: Instance, text: string, index: number)
	local row = Instance.new("Frame")
	row.Name = "Odds"
	row.LayoutOrder = index
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.Size = UDim2.fromScale(1, 0)
	row.BackgroundColor3 = Theme.Palette.WindowTop
	row.BackgroundTransparency = if index % 2 == 1 then 0.55 else 1
	row.BorderSizePixel = 0
	row.ZIndex = 5
	Theme.AddCorner(row, 7)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 5)
	padding.PaddingBottom = UDim.new(0, 5)
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = row
	row.Parent = parent

	local parts = string.split(text, SEPARATOR)
	local hasChance = #parts == 2
	local name = UiKit.Text(row, {
		Text = if hasChance then parts[1] else text,
		Size = UDim2.fromScale(if hasChance then 0.6 else 1, 0),
		Body = true,
		Fixed = true,
		Max = 16,
		AlignX = Enum.TextXAlignment.Left,
	})
	name.AutomaticSize = Enum.AutomaticSize.Y
	if hasChance then
		local chance = UiKit.Text(row, {
			Text = parts[2],
			Size = UDim2.fromScale(0.38, 0),
			Position = UDim2.fromScale(1, 0),
			Anchor = Vector2.new(1, 0),
			Body = true,
			Fixed = true,
			Max = 16,
			Color = Theme.Palette.TextGold,
			AlignX = Enum.TextXAlignment.Right,
		})
		chance.AutomaticSize = Enum.AutomaticSize.Y
	end
end

local function buildSection(parent: Instance, section: PaidOddsConfig.OddsSection, order: number)
	local card = UiKit.Card(parent, UDim2.fromScale(1, 0))
	card.Name = "Section"
	card.LayoutOrder = order
	card.AutomaticSize = Enum.AutomaticSize.Y
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 12)
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = card
	UiKit.List(card, 2)
	UiKit.Text(card, {
		Text = section.Title,
		Size = UDim2.new(1, 0, 0, 28),
		AlignX = Enum.TextXAlignment.Left,
		Max = 19,
	})
	for index, row in section.Rows do
		buildRow(card, row, index)
	end
end

local function show(id: string, displayName: string, _robuxPrice: number)
	local parent = list
	local disclosure = PaidOddsConfig.GetDisclosure(id)
	if not window or not parent or not disclosure then
		return
	end
	pendingId = id
	window.TitleLabel.Text = "ODDS: " .. string.upper(displayName)
	UiKit.Clear(parent)
	parent.CanvasPosition = Vector2.zero
	buildSentence(parent, disclosure.Note, 0, 16)
	for index, section in disclosure.Sections do
		buildSection(parent, section, index)
	end
	buildSentence(parent, PaidOddsConfig.RoundingNote, #disclosure.Sections + 1, 13)
	if priceButton then
		LivePrice.Show(priceButton, id, "Lime", "CONTINUE")
	end
	window.SetOpen(true)
end

function PurchaseDisclosureView.Init()
	local created = WindowKit.Create({
		Name = "PupuPurchaseDisclosureGui",
		Title = "ODDS",
		Icon = "Info",
		Tone = "Gold",
		Size = Vector2.new(600, 560),
		DisplayOrder = 40,
	})
	window = created
	janitor:Add(created.Gui)
	local scroll = UiKit.Scroll(created.Content, UDim2.new(1, 0, 1, -FOOTER_HEIGHT))
	UiKit.List(scroll, 10)
	list = scroll
	UiKit.Button(created.Content, {
		Text = "CANCEL",
		Tone = "Grey",
		Size = UDim2.new(0.38, -10, 0, BUTTON_HEIGHT),
		Position = UDim2.new(0, 6, 1, -FOOTER_HEIGHT + 4),
		OnActivated = function()
			created.SetOpen(false)
		end,
	})
	priceButton = UiKit.Button(created.Content, {
		Text = "",
		Tone = "Lime",
		Size = UDim2.new(0.62, -10, 0, BUTTON_HEIGHT),
		Position = UDim2.new(0.38, 4, 1, -FOOTER_HEIGHT + 4),
		OnActivated = function()
			local confirmedId = pendingId
			created.SetOpen(false)
			if confirmedId then
				Remotes.GetEvent(Remotes.EventNames.ConfirmDisclosedPurchase)
					:FireServer(confirmedId)
			end
		end,
	})
end

function PurchaseDisclosureView.Start()
	janitor:Add(LivePrice.Observe(function(changedId: string)
		if pendingId == changedId and priceButton and window and window.IsOpen() then
			LivePrice.Show(priceButton, changedId, "Lime", "CONTINUE")
		end
	end))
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
