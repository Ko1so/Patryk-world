--!strict
-- [DEV 3] M17-04: Patrik's Heist Pass (Order = 69). Thirty tiers side by side: the free reward above
-- the tier number, the premium reward below it. A reward that is ready is claimed by pressing its card.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DevProductConfig = require(ConfigFolder:WaitForChild("DevProductConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local RewardConfig = require(ConfigFolder:WaitForChild("RewardConfig") :: ModuleScript)
local SeasonPassConfig = require(ConfigFolder:WaitForChild("SeasonPassConfig") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local RewardArt = require(script.Parent:WaitForChild("RewardArt") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)
local WindowKit = require(script.Parent:WaitForChild("WindowKit") :: ModuleScript)

type PassState = {
	EndsAt: number,
	XP: number,
	Tier: number,
	Premium: boolean,
	ClaimedFree: { [string]: boolean },
	ClaimedPremium: { [string]: boolean },
}

type CellState = "Ready" | "Claimed" | "Locked" | "Later"

type RewardCell = { Set: (state: CellState) -> () }

type TierColumn = {
	Free: RewardCell,
	Premium: RewardCell,
	SetReached: (reached: boolean) -> (),
}

local COLUMN_WIDTH = 124
local COLUMN_GAP = 10
local LANE_WIDTH = 92
local TOP_HEIGHT = 44
local FOOTER_HEIGHT = 62
local TRACK_HEIGHT = 34
local LABEL_HEIGHT = 34
local CLAIM_HEIGHT = 24

local janitor = Janitor.new()
local window: WindowKit.Window? = nil
local tierScroller: ScrollingFrame? = nil
local columns: { TierColumn } = {}
local xpBar: UiKit.Bar? = nil
local timerLabel: TextLabel? = nil
local premiumLock: ImageLabel? = nil
local premiumButton: UiKit.Button? = nil
local skipButton: UiKit.Button? = nil
local unlockButton: UiKit.Button? = nil
local state: PassState? = nil

local SeasonPassView = {
	Order = 69,
}

local function buildCell(
	column: Frame,
	tier: number,
	premium: boolean,
	reward: RewardConfig.RewardDef
): RewardCell
	local accent = RewardArt.GetAccent(reward)
	local card = UiKit.Card(column, UDim2.new(1, 0, 0.5, -TRACK_HEIGHT / 2 - 4))
	card.Name = if premium then "Premium" else "Free"
	card.AnchorPoint = Vector2.new(0, if premium then 1 else 0)
	card.Position = UDim2.fromScale(0, if premium then 1 else 0)
	local gradient = card:FindFirstChildOfClass("UIGradient") :: UIGradient
	local stroke = card:FindFirstChildOfClass("UIStroke") :: UIStroke

	local art = Instance.new("Frame")
	art.Name = "Art"
	art.Position = UDim2.fromOffset(6, 6)
	art.Size = UDim2.new(1, -12, 1, -LABEL_HEIGHT - 14)
	art.BackgroundTransparency = 1
	art.ZIndex = 5
	art.Parent = card
	RewardArt.Draw(art, reward)
	local label = UiKit.Text(card, {
		Text = reward.Label,
		Size = UDim2.new(1, -10, 0, LABEL_HEIGHT),
		Position = UDim2.new(0, 5, 1, -LABEL_HEIGHT - 5),
		Max = 15,
		ZIndex = 7,
	})
	local mark = Theme.CreateIcon(
		card,
		"Lock",
		UDim2.fromOffset(36, 36),
		UDim2.new(1, 4, 0, -4),
		Vector2.new(1, 0),
		8
	)
	-- The whole card is the button, so it stays easy to hit on a phone
	local press = Instance.new("TextButton")
	press.Name = "Claim"
	press.Size = UDim2.fromScale(1, 1)
	press.BackgroundTransparency = 1
	press.Text = ""
	press.ZIndex = 10
	press.Parent = card
	local claim = UiKit.Text(card, {
		Text = "CLAIM!",
		Size = UDim2.new(1, -10, 0, CLAIM_HEIGHT),
		Position = UDim2.new(0, 5, 1, -LABEL_HEIGHT - 4),
		Color = Theme.Palette.TextGold,
		Max = 21,
		ZIndex = 9,
	})
	press.Activated:Connect(function()
		Theme.PlayClick(1.4)
		Remotes.GetEvent(Remotes.EventNames.RequestClaimSeasonTier):FireServer(tier, premium)
	end)

	local shown: CellState? = nil
	return {
		Set = function(newState: CellState)
			if newState == shown then
				return
			end
			shown = newState
			local ready = newState == "Ready"
			local claimed = newState == "Claimed"
			press.Visible = ready
			claim.Visible = ready
			label.Visible = not ready
			mark.Visible = claimed or newState == "Locked"
			Theme.SetIcon(mark, if claimed then "Check" else "Lock")
			stroke.Color = if ready then Theme.Palette.TextGold else Theme.Palette.Ink
			local fade = if claimed then 0.86 elseif ready then 0.1 else 0.5
			gradient.Color = ColorSequence.new(
				accent:Lerp(Theme.Palette.WindowBottom, fade),
				accent:Lerp(Theme.Palette.WindowBottom, math.min(0.92, fade + 0.35))
			)
			label.TextColor3 = if claimed then Theme.Palette.TextMuted else Color3.new(1, 1, 1)
		end,
	}
end

local function buildTiers(scroller: ScrollingFrame)
	for tier, def in SeasonPassConfig.Tiers do
		local column = Instance.new("Frame")
		column.Name = "Tier" .. tostring(tier)
		column.Size = UDim2.new(0, COLUMN_WIDTH, 1, 0)
		column.BackgroundTransparency = 1
		column.LayoutOrder = tier
		column.ZIndex = 4
		column.Parent = scroller

		-- The road between the two rows, with the tier number on it
		local road = Instance.new("Frame")
		road.Name = "Road"
		road.AnchorPoint = Vector2.new(0.5, 0.5)
		road.Position = UDim2.fromScale(0.5, 0.5)
		road.Size = UDim2.new(1, COLUMN_GAP + 2, 0, 12)
		road.BorderSizePixel = 0
		road.ZIndex = 3
		road.Parent = column
		local plate = Instance.new("Frame")
		plate.Name = "Number"
		plate.AnchorPoint = Vector2.new(0.5, 0.5)
		plate.Position = UDim2.fromScale(0.5, 0.5)
		plate.Size = UDim2.fromOffset(52, TRACK_HEIGHT - 4)
		plate.BorderSizePixel = 0
		plate.ZIndex = 5
		Theme.AddCorner(plate, 9)
		local plateGradient = Theme.AddGradient(plate, Color3.new(1, 1, 1), Color3.new(1, 1, 1))
		Theme.AddBorderStroke(plate, nil, 2.8)
		plate.Parent = column
		UiKit.Text(plate, {
			Text = tostring(tier),
			Size = UDim2.fromScale(1, 1),
			Max = 19,
		})

		columns[tier] = {
			Free = buildCell(column, tier, false, def.Free),
			Premium = buildCell(column, tier, true, def.Premium),
			SetReached = function(reached: boolean)
				local tone = Theme.Tones[if reached then "Lime" else "Navy"]
				plateGradient.Color = ColorSequence.new(tone.Top, tone.Bottom)
				road.BackgroundColor3 = if reached then tone.Bottom else Theme.Palette.Well
			end,
		}
	end
end

local function refresh()
	local pass = state
	if not pass or not window or not window.IsOpen() then
		return
	end
	for tier, column in columns do
		local key = tostring(tier)
		local reached = tier <= pass.Tier
		column.SetReached(reached)
		column.Free.Set(
			if pass.ClaimedFree[key] == true then "Claimed" elseif reached then "Ready" else "Later"
		)
		column.Premium.Set(
			if pass.ClaimedPremium[key] == true
				then "Claimed"
				elseif not pass.Premium then "Locked"
				elseif reached then "Ready"
				else "Later"
		)
	end
	local isMax = pass.Tier >= SeasonPassConfig.TierCount
	local intoTier = pass.XP % SeasonPassConfig.XpPerTier
	if xpBar then
		if isMax then
			xpBar.Set(1, "ALL TIERS REACHED!")
		else
			xpBar.Set(
				intoTier / SeasonPassConfig.XpPerTier,
				string.format(
					"TIER %d   %d / %d XP",
					pass.Tier,
					intoTier,
					SeasonPassConfig.XpPerTier
				)
			)
		end
	end
	if premiumLock then
		premiumLock.Visible = not pass.Premium
	end
	if premiumButton then
		premiumButton.Instance.Visible = not pass.Premium
	end
	if skipButton then
		skipButton.Instance.Visible = not isMax
	end
	if unlockButton then
		unlockButton.Instance.Visible = not (isMax and pass.Premium)
	end
end

local function showTime()
	if timerLabel and state then
		timerLabel.Text = "Ends in "
			.. UiKit.FormatTime(state.EndsAt - Workspace:GetServerTimeNow())
	end
end

-- One finished tier stays visible to the left of the next goal
local function scrollToCurrentTier()
	if tierScroller and state then
		tierScroller.CanvasPosition =
			Vector2.new(math.max(0, state.Tier - 1) * (COLUMN_WIDTH + COLUMN_GAP), 0)
	end
end

local function buyButton(
	parent: Instance,
	id: DevProductConfig.DevProductId,
	text: string,
	tone: Theme.ToneName,
	icon: string,
	order: number
): UiKit.Button
	local def = DevProductConfig.GetById(id)
	return UiKit.Button(parent, {
		Text = string.format("%s  %s", text, UiKit.Robux(if def then def.RobuxPrice else 0)),
		Icon = icon,
		IconSize = 38,
		Tone = tone,
		Size = UDim2.new(1 / 3, -10, 0, 54),
		Order = order,
		Max = 20,
		OnActivated = function()
			Remotes.GetEvent(Remotes.EventNames.RequestPromptDevProduct):FireServer(id)
		end,
	})
end

local function buildLane(parent: Frame, premium: boolean)
	local tone = Theme.Tones[if premium then "Gold" else "Cyan"]
	local lane = Instance.new("Frame")
	lane.Name = if premium then "PremiumLane" else "FreeLane"
	lane.AnchorPoint = Vector2.new(0, if premium then 1 else 0)
	lane.Position = UDim2.fromScale(0, if premium then 1 else 0)
	lane.Size = UDim2.new(1, 0, 0.5, -TRACK_HEIGHT / 2 - 4)
	lane.BorderSizePixel = 0
	lane.ZIndex = 5
	Theme.AddCorner(lane, 14)
	Theme.AddGradient(lane, tone.Top, tone.Bottom)
	Theme.AddBorderStroke(lane, nil, 3.2)
	Theme.AddBevel(lane, tone.Lip, 5, 0.4)
	lane.Parent = parent
	local icon = Theme.CreateIcon(
		lane,
		if premium then "Crown" else "Star",
		UDim2.fromScale(0.72, 0.72),
		UDim2.fromScale(0.5, 0.36),
		Vector2.new(0.5, 0.5),
		6
	)
	icon.SizeConstraint = Enum.SizeConstraint.RelativeXX
	UiKit.Text(lane, {
		Text = if premium then "PREMIUM" else "FREE",
		Size = UDim2.new(1, -8, 0, 26),
		Position = UDim2.new(0, 4, 1, -34),
		Max = 19,
		ZIndex = 7,
	})
	if premium then
		premiumLock = Theme.CreateIcon(
			lane,
			"Lock",
			UDim2.fromOffset(38, 38),
			UDim2.new(1, 6, 0, -6),
			Vector2.new(1, 0),
			8
		)
	end
end

function SeasonPassView.Open()
	if window then
		window.SetOpen(true)
	end
end

function SeasonPassView.Init()
	local created = WindowKit.Create({
		Name = "PupuSeasonPassGui",
		Title = SeasonPassConfig.Title,
		Icon = "Ticket",
		Tone = "Purple",
		Size = Vector2.new(920, 600),
	})
	window = created
	janitor:Add(created.Gui)
	local content = created.Content

	xpBar = UiKit.Bar(content, UDim2.new(1, -196, 0, 32), UDim2.fromOffset(4, 8), "Lime", 18)
	Theme.CreateIcon(
		content,
		"Clock",
		UDim2.fromOffset(36, 36),
		UDim2.new(1, -184, 0, 6),
		Vector2.zero,
		6
	)
	timerLabel = UiKit.Text(content, {
		Name = "Timer",
		Text = "",
		Size = UDim2.fromOffset(142, 30),
		Position = UDim2.new(1, -146, 0, 9),
		AlignX = Enum.TextXAlignment.Left,
		Color = Theme.Palette.TextSoft,
		Max = 17,
	})

	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Position = UDim2.fromOffset(0, TOP_HEIGHT)
	track.Size = UDim2.new(1, 0, 1, -TOP_HEIGHT - FOOTER_HEIGHT)
	track.BackgroundTransparency = 1
	track.ZIndex = 3
	track.Parent = content
	local lanes = Instance.new("Frame")
	lanes.Name = "Lanes"
	lanes.Position = UDim2.fromOffset(4, 12)
	lanes.Size = UDim2.new(0, LANE_WIDTH, 1, -28)
	lanes.BackgroundTransparency = 1
	lanes.ZIndex = 5
	lanes.Parent = track
	buildLane(lanes, false)
	buildLane(lanes, true)
	local scroller = UiKit.Scroll(
		track,
		UDim2.new(1, -LANE_WIDTH - 10, 1, 0),
		UDim2.fromOffset(LANE_WIDTH + 10, 0)
	)
	scroller.AutomaticCanvasSize = Enum.AutomaticSize.X
	scroller.ScrollingDirection = Enum.ScrollingDirection.X
	scroller.VerticalScrollBarInset = Enum.ScrollBarInset.None
	UiKit.List(scroller, COLUMN_GAP, Enum.FillDirection.Horizontal)
	tierScroller = scroller

	local footer = Instance.new("Frame")
	footer.Name = "Footer"
	footer.Size = UDim2.new(1, -8, 0, FOOTER_HEIGHT)
	footer.Position = UDim2.new(0, 4, 1, -FOOTER_HEIGHT)
	footer.BackgroundTransparency = 1
	footer.ZIndex = 4
	footer.Parent = content
	UiKit.List(footer, 12, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center)
	premiumButton = buyButton(footer, "SeasonPremium", "PREMIUM", "Gold", "Crown", 1)
	skipButton = buyButton(footer, "SeasonSkipTier", "SKIP TIER", "Cyan", "Bolt", 2)
	unlockButton = buyButton(footer, "SeasonUnlockAll", "UNLOCK ALL", "Pink", "Ticket", 3)

	created.OnOpenChanged(function(open: boolean)
		if open then
			-- Sixty pictures: built only for players who look at the pass
			if #columns == 0 then
				buildTiers(scroller)
			end
			refresh()
			showTime()
			scrollToCurrentTier()
		end
	end)
end

function SeasonPassView.Start()
	janitor:Add(task.spawn(function()
		while true do
			task.wait(1)
			if window and window.IsOpen() then
				showTime()
			end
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
	table.clear(columns)
end

return table.freeze(SeasonPassView)
