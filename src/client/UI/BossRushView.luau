--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local BossesData = require(DataFolder:WaitForChild("Bosses") :: ModuleScript)

export type BossRushCallbacks = {
	OnStartGauntlet: () -> (),
	OnStartSingle: (bossId: string) -> (),
	OnClose: (() -> ())?,
}

export type RushRewardSummary = {
	WavesReached: number,
	PeakMultiplier: number,
	CoinsEarned: number,
	BestWave: number,
}

export type BossRushViewInstance = {
	OpenMenu: (self: BossRushViewInstance, profile: Types.PlayerProfile) -> (),
	CloseMenu: (self: BossRushViewInstance) -> (),
	IsMenuOpen: (self: BossRushViewInstance) -> boolean,
	RenderMenu: (self: BossRushViewInstance, profile: Types.PlayerProfile) -> (),
	UpdateWaveBanner: (
		self: BossRushViewInstance,
		visible: boolean,
		wave: number,
		lootMultiplier: number,
		bossName: string
	) -> (),
	ShowRewards: (self: BossRushViewInstance, summary: RushRewardSummary) -> (),
	CloseRewards: (self: BossRushViewInstance) -> (),
	IsRewardsOpen: (self: BossRushViewInstance) -> boolean,
	Destroy: (self: BossRushViewInstance) -> (),
}

type RushViewInternal = BossRushViewInstance & {
	_menuBackdrop: Frame,
	_bestWaveBadge: TextLabel,
	_gauntletButton: TextButton,
	_gauntletStroke: UIStroke,
	_bossListFrame: ScrollingFrame,
	_waveBanner: Frame,
	_waveTitleLabel: TextLabel,
	_waveMultLabel: TextLabel,
	_waveBossLabel: TextLabel,
	_rewardBackdrop: Frame,
	_rewardWaveValue: TextLabel,
	_rewardMultValue: TextLabel,
	_rewardCoinsValue: TextLabel,
	_rewardBestValue: TextLabel,
	_callbacks: BossRushCallbacks,
	_cardConnections: { RBXScriptConnection },
	_connections: { RBXScriptConnection },
	_destroyed: boolean,
}

local BossRushView = {}
BossRushView.__index = BossRushView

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

local function clearBossCards(internal: RushViewInternal)
	for _, conn in internal._cardConnections do
		conn:Disconnect()
	end
	table.clear(internal._cardConnections)

	for _, child in internal._bossListFrame:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

local function buildBossCard(
	internal: RushViewInternal,
	def: Types.BossDef,
	defeatCount: number,
	layoutOrder: number
)
	local unlocked = defeatCount > 0
	local accent = if unlocked then UIConfig.Colors.AccentPurple else UIConfig.Colors.PanelStroke

	local card = Instance.new("Frame")
	card.Name = "BossCard_" .. def.Id
	card.Size = UDim2.new(1, 0, 0, 70)
	card.BackgroundColor3 = UIConfig.Colors.PanelBgLight
	card.BackgroundTransparency = 0.06
	card.BorderSizePixel = 0
	card.LayoutOrder = layoutOrder
	card.ZIndex = 43
	card.Parent = internal._bossListFrame
	createCorner(card, UIConfig.CornerRadius.Medium)
	createStroke(card, accent, UIConfig.StrokeThickness.Thin)

	local title = Instance.new("TextLabel")
	title.Name = "BossTitle"
	title.Position = UDim2.fromOffset(14, 8)
	title.Size = UDim2.new(1, -172, 0, 22)
	title.BackgroundTransparency = 1
	title.Font = UIConfig.Fonts.Heading
	title.Text = string.format("%s (%s)", def.DisplayName, def.WorldId)
	title.TextColor3 = if unlocked then UIConfig.Colors.TextPrimary else UIConfig.Colors.TextMuted
	title.TextSize = 15
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 44
	title.Parent = card

	local info = Instance.new("TextLabel")
	info.Name = "BossStats"
	info.Position = UDim2.fromOffset(14, 34)
	info.Size = UDim2.new(1, -172, 0, 22)
	info.BackgroundTransparency = 1
	info.Font = UIConfig.Fonts.Body
	info.Text = string.format(
		"HP: %s  •  Palkinto: %s C  •  Kaadettu: %dx",
		formatNumber(def.MaxHp),
		formatNumber(def.CoinReward),
		defeatCount
	)
	info.TextColor3 = if unlocked then UIConfig.Colors.AccentCyan else UIConfig.Colors.TextMuted
	info.TextSize = 12
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.ZIndex = 44
	info.Parent = card

	local btn = Instance.new("TextButton")
	btn.Name = "FarmButton"
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, -12, 0.5, 0)
	btn.Size = UDim2.fromOffset(146, 40)
	btn.BackgroundColor3 = if unlocked
		then Color3.fromRGB(48, 28, 72)
		else UIConfig.Colors.PanelBgDark
	btn.AutoButtonColor = unlocked
	btn.Active = unlocked
	btn.Font = UIConfig.Fonts.Heading
	btn.Text = if unlocked then "FARMAA (1.15x)" else "LUKITTU"
	btn.TextColor3 = if unlocked then UIConfig.Colors.AccentGold else UIConfig.Colors.TextMuted
	btn.TextSize = 13
	btn.ZIndex = 44
	btn.Parent = card
	createCorner(btn, UIConfig.CornerRadius.Small)
	createStroke(
		btn,
		if unlocked then UIConfig.Colors.AccentPurple else UIConfig.Colors.PanelStroke,
		UIConfig.StrokeThickness.Thin
	)

	if unlocked then
		local bossId = def.Id
		table.insert(
			internal._cardConnections,
			btn.Activated:Connect(function()
				internal._callbacks.OnStartSingle(bossId)
			end)
		)
	end
end

function BossRushView.new(parent: Instance, callbacks: BossRushCallbacks): BossRushViewInstance
	-- 1) Boss Rush Selection Menu Modal
	local menuBackdrop = Instance.new("Frame")
	menuBackdrop.Name = "BossRushMenuModal"
	menuBackdrop.Size = UDim2.fromScale(1, 1)
	menuBackdrop.BackgroundColor3 = Color3.fromRGB(8, 10, 18)
	menuBackdrop.BackgroundTransparency = 0.45
	menuBackdrop.BorderSizePixel = 0
	menuBackdrop.Visible = false
	menuBackdrop.ZIndex = 40
	menuBackdrop.Parent = parent

	local panel = Instance.new("Frame")
	panel.Name = "BossRushPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(620, 440)
	panel.BackgroundColor3 = UIConfig.Colors.PanelBg
	panel.BackgroundTransparency = 0.04
	panel.BorderSizePixel = 0
	panel.ZIndex = 41
	panel.Parent = menuBackdrop
	createCorner(panel, UIConfig.CornerRadius.Large)
	createStroke(panel, UIConfig.Colors.AccentPurple, UIConfig.StrokeThickness.Medium)

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Position = UDim2.fromOffset(18, 14)
	header.Size = UDim2.new(1, -36, 0, 36)
	header.BackgroundTransparency = 1
	header.ZIndex = 42
	header.Parent = panel

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.fromScale(0.5, 1)
	title.BackgroundTransparency = 1
	title.Font = UIConfig.Fonts.Title
	title.Text = "BOSS RUSH"
	title.TextColor3 = UIConfig.Colors.AccentPurple
	title.TextSize = 26
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 42
	title.Parent = header

	local bestWaveBadge = Instance.new("TextLabel")
	bestWaveBadge.Name = "BestWaveBadge"
	bestWaveBadge.AnchorPoint = Vector2.new(1, 0.5)
	bestWaveBadge.Position = UDim2.new(1, -46, 0.5, 0)
	bestWaveBadge.Size = UDim2.fromOffset(168, 30)
	bestWaveBadge.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	bestWaveBadge.Font = UIConfig.Fonts.Heading
	bestWaveBadge.Text = "ENNÄTYS: AALTO 0"
	bestWaveBadge.TextColor3 = UIConfig.Colors.AccentGold
	bestWaveBadge.TextSize = 13
	bestWaveBadge.ZIndex = 42
	bestWaveBadge.Parent = header
	createCorner(bestWaveBadge, UIConfig.CornerRadius.Small)
	createStroke(bestWaveBadge, UIConfig.Colors.AccentGold, UIConfig.StrokeThickness.Thin)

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

	-- Gauntlet Mode Hero Card
	local gauntletCard = Instance.new("Frame")
	gauntletCard.Name = "GauntletCard"
	gauntletCard.Position = UDim2.fromOffset(18, 60)
	gauntletCard.Size = UDim2.new(1, -36, 0, 96)
	gauntletCard.BackgroundColor3 = Color3.fromRGB(36, 24, 56)
	gauntletCard.BorderSizePixel = 0
	gauntletCard.ZIndex = 42
	gauntletCard.Parent = panel
	createCorner(gauntletCard, UIConfig.CornerRadius.Medium)
	createStroke(gauntletCard, UIConfig.Colors.AccentGold, UIConfig.StrokeThickness.Medium)

	local gTitle = Instance.new("TextLabel")
	gTitle.Name = "GauntletTitle"
	gTitle.Position = UDim2.fromOffset(16, 10)
	gTitle.Size = UDim2.new(1, -200, 0, 24)
	gTitle.BackgroundTransparency = 1
	gTitle.Font = UIConfig.Fonts.Title
	gTitle.Text = "GAUNTLET-PUTKI"
	gTitle.TextColor3 = UIConfig.Colors.AccentGold
	gTitle.TextSize = 20
	gTitle.TextXAlignment = Enum.TextXAlignment.Left
	gTitle.ZIndex = 43
	gTitle.Parent = gauntletCard

	local gDesc = Instance.new("TextLabel")
	gDesc.Name = "GauntletDesc"
	gDesc.Position = UDim2.fromOffset(16, 36)
	gDesc.Size = UDim2.new(1, -200, 0, 48)
	gDesc.BackgroundTransparency = 1
	gDesc.Font = UIConfig.Fonts.Body
	gDesc.Text =
		"Kaikki avatut bossit peräkkäin!\nKasvava loottikerroin: 1.0x → 1.35x → 1.75x → 2.25x → 2.8x"
	gDesc.TextColor3 = UIConfig.Colors.TextSecondary
	gDesc.TextSize = 13
	gDesc.TextWrapped = true
	gDesc.TextXAlignment = Enum.TextXAlignment.Left
	gDesc.TextYAlignment = Enum.TextYAlignment.Top
	gDesc.ZIndex = 43
	gDesc.Parent = gauntletCard

	local gauntletBtn = Instance.new("TextButton")
	gauntletBtn.Name = "StartGauntletButton"
	gauntletBtn.AnchorPoint = Vector2.new(1, 0.5)
	gauntletBtn.Position = UDim2.new(1, -14, 0.5, 0)
	gauntletBtn.Size = UDim2.fromOffset(166, 52)
	gauntletBtn.BackgroundColor3 = Color3.fromRGB(64, 44, 18)
	gauntletBtn.Font = UIConfig.Fonts.Heading
	gauntletBtn.Text = "ALOITA GAUNTLET"
	gauntletBtn.TextColor3 = UIConfig.Colors.AccentGold
	gauntletBtn.TextSize = 14
	gauntletBtn.ZIndex = 43
	gauntletBtn.Parent = gauntletCard
	createCorner(gauntletBtn, UIConfig.CornerRadius.Medium)
	local gauntletStroke =
		createStroke(gauntletBtn, UIConfig.Colors.AccentGold, UIConfig.StrokeThickness.Medium)

	-- Single Boss Farm list
	local sectionLabel = Instance.new("TextLabel")
	sectionLabel.Name = "SingleBossHeader"
	sectionLabel.Position = UDim2.fromOffset(18, 166)
	sectionLabel.Size = UDim2.new(1, -36, 0, 22)
	sectionLabel.BackgroundTransparency = 1
	sectionLabel.Font = UIConfig.Fonts.Heading
	sectionLabel.Text = "YKSITTÄISEN BOSSIN FARMAUS"
	sectionLabel.TextColor3 = UIConfig.Colors.TextSecondary
	sectionLabel.TextSize = 13
	sectionLabel.TextXAlignment = Enum.TextXAlignment.Left
	sectionLabel.ZIndex = 42
	sectionLabel.Parent = panel

	local bossListFrame = Instance.new("ScrollingFrame")
	bossListFrame.Name = "SingleBossList"
	bossListFrame.Position = UDim2.fromOffset(18, 192)
	bossListFrame.Size = UDim2.new(1, -36, 1, -208)
	bossListFrame.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	bossListFrame.BackgroundTransparency = 0.25
	bossListFrame.BorderSizePixel = 0
	bossListFrame.ScrollBarThickness = 6
	bossListFrame.ScrollBarImageColor3 = UIConfig.Colors.AccentPurple
	bossListFrame.CanvasSize = UDim2.fromOffset(0, 0)
	bossListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	bossListFrame.ZIndex = 42
	bossListFrame.Parent = panel
	createCorner(bossListFrame, UIConfig.CornerRadius.Medium)

	local listLayout = Instance.new("UIListLayout")
	listLayout.FillDirection = Enum.FillDirection.Vertical
	listLayout.Padding = UDim.new(0, 8)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = bossListFrame

	local listPad = Instance.new("UIPadding")
	listPad.PaddingTop = UDim.new(0, 8)
	listPad.PaddingBottom = UDim.new(0, 8)
	listPad.PaddingLeft = UDim.new(0, 8)
	listPad.PaddingRight = UDim.new(0, 10)
	listPad.Parent = bossListFrame

	-- 2) Active Boss Rush Wave & Loot Multiplier Banner (top-right below TopRightCluster, clear of DailyDock)
	local waveBanner = Instance.new("Frame")
	waveBanner.Name = "BossRushWaveBanner"
	waveBanner.AnchorPoint = Vector2.new(1, 0)
	waveBanner.Position = UDim2.new(1, -16, 0, 74)
	waveBanner.Size = UDim2.fromOffset(220, 74)
	waveBanner.BackgroundColor3 = UIConfig.Colors.PanelBg
	waveBanner.BackgroundTransparency = 0.08
	waveBanner.BorderSizePixel = 0
	waveBanner.Visible = false
	waveBanner.ZIndex = 20
	waveBanner.Parent = parent
	createCorner(waveBanner, UIConfig.CornerRadius.Medium)
	createStroke(waveBanner, UIConfig.Colors.AccentPurple, UIConfig.StrokeThickness.Medium)

	local waveTitle = Instance.new("TextLabel")
	waveTitle.Name = "WaveTitle"
	waveTitle.Position = UDim2.fromOffset(12, 6)
	waveTitle.Size = UDim2.new(1, -24, 0, 22)
	waveTitle.BackgroundTransparency = 1
	waveTitle.Font = UIConfig.Fonts.Title
	waveTitle.Text = "AALTO 1"
	waveTitle.TextColor3 = UIConfig.Colors.AccentPurple
	waveTitle.TextSize = 18
	waveTitle.TextXAlignment = Enum.TextXAlignment.Left
	waveTitle.ZIndex = 21
	waveTitle.Parent = waveBanner

	local waveMult = Instance.new("TextLabel")
	waveMult.Name = "LootMultiplier"
	waveMult.Position = UDim2.fromOffset(12, 29)
	waveMult.Size = UDim2.new(1, -24, 0, 18)
	waveMult.BackgroundTransparency = 1
	waveMult.Font = UIConfig.Fonts.Heading
	waveMult.Text = "LOOTTIKERROIN: 1.00x"
	waveMult.TextColor3 = UIConfig.Colors.AccentGold
	waveMult.TextSize = 13
	waveMult.TextXAlignment = Enum.TextXAlignment.Left
	waveMult.ZIndex = 21
	waveMult.Parent = waveBanner

	local waveBoss = Instance.new("TextLabel")
	waveBoss.Name = "CurrentBossName"
	waveBoss.Position = UDim2.fromOffset(12, 49)
	waveBoss.Size = UDim2.new(1, -24, 0, 18)
	waveBoss.BackgroundTransparency = 1
	waveBoss.Font = UIConfig.Fonts.Body
	waveBoss.Text = ""
	waveBoss.TextColor3 = UIConfig.Colors.TextSecondary
	waveBoss.TextSize = 12
	waveBoss.TextXAlignment = Enum.TextXAlignment.Left
	waveBoss.ZIndex = 21
	waveBoss.Parent = waveBanner

	-- 3) End-of-Run Reward Summary Modal
	local rewardBackdrop = Instance.new("Frame")
	rewardBackdrop.Name = "BossRushRewardModal"
	rewardBackdrop.Size = UDim2.fromScale(1, 1)
	rewardBackdrop.BackgroundColor3 = Color3.fromRGB(8, 10, 18)
	rewardBackdrop.BackgroundTransparency = 0.45
	rewardBackdrop.BorderSizePixel = 0
	rewardBackdrop.Visible = false
	rewardBackdrop.ZIndex = 45
	rewardBackdrop.Parent = parent

	local rewardPanel = Instance.new("Frame")
	rewardPanel.Name = "RewardPanel"
	rewardPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	rewardPanel.Position = UDim2.fromScale(0.5, 0.5)
	rewardPanel.Size = UDim2.fromOffset(420, 290)
	rewardPanel.BackgroundColor3 = UIConfig.Colors.PanelBg
	rewardPanel.BackgroundTransparency = 0.04
	rewardPanel.BorderSizePixel = 0
	rewardPanel.ZIndex = 46
	rewardPanel.Parent = rewardBackdrop
	createCorner(rewardPanel, UIConfig.CornerRadius.Large)
	createStroke(rewardPanel, UIConfig.Colors.AccentGold, UIConfig.StrokeThickness.Medium)

	local rTitle = Instance.new("TextLabel")
	rTitle.Name = "RewardTitle"
	rTitle.Position = UDim2.fromOffset(18, 16)
	rTitle.Size = UDim2.new(1, -36, 0, 34)
	rTitle.BackgroundTransparency = 1
	rTitle.Font = UIConfig.Fonts.Title
	rTitle.Text = "BOSS RUSH PALKINNOT"
	rTitle.TextColor3 = UIConfig.Colors.AccentGold
	rTitle.TextSize = 24
	rTitle.ZIndex = 47
	rTitle.Parent = rewardPanel

	local function makeStatRow(name: string, y: number, color: Color3): TextLabel
		local lbl = Instance.new("TextLabel")
		lbl.Name = name
		lbl.Position = UDim2.fromOffset(24, y)
		lbl.Size = UDim2.new(1, -48, 0, 30)
		lbl.BackgroundColor3 = UIConfig.Colors.PanelBgDark
		lbl.Font = UIConfig.Fonts.Heading
		lbl.Text = ""
		lbl.TextColor3 = color
		lbl.TextSize = 15
		lbl.ZIndex = 47
		lbl.Parent = rewardPanel
		createCorner(lbl, UIConfig.CornerRadius.Small)
		return lbl
	end

	local rewardWaveVal = makeStatRow("WavesReached", 64, UIConfig.Colors.TextPrimary)
	local rewardMultVal = makeStatRow("PeakMultiplier", 102, UIConfig.Colors.AccentPurple)
	local rewardCoinsVal = makeStatRow("CoinsEarned", 140, UIConfig.Colors.AccentGold)
	local rewardBestVal = makeStatRow("BestWave", 178, UIConfig.Colors.AccentCyan)

	local rewardCloseBtn = Instance.new("TextButton")
	rewardCloseBtn.Name = "ContinueButton"
	rewardCloseBtn.AnchorPoint = Vector2.new(0.5, 1)
	rewardCloseBtn.Position = UDim2.new(0.5, 0, 1, -18)
	rewardCloseBtn.Size = UDim2.fromOffset(180, 44)
	rewardCloseBtn.BackgroundColor3 = Color3.fromRGB(28, 62, 48)
	rewardCloseBtn.Font = UIConfig.Fonts.Heading
	rewardCloseBtn.Text = "JATKA"
	rewardCloseBtn.TextColor3 = UIConfig.Colors.AccentGreen
	rewardCloseBtn.TextSize = 16
	rewardCloseBtn.ZIndex = 47
	rewardCloseBtn.Parent = rewardPanel
	createCorner(rewardCloseBtn, UIConfig.CornerRadius.Medium)
	createStroke(rewardCloseBtn, UIConfig.Colors.AccentGreen, UIConfig.StrokeThickness.Medium)

	local self: RushViewInternal = setmetatable({
		_menuBackdrop = menuBackdrop,
		_bestWaveBadge = bestWaveBadge,
		_gauntletButton = gauntletBtn,
		_gauntletStroke = gauntletStroke,
		_bossListFrame = bossListFrame,
		_waveBanner = waveBanner,
		_waveTitleLabel = waveTitle,
		_waveMultLabel = waveMult,
		_waveBossLabel = waveBoss,
		_rewardBackdrop = rewardBackdrop,
		_rewardWaveValue = rewardWaveVal,
		_rewardMultValue = rewardMultVal,
		_rewardCoinsValue = rewardCoinsVal,
		_rewardBestValue = rewardBestVal,
		_callbacks = callbacks,
		_cardConnections = {},
		_connections = {},
		_destroyed = false,
	}, BossRushView) :: any

	table.insert(
		self._connections,
		closeBtn.Activated:Connect(function()
			BossRushView.CloseMenu(self)
		end)
	)
	table.insert(
		self._connections,
		gauntletBtn.Activated:Connect(function()
			self._callbacks.OnStartGauntlet()
		end)
	)
	table.insert(
		self._connections,
		rewardCloseBtn.Activated:Connect(function()
			BossRushView.CloseRewards(self)
		end)
	)

	return self
end

function BossRushView.RenderMenu(self: BossRushViewInstance, profile: Types.PlayerProfile)
	local internal = self :: RushViewInternal
	if internal._destroyed then
		return
	end

	internal._bestWaveBadge.Text = string.format("ENNÄTYS: AALTO %d", profile.BestBossRushWave)

	local unlockedCount = 0
	for _, def in BossesData.List do
		if (profile.DefeatedBosses[def.Id] or 0) > 0 then
			unlockedCount += 1
		end
	end

	local gauntletReady = unlockedCount > 0
	internal._gauntletButton.Active = gauntletReady
	internal._gauntletButton.AutoButtonColor = gauntletReady
	if gauntletReady then
		internal._gauntletButton.Text = "ALOITA GAUNTLET"
		internal._gauntletButton.TextColor3 = UIConfig.Colors.AccentGold
		internal._gauntletStroke.Color = UIConfig.Colors.AccentGold
	else
		internal._gauntletButton.Text = "KAADA 1 BOSSI"
		internal._gauntletButton.TextColor3 = UIConfig.Colors.TextMuted
		internal._gauntletStroke.Color = UIConfig.Colors.PanelStroke
	end

	clearBossCards(internal)
	for index, def in BossesData.List do
		local defeats = profile.DefeatedBosses[def.Id] or 0
		buildBossCard(internal, def, defeats, index)
	end
end

function BossRushView.OpenMenu(self: BossRushViewInstance, profile: Types.PlayerProfile)
	local internal = self :: RushViewInternal
	if internal._destroyed then
		return
	end
	BossRushView.RenderMenu(self, profile)
	internal._menuBackdrop.Visible = true
end

function BossRushView.CloseMenu(self: BossRushViewInstance)
	local internal = self :: RushViewInternal
	if internal._destroyed then
		return
	end
	internal._menuBackdrop.Visible = false
	if internal._callbacks.OnClose then
		internal._callbacks.OnClose()
	end
end

function BossRushView.IsMenuOpen(self: BossRushViewInstance): boolean
	local internal = self :: RushViewInternal
	return not internal._destroyed and internal._menuBackdrop.Visible
end

function BossRushView.UpdateWaveBanner(
	self: BossRushViewInstance,
	visible: boolean,
	wave: number,
	lootMultiplier: number,
	bossName: string
)
	local internal = self :: RushViewInternal
	if internal._destroyed then
		return
	end

	internal._waveBanner.Visible = visible
	if not visible then
		return
	end

	internal._waveTitleLabel.Text = string.format("BOSS RUSH • AALTO %d", math.max(1, wave))
	internal._waveMultLabel.Text =
		string.format("LOOTTIKERROIN: %.2fx", math.max(1, lootMultiplier))
	internal._waveBossLabel.Text = bossName
end

function BossRushView.ShowRewards(self: BossRushViewInstance, summary: RushRewardSummary)
	local internal = self :: RushViewInternal
	if internal._destroyed then
		return
	end

	internal._rewardWaveValue.Text =
		string.format("Saavutettu aalto: Aalto %d", math.max(1, summary.WavesReached))
	internal._rewardMultValue.Text =
		string.format("Huippu-loottikerroin: %.2fx", math.max(1, summary.PeakMultiplier))
	internal._rewardCoinsValue.Text =
		string.format("Ansaitut kolikot: +%s C", formatNumber(summary.CoinsEarned))
	internal._rewardBestValue.Text =
		string.format("Ennätysaaltosi: Aalto %d", math.max(summary.BestWave, summary.WavesReached))
	internal._rewardBackdrop.Visible = true
end

function BossRushView.CloseRewards(self: BossRushViewInstance)
	local internal = self :: RushViewInternal
	if internal._destroyed then
		return
	end
	internal._rewardBackdrop.Visible = false
end

function BossRushView.IsRewardsOpen(self: BossRushViewInstance): boolean
	local internal = self :: RushViewInternal
	return not internal._destroyed and internal._rewardBackdrop.Visible
end

function BossRushView.Destroy(self: BossRushViewInstance)
	local internal = self :: RushViewInternal
	if internal._destroyed then
		return
	end
	internal._destroyed = true

	clearBossCards(internal)
	for _, conn in internal._connections do
		conn:Disconnect()
	end
	table.clear(internal._connections)

	if internal._menuBackdrop.Parent ~= nil then
		internal._menuBackdrop:Destroy()
	end
	if internal._waveBanner.Parent ~= nil then
		internal._waveBanner:Destroy()
	end
	if internal._rewardBackdrop.Parent ~= nil then
		internal._rewardBackdrop:Destroy()
	end
end

return table.freeze(BossRushView)
