--!strict
-- M17-03: the PETS window. A grid of pet cards on the left, the chosen pet with its buttons on the
-- right. Cards are kept per pet, so earning cash never rebuilds the grid.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local OverclockConfig = require(ConfigFolder:WaitForChild("OverclockConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)

local UIFolder = script.Parent.Parent
local HubCards = require(script.Parent:WaitForChild("HubCards") :: ModuleScript)
local HubState = require(script.Parent:WaitForChild("HubState") :: ModuleScript)
local Portraits = require(UIFolder:WaitForChild("Portraits") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)
local Toasts = require(UIFolder:WaitForChild("Toasts") :: ModuleScript)
local UiKit = require(UIFolder:WaitForChild("UiKit") :: ModuleScript)
local WindowKit = require(UIFolder:WaitForChild("WindowKit") :: ModuleScript)

type HatchedPetRecord = PupupomppuTypes.HatchedPetRecord
type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile

type PetCard = {
	Instance: TextButton,
	Art: Frame,
	Stroke: UIStroke,
	Level: TextLabel,
	Rate: TextLabel,
	Equipped: ImageLabel,
	Locked: ImageLabel,
	Buddy: ImageLabel,
	-- What the picture was drawn from; a new look means a new picture
	Look: string,
}

local CARD_WIDTH = 102
local CARD_HEIGHT = 118
local CARD_GAP = 10
local PANEL_WIDTH = 262
local PORTRAIT_HEIGHT = 104
-- On low screens the portrait sits beside the name, so EQUIP is in view without scrolling
local COMPACT_BELOW = 420
local COMPACT_PORTRAIT = 64
local TOOLBAR_HEIGHT = 52
local MAX_PET_LEVEL = 99
local SECOND_ENCHANT_LEVEL = 50
local CROWN_LEVEL = 25

local localPlayer = Players.LocalPlayer

local PetsWindow = {}

local function fire(eventName: string, argument: any)
	Remotes.GetEvent(eventName):FireServer(argument)
end

local function getLevel(pet: HatchedPetRecord): number
	return if typeof(pet.Level) == "number"
		then math.clamp(math.floor(pet.Level), 1, MAX_PET_LEVEL)
		else 1
end

local function getEvolution(pet: HatchedPetRecord): OverclockConfig.EvolutionDef
	return OverclockConfig.GetEvolutionDef(
		OverclockConfig.InferEvolutionTier(pet.EvolutionTier, pet.FuseTier, pet.Name)
	)
end

local function getAccent(pet: HatchedPetRecord): Color3
	local evolution = getEvolution(pet)
	if evolution.Index >= 3 then
		return evolution.AccentColor
	end
	local egg = EggConfig.GetByRarity(pet.Rarity)
	return if egg then egg.BeaconColor else Theme.Tones.Cyan.Bottom
end

local function getLookKey(pet: HatchedPetRecord): string
	local level = getLevel(pet)
	local crown = if level >= MAX_PET_LEVEL then 2 elseif level >= CROWN_LEVEL then 1 else 0
	return string.format("%s|%s|%d", pet.Name, getEvolution(pet).Id, crown)
end

local function drawPet(parent: Instance, pet: HatchedPetRecord): ViewportFrame
	return Portraits.Pet(parent, {
		Name = pet.Name,
		Rarity = pet.Rarity,
		EvolutionTier = getEvolution(pet).Id,
		Level = getLevel(pet),
	})
end

local function describeEnchant(traitId: string?, tier: number?): string?
	local trait = PetMutationConfig.GetTraitDef(traitId)
	if not trait then
		return nil
	end
	local label = OverclockConfig.EnchantTierLabels[math.clamp(math.floor(tier or 1), 1, 5)]
	return string.format("%s %s", trait.DisplayName, label or "I")
end

function PetsWindow.Create(): { Window: WindowKit.Window, Open: () -> (), Toggle: () -> () }
	local window = WindowKit.Create({
		Name = "PupuPetsGui",
		Title = "PETS",
		Icon = "Bunny",
		Tone = "Purple",
		Size = Vector2.new(860, 600),
		ShowCash = true,
	})
	local content = window.Content
	local cards: { [string]: PetCard } = {}
	local selectedUid: string? = nil
	local updateQueued = false

	-- Toolbar: how many are out, how full the bag is, and the two buttons that change it
	local toolbar = Instance.new("Frame")
	toolbar.Name = "Toolbar"
	toolbar.Size = UDim2.new(1, -8, 0, TOOLBAR_HEIGHT)
	toolbar.BackgroundTransparency = 1
	toolbar.ZIndex = 4
	toolbar.Parent = content
	UiKit.List(toolbar, 14, Enum.FillDirection.Horizontal).VerticalAlignment =
		Enum.VerticalAlignment.Center

	local function addChip(icon: string, order: number, width: number): TextLabel
		local chip = UiKit.Well(toolbar, UDim2.fromOffset(width, 42), nil, nil, 12)
		chip.LayoutOrder = order
		Theme.CreateIcon(
			chip,
			icon,
			UDim2.fromOffset(46, 46),
			UDim2.new(0, -10, 0.5, -1),
			Vector2.new(0, 0.5),
			7
		)
		return UiKit.Text(chip, {
			Text = "",
			Size = UDim2.new(1, -44, 1, -8),
			Position = UDim2.fromOffset(38, 3),
			Max = 20,
		})
	end
	local equippedLabel = addChip("Paw", 1, 112)
	local bagLabel = addChip("Box", 2, 124)
	local rateLabel = addChip("Cash", 3, 148)
	rateLabel.TextColor3 = Theme.Palette.CashNeonGreen
	local slotButton = UiKit.Button(toolbar, {
		Text = "",
		Icon = "Plus",
		IconSize = 32,
		Tone = "Gold",
		Size = UDim2.fromOffset(176, 52),
		Order = 4,
		Max = 18,
		OnActivated = function()
			local profile = HubState.Profile
			local nextSlot = if profile
				then (profile.MaxEquippedPets or GameConfig.StartingPetEquipSlots) + 1
				else 0
			local cost = GameConfig.PetSlotUpgradeCosts[nextSlot]
			if cost and HubState.GetCash() < cost then
				HubCards.SayTooPoor(cost)
			elseif cost then
				Remotes.GetEvent(Remotes.EventNames.RequestUpgradePetSlots):FireServer()
			end
		end,
	})
	local bestButton = UiKit.Button(toolbar, {
		Text = "EQUIP BEST",
		Icon = "Star",
		IconSize = 32,
		Tone = "Lime",
		Size = UDim2.fromOffset(188, 52),
		Order = 5,
		Max = 19,
		OnActivated = function()
			Remotes.GetEvent(Remotes.EventNames.RequestEquipBestPets):FireServer()
		end,
	})

	local scroll = UiKit.Scroll(content, UDim2.new())
	UiKit.List(scroll, CARD_GAP)
	local lazy = Portraits.CreateLazyList(scroll)
	local grid = UiKit.Grid(scroll, CARD_WIDTH, CARD_HEIGHT, CARD_GAP, 1)

	local empty = Instance.new("Frame")
	empty.Name = "Empty"
	-- The panel is hidden too, so this takes the middle of the whole window
	empty.AnchorPoint = Vector2.new(0.5, 0.5)
	empty.Position = UDim2.new(0.5, 0, 0.5, 24)
	empty.Size = UDim2.new(1, 0, 0, 200)
	empty.BackgroundTransparency = 1
	empty.ZIndex = 4
	empty.Visible = false
	empty.Parent = content
	Theme.CreateIcon(
		empty,
		"Egg",
		UDim2.fromOffset(110, 110),
		UDim2.new(0.5, 0, 0, 12),
		Vector2.new(0.5, 0)
	)
	UiKit.Text(empty, {
		Text = "No pets yet! Jump up, grab an egg and hatch it at home.",
		Size = UDim2.new(1, -40, 0, 60),
		Position = UDim2.fromOffset(20, 128),
		Max = 22,
	})

	-- The chosen pet
	local panel = UiKit.Card(content, UDim2.new())
	panel.Name = "PetPanel"
	local panelGradient = panel:FindFirstChildOfClass("UIGradient") :: UIGradient
	local panelScroll = UiKit.Scroll(panel, UDim2.new(1, -8, 1, -10), UDim2.fromOffset(4, 2))
	local panelPadding = panelScroll:FindFirstChildOfClass("UIPadding") :: UIPadding
	panelPadding.PaddingTop = UDim.new(0, 5)
	panelPadding.PaddingBottom = UDim.new(0, 5)
	UiKit.List(panelScroll, 7, nil, Enum.HorizontalAlignment.Center)

	local head = Instance.new("Frame")
	head.Name = "Head"
	head.LayoutOrder = 1
	head.BackgroundTransparency = 1
	head.ZIndex = 5
	head.Parent = panelScroll
	local portrait = Instance.new("Frame")
	portrait.Name = "Portrait"
	portrait.BackgroundTransparency = 1
	portrait.ZIndex = 5
	portrait.ClipsDescendants = true
	portrait.Parent = head
	UiKit.Spin(UiKit.Rays(portrait, Color3.new(1, 1, 1), 0.5, UDim2.fromOffset(240, 240)), 12)
	local portraitArt = Instance.new("Frame")
	portraitArt.Size = UDim2.fromScale(1, 1)
	portraitArt.BackgroundTransparency = 1
	portraitArt.ZIndex = 6
	portraitArt.Parent = portrait

	local headLines: { { Label: TextLabel, Height: number, CompactHeight: number } } = {}
	local function addHeadLine(height: number, compactHeight: number, max: number): TextLabel
		local label = UiKit.Text(head, { Text = "", Size = UDim2.new(), Max = max })
		table.insert(headLines, { Label = label, Height = height, CompactHeight = compactHeight })
		return label
	end
	local nameLabel = addHeadLine(28, 24, 23)
	local rankLabel = addHeadLine(20, 18, 16)
	local petRateLabel = addHeadLine(26, 22, 23)
	petRateLabel.TextColor3 = Theme.Palette.CashNeonGreen

	window.OnFit(function(contentSize)
		local compact = contentSize.Y < COMPACT_BELOW
		local toolbarTop = if compact then 5 else 12
		local listTop = toolbarTop + TOOLBAR_HEIGHT + (if compact then 1 else 5)
		toolbar.Position = UDim2.fromOffset(4, toolbarTop)
		scroll.Position = UDim2.fromOffset(0, listTop)
		scroll.Size = UDim2.new(1, -PANEL_WIDTH - 10, 1, -listTop)
		panel.Position = UDim2.new(1, -PANEL_WIDTH - 2, 0, listTop + 8)
		panel.Size = UDim2.new(0, PANEL_WIDTH, 1, -listTop - 12)

		portrait.Size = if compact
			then UDim2.fromOffset(COMPACT_PORTRAIT, COMPACT_PORTRAIT)
			else UDim2.new(1, 0, 0, PORTRAIT_HEIGHT)
		local left = if compact then COMPACT_PORTRAIT + 8 else 0
		local top = if compact then 0 else PORTRAIT_HEIGHT + 4
		for _, line in headLines do
			local height = if compact then line.CompactHeight else line.Height
			line.Label.Position = UDim2.fromOffset(left, top)
			line.Label.Size = UDim2.new(1, -left, 0, height)
			line.Label.TextXAlignment = if compact
				then Enum.TextXAlignment.Left
				else Enum.TextXAlignment.Center
			top += height
		end
		head.Size = UDim2.new(1, 0, 0, top)
	end)

	local actions = Instance.new("Frame")
	actions.Name = "Actions"
	actions.LayoutOrder = 2
	actions.Size = UDim2.new(1, 0, 0, 112)
	actions.BackgroundTransparency = 1
	actions.ZIndex = 5
	actions.Parent = panelScroll

	local function getSelected(): HatchedPetRecord?
		local profile = HubState.Profile
		if profile then
			for _, pet in profile.Pets do
				if pet.Uid == selectedUid then
					return pet
				end
			end
		end
		return nil
	end
	local function getBuddyUid(profile: PupupomppuProfile): string?
		return profile.ActiveBuddyPetId or localPlayer:GetAttribute("ActiveBuddyPetId") :: string?
	end

	local equipButton = UiKit.Button(actions, {
		Text = "EQUIP",
		Tone = "Lime",
		Size = UDim2.new(1, -62, 0, 52),
		Max = 25,
		OnActivated = function()
			local pet, profile = getSelected(), HubState.Profile
			if not pet or not profile then
				return
			end
			local lookup = HubState.GetEquippedLookup(profile)
			local isFull = #(profile.EquippedPetUids or {}) >= HubState.GetMaxPetSlots(profile)
			if isFull and not lookup[pet.Uid] then
				Toasts.Error("All pet slots are full!")
				return
			end
			fire(Remotes.EventNames.RequestToggleEquipPet, pet.Uid)
		end,
	})
	local lockButton = UiKit.Button(actions, {
		Icon = "Lock",
		IconSize = 40,
		Tone = "Navy",
		Size = UDim2.fromOffset(54, 52),
		Position = UDim2.fromScale(1, 0),
		Anchor = Vector2.new(1, 0),
		OnActivated = function()
			if selectedUid then
				fire(Remotes.EventNames.RequestTogglePetLock, selectedUid)
			end
		end,
	})
	local buddyButton = UiKit.Button(actions, {
		Text = "BUDDY",
		Icon = "Heart",
		IconSize = 32,
		Tone = "Pink",
		Size = UDim2.new(0.5, -4, 0, 52),
		Position = UDim2.fromOffset(0, 60),
		Max = 17,
		OnActivated = function()
			local profile = HubState.Profile
			if profile and selectedUid then
				local isBuddy = getBuddyUid(profile) == selectedUid
				fire(Remotes.EventNames.SetActiveBuddy, if isBuddy then nil else selectedUid)
			end
		end,
	})
	local feedButton = UiKit.Button(actions, {
		Text = "FEED",
		Icon = "Cabbage",
		IconSize = 32,
		Tone = "Orange",
		Size = UDim2.new(0.5, -4, 0, 52),
		Position = UDim2.new(0.5, 4, 0, 60),
		Max = 17,
		OnActivated = function()
			local profile, pet = HubState.Profile, getSelected()
			if not profile or not pet then
				return
			end
			local normal = profile.KapustochkaNormal or 0
			local golden = profile.KapustochkaGolden or 0
			if normal > 0 and getLevel(pet) < MAX_PET_LEVEL then
				fire(Remotes.EventNames.FeedPetXP, {
					PetUid = pet.Uid,
					Kind = "KapustochkaNormal",
					Quantity = 1,
				})
			elseif golden > 0 then
				fire(Remotes.EventNames.FeedPetXP, {
					PetUid = pet.Uid,
					Kind = "KapustochkaGolden",
					Quantity = 1,
				})
			else
				Toasts.Error("Collect cabbages on the track to feed pets!")
			end
		end,
	})
	local statsLabel = UiKit.Text(panelScroll, {
		Text = "",
		Size = UDim2.new(1, 0, 0, 100),
		Order = 3,
		Color = Theme.Palette.TextSoft,
		Body = true,
		AlignY = Enum.TextYAlignment.Top,
		Max = 15,
	})

	local shownPortrait = ""

	local function updatePanel(profile: PupupomppuProfile, bestRate: number)
		local pet = getSelected()
		panel.Visible = pet ~= nil
		if not pet then
			return
		end
		local accent = getAccent(pet)
		panelGradient.Color = ColorSequence.new(
			accent:Lerp(Theme.Palette.WindowBottom, 0.35),
			accent:Lerp(Theme.Palette.WindowBottom, 0.82)
		)
		local lookKey = pet.Uid .. getLookKey(pet)
		if lookKey ~= shownPortrait then
			shownPortrait = lookKey
			UiKit.Clear(portraitArt)
			drawPet(portraitArt, pet)
		end
		local evolution = getEvolution(pet)
		local special = if pet.IsSecret then "SECRET " elseif pet.IsHuge then "HUGE " else ""
		nameLabel.Text = pet.Name
		rankLabel.Text =
			string.upper(string.format("%s%s  -  LV %d", special, pet.Rarity, getLevel(pet)))
		rankLabel.TextColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.3)
		petRateLabel.Text = PetMutationConfig.FormatCash(HubState.GetPetRate(pet, bestRate)) .. "/s"

		local isEquipped = HubState.GetEquippedLookup(profile)[pet.Uid] == true
		equipButton.SetText(if isEquipped then "UNEQUIP" else "EQUIP")
		equipButton.SetTone(if isEquipped then "Red" else "Lime")
		lockButton.SetTone(if pet.Locked == true then "Gold" else "Navy")
		local isBuddy = getBuddyUid(profile) == pet.Uid
		buddyButton.SetText(if isBuddy then "MY BUDDY" else "BUDDY")
		buddyButton.SetTone(if isBuddy then "Gold" else "Pink")
		local normal = profile.KapustochkaNormal or 0
		local golden = profile.KapustochkaGolden or 0
		local useNormal = normal > 0 and getLevel(pet) < MAX_PET_LEVEL
		feedButton.SetIcon(if useNormal or golden == 0 then "Cabbage" else "GoldCabbage")
		feedButton.SetText(string.format("FEED %d", if useNormal then normal else golden))
		feedButton.SetTone(if useNormal or golden > 0 then "Orange" else "Grey")

		local weight = pet.WeightKg or 0
		local lines: { string } = {
			string.format(
				"%s, %.1f kg",
				PetMutationConfig.GetWeightTier(weight).Label,
				if weight > 0 then weight else 2.5
			),
		}
		if evolution.Index > 0 then
			table.insert(
				lines,
				string.format("%s: %.3gx cash", evolution.DisplayName, evolution.Multiplier)
			)
		end
		local mutation = PetMutationConfig.GetMutationDef(pet.Mutation)
		if mutation then
			table.insert(
				lines,
				string.format("%s: %.3gx cash", mutation.DisplayName, mutation.CashMultiplier)
			)
		end
		table.insert(lines, "Enchant 1: " .. (describeEnchant(pet.Trait, pet.TraitTier) or "empty"))
		table.insert(
			lines,
			"Enchant 2: "
				.. (
					describeEnchant(pet.Trait2, pet.Trait2Tier)
					or if getLevel(pet) >= SECOND_ENCHANT_LEVEL
						then "empty"
						else string.format("opens at level %d", SECOND_ENCHANT_LEVEL)
				)
		)
		statsLabel.Text = table.concat(lines, "\n")
	end

	local update: () -> ()

	local function createCard(pet: HatchedPetRecord): PetCard
		local button = Instance.new("TextButton")
		button.Name = "Pet"
		button.Text = ""
		button.AutoButtonColor = false
		button.BorderSizePixel = 0
		button.ZIndex = 5
		local accent = getAccent(pet)
		Theme.AddCorner(button, 13)
		Theme.AddGradient(
			button,
			accent:Lerp(Theme.Palette.WindowBottom, 0.28),
			accent:Lerp(Theme.Palette.WindowBottom, 0.72)
		)
		local stroke = Theme.AddBorderStroke(button, nil, 3.2)
		Theme.AddBevel(button, accent:Lerp(Theme.Palette.Ink, 0.7), 5, 0.7)
		Theme.AddButtonBounce(button)
		local art = Instance.new("Frame")
		art.Name = "Art"
		art.Position = UDim2.fromOffset(2, 4)
		art.Size = UDim2.new(1, -4, 1, -32)
		art.BackgroundTransparency = 1
		art.ZIndex = 5
		art.Parent = button
		local level = UiKit.Text(button, {
			Text = "",
			Size = UDim2.new(1, -12, 0, 17),
			Position = UDim2.fromOffset(7, 5),
			AlignX = Enum.TextXAlignment.Left,
			Max = 14,
			ZIndex = 8,
		})
		local rate = UiKit.Text(button, {
			Text = "",
			Size = UDim2.new(1, -8, 0, 20),
			Position = UDim2.new(0, 4, 1, -29),
			Color = Theme.Palette.CashNeonGreen,
			Max = 16,
			ZIndex = 8,
		})
		local function mark(icon: string, position: UDim2): ImageLabel
			local image = Theme.CreateIcon(
				button,
				icon,
				UDim2.fromOffset(32, 32),
				position,
				Vector2.new(0.5, 0.5),
				9
			)
			image.Visible = false
			return image
		end
		button.Parent = grid
		local uid = pet.Uid
		button.Activated:Connect(function()
			selectedUid = uid
			update()
		end)
		return {
			Instance = button,
			Art = art,
			Stroke = stroke,
			Level = level,
			Rate = rate,
			Equipped = mark("Check", UDim2.new(1, -10, 0, 12)),
			Locked = mark("Lock", UDim2.new(1, -13, 1, -44)),
			Buddy = mark("Heart", UDim2.new(0, 13, 1, -44)),
			Look = "",
		}
	end

	update = function()
		local profile = HubState.Profile
		if not profile then
			return
		end
		local equipped = HubState.GetEquippedLookup(profile)
		local slots = HubState.GetMaxPetSlots(profile)
		local bestRate = HubState.GetBestNormalRate(profile)
		local buddyUid = getBuddyUid(profile)

		local pets = table.clone(profile.Pets)
		table.sort(pets, function(a: HatchedPetRecord, b: HatchedPetRecord): boolean
			local aOut, bOut = equipped[a.Uid] == true, equipped[b.Uid] == true
			if aOut ~= bOut then
				return aOut
			elseif a.CashPerSec ~= b.CashPerSec then
				return a.CashPerSec > b.CashPerSec
			end
			return a.Uid < b.Uid
		end)

		local alive: { [string]: boolean } = {}
		for index, pet in pets do
			alive[pet.Uid] = true
			local rate = HubState.GetPetRate(pet, bestRate)
			local card = cards[pet.Uid]
			if not card then
				card = createCard(pet)
				cards[pet.Uid] = card
			end
			local look = getLookKey(pet)
			if card.Look ~= look then
				card.Look = look
				UiKit.Clear(card.Art)
				lazy.Add(card.Instance, function()
					drawPet(card.Art, pet)
				end)
			end
			card.Instance.LayoutOrder = index
			card.Level.Text = string.format("LV %d", getLevel(pet))
			card.Rate.Text = PetMutationConfig.FormatCash(rate) .. "/s"
			card.Equipped.Visible = equipped[pet.Uid] == true
			card.Locked.Visible = pet.Locked == true
			card.Buddy.Visible = buddyUid == pet.Uid
		end
		for uid, card in cards do
			if not alive[uid] then
				card.Instance:Destroy()
				cards[uid] = nil
			end
		end
		if (selectedUid == nil or not alive[selectedUid]) and pets[1] then
			selectedUid = pets[1].Uid
		end
		for uid, card in cards do
			local isSelected = uid == selectedUid
			card.Stroke.Color = if isSelected then Color3.new(1, 1, 1) else Theme.Palette.Ink
			card.Stroke.Thickness = if isSelected then 4 else 3.2
		end

		empty.Visible = #pets == 0
		equippedLabel.Text = string.format("%d/%d", #(profile.EquippedPetUids or {}), slots)
		bagLabel.Text = string.format("%d/%d", #pets, GameConfig.MaxPetInventory)
		rateLabel.Text = PetMutationConfig.FormatCash((HubState.GetIncome())) .. "/s"
		bestButton.SetTone(if #pets > 0 then "Lime" else "Grey")
		local nextSlot = (profile.MaxEquippedPets or GameConfig.StartingPetEquipSlots) + 1
		local slotCost = GameConfig.PetSlotUpgradeCosts[nextSlot]
		slotButton.Instance.Visible = slotCost ~= nil
		if slotCost then
			slotButton.SetText("SLOT " .. PetMutationConfig.FormatCash(slotCost))
			slotButton.SetTone(if profile.Cash >= slotCost then "Gold" else "Grey")
		end
		updatePanel(profile, bestRate)
	end

	window.OnOpenChanged(function(open)
		if open then
			update()
			lazy.Refresh()
		end
	end)
	HubState.Observe(function()
		if updateQueued or not window.IsOpen() then
			return
		end
		updateQueued = true
		task.defer(function()
			updateQueued = false
			if window.IsOpen() then
				update()
			end
		end)
	end)

	return {
		Window = window,
		Open = function()
			window.SetOpen(true)
		end,
		Toggle = window.Toggle,
	}
end

return table.freeze(PetsWindow)
