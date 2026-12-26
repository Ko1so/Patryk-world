--!strict
-- Lane B (HYPPY Client): HeistJuiceController (Order = 60)
-- Delivers Steal an Egg adrenaline & visual/audio juice:
--   - Pulsing screen-edge tension vignette when carrying an egg
--   - Long-range Carrier BillboardGui (Rarity + $/sec + live Shields, visible from Lobby!)
--   - Server-wide Epic+ pickup, mid-escape Steal & Mythic spawn feedback cues
--   - Combat VFX (CarrotBat slash arc, Shield Break shatter ring, StickyCabbage splatter, Hit sparks)
-- Fully Janitor-managed (zero leaks).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

type CarriedEggState = PupupomppuTypes.CarriedEggState

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()
local carrierJanitors: { [number]: Janitor.Janitor } = {}
local carrierStates: { [number]: CarriedEggState } = {}

local vignetteGui: ScreenGui? = nil
local vignetteEdges: { Frame } = {}
local vignetteClock = 0

local function spawnRingVfx(
	worldPos: Vector3,
	color: Color3,
	startDiam: number,
	endDiam: number,
	duration: number
)
	local parent: Instance = Workspace.CurrentCamera or Workspace
	local ring = Instance.new("Part")
	ring.Name = "HeistRingVfx"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.24, startDiam, startDiam)
	ring.CFrame = CFrame.new(worldPos) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = color
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.14
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Parent = parent

	local tween = TweenService:Create(
		ring,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = Vector3.new(0.08, endDiam, endDiam),
			Transparency = 1,
		}
	)
	tween:Play()
	task.delay(duration + 0.05, function()
		if ring.Parent then
			ring:Destroy()
		end
	end)
end

local function spawnSparkBurst(worldPos: Vector3, color: Color3, count: number)
	local parent: Instance = Workspace.CurrentCamera or Workspace
	local anchor = Instance.new("Part")
	anchor.Name = "HeistSparkAnchor"
	anchor.Size = Vector3.new(0.4, 0.4, 0.4)
	anchor.CFrame = CFrame.new(worldPos)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Parent = parent

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color, Color3.fromRGB(255, 255, 240))
	emitter.LightEmission = 1
	emitter.Speed = NumberRange.new(12, 26)
	emitter.Lifetime = NumberRange.new(0.25, 0.5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.65),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Rate = 0
	emitter.Parent = anchor
	emitter:Emit(count)

	task.delay(0.65, function()
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

local function buildTensionVignette()
	if vignetteGui then
		return
	end
	local pg = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuHeistVignette"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 4
	gui.Parent = pg
	vignetteGui = gui
	globalJanitor:Add(gui)

	-- 4 subtle screen-edge glow bars that pulse with carried egg tension
	local edgeSpecs = {
		{ Pos = UDim2.fromScale(0, 0), Size = UDim2.new(1, 0, 0, 20) },
		{ Pos = UDim2.new(0, 0, 1, -20), Size = UDim2.new(1, 0, 0, 20) },
		{ Pos = UDim2.fromScale(0, 0), Size = UDim2.new(0, 20, 1, 0) },
		{ Pos = UDim2.new(1, -20, 0, 0), Size = UDim2.new(0, 20, 1, 0) },
	}
	table.clear(vignetteEdges)
	for idx, spec in edgeSpecs do
		local bar = Instance.new("Frame")
		bar.Name = "VignetteEdge_" .. tostring(idx)
		bar.Position = spec.Pos
		bar.Size = spec.Size
		bar.BackgroundColor3 = GameConfig.Colors.BorderDanger
		bar.BackgroundTransparency = 1
		bar.BorderSizePixel = 0
		bar.Visible = false
		bar.Parent = gui
		table.insert(vignetteEdges, bar)
	end
end

local function clearCarrierBillboard(userId: number)
	local cJan = carrierJanitors[userId]
	if cJan then
		cJan:Destroy()
		carrierJanitors[userId] = nil
	end
end

local function formatShieldsText(shields: number, maxShields: number): string
	if shields <= 0 then
		return "VULNERABLE (0 SHIELDS!)"
	end
	local icons = {}
	for i = 1, maxShields do
		table.insert(icons, if i <= shields then "[SHIELD]" else "[BROKEN]")
	end
	return table.concat(icons, " ")
end

local function attachCarrierBillboard(userId: number, state: CarriedEggState)
	clearCarrierBillboard(userId)

	local targetPlayer = Players:GetPlayerByUserId(userId)
	if not targetPlayer then
		return
	end
	local char = targetPlayer.Character
	if not char then
		return
	end
	local adornee = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
	if not adornee or not adornee:IsA("BasePart") then
		return
	end

	local eggDef = EggConfig.GetByRarity(state.Rarity)
	if not eggDef then
		return
	end

	local cJan = Janitor.new()
	carrierJanitors[userId] = cJan

	-- Long-range BillboardGui visible all the way from Safe Home Lobby Promenade!
	local bb = Instance.new("BillboardGui")
	bb.Name = "CarrierHeistTag"
	bb.Adornee = adornee
	bb.Size = UDim2.fromScale(12.5, 4.2)
	bb.StudsOffset = Vector3.new(0, 5.2, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 460
	bb.Parent = adornee
	cJan:Add(bb)

	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
	card.BackgroundTransparency = 0.14
	card.BorderSizePixel = 0
	card.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = eggDef.BeaconColor
	stroke.Thickness = 2.6
	stroke.Parent = card

	local rarityLbl = Instance.new("TextLabel")
	rarityLbl.Name = "RarityLabel"
	rarityLbl.Size = UDim2.new(1, -10, 0.38, 0)
	rarityLbl.Position = UDim2.fromOffset(5, 2)
	rarityLbl.BackgroundTransparency = 1
	rarityLbl.Font = Enum.Font.FredokaOne
	rarityLbl.Text = string.format("%s ($%d/s)", string.upper(eggDef.DisplayName), state.CashPerSec)
	rarityLbl.TextColor3 = eggDef.BeaconColor
	rarityLbl.TextScaled = true
	rarityLbl.Parent = card

	local shieldLbl = Instance.new("TextLabel")
	shieldLbl.Name = "ShieldLabel"
	shieldLbl.Size = UDim2.new(1, -10, 0.44, 0)
	shieldLbl.Position = UDim2.new(0, 5, 0.48, 0)
	shieldLbl.BackgroundTransparency = 1
	shieldLbl.Font = Enum.Font.GothamBold
	shieldLbl.Text = formatShieldsText(state.Shields, state.MaxShields)
	shieldLbl.TextColor3 = if state.Shields > 0
		then Color3.fromRGB(115, 240, 255)
		else Color3.fromRGB(255, 88, 88)
	shieldLbl.TextScaled = true
	shieldLbl.Parent = card
end

local function onCarriedEggSync(payload: unknown)
	if typeof(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: unknown }
	local userId = data.UserId
	if typeof(userId) ~= "number" then
		return
	end

	local rawState = data.State
	if typeof(rawState) == "table" then
		local state = rawState :: CarriedEggState
		carrierStates[userId] = state
		attachCarrierBillboard(userId, state)
	else
		carrierStates[userId] = nil
		clearCarrierBillboard(userId)
	end
end

local function onCombatFeedback(payload: unknown)
	if typeof(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: unknown }
	local kind = data.Kind
	local hitPos = if typeof(data.HitPosition) == "Vector3"
		then data.HitPosition :: Vector3
		else nil

	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local fallbackPos = if root and root:IsA("BasePart") then root.Position else Vector3.zero
	local pos = hitPos or fallbackPos

	if kind == "CarrotBatSwing" then
		spawnRingVfx(pos, Color3.fromRGB(255, 165, 52), 2.0, 9.5, 0.22)
		spawnSparkBurst(pos, Color3.fromRGB(255, 185, 68), 10)
	elseif kind == "ShieldBreak" then
		spawnRingVfx(pos, Color3.fromRGB(0, 232, 255), 2.5, 14.0, 0.34)
		spawnSparkBurst(pos, Color3.fromRGB(120, 245, 255), 22)
		if root and root:IsA("BasePart") and typeof(data.Impulse) == "Vector3" then
			root.AssemblyLinearVelocity = data.Impulse :: Vector3
		end
	elseif kind == "EggDropped" then
		spawnRingVfx(pos, Color3.fromRGB(255, 82, 82), 3.0, 16.0, 0.4)
		spawnSparkBurst(pos, Color3.fromRGB(255, 210, 68), 26)
		if root and root:IsA("BasePart") and typeof(data.Impulse) == "Vector3" then
			root.AssemblyLinearVelocity = data.Impulse :: Vector3
		end
	elseif kind == "StickyCabbageHit" then
		spawnRingVfx(pos, Color3.fromRGB(92, 240, 96), 2.0, 11.0, 0.35)
		spawnSparkBurst(pos, Color3.fromRGB(95, 245, 115), 18)
	elseif kind == "StickyCabbagePlaced" then
		spawnRingVfx(pos, Color3.fromRGB(95, 235, 105), 1.5, 7.0, 0.25)
	elseif kind == "HitConfirmed" then
		spawnSparkBurst(pos, Color3.fromRGB(255, 235, 115), 18)
	end
end

local function onHeistAlert(payload: unknown)
	if typeof(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: unknown }
	local accent = if typeof(data.AccentColor) == "Color3"
		then data.AccentColor :: Color3
		else GameConfig.Colors.ExtractionPortal
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if
		root
		and root:IsA("BasePart")
		and (data.Kind == "EggStolen" or data.Kind == "EggExtracted")
	then
		spawnRingVfx(root.Position, accent, 3.0, 16.0, 0.45)
	end
end

local function stepVignette(dt: number)
	local myState = carrierStates[localPlayer.UserId]
	if not myState then
		for _, bar in vignetteEdges do
			if bar.Visible then
				bar.Visible = false
			end
		end
		return
	end

	local eggDef = EggConfig.GetByRarity(myState.Rarity)
	local baseCol = if myState.Shields <= 0
		then GameConfig.Colors.BorderDanger
		elseif eggDef then eggDef.BeaconColor
		else GameConfig.Colors.BorderSafe

	local pulseRate = if myState.Shields <= 0 then 8.5 else 4.2
	vignetteClock += dt * pulseRate
	local wave = 0.5 + 0.5 * math.sin(vignetteClock)
	local alpha = 0.42 + wave * 0.38

	for _, bar in vignetteEdges do
		bar.Visible = true
		bar.BackgroundColor3 = baseCol
		bar.BackgroundTransparency = alpha
	end
end

local HeistJuiceController = {
	Order = 60,
}

function HeistJuiceController.Init()
	buildTensionVignette()
end

function HeistJuiceController.Start()
	local carriedRemote = Remotes.WaitForEvent(Remotes.EventNames.CarriedEggSync, 10)
	if carriedRemote then
		globalJanitor:Add(carriedRemote.OnClientEvent:Connect(onCarriedEggSync))
	end

	local combatRemote = Remotes.WaitForEvent(Remotes.EventNames.CombatFeedback, 10)
	if combatRemote then
		globalJanitor:Add(combatRemote.OnClientEvent:Connect(onCombatFeedback))
	end

	local alertRemote = Remotes.WaitForEvent(Remotes.EventNames.HeistAlert, 10)
	if alertRemote then
		globalJanitor:Add(alertRemote.OnClientEvent:Connect(onHeistAlert))
	end

	globalJanitor:Add(Players.PlayerRemoving:Connect(function(player: Player)
		carrierStates[player.UserId] = nil
		clearCarrierBillboard(player.UserId)
	end))

	globalJanitor:Add(RunService.RenderStepped:Connect(stepVignette))
end

function HeistJuiceController.Cleanup()
	globalJanitor:Cleanup()
	for userId, cJan in carrierJanitors do
		cJan:Destroy()
		carrierJanitors[userId] = nil
	end
	table.clear(carrierStates)
	table.clear(vignetteEdges)
	vignetteGui = nil
end

return table.freeze(HeistJuiceController)
