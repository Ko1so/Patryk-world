--!strict
-- [DEV 3] "Gift to Player" screen (Order = 71): pick someone in this server, then pick the gift.
-- GiftingView.Open(giftProductKey?) lets any shop card open it with one gift highlighted first.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DevProductConfig = require(ConfigFolder:WaitForChild("DevProductConfig") :: ModuleScript)
local PaidOddsConfig = require(ConfigFolder:WaitForChild("PaidOddsConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)
local MonetizationUi = require(script.Parent:WaitForChild("MonetizationUi") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

local SOFT = Color3.fromRGB(214, 226, 244)

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local modal: MonetizationUi.Modal? = nil
local selectedUserId: number? = nil
local firstGift: string? = nil

local GiftingView = {
	Order = 71,
}

local rebuild: () -> ()

local function buildPlayerList(body: Frame)
	MonetizationUi.Label(body, {
		Text = "1. WHO?",
		Size = UDim2.fromOffset(230, 26),
		Color = Theme.Palette.GoldTop,
	})
	local list = MonetizationUi.Scroller(
		body,
		UDim2.new(0, 236, 1, -34),
		UDim2.fromOffset(0, 32),
		Enum.FillDirection.Vertical
	)
	local others = 0
	for _, player in Players:GetPlayers() do
		if player ~= localPlayer then
			others += 1
			MonetizationUi.Button(list, {
				Text = player.DisplayName,
				Tone = if player.UserId == selectedUserId then "Lime" else "Cyan",
				Size = UDim2.new(1, 0, 0, 52),
				LayoutOrder = others,
				OnActivated = function()
					selectedUserId = player.UserId
					rebuild()
				end,
			})
		end
	end
	if others == 0 then
		MonetizationUi.Label(list, {
			Text = "Nobody else is here yet. Invite a friend!",
			Size = UDim2.new(1, 0, 0, 60),
			TextSize = 17,
			Color = SOFT,
		})
	end
end

local function buildGiftList(body: Frame)
	MonetizationUi.Label(body, {
		Text = "2. WHAT?",
		Size = UDim2.new(1, -250, 0, 26),
		Position = UDim2.fromOffset(250, 0),
		Color = Theme.Palette.GoldTop,
	})
	local list = MonetizationUi.Scroller(
		body,
		UDim2.new(1, -250, 1, -34),
		UDim2.fromOffset(250, 32),
		Enum.FillDirection.Vertical
	)
	local restricted = localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false
	for index, def in DevProductConfig.SpecialList do
		if def.Category ~= "Gift" or (restricted and PaidOddsConfig.IsRandom(def.Id)) then
			continue
		end
		local row = MonetizationUi.Card(list, UDim2.new(1, 0, 0, 64), def.AccentColor)
		row.LayoutOrder = if def.Id == firstGift then 0 else index
		MonetizationUi.Label(row, {
			Text = "🎁 " .. string.gsub(def.DisplayName, "^Gift: ", ""),
			Size = UDim2.new(1, -170, 0, 28),
			Position = UDim2.fromOffset(12, 18),
			AlignX = Enum.TextXAlignment.Left,
			TextSize = 20,
		})
		MonetizationUi.Button(row, {
			Text = string.format("GIFT · R$ %d", def.RobuxPrice),
			Tone = if selectedUserId then "Lime" else "Grey",
			Size = UDim2.fromOffset(142, 52),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			OnActivated = function()
				if selectedUserId then
					Remotes.GetEvent(Remotes.EventNames.RequestGiftProduct)
						:FireServer(selectedUserId, def.Id)
				end
			end,
		})
	end
end

rebuild = function()
	local window = modal
	if not window then
		return
	end
	if selectedUserId and not Players:GetPlayerByUserId(selectedUserId) then
		selectedUserId = nil
	end
	MonetizationUi.Clear(window.Body)
	buildPlayerList(window.Body)
	buildGiftList(window.Body)
end

function GiftingView.Open(giftProductKey: string?)
	firstGift = giftProductKey
	if modal then
		modal.SetOpen(true)
	end
end

function GiftingView.Init()
	local created = MonetizationUi.CreateModal(
		"PupuGiftingGui",
		"🎁 GIFT TO PLAYER",
		Vector2.new(760, 500),
		"Gold",
		30,
		200
	)
	modal = created
	janitor:Add(created.Gui)
	created.OnOpenChanged(function(open: boolean)
		if open then
			rebuild()
		end
	end)
end

function GiftingView.Start()
	local function onRosterChanged()
		if modal and modal.IsOpen() then
			task.defer(rebuild)
		end
	end
	janitor:Add(Players.PlayerAdded:Connect(onRosterChanged))
	janitor:Add(Players.PlayerRemoving:Connect(onRosterChanged))
end

function GiftingView.Cleanup()
	janitor:Cleanup()
end

return table.freeze(GiftingView)
