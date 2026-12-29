--!strict
-- M11-07a Client UI: 12-Step Free Playtime Gifts Modal & Pulsing GIFTS! HUD Button (Order = 64).
-- Connects to PlaytimeGiftsSync, wires Lobby FreeRewardsChest ProximityPrompt, and lets players
-- claim 12 escalating free session rewards (Cash, Jump Power, 2x Heat & Festive/Brainrot/Creator Eggs!).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local UIFolder = script.Parent
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)

type GiftItemState = {
	Index: number,
	Minutes: number,
	Label: string,
	Claimed: boolean,
	Ready: boolean,
	RemainingSec: number,
}

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()

local modalBackdrop: TextButton? = nil
local modalFrame: Frame? = nil
local modalScale: UIScale? = nil
local gridContainer: Frame? = nil
local openBtn: TextButton? = nil
local readyBadge: TextLabel? = nil
local latestItems: { GiftItemState } = {}
local isOpen = false
local initialized = false

local function formatCountdown(sec: number): string
	local s = math.max(0, math.ceil(sec))
	return string.format("%02d:%02d", math.floor(s / 60), s % 60)
end

local function rebuildGrid()
	local grid = gridContainer
	if not grid then
		return
	end
	for _, c in grid:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end

	for _, item in latestItems do
		local card = Instance.new("TextButton")
		card.Name = "Gift_" .. tostring(item.Index)
		card.LayoutOrder = item.Index
		card.Text = ""
		card.AutoButtonColor = false
		card.BorderSizePixel = 0
		card.Parent = grid

		local topCol = if item.Claimed
			then Color3.fromRGB(58, 66, 82)
			elseif item.Ready then Theme.Palette.LimeTop
			else Color3.fromRGB(48, 56, 74)
		local botCol = if item.Claimed
			then Color3.fromRGB(40, 46, 58)
			elseif item.Ready then Theme.Palette.LimeBottom
			else Color3.fromRGB(32, 38, 52)
		local strokeCol = if item.Ready then Theme.Palette.GoldTop else Theme.Palette.OutlineBlack

		Theme.StyleStudButton(card, topCol, botCol, strokeCol, 10, 0.45)

		local stepLbl = Instance.new("TextLabel")
		stepLbl.Size = UDim2.new(1, -10, 0, 20)
		stepLbl.Position = UDim2.fromOffset(5, 5)
		stepLbl.BackgroundTransparency = 1
		stepLbl.Font = Enum.Font.GothamBlack
		stepLbl.Text = string.format("#%d · %dm", item.Index, item.Minutes)
		stepLbl.TextColor3 = Color3.fromRGB(255, 226, 84)
		stepLbl.TextSize = 12
		stepLbl.ZIndex = 6
		stepLbl.Parent = card

		local rewardLbl = Instance.new("TextLabel")
		rewardLbl.Size = UDim2.new(1, -10, 0, 38)
		rewardLbl.Position = UDim2.fromOffset(5, 26)
		rewardLbl.BackgroundTransparency = 1
		rewardLbl.Font = Enum.Font.FredokaOne
		rewardLbl.Text = item.Label
		rewardLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		rewardLbl.TextWrapped = true
		rewardLbl.TextScaled = true
		rewardLbl.ZIndex = 6
		rewardLbl.Parent = card
		Theme.AddTextOutline(rewardLbl, 2.2, Theme.Palette.OutlineBlack)

		local statusLbl = Instance.new("TextLabel")
		statusLbl.Size = UDim2.new(1, -10, 0, 22)
		statusLbl.Position = UDim2.new(0, 5, 1, -26)
		statusLbl.BackgroundTransparency = 1
		statusLbl.Font = Enum.Font.FredokaOne
		statusLbl.Text = if item.Claimed
			then "CLAIMED ✓"
			elseif item.Ready then "CLAIM!"
			else formatCountdown(item.RemainingSec)
		statusLbl.TextColor3 = if item.Claimed
			then Color3.fromRGB(165, 180, 205)
			elseif item.Ready then Color3.fromRGB(255, 245, 120)
			else Color3.fromRGB(190, 212, 242)
		statusLbl.TextSize = 15
		statusLbl.ZIndex = 6
		statusLbl.Parent = card
		Theme.AddTextOutline(statusLbl, 2.0, Theme.Palette.OutlineBlack)

		if item.Ready then
			card.Activated:Connect(function()
				Remotes.GetEvent(Remotes.EventNames.RequestClaimPlaytimeGift):FireServer(item.Index)
			end)
		end
	end
end

local function setOpen(open: boolean)
	isOpen = open
	if modalBackdrop then
		modalBackdrop.Visible = open
	end
	if modalFrame then
		modalFrame.Visible = open
	end
	if open then
		rebuildGrid()
		if modalScale then
			modalScale.Scale = 0.88
			TweenService:Create(
				modalScale,
				TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1 }
			):Play()
		end
	end
end

local function buildUi()
	local pg = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuPlaytimeGiftsGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 16
	gui.Parent = pg
	janitor:Add(gui)

	-- [DEV 1] M14-06: Cleanly spaced below SimulatorLeftDock (Y=0.36) with responsive UIScale!
	local btn = Instance.new("TextButton")
	btn.Name = "GiftsHudButton"
	btn.Size = UDim2.fromOffset(176, 40)
	btn.Position = UDim2.new(0, 14, 0.36, 166)
	btn.Text = ""
	btn.ZIndex = 4
	btn.Parent = gui
	Theme.StyleStudButton(
		btn,
		Theme.Palette.PinkTop,
		Theme.Palette.PinkBottom,
		Theme.Palette.OutlinePurple,
		10,
		0.42
	)
	openBtn = btn

	local btnScale = Instance.new("UIScale")
	btnScale.Scale = 1
	btnScale.Parent = btn
	local function updateGiftBtnScale()
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local s = math.clamp(cam.ViewportSize.Y / 800, 0.74, 1.0)
		btnScale.Scale = s
		btn.Position = UDim2.new(0, 14, 0.36, math.floor(166 * s + 0.5))
	end
	updateGiftBtnScale()
	local camRef = Workspace.CurrentCamera
	if camRef then
		janitor:Add(camRef:GetPropertyChangedSignal("ViewportSize"):Connect(updateGiftBtnScale))
	end

	local bLbl = Instance.new("TextLabel")
	bLbl.Size = UDim2.new(1, -12, 1, -6)
	bLbl.Position = UDim2.fromOffset(6, 3)
	bLbl.BackgroundTransparency = 1
	bLbl.Font = Enum.Font.FredokaOne
	bLbl.Text = "FREE GIFTS (12)"
	bLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	bLbl.TextScaled = true
	bLbl.ZIndex = 6
	bLbl.Parent = btn
	Theme.AddTextOutline(bLbl, 2.4, Theme.Palette.OutlineBlack)

	local badge = Instance.new("TextLabel")
	badge.Name = "ReadyBadge"
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Size = UDim2.fromOffset(30, 22)
	badge.Position = UDim2.new(1, 6, 0, -6)
	badge.BackgroundColor3 = Theme.Palette.LimeTop
	badge.Font = Enum.Font.FredokaOne
	badge.Text = "1"
	badge.TextColor3 = Color3.fromRGB(255, 255, 255)
	badge.TextSize = 14
	badge.Visible = false
	badge.ZIndex = 8
	badge.Parent = btn
	Theme.AddCorner(badge, 8)
	Theme.AddBorderStroke(badge, Theme.Palette.OutlineBlack, 2.2, 0)
	Theme.AddTextOutline(badge, 2.0, Theme.Palette.OutlineBlack)
	readyBadge = badge

	janitor:Add(btn.Activated:Connect(function()
		setOpen(not isOpen)
	end))

	-- Modal Backdrop + Studded Cartoon Gifts Window
	local scrim = Instance.new("TextButton")
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	scrim.BackgroundTransparency = 0.45
	scrim.Text = ""
	scrim.AutoButtonColor = false
	scrim.Visible = false
	scrim.ZIndex = 10
	scrim.Parent = gui
	modalBackdrop = scrim
	janitor:Add(scrim.Activated:Connect(function()
		setOpen(false)
	end))

	local modal = Instance.new("Frame")
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Size = UDim2.fromOffset(660, 440)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.BorderSizePixel = 0
	modal.Visible = false
	modal.ZIndex = 12
	modal.Parent = gui
	Theme.AddCorner(modal, 16)
	Theme.AddGradient(modal, Theme.Palette.CardBgTop, Theme.Palette.CardBgBottom, 90)
	Theme.AddBorderStroke(modal, Theme.Palette.OutlineBlack, 4.0, 0)
	modalFrame = modal

	local sc = Instance.new("UIScale")
	sc.Scale = 1
	sc.Parent = modal
	modalScale = sc

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 56)
	header.BorderSizePixel = 0
	header.ZIndex = 13
	header.Parent = modal
	Theme.AddCorner(header, 14)
	Theme.AddGradient(header, Theme.Palette.PinkTop, Theme.Palette.PinkBottom, 90)
	Theme.AddBorderStroke(header, Theme.Palette.OutlineBlack, 3.2, 0)

	local hTitle = Instance.new("TextLabel")
	hTitle.Size = UDim2.new(1, -80, 1, -8)
	hTitle.Position = UDim2.fromOffset(18, 4)
	hTitle.BackgroundTransparency = 1
	hTitle.Font = Enum.Font.FredokaOne
	hTitle.Text = "FREE PLAYTIME GIFTS (12 REWARDS!)"
	hTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	hTitle.TextXAlignment = Enum.TextXAlignment.Left
	hTitle.TextScaled = true
	hTitle.ZIndex = 14
	hTitle.Parent = header
	Theme.AddTextOutline(hTitle, 3.0, Theme.Palette.OutlineBlack)

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Size = UDim2.fromOffset(42, 42)
	closeBtn.Position = UDim2.new(1, -8, 0.5, 0)
	closeBtn.Text = "X"
	closeBtn.Font = Enum.Font.FredokaOne
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.TextSize = 24
	closeBtn.ZIndex = 15
	closeBtn.Parent = header
	Theme.StyleStudButton(
		closeBtn,
		Color3.fromRGB(255, 76, 86),
		Color3.fromRGB(198, 32, 46),
		Theme.Palette.OutlineBlack,
		10,
		0.35
	)
	janitor:Add(closeBtn.Activated:Connect(function()
		setOpen(false)
	end))

	local grid = Instance.new("Frame")
	grid.Size = UDim2.new(1, -28, 1, -76)
	grid.Position = UDim2.fromOffset(14, 66)
	grid.BackgroundTransparency = 1
	grid.ZIndex = 13
	grid.Parent = modal
	gridContainer = grid

	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(150, 108)
	layout.CellPadding = UDim2.fromOffset(10, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = grid
end

local function bindChest(chest: Instance)
	local body = chest:FindFirstChild("ChestBody")
	local prompt = if body then body:FindFirstChild("PlaytimeChestPrompt") else nil
	if prompt and prompt:IsA("ProximityPrompt") then
		janitor:Add(prompt.Triggered:Connect(function()
			setOpen(true)
		end))
	end
end

local PlaytimeGiftView = {
	Order = 64,
}

function PlaytimeGiftView.Init()
	if initialized then
		return
	end
	initialized = true
	buildUi()
end

function PlaytimeGiftView.Start()
	for _, c in CollectionService:GetTagged("PlaytimeGiftChest") do
		bindChest(c)
	end
	janitor:Add(CollectionService:GetInstanceAddedSignal("PlaytimeGiftChest"):Connect(bindChest))

	janitor:Add(localPlayer:GetAttributeChangedSignal("InRunZone"):Connect(function()
		if openBtn then
			openBtn.Visible = localPlayer:GetAttribute("InRunZone") ~= true
		end
	end))

	local syncRemote = Remotes.WaitForEvent(Remotes.EventNames.PlaytimeGiftsSync, 10)
	if syncRemote then
		janitor:Add(syncRemote.OnClientEvent:Connect(function(payload: unknown)
			if typeof(payload) ~= "table" then
				return
			end
			local d = payload :: { [string]: any }
			if typeof(d.Items) == "table" then
				latestItems = d.Items :: { GiftItemState }
			end
			local readyCount = if typeof(d.ReadyCount) == "number" then d.ReadyCount else 0
			if readyBadge then
				readyBadge.Visible = readyCount > 0
				readyBadge.Text = tostring(readyCount)
			end
			if isOpen then
				rebuildGrid()
			end
		end))
	end
end

function PlaytimeGiftView.Cleanup()
	janitor:Cleanup()
end

return table.freeze(PlaytimeGiftView)
