--!strict
-- Lane A (LOBBY Client): Studded Cartoon Simulator HUD & Shop/Hub Modal (M10-23).
-- Visual design language:
--   - Left dock: Wide studded lime-green Shop & cyan Index buttons with bold black-outlined
--     2D cartoon icons + compact 2x2 studded grid (Pets, Wheel w/ FREE badge, Robux, Home)
--   - Bottom-left floating stat counters: Glossy blue Sneaker + yellow studded '+' button
--     beside bold outlined Jump Power & glossy Cash Stack beside huge neon-green outlined $Cash
--   - Hub Modal: Thick black-bordered dark charcoal frame, studded diagonal-striped lime-green
--     header with chunky red square 'X' close button, floating right-side cartoon icon tabs,
--     Featured 3D Egg Showcase Banner (live EggModelFactory ViewportFrames!) & studded CTA buttons.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DanceConfig = require(ConfigFolder:WaitForChild("DanceConfig") :: ModuleScript)
local DevProductConfig = require(ConfigFolder:WaitForChild("DevProductConfig") :: ModuleScript)
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local GamepassConfig = require(ConfigFolder:WaitForChild("GamepassConfig") :: ModuleScript)
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local LegUpgradeConfig = require(ConfigFolder:WaitForChild("LegUpgradeConfig") :: ModuleScript)
local OverclockConfig = require(ConfigFolder:WaitForChild("OverclockConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local PlayerLevelConfig = require(ConfigFolder:WaitForChild("PlayerLevelConfig") :: ModuleScript)
local RebirthConfig = require(ConfigFolder:WaitForChild("RebirthConfig") :: ModuleScript)
local RestockShopConfig = require(ConfigFolder:WaitForChild("RestockShopConfig") :: ModuleScript)
local SkyBiomeConfig = require(ConfigFolder:WaitForChild("SkyBiomeConfig") :: ModuleScript)
local ToolConfig = require(ConfigFolder:WaitForChild("ToolConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local LegacyRemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(LegacyRemotesFolder:WaitForChild("Registry") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local EggModelFactory = require(UtilsFolder:WaitForChild("EggModelFactory") :: ModuleScript)
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local ControllersFolder = ClientRoot:WaitForChild("Controllers")
local DailyHubController =
	require(ControllersFolder:WaitForChild("DailyHubController") :: ModuleScript)
local PhonkAudioController =
	require(ControllersFolder:WaitForChild("PhonkAudioController") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile
type HatchedPetRecord = PupupomppuTypes.HatchedPetRecord
type EggRarity = PupupomppuTypes.EggRarity

type TabId =
	"Legs"
	| "Restock"
	| "Gear"
	| "Dances"
	| "Pets"
	| "Level"
	| "Robux"
	| "Index"
	| "Quests"
	| "Home"

type SideTabEntry = {
	Button: TextButton,
	Scale: UIScale,
	Label: TextLabel,
	Glow: UIStroke,
}

local TAB_TITLES: { [TabId]: string } = {
	Legs = "Shop",
	Restock = "5-Min Restock",
	Gear = "Gear Shop",
	Dances = "Dances",
	Pets = "Pets & Enchant",
	Level = "Player Level",
	Robux = "Robux Shop",
	Index = "Egg Index",
	Quests = "Quests & Codes",
	Home = "Safe Home",
}

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local promptJanitors: { [Instance]: Janitor.Janitor } = {}

local currentProfile: PupupomppuProfile? = nil
local ownedGamepasses: { [string]: boolean } = {}
local restockSnapshot: { [string]: any }? = nil
local dailyQuestSnapshot: { [string]: any }? = nil
local titlesSnapshot: { [string]: any }? = nil
local activeTab: TabId = "Legs"
local isModalOpen = false
local restockCountdownLabel: TextLabel? = nil

local modalBackdrop: TextButton? = nil
local modalContainer: Frame? = nil
local modalScale: UIScale? = nil
local modalHeaderTitle: TextLabel? = nil
local modalCashPill: TextLabel? = nil
local scrollList: ScrollingFrame? = nil
local cashLabel: TextLabel? = nil
local cashMultBadge: TextLabel? = nil
local bounceLabel: TextLabel? = nil
local vipBadge: TextLabel? = nil
local heatBadge: TextLabel? = nil
local indexBadge: TextLabel? = nil
local petsBadge: TextLabel? = nil
local wheelFreeBadge: TextLabel? = nil
local bannerFrame: Frame? = nil
local bannerText: TextLabel? = nil
local sideTabs: { [TabId]: SideTabEntry } = {}

local function formatCash(n: number): string
	return PetMutationConfig.FormatCash(n)
end

local function formatMMSS(sec: number): string
	local clamped = math.max(0, math.ceil(sec))
	return string.format("%02d:%02d", math.floor(clamped / 60), clamped % 60)
end

local function countDiscoveredBasePets(profile: PupupomppuProfile): number
	local attr = localPlayer:GetAttribute("IndexDiscoveredCount")
	if typeof(attr) == "number" and attr >= 0 then
		return math.floor(attr)
	end
	local count = 0
	if profile.DiscoveredPetNames then
		for _, found in profile.DiscoveredPetNames do
			if found == true then
				count += 1
			end
		end
	end
	return math.min(EggConfig.TotalPetCount, count)
end

local function formatCompactPower(n: number): string
	if n >= 1_000_000_000 then
		return string.format("%.1fB", n / 1_000_000_000)
	elseif n >= 1_000_000 then
		return string.format("%.1fM", n / 1_000_000)
	elseif n >= 1_000 then
		return string.format("%.1fK", n / 1_000)
	end
	return tostring(math.floor(n))
end

local function ownsPass(passId: string): boolean
	if ownedGamepasses[passId] == true then
		return true
	end
	return localPlayer:GetAttribute("GP_" .. passId) == true
end

local function getEffectiveMaxPetSlots(profile: PupupomppuProfile): number
	local base = profile.MaxEquippedPets or GameConfig.StartingPetEquipSlots
	local bonus = if ownsPass("ExtraPetSlots") then 4 else 0
	local idxBonus = 0
	local claimed = profile.ClaimedIndexMilestones
	if claimed then
		for _, m in EggConfig.IndexMilestones do
			if claimed[m.Id] == true then
				idxBonus += m.ExtraPetSlots
			end
		end
	end
	return base + bonus + idxBonus
end

local function getCashMultiplier(): number
	local mult = 1.0
	if ownsPass("VIP") then
		mult *= 1.5
	end
	if ownsPass("DoubleCash") then
		mult *= 2.0
	end
	if currentProfile then
		mult *= RebirthConfig.GetCashMultiplier(currentProfile.Rebirths or 0)
		local claimed = currentProfile.ClaimedIndexMilestones
		if claimed then
			local idxBonus = 0
			for _, m in EggConfig.IndexMilestones do
				if claimed[m.Id] == true then
					idxBonus += m.CashMultiplierBonus
				end
			end
			mult *= (1 + idxBonus)
		end
	end
	return mult
end

local function clearListChildren(container: Instance)
	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function showBanner(text: string, accent: Color3)
	if not bannerFrame or not bannerText then
		return
	end
	bannerText.Text = text
	bannerText.TextColor3 = Color3.fromRGB(255, 255, 255)
	local stroke = bannerFrame:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = accent
	end
	bannerFrame.Visible = true
	bannerFrame.Position = UDim2.new(0.5, 0, 0, -90)

	TweenService:Create(
		bannerFrame,
		TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0, 16) }
	):Play()

	task.delay(3.4, function()
		if bannerFrame and bannerFrame.Visible and bannerText and bannerText.Text == text then
			local outTween = TweenService:Create(
				bannerFrame,
				TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = UDim2.new(0.5, 0, 0, -90) }
			)
			outTween:Play()
			outTween.Completed:Once(function()
				if bannerFrame and bannerText and bannerText.Text == text then
					bannerFrame.Visible = false
				end
			end)
		end
	end)
end

local function makeRowCard(parent: Instance, height: number, accent: Color3): Frame
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, -8, 0, height)
	card.BorderSizePixel = 0
	card.Parent = parent
	Theme.AddCorner(card, 12)
	Theme.AddGradient(card, Theme.Palette.CardBgTop, Theme.Palette.CardBgBottom, 90)
	Theme.AddBorderStroke(card, Theme.Palette.OutlineBlack, 3.2, 0)

	local accentBar = Instance.new("Frame")
	accentBar.Size = UDim2.new(0, 7, 1, -14)
	accentBar.Position = UDim2.fromOffset(7, 7)
	accentBar.BackgroundColor3 = accent
	accentBar.BorderSizePixel = 0
	accentBar.Parent = card
	Theme.AddCorner(accentBar, 4)
	Theme.AddBorderStroke(accentBar, Theme.Palette.OutlineBlack, 1.8, 0)

	return card
end

local function makeActionButton(
	parent: Instance,
	text: string,
	topColor: Color3,
	bottomColor: Color3,
	borderColor: Color3,
	onClick: () -> ()
): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromOffset(146, 44)
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, -12, 0.5, 0)
	btn.Font = Enum.Font.FredokaOne
	btn.Text = ""
	btn.ZIndex = 4
	btn.Parent = parent
	Theme.StyleStudButton(btn, topColor, bottomColor, borderColor, 10, 0.48)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -12, 1, -8)
	lbl.Position = UDim2.fromOffset(6, 4)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = text
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextScaled = true
	lbl.ZIndex = 7
	lbl.Parent = btn
	Theme.AddTextOutline(lbl, 2.8, Theme.Palette.OutlineBlack)

	btn.Activated:Connect(onClick)
	return btn
end

local function addCardText(parent: Instance, title: string, desc: string, titleColor: Color3)
	local tLbl = Instance.new("TextLabel")
	tLbl.Size = UDim2.new(1, -184, 0, 26)
	tLbl.Position = UDim2.fromOffset(22, 9)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.FredokaOne
	tLbl.Text = title
	tLbl.TextColor3 = titleColor
	tLbl.TextXAlignment = Enum.TextXAlignment.Left
	tLbl.TextScaled = true
	tLbl.Parent = parent
	Theme.AddTextOutline(tLbl, 2.4, Theme.Palette.OutlineBlack)

	local dLbl = Instance.new("TextLabel")
	dLbl.Size = UDim2.new(1, -184, 0, 34)
	dLbl.Position = UDim2.fromOffset(22, 37)
	dLbl.BackgroundTransparency = 1
	dLbl.Font = Enum.Font.GothamBold
	dLbl.Text = desc
	dLbl.TextColor3 = Color3.fromRGB(218, 228, 242)
	dLbl.TextXAlignment = Enum.TextXAlignment.Left
	dLbl.TextWrapped = true
	dLbl.TextSize = 12
	dLbl.Parent = parent
end

-- Live 3D Egg Showcase Hero Banner (Reference Image 3 style: New! badge, sunburst rays & 5 live 3D eggs!)
local function buildEggShowcaseBanner(parent: ScrollingFrame, profile: PupupomppuProfile?)
	local banner = Instance.new("Frame")
	banner.Name = "FeaturedEggBanner"
	banner.Size = UDim2.new(1, -8, 0, 186)
	banner.BorderSizePixel = 0
	banner.ClipsDescendants = false
	banner.Parent = parent
	Theme.AddCorner(banner, 14)
	Theme.AddGradient(banner, Color3.fromRGB(22, 108, 66), Color3.fromRGB(14, 52, 42), 90)
	Theme.AddBorderStroke(banner, Color3.fromRGB(255, 214, 58), 3.4, 0)

	local raysClip = Instance.new("Frame")
	raysClip.Size = UDim2.fromScale(1, 1)
	raysClip.BackgroundTransparency = 1
	raysClip.ClipsDescendants = true
	raysClip.Parent = banner
	Theme.AddCorner(raysClip, 14)

	local rays = Instance.new("ImageLabel")
	rays.Size = UDim2.fromOffset(380, 380)
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.56)
	rays.BackgroundTransparency = 1
	rays.Image = Theme.Assets.SunburstRays
	rays.ImageTransparency = 0.25
	rays.Parent = raysClip

	local newPill = Instance.new("TextLabel")
	newPill.Size = UDim2.fromOffset(76, 28)
	newPill.Position = UDim2.fromOffset(12, 10)
	newPill.Font = Enum.Font.FredokaOne
	newPill.Text = "New!"
	newPill.TextColor3 = Color3.fromRGB(255, 255, 255)
	newPill.TextSize = 19
	newPill.ZIndex = 3
	newPill.Parent = banner
	Theme.AddCorner(newPill, 8)
	Theme.AddGradient(newPill, Color3.fromRGB(78, 226, 255), Color3.fromRGB(168, 128, 255), 0)
	Theme.AddBorderStroke(newPill, Theme.Palette.OutlineBlack, 2.8, 0)
	Theme.AddTextOutline(newPill, 2.4, Theme.Palette.OutlineBlack)

	local headline = Instance.new("TextLabel")
	headline.Size = UDim2.new(1, -110, 0, 30)
	headline.Position = UDim2.fromOffset(96, 8)
	headline.BackgroundTransparency = 1
	headline.Font = Enum.Font.FredokaOne
	headline.Text =
		string.format("%d THEMED 3D EGGS — %d PETS!", #EggConfig.Order, EggConfig.TotalPetCount)
	headline.TextColor3 = Color3.fromRGB(255, 228, 68)
	headline.TextXAlignment = Enum.TextXAlignment.Left
	headline.TextSize = 24
	headline.ZIndex = 3
	headline.Parent = banner
	Theme.AddTextOutline(headline, 3.0, Theme.Palette.OutlineBlack)

	local cardsRow = Instance.new("ScrollingFrame")
	cardsRow.Size = UDim2.new(1, -20, 0, 134)
	cardsRow.Position = UDim2.fromOffset(10, 46)
	cardsRow.BackgroundTransparency = 1
	cardsRow.BorderSizePixel = 0
	cardsRow.ScrollingDirection = Enum.ScrollingDirection.X
	cardsRow.AutomaticCanvasSize = Enum.AutomaticSize.X
	cardsRow.CanvasSize = UDim2.fromOffset(0, 0)
	cardsRow.ScrollBarThickness = 4
	cardsRow.ScrollBarImageColor3 = Color3.fromRGB(255, 228, 82)
	cardsRow.ZIndex = 3
	cardsRow.Parent = banner

	local rowPad = Instance.new("UIPadding")
	rowPad.PaddingTop = UDim.new(0, 10)
	rowPad.PaddingLeft = UDim.new(0, 4)
	rowPad.PaddingRight = UDim.new(0, 4)
	rowPad.Parent = cardsRow

	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	rowLayout.Padding = UDim.new(0, 8)
	rowLayout.Parent = cardsRow

	for idx, rarity in EggConfig.Order do
		local def = EggConfig.GetByRarity(rarity)
		if not def then
			continue
		end
		local isFeatured = rarity == "Festive"
			or rarity == "Brainrot"
			or rarity == "Creator"
			or EggConfig.IsAtLeast(rarity, "Mythic")
		local discovered = profile ~= nil and profile.DiscoveredRarities[rarity] == true

		local slot = Instance.new("Frame")
		slot.Name = "EggPreview_" .. rarity
		slot.LayoutOrder = idx
		slot.Size =
			UDim2.fromOffset(if isFeatured then 110 else 98, if isFeatured then 114 else 104)
		slot.BackgroundColor3 = if isFeatured
			then Color3.fromRGB(40, 22, 62)
			else Color3.fromRGB(20, 26, 36)
		slot.BackgroundTransparency = 0.12
		slot.BorderSizePixel = 0
		slot.ZIndex = 4
		slot.Parent = cardsRow
		Theme.AddCorner(slot, 10)
		Theme.AddBorderStroke(
			slot,
			if isFeatured then def.BeaconColor else def.BeaconColor,
			if isFeatured then 3.0 else 2.2,
			0
		)

		if isFeatured then
			local divLbl = Instance.new("TextLabel")
			divLbl.AnchorPoint = Vector2.new(0.5, 0.5)
			divLbl.Size = UDim2.fromOffset(88, 18)
			divLbl.Position = UDim2.fromScale(0.5, 0)
			divLbl.Font = Enum.Font.FredokaOne
			divLbl.Text = if rarity == "Festive"
				then "XMAS"
				elseif rarity == "Creator" then "CREATOR"
				else string.upper(rarity)
			divLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
			divLbl.TextSize = 12
			divLbl.ZIndex = 8
			divLbl.Parent = slot
			Theme.AddCorner(divLbl, 6)
			Theme.AddGradient(divLbl, def.BeaconColor, Theme.Palette.OutlineBlack, 90)
			Theme.AddBorderStroke(divLbl, Theme.Palette.OutlineBlack, 2.0, 0)
			Theme.AddTextOutline(divLbl, 2.0, Theme.Palette.OutlineBlack)
		end

		local vp = Instance.new("ViewportFrame")
		vp.Size = UDim2.new(1, -6, 1, -24)
		vp.Position = UDim2.fromOffset(3, 4)
		vp.BackgroundTransparency = 1
		vp.Ambient = Color3.fromRGB(215, 225, 240)
		vp.LightColor = Color3.fromRGB(255, 252, 245)
		vp.LightDirection = Vector3.new(-0.5, -1, -1)
		vp.ZIndex = 5
		vp.Parent = slot

		local cam = Instance.new("Camera")
		cam.FieldOfView = 36
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 0.4, 6.4), Vector3.new(0, 0.2, 0))
		cam.Parent = vp
		vp.CurrentCamera = cam

		local built = EggModelFactory.BuildEggModel(rarity, {
			Name = "BannerEgg_" .. rarity,
			Scale = if isFeatured then 0.78 else 0.86,
			CFrame = CFrame.Angles(0, math.rad(18), 0),
			Anchored = true,
			AllowTouch = false,
			IncludeGlow = false,
		})
		built.Model.Parent = vp

		local rateLbl = Instance.new("TextLabel")
		rateLbl.Size = UDim2.new(1, -6, 0, 22)
		rateLbl.Position = UDim2.new(0, 3, 1, -24)
		rateLbl.BackgroundTransparency = 1
		rateLbl.Font = Enum.Font.FredokaOne
		rateLbl.Text = if discovered
			then string.format("$%d/s ✓", def.BaseCashPerSec)
			else string.format("$%d/s", def.BaseCashPerSec)
		rateLbl.TextColor3 = if discovered
			then Theme.Palette.CashNeonGreen
			else Color3.fromRGB(255, 255, 255)
		rateLbl.TextSize = 14
		rateLbl.ZIndex = 6
		rateLbl.Parent = slot
		Theme.AddTextOutline(rateLbl, 2.2, Theme.Palette.OutlineBlack)
	end
end

local function refreshStatusBar()
	if wheelFreeBadge then
		wheelFreeBadge.Visible = DailyHubController.IsFreeSpinReady()
	end
	if vipBadge then
		vipBadge.Visible = ownsPass("VIP")
	end

	local profile = currentProfile
	if not profile then
		return
	end

	local cashStr = formatCash(profile.Cash)
	if cashLabel then
		cashLabel.Text = cashStr
	end
	if modalCashPill then
		modalCashPill.Text = cashStr
	end
	if cashMultBadge then
		local cm = getCashMultiplier()
		if cm > 1.01 then
			cashMultBadge.Visible = true
			cashMultBadge.Text = string.format("%.1fx", cm)
		else
			cashMultBadge.Visible = false
		end
	end
	if bounceLabel then
		local jp = profile.JumpPower or 10
		bounceLabel.Text = formatCompactPower(jp)
	end
	if heatBadge then
		local permHeat = localPlayer:GetAttribute("HasGoldenCrown") == true
		local rem = math.max(0, profile.HeatExpiresAt - os.time())
		if permHeat then
			heatBadge.Visible = true
			heatBadge.Text = "👑 PERM 2x HEAT"
		elseif rem > 0 then
			local m = math.floor(rem / 60)
			local s = rem % 60
			heatBadge.Visible = true
			heatBadge.Text = string.format("2x HEAT %02d:%02d", m, s)
		else
			heatBadge.Visible = false
		end
	end
	if restockCountdownLabel and restockCountdownLabel.Parent then
		local ok, now = pcall(function()
			return Workspace:GetServerTimeNow()
		end)
		local sec = RestockShopConfig.GetSecondsUntilNextRestock(if ok then now else os.time())
		restockCountdownLabel.Text = "GLOBAL 5-MIN RESTOCK  ·  NEXT IN " .. formatMMSS(sec)
	end
	if indexBadge then
		local count = 0
		for _, r in EggConfig.Order do
			if profile.DiscoveredRarities[r] then
				count += 1
			end
		end
		indexBadge.Text = tostring(count)
		indexBadge.Visible = count > 0
	end
	if petsBadge then
		local eqCount = if profile.EquippedPetUids then #profile.EquippedPetUids else 0
		local maxEq = getEffectiveMaxPetSlots(profile)
		petsBadge.Text = string.format("%d/%d", eqCount, maxEq)
		petsBadge.Visible = #profile.Pets > 0 or eqCount > 0
	end
end

local function buildRobuxShopContent(container: ScrollingFrame)
	buildEggShowcaseBanner(container, currentProfile)

	local cm = getCashMultiplier()
	local pm = (if ownsPass("VIP") then 1.5 else 1.0)
		* (if ownsPass("DoublePower") then 2.0 else 1.0)
	local luckPct = if ownsPass("SuperLucky") then 50 else 0
	local extraSlots = if ownsPass("ExtraPetSlots") then 4 else 0

	local summary = makeRowCard(container, 56, Theme.Palette.LimeTop)
	local sumTitle = Instance.new("TextLabel")
	sumTitle.Size = UDim2.new(1, -28, 0, 22)
	sumTitle.Position = UDim2.fromOffset(22, 6)
	sumTitle.BackgroundTransparency = 1
	sumTitle.Font = Enum.Font.FredokaOne
	sumTitle.Text = "ROBUX GAMEPASSES — PERMANENT BOOSTS!"
	sumTitle.TextColor3 = Theme.Palette.LimeTop
	sumTitle.TextXAlignment = Enum.TextXAlignment.Left
	sumTitle.TextSize = 17
	sumTitle.Parent = summary
	Theme.AddTextOutline(sumTitle, 2.2, Theme.Palette.OutlineBlack)

	local sumStats = Instance.new("TextLabel")
	sumStats.Size = UDim2.new(1, -28, 0, 20)
	sumStats.Position = UDim2.fromOffset(22, 30)
	sumStats.BackgroundTransparency = 1
	sumStats.Font = Enum.Font.GothamBold
	sumStats.Text = string.format(
		"Active: %.1fx Cash · %.1fx Jump Power · +%d%% Luck · +%d Pet Slots",
		cm,
		pm,
		luckPct,
		extraSlots
	)
	sumStats.TextColor3 = Color3.fromRGB(224, 236, 248)
	sumStats.TextXAlignment = Enum.TextXAlignment.Left
	sumStats.TextSize = 12
	sumStats.Parent = summary

	local gridWrap = Instance.new("Frame")
	gridWrap.Name = "GamepassGrid"
	gridWrap.Size = UDim2.new(1, -8, 0, 0)
	gridWrap.AutomaticSize = Enum.AutomaticSize.Y
	gridWrap.BackgroundTransparency = 1
	gridWrap.Parent = container

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, -6, 0, 152)
	grid.CellPadding = UDim2.fromOffset(10, 10)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = gridWrap

	for i, def in GamepassConfig.List do
		local owned = ownsPass(def.Id)
		local card = Instance.new("Frame")
		card.Name = "GP_" .. def.Id
		card.LayoutOrder = i
		card.BorderSizePixel = 0
		card.Parent = gridWrap
		Theme.AddCorner(card, 14)
		Theme.AddGradient(card, Theme.Palette.CardBgTop, Theme.Palette.CardBgBottom, 90)
		Theme.AddBorderStroke(
			card,
			if owned then Theme.Palette.LimeTop else Theme.Palette.OutlineBlack,
			3.4,
			0
		)

		local emblem = Instance.new("TextLabel")
		emblem.Size = UDim2.fromOffset(62, 30)
		emblem.Position = UDim2.fromOffset(12, 10)
		emblem.BackgroundColor3 = def.AccentColor
		emblem.BorderSizePixel = 0
		emblem.Font = Enum.Font.FredokaOne
		emblem.Text = def.BadgeText
		emblem.TextColor3 = Color3.fromRGB(255, 255, 255)
		emblem.TextSize = 16
		emblem.Parent = card
		Theme.AddCorner(emblem, 8)
		Theme.AddBorderStroke(emblem, Theme.Palette.OutlineBlack, 2.4, 0)
		Theme.AddTextOutline(emblem, 2.2, Theme.Palette.OutlineBlack)

		local tag = Instance.new("TextLabel")
		tag.AnchorPoint = Vector2.new(1, 0)
		tag.Size = UDim2.fromOffset(102, 22)
		tag.Position = UDim2.new(1, -12, 0, 14)
		tag.BackgroundColor3 = Color3.fromRGB(28, 34, 44)
		tag.BorderSizePixel = 0
		tag.Font = Enum.Font.GothamBlack
		tag.Text = def.ShortTag
		tag.TextColor3 = def.AccentColor
		tag.TextSize = 10
		tag.Parent = card
		Theme.AddCorner(tag, 8)
		Theme.AddBorderStroke(tag, def.AccentColor, 1.8, 0.2)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -24, 0, 26)
		nameLbl.Position = UDim2.fromOffset(12, 46)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.Text = def.DisplayName
		nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextSize = 20
		nameLbl.Parent = card
		Theme.AddTextOutline(nameLbl, 2.4, Theme.Palette.OutlineBlack)

		local descLbl = Instance.new("TextLabel")
		descLbl.Size = UDim2.new(1, -24, 0, 32)
		descLbl.Position = UDim2.fromOffset(12, 72)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = Enum.Font.GothamBold
		descLbl.Text = def.Description
		descLbl.TextColor3 = Color3.fromRGB(205, 218, 236)
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextYAlignment = Enum.TextYAlignment.Top
		descLbl.TextWrapped = true
		descLbl.TextSize = 11
		descLbl.Parent = card

		local buyBtn = Instance.new("TextButton")
		buyBtn.Name = "BuyButton"
		buyBtn.Size = UDim2.new(1, -24, 0, 38)
		buyBtn.Position = UDim2.new(0, 12, 1, -46)
		buyBtn.Text = ""
		buyBtn.ZIndex = 4
		buyBtn.Parent = card
		Theme.StyleStudButton(
			buyBtn,
			if owned then Theme.Palette.CyanTop else Theme.Palette.LimeTop,
			if owned then Theme.Palette.CyanBottom else Theme.Palette.LimeBottom,
			if owned then Theme.Palette.OutlineCyan else Theme.Palette.OutlineGreen,
			10,
			0.45
		)

		local buyLbl = Instance.new("TextLabel")
		buyLbl.Size = UDim2.fromScale(1, 1)
		buyLbl.BackgroundTransparency = 1
		buyLbl.Font = Enum.Font.FredokaOne
		buyLbl.Text = if owned then "OWNED ✓" else string.format("R$ %d  BUY", def.RobuxPrice)
		buyLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		buyLbl.TextSize = 19
		buyLbl.ZIndex = 7
		buyLbl.Parent = buyBtn
		Theme.AddTextOutline(buyLbl, 2.8, Theme.Palette.OutlineBlack)

		buyBtn.Activated:Connect(function()
			Remotes.GetEvent(Remotes.EventNames.RequestPromptGamepass):FireServer(def.Id)
		end)
	end

	-- M11-03/04: Developer Product Packs (Starter Pack 75% OFF, Server Boosts, Instant Hatch, Spins & Anchor Bundles!)
	local dpHeader = makeRowCard(container, 56, Theme.Palette.GoldTop)
	addCardText(
		dpHeader,
		"STARTER PACK, SERVER BOOSTS & BUNDLES (ROBUX)",
		"Gift 2x Luck/Cash to the entire server, skip Hatch timers, or grab limited Starter Packs!",
		Theme.Palette.GoldTop
	)

	local dpGridWrap = Instance.new("Frame")
	dpGridWrap.Name = "DevProductGrid"
	dpGridWrap.Size = UDim2.new(1, -8, 0, 0)
	dpGridWrap.AutomaticSize = Enum.AutomaticSize.Y
	dpGridWrap.BackgroundTransparency = 1
	dpGridWrap.Parent = container

	local dpGrid = Instance.new("UIGridLayout")
	dpGrid.CellSize = UDim2.new(0.5, -6, 0, 152)
	dpGrid.CellPadding = UDim2.fromOffset(10, 10)
	dpGrid.SortOrder = Enum.SortOrder.LayoutOrder
	dpGrid.Parent = dpGridWrap

	for i, dp in DevProductConfig.List do
		local starterOwned = dp.OneTimeOnly and localPlayer:GetAttribute("StarterPackOwned") == true
		local card = Instance.new("Frame")
		card.Name = "DP_" .. dp.Id
		card.LayoutOrder = i
		card.BorderSizePixel = 0
		card.Parent = dpGridWrap
		Theme.AddCorner(card, 14)
		Theme.AddGradient(card, Theme.Palette.CardBgTop, Theme.Palette.CardBgBottom, 90)
		Theme.AddBorderStroke(card, dp.AccentColor, 3.0, 0)

		local emblem = Instance.new("TextLabel")
		emblem.Size = UDim2.fromOffset(74, 28)
		emblem.Position = UDim2.fromOffset(12, 10)
		emblem.BackgroundColor3 = dp.AccentColor
		emblem.BorderSizePixel = 0
		emblem.Font = Enum.Font.FredokaOne
		emblem.Text = dp.BadgeText
		emblem.TextColor3 = Color3.fromRGB(255, 255, 255)
		emblem.TextSize = 14
		emblem.Parent = card
		Theme.AddCorner(emblem, 8)
		Theme.AddBorderStroke(emblem, Theme.Palette.OutlineBlack, 2.2, 0)
		Theme.AddTextOutline(emblem, 2.0, Theme.Palette.OutlineBlack)

		local tag = Instance.new("TextLabel")
		tag.AnchorPoint = Vector2.new(1, 0)
		tag.Size = UDim2.fromOffset(102, 22)
		tag.Position = UDim2.new(1, -12, 0, 12)
		tag.BackgroundColor3 = Color3.fromRGB(28, 34, 44)
		tag.BorderSizePixel = 0
		tag.Font = Enum.Font.GothamBlack
		tag.Text = dp.ShortTag
		tag.TextColor3 = dp.AccentColor
		tag.TextSize = 10
		tag.Parent = card
		Theme.AddCorner(tag, 8)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -24, 0, 24)
		nameLbl.Position = UDim2.fromOffset(12, 44)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.Text = dp.DisplayName
		nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextScaled = true
		nameLbl.Parent = card
		Theme.AddTextOutline(nameLbl, 2.2, Theme.Palette.OutlineBlack)

		local descLbl = Instance.new("TextLabel")
		descLbl.Size = UDim2.new(1, -24, 0, 34)
		descLbl.Position = UDim2.fromOffset(12, 70)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = Enum.Font.GothamBold
		descLbl.Text = dp.Description
		descLbl.TextColor3 = Color3.fromRGB(205, 218, 236)
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextYAlignment = Enum.TextYAlignment.Top
		descLbl.TextWrapped = true
		descLbl.TextSize = 11
		descLbl.Parent = card

		local buyBtnDp = Instance.new("TextButton")
		buyBtnDp.Size = UDim2.new(1, -24, 0, 36)
		buyBtnDp.Position = UDim2.new(0, 12, 1, -44)
		buyBtnDp.Text = ""
		buyBtnDp.ZIndex = 4
		buyBtnDp.Parent = card
		Theme.StyleStudButton(
			buyBtnDp,
			if starterOwned then Theme.Palette.CyanTop else Theme.Palette.GoldTop,
			if starterOwned then Theme.Palette.CyanBottom else Theme.Palette.GoldBottom,
			if starterOwned then Theme.Palette.OutlineCyan else Theme.Palette.OutlineGold,
			10,
			0.45
		)

		local buyLblDp = Instance.new("TextLabel")
		buyLblDp.Size = UDim2.fromScale(1, 1)
		buyLblDp.BackgroundTransparency = 1
		buyLblDp.Font = Enum.Font.FredokaOne
		buyLblDp.Text = if starterOwned
			then "CLAIMED ✓"
			else string.format("R$ %d  BUY", dp.RobuxPrice)
		buyLblDp.TextColor3 = Color3.fromRGB(255, 255, 255)
		buyLblDp.TextSize = 18
		buyLblDp.ZIndex = 7
		buyLblDp.Parent = buyBtnDp
		Theme.AddTextOutline(buyLblDp, 2.6, Theme.Palette.OutlineBlack)

		buyBtnDp.Activated:Connect(function()
			Remotes.GetEvent(Remotes.EventNames.RequestPromptDevProduct):FireServer(dp.Id)
		end)
	end
end

-- Offers the next locked incubator, nothing once all six are open
local function addIncubatorBuyCard(parent: Instance, profile: PupupomppuProfile)
	local slot = (profile.UnlockedIncubators or RebirthConfig.BaseIncubators) + 1
	local cost = GameConfig.IncubatorSlotCosts[slot]
	if not cost then
		return
	end
	local canAfford = profile.Cash >= cost
	local card = makeRowCard(parent, 76, Theme.Palette.CyanTop)
	addCardText(
		card,
		string.format("INCUBATOR #%d — LOCKED", slot),
		"Hatch one more egg at the same time. Yours forever!",
		Color3.fromRGB(145, 245, 225)
	)
	makeActionButton(
		card,
		"BUY " .. formatCash(cost),
		if canAfford then Theme.Palette.LimeTop else Color3.fromRGB(110, 120, 136),
		if canAfford then Theme.Palette.LimeBottom else Color3.fromRGB(76, 84, 98),
		if canAfford then Theme.Palette.OutlineGreen else Theme.Palette.OutlineBlack,
		function()
			Remotes.GetEvent(Remotes.EventNames.BuyIncubatorSlot):FireServer(slot)
		end
	)
end

local function rebuildTabContent()
	if not scrollList then
		return
	end
	clearListChildren(scrollList)
	restockCountdownLabel = nil

	if modalHeaderTitle then
		modalHeaderTitle.Text = TAB_TITLES[activeTab] or "Shop"
	end

	for tabId, entry in sideTabs do
		local isActive = tabId == activeTab
		entry.Label.TextColor3 = if isActive
			then Color3.fromRGB(255, 234, 78)
			else Color3.fromRGB(255, 255, 255)
		entry.Glow.Transparency = if isActive then 0 else 1
		TweenService:Create(
			entry.Scale,
			TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = if isActive then 1.12 else 0.96 }
		):Play()
	end

	if activeTab == "Robux" then
		buildRobuxShopContent(scrollList)
		return
	end

	local profile = currentProfile
	if not profile then
		return
	end

	if activeTab == "Legs" then
		buildEggShowcaseBanner(scrollList, profile)
		for _, leg in LegUpgradeConfig.List do
			local owned = profile.OwnedLegs[leg.Id] == true
			local equipped = profile.EquippedLegs == leg.Id
			local card = makeRowCard(
				scrollList,
				78,
				if equipped then Theme.Palette.LimeTop else Theme.Palette.CyanTop
			)
			local statsLine = string.format(
				"Egg Luck: %.2fx  ·  100%% Pure Luck (0%% Jump/Speed P2W)",
				leg.LuckMultiplier
			)
			addCardText(card, leg.DisplayName, statsLine, Color3.fromRGB(145, 245, 255))

			if equipped then
				makeActionButton(
					card,
					"EQUIPPED",
					Theme.Palette.LimeTop,
					Theme.Palette.LimeBottom,
					Theme.Palette.OutlineGreen,
					function() end
				)
			elseif owned then
				makeActionButton(
					card,
					"EQUIP",
					Theme.Palette.CyanTop,
					Theme.Palette.CyanBottom,
					Theme.Palette.OutlineCyan,
					function()
						Remotes.GetEvent(Remotes.EventNames.RequestEquipLegUpgrade)
							:FireServer(leg.Id)
					end
				)
			else
				local canAfford = profile.Cash >= leg.Cost
				makeActionButton(
					card,
					"BUY " .. formatCash(leg.Cost),
					if canAfford then Theme.Palette.GoldTop else Color3.fromRGB(110, 120, 136),
					if canAfford then Theme.Palette.GoldBottom else Color3.fromRGB(76, 84, 98),
					if canAfford then Theme.Palette.OutlineGold else Theme.Palette.OutlineBlack,
					function()
						Remotes.GetEvent(Remotes.EventNames.RequestBuyLegUpgrade):FireServer(leg.Id)
					end
				)
			end
		end
	elseif activeTab == "Restock" then
		local ok, srvTime = pcall(function()
			return Workspace:GetServerTimeNow()
		end)
		local nowSec = if ok and typeof(srvTime) == "number" then srvTime else os.time()
		local remSec = RestockShopConfig.GetSecondsUntilNextRestock(nowSec)

		local topCard = makeRowCard(scrollList, 72, Theme.Palette.CyanTop)
		local cTitle = Instance.new("TextLabel")
		cTitle.Size = UDim2.new(1, -28, 0, 26)
		cTitle.Position = UDim2.fromOffset(22, 8)
		cTitle.BackgroundTransparency = 1
		cTitle.Font = Enum.Font.FredokaOne
		cTitle.Text = "GLOBAL 5-MIN RESTOCK  ·  NEXT IN " .. formatMMSS(remSec)
		cTitle.TextColor3 = Theme.Palette.CyanTop
		cTitle.TextXAlignment = Enum.TextXAlignment.Left
		cTitle.TextScaled = true
		cTitle.Parent = topCard
		Theme.AddTextOutline(cTitle, 2.4, Theme.Palette.OutlineBlack)
		restockCountdownLabel = cTitle

		local cDesc = Instance.new("TextLabel")
		cDesc.Size = UDim2.new(1, -28, 0, 26)
		cDesc.Position = UDim2.fromOffset(22, 38)
		cDesc.BackgroundTransparency = 1
		cDesc.Font = Enum.Font.GothamBold
		cDesc.Text =
			"Synced worldwide across every server! Grab limited Fusion Eggs, Elixirs, Shields & 25% OFF Trails!"
		cDesc.TextColor3 = Color3.fromRGB(218, 228, 242)
		cDesc.TextXAlignment = Enum.TextXAlignment.Left
		cDesc.TextWrapped = true
		cDesc.TextSize = 12
		cDesc.Parent = topCard

		local offers = if restockSnapshot and typeof(restockSnapshot.Offers) == "table"
			then restockSnapshot.Offers :: { { [string]: any } }
			else RestockShopConfig.GenerateCycleOffers(RestockShopConfig.GetCycleId(nowSec))

		for _, offer in offers do
			local remaining = if typeof(offer.Remaining) == "number"
				then offer.Remaining
				else offer.MaxStock
			local alreadyOwned = offer.AlreadyOwned == true
			local accent = if typeof(offer.AccentColor) == "Color3"
				then offer.AccentColor
				else Theme.Palette.GoldTop
			local card = makeRowCard(scrollList, 84, accent)
			local stockText = if alreadyOwned
				then "OWNED ✓"
				elseif remaining <= 0 then "SOLD OUT!"
				else string.format("STOCK: %d / %d", remaining, offer.MaxStock)
			addCardText(
				card,
				string.format("%s  [%s]", offer.DisplayName, offer.Tag or "STOCK"),
				string.format("%s · %s", stockText, offer.Description),
				accent
			)
			if alreadyOwned then
				makeActionButton(
					card,
					"OWNED ✓",
					Theme.Palette.CyanTop,
					Theme.Palette.CyanBottom,
					Theme.Palette.OutlineCyan,
					function() end
				)
			elseif remaining <= 0 then
				makeActionButton(
					card,
					"SOLD OUT",
					Color3.fromRGB(110, 118, 132),
					Color3.fromRGB(72, 78, 90),
					Theme.Palette.OutlineBlack,
					function() end
				)
			else
				local canAfford = profile.Cash >= offer.PriceCash
				local offerId = tostring(offer.Id)
				makeActionButton(
					card,
					"BUY " .. formatCash(offer.PriceCash),
					if canAfford then Theme.Palette.LimeTop else Color3.fromRGB(110, 120, 136),
					if canAfford then Theme.Palette.LimeBottom else Color3.fromRGB(76, 84, 98),
					if canAfford then Theme.Palette.OutlineGreen else Theme.Palette.OutlineBlack,
					function()
						Remotes.GetEvent(Remotes.EventNames.RequestBuyRestockItem)
							:FireServer(offerId)
					end
				)
			end
		end
	elseif activeTab == "Level" then
		local level = profile.PlayerLevel or 1
		local legacyRebirths = profile.Rebirths or 0
		local xpAttr = localPlayer:GetAttribute("PlayerXP")
		local xp = if typeof(xpAttr) == "number" then xpAttr else profile.PlayerXP or 0
		local bonus = PlayerLevelConfig.GetJumpBonus(level)
		local plotTier = PlayerLevelConfig.GetPlotTier(level, legacyRebirths)

		local levelCard = makeRowCard(scrollList, 96, plotTier.AccentColor)
		addCardText(
			levelCard,
			string.format("LEVEL %d  (%s)", level, plotTier.DisplayName),
			string.format(
				"%s · Space Jump: +%d studs and x%.2f power",
				if level >= PlayerLevelConfig.MaxLevel
					then "MAX LEVEL"
					else string.format("XP %d / %d", xp, PlayerLevelConfig.GetXPToNext(level)),
				bonus.AltitudeFlatBonus,
				bonus.JumpPowerMultiplier
			),
			plotTier.AccentColor
		)

		local rewards = PlayerLevelConfig.XPRewards
		local xpCard = makeRowCard(scrollList, 80, Theme.Palette.LimeTop)
		addCardText(
			xpCard,
			"HOW TO GET XP",
			string.format(
				"Finish a run: %d x gate · Steal an egg: %d · Hatch a pet: %d · Daily quest: %d",
				rewards.HeistExtracted,
				rewards.EggStolen,
				rewards.PetHatched,
				rewards.DailyQuest
			),
			Theme.Palette.LimeTop
		)

		addIncubatorBuyCard(scrollList, profile)

		local tierCard = makeRowCard(scrollList, 80, Theme.Palette.GoldTop)
		addCardText(
			tierCard,
			"LEVELS NEVER RESET!",
			if legacyRebirths > 0
				then string.format(
					"Your %d Rebirths still give %.1fx Cash forever.",
					legacyRebirths,
					RebirthConfig.GetCashMultiplier(legacyRebirths)
				)
				else "Plot looks: Stone Ranch at 10, Golden Fence at 25, Patrik Mansion at 50.",
			Theme.Palette.GoldTop
		)
	elseif activeTab == "Quests" then
		-- 1. Promo Codes Card
		local codeCard = makeRowCard(scrollList, 92, Theme.Palette.LimeTop)
		local codeTitle = Instance.new("TextLabel")
		codeTitle.Size = UDim2.new(1, -28, 0, 24)
		codeTitle.Position = UDim2.fromOffset(22, 8)
		codeTitle.BackgroundTransparency = 1
		codeTitle.Font = Enum.Font.FredokaOne
		codeTitle.Text = "REDEEM PROMO CODE (TRY: PATRIK, KAPUSTOCHKA, SPEEDRUN)"
		codeTitle.TextColor3 = Theme.Palette.LimeTop
		codeTitle.TextXAlignment = Enum.TextXAlignment.Left
		codeTitle.TextScaled = true
		codeTitle.Parent = codeCard
		Theme.AddTextOutline(codeTitle, 2.2, Theme.Palette.OutlineBlack)

		local codeBox = Instance.new("TextBox")
		codeBox.Size = UDim2.new(1, -196, 0, 38)
		codeBox.Position = UDim2.fromOffset(22, 42)
		codeBox.BackgroundColor3 = Color3.fromRGB(22, 28, 38)
		codeBox.BorderSizePixel = 0
		codeBox.Font = Enum.Font.FredokaOne
		codeBox.PlaceholderText = "Enter code here..."
		codeBox.PlaceholderColor3 = Color3.fromRGB(130, 146, 168)
		codeBox.Text = ""
		codeBox.TextColor3 = Color3.fromRGB(255, 255, 255)
		codeBox.TextSize = 18
		codeBox.ClearTextOnFocus = false
		codeBox.Parent = codeCard
		Theme.AddCorner(codeBox, 8)
		Theme.AddBorderStroke(codeBox, Theme.Palette.OutlineBlack, 2.6, 0)

		makeActionButton(
			codeCard,
			"REDEEM",
			Theme.Palette.LimeTop,
			Theme.Palette.LimeBottom,
			Theme.Palette.OutlineGreen,
			function()
				local raw = codeBox.Text
				if #raw > 0 then
					Registry.GetOrCreateEvent("RequestRedeemCode"):FireServer({ Code = raw })
					codeBox.Text = ""
				end
			end
		)

		-- 2. Daily Quests Section
		local dqHeader = makeRowCard(scrollList, 54, Theme.Palette.GoldTop)
		addCardText(
			dqHeader,
			"DAILY SPEEDRUN QUESTS (CASH + LEVEL XP!)",
			"Complete Sky Heists, Hatch Eggs, Steal in PvP & Climb Altitude for huge daily payouts!",
			Theme.Palette.GoldTop
		)

		local qSnap = dailyQuestSnapshot
		if qSnap and typeof(qSnap.Quests) == "table" then
			local progMap = if typeof(qSnap.Progress) == "table" then qSnap.Progress else {}
			local claimMap = if typeof(qSnap.Claimed) == "table" then qSnap.Claimed else {}
			for _, q in qSnap.Quests :: { { [string]: any } } do
				local qId = tostring(q.Id)
				local prog = progMap[qId] or 0
				local goal = q.Goal or 1
				local claimed = claimMap[qId] == true
				local ready = prog >= goal and not claimed
				local card = makeRowCard(
					scrollList,
					78,
					if claimed
						then Theme.Palette.CyanTop
						elseif ready then Theme.Palette.LimeTop
						else Theme.Palette.GoldTop
				)
				addCardText(
					card,
					string.format("%s  (%d / %d)", tostring(q.Title), prog, goal),
					string.format(
						"%s · Reward: %s Cash",
						tostring(q.Description),
						formatCash(q.RewardCash or 0)
					),
					if ready then Theme.Palette.LimeTop else Color3.fromRGB(255, 228, 120)
				)
				if claimed then
					makeActionButton(
						card,
						"CLAIMED ✓",
						Theme.Palette.CyanTop,
						Theme.Palette.CyanBottom,
						Theme.Palette.OutlineCyan,
						function() end
					)
				elseif ready then
					makeActionButton(
						card,
						"CLAIM!",
						Theme.Palette.LimeTop,
						Theme.Palette.LimeBottom,
						Theme.Palette.OutlineGreen,
						function()
							Registry.GetOrCreateEvent("RequestClaimDailyQuest"):FireServer({
								QuestId = qId,
							})
						end
					)
				else
					makeActionButton(
						card,
						string.format("%d/%d", prog, goal),
						Color3.fromRGB(108, 118, 134),
						Color3.fromRGB(72, 80, 94),
						Theme.Palette.OutlineBlack,
						function() end
					)
				end
			end
		end

		-- 3. Overhead Achievements & Titles Section
		local titleHeader = makeRowCard(scrollList, 54, Theme.Palette.PinkTop)
		addCardText(
			titleHeader,
			"OVERHEAD TITLES & ACHIEVEMENTS",
			"Unlock prestige overhead titles above your head + instant Cash bonuses!",
			Theme.Palette.PinkTop
		)

		local tSnap = titlesSnapshot
		if tSnap and typeof(tSnap.Definitions) == "table" then
			local unlockedMap = if typeof(tSnap.UnlockedTitles) == "table"
				then tSnap.UnlockedTitles
				else {}
			local progMap = if typeof(tSnap.Progress) == "table" then tSnap.Progress else {}
			local eqId = tostring(tSnap.EquippedTitle or "None")
			for _, def in tSnap.Definitions :: { { [string]: any } } do
				local tId = tostring(def.Id)
				local isUnlocked = unlockedMap[tId] == true
				local isEquipped = eqId == tId
				local prog = progMap[tId] or 0
				local goal = def.GoalCount or 1
				local accent = if typeof(def.Color) == "Color3"
					then def.Color
					else Theme.Palette.CyanTop
				local card = makeRowCard(scrollList, 76, accent)
				addCardText(
					card,
					string.format("%s  (%d/%d)", tostring(def.TitleText), prog, goal),
					string.format(
						"%s · Bonus: %s Cash",
						tostring(def.Description),
						formatCash(def.RewardCash or 0)
					),
					accent
				)
				if isEquipped then
					makeActionButton(
						card,
						"EQUIPPED",
						Theme.Palette.LimeTop,
						Theme.Palette.LimeBottom,
						Theme.Palette.OutlineGreen,
						function()
							Registry.GetOrCreateEvent("RequestEquipTitle"):FireServer({
								TitleId = "None",
							})
						end
					)
				elseif isUnlocked then
					makeActionButton(
						card,
						"EQUIP TITLE",
						Theme.Palette.CyanTop,
						Theme.Palette.CyanBottom,
						Theme.Palette.OutlineCyan,
						function()
							Registry.GetOrCreateEvent("RequestEquipTitle"):FireServer({
								TitleId = tId,
							})
						end
					)
				else
					makeActionButton(
						card,
						"LOCKED",
						Color3.fromRGB(108, 118, 134),
						Color3.fromRGB(72, 80, 94),
						Theme.Palette.OutlineBlack,
						function() end
					)
				end
			end
		end
	elseif activeTab == "Gear" then
		for _, toolId in { "CarrotBat", "StickyCabbage" } do
			local tool = ToolConfig.GetTool(toolId)
			if not tool then
				continue
			end
			local owned = profile.OwnedTools[tool.Id] == true
			local card = makeRowCard(scrollList, 78, Theme.Palette.OrangeTop)
			addCardText(card, tool.DisplayName, tool.Description, Color3.fromRGB(255, 206, 118))
			if owned then
				makeActionButton(
					card,
					"OWNED",
					Theme.Palette.LimeTop,
					Theme.Palette.LimeBottom,
					Theme.Palette.OutlineGreen,
					function() end
				)
			else
				local canAfford = profile.Cash >= tool.Cost
				makeActionButton(
					card,
					"BUY " .. formatCash(tool.Cost),
					if canAfford then Theme.Palette.GoldTop else Color3.fromRGB(110, 120, 136),
					if canAfford then Theme.Palette.GoldBottom else Color3.fromRGB(76, 84, 98),
					if canAfford then Theme.Palette.OutlineGold else Theme.Palette.OutlineBlack,
					function()
						Remotes.GetEvent(Remotes.EventNames.RequestBuyGear):FireServer({
							Kind = "Tool",
							ItemId = tool.Id,
						})
					end
				)
			end
		end

		for _, trail in ToolConfig.Trails do
			local owned = profile.OwnedTrails[trail.Id] == true
			local equipped = profile.EquippedTrail == trail.Id
			local card = makeRowCard(scrollList, 80, trail.Color)
			addCardText(
				card,
				string.format("%s  [%s]", trail.DisplayName, trail.Tag),
				trail.Description,
				trail.Color
			)
			-- Live multi-color gradient preview strip along the bottom edge of the trail card!
			if trail.Id ~= "None" then
				local swatch = Instance.new("Frame")
				swatch.Size = UDim2.new(1, -206, 0, 6)
				swatch.Position = UDim2.new(0, 22, 1, -10)
				swatch.BorderSizePixel = 0
				swatch.BackgroundColor3 = trail.Color
				swatch.Parent = card
				Theme.AddCorner(swatch, 3)
				local grad = Instance.new("UIGradient")
				if trail.SecondaryColor and trail.TertiaryColor then
					grad.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, trail.Color),
						ColorSequenceKeypoint.new(0.5, trail.SecondaryColor),
						ColorSequenceKeypoint.new(1, trail.TertiaryColor),
					})
				elseif trail.SecondaryColor then
					grad.Color = ColorSequence.new(trail.Color, trail.SecondaryColor)
				end
				grad.Parent = swatch
			end
			if equipped then
				makeActionButton(
					card,
					"EQUIPPED",
					Theme.Palette.LimeTop,
					Theme.Palette.LimeBottom,
					Theme.Palette.OutlineGreen,
					function() end
				)
			elseif owned then
				makeActionButton(
					card,
					"EQUIP",
					Theme.Palette.CyanTop,
					Theme.Palette.CyanBottom,
					Theme.Palette.OutlineCyan,
					function()
						Remotes.GetEvent(Remotes.EventNames.RequestEquipTrail):FireServer(trail.Id)
					end
				)
			else
				local canAfford = profile.Cash >= trail.Cost
				makeActionButton(
					card,
					"BUY " .. formatCash(trail.Cost),
					if canAfford then Theme.Palette.GoldTop else Color3.fromRGB(110, 120, 136),
					if canAfford then Theme.Palette.GoldBottom else Color3.fromRGB(76, 84, 98),
					if canAfford then Theme.Palette.OutlineGold else Theme.Palette.OutlineBlack,
					function()
						Remotes.GetEvent(Remotes.EventNames.RequestBuyGear):FireServer({
							Kind = "Trail",
							ItemId = trail.Id,
						})
					end
				)
			end
		end
	elseif activeTab == "Dances" then
		local ownedDances = profile.OwnedDances or {}
		local equippedDance = profile.EquippedDance or DanceConfig.DefaultId
		local eqDef = DanceConfig.GetById(equippedDance)

		local headerCard = makeRowCard(scrollList, 68, Theme.Palette.PinkTop)
		addCardText(
			headerCard,
			"DANCE PAD COSMETICS — "
				.. (if eqDef then string.upper(eqDef.DisplayName) else "BUNNY HIGH-KNEES"),
			"Step on your Plot Dance Pad to perform your equipped choreography! (100% Cosmetic)",
			Color3.fromRGB(255, 162, 242)
		)

		for _, dance in DanceConfig.List do
			local owned = ownedDances[dance.Id] == true or dance.Cost == 0
			local equipped = equippedDance == dance.Id
			local card = makeRowCard(
				scrollList,
				82,
				if equipped then Theme.Palette.LimeTop else dance.AccentColor
			)
			local titleText =
				string.format("%s  [%s · %d BPM]", dance.DisplayName, dance.Tag, dance.Bpm)
			addCardText(card, titleText, dance.Description, dance.AccentColor)

			if equipped then
				makeActionButton(
					card,
					"EQUIPPED",
					Theme.Palette.LimeTop,
					Theme.Palette.LimeBottom,
					Theme.Palette.OutlineGreen,
					function() end
				)
			elseif owned then
				makeActionButton(
					card,
					"EQUIP",
					Theme.Palette.PinkTop,
					Theme.Palette.PinkBottom,
					Theme.Palette.OutlinePurple,
					function()
						Remotes.GetEvent(Remotes.EventNames.RequestEquipDance):FireServer(dance.Id)
					end
				)
			else
				local canAfford = profile.Cash >= dance.Cost
				makeActionButton(
					card,
					"BUY " .. formatCash(dance.Cost),
					if canAfford then Theme.Palette.GoldTop else Color3.fromRGB(110, 120, 136),
					if canAfford then Theme.Palette.GoldBottom else Color3.fromRGB(76, 84, 98),
					if canAfford then Theme.Palette.OutlineGold else Theme.Palette.OutlineBlack,
					function()
						Remotes.GetEvent(Remotes.EventNames.RequestBuyDance):FireServer(dance.Id)
					end
				)
			end
		end
	elseif activeTab == "Pets" then
		local eqList = profile.EquippedPetUids or {}
		local maxEq = getEffectiveMaxPetSlots(profile)
		local eqLookup: { [string]: boolean } = {}
		for _, uid in eqList do
			eqLookup[uid] = true
		end

		local bestNormalRate = 0
		for _, pet in profile.Pets do
			if pet.IsHuge ~= true and pet.CashPerSec > bestNormalRate then
				bestNormalRate = pet.CashPerSec
			end
		end

		local totalRate = 0
		for _, pet in profile.Pets do
			if eqLookup[pet.Uid] then
				if pet.IsHuge == true and bestNormalRate > 0 then
					local mutMult = PetMutationConfig.GetMutationMultiplier(pet.Mutation)
					local dyn = math.floor(
						bestNormalRate * PetMutationConfig.HugeDynamicMultiplier * mutMult + 0.5
					)
					totalRate += math.max(pet.CashPerSec, dyn)
				else
					totalRate += pet.CashPerSec
				end
			end
		end
		local boostedRate = math.floor(totalRate * getCashMultiplier())

		local summaryCard = makeRowCard(scrollList, 78, Theme.Palette.PurpleTop)
		local kapNormal = profile.KapustochkaNormal or 0
		local kapGolden = profile.KapustochkaGolden or 0
		addCardText(
			summaryCard,
			string.format(
				"EQUIPPED PETS: %d / %d  (+%s/s)",
				#eqList,
				maxEq,
				formatCash(boostedRate)
			),
			string.format(
				"Bag: %d / %d · 🥬 Kapustochka: %d · ✨ Golden: %d · Visit Plaza Overclock Labs for 20x Evolution & Tier V Enchants!",
				#profile.Pets,
				GameConfig.MaxPetInventory,
				kapNormal,
				kapGolden
			),
			Color3.fromRGB(224, 178, 255)
		)
		makeActionButton(
			summaryCard,
			"EQUIP BEST",
			if #profile.Pets > 0 then Theme.Palette.LimeTop else Color3.fromRGB(110, 120, 136),
			if #profile.Pets > 0 then Theme.Palette.LimeBottom else Color3.fromRGB(76, 84, 98),
			if #profile.Pets > 0 then Theme.Palette.OutlineGreen else Theme.Palette.OutlineBlack,
			function()
				Remotes.GetEvent(Remotes.EventNames.RequestEquipBestPets):FireServer()
			end
		)

		local baseMax = profile.MaxEquippedPets or GameConfig.StartingPetEquipSlots
		local nextSlot = baseMax + 1
		local slotCost = GameConfig.PetSlotUpgradeCosts[nextSlot]
		local slotCard = makeRowCard(scrollList, 74, Theme.Palette.GoldTop)
		if nextSlot <= GameConfig.MaxPetEquipSlots and typeof(slotCost) == "number" then
			local canAfford = profile.Cash >= slotCost
			addCardText(
				slotCard,
				string.format("UNLOCK PET SLOT #%d (%d -> %d)", nextSlot, maxEq, maxEq + 1),
				"Equip another roaming pet in your meadow (or grab +4 Pet Slots in Robux Shop!).",
				Color3.fromRGB(255, 228, 92)
			)
			makeActionButton(
				slotCard,
				"+1 SLOT " .. formatCash(slotCost),
				if canAfford then Theme.Palette.GoldTop else Color3.fromRGB(110, 120, 136),
				if canAfford then Theme.Palette.GoldBottom else Color3.fromRGB(76, 84, 98),
				if canAfford then Theme.Palette.OutlineGold else Theme.Palette.OutlineBlack,
				function()
					Remotes.GetEvent(Remotes.EventNames.RequestUpgradePetSlots):FireServer()
				end
			)
		else
			addCardText(
				slotCard,
				string.format("MAX BASE SLOTS UNLOCKED (%d TOTAL)!", maxEq),
				"Your Safe Pet Meadow is at maximum base capacity!",
				Color3.fromRGB(255, 135, 245)
			)
			makeActionButton(
				slotCard,
				"MAXED",
				Theme.Palette.PurpleTop,
				Theme.Palette.PurpleBottom,
				Theme.Palette.OutlinePurple,
				function() end
			)
		end

		if #profile.Pets == 0 then
			local emptyCard = makeRowCard(scrollList, 76, Theme.Palette.CyanTop)
			addCardText(
				emptyCard,
				"NO HATCHED PETS YET!",
				"Jump Into Space -> Extract an Egg -> Hatch it in your Plot Incubator!",
				Color3.fromRGB(175, 228, 255)
			)
		else
			local sortedPets: { HatchedPetRecord } = table.clone(profile.Pets)
			table.sort(sortedPets, function(a: HatchedPetRecord, b: HatchedPetRecord): boolean
				local aEq = eqLookup[a.Uid] == true
				local bEq = eqLookup[b.Uid] == true
				if aEq ~= bEq then
					return aEq
				end
				if a.CashPerSec ~= b.CashPerSec then
					return a.CashPerSec > b.CashPerSec
				end
				return a.Uid < b.Uid
			end)

			local activeBuddyUid = profile.ActiveBuddyPetId
				or localPlayer:GetAttribute("ActiveBuddyPetId") :: string?
			for _, pet in sortedPets do
				local isEquipped = eqLookup[pet.Uid] == true
				local isBuddy = activeBuddyUid == pet.Uid
				local isLocked = pet.Locked == true
				local petLevel = if typeof(pet.Level) == "number" and pet.Level >= 1
					then math.clamp(math.floor(pet.Level), 1, 99)
					else 1
				local evoId =
					OverclockConfig.InferEvolutionTier(pet.EvolutionTier, pet.FuseTier, pet.Name)
				local evoDef = OverclockConfig.GetEvolutionDef(evoId)
				local eggDef = EggConfig.GetByRarity(pet.Rarity)
				local accent = if evoDef.Index >= 3
					then evoDef.AccentColor
					elseif eggDef then eggDef.BeaconColor
					else Theme.Palette.CyanTop
				local card = makeRowCard(scrollList, 128, accent)

				-- Title line: Lock + Level badge (★ Lv25+, 👑 Lv99) + Pet Name + EvolutionTier + WeightKg
				local lvTag = if petLevel >= 99
					then "👑 Lv.99 MAX"
					elseif petLevel >= 25 then string.format("★ Lv.%d", petLevel)
					else string.format("Lv.%d", petLevel)
				local tags: { string } = { lvTag }
				if evoDef.Index > 0 then
					table.insert(
						tags,
						string.format(
							"%s %.1fx",
							string.upper(evoDef.DisplayName),
							evoDef.Multiplier
						)
					)
				else
					table.insert(tags, "NORMAL 1.0x")
				end
				if pet.IsSecret then
					table.insert(tags, "SECRET")
				elseif pet.IsHuge then
					table.insert(tags, "HUGE")
				end
				local weightKg = if typeof(pet.WeightKg) == "number" and pet.WeightKg > 0
					then pet.WeightKg
					else 2.5
				local wt = PetMutationConfig.GetWeightTier(weightKg)
				table.insert(tags, string.format("%.1fkg %s", weightKg, wt.Label))
				local mutDef = PetMutationConfig.GetMutationDef(pet.Mutation)
				if mutDef then
					table.insert(tags, mutDef.ShortTag)
				end
				local metaStr = " [" .. table.concat(tags, " · ") .. "]"

				-- Resolve Enchant Slot 1 & Slot 2 (Slot 2 unlocks at Pet Lv 50)
				local enchList = pet.Enchants
				local slot1Text = "Slot 1: Empty"
				if typeof(enchList) == "table" and enchList[1] then
					local e1 = enchList[1]
					local t1 = PetMutationConfig.GetTraitDef(e1.TraitId)
					local t1Name = if t1 then t1.DisplayName else e1.TraitId
					slot1Text = string.format(
						"Slot 1: ✨ %s %s",
						t1Name,
						OverclockConfig.EnchantTierLabels[math.clamp(math.floor(e1.Tier or 1), 1, 5)]
							or "I"
					)
				elseif pet.Trait then
					local t1 = PetMutationConfig.GetTraitDef(pet.Trait)
					slot1Text = "Slot 1: ✨ " .. (if t1 then t1.DisplayName else pet.Trait) .. " I"
				end

				local slot2Text = "🔒 Slot 2: Unlocks at Lv.50"
				if petLevel >= 50 then
					if typeof(enchList) == "table" and enchList[2] then
						local e2 = enchList[2]
						local t2 = PetMutationConfig.GetTraitDef(e2.TraitId)
						local t2Name = if t2 then t2.DisplayName else e2.TraitId
						slot2Text = string.format(
							"Slot 2: ✨ %s %s",
							t2Name,
							OverclockConfig.EnchantTierLabels[math.clamp(
								math.floor(e2.Tier or 1),
								1,
								5
							)] or "I"
						)
					else
						slot2Text = "Slot 2: Empty (Unlocked!)"
					end
				end

				local effRate = pet.CashPerSec
				if pet.IsHuge == true and bestNormalRate > 0 then
					local mMult = PetMutationConfig.GetMutationMultiplier(pet.Mutation)
					effRate = math.max(
						effRate,
						math.floor(
							bestNormalRate * PetMutationConfig.HugeDynamicMultiplier * mMult + 0.5
						)
					)
				end

				local tLbl = Instance.new("TextLabel")
				tLbl.Size = UDim2.new(1, -36, 0, 24)
				tLbl.Position = UDim2.fromOffset(20, 8)
				tLbl.BackgroundTransparency = 1
				tLbl.Font = Enum.Font.FredokaOne
				tLbl.Text = (if isLocked then "🔒 " else "") .. pet.Name .. metaStr
				tLbl.TextColor3 = accent
				tLbl.TextXAlignment = Enum.TextXAlignment.Left
				tLbl.TextScaled = true
				tLbl.Parent = card
				Theme.AddTextOutline(tLbl, 2.2, Theme.Palette.OutlineBlack)

				local statusTag = if isBuddy
					then "★ ACTIVE BUDDY (5x XP + 18m Magnet)"
					elseif isEquipped then "Roaming in Safe Meadow"
					else "In Inventory"
				local dLbl = Instance.new("TextLabel")
				dLbl.Size = UDim2.new(1, -36, 0, 34)
				dLbl.Position = UDim2.fromOffset(20, 34)
				dLbl.BackgroundTransparency = 1
				dLbl.Font = Enum.Font.GothamBold
				dLbl.Text = string.format(
					"%s · +%s/s · %s\n%s  |  %s",
					pet.Rarity,
					formatCash(effRate),
					statusTag,
					slot1Text,
					slot2Text
				)
				dLbl.TextColor3 = Color3.fromRGB(220, 232, 248)
				dLbl.TextXAlignment = Enum.TextXAlignment.Left
				dLbl.TextWrapped = true
				dLbl.TextSize = 11
				dLbl.Parent = card

				local petUid = pet.Uid

				-- Action strip (bottom row): Lock, Set Buddy, Feed XP, Equip — all >= 44px height!
				local btnRowY = 74

				-- 1. Lock / Unlock protection button
				local lockBtn = Instance.new("TextButton")
				lockBtn.Size = UDim2.fromOffset(48, 44)
				lockBtn.Position = UDim2.fromOffset(20, btnRowY)
				lockBtn.Text = ""
				lockBtn.ZIndex = 4
				lockBtn.Parent = card
				Theme.StyleStudButton(
					lockBtn,
					if isLocked then Theme.Palette.GoldTop else Color3.fromRGB(96, 106, 122),
					if isLocked then Theme.Palette.GoldBottom else Color3.fromRGB(64, 72, 86),
					if isLocked then Theme.Palette.OutlineGold else Theme.Palette.OutlineBlack,
					8,
					0.45
				)
				local lockLbl = Instance.new("TextLabel")
				lockLbl.Size = UDim2.fromScale(1, 1)
				lockLbl.BackgroundTransparency = 1
				lockLbl.Font = Enum.Font.FredokaOne
				lockLbl.Text = if isLocked then "🔒" else "🔓"
				lockLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
				lockLbl.TextSize = 18
				lockLbl.ZIndex = 7
				lockLbl.Parent = lockBtn
				lockBtn.Activated:Connect(function()
					Remotes.GetEvent(Remotes.EventNames.RequestTogglePetLock):FireServer(petUid)
				end)

				-- 2. Set / Unset 3D Active Buddy button
				local buddyBtn = Instance.new("TextButton")
				buddyBtn.Size = UDim2.fromOffset(112, 44)
				buddyBtn.Position = UDim2.fromOffset(76, btnRowY)
				buddyBtn.Text = ""
				buddyBtn.ZIndex = 4
				buddyBtn.Parent = card
				Theme.StyleStudButton(
					buddyBtn,
					if isBuddy then Theme.Palette.GoldTop else Theme.Palette.CyanTop,
					if isBuddy then Theme.Palette.GoldBottom else Theme.Palette.CyanBottom,
					if isBuddy then Theme.Palette.OutlineGold else Theme.Palette.OutlineCyan,
					8,
					0.45
				)
				local buddyLbl = Instance.new("TextLabel")
				buddyLbl.Size = UDim2.new(1, -8, 1, -4)
				buddyLbl.Position = UDim2.fromOffset(4, 2)
				buddyLbl.BackgroundTransparency = 1
				buddyLbl.Font = Enum.Font.FredokaOne
				buddyLbl.Text = if isBuddy then "★ BUDDY" else "SET BUDDY"
				buddyLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
				buddyLbl.TextScaled = true
				buddyLbl.ZIndex = 7
				buddyLbl.Parent = buddyBtn
				Theme.AddTextOutline(buddyLbl, 2.0, Theme.Palette.OutlineBlack)
				buddyBtn.Activated:Connect(function()
					Remotes.GetEvent(Remotes.EventNames.SetActiveBuddy)
						:FireServer(if isBuddy then nil else petUid)
				end)

				-- 3. Feed XP button (uses KapustochkaNormal first, or KapustochkaGolden if normal == 0)
				local canFeedNormal = kapNormal > 0 and petLevel < 99
				local canFeedGolden = kapGolden > 0
				local canFeed = canFeedNormal or canFeedGolden
				local feedKind = if canFeedNormal then "KapustochkaNormal" else "KapustochkaGolden"
				local feedBtn = Instance.new("TextButton")
				feedBtn.Size = UDim2.fromOffset(116, 44)
				feedBtn.Position = UDim2.fromOffset(196, btnRowY)
				feedBtn.Text = ""
				feedBtn.ZIndex = 4
				feedBtn.Parent = card
				Theme.StyleStudButton(
					feedBtn,
					if canFeed then Theme.Palette.PurpleTop else Color3.fromRGB(96, 106, 122),
					if canFeed then Theme.Palette.PurpleBottom else Color3.fromRGB(64, 72, 86),
					if canFeed then Theme.Palette.OutlinePurple else Theme.Palette.OutlineBlack,
					8,
					0.45
				)
				local feedLbl = Instance.new("TextLabel")
				feedLbl.Size = UDim2.new(1, -8, 1, -4)
				feedLbl.Position = UDim2.fromOffset(4, 2)
				feedLbl.BackgroundTransparency = 1
				feedLbl.Font = Enum.Font.FredokaOne
				feedLbl.Text = if canFeedNormal
					then "🥬 FEED XP"
					elseif canFeedGolden then "✨ GOLD XP"
					elseif petLevel >= 99 then "MAX LV.99"
					else "FEED XP (0)"
				feedLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
				feedLbl.TextScaled = true
				feedLbl.ZIndex = 7
				feedLbl.Parent = feedBtn
				Theme.AddTextOutline(feedLbl, 2.0, Theme.Palette.OutlineBlack)
				feedBtn.Activated:Connect(function()
					Remotes.GetEvent(Remotes.EventNames.FeedPetXP):FireServer({
						PetUid = petUid,
						Kind = feedKind,
						Quantity = 1,
					})
				end)

				-- 4. Equip / Unequip meadow slot button
				local eqBtn = Instance.new("TextButton")
				eqBtn.Size = UDim2.fromOffset(108, 44)
				eqBtn.AnchorPoint = Vector2.new(1, 0)
				eqBtn.Position = UDim2.new(1, -14, 0, btnRowY)
				eqBtn.Text = ""
				eqBtn.ZIndex = 4
				eqBtn.Parent = card
				local hasRoom = #eqList < maxEq
				Theme.StyleStudButton(
					eqBtn,
					if isEquipped
						then Theme.Palette.LimeTop
						elseif hasRoom then Theme.Palette.CyanTop
						else Color3.fromRGB(110, 120, 136),
					if isEquipped
						then Theme.Palette.LimeBottom
						elseif hasRoom then Theme.Palette.CyanBottom
						else Color3.fromRGB(76, 84, 98),
					if isEquipped
						then Theme.Palette.OutlineGreen
						elseif hasRoom then Theme.Palette.OutlineCyan
						else Theme.Palette.OutlineBlack,
					8,
					0.45
				)
				local eqLbl = Instance.new("TextLabel")
				eqLbl.Size = UDim2.new(1, -8, 1, -4)
				eqLbl.Position = UDim2.fromOffset(4, 2)
				eqLbl.BackgroundTransparency = 1
				eqLbl.Font = Enum.Font.FredokaOne
				eqLbl.Text = if isEquipped then "EQUIPPED" elseif hasRoom then "EQUIP" else "FULL"
				eqLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
				eqLbl.TextScaled = true
				eqLbl.ZIndex = 7
				eqLbl.Parent = eqBtn
				Theme.AddTextOutline(eqLbl, 2.2, Theme.Palette.OutlineBlack)
				eqBtn.Activated:Connect(function()
					Remotes.GetEvent(Remotes.EventNames.RequestToggleEquipPet):FireServer(petUid)
				end)
			end
		end
	elseif activeTab == "Index" then
		buildEggShowcaseBanner(scrollList, profile)
		local discoveredPets = countDiscoveredBasePets(profile)
		local idxHeader = makeRowCard(scrollList, 62, Theme.Palette.CyanTop)
		addCardText(
			idxHeader,
			string.format(
				"EGG SHOP & PET INDEX — %d / %d PETS DISCOVERED!",
				discoveredPets,
				EggConfig.TotalPetCount
			),
			"Starter eggs are buyable for Fusion. Epic and rarer eggs are SKY HEIST ONLY!",
			Color3.fromRGB(145, 245, 255)
		)

		-- [DEV 2] Claimable Egg Index Milestones (15 / 30 / 45 / 64 / 90 / all)!
		local claimedMap = profile.ClaimedIndexMilestones or {}
		for _, m in EggConfig.IndexMilestones do
			local isClaimed = claimedMap[m.Id] == true
			local isReady = discoveredPets >= m.RequiredCount and not isClaimed
			local mCard = makeRowCard(scrollList, 70, m.AccentColor)
			addCardText(
				mCard,
				string.format("%s  (%d/%d)", m.Title, discoveredPets, m.RequiredCount),
				m.RewardSummary,
				m.AccentColor
			)
			local mId = m.Id
			if isClaimed then
				makeActionButton(
					mCard,
					"CLAIMED ✓",
					Theme.Palette.CyanTop,
					Theme.Palette.CyanBottom,
					Theme.Palette.OutlineCyan,
					function() end
				)
			elseif isReady then
				makeActionButton(
					mCard,
					"CLAIM!",
					Theme.Palette.LimeTop,
					Theme.Palette.LimeBottom,
					Theme.Palette.OutlineGreen,
					function()
						Remotes.GetEvent(Remotes.EventNames.RequestClaimIndexMilestone)
							:FireServer(mId)
					end
				)
			else
				makeActionButton(
					mCard,
					string.format("%d/%d", discoveredPets, m.RequiredCount),
					Color3.fromRGB(108, 118, 134),
					Color3.fromRGB(72, 80, 94),
					Theme.Palette.OutlineBlack,
					function() end
				)
			end
		end

		for _, rarity in EggConfig.Order do
			local def = EggConfig.GetByRarity(rarity)
			if not def then
				continue
			end
			local discovered = profile.DiscoveredRarities[rarity] == true
			local bagCount = profile.EggInventory[rarity] or 0
			local canBuyInShop = EggConfig.IsShopPurchasable(rarity)
			local card = makeRowCard(scrollList, 90, def.BeaconColor)
			local samplePets = {}
			-- Deep-space eggs have three species; the other three are their rare looks
			local shownPets = if def.PetWeights then 3 else 4
			for i = 1, math.min(shownPets, #def.PetNames) do
				table.insert(samplePets, def.PetNames[i])
			end
			local petPreview = table.concat(samplePets, ", ")
				.. (
					if def.PetWeights
						then ""
						elseif #def.PetNames > 4 then " +" .. tostring(#def.PetNames - 4) .. " more"
						else ""
				)
			local altInfo = if not canBuyInShop
				then string.format("Min Altitude: %dm · ", def.MinY)
				else ""
			-- Deep-space eggs list their pets from common to rarest, the others share one chance
			local rarest = def.PetNames[#def.PetNames]
			local rarestOdds = SkyBiomeConfig.FormatOneIn(EggConfig.GetPetChance(rarest) or 0)
			local petOdds = if def.PetWeights
				then string.format("%s %s!", string.upper(rarest), rarestOdds)
				else rarestOdds .. " each pet"
			local info = string.format(
				"%s+%s/s · %s (Wt: 72%% Std/20%% Hvy/6.5%% Gnt/1.5%% Tit) · Bag: %d%s · %s",
				altInfo,
				formatCash(def.BaseCashPerSec),
				petOdds,
				bagCount,
				if discovered then " · FOUND ✓" else "",
				petPreview
			)
			addCardText(
				card,
				string.format("%s  [%s]", def.DisplayName, def.ThemeTag),
				info,
				def.BeaconColor
			)
			if canBuyInShop and typeof(def.ShopPrice) == "number" then
				local canAfford = profile.Cash >= def.ShopPrice
				makeActionButton(
					card,
					"BUY " .. formatCash(def.ShopPrice),
					if canAfford then Theme.Palette.GoldTop else Color3.fromRGB(110, 120, 136),
					if canAfford then Theme.Palette.GoldBottom else Color3.fromRGB(76, 84, 98),
					if canAfford then Theme.Palette.OutlineGold else Theme.Palette.OutlineBlack,
					function()
						Remotes.GetEvent(Remotes.EventNames.RequestBuyEgg):FireServer(rarity)
					end
				)
			else
				makeActionButton(
					card,
					"SKY HEIST 🚀",
					Theme.Palette.PurpleTop,
					Theme.Palette.PurpleBottom,
					Theme.Palette.OutlinePurple,
					function()
						showBanner(
							string.format(
								"%s is SKY HEIST ONLY! Reach %dm on the Space Jump Pad!",
								def.DisplayName,
								def.MinY
							),
							def.BeaconColor
						)
					end
				)
			end
		end
	elseif activeTab == "Home" then
		local cashCard = makeRowCard(scrollList, 78, Theme.Palette.GoldTop)
		local eqCount = if profile.EquippedPetUids then #profile.EquippedPetUids else 0
		local maxEq = getEffectiveMaxPetSlots(profile)
		local autoCollect = ownsPass("InstantHatch")
		addCardText(
			cashCard,
			if autoCollect
				then "SAFE COLLECTOR: AUTO-COLLECT ACTIVE!"
				else "SAFE CASH COLLECTOR: " .. formatCash(profile.StoredCollectorCash),
			string.format(
				"Equipped Pets: %d/%d (Bag: %d) · Extractions: %d · 100%% Protected Plot",
				eqCount,
				maxEq,
				#profile.Pets,
				profile.TotalExtractions
			),
			Color3.fromRGB(255, 228, 92)
		)
		makeActionButton(
			cashCard,
			if autoCollect then "AUTO ON" else "COLLECT",
			Theme.Palette.LimeTop,
			Theme.Palette.LimeBottom,
			Theme.Palette.OutlineGreen,
			function()
				Remotes.GetEvent(Remotes.EventNames.RequestCollectCash):FireServer()
			end
		)

		local now = os.time()
		local unlockedInc = profile.UnlockedIncubators or RebirthConfig.BaseIncubators
		for slot = 1, unlockedInc do
			local inc = profile.Incubators[slot]
			local card = makeRowCard(scrollList, 76, Theme.Palette.CyanTop)
			if inc and inc.Rarity then
				local rem = math.max(0, inc.FinishesAt - now)
				addCardText(
					card,
					string.format("INCUBATOR #%d — %s EGG", slot, string.upper(inc.Rarity)),
					if rem <= 0
						then "Ready to hatch into your Safe Pet Meadow!"
						else string.format("Hatching... %ds remaining", rem),
					Color3.fromRGB(145, 245, 225)
				)
				makeActionButton(
					card,
					if rem <= 0 then "HATCH!" else string.format("%ds", rem),
					if rem <= 0 then Theme.Palette.LimeTop else Color3.fromRGB(108, 118, 134),
					if rem <= 0 then Theme.Palette.LimeBottom else Color3.fromRGB(72, 80, 94),
					if rem <= 0 then Theme.Palette.OutlineGreen else Theme.Palette.OutlineBlack,
					function()
						if rem <= 0 then
							Remotes.GetEvent(Remotes.EventNames.RequestClaimIncubator)
								:FireServer(slot)
						end
					end
				)
			else
				addCardText(
					card,
					string.format("INCUBATOR #%d — EMPTY", slot),
					"Place highest-rarity egg from your bag into this incubator.",
					Color3.fromRGB(210, 224, 240)
				)
				makeActionButton(
					card,
					"PLACE EGG",
					Theme.Palette.CyanTop,
					Theme.Palette.CyanBottom,
					Theme.Palette.OutlineCyan,
					function()
						Remotes.GetEvent(Remotes.EventNames.RequestPlaceEggInIncubator):FireServer({
							SlotIndex = slot,
						})
					end
				)
			end
		end
		addIncubatorBuyCard(scrollList, profile)
	end
end

local function setModalOpen(open: boolean, tab: TabId?)
	if tab then
		activeTab = tab
	end
	isModalOpen = open
	if open then
		DailyHubController.CloseWheel()
	end
	if modalBackdrop then
		modalBackdrop.Visible = open
	end
	if modalContainer then
		modalContainer.Visible = open
	end
	if open then
		rebuildTabContent()
		if modalScale then
			modalScale.Scale = 0.90
			TweenService:Create(
				modalScale,
				TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1 }
			):Play()
		end
	end
end

-- Reference Image 1 Hero Wide Studded Button (Shop Cart / Index Book)
local function makeHeroWideButton(
	parent: Instance,
	name: string,
	iconId: string,
	labelText: string,
	topColor: Color3,
	bottomColor: Color3,
	borderColor: Color3,
	layoutOrder: number,
	onClick: () -> ()
): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.LayoutOrder = layoutOrder
	btn.Size = UDim2.fromOffset(176, 52)
	btn.Text = ""
	btn.ZIndex = 2
	btn.Parent = parent
	Theme.StyleStudButton(btn, topColor, bottomColor, borderColor, 10, 0.40)

	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.Size = UDim2.fromOffset(38, 38)
	icon.Position = UDim2.fromOffset(12, 7)
	icon.BackgroundTransparency = 1
	icon.Image = iconId
	icon.ScaleType = Enum.ScaleType.Fit
	icon.ZIndex = 5
	icon.Parent = btn

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Title"
	lbl.Size = UDim2.new(1, -60, 1, -6)
	lbl.Position = UDim2.fromOffset(56, 3)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = labelText
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextSize = 26
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.ZIndex = 5
	lbl.Parent = btn
	Theme.AddTextOutline(lbl, 3.4, Theme.Palette.OutlineBlack)

	janitor:Add(btn.Activated:Connect(onClick))
	return btn
end

-- Compact Studded Cartoon Grid Tile (Pets / Wheel / Robux / Home)
local function makeStudGridTile(
	parent: Instance,
	name: string,
	iconId: string,
	labelText: string,
	topColor: Color3,
	bottomColor: Color3,
	borderColor: Color3,
	layoutOrder: number,
	onClick: () -> ()
): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.LayoutOrder = layoutOrder
	btn.Text = ""
	btn.ZIndex = 2
	btn.Parent = parent
	Theme.StyleStudButton(btn, topColor, bottomColor, borderColor, 10, 0.42)

	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Size = UDim2.fromOffset(34, 34)
	icon.Position = UDim2.new(0.5, 0, 0, 4)
	icon.BackgroundTransparency = 1
	icon.Image = iconId
	icon.ScaleType = Enum.ScaleType.Fit
	icon.ZIndex = 5
	icon.Parent = btn

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Title"
	lbl.Size = UDim2.new(1, -6, 0, 18)
	lbl.Position = UDim2.new(0, 3, 1, -20)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = labelText
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextSize = 15
	lbl.ZIndex = 5
	lbl.Parent = btn
	Theme.AddTextOutline(lbl, 2.6, Theme.Palette.OutlineBlack)

	janitor:Add(btn.Activated:Connect(onClick))
	return btn
end

local function makeTileBadge(
	parent: GuiObject,
	name: string,
	text: string,
	bgColor: Color3,
	width: number
): TextLabel
	local badge = Instance.new("TextLabel")
	badge.Name = name
	badge.Size = UDim2.fromOffset(width, 22)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.new(1, -4, 0, 4)
	badge.BackgroundColor3 = bgColor
	badge.BorderSizePixel = 0
	badge.Font = Enum.Font.FredokaOne
	badge.Text = text
	badge.TextColor3 = Color3.fromRGB(255, 255, 255)
	badge.TextSize = 13
	badge.Visible = false
	badge.ZIndex = 8
	badge.Parent = parent
	Theme.AddCorner(badge, 8)
	Theme.AddBorderStroke(badge, Theme.Palette.OutlineBlack, 2.4, 0)
	Theme.AddTextOutline(badge, 2.0, Theme.Palette.OutlineBlack)
	return badge
end

local function buildGui()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupupomppuLobbyGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 12
	gui.Parent = playerGui
	janitor:Add(gui)

	-- 1. Left Simulator Dock (Reference Image 1: Hero Shop & Index + 2x2 Pets/Wheel/Robux/Home + Music Toggle)
	-- [DEV 1] M14-06: Clean vertical ergonomics + responsive UIScale so Music, FREE GIFTS & Stats never collide!
	local leftDock = Instance.new("Frame")
	leftDock.Name = "SimulatorLeftDock"
	leftDock.Size = UDim2.fromOffset(224, 294)
	leftDock.AnchorPoint = Vector2.new(0, 0.5)
	leftDock.Position = UDim2.new(0, 14, 0.36, 0)
	leftDock.BackgroundTransparency = 1
	leftDock.ZIndex = 10
	leftDock.Parent = gui

	local leftDockScale = Instance.new("UIScale")
	leftDockScale.Scale = 1
	leftDockScale.Parent = leftDock

	local dockStack = Instance.new("UIListLayout")
	dockStack.SortOrder = Enum.SortOrder.LayoutOrder
	dockStack.Padding = UDim.new(0, 7)
	dockStack.Parent = leftDock

	makeHeroWideButton(
		leftDock,
		"ShopBtn",
		Theme.Assets.ShopCart,
		"Shop",
		Theme.Palette.LimeTop,
		Theme.Palette.LimeBottom,
		Theme.Palette.OutlineGreen,
		1,
		function()
			setModalOpen(not (isModalOpen and activeTab == "Legs"), "Legs")
		end
	)

	local idxBtn = makeHeroWideButton(
		leftDock,
		"IndexBtn",
		Theme.Assets.IndexBook,
		"Index",
		Theme.Palette.CyanTop,
		Theme.Palette.CyanBottom,
		Theme.Palette.OutlineCyan,
		2,
		function()
			setModalOpen(not (isModalOpen and activeTab == "Index"), "Index")
		end
	)
	indexBadge = makeTileBadge(idxBtn, "IndexBadge", "0", Theme.Palette.RedTop, 26)

	local subGridWrap = Instance.new("Frame")
	subGridWrap.Name = "SubActionGrid"
	subGridWrap.LayoutOrder = 3
	subGridWrap.Size = UDim2.fromOffset(176, 126)
	subGridWrap.BackgroundTransparency = 1
	subGridWrap.Parent = leftDock

	local subGrid = Instance.new("UIGridLayout")
	subGrid.CellSize = UDim2.fromOffset(84, 58)
	subGrid.CellPadding = UDim2.fromOffset(8, 8)
	subGrid.SortOrder = Enum.SortOrder.LayoutOrder
	subGrid.Parent = subGridWrap

	local pBtn = makeStudGridTile(
		subGridWrap,
		"PetsBtn",
		Theme.Assets.PetBunny,
		"Pets",
		Theme.Palette.PurpleTop,
		Theme.Palette.PurpleBottom,
		Theme.Palette.OutlinePurple,
		1,
		function()
			setModalOpen(not (isModalOpen and activeTab == "Pets"), "Pets")
		end
	)
	petsBadge = makeTileBadge(pBtn, "PetsBadge", "0/4", Theme.Palette.LimeBottom, 40)

	local wBtn = makeStudGridTile(
		subGridWrap,
		"WheelBtn",
		Theme.Assets.StarWheel,
		"Wheel",
		Theme.Palette.GoldTop,
		Theme.Palette.GoldBottom,
		Theme.Palette.OutlineGold,
		2,
		function()
			setModalOpen(false, nil)
			DailyHubController.ToggleWheel()
		end
	)
	wheelFreeBadge = makeTileBadge(wBtn, "FreeBadge", "FREE", Theme.Palette.LimeBottom, 44)

	makeStudGridTile(
		subGridWrap,
		"RobuxBtn",
		Theme.Assets.RobuxTag,
		"Robux",
		Theme.Palette.RedTop,
		Theme.Palette.RedBottom,
		Theme.Palette.OutlineRed,
		3,
		function()
			setModalOpen(not (isModalOpen and activeTab == "Robux"), "Robux")
		end
	)

	makeStudGridTile(
		subGridWrap,
		"HomeBtn",
		Theme.Assets.HomeHouse,
		"Home",
		Theme.Palette.OrangeTop,
		Theme.Palette.OrangeBottom,
		Theme.Palette.OutlineOrange,
		4,
		function()
			setModalOpen(not (isModalOpen and activeTab == "Home"), "Home")
		end
	)

	-- Reference Image 1 Studded Music Toggle (synced with [M] hotkey & PhonkAudioController!)
	local musicToggleWrap, setMusicToggleVisual = Theme.CreateStudToggle(
		leftDock,
		"MusicToggle",
		"Music",
		not PhonkAudioController.IsMusicMuted(),
		function(isOn: boolean)
			PhonkAudioController.SetMuteMode(if isOn then "On" else "MusicOff")
		end
	)
	musicToggleWrap.LayoutOrder = 4
	janitor:Add(localPlayer:GetAttributeChangedSignal("MusicMuted"):Connect(function()
		setMusicToggleVisual(localPlayer:GetAttribute("MusicMuted") ~= true)
	end))

	-- 2. Bottom-Left Floating Cartoon Stat Counters (EXACT Reference Image 2 Style!)
	local statsStack = Instance.new("Frame")
	statsStack.Name = "SimulatorStatsStack"
	statsStack.Size = UDim2.fromOffset(290, 148)
	statsStack.AnchorPoint = Vector2.new(0, 1)
	statsStack.Position = UDim2.new(0, 14, 1, -14)
	statsStack.BackgroundTransparency = 1
	statsStack.Parent = gui

	local statsScale = Instance.new("UIScale")
	statsScale.Scale = 1
	statsScale.Parent = statsStack

	local function updateResponsiveSidebarScale()
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local vh = cam.ViewportSize.Y
		local s = math.clamp(vh / 800, 0.74, 1.0)
		leftDockScale.Scale = s
		statsScale.Scale = s
	end
	updateResponsiveSidebarScale()
	local camRef = Workspace.CurrentCamera
	if camRef then
		janitor:Add(
			camRef:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveSidebarScale)
		)
	end

	local badgesRow = Instance.new("Frame")
	badgesRow.Name = "StatusBadgesRow"
	badgesRow.Size = UDim2.fromOffset(270, 28)
	badgesRow.Position = UDim2.fromOffset(0, 0)
	badgesRow.BackgroundTransparency = 1
	badgesRow.Parent = statsStack

	local brLayout = Instance.new("UIListLayout")
	brLayout.FillDirection = Enum.FillDirection.Horizontal
	brLayout.Padding = UDim.new(0, 8)
	brLayout.Parent = badgesRow

	local vBadge = Instance.new("TextLabel")
	vBadge.Name = "VipBadge"
	vBadge.Size = UDim2.fromOffset(82, 26)
	vBadge.Font = Enum.Font.FredokaOne
	vBadge.Text = "VIP 1.5x"
	vBadge.TextColor3 = Color3.fromRGB(255, 255, 255)
	vBadge.TextSize = 15
	vBadge.Visible = false
	vBadge.Parent = badgesRow
	Theme.AddCorner(vBadge, 8)
	Theme.AddGradient(vBadge, Theme.Palette.GoldTop, Theme.Palette.GoldBottom, 90)
	Theme.AddBorderStroke(vBadge, Theme.Palette.OutlineBlack, 2.6, 0)
	Theme.AddTextOutline(vBadge, 2.2, Theme.Palette.OutlineBlack)
	vipBadge = vBadge

	local hBadge = Instance.new("TextLabel")
	hBadge.Name = "HeatBadge"
	hBadge.Size = UDim2.fromOffset(152, 26)
	hBadge.Font = Enum.Font.FredokaOne
	hBadge.Text = "2x HEAT 05:00"
	hBadge.TextColor3 = Color3.fromRGB(255, 255, 255)
	hBadge.TextSize = 15
	hBadge.Visible = false
	hBadge.Parent = badgesRow
	Theme.AddCorner(hBadge, 8)
	Theme.AddGradient(hBadge, Theme.Palette.OrangeTop, Theme.Palette.OrangeBottom, 90)
	Theme.AddBorderStroke(hBadge, Theme.Palette.OutlineBlack, 2.6, 0)
	Theme.AddTextOutline(hBadge, 2.2, Theme.Palette.OutlineBlack)
	heatBadge = hBadge

	-- Power Row: Glossy Blue Sneaker + Yellow Studded '+' Button + HUGE Outlined Power Value
	local powerRow = Instance.new("Frame")
	powerRow.Name = "PowerRow"
	powerRow.Size = UDim2.fromOffset(290, 56)
	powerRow.Position = UDim2.fromOffset(0, 32)
	powerRow.BackgroundTransparency = 1
	powerRow.Parent = statsStack

	local sneakerIcon = Instance.new("ImageLabel")
	sneakerIcon.Name = "SneakerIcon"
	sneakerIcon.Size = UDim2.fromOffset(52, 52)
	sneakerIcon.Position = UDim2.fromOffset(0, 0)
	sneakerIcon.BackgroundTransparency = 1
	sneakerIcon.Image = Theme.Assets.Sneaker
	sneakerIcon.ScaleType = Enum.ScaleType.Fit
	sneakerIcon.ZIndex = 2
	sneakerIcon.Parent = powerRow

	local plusBtn = Instance.new("TextButton")
	plusBtn.Name = "UpgradePowerPlusBtn"
	plusBtn.Size = UDim2.fromOffset(30, 30)
	plusBtn.Position = UDim2.fromOffset(34, 24)
	plusBtn.Text = ""
	plusBtn.ZIndex = 4
	plusBtn.Parent = powerRow
	Theme.StyleStudButton(
		plusBtn,
		Theme.Palette.GoldTop,
		Theme.Palette.GoldBottom,
		Theme.Palette.OutlineGold,
		6,
		0.42
	)
	local plusLbl = Instance.new("TextLabel")
	plusLbl.Size = UDim2.fromScale(1, 1)
	plusLbl.BackgroundTransparency = 1
	plusLbl.Font = Enum.Font.FredokaOne
	plusLbl.Text = "+"
	plusLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	plusLbl.TextSize = 24
	plusLbl.ZIndex = 7
	plusLbl.Parent = plusBtn
	Theme.AddTextOutline(plusLbl, 2.8, Theme.Palette.OutlineBlack)
	janitor:Add(plusBtn.Activated:Connect(function()
		setModalOpen(true, "Legs")
	end))

	local bLbl = Instance.new("TextLabel")
	bLbl.Name = "BounceValue"
	bLbl.Size = UDim2.new(1, -76, 1, 0)
	bLbl.Position = UDim2.fromOffset(72, 2)
	bLbl.BackgroundTransparency = 1
	bLbl.Font = Enum.Font.FredokaOne
	bLbl.Text = "10"
	bLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	bLbl.TextXAlignment = Enum.TextXAlignment.Left
	bLbl.TextSize = 38
	bLbl.Parent = powerRow
	Theme.AddTextOutline(bLbl, 4.2, Theme.Palette.OutlineBlack)
	bounceLabel = bLbl

	-- Cash Row: Glossy Green Cash Bills Stack + HUGE Neon-Green Outlined $Cash Value
	local cashRow = Instance.new("Frame")
	cashRow.Name = "CashRow"
	cashRow.Size = UDim2.fromOffset(290, 56)
	cashRow.Position = UDim2.fromOffset(0, 92)
	cashRow.BackgroundTransparency = 1
	cashRow.Parent = statsStack

	local cashIcon = Instance.new("ImageLabel")
	cashIcon.Name = "CashStackIcon"
	cashIcon.Size = UDim2.fromOffset(54, 54)
	cashIcon.Position = UDim2.fromOffset(0, 1)
	cashIcon.BackgroundTransparency = 1
	cashIcon.Image = Theme.Assets.CashStack
	cashIcon.ScaleType = Enum.ScaleType.Fit
	cashIcon.ZIndex = 2
	cashIcon.Parent = cashRow

	local cLbl = Instance.new("TextLabel")
	cLbl.Name = "CashValue"
	cLbl.Size = UDim2.new(1, -118, 1, 0)
	cLbl.Position = UDim2.fromOffset(64, 2)
	cLbl.BackgroundTransparency = 1
	cLbl.Font = Enum.Font.FredokaOne
	cLbl.Text = "$100"
	cLbl.TextColor3 = Theme.Palette.CashNeonGreen
	cLbl.TextXAlignment = Enum.TextXAlignment.Left
	cLbl.TextSize = 40
	cLbl.Parent = cashRow
	Theme.AddTextOutline(cLbl, 4.4, Theme.Palette.OutlineBlack)
	cashLabel = cLbl

	local cmBadge = Instance.new("TextLabel")
	cmBadge.Name = "CashMultBadge"
	cmBadge.AnchorPoint = Vector2.new(1, 0.5)
	cmBadge.Position = UDim2.new(1, -4, 0.5, 0)
	cmBadge.Size = UDim2.fromOffset(50, 26)
	cmBadge.Font = Enum.Font.FredokaOne
	cmBadge.Text = "2.0x"
	cmBadge.TextColor3 = Color3.fromRGB(255, 255, 255)
	cmBadge.TextSize = 15
	cmBadge.Visible = false
	cmBadge.Parent = cashRow
	Theme.AddCorner(cmBadge, 8)
	Theme.AddGradient(cmBadge, Theme.Palette.GoldTop, Theme.Palette.GoldBottom, 90)
	Theme.AddBorderStroke(cmBadge, Theme.Palette.OutlineBlack, 2.6, 0)
	Theme.AddTextOutline(cmBadge, 2.2, Theme.Palette.OutlineBlack)
	cashMultBadge = cmBadge

	-- 3. Top Center Studded Celebration / Alert Banner
	local bFrame = Instance.new("Frame")
	bFrame.Name = "LobbyBanner"
	bFrame.Size = UDim2.fromOffset(490, 50)
	bFrame.AnchorPoint = Vector2.new(0.5, 0)
	bFrame.Position = UDim2.new(0.5, 0, 0, -72)
	bFrame.BackgroundColor3 = Theme.Palette.ModalBg
	bFrame.BackgroundTransparency = 0.06
	bFrame.BorderSizePixel = 0
	bFrame.Visible = false
	bFrame.ZIndex = 20
	bFrame.Parent = gui
	Theme.AddCorner(bFrame, 12)
	Theme.AddBorderStroke(bFrame, Theme.Palette.LimeTop, 3.6, 0)
	Theme.AddStudSurface(bFrame, 12, 0.72, 24, false)
	bannerFrame = bFrame

	local bText = Instance.new("TextLabel")
	bText.Size = UDim2.new(1, -24, 1, -8)
	bText.Position = UDim2.fromOffset(12, 4)
	bText.BackgroundTransparency = 1
	bText.Font = Enum.Font.FredokaOne
	bText.Text = ""
	bText.TextColor3 = Color3.fromRGB(255, 255, 255)
	bText.TextScaled = true
	bText.ZIndex = 23
	bText.Parent = bFrame
	Theme.AddTextOutline(bText, 2.8, Theme.Palette.OutlineBlack)
	bannerText = bText

	-- 4. Modal Backdrop Scrim
	local scrim = Instance.new("TextButton")
	scrim.Name = "ModalBackdrop"
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.BackgroundColor3 = Color3.fromRGB(6, 10, 18)
	scrim.BackgroundTransparency = 0.44
	scrim.BorderSizePixel = 0
	scrim.Text = ""
	scrim.AutoButtonColor = false
	scrim.Visible = false
	scrim.ZIndex = 5
	scrim.Parent = gui
	modalBackdrop = scrim
	janitor:Add(scrim.Activated:Connect(function()
		setModalOpen(false, nil)
	end))

	-- 5. Reference Image 3 Shop/Hub Modal + Floating Right-Side Cartoon Icon Tabs!
	local wrap = Instance.new("Frame")
	wrap.Name = "LobbyModalWrapper"
	wrap.Size = UDim2.fromOffset(756, 482)
	wrap.AnchorPoint = Vector2.new(0.5, 0.5)
	wrap.Position = UDim2.fromScale(0.5, 0.5)
	wrap.BackgroundTransparency = 1
	wrap.Visible = false
	wrap.ZIndex = 6
	wrap.Parent = gui
	modalContainer = wrap

	local mScale = Instance.new("UIScale")
	mScale.Scale = 1
	mScale.Parent = wrap
	modalScale = mScale

	local modal = Theme.CreateDarkModal(wrap, "LobbyModal", UDim2.fromOffset(664, 482))
	modal.AnchorPoint = Vector2.new(0, 0)
	modal.Position = UDim2.fromOffset(0, 0)
	modal.ZIndex = 6

	local headerBar, hTitle = Theme.CreateStudHeader(
		modal,
		"Shop",
		Theme.Palette.LimeTop,
		Theme.Palette.LimeBottom,
		function()
			setModalOpen(false, nil)
		end
	)
	modalHeaderTitle = hTitle

	-- Header Cash Pill with glossy cash icon
	local cashPill = Instance.new("Frame")
	cashPill.Name = "HeaderCashPillWrap"
	cashPill.AnchorPoint = Vector2.new(1, 0.5)
	cashPill.Position = UDim2.new(1, -64, 0.5, 0)
	cashPill.Size = UDim2.fromOffset(140, 36)
	cashPill.BackgroundColor3 = Color3.fromRGB(20, 32, 24)
	cashPill.BorderSizePixel = 0
	cashPill.ZIndex = headerBar.ZIndex + 3
	cashPill.Parent = headerBar
	Theme.AddCorner(cashPill, 10)
	Theme.AddBorderStroke(cashPill, Theme.Palette.OutlineBlack, 3.0, 0)

	local hCashIcon = Instance.new("ImageLabel")
	hCashIcon.Size = UDim2.fromOffset(26, 26)
	hCashIcon.Position = UDim2.fromOffset(6, 5)
	hCashIcon.BackgroundTransparency = 1
	hCashIcon.Image = Theme.Assets.CashStack
	hCashIcon.ScaleType = Enum.ScaleType.Fit
	hCashIcon.ZIndex = cashPill.ZIndex + 1
	hCashIcon.Parent = cashPill

	local mCash = Instance.new("TextLabel")
	mCash.Name = "HeaderCashPill"
	mCash.Size = UDim2.new(1, -38, 1, 0)
	mCash.Position = UDim2.fromOffset(34, 0)
	mCash.BackgroundTransparency = 1
	mCash.Font = Enum.Font.FredokaOne
	mCash.Text = "$100"
	mCash.TextColor3 = Theme.Palette.CashNeonGreen
	mCash.TextXAlignment = Enum.TextXAlignment.Left
	mCash.TextSize = 20
	mCash.ZIndex = cashPill.ZIndex + 1
	mCash.Parent = cashPill
	Theme.AddTextOutline(mCash, 2.4, Theme.Palette.OutlineBlack)
	modalCashPill = mCash

	-- Main content ScrollingFrame
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -24, 1, -76)
	scroll.Position = UDim2.fromOffset(12, 66)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = Theme.Palette.LimeTop
	scroll.ZIndex = 7
	scroll.Parent = modal
	scrollList = scroll

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 10)
	listLayout.Parent = scroll

	-- Floating Right-Side Cartoon Icon Tabs (10 crisp tabs fitting cleanly inside 480px!)
	local sideCol = Instance.new("Frame")
	sideCol.Name = "FloatingRightTabs"
	sideCol.Size = UDim2.fromOffset(86, 482)
	sideCol.Position = UDim2.fromOffset(672, 0)
	sideCol.BackgroundTransparency = 1
	sideCol.ZIndex = 8
	sideCol.Parent = wrap

	local sideLayout = Instance.new("UIListLayout")
	sideLayout.SortOrder = Enum.SortOrder.LayoutOrder
	sideLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	sideLayout.Padding = UDim.new(0, 3)
	sideLayout.Parent = sideCol

	local tabs: { { Id: TabId, Label: string, Icon: string } } = {
		{ Id = "Legs", Label = "Speed", Icon = Theme.Assets.Sneaker },
		{ Id = "Restock", Label = "Restock", Icon = Theme.Assets.ShopCart },
		{ Id = "Robux", Label = "Robux", Icon = Theme.Assets.RobuxTag },
		{ Id = "Pets", Label = "Pets", Icon = Theme.Assets.PetBunny },
		{ Id = "Level", Label = "Level", Icon = Theme.Assets.StarWheel },
		{ Id = "Index", Label = "Index", Icon = Theme.Assets.IndexBook },
		{ Id = "Quests", Label = "Quests", Icon = Theme.Assets.CashStack },
		{ Id = "Gear", Label = "Gear", Icon = Theme.Assets.GearBat },
		{ Id = "Dances", Label = "Dances", Icon = Theme.Assets.MusicDance },
		{ Id = "Home", Label = "Home", Icon = Theme.Assets.HomeHouse },
	}
	for i, t in tabs do
		local btn = Instance.new("TextButton")
		btn.Name = "SideTab_" .. t.Id
		btn.LayoutOrder = i
		btn.Size = UDim2.fromOffset(82, 45)
		btn.BackgroundTransparency = 1
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.ZIndex = 9
		btn.Parent = sideCol

		local tScale = Instance.new("UIScale")
		tScale.Scale = 1
		tScale.Parent = btn

		local glowFrame = Instance.new("Frame")
		glowFrame.Size = UDim2.fromOffset(34, 34)
		glowFrame.AnchorPoint = Vector2.new(0.5, 0)
		glowFrame.Position = UDim2.fromScale(0.5, 0)
		glowFrame.BackgroundColor3 = Color3.fromRGB(28, 34, 46)
		glowFrame.BackgroundTransparency = 0.35
		glowFrame.BorderSizePixel = 0
		glowFrame.ZIndex = 9
		glowFrame.Parent = btn
		Theme.AddCorner(glowFrame, 10)
		local glowStroke = Theme.AddBorderStroke(glowFrame, Color3.fromRGB(255, 230, 72), 2.8, 1)

		local ic = Instance.new("ImageLabel")
		ic.Size = UDim2.fromOffset(28, 28)
		ic.AnchorPoint = Vector2.new(0.5, 0.5)
		ic.Position = UDim2.fromScale(0.5, 0.5)
		ic.BackgroundTransparency = 1
		ic.Image = t.Icon
		ic.ScaleType = Enum.ScaleType.Fit
		ic.ZIndex = 10
		ic.Parent = glowFrame

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, 4, 0, 14)
		lbl.Position = UDim2.new(0, -2, 1, -13)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.FredokaOne
		lbl.Text = t.Label
		lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		lbl.TextSize = 12
		lbl.ZIndex = 11
		lbl.Parent = btn
		Theme.AddTextOutline(lbl, 2.4, Theme.Palette.OutlineBlack)

		sideTabs[t.Id] = {
			Button = btn,
			Scale = tScale,
			Label = lbl,
			Glow = glowStroke,
		}
		janitor:Add(btn.Activated:Connect(function()
			activeTab = t.Id
			if t.Id == "Quests" then
				Registry.GetOrCreateEvent("RequestDailyState"):FireServer()
				Registry.GetOrCreateEvent("RequestTitlesState"):FireServer()
			end
			rebuildTabContent()
		end))
	end
end

local function bindKioskTag(tagName: string, targetTab: TabId)
	local function attach(inst: Instance)
		if promptJanitors[inst] then
			return
		end
		local prompt = inst:FindFirstChildOfClass("ProximityPrompt")
		if not prompt then
			return
		end
		local pJan = Janitor.new()
		promptJanitors[inst] = pJan
		pJan:Add(prompt.Triggered:Connect(function()
			setModalOpen(true, targetTab)
		end))
	end

	for _, inst in CollectionService:GetTagged(tagName) do
		attach(inst)
	end
	janitor:Add(CollectionService:GetInstanceAddedSignal(tagName):Connect(attach))
	janitor:Add(CollectionService:GetInstanceRemovedSignal(tagName):Connect(function(inst: Instance)
		local pJan = promptJanitors[inst]
		if pJan then
			pJan:Destroy()
			promptJanitors[inst] = nil
		end
	end))
end

local LobbyShopAndPlotUI = {
	Order = 54,
}

function LobbyShopAndPlotUI.OpenTab(tab: TabId)
	setModalOpen(true, tab)
end

function LobbyShopAndPlotUI.Init()
	buildGui()
end

function LobbyShopAndPlotUI.Start()
	bindKioskTag(Remotes.Tags.ShopLegs, "Legs")
	bindKioskTag(Remotes.Tags.ShopGear, "Gear")
	bindKioskTag(Remotes.Tags.BoardEggIndex, "Index")

	local profileRemote = Remotes.WaitForEvent(Remotes.EventNames.ProfileSync, 10)
	if profileRemote then
		janitor:Add(profileRemote.OnClientEvent:Connect(function(profile: unknown)
			if typeof(profile) == "table" then
				currentProfile = profile :: PupupomppuProfile
				refreshStatusBar()
				if isModalOpen then
					rebuildTabContent()
				end
			end
		end))
	end

	local gpSyncRemote = Remotes.WaitForEvent(Remotes.EventNames.GamepassSync, 10)
	if gpSyncRemote then
		janitor:Add(gpSyncRemote.OnClientEvent:Connect(function(map: unknown)
			if typeof(map) == "table" then
				ownedGamepasses = map :: { [string]: boolean }
				refreshStatusBar()
				if isModalOpen then
					rebuildTabContent()
				end
			end
		end))
	end

	local gpNoticeRemote = Remotes.WaitForEvent(Remotes.EventNames.GamepassNotice, 10)
	if gpNoticeRemote then
		janitor:Add(gpNoticeRemote.OnClientEvent:Connect(function(raw: unknown)
			if typeof(raw) ~= "table" then
				return
			end
			local data = raw :: { [string]: any }
			local msg = if typeof(data.Message) == "string"
				then data.Message
				else "Gamepass updated!"
			local accent = if typeof(data.AccentColor) == "Color3"
				then data.AccentColor
				else Theme.Palette.LimeTop
			showBanner(msg, accent)
		end))
	end

	for _, eventName in
		{
			Remotes.EventNames.DevProductNotice,
			Remotes.EventNames.PetFuseResult,
			Remotes.EventNames.RebirthResult,
			Remotes.EventNames.ProgressionNotice,
			Remotes.EventNames.EnchantPetResult,
			Remotes.EventNames.IndexMilestoneResult,
		}
	do
		local rem = Remotes.WaitForEvent(eventName, 10)
		if rem then
			janitor:Add(rem.OnClientEvent:Connect(function(raw: unknown)
				if typeof(raw) ~= "table" then
					return
				end
				local data = raw :: { [string]: any }
				if typeof(data.Message) == "string" then
					local accent = if typeof(data.AccentColor) == "Color3"
						then data.AccentColor
						elseif typeof(data.TraitColor) == "Color3" then data.TraitColor
						elseif data.Success == false then Theme.Palette.RedTop
						else Theme.Palette.GoldTop
					showBanner(data.Message, accent)
				end
				if isModalOpen then
					rebuildTabContent()
				end
			end))
		end
	end

	-- [DEV 2] 5-Min Restock Shop sync
	local restockRem = Remotes.WaitForEvent(Remotes.EventNames.RestockShopSync, 10)
	if restockRem then
		janitor:Add(restockRem.OnClientEvent:Connect(function(raw: unknown)
			if typeof(raw) ~= "table" then
				return
			end
			local data = raw :: { [string]: any }
			restockSnapshot = data
			if typeof(data.ToastMessage) == "string" then
				local col = if typeof(data.ToastColor) == "Color3"
					then data.ToastColor
					else Theme.Palette.LimeTop
				showBanner(data.ToastMessage, col)
			end
			if isModalOpen and activeTab == "Restock" then
				rebuildTabContent()
			end
		end))
	end

	-- [DEV 2] Revived PromoCode, DailyQuest & Titles sync listeners
	local promoRes = Registry.WaitForEvent("PromoCodeResult", 10)
	if promoRes then
		janitor:Add(promoRes.OnClientEvent:Connect(function(raw: unknown)
			if typeof(raw) == "table" and typeof((raw :: any).Message) == "string" then
				local okVal = (raw :: any).Success == true
				showBanner(
					(raw :: any).Message,
					if okVal then Theme.Palette.LimeTop else Theme.Palette.RedTop
				)
			end
		end))
	end

	local dailySync = Registry.WaitForEvent("DailyStateSync", 10)
	if dailySync then
		janitor:Add(dailySync.OnClientEvent:Connect(function(raw: unknown)
			if typeof(raw) == "table" then
				dailyQuestSnapshot = raw :: { [string]: any }
				if typeof((raw :: any).ToastMessage) == "string" then
					showBanner((raw :: any).ToastMessage, Theme.Palette.GoldTop)
				end
				if isModalOpen and activeTab == "Quests" then
					rebuildTabContent()
				end
			end
		end))
	end

	local titlesSync = Registry.WaitForEvent("TitlesSync", 10)
	if titlesSync then
		janitor:Add(titlesSync.OnClientEvent:Connect(function(raw: unknown)
			if typeof(raw) == "table" then
				titlesSnapshot = raw :: { [string]: any }
				if isModalOpen and activeTab == "Quests" then
					rebuildTabContent()
				end
			end
		end))
	end

	local extRemote = Remotes.WaitForEvent(Remotes.EventNames.ExtractionCelebration, 10)
	if extRemote then
		janitor:Add(extRemote.OnClientEvent:Connect(function(raw: unknown)
			if typeof(raw) ~= "table" then
				return
			end
			local payload = raw :: { [string]: any }
			if payload.Success and typeof(payload.Rarity) == "string" then
				local def = EggConfig.GetByRarity(payload.Rarity)
				local eggName = if def then def.DisplayName else payload.Rarity
				local portalLabel = if typeof(payload.PortalLabel) == "string"
					then payload.PortalLabel
					else "EXTRACTION"
				local mult = if typeof(payload.QualityMultiplier) == "number"
					then payload.QualityMultiplier
					else 1.0
				local accent = if typeof(payload.AccentColor) == "Color3"
					then payload.AccentColor
					elseif def then def.BeaconColor
					else Theme.Palette.GoldTop
				showBanner(
					string.format("%s! %s (%.2fx PET BONUS!)", portalLabel, eggName, mult),
					accent
				)
			end
		end))
	end

	local noCampRemote = Remotes.WaitForEvent(Remotes.EventNames.NoCampRelocate, 10)
	if noCampRemote then
		janitor:Add(noCampRemote.OnClientEvent:Connect(function(raw: unknown)
			local msg = "No portal camping! Moved to Sector 3."
			if typeof(raw) == "table" and typeof((raw :: any).Reason) == "string" then
				msg = (raw :: any).Reason
			end
			showBanner(msg, Theme.Palette.OrangeTop)
		end))
	end

	task.spawn(function()
		local initFn = Remotes.GetFunction(Remotes.FunctionNames.RequestInitialState)
		local ok, res = pcall(function()
			return initFn:InvokeServer()
		end)
		if ok and typeof(res) == "table" then
			local data = res :: { [string]: any }
			if typeof(data.Profile) == "table" then
				currentProfile = data.Profile :: PupupomppuProfile
			end
			if typeof(data.OwnedGamepasses) == "table" then
				ownedGamepasses = data.OwnedGamepasses :: { [string]: boolean }
			end
			refreshStatusBar()
			if isModalOpen then
				rebuildTabContent()
			end
		end
	end)

	janitor:Add(task.spawn(function()
		while true do
			task.wait(1)
			refreshStatusBar()
			if isModalOpen and activeTab == "Home" then
				rebuildTabContent()
			end
		end
	end))
end

function LobbyShopAndPlotUI.Cleanup()
	janitor:Cleanup()
	for inst, pJan in promptJanitors do
		pJan:Destroy()
		promptJanitors[inst] = nil
	end
	table.clear(sideTabs)
	modalBackdrop = nil
	modalContainer = nil
	modalScale = nil
	modalHeaderTitle = nil
	scrollList = nil
end

return table.freeze(LobbyShopAndPlotUI)
