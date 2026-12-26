--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local PatrikQuests = require(DataFolder:WaitForChild("PatrikQuests") :: ModuleScript)

export type PatrikQuestClientState = {
	HeldCount: number,
	TotalCollected: number,
	GoldenCollected: number,
	Progress: { [string]: number },
	Claimed: { [string]: boolean },
}

export type PatrikQuestCallbacks = {
	OnTurnIn: () -> (),
	OnClaimQuest: (questId: string) -> (),
	OnClose: (() -> ())?,
}

export type PatrikQuestViewInstance = {
	Open: (self: PatrikQuestViewInstance, state: PatrikQuestClientState) -> (),
	Close: (self: PatrikQuestViewInstance) -> (),
	Toggle: (self: PatrikQuestViewInstance, state: PatrikQuestClientState) -> (),
	IsOpen: (self: PatrikQuestViewInstance) -> boolean,
	Render: (self: PatrikQuestViewInstance, state: PatrikQuestClientState) -> (),
	Destroy: (self: PatrikQuestViewInstance) -> (),
}

type QuestRowWidgets = {
	Def: PatrikQuests.PatrikQuestDef,
	Fill: Frame,
	ProgressLabel: TextLabel,
	ClaimButton: TextButton,
	ClaimStroke: UIStroke,
}

type ViewInternal = PatrikQuestViewInstance & {
	_backdrop: Frame,
	_heldLabel: TextLabel,
	_statsLabel: TextLabel,
	_turnInButton: TextButton,
	_turnInStroke: UIStroke,
	_rows: { QuestRowWidgets },
	_callbacks: PatrikQuestCallbacks,
	_connections: { RBXScriptConnection },
	_destroyed: boolean,
}

local PatrikQuestView = {}
PatrikQuestView.__index = PatrikQuestView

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

function PatrikQuestView.new(
	parent: Instance,
	callbacks: PatrikQuestCallbacks
): PatrikQuestViewInstance
	local connections: { RBXScriptConnection } = {}

	local existing = parent:FindFirstChild("PatrikQuestsModal")
	if existing then
		existing:Destroy()
	end

	local backdrop = Instance.new("Frame")
	backdrop.Name = "PatrikQuestsModal"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(8, 10, 18)
	backdrop.BackgroundTransparency = 0.44
	backdrop.BorderSizePixel = 0
	backdrop.Visible = false
	backdrop.ZIndex = 41
	backdrop.Parent = parent

	local panel = Instance.new("Frame")
	panel.Name = "PatrikPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(640, 488)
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
	title.Size = UDim2.new(1, -48, 1, 0)
	title.BackgroundTransparency = 1
	title.Font = UIConfig.Fonts.Title
	title.Text = "PATRIK & KAPUSTOCHKA"
	title.TextColor3 = UIConfig.Colors.AccentGreen
	title.TextSize = 24
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 43
	title.Parent = header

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

	-- Kapustochka Offering Hero Card
	local offerCard = Instance.new("Frame")
	offerCard.Name = "KapustochkaOfferCard"
	offerCard.Position = UDim2.fromOffset(18, 58)
	offerCard.Size = UDim2.new(1, -36, 0, 82)
	offerCard.BackgroundColor3 = Color3.fromRGB(20, 44, 34)
	offerCard.BorderSizePixel = 0
	offerCard.ZIndex = 43
	offerCard.Parent = panel
	createCorner(offerCard, UIConfig.CornerRadius.Medium)
	createStroke(offerCard, UIConfig.Colors.AccentGreen, UIConfig.StrokeThickness.Medium)

	local heldLabel = Instance.new("TextLabel")
	heldLabel.Name = "HeldCount"
	heldLabel.Position = UDim2.fromOffset(16, 10)
	heldLabel.Size = UDim2.new(1, -230, 0, 26)
	heldLabel.BackgroundTransparency = 1
	heldLabel.Font = UIConfig.Fonts.Title
	heldLabel.Text = "HELD KAPUSTOCHKA: 0"
	heldLabel.TextColor3 = UIConfig.Colors.AccentGold
	heldLabel.TextSize = 20
	heldLabel.TextXAlignment = Enum.TextXAlignment.Left
	heldLabel.ZIndex = 44
	heldLabel.Parent = offerCard

	local statsLabel = Instance.new("TextLabel")
	statsLabel.Name = "StatsSummary"
	statsLabel.Position = UDim2.fromOffset(16, 38)
	statsLabel.Size = UDim2.new(1, -230, 0, 34)
	statsLabel.BackgroundTransparency = 1
	statsLabel.Font = UIConfig.Fonts.Body
	statsLabel.Text = "Total: 0  •  Golden: 0\nStand near Patrik to offer cabbages for Coins."
	statsLabel.TextColor3 = UIConfig.Colors.TextSecondary
	statsLabel.TextSize = 12
	statsLabel.TextWrapped = true
	statsLabel.TextXAlignment = Enum.TextXAlignment.Left
	statsLabel.TextYAlignment = Enum.TextYAlignment.Top
	statsLabel.ZIndex = 44
	statsLabel.Parent = offerCard

	local turnInBtn = Instance.new("TextButton")
	turnInBtn.Name = "OfferButton"
	turnInBtn.AnchorPoint = Vector2.new(1, 0.5)
	turnInBtn.Position = UDim2.new(1, -14, 0.5, 0)
	turnInBtn.Size = UDim2.fromOffset(196, 48)
	turnInBtn.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	turnInBtn.Font = UIConfig.Fonts.Heading
	turnInBtn.Text = "NO KAPUSTOCHKA"
	turnInBtn.TextColor3 = UIConfig.Colors.TextMuted
	turnInBtn.TextSize = 13
	turnInBtn.ZIndex = 44
	turnInBtn.Parent = offerCard
	createCorner(turnInBtn, UIConfig.CornerRadius.Medium)
	local turnInStroke =
		createStroke(turnInBtn, UIConfig.Colors.PanelStroke, UIConfig.StrokeThickness.Medium)

	-- Patrik Quests List
	local listHeader = Instance.new("TextLabel")
	listHeader.Name = "QuestsHeader"
	listHeader.Position = UDim2.fromOffset(18, 150)
	listHeader.Size = UDim2.new(1, -36, 0, 20)
	listHeader.BackgroundTransparency = 1
	listHeader.Font = UIConfig.Fonts.Heading
	listHeader.Text = 'PATRIK QUESTS  •  "*blank stare* Bring kapustochka."'
	listHeader.TextColor3 = UIConfig.Colors.TextSecondary
	listHeader.TextSize = 12
	listHeader.TextXAlignment = Enum.TextXAlignment.Left
	listHeader.ZIndex = 43
	listHeader.Parent = panel

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "QuestsScroll"
	scroll.Position = UDim2.fromOffset(18, 176)
	scroll.Size = UDim2.new(1, -36, 1, -192)
	scroll.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	scroll.BackgroundTransparency = 0.24
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = UIConfig.Colors.AccentGreen
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ZIndex = 43
	scroll.Parent = panel
	createCorner(scroll, UIConfig.CornerRadius.Medium)

	local listLayout = Instance.new("UIListLayout")
	listLayout.FillDirection = Enum.FillDirection.Vertical
	listLayout.Padding = UDim.new(0, 8)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = scroll

	local listPad = Instance.new("UIPadding")
	listPad.PaddingTop = UDim.new(0, 8)
	listPad.PaddingBottom = UDim.new(0, 8)
	listPad.PaddingLeft = UDim.new(0, 8)
	listPad.PaddingRight = UDim.new(0, 10)
	listPad.Parent = scroll

	local rows: { QuestRowWidgets } = {}
	for index, def in PatrikQuests.List do
		local row = Instance.new("Frame")
		row.Name = "PatrikQuest_" .. def.Id
		row.LayoutOrder = index
		row.Size = UDim2.new(1, 0, 0, 84)
		row.BackgroundColor3 = UIConfig.Colors.PanelBgLight
		row.BackgroundTransparency = 0.06
		row.BorderSizePixel = 0
		row.ZIndex = 44
		row.Parent = scroll
		createCorner(row, UIConfig.CornerRadius.Medium)
		createStroke(row, UIConfig.Colors.PanelStroke, UIConfig.StrokeThickness.Thin)

		local qTitle = Instance.new("TextLabel")
		qTitle.Position = UDim2.fromOffset(14, 7)
		qTitle.Size = UDim2.new(1, -156, 0, 22)
		qTitle.BackgroundTransparency = 1
		qTitle.Font = UIConfig.Fonts.Heading
		qTitle.Text = string.format(
			"%s  [%s]  •  +%s C",
			def.Title,
			def.WorldId,
			formatNumber(def.RewardCoins)
		)
		qTitle.TextColor3 = UIConfig.Colors.TextPrimary
		qTitle.TextSize = 14
		qTitle.TextXAlignment = Enum.TextXAlignment.Left
		qTitle.ZIndex = 45
		qTitle.Parent = row

		local qQuote = Instance.new("TextLabel")
		qQuote.Position = UDim2.fromOffset(14, 29)
		qQuote.Size = UDim2.new(1, -156, 0, 18)
		qQuote.BackgroundTransparency = 1
		qQuote.Font = UIConfig.Fonts.Body
		qQuote.Text = string.format('Patrik: "%s"', def.GiveLine)
		qQuote.TextColor3 = UIConfig.Colors.TextSecondary
		qQuote.TextSize = 12
		qQuote.TextTruncate = Enum.TextTruncate.AtEnd
		qQuote.TextXAlignment = Enum.TextXAlignment.Left
		qQuote.ZIndex = 45
		qQuote.Parent = row

		local barBg = Instance.new("Frame")
		barBg.Position = UDim2.fromOffset(14, 54)
		barBg.Size = UDim2.new(1, -162, 0, 20)
		barBg.BackgroundColor3 = UIConfig.Colors.PanelBgDark
		barBg.BorderSizePixel = 0
		barBg.ZIndex = 45
		barBg.Parent = row
		createCorner(barBg, UDim.new(0, 7))

		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = UIConfig.Colors.AccentGreen
		fill.BorderSizePixel = 0
		fill.ZIndex = 46
		fill.Parent = barBg
		createCorner(fill, UDim.new(0, 7))

		local progLbl = Instance.new("TextLabel")
		progLbl.Size = UDim2.fromScale(1, 1)
		progLbl.BackgroundTransparency = 1
		progLbl.Font = UIConfig.Fonts.Mono
		progLbl.Text = string.format("0 / %d", def.GoalCount)
		progLbl.TextColor3 = UIConfig.Colors.TextPrimary
		progLbl.TextSize = 12
		progLbl.ZIndex = 47
		progLbl.Parent = barBg

		local claimBtn = Instance.new("TextButton")
		claimBtn.Name = "ClaimButton"
		claimBtn.AnchorPoint = Vector2.new(1, 0.5)
		claimBtn.Position = UDim2.new(1, -12, 0.5, 0)
		claimBtn.Size = UDim2.fromOffset(126, 44)
		claimBtn.BackgroundColor3 = UIConfig.Colors.PanelBgDark
		claimBtn.Font = UIConfig.Fonts.Heading
		claimBtn.Text = "IN PROGRESS"
		claimBtn.TextColor3 = UIConfig.Colors.TextMuted
		claimBtn.TextSize = 13
		claimBtn.ZIndex = 45
		claimBtn.Parent = row
		createCorner(claimBtn, UIConfig.CornerRadius.Small)
		local claimStroke =
			createStroke(claimBtn, UIConfig.Colors.PanelStroke, UIConfig.StrokeThickness.Thin)

		local questId = def.Id
		table.insert(
			connections,
			claimBtn.Activated:Connect(function()
				callbacks.OnClaimQuest(questId)
			end)
		)

		table.insert(rows, {
			Def = def,
			Fill = fill,
			ProgressLabel = progLbl,
			ClaimButton = claimBtn,
			ClaimStroke = claimStroke,
		})
	end

	local self: ViewInternal = setmetatable({
		_backdrop = backdrop,
		_heldLabel = heldLabel,
		_statsLabel = statsLabel,
		_turnInButton = turnInBtn,
		_turnInStroke = turnInStroke,
		_rows = rows,
		_callbacks = callbacks,
		_connections = connections,
		_destroyed = false,
	}, PatrikQuestView) :: any

	table.insert(
		connections,
		closeBtn.Activated:Connect(function()
			PatrikQuestView.Close(self)
		end)
	)
	table.insert(
		connections,
		turnInBtn.Activated:Connect(function()
			callbacks.OnTurnIn()
		end)
	)

	return self
end

function PatrikQuestView.Render(self: PatrikQuestViewInstance, state: PatrikQuestClientState)
	local internal = self :: ViewInternal
	if internal._destroyed then
		return
	end

	local held = math.max(0, math.floor(state.HeldCount))
	internal._heldLabel.Text = string.format("HELD KAPUSTOCHKA: %d", held)
	internal._statsLabel.Text = string.format(
		"Total Collected: %d  •  Golden: %d\nStand near Patrik to offer cabbages for Coins.",
		math.max(0, math.floor(state.TotalCollected)),
		math.max(0, math.floor(state.GoldenCollected))
	)

	if held > 0 then
		local baseCoins = held * PatrikQuests.CoinsPerTurnInKapustochka
		internal._turnInButton.Active = true
		internal._turnInButton.AutoButtonColor = true
		internal._turnInButton.BackgroundColor3 = Color3.fromRGB(28, 138, 76)
		internal._turnInButton.Text =
			string.format("OFFER (%d)\n+%s C+", held, formatNumber(baseCoins))
		internal._turnInButton.TextColor3 = Color3.fromRGB(255, 255, 255)
		internal._turnInStroke.Color = UIConfig.Colors.AccentGreen
	else
		internal._turnInButton.Active = false
		internal._turnInButton.AutoButtonColor = false
		internal._turnInButton.BackgroundColor3 = UIConfig.Colors.PanelBgDark
		internal._turnInButton.Text = "NO KAPUSTOCHKA"
		internal._turnInButton.TextColor3 = UIConfig.Colors.TextMuted
		internal._turnInStroke.Color = UIConfig.Colors.PanelStroke
	end

	for _, row in internal._rows do
		local id = row.Def.Id
		local progress = math.clamp(state.Progress[id] or 0, 0, row.Def.GoalCount)
		local claimed = state.Claimed[id] == true
		local ratio = if row.Def.GoalCount > 0 then progress / row.Def.GoalCount else 1

		row.Fill.Size = UDim2.fromScale(ratio, 1)
		row.ProgressLabel.Text = string.format("%d / %d", progress, row.Def.GoalCount)

		if claimed then
			row.ClaimButton.Active = false
			row.ClaimButton.AutoButtonColor = false
			row.ClaimButton.BackgroundColor3 = Color3.fromRGB(28, 68, 54)
			row.ClaimButton.Text = "CLAIMED"
			row.ClaimButton.TextColor3 = UIConfig.Colors.AccentGreen
			row.ClaimStroke.Color = UIConfig.Colors.AccentGreen
		elseif progress >= row.Def.GoalCount then
			row.ClaimButton.Active = true
			row.ClaimButton.AutoButtonColor = true
			row.ClaimButton.BackgroundColor3 = Color3.fromRGB(34, 178, 92)
			row.ClaimButton.Text = "CLAIM!"
			row.ClaimButton.TextColor3 = Color3.fromRGB(255, 255, 255)
			row.ClaimStroke.Color = UIConfig.Colors.AccentGold
		else
			row.ClaimButton.Active = false
			row.ClaimButton.AutoButtonColor = false
			row.ClaimButton.BackgroundColor3 = UIConfig.Colors.PanelBgDark
			row.ClaimButton.Text = "IN PROGRESS"
			row.ClaimButton.TextColor3 = UIConfig.Colors.TextMuted
			row.ClaimStroke.Color = UIConfig.Colors.PanelStroke
		end
	end
end

function PatrikQuestView.Open(self: PatrikQuestViewInstance, state: PatrikQuestClientState)
	local internal = self :: ViewInternal
	if internal._destroyed then
		return
	end
	PatrikQuestView.Render(self, state)
	internal._backdrop.Visible = true
end

function PatrikQuestView.Close(self: PatrikQuestViewInstance)
	local internal = self :: ViewInternal
	if internal._destroyed then
		return
	end
	internal._backdrop.Visible = false
	if internal._callbacks.OnClose then
		internal._callbacks.OnClose()
	end
end

function PatrikQuestView.Toggle(self: PatrikQuestViewInstance, state: PatrikQuestClientState)
	local internal = self :: ViewInternal
	if internal._backdrop.Visible then
		PatrikQuestView.Close(self)
	else
		PatrikQuestView.Open(self, state)
	end
end

function PatrikQuestView.IsOpen(self: PatrikQuestViewInstance): boolean
	local internal = self :: ViewInternal
	return not internal._destroyed and internal._backdrop.Visible
end

function PatrikQuestView.Destroy(self: PatrikQuestViewInstance)
	local internal = self :: ViewInternal
	if internal._destroyed then
		return
	end
	internal._destroyed = true
	for _, conn in internal._connections do
		conn:Disconnect()
	end
	table.clear(internal._connections)
	if internal._backdrop.Parent ~= nil then
		internal._backdrop:Destroy()
	end
end

return table.freeze(PatrikQuestView)
