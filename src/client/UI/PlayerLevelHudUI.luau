--!strict
-- [M15 DEV 3] PlayerLevelHudUI (Order = 77)
-- Compact Cartoon HUD pill showing Player Level (LV. 1..100), XP progress bar, and live
-- Hot Streak fire pill ("STREAK xN" / "BOUNTY xN"). Uses CoreUISafeInsets + responsive UIScale
-- positioned top-left well clear of top-center Event/FTUE banners and leftDock (Y = 0.36).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local rootScale: UIScale? = nil
local containerFrame: Frame? = nil
local levelLabel: TextLabel? = nil
local xpFill: Frame? = nil
local xpTextLabel: TextLabel? = nil
local streakPill: Frame? = nil
local streakTextLabel: TextLabel? = nil
local streakStroke: UIStroke? = nil

local initialized = false

local function getXpNeededForLevel(level: number): number
	if level >= 100 then
		return 1
	end
	return math.max(1, math.floor(120 * (math.max(1, level) ^ 1.55)))
end

local function updateResponsiveScale()
	local scale = rootScale
	local cam = Workspace.CurrentCamera
	if not scale or not cam then
		return
	end
	local vh = cam.ViewportSize.Y
	scale.Scale = math.clamp(vh / 860, 0.54, 1.0)
	if containerFrame then
		containerFrame.Position = if vh < 500
			then UDim2.fromOffset(8, 4)
			else UDim2.fromOffset(14, 12)
	end
end

local function refreshDisplay()
	local rawLevel = localPlayer:GetAttribute("PlayerLevel")
	local level = if typeof(rawLevel) == "number" and rawLevel >= 1
		then math.clamp(math.floor(rawLevel), 1, 100)
		else 1
	local rawXp = localPlayer:GetAttribute("PlayerXP")
	local xp = if typeof(rawXp) == "number" and rawXp >= 0 then math.floor(rawXp) else 0
	local rawNeeded = localPlayer:GetAttribute("PlayerXPToNext")
	if typeof(rawNeeded) ~= "number" or rawNeeded <= 0 then
		rawNeeded = localPlayer:GetAttribute("PlayerXPNeeded")
	end
	local needed = if typeof(rawNeeded) == "number" and rawNeeded > 0
		then math.floor(rawNeeded)
		else getXpNeededForLevel(level)

	if levelLabel then
		levelLabel.Text = if level >= 100 then "LV. MAX" else string.format("LV. %d", level)
	end
	if xpFill then
		local frac = if level >= 100 then 1 else math.clamp(xp / math.max(1, needed), 0, 1)
		xpFill.Size = UDim2.fromScale(frac, 1)
	end
	if xpTextLabel then
		xpTextLabel.Text = if level >= 100
			then "MAX LEVEL"
			else string.format("%d / %d XP", xp, needed)
	end

	local rawStreak = localPlayer:GetAttribute("CurrentStreak")
	local streak = if typeof(rawStreak) == "number" and rawStreak > 0
		then math.floor(rawStreak)
		else 0
	local isBounty = localPlayer:GetAttribute("IsBounty") == true or streak >= 3

	if streakPill then
		streakPill.Visible = streak >= 1
		streakPill.BackgroundColor3 = if isBounty
			then Color3.fromRGB(224, 52, 42)
			else Color3.fromRGB(238, 128, 32)
	end
	if streakStroke then
		streakStroke.Color = if isBounty
			then Color3.fromRGB(255, 224, 68)
			else Theme.Palette.OutlineBlack
	end
	if streakTextLabel then
		streakTextLabel.Text = if isBounty
			then string.format("BOUNTY %dx", streak)
			else string.format("STREAK %dx", streak)
	end
end

local function buildGui()
	if not Workspace:FindFirstChild("World") then
		return
	end
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuPlayerLevelHudGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 18
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	globalJanitor:Add(gui)

	local container = Instance.new("Frame")
	container.Name = "LevelAndStreakStack"
	container.AnchorPoint = Vector2.new(0, 0)
	container.Position = UDim2.fromOffset(14, 12)
	container.Size = UDim2.fromOffset(224, 86)
	container.BackgroundTransparency = 1
	container.Parent = gui
	containerFrame = container

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = container
	rootScale = scale
	updateResponsiveScale()

	-- Compact Level + XP bar card
	local lvCard = Instance.new("Frame")
	lvCard.Name = "LevelCard"
	lvCard.Size = UDim2.fromOffset(216, 48)
	lvCard.Position = UDim2.fromOffset(0, 0)
	lvCard.Parent = container
	Theme.AddCorner(lvCard, 13)
	Theme.AddGradient(lvCard, Theme.Palette.CardBgTop, Theme.Palette.CardBgBottom, 90)
	Theme.AddBorderStroke(lvCard, Theme.Palette.OutlineBlack, 3)

	local lvLbl = Instance.new("TextLabel")
	lvLbl.Name = "LevelText"
	lvLbl.Size = UDim2.fromOffset(82, 22)
	lvLbl.Position = UDim2.fromOffset(10, 4)
	lvLbl.BackgroundTransparency = 1
	lvLbl.Font = Enum.Font.FredokaOne
	lvLbl.Text = "LV. 1"
	lvLbl.TextColor3 = Color3.fromRGB(255, 226, 72)
	lvLbl.TextXAlignment = Enum.TextXAlignment.Left
	lvLbl.TextScaled = true
	lvLbl.Parent = lvCard
	Theme.AddTextOutline(lvLbl, 2.2, Theme.Palette.OutlineBlack)
	levelLabel = lvLbl

	local xpLbl = Instance.new("TextLabel")
	xpLbl.Name = "XpText"
	xpLbl.Size = UDim2.new(1, -100, 0, 20)
	xpLbl.Position = UDim2.fromOffset(92, 5)
	xpLbl.BackgroundTransparency = 1
	xpLbl.Font = Enum.Font.GothamBold
	xpLbl.Text = "0 / 120 XP"
	xpLbl.TextColor3 = Color3.fromRGB(215, 232, 255)
	xpLbl.TextXAlignment = Enum.TextXAlignment.Right
	xpLbl.TextScaled = true
	xpLbl.Parent = lvCard
	xpTextLabel = xpLbl

	local barBg = Instance.new("Frame")
	barBg.Name = "XpBarBg"
	barBg.Size = UDim2.new(1, -20, 0, 12)
	barBg.Position = UDim2.fromOffset(10, 29)
	barBg.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
	barBg.BorderSizePixel = 0
	barBg.ClipsDescendants = true
	barBg.Parent = lvCard
	Theme.AddCorner(barBg, 6)

	local fill = Instance.new("Frame")
	fill.Name = "XpFill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BorderSizePixel = 0
	fill.Parent = barBg
	Theme.AddCorner(fill, 6)
	Theme.AddGradient(fill, Theme.Palette.CyanTop, Theme.Palette.LimeTop, 0)
	xpFill = fill

	-- Active Hot Streak / Bounty fire pill right underneath Level card
	local pill = Instance.new("Frame")
	pill.Name = "StreakPill"
	pill.Size = UDim2.fromOffset(148, 30)
	pill.Position = UDim2.fromOffset(0, 54)
	pill.BackgroundColor3 = Color3.fromRGB(238, 128, 32)
	pill.Visible = false
	pill.Parent = container
	Theme.AddCorner(pill, 11)
	streakStroke = Theme.AddBorderStroke(pill, Theme.Palette.OutlineBlack, 2.8)
	streakPill = pill

	local sLbl = Instance.new("TextLabel")
	sLbl.Name = "StreakLabel"
	sLbl.Size = UDim2.new(1, -14, 1, -4)
	sLbl.Position = UDim2.fromOffset(7, 2)
	sLbl.BackgroundTransparency = 1
	sLbl.Font = Enum.Font.FredokaOne
	sLbl.Text = "STREAK 1x"
	sLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	sLbl.TextScaled = true
	sLbl.Parent = pill
	Theme.AddTextOutline(sLbl, 2.4, Theme.Palette.OutlineBlack)
	streakTextLabel = sLbl
end

local PlayerLevelHudUI = {
	Order = 77,
}

function PlayerLevelHudUI.Init()
	if initialized then
		return
	end
	initialized = true
end

function PlayerLevelHudUI.Start()
	buildGui()
	if not containerFrame then
		return
	end

	local cam = Workspace.CurrentCamera
	if cam then
		globalJanitor:Add(
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
		)
	end

	for _, attrName in
		{
			"PlayerLevel",
			"PlayerXP",
			"PlayerXPToNext",
			"PlayerXPNeeded",
			"CurrentStreak",
			"IsBounty",
		}
	do
		globalJanitor:Add(localPlayer:GetAttributeChangedSignal(attrName):Connect(refreshDisplay))
	end

	refreshDisplay()
end

return table.freeze(PlayerLevelHudUI)
