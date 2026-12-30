--!strict
-- M17-01: the player's level in the top-left corner of the lobby (Order = 77): a star with the level
-- number, the way to the next level and the current kill streak. A click opens the level rewards.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlayerLevelConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("PlayerLevelConfig") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local LobbyShopAndPlotUI = require(script.Parent:WaitForChild("LobbyShopAndPlotUI") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)

type View = {
	Level: TextLabel,
	Bar: UiKit.Bar,
	Streak: Frame,
	StreakLabel: TextLabel,
}

local STAR_SIZE = 74
local BAR_WIDTH = 176
local BOUNTY_STREAK = 3
local ATTRIBUTES = table.freeze({
	"PlayerLevel",
	"PlayerXP",
	"PlayerXPToNext",
	"CurrentStreak",
	"IsBounty",
})

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()

local function readNumber(attribute: string, fallback: number): number
	local value = localPlayer:GetAttribute(attribute)
	return if typeof(value) == "number" then math.floor(value) else fallback
end

local function build(): View
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuPlayerLevelHudGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 10
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	janitor:Add(gui)

	local card = Instance.new("TextButton")
	card.Name = "LevelCard"
	card.Position = UDim2.fromOffset(12, 8)
	card.Size = UDim2.fromOffset(STAR_SIZE + BAR_WIDTH, STAR_SIZE)
	card.BackgroundTransparency = 1
	card.Text = ""
	card.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = card
	HudMode.ObserveScale(gui, function(newScale)
		scale.Scale = newScale
	end)
	card.Activated:Connect(function()
		Theme.PlayClick()
		LobbyShopAndPlotUI.OpenTab("Level")
	end)

	local bar = UiKit.Bar(
		card,
		UDim2.fromOffset(BAR_WIDTH, 28),
		UDim2.fromOffset(STAR_SIZE - 20, 14),
		"Cyan",
		15
	)
	Theme.CreateIcon(
		card,
		"Star",
		UDim2.fromOffset(STAR_SIZE, STAR_SIZE),
		UDim2.fromOffset(0, -8),
		nil,
		8
	)
	local level = UiKit.Text(card, {
		Name = "Level",
		Text = "1",
		Size = UDim2.fromOffset(STAR_SIZE - 26, 34),
		Position = UDim2.fromOffset(13, 14),
		Max = 25,
		Outline = 3.4,
		ZIndex = 9,
	})

	local streak = Instance.new("Frame")
	streak.Name = "Streak"
	streak.Position = UDim2.fromOffset(STAR_SIZE - 14, 44)
	streak.Size = UDim2.fromOffset(150, 30)
	streak.BackgroundTransparency = 1
	streak.Visible = false
	streak.Parent = card
	Theme.CreateIcon(streak, "Flame", UDim2.fromOffset(32, 32), UDim2.fromOffset(0, -2))
	local streakLabel = UiKit.Text(streak, {
		Text = "",
		Size = UDim2.new(1, -36, 1, 0),
		Position = UDim2.fromOffset(35, 0),
		AlignX = Enum.TextXAlignment.Left,
		Max = 18,
	})
	return { Level = level, Bar = bar, Streak = streak, StreakLabel = streakLabel }
end

local function refresh(view: View)
	local level = math.clamp(readNumber("PlayerLevel", 1), 1, PlayerLevelConfig.MaxLevel)
	view.Level.Text = tostring(level)
	if level >= PlayerLevelConfig.MaxLevel then
		view.Bar.Set(1, "MAX LEVEL")
	else
		local xp = math.max(0, readNumber("PlayerXP", 0))
		local needed = math.max(1, readNumber("PlayerXPToNext", 1))
		view.Bar.Set(xp / needed, string.format("%d / %d XP", xp, needed))
	end

	local streak = math.max(0, readNumber("CurrentStreak", 0))
	local isBounty = localPlayer:GetAttribute("IsBounty") == true or streak >= BOUNTY_STREAK
	view.Streak.Visible = streak >= 1
	view.StreakLabel.Text = string.format(if isBounty then "BOUNTY x%d" else "STREAK x%d", streak)
	view.StreakLabel.TextColor3 = if isBounty then Theme.Tones.Red.Top else Theme.Tones.Orange.Top
end

local PlayerLevelHudUI = {
	Order = 77,
}

function PlayerLevelHudUI.Start()
	if not Workspace:FindFirstChild("World") then
		return
	end
	local view = build()
	for _, attribute in ATTRIBUTES do
		janitor:Add(localPlayer:GetAttributeChangedSignal(attribute):Connect(function()
			refresh(view)
		end))
	end
	refresh(view)
end

function PlayerLevelHudUI.Cleanup()
	janitor:Cleanup()
end

return table.freeze(PlayerLevelHudUI)
