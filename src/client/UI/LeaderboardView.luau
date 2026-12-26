--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)

export type LeaderboardTab = "W1Best" | "W2Best" | "BossRush"

export type LeaderboardEntry = {
	Rank: number,
	UserId: number,
	DisplayName: string,
	Value: number,
	Formatted: string,
}

export type LeaderboardSnapshot = {
	W1Best: { LeaderboardEntry },
	W2Best: { LeaderboardEntry },
	BossRush: { LeaderboardEntry },
}

export type LeaderboardViewCallbacks = {
	OnSelectTab: (tab: LeaderboardTab) -> (),
	OnRefresh: () -> (),
	OnClose: (() -> ())?,
}

export type LeaderboardViewInstance = {
	Open: (
		self: LeaderboardViewInstance,
		snapshot: LeaderboardSnapshot,
		tab: LeaderboardTab?
	) -> (),
	Close: (self: LeaderboardViewInstance) -> (),
	IsOpen: (self: LeaderboardViewInstance) -> boolean,
	Render: (
		self: LeaderboardViewInstance,
		snapshot: LeaderboardSnapshot,
		tab: LeaderboardTab
	) -> (),
	SetActiveTab: (self: LeaderboardViewInstance, tab: LeaderboardTab) -> (),
	Destroy: (self: LeaderboardViewInstance) -> (),
}

type RowWidgets = {
	Frame: Frame,
	Stroke: UIStroke,
	RankLabel: TextLabel,
	NameLabel: TextLabel,
	ValueLabel: TextLabel,
}

type TabButtonWidgets = {
	Button: TextButton,
	Stroke: UIStroke,
}

type ViewInternal = LeaderboardViewInstance & {
	_backdrop: Frame,
	_tabButtons: { [LeaderboardTab]: TabButtonWidgets },
	_rows: { RowWidgets },
	_emptyLabel: TextLabel,
	_subtitleLabel: TextLabel,
	_activeTab: LeaderboardTab,
	_lastSnapshot: LeaderboardSnapshot,
	_callbacks: LeaderboardViewCallbacks,
	_connections: { RBXScriptConnection },
}

local MAX_ROWS = 10
local localPlayer = Players.LocalPlayer

local TAB_META: { [LeaderboardTab]: { Label: string, ShortTitle: string, Accent: Color3 } } =
	table.freeze({
		W1Best = table.freeze({
			Label = "WORLD 1 SPEEDRUN",
			ShortTitle = "TOP 10 • WORLD 1 SPEEDRUN",
			Accent = UIConfig.Colors.AccentCyan,
		}),
		W2Best = table.freeze({
			Label = "WORLD 2 SPEEDRUN",
			ShortTitle = "TOP 10 • WORLD 2 SPEEDRUN",
			Accent = UIConfig.Colors.AccentPurple,
		}),
		BossRush = table.freeze({
			Label = "BOSS RUSH TOP 10",
			ShortTitle = "TOP 10 • BOSS RUSH AALLOT",
			Accent = UIConfig.Colors.AccentGold,
		}),
	})

local TAB_ORDER: { LeaderboardTab } = { "W1Best", "W2Best", "BossRush" }

local RANK_COLORS: { [number]: Color3 } = {
	[1] = Color3.fromRGB(255, 214, 62),
	[2] = Color3.fromRGB(214, 224, 240),
	[3] = Color3.fromRGB(232, 148, 86),
}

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

local function getEntriesForTab(
	snapshot: LeaderboardSnapshot,
	tab: LeaderboardTab
): { LeaderboardEntry }
	if tab == "W2Best" then
		return snapshot.W2Best
	elseif tab == "BossRush" then
		return snapshot.BossRush
	end
	return snapshot.W1Best
end

local LeaderboardView = {}
LeaderboardView.__index = LeaderboardView

function LeaderboardView.UpdateSurfaceBoard(
	boardPart: BasePart,
	snapshot: LeaderboardSnapshot,
	tab: LeaderboardTab
)
	local surfaceGui = boardPart:FindFirstChild("LeaderboardSurfaceGui")
	if not surfaceGui or not surfaceGui:IsA("SurfaceGui") then
		return
	end
	local container = surfaceGui:FindFirstChild("Container")
	if not container then
		return
	end

	local meta = TAB_META[tab] or TAB_META.W1Best
	local header = container:FindFirstChild("Header")
	if header and header:IsA("TextLabel") then
		header.Text = meta.ShortTitle
		header.TextColor3 = meta.Accent
	end

	local rowsFolder = container:FindFirstChild("Rows")
	if not rowsFolder then
		return
	end

	local entries = getEntriesForTab(snapshot, tab)
	for rank = 1, MAX_ROWS do
		local rowLabel = rowsFolder:FindFirstChild(string.format("Row_%d", rank))
		if rowLabel and rowLabel:IsA("TextLabel") then
			local entry = entries[rank]
			if entry then
				rowLabel.Text = string.format(
					"  #%d   %s   —   %s",
					entry.Rank,
					entry.DisplayName,
					entry.Formatted
				)
				rowLabel.TextColor3 = RANK_COLORS[rank] or Color3.fromRGB(232, 240, 255)
			else
				rowLabel.Text = string.format("  #%d   —   Avoin paikka", rank)
				rowLabel.TextColor3 = Color3.fromRGB(130, 145, 175)
			end
		end
	end
end

function LeaderboardView.new(
	parent: Instance,
	callbacks: LeaderboardViewCallbacks
): LeaderboardViewInstance
	local connections: { RBXScriptConnection } = {}

	local backdrop = Instance.new("Frame")
	backdrop.Name = "LeaderboardModal"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(8, 10, 18)
	backdrop.BackgroundTransparency = 0.42
	backdrop.BorderSizePixel = 0
	backdrop.Visible = false
	backdrop.ZIndex = 42
	backdrop.Parent = parent

	local panel = Instance.new("Frame")
	panel.Name = "LeaderboardPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(640, 490)
	panel.BackgroundColor3 = UIConfig.Colors.PanelBg
	panel.BackgroundTransparency = 0.04
	panel.BorderSizePixel = 0
	panel.ZIndex = 43
	panel.Parent = backdrop
	createCorner(panel, UIConfig.CornerRadius.Large)
	createStroke(panel, UIConfig.Colors.AccentCyan, UIConfig.StrokeThickness.Medium)

	-- Header
	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.Position = UDim2.fromOffset(20, 14)
	titleLabel.Size = UDim2.new(1, -210, 0, 32)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = UIConfig.Fonts.Title
	titleLabel.Text = "TOP 10 LEADERBOARD"
	titleLabel.TextColor3 = UIConfig.Colors.AccentCyan
	titleLabel.TextSize = 26
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.ZIndex = 44
	titleLabel.Parent = panel

	local subtitleLabel = Instance.new("TextLabel")
	subtitleLabel.Name = "Subtitle"
	subtitleLabel.Position = UDim2.fromOffset(20, 44)
	subtitleLabel.Size = UDim2.new(1, -210, 0, 18)
	subtitleLabel.BackgroundTransparency = 1
	subtitleLabel.Font = UIConfig.Fonts.Body
	subtitleLabel.Text = "World 1 Speedrun — nopeimmat juoksuajat"
	subtitleLabel.TextColor3 = UIConfig.Colors.TextSecondary
	subtitleLabel.TextSize = 12
	subtitleLabel.TextXAlignment = Enum.TextXAlignment.Left
	subtitleLabel.ZIndex = 44
	subtitleLabel.Parent = panel

	local refreshBtn = Instance.new("TextButton")
	refreshBtn.Name = "RefreshButton"
	refreshBtn.AnchorPoint = Vector2.new(1, 0)
	refreshBtn.Position = UDim2.new(1, -64, 0, 16)
	refreshBtn.Size = UDim2.fromOffset(92, 34)
	refreshBtn.BackgroundColor3 = UIConfig.Colors.PanelBgLight
	refreshBtn.AutoButtonColor = true
	refreshBtn.Font = UIConfig.Fonts.Heading
	refreshBtn.Text = "PÄIVITÄ"
	refreshBtn.TextColor3 = UIConfig.Colors.AccentCyan
	refreshBtn.TextSize = 13
	refreshBtn.ZIndex = 44
	refreshBtn.Parent = panel
	createCorner(refreshBtn, UIConfig.CornerRadius.Medium)
	createStroke(refreshBtn, UIConfig.Colors.AccentCyan, UIConfig.StrokeThickness.Thin)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseButton"
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -16, 0, 16)
	closeBtn.Size = UDim2.fromOffset(38, 34)
	closeBtn.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	closeBtn.AutoButtonColor = true
	closeBtn.Font = UIConfig.Fonts.Heading
	closeBtn.Text = "X"
	closeBtn.TextColor3 = UIConfig.Colors.AccentRed
	closeBtn.TextSize = 16
	closeBtn.ZIndex = 44
	closeBtn.Parent = panel
	createCorner(closeBtn, UIConfig.CornerRadius.Medium)
	createStroke(closeBtn, UIConfig.Colors.AccentRed, UIConfig.StrokeThickness.Thin)

	-- 3 Tab Buttons
	local tabBar = Instance.new("Frame")
	tabBar.Name = "TabBar"
	tabBar.Position = UDim2.fromOffset(18, 70)
	tabBar.Size = UDim2.new(1, -36, 0, 38)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 44
	tabBar.Parent = panel

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.HorizontalFlex = Enum.UIFlexAlignment.Fill
	tabLayout.Padding = UDim.new(0, 8)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabBar

	local tabButtons: { [LeaderboardTab]: TabButtonWidgets } = {}
	for idx, tabKey in TAB_ORDER do
		local meta = TAB_META[tabKey]
		local btn = Instance.new("TextButton")
		btn.Name = "Tab_" .. tabKey
		btn.LayoutOrder = idx
		btn.Size = UDim2.fromScale(0.32, 1)
		btn.BackgroundColor3 = UIConfig.Colors.PanelBgDark
		btn.AutoButtonColor = true
		btn.Font = UIConfig.Fonts.Heading
		btn.Text = meta.Label
		btn.TextColor3 = UIConfig.Colors.TextSecondary
		btn.TextSize = 12
		btn.ZIndex = 45
		btn.Parent = tabBar
		createCorner(btn, UIConfig.CornerRadius.Medium)
		local stroke = createStroke(btn, UIConfig.Colors.PanelStroke, UIConfig.StrokeThickness.Thin)

		tabButtons[tabKey] = {
			Button = btn,
			Stroke = stroke,
		}
	end

	-- Pre-allocated 10 rows container (zero per-update Instance.new churn)
	local rowsContainer = Instance.new("Frame")
	rowsContainer.Name = "RowsContainer"
	rowsContainer.Position = UDim2.fromOffset(18, 118)
	rowsContainer.Size = UDim2.new(1, -36, 1, -134)
	rowsContainer.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	rowsContainer.BackgroundTransparency = 0.2
	rowsContainer.BorderSizePixel = 0
	rowsContainer.ZIndex = 44
	rowsContainer.Parent = panel
	createCorner(rowsContainer, UIConfig.CornerRadius.Medium)

	local rowsPad = Instance.new("UIPadding")
	rowsPad.PaddingTop = UDim.new(0, 8)
	rowsPad.PaddingBottom = UDim.new(0, 8)
	rowsPad.PaddingLeft = UDim.new(0, 10)
	rowsPad.PaddingRight = UDim.new(0, 10)
	rowsPad.Parent = rowsContainer

	local rowsLayout = Instance.new("UIListLayout")
	rowsLayout.FillDirection = Enum.FillDirection.Vertical
	rowsLayout.Padding = UDim.new(0, 4)
	rowsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowsLayout.Parent = rowsContainer

	local rows: { RowWidgets } = {}
	for rank = 1, MAX_ROWS do
		local row = Instance.new("Frame")
		row.Name = string.format("Row_%d", rank)
		row.LayoutOrder = rank
		row.Size = UDim2.new(1, 0, 0, 30)
		row.BackgroundColor3 = if rank % 2 == 0
			then UIConfig.Colors.PanelBg
			else UIConfig.Colors.PanelBgLight
		row.BackgroundTransparency = 0.22
		row.BorderSizePixel = 0
		row.ZIndex = 45
		row.Parent = rowsContainer
		createCorner(row, UIConfig.CornerRadius.Small)
		local stroke = createStroke(row, UIConfig.Colors.PanelStroke, 1)
		stroke.Transparency = 0.65

		local rankLabel = Instance.new("TextLabel")
		rankLabel.Name = "Rank"
		rankLabel.Position = UDim2.fromOffset(10, 0)
		rankLabel.Size = UDim2.new(0, 44, 1, 0)
		rankLabel.BackgroundTransparency = 1
		rankLabel.Font = UIConfig.Fonts.Title
		rankLabel.Text = string.format("#%d", rank)
		rankLabel.TextColor3 = RANK_COLORS[rank] or UIConfig.Colors.TextSecondary
		rankLabel.TextSize = 15
		rankLabel.TextXAlignment = Enum.TextXAlignment.Left
		rankLabel.ZIndex = 46
		rankLabel.Parent = row

		local nameLabel = Instance.new("TextLabel")
		nameLabel.Name = "DisplayName"
		nameLabel.Position = UDim2.fromOffset(58, 0)
		nameLabel.Size = UDim2.new(1, -190, 1, 0)
		nameLabel.BackgroundTransparency = 1
		nameLabel.Font = UIConfig.Fonts.Heading
		nameLabel.Text = "—"
		nameLabel.TextColor3 = UIConfig.Colors.TextPrimary
		nameLabel.TextSize = 14
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
		nameLabel.ZIndex = 46
		nameLabel.Parent = row

		local valueLabel = Instance.new("TextLabel")
		valueLabel.Name = "Value"
		valueLabel.AnchorPoint = Vector2.new(1, 0)
		valueLabel.Position = UDim2.new(1, -12, 0, 0)
		valueLabel.Size = UDim2.new(0, 120, 1, 0)
		valueLabel.BackgroundTransparency = 1
		valueLabel.Font = UIConfig.Fonts.Mono
		valueLabel.Text = ""
		valueLabel.TextColor3 = UIConfig.Colors.AccentGold
		valueLabel.TextSize = 14
		valueLabel.TextXAlignment = Enum.TextXAlignment.Right
		valueLabel.ZIndex = 46
		valueLabel.Parent = row

		rows[rank] = {
			Frame = row,
			Stroke = stroke,
			RankLabel = rankLabel,
			NameLabel = nameLabel,
			ValueLabel = valueLabel,
		}
	end

	local emptyLabel = Instance.new("TextLabel")
	emptyLabel.Name = "EmptyState"
	emptyLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	emptyLabel.Position = UDim2.fromScale(0.5, 0.5)
	emptyLabel.Size = UDim2.new(1, -40, 0, 48)
	emptyLabel.BackgroundTransparency = 1
	emptyLabel.Font = UIConfig.Fonts.Heading
	emptyLabel.Text = "Ei tuloksia vielä — juokse rata tai Boss Rush ja tee ennätys!"
	emptyLabel.TextColor3 = UIConfig.Colors.TextMuted
	emptyLabel.TextSize = 15
	emptyLabel.TextWrapped = true
	emptyLabel.Visible = false
	emptyLabel.ZIndex = 47
	emptyLabel.Parent = rowsContainer

	local self: ViewInternal = setmetatable({
		_backdrop = backdrop,
		_tabButtons = tabButtons,
		_rows = rows,
		_emptyLabel = emptyLabel,
		_subtitleLabel = subtitleLabel,
		_activeTab = "W1Best" :: LeaderboardTab,
		_lastSnapshot = {
			W1Best = {},
			W2Best = {},
			BossRush = {},
		},
		_callbacks = callbacks,
		_connections = connections,
	}, LeaderboardView) :: any

	for _, tabKey in TAB_ORDER do
		local tb = tabButtons[tabKey]
		table.insert(
			connections,
			tb.Button.Activated:Connect(function()
				self:SetActiveTab(tabKey)
				callbacks.OnSelectTab(tabKey)
			end)
		)
	end

	table.insert(
		connections,
		refreshBtn.Activated:Connect(function()
			callbacks.OnRefresh()
		end)
	)

	table.insert(
		connections,
		closeBtn.Activated:Connect(function()
			self:Close()
		end)
	)

	return self
end

function LeaderboardView.Open(
	self: ViewInternal,
	snapshot: LeaderboardSnapshot,
	tab: LeaderboardTab?
)
	if tab then
		self._activeTab = tab
	end
	self:Render(snapshot, self._activeTab)
	self._backdrop.Visible = true
end

function LeaderboardView.Close(self: ViewInternal)
	if not self._backdrop.Visible then
		return
	end
	self._backdrop.Visible = false
	if self._callbacks.OnClose then
		self._callbacks.OnClose()
	end
end

function LeaderboardView.IsOpen(self: ViewInternal): boolean
	return self._backdrop.Visible
end

function LeaderboardView.SetActiveTab(self: ViewInternal, tab: LeaderboardTab)
	self._activeTab = tab
	self:Render(self._lastSnapshot, tab)
end

function LeaderboardView.Render(
	self: ViewInternal,
	snapshot: LeaderboardSnapshot,
	tab: LeaderboardTab
)
	self._lastSnapshot = snapshot
	self._activeTab = tab

	for _, tabKey in TAB_ORDER do
		local tb = self._tabButtons[tabKey]
		local meta = TAB_META[tabKey]
		local isSelected = tabKey == tab
		if isSelected then
			tb.Button.BackgroundColor3 = UIConfig.Colors.PanelBgLight
			tb.Button.TextColor3 = meta.Accent
			tb.Stroke.Color = meta.Accent
			tb.Stroke.Thickness = UIConfig.StrokeThickness.Medium
		else
			tb.Button.BackgroundColor3 = UIConfig.Colors.PanelBgDark
			tb.Button.TextColor3 = UIConfig.Colors.TextSecondary
			tb.Stroke.Color = UIConfig.Colors.PanelStroke
			tb.Stroke.Thickness = UIConfig.StrokeThickness.Thin
		end
	end

	if tab == "W1Best" then
		self._subtitleLabel.Text = "World 1 Speedrun — nopeimmat juoksuajat"
	elseif tab == "W2Best" then
		self._subtitleLabel.Text = "World 2 Speedrun — nopeimmat juoksuajat"
	else
		self._subtitleLabel.Text = "Boss Rush Top 10 — korkeimmat saavutetut aallot"
	end

	local entries = getEntriesForTab(snapshot, tab)
	local hasAny = #entries > 0
	self._emptyLabel.Visible = not hasAny

	local meta = TAB_META[tab] or TAB_META.W1Best
	for rank = 1, MAX_ROWS do
		local rowWidgets = self._rows[rank]
		local entry = entries[rank]
		if entry then
			local isMe = entry.UserId == localPlayer.UserId
			rowWidgets.Frame.Visible = true
			rowWidgets.RankLabel.Text = string.format("#%d", entry.Rank)
			rowWidgets.RankLabel.TextColor3 = RANK_COLORS[rank] or UIConfig.Colors.TextSecondary
			rowWidgets.NameLabel.Text = if isMe
				then entry.DisplayName .. " (Sinä)"
				else entry.DisplayName
			rowWidgets.NameLabel.TextColor3 = if isMe
				then UIConfig.Colors.AccentCyan
				else UIConfig.Colors.TextPrimary
			rowWidgets.ValueLabel.Text = entry.Formatted
			rowWidgets.ValueLabel.TextColor3 = meta.Accent
			rowWidgets.Stroke.Color = if isMe
				then UIConfig.Colors.AccentCyan
				else UIConfig.Colors.PanelStroke
			rowWidgets.Stroke.Transparency = if isMe then 0.15 else 0.7
		else
			rowWidgets.Frame.Visible = hasAny
			rowWidgets.RankLabel.Text = string.format("#%d", rank)
			rowWidgets.RankLabel.TextColor3 = UIConfig.Colors.TextMuted
			rowWidgets.NameLabel.Text = "—"
			rowWidgets.NameLabel.TextColor3 = UIConfig.Colors.TextMuted
			rowWidgets.ValueLabel.Text = ""
			rowWidgets.Stroke.Color = UIConfig.Colors.PanelStroke
			rowWidgets.Stroke.Transparency = 0.85
		end
	end
end

function LeaderboardView.Destroy(self: ViewInternal)
	for _, conn in self._connections do
		conn:Disconnect()
	end
	table.clear(self._connections)
	self._backdrop:Destroy()
end

return table.freeze(LeaderboardView)
