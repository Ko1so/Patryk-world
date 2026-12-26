--!strict
-- Lane A (LOBBY Client): Safe Home Shop, Egg Index, Plot Status & Extraction Celebration UI.
-- Mobile + PC safe (CoreUISafeInsets), Janitor-cleaned, zero leaks on respawn.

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
type ExtractionResultPayload = PupupomppuTypes.ExtractionResultPayload

type TabId = "Legs" | "Gear" | "Index" | "Home"

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local promptJanitors: { [Instance]: Janitor.Janitor } = {}

local currentProfile: PupupomppuProfile? = nil
local activeTab: TabId = "Legs"
local isModalOpen = false

local modalFrame: Frame? = nil
local scrollList: ScrollingFrame? = nil
local cashLabel: TextLabel? = nil
local heatLabel: TextLabel? = nil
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
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = accent
	stroke.Thickness = 2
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
	btn.Size = UDim2.fromOffset(132, 40)
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, -12, 0.5, 0)
	btn.BackgroundColor3 = bgColor
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.FredokaOne
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(16, 20, 30)
	btn.TextScaled = true
	btn.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = btn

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
	dLbl.TextColor3 = Color3.fromRGB(220, 230, 245)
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
	if heatLabel then
		local rem = math.max(0, profile.HeatExpiresAt - os.time())
		if rem > 0 then
			local m = math.floor(rem / 60)
			local s = rem % 60
			heatLabel.Text = string.format("2x HEAT %02d:%02d", m, s)
			heatLabel.TextColor3 = Color3.fromRGB(255, 215, 90)
		else
			heatLabel.Text = "1x RATE (Run for 2x)"
			heatLabel.TextColor3 = Color3.fromRGB(185, 200, 222)
		end
	end
end

local function rebuildTabContent()
	if not scrollList then
		return
	end
	clearListChildren(scrollList)

	for tabId, btn in tabButtons do
		btn.BackgroundColor3 = if tabId == activeTab
			then Color3.fromRGB(255, 212, 84)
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
				makeActionButton(card, "EQUIPPED", Color3.fromRGB(95, 235, 135), function() end)
			elseif owned then
				makeActionButton(card, "EQUIP", Color3.fromRGB(125, 210, 255), function()
					Remotes.GetEvent(Remotes.EventNames.RequestEquipLegUpgrade):FireServer(leg.Id)
				end)
			else
				local canAfford = profile.Cash >= leg.Cost
				makeActionButton(
					card,
					"BUY " .. formatCash(leg.Cost),
					if canAfford
						then Color3.fromRGB(255, 212, 82)
						else Color3.fromRGB(110, 118, 135),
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
				makeActionButton(card, "OWNED", Color3.fromRGB(95, 235, 135), function() end)
			else
				local canAfford = profile.Cash >= tool.Cost
				makeActionButton(
					card,
					"BUY " .. formatCash(tool.Cost),
					if canAfford
						then Color3.fromRGB(255, 212, 82)
						else Color3.fromRGB(110, 118, 135),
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
				makeActionButton(card, "EQUIPPED", Color3.fromRGB(95, 235, 135), function() end)
			elseif owned then
				makeActionButton(card, "EQUIP", Color3.fromRGB(125, 210, 255), function()
					Remotes.GetEvent(Remotes.EventNames.RequestEquipTrail):FireServer(trail.Id)
				end)
			else
				local canAfford = profile.Cash >= trail.Cost
				makeActionButton(
					card,
					"BUY " .. formatCash(trail.Cost),
					if canAfford
						then Color3.fromRGB(255, 212, 82)
						else Color3.fromRGB(110, 118, 135),
					function()
						Remotes.GetEvent(Remotes.EventNames.RequestBuyGear):FireServer({
							Kind = "Trail",
							ItemId = trail.Id,
						})
					end
				)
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
				if discovered then "DISCOVERED" else "UNDISCOVERED",
				if discovered then Color3.fromRGB(95, 235, 135) else Color3.fromRGB(85, 92, 112),
				function() end
			)
		end
	elseif activeTab == "Home" then
		local cashCard = makeRowCard(scrollList, 76, Color3.fromRGB(255, 215, 90))
		addCardText(
			cashCard,
			"SAFE CASH COLLECTOR: " .. formatCash(profile.StoredCollectorCash),
			string.format(
				"Pets: %d/%d · Extractions: %d · 100%% Protected Plot",
				#profile.Pets,
				GameConfig.MaxPetsPerPlot,
				profile.TotalExtractions
			),
			Color3.fromRGB(255, 220, 100)
		)
		makeActionButton(cashCard, "COLLECT", Color3.fromRGB(95, 235, 135), function()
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
						then "Ready to hatch into your Safe Pet Enclosure!"
						else string.format("Hatching... %ds remaining", rem),
					Color3.fromRGB(145, 240, 210)
				)
				makeActionButton(
					card,
					if rem <= 0 then "HATCH!" else string.format("%ds", rem),
					if rem <= 0 then Color3.fromRGB(95, 245, 135) else Color3.fromRGB(95, 106, 128),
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
				makeActionButton(card, "PLACE EGG", Color3.fromRGB(125, 210, 255), function()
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

	-- Compact Safe Home Cash + 2x Heat Pill + Quick Menu Button (Top-Left)
	local hudPill = Instance.new("Frame")
	hudPill.Name = "SafeHomePill"
	hudPill.Size = UDim2.fromOffset(230, 62)
	hudPill.Position = UDim2.fromOffset(14, 14)
	hudPill.BackgroundColor3 = Color3.fromRGB(20, 26, 40)
	hudPill.BackgroundTransparency = 0.12
	hudPill.BorderSizePixel = 0
	hudPill.Parent = gui

	local pillCorner = Instance.new("UICorner")
	pillCorner.CornerRadius = UDim.new(0, 12)
	pillCorner.Parent = hudPill

	local pillStroke = Instance.new("UIStroke")
	pillStroke.Color = Color3.fromRGB(255, 215, 100)
	pillStroke.Thickness = 2
	pillStroke.Parent = hudPill

	local cLbl = Instance.new("TextLabel")
	cLbl.Size = UDim2.new(1, -92, 0, 30)
	cLbl.Position = UDim2.fromOffset(12, 4)
	cLbl.BackgroundTransparency = 1
	cLbl.Font = Enum.Font.FredokaOne
	cLbl.Text = "$100"
	cLbl.TextColor3 = Color3.fromRGB(255, 220, 88)
	cLbl.TextXAlignment = Enum.TextXAlignment.Left
	cLbl.TextScaled = true
	cLbl.Parent = hudPill
	cashLabel = cLbl

	local hLbl = Instance.new("TextLabel")
	hLbl.Size = UDim2.new(1, -92, 0, 20)
	hLbl.Position = UDim2.fromOffset(12, 36)
	hLbl.BackgroundTransparency = 1
	hLbl.Font = Enum.Font.GothamBold
	hLbl.Text = "1x RATE (Run for 2x)"
	hLbl.TextColor3 = Color3.fromRGB(185, 200, 222)
	hLbl.TextXAlignment = Enum.TextXAlignment.Left
	hLbl.TextScaled = true
	hLbl.Parent = hudPill
	heatLabel = hLbl

	local openBtn = Instance.new("TextButton")
	openBtn.Name = "OpenLobbyMenuBtn"
	openBtn.Size = UDim2.fromOffset(72, 42)
	openBtn.AnchorPoint = Vector2.new(1, 0.5)
	openBtn.Position = UDim2.new(1, -10, 0.5, 0)
	openBtn.BackgroundColor3 = Color3.fromRGB(132, 236, 198)
	openBtn.BorderSizePixel = 0
	openBtn.Font = Enum.Font.FredokaOne
	openBtn.Text = "HOME"
	openBtn.TextColor3 = Color3.fromRGB(18, 24, 36)
	openBtn.TextScaled = true
	openBtn.Parent = hudPill

	local openCorner = Instance.new("UICorner")
	openCorner.CornerRadius = UDim.new(0, 8)
	openCorner.Parent = openBtn

	janitor:Add(openBtn.MouseButton1Click:Connect(function()
		setModalOpen(not isModalOpen, "Home")
	end))

	-- Top Center Toast Banner (Extraction celebration / NoCamp relocate notice)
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

	-- Main Modal Frame (Shops, Egg Index, Safe Home)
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
	mCorner.CornerRadius = UDim.new(0, 14)
	mCorner.Parent = modal

	local mStroke = Instance.new("UIStroke")
	mStroke.Color = Color3.fromRGB(255, 215, 100)
	mStroke.Thickness = 2.5
	mStroke.Parent = modal

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -60, 0, 38)
	header.Position = UDim2.fromOffset(16, 10)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.FredokaOne
	header.Text = "PUPUPOMPPU — SAFE HOME & SHOPS"
	header.TextColor3 = Color3.fromRGB(255, 220, 96)
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.TextScaled = true
	header.Parent = modal

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(36, 36)
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -12, 0, 10)
	closeBtn.BackgroundColor3 = Color3.fromRGB(235, 78, 86)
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

	-- Tab Bar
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
		{ Id = "Legs", Label = "BUNNY LEGS" },
		{ Id = "Gear", Label = "GEAR & TRAILS" },
		{ Id = "Index", Label = "EGG INDEX" },
		{ Id = "Home", Label = "SAFE HOME" },
	}
	for _, t in tabs do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0.25, -6, 1, 0)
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

	-- Scrollable Content Area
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
			local payload = raw :: ExtractionResultPayload
			if payload.Success and payload.Rarity then
				local def = EggConfig.GetByRarity(payload.Rarity)
				local eggName = if def then def.DisplayName else payload.Rarity
				local dest = if payload.PlacedInIncubator then "Incubator" else "Bag"
				showBanner(
					string.format("EXTRACTED %s → %s! (2x HEAT ACTIVE)", eggName, dest),
					if def then def.BeaconColor else Color3.fromRGB(255, 215, 100)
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

	-- Fetch initial state snapshot cleanly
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

	-- 1 Hz lightweight timer refresh for 2x Heat countdown & open Home tab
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
