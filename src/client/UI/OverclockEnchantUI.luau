--!strict
-- [M15 DEV 3] Overclock Enchant Lab screen (Order = 74): two trait slots per pet, Tier I -> V MYTHIC.
-- Slot 2 opens at Pet Lv 50. PetEnchantService validates and rolls everything.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local OverclockConfig = require(ConfigFolder:WaitForChild("OverclockConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)
local MasteryUI = require(script.Parent:WaitForChild("MasteryUI") :: ModuleScript)
local MonetizationUi = require(script.Parent:WaitForChild("MonetizationUi") :: ModuleScript)
local OverclockLabKit = require(script.Parent:WaitForChild("OverclockLabKit") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)

type Pet = OverclockLabKit.Pet
type HeaderView = {
	ShowPet: (pet: Pet?) -> (),
	Trait: TextLabel,
	Tier: TextLabel,
	Value: TextLabel,
	Pity: TextLabel,
	Roll: TextLabel,
}
type SlotIndex = number

type SlotState = {
	TraitId: string?,
	Tier: number,
	Pity: number,
	Locked: boolean,
}

local TOUCH = 52
local SLOT_HEIGHT = 58
local CARD_HEIGHT = 94
local HEADER_HEIGHT = SLOT_HEIGHT + 8 + CARD_HEIGHT
local MAX_FUEL_PETS = 40 -- same limit as PetEnchantService
local ROLL_BUTTON_WIDTH = 132
local ROLL_WAIT_SECONDS = 4
local CONFIRM_SECONDS = 3

local PICTURE_SIZE = 80
local TEXT_LEFT = PICTURE_SIZE + 12

local SOFT = Theme.Palette.TextSoft

local TRAIT_EFFECTS: { [string]: string } = {
	MagnetCash = "Cash Collector cap",
	LuckyAura = "Space Jump luck",
	FastHatch = "faster hatching",
	HeatExtender = "2x Heat duration",
	HeavyWeight = "Giant/Titanic chance",
}

local janitor = Janitor.new()
local lab: OverclockLabKit.Lab? = nil
local headerView: HeaderView? = nil
local slotButtons: { UiKit.Button } = {}
local activeSlot: SlotIndex = 1
local rollPendingUntil = 0
local rollConfirmUntil = 0
local rollConfirmKey = ""

local OverclockEnchantUI = {
	Order = 74,
}

local function getSlot(pet: Pet, slot: SlotIndex): SlotState
	if slot == 2 then
		return {
			TraitId = pet.Trait2,
			Tier = math.clamp(pet.Trait2Tier or 1, 1, OverclockConfig.MaxEnchantTier),
			Pity = pet.EnchantPity2 or 0,
			Locked = (pet.Level or 1) < OverclockConfig.Slot2UnlockLevel,
		}
	end
	return {
		TraitId = pet.Trait,
		Tier = math.clamp(pet.TraitTier or 1, 1, OverclockConfig.MaxEnchantTier),
		Pity = pet.EnchantPity1 or 0,
		Locked = false,
	}
end

local function tierText(tier: number): string
	return "Tier " .. (OverclockConfig.EnchantTierLabels[tier] or tostring(tier))
end

local function percentText(traitId: string, tier: number): string
	return string.format(
		"%d%%",
		math.floor(OverclockConfig.GetTraitValue(traitId, tier) * 100 + 0.5)
	)
end

local function getRollCost(pet: Pet): number
	return PetMutationConfig.GetEnchantCost(0, pet.Rarity) * (if activeSlot == 2 then 2 else 1)
end

local function refresh()
	if lab then
		lab.Refresh()
	end
end

-- A new trait always starts at Tier I with no pity, so replacing progress needs a second tap.
local function rollTrait()
	local window = lab
	local pet = if window then window.GetTarget() else nil
	if not window or not pet or window.IsBusy() or os.clock() < rollPendingUntil then
		return
	end
	local slot = getSlot(pet, activeSlot)
	if slot.Locked then
		window.ShowHint(
			string.format("Slot 2 unlocks at Pet Lv %d.", OverclockConfig.Slot2UnlockLevel)
		)
		return
	end
	local profile = OverclockLabKit.GetProfile()
	local cost = getRollCost(pet)
	if not profile or profile.Cash < cost then
		window.ShowHint(
			string.format("You need %s to roll.", PetMutationConfig.FormatCash(cost)),
			Theme.Palette.RedTop
		)
		return
	end
	local key = pet.Uid .. tostring(activeSlot)
	local confirmed = rollConfirmKey == key and os.clock() < rollConfirmUntil
	if slot.TraitId and (slot.Tier > 1 or slot.Pity > 0) and not confirmed then
		rollConfirmKey = key
		rollConfirmUntil = os.clock() + CONFIRM_SECONDS
		window.ShowHint(
			string.format("Tap again: this replaces your %s trait.", tierText(slot.Tier)),
			Theme.Palette.RedTop
		)
		refresh()
		task.delay(CONFIRM_SECONDS + 0.05, refresh)
		return
	end
	rollConfirmUntil = 0
	rollPendingUntil = os.clock() + ROLL_WAIT_SECONDS
	Remotes.GetEvent(Remotes.EventNames.RollPetEnchant)
		:FireServer({ PetUid = pet.Uid, SlotIndex = activeSlot })
	refresh()
	task.delay(ROLL_WAIT_SECONDS + 0.05, refresh)
end

local function selectSlot(slot: SlotIndex)
	if lab and not lab.IsBusy() then
		activeSlot = slot
		rollConfirmUntil = 0
		refresh()
	end
end

local function buildHeader(header: Frame)
	for slot = 1, 2 do
		slotButtons[slot] = UiKit.Button(header, {
			Text = "",
			Tone = "Navy",
			Size = UDim2.new(0.5, -4, 0, SLOT_HEIGHT),
			Position = UDim2.new((slot - 1) * 0.5, (slot - 1) * 4, 0, 0),
			Max = 18,
			OnActivated = function()
				selectSlot(slot)
			end,
		})
	end

	local card =
		MonetizationUi.Card(header, UDim2.new(1, -4, 0, CARD_HEIGHT - 4), Theme.Palette.PinkTop)
	card.Position = UDim2.fromOffset(2, SLOT_HEIGHT + 10)
	local showPet = OverclockLabKit.CreatePicture(
		card,
		UDim2.fromOffset(PICTURE_SIZE, PICTURE_SIZE),
		UDim2.fromOffset(6, 4)
	)
	local textWidth = -(TEXT_LEFT + ROLL_BUTTON_WIDTH + 16)
	local traitLabel = MonetizationUi.Label(card, {
		Text = "",
		Size = UDim2.new(1, textWidth, 0, 28),
		Position = UDim2.fromOffset(TEXT_LEFT, 6),
		TextSize = 23,
		AlignX = Enum.TextXAlignment.Left,
	})
	local tierLabel = MonetizationUi.Label(card, {
		Text = "",
		Size = UDim2.new(1, textWidth, 0, 22),
		Position = UDim2.fromOffset(TEXT_LEFT, 36),
		TextSize = 18,
		AlignX = Enum.TextXAlignment.Left,
	})
	local valueLabel = MonetizationUi.Label(card, {
		Text = "",
		Size = UDim2.new(1, textWidth, 0, 20),
		Position = UDim2.fromOffset(TEXT_LEFT, 61),
		TextSize = 15,
		Font = Theme.Fonts.Body,
		Color = SOFT,
		AlignX = Enum.TextXAlignment.Left,
	})
	local pityBadge =
		OverclockLabKit.Badge(card, UDim2.fromOffset(ROLL_BUTTON_WIDTH, 24), UDim2.new(1, -8, 0, 5))
	local _, label = MonetizationUi.Button(card, {
		Text = "",
		Tone = "Lime",
		Size = UDim2.fromOffset(ROLL_BUTTON_WIDTH, TOUCH),
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -8, 1, -5),
		OnActivated = rollTrait,
	})
	headerView = {
		ShowPet = showPet,
		Trait = traitLabel,
		Tier = tierLabel,
		Value = valueLabel,
		Pity = pityBadge,
		Roll = label,
	}
end

local function refreshSlotButtons(pet: Pet?)
	for index, button in slotButtons do
		local text = string.format("SLOT %d", index)
		local isLocked = false
		if pet then
			local slot = getSlot(pet, index)
			local trait = PetMutationConfig.GetTraitDef(slot.TraitId)
			isLocked = slot.Locked
			text = if slot.Locked
				then string.format("SLOT 2 · Pet Lv %d", OverclockConfig.Slot2UnlockLevel)
				elseif trait then string.format(
					"SLOT %d · %s %s",
					index,
					trait.DisplayName,
					OverclockConfig.EnchantTierLabels[slot.Tier] or ""
				)
				else string.format("SLOT %d · EMPTY", index)
		end
		button.SetText(text)
		button.SetIcon(if isLocked then "Lock" else nil)
		button.SetTone(
			if index ~= activeSlot then "Navy" elseif index == 1 then "Cyan" else "Purple"
		)
	end
end

local function refreshHeader(pet: Pet?)
	refreshSlotButtons(pet)
	local view = headerView
	if not view then
		return
	end
	view.ShowPet(pet)
	if not pet then
		view.Trait.Text = "Pick a pet to enchant"
		view.Trait.TextColor3 = SOFT
		view.Tier.Text = ""
		view.Value.Text = ""
		view.Pity.Visible = false
		view.Roll.Text = "ROLL"
		return
	end

	local slot = getSlot(pet, activeSlot)
	local trait = PetMutationConfig.GetTraitDef(slot.TraitId)
	view.Pity.Visible = trait ~= nil and slot.Tier < OverclockConfig.MaxEnchantTier
	view.Pity.Text = OverclockLabKit.PityText(slot.Pity)
	if slot.Locked then
		view.Trait.Text = string.format("Unlocks at Pet Lv %d", OverclockConfig.Slot2UnlockLevel)
		view.Trait.TextColor3 = SOFT
		view.Tier.Text = string.format("%s is Lv %d", pet.Name, pet.Level or 1)
		view.Value.Text = "Feed it Kapustochka or spare pets."
	elseif not trait then
		view.Trait.Text = "Empty slot"
		view.Trait.TextColor3 = SOFT
		view.Tier.Text = pet.Name
		view.Value.Text = "Roll a trait first, then overclock it."
	else
		local effect = TRAIT_EFFECTS[trait.Id] or trait.DisplayName
		view.Trait.Text = trait.DisplayName
		view.Trait.TextColor3 = trait.Color
		if slot.Tier >= OverclockConfig.MaxEnchantTier then
			view.Tier.Text = tierText(slot.Tier) .. " (MAX)"
			view.Value.Text = string.format("%s %s", percentText(trait.Id, slot.Tier), effect)
		else
			view.Tier.Text =
				string.format("%s  →  %s", tierText(slot.Tier), tierText(slot.Tier + 1))
			view.Value.Text = string.format(
				"%s → %s %s",
				percentText(trait.Id, slot.Tier),
				percentText(trait.Id, slot.Tier + 1),
				effect
			)
		end
	end

	local confirming = rollConfirmKey == pet.Uid .. tostring(activeSlot)
		and os.clock() < rollConfirmUntil
	view.Roll.Text = if slot.Locked
		then "LOCKED"
		elseif os.clock() < rollPendingUntil then "ROLLING..."
		elseif confirming then "TAP AGAIN"
		else string.format("ROLL %s", PetMutationConfig.FormatCash(getRollCost(pet)))
end

local function getQuote(pet: Pet): OverclockLabKit.Quote
	local slot = getSlot(pet, activeSlot)
	local blocked: string? = if slot.Locked
		then string.format("UNLOCKS AT PET LV %d", OverclockConfig.Slot2UnlockLevel)
		elseif not slot.TraitId then "ROLL A TRAIT FIRST"
		elseif slot.Tier >= OverclockConfig.MaxEnchantTier then "TIER V MYTHIC (MAX)"
		else nil
	return {
		Required = OverclockConfig.GetRequiredEnchantFuel(
			pet.Rarity,
			slot.Tier + 1,
			OverclockLabKit.GetBreederBonuses().FuelDiscount
		),
		Pity = slot.Pity,
		Blocked = blocked,
	}
end

-- EnchantPetResult answers both rolls and overclocks; only overclocks carry RolledSuccess.
local function onResult(raw: unknown)
	local window = lab
	if not window or typeof(raw) ~= "table" then
		return
	end
	local data = raw :: { [string]: any }
	local message = if typeof(data.Message) == "string" then data.Message else ""
	if typeof(data.RolledSuccess) == "boolean" then
		if data.RolledSuccess then
			window.Resolve({ Kind = "Success", Title = "SUCCESS!", Message = message })
		else
			window.Resolve({ Kind = "SafeFail", Title = "SAFE FAIL (+PITY!)", Message = message })
		end
	elseif rollPendingUntil > 0 then
		rollPendingUntil = 0
		window.ShowHint(
			message,
			if data.Success == true then Theme.Palette.LimeTop else Theme.Palette.RedTop
		)
		refresh()
	end
end

function OverclockEnchantUI.Open()
	if lab then
		lab.Open()
	end
end

function OverclockEnchantUI.Init()
	lab = OverclockLabKit.Create({
		GuiName = "PupuOverclockEnchantGui",
		Title = "ENCHANT OVERCLOCK",
		Icon = "Enchant",
		Tone = "Pink",
		DisplayOrder = 34,
		HeaderHeight = HEADER_HEIGHT,
		MaxFuelPets = MAX_FUEL_PETS,
		Guarantee = "TRAIT TIER NEVER DROPS ON A FAIL!",
		BuildHeader = buildHeader,
		RefreshHeader = refreshHeader,
		GetQuote = getQuote,
		Send = function(pet: Pet, fuel: OverclockLabKit.FuelPayload)
			Remotes.GetEvent(Remotes.EventNames.OverclockEnchant):FireServer({
				PetUid = pet.Uid,
				SlotIndex = activeSlot,
				FuelCash = fuel.FuelCash,
				FuelKapustochka = fuel.FuelKapustochka,
				FuelGoldenKapustochka = fuel.FuelGoldenKapustochka,
				SacrificeUids = fuel.SacrificeUids,
			})
		end,
		OpenMastery = MasteryUI.Open,
	})
end

function OverclockEnchantUI.Start()
	task.spawn(OverclockLabKit.StartFeed)
	local remote = Remotes.WaitForEvent(Remotes.EventNames.EnchantPetResult, 10)
	if remote then
		janitor:Add(remote.OnClientEvent:Connect(onResult))
	end
end

function OverclockEnchantUI.Cleanup()
	janitor:Cleanup()
	if lab then
		lab.Cleanup()
		lab = nil
	end
	table.clear(slotButtons)
	OverclockLabKit.Cleanup()
end

return table.freeze(OverclockEnchantUI)
