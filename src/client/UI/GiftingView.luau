--!strict
-- [DEV 3] M17-04: "Gift to Player" (Order = 71): pick someone in this server, then pick the gift.
-- GiftingView.Open(giftProductKey?) lets any shop card open it with one gift on top.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DevProductConfig = require(ConfigFolder:WaitForChild("DevProductConfig") :: ModuleScript)
local PaidOddsConfig = require(ConfigFolder:WaitForChild("PaidOddsConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local HubCards = require(script.Parent:WaitForChild("Hub"):WaitForChild("HubCards") :: ModuleScript)
local LivePrice = require(script.Parent:WaitForChild("LivePrice") :: ModuleScript)
local ProductLooks = require(script.Parent:WaitForChild("ProductLooks") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local Toasts = require(script.Parent:WaitForChild("Toasts") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)
local WindowKit = require(script.Parent:WaitForChild("WindowKit") :: ModuleScript)

local GAP = 10
local PEOPLE_WIDTH = 236
local HEADING_HEIGHT = 34
local PERSON_HEIGHT = 62

type GiftRow = { Id: string, Row: HubCards.RowCard }

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local window: WindowKit.Window? = nil
local peopleList: ScrollingFrame? = nil
local giftList: ScrollingFrame? = nil
local personButtons: { [number]: UiKit.Button } = {}
local giftRows: { GiftRow } = {}
local selectedUserId: number? = nil
local firstGift: string? = nil

local GiftingView = {
	Order = 71,
}

local function showSelection()
	for userId, button in personButtons do
		button.SetTone(if userId == selectedUserId then "Lime" else "Navy")
	end
	for _, entry in giftRows do
		local tone: Theme.ToneName = if selectedUserId then "Lime" else "Grey"
		LivePrice.Show(entry.Row.Button, entry.Id, tone)
	end
end

local function buildPeople()
	local list = peopleList
	if not list then
		return
	end
	UiKit.Clear(list)
	table.clear(personButtons)
	if selectedUserId and not Players:GetPlayerByUserId(selectedUserId) then
		selectedUserId = nil
	end
	local count = 0
	for _, player in Players:GetPlayers() do
		if player == localPlayer then
			continue
		end
		count += 1
		local button = UiKit.Button(list, {
			Name = "Person",
			Text = player.DisplayName,
			Tone = "Navy",
			Size = UDim2.new(1, 0, 0, PERSON_HEIGHT),
			Order = count,
			Max = 19,
			OnActivated = function()
				selectedUserId = player.UserId
				showSelection()
			end,
		})
		local face = UiKit.Headshot(button.Instance, player.UserId, 46)
		face.AnchorPoint = Vector2.new(0, 0.5)
		face.Position = UDim2.new(0, 8, 0.5, -2)
		button.Label.Size = UDim2.new(1, -56, 1, 0)
		button.Label.Position = UDim2.fromOffset(54, 0)
		button.Label.TextXAlignment = Enum.TextXAlignment.Left
		personButtons[player.UserId] = button
	end
	if count == 0 then
		Theme.CreateIcon(list, "Friends", UDim2.fromOffset(110, 110)).LayoutOrder = 1
		UiKit.Text(list, {
			Text = "Nobody else is here yet. Invite a friend!",
			Size = UDim2.new(1, 0, 0, 60),
			Order = 2,
			Body = true,
			Color = Theme.Palette.TextSoft,
			Max = 17,
		})
	end
	showSelection()
end

local function buildGifts()
	local list = giftList
	if not list then
		return
	end
	UiKit.Clear(list)
	table.clear(giftRows)
	local restricted = localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false
	for index, def in DevProductConfig.SpecialList do
		if def.Category ~= "Gift" or (restricted and PaidOddsConfig.IsRandom(def.Id)) then
			continue
		end
		local look = ProductLooks.Get(def.GiftPassId or def.GiftProductId or "")
		local row = HubCards.Row(list, {
			Title = (string.gsub(def.DisplayName, "^Gift: ", "")),
			Detail = if look then look.Detail else "",
			Icon = if look then look.Icon or "Egg" else "Gift",
			Accent = def.AccentColor,
			Order = if def.Id == firstGift then 0 else index,
			OnActivated = function()
				if not LivePrice.CanBuy(def.Id) then
					return
				end
				if selectedUserId then
					Remotes.GetEvent(Remotes.EventNames.RequestGiftProduct)
						:FireServer(selectedUserId, def.Id)
				else
					Toasts.Error("Pick who gets the gift first!")
				end
			end,
		})
		table.insert(giftRows, { Id = def.Id, Row = row })
	end
	showSelection()
end

function GiftingView.Open(giftProductKey: string?)
	firstGift = giftProductKey
	if window then
		window.SetOpen(true)
	end
end

function GiftingView.Init()
	local created = WindowKit.Create({
		Name = "PupuGiftingGui",
		Title = "GIFT A FRIEND",
		Icon = "Gift",
		Tone = "Red",
		Size = Vector2.new(840, 560),
	})
	window = created
	janitor:Add(created.Gui)
	local content = created.Content

	local function heading(text: string, icon: string, x: number)
		Theme.CreateIcon(content, icon, UDim2.fromOffset(34, 34), UDim2.fromOffset(x + 6, 6))
		UiKit.Text(content, {
			Text = text,
			Size = UDim2.fromOffset(PEOPLE_WIDTH - 50, HEADING_HEIGHT),
			Position = UDim2.fromOffset(x + 46, 6),
			AlignX = Enum.TextXAlignment.Left,
			Max = 22,
		})
	end
	heading("1. Who?", "Friends", 0)
	heading("2. What?", "Heart", PEOPLE_WIDTH + GAP)
	local people = UiKit.Scroll(
		content,
		UDim2.new(0, PEOPLE_WIDTH, 1, -HEADING_HEIGHT - 6),
		UDim2.fromOffset(0, HEADING_HEIGHT + 6)
	)
	UiKit.List(people, GAP, nil, Enum.HorizontalAlignment.Center)
	peopleList = people
	local gifts = UiKit.Scroll(
		content,
		UDim2.new(1, -PEOPLE_WIDTH - GAP, 1, -HEADING_HEIGHT - 6),
		UDim2.fromOffset(PEOPLE_WIDTH + GAP, HEADING_HEIGHT + 6)
	)
	UiKit.List(gifts, GAP)
	giftList = gifts

	created.OnOpenChanged(function(open: boolean)
		if open then
			gifts.CanvasPosition = Vector2.zero
			buildPeople()
			buildGifts()
		end
	end)
end

function GiftingView.Start()
	local function onRosterChanged()
		if window and window.IsOpen() then
			task.defer(buildPeople)
		end
	end
	janitor:Add(LivePrice.Observe(function()
		if window and window.IsOpen() then
			showSelection()
		end
	end))
	janitor:Add(Players.PlayerAdded:Connect(onRosterChanged))
	janitor:Add(Players.PlayerRemoving:Connect(onRosterChanged))
end

function GiftingView.Cleanup()
	janitor:Cleanup()
end

return table.freeze(GiftingView)
