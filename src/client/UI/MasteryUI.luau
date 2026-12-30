--!strict
-- [M15 DEV 3] M17-04: Mastery (Order = 72.5): the four free mastery trees, Lv 1-50, and their perks.
-- Read-only. MasteryService pushes ProgressionSnapshotSync on every XP gain and on request.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MasteryConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("MasteryConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)
local WindowKit = require(script.Parent:WaitForChild("WindowKit") :: ModuleScript)

type PerkRow = { Level: number, Icon: ImageLabel, Title: TextLabel, Detail: TextLabel }
type TreeCard = {
	Level: TextLabel,
	Bar: UiKit.Bar,
	Perks: { PerkRow },
}
type Progress = { Level: number, XP: number }
type Look = { Icon: string, Tone: Theme.ToneName }

local LOOKS: { [string]: Look } = {
	SkyJumper = { Icon = "Rocket", Tone = "Cyan" },
	EscapeArtist = { Icon = "Flag", Tone = "Lime" },
	EggThief = { Icon = "Hand", Tone = "Orange" },
	MasterBreeder = { Icon = "Evolve", Tone = "Purple" },
}
local GAP = 12
local CARD_WIDTH = 360
local CARD_HEIGHT = 238
local PERK_TOP = 98
local PERK_HEIGHT = 43

local janitor = Janitor.new()
local window: WindowKit.Window? = nil
local cards: { [string]: TreeCard } = {}
local progress: { [string]: Progress } = {}

local MasteryUI = {
	Order = 72.5,
}

local function buildPerk(
	card: Frame,
	index: number,
	milestone: MasteryConfig.MasteryMilestone
): PerkRow
	local top = PERK_TOP + (index - 1) * PERK_HEIGHT
	local icon = Theme.CreateIcon(
		card,
		"Lock",
		UDim2.fromOffset(36, 36),
		UDim2.fromOffset(10, top + 2),
		Vector2.zero,
		6
	)
	local title = UiKit.Text(card, {
		Text = string.format("Lv %d  %s", milestone.Level, milestone.Title),
		Size = UDim2.new(1, -66, 0, 20),
		Position = UDim2.fromOffset(54, top + 1),
		AlignX = Enum.TextXAlignment.Left,
		Max = 17,
	})
	local detail = UiKit.Text(card, {
		Text = milestone.Description,
		Size = UDim2.new(1, -66, 0, 18),
		Position = UDim2.fromOffset(54, top + 21),
		Body = true,
		AlignX = Enum.TextXAlignment.Left,
		Max = 15,
	})
	return { Level = milestone.Level, Icon = icon, Title = title, Detail = detail }
end

local function buildCard(parent: Instance, tree: MasteryConfig.MasteryTreeDef): TreeCard
	local look = LOOKS[tree.Id]
	local card = UiKit.Card(parent, UDim2.fromScale(1, 1))
	card.Name = tree.Id
	card.LayoutOrder = tree.Order
	local gradient = card:FindFirstChildOfClass("UIGradient") :: UIGradient
	gradient.Color = ColorSequence.new(
		tree.AccentColor:Lerp(Theme.Palette.WindowBottom, 0.42),
		tree.AccentColor:Lerp(Theme.Palette.WindowBottom, 0.84)
	)
	Theme.CreateIcon(
		card,
		look.Icon,
		UDim2.fromOffset(72, 72),
		UDim2.fromOffset(2, -4),
		Vector2.zero,
		6
	)
	UiKit.Text(card, {
		Text = tree.DisplayName,
		Size = UDim2.new(1, -186, 0, 30),
		Position = UDim2.fromOffset(78, 7),
		AlignX = Enum.TextXAlignment.Left,
		Max = 26,
	})
	local level = UiKit.Text(card, {
		Text = "",
		Size = UDim2.fromOffset(96, 30),
		Anchor = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 7),
		Color = Theme.Palette.TextGold,
		AlignX = Enum.TextXAlignment.Right,
		Max = 25,
	})
	UiKit.Text(card, {
		Text = tree.Subtitle,
		Size = UDim2.new(1, -92, 0, 18),
		Position = UDim2.fromOffset(78, 38),
		Body = true,
		Color = Theme.Palette.TextSoft,
		AlignX = Enum.TextXAlignment.Left,
		Max = 14,
	})
	local bar = UiKit.Bar(card, UDim2.new(1, -24, 0, 26), UDim2.fromOffset(12, 64), look.Tone, 16)
	local perks: { PerkRow } = {}
	for index, milestone in tree.Milestones do
		perks[index] = buildPerk(card, index, milestone)
	end
	return { Level = level, Bar = bar, Perks = perks }
end

local function refresh()
	for treeId, card in cards do
		local entry = progress[treeId]
		local level = if entry
			then math.clamp(math.floor(entry.Level), 1, MasteryConfig.MaxLevel)
			else 1
		local needed = MasteryConfig.GetXPToNext(level)
		card.Level.Text = "Lv " .. tostring(level)
		if not entry then
			card.Bar.Set(0, "Loading...")
		elseif needed <= 0 then
			card.Bar.Set(1, "MASTERED!")
		else
			card.Bar.Set(entry.XP / needed, string.format("%d / %d XP", entry.XP, needed))
		end
		for _, perk in card.Perks do
			local unlocked = entry ~= nil and level >= perk.Level
			Theme.SetIcon(perk.Icon, if unlocked then "Check" else "Lock")
			perk.Title.TextColor3 = if unlocked
				then Theme.Palette.TextGold
				else Theme.Palette.TextSoft
			perk.Detail.TextColor3 = if unlocked
				then Color3.new(1, 1, 1)
				else Theme.Palette.TextSoft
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
			progress[treeId] = { Level = entry.Level, XP = math.floor(entry.XP) }
		end
	end
	if window and window.IsOpen() then
		refresh()
	end
end

function MasteryUI.Open()
	if window then
		window.SetOpen(true)
	end
end

function MasteryUI.Init()
	local created = WindowKit.Create({
		Name = "PupuMasteryGui",
		Title = "MASTERIES",
		Icon = "Trophy",
		Tone = "Gold",
		Size = Vector2.new(880, 600),
	})
	window = created
	janitor:Add(created.Gui)
	local scroll = UiKit.Scroll(created.Content, UDim2.fromScale(1, 1))
	UiKit.List(scroll, GAP)
	local grid = UiKit.Grid(scroll, CARD_WIDTH, CARD_HEIGHT, GAP, 1)
	for _, treeId in MasteryConfig.Order do
		cards[treeId] = buildCard(grid, MasteryConfig.Trees[treeId])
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
	window = nil
end

return table.freeze(MasteryUI)
