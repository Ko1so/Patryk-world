--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local UIFolder = ClientRoot:WaitForChild("UI")
local CraftRebirthView = require(UIFolder:WaitForChild("CraftRebirthView") :: ModuleScript)
local PatrikMemeBannerView = require(UIFolder:WaitForChild("PatrikMemeBannerView") :: ModuleScript)

local HudController = require(script.Parent:WaitForChild("HudController") :: ModuleScript)
local StateController = require(script.Parent:WaitForChild("StateController") :: ModuleScript)

local TAG_CRAFT_STAND = "CraftRebirthStand"
local BASE_REBIRTH_COST = 1000

local localPlayer = Players.LocalPlayer

local view: CraftRebirthView.CraftRebirthViewInstance? = nil
local quickButton: TextButton? = nil

local craftPetRemote: RemoteEvent? = nil
local rebirthRemote: RemoteEvent? = nil
local equipTrailRemote: RemoteEvent? = nil

local cosmeticTrail: Trail? = nil
local lastActionAt = 0

local craftState: CraftRebirthView.CraftRebirthState = {
	RebirthCount = 0,
	RebirthCost = BASE_REBIRTH_COST,
	MaxRebirths = 10,
	CoinBonusPerRebirth = 0.15,
	SpeedBonusPerRebirth = 1.5,
	UnlockedTrails = {},
	EquippedTrail = "None",
	PetTiers = {},
	ShinyCost = 250,
	ShinyUpgradeCost = 600,
	GoldenCost = 750,
	GoldenUpgradeCost = 1500,
	PetsNeededForFusion = 2,
}

local standConnections: { [Instance]: RBXScriptConnection } = {}
local connections: { RBXScriptConnection } = {}
local unsubscribeState: (() -> ())? = nil

local function checkDebounce(): boolean
	local now = os.clock()
	if now - lastActionAt < Config.DefaultActionCooldownSeconds then
		return false
	end
	lastActionAt = now
	return true
end

local function applyCosmeticTrailToCharacter(character: Model?)
	if cosmeticTrail then
		cosmeticTrail:Destroy()
		cosmeticTrail = nil
	end
	if not character then
		return
	end

	local trailId = craftState.EquippedTrail
	if trailId == "" or trailId == "None" then
		local attrTrail = localPlayer:GetAttribute("EquippedTrail")
		if typeof(attrTrail) == "string" and attrTrail ~= "None" then
			trailId = attrTrail
		end
	end

	local trailDef = CraftRebirthView.GetTrailById(trailId)
	if not trailDef then
		return
	end

	local root = character:FindFirstChild("HumanoidRootPart")
		or character:WaitForChild("HumanoidRootPart", 5)
	if not root or not root:IsA("BasePart") then
		return
	end

	local topAtt = root:FindFirstChild("RebirthTrailTop")
	if not topAtt or not topAtt:IsA("Attachment") then
		local att = Instance.new("Attachment")
		att.Name = "RebirthTrailTop"
		att.Position = Vector3.new(0, 1.35, 0.5)
		att.Parent = root
		topAtt = att
	end

	local botAtt = root:FindFirstChild("RebirthTrailBottom")
	if not botAtt or not botAtt:IsA("Attachment") then
		local att = Instance.new("Attachment")
		att.Name = "RebirthTrailBottom"
		att.Position = Vector3.new(0, -1.65, 0.5)
		att.Parent = root
		botAtt = att
	end

	local existing = root:FindFirstChild("RebirthCosmeticTrail")
	if existing then
		existing:Destroy()
	end

	local trail = Instance.new("Trail")
	trail.Name = "RebirthCosmeticTrail"
	trail.Attachment0 = topAtt :: Attachment
	trail.Attachment1 = botAtt :: Attachment
	trail.Lifetime = 0.42
	trail.MinLength = 0.15
	trail.LightEmission = 0.85
	trail.Color = ColorSequence.new(trailDef.PrimaryColor, trailDef.SecondaryColor)
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.65, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0.15),
	})
	trail.Parent = root
	cosmeticTrail = trail
end

local function hydrateFromAttributes()
	local rawRebirths = localPlayer:GetAttribute("RebirthCount")
	if typeof(rawRebirths) == "number" and rawRebirths >= 0 then
		craftState.RebirthCount = math.floor(rawRebirths)
		craftState.RebirthCost = BASE_REBIRTH_COST * (craftState.RebirthCount + 1)
	end

	local rawTrail = localPlayer:GetAttribute("EquippedTrail")
	if typeof(rawTrail) == "string" then
		craftState.EquippedTrail = rawTrail
	end
end

local function applySyncPayload(raw: unknown)
	if typeof(raw) ~= "table" then
		return
	end

	local data = raw :: { [string]: unknown }
	local prevRebirths = craftState.RebirthCount

	if typeof(data.RebirthCount) == "number" then
		craftState.RebirthCount = math.max(0, math.floor(data.RebirthCount :: number))
	end
	if typeof(data.NextRebirthCost) == "number" then
		craftState.RebirthCost = math.max(0, math.floor(data.NextRebirthCost :: number))
	elseif typeof(data.RebirthCost) == "number" then
		craftState.RebirthCost = math.max(0, math.floor(data.RebirthCost :: number))
	else
		craftState.RebirthCost = BASE_REBIRTH_COST * (craftState.RebirthCount + 1)
	end
	if typeof(data.MaxRebirths) == "number" then
		craftState.MaxRebirths = math.max(1, math.floor(data.MaxRebirths :: number))
	end
	if typeof(data.CoinBonusPerRebirth) == "number" then
		craftState.CoinBonusPerRebirth = data.CoinBonusPerRebirth :: number
	end
	if typeof(data.SpeedBonusPerRebirth) == "number" then
		craftState.SpeedBonusPerRebirth = data.SpeedBonusPerRebirth :: number
	end
	if typeof(data.Costs) == "table" then
		local costs = data.Costs :: { [string]: unknown }
		if typeof(costs.ShinyFuse) == "number" then
			craftState.ShinyCost = math.max(0, math.floor(costs.ShinyFuse :: number))
		end
		if typeof(costs.ShinyUpgrade) == "number" then
			craftState.ShinyUpgradeCost = math.max(0, math.floor(costs.ShinyUpgrade :: number))
		end
		if typeof(costs.GoldenFuse) == "number" then
			craftState.GoldenCost = math.max(0, math.floor(costs.GoldenFuse :: number))
		end
		if typeof(costs.GoldenUpgrade) == "number" then
			craftState.GoldenUpgradeCost = math.max(0, math.floor(costs.GoldenUpgrade :: number))
		end
	end
	if typeof(data.ShinyCost) == "number" then
		craftState.ShinyCost = math.max(0, math.floor(data.ShinyCost :: number))
	end
	if typeof(data.GoldenCost) == "number" then
		craftState.GoldenCost = math.max(0, math.floor(data.GoldenCost :: number))
	end
	if typeof(data.PetsNeededForFusion) == "number" then
		craftState.PetsNeededForFusion = math.max(2, math.floor(data.PetsNeededForFusion :: number))
	end
	if typeof(data.EquippedTrail) == "string" then
		craftState.EquippedTrail = data.EquippedTrail :: string
	end
	if typeof(data.UnlockedTrails) == "table" then
		local unlocked: { [string]: boolean } = {}
		for k, v in data.UnlockedTrails :: { [unknown]: unknown } do
			if typeof(k) == "string" and v == true then
				unlocked[k] = true
			elseif typeof(v) == "string" then
				unlocked[v] = true
			end
		end
		craftState.UnlockedTrails = unlocked
	end
	if typeof(data.PetTiers) == "table" then
		local tiers: { [string]: string } = {}
		for k, v in data.PetTiers :: { [unknown]: unknown } do
			if typeof(k) == "string" and typeof(v) == "string" then
				tiers[k] = v
			end
		end
		craftState.PetTiers = tiers
	end

	applyCosmeticTrailToCharacter(localPlayer.Character)

	if craftState.RebirthCount > prevRebirths then
		PatrikMemeBannerView.Show({
			BannerText = string.format("REBIRTH %d UNLOCKED!", craftState.RebirthCount),
			Quote = 'Patrik: "*slow blink* ...Faster now. Acceptable."',
			AccentColor = UIConfig.Colors.AccentCyan,
			FlashStrength = 0.24,
		})
	end

	if view then
		view:Render(StateController.GetProfile(), craftState)
	end
end

local function handleCraftPet(petId: string, targetTier: CraftRebirthView.FusionTier)
	if not checkDebounce() then
		return
	end
	if craftPetRemote then
		craftPetRemote:FireServer({
			PetId = petId,
			TargetTier = targetTier,
		})
	else
		StateController.PushLocalToast("Info", "Fusion station syncing with server...")
	end
end

local function handleRebirth()
	if not checkDebounce() then
		return
	end
	if rebirthRemote then
		rebirthRemote:FireServer({})
	else
		StateController.PushLocalToast("Info", "Rebirth shrine syncing with server...")
	end
end

local function handleEquipTrail(trailId: string)
	if not checkDebounce() then
		return
	end
	if equipTrailRemote then
		equipTrailRemote:FireServer({
			TrailId = trailId,
		})
	else
		-- Local preview fallback when offline/testing
		craftState.EquippedTrail = trailId
		applyCosmeticTrailToCharacter(localPlayer.Character)
		if view then
			view:Render(StateController.GetProfile(), craftState)
		end
	end
end

local function bindStandInstance(inst: Instance)
	if standConnections[inst] then
		return
	end

	local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt then
		return
	end

	standConnections[inst] = prompt.Triggered:Connect(function(triggeringPlayer: Player)
		if triggeringPlayer ~= localPlayer then
			return
		end
		if view then
			view:Render(StateController.GetProfile(), craftState)
			view:Open(nil)
		end
	end)
end

local function buildQuickButton(parent: Instance)
	local btn = Instance.new("TextButton")
	btn.Name = "CraftRebirthQuickButton"
	btn.AnchorPoint = Vector2.new(0, 0.5)
	btn.Position = UDim2.new(0, 14, 0.5, 126)
	btn.Size = UDim2.fromOffset(112, 36)
	btn.BackgroundColor3 = UIConfig.Colors.PanelBgLight
	btn.BackgroundTransparency = 0.06
	btn.AutoButtonColor = true
	btn.Font = UIConfig.Fonts.Title
	btn.Text = "REBIRTH"
	btn.TextColor3 = UIConfig.Colors.AccentGreen
	btn.TextSize = 15
	btn.ZIndex = 18
	btn.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = UIConfig.Colors.AccentGreen
	stroke.Thickness = UIConfig.StrokeThickness.Medium
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = btn

	quickButton = btn
	table.insert(
		connections,
		btn.Activated:Connect(function()
			if view then
				view:Render(StateController.GetProfile(), craftState)
				view:Toggle(nil)
			end
		end)
	)
end

local CraftRebirthController = {
	Order = 70,
}

function CraftRebirthController.Open(tab: CraftRebirthView.CraftTab?)
	if view then
		view:Render(StateController.GetProfile(), craftState)
		view:Open(tab)
	end
end

function CraftRebirthController.Close()
	if view then
		view:Close()
	end
end

function CraftRebirthController.GetState(): CraftRebirthView.CraftRebirthState
	return craftState
end

function CraftRebirthController.Init()
	if workspace:FindFirstChild("World") then
		return
	end
	PatrikMemeBannerView.Init()

	local screenGui = HudController.GetScreenGui()
	local parent: Instance = if screenGui
		then (screenGui:FindFirstChild("HudRoot") or screenGui)
		else localPlayer:WaitForChild("PlayerGui")

	view = CraftRebirthView.new(parent, {
		OnCraftPet = handleCraftPet,
		OnRebirth = handleRebirth,
		OnEquipTrail = handleEquipTrail,
	})

	buildQuickButton(parent)
end

function CraftRebirthController.Start()
	if workspace:FindFirstChild("World") then
		return
	end
	PatrikMemeBannerView.Start()
	hydrateFromAttributes()

	if localPlayer.Character then
		task.spawn(applyCosmeticTrailToCharacter, localPlayer.Character)
	end
	table.insert(connections, localPlayer.CharacterAdded:Connect(applyCosmeticTrailToCharacter))

	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("RebirthCount"):Connect(function()
			hydrateFromAttributes()
			if view then
				view:Render(StateController.GetProfile(), craftState)
			end
		end)
	)
	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("EquippedTrail"):Connect(function()
			hydrateFromAttributes()
			applyCosmeticTrailToCharacter(localPlayer.Character)
			if view then
				view:Render(StateController.GetProfile(), craftState)
			end
		end)
	)

	unsubscribeState = StateController.Subscribe(function(snapshot: StateController.StateSnapshot)
		local inCombat = snapshot.GameState.State == "BossFight"
			or snapshot.GameState.State == "BossRush"
		if inCombat and view and view:IsOpen() then
			view:Close()
		end
		if quickButton then
			quickButton.Visible = not inCombat
		end
		if view then
			view:Render(snapshot.Profile, craftState)
		end
	end)

	for _, inst in CollectionService:GetTagged(TAG_CRAFT_STAND) do
		bindStandInstance(inst)
	end
	table.insert(
		connections,
		CollectionService:GetInstanceAddedSignal(TAG_CRAFT_STAND):Connect(bindStandInstance)
	)
	table.insert(
		connections,
		CollectionService:GetInstanceRemovedSignal(TAG_CRAFT_STAND):Connect(function(inst: Instance)
			local conn = standConnections[inst]
			if conn then
				conn:Disconnect()
				standConnections[inst] = nil
			end
		end)
	)

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed then
				return
			end
			if input.KeyCode == Enum.KeyCode.Escape and view and view:IsOpen() then
				view:Close()
			end
		end)
	)

	task.spawn(function()
		craftPetRemote = Registry.WaitForEvent("RequestCraftPet", 10)
		rebirthRemote = Registry.WaitForEvent("RequestRebirth", 10)
		equipTrailRemote = Registry.WaitForEvent("RequestEquipTrail", 10)

		local syncRemote = Registry.WaitForEvent("CraftRebirthSync", 10)
		if syncRemote then
			table.insert(connections, syncRemote.OnClientEvent:Connect(applySyncPayload))
		end

		local reqStateRemote = Registry.WaitForEvent("RequestCraftRebirthState", 10)
		if reqStateRemote then
			reqStateRemote:FireServer({})
		end
	end)
end

function CraftRebirthController.Cleanup()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	for inst, conn in standConnections do
		conn:Disconnect()
		standConnections[inst] = nil
	end
	if unsubscribeState then
		unsubscribeState()
		unsubscribeState = nil
	end
	if cosmeticTrail then
		cosmeticTrail:Destroy()
		cosmeticTrail = nil
	end
	if quickButton then
		quickButton:Destroy()
		quickButton = nil
	end
	if view then
		view:Destroy()
		view = nil
	end
	PatrikMemeBannerView.Destroy()
end

return table.freeze(CraftRebirthController)
