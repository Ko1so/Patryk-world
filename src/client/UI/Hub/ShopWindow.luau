--!strict
-- M17-03: the SHOP window: boots, the 5-minute restock, tools, trails, dances and Robux offers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DanceConfig = require(ConfigFolder:WaitForChild("DanceConfig") :: ModuleScript)
local DevProductConfig = require(ConfigFolder:WaitForChild("DevProductConfig") :: ModuleScript)
local GamepassConfig = require(ConfigFolder:WaitForChild("GamepassConfig") :: ModuleScript)
local LegUpgradeConfig = require(ConfigFolder:WaitForChild("LegUpgradeConfig") :: ModuleScript)
local PaidOddsConfig = require(ConfigFolder:WaitForChild("PaidOddsConfig") :: ModuleScript)
local RestockShopConfig = require(ConfigFolder:WaitForChild("RestockShopConfig") :: ModuleScript)
local ToolConfig = require(ConfigFolder:WaitForChild("ToolConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)

local UIFolder = script.Parent.Parent
local HubCards = require(script.Parent:WaitForChild("HubCards") :: ModuleScript)
local HubState = require(script.Parent:WaitForChild("HubState") :: ModuleScript)
local HubWindow = require(script.Parent:WaitForChild("HubWindow") :: ModuleScript)
local LivePrice = require(UIFolder:WaitForChild("LivePrice") :: ModuleScript)
local Portraits = require(UIFolder:WaitForChild("Portraits") :: ModuleScript)
local ProductLooks = require(UIFolder:WaitForChild("ProductLooks") :: ModuleScript)
local RewardArt = require(UIFolder:WaitForChild("RewardArt") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(UIFolder:WaitForChild("UiKit") :: ModuleScript)

type Entry = { Card: HubCards.ItemCard, Offer: () -> HubCards.Offer }

local GAP = 12
local ROBUX_CARD_WIDTH = 176
local ROBUX_CARD_HEIGHT = 226
local ROBUX_DETAIL_HEIGHT = 36
-- Boots go around the colour wheel once from the first pair to the best one
local FIRST_BOOT_HUE = 0.52

local CONSUMABLE_ICONS: { [string]: string } = {
	StickyCabbage = "Trap",
	LuckElixir = "Clover",
	ExtraShield = "Shield",
	LaunchEspresso = "Potion",
}

-- What a card shows for each Robux item: a picture and the few words that matter
type Look = { Icon: string?, Egg: string?, Detail: string }
local localPlayer = Players.LocalPlayer

local function fire(eventName: string, argument: any)
	Remotes.GetEvent(eventName):FireServer(argument)
end

-- "Cloud Egg (Fusion Stock)" -> "Cloud Egg"
local function shortName(name: string): string
	return (string.gsub(name, "%s*%b()", ""))
end

local function updateAll(entries: { Entry })
	for _, entry in entries do
		HubCards.ShowOffer(entry.Card.Button, entry.Offer())
	end
end

local function buildBoots(context: HubWindow.PageContext): HubWindow.Page
	local grid = UiKit.Grid(context.Scroll, HubCards.ItemWidth, HubCards.ItemHeight, GAP, 1)
	local entries: { Entry } = {}
	local count = #LegUpgradeConfig.List
	for index, leg in LegUpgradeConfig.List do
		local function offer(): HubCards.Offer
			local profile = HubState.Profile
			return {
				Cost = leg.Cost,
				Owned = profile ~= nil and profile.OwnedLegs[leg.Id] == true,
				Equipped = profile ~= nil and profile.EquippedLegs == leg.Id,
			}
		end
		local accent = Color3.fromHSV((FIRST_BOOT_HUE + (index - 1) / count) % 1, 0.75, 1)
		local card: HubCards.ItemCard
		card = HubCards.Item(grid, {
			Name = leg.DisplayName,
			Detail = string.format("%.2gx LUCK", leg.LuckMultiplier),
			Accent = accent,
			Icon = "Sneaker",
			IconTint = accent,
			Order = index,
			OnActivated = function()
				local action = HubCards.ShowOffer(card.Button, offer())
				if action == "Buy" then
					fire(Remotes.EventNames.RequestBuyLegUpgrade, leg.Id)
				elseif action == "Equip" then
					fire(Remotes.EventNames.RequestEquipLegUpgrade, leg.Id)
				elseif action == "TooPoor" then
					HubCards.SayTooPoor(leg.Cost)
				end
			end,
		})
		table.insert(entries, { Card = card, Offer = offer })
	end
	return {
		Update = function()
			updateAll(entries)
			-- Point at the next pair to buy
			local isNext = true
			for _, entry in entries do
				local offer = entry.Offer()
				entry.Card.SetRibbon(if isNext and not offer.Owned then "NEXT!" else nil, "Orange")
				if not offer.Owned then
					isNext = false
				end
			end
		end,
	}
end

local function buildRestock(context: HubWindow.PageContext): HubWindow.Page
	local head = UiKit.Card(context.Scroll, UDim2.new(1, 0, 0, 58), nil, nil, "Orange")
	head.LayoutOrder = 1
	Theme.CreateIcon(
		head,
		"Clock",
		UDim2.fromOffset(52, 52),
		UDim2.new(0, 8, 0.5, -2),
		Vector2.new(0, 0.5)
	)
	local clock = UiKit.Text(head, {
		Text = "",
		Size = UDim2.new(1, -80, 1, -12),
		Position = UDim2.fromOffset(68, 4),
		AlignX = Enum.TextXAlignment.Left,
		Max = 25,
	})
	local grid = UiKit.Grid(context.Scroll, HubCards.ItemWidth, HubCards.ItemHeight, GAP, 2)
	local shownCycle = -1
	local entries: { Entry } = {}

	local function readOffers(): { { [string]: any } }
		local snapshot = HubState.Restock
		if snapshot and typeof(snapshot.Offers) == "table" then
			return snapshot.Offers
		end
		return RestockShopConfig.GenerateCycleOffers(
			RestockShopConfig.GetCycleId(HubState.GetServerTime())
		) :: any
	end

	local function findOffer(id: string): { [string]: any }?
		for _, offer in readOffers() do
			if offer.Id == id then
				return offer
			end
		end
		return nil
	end

	local function tick()
		local left = RestockShopConfig.GetSecondsUntilNextRestock(HubState.GetServerTime())
		clock.Text = "NEW STOCK IN " .. UiKit.FormatTime(left)
	end

	local function rebuild()
		UiKit.Clear(grid)
		table.clear(entries)
		for index, first in readOffers() do
			local id = tostring(first.Id)
			local function offer(): HubCards.Offer
				local now = findOffer(id) or first
				return {
					Cost = now.PriceCash,
					Owned = now.AlreadyOwned == true,
					NoEquip = true,
					SoldOut = (now.Remaining or now.MaxStock) <= 0,
				}
			end
			local card: HubCards.ItemCard
			card = HubCards.Item(grid, {
				Name = shortName(first.DisplayName),
				Detail = "",
				Accent = first.AccentColor,
				Icon = if first.ConsumableKind
					then CONSUMABLE_ICONS[first.ConsumableKind] or "Box"
					else nil,
				Order = index,
				OnActivated = function()
					local action = HubCards.ShowOffer(card.Button, offer())
					if action == "Buy" then
						fire(Remotes.EventNames.RequestBuyRestockItem, id)
					elseif action == "TooPoor" then
						HubCards.SayTooPoor(first.PriceCash)
					end
				end,
			})
			if first.EggRarity then
				Portraits.Egg(card.Art, first.EggRarity)
			elseif first.TrailId then
				local trail = ToolConfig.GetTrail(first.TrailId)
				if trail then
					RewardArt.Trail(card.Art, trail)
				end
				card.SetRibbon("-25%", "Red")
			elseif first.IsRareHighlight then
				card.SetRibbon("RARE!", "Purple")
			end
			table.insert(entries, { Card = card, Offer = offer })
		end
	end

	return {
		Tick = tick,
		Update = function()
			tick()
			local snapshot = HubState.Restock
			local cycle = if snapshot and typeof(snapshot.CycleId) == "number"
				then snapshot.CycleId
				else 0
			if cycle ~= shownCycle then
				shownCycle = cycle
				rebuild()
			end
			updateAll(entries)
			for index, offer in readOffers() do
				local entry = entries[index]
				if entry then
					local left = offer.Remaining or offer.MaxStock
					entry.Card.Detail.Text = if offer.AlreadyOwned == true
						then "YOURS"
						elseif left <= 0 then "COME BACK SOON"
						else string.format("%d LEFT", left)
				end
			end
		end,
	}
end

local function buildGear(context: HubWindow.PageContext): HubWindow.Page
	local rows: { { Row: HubCards.RowCard, Offer: () -> HubCards.Offer } } = {}
	local icons: { [string]: string } = { CarrotBat = "Bat", StickyCabbage = "Trap" }
	local words: { [string]: string } = {
		CarrotBat = "Knocks a runner aside and breaks one shield.",
		StickyCabbage = "Throw it on the track. Runners slow down for 2.5 seconds.",
	}
	for index, toolId in { "CarrotBat", "StickyCabbage" } do
		local tool = ToolConfig.GetTool(toolId)
		if not tool then
			continue
		end
		local function offer(): HubCards.Offer
			local profile = HubState.Profile
			return {
				Cost = tool.Cost,
				Owned = profile ~= nil and profile.OwnedTools[tool.Id] == true,
				NoEquip = true,
			}
		end
		local row: HubCards.RowCard
		row = HubCards.Row(context.Scroll, {
			Title = tool.DisplayName,
			Detail = words[toolId] or tool.Description,
			Icon = icons[toolId] or "Box",
			Accent = Theme.Tones.Orange.Bottom,
			Order = index,
			OnActivated = function()
				local action = HubCards.ShowOffer(row.Button, offer())
				if action == "Buy" then
					fire(Remotes.EventNames.RequestBuyGear, { Kind = "Tool", ItemId = tool.Id })
				elseif action == "TooPoor" then
					HubCards.SayTooPoor(tool.Cost)
				end
			end,
		})
		table.insert(rows, { Row = row, Offer = offer })
	end
	return {
		Update = function()
			for _, entry in rows do
				HubCards.ShowOffer(entry.Row.Button, entry.Offer())
			end
		end,
	}
end

local function buildTrails(context: HubWindow.PageContext): HubWindow.Page
	local grid = UiKit.Grid(context.Scroll, HubCards.ItemWidth, HubCards.ItemHeight, GAP, 1)
	local entries: { Entry } = {}
	for index, trail in ToolConfig.Trails do
		local function offer(): HubCards.Offer
			local profile = HubState.Profile
			return {
				Cost = trail.Cost,
				Owned = trail.Cost == 0 or profile ~= nil and profile.OwnedTrails[trail.Id] == true,
				Equipped = profile ~= nil and profile.EquippedTrail == trail.Id,
			}
		end
		local card: HubCards.ItemCard
		card = HubCards.Item(grid, {
			Name = trail.DisplayName,
			Detail = trail.Tag,
			Accent = trail.Color,
			Order = index,
			OnActivated = function()
				local action = HubCards.ShowOffer(card.Button, offer())
				if action == "Buy" then
					fire(Remotes.EventNames.RequestBuyGear, { Kind = "Trail", ItemId = trail.Id })
				elseif action == "Equip" then
					fire(Remotes.EventNames.RequestEquipTrail, trail.Id)
				elseif action == "TooPoor" then
					HubCards.SayTooPoor(trail.Cost)
				end
			end,
		})
		RewardArt.Trail(card.Art, trail)
		table.insert(entries, { Card = card, Offer = offer })
	end
	return {
		Update = function()
			updateAll(entries)
		end,
	}
end

local function buildDances(context: HubWindow.PageContext): HubWindow.Page
	UiKit.Section(context.Scroll, "Dance on the pad at home", 1, "Music")
	local grid = UiKit.Grid(context.Scroll, HubCards.ItemWidth, HubCards.ItemHeight, GAP, 2)
	local entries: { Entry } = {}
	for index, dance in DanceConfig.List do
		local function offer(): HubCards.Offer
			local profile = HubState.Profile
			local owned = if profile then profile.OwnedDances or {} else {}
			local equipped = if profile
				then profile.EquippedDance or DanceConfig.DefaultId
				else DanceConfig.DefaultId
			return {
				Cost = dance.Cost,
				Owned = dance.Cost == 0 or owned[dance.Id] == true,
				Equipped = equipped == dance.Id,
			}
		end
		local card: HubCards.ItemCard
		card = HubCards.Item(grid, {
			Name = dance.DisplayName,
			Detail = dance.Tag,
			Accent = dance.AccentColor,
			Icon = "Music",
			IconTint = dance.AccentColor,
			Order = index,
			OnActivated = function()
				local action = HubCards.ShowOffer(card.Button, offer())
				if action == "Buy" then
					fire(Remotes.EventNames.RequestBuyDance, dance.Id)
				elseif action == "Equip" then
					fire(Remotes.EventNames.RequestEquipDance, dance.Id)
				elseif action == "TooPoor" then
					HubCards.SayTooPoor(dance.Cost)
				end
			end,
		})
		table.insert(entries, { Card = card, Offer = offer })
	end
	return {
		Update = function()
			updateAll(entries)
		end,
	}
end

-- The one-time pack gets a wide banner of its own above everything else
local function buildStarterBanner(parent: Instance, order: number): (Frame, UiKit.Button)
	local banner = UiKit.Card(parent, UDim2.new(1, 0, 0, 160), nil, nil, "Purple", 18)
	banner.Name = "StarterPack"
	banner.LayoutOrder = order
	local art = Instance.new("Frame")
	art.Position = UDim2.fromOffset(6, 6)
	art.Size = UDim2.new(1, -12, 1, -14)
	art.BackgroundTransparency = 1
	art.ClipsDescendants = true
	art.ZIndex = 4
	art.Parent = banner
	local rays = UiKit.Rays(art, Theme.Palette.TextGold, 0.35, UDim2.fromOffset(420, 420))
	rays.Position = UDim2.fromOffset(120, 70)
	UiKit.Spin(rays, 14)
	Portraits.Egg(art, "Brainrot", UDim2.fromOffset(120, 132), UDim2.fromOffset(74, 68))
	Portraits.Egg(art, "Festive", UDim2.fromOffset(120, 132), UDim2.fromOffset(162, 72))
	UiKit.Text(banner, {
		Text = "STARTER PACK",
		Size = UDim2.new(1, -250, 0, 42),
		Position = UDim2.fromOffset(236, 10),
		Color = Theme.Palette.TextGold,
		AlignX = Enum.TextXAlignment.Left,
		Max = 38,
		ZIndex = 7,
	})
	UiKit.Text(banner, {
		Text = "Brainrot Egg, Festive Egg, $2,500 and 15m of 2x Heat",
		Size = UDim2.new(1, -250, 0, 36),
		Position = UDim2.fromOffset(236, 52),
		AlignX = Enum.TextXAlignment.Left,
		Max = 17,
		ZIndex = 7,
	})
	local buy = UiKit.Button(banner, {
		Text = LivePrice.GetText("StarterPack99"),
		Tone = "Lime",
		Size = UDim2.fromOffset(204, 54),
		Position = UDim2.fromOffset(236, 94),
		Max = 26,
		ZIndex = 7,
		OnActivated = function()
			LivePrice.Buy("StarterPack99")
		end,
	})
	LivePrice.Bind(buy, "StarterPack99", { Tone = "Lime" })
	UiKit.Ribbon(banner, "ONE TIME ONLY", "Gold", true)
	return banner, buy
end

local function buildRobux(context: HubWindow.PageContext): HubWindow.Page
	local banner = buildStarterBanner(context.Scroll, 1)
	local passCards: { [string]: HubCards.ItemCard } = {}
	local productCards: { [string]: HubCards.ItemCard } = {}

	local function addCard(
		grid: Frame,
		id: string,
		name: string,
		accent: Color3,
		order: number,
		tag: string,
		isPass: boolean
	): HubCards.ItemCard
		local look = ProductLooks.Get(id) or { Icon = "Sale", Detail = tag }
		local card = HubCards.Item(grid, {
			Name = shortName(name),
			Detail = look.Detail,
			DetailHeight = ROBUX_DETAIL_HEIGHT,
			Accent = accent,
			Icon = look.Icon,
			Order = order,
			OnActivated = function()
				if not (isPass and HubState.OwnsPass(id)) then
					LivePrice.Buy(id)
				end
			end,
		})
		card.Detail.TextColor3 = Color3.new(1, 1, 1)
		if look.Egg then
			Portraits.Egg(card.Art, look.Egg :: any)
		end
		if not isPass then
			LivePrice.Bind(card.Button, id, { Tone = "Lime" })
		end
		return card
	end

	UiKit.Section(context.Scroll, "Yours forever", 2, "Crown")
	local passGrid = UiKit.Grid(context.Scroll, ROBUX_CARD_WIDTH, ROBUX_CARD_HEIGHT, GAP, 3)
	for index, pass in GamepassConfig.List do
		passCards[pass.Id] = addCard(
			passGrid,
			pass.Id,
			pass.DisplayName,
			pass.AccentColor,
			index,
			pass.ShortTag,
			true
		)
	end

	local productSection = UiKit.Section(context.Scroll, "Boosts and packs", 4, "Bolt")
	local productGrid = UiKit.Grid(context.Scroll, ROBUX_CARD_WIDTH, ROBUX_CARD_HEIGHT, GAP, 5)
	for index, product in DevProductConfig.List do
		if product.Id == "StarterPack99" then
			continue
		end
		local card = addCard(
			productGrid,
			product.Id,
			product.DisplayName,
			product.AccentColor,
			index,
			product.ShortTag,
			false
		)
		productCards[product.Id] = card
		if product.Category == "ServerBoost" then
			card.SetRibbon("WHOLE SERVER", "Pink")
		end
	end

	local function refreshPricesAndVisibility()
		local restricted = localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false
		banner.Visible = localPlayer:GetAttribute("StarterPackOwned") ~= true and not restricted
		for id, card in passCards do
			card.Instance.Visible = not (restricted and PaidOddsConfig.IsRandom(id))
			if HubState.OwnsPass(id) then
				card.Button.SetText("OWNED")
				card.Button.SetTone("Grey")
			else
				LivePrice.Show(card.Button, id, "Lime")
			end
		end
		local anyProductVisible = false
		for id, card in productCards do
			local visible = not (restricted and PaidOddsConfig.IsRandom(id))
			card.Instance.Visible = visible
			if visible then
				anyProductVisible = true
			end
		end
		local productSectionRow = productSection.Parent
		if productSectionRow and productSectionRow:IsA("GuiObject") then
			productSectionRow.Visible = anyProductVisible
		end
		productGrid.Visible = anyProductVisible

		local spin5Card = productCards.ExtraSpin5
		if spin5Card then
			local saving = LivePrice.GetSaving("ExtraSpin5", "ExtraSpin1", 5)
			spin5Card.SetRibbon(if saving then string.format("SAVE %d%%", saving) else nil, "Red")
		end
	end

	local stopPrices = LivePrice.Observe(function()
		if context.Scroll.Parent then
			refreshPricesAndVisibility()
		end
	end)
	local attrConn = localPlayer
		:GetAttributeChangedSignal("PaidRandomItemsRestricted")
		:Connect(refreshPricesAndVisibility)
	local ownedConn = localPlayer
		:GetAttributeChangedSignal("StarterPackOwned")
		:Connect(refreshPricesAndVisibility)
	context.Scroll.Destroying:Connect(function()
		stopPrices()
		attrConn:Disconnect()
		ownedConn:Disconnect()
	end)

	return {
		Update = refreshPricesAndVisibility,
	}
end

local ShopWindow = {}

function ShopWindow.Create(): HubWindow.HubWindow
	return HubWindow.Create({
		Name = "PupuShopGui",
		Title = "SHOP",
		Icon = "Cart",
		Tone = "Lime",
		Size = Vector2.new(860, 560),
		ShowCash = true,
		Tabs = {
			{
				Id = "Legs",
				Label = "Boots",
				Icon = "Sneaker",
				Tone = "Cyan",
				Title = "LUCKY BOOTS",
			},
			{ Id = "Restock", Label = "Restock", Icon = "Box", Tone = "Orange" },
			{ Id = "Gear", Label = "Gear", Icon = "Bat", Tone = "Red" },
			{ Id = "Trails", Label = "Trails", Icon = "Dash", Tone = "Purple" },
			{ Id = "Dances", Label = "Dances", Icon = "Music", Tone = "Pink" },
			{ Id = "Robux", Label = "Robux", Icon = "Sale", Tone = "Gold", Title = "ROBUX SHOP" },
		},
	}, {
		Legs = buildBoots,
		Restock = buildRestock,
		Gear = buildGear,
		Trails = buildTrails,
		Dances = buildDances,
		Robux = buildRobux,
	})
end

return table.freeze(ShopWindow)
