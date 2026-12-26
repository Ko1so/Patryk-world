--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local UIFolder = ClientRoot:WaitForChild("UI")
local CodesAndTitlesView = require(UIFolder:WaitForChild("CodesAndTitlesView") :: ModuleScript)
local LiveEventBannerView = require(UIFolder:WaitForChild("LiveEventBannerView") :: ModuleScript)

local StateController = require(script.Parent:WaitForChild("StateController") :: ModuleScript)

local TAG_CODES_STAND = "CodesTitlesStand"

local localPlayer = Players.LocalPlayer

local screenGui: ScreenGui? = nil
local bannerView: LiveEventBannerView.LiveEventBannerInstance? = nil
local modalView: CodesAndTitlesView.CodesAndTitlesViewInstance? = nil
local quickButton: TextButton? = nil

local redeemRemote: RemoteEvent? = nil
local equipTitleRemote: RemoteEvent? = nil
local reqTitlesRemote: RemoteEvent? = nil
local reqLiveRemote: RemoteEvent? = nil

local standConnections: { [Instance]: RBXScriptConnection } = {}
local globalConnections: { RBXScriptConnection } = {}
local unsubscribeState: (() -> ())? = nil
local countdownThread: thread? = nil
local shuttingDown = false
local lastActionAt = 0

local function checkDebounce(): boolean
	local now = os.clock()
	if now - lastActionAt < Config.DefaultActionCooldownSeconds then
		return false
	end
	lastActionAt = now
	return true
end

local function bindCodesStand(inst: Instance)
	if standConnections[inst] then
		return
	end
	local prompt = inst:FindFirstChildOfClass("ProximityPrompt")
		or inst:FindFirstChild("OpenCodesTitlesPrompt", true)
	if not prompt or not prompt:IsA("ProximityPrompt") then
		return
	end
	standConnections[inst] = prompt.Triggered:Connect(function(triggerPlayer: Player)
		if triggerPlayer ~= localPlayer then
			return
		end
		if modalView then
			modalView:SetOpen(true, "Codes")
		end
		if reqTitlesRemote then
			reqTitlesRemote:FireServer()
		end
	end)
end

local function createQuickButton(parent: Instance): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = "CodesTitlesQuickBtn"
	btn.AnchorPoint = Vector2.new(0, 0.5)
	btn.Position = UDim2.new(0, 14, 0.5, 92)
	btn.Size = UDim2.fromOffset(124, 34)
	btn.BackgroundColor3 = UIConfig.Colors.PanelBg
	btn.BackgroundTransparency = 0.08
	btn.Font = UIConfig.Fonts.Heading
	btn.Text = "CODES & TITLES"
	btn.TextColor3 = Color3.fromRGB(95, 255, 145)
	btn.TextSize = 12
	btn.ZIndex = 16
	btn.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UIConfig.CornerRadius.Small
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(95, 255, 145)
	stroke.Thickness = 1.6
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = btn

	btn.Activated:Connect(function()
		if not modalView then
			return
		end
		local nextOpen = not modalView:IsOpen()
		modalView:SetOpen(nextOpen, "Codes")
		if nextOpen and reqTitlesRemote then
			reqTitlesRemote:FireServer()
		end
	end)

	return btn
end

local LiveOpsController = {
	Order = 72,
}

function LiveOpsController.Init() end

function LiveOpsController.Start()
	if workspace:FindFirstChild("World") then
		return
	end
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "PatrykLiveOpsGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 18
	gui.Parent = playerGui
	screenGui = gui

	bannerView = LiveEventBannerView.new(gui)
	modalView = CodesAndTitlesView.new(gui, {
		OnRedeemCode = function(code: string)
			if not checkDebounce() or not redeemRemote then
				return
			end
			redeemRemote:FireServer({ Code = code })
		end,
		OnEquipTitle = function(titleId: string)
			if not checkDebounce() or not equipTitleRemote then
				return
			end
			equipTitleRemote:FireServer({ TitleId = titleId })
		end,
	})
	quickButton = createQuickButton(gui)

	-- Bind Lobby CodesTitlesStand ProximityPrompts
	for _, inst in CollectionService:GetTagged(TAG_CODES_STAND) do
		bindCodesStand(inst)
	end
	table.insert(
		globalConnections,
		CollectionService:GetInstanceAddedSignal(TAG_CODES_STAND):Connect(bindCodesStand)
	)
	table.insert(
		globalConnections,
		CollectionService:GetInstanceRemovedSignal(TAG_CODES_STAND):Connect(function(inst: Instance)
			local conn = standConnections[inst]
			if conn then
				conn:Disconnect()
				standConnections[inst] = nil
			end
		end)
	)

	-- Hide banner while Boss HUD occupies top center, and show quick button only in Lobby
	unsubscribeState = StateController.Subscribe(function(state)
		local inBoss = state.GameState == "BossFight" or state.GameState == "BossRush"
		if bannerView then
			bannerView:SetSuppressed(inBoss)
		end
		if quickButton then
			quickButton.Visible = state.GameState == "Lobby"
		end
		if inBoss and modalView and modalView:IsOpen() then
			modalView:SetOpen(false)
		end
	end)

	-- Connect LiveOps remotes asynchronously so startup never blocks
	task.spawn(function()
		redeemRemote = Registry.WaitForEvent("RequestRedeemCode", 10)
		equipTitleRemote = Registry.WaitForEvent("RequestEquipTitle", 10)
		reqTitlesRemote = Registry.WaitForEvent("RequestTitlesState", 10)
		reqLiveRemote = Registry.WaitForEvent("RequestLiveEventState", 10)

		local liveSync = Registry.WaitForEvent("LiveEventSync", 10)
		if liveSync and not shuttingDown then
			table.insert(
				globalConnections,
				liveSync.OnClientEvent:Connect(function(payload: unknown)
					if typeof(payload) == "table" and bannerView then
						bannerView:Update(payload :: LiveEventBannerView.LiveEventPayload)
					end
				end)
			)
		end

		local titlesSync = Registry.WaitForEvent("TitlesSync", 10)
		if titlesSync and not shuttingDown then
			table.insert(
				globalConnections,
				titlesSync.OnClientEvent:Connect(function(payload: unknown)
					if typeof(payload) == "table" and modalView then
						modalView:UpdateTitles(payload :: CodesAndTitlesView.TitlesStatePayload)
					end
				end)
			)
		end

		local promoResult = Registry.WaitForEvent("PromoCodeResult", 10)
		if promoResult and not shuttingDown then
			table.insert(
				globalConnections,
				promoResult.OnClientEvent:Connect(function(payload: unknown)
					if typeof(payload) == "table" and modalView then
						modalView:ShowPromoResult(payload :: CodesAndTitlesView.PromoResultPayload)
					end
				end)
			)
		end

		if reqLiveRemote and not shuttingDown then
			reqLiveRemote:FireServer()
		end
		if reqTitlesRemote and not shuttingDown then
			reqTitlesRemote:FireServer()
		end
	end)

	countdownThread = task.spawn(function()
		while not shuttingDown do
			task.wait(1)
			if shuttingDown then
				break
			end
			if bannerView then
				bannerView:TickCountdown()
			end
		end
	end)
end

function LiveOpsController.OnShutdown()
	shuttingDown = true
	if countdownThread then
		task.cancel(countdownThread)
		countdownThread = nil
	end
	if unsubscribeState then
		unsubscribeState()
		unsubscribeState = nil
	end
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)
	for inst, conn in standConnections do
		conn:Disconnect()
		standConnections[inst] = nil
	end
	if bannerView then
		bannerView:Destroy()
		bannerView = nil
	end
	if modalView then
		modalView:Destroy()
		modalView = nil
	end
	if screenGui then
		screenGui:Destroy()
		screenGui = nil
	end
	quickButton = nil
end

return table.freeze(LiveOpsController)
