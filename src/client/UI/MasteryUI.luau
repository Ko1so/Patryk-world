--!strict
-- [M15 DEV 3] Mastery screen (Order = 72.5): the four free mastery trees, Lv 1-50, and their perks.
-- Read-only. MasteryService pushes ProgressionSnapshotSync on every XP gain and on request.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MasteryConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("MasteryConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)
local MonetizationUi = require(script.Parent:WaitForChild("MonetizationUi") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

type PerkRow = { Level: number, Label: TextLabel, Text: string }
type TreeCard = {
	LevelLabel: TextLabel,
	XpLabel: TextLabel,
	XpFill: Frame,
	Perks: { PerkRow },
}
type Progress = { Level: number, XP: number }

local MIN_BODY_HEIGHT = 476
local PERK_TOP = 88
local PERK_HEIGHT = 42

local SOFT = Color3.fromRGB(200, 214, 236)
local LOCKED = Color3.fromRGB(146, 158, 178)

local janitor = Janitor.new()
local modal: MonetizationUi.Modal? = nil
local cards: { [string]: TreeCard } = {}
local progress: { [string]: Progress } = {}

local MasteryUI = {
	Order = 72.5,
}

local function buildCard(parent: Frame, tree: MasteryConfig.MasteryTreeDef): TreeCard
	local column = (tree.Order - 1) % 2
	local row = (tree.Order - 1) // 2
	local card = MonetizationUi.Card(parent, UDim2.new(0.5, -8, 0.5, -8), tree.AccentColor)
	card.Name = tree.Id
	card.Position = UDim2.new(column * 0.5, column * 6 + 2, row * 0.5, row * 6 + 2)

	MonetizationUi.Label(card, {
		Text = tree.DisplayName,
		Size = UDim2.new(1, -110, 0, 26),
		Position = UDim2.fromOffset(12, 6),
		Color = tree.AccentColor,
		AlignX = Enum.TextXAlignment.Left,
	})
	local levelLabel = MonetizationUi.Label(card, {
		Text = "",
		Size = UDim2.fromOffset(88, 26),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 6),
		AlignX = Enum.TextXAlignment.Right,
	})
	MonetizationUi.Label(card, {
		Text = tree.Subtitle,
		Size = UDim2.new(1, -24, 0, 18),
		Position = UDim2.fromOffset(12, 33),
		Color = SOFT,
		AlignX = Enum.TextXAlignment.Left,
		Outline = 1.4,
	})

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(1, -24, 0, 24)
	bar.Position = UDim2.fromOffset(12, 56)
	bar.BackgroundColor3 = Color3.fromRGB(24, 28, 36)
	bar.BorderSizePixel = 0
	bar.ZIndex = 5
	bar.Parent = card
	Theme.AddCorner(bar, 8)
	Theme.AddBorderStroke(bar, Theme.Palette.OutlineBlack, 2.4, 0)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = tree.AccentColor
	fill.BorderSizePixel = 0
	fill.ZIndex = 6
	fill.Parent = bar
	Theme.AddCorner(fill, 8)
	local xpLabel = MonetizationUi.Label(bar, {
		Text = "",
		Size = UDim2.new(1, -12, 1, -4),
		Position = UDim2.fromOffset(6, 2),
		ZIndex = 8,
		Outline = 1.8,
	})

	local perks: { PerkRow } = {}
	for index, milestone in tree.Milestones do
		local text =
			string.format("Lv %d  %s\n%s", milestone.Level, milestone.Title, milestone.Description)
		local label = MonetizationUi.Label(card, {
			Text = text,
			Size = UDim2.new(1, -24, 0, PERK_HEIGHT - 4),
			Position = UDim2.fromOffset(12, PERK_TOP + (index - 1) * PERK_HEIGHT),
			AlignX = Enum.TextXAlignment.Left,
			Outline = 1.4,
		})
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 16
		limit.Parent = label
		perks[index] = { Level = milestone.Level, Label = label, Text = text }
	end
	return { LevelLabel = levelLabel, XpLabel = xpLabel, XpFill = fill, Perks = perks }
end

local function refresh()
	for treeId, card in cards do
		local entry = progress[treeId]
		local level = if entry
			then math.clamp(math.floor(entry.Level), 1, MasteryConfig.MaxLevel)
			else 1
		local needed = MasteryConfig.GetXPToNext(level)
		card.LevelLabel.Text = string.format("Lv %d/%d", level, MasteryConfig.MaxLevel)
		if not entry then
			card.XpLabel.Text = "Loading..."
			card.XpFill.Size = UDim2.fromScale(0, 1)
		elseif needed <= 0 then
			card.XpLabel.Text = "MASTERED"
			card.XpFill.Size = UDim2.fromScale(1, 1)
		else
			card.XpLabel.Text = string.format("%d / %d XP", math.floor(entry.XP), needed)
			card.XpFill.Size = UDim2.fromScale(math.clamp(entry.XP / needed, 0, 1), 1)
		end
		for _, perk in card.Perks do
			local unlocked = entry ~= nil and level >= perk.Level
			perk.Label.Text = (if unlocked then "✓ " else "🔒 ") .. perk.Text
			perk.Label.TextColor3 = if unlocked then Theme.Palette.LimeTop else LOCKED
		end
	end
end

local function onSnapshot(raw: unknown)
	if typeof(raw) ~= "table" then
		return
	end
	local masteries = (raw :: { [string]: any }).Masteries
	if typeof(masteries) ~= "table" then
		return
	end
	for _, treeId in MasteryConfig.Order do
		local entry = masteries[treeId]
		if
			typeof(entry) == "table"
			and typeof(entry.Level) == "number"
			and typeof(entry.XP) == "number"
		then
			progress[treeId] = { Level = entry.Level, XP = entry.XP }
		end
	end
	if modal and modal.IsOpen() then
		refresh()
	end
end

function MasteryUI.Open()
	if modal then
		modal.SetOpen(true)
	end
end

function MasteryUI.Init()
	local created = MonetizationUi.CreateModal(
		"PupuMasteryGui",
		"MASTERIES",
		Vector2.new(820, 570),
		"Purple",
		35,
		MIN_BODY_HEIGHT
	)
	modal = created
	janitor:Add(created.Gui)
	for _, treeId in MasteryConfig.Order do
		cards[treeId] = buildCard(created.Body, MasteryConfig.Trees[treeId])
	end
	created.OnOpenChanged(function(open: boolean)
		if open then
			refresh()
			Remotes.GetEvent(Remotes.EventNames.RequestProgressionSnapshot):FireServer()
		end
	end)
end

function MasteryUI.Start()
	local remote = Remotes.WaitForEvent(Remotes.EventNames.ProgressionSnapshotSync, 10)
	if remote then
		janitor:Add(remote.OnClientEvent:Connect(onSnapshot))
	end
end

function MasteryUI.Cleanup()
	janitor:Cleanup()
	table.clear(cards)
	table.clear(progress)
	modal = nil
end

return table.freeze(MasteryUI)
