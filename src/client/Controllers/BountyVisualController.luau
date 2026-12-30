--!strict
-- [M15 DEV 3] BountyVisualController (Order = 66)
-- Renders a flaming golden "BOUNTY (xN)" overhead crown BillboardGui above any player with an
-- active 3+ Hot Streak (IsBounty == true). Stud-scaled, MaxDistance = 120, zero raw Highlights
-- (100% compliant with HighlightBudgetManager <= 24 cap) and zero memory leaks via Janitor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local BOUNTY_BILLBOARD_NAME = "PupuBountyCrownGui"
local BOUNTY_MAX_DISTANCE = 120

local globalJanitor = Janitor.new()
local playerJanitors: { [Player]: Janitor.Janitor } = {}
local badgeByPlayer: { [Player]: BillboardGui } = {}
local initialized = false

local function destroyBadge(player: Player)
	local existing = badgeByPlayer[player]
	if existing then
		if existing.Parent then
			existing:Destroy()
		end
		badgeByPlayer[player] = nil
	end
end

local function refreshBadgeFor(player: Player)
	local isBounty = player:GetAttribute("IsBounty") == true
	local rawStreak = player:GetAttribute("CurrentStreak")
	local streak = if typeof(rawStreak) == "number" then math.floor(rawStreak) else 0

	if not isBounty or streak < 3 then
		destroyBadge(player)
		return
	end

	local character = player.Character
	if not character then
		destroyBadge(player)
		return
	end
	local head = character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart")
	if not head or not head:IsA("BasePart") then
		destroyBadge(player)
		return
	end

	local gui = badgeByPlayer[player]
	if not gui or not gui.Parent or gui.Adornee ~= head then
		destroyBadge(player)

		local bb = Instance.new("BillboardGui")
		bb.Name = BOUNTY_BILLBOARD_NAME
		bb.Adornee = head
		bb.Size = UDim2.fromScale(8.2, 2.5)
		bb.StudsOffset = Vector3.new(0, 3.6, 0)
		bb.AlwaysOnTop = false
		bb.MaxDistance = BOUNTY_MAX_DISTANCE
		bb.ResetOnSpawn = false
		bb.Parent = head

		local pill = Instance.new("Frame")
		pill.Name = "Pill"
		pill.Size = UDim2.fromScale(1, 1)
		pill.BackgroundColor3 = Color3.fromRGB(36, 16, 18)
		pill.BackgroundTransparency = 0.16
		pill.BorderSizePixel = 0
		pill.Parent = bb

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.45, 0)
		corner.Parent = pill

		local grad = Instance.new("UIGradient")
		grad.Color = ColorSequence.new(Color3.fromRGB(255, 198, 42), Color3.fromRGB(255, 74, 38))
		grad.Rotation = 90
		grad.Parent = pill

		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(255, 240, 128)
		stroke.Thickness = 2.6
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = pill

		local label = Instance.new("TextLabel")
		label.Name = "BountyText"
		label.Size = UDim2.fromScale(0.92, 0.84)
		label.Position = UDim2.fromScale(0.04, 0.08)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBlack
		label.TextColor3 = Color3.fromRGB(255, 255, 255)
		label.TextScaled = true
		label.Parent = pill

		local tStroke = Instance.new("UIStroke")
		tStroke.Color = Color3.fromRGB(22, 12, 14)
		tStroke.Thickness = 2.8
		tStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		tStroke.Parent = label

		local constraint = Instance.new("UITextSizeConstraint")
		constraint.MaxTextSize = 30
		constraint.MinTextSize = 10
		constraint.Parent = label

		badgeByPlayer[player] = bb
		gui = bb
	end

	local pillInst = (gui :: BillboardGui):FindFirstChild("Pill")
	local textLbl = if pillInst then pillInst:FindFirstChild("BountyText") else nil
	if textLbl and textLbl:IsA("TextLabel") then
		textLbl.Text = string.format("BOUNTY (%dx)", streak)
	end
end

local function bindPlayer(player: Player)
	local existing = playerJanitors[player]
	if existing then
		existing:Destroy()
	end
	local pJan = Janitor.new()
	playerJanitors[player] = pJan

	pJan:Add(player:GetAttributeChangedSignal("IsBounty"):Connect(function()
		refreshBadgeFor(player)
	end))
	pJan:Add(player:GetAttributeChangedSignal("CurrentStreak"):Connect(function()
		refreshBadgeFor(player)
	end))
	pJan:Add(player.CharacterAdded:Connect(function()
		task.defer(refreshBadgeFor, player)
	end))
	pJan:Add(player.CharacterRemoving:Connect(function()
		destroyBadge(player)
	end))

	refreshBadgeFor(player)
end

local BountyVisualController = {
	Order = 66,
}

function BountyVisualController.Init()
	if initialized then
		return
	end
	initialized = true
end

function BountyVisualController.Start()
	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end
	globalJanitor:Add(Players.PlayerAdded:Connect(bindPlayer))
	globalJanitor:Add(Players.PlayerRemoving:Connect(function(player: Player)
		destroyBadge(player)
		local pJan = playerJanitors[player]
		if pJan then
			pJan:Destroy()
			playerJanitors[player] = nil
		end
	end))
end

return table.freeze(BountyVisualController)
