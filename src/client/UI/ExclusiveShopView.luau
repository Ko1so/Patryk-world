--!strict
-- [DEV 3] M17-04: Exclusive Pets and server events for Robux (Order = 70).
-- Unrestricted players see the Exclusive Egg with every pet and its real chance. Players who may not
-- be offered paid random items see fixed bundles instead, and no luck events.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DevProductConfig = require(ConfigFolder:WaitForChild("DevProductConfig") :: ModuleScript)
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local GlobalEventConfig = require(ConfigFolder:WaitForChild("GlobalEventConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local RewardConfig = require(ConfigFolder:WaitForChild("RewardConfig") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local HubCards = require(script.Parent:WaitForChild("Hub"):WaitForChild("HubCards") :: ModuleScript)
local Portraits = require(script.Parent:WaitForChild("Portraits") :: ModuleScript)
local RewardArt = require(script.Parent:WaitForChild("RewardArt") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)
local WindowKit = require(script.Parent:WaitForChild("WindowKit") :: ModuleScript)

local EGG_IDS = { "ExclusiveEgg1", "ExclusiveEgg3", "ExclusiveEgg10" }
local DIRECT_IDS = { "ExclusiveDirect1", "ExclusiveDirect2", "ExclusiveDirect3" }
local SERVER_EVENTS = {
	{ ProductId = "TriggerPhonkFever10m", EventId = GlobalEventConfig.BrainrotId, Icon = "Music" },
	{ ProductId = "TriggerMeteorShower10m", EventId = GlobalEventConfig.MeteorId, Icon = "Rocket" },
}
local GAP = 12
local PET_CARD_WIDTH = 136
local PET_CARD_HEIGHT = 176
local BUY_CARD_WIDTH = 200
local BUY_CARD_HEIGHT = 196
local BUNDLE_CARD_HEIGHT = 300

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local window: WindowKit.Window? = nil
local page: ScrollingFrame? = nil

local ExclusiveShopView = {
	Order = 70,
}

local function buy(id: string)
	Remotes.GetEvent(Remotes.EventNames.RequestPromptDevProduct):FireServer(id)
end

local function getColor(pet: RewardConfig.ExclusivePetDef): Color3
	local egg = EggConfig.GetByRarity(pet.Rarity)
	return if egg then egg.BeaconColor else Theme.Tones.Pink.Bottom
end

local function buildPetCard(
	parent: Instance,
	pet: RewardConfig.ExclusivePetDef,
	percent: number,
	order: number
)
	local color = getColor(pet)
	local card = UiKit.Card(parent, UDim2.fromScale(1, 1))
	card.Name = "Pet"
	card.LayoutOrder = order
	local gradient = card:FindFirstChildOfClass("UIGradient") :: UIGradient
	gradient.Color = ColorSequence.new(
		color:Lerp(Theme.Palette.WindowBottom, 0.25),
		color:Lerp(Theme.Palette.WindowBottom, 0.75)
	)
	local art = Instance.new("Frame")
	art.Position = UDim2.fromOffset(4, 6)
	art.Size = UDim2.new(1, -8, 0, 92)
	art.BackgroundTransparency = 1
	art.ZIndex = 5
	art.Parent = card
	RewardArt.ExclusivePet(art, pet)
	UiKit.Text(card, {
		Text = string.format("%d%%", percent),
		Size = UDim2.fromOffset(64, 26),
		Position = UDim2.fromOffset(8, 6),
		Color = Theme.Palette.TextGold,
		AlignX = Enum.TextXAlignment.Left,
		Max = 23,
		ZIndex = 8,
	})
	UiKit.Text(card, {
		Text = pet.Name,
		Size = UDim2.new(1, -12, 0, 36),
		Position = UDim2.fromOffset(6, 98),
		Max = 16,
	})
	UiKit.Text(card, {
		Text = PetMutationConfig.FormatCash(pet.CashPerSec) .. "/s",
		Size = UDim2.new(1, -12, 0, 24),
		Position = UDim2.fromOffset(6, 136),
		Color = Theme.Palette.CashNeonGreen,
		Max = 19,
	})
end

local function buildEggPage(parent: ScrollingFrame)
	UiKit.Section(parent, "Every Exclusive Egg hatches one of these", 1, "Egg")
	local pets = UiKit.Grid(parent, PET_CARD_WIDTH, PET_CARD_HEIGHT, GAP, 2)
	for index, entry in RewardConfig.ExclusiveEggOdds do
		local pet = RewardConfig.GetExclusivePet(entry.PetId)
		if pet then
			buildPetCard(pets, pet, entry.Percent, index)
		end
	end

	local eggs = UiKit.Grid(parent, BUY_CARD_WIDTH, BUY_CARD_HEIGHT, GAP, 3)
	for index, id in EGG_IDS do
		local def = DevProductConfig.GetById(id)
		if not def then
			continue
		end
		local count = RewardConfig.EggCountByProduct[id] or 1
		local card = HubCards.Item(eggs, {
			Name = if count == 1 then "1 EGG" else string.format("%d EGGS", count),
			Detail = if count == 1 then "Hatches right away" else "All hatch right away",
			Accent = def.AccentColor,
			Order = index,
			OnActivated = function()
				buy(def.Id)
			end,
		})
		local shown = math.min(count, 3)
		for slot = 1, shown do
			Portraits.Egg(
				card.Art,
				"Cosmic",
				UDim2.fromScale(0.6, 1),
				UDim2.fromScale(0.5 + (slot - (shown + 1) / 2) * 0.26, 0.5)
			)
		end
		card.Button.SetText(UiKit.Robux(def.RobuxPrice))
		card.Button.SetTone("Gold")
	end

	UiKit.Section(parent, "Start an event for the whole server", 4, "Friends")
	for index, entry in SERVER_EVENTS do
		local def = DevProductConfig.GetById(entry.ProductId)
		local event = GlobalEventConfig.GetById(entry.EventId)
		if def and event then
			local row = HubCards.Row(parent, {
				Title = event.DisplayName,
				Detail = string.format(
					"+%d%% egg luck for everyone here, %d minutes",
					math.round(event.LuckBonus * 100),
					GlobalEventConfig.SponsoredDurationSeconds // 60
				),
				Icon = entry.Icon,
				Accent = def.AccentColor,
				Order = 4 + index,
				OnActivated = function()
					buy(def.Id)
				end,
			})
			row.Button.SetText(UiKit.Robux(def.RobuxPrice))
			row.Button.SetTone("Gold")
		end
	end
end

local function buildBundlePage(parent: ScrollingFrame)
	UiKit.Section(parent, "What you see is exactly what you get", 1, "Check")
	local grid = UiKit.Grid(parent, BUY_CARD_WIDTH, BUNDLE_CARD_HEIGHT, GAP, 2)
	for index, id in DIRECT_IDS do
		local def = DevProductConfig.GetById(id)
		local rewards = RewardConfig.ProductRewards[id]
		if not def or not rewards then
			continue
		end
		local names: { string } = {}
		local cash = 0
		for _, reward in rewards do
			local pet = RewardConfig.GetExclusivePet(reward.ItemId or "")
			if pet then
				table.insert(names, pet.Name)
				cash += pet.CashPerSec
			end
		end
		local card = HubCards.Item(grid, {
			Name = PetMutationConfig.FormatCash(cash) .. "/s",
			Detail = table.concat(names, "\n"),
			DetailHeight = 62,
			Accent = def.AccentColor,
			Order = index,
			OnActivated = function()
				buy(def.Id)
			end,
		})
		card.Name.TextColor3 = Theme.Palette.CashNeonGreen
		card.Detail.TextColor3 = Color3.new(1, 1, 1)
		for slot, reward in rewards do
			local holder = Instance.new("Frame")
			holder.AnchorPoint = Vector2.new(0.5, 0.5)
			holder.Position =
				UDim2.fromScale(0.5 + (slot - (#rewards + 1) / 2) * 0.27, 0.5 + (slot % 2) * 0.05)
			holder.Size = UDim2.fromScale(0.66, 0.9)
			holder.BackgroundTransparency = 1
			holder.ZIndex = 5 + #rewards - slot
			holder.Parent = card.Art
			RewardArt.Draw(holder, reward)
		end
		card.Button.SetText(UiKit.Robux(def.RobuxPrice))
		card.Button.SetTone("Gold")
	end
end

local function rebuild()
	local parent = page
	if not parent then
		return
	end
	UiKit.Clear(parent)
	if localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false then
		buildBundlePage(parent)
	else
		buildEggPage(parent)
	end
end

function ExclusiveShopView.Open()
	if window then
		window.SetOpen(true)
	end
end

function ExclusiveShopView.Init()
	local created = WindowKit.Create({
		Name = "PupuExclusiveShopGui",
		Title = "EXCLUSIVE PETS",
		Icon = "Crown",
		Tone = "Pink",
		Size = Vector2.new(800, 590),
	})
	window = created
	janitor:Add(created.Gui)
	local scroll = UiKit.Scroll(created.Content, UDim2.fromScale(1, 1))
	UiKit.List(scroll, GAP)
	page = scroll
	created.OnOpenChanged(function(open)
		if open then
			rebuild()
		end
	end)
end

function ExclusiveShopView.Start()
	janitor:Add(
		localPlayer:GetAttributeChangedSignal("PaidRandomItemsRestricted"):Connect(function()
			if window and window.IsOpen() then
				rebuild()
			end
		end)
	)
end

function ExclusiveShopView.Cleanup()
	janitor:Cleanup()
end

return table.freeze(ExclusiveShopView)
