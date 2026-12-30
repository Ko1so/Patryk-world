--!strict
-- M17-03: the QUESTS window: daily quests, titles above your head and promo codes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local PlayerLevelConfig = require(ConfigFolder:WaitForChild("PlayerLevelConfig") :: ModuleScript)
local Registry = require(Shared:WaitForChild("Remotes"):WaitForChild("Registry") :: ModuleScript)

local UIFolder = script.Parent.Parent
local HubCards = require(script.Parent:WaitForChild("HubCards") :: ModuleScript)
local HubState = require(script.Parent:WaitForChild("HubState") :: ModuleScript)
local HubWindow = require(script.Parent:WaitForChild("HubWindow") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(UIFolder:WaitForChild("UiKit") :: ModuleScript)

type QuestDef = { [string]: any }

local SECONDS_PER_DAY = 86400
local PUBLIC_CODES: { string } = { "PATRIK", "KAPUSTOCHKA", "SPEEDRUN" }

-- Short words and a picture for each quest and title; anything new falls back to the server's text
local QUEST_LOOKS: { [string]: { Icon: string, Text: string } } = {
	DailyGoldGate = { Icon = "Flag", Text = "Bring eggs home through a gold gate" },
	DailyHatchEggs = { Icon = "Egg", Text = "Hatch 5 eggs" },
	DailyStealEgg = { Icon = "Hand", Text = "Steal an egg from another runner" },
	DailyKapustochka = { Icon = "Cabbage", Text = "Collect 10 cabbages" },
	DailyAltitude = { Icon = "Rocket", Text = "Jump 1,200 m high" },
}
local TITLE_ICONS: { [string]: string } = {
	FirstHeist = "Egg",
	ClutchThief = "Hand",
	MythicRunner = "Paw",
	TitanicBreeder = "Trophy",
	RebirthMaster = "Star",
	IndexLegend = "Book",
	MasteryClutchThief = "Crown",
}

local QuestsWindow = {}

local function fire(name: string, payload: any?)
	Registry.GetOrCreateEvent(name):FireServer(payload)
end

local function readQuests(): { QuestDef }
	local daily = HubState.Daily
	return if daily and typeof(daily.Quests) == "table" then daily.Quests else {}
end

local function readQuest(id: string): (number, boolean)
	local daily = HubState.Daily
	if not daily then
		return 0, false
	end
	local progress = if typeof(daily.Progress) == "table" then daily.Progress[id] or 0 else 0
	local claimed = typeof(daily.Claimed) == "table" and daily.Claimed[id] == true
	return progress, claimed
end

local function buildDaily(context: HubWindow.PageContext): HubWindow.Page
	local clock = UiKit.Section(context.Scroll, "", 0, "Clock")
	local rows: { [string]: HubCards.RowCard } = {}
	local function tick()
		clock.Text = "New quests in "
			.. UiKit.FormatTime(SECONDS_PER_DAY - HubState.GetServerTime() % SECONDS_PER_DAY)
	end
	return {
		Tick = tick,
		Update = function()
			tick()
			for index, quest in readQuests() do
				local id = tostring(quest.Id)
				local look = QUEST_LOOKS[id]
				local row = rows[id]
				if not row then
					row = HubCards.Row(context.Scroll, {
						Title = if look then look.Text else tostring(quest.Title),
						Detail = string.format(
							"%s and %d XP",
							PetMutationConfig.FormatCash(quest.RewardCash or 0),
							PlayerLevelConfig.XPRewards.DailyQuest
						),
						Icon = if look then look.Icon else "Quest",
						Accent = Theme.Tones.Gold.Bottom,
						BarTone = "Lime",
						Order = index,
						OnActivated = function()
							fire("RequestClaimDailyQuest", { QuestId = id })
						end,
					})
					row.Detail.TextColor3 = Theme.Palette.CashNeonGreen
					rows[id] = row
				end
				local progress, claimed = readQuest(id)
				local goal = quest.Goal or 1
				local isReady = progress >= goal and not claimed
				if row.Bar then
					row.Bar.Set(
						progress / goal,
						string.format("%d / %d", math.min(progress, goal), goal)
					)
				end
				row.Button.SetText(if claimed then "DONE" else "CLAIM")
				row.Button.SetEnabled(isReady)
				row.Instance.LayoutOrder = if claimed
					then 100 + index
					elseif isReady then index
					else 50 + index
			end
		end,
	}
end

local function buildTitles(context: HubWindow.PageContext): HubWindow.Page
	UiKit.Section(context.Scroll, "Shown above your head", 0, "Crown")
	local rows: { [string]: HubCards.RowCard } = {}
	return {
		Update = function()
			local titles = HubState.Titles
			if not titles or typeof(titles.Definitions) ~= "table" then
				return
			end
			local unlocked = if typeof(titles.UnlockedTitles) == "table"
				then titles.UnlockedTitles
				else {}
			local progressMap = if typeof(titles.Progress) == "table" then titles.Progress else {}
			for index, def in titles.Definitions :: { QuestDef } do
				local id = tostring(def.Id)
				local row = rows[id]
				if not row then
					local color = if typeof(def.Color) == "Color3"
						then def.Color
						else Theme.Tones.Cyan.Top
					row = HubCards.Row(context.Scroll, {
						Title = (string.gsub(tostring(def.TitleText), "[%[%]]", "")),
						Detail = string.format(
							"%s. Reward %s",
							tostring(def.Description),
							PetMutationConfig.FormatCash(def.RewardCash or 0)
						),
						Icon = TITLE_ICONS[id] or "Star",
						Accent = color,
						BarTone = "Cyan",
						Order = index,
						OnActivated = function()
							local now = HubState.Titles
							local isWorn = now ~= nil and tostring(now.EquippedTitle) == id
							fire("RequestEquipTitle", { TitleId = if isWorn then "None" else id })
						end,
					})
					row.Title.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.2)
					rows[id] = row
				end
				local goal = def.GoalCount or 1
				local progress = math.min(progressMap[id] or 0, goal)
				local isUnlocked = unlocked[id] == true
				local isWorn = tostring(titles.EquippedTitle) == id
				if row.Bar then
					row.Bar.Set(
						if isUnlocked then 1 else progress / goal,
						if isUnlocked then "UNLOCKED" else string.format("%d / %d", progress, goal)
					)
				end
				row.Button.SetText(
					if isWorn then "TAKE OFF" elseif isUnlocked then "WEAR" else "LOCKED"
				)
				row.Button.SetTone(if isWorn then "Red" else "Cyan")
				row.Button.SetEnabled(isUnlocked)
			end
		end,
	}
end

local function buildCodes(context: HubWindow.PageContext): HubWindow.Page
	local card = UiKit.Card(context.Scroll, UDim2.new(1, 0, 0, 190), nil, nil, "Pink", 18)
	card.LayoutOrder = 1
	Theme.CreateIcon(card, "Ticket", UDim2.fromOffset(104, 104), UDim2.fromOffset(16, 34))
	UiKit.Text(card, {
		Text = "Got a code?",
		Size = UDim2.new(1, -156, 0, 40),
		Position = UDim2.fromOffset(136, 14),
		AlignX = Enum.TextXAlignment.Left,
		Max = 32,
	})
	local field = UiKit.Well(card, UDim2.new(1, -156, 0, 48), UDim2.fromOffset(136, 60), nil, 12)
	local box = Instance.new("TextBox")
	box.Name = "CodeBox"
	box.Position = UDim2.fromOffset(14, 0)
	box.Size = UDim2.new(1, -28, 1, 0)
	box.BackgroundTransparency = 1
	box.ClearTextOnFocus = false
	box.Font = Theme.Fonts.Title
	box.PlaceholderText = "Type it here"
	box.PlaceholderColor3 = Theme.Palette.TextMuted
	box.Text = ""
	box.TextColor3 = Color3.new(1, 1, 1)
	box.TextSize = 22
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.ZIndex = 6
	box.Parent = field
	local function redeem(code: string)
		if #code > 0 then
			fire("RequestRedeemCode", { Code = code })
			box.Text = ""
		end
	end
	UiKit.Button(card, {
		Text = "REDEEM",
		Tone = "Lime",
		Size = UDim2.fromOffset(190, 54),
		Position = UDim2.fromOffset(136, 120),
		Max = 25,
		OnActivated = function()
			redeem(box.Text)
		end,
	})
	box.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			redeem(box.Text)
		end
	end)

	UiKit.Section(context.Scroll, "Free codes", 2, "Gift")
	local grid = UiKit.Grid(context.Scroll, 190, 58, 12, 3)
	local buttons: { [string]: UiKit.Button } = {}
	for index, code in PUBLIC_CODES do
		buttons[code] = UiKit.Button(grid, {
			Text = code,
			Tone = "Purple",
			Size = UDim2.fromScale(1, 1),
			Order = index,
			Max = 20,
			OnActivated = function()
				redeem(code)
			end,
		})
	end
	return {
		Update = function()
			local profile = HubState.Profile
			local redeemed = if profile then profile.RedeemedCodes or {} else {}
			for code, button in buttons do
				local isUsed = redeemed[code] == true
				button.SetIcon(if isUsed then "Check" else nil)
				button.SetEnabled(not isUsed)
			end
		end,
	}
end

-- How many daily quests can be claimed now
function QuestsWindow.CountReady(): number
	local ready = 0
	for _, quest in readQuests() do
		local progress, claimed = readQuest(tostring(quest.Id))
		if progress >= (quest.Goal or 1) and not claimed then
			ready += 1
		end
	end
	return ready
end

function QuestsWindow.Create(): HubWindow.HubWindow
	local hub = HubWindow.Create({
		Name = "PupuQuestsGui",
		Title = "QUESTS",
		Icon = "Quest",
		Tone = "Gold",
		Size = Vector2.new(820, 560),
		ShowCash = true,
		Tabs = {
			{
				Id = "Daily",
				Label = "Daily",
				Icon = "Quest",
				Tone = "Gold",
				Title = "DAILY QUESTS",
			},
			{ Id = "Titles", Label = "Titles", Icon = "Crown", Tone = "Purple" },
			{ Id = "Codes", Label = "Codes", Icon = "Ticket", Tone = "Pink" },
		},
	}, {
		Daily = buildDaily,
		Titles = buildTitles,
		Codes = buildCodes,
	}, function(tab: string)
		if tab == "Daily" then
			fire("RequestDailyState")
		elseif tab == "Titles" then
			fire("RequestTitlesState")
		end
	end)
	HubState.Observe(function()
		local ready = QuestsWindow.CountReady()
		hub.Window.SetTabBadge("Daily", if ready > 0 then tostring(ready) else nil)
	end)
	return hub
end

return table.freeze(QuestsWindow)
