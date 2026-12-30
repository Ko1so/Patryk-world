--!strict
-- M17-04: free gifts for playing (Order = 64). Twelve gifts open one by one during a session. The
-- server decides when a gift is ready; this window only counts the seconds in between.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local UIFolder = script.Parent
local LobbyDock = require(UIFolder:WaitForChild("LobbyDock") :: ModuleScript)
local Portraits = require(UIFolder:WaitForChild("Portraits") :: ModuleScript)
local StationPromptController = require(
	UIFolder.Parent:WaitForChild("Controllers"):WaitForChild("StationPromptController") :: ModuleScript
)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(UIFolder:WaitForChild("UiKit") :: ModuleScript)
local WindowKit = require(UIFolder:WaitForChild("WindowKit") :: ModuleScript)

type Gift = {
	Index: number,
	Label: string,
	Kind: string,
	EggRarity: any,
	Claimed: boolean,
	Ready: boolean,
	RemainingSec: number,
}

type GiftCard = {
	Button: UiKit.Button,
	Check: ImageLabel,
	Rays: ImageLabel,
	-- os.clock() when the gift opens; nil once it is ready or claimed
	OpensAt: number?,
}

local CARD_WIDTH = 158
local CARD_HEIGHT = 164
local CARD_GAP = 12

local KIND_LOOKS: { [string]: { Icon: string, Color: Color3 } } = {
	Cash = { Icon = "Cash", Color = Theme.Tones.Lime.Bottom },
	JumpPower = { Icon = "Sneaker", Color = Theme.Tones.Cyan.Bottom },
	Heat = { Icon = "Flame", Color = Theme.Tones.Orange.Bottom },
	Egg = { Icon = "Egg", Color = Theme.Tones.Purple.Bottom },
}

local janitor = Janitor.new()
local window: WindowKit.Window? = nil
local grid: Frame? = nil
local giftTile: LobbyDock.Tile? = nil
local cards: { [number]: GiftCard } = {}
local latest: { Gift } = {}

local function createCard(parent: Instance, gift: Gift): GiftCard
	local look = KIND_LOOKS[gift.Kind] or KIND_LOOKS.Cash
	local card = UiKit.Card(parent, UDim2.fromScale(1, 1))
	card.Name = "Gift_" .. tostring(gift.Index)
	card.LayoutOrder = gift.Index
	local gradient = card:FindFirstChildOfClass("UIGradient") :: UIGradient
	gradient.Color = ColorSequence.new(
		look.Color:Lerp(Theme.Palette.WindowBottom, 0.25),
		look.Color:Lerp(Theme.Palette.WindowBottom, 0.8)
	)

	local art = Instance.new("Frame")
	art.Name = "Art"
	art.AnchorPoint = Vector2.new(0.5, 0)
	art.Position = UDim2.new(0.5, 0, 0, 2)
	art.Size = UDim2.fromOffset(78, 78)
	art.BackgroundTransparency = 1
	art.ZIndex = 4
	art.Parent = card
	local rays = UiKit.Rays(art, Theme.Tones.Gold.Top, 0.35, UDim2.fromScale(1.7, 1.7))
	UiKit.Spin(rays, 24)
	if gift.Kind == "Egg" and typeof(gift.EggRarity) == "string" then
		Portraits.Egg(art, gift.EggRarity)
	else
		Theme.CreateIcon(art, look.Icon, UDim2.fromScale(1, 1))
	end
	UiKit.Text(card, {
		Text = gift.Label,
		Size = UDim2.new(1, -12, 0, 24),
		Position = UDim2.fromOffset(6, 80),
		Max = 17,
	})
	local button = UiKit.Button(card, {
		Text = "",
		Tone = "Lime",
		Anchor = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -9),
		Size = UDim2.new(1, -18, 0, 46),
		Max = 19,
		OnActivated = function()
			Remotes.GetEvent(Remotes.EventNames.RequestClaimPlaytimeGift):FireServer(gift.Index)
		end,
	})
	local check = Theme.CreateIcon(
		card,
		"Check",
		UDim2.fromOffset(70, 70),
		UDim2.new(0.5, 0, 0, 6),
		Vector2.new(0.5, 0),
		9
	)
	return { Button = button, Check = check, Rays = rays, OpensAt = nil }
end

local function showTimes()
	for _, card in cards do
		local opensAt = card.OpensAt
		if opensAt then
			card.Button.SetText(UiKit.FormatTime(opensAt - os.clock()))
		end
	end
end

local function refresh()
	local parent = grid
	if not parent or not window or not window.IsOpen() then
		return
	end
	for _, gift in latest do
		local card = cards[gift.Index]
		if not card then
			card = createCard(parent, gift)
			cards[gift.Index] = card
		end
		card.Check.Visible = gift.Claimed
		card.Rays.Visible = gift.Ready
		card.OpensAt = nil
		card.Button.SetEnabled(gift.Ready)
		if gift.Claimed then
			card.Button.SetText("DONE")
		elseif gift.Ready then
			card.Button.SetText("CLAIM!")
		else
			card.OpensAt = os.clock() + gift.RemainingSec
		end
	end
	showTimes()
end

local PlaytimeGiftView = {
	Order = 64,
}

function PlaytimeGiftView.Init()
	if window then
		return
	end
	local created = WindowKit.Create({
		Name = "PupuPlaytimeGiftsModal",
		Title = "FREE GIFTS",
		Icon = "Gift",
		Tone = "Pink",
		Size = Vector2.new(730, 560),
	})
	janitor:Add(created.Gui)
	window = created
	local scroll = UiKit.Scroll(created.Content, UDim2.fromScale(1, 1))
	UiKit.List(scroll, CARD_GAP)
	grid = UiKit.Grid(scroll, CARD_WIDTH, CARD_HEIGHT, CARD_GAP)
	created.OnOpenChanged(function(open)
		if open then
			-- Fresh times: the last sync may be a while ago
			refresh()
		end
	end)

	giftTile = LobbyDock.AddTile({
		Side = "Right",
		Name = "GiftsBtn",
		Label = "Gifts",
		Icon = "Gift",
		Tone = "Pink",
		Order = 1,
		HideInTutorial = true,
		OnActivated = created.Toggle,
	})
end

function PlaytimeGiftView.Start()
	StationPromptController.Bind("PlaytimeGiftChest", function()
		if window then
			window.SetOpen(true)
		end
	end)

	local syncRemote = Remotes.WaitForEvent(Remotes.EventNames.PlaytimeGiftsSync, 10)
	if syncRemote then
		janitor:Add(syncRemote.OnClientEvent:Connect(function(payload: unknown)
			if typeof(payload) ~= "table" then
				return
			end
			local data = payload :: { [string]: any }
			if typeof(data.Items) == "table" then
				latest = data.Items
			end
			local readyCount = if typeof(data.ReadyCount) == "number" then data.ReadyCount else 0
			if giftTile then
				giftTile.SetBadge(if readyCount > 0 then tostring(readyCount) else nil)
			end
			refresh()
		end))
	end
	janitor:Add(task.spawn(function()
		while true do
			task.wait(1)
			if window and window.IsOpen() then
				showTimes()
			end
		end
	end))
end

function PlaytimeGiftView.Cleanup()
	janitor:Cleanup()
end

return table.freeze(PlaytimeGiftView)
