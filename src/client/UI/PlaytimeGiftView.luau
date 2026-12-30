--!strict
-- M11-07a Client UI: 12-Step Free Playtime Gifts Modal & its lobby tile (Order = 64).
-- Connects to PlaytimeGiftsSync, wires Lobby FreeRewardsChest ProximityPrompt, and lets players
-- claim 12 escalating free session rewards (Cash, Jump Power, 2x Heat & Festive/Brainrot/Creator Eggs!).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local UIFolder = script.Parent
local HudMode = require(UIFolder:WaitForChild("HudMode") :: ModuleScript)
local LobbyDock = require(UIFolder:WaitForChild("LobbyDock") :: ModuleScript)
local MonetizationUi = require(UIFolder:WaitForChild("MonetizationUi") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)
local ControllersFolder = script.Parent.Parent:WaitForChild("Controllers")
local StationPromptController =
	require(ControllersFolder:WaitForChild("StationPromptController") :: ModuleScript)

type GiftItemState = {
	Index: number,
	Minutes: number,
	Label: string,
	Claimed: boolean,
	Ready: boolean,
	RemainingSec: number,
}

local GRID_COLUMNS = 4
local CARD_HEIGHT = 108
local CARD_GAP = 10
local GRID_HEIGHT = 3 * CARD_HEIGHT + 2 * CARD_GAP

local janitor = Janitor.new()

local modal: MonetizationUi.Modal? = nil
local giftTile: LobbyDock.Tile? = nil
local latestItems: { GiftItemState } = {}
local initialized = false

local function formatCountdown(sec: number): string
	local s = math.max(0, math.ceil(sec))
	return string.format("%02d:%02d", math.floor(s / 60), s % 60)
end

local function rebuildGrid()
	if not modal or not modal.IsOpen() then
		return
	end
	local grid = modal.Body
	MonetizationUi.Clear(grid)

	for _, item in latestItems do
		local card = Instance.new("TextButton")
		card.Name = "Gift_" .. tostring(item.Index)
		card.LayoutOrder = item.Index
		card.Text = ""
		card.AutoButtonColor = false
		card.BorderSizePixel = 0
		card.Parent = grid

		local topCol = if item.Claimed
			then Color3.fromRGB(58, 66, 82)
			elseif item.Ready then Theme.Palette.LimeTop
			else Color3.fromRGB(48, 56, 74)
		local botCol = if item.Claimed
			then Color3.fromRGB(40, 46, 58)
			elseif item.Ready then Theme.Palette.LimeBottom
			else Color3.fromRGB(32, 38, 52)
		local strokeCol = if item.Ready then Theme.Palette.GoldTop else Theme.Palette.OutlineBlack

		Theme.StyleStudButton(card, topCol, botCol, strokeCol, 10, 0.45)

		local stepLbl = Instance.new("TextLabel")
		stepLbl.Size = UDim2.new(1, -10, 0, 20)
		stepLbl.Position = UDim2.fromOffset(5, 5)
		stepLbl.BackgroundTransparency = 1
		stepLbl.Font = Enum.Font.GothamBlack
		stepLbl.Text = string.format("#%d · %dm", item.Index, item.Minutes)
		stepLbl.TextColor3 = Color3.fromRGB(255, 226, 84)
		stepLbl.TextSize = 12
		stepLbl.ZIndex = 6
		stepLbl.Parent = card

		local rewardLbl = Instance.new("TextLabel")
		rewardLbl.Size = UDim2.new(1, -10, 0, 38)
		rewardLbl.Position = UDim2.fromOffset(5, 26)
		rewardLbl.BackgroundTransparency = 1
		rewardLbl.Font = Enum.Font.FredokaOne
		rewardLbl.Text = item.Label
		rewardLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		rewardLbl.TextWrapped = true
		rewardLbl.TextScaled = true
		rewardLbl.ZIndex = 6
		rewardLbl.Parent = card
		Theme.AddTextOutline(rewardLbl, 2.2, Theme.Palette.OutlineBlack)

		local statusLbl = Instance.new("TextLabel")
		statusLbl.Size = UDim2.new(1, -10, 0, 22)
		statusLbl.Position = UDim2.new(0, 5, 1, -26)
		statusLbl.BackgroundTransparency = 1
		statusLbl.Font = Enum.Font.FredokaOne
		statusLbl.Text = if item.Claimed
			then "CLAIMED ✓"
			elseif item.Ready then "CLAIM!"
			else formatCountdown(item.RemainingSec)
		statusLbl.TextColor3 = if item.Claimed
			then Color3.fromRGB(165, 180, 205)
			elseif item.Ready then Color3.fromRGB(255, 245, 120)
			else Color3.fromRGB(190, 212, 242)
		statusLbl.TextSize = 15
		statusLbl.ZIndex = 6
		statusLbl.Parent = card
		Theme.AddTextOutline(statusLbl, 2.0, Theme.Palette.OutlineBlack)

		if item.Ready then
			card.Activated:Connect(function()
				Remotes.GetEvent(Remotes.EventNames.RequestClaimPlaytimeGift):FireServer(item.Index)
			end)
		end
	end
end

local function buildUi()
	local created = MonetizationUi.CreateModal(
		"PupuPlaytimeGiftsModal",
		"FREE PLAYTIME GIFTS (12 REWARDS!)",
		Vector2.new(688, 460),
		"Pink",
		30,
		GRID_HEIGHT
	)
	janitor:Add(created.Gui)
	created.OnOpenChanged(rebuildGrid)
	modal = created
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(1 / GRID_COLUMNS, -CARD_GAP, 0, CARD_HEIGHT)
	layout.CellPadding = UDim2.fromOffset(CARD_GAP, CARD_GAP)
	layout.FillDirectionMaxCells = GRID_COLUMNS
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = created.Body

	giftTile = LobbyDock.AddTile({
		Side = "Left",
		Name = "GiftsBtn",
		Label = "Gifts",
		Icon = Theme.Assets.CashStack,
		TopColor = Theme.Palette.PinkTop,
		BottomColor = Theme.Palette.PinkBottom,
		Order = 6,
		HideInTutorial = true,
		OnActivated = function()
			created.SetOpen(not created.IsOpen())
		end,
	})
	janitor:Add(HudMode.Observe(function(mode)
		if mode ~= "Lobby" and created.IsOpen() then
			created.SetOpen(false)
		end
	end))
end

local PlaytimeGiftView = {
	Order = 64,
}

function PlaytimeGiftView.Init()
	if initialized then
		return
	end
	initialized = true
	buildUi()
end

function PlaytimeGiftView.Start()
	StationPromptController.Bind("PlaytimeGiftChest", function()
		if modal then
			modal.SetOpen(true)
		end
	end)

	local syncRemote = Remotes.WaitForEvent(Remotes.EventNames.PlaytimeGiftsSync, 10)
	if syncRemote then
		janitor:Add(syncRemote.OnClientEvent:Connect(function(payload: unknown)
			if typeof(payload) ~= "table" then
				return
			end
			local d = payload :: { [string]: any }
			if typeof(d.Items) == "table" then
				latestItems = d.Items :: { GiftItemState }
			end
			local readyCount = if typeof(d.ReadyCount) == "number" then d.ReadyCount else 0
			if giftTile then
				giftTile.SetBadge(
					if readyCount > 0 then tostring(readyCount) else nil,
					Theme.Palette.LimeBottom
				)
			end
			rebuildGrid()
		end))
	end
end

function PlaytimeGiftView.Cleanup()
	janitor:Cleanup()
end

return table.freeze(PlaytimeGiftView)
