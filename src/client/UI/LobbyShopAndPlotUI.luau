--!strict
-- Lane A (LOBBY Client): Clean Steal-an-Egg Simulator HUD + Safe Home Shop / Index / Plot Modal (L1-04).
-- Left-side chunky cartoon buttons (Green Shop, Blue Index with badge, Gold Home),
-- Bottom-left bold cartoon Leg Bounce Power + $Cash stack + 2x Heat pill.
-- Mobile + PC safe (CoreUISafeInsets), Janitor-cleaned, zero leaks.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local LegUpgradeConfig = require(ConfigFolder:WaitForChild("LegUpgradeConfig") :: ModuleScript)
local ToolConfig = require(ConfigFolder:WaitForChild("ToolConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile
type HatchedPetRecord = PupupomppuTypes.HatchedPetRecord
type ExtractionResultPayload = PupupomppuTypes.ExtractionResultPayload

type TabId = "Legs" | "Gear" | "Pets" | "Index" | "Home"

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local promptJanitors: { [Instance]: Janitor.Janitor } = {}

local currentProfile: PupupomppuProfile? = nil
local activeTab: TabId = "Legs"
local isModalOpen = false

local modalFrame: Frame? = nil
local scrollList: ScrollingFrame? = nil
local cashLabel: TextLabel? = nil
local bounceLabel: TextLabel? = nil
local heatBadge: TextLabel? = nil
local indexBadge: TextLabel? = nil
local petsBadge: TextLabel? = nil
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
	bannerText.TextColor3 = accent
	local stroke = bannerFrame:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = accent
	end
	bannerFrame.Visible = true
	bannerFrame.Position = UDim2.new(0.5, 0, 0, -64)

	TweenService:Create(
		bannerFrame,
		TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0, 14) }
	):Play()

	task.delay(3.2, function()
		if bannerFrame and bannerFrame.Visible and bannerText and bannerText.Text == text then
			TweenService:Create(
				bannerFrame,
				TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = UDim2.new(0.5, 0, 0, -64) }
			):Play()
		end
	end)
end

local function makeRowCard(parent: Instance, height: number, accent: Color3): Frame
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, -8, 0, height)
	card.BackgroundColor3 = Color3.fromRGB(28, 35, 52)
	card.BorderSizePixel = 0
	card.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = accent
	stroke.Thickness = 2.5
	stroke.Parent = card

	return card
end

local function makeActionButton(
	parent: Instance,
	text: string,
	bgColor: Color3,
	onClick: () -> ()
): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromOffset(132, 42)
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, -12, 0.5, 0)
	btn.BackgroundColor3 = bgColor
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.FredokaOne
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.TextStrokeColor3 = Color3.fromRGB(16, 20, 30)
	btn.TextStrokeTransparency = 0.1
	btn.TextScaled = true
	btn.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(16, 20, 30)
	stroke.Thickness = 2.2
	stroke.Parent = btn

	btn.MouseButton1Click:Connect(onClick)
	return btn
end

local function addCardText(parent: Instance, title: string, desc: string, titleColor: Color3)
	local tLbl = Instance.new("TextLabel")
	tLbl.Size = UDim2.new(1, -162, 0, 26)
	tLbl.Position = UDim2.fromOffset(12, 8)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.FredokaOne
	tLbl.Text = title
	tLbl.TextColor3 = titleColor
	tLbl.TextXAlignment = Enum.TextXAlignment.Left
	tLbl.TextScaled = true
	tLbl.Parent = parent

	local dLbl = Instance.new("TextLabel")
	dLbl.Size = UDim2.new(1, -162, 0, 36)
	dLbl.Position = UDim2.fromOffset(12, 34)
	dLbl.BackgroundTransparency = 1
	dLbl.Font = Enum.Font.GothamMedium
	dLbl.Text = desc
	dLbl.TextColor3 = Color3.fromRGB(224, 234, 248)
	dLbl.TextXAlignment = Enum.TextXAlignment.Left
	dLbl.TextWrapped = true
	dLbl.TextSize = 13
	dLbl.Parent = parent
end

local function refreshStatusBar()
	local profile = currentProfile
	if not profile then
		return
	end
	if cashLabel then
		cashLabel.Text = formatCash(profile.Cash)
	end
	if bounceLabel then
		local legDef = LegUpgradeConfig.GetById(profile.EquippedLegs)
		local imp = if legDef then legDef.BounceImpulse else 195
		bounceLabel.Text = tostring(imp)
	end
	if heatBadge then
		local rem = math.max(0, profile.HeatExpiresAt - os.time())
		if rem > 0 then
			local m = math.floor(rem / 60)
			local s = rem % 60
			heatBadge.Visible = true
			heatBadge.Text = string.format("2x HEAT  %02d:%02d", m, s)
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
		local maxEq = profile.MaxEquippedPets or GameConfig.StartingPetEquipSlots
		petsBadge.Text = string.format("%d/%d", eqCount, maxEq)
		petsBadge.Visible = #profile.Pets > 0 or eqCount > 0
	end
end

local function rebuildTabContent()
	if not scrollList then
		return
	end
	clearListChildren(scrollList)

	for tabId, btn in tabButtons do
		btn.BackgroundColor3 = if tabId == activeTab
			then Color3.fromRGB(255, 212, 68)
			else Color3.fromRGB(40, 48, 68)
		btn.TextColor3 = if tabId == activeTab
			then Color3.fromRGB(18, 22, 32)
			else Color3.fromRGB(235, 242, 255)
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
				if equipped then Color3.fromRGB(80, 255, 130) else Color3.fromRGB(120, 220, 255)
			)
			local statsLine = string.format(
				"Bounce: %d · Air Control: %.2fx · Luck: %.2fx · 0%% Run-Speed P2W",
				leg.BounceImpulse,
				leg.AirControl,
				leg.LuckMultiplier
			)
			addCardText(card, leg.DisplayName, statsLine, Color3.fromRGB(145, 240, 205))

			if equipped then
				makeActionButton(card, "EQUIPPED", Color3.fromRGB(68, 214, 96), function() end)
			elseif owned then
				makeActionButton(card, "EQUIP", Color3.fromRGB(58, 174, 255), function()
					Remotes.GetEvent(Remotes.EventNames.RequestEquipLegUpgrade):FireServer(leg.Id)
				end)
			else
				local canAfford = profile.Cash >= leg.Cost
				makeActionButton(
					card,
					"BUY " .. formatCash(leg.Cost),
					if canAfford
						then Color3.fromRGB(246, 192, 42)
						else Color3.fromRGB(102, 110, 128),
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
			local card = makeRowCard(scrollList, 78, Color3.fromRGB(255, 165, 110))
			addCardText(card, tool.DisplayName, tool.Description, Color3.fromRGB(255, 190, 120))
			if owned then
				makeActionButton(card, "OWNED", Color3.fromRGB(68, 214, 96), function() end)
			else
				local canAfford = profile.Cash >= tool.Cost
				makeActionButton(
					card,
					"BUY " .. formatCash(tool.Cost),
					if canAfford
						then Color3.fromRGB(246, 192, 42)
						else Color3.fromRGB(102, 110, 128),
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
			local card = makeRowCard(scrollList, 72, trail.Color)
			addCardText(card, trail.DisplayName, "Cosmetic Tachyon Flow Trail", trail.Color)
			if equipped then
				makeActionButton(card, "EQUIPPED", Color3.fromRGB(68, 214, 96), function() end)
			elseif owned then
				makeActionButton(card, "EQUIP", Color3.fromRGB(58, 174, 255), function()
					Remotes.GetEvent(Remotes.EventNames.RequestEquipTrail):FireServer(trail.Id)
				end)
			else
				local canAfford = profile.Cash >= trail.Cost
				makeActionButton(
					card,
					"BUY " .. formatCash(trail.Cost),
					if canAfford
						then Color3.fromRGB(246, 192, 42)
						else Color3.fromRGB(102, 110, 128),
					function()
						Remotes.GetEvent(Remotes.EventNames.RequestBuyGear):FireServer({
							Kind = "Trail",
							ItemId = trail.Id,
						})
					end
				)
			end
		end
	elseif activeTab == "Pets" then
		local eqList = profile.EquippedPetUids or {}
		local maxEq = profile.MaxEquippedPets or GameConfig.StartingPetEquipSlots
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

		-- 1. Equipped Summary + One-Click EQUIP BEST Card
		local summaryCard = makeRowCard(scrollList, 78, Color3.fromRGB(185, 115, 255))
		addCardText(
			summaryCard,
			string.format("EQUIPPED PETS: %d / %d  (+$%d/s)", #eqList, maxEq, totalRate),
			string.format(
				"Bag: %d / %d Pets · Equipped pets roam your Safe Pet Meadow & earn Cash!",
				#profile.Pets,
				GameConfig.MaxPetInventory
			),
			Color3.fromRGB(215, 165, 255)
		)
		makeActionButton(
			summaryCard,
			"EQUIP BEST",
			if #profile.Pets > 0 then Color3.fromRGB(80, 224, 110) else Color3.fromRGB(92, 98, 114),
			function()
				Remotes.GetEvent(Remotes.EventNames.RequestEquipBestPets):FireServer()
			end
		)

		-- 2. Upgrade Pet Equip Slots Card (4 -> 12!)
		local nextSlot = maxEq + 1
		local slotCost = GameConfig.PetSlotUpgradeCosts[nextSlot]
		local slotCard = makeRowCard(scrollList, 74, Color3.fromRGB(255, 212, 72))
		if nextSlot <= GameConfig.MaxPetEquipSlots and typeof(slotCost) == "number" then
			local canAfford = profile.Cash >= slotCost
			addCardText(
				slotCard,
				string.format("UNLOCK PET SLOT #%d (%d -> %d)", nextSlot, maxEq, nextSlot),
				"Equip another roaming pet in your meadow for faster Cash & Jump Power!",
				Color3.fromRGB(255, 224, 105)
			)
			makeActionButton(
				slotCard,
				"+1 SLOT " .. formatCash(slotCost),
				if canAfford then Color3.fromRGB(246, 192, 42) else Color3.fromRGB(102, 110, 128),
				function()
					Remotes.GetEvent(Remotes.EventNames.RequestUpgradePetSlots):FireServer()
				end
			)
		else
			addCardText(
				slotCard,
				string.format("MAX PET SLOTS UNLOCKED (%d/%d)!", maxEq, GameConfig.MaxPetEquipSlots),
				"Your Safe Pet Meadow is at maximum capacity!",
				Color3.fromRGB(255, 110, 245)
			)
			makeActionButton(slotCard, "MAXED", Color3.fromRGB(175, 95, 255), function() end)
		end

		-- 3. Owned Hatched Pets List (Equipped first, then highest CashPerSec)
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
					makeActionButton(card, "EQUIPPED", Color3.fromRGB(68, 214, 96), function()
						Remotes.GetEvent(Remotes.EventNames.RequestToggleEquipPet)
							:FireServer(pet.Uid)
					end)
				else
					local hasRoom = #eqList < maxEq
					makeActionButton(
						card,
						if hasRoom then "EQUIP" else "SLOTS FULL",
						if hasRoom
							then Color3.fromRGB(58, 174, 255)
							else Color3.fromRGB(102, 110, 128),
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
				if discovered then Color3.fromRGB(68, 214, 96) else Color3.fromRGB(85, 92, 112),
				function() end
			)
		end
	elseif activeTab == "Home" then
		local cashCard = makeRowCard(scrollList, 76, Color3.fromRGB(255, 215, 90))
		local eqCount = if profile.EquippedPetUids then #profile.EquippedPetUids else 0
		local maxEq = profile.MaxEquippedPets or GameConfig.StartingPetEquipSlots
		addCardText(
			cashCard,
			"SAFE CASH COLLECTOR: " .. formatCash(profile.StoredCollectorCash),
			string.format(
				"Equipped Pets: %d/%d (Bag: %d) · Extractions: %d · 100%% Protected Plot",
				eqCount,
				maxEq,
				#profile.Pets,
				profile.TotalExtractions
			),
			Color3.fromRGB(255, 220, 100)
		)
		makeActionButton(cashCard, "COLLECT", Color3.fromRGB(68, 214, 96), function()
			Remotes.GetEvent(Remotes.EventNames.RequestCollectCash):FireServer()
		end)

		local now = os.time()
		for slot = 1, GameConfig.MaxIncubatorsPerPlot do
			local inc = profile.Incubators[slot]
			local card = makeRowCard(scrollList, 76, Color3.fromRGB(130, 235, 200))
			if inc and inc.Rarity then
				local rem = math.max(0, inc.FinishesAt - now)
				addCardText(
					card,
					string.format("INCUBATOR #%d — %s EGG", slot, string.upper(inc.Rarity)),
					if rem <= 0
						then "Ready to hatch into your Safe Pet Meadow!"
						else string.format("Hatching... %ds remaining", rem),
					Color3.fromRGB(145, 240, 210)
				)
				makeActionButton(
					card,
					if rem <= 0 then "HATCH!" else string.format("%ds", rem),
					if rem <= 0 then Color3.fromRGB(68, 214, 96) else Color3.fromRGB(95, 106, 128),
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
				makeActionButton(card, "PLACE EGG", Color3.fromRGB(58, 174, 255), function()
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
	if modalFrame then
		modalFrame.Visible = open
	end
	if open then
		rebuildTabContent()
	end
end

-- Chunky cartoon Steal-an-Egg side button helper
local function makeSimulatorSideButton(
	parent: Instance,
	name: string,
	label: string,
	bgColor: Color3,
	onClick: () -> ()
): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = UDim2.fromOffset(146, 50)
	btn.BackgroundColor3 = bgColor
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.FredokaOne
	btn.Text = label
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.TextStrokeColor3 = Color3.fromRGB(18, 22, 28)
	btn.TextStrokeTransparency = 0
	btn.TextScaled = true
	btn.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(18, 22, 28)
	stroke.Thickness = 3.2
	stroke.Parent = btn

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.Parent = btn

	janitor:Add(btn.MouseButton1Click:Connect(onClick))
	return btn
end

local function buildGui()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupupomppuLobbyGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 12
	gui.Parent = playerGui
	janitor:Add(gui)

	-- 1. Left-side Chunky Steal-an-Egg Cartoon Action Stack (Green Shop, Blue Index + Badge, Gold Home)
	local leftDock = Instance.new("Frame")
	leftDock.Name = "SimulatorLeftDock"
	leftDock.Size = UDim2.fromOffset(156, 174)
	leftDock.AnchorPoint = Vector2.new(0, 0.5)
	leftDock.Position = UDim2.new(0, 14, 0.52, 0)
	leftDock.BackgroundTransparency = 1
	leftDock.Parent = gui

	local dockLayout = Instance.new("UIListLayout")
	dockLayout.Padding = UDim.new(0, 10)
	dockLayout.Parent = leftDock

	makeSimulatorSideButton(leftDock, "ShopBtn", "Shop", Color3.fromRGB(78, 214, 48), function()
		setModalOpen(not (isModalOpen and activeTab == "Legs"), "Legs")
	end)

	local pBtn = makeSimulatorSideButton(
		leftDock,
		"PetsBtn",
		"Pets",
		Color3.fromRGB(168, 88, 255),
		function()
			setModalOpen(not (isModalOpen and activeTab == "Pets"), "Pets")
		end
	)
	local pBadge = Instance.new("TextLabel")
	pBadge.Name = "PetsBadge"
	pBadge.Size = UDim2.fromOffset(38, 24)
	pBadge.AnchorPoint = Vector2.new(0.5, 0.5)
	pBadge.Position = UDim2.new(1, -2, 0, 2)
	pBadge.BackgroundColor3 = Color3.fromRGB(68, 214, 96)
	pBadge.Font = Enum.Font.FredokaOne
	pBadge.Text = "0/4"
	pBadge.TextColor3 = Color3.fromRGB(255, 255, 255)
	pBadge.TextScaled = true
	pBadge.Visible = false
	pBadge.Parent = pBtn
	petsBadge = pBadge
	local pbCorner = Instance.new("UICorner")
	pbCorner.CornerRadius = UDim.new(1, 0)
	pbCorner.Parent = pBadge
	local pbStroke = Instance.new("UIStroke")
	pbStroke.Color = Color3.fromRGB(18, 22, 28)
	pbStroke.Thickness = 2.2
	pbStroke.Parent = pBadge

	local idxBtn = makeSimulatorSideButton(
		leftDock,
		"IndexBtn",
		"Index",
		Color3.fromRGB(48, 174, 255),
		function()
			setModalOpen(not (isModalOpen and activeTab == "Index"), "Index")
		end
	)
	local badge = Instance.new("TextLabel")
	badge.Name = "IndexBadge"
	badge.Size = UDim2.fromOffset(26, 26)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.new(1, -2, 0, 2)
	badge.BackgroundColor3 = Color3.fromRGB(240, 48, 56)
	badge.Font = Enum.Font.FredokaOne
	badge.Text = "0"
	badge.TextColor3 = Color3.fromRGB(255, 255, 255)
	badge.TextScaled = true
	badge.Visible = false
	badge.Parent = idxBtn
	indexBadge = badge

	local badgeCorner = Instance.new("UICorner")
	badgeCorner.CornerRadius = UDim.new(1, 0)
	badgeCorner.Parent = badge

	local badgeStroke = Instance.new("UIStroke")
	badgeStroke.Color = Color3.fromRGB(18, 22, 28)
	badgeStroke.Thickness = 2.2
	badgeStroke.Parent = badge

	makeSimulatorSideButton(leftDock, "HomeBtn", "Home", Color3.fromRGB(255, 198, 42), function()
		setModalOpen(not (isModalOpen and activeTab == "Home"), "Home")
	end)

	-- 2. Bottom-Left Bold Cartoon Stat Stack (Bounce Power + $Cash + 2x Heat Pill — exact reference style!)
	local statsStack = Instance.new("Frame")
	statsStack.Name = "SimulatorStatsStack"
	statsStack.Size = UDim2.fromOffset(230, 134)
	statsStack.AnchorPoint = Vector2.new(0, 1)
	statsStack.Position = UDim2.new(0, 16, 1, -16)
	statsStack.BackgroundTransparency = 1
	statsStack.Parent = gui

	local hBadge = Instance.new("TextLabel")
	hBadge.Name = "HeatBadge"
	hBadge.Size = UDim2.fromOffset(180, 28)
	hBadge.Position = UDim2.fromOffset(0, 0)
	hBadge.BackgroundColor3 = Color3.fromRGB(255, 138, 36)
	hBadge.Font = Enum.Font.FredokaOne
	hBadge.Text = "2x HEAT 05:00"
	hBadge.TextColor3 = Color3.fromRGB(255, 255, 255)
	hBadge.TextStrokeColor3 = Color3.fromRGB(24, 18, 12)
	hBadge.TextStrokeTransparency = 0
	hBadge.TextScaled = true
	hBadge.Visible = false
	hBadge.Parent = statsStack
	heatBadge = hBadge

	local hbCorner = Instance.new("UICorner")
	hbCorner.CornerRadius = UDim.new(0, 8)
	hbCorner.Parent = hBadge

	local hbStroke = Instance.new("UIStroke")
	hbStroke.Color = Color3.fromRGB(24, 18, 12)
	hbStroke.Thickness = 2.4
	hbStroke.Parent = hBadge

	-- Bounce Power Row
	local bounceRow = Instance.new("Frame")
	bounceRow.Size = UDim2.fromOffset(210, 44)
	bounceRow.Position = UDim2.fromOffset(0, 34)
	bounceRow.BackgroundTransparency = 1
	bounceRow.Parent = statsStack

	local legIcon = Instance.new("TextLabel")
	legIcon.Size = UDim2.fromOffset(42, 42)
	legIcon.BackgroundColor3 = Color3.fromRGB(58, 178, 255)
	legIcon.Font = Enum.Font.FredokaOne
	legIcon.Text = "UP"
	legIcon.TextColor3 = Color3.fromRGB(255, 255, 255)
	legIcon.TextStrokeColor3 = Color3.fromRGB(18, 22, 28)
	legIcon.TextStrokeTransparency = 0
	legIcon.TextScaled = true
	legIcon.Parent = bounceRow

	local liCorner = Instance.new("UICorner")
	liCorner.CornerRadius = UDim.new(0, 10)
	liCorner.Parent = legIcon

	local liStroke = Instance.new("UIStroke")
	liStroke.Color = Color3.fromRGB(18, 22, 28)
	liStroke.Thickness = 2.8
	liStroke.Parent = legIcon

	local bLbl = Instance.new("TextLabel")
	bLbl.Name = "BounceValue"
	bLbl.Size = UDim2.new(1, -54, 1, 0)
	bLbl.Position = UDim2.fromOffset(52, 0)
	bLbl.BackgroundTransparency = 1
	bLbl.Font = Enum.Font.FredokaOne
	bLbl.Text = "195"
	bLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	bLbl.TextStrokeColor3 = Color3.fromRGB(18, 22, 28)
	bLbl.TextStrokeTransparency = 0
	bLbl.TextXAlignment = Enum.TextXAlignment.Left
	bLbl.TextScaled = true
	bLbl.Parent = bounceRow
	bounceLabel = bLbl

	-- Cash Row
	local cashRow = Instance.new("Frame")
	cashRow.Size = UDim2.fromOffset(220, 48)
	cashRow.Position = UDim2.fromOffset(0, 84)
	cashRow.BackgroundTransparency = 1
	cashRow.Parent = statsStack

	local cashIcon = Instance.new("TextLabel")
	cashIcon.Size = UDim2.fromOffset(42, 42)
	cashIcon.Position = UDim2.fromOffset(0, 3)
	cashIcon.BackgroundColor3 = Color3.fromRGB(76, 212, 62)
	cashIcon.Font = Enum.Font.FredokaOne
	cashIcon.Text = "$"
	cashIcon.TextColor3 = Color3.fromRGB(255, 255, 255)
	cashIcon.TextStrokeColor3 = Color3.fromRGB(18, 22, 28)
	cashIcon.TextStrokeTransparency = 0
	cashIcon.TextScaled = true
	cashIcon.Parent = cashRow

	local ciCorner = Instance.new("UICorner")
	ciCorner.CornerRadius = UDim.new(0, 10)
	ciCorner.Parent = cashIcon

	local ciStroke = Instance.new("UIStroke")
	ciStroke.Color = Color3.fromRGB(18, 22, 28)
	ciStroke.Thickness = 2.8
	ciStroke.Parent = cashIcon

	local cLbl = Instance.new("TextLabel")
	cLbl.Name = "CashValue"
	cLbl.Size = UDim2.new(1, -54, 1, 0)
	cLbl.Position = UDim2.fromOffset(52, 0)
	cLbl.BackgroundTransparency = 1
	cLbl.Font = Enum.Font.FredokaOne
	cLbl.Text = "$100"
	cLbl.TextColor3 = Color3.fromRGB(92, 242, 74)
	cLbl.TextStrokeColor3 = Color3.fromRGB(16, 24, 16)
	cLbl.TextStrokeTransparency = 0
	cLbl.TextXAlignment = Enum.TextXAlignment.Left
	cLbl.TextScaled = true
	cLbl.Parent = cashRow
	cashLabel = cLbl

	-- 3. Top Center Celebration / Alert Banner
	local bFrame = Instance.new("Frame")
	bFrame.Name = "LobbyBanner"
	bFrame.Size = UDim2.fromOffset(440, 48)
	bFrame.AnchorPoint = Vector2.new(0.5, 0)
	bFrame.Position = UDim2.new(0.5, 0, 0, -64)
	bFrame.BackgroundColor3 = Color3.fromRGB(18, 24, 38)
	bFrame.BackgroundTransparency = 0.08
	bFrame.Visible = false
	bFrame.Parent = gui
	bannerFrame = bFrame

	local bCorner = Instance.new("UICorner")
	bCorner.CornerRadius = UDim.new(0, 12)
	bCorner.Parent = bFrame

	local bStroke = Instance.new("UIStroke")
	bStroke.Color = Color3.fromRGB(255, 215, 100)
	bStroke.Thickness = 2.5
	bStroke.Parent = bFrame

	local bText = Instance.new("TextLabel")
	bText.Size = UDim2.new(1, -20, 1, -8)
	bText.Position = UDim2.fromOffset(10, 4)
	bText.BackgroundTransparency = 1
	bText.Font = Enum.Font.FredokaOne
	bText.Text = ""
	bText.TextColor3 = Color3.fromRGB(255, 220, 100)
	bText.TextScaled = true
	bText.Parent = bFrame
	bannerText = bText

	-- 4. Main Modal Frame (Shops, Egg Index, Safe Home)
	local modal = Instance.new("Frame")
	modal.Name = "LobbyModal"
	modal.Size = UDim2.fromOffset(560, 420)
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.BackgroundColor3 = Color3.fromRGB(18, 23, 36)
	modal.BackgroundTransparency = 0.04
	modal.Visible = false
	modal.Parent = gui
	modalFrame = modal

	local mCorner = Instance.new("UICorner")
	mCorner.CornerRadius = UDim.new(0, 16)
	mCorner.Parent = modal

	local mStroke = Instance.new("UIStroke")
	mStroke.Color = Color3.fromRGB(255, 215, 84)
	mStroke.Thickness = 3
	mStroke.Parent = modal

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -60, 0, 38)
	header.Position = UDim2.fromOffset(16, 10)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.FredokaOne
	header.Text = "PUPUPOMPPU — SAFE HOME & SHOPS"
	header.TextColor3 = Color3.fromRGB(255, 220, 88)
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.TextScaled = true
	header.Parent = modal

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(36, 36)
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -12, 0, 10)
	closeBtn.BackgroundColor3 = Color3.fromRGB(235, 72, 82)
	closeBtn.BorderSizePixel = 0
	closeBtn.Font = Enum.Font.FredokaOne
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.TextScaled = true
	closeBtn.Parent = modal

	local cCorner = Instance.new("UICorner")
	cCorner.CornerRadius = UDim.new(0, 8)
	cCorner.Parent = closeBtn

	janitor:Add(closeBtn.MouseButton1Click:Connect(function()
		setModalOpen(false, nil)
	end))

	local tabBar = Instance.new("Frame")
	tabBar.Size = UDim2.new(1, -24, 0, 36)
	tabBar.Position = UDim2.fromOffset(12, 54)
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = modal

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 8)
	tabLayout.Parent = tabBar

	local tabs: { { Id: TabId, Label: string } } = {
		{ Id = "Legs", Label = "LEGS" },
		{ Id = "Gear", Label = "GEAR" },
		{ Id = "Pets", Label = "PETS" },
		{ Id = "Index", Label = "INDEX" },
		{ Id = "Home", Label = "HOME" },
	}
	for _, t in tabs do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0.20, -6, 1, 0)
		btn.BackgroundColor3 = Color3.fromRGB(40, 48, 68)
		btn.BorderSizePixel = 0
		btn.Font = Enum.Font.FredokaOne
		btn.Text = t.Label
		btn.TextColor3 = Color3.fromRGB(235, 242, 255)
		btn.TextScaled = true
		btn.Parent = tabBar

		local tc = Instance.new("UICorner")
		tc.CornerRadius = UDim.new(0, 8)
		tc.Parent = btn

		tabButtons[t.Id] = btn
		janitor:Add(btn.MouseButton1Click:Connect(function()
			activeTab = t.Id
			rebuildTabContent()
		end))
	end

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -24, 1, -108)
	scroll.Position = UDim2.fromOffset(12, 98)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 6
	scroll.Parent = modal
	scrollList = scroll

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 8)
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
		if ok and typeof(res) == "table" and typeof((res :: any).Profile) == "table" then
			currentProfile = (res :: any).Profile :: PupupomppuProfile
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
	modalFrame = nil
	scrollList = nil
end

return table.freeze(LobbyShopAndPlotUI)
