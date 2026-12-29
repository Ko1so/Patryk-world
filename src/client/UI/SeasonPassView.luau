--!strict
-- [DEV 3] Patrik's Heist Pass screen (Order = 69): 30 tiers, free track on top, premium below.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DevProductConfig = require(ConfigFolder:WaitForChild("DevProductConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local SeasonPassConfig = require(ConfigFolder:WaitForChild("SeasonPassConfig") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)
local MonetizationUi = require(script.Parent:WaitForChild("MonetizationUi") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

type PassState = {
	EndsAt: number,
	XP: number,
	Tier: number,
	Premium: boolean,
	ClaimedFree: { [string]: boolean },
	ClaimedPremium: { [string]: boolean },
}

type RewardCell =
	{ Card: Frame, Button: TextButton, ButtonLabel: TextLabel, StatusLabel: TextLabel }

local COLUMN_WIDTH = 132

local janitor = Janitor.new()
local modal: MonetizationUi.Modal? = nil
local tierScroller: ScrollingFrame? = nil
local statusLabel: TextLabel? = nil
local xpFill: Frame? = nil
local xpLabel: TextLabel? = nil
local premiumButton: TextButton? = nil
local skipButton: TextButton? = nil
local unlockButton: TextButton? = nil
local freeCells: { RewardCell } = {}
local premiumCells: { RewardCell } = {}
local state: PassState? = nil

local SeasonPassView = {
	Order = 69,
}

local function buildCell(column: Frame, tier: number, premium: boolean): RewardCell
	local tierDef = SeasonPassConfig.Tiers[tier]
	local reward = if premium then tierDef.Premium else tierDef.Free
	local card = MonetizationUi.Card(
		column,
		UDim2.new(1, 0, 0.5, -20),
		if premium then Theme.Palette.GoldTop else Theme.Palette.CyanTop
	)
	card.Position = if premium then UDim2.new(0, 0, 0.5, 20) else UDim2.new()
	MonetizationUi.Label(card, {
		Text = reward.Label,
		Size = UDim2.new(1, -12, 1, -68),
		Position = UDim2.fromOffset(6, 6),
		TextSize = 17,
	})
	local status = MonetizationUi.Label(card, {
		Text = "",
		Size = UDim2.new(1, -12, 0, 26),
		Position = UDim2.new(0, 6, 1, -36),
		TextSize = 16,
		Color = Color3.fromRGB(190, 204, 226),
	})
	local button, label = MonetizationUi.Button(card, {
		Text = "CLAIM!",
		Tone = "Lime",
		Size = UDim2.new(1, -12, 0, 52),
		Position = UDim2.new(0, 6, 1, -58),
		OnActivated = function()
			Remotes.GetEvent(Remotes.EventNames.RequestClaimSeasonTier):FireServer(tier, premium)
		end,
	})
	button.Visible = false
	return { Card = card, Button = button, ButtonLabel = label, StatusLabel = status }
end

local function buildTiers(scroller: ScrollingFrame)
	for tier = 1, SeasonPassConfig.TierCount do
		local column = Instance.new("Frame")
		column.Name = "Tier" .. tostring(tier)
		column.Size = UDim2.new(0, COLUMN_WIDTH, 1, -18)
		column.BackgroundTransparency = 1
		column.LayoutOrder = tier
		column.ZIndex = 4
		column.Parent = scroller
		freeCells[tier] = buildCell(column, tier, false)
		premiumCells[tier] = buildCell(column, tier, true)
		MonetizationUi.Label(column, {
			Text = string.format("TIER %d", tier),
			Size = UDim2.new(1, 0, 0, 26),
			Position = UDim2.new(0, 0, 0.5, -13),
			Color = Color3.fromRGB(255, 226, 84),
			TextSize = 18,
		})
	end
end

local function refreshCell(cell: RewardCell, reached: boolean, claimed: boolean, locked: boolean)
	cell.Button.Visible = reached and not claimed and not locked
	cell.StatusLabel.Visible = not cell.Button.Visible
	cell.StatusLabel.Text = if claimed
		then "CLAIMED ✓"
		elseif locked then "🔒 PREMIUM"
		else "🔒"
end

local function refresh()
	local pass = state
	if not pass then
		return
	end
	for tier = 1, SeasonPassConfig.TierCount do
		local key = tostring(tier)
		local reached = tier <= pass.Tier
		refreshCell(freeCells[tier], reached, pass.ClaimedFree[key] == true, false)
		refreshCell(premiumCells[tier], reached, pass.ClaimedPremium[key] == true, not pass.Premium)
	end
	local isMax = pass.Tier >= SeasonPassConfig.TierCount
	local intoTier = pass.XP % SeasonPassConfig.XpPerTier
	if xpFill then
		xpFill.Size = UDim2.fromScale(if isMax then 1 else intoTier / SeasonPassConfig.XpPerTier, 1)
	end
	if xpLabel then
		xpLabel.Text = if isMax
			then "ALL TIERS REACHED!"
			else string.format(
				"TIER %d · %d / %d XP",
				pass.Tier,
				intoTier,
				SeasonPassConfig.XpPerTier
			)
	end
	if premiumButton then
		premiumButton.Visible = not pass.Premium
	end
	if skipButton then
		skipButton.Visible = not isMax
	end
	if unlockButton then
		unlockButton.Visible = not (isMax and pass.Premium)
	end
end

local function scrollToCurrentTier()
	if tierScroller and state then
		local column = math.max(0, state.Tier - 1)
		tierScroller.CanvasPosition = Vector2.new(column * (COLUMN_WIDTH + 10), 0)
	end
end

local function buyButton(
	parent: Instance,
	id: DevProductConfig.DevProductId,
	text: string,
	tone: MonetizationUi.ButtonTone,
	order: number
): TextButton
	local def = DevProductConfig.GetById(id)
	local button = MonetizationUi.Button(parent, {
		Text = string.format("%s · R$ %d", text, if def then def.RobuxPrice else 0),
		Tone = tone,
		Size = UDim2.new(1 / 3, -12, 0, 52),
		LayoutOrder = order,
		OnActivated = function()
			Remotes.GetEvent(Remotes.EventNames.RequestPromptDevProduct):FireServer(id)
		end,
	})
	return button
end

function SeasonPassView.Open()
	if modal then
		modal.SetOpen(true)
	end
end

function SeasonPassView.Init()
	local created = MonetizationUi.CreateModal(
		"PupuSeasonPassGui",
		SeasonPassConfig.Title,
		Vector2.new(820, 540),
		"Purple",
		30,
		390
	)
	modal = created
	janitor:Add(created.Gui)
	local body = created.Body

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(1, -240, 0, 30)
	bar.Position = UDim2.fromOffset(2, 2)
	bar.BackgroundColor3 = Color3.fromRGB(24, 28, 36)
	bar.BorderSizePixel = 0
	bar.ZIndex = 4
	bar.Parent = body
	Theme.AddCorner(bar, 10)
	Theme.AddBorderStroke(bar, Theme.Palette.OutlineBlack, 2.6, 0)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BorderSizePixel = 0
	fill.ZIndex = 5
	fill.Parent = bar
	Theme.AddCorner(fill, 10)
	Theme.AddGradient(fill, Theme.Palette.LimeTop, Theme.Palette.LimeBottom, 90)
	xpFill = fill
	xpLabel = MonetizationUi.Label(bar, {
		Text = "",
		Size = UDim2.new(1, -12, 1, -6),
		Position = UDim2.fromOffset(6, 3),
		ZIndex = 7,
	})
	statusLabel = MonetizationUi.Label(body, {
		Text = "",
		Size = UDim2.fromOffset(222, 26),
		Position = UDim2.new(1, -224, 0, 4),
		Color = Color3.fromRGB(214, 226, 244),
	})

	local scroller = MonetizationUi.Scroller(
		body,
		UDim2.new(1, 0, 1, -106),
		UDim2.fromOffset(0, 42),
		Enum.FillDirection.Horizontal
	)
	tierScroller = scroller
	buildTiers(scroller)

	local footer = Instance.new("Frame")
	footer.Size = UDim2.new(1, 0, 0, 56)
	footer.Position = UDim2.new(0, 0, 1, -56)
	footer.BackgroundTransparency = 1
	footer.ZIndex = 3
	footer.Parent = body
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 12)
	layout.Parent = footer
	premiumButton = buyButton(footer, "SeasonPremium", "PREMIUM", "Gold", 1)
	skipButton = buyButton(footer, "SeasonSkipTier", "SKIP TIER", "Cyan", 2)
	unlockButton = buyButton(footer, "SeasonUnlockAll", "UNLOCK ALL", "Pink", 3)

	created.OnOpenChanged(function(open: boolean)
		if open then
			refresh()
			scrollToCurrentTier()
		end
	end)
end

function SeasonPassView.Start()
	janitor:Add(task.spawn(function()
		while true do
			local window, label, pass = modal, statusLabel, state
			if window and window.IsOpen() and label and pass then
				label.Text = "Season ends in "
					.. MonetizationUi.FormatTime(pass.EndsAt - Workspace:GetServerTimeNow())
			end
			task.wait(1)
		end
	end))
	local remote = Remotes.WaitForEvent(Remotes.EventNames.SeasonPassSync, 10)
	if remote then
		janitor:Add(remote.OnClientEvent:Connect(function(payload: any)
			state = payload :: PassState
			refresh()
		end))
	end
end

function SeasonPassView.Cleanup()
	janitor:Cleanup()
end

return table.freeze(SeasonPassView)
