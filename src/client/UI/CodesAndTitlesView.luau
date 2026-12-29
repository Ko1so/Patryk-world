--!strict

-- 2-Tab Modal UI: Promo Codes Redemption & Unlockable Deadpan Titles / Achievements (100% English)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local TitlesData = require(DataFolder:WaitForChild("TitlesAndAchievements") :: ModuleScript)

export type TitlesStatePayload = {
	EquippedTitle: string,
	EquippedTitleText: string,
	UnlockedTitles: { [string]: boolean },
	Progress: { [string]: number },
	FlawlessStreak: number,
	BestFlawlessStreak: number,
	StageClears: number,
}

export type PromoResultPayload = {
	Success: boolean,
	Code: string,
	Message: string,
	RewardSummary: string?,
	RedeemedCodes: { [string]: boolean }?,
}

export type CodesAndTitlesCallbacks = {
	OnRedeemCode: (code: string) -> (),
	OnEquipTitle: (titleId: string) -> (),
}

export type CodesAndTitlesViewInstance = {
	SetOpen: (self: CodesAndTitlesViewInstance, open: boolean, tab: ("Codes" | "Titles")?) -> (),
	IsOpen: (self: CodesAndTitlesViewInstance) -> boolean,
	UpdateTitles: (self: CodesAndTitlesViewInstance, state: TitlesStatePayload) -> (),
	ShowPromoResult: (self: CodesAndTitlesViewInstance, result: PromoResultPayload) -> (),
	Destroy: (self: CodesAndTitlesViewInstance) -> (),
}

type TitleCardRefs = {
	Def: TitlesData.TitleAchievementDef,
	ProgressText: TextLabel,
	ProgressFill: Frame,
	ActionBtn: TextButton,
}

type ViewInternal = CodesAndTitlesViewInstance & {
	_backdrop: Frame,
	_codesTabBtn: TextButton,
	_titlesTabBtn: TextButton,
	_codesPage: Frame,
	_titlesPage: Frame,
	_codeBox: TextBox,
	_statusLabel: TextLabel,
	_redeemedCountLabel: TextLabel,
	_streakLabel: TextLabel,
	_cards: { [string]: TitleCardRefs },
	_conns: { RBXScriptConnection },
	_activeTab: "Codes" | "Titles",
	_open: boolean,
	_destroyed: boolean,
}

local CodesAndTitlesView = {}
CodesAndTitlesView.__index = CodesAndTitlesView

local function addCorner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function selectTab(internal: ViewInternal, tab: "Codes" | "Titles")
	internal._activeTab = tab
	local isCodes = tab == "Codes"
	internal._codesPage.Visible = isCodes
	internal._titlesPage.Visible = not isCodes
	internal._codesTabBtn.BackgroundColor3 = if isCodes
		then Color3.fromRGB(52, 205, 130)
		else UIConfig.Colors.PanelBgDark
	internal._codesTabBtn.TextColor3 = if isCodes
		then Color3.fromRGB(12, 18, 22)
		else UIConfig.Colors.TextSecondary
	internal._titlesTabBtn.BackgroundColor3 = if not isCodes
		then UIConfig.Colors.AccentGold
		else UIConfig.Colors.PanelBgDark
	internal._titlesTabBtn.TextColor3 = if not isCodes
		then Color3.fromRGB(16, 18, 24)
		else UIConfig.Colors.TextSecondary
end

function CodesAndTitlesView.new(
	parent: Instance,
	callbacks: CodesAndTitlesCallbacks
): CodesAndTitlesViewInstance
	local backdrop = Instance.new("Frame")
	backdrop.Name = "CodesAndTitlesBackdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(6, 8, 14)
	backdrop.BackgroundTransparency = 0.42
	backdrop.BorderSizePixel = 0
	backdrop.Visible = false
	backdrop.ZIndex = 40
	backdrop.Parent = parent

	local modal = Instance.new("Frame")
	modal.Name = "Modal"
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.Size = UDim2.fromOffset(520, 420)
	modal.BackgroundColor3 = UIConfig.Colors.PanelBg
	modal.BorderSizePixel = 0
	modal.ZIndex = 41
	modal.Parent = backdrop
	addCorner(modal, UIConfig.CornerRadius.Large)
	addStroke(modal, Color3.fromRGB(95, 255, 145), 2.2)

	-- Header
	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "HeaderTitle"
	titleLabel.Position = UDim2.fromOffset(18, 12)
	titleLabel.Size = UDim2.new(1, -74, 0, 28)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = UIConfig.Fonts.Title
	titleLabel.Text = "CODES & TITLES"
	titleLabel.TextColor3 = Color3.fromRGB(95, 255, 145)
	titleLabel.TextSize = 22
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.ZIndex = 42
	titleLabel.Parent = modal

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseBtn"
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -12, 0, 10)
	closeBtn.Size = UDim2.fromOffset(34, 34)
	closeBtn.BackgroundColor3 = UIConfig.Colors.AccentRed
	closeBtn.Font = UIConfig.Fonts.Title
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.TextSize = 18
	closeBtn.ZIndex = 43
	closeBtn.Parent = modal
	addCorner(closeBtn, UIConfig.CornerRadius.Small)

	-- Tab row
	local tabBar = Instance.new("Frame")
	tabBar.Name = "TabBar"
	tabBar.Position = UDim2.fromOffset(18, 48)
	tabBar.Size = UDim2.new(1, -36, 0, 34)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 42
	tabBar.Parent = modal

	local codesTabBtn = Instance.new("TextButton")
	codesTabBtn.Name = "CodesTab"
	codesTabBtn.Size = UDim2.new(0.5, -6, 1, 0)
	codesTabBtn.BackgroundColor3 = Color3.fromRGB(52, 205, 130)
	codesTabBtn.Font = UIConfig.Fonts.Heading
	codesTabBtn.Text = "PROMO CODES"
	codesTabBtn.TextColor3 = Color3.fromRGB(12, 18, 22)
	codesTabBtn.TextSize = 14
	codesTabBtn.ZIndex = 43
	codesTabBtn.Parent = tabBar
	addCorner(codesTabBtn, UIConfig.CornerRadius.Small)

	local titlesTabBtn = Instance.new("TextButton")
	titlesTabBtn.Name = "TitlesTab"
	titlesTabBtn.Position = UDim2.new(0.5, 6, 0, 0)
	titlesTabBtn.Size = UDim2.new(0.5, -6, 1, 0)
	titlesTabBtn.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	titlesTabBtn.Font = UIConfig.Fonts.Heading
	titlesTabBtn.Text = "TITLES & ACHIEVEMENTS"
	titlesTabBtn.TextColor3 = UIConfig.Colors.TextSecondary
	titlesTabBtn.TextSize = 14
	titlesTabBtn.ZIndex = 43
	titlesTabBtn.Parent = tabBar
	addCorner(titlesTabBtn, UIConfig.CornerRadius.Small)

	-- =========================================================================
	-- PAGE 1: PROMO CODES
	-- =========================================================================
	local codesPage = Instance.new("Frame")
	codesPage.Name = "CodesPage"
	codesPage.Position = UDim2.fromOffset(18, 94)
	codesPage.Size = UDim2.new(1, -36, 1, -110)
	codesPage.BackgroundTransparency = 1
	codesPage.ZIndex = 42
	codesPage.Parent = modal

	local promptInfo = Instance.new("TextLabel")
	promptInfo.Size = UDim2.new(1, 0, 0, 40)
	promptInfo.BackgroundTransparency = 1
	promptInfo.Font = UIConfig.Fonts.Body
	promptInfo.Text = 'Patrik: "...Enter a code. If it works, take coins."'
	promptInfo.TextColor3 = UIConfig.Colors.TextPrimary
	promptInfo.TextSize = 15
	promptInfo.TextWrapped = true
	promptInfo.ZIndex = 43
	promptInfo.Parent = codesPage

	local codeBox = Instance.new("TextBox")
	codeBox.Name = "CodeInput"
	codeBox.Position = UDim2.fromOffset(0, 54)
	codeBox.Size = UDim2.new(1, -130, 0, 44)
	codeBox.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	codeBox.Font = UIConfig.Fonts.Mono
	codeBox.PlaceholderText = "ENTER CODE (e.g. PATRIK, PHONK)"
	codeBox.PlaceholderColor3 = UIConfig.Colors.TextSecondary
	codeBox.Text = ""
	codeBox.TextColor3 = UIConfig.Colors.TextPrimary
	codeBox.TextSize = 16
	codeBox.ClearTextOnFocus = false
	codeBox.ZIndex = 43
	codeBox.Parent = codesPage
	addCorner(codeBox, UIConfig.CornerRadius.Small)
	addStroke(codeBox, UIConfig.Colors.PanelStroke, 1.5)

	local redeemBtn = Instance.new("TextButton")
	redeemBtn.Name = "RedeemButton"
	redeemBtn.AnchorPoint = Vector2.new(1, 0)
	redeemBtn.Position = UDim2.new(1, 0, 0, 54)
	redeemBtn.Size = UDim2.fromOffset(118, 44)
	redeemBtn.BackgroundColor3 = Color3.fromRGB(52, 205, 130)
	redeemBtn.Font = UIConfig.Fonts.Title
	redeemBtn.Text = "REDEEM"
	redeemBtn.TextColor3 = Color3.fromRGB(10, 18, 14)
	redeemBtn.TextSize = 16
	redeemBtn.ZIndex = 43
	redeemBtn.Parent = codesPage
	addCorner(redeemBtn, UIConfig.CornerRadius.Small)

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Name = "StatusMessage"
	statusLabel.Position = UDim2.fromOffset(0, 112)
	statusLabel.Size = UDim2.new(1, 0, 0, 32)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = UIConfig.Fonts.Heading
	statusLabel.Text = ""
	statusLabel.TextColor3 = Color3.fromRGB(95, 255, 145)
	statusLabel.TextSize = 14
	statusLabel.TextWrapped = true
	statusLabel.ZIndex = 43
	statusLabel.Parent = codesPage

	local hintCard = Instance.new("Frame")
	hintCard.Position = UDim2.fromOffset(0, 162)
	hintCard.Size = UDim2.new(1, 0, 0, 96)
	hintCard.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	hintCard.BorderSizePixel = 0
	hintCard.ZIndex = 43
	hintCard.Parent = codesPage
	addCorner(hintCard, UIConfig.CornerRadius.Medium)
	addStroke(hintCard, UIConfig.Colors.PanelStroke, 1.2)

	local hintText = Instance.new("TextLabel")
	hintText.Position = UDim2.fromOffset(12, 10)
	hintText.Size = UDim2.new(1, -24, 0, 50)
	hintText.BackgroundTransparency = 1
	hintText.Font = UIConfig.Fonts.Body
	hintText.Text = "Launch Codes Hint: Try PATRIK, KAPUSTOCHKA, PHONK, SPEEDRUN4, or MIRROR2026!"
	hintText.TextColor3 = UIConfig.Colors.TextSecondary
	hintText.TextSize = 13
	hintText.TextWrapped = true
	hintText.TextXAlignment = Enum.TextXAlignment.Left
	hintText.ZIndex = 44
	hintText.Parent = hintCard

	local redeemedCountLabel = Instance.new("TextLabel")
	redeemedCountLabel.Position = UDim2.fromOffset(12, 64)
	redeemedCountLabel.Size = UDim2.new(1, -24, 0, 22)
	redeemedCountLabel.BackgroundTransparency = 1
	redeemedCountLabel.Font = UIConfig.Fonts.Mono
	redeemedCountLabel.Text = "Redeemed Codes: 0 / 5"
	redeemedCountLabel.TextColor3 = UIConfig.Colors.AccentGold
	redeemedCountLabel.TextSize = 13
	redeemedCountLabel.TextXAlignment = Enum.TextXAlignment.Left
	redeemedCountLabel.ZIndex = 44
	redeemedCountLabel.Parent = hintCard

	-- =========================================================================
	-- PAGE 2: TITLES & ACHIEVEMENTS
	-- =========================================================================
	local titlesPage = Instance.new("Frame")
	titlesPage.Name = "TitlesPage"
	titlesPage.Position = UDim2.fromOffset(18, 94)
	titlesPage.Size = UDim2.new(1, -36, 1, -110)
	titlesPage.BackgroundTransparency = 1
	titlesPage.Visible = false
	titlesPage.ZIndex = 42
	titlesPage.Parent = modal

	local topStats = Instance.new("Frame")
	topStats.Size = UDim2.new(1, 0, 0, 30)
	topStats.BackgroundTransparency = 1
	topStats.ZIndex = 43
	topStats.Parent = titlesPage

	local streakLabel = Instance.new("TextLabel")
	streakLabel.Size = UDim2.new(1, -112, 1, 0)
	streakLabel.BackgroundTransparency = 1
	streakLabel.Font = UIConfig.Fonts.Heading
	streakLabel.Text = "Flawless Streak: 0 (Best: 0) · Stage Clears: 0"
	streakLabel.TextColor3 = UIConfig.Colors.AccentGold
	streakLabel.TextSize = 13
	streakLabel.TextXAlignment = Enum.TextXAlignment.Left
	streakLabel.ZIndex = 43
	streakLabel.Parent = topStats

	local unequipBtn = Instance.new("TextButton")
	unequipBtn.AnchorPoint = Vector2.new(1, 0)
	unequipBtn.Position = UDim2.fromScale(1, 0)
	unequipBtn.Size = UDim2.fromOffset(104, 28)
	unequipBtn.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	unequipBtn.Font = UIConfig.Fonts.Heading
	unequipBtn.Text = "HIDE TITLE"
	unequipBtn.TextColor3 = UIConfig.Colors.TextSecondary
	unequipBtn.TextSize = 11
	unequipBtn.ZIndex = 44
	unequipBtn.Parent = topStats
	addCorner(unequipBtn, UIConfig.CornerRadius.Small)
	addStroke(unequipBtn, UIConfig.Colors.PanelStroke, 1)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "TitlesList"
	scroll.Position = UDim2.fromOffset(0, 36)
	scroll.Size = UDim2.new(1, 0, 1, -36)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.ZIndex = 43
	scroll.Parent = titlesPage

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	local cards: { [string]: TitleCardRefs } = {}
	local conns: { RBXScriptConnection } = {}
	for idx, def in TitlesData.List do
		local card = Instance.new("Frame")
		card.Name = "TitleCard_" .. def.Id
		card.LayoutOrder = idx
		card.Size = UDim2.new(1, -10, 0, 66)
		card.BackgroundColor3 = UIConfig.Colors.PanelBgDark
		card.BorderSizePixel = 0
		card.ZIndex = 44
		card.Parent = scroll
		addCorner(card, UIConfig.CornerRadius.Small)
		addStroke(card, def.Color, 1.4)

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Position = UDim2.fromOffset(10, 6)
		titleLbl.Size = UDim2.new(1, -124, 0, 20)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = UIConfig.Fonts.Title
		titleLbl.Text = string.format("%s  (+%d Coins)", def.TitleText, def.RewardCoins)
		titleLbl.TextColor3 = def.Color
		titleLbl.TextSize = 14
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.ZIndex = 45
		titleLbl.Parent = card

		local descLbl = Instance.new("TextLabel")
		descLbl.Position = UDim2.fromOffset(10, 26)
		descLbl.Size = UDim2.new(1, -124, 0, 16)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = UIConfig.Fonts.Body
		descLbl.Text = def.Description
		descLbl.TextColor3 = UIConfig.Colors.TextSecondary
		descLbl.TextSize = 11
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.ZIndex = 45
		descLbl.Parent = card

		local barTrack = Instance.new("Frame")
		barTrack.Position = UDim2.fromOffset(10, 46)
		barTrack.Size = UDim2.new(1, -124, 0, 12)
		barTrack.BackgroundColor3 = Color3.fromRGB(16, 18, 28)
		barTrack.BorderSizePixel = 0
		barTrack.ClipsDescendants = true
		barTrack.ZIndex = 45
		barTrack.Parent = card
		addCorner(barTrack, UDim.new(0, 4))

		local barFill = Instance.new("Frame")
		barFill.Size = UDim2.fromScale(0, 1)
		barFill.BackgroundColor3 = def.Color
		barFill.BorderSizePixel = 0
		barFill.ZIndex = 46
		barFill.Parent = barTrack
		addCorner(barFill, UDim.new(0, 4))

		local progText = Instance.new("TextLabel")
		progText.Size = UDim2.fromScale(1, 1)
		progText.BackgroundTransparency = 1
		progText.Font = UIConfig.Fonts.Mono
		progText.Text = string.format("0 / %d", def.GoalCount)
		progText.TextColor3 = Color3.fromRGB(255, 255, 255)
		progText.TextSize = 10
		progText.ZIndex = 47
		progText.Parent = barTrack

		local actionBtn = Instance.new("TextButton")
		actionBtn.AnchorPoint = Vector2.new(1, 0.5)
		actionBtn.Position = UDim2.new(1, -10, 0.5, 0)
		actionBtn.Size = UDim2.fromOffset(96, 34)
		actionBtn.BackgroundColor3 = Color3.fromRGB(48, 54, 70)
		actionBtn.Font = UIConfig.Fonts.Heading
		actionBtn.Text = "LOCKED"
		actionBtn.TextColor3 = UIConfig.Colors.TextSecondary
		actionBtn.TextSize = 12
		actionBtn.ZIndex = 45
		actionBtn.Parent = card
		addCorner(actionBtn, UIConfig.CornerRadius.Small)

		table.insert(
			conns,
			actionBtn.Activated:Connect(function()
				callbacks.OnEquipTitle(def.Id)
			end)
		)

		cards[def.Id] = {
			Def = def,
			ProgressText = progText,
			ProgressFill = barFill,
			ActionBtn = actionBtn,
		}
	end

	local self: ViewInternal = setmetatable({
		_backdrop = backdrop,
		_codesTabBtn = codesTabBtn,
		_titlesTabBtn = titlesTabBtn,
		_codesPage = codesPage,
		_titlesPage = titlesPage,
		_codeBox = codeBox,
		_statusLabel = statusLabel,
		_redeemedCountLabel = redeemedCountLabel,
		_streakLabel = streakLabel,
		_cards = cards,
		_conns = conns,
		_activeTab = "Codes",
		_open = false,
		_destroyed = false,
	}, CodesAndTitlesView) :: any

	table.insert(
		conns,
		closeBtn.Activated:Connect(function()
			self:SetOpen(false)
		end)
	)
	table.insert(
		conns,
		codesTabBtn.Activated:Connect(function()
			selectTab(self, "Codes")
		end)
	)
	table.insert(
		conns,
		titlesTabBtn.Activated:Connect(function()
			selectTab(self, "Titles")
		end)
	)
	table.insert(
		conns,
		redeemBtn.Activated:Connect(function()
			callbacks.OnRedeemCode(codeBox.Text)
		end)
	)
	table.insert(
		conns,
		unequipBtn.Activated:Connect(function()
			callbacks.OnEquipTitle("None")
		end)
	)

	return self
end

function CodesAndTitlesView.SetOpen(
	self: CodesAndTitlesViewInstance,
	open: boolean,
	tab: ("Codes" | "Titles")?
)
	local internal = self :: ViewInternal
	if internal._destroyed then
		return
	end
	internal._open = open
	internal._backdrop.Visible = open
	if open and tab then
		selectTab(internal, tab)
	end
end

function CodesAndTitlesView.IsOpen(self: CodesAndTitlesViewInstance): boolean
	return (self :: ViewInternal)._open
end

function CodesAndTitlesView.UpdateTitles(
	self: CodesAndTitlesViewInstance,
	state: TitlesStatePayload
)
	local internal = self :: ViewInternal
	if internal._destroyed then
		return
	end

	internal._streakLabel.Text = string.format(
		"Flawless Streak: %d (Best: %d) · Stage Clears: %d",
		state.FlawlessStreak or 0,
		state.BestFlawlessStreak or 0,
		state.StageClears or 0
	)

	for id, refs in internal._cards do
		local goal = math.max(1, refs.Def.GoalCount)
		local prog = math.clamp((state.Progress and state.Progress[id]) or 0, 0, goal)
		local unlocked = state.UnlockedTitles ~= nil and state.UnlockedTitles[id] == true
		local equipped = state.EquippedTitle == id

		refs.ProgressFill.Size = UDim2.fromScale(prog / goal, 1)
		refs.ProgressText.Text = string.format("%d / %d", prog, goal)

		if equipped then
			refs.ActionBtn.Text = "EQUIPPED"
			refs.ActionBtn.BackgroundColor3 = UIConfig.Colors.AccentGold
			refs.ActionBtn.TextColor3 = Color3.fromRGB(16, 18, 24)
		elseif unlocked then
			refs.ActionBtn.Text = "EQUIP"
			refs.ActionBtn.BackgroundColor3 = Color3.fromRGB(52, 205, 130)
			refs.ActionBtn.TextColor3 = Color3.fromRGB(10, 18, 14)
		else
			refs.ActionBtn.Text = "LOCKED"
			refs.ActionBtn.BackgroundColor3 = Color3.fromRGB(48, 54, 70)
			refs.ActionBtn.TextColor3 = UIConfig.Colors.TextSecondary
		end
	end
end

function CodesAndTitlesView.ShowPromoResult(
	self: CodesAndTitlesViewInstance,
	result: PromoResultPayload
)
	local internal = self :: ViewInternal
	if internal._destroyed then
		return
	end

	internal._statusLabel.Text = result.Message or ""
	internal._statusLabel.TextColor3 = if result.Success
		then Color3.fromRGB(95, 255, 145)
		else UIConfig.Colors.AccentRed
	if result.Success then
		internal._codeBox.Text = ""
	end

	if typeof(result.RedeemedCodes) == "table" then
		local count = 0
		for _, used in result.RedeemedCodes do
			if used then
				count += 1
			end
		end
		internal._redeemedCountLabel.Text = string.format("Redeemed Codes: %d / 5", count)
	end
end

function CodesAndTitlesView.Destroy(self: CodesAndTitlesViewInstance)
	local internal = self :: ViewInternal
	if internal._destroyed then
		return
	end
	internal._destroyed = true
	for _, conn in internal._conns do
		conn:Disconnect()
	end
	table.clear(internal._conns)
	if internal._backdrop.Parent then
		internal._backdrop:Destroy()
	end
end

return table.freeze(CodesAndTitlesView)
