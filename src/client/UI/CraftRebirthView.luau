--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local PetsData = require(DataFolder:WaitForChild("Pets") :: ModuleScript)

export type CraftTab = "Fusion" | "Rebirth" | "Trails"
export type FusionTier = "Shiny" | "Golden"

export type TrailDef = {
	Id: string,
	DisplayName: string,
	RequiredRebirths: number,
	PrimaryColor: Color3,
	SecondaryColor: Color3,
	Description: string,
}

export type CraftRebirthState = {
	RebirthCount: number,
	RebirthCost: number,
	MaxRebirths: number,
	CoinBonusPerRebirth: number,
	SpeedBonusPerRebirth: number,
	UnlockedTrails: { [string]: boolean },
	EquippedTrail: string,
	PetTiers: { [string]: string }, -- InstanceId or PetId -> "Normal" | "Shiny" | "Golden"
	ShinyCost: number,
	ShinyUpgradeCost: number,
	GoldenCost: number,
	GoldenUpgradeCost: number,
	PetsNeededForFusion: number,
}

export type CraftRebirthCallbacks = {
	OnCraftPet: (petId: string, targetTier: FusionTier) -> (),
	OnRebirth: () -> (),
	OnEquipTrail: (trailId: string) -> (),
	OnClose: (() -> ())?,
}

export type CraftRebirthViewInstance = {
	Open: (self: CraftRebirthViewInstance, tab: CraftTab?) -> (),
	Close: (self: CraftRebirthViewInstance) -> (),
	Toggle: (self: CraftRebirthViewInstance, tab: CraftTab?) -> (),
	IsOpen: (self: CraftRebirthViewInstance) -> boolean,
	Render: (
		self: CraftRebirthViewInstance,
		profile: Types.PlayerProfile,
		state: CraftRebirthState
	) -> (),
	Destroy: (self: CraftRebirthViewInstance) -> (),
}

type ViewInternal = CraftRebirthViewInstance & {
	_backdrop: Frame,
	_coinsLabel: TextLabel,
	_summaryLabel: TextLabel,
	_scrollFrame: ScrollingFrame,
	_tabButtons: { [CraftTab]: TextButton },
	_tabStrokes: { [CraftTab]: UIStroke },
	_activeTab: CraftTab,
	_lastProfile: Types.PlayerProfile?,
	_lastState: CraftRebirthState?,
	_callbacks: CraftRebirthCallbacks,
	_cardConnections: { RBXScriptConnection },
	_connections: { RBXScriptConnection },
	_destroyed: boolean,
}

local TRAIL_DEFS: { TrailDef } = table.freeze({
	table.freeze({
		Id = "NeonGreen",
		DisplayName = "Neon Kapustochka",
		RequiredRebirths = 1,
		PrimaryColor = Color3.fromRGB(70, 255, 130),
		SecondaryColor = Color3.fromRGB(16, 185, 110),
		Description = "Crisp neon cabbage speed ribbon.",
	}),
	table.freeze({
		Id = "GoldenKapustochka",
		DisplayName = "Golden Kapustochka",
		RequiredRebirths = 2,
		PrimaryColor = Color3.fromRGB(255, 224, 65),
		SecondaryColor = Color3.fromRGB(120, 255, 110),
		Description = "Legendary golden leaf trail blessed by Patrik.",
	}),
	table.freeze({
		Id = "PhonkMagenta",
		DisplayName = "Phonk Magenta",
		RequiredRebirths = 3,
		PrimaryColor = Color3.fromRGB(245, 70, 255),
		SecondaryColor = Color3.fromRGB(70, 225, 255),
		Description = "134 BPM bass-reactive cyberpunk afterglow.",
	}),
	table.freeze({
		Id = "CosmicFlame",
		DisplayName = "Cosmic Flame",
		RequiredRebirths = 5,
		PrimaryColor = Color3.fromRGB(255, 120, 45),
		SecondaryColor = Color3.fromRGB(255, 45, 115),
		Description = "Solar magma wake from the Lava Citadel.",
	}),
})

local TAB_ORDER: { { Key: CraftTab, Label: string } } = {
	{ Key = "Fusion", Label = "PET FUSION" },
	{ Key = "Rebirth", Label = "REBIRTH" },
	{ Key = "Trails", Label = "TRAILS" },
}

local CraftRebirthView = {
	Trails = TRAIL_DEFS,
}
CraftRebirthView.__index = CraftRebirthView

function CraftRebirthView.GetTrailById(trailId: string): TrailDef?
	for _, def in TRAIL_DEFS do
		if def.Id == trailId then
			return def
		end
	end
	return nil
end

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

local function clearCards(internal: ViewInternal)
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

local function updateTabStyles(internal: ViewInternal)
	for key, btn in internal._tabButtons do
		local stroke = internal._tabStrokes[key]
		local active = key == internal._activeTab
		if active then
			btn.BackgroundColor3 = UIConfig.Colors.PanelBgLight
			btn.TextColor3 = UIConfig.Colors.AccentGreen
			if stroke then
				stroke.Color = UIConfig.Colors.AccentGreen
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

local function getPetTier(petInst: Types.PetInstance, state: CraftRebirthState): string
	local byInst = state.PetTiers[petInst.InstanceId]
	if typeof(byInst) == "string" then
		return byInst
	end
	local rawInst = petInst :: any
	if typeof(rawInst.Tier) == "string" then
		return rawInst.Tier
	end
	return "Normal"
end

local function renderFusionTab(
	internal: ViewInternal,
	profile: Types.PlayerProfile,
	state: CraftRebirthState
)
	internal._summaryLabel.Text =
		"Fuse 2 matching pets (discount) or upgrade 1 pet into SHINY (1.5x) & GOLDEN (2.25x)!"

	-- Count Normal / Shiny / Golden per PetId
	local counts: { [string]: { Normal: number, Shiny: number, Golden: number } } = {}
	for _, petInst in profile.OwnedPets do
		local bucket = counts[petInst.PetId]
		if not bucket then
			bucket = { Normal = 0, Shiny = 0, Golden = 0 }
			counts[petInst.PetId] = bucket
		end
		local tier = getPetTier(petInst, state)
		if tier == "Golden" then
			bucket.Golden += 1
		elseif tier == "Shiny" then
			bucket.Shiny += 1
		else
			bucket.Normal += 1
		end
	end

	local order = 1
	local renderedAny = false

	for _, def in PetsData.List do
		local bucket = counts[def.Id]
		if not bucket then
			continue
		end
		renderedAny = true

		local card = Instance.new("Frame")
		card.Name = "FusionCard_" .. def.Id
		card.Size = UDim2.new(1, 0, 0, 84)
		card.BackgroundColor3 = UIConfig.Colors.PanelBgLight
		card.BackgroundTransparency = 0.06
		card.BorderSizePixel = 0
		card.LayoutOrder = order
		card.ZIndex = 43
		card.Parent = internal._scrollFrame
		createCorner(card, UIConfig.CornerRadius.Medium)
		createStroke(
			card,
			UIConfig.RarityColors[def.Rarity] or UIConfig.Colors.PanelStroke,
			UIConfig.StrokeThickness.Thin
		)
		order += 1

		local title = Instance.new("TextLabel")
		title.Position = UDim2.fromOffset(14, 8)
		title.Size = UDim2.new(1, -280, 0, 22)
		title.BackgroundTransparency = 1
		title.Font = UIConfig.Fonts.Heading
		title.Text = string.format("%s [%s]", def.DisplayName, def.Rarity)
		title.TextColor3 = UIConfig.Colors.TextPrimary
		title.TextSize = 15
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.ZIndex = 44
		title.Parent = card

		local invLine = Instance.new("TextLabel")
		invLine.Position = UDim2.fromOffset(14, 32)
		invLine.Size = UDim2.new(1, -280, 0, 18)
		invLine.BackgroundTransparency = 1
		invLine.Font = UIConfig.Fonts.Body
		invLine.Text = string.format(
			"Owned: %d Normal  •  %d Shiny  •  %d Golden",
			bucket.Normal,
			bucket.Shiny,
			bucket.Golden
		)
		invLine.TextColor3 = UIConfig.Colors.AccentCyan
		invLine.TextSize = 12
		invLine.TextXAlignment = Enum.TextXAlignment.Left
		invLine.ZIndex = 44
		invLine.Parent = card

		local bonusLine = Instance.new("TextLabel")
		bonusLine.Position = UDim2.fromOffset(14, 54)
		bonusLine.Size = UDim2.new(1, -280, 0, 18)
		bonusLine.BackgroundTransparency = 1
		bonusLine.Font = UIConfig.Fonts.Body
		bonusLine.Text = string.format(
			"Shiny: +%d DPS (1.5x)  •  Golden: +%d DPS (2.25x)",
			math.round(def.BossDpsBonus * 1.5),
			math.round(def.BossDpsBonus * 2.25)
		)
		bonusLine.TextColor3 = UIConfig.Colors.AccentGold
		bonusLine.TextSize = 12
		bonusLine.TextXAlignment = Enum.TextXAlignment.Left
		bonusLine.ZIndex = 44
		bonusLine.Parent = card

		local shinyPrice = if bucket.Normal >= 2 then state.ShinyCost else state.ShinyUpgradeCost
		local canShiny = bucket.Normal >= 1 and profile.Coins >= shinyPrice
		local shinyBtn = Instance.new("TextButton")
		shinyBtn.Name = "FuseShinyButton"
		shinyBtn.AnchorPoint = Vector2.new(1, 0.5)
		shinyBtn.Position = UDim2.new(1, -138, 0.5, 0)
		shinyBtn.Size = UDim2.fromOffset(120, 46)
		shinyBtn.BackgroundColor3 = if canShiny
			then Color3.fromRGB(24, 58, 86)
			else UIConfig.Colors.PanelBgDark
		shinyBtn.AutoButtonColor = canShiny
		shinyBtn.Active = canShiny
		shinyBtn.Font = UIConfig.Fonts.Heading
		shinyBtn.Text = string.format("SHINY (1.5x)\n%s C", formatNumber(shinyPrice))
		shinyBtn.TextColor3 = if canShiny
			then UIConfig.Colors.AccentCyan
			else UIConfig.Colors.TextMuted
		shinyBtn.TextSize = 12
		shinyBtn.ZIndex = 44
		shinyBtn.Parent = card
		createCorner(shinyBtn, UIConfig.CornerRadius.Small)
		createStroke(
			shinyBtn,
			if canShiny then UIConfig.Colors.AccentCyan else UIConfig.Colors.PanelStroke,
			UIConfig.StrokeThickness.Thin
		)

		local petId = def.Id
		if canShiny then
			table.insert(
				internal._cardConnections,
				shinyBtn.Activated:Connect(function()
					internal._callbacks.OnCraftPet(petId, "Shiny")
				end)
			)
		end

		local goldPrice = if bucket.Shiny >= 2 then state.GoldenCost else state.GoldenUpgradeCost
		local canGolden = bucket.Shiny >= 1 and profile.Coins >= goldPrice
		local goldBtn = Instance.new("TextButton")
		goldBtn.Name = "FuseGoldenButton"
		goldBtn.AnchorPoint = Vector2.new(1, 0.5)
		goldBtn.Position = UDim2.new(1, -10, 0.5, 0)
		goldBtn.Size = UDim2.fromOffset(120, 46)
		goldBtn.BackgroundColor3 = if canGolden
			then Color3.fromRGB(68, 48, 16)
			else UIConfig.Colors.PanelBgDark
		goldBtn.AutoButtonColor = canGolden
		goldBtn.Active = canGolden
		goldBtn.Font = UIConfig.Fonts.Heading
		goldBtn.Text = string.format("GOLDEN (2.25x)\n%s C", formatNumber(goldPrice))
		goldBtn.TextColor3 = if canGolden
			then UIConfig.Colors.AccentGold
			else UIConfig.Colors.TextMuted
		goldBtn.TextSize = 12
		goldBtn.ZIndex = 44
		goldBtn.Parent = card
		createCorner(goldBtn, UIConfig.CornerRadius.Small)
		createStroke(
			goldBtn,
			if canGolden then UIConfig.Colors.AccentGold else UIConfig.Colors.PanelStroke,
			UIConfig.StrokeThickness.Thin
		)

		if canGolden then
			table.insert(
				internal._cardConnections,
				goldBtn.Activated:Connect(function()
					internal._callbacks.OnCraftPet(petId, "Golden")
				end)
			)
		end
	end

	if not renderedAny then
		local empty = Instance.new("TextLabel")
		empty.Name = "EmptyFusion"
		empty.Size = UDim2.new(1, 0, 0, 120)
		empty.BackgroundTransparency = 1
		empty.Font = UIConfig.Fonts.Heading
		empty.Text = "Buy or drop pets first, then bring duplicates here for Shiny & Golden fusion."
		empty.TextColor3 = UIConfig.Colors.TextMuted
		empty.TextSize = 15
		empty.TextWrapped = true
		empty.ZIndex = 44
		empty.Parent = internal._scrollFrame
	end
end

local function renderRebirthTab(
	internal: ViewInternal,
	profile: Types.PlayerProfile,
	state: CraftRebirthState
)
	local coinPct = math.round(state.RebirthCount * state.CoinBonusPerRebirth * 100)
	local speedBonus = state.RebirthCount * state.SpeedBonusPerRebirth
	internal._summaryLabel.Text = string.format(
		"Current Rebirths: %d / %d  •  Active Boost: +%d%% Coins, +%.1f Speed",
		state.RebirthCount,
		state.MaxRebirths,
		coinPct,
		speedBonus
	)

	local hero = Instance.new("Frame")
	hero.Name = "RebirthHeroCard"
	hero.Size = UDim2.new(1, 0, 0, 232)
	hero.BackgroundColor3 = Color3.fromRGB(24, 34, 52)
	hero.BorderSizePixel = 0
	hero.LayoutOrder = 1
	hero.ZIndex = 43
	hero.Parent = internal._scrollFrame
	createCorner(hero, UIConfig.CornerRadius.Large)
	createStroke(hero, UIConfig.Colors.AccentGreen, UIConfig.StrokeThickness.Medium)

	local headline = Instance.new("TextLabel")
	headline.Position = UDim2.fromOffset(18, 14)
	headline.Size = UDim2.new(1, -36, 0, 30)
	headline.BackgroundTransparency = 1
	headline.Font = UIConfig.Fonts.Title
	headline.Text = string.format("REBIRTH TIER %d", state.RebirthCount)
	headline.TextColor3 = UIConfig.Colors.AccentGreen
	headline.TextSize = 24
	headline.TextXAlignment = Enum.TextXAlignment.Left
	headline.ZIndex = 44
	headline.Parent = hero

	local nextCoinPct = math.round((state.RebirthCount + 1) * state.CoinBonusPerRebirth * 100)
	local nextSpeed = (state.RebirthCount + 1) * state.SpeedBonusPerRebirth

	local nextTrailText = "All cosmetic trails unlocked!"
	for _, trail in TRAIL_DEFS do
		if trail.RequiredRebirths > state.RebirthCount then
			nextTrailText = string.format(
				"Next Trail Unlock: %s (Rebirth %d)",
				trail.DisplayName,
				trail.RequiredRebirths
			)
			break
		end
	end

	local details = Instance.new("TextLabel")
	details.Position = UDim2.fromOffset(18, 50)
	details.Size = UDim2.new(1, -36, 0, 86)
	details.BackgroundTransparency = 1
	details.Font = UIConfig.Fonts.Body
	details.Text = string.format(
		"Permanent Upgrade on Next Rebirth:\n• Coin Multiplier: +%d%% → +%d%%\n• Base WalkSpeed: +%.1f → +%.1f\n• %s",
		coinPct,
		nextCoinPct,
		speedBonus,
		nextSpeed,
		nextTrailText
	)
	details.TextColor3 = UIConfig.Colors.TextPrimary
	details.TextSize = 14
	details.TextWrapped = true
	details.TextXAlignment = Enum.TextXAlignment.Left
	details.TextYAlignment = Enum.TextYAlignment.Top
	details.ZIndex = 44
	details.Parent = hero

	local atMax = state.RebirthCount >= state.MaxRebirths
	local canAfford = (not atMax) and profile.Coins >= state.RebirthCost

	local btn = Instance.new("TextButton")
	btn.Name = "RebirthActionButton"
	btn.AnchorPoint = Vector2.new(0.5, 1)
	btn.Position = UDim2.new(0.5, 0, 1, -40)
	btn.Size = UDim2.fromOffset(270, 48)
	btn.BackgroundColor3 = if canAfford
		then Color3.fromRGB(28, 138, 76)
		else UIConfig.Colors.PanelBgDark
	btn.AutoButtonColor = canAfford
	btn.Active = canAfford
	btn.Font = UIConfig.Fonts.Title
	btn.Text = if atMax
		then "MAX REBIRTH REACHED"
		else string.format("REBIRTH  •  %s C", formatNumber(state.RebirthCost))
	btn.TextColor3 = if canAfford then Color3.fromRGB(255, 255, 255) else UIConfig.Colors.TextMuted
	btn.TextSize = 18
	btn.ZIndex = 44
	btn.Parent = hero
	createCorner(btn, UIConfig.CornerRadius.Medium)
	createStroke(
		btn,
		if canAfford then UIConfig.Colors.AccentGreen else UIConfig.Colors.PanelStroke,
		UIConfig.StrokeThickness.Medium
	)

	if canAfford then
		table.insert(
			internal._cardConnections,
			btn.Activated:Connect(function()
				internal._callbacks.OnRebirth()
			end)
		)
	end

	local patrikNote = Instance.new("TextLabel")
	patrikNote.AnchorPoint = Vector2.new(0.5, 1)
	patrikNote.Position = UDim2.new(0.5, 0, 1, -10)
	patrikNote.Size = UDim2.new(1, -36, 0, 20)
	patrikNote.BackgroundTransparency = 1
	patrikNote.Font = UIConfig.Fonts.Body
	patrikNote.Text = 'Patrik: "*slow blink* ...Faster now. Bring kapustochka."'
	patrikNote.TextColor3 = UIConfig.Colors.TextSecondary
	patrikNote.TextSize = 12
	patrikNote.ZIndex = 44
	patrikNote.Parent = hero
end

local function renderTrailsTab(internal: ViewInternal, state: CraftRebirthState)
	local activeLabel = "None"
	local activeDef = CraftRebirthView.GetTrailById(state.EquippedTrail)
	if activeDef then
		activeLabel = activeDef.DisplayName
	end

	internal._summaryLabel.Text = string.format(
		"Equipped Trail: %s  •  Rebirths unlock high-speed neon ribbons",
		activeLabel
	)

	for index, def in TRAIL_DEFS do
		local unlocked = state.UnlockedTrails[def.Id] == true
			or state.RebirthCount >= def.RequiredRebirths
		local equipped = state.EquippedTrail == def.Id

		local card = Instance.new("Frame")
		card.Name = "TrailCard_" .. def.Id
		card.Size = UDim2.new(1, 0, 0, 74)
		card.BackgroundColor3 = UIConfig.Colors.PanelBgLight
		card.BackgroundTransparency = 0.06
		card.BorderSizePixel = 0
		card.LayoutOrder = index
		card.ZIndex = 43
		card.Parent = internal._scrollFrame
		createCorner(card, UIConfig.CornerRadius.Medium)
		createStroke(
			card,
			if equipped then UIConfig.Colors.AccentGreen else def.PrimaryColor,
			UIConfig.StrokeThickness.Thin
		)

		local swatch = Instance.new("Frame")
		swatch.Name = "ColorSwatch"
		swatch.AnchorPoint = Vector2.new(0, 0.5)
		swatch.Position = UDim2.new(0, 12, 0.5, 0)
		swatch.Size = UDim2.fromOffset(38, 38)
		swatch.BackgroundColor3 = def.PrimaryColor
		swatch.BorderSizePixel = 0
		swatch.ZIndex = 44
		swatch.Parent = card
		createCorner(swatch, UIConfig.CornerRadius.Small)

		local grad = Instance.new("UIGradient")
		grad.Color = ColorSequence.new(def.PrimaryColor, def.SecondaryColor)
		grad.Rotation = 35
		grad.Parent = swatch

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(62, 10)
		nameLbl.Size = UDim2.new(1, -220, 0, 22)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = UIConfig.Fonts.Heading
		nameLbl.Text = def.DisplayName
		nameLbl.TextColor3 = UIConfig.Colors.TextPrimary
		nameLbl.TextSize = 15
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.ZIndex = 44
		nameLbl.Parent = card

		local descLbl = Instance.new("TextLabel")
		descLbl.Position = UDim2.fromOffset(62, 34)
		descLbl.Size = UDim2.new(1, -220, 0, 18)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = UIConfig.Fonts.Body
		descLbl.Text = def.Description
		descLbl.TextColor3 = UIConfig.Colors.TextSecondary
		descLbl.TextSize = 12
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.ZIndex = 44
		descLbl.Parent = card

		local btn = Instance.new("TextButton")
		btn.Name = "TrailActionButton"
		btn.AnchorPoint = Vector2.new(1, 0.5)
		btn.Position = UDim2.new(1, -12, 0.5, 0)
		btn.Size = UDim2.fromOffset(136, 40)
		btn.Font = UIConfig.Fonts.Heading
		btn.TextSize = 13
		btn.ZIndex = 44
		btn.Parent = card
		createCorner(btn, UIConfig.CornerRadius.Small)

		if equipped then
			btn.Text = "UNEQUIP"
			btn.BackgroundColor3 = Color3.fromRGB(64, 28, 36)
			btn.TextColor3 = UIConfig.Colors.AccentRed
			btn.Active = true
			btn.AutoButtonColor = true
			createStroke(btn, UIConfig.Colors.AccentRed, UIConfig.StrokeThickness.Thin)
			table.insert(
				internal._cardConnections,
				btn.Activated:Connect(function()
					internal._callbacks.OnEquipTrail("None")
				end)
			)
		elseif unlocked then
			btn.Text = "EQUIP"
			btn.BackgroundColor3 = Color3.fromRGB(22, 54, 42)
			btn.TextColor3 = UIConfig.Colors.AccentGreen
			btn.Active = true
			btn.AutoButtonColor = true
			createStroke(btn, UIConfig.Colors.AccentGreen, UIConfig.StrokeThickness.Thin)
			local trailId = def.Id
			table.insert(
				internal._cardConnections,
				btn.Activated:Connect(function()
					internal._callbacks.OnEquipTrail(trailId)
				end)
			)
		else
			btn.Text = string.format("REBIRTH %d", def.RequiredRebirths)
			btn.BackgroundColor3 = UIConfig.Colors.PanelBgDark
			btn.TextColor3 = UIConfig.Colors.TextMuted
			btn.Active = false
			btn.AutoButtonColor = false
			createStroke(btn, UIConfig.Colors.PanelStroke, UIConfig.StrokeThickness.Thin)
		end
	end
end

local function renderInternal(internal: ViewInternal)
	local profile = internal._lastProfile
	local state = internal._lastState
	if not profile or not state or internal._destroyed then
		return
	end

	internal._coinsLabel.Text = formatNumber(profile.Coins) .. " C"
	updateTabStyles(internal)
	clearCards(internal)

	if internal._activeTab == "Fusion" then
		renderFusionTab(internal, profile, state)
	elseif internal._activeTab == "Rebirth" then
		renderRebirthTab(internal, profile, state)
	else
		renderTrailsTab(internal, state)
	end
end

function CraftRebirthView.new(
	parent: Instance,
	callbacks: CraftRebirthCallbacks
): CraftRebirthViewInstance
	local existing = parent:FindFirstChild("CraftRebirthModal")
	if existing then
		existing:Destroy()
	end

	local backdrop = Instance.new("Frame")
	backdrop.Name = "CraftRebirthModal"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(8, 10, 18)
	backdrop.BackgroundTransparency = 0.45
	backdrop.BorderSizePixel = 0
	backdrop.Visible = false
	backdrop.ZIndex = 41
	backdrop.Parent = parent

	local panel = Instance.new("Frame")
	panel.Name = "CraftRebirthPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(660, 456)
	panel.BackgroundColor3 = UIConfig.Colors.PanelBg
	panel.BackgroundTransparency = 0.04
	panel.BorderSizePixel = 0
	panel.ZIndex = 42
	panel.Parent = backdrop
	createCorner(panel, UIConfig.CornerRadius.Large)
	createStroke(panel, UIConfig.Colors.AccentGreen, UIConfig.StrokeThickness.Medium)

	-- Header
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Position = UDim2.fromOffset(18, 14)
	header.Size = UDim2.new(1, -36, 0, 36)
	header.BackgroundTransparency = 1
	header.ZIndex = 43
	header.Parent = panel

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.fromScale(0.6, 1)
	title.BackgroundTransparency = 1
	title.Font = UIConfig.Fonts.Title
	title.Text = "PET FUSION & REBIRTH"
	title.TextColor3 = UIConfig.Colors.AccentGreen
	title.TextSize = 24
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 43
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
	coinsLabel.ZIndex = 43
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
	closeBtn.ZIndex = 43
	closeBtn.Parent = header
	createCorner(closeBtn, UIConfig.CornerRadius.Small)
	createStroke(closeBtn, UIConfig.Colors.AccentRed, UIConfig.StrokeThickness.Thin)

	-- Tab bar
	local tabBar = Instance.new("Frame")
	tabBar.Name = "TabBar"
	tabBar.Position = UDim2.fromOffset(18, 58)
	tabBar.Size = UDim2.new(1, -36, 0, 38)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 43
	tabBar.Parent = panel

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 10)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabBar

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
	summaryLabel.ZIndex = 43
	summaryLabel.Parent = panel

	local scrollFrame = Instance.new("ScrollingFrame")
	scrollFrame.Name = "ContentList"
	scrollFrame.Position = UDim2.fromOffset(18, 128)
	scrollFrame.Size = UDim2.new(1, -36, 1, -144)
	scrollFrame.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	scrollFrame.BackgroundTransparency = 0.25
	scrollFrame.BorderSizePixel = 0
	scrollFrame.ScrollBarThickness = 6
	scrollFrame.ScrollBarImageColor3 = UIConfig.Colors.AccentGreen
	scrollFrame.CanvasSize = UDim2.fromOffset(0, 0)
	scrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scrollFrame.ZIndex = 43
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

	local tabButtons: { [CraftTab]: TextButton } = {}
	local tabStrokes: { [CraftTab]: UIStroke } = {}

	local self: ViewInternal = setmetatable({
		_backdrop = backdrop,
		_coinsLabel = coinsLabel,
		_summaryLabel = summaryLabel,
		_scrollFrame = scrollFrame,
		_tabButtons = tabButtons,
		_tabStrokes = tabStrokes,
		_activeTab = "Fusion" :: CraftTab,
		_lastProfile = nil,
		_lastState = nil,
		_callbacks = callbacks,
		_cardConnections = {},
		_connections = {},
		_destroyed = false,
	}, CraftRebirthView) :: any

	for index, tabDef in TAB_ORDER do
		local btn = Instance.new("TextButton")
		btn.Name = "Tab_" .. tabDef.Key
		btn.Size = UDim2.new(0.333, -7, 1, 0)
		btn.BackgroundColor3 = UIConfig.Colors.PanelBgDark
		btn.Font = UIConfig.Fonts.Heading
		btn.Text = tabDef.Label
		btn.TextColor3 = UIConfig.Colors.TextSecondary
		btn.TextSize = 14
		btn.LayoutOrder = index
		btn.ZIndex = 43
		btn.Parent = tabBar
		createCorner(btn, UIConfig.CornerRadius.Small)
		local stroke = createStroke(btn, UIConfig.Colors.PanelStroke, UIConfig.StrokeThickness.Thin)

		tabButtons[tabDef.Key] = btn
		tabStrokes[tabDef.Key] = stroke

		local key = tabDef.Key
		table.insert(
			self._connections,
			btn.Activated:Connect(function()
				self._activeTab = key
				renderInternal(self)
			end)
		)
	end

	table.insert(
		self._connections,
		closeBtn.Activated:Connect(function()
			CraftRebirthView.Close(self)
		end)
	)

	updateTabStyles(self)
	return self
end

function CraftRebirthView.Open(self: CraftRebirthViewInstance, tab: CraftTab?)
	local internal = self :: ViewInternal
	if internal._destroyed then
		return
	end
	if tab then
		internal._activeTab = tab
	end
	internal._backdrop.Visible = true
	renderInternal(internal)
end

function CraftRebirthView.Close(self: CraftRebirthViewInstance)
	local internal = self :: ViewInternal
	if internal._destroyed then
		return
	end
	internal._backdrop.Visible = false
	if internal._callbacks.OnClose then
		internal._callbacks.OnClose()
	end
end

function CraftRebirthView.Toggle(self: CraftRebirthViewInstance, tab: CraftTab?)
	local internal = self :: ViewInternal
	if internal._backdrop.Visible then
		if tab and tab ~= internal._activeTab then
			internal._activeTab = tab
			renderInternal(internal)
		else
			CraftRebirthView.Close(self)
		end
	else
		CraftRebirthView.Open(self, tab)
	end
end

function CraftRebirthView.IsOpen(self: CraftRebirthViewInstance): boolean
	local internal = self :: ViewInternal
	return not internal._destroyed and internal._backdrop.Visible
end

function CraftRebirthView.Render(
	self: CraftRebirthViewInstance,
	profile: Types.PlayerProfile,
	state: CraftRebirthState
)
	local internal = self :: ViewInternal
	if internal._destroyed then
		return
	end
	internal._lastProfile = profile
	internal._lastState = state
	if internal._backdrop.Visible then
		renderInternal(internal)
	end
end

function CraftRebirthView.Destroy(self: CraftRebirthViewInstance)
	local internal = self :: ViewInternal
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

return table.freeze(CraftRebirthView)
