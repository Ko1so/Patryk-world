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
local SoundService = game:GetService("SoundService")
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

local ClientRoot = script.Parent.Parent
local CameraEngine =
	require(ClientRoot:WaitForChild("ParkourEngine"):WaitForChild("CameraEngine") :: ModuleScript)
local Theme = require(ClientRoot:WaitForChild("UI"):WaitForChild("CartoonUiTheme") :: ModuleScript)

-- After an intercept the thief lands facing the carrier; the camera has to turn there too
local INTERCEPT_LOOK_SECONDS = 0.4
local INTERCEPT_LOOK_RATE = 22
local INTERCEPT_LOOK_PITCH = math.rad(-12)
-- Up close the carrier tag would cover half the screen
local CARRIER_TAG_MAX_SIZE = Vector2.new(230, 78)

type CarriedEggState = PupupomppuTypes.CarriedEggState
type RigJoint = Motor6D | AnimationConstraint

type CarryRigCache = {
	Player: Player,
	Character: Model,
	Hum: Humanoid,
	Root: BasePart,
	IsR6: boolean,
	Joints: { [string]: RigJoint },
	Weight: number,
	BobPhase: number,
}

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()
local carrierJanitors: { [number]: Janitor.Janitor } = {}
local carrierStates: { [number]: CarriedEggState } = {}
local playerRigJanitors: { [Player]: Janitor.Janitor } = {}
local carryRigs: { [Player]: CarryRigCache } = {}

local vignetteGui: ScreenGui? = nil
local vignetteEdges: { Frame } = {}
local vignetteClock = 0

-- [DEV 1] TikTok "Clutch Steal" Clip VFX (deadpan Patrik popup + FOV punch + mute-safe Phonk bassdrop!)
local DEADPAN_CLUTCH_LINES = {
	"...Brutal.",
	"Acceptable theft.",
	"Skill issue. Good.",
	"*ear twitch* Mine now.",
}
local clutchCard: Frame? = nil
local clutchQuoteLabel: TextLabel? = nil
local clutchSubLabel: TextLabel? = nil
local clutchCardStroke: UIStroke? = nil
local clutchSound: Sound? = nil
local clutchPopupGen = 0
local clutchRng = Random.new()

local CARRY_JOINT_NAMES: { [string]: boolean } = {
	LeftShoulder = true,
	RightShoulder = true,
	LeftElbow = true,
	RightElbow = true,
	LeftWrist = true,
	RightWrist = true,
	["Left Shoulder"] = true,
	["Right Shoulder"] = true,
}

local function cacheCarryRig(player: Player, character: Model)
	carryRigs[player] = nil
	local hum = character:WaitForChild("Humanoid", 5)
	local root = character:WaitForChild("HumanoidRootPart", 5)
	if not hum or not hum:IsA("Humanoid") or not root or not root:IsA("BasePart") then
		return
	end
	if character.Parent == nil then
		return
	end

	local joints: { [string]: RigJoint } = {}
	for _, desc in character:GetDescendants() do
		if
			(desc:IsA("Motor6D") or desc:IsA("AnimationConstraint"))
			and CARRY_JOINT_NAMES[desc.Name]
		then
			joints[desc.Name] = desc
		end
	end

	carryRigs[player] = {
		Player = player,
		Character = character,
		Hum = hum,
		Root = root,
		IsR6 = character:FindFirstChild("Torso") ~= nil,
		Joints = joints,
		Weight = 0,
		BobPhase = 0,
	}
end

local function watchPlayerRig(player: Player)
	local prev = playerRigJanitors[player]
	if prev then
		prev:Destroy()
	end
	local pJan = Janitor.new()
	playerRigJanitors[player] = pJan

	pJan:Add(player.CharacterAdded:Connect(function(char: Model)
		task.spawn(cacheCarryRig, player, char)
	end))
	pJan:Add(player.CharacterRemoving:Connect(function()
		carryRigs[player] = nil
	end))
	if player.Character then
		task.spawn(cacheCarryRig, player, player.Character)
	end
end

-- Applies the iconic "Steal an Egg" two-arm cradling pose during RunService.PreSimulation
-- (official Roblox 2026 AnimationConstraint + Motor6D.Transform timing right after Animator).
local function stepCarryArmPoses(dt: number)
	local clampedDt = math.min(dt, 0.05)

	for player, rig in carryRigs do
		if not rig.Character.Parent or not rig.Root.Parent or rig.Hum.Health <= 0 then
			rig.Weight = 0
			continue
		end

		local isCarrying = (
			player:GetAttribute("CarriedEggRarity") ~= nil
			or carrierStates[player.UserId] ~= nil
		) and player:GetAttribute("IsDanceTraining") ~= true
		local wantWeight = if isCarrying then 1 else 0
		local rate = if wantWeight > rig.Weight then 18 else 14
		rig.Weight += (wantWeight - rig.Weight) * (1 - math.exp(-rate * clampedDt))
		if rig.Weight < 0.008 then
			rig.Weight = 0
			continue
		end

		local vel = rig.Root.AssemblyLinearVelocity
		local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
		local moveFactor = math.clamp(horizSpeed / 22, 0, 1)

		-- Subtle energetic cradling hustle bob while sprinting with the egg
		rig.BobPhase += clampedDt * (6.0 + moveFactor * 7.5)
		local bobPitch = math.sin(rig.BobPhase) * math.rad(5.0) * moveFactor
		local bobSway = math.cos(rig.BobPhase * 0.5) * math.rad(4.0) * moveFactor
		local w = rig.Weight
		local joints = rig.Joints

		if rig.IsR6 then
			local lSh = joints["Left Shoulder"]
			if lSh and lSh.Parent then
				local target = CFrame.Angles(0, math.rad(-22) + bobSway, math.rad(-76) - bobPitch)
				lSh.Transform = lSh.Transform:Lerp(target, w)
			end
			local rSh = joints["Right Shoulder"]
			if rSh and rSh.Parent then
				local target = CFrame.Angles(0, math.rad(22) + bobSway, math.rad(76) + bobPitch)
				rSh.Transform = rSh.Transform:Lerp(target, w)
			end
		else
			-- R15: upper arms reach forward & slightly wide to frame the egg, forearms bend & curl inward to hug it!
			local lSh = joints.LeftShoulder
			if lSh and lSh.Parent then
				local target =
					CFrame.Angles(math.rad(34) + bobPitch, math.rad(10) + bobSway, math.rad(-14))
				lSh.Transform = lSh.Transform:Lerp(target, w)
			end
			local rSh = joints.RightShoulder
			if rSh and rSh.Parent then
				local target =
					CFrame.Angles(math.rad(34) + bobPitch, math.rad(-10) + bobSway, math.rad(14))
				rSh.Transform = rSh.Transform:Lerp(target, w)
			end

			local lEl = joints.LeftElbow
			if lEl and lEl.Parent then
				local target =
					CFrame.Angles(math.rad(56) + bobPitch * 0.4, math.rad(-22), math.rad(24))
				lEl.Transform = lEl.Transform:Lerp(target, w)
			end
			local rEl = joints.RightElbow
			if rEl and rEl.Parent then
				local target =
					CFrame.Angles(math.rad(56) + bobPitch * 0.4, math.rad(22), math.rad(-24))
				rEl.Transform = rEl.Transform:Lerp(target, w)
			end

			local lWr = joints.LeftWrist
			if lWr and lWr.Parent then
				local target = CFrame.Angles(math.rad(8), 0, math.rad(16))
				lWr.Transform = lWr.Transform:Lerp(target, w)
			end
			local rWr = joints.RightWrist
			if rWr and rWr.Parent then
				local target = CFrame.Angles(math.rad(8), 0, math.rad(-16))
				rWr.Transform = rWr.Transform:Lerp(target, w)
			end
		end
	end
end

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
	gui.ScreenInsets = Enum.ScreenInsets.None -- to the very edge, also beside a phone's notch
	gui.DisplayOrder = 4
	gui.Parent = pg
	vignetteGui = gui
	globalJanitor:Add(gui)

	-- Soft glow that fades in from the screen edges and pulses with carried egg tension
	local depth = 0.12
	local edgeSpecs = {
		{ Pos = UDim2.fromScale(0, 0), Size = UDim2.fromScale(1, depth), Rotation = 90 },
		{ Pos = UDim2.fromScale(0, 1 - depth), Size = UDim2.fromScale(1, depth), Rotation = 270 },
		{ Pos = UDim2.fromScale(0, 0), Size = UDim2.fromScale(depth * 0.6, 1), Rotation = 0 },
		{
			Pos = UDim2.fromScale(1 - depth * 0.6, 0),
			Size = UDim2.fromScale(depth * 0.6, 1),
			Rotation = 180,
		},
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
		local fade = Instance.new("UIGradient")
		fade.Rotation = spec.Rotation
		fade.Transparency = NumberSequence.new(0, 1)
		fade.Parent = bar
		table.insert(vignetteEdges, bar)
	end

	-- [DEV 1] Bottom-left deadpan Patrik Clutch Steal popup card (2.5s)
	local cCard = Instance.new("Frame")
	cCard.Name = "PatrikClutchPopup"
	cCard.AnchorPoint = Vector2.new(0, 1)
	cCard.Position = UDim2.new(0, 18, 1, -18)
	cCard.Size = UDim2.fromOffset(312, 74)
	cCard.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
	cCard.BackgroundTransparency = 0.06
	cCard.BorderSizePixel = 0
	cCard.Visible = false
	cCard.ZIndex = 16
	cCard.Parent = gui
	clutchCard = cCard
	Theme.AddCorner(cCard, 12)
	clutchCardStroke = Theme.AddBorderStroke(cCard, Color3.fromRGB(82, 248, 128), 3.6, 0)
	Theme.AddStudSurface(cCard, 12, 0.72, 22, false)

	local cTag = Instance.new("TextLabel")
	cTag.Position = UDim2.fromOffset(12, 4)
	cTag.Size = UDim2.new(1, -24, 0, 16)
	cTag.BackgroundTransparency = 1
	cTag.Font = Enum.Font.GothamBlack
	cTag.Text = "PATRIK · CLUTCH STEAL"
	cTag.TextColor3 = Color3.fromRGB(82, 248, 128)
	cTag.TextSize = 11
	cTag.TextXAlignment = Enum.TextXAlignment.Left
	cTag.ZIndex = 18
	cTag.Parent = cCard

	local cQuote = Instance.new("TextLabel")
	cQuote.Position = UDim2.fromOffset(12, 20)
	cQuote.Size = UDim2.new(1, -24, 0, 28)
	cQuote.BackgroundTransparency = 1
	cQuote.Font = Theme.Fonts.Title
	cQuote.Text = "...Brutal."
	cQuote.TextColor3 = Color3.fromRGB(255, 255, 255)
	cQuote.TextScaled = true
	cQuote.TextXAlignment = Enum.TextXAlignment.Left
	cQuote.ZIndex = 18
	cQuote.Parent = cCard
	Theme.AddTextOutline(cQuote, 2.8, Theme.Palette.OutlineBlack)
	clutchQuoteLabel = cQuote

	local cSub = Instance.new("TextLabel")
	cSub.Position = UDim2.fromOffset(12, 50)
	cSub.Size = UDim2.new(1, -24, 0, 18)
	cSub.BackgroundTransparency = 1
	cSub.Font = Enum.Font.GothamBold
	cSub.Text = ""
	cSub.TextColor3 = Color3.fromRGB(255, 228, 102)
	cSub.TextScaled = true
	cSub.TextXAlignment = Enum.TextXAlignment.Left
	cSub.ZIndex = 18
	cSub.Parent = cCard
	clutchSubLabel = cSub

	-- Reusable pooled bassdrop cue sound (respects [M] mute!)
	local sfx = Instance.new("Sound")
	sfx.Name = "PupuClutchBassdrop"
	sfx.SoundId = "rbxassetid://9119713951"
	sfx.Volume = 0.75
	sfx.PlaybackSpeed = 0.72
	sfx.Parent = SoundService
	clutchSound = sfx
	globalJanitor:Add(sfx)
end

local function onClutchStealVfx(payload: unknown)
	if typeof(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: unknown }
	local thiefId = if typeof(data.ThiefUserId) == "number" then data.ThiefUserId :: number else 0
	local victimId = if typeof(data.VictimUserId) == "number"
		then data.VictimUserId :: number
		else 0
	local thiefName = if typeof(data.ThiefName) == "string"
		then data.ThiefName :: string
		else "RUNNER"
	local rarity = if typeof(data.Rarity) == "string" then data.Rarity :: string else "Mythic"
	local dist = if typeof(data.DistanceToGate) == "number"
		then math.max(0, math.floor(data.DistanceToGate :: number))
		else 0

	local isInvolved = thiefId == localPlayer.UserId or victimId == localPlayer.UserId
	local eggDef = EggConfig.GetByRarity(rarity)
	local accent = if eggDef then eggDef.BeaconColor else Color3.fromRGB(255, 88, 244)

	-- 1. Client-side FOV punch + Camera Shake (zero server physics stall!)
	if isInvolved then
		CameraEngine.TriggerFovPunch(14, 0.44)
		CameraEngine.TriggerShake(1.45, 0.40)
		local char = localPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			spawnRingVfx(root.Position, accent, 3.0, 22.0, 0.45)
			spawnSparkBurst(root.Position, accent, 32)
		end
	else
		CameraEngine.TriggerFovPunch(6, 0.28)
		CameraEngine.TriggerShake(0.55, 0.24)
	end

	-- 2. Phonk bassdrop hit (strictly respects [M] audio mute!)
	local sfxMuted = localPlayer:GetAttribute("SfxMuted") == true
	if not sfxMuted and clutchSound then
		clutchSound.TimePosition = 0
		clutchSound:Play()
	end

	-- 3. 2.5s Deadpan Patrik Bottom-Left Popup Card
	if clutchCard and clutchQuoteLabel and clutchSubLabel and clutchCardStroke then
		clutchPopupGen += 1
		local myGen = clutchPopupGen
		local quote = DEADPAN_CLUTCH_LINES[clutchRng:NextInteger(1, #DEADPAN_CLUTCH_LINES)]
		clutchQuoteLabel.Text = quote
		clutchSubLabel.Text =
			string.format("%s stole %s (%dm from gate!)", thiefName, string.upper(rarity), dist)
		clutchCardStroke.Color = accent
		clutchCard.Position = UDim2.new(0, -330, 1, -18)
		clutchCard.Visible = true

		TweenService:Create(
			clutchCard,
			TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Position = UDim2.new(0, 18, 1, -18) }
		):Play()

		task.delay(2.5, function()
			if clutchPopupGen ~= myGen or not clutchCard then
				return
			end
			local tw = TweenService:Create(
				clutchCard,
				TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = UDim2.new(0, -330, 1, -18) }
			)
			tw:Play()
			tw.Completed:Once(function()
				if clutchPopupGen == myGen and clutchCard then
					clutchCard.Visible = false
				end
			end)
		end)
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
	-- Your own egg is in the run HUD, and the tag would cover the gate bar
	if userId == localPlayer.UserId then
		return
	end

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
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.fromScale(0.5, 1)
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
	card.BackgroundTransparency = 0.14
	card.BorderSizePixel = 0
	card.Parent = bb
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = CARRIER_TAG_MAX_SIZE
	limit.Parent = card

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
	rarityLbl.Font = Theme.Fonts.Title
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
		-- ParkourEngine applies throws from the chaser
		if
			data.FromGuard ~= true
			and root
			and root:IsA("BasePart")
			and typeof(data.Impulse) == "Vector3"
		then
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

local function turnToCarrier(direction: Vector3)
	CameraEngine.SetFollowLook(
		direction * math.cos(INTERCEPT_LOOK_PITCH)
			+ Vector3.new(0, math.sin(INTERCEPT_LOOK_PITCH), 0),
		INTERCEPT_LOOK_RATE
	)
	task.delay(INTERCEPT_LOOK_SECONDS, CameraEngine.SetFollowLook, nil)
end

local function onHeistAlert(payload: unknown)
	if typeof(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: unknown }
	if data.Kind == "InterceptLanded" and typeof(data.LookDirection) == "Vector3" then
		turnToCarrier(data.LookDirection :: Vector3)
	end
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
	-- A calm rim while the egg is safe, a clear warning once its shields are gone
	local alpha = (if myState.Shields <= 0 then 0.45 else 0.72) + wave * 0.2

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

	local clutchRemote = Remotes.WaitForEvent(Remotes.EventNames.ClutchStealVFX, 10)
	if clutchRemote then
		globalJanitor:Add(clutchRemote.OnClientEvent:Connect(onClutchStealVfx))
	end

	-- Consume MythicTimerSync cleanly (prevents RemoteEvent invocation queue overflow warnings)
	local mythicRemote = Remotes.WaitForEvent(Remotes.EventNames.MythicTimerSync, 10)
	if mythicRemote then
		globalJanitor:Add(mythicRemote.OnClientEvent:Connect(function(payload: unknown)
			if typeof(payload) == "table" then
				local data = payload :: { [string]: unknown }
				if typeof(data.IsActive) == "boolean" then
					localPlayer:SetAttribute("MythicEggActive", data.IsActive)
				end
			end
		end))
	end

	for _, existingPlayer in Players:GetPlayers() do
		watchPlayerRig(existingPlayer)
	end
	globalJanitor:Add(Players.PlayerAdded:Connect(watchPlayerRig))

	globalJanitor:Add(Players.PlayerRemoving:Connect(function(player: Player)
		carrierStates[player.UserId] = nil
		clearCarrierBillboard(player.UserId)
		carryRigs[player] = nil
		local pJan = playerRigJanitors[player]
		if pJan then
			pJan:Destroy()
			playerRigJanitors[player] = nil
		end
	end))

	globalJanitor:Add(RunService.PreSimulation:Connect(stepCarryArmPoses))
	globalJanitor:Add(RunService.RenderStepped:Connect(stepVignette))
end

function HeistJuiceController.Cleanup()
	globalJanitor:Cleanup()
	for userId, cJan in carrierJanitors do
		cJan:Destroy()
		carrierJanitors[userId] = nil
	end
	for player, pJan in playerRigJanitors do
		pJan:Destroy()
		playerRigJanitors[player] = nil
	end
	table.clear(carryRigs)
	table.clear(carrierStates)
	table.clear(vignetteEdges)
	vignetteGui = nil
end

return table.freeze(HeistJuiceController)
