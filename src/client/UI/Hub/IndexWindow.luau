--!strict
-- M17-03: the INDEX window: every egg, every pet (black shapes until found) and the collection rewards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local SkyBiomeConfig = require(ConfigFolder:WaitForChild("SkyBiomeConfig") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)

local UIFolder = script.Parent.Parent
local HubCards = require(script.Parent:WaitForChild("HubCards") :: ModuleScript)
local HubState = require(script.Parent:WaitForChild("HubState") :: ModuleScript)
local HubWindow = require(script.Parent:WaitForChild("HubWindow") :: ModuleScript)
local Portraits = require(UIFolder:WaitForChild("Portraits") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)
local Toasts = require(UIFolder:WaitForChild("Toasts") :: ModuleScript)
local UiKit = require(UIFolder:WaitForChild("UiKit") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity

local GAP = 12
local PET_WIDTH = 110
local PET_HEIGHT = 132

local IndexWindow = {}

local function isPetFound(petName: string): boolean
	local profile = HubState.Profile
	return profile ~= nil and profile.DiscoveredPetNames[petName] == true
end

local function countFound(petNames: { string }): number
	local count = 0
	for _, petName in petNames do
		if isPetFound(petName) then
			count += 1
		end
	end
	return count
end

-- The button text of an egg that only a jump gives, and what a tap on it says
local function describeHeights(rarity: EggRarity, eggName: string): (string, string)
	local sureY, chanceY = SkyBiomeConfig.GetEggHeights(rarity)
	if not sureY then
		return `{chanceY} m`, `Try your luck from {chanceY} m to find the {eggName}!`
	elseif not chanceY then
		return `{sureY} m`, `Jump to {sureY} m to find the {eggName}!`
	end
	return `{sureY} m`,
		`Jump to {sureY} m to find the {eggName}, or try your luck from {chanceY} m!`
end

local function buildEggs(context: HubWindow.PageContext): HubWindow.Page
	local grid = UiKit.Grid(context.Scroll, HubCards.ItemWidth, HubCards.ItemHeight, GAP, 1)
	local updates: { () -> () } = {}
	for index, rarity in EggConfig.Order do
		local def = EggConfig.GetByRarity(rarity)
		if not def then
			continue
		end
		local price = if EggConfig.IsShopPurchasable(rarity) then def.ShopPrice else nil
		local height, hint = describeHeights(rarity, def.DisplayName)
		local card = HubCards.Item(grid, {
			Name = def.DisplayName,
			Detail = "",
			Accent = def.BeaconColor,
			Order = index,
			OnActivated = function()
				if not price then
					Toasts.Show(hint, def.BeaconColor)
				elseif HubState.GetCash() < price then
					HubCards.SayTooPoor(price)
				else
					Remotes.GetEvent(Remotes.EventNames.RequestBuyEgg):FireServer(rarity)
				end
			end,
		})
		context.Lazy.Add(card.Instance, function()
			Portraits.Egg(card.Art, rarity)
		end)
		table.insert(updates, function()
			local found = countFound(def.PetNames)
			card.Detail.Text = string.format("%d/%d PETS", found, #def.PetNames)
			if price then
				HubCards.ShowOffer(card.Button, { Cost = price })
			else
				card.Button.SetText(height)
				card.Button.SetTone("Purple")
			end
			local profile = HubState.Profile
			local bag = if profile then profile.EggInventory[rarity] or 0 else 0
			card.SetRibbon(
				if found == #def.PetNames
					then "ALL FOUND!"
					elseif bag > 0 then string.format("%d IN BAG", bag)
					else nil,
				if found == #def.PetNames then "Lime" else "Cyan"
			)
		end)
	end
	return {
		Update = function()
			for _, update in updates do
				update()
			end
		end,
	}
end

local function buildPets(context: HubWindow.PageContext): HubWindow.Page
	local progress = UiKit.Bar(context.Scroll, UDim2.new(1, 0, 0, 36), nil, "Cyan", 21)
	progress.Instance.LayoutOrder = 1

	type Shown = { Card: Frame, Name: TextLabel, Art: Frame, Found: boolean? }
	local shown: { [string]: Shown } = {}
	local headings: { () -> () } = {}
	for index, rarity in EggConfig.Order do
		local def = EggConfig.GetByRarity(rarity)
		if not def then
			continue
		end
		local heading = UiKit.Section(context.Scroll, def.DisplayName, index * 2, "Egg")
		heading.TextColor3 = def.BeaconColor:Lerp(Color3.new(1, 1, 1), 0.25)
		table.insert(headings, function()
			heading.Text =
				string.format("%s  %d/%d", def.DisplayName, countFound(def.PetNames), #def.PetNames)
		end)
		local grid = UiKit.Grid(context.Scroll, PET_WIDTH, PET_HEIGHT, GAP, index * 2 + 1)
		for petIndex, petName in def.PetNames do
			local card = UiKit.Card(grid, UDim2.fromScale(1, 1))
			card.LayoutOrder = petIndex
			local art = Instance.new("Frame")
			art.Name = "Art"
			art.Position = UDim2.fromOffset(4, 4)
			art.Size = UDim2.new(1, -8, 1, -52)
			art.BackgroundTransparency = 1
			art.ZIndex = 5
			art.Parent = card
			local name = UiKit.Text(card, {
				Text = "???",
				Size = UDim2.new(1, -10, 0, 26),
				Position = UDim2.new(0, 5, 1, -50),
				Max = 14,
				ZIndex = 7,
			})
			UiKit.Text(card, {
				Text = SkyBiomeConfig.FormatOneIn(EggConfig.GetPetChance(petName) or 0),
				Size = UDim2.new(1, -10, 0, 16),
				Position = UDim2.new(0, 5, 1, -25),
				Color = Theme.Palette.TextGold,
				Max = 13,
				ZIndex = 7,
			})
			shown[petName] = { Card = card, Name = name, Art = art }
		end
	end

	return {
		Update = function()
			local profile = HubState.Profile
			if not profile then
				return
			end
			local found = HubState.CountDiscoveredPets(profile)
			progress.Set(
				found / EggConfig.TotalPetCount,
				string.format("%d / %d PETS FOUND", found, EggConfig.TotalPetCount)
			)
			for _, updateHeading in headings do
				updateHeading()
			end
			for petName, entry in shown do
				local isFound = isPetFound(petName)
				if entry.Found == isFound then
					continue
				end
				entry.Found = isFound
				entry.Name.Text = if isFound then petName else "???"
				local rarity = EggConfig.GetRarityForPetName(petName) or "Common"
				local def = EggConfig.GetByRarity(rarity)
				local gradient = entry.Card:FindFirstChildOfClass("UIGradient")
				if isFound and def and gradient then
					gradient.Color = ColorSequence.new(
						def.BeaconColor:Lerp(Theme.Palette.WindowBottom, 0.28),
						def.BeaconColor:Lerp(Theme.Palette.WindowBottom, 0.74)
					)
				end
				UiKit.Clear(entry.Art)
				context.Lazy.Add(entry.Card, function()
					Portraits.Pet(entry.Art, {
						Name = petName,
						Rarity = rarity,
						Hidden = not isFound,
					})
				end)
			end
		end,
	}
end

local function buildRewards(context: HubWindow.PageContext): HubWindow.Page
	local updates: { () -> () } = {}
	for index, milestone in EggConfig.IndexMilestones do
		local icon = if milestone.PermanentDoubleHeat
			then "Crown"
			elseif milestone.ExtraPetSlots > 0 then "Paw"
			elseif milestone.CashMultiplierBonus > 0 then "Cash"
			else "Clover"
		local row = HubCards.Row(context.Scroll, {
			Title = milestone.RewardSummary,
			Detail = string.format("Find %d pets", milestone.RequiredCount),
			Icon = icon,
			Accent = milestone.AccentColor,
			BarTone = "Lime",
			Order = index,
			OnActivated = function()
				Remotes.GetEvent(Remotes.EventNames.RequestClaimIndexMilestone)
					:FireServer(milestone.Id)
			end,
		})
		table.insert(updates, function()
			local profile = HubState.Profile
			if not profile then
				return
			end
			local found = HubState.CountDiscoveredPets(profile)
			local claimed = (profile.ClaimedIndexMilestones or {})[milestone.Id] == true
			local isReady = found >= milestone.RequiredCount and not claimed
			if row.Bar then
				row.Bar.Set(
					found / milestone.RequiredCount,
					string.format(
						"%d / %d",
						math.min(found, milestone.RequiredCount),
						milestone.RequiredCount
					)
				)
			end
			row.Button.SetText(if claimed then "CLAIMED" elseif isReady then "CLAIM!" else "LOCKED")
			row.Button.SetEnabled(isReady)
			row.Instance.LayoutOrder = if claimed then 100 + index else index
		end)
	end
	return {
		Update = function()
			for _, update in updates do
				update()
			end
		end,
	}
end

-- How many collection rewards are waiting
function IndexWindow.CountReady(): number
	local profile = HubState.Profile
	if not profile then
		return 0
	end
	local found = HubState.CountDiscoveredPets(profile)
	local claimed = profile.ClaimedIndexMilestones or {}
	local ready = 0
	for _, milestone in EggConfig.IndexMilestones do
		if found >= milestone.RequiredCount and claimed[milestone.Id] ~= true then
			ready += 1
		end
	end
	return ready
end

function IndexWindow.Create(): HubWindow.HubWindow
	local hub = HubWindow.Create({
		Name = "PupuIndexGui",
		Title = "INDEX",
		Icon = "Book",
		Tone = "Cyan",
		Size = Vector2.new(860, 560),
		ShowCash = true,
		Tabs = {
			{ Id = "Eggs", Label = "Eggs", Icon = "Egg", Tone = "Cyan" },
			{ Id = "Pets", Label = "Pets", Icon = "Book", Tone = "Blue", Title = "PET INDEX" },
			{ Id = "Rewards", Label = "Rewards", Icon = "Trophy", Tone = "Gold" },
		},
	}, {
		Eggs = buildEggs,
		Pets = buildPets,
		Rewards = buildRewards,
	})
	HubState.Observe(function()
		local ready = IndexWindow.CountReady()
		hub.Window.SetTabBadge("Rewards", if ready > 0 then tostring(ready) else nil)
	end)
	return hub
end

return table.freeze(IndexWindow)
