--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DataFolder = Shared:WaitForChild("Data")
local DailyRewards = require(DataFolder:WaitForChild("DailyRewards") :: ModuleScript)

export type ClientDailyState = {
	Progress: { [string]: number },
	Claimed: { [string]: boolean },
}

type QuestRow = {
	Def: DailyRewards.DailyQuestDef,
	ProgressFill: Frame,
	ProgressText: TextLabel,
	ClaimButton: TextButton,
}

local screenGui: ScreenGui? = nil
local rows: { QuestRow } = {}
local connections: { RBXScriptConnection } = {}
local onClaimCallback: ((questId: string) -> ())? = nil
local onCloseCallback: (() -> ())? = nil

local function makeCorner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function makeStroke(parent: GuiObject, color: Color3, thickness: number)
	local st = Instance.new("UIStroke")
	st.Color = color
	st.Thickness = thickness
	st.Parent = parent
end

local DailyQuestView = {}

function DailyQuestView.Init()
	if screenGui then
		return
	end

	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "PatrykDailyQuestGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 15
	gui.Enabled = false
	gui.Parent = playerGui
	screenGui = gui

	local backdrop = Instance.new("Frame")
	backdrop.Name = "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(10, 12, 20)
	backdrop.BackgroundTransparency = 0.45
	backdrop.BorderSizePixel = 0
	backdrop.Parent = gui

	local card = Instance.new("Frame")
	card.Name = "QuestCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(470, 410)
	card.BackgroundColor3 = Color3.fromRGB(22, 26, 40)
	card.BorderSizePixel = 0
	card.Parent = backdrop
	makeCorner(card, 18)
	makeStroke(card, Color3.fromRGB(90, 235, 160), 2.5)

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, -60, 0, 44)
	title.Position = UDim2.fromOffset(20, 10)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.Text = "DAILY QUESTS"
	title.TextColor3 = Color3.fromRGB(95, 245, 165)
	title.TextSize = 26
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = card

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseButton"
	closeBtn.Size = UDim2.fromOffset(36, 36)
	closeBtn.Position = UDim2.new(1, -46, 0, 14)
	closeBtn.BackgroundColor3 = Color3.fromRGB(220, 60, 75)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.TextSize = 18
	closeBtn.Parent = card
	makeCorner(closeBtn, 10)
	table.insert(
		connections,
		closeBtn.Activated:Connect(function()
			DailyQuestView.Close()
			if onCloseCallback then
				onCloseCallback()
			end
		end)
	)

	local listFrame = Instance.new("Frame")
	listFrame.Name = "QuestList"
	listFrame.Size = UDim2.new(1, -36, 1, -76)
	listFrame.Position = UDim2.fromOffset(18, 62)
	listFrame.BackgroundTransparency = 1
	listFrame.Parent = card

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 12)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = listFrame

	table.clear(rows)
	for index, def in DailyRewards.DailyQuests do
		local row = Instance.new("Frame")
		row.Name = "Quest_" .. def.Id
		row.LayoutOrder = index
		row.Size = UDim2.new(1, 0, 0, 100)
		row.BackgroundColor3 = Color3.fromRGB(32, 38, 56)
		row.BorderSizePixel = 0
		row.Parent = listFrame
		makeCorner(row, 12)
		makeStroke(row, Color3.fromRGB(56, 66, 94), 1.5)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -135, 0, 24)
		nameLbl.Position = UDim2.fromOffset(14, 10)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.Text = def.Title
		nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		nameLbl.TextSize = 18
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Parent = row

		local descLbl = Instance.new("TextLabel")
		descLbl.Size = UDim2.new(1, -135, 0, 20)
		descLbl.Position = UDim2.fromOffset(14, 34)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = Enum.Font.Gotham
		descLbl.Text = string.format("%s  (+%d Coins)", def.Description, def.RewardCoins)
		descLbl.TextColor3 = Color3.fromRGB(185, 200, 225)
		descLbl.TextSize = 13
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.Parent = row

		local barBg = Instance.new("Frame")
		barBg.Size = UDim2.new(1, -145, 0, 22)
		barBg.Position = UDim2.fromOffset(14, 64)
		barBg.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
		barBg.BorderSizePixel = 0
		barBg.Parent = row
		makeCorner(barBg, 8)

		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = Color3.fromRGB(70, 215, 145)
		fill.BorderSizePixel = 0
		fill.Parent = barBg
		makeCorner(fill, 8)

		local progLbl = Instance.new("TextLabel")
		progLbl.Size = UDim2.fromScale(1, 1)
		progLbl.BackgroundTransparency = 1
		progLbl.Font = Enum.Font.GothamBold
		progLbl.Text = string.format("0 / %d", def.Goal)
		progLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		progLbl.TextSize = 13
		progLbl.ZIndex = 2
		progLbl.Parent = barBg

		local claimBtn = Instance.new("TextButton")
		claimBtn.Name = "ClaimButton"
		claimBtn.AnchorPoint = Vector2.new(1, 0.5)
		claimBtn.Position = UDim2.new(1, -12, 0.5, 0)
		claimBtn.Size = UDim2.fromOffset(106, 44)
		claimBtn.BackgroundColor3 = Color3.fromRGB(65, 72, 92)
		claimBtn.Font = Enum.Font.FredokaOne
		claimBtn.Text = "In Progress"
		claimBtn.TextColor3 = Color3.fromRGB(210, 215, 230)
		claimBtn.TextSize = 16
		claimBtn.Parent = row
		makeCorner(claimBtn, 10)

		table.insert(
			connections,
			claimBtn.Activated:Connect(function()
				if onClaimCallback then
					onClaimCallback(def.Id)
				end
			end)
		)

		table.insert(rows, {
			Def = def,
			ProgressFill = fill,
			ProgressText = progLbl,
			ClaimButton = claimBtn,
		})
	end
end

function DailyQuestView.SetCallbacks(onClaim: (string) -> (), onClose: () -> ())
	onClaimCallback = onClaim
	onCloseCallback = onClose
end

function DailyQuestView.Update(state: ClientDailyState)
	for _, row in rows do
		local id = row.Def.Id
		local progress = math.clamp(state.Progress[id] or 0, 0, row.Def.Goal)
		local claimed = state.Claimed[id] == true
		local ratio = if row.Def.Goal > 0 then progress / row.Def.Goal else 1

		row.ProgressFill.Size = UDim2.fromScale(ratio, 1)
		row.ProgressText.Text = string.format("%d / %d", progress, row.Def.Goal)

		if claimed then
			row.ClaimButton.Active = false
			row.ClaimButton.Text = "Claimed"
			row.ClaimButton.BackgroundColor3 = Color3.fromRGB(36, 95, 78)
			row.ClaimButton.TextColor3 = Color3.fromRGB(190, 245, 225)
		elseif progress >= row.Def.Goal then
			row.ClaimButton.Active = true
			row.ClaimButton.Text = "CLAIM!"
			row.ClaimButton.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
			row.ClaimButton.TextColor3 = Color3.fromRGB(255, 255, 255)
		else
			row.ClaimButton.Active = false
			row.ClaimButton.Text = "In Progress"
			row.ClaimButton.BackgroundColor3 = Color3.fromRGB(65, 72, 92)
			row.ClaimButton.TextColor3 = Color3.fromRGB(195, 202, 220)
		end
	end
end

function DailyQuestView.Open(state: ClientDailyState)
	DailyQuestView.Update(state)
	if screenGui then
		screenGui.Enabled = true
	end
end

function DailyQuestView.Close()
	if screenGui then
		screenGui.Enabled = false
	end
end

function DailyQuestView.IsOpen(): boolean
	return screenGui ~= nil and screenGui.Enabled
end

function DailyQuestView.Destroy()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	if screenGui then
		screenGui:Destroy()
		screenGui = nil
	end
	table.clear(rows)
end

return DailyQuestView
