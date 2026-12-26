--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local PetsData = require(DataFolder:WaitForChild("Pets") :: ModuleScript)
local ShoesData = require(DataFolder:WaitForChild("Shoes") :: ModuleScript)
local WeaponsData = require(DataFolder:WaitForChild("Weapons") :: ModuleScript)

export type ShopCallbacks = {
	OnBuy: (category: Types.GearCategory, itemId: string) -> (),
	OnEquip: (category: Types.GearCategory, itemIdOrInstanceId: string, equip: boolean) -> (),
	OnClose: (() -> ())?,
}

export type ShopInventoryViewInstance = {
	Open: (self: ShopInventoryViewInstance, tab: Types.GearCategory?) -> (),
	Close: (self: ShopInventoryViewInstance) -> (),
	Toggle: (self: ShopInventoryViewInstance, tab: Types.GearCategory?) -> (),
	IsOpen: (self: ShopInventoryViewInstance) -> boolean,
	GetActiveTab: (self: ShopInventoryViewInstance) -> Types.GearCategory,
	Render: (self: ShopInventoryViewInstance, profile: Types.PlayerProfile) -> (),
	Destroy: (self: ShopInventoryViewInstance) -> (),
}

type ShopViewInternal = ShopInventoryViewInstance & {
	_backdrop: Frame,
	_panel: Frame,
	_coinsLabel: TextLabel,
	_summaryLabel: TextLabel,
	_scrollFrame: ScrollingFrame,
	_tabButtons: { [Types.GearCategory]: TextButton },
	_tabStrokes: { [Types.GearCategory]: UIStroke },
	_activeTab: Types.GearCategory,
	_lastProfile: Types.PlayerProfile?,
	_callbacks: ShopCallbacks,
	_cardConnections: { RBXScriptConnection },
	_connections: { RBXScriptConnection },
	_destroyed: boolean,
}

local TAB_ORDER: { { Key: Types.GearCategory, Label: string } } = {
	{ Key = "Shoe", Label = "KENGÄT" },
	{ Key = "Weapon", Label = "ASEET" },
	{ Key = "Pet", Label = "PETIT" },
}

local ABILITY_LABELS: { [Types.ShoeAbility]: string } = {
	None = "Perusliike",
	DoubleJump = "Double Jump",
	DoubleJumpAirDash = "Double Jump + Air Dash",
}

local ShopInventoryView = {}
ShopInventoryView.__index = ShopInventoryView

local function formatNumber(amount: number): string
	local rounded = math.max(0, math.floor(amount))
	local formatted = tostring(rounded)
	while true do
		local nextStr, count = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1 %2")
		formatted = nextStr
		if count == 0 then
			break
		end
	end
	return formatted
end

local function formatSignedDiff(diff: number, decimals: number): string
	if math.abs(diff) < 0.001 then
		return ""
	end
	local prefix = if diff > 0 then "+" else ""
	if decimals == 0 then
		return string.format(" (%s%d)", prefix, math.round(diff))
	end
	return string.format(" (%s%.1f)", prefix, diff)
end

local function createCorner(parent: Instance, radius: UDim): UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = parent
	return corner
end

local function createStroke(parent: Instance, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

local function clearCards(internal: ShopViewInternal)
	for _, conn in internal._cardConnections do
		conn:Disconnect()
	end
	table.clear(internal._cardConnections)

	for _, child in internal._scrollFrame:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

local function createSectionHeader(parent: Instance, text: string, layoutOrder: number)
	local label = Instance.new("TextLabel")
	label.Name = "SectionHeader_" .. tostring(layoutOrder)
	label.Size = UDim2.new(1, 0, 0, 24)
	label.BackgroundTransparency = 1
	label.Font = UIConfig.Fonts.Heading
	label.Text = text
	label.TextColor3 = UIConfig.Colors.TextSecondary
	label.TextSize = 13
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.LayoutOrder = layoutOrder
	label.ZIndex = 43
	label.Parent = parent
end

local function createItemCard(
	internal: ShopViewInternal,
	opts: {
		LayoutOrder: number,
		Title: string,
		Rarity: Types.Rarity,
		StatsText: string,
		SubText: string?,
		ButtonText: string,
		ButtonBg: Color3,
		ButtonTextColor: Color3,
		ButtonBorder: Color3,
		ButtonEnabled: boolean,
		OnClick: (() -> ())?,
	}
)
	local rarityColor = UIConfig.RarityColors[opts.Rarity] or UIConfig.Colors.PanelStroke

	local card = Instance.new("Frame")
	card.Name = "Card_" .. tostring(opts.LayoutOrder)
	card.Size = UDim2.new(1, 0, 0, 74)
	card.BackgroundColor3 = UIConfig.Colors.PanelBgLight
	card.BackgroundTransparency = 0.06
	card.BorderSizePixel = 0
	card.LayoutOrder = opts.LayoutOrder
	card.ZIndex = 43
	card.Parent = internal._scrollFrame
	createCorner(card, UIConfig.CornerRadius.Medium)
	createStroke(card, rarityColor, UIConfig.StrokeThickness.Thin)

	local accentBar = Instance.new("Frame")
	accentBar.Name = "RarityBar"
	accentBar.Size = UDim2.new(0, 6, 1, 0)
	accentBar.BackgroundColor3 = rarityColor
	accentBar.BorderSizePixel = 0
	accentBar.ZIndex = 44
	accentBar.Parent = card
	createCorner(accentBar, UIConfig.CornerRadius.Small)

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.Position = UDim2.fromOffset(18, 8)
	titleLabel.Size = UDim2.new(1, -184, 0, 22)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = UIConfig.Fonts.Heading
	titleLabel.Text = string.format("%s  [%s]", opts.Title, opts.Rarity)
	titleLabel.TextColor3 = UIConfig.Colors.TextPrimary
	titleLabel.TextSize = 15
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.ZIndex = 44
	titleLabel.Parent = card

	local statsLabel = Instance.new("TextLabel")
	statsLabel.Name = "Stats"
	statsLabel.Position = UDim2.fromOffset(18, 32)
	statsLabel.Size = UDim2.new(1, -184, 0, 18)
	statsLabel.BackgroundTransparency = 1
	statsLabel.Font = UIConfig.Fonts.Body
	statsLabel.Text = opts.StatsText
	statsLabel.TextColor3 = UIConfig.Colors.AccentCyan
	statsLabel.TextSize = 13
	statsLabel.TextXAlignment = Enum.TextXAlignment.Left
	statsLabel.ZIndex = 44
	statsLabel.Parent = card

	if opts.SubText and #opts.SubText > 0 then
		local subLabel = Instance.new("TextLabel")
		subLabel.Name = "SubText"
		subLabel.Position = UDim2.fromOffset(18, 51)
		subLabel.Size = UDim2.new(1, -184, 0, 16)
		subLabel.BackgroundTransparency = 1
		subLabel.Font = UIConfig.Fonts.Body
		subLabel.Text = opts.SubText
		subLabel.TextColor3 = UIConfig.Colors.AccentGold
		subLabel.TextSize = 12
		subLabel.TextXAlignment = Enum.TextXAlignment.Left
		subLabel.ZIndex = 44
		subLabel.Parent = card
	end

	local actionBtn = Instance.new("TextButton")
	actionBtn.Name = "ActionButton"
	actionBtn.AnchorPoint = Vector2.new(1, 0.5)
	actionBtn.Position = UDim2.new(1, -12, 0.5, 0)
	actionBtn.Size = UDim2.fromOffset(142, 42)
	actionBtn.BackgroundColor3 = opts.ButtonBg
	actionBtn.AutoButtonColor = opts.ButtonEnabled
	actionBtn.Active = opts.ButtonEnabled
	actionBtn.Font = UIConfig.Fonts.Heading
	actionBtn.Text = opts.ButtonText
	actionBtn.TextColor3 = opts.ButtonTextColor
	actionBtn.TextSize = 13
	actionBtn.ZIndex = 44
	actionBtn.Parent = card
	createCorner(actionBtn, UIConfig.CornerRadius.Small)
	createStroke(actionBtn, opts.ButtonBorder, UIConfig.StrokeThickness.Thin)

	if opts.ButtonEnabled and opts.OnClick then
		local clickFn = opts.OnClick
		table.insert(internal._cardConnections, actionBtn.Activated:Connect(clickFn))
	end
end

local function updateTabStyles(internal: ShopViewInternal)
	for tabKey, btn in internal._tabButtons do
		local stroke = internal._tabStrokes[tabKey]
		local active = tabKey == internal._activeTab
		if active then
			btn.BackgroundColor3 = UIConfig.Colors.PanelBgLight
			btn.TextColor3 = UIConfig.Colors.AccentGold
			if stroke then
				stroke.Color = UIConfig.Colors.AccentGold
			end
		else
			btn.BackgroundColor3 = UIConfig.Colors.PanelBgDark
			btn.TextColor3 = UIConfig.Colors.TextSecondary
			if stroke then
				stroke.Color = UIConfig.Colors.PanelStroke
			end
		end
	end
end

local function renderShoesTab(internal: ShopViewInternal, profile: Types.PlayerProfile)
	local equippedDef = ShoesData.GetById(profile.EquippedShoe)
		or ShoesData.GetById(ShoesData.DefaultId)
	local baseSpeed = if equippedDef then equippedDef.WalkSpeedBonus else 0
	local baseJump = if equippedDef then equippedDef.JumpHeightBonus else 0

	internal._summaryLabel.Text = string.format(
		"Varustettu: %s (+%d Speed, +%.1f Jump)",
		if equippedDef then equippedDef.DisplayName else profile.EquippedShoe,
		baseSpeed,
		baseJump
	)

	for index, def in ShoesData.List do
		local owned = profile.OwnedShoes[def.Id] == true
		local equipped = profile.EquippedShoe == def.Id
		local affordable = profile.Coins >= def.Cost

		local speedDiff = formatSignedDiff(def.WalkSpeedBonus - baseSpeed, 0)
		local jumpDiff = formatSignedDiff(def.JumpHeightBonus - baseJump, 1)
		local statsText = string.format(
			"Nopeus +%d%s  •  Hyppy +%.1f%s",
			def.WalkSpeedBonus,
			speedDiff,
			def.JumpHeightBonus,
			jumpDiff
		)
		local subText = "Kyky: " .. (ABILITY_LABELS[def.Ability] or def.Ability)

		local btnText = "OSTA · " .. formatNumber(def.Cost) .. " C"
		local btnBg = UIConfig.Colors.PanelBgDark
		local btnTxtColor = UIConfig.Colors.AccentGold
		local btnBorder = UIConfig.Colors.AccentGold
		local btnEnabled = true
		local onClick: (() -> ())? = nil

		if equipped then
			btnText = "VARUSTETTU"
			btnBg = Color3.fromRGB(24, 58, 42)
			btnTxtColor = UIConfig.Colors.AccentGreen
			btnBorder = UIConfig.Colors.AccentGreen
			btnEnabled = false
		elseif owned then
			btnText = "VARUSTA"
			btnBg = Color3.fromRGB(22, 48, 68)
			btnTxtColor = UIConfig.Colors.AccentCyan
			btnBorder = UIConfig.Colors.AccentCyan
			onClick = function()
				internal._callbacks.OnEquip("Shoe", def.Id, true)
			end
		elseif def.BossDropOnly then
			btnText = "BOSS-DROP"
			btnTxtColor = UIConfig.Colors.AccentPurple
			btnBorder = UIConfig.Colors.AccentPurple
			btnEnabled = false
		else
			if not affordable then
				btnTxtColor = UIConfig.Colors.TextMuted
				btnBorder = UIConfig.Colors.PanelStroke
			end
			onClick = function()
				internal._callbacks.OnBuy("Shoe", def.Id)
			end
		end

		createItemCard(internal, {
			LayoutOrder = index,
			Title = def.DisplayName,
			Rarity = def.Rarity,
			StatsText = statsText,
			SubText = subText,
			ButtonText = btnText,
			ButtonBg = btnBg,
			ButtonTextColor = btnTxtColor,
			ButtonBorder = btnBorder,
			ButtonEnabled = btnEnabled,
			OnClick = onClick,
		})
	end
end

local function renderWeaponsTab(internal: ShopViewInternal, profile: Types.PlayerProfile)
	local equippedDef = WeaponsData.GetById(profile.EquippedWeapon)
		or WeaponsData.GetById(WeaponsData.DefaultId)
	local baseDmg = if equippedDef then equippedDef.BossDamage else 0
	local baseRate = if equippedDef then equippedDef.FireRate else 1

	internal._summaryLabel.Text = string.format(
		"Varustettu: %s (%d DMG, %.1f/s)",
		if equippedDef then equippedDef.DisplayName else profile.EquippedWeapon,
		baseDmg,
		baseRate
	)

	for index, def in WeaponsData.List do
		local owned = profile.OwnedWeapons[def.Id] == true
		local equipped = profile.EquippedWeapon == def.Id
		local affordable = profile.Coins >= def.Cost

		local dmgDiff = formatSignedDiff(def.BossDamage - baseDmg, 0)
		local rateDiff = formatSignedDiff(def.FireRate - baseRate, 1)
		local statsText = string.format(
			"Boss DMG %d%s  •  Tulinopeus %.1f/s%s",
			def.BossDamage,
			dmgDiff,
			def.FireRate,
			rateDiff
		)
		local subText = string.format(
			"PvP-tönäisy: %d  •  Kantama: %d stud",
			def.PvpKnockback,
			def.RangeStuds
		)

		local btnText = "OSTA · " .. formatNumber(def.Cost) .. " C"
		local btnBg = UIConfig.Colors.PanelBgDark
		local btnTxtColor = UIConfig.Colors.AccentGold
		local btnBorder = UIConfig.Colors.AccentGold
		local btnEnabled = true
		local onClick: (() -> ())? = nil

		if equipped then
			btnText = "VARUSTETTU"
			btnBg = Color3.fromRGB(24, 58, 42)
			btnTxtColor = UIConfig.Colors.AccentGreen
			btnBorder = UIConfig.Colors.AccentGreen
			btnEnabled = false
		elseif owned then
			btnText = "VARUSTA"
			btnBg = Color3.fromRGB(22, 48, 68)
			btnTxtColor = UIConfig.Colors.AccentCyan
			btnBorder = UIConfig.Colors.AccentCyan
			onClick = function()
				internal._callbacks.OnEquip("Weapon", def.Id, true)
			end
		elseif def.BossDropOnly then
			btnText = "BOSS-DROP"
			btnTxtColor = UIConfig.Colors.AccentPurple
			btnBorder = UIConfig.Colors.AccentPurple
			btnEnabled = false
		else
			if not affordable then
				btnTxtColor = UIConfig.Colors.TextMuted
				btnBorder = UIConfig.Colors.PanelStroke
			end
			onClick = function()
				internal._callbacks.OnBuy("Weapon", def.Id)
			end
		end

		createItemCard(internal, {
			LayoutOrder = index,
			Title = def.DisplayName,
			Rarity = def.Rarity,
			StatsText = statsText,
			SubText = subText,
			ButtonText = btnText,
			ButtonBg = btnBg,
			ButtonTextColor = btnTxtColor,
			ButtonBorder = btnBorder,
			ButtonEnabled = btnEnabled,
			OnClick = onClick,
		})
	end
end

local function renderPetsTab(internal: ShopViewInternal, profile: Types.PlayerProfile)
	local equippedCount = 0
	for _, petInst in profile.OwnedPets do
		if petInst.Equipped then
			equippedCount += 1
		end
	end

	internal._summaryLabel.Text = string.format(
		"Varustetut petit: %d / %d  •  Omistettuja: %d",
		equippedCount,
		Config.MaxEquippedPets,
		#profile.OwnedPets
	)

	local order = 1
	if #profile.OwnedPets > 0 then
		createSectionHeader(internal._scrollFrame, "OMAT PETIT", order)
		order += 1

		for _, petInst in profile.OwnedPets do
			local def = PetsData.GetById(petInst.PetId)
			if not def then
				continue
			end

			local statsText = string.format(
				"+%d%% Kolikot  •  +%d Boss DPS  •  +%.1f Nopeus",
				math.round(def.CoinMultiplierBonus * 100),
				def.BossDpsBonus,
				def.SpeedBonus
			)
			local equipped = petInst.Equipped
			local canEquipMore = equippedCount < Config.MaxEquippedPets

			local btnText = if equipped then "POISTA KÄYTÖSTÄ" else "VARUSTA"
			local btnBg = if equipped
				then Color3.fromRGB(64, 28, 36)
				else Color3.fromRGB(22, 48, 68)
			local btnTxtColor = if equipped
				then UIConfig.Colors.AccentRed
				else (if canEquipMore
					then UIConfig.Colors.AccentCyan
					else UIConfig.Colors.TextMuted)
			local btnBorder = if equipped
				then UIConfig.Colors.AccentRed
				else (if canEquipMore
					then UIConfig.Colors.AccentCyan
					else UIConfig.Colors.PanelStroke)

			local instanceId = petInst.InstanceId
			local nextEquip = not equipped
			createItemCard(internal, {
				LayoutOrder = order,
				Title = def.DisplayName,
				Rarity = def.Rarity,
				StatsText = statsText,
				SubText = if equipped then "Aktiivinen mukana" else "Repussa",
				ButtonText = btnText,
				ButtonBg = btnBg,
				ButtonTextColor = btnTxtColor,
				ButtonBorder = btnBorder,
				ButtonEnabled = equipped or canEquipMore,
				OnClick = function()
					internal._callbacks.OnEquip("Pet", instanceId, nextEquip)
				end,
			})
			order += 1
		end
	end

	createSectionHeader(internal._scrollFrame, "PET-KAUPPA", order)
	order += 1

	for _, def in PetsData.List do
		local affordable = profile.Coins >= def.Cost
		local statsText = string.format(
			"+%d%% Kolikot  •  +%d Boss DPS  •  +%.1f Nopeus",
			math.round(def.CoinMultiplierBonus * 100),
			def.BossDpsBonus,
			def.SpeedBonus
		)

		local btnText = "OSTA · " .. formatNumber(def.Cost) .. " C"
		local btnBg = UIConfig.Colors.PanelBgDark
		local btnTxtColor = if affordable
			then UIConfig.Colors.AccentGold
			else UIConfig.Colors.TextMuted
		local btnBorder = if affordable
			then UIConfig.Colors.AccentGold
			else UIConfig.Colors.PanelStroke
		local btnEnabled = true
		local onClick: (() -> ())? = nil

		if def.BossDropOnly then
			btnText = "W2 BOSS-DROP"
			btnTxtColor = UIConfig.Colors.AccentPurple
			btnBorder = UIConfig.Colors.AccentPurple
			btnEnabled = false
		else
			local petId = def.Id
			onClick = function()
				internal._callbacks.OnBuy("Pet", petId)
			end
		end

		createItemCard(internal, {
			LayoutOrder = order,
			Title = def.DisplayName,
			Rarity = def.Rarity,
			StatsText = statsText,
			SubText = if def.BossDropOnly
				then "Harvinainen pudotus World 2 Bossilta"
				else "Varustuu automaattisesti jos tilaa (< 3)",
			ButtonText = btnText,
			ButtonBg = btnBg,
			ButtonTextColor = btnTxtColor,
			ButtonBorder = btnBorder,
			ButtonEnabled = btnEnabled,
			OnClick = onClick,
		})
		order += 1
	end
end

local function renderInternal(internal: ShopViewInternal)
	local profile = internal._lastProfile
	if not profile or internal._destroyed then
		return
	end

	internal._coinsLabel.Text = formatNumber(profile.Coins) .. " C"
	updateTabStyles(internal)
	clearCards(internal)

	if internal._activeTab == "Shoe" then
		renderShoesTab(internal, profile)
	elseif internal._activeTab == "Weapon" then
		renderWeaponsTab(internal, profile)
	else
		renderPetsTab(internal, profile)
	end
end

function ShopInventoryView.new(
	parent: Instance,
	callbacks: ShopCallbacks
): ShopInventoryViewInstance
	local backdrop = Instance.new("Frame")
	backdrop.Name = "ShopInventoryModal"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(8, 10, 18)
	backdrop.BackgroundTransparency = 0.45
	backdrop.BorderSizePixel = 0
	backdrop.Visible = false
	backdrop.ZIndex = 40
	backdrop.Parent = parent

	local panel = Instance.new("Frame")
	panel.Name = "ShopPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(660, 444)
	panel.BackgroundColor3 = UIConfig.Colors.PanelBg
	panel.BackgroundTransparency = 0.04
	panel.BorderSizePixel = 0
	panel.ZIndex = 41
	panel.Parent = backdrop
	createCorner(panel, UIConfig.CornerRadius.Large)
	createStroke(panel, UIConfig.Colors.AccentGold, UIConfig.StrokeThickness.Medium)

	-- Header
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Position = UDim2.fromOffset(18, 14)
	header.Size = UDim2.new(1, -36, 0, 36)
	header.BackgroundTransparency = 1
	header.ZIndex = 42
	header.Parent = panel

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.fromScale(0.55, 1)
	title.BackgroundTransparency = 1
	title.Font = UIConfig.Fonts.Title
	title.Text = "VARUSTEET & KAUPPA"
	title.TextColor3 = UIConfig.Colors.TextPrimary
	title.TextSize = 24
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 42
	title.Parent = header

	local coinsLabel = Instance.new("TextLabel")
	coinsLabel.Name = "CoinsBalance"
	coinsLabel.AnchorPoint = Vector2.new(1, 0.5)
	coinsLabel.Position = UDim2.new(1, -48, 0.5, 0)
	coinsLabel.Size = UDim2.fromOffset(140, 30)
	coinsLabel.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	coinsLabel.Font = UIConfig.Fonts.Title
	coinsLabel.Text = "0 C"
	coinsLabel.TextColor3 = UIConfig.Colors.AccentGold
	coinsLabel.TextSize = 17
	coinsLabel.ZIndex = 42
	coinsLabel.Parent = header
	createCorner(coinsLabel, UIConfig.CornerRadius.Small)
	createStroke(coinsLabel, UIConfig.Colors.AccentGold, UIConfig.StrokeThickness.Thin)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseButton"
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.fromScale(1, 0.5)
	closeBtn.Size = UDim2.fromOffset(34, 34)
	closeBtn.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	closeBtn.Font = UIConfig.Fonts.Heading
	closeBtn.Text = "X"
	closeBtn.TextColor3 = UIConfig.Colors.AccentRed
	closeBtn.TextSize = 16
	closeBtn.ZIndex = 42
	closeBtn.Parent = header
	createCorner(closeBtn, UIConfig.CornerRadius.Small)
	createStroke(closeBtn, UIConfig.Colors.AccentRed, UIConfig.StrokeThickness.Thin)

	-- Tab Bar (3 tabs: Kengät, Aseet, Petit)
	local tabBar = Instance.new("Frame")
	tabBar.Name = "TabBar"
	tabBar.Position = UDim2.fromOffset(18, 58)
	tabBar.Size = UDim2.new(1, -36, 0, 38)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 42
	tabBar.Parent = panel

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 10)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabBar

	local tabButtons: { [Types.GearCategory]: TextButton } = {}
	local tabStrokes: { [Types.GearCategory]: UIStroke } = {}

	-- Summary strip
	local summaryLabel = Instance.new("TextLabel")
	summaryLabel.Name = "SummaryStrip"
	summaryLabel.Position = UDim2.fromOffset(18, 102)
	summaryLabel.Size = UDim2.new(1, -36, 0, 22)
	summaryLabel.BackgroundTransparency = 1
	summaryLabel.Font = UIConfig.Fonts.Heading
	summaryLabel.Text = ""
	summaryLabel.TextColor3 = UIConfig.Colors.TextSecondary
	summaryLabel.TextSize = 13
	summaryLabel.TextXAlignment = Enum.TextXAlignment.Left
	summaryLabel.ZIndex = 42
	summaryLabel.Parent = panel

	-- Scrollable card list
	local scrollFrame = Instance.new("ScrollingFrame")
	scrollFrame.Name = "ItemsList"
	scrollFrame.Position = UDim2.fromOffset(18, 128)
	scrollFrame.Size = UDim2.new(1, -36, 1, -144)
	scrollFrame.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	scrollFrame.BackgroundTransparency = 0.25
	scrollFrame.BorderSizePixel = 0
	scrollFrame.ScrollBarThickness = 6
	scrollFrame.ScrollBarImageColor3 = UIConfig.Colors.AccentCyan
	scrollFrame.CanvasSize = UDim2.fromOffset(0, 0)
	scrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scrollFrame.ZIndex = 42
	scrollFrame.Parent = panel
	createCorner(scrollFrame, UIConfig.CornerRadius.Medium)

	local listLayout = Instance.new("UIListLayout")
	listLayout.FillDirection = Enum.FillDirection.Vertical
	listLayout.Padding = UDim.new(0, 10)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = scrollFrame

	local listPad = Instance.new("UIPadding")
	listPad.PaddingTop = UDim.new(0, 10)
	listPad.PaddingBottom = UDim.new(0, 10)
	listPad.PaddingLeft = UDim.new(0, 10)
	listPad.PaddingRight = UDim.new(0, 12)
	listPad.Parent = scrollFrame

	local self: ShopViewInternal = setmetatable({
		_backdrop = backdrop,
		_panel = panel,
		_coinsLabel = coinsLabel,
		_summaryLabel = summaryLabel,
		_scrollFrame = scrollFrame,
		_tabButtons = tabButtons,
		_tabStrokes = tabStrokes,
		_activeTab = "Shoe" :: Types.GearCategory,
		_lastProfile = nil,
		_callbacks = callbacks,
		_cardConnections = {},
		_connections = {},
		_destroyed = false,
	}, ShopInventoryView) :: any

	for index, tabDef in TAB_ORDER do
		local btn = Instance.new("TextButton")
		btn.Name = "Tab_" .. tabDef.Key
		btn.Size = UDim2.new(0.333, -7, 1, 0)
		btn.BackgroundColor3 = UIConfig.Colors.PanelBgDark
		btn.Font = UIConfig.Fonts.Heading
		btn.Text = tabDef.Label
		btn.TextColor3 = UIConfig.Colors.TextSecondary
		btn.TextSize = 15
		btn.LayoutOrder = index
		btn.ZIndex = 42
		btn.Parent = tabBar
		createCorner(btn, UIConfig.CornerRadius.Small)
		local stroke = createStroke(btn, UIConfig.Colors.PanelStroke, UIConfig.StrokeThickness.Thin)

		tabButtons[tabDef.Key] = btn
		tabStrokes[tabDef.Key] = stroke

		local targetKey = tabDef.Key
		table.insert(
			self._connections,
			btn.Activated:Connect(function()
				self._activeTab = targetKey
				renderInternal(self)
			end)
		)
	end

	table.insert(
		self._connections,
		closeBtn.Activated:Connect(function()
			ShopInventoryView.Close(self)
		end)
	)

	updateTabStyles(self)
	return self
end

function ShopInventoryView.Open(self: ShopInventoryViewInstance, tab: Types.GearCategory?)
	local internal = self :: ShopViewInternal
	if internal._destroyed then
		return
	end
	if tab then
		internal._activeTab = tab
	end
	internal._backdrop.Visible = true
	renderInternal(internal)
end

function ShopInventoryView.Close(self: ShopInventoryViewInstance)
	local internal = self :: ShopViewInternal
	if internal._destroyed then
		return
	end
	internal._backdrop.Visible = false
	if internal._callbacks.OnClose then
		internal._callbacks.OnClose()
	end
end

function ShopInventoryView.Toggle(self: ShopInventoryViewInstance, tab: Types.GearCategory?)
	local internal = self :: ShopViewInternal
	if internal._backdrop.Visible then
		if tab and tab ~= internal._activeTab then
			internal._activeTab = tab
			renderInternal(internal)
		else
			ShopInventoryView.Close(self)
		end
	else
		ShopInventoryView.Open(self, tab)
	end
end

function ShopInventoryView.IsOpen(self: ShopInventoryViewInstance): boolean
	local internal = self :: ShopViewInternal
	return not internal._destroyed and internal._backdrop.Visible
end

function ShopInventoryView.GetActiveTab(self: ShopInventoryViewInstance): Types.GearCategory
	local internal = self :: ShopViewInternal
	return internal._activeTab
end

function ShopInventoryView.Render(self: ShopInventoryViewInstance, profile: Types.PlayerProfile)
	local internal = self :: ShopViewInternal
	internal._lastProfile = profile
	if internal._backdrop.Visible then
		renderInternal(internal)
	end
end

function ShopInventoryView.Destroy(self: ShopInventoryViewInstance)
	local internal = self :: ShopViewInternal
	if internal._destroyed then
		return
	end
	internal._destroyed = true

	clearCards(internal)
	for _, conn in internal._connections do
		conn:Disconnect()
	end
	table.clear(internal._connections)

	if internal._backdrop.Parent ~= nil then
		internal._backdrop:Destroy()
	end
end

return table.freeze(ShopInventoryView)
