--!strict
-- Lane A (LOBBY Client): Modern 2026 Glassmorphic Pupupomppu HUD + Safe Home Hub Modal (M10-07).
-- Features:
--   - Compact 2x3 modern left-dock grid (Shop, Pets, Wheel w/ FREE badge, Robux Store, Index, Home)
--   - Sleek bottom-left glassmorphic stat stack (VIP badge, 2x Heat, Jump Power / Bounce, $Cash + mult)
--   - Unified glassmorphic modal with 6 tabs: LEGS, GEAR, PETS, ROBUX (2-col Gamepass cards), INDEX, HOME
--   - Mobile + PC safe (CoreUISafeInsets), smooth UIScale pop-ins, Janitor-cleaned, zero leaks.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DanceConfig = require(ConfigFolder:WaitForChild("DanceConfig") :: ModuleScript)
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local GamepassConfig = require(ConfigFolder:WaitForChild("GamepassConfig") :: ModuleScript)
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local LegUpgradeConfig = require(ConfigFolder:WaitForChild("LegUpgradeConfig") :: ModuleScript)
local ToolConfig = require(ConfigFolder:WaitForChild("ToolConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local ControllersFolder = ClientRoot:WaitForChild("Controllers")
local DailyHubController =
	require(ControllersFolder:WaitForChild("DailyHubController") :: ModuleScript)

type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile
type HatchedPetRecord = PupupomppuTypes.HatchedPetRecord

type TabId = "Legs" | "Gear" | "Dances" | "Pets" | "Robux" | "Index" | "Home"

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local promptJanitors: { [Instance]: Janitor.Janitor } = {}

local currentProfile: PupupomppuProfile? = nil
local ownedGamepasses: { [string]: boolean } = {}
local activeTab: TabId = "Legs"
local isModalOpen = false

local modalBackdrop: TextButton? = nil
local modalFrame: Frame? = nil
local modalScale: UIScale? = nil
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
local tabButtons: { [TabId]: TextButton } = {}

local function formatCash(n: number): string
	if n >= 1_000_000 then
		return string.format("$%.2fM", n / 1_000_000)
	elseif n >= 1_000 then
		return string.format("$%.1fK", n / 1_000)
	end
	return "$" .. tostring(math.floor(n))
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
	return base + bonus
end

local function getCashMultiplier(): number
	local mult = 1.0
	if ownsPass("VIP") then
		mult *= 1.5
	end
	if ownsPass("DoubleCash") then
		mult *= 2.0
	end
	return mult
end

local function addCorner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function addStroke(
	parent: GuiObject,
	color: Color3,
	thickness: number,
	transparency: number?
): UIStroke
	local st = Instance.new("UIStroke")
	st.Color = color
	st.Thickness = thickness
	st.Transparency = transparency or 0
	st.Parent = parent
	return st
end

local function addGradient(parent: GuiObject, topColor: Color3, bottomColor: Color3, rot: number?)
	parent.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(topColor, bottomColor)
	grad.Rotation = rot or 90
	grad.Parent = parent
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
	bannerText.TextColor3 = Color3.fromRGB(248, 252, 255)
	local stroke = bannerFrame:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = accent
	end
	bannerFrame.Visible = true
	bannerFrame.Position = UDim2.new(0.5, 0, 0, -90)

	TweenService:Create(
		bannerFrame,
		TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0, 18) }
	):Play()

	task.delay(3.4, function()
		if bannerFrame and bannerFrame.Visible and bannerText and bannerText.Text == text then
			local outTween = TweenService:Create(
				bannerFrame,
				TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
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
	card.Size = UDim2.new(1, -6, 0, height)
	card.BackgroundColor3 = Color3.fromRGB(22, 30, 48)
	card.BackgroundTransparency = 0.08
	card.BorderSizePixel = 0
	card.Parent = parent
	addCorner(card, 14)
	addStroke(card, accent, 1.8, 0.25)
	addGradient(card, Color3.fromRGB(30, 40, 64), Color3.fromRGB(17, 23, 38), 90)

	-- Sleek left accent bar
	local accentBar = Instance.new("Frame")
	accentBar.Size = UDim2.new(0, 4, 1, -18)
	accentBar.Position = UDim2.fromOffset(7, 9)
	accentBar.BackgroundColor3 = accent
	accentBar.BorderSizePixel = 0
	accentBar.Parent = card
	addCorner(accentBar, 2)

	return card
end

local function makeActionButton(
	parent: Instance,
	text: string,
	bgColor: Color3,
	onClick: () -> ()
): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromOffset(136, 40)
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, -12, 0.5, 0)
	btn.BackgroundColor3 = bgColor
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.FredokaOne
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.TextStrokeColor3 = Color3.fromRGB(14, 18, 28)
	btn.TextStrokeTransparency = 0.35
	btn.TextScaled = true
	btn.Parent = parent
	addCorner(btn, 11)
	addStroke(btn, Color3.fromRGB(255, 255, 255), 1.4, 0.65)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(215, 224, 240))
	grad.Rotation = 90
	grad.Parent = btn

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 5)
	pad.PaddingBottom = UDim.new(0, 5)
	pad.Parent = btn

	btn.MouseButton1Click:Connect(onClick)
	return btn
end

local function addCardText(parent: Instance, title: string, desc: string, titleColor: Color3)
	local tLbl = Instance.new("TextLabel")
	tLbl.Size = UDim2.new(1, -172, 0, 24)
	tLbl.Position = UDim2.fromOffset(20, 10)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.FredokaOne
	tLbl.Text = title
	tLbl.TextColor3 = titleColor
	tLbl.TextXAlignment = Enum.TextXAlignment.Left
	tLbl.TextScaled = true
	tLbl.Parent = parent

	local dLbl = Instance.new("TextLabel")
	dLbl.Size = UDim2.new(1, -172, 0, 34)
	dLbl.Position = UDim2.fromOffset(20, 36)
	dLbl.BackgroundTransparency = 1
	dLbl.Font = Enum.Font.GothamMedium
	dLbl.Text = desc
	dLbl.TextColor3 = Color3.fromRGB(196, 212, 236)
	dLbl.TextXAlignment = Enum.TextXAlignment.Left
	dLbl.TextWrapped = true
	dLbl.TextSize = 12
	dLbl.Parent = parent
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
		local legDef = LegUpgradeConfig.GetById(profile.EquippedLegs)
		local imp = if legDef then legDef.BounceImpulse else 195
		local jp = profile.JumpPower or 10
		bounceLabel.Text = string.format("%d PWR · %d", jp, imp)
	end
	if heatBadge then
		local rem = math.max(0, profile.HeatExpiresAt - os.time())
		if rem > 0 then
			local m = math.floor(rem / 60)
			local s = rem % 60
			heatBadge.Visible = true
			heatBadge.Text = string.format("2x HEAT %02d:%02d", m, s)
		else
			heatBadge.Visible = false
		end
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
	-- Active Gamepass Boosts Summary Strip
	local cm = getCashMultiplier()
	local pm = (if ownsPass("VIP") then 1.5 else 1.0)
		* (if ownsPass("DoublePower") then 2.0 else 1.0)
	local luckPct = if ownsPass("SuperLucky") then 50 else 0
	local extraSlots = if ownsPass("ExtraPetSlots") then 4 else 0

	local summary = Instance.new("Frame")
	summary.Size = UDim2.new(1, -6, 0, 56)
	summary.BackgroundColor3 = Color3.fromRGB(20, 36, 46)
	summary.BorderSizePixel = 0
	summary.Parent = container
	addCorner(summary, 14)
	addStroke(summary, Color3.fromRGB(56, 232, 132), 1.8, 0.2)
	addGradient(summary, Color3.fromRGB(24, 52, 62), Color3.fromRGB(16, 28, 42), 0)

	local sumTitle = Instance.new("TextLabel")
	sumTitle.Size = UDim2.new(1, -24, 0, 22)
	sumTitle.Position = UDim2.fromOffset(14, 6)
	sumTitle.BackgroundTransparency = 1
	sumTitle.Font = Enum.Font.FredokaOne
	sumTitle.Text = "ROBUX GAMEPASSES — PERMANENT ACCOUNT BOOSTS"
	sumTitle.TextColor3 = Color3.fromRGB(92, 250, 152)
	sumTitle.TextXAlignment = Enum.TextXAlignment.Left
	sumTitle.TextSize = 15
	sumTitle.Parent = summary

	local sumStats = Instance.new("TextLabel")
	sumStats.Size = UDim2.new(1, -24, 0, 20)
	sumStats.Position = UDim2.fromOffset(14, 30)
	sumStats.BackgroundTransparency = 1
	sumStats.Font = Enum.Font.GothamBold
	sumStats.Text = string.format(
		"Active Multipliers: %.1fx Cash · %.1fx Jump Power · +%d%% Luck · +%d Pet Slots",
		cm,
		pm,
		luckPct,
		extraSlots
	)
	sumStats.TextColor3 = Color3.fromRGB(214, 236, 248)
	sumStats.TextXAlignment = Enum.TextXAlignment.Left
	sumStats.TextSize = 12
	sumStats.Parent = summary

	-- 2-Column Modern Gamepass Card Grid
	local gridWrap = Instance.new("Frame")
	gridWrap.Name = "GamepassGrid"
	gridWrap.Size = UDim2.new(1, -6, 0, 0)
	gridWrap.AutomaticSize = Enum.AutomaticSize.Y
	gridWrap.BackgroundTransparency = 1
	gridWrap.Parent = container

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, -6, 0, 148)
	grid.CellPadding = UDim2.fromOffset(10, 10)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = gridWrap

	for i, def in GamepassConfig.List do
		local owned = ownsPass(def.Id)
		local card = Instance.new("Frame")
		card.Name = "GP_" .. def.Id
		card.LayoutOrder = i
		card.BackgroundColor3 = Color3.fromRGB(22, 30, 48)
		card.BorderSizePixel = 0
		card.Parent = gridWrap
		addCorner(card, 16)
		addStroke(
			card,
			if owned then Color3.fromRGB(68, 238, 128) else def.AccentColor,
			2.0,
			if owned then 0.1 else 0.25
		)
		addGradient(card, Color3.fromRGB(32, 43, 70), Color3.fromRGB(16, 22, 36), 90)

		-- Emblem chip top-left
		local emblem = Instance.new("TextLabel")
		emblem.Size = UDim2.fromOffset(58, 30)
		emblem.Position = UDim2.fromOffset(12, 10)
		emblem.BackgroundColor3 = def.AccentColor
		emblem.BorderSizePixel = 0
		emblem.Font = Enum.Font.FredokaOne
		emblem.Text = def.BadgeText
		emblem.TextColor3 = Color3.fromRGB(16, 20, 30)
		emblem.TextSize = 14
		emblem.Parent = card
		addCorner(emblem, 9)

		-- Short tag pill top-right
		local tag = Instance.new("TextLabel")
		tag.AnchorPoint = Vector2.new(1, 0)
		tag.Size = UDim2.fromOffset(96, 22)
		tag.Position = UDim2.new(1, -12, 0, 14)
		tag.BackgroundColor3 = Color3.fromRGB(34, 46, 74)
		tag.BorderSizePixel = 0
		tag.Font = Enum.Font.GothamBlack
		tag.Text = def.ShortTag
		tag.TextColor3 = def.AccentColor
		tag.TextSize = 10
		tag.Parent = card
		addCorner(tag, 11)
		addStroke(tag, def.AccentColor, 1.2, 0.45)

		-- Pass Name
		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -24, 0, 24)
		nameLbl.Position = UDim2.fromOffset(12, 46)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.Text = def.DisplayName
		nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextSize = 18
		nameLbl.Parent = card

		-- Description
		local descLbl = Instance.new("TextLabel")
		descLbl.Size = UDim2.new(1, -24, 0, 32)
		descLbl.Position = UDim2.fromOffset(12, 70)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = Enum.Font.GothamMedium
		descLbl.Text = def.Description
		descLbl.TextColor3 = Color3.fromRGB(186, 206, 234)
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextYAlignment = Enum.TextYAlignment.Top
		descLbl.TextWrapped = true
		descLbl.TextSize = 11
		descLbl.Parent = card

		-- Buy / Owned CTA button
		local buyBtn = Instance.new("TextButton")
		buyBtn.Name = "BuyButton"
		buyBtn.Size = UDim2.new(1, -24, 0, 34)
		buyBtn.Position = UDim2.new(0, 12, 1, -42)
		buyBtn.BackgroundColor3 = if owned
			then Color3.fromRGB(52, 198, 108)
			else Color3.fromRGB(32, 196, 94)
		buyBtn.BorderSizePixel = 0
		buyBtn.Font = Enum.Font.FredokaOne
		buyBtn.Text = if owned then "OWNED ✓" else string.format("R$ %d  BUY", def.RobuxPrice)
		buyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		buyBtn.TextStrokeColor3 = Color3.fromRGB(12, 24, 16)
		buyBtn.TextStrokeTransparency = 0.35
		buyBtn.TextSize = 16
		buyBtn.Parent = card
		addCorner(buyBtn, 10)
		addStroke(
			buyBtn,
			if owned then Color3.fromRGB(170, 255, 200) else Color3.fromRGB(130, 255, 175),
			1.4,
			0.45
		)
		local bGrad = Instance.new("UIGradient")
		bGrad.Color =
			ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(214, 232, 222))
		bGrad.Rotation = 90
		bGrad.Parent = buyBtn

		buyBtn.MouseButton1Click:Connect(function()
			Remotes.GetEvent(Remotes.EventNames.RequestPromptGamepass):FireServer(def.Id)
		end)
	end
end

local function rebuildTabContent()
	if not scrollList then
		return
	end
	clearListChildren(scrollList)

	for tabId, btn in tabButtons do
		local isActive = tabId == activeTab
		if tabId == "Robux" then
			btn.BackgroundColor3 = if isActive
				then Color3.fromRGB(48, 222, 118)
				else Color3.fromRGB(26, 68, 52)
			btn.TextColor3 = if isActive
				then Color3.fromRGB(12, 24, 18)
				else Color3.fromRGB(150, 255, 192)
		elseif tabId == "Dances" then
			btn.BackgroundColor3 = if isActive
				then Color3.fromRGB(255, 92, 224)
				else Color3.fromRGB(58, 30, 68)
			btn.TextColor3 = if isActive
				then Color3.fromRGB(18, 12, 24)
				else Color3.fromRGB(255, 178, 244)
		else
			btn.BackgroundColor3 = if isActive
				then Color3.fromRGB(92, 214, 255)
				else Color3.fromRGB(30, 39, 60)
			btn.TextColor3 = if isActive
				then Color3.fromRGB(14, 20, 32)
				else Color3.fromRGB(218, 230, 250)
		end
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
		for _, leg in LegUpgradeConfig.List do
			local owned = profile.OwnedLegs[leg.Id] == true
			local equipped = profile.EquippedLegs == leg.Id
			local card = makeRowCard(
				scrollList,
				78,
				if equipped then Color3.fromRGB(74, 244, 132) else Color3.fromRGB(92, 214, 255)
			)
			local statsLine = string.format(
				"Bounce: %d · Air Control: %.2fx · Luck: %.2fx · 0%% Run-Speed P2W",
				leg.BounceImpulse,
				leg.AirControl,
				leg.LuckMultiplier
			)
			addCardText(card, leg.DisplayName, statsLine, Color3.fromRGB(155, 242, 220))

			if equipped then
				makeActionButton(card, "EQUIPPED", Color3.fromRGB(52, 212, 108), function() end)
			elseif owned then
				makeActionButton(card, "EQUIP", Color3.fromRGB(54, 174, 255), function()
					Remotes.GetEvent(Remotes.EventNames.RequestEquipLegUpgrade):FireServer(leg.Id)
				end)
			else
				local canAfford = profile.Cash >= leg.Cost
				makeActionButton(
					card,
					"BUY " .. formatCash(leg.Cost),
					if canAfford then Color3.fromRGB(246, 188, 42) else Color3.fromRGB(82, 92, 114),
					function()
						Remotes.GetEvent(Remotes.EventNames.RequestBuyLegUpgrade):FireServer(leg.Id)
					end
				)
			end
		end
	elseif activeTab == "Gear" then
		for _, toolId in { "CarrotBat", "StickyCabbage" } do
			local tool = ToolConfig.GetTool(toolId)
			if not tool then
				continue
			end
			local owned = profile.OwnedTools[tool.Id] == true
			local card = makeRowCard(scrollList, 78, Color3.fromRGB(255, 165, 92))
			addCardText(card, tool.DisplayName, tool.Description, Color3.fromRGB(255, 200, 126))
			if owned then
				makeActionButton(card, "OWNED", Color3.fromRGB(52, 212, 108), function() end)
			else
				local canAfford = profile.Cash >= tool.Cost
				makeActionButton(
					card,
					"BUY " .. formatCash(tool.Cost),
					if canAfford then Color3.fromRGB(246, 188, 42) else Color3.fromRGB(82, 92, 114),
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
			local card = makeRowCard(scrollList, 74, trail.Color)
			addCardText(card, trail.DisplayName, "Cosmetic Tachyon Flow Trail", trail.Color)
			if equipped then
				makeActionButton(card, "EQUIPPED", Color3.fromRGB(52, 212, 108), function() end)
			elseif owned then
				makeActionButton(card, "EQUIP", Color3.fromRGB(54, 174, 255), function()
					Remotes.GetEvent(Remotes.EventNames.RequestEquipTrail):FireServer(trail.Id)
				end)
			else
				local canAfford = profile.Cash >= trail.Cost
				makeActionButton(
					card,
					"BUY " .. formatCash(trail.Cost),
					if canAfford then Color3.fromRGB(246, 188, 42) else Color3.fromRGB(82, 92, 114),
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

		local headerCard = makeRowCard(scrollList, 66, Color3.fromRGB(255, 86, 224))
		addCardText(
			headerCard,
			"DANCE PAD COSMETICS — EQUIPPED: "
				.. (if eqDef then string.upper(eqDef.DisplayName) else "BUNNY HIGH-KNEES"),
			"Step on your Plot Dance Pad to perform your equipped choreography! (100% Cosmetic · Switch live!)",
			Color3.fromRGB(255, 152, 240)
		)

		for _, dance in DanceConfig.List do
			local owned = ownedDances[dance.Id] == true or dance.Cost == 0
			local equipped = equippedDance == dance.Id
			local card = makeRowCard(
				scrollList,
				82,
				if equipped then Color3.fromRGB(74, 244, 132) else dance.AccentColor
			)
			local titleText =
				string.format("%s  [%s · %d BPM]", dance.DisplayName, dance.Tag, dance.Bpm)
			addCardText(card, titleText, dance.Description, dance.AccentColor)

			if equipped then
				makeActionButton(card, "EQUIPPED", Color3.fromRGB(52, 212, 108), function() end)
			elseif owned then
				makeActionButton(card, "EQUIP", Color3.fromRGB(232, 78, 214), function()
					Remotes.GetEvent(Remotes.EventNames.RequestEquipDance):FireServer(dance.Id)
				end)
			else
				local canAfford = profile.Cash >= dance.Cost
				makeActionButton(
					card,
					"BUY " .. formatCash(dance.Cost),
					if canAfford then Color3.fromRGB(246, 188, 42) else Color3.fromRGB(82, 92, 114),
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

		local totalRate = 0
		for _, pet in profile.Pets do
			if eqLookup[pet.Uid] then
				totalRate += pet.CashPerSec
			end
		end
		local boostedRate = math.floor(totalRate * getCashMultiplier())

		-- 1. Equipped Summary + One-Click EQUIP BEST Card
		local summaryCard = makeRowCard(scrollList, 78, Color3.fromRGB(185, 115, 255))
		addCardText(
			summaryCard,
			string.format("EQUIPPED PETS: %d / %d  (+$%d/s)", #eqList, maxEq, boostedRate),
			string.format(
				"Bag: %d / %d Pets · Equipped pets roam your Safe Pet Meadow & earn Cash!",
				#profile.Pets,
				GameConfig.MaxPetInventory
			),
			Color3.fromRGB(220, 172, 255)
		)
		makeActionButton(
			summaryCard,
			"EQUIP BEST",
			if #profile.Pets > 0 then Color3.fromRGB(62, 224, 118) else Color3.fromRGB(82, 92, 114),
			function()
				Remotes.GetEvent(Remotes.EventNames.RequestEquipBestPets):FireServer()
			end
		)

		-- 2. Upgrade Pet Equip Slots Card (4 -> 12 base + 4 via Gamepass!)
		local baseMax = profile.MaxEquippedPets or GameConfig.StartingPetEquipSlots
		local nextSlot = baseMax + 1
		local slotCost = GameConfig.PetSlotUpgradeCosts[nextSlot]
		local slotCard = makeRowCard(scrollList, 74, Color3.fromRGB(255, 212, 72))
		if nextSlot <= GameConfig.MaxPetEquipSlots and typeof(slotCost) == "number" then
			local canAfford = profile.Cash >= slotCost
			addCardText(
				slotCard,
				string.format("UNLOCK PET SLOT #%d (%d -> %d)", nextSlot, maxEq, maxEq + 1),
				"Equip another roaming pet in your meadow (or grab +4 Pet Slots in Robux Shop!).",
				Color3.fromRGB(255, 224, 105)
			)
			makeActionButton(
				slotCard,
				"+1 SLOT " .. formatCash(slotCost),
				if canAfford then Color3.fromRGB(246, 188, 42) else Color3.fromRGB(82, 92, 114),
				function()
					Remotes.GetEvent(Remotes.EventNames.RequestUpgradePetSlots):FireServer()
				end
			)
		else
			addCardText(
				slotCard,
				string.format("MAX BASE SLOTS UNLOCKED (%d TOTAL)!", maxEq),
				"Your Safe Pet Meadow is at maximum base capacity!",
				Color3.fromRGB(255, 118, 245)
			)
			makeActionButton(slotCard, "MAXED", Color3.fromRGB(175, 95, 255), function() end)
		end

		-- 3. Owned Hatched Pets List
		if #profile.Pets == 0 then
			local emptyCard = makeRowCard(scrollList, 76, Color3.fromRGB(120, 155, 210))
			addCardText(
				emptyCard,
				"NO HATCHED PETS YET!",
				"Jump Into Space -> Extract an Egg -> Hatch it in your Plot Incubator!",
				Color3.fromRGB(175, 215, 255)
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

			for _, pet in sortedPets do
				local isEquipped = eqLookup[pet.Uid] == true
				local eggDef = EggConfig.GetByRarity(pet.Rarity)
				local accent = if eggDef then eggDef.BeaconColor else Color3.fromRGB(145, 225, 255)
				local card = makeRowCard(scrollList, 74, accent)
				local desc = string.format(
					"%s · +$%d/s · %s",
					pet.Rarity,
					pet.CashPerSec,
					if isEquipped
						then "Roaming in your Safe Pet Meadow!"
						else "In Inventory — Tap EQUIP to deploy!"
				)
				addCardText(card, pet.Name, desc, accent)

				if isEquipped then
					makeActionButton(card, "EQUIPPED", Color3.fromRGB(52, 212, 108), function()
						Remotes.GetEvent(Remotes.EventNames.RequestToggleEquipPet)
							:FireServer(pet.Uid)
					end)
				else
					local hasRoom = #eqList < maxEq
					makeActionButton(
						card,
						if hasRoom then "EQUIP" else "SLOTS FULL",
						if hasRoom
							then Color3.fromRGB(54, 174, 255)
							else Color3.fromRGB(82, 92, 114),
						function()
							Remotes.GetEvent(Remotes.EventNames.RequestToggleEquipPet)
								:FireServer(pet.Uid)
						end
					)
				end
			end
		end
	elseif activeTab == "Index" then
		for _, rarity in EggConfig.Order do
			local def = EggConfig.GetByRarity(rarity)
			if not def then
				continue
			end
			local discovered = profile.DiscoveredRarities[rarity] == true
			local bagCount = profile.EggInventory[rarity] or 0
			local card = makeRowCard(scrollList, 78, def.BeaconColor)
			local info = string.format(
				"Sky Y=%d · %d Shield(s) · +$%d/s · Hatch %ds · Bag: %d",
				def.MinY,
				def.ShieldCount,
				def.BaseCashPerSec,
				def.HatchSeconds,
				bagCount
			)
			addCardText(
				card,
				string.format("%s (%s)", def.DisplayName, rarity),
				info,
				def.BeaconColor
			)
			makeActionButton(
				card,
				if discovered then "FOUND" else "LOCKED",
				if discovered then Color3.fromRGB(52, 212, 108) else Color3.fromRGB(78, 86, 108),
				function() end
			)
		end
	elseif activeTab == "Home" then
		local cashCard = makeRowCard(scrollList, 78, Color3.fromRGB(255, 215, 90))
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
			Color3.fromRGB(255, 224, 106)
		)
		makeActionButton(
			cashCard,
			if autoCollect then "AUTO ON" else "COLLECT",
			Color3.fromRGB(52, 212, 108),
			function()
				Remotes.GetEvent(Remotes.EventNames.RequestCollectCash):FireServer()
			end
		)

		local now = os.time()
		for slot = 1, GameConfig.MaxIncubatorsPerPlot do
			local inc = profile.Incubators[slot]
			local card = makeRowCard(scrollList, 76, Color3.fromRGB(115, 235, 205))
			if inc and inc.Rarity then
				local rem = math.max(0, inc.FinishesAt - now)
				addCardText(
					card,
					string.format("INCUBATOR #%d — %s EGG", slot, string.upper(inc.Rarity)),
					if rem <= 0
						then "Ready to hatch into your Safe Pet Meadow!"
						else string.format("Hatching... %ds remaining", rem),
					Color3.fromRGB(145, 245, 215)
				)
				makeActionButton(
					card,
					if rem <= 0 then "HATCH!" else string.format("%ds", rem),
					if rem <= 0 then Color3.fromRGB(52, 212, 108) else Color3.fromRGB(82, 92, 114),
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
					Color3.fromRGB(200, 215, 235)
				)
				makeActionButton(card, "PLACE EGG", Color3.fromRGB(54, 174, 255), function()
					Remotes.GetEvent(Remotes.EventNames.RequestPlaceEggInIncubator):FireServer({
						SlotIndex = slot,
					})
				end)
			end
		end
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
	if modalFrame then
		modalFrame.Visible = open
	end
	if open then
		rebuildTabContent()
		if modalScale then
			modalScale.Scale = 0.92
			TweenService:Create(
				modalScale,
				TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1 }
			):Play()
		end
	end
end

-- Modern 2026 compact glassmorphic-gradient grid tile button
local function makeModernDockTile(
	parent: Instance,
	name: string,
	iconGlyph: string,
	label: string,
	topColor: Color3,
	bottomColor: Color3,
	accentStroke: Color3,
	layoutOrder: number,
	onClick: () -> ()
): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.LayoutOrder = layoutOrder
	btn.BackgroundColor3 = topColor
	btn.BorderSizePixel = 0
	btn.Text = ""
	btn.AutoButtonColor = true
	btn.Parent = parent
	addCorner(btn, 14)
	addStroke(btn, accentStroke, 2.0, 0.15)
	addGradient(btn, topColor, bottomColor, 90)

	-- Soft glossy top sheen
	local sheen = Instance.new("Frame")
	sheen.Size = UDim2.new(1, -10, 0, 18)
	sheen.Position = UDim2.fromOffset(5, 4)
	sheen.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	sheen.BackgroundTransparency = 0.82
	sheen.BorderSizePixel = 0
	sheen.Parent = btn
	addCorner(sheen, 9)

	-- Crisp icon chip
	local icon = Instance.new("TextLabel")
	icon.Size = UDim2.new(1, -12, 0, 26)
	icon.Position = UDim2.fromOffset(6, 7)
	icon.BackgroundTransparency = 1
	icon.Font = Enum.Font.FredokaOne
	icon.Text = iconGlyph
	icon.TextColor3 = Color3.fromRGB(255, 255, 255)
	icon.TextStrokeColor3 = Color3.fromRGB(12, 18, 28)
	icon.TextStrokeTransparency = 0.35
	icon.TextSize = 20
	icon.Parent = btn

	-- Clean bottom title
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -8, 0, 18)
	lbl.Position = UDim2.new(0, 4, 1, -22)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.Text = label
	lbl.TextColor3 = Color3.fromRGB(248, 252, 255)
	lbl.TextStrokeColor3 = Color3.fromRGB(12, 18, 28)
	lbl.TextStrokeTransparency = 0.4
	lbl.TextSize = 11
	lbl.Parent = btn

	janitor:Add(btn.MouseButton1Click:Connect(onClick))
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
	badge.Size = UDim2.fromOffset(width, 20)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.new(1, -6, 0, 4)
	badge.BackgroundColor3 = bgColor
	badge.BorderSizePixel = 0
	badge.Font = Enum.Font.GothamBlack
	badge.Text = text
	badge.TextColor3 = Color3.fromRGB(255, 255, 255)
	badge.TextSize = 10
	badge.Visible = false
	badge.ZIndex = 4
	badge.Parent = parent
	addCorner(badge, 10)
	addStroke(badge, Color3.fromRGB(14, 18, 28), 1.8)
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

	-- 1. Modern 2x3 Compact Left-Dock Grid (Shop, Pets, Wheel, Robux, Index, Home)
	local leftDock = Instance.new("Frame")
	leftDock.Name = "SimulatorLeftDock"
	leftDock.Size = UDim2.fromOffset(162, 206)
	leftDock.AnchorPoint = Vector2.new(0, 0.5)
	leftDock.Position = UDim2.new(0, 14, 0.48, 0)
	leftDock.BackgroundTransparency = 1
	leftDock.Parent = gui

	local dockGrid = Instance.new("UIGridLayout")
	dockGrid.CellSize = UDim2.fromOffset(76, 62)
	dockGrid.CellPadding = UDim2.fromOffset(8, 8)
	dockGrid.SortOrder = Enum.SortOrder.LayoutOrder
	dockGrid.Parent = leftDock

	makeModernDockTile(
		leftDock,
		"ShopBtn",
		"$",
		"SHOP",
		Color3.fromRGB(48, 214, 126),
		Color3.fromRGB(20, 148, 84),
		Color3.fromRGB(150, 255, 195),
		1,
		function()
			setModalOpen(not (isModalOpen and activeTab == "Legs"), "Legs")
		end
	)

	local pBtn = makeModernDockTile(
		leftDock,
		"PetsBtn",
		"PET",
		"PETS",
		Color3.fromRGB(172, 92, 255),
		Color3.fromRGB(112, 48, 206),
		Color3.fromRGB(224, 178, 255),
		2,
		function()
			setModalOpen(not (isModalOpen and activeTab == "Pets"), "Pets")
		end
	)
	petsBadge = makeTileBadge(pBtn, "PetsBadge", "0/4", Color3.fromRGB(44, 212, 114), 38)

	local wBtn = makeModernDockTile(
		leftDock,
		"WheelBtn",
		"SPIN",
		"WHEEL",
		Color3.fromRGB(255, 184, 48),
		Color3.fromRGB(218, 108, 24),
		Color3.fromRGB(255, 236, 150),
		3,
		function()
			setModalOpen(false, nil)
			DailyHubController.ToggleWheel()
		end
	)
	wheelFreeBadge = makeTileBadge(wBtn, "FreeBadge", "FREE", Color3.fromRGB(36, 216, 108), 40)

	makeModernDockTile(
		leftDock,
		"RobuxBtn",
		"R$",
		"ROBUX",
		Color3.fromRGB(38, 204, 106),
		Color3.fromRGB(18, 130, 82),
		Color3.fromRGB(255, 224, 96),
		4,
		function()
			setModalOpen(not (isModalOpen and activeTab == "Robux"), "Robux")
		end
	)

	local idxBtn = makeModernDockTile(
		leftDock,
		"IndexBtn",
		"EGG",
		"INDEX",
		Color3.fromRGB(56, 184, 255),
		Color3.fromRGB(24, 116, 212),
		Color3.fromRGB(162, 228, 255),
		5,
		function()
			setModalOpen(not (isModalOpen and activeTab == "Index"), "Index")
		end
	)
	indexBadge = makeTileBadge(idxBtn, "IndexBadge", "0", Color3.fromRGB(242, 62, 82), 24)

	makeModernDockTile(
		leftDock,
		"HomeBtn",
		"PLOT",
		"HOME",
		Color3.fromRGB(255, 148, 68),
		Color3.fromRGB(208, 86, 48),
		Color3.fromRGB(255, 212, 162),
		6,
		function()
			setModalOpen(not (isModalOpen and activeTab == "Home"), "Home")
		end
	)

	-- 2. Modern Bottom-Left Glassmorphic Stat Card Stack (VIP / 2x Heat / Power / $Cash)
	local statsStack = Instance.new("Frame")
	statsStack.Name = "SimulatorStatsStack"
	statsStack.Size = UDim2.fromOffset(244, 140)
	statsStack.AnchorPoint = Vector2.new(0, 1)
	statsStack.Position = UDim2.new(0, 14, 1, -14)
	statsStack.BackgroundTransparency = 1
	statsStack.Parent = gui

	-- Status badge row (VIP + 2x Heat)
	local badgesRow = Instance.new("Frame")
	badgesRow.Name = "StatusBadgesRow"
	badgesRow.Size = UDim2.fromOffset(244, 26)
	badgesRow.Position = UDim2.fromOffset(0, 0)
	badgesRow.BackgroundTransparency = 1
	badgesRow.Parent = statsStack

	local brLayout = Instance.new("UIListLayout")
	brLayout.FillDirection = Enum.FillDirection.Horizontal
	brLayout.Padding = UDim.new(0, 6)
	brLayout.Parent = badgesRow

	local vBadge = Instance.new("TextLabel")
	vBadge.Name = "VipBadge"
	vBadge.Size = UDim2.fromOffset(78, 24)
	vBadge.BackgroundColor3 = Color3.fromRGB(255, 204, 52)
	vBadge.BorderSizePixel = 0
	vBadge.Font = Enum.Font.FredokaOne
	vBadge.Text = "VIP 1.5x"
	vBadge.TextColor3 = Color3.fromRGB(18, 20, 28)
	vBadge.TextSize = 13
	vBadge.Visible = false
	vBadge.Parent = badgesRow
	addCorner(vBadge, 12)
	addStroke(vBadge, Color3.fromRGB(255, 242, 170), 1.4)
	vipBadge = vBadge

	local hBadge = Instance.new("TextLabel")
	hBadge.Name = "HeatBadge"
	hBadge.Size = UDim2.fromOffset(146, 24)
	hBadge.BackgroundColor3 = Color3.fromRGB(246, 124, 34)
	hBadge.BorderSizePixel = 0
	hBadge.Font = Enum.Font.FredokaOne
	hBadge.Text = "2x HEAT 05:00"
	hBadge.TextColor3 = Color3.fromRGB(255, 255, 255)
	hBadge.TextSize = 13
	hBadge.Visible = false
	hBadge.Parent = badgesRow
	addCorner(hBadge, 12)
	addStroke(hBadge, Color3.fromRGB(255, 214, 140), 1.4)
	heatBadge = hBadge

	-- Power Glass Pill
	local bouncePill = Instance.new("Frame")
	bouncePill.Name = "PowerPill"
	bouncePill.Size = UDim2.fromOffset(232, 46)
	bouncePill.Position = UDim2.fromOffset(0, 32)
	bouncePill.BackgroundColor3 = Color3.fromRGB(14, 21, 36)
	bouncePill.BackgroundTransparency = 0.14
	bouncePill.BorderSizePixel = 0
	bouncePill.Parent = statsStack
	addCorner(bouncePill, 14)
	addStroke(bouncePill, Color3.fromRGB(68, 196, 255), 1.8, 0.2)
	addGradient(bouncePill, Color3.fromRGB(22, 34, 58), Color3.fromRGB(12, 18, 32), 90)

	local legIcon = Instance.new("TextLabel")
	legIcon.Size = UDim2.fromOffset(34, 34)
	legIcon.Position = UDim2.fromOffset(6, 6)
	legIcon.BackgroundColor3 = Color3.fromRGB(52, 178, 255)
	legIcon.BorderSizePixel = 0
	legIcon.Font = Enum.Font.FredokaOne
	legIcon.Text = "UP"
	legIcon.TextColor3 = Color3.fromRGB(255, 255, 255)
	legIcon.TextSize = 15
	legIcon.Parent = bouncePill
	addCorner(legIcon, 10)

	local bLbl = Instance.new("TextLabel")
	bLbl.Name = "BounceValue"
	bLbl.Size = UDim2.new(1, -52, 1, 0)
	bLbl.Position = UDim2.fromOffset(48, 0)
	bLbl.BackgroundTransparency = 1
	bLbl.Font = Enum.Font.FredokaOne
	bLbl.Text = "10 PWR · 195"
	bLbl.TextColor3 = Color3.fromRGB(238, 248, 255)
	bLbl.TextXAlignment = Enum.TextXAlignment.Left
	bLbl.TextSize = 19
	bLbl.Parent = bouncePill
	bounceLabel = bLbl

	-- Cash Glass Pill
	local cashPill = Instance.new("Frame")
	cashPill.Name = "CashPill"
	cashPill.Size = UDim2.fromOffset(232, 50)
	cashPill.Position = UDim2.fromOffset(0, 86)
	cashPill.BackgroundColor3 = Color3.fromRGB(14, 24, 34)
	cashPill.BackgroundTransparency = 0.12
	cashPill.BorderSizePixel = 0
	cashPill.Parent = statsStack
	addCorner(cashPill, 14)
	addStroke(cashPill, Color3.fromRGB(62, 232, 122), 2.0, 0.18)
	addGradient(cashPill, Color3.fromRGB(20, 42, 46), Color3.fromRGB(12, 22, 30), 90)

	local cashIcon = Instance.new("TextLabel")
	cashIcon.Size = UDim2.fromOffset(36, 36)
	cashIcon.Position = UDim2.fromOffset(7, 7)
	cashIcon.BackgroundColor3 = Color3.fromRGB(52, 214, 102)
	cashIcon.BorderSizePixel = 0
	cashIcon.Font = Enum.Font.FredokaOne
	cashIcon.Text = "$"
	cashIcon.TextColor3 = Color3.fromRGB(255, 255, 255)
	cashIcon.TextSize = 22
	cashIcon.Parent = cashPill
	addCorner(cashIcon, 10)

	local cLbl = Instance.new("TextLabel")
	cLbl.Name = "CashValue"
	cLbl.Size = UDim2.new(1, -104, 1, 0)
	cLbl.Position = UDim2.fromOffset(50, 0)
	cLbl.BackgroundTransparency = 1
	cLbl.Font = Enum.Font.FredokaOne
	cLbl.Text = "$100"
	cLbl.TextColor3 = Color3.fromRGB(98, 252, 134)
	cLbl.TextXAlignment = Enum.TextXAlignment.Left
	cLbl.TextSize = 24
	cLbl.Parent = cashPill
	cashLabel = cLbl

	local cmBadge = Instance.new("TextLabel")
	cmBadge.Name = "CashMultBadge"
	cmBadge.AnchorPoint = Vector2.new(1, 0.5)
	cmBadge.Position = UDim2.new(1, -8, 0.5, 0)
	cmBadge.Size = UDim2.fromOffset(44, 24)
	cmBadge.BackgroundColor3 = Color3.fromRGB(255, 206, 54)
	cmBadge.BorderSizePixel = 0
	cmBadge.Font = Enum.Font.FredokaOne
	cmBadge.Text = "2.0x"
	cmBadge.TextColor3 = Color3.fromRGB(18, 22, 30)
	cmBadge.TextSize = 13
	cmBadge.Visible = false
	cmBadge.Parent = cashPill
	addCorner(cmBadge, 10)
	cashMultBadge = cmBadge

	-- 3. Top Center Modern Glass Celebration / Alert Banner
	local bFrame = Instance.new("Frame")
	bFrame.Name = "LobbyBanner"
	bFrame.Size = UDim2.fromOffset(480, 48)
	bFrame.AnchorPoint = Vector2.new(0.5, 0)
	bFrame.Position = UDim2.new(0.5, 0, 0, -68)
	bFrame.BackgroundColor3 = Color3.fromRGB(16, 22, 38)
	bFrame.BackgroundTransparency = 0.08
	bFrame.BorderSizePixel = 0
	bFrame.Visible = false
	bFrame.ZIndex = 20
	bFrame.Parent = gui
	addCorner(bFrame, 14)
	addStroke(bFrame, Color3.fromRGB(92, 214, 255), 2.2)
	addGradient(bFrame, Color3.fromRGB(26, 36, 62), Color3.fromRGB(14, 20, 34), 90)
	bannerFrame = bFrame

	local bText = Instance.new("TextLabel")
	bText.Size = UDim2.new(1, -24, 1, -8)
	bText.Position = UDim2.fromOffset(12, 4)
	bText.BackgroundTransparency = 1
	bText.Font = Enum.Font.FredokaOne
	bText.Text = ""
	bText.TextColor3 = Color3.fromRGB(248, 252, 255)
	bText.TextScaled = true
	bText.ZIndex = 21
	bText.Parent = bFrame
	bannerText = bText

	-- 4. Subtle Modal Backdrop Scrim (click outside to close)
	local scrim = Instance.new("TextButton")
	scrim.Name = "ModalBackdrop"
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.BackgroundColor3 = Color3.fromRGB(6, 10, 20)
	scrim.BackgroundTransparency = 0.48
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

	-- 5. Modern 2026 Glassmorphic Hub Modal (620 x 470)
	local modal = Instance.new("Frame")
	modal.Name = "LobbyModal"
	modal.Size = UDim2.fromOffset(620, 470)
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.BackgroundColor3 = Color3.fromRGB(15, 21, 36)
	modal.BackgroundTransparency = 0.03
	modal.BorderSizePixel = 0
	modal.Visible = false
	modal.ZIndex = 6
	modal.Parent = gui
	addCorner(modal, 22)
	addStroke(modal, Color3.fromRGB(92, 214, 255), 2.2, 0.18)
	addGradient(modal, Color3.fromRGB(22, 32, 54), Color3.fromRGB(11, 15, 28), 90)
	modalFrame = modal

	local mScale = Instance.new("UIScale")
	mScale.Scale = 1
	mScale.Parent = modal
	modalScale = mScale

	-- Header bar
	local headerBar = Instance.new("Frame")
	headerBar.Size = UDim2.new(1, 0, 0, 56)
	headerBar.BackgroundColor3 = Color3.fromRGB(20, 29, 50)
	headerBar.BackgroundTransparency = 0.25
	headerBar.BorderSizePixel = 0
	headerBar.Parent = modal
	addCorner(headerBar, 22)

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -210, 0, 34)
	header.Position = UDim2.fromOffset(20, 11)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.FredokaOne
	header.Text = "PUPUPOMPPU HUB"
	header.TextColor3 = Color3.fromRGB(255, 222, 86)
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.TextSize = 24
	header.Parent = headerBar

	local mCash = Instance.new("TextLabel")
	mCash.Name = "HeaderCashPill"
	mCash.AnchorPoint = Vector2.new(1, 0.5)
	mCash.Position = UDim2.new(1, -62, 0.5, 0)
	mCash.Size = UDim2.fromOffset(114, 30)
	mCash.BackgroundColor3 = Color3.fromRGB(20, 48, 38)
	mCash.BorderSizePixel = 0
	mCash.Font = Enum.Font.FredokaOne
	mCash.Text = "$100"
	mCash.TextColor3 = Color3.fromRGB(94, 250, 136)
	mCash.TextSize = 16
	mCash.Parent = headerBar
	addCorner(mCash, 15)
	addStroke(mCash, Color3.fromRGB(64, 228, 120), 1.4, 0.35)
	modalCashPill = mCash

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(36, 36)
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, -14, 0.5, 0)
	closeBtn.BackgroundColor3 = Color3.fromRGB(232, 64, 84)
	closeBtn.BorderSizePixel = 0
	closeBtn.Font = Enum.Font.FredokaOne
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.TextSize = 18
	closeBtn.Parent = headerBar
	addCorner(closeBtn, 18)
	addStroke(closeBtn, Color3.fromRGB(255, 160, 175), 1.4, 0.45)

	janitor:Add(closeBtn.MouseButton1Click:Connect(function()
		setModalOpen(false, nil)
	end))

	-- 6-Pill Modern Tab Bar
	local tabBar = Instance.new("Frame")
	tabBar.Size = UDim2.new(1, -28, 0, 38)
	tabBar.Position = UDim2.fromOffset(14, 64)
	tabBar.BackgroundColor3 = Color3.fromRGB(16, 22, 38)
	tabBar.BackgroundTransparency = 0.2
	tabBar.BorderSizePixel = 0
	tabBar.Parent = modal
	addCorner(tabBar, 12)

	local tbPad = Instance.new("UIPadding")
	tbPad.PaddingLeft = UDim.new(0, 4)
	tbPad.PaddingRight = UDim.new(0, 4)
	tbPad.PaddingTop = UDim.new(0, 4)
	tbPad.PaddingBottom = UDim.new(0, 4)
	tbPad.Parent = tabBar

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.Parent = tabBar

	local tabs: { { Id: TabId, Label: string } } = {
		{ Id = "Legs", Label = "LEGS" },
		{ Id = "Gear", Label = "GEAR" },
		{ Id = "Dances", Label = "DANCES" },
		{ Id = "Pets", Label = "PETS" },
		{ Id = "Robux", Label = "ROBUX" },
		{ Id = "Index", Label = "INDEX" },
		{ Id = "Home", Label = "HOME" },
	}
	for i, t in tabs do
		local btn = Instance.new("TextButton")
		btn.Name = "Tab_" .. t.Id
		btn.LayoutOrder = i
		btn.Size = UDim2.new(1 / 7, -5, 1, 0)
		btn.BackgroundColor3 = Color3.fromRGB(30, 39, 60)
		btn.BorderSizePixel = 0
		btn.Font = Enum.Font.FredokaOne
		btn.Text = t.Label
		btn.TextColor3 = Color3.fromRGB(218, 230, 250)
		btn.TextSize = 13
		btn.Parent = tabBar
		addCorner(btn, 9)

		tabButtons[t.Id] = btn
		janitor:Add(btn.MouseButton1Click:Connect(function()
			activeTab = t.Id
			rebuildTabContent()
		end))
	end

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -24, 1, -120)
	scroll.Position = UDim2.fromOffset(12, 110)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = Color3.fromRGB(92, 214, 255)
	scroll.Parent = modal
	scrollList = scroll

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 10)
	listLayout.Parent = scroll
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
				else Color3.fromRGB(64, 236, 132)
			showBanner(msg, accent)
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
					else Color3.fromRGB(255, 215, 100)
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
			showBanner(msg, Color3.fromRGB(255, 130, 50))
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
	table.clear(tabButtons)
	modalBackdrop = nil
	modalFrame = nil
	modalScale = nil
	scrollList = nil
end

return table.freeze(LobbyShopAndPlotUI)
