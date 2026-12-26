--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local UIFolder = ClientRoot:WaitForChild("UI")
local ShopInventoryView = require(UIFolder:WaitForChild("ShopInventoryView") :: ModuleScript)
local HudController = require(script.Parent:WaitForChild("HudController") :: ModuleScript)
local StateController = require(script.Parent:WaitForChild("StateController") :: ModuleScript)

local SHOP_TAG_TO_TAB: { [string]: Types.GearCategory } = {
	[Registry.CollectionTags.ShoeShop] = "Shoe",
	[Registry.CollectionTags.WeaponShop] = "Weapon",
	[Registry.CollectionTags.PetShop] = "Pet",
}

local localPlayer = Players.LocalPlayer

local shopView: ShopInventoryView.ShopInventoryViewInstance? = nil
local gearHudButton: TextButton? = nil
local requestBuyRemote: RemoteEvent? = nil
local requestEquipRemote: RemoteEvent? = nil

local lastActionAt = 0
local kioskConnections: { [Instance]: RBXScriptConnection } = {}
local connections: { RBXScriptConnection } = {}
local unsubscribeState: (() -> ())? = nil

local function checkActionDebounce(): boolean
	local now = os.clock()
	if now - lastActionAt < Config.DefaultActionCooldownSeconds then
		return false
	end
	lastActionAt = now
	return true
end

local function handleBuy(category: Types.GearCategory, itemId: string)
	if not checkActionDebounce() then
		return
	end

	if StateController.IsMockStateEnabled() then
		StateController.PushLocalToast(
			"Info",
			string.format("Mock: Osto (%s: %s)", category, itemId)
		)
		return
	end

	if requestBuyRemote then
		local payload: Types.BuyGearPayload = {
			Category = category,
			ItemId = itemId,
		}
		requestBuyRemote:FireServer(payload)
	end
end

local function handleEquip(category: Types.GearCategory, itemIdOrInstanceId: string, equip: boolean)
	if not checkActionDebounce() then
		return
	end

	if StateController.IsMockStateEnabled() then
		StateController.PushLocalToast(
			"Info",
			string.format("Mock: Varustaminen (%s: %s)", category, itemIdOrInstanceId)
		)
		return
	end

	if requestEquipRemote then
		local payload: Types.EquipGearPayload = {
			Category = category,
			ItemIdOrInstanceId = itemIdOrInstanceId,
			Equip = equip,
		}
		requestEquipRemote:FireServer(payload)
	end
end

local function bindKiosk(inst: Instance, tab: Types.GearCategory)
	if kioskConnections[inst] then
		return
	end

	local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt then
		return
	end

	kioskConnections[inst] = prompt.Triggered:Connect(function(triggeringPlayer: Player)
		if triggeringPlayer ~= localPlayer then
			return
		end
		if shopView then
			shopView:Open(tab)
		end
	end)
end

local function attachHudGearButton()
	local screenGui = HudController.GetScreenGui()
	if not screenGui then
		return
	end

	local hudRoot = screenGui:FindFirstChild("HudRoot")
	local topRight = if hudRoot then hudRoot:FindFirstChild("TopRightCluster") else nil
	if not topRight or not topRight:IsA("Frame") then
		return
	end

	-- Expand cluster cleanly to accommodate the Gear button alongside Aim & Lobby
	topRight.Size = UDim2.fromOffset(396, 44)

	local existing = topRight:FindFirstChild("GearShopButton")
	if existing then
		existing:Destroy()
	end

	local btn = Instance.new("TextButton")
	btn.Name = "GearShopButton"
	btn.Size = UDim2.fromOffset(118, 42)
	btn.BackgroundColor3 = UIConfig.Colors.PanelBgLight
	btn.BackgroundTransparency = 0.08
	btn.AutoButtonColor = true
	btn.Font = UIConfig.Fonts.Heading
	btn.Text = "VARUSTEET"
	btn.TextColor3 = UIConfig.Colors.AccentGold
	btn.TextSize = 14
	btn.LayoutOrder = 0
	btn.Parent = topRight

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UIConfig.CornerRadius.Medium
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = UIConfig.Colors.AccentGold
	stroke.Thickness = UIConfig.StrokeThickness.Medium
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = btn

	gearHudButton = btn
	table.insert(
		connections,
		btn.Activated:Connect(function()
			if shopView then
				shopView:Toggle(nil)
			end
		end)
	)
end

local ShopInventoryController = {
	Order = 58,
}

function ShopInventoryController.OpenTab(tab: Types.GearCategory)
	if shopView then
		shopView:Open(tab)
	end
end

function ShopInventoryController.Close()
	if shopView then
		shopView:Close()
	end
end

function ShopInventoryController.Toggle(tab: Types.GearCategory?)
	if shopView then
		shopView:Toggle(tab)
	end
end

function ShopInventoryController.IsOpen(): boolean
	return shopView ~= nil and shopView:IsOpen()
end

function ShopInventoryController.Init()
	local screenGui = HudController.GetScreenGui()
	local parent: Instance = if screenGui
		then (screenGui:FindFirstChild("HudRoot") or screenGui)
		else localPlayer:WaitForChild("PlayerGui")

	shopView = ShopInventoryView.new(parent, {
		OnBuy = handleBuy,
		OnEquip = handleEquip,
	})

	attachHudGearButton()
end

function ShopInventoryController.Start()
	requestBuyRemote = Registry.WaitForEvent(Registry.RemoteNames.RequestBuyGear, 10)
	requestEquipRemote = Registry.WaitForEvent(Registry.RemoteNames.RequestEquipGear, 10)

	unsubscribeState = StateController.Subscribe(function(snapshot: StateController.StateSnapshot)
		if shopView then
			shopView:Render(snapshot.Profile)
		end
	end)

	if shopView then
		shopView:Render(StateController.GetProfile())
	end

	-- Bind all Lobby shop kiosks via CollectionService
	for tag, tab in SHOP_TAG_TO_TAB do
		for _, inst in CollectionService:GetTagged(tag) do
			bindKiosk(inst, tab)
		end

		local tabForTag = tab
		table.insert(
			connections,
			CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst: Instance)
				bindKiosk(inst, tabForTag)
			end)
		)
		table.insert(
			connections,
			CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst: Instance)
				local conn = kioskConnections[inst]
				if conn then
					conn:Disconnect()
					kioskConnections[inst] = nil
				end
			end)
		)
	end

	-- Keyboard shortcut: B toggles Gear/Shop modal on PC
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed then
				return
			end
			if input.KeyCode == Enum.KeyCode.B then
				if shopView then
					shopView:Toggle(nil)
				end
			elseif input.KeyCode == Enum.KeyCode.Escape then
				if shopView and shopView:IsOpen() then
					shopView:Close()
				end
			end
		end)
	)
end

function ShopInventoryController.Cleanup()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)

	for inst, conn in kioskConnections do
		conn:Disconnect()
		kioskConnections[inst] = nil
	end

	if unsubscribeState then
		unsubscribeState()
		unsubscribeState = nil
	end

	if gearHudButton then
		gearHudButton:Destroy()
		gearHudButton = nil
	end

	if shopView then
		shopView:Destroy()
		shopView = nil
	end
end

return table.freeze(ShopInventoryController)
