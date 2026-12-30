--!strict
-- M17-03: the HOME window: the cash collector, the incubators and the player level.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local PlayerLevelConfig = require(ConfigFolder:WaitForChild("PlayerLevelConfig") :: ModuleScript)
local RebirthConfig = require(ConfigFolder:WaitForChild("RebirthConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)

local UIFolder = script.Parent.Parent
local HubCards = require(script.Parent:WaitForChild("HubCards") :: ModuleScript)
local HubState = require(script.Parent:WaitForChild("HubState") :: ModuleScript)
local HubWindow = require(script.Parent:WaitForChild("HubWindow") :: ModuleScript)
local Portraits = require(UIFolder:WaitForChild("Portraits") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)
local Toasts = require(UIFolder:WaitForChild("Toasts") :: ModuleScript)
local UiKit = require(UIFolder:WaitForChild("UiKit") :: ModuleScript)

local GAP = 12
local INCUBATOR_COUNT = 6
local INCUBATOR_WIDTH = 210
local XP_CARD_WIDTH = 120
local EMPTY_COLOR = Color3.fromRGB(96, 116, 200)
local LOCKED_COLOR = Color3.fromRGB(84, 92, 124)

local localPlayer = Players.LocalPlayer

local HomeWindow = {}

local function countEggsInBag(): number
	local profile = HubState.Profile
	local count = 0
	if profile then
		for _, amount in profile.EggInventory do
			count += amount
		end
	end
	return count
end

local function buildHome(context: HubWindow.PageContext): HubWindow.Page
	local collector = HubCards.Row(context.Scroll, {
		Title = "",
		Detail = "",
		Icon = "Cash",
		Accent = Theme.Tones.Lime.Bottom,
		Order = 1,
		OnActivated = function()
			Remotes.GetEvent(Remotes.EventNames.RequestCollectCash):FireServer()
		end,
	})
	collector.Title.TextColor3 = Theme.Palette.CashNeonGreen
	UiKit.Section(context.Scroll, "Incubators", 2, "Egg")
	local grid = UiKit.Grid(context.Scroll, INCUBATOR_WIDTH, HubCards.ItemHeight, GAP, 3)

	type Slot = { Card: HubCards.ItemCard, Shown: string }
	local slots: { Slot } = {}

	local function getState(slot: number): (string, number)
		local profile = HubState.Profile
		if not profile then
			return "Locked", 0
		end
		if slot > (profile.UnlockedIncubators or RebirthConfig.BaseIncubators) then
			return "Locked", 0
		end
		local incubator = profile.Incubators[slot]
		if not incubator or not incubator.Rarity then
			return "Empty", 0
		end
		return incubator.Rarity,
			math.max(0, math.ceil(incubator.FinishesAt - HubState.GetServerTime()))
	end

	for slot = 1, INCUBATOR_COUNT do
		local card = HubCards.Item(grid, {
			Name = "",
			Detail = "",
			Accent = EMPTY_COLOR,
			Order = slot,
			OnActivated = function()
				local profile = HubState.Profile
				local state, left = getState(slot)
				if not profile then
					return
				elseif state == "Locked" then
					local cost = GameConfig.IncubatorSlotCosts[slot]
					local nextSlot = (profile.UnlockedIncubators or RebirthConfig.BaseIncubators)
						+ 1
					if slot ~= nextSlot then
						Toasts.Error("Open the incubator before this one first!")
					elseif cost and profile.Cash < cost then
						HubCards.SayTooPoor(cost)
					elseif cost then
						Remotes.GetEvent(Remotes.EventNames.BuyIncubatorSlot):FireServer(slot)
					end
				elseif state == "Empty" then
					if countEggsInBag() == 0 then
						Toasts.Error("No eggs in your bag. Go grab one!")
					else
						Remotes.GetEvent(Remotes.EventNames.RequestPlaceEggInIncubator)
							:FireServer({ SlotIndex = slot })
					end
				elseif left <= 0 then
					Remotes.GetEvent(Remotes.EventNames.RequestClaimIncubator):FireServer(slot)
				end
			end,
		})
		slots[slot] = { Card = card, Shown = "" }
	end

	local function update()
		local profile = HubState.Profile
		if not profile then
			return
		end
		local rate, petCount = HubState.GetIncome()
		local isAuto = HubState.OwnsPass("InstantHatch")
		collector.Title.Text = if isAuto
			then "Auto collect is on"
			else PetMutationConfig.FormatCash(profile.StoredCollectorCash)
		collector.Detail.Text = string.format(
			"%d %s earn %s every second",
			petCount,
			if petCount == 1 then "pet" else "pets",
			PetMutationConfig.FormatCash(rate)
		)
		collector.Button.SetText(if isAuto then "AUTO" else "COLLECT")
		collector.Button.SetTone(
			if isAuto then "Grey" elseif profile.StoredCollectorCash >= 1 then "Lime" else "Grey"
		)

		for slot, entry in slots do
			local state, left = getState(slot)
			local card = entry.Card
			if entry.Shown ~= state then
				entry.Shown = state
				for _, child in card.Art:GetChildren() do
					if child.Name ~= "Rays" then
						child:Destroy()
					end
				end
				if state == "Locked" or state == "Empty" then
					Theme.CreateIcon(
						card.Art,
						if state == "Locked" then "Lock" else "Plus",
						UDim2.fromOffset(74, 74),
						UDim2.fromScale(0.5, 0.5),
						Vector2.new(0.5, 0.5)
					)
					card.SetAccent(if state == "Locked" then LOCKED_COLOR else EMPTY_COLOR)
				else
					Portraits.Egg(card.Art, state :: any)
					local def = EggConfig.GetByRarity(state)
					card.SetAccent(if def then def.BeaconColor else EMPTY_COLOR)
				end
			end
			if state == "Locked" then
				local cost = GameConfig.IncubatorSlotCosts[slot] or 0
				card.Name.Text = string.format("Incubator %d", slot)
				card.Detail.Text = "HATCH MORE AT ONCE"
				card.Button.SetText(PetMutationConfig.FormatCash(cost))
				card.Button.SetTone(if profile.Cash >= cost then "Lime" else "Red")
			elseif state == "Empty" then
				local eggs = countEggsInBag()
				card.Name.Text = "Empty"
				card.Detail.Text =
					string.format("%d %s IN BAG", eggs, if eggs == 1 then "EGG" else "EGGS")
				card.Button.SetText("PLACE EGG")
				card.Button.SetTone(if eggs > 0 then "Cyan" else "Grey")
			else
				local def = EggConfig.GetByRarity(state)
				card.Name.Text = if def then def.DisplayName else state
				card.Detail.Text = if left > 0 then "HATCHING..." else "READY!"
				card.Button.SetText(if left > 0 then UiKit.FormatTime(left) else "HATCH!")
				card.Button.SetTone(if left > 0 then "Grey" else "Lime")
			end
		end
	end
	return { Update = update, Tick = update }
end

local function buildLevel(context: HubWindow.PageContext): HubWindow.Page
	local card = UiKit.Card(context.Scroll, UDim2.new(1, 0, 0, 150), nil, nil, "Blue", 18)
	card.LayoutOrder = 1
	local star = Theme.CreateIcon(
		card,
		"Star",
		UDim2.fromOffset(132, 132),
		UDim2.new(0, 12, 0.5, -3),
		Vector2.new(0, 0.5)
	)
	local number = UiKit.Text(star, {
		Text = "",
		Size = UDim2.fromScale(0.5, 0.36),
		Position = UDim2.fromScale(0.5, 0.55),
		Anchor = Vector2.new(0.5, 0.5),
		Max = 40,
		ZIndex = 7,
	})
	local tierLabel = UiKit.Text(card, {
		Text = "",
		Size = UDim2.new(1, -176, 0, 34),
		Position = UDim2.fromOffset(158, 14),
		AlignX = Enum.TextXAlignment.Left,
		Max = 28,
	})
	local bar = UiKit.Bar(card, UDim2.new(1, -176, 0, 34), UDim2.fromOffset(158, 56), "Lime", 19)
	local bonusLabel = UiKit.Text(card, {
		Text = "",
		Size = UDim2.new(1, -176, 0, 26),
		Position = UDim2.fromOffset(158, 102),
		Color = Theme.Palette.TextGold,
		AlignX = Enum.TextXAlignment.Left,
		Max = 19,
	})

	UiKit.Section(context.Scroll, "How to get XP", 2, "Info")
	local grid = UiKit.Grid(context.Scroll, XP_CARD_WIDTH, 128, GAP, 3)
	local rewards = PlayerLevelConfig.XPRewards
	local sources: { { Icon: string, Label: string, XP: string } } = {
		{
			Icon = "Flag",
			Label = "Finish a run",
			XP = string.format("%d+", rewards.HeistExtracted),
		},
		{ Icon = "Hand", Label = "Steal an egg", XP = tostring(rewards.EggStolen) },
		{ Icon = "Quest", Label = "Daily quest", XP = tostring(rewards.DailyQuest) },
		{ Icon = "Egg", Label = "Hatch a pet", XP = tostring(rewards.PetHatched) },
		{ Icon = "Cabbage", Label = "Cabbage", XP = tostring(rewards.Kapustochka) },
	}
	for index, source in sources do
		local item = UiKit.Card(grid, UDim2.fromScale(1, 1))
		item.LayoutOrder = index
		Theme.CreateIcon(
			item,
			source.Icon,
			UDim2.fromOffset(62, 62),
			UDim2.new(0.5, 0, 0, 6),
			Vector2.new(0.5, 0)
		)
		UiKit.Text(item, {
			Text = source.Label,
			Size = UDim2.new(1, -12, 0, 22),
			Position = UDim2.fromOffset(6, 68),
			Max = 16,
		})
		UiKit.Text(item, {
			Text = source.XP .. " XP",
			Size = UDim2.new(1, -12, 0, 22),
			Position = UDim2.fromOffset(6, 92),
			Color = Theme.Palette.CashNeonGreen,
			Max = 18,
		})
	end
	return {
		Update = function()
			local profile = HubState.Profile
			if not profile then
				return
			end
			local level = profile.PlayerLevel or 1
			local xpAttribute = localPlayer:GetAttribute("PlayerXP")
			local xp = if typeof(xpAttribute) == "number"
				then xpAttribute
				else profile.PlayerXP or 0
			local tier = PlayerLevelConfig.GetPlotTier(level, profile.Rebirths or 0)
			local bonus = PlayerLevelConfig.GetJumpBonus(level)
			number.Text = tostring(level)
			tierLabel.Text = tier.DisplayName
			tierLabel.TextColor3 = tier.AccentColor:Lerp(Color3.new(1, 1, 1), 0.3)
			if level >= PlayerLevelConfig.MaxLevel then
				bar.Set(1, "MAX LEVEL")
			else
				local need = PlayerLevelConfig.GetXPToNext(level)
				bar.Set(xp / need, string.format("%d / %d XP", xp, need))
			end
			bonusLabel.Text = string.format(
				"Jump +%d m and %.2fx power",
				bonus.AltitudeFlatBonus,
				bonus.JumpPowerMultiplier
			)
		end,
	}
end

-- Eggs that can be hatched right now
function HomeWindow.CountReady(): number
	local profile = HubState.Profile
	if not profile then
		return 0
	end
	local now = HubState.GetServerTime()
	local ready = 0
	for _, incubator in profile.Incubators do
		if incubator.Rarity and incubator.FinishesAt <= now then
			ready += 1
		end
	end
	return ready
end

function HomeWindow.Create(): HubWindow.HubWindow
	return HubWindow.Create({
		Name = "PupuHomeGui",
		Title = "HOME",
		Icon = "House",
		Tone = "Orange",
		Size = Vector2.new(820, 560),
		ShowCash = true,
		Tabs = {
			{ Id = "Home", Label = "Home", Icon = "House", Tone = "Orange" },
			{ Id = "Level", Label = "Level", Icon = "Star", Tone = "Blue", Title = "YOUR LEVEL" },
		},
	}, {
		Home = buildHome,
		Level = buildLevel,
	})
end

return table.freeze(HomeWindow)
