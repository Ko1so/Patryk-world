--!strict
-- [DEV 3] Exclusive Pets and server-event triggers (Order = 70).
-- Unrestricted players see the Exclusive Egg with its full odds table. Players who may not be
-- offered paid random items see fixed Direct Purchase bundles instead, and no luck events.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DevProductConfig = require(ConfigFolder:WaitForChild("DevProductConfig") :: ModuleScript)
local PaidOddsConfig = require(ConfigFolder:WaitForChild("PaidOddsConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local RewardConfig = require(ConfigFolder:WaitForChild("RewardConfig") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)
local MonetizationUi = require(script.Parent:WaitForChild("MonetizationUi") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

local EGG_IDS = { "ExclusiveEgg1", "ExclusiveEgg3", "ExclusiveEgg10" }
local DIRECT_IDS = { "ExclusiveDirect1", "ExclusiveDirect2", "ExclusiveDirect3" }
local EVENT_IDS = { "TriggerPhonkFever10m", "TriggerMeteorShower10m" }
local SOFT = Color3.fromRGB(214, 226, 244)

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local modal: MonetizationUi.Modal? = nil

local ExclusiveShopView = {
	Order = 70,
}

local function buy(id: string)
	Remotes.GetEvent(Remotes.EventNames.RequestPromptDevProduct):FireServer(id)
end

local function productCard(
	parent: Instance,
	def: DevProductConfig.DevProductDef,
	detail: string,
	size: UDim2,
	position: UDim2
)
	local card = MonetizationUi.Card(parent, size, def.AccentColor)
	card.Position = position
	MonetizationUi.Label(card, {
		Text = def.DisplayName,
		Size = UDim2.new(1, -16, 0, 30),
		Position = UDim2.fromOffset(8, 8),
		Color = def.AccentColor,
	})
	MonetizationUi.Label(card, {
		Text = detail,
		Size = UDim2.new(1, -20, 1, -106),
		Position = UDim2.fromOffset(10, 42),
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		Outline = 0,
		Color = SOFT,
	})
	MonetizationUi.Button(card, {
		Text = string.format("R$ %d", def.RobuxPrice),
		Tone = "Lime",
		Size = UDim2.new(1, -20, 0, 52),
		Position = UDim2.new(0, 10, 1, -60),
		OnActivated = function()
			buy(def.Id)
		end,
	})
end

local function thirds(index: number, height: number, y: number): (UDim2, UDim2)
	return UDim2.new(1 / 3, -10, 0, height), UDim2.new((index - 1) / 3, 5, 0, y)
end

local function rebuild()
	local window = modal
	if not window then
		return
	end
	local body = window.Body
	MonetizationUi.Clear(body)

	if localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false then
		window.TitleLabel.Text = "EXCLUSIVE PET BUNDLES"
		MonetizationUi.Label(body, {
			Text = "What you see is exactly what you get.",
			Size = UDim2.new(1, 0, 0, 28),
			Color = SOFT,
		})
		for index, id in DIRECT_IDS do
			local def = DevProductConfig.GetById(id)
			if def then
				local lines: { string } = {}
				for _, reward in RewardConfig.ProductRewards[id] do
					local pet = RewardConfig.GetExclusivePet(reward.ItemId or "")
					if pet then
						table.insert(
							lines,
							string.format(
								"%s\n+$%d/s · %d kg",
								pet.Name,
								pet.CashPerSec,
								pet.WeightKg
							)
						)
					end
				end
				local size, position = thirds(index, 420, 40)
				productCard(body, def, table.concat(lines, "\n\n"), size, position)
			end
		end
		return
	end

	window.TitleLabel.Text = "EXCLUSIVE EGG & SERVER EVENTS"
	local odds = MonetizationUi.Card(body, UDim2.new(1, -10, 0, 150), Theme.Palette.PinkTop)
	odds.Position = UDim2.fromOffset(5, 4)
	MonetizationUi.Label(odds, {
		Text = "EVERY EXCLUSIVE EGG HATCHES ONE OF:",
		Size = UDim2.new(1, -20, 0, 24),
		Position = UDim2.fromOffset(10, 6),
		Color = Theme.Palette.PinkTop,
	})
	for index, entry in RewardConfig.ExclusiveEggOdds do
		local pet = RewardConfig.GetExclusivePet(entry.PetId)
		if pet then
			MonetizationUi.Label(odds, {
				Text = string.format("%s · +$%d/s", pet.Name, pet.CashPerSec),
				Size = UDim2.new(0.72, 0, 0, 21),
				Position = UDim2.fromOffset(16, 14 + index * 22),
				AlignX = Enum.TextXAlignment.Left,
				TextSize = 17,
			})
			MonetizationUi.Label(odds, {
				Text = string.format("%d%%", entry.Percent),
				Size = UDim2.new(0.2, 0, 0, 21),
				Position = UDim2.new(0.8, -16, 0, 14 + index * 22),
				AlignX = Enum.TextXAlignment.Right,
				Color = Color3.fromRGB(255, 226, 84),
				TextSize = 17,
			})
		end
	end
	for index, id in EGG_IDS do
		local def = DevProductConfig.GetById(id)
		if def then
			local size, position = thirds(index, 142, 162)
			productCard(body, def, def.Description, size, position)
		end
	end
	for index, id in EVENT_IDS do
		local def = DevProductConfig.GetById(id)
		if def and PaidOddsConfig.IsRandom(id) then
			productCard(
				body,
				def,
				def.Description .. " Your giant avatar floats over the plaza!",
				UDim2.new(0.5, -10, 0, 158),
				UDim2.new((index - 1) / 2, 5, 0, 312)
			)
		end
	end
end

function ExclusiveShopView.Open()
	if modal then
		modal.SetOpen(true)
	end
end

function ExclusiveShopView.Init()
	local created = MonetizationUi.CreateModal(
		"PupuExclusiveShopGui",
		"EXCLUSIVE",
		Vector2.new(780, 566),
		"Pink",
		30,
		476
	)
	modal = created
	janitor:Add(created.Gui)
	created.OnOpenChanged(function(open: boolean)
		if open then
			rebuild()
		end
	end)
end

function ExclusiveShopView.Start()
	janitor:Add(
		localPlayer:GetAttributeChangedSignal("PaidRandomItemsRestricted"):Connect(function()
			if modal and modal.IsOpen() then
				rebuild()
			end
		end)
	)
end

function ExclusiveShopView.Cleanup()
	janitor:Cleanup()
end

return table.freeze(ExclusiveShopView)
