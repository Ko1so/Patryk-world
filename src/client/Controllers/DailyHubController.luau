--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local DailyRewards = require(DataFolder:WaitForChild("DailyRewards") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local UIFolder = ClientRoot:WaitForChild("UI")
local DailyQuestView = require(UIFolder:WaitForChild("DailyQuestView") :: ModuleScript)
local DailyWheelView = require(UIFolder:WaitForChild("DailyWheelView") :: ModuleScript)

local DAILY_WHEEL_STAND_TAG = "DailyWheelStand"

local localPlayer = Players.LocalPlayer

local dailyState: DailyQuestView.ClientDailyState = {
	Progress = {},
	Claimed = {},
}
local nextFreeSpinAt = 0
local isPupupomppuMode = false

local dockGui: ScreenGui? = nil
local wheelDot: Frame? = nil
local questDot: Frame? = nil

local spinRemote: RemoteEvent? = nil
local claimRemote: RemoteEvent? = nil
local connections: { RBXScriptConnection } = {}
local promptConnections: { [Instance]: RBXScriptConnection } = {}
local tickerThread: thread? = nil

local function hasUnclaimedQuest(): boolean
	for _, def in DailyRewards.DailyQuests do
		local progress = dailyState.Progress[def.Id] or 0
		local claimed = dailyState.Claimed[def.Id] == true
		if not claimed and progress >= def.Goal then
			return true
		end
	end
	return false
end

local function refreshNotificationDots()
	if wheelDot then
		wheelDot.Visible = os.time() >= nextFreeSpinAt
	end
	if questDot then
		questDot.Visible = hasUnclaimedQuest()
	end
end

local function openWheelModal()
	if not isPupupomppuMode then
		DailyQuestView.Close()
	end
	DailyWheelView.Open(nextFreeSpinAt)
end

local function openQuestModal()
	if isPupupomppuMode then
		return
	end
	DailyWheelView.Close()
	DailyQuestView.Open(dailyState)
end

local function makeDockButton(
	parent: GuiObject,
	name: string,
	text: string,
	bgColor: Color3,
	layoutOrder: number
): (TextButton, Frame)
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.LayoutOrder = layoutOrder
	btn.Size = UDim2.fromOffset(112, 38)
	btn.BackgroundColor3 = bgColor
	btn.Font = Enum.Font.GothamBlack
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.TextSize = 15
	btn.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(16, 20, 32)
	stroke.Thickness = 2
	stroke.Parent = btn

	local dot = Instance.new("Frame")
	dot.Name = "NotifyDot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(1, -4, 0, 4)
	dot.Size = UDim2.fromOffset(12, 12)
	dot.BackgroundColor3 = Color3.fromRGB(34, 230, 110)
	dot.BorderSizePixel = 0
	dot.Visible = false
	dot.Parent = btn

	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(1, 0)
	dotCorner.Parent = dot

	return btn, dot
end

local function buildQuickDock()
	if dockGui then
		return
	end

	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "PatrykDailyDock"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = playerGui
	dockGui = gui

	local frame = Instance.new("Frame")
	frame.Name = "DockFrame"
	frame.Position = UDim2.new(0, 12, 0.5, -46)
	frame.Size = UDim2.fromOffset(116, 88)
	frame.BackgroundTransparency = 1
	frame.Parent = gui

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame

	local wBtn, wDot =
		makeDockButton(frame, "WheelQuickBtn", "DAILY WHEEL", Color3.fromRGB(235, 145, 30), 1)
	local qBtn, qDot =
		makeDockButton(frame, "QuestQuickBtn", "QUESTS", Color3.fromRGB(45, 155, 225), 2)
	wheelDot = wDot
	questDot = qDot

	wBtn.Activated:Connect(function()
		if DailyWheelView.IsOpen() then
			DailyWheelView.Close()
		else
			openWheelModal()
		end
	end)

	qBtn.Activated:Connect(function()
		if DailyQuestView.IsOpen() then
			DailyQuestView.Close()
		else
			openQuestModal()
		end
	end)
end

local function bindWheelStand(inst: Instance)
	if promptConnections[inst] then
		return
	end

	local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt then
		return
	end

	promptConnections[inst] = prompt.Triggered:Connect(function(triggerPlayer: Player)
		if triggerPlayer == localPlayer then
			openWheelModal()
		end
	end)
end

local DailyHubController = {
	Order = 67,
}

function DailyHubController.OpenWheel()
	openWheelModal()
end

function DailyHubController.CloseWheel()
	DailyWheelView.Close()
end

function DailyHubController.ToggleWheel()
	if DailyWheelView.IsOpen() then
		DailyWheelView.Close()
	else
		openWheelModal()
	end
end

function DailyHubController.IsFreeSpinReady(): boolean
	return os.time() >= nextFreeSpinAt
end

function DailyHubController.GetNextFreeSpinAt(): number
	return nextFreeSpinAt
end

function DailyHubController.Init()
	isPupupomppuMode = Workspace:FindFirstChild("World") ~= nil

	-- Daily Wheel is active in BOTH Pupupomppu (opened via modern HUD Wheel button) & Legacy!
	DailyWheelView.Init()
	DailyWheelView.SetCallbacks(function(usePaidSpin: boolean)
		if spinRemote then
			spinRemote:FireServer({ UsePaidSpin = usePaidSpin })
		end
	end, function() end)

	-- Keep legacy PatrykDailyDock & DailyQuestView hidden in Pupupomppu mode to avoid UI overlap
	if not isPupupomppuMode then
		DailyQuestView.Init()
		buildQuickDock()
		DailyQuestView.SetCallbacks(function(questId: string)
			if claimRemote then
				claimRemote:FireServer({ QuestId = questId })
			end
		end, function() end)
	end
end

function DailyHubController.Start()
	local attrFree = localPlayer:GetAttribute("NextFreeSpinAt")
	if typeof(attrFree) == "number" then
		nextFreeSpinAt = attrFree
	end
	refreshNotificationDots()

	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("NextFreeSpinAt"):Connect(function()
			local updated = localPlayer:GetAttribute("NextFreeSpinAt")
			if typeof(updated) == "number" then
				nextFreeSpinAt = updated
				if DailyWheelView.IsOpen() then
					DailyWheelView.UpdateCooldown(nextFreeSpinAt)
				end
				refreshNotificationDots()
			end
		end)
	)

	for _, inst in CollectionService:GetTagged(DAILY_WHEEL_STAND_TAG) do
		bindWheelStand(inst)
	end
	table.insert(
		connections,
		CollectionService:GetInstanceAddedSignal(DAILY_WHEEL_STAND_TAG):Connect(bindWheelStand)
	)
	table.insert(
		connections,
		CollectionService:GetInstanceRemovedSignal(DAILY_WHEEL_STAND_TAG)
			:Connect(function(inst: Instance)
				local conn = promptConnections[inst]
				if conn then
					conn:Disconnect()
					promptConnections[inst] = nil
				end
			end)
	)

	task.spawn(function()
		spinRemote = Registry.WaitForEvent("RequestSpinDailyWheel", 10)
		if not isPupupomppuMode then
			claimRemote = Registry.WaitForEvent("RequestClaimDailyQuest", 10)
		end

		local stateSync = Registry.WaitForEvent("DailyStateSync", 10)
		if stateSync then
			table.insert(
				connections,
				stateSync.OnClientEvent:Connect(function(payload: unknown)
					if typeof(payload) ~= "table" then
						return
					end
					local data = payload :: { [string]: unknown }
					if typeof(data.Progress) == "table" then
						dailyState.Progress = data.Progress :: { [string]: number }
					end
					if typeof(data.Claimed) == "table" then
						dailyState.Claimed = data.Claimed :: { [string]: boolean }
					end
					if typeof(data.NextFreeSpinAt) == "number" then
						nextFreeSpinAt = data.NextFreeSpinAt :: number
					end

					if not isPupupomppuMode and DailyQuestView.IsOpen() then
						DailyQuestView.Update(dailyState)
					end
					if DailyWheelView.IsOpen() then
						DailyWheelView.UpdateCooldown(nextFreeSpinAt)
					end
					refreshNotificationDots()
				end)
			)
		end

		local wheelResult = Registry.WaitForEvent("DailyWheelResult", 10)
		if wheelResult then
			table.insert(
				connections,
				wheelResult.OnClientEvent:Connect(function(payload: unknown)
					if typeof(payload) ~= "table" then
						return
					end
					local data = payload :: { [string]: unknown }
					if typeof(data.NextFreeSpinAt) == "number" then
						nextFreeSpinAt = data.NextFreeSpinAt :: number
					end
					if typeof(data.Error) == "string" then
						if not DailyWheelView.IsOpen() then
							openWheelModal()
						end
						DailyWheelView.UpdateCooldown(nextFreeSpinAt)
						DailyWheelView.ShowError(data.Error :: string)
						refreshNotificationDots()
						return
					end
					local sectorIdx = if typeof(data.SectorIndex) == "number"
						then data.SectorIndex :: number
						else 1
					local label = if typeof(data.RewardLabel) == "string"
						then data.RewardLabel :: string
						else "Reward!"

					if not DailyWheelView.IsOpen() then
						openWheelModal()
					end
					DailyWheelView.PlaySpinResult(sectorIdx, label, nextFreeSpinAt)
					refreshNotificationDots()
				end)
			)
		end
	end)

	-- 1 Hz countdown refresh while open
	tickerThread = task.spawn(function()
		while true do
			task.wait(1)
			if DailyWheelView.IsOpen() then
				DailyWheelView.UpdateCooldown(nextFreeSpinAt)
			end
			refreshNotificationDots()
		end
	end)
end

function DailyHubController.Cleanup()
	if tickerThread then
		task.cancel(tickerThread)
		tickerThread = nil
	end
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	for inst, conn in promptConnections do
		conn:Disconnect()
		promptConnections[inst] = nil
	end
	DailyWheelView.Destroy()
	DailyQuestView.Destroy()
	if dockGui then
		dockGui:Destroy()
		dockGui = nil
	end
end

return table.freeze(DailyHubController)
