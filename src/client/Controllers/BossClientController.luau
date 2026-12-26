--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local BossesData = require(DataFolder:WaitForChild("Bosses") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local UIFolder = ClientRoot:WaitForChild("UI")
local BossHudView = require(UIFolder:WaitForChild("BossHudView") :: ModuleScript)
local HudController = require(script.Parent:WaitForChild("HudController") :: ModuleScript)
local MovementController = require(script.Parent:WaitForChild("MovementController") :: ModuleScript)
local StateController = require(script.Parent:WaitForChild("StateController") :: ModuleScript)
local WeaponAndAimController =
	require(script.Parent:WaitForChild("WeaponAndAimController") :: ModuleScript)

export type BossAttackContext = {
	BossId: string,
	Phase: number,
	Rng: Random,
	TrackForward: Vector3,
	TrackRight: Vector3,
	TrackCenterX: number,
	TrackFloorY: number,
	TrackWidth: number,
	PlayerRoot: BasePart,
	BossCorePosition: Vector3,
	SpawnFireball: (
		position: Vector3,
		velocity: Vector3,
		radius: number,
		lifetime: number,
		color: Color3?
	) -> (),
	StartHorizontalLaser: (
		telegraphDuration: number,
		activeDuration: number,
		sweepSpeed: number,
		heightOffset: number
	) -> (),
	SpawnVerticalBeam: (
		position: Vector3,
		telegraphDuration: number,
		activeDuration: number,
		beamWidth: number,
		riseFromGround: boolean?,
		padColor: Color3?,
		beamColor: Color3?
	) -> (),
}

export type BossAttackPatternHandler = (ctx: BossAttackContext) -> number

type ActiveFireball = {
	Part: Part,
	Active: boolean,
	Position: Vector3,
	Velocity: Vector3,
	Radius: number,
	ExpiresAt: number,
	SpinSpeed: number,
}

type ActiveVerticalBeam = {
	PadPart: Part,
	BeamPart: Part,
	Active: boolean,
	Position: Vector3,
	StartedAt: number,
	TelegraphDuration: number,
	ActiveDuration: number,
	HalfWidth: number,
	BeamWidth: number,
	RiseFromGround: boolean,
}

type ActiveLaser = {
	Active: boolean,
	Phase: "Telegraph" | "Beam",
	StartedAt: number,
	TelegraphDuration: number,
	ActiveDuration: number,
	HeightY: number,
	CurrentZ: number,
	SweepSpeed: number,
	Forward: Vector3,
	Right: Vector3,
	OriginPos: Vector3,
	TrackWidth: number,
}

local FIREBALL_POOL_SIZE = 22
local VERTICAL_BEAM_POOL_SIZE = 7
local VERTICAL_BEAM_HEIGHT = 36
local SPECIAL_VFX_POOL_SIZE = 4
local HIDDEN_CFRAME = CFrame.new(0, -10000, 0)
local BOSS_LEAD_DISTANCE = 36
local BOSS_HOVER_HEIGHT = 9.5
local DEFAULT_TRACK_WIDTH = 28
local LOOP_DEBOUNCE_SECONDS = 0.6

local DEFAULT_FIREBALL_COLOR = Color3.fromRGB(255, 118, 28)
local MECHA_ORB_COLOR = Color3.fromRGB(56, 228, 255)
local MECHA_ORB_ALT_COLOR = Color3.fromRGB(224, 72, 255)
local MECHA_PAD_COLOR = Color3.fromRGB(255, 48, 128)
local LAVA_TELEGRAPH_COLOR = Color3.fromRGB(255, 36, 42)
local LAVA_PILLAR_COLOR = Color3.fromRGB(255, 112, 28)
local METEOR_COLOR = Color3.fromRGB(255, 76, 32)
local GRAPPLE_ROPE_COLOR = Color3.fromRGB(56, 232, 255)
local SWAP_FLASH_COLOR = Color3.fromRGB(204, 88, 255)
local SWAP_RING_COLOR = Color3.fromRGB(255, 214, 62)
local MIRROR_CABBAGE_COLOR = Color3.fromRGB(82, 240, 118)
local MIRROR_GOLD_CABBAGE_COLOR = Color3.fromRGB(255, 216, 68)
local MIRROR_BASS_CYAN = Color3.fromRGB(56, 235, 255)
local MIRROR_BASS_MAGENTA = Color3.fromRGB(245, 68, 255)
local MIRROR_EQ_COLORS = {
	Color3.fromRGB(64, 245, 132),
	Color3.fromRGB(56, 235, 255),
	Color3.fromRGB(245, 68, 255),
	Color3.fromRGB(255, 214, 62),
}

type SpecialVfxSlot = {
	BeamPart: Part,
	StartColumn: Part,
	EndColumn: Part,
	StartRing: Part,
	EndRing: Part,
	Generation: number,
}

local localPlayer = Players.LocalPlayer

local bossState: Types.BossStatePayload? = nil
local bossRng: Random = Random.new(1)
local activeBossId: string? = nil
local builtBossVisualId: string? = nil
local lastBossHp = -1
local hitFlashUntil = 0
local lastPlayerHitSentAt = 0
local lastLoopAt = 0
local nextAttackAt = 0

-- Track geometry cache
local cachedLoopStart: BasePart? = nil
local cachedLoopEnd: BasePart? = nil
local trackForward = Vector3.new(0, 0, 1)
local trackRight = Vector3.new(1, 0, 0)
local trackCenterX = 0
local trackFloorY = 63
local trackWidth = DEFAULT_TRACK_WIDTH

-- Local client-only visuals (parented under CurrentCamera so other players never see or collide with them)
local localBossFolder: Folder? = nil
local bossModel: Model? = nil
local bossCorePart: BasePart? = nil
local bossLeftWing: BasePart? = nil
local bossRightWing: BasePart? = nil
local bossJawPart: BasePart? = nil
local bossFlashParts: { { Part: BasePart, BaseColor: Color3 } } = {}

local fireballPool: { ActiveFireball } = {}
local verticalBeamPool: { ActiveVerticalBeam } = {}
local specialVfxFolder: Folder? = nil
local specialVfxPool: { SpecialVfxSlot } = {}
local nextSpecialVfxIndex = 1
local laserTelegraphPart: Part? = nil
local laserBeamPart: Part? = nil
local activeLaser: ActiveLaser = {
	Active = false,
	Phase = "Telegraph",
	StartedAt = 0,
	TelegraphDuration = 1.1,
	ActiveDuration = 0.5,
	HeightY = 65,
	CurrentZ = 0,
	SweepSpeed = 48,
	Forward = Vector3.new(0, 0, 1),
	Right = Vector3.new(1, 0, 0),
	OriginPos = Vector3.zero,
	TrackWidth = DEFAULT_TRACK_WIDTH,
}

local bossHudView: BossHudView.BossHudViewInstance? = nil
local requestBossHitRemote: RemoteEvent? = nil

local customAttackHandlers: { [string]: BossAttackPatternHandler } = {}
local connections: { RBXScriptConnection } = {}
local stepConnection: RBXScriptConnection? = nil

local function isFiniteNumber(value: unknown): boolean
	return typeof(value) == "number" and value == value and math.abs(value) < math.huge
end

local function getCharacterRoot(): BasePart?
	local character = localPlayer.Character
	if not character then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function resolveTrackAnchors(worldId: string, isRush: boolean)
	cachedLoopStart = nil
	cachedLoopEnd = nil

	local targetTagWorld = if isRush then "BossRushArena" else worldId

	for _, inst in CollectionService:GetTagged(Registry.CollectionTags.BossLoopStart) do
		if inst:IsA("BasePart") then
			local attrWorld = inst:GetAttribute("WorldId")
			if
				attrWorld == targetTagWorld or (isRush and inst:FindFirstAncestor("BossRushArena"))
			then
				cachedLoopStart = inst
				break
			elseif not cachedLoopStart and attrWorld == worldId then
				cachedLoopStart = inst
			end
		end
	end

	for _, inst in CollectionService:GetTagged(Registry.CollectionTags.BossLoopEnd) do
		if inst:IsA("BasePart") then
			local attrWorld = inst:GetAttribute("WorldId")
			if
				attrWorld == targetTagWorld or (isRush and inst:FindFirstAncestor("BossRushArena"))
			then
				cachedLoopEnd = inst
				break
			elseif not cachedLoopEnd and attrWorld == worldId then
				cachedLoopEnd = inst
			end
		end
	end

	if cachedLoopStart and cachedLoopEnd then
		local delta = cachedLoopEnd.Position - cachedLoopStart.Position
		local flat = Vector3.new(delta.X, 0, delta.Z)
		if flat.Magnitude > 1 then
			trackForward = flat.Unit
		else
			trackForward = Vector3.new(0, 0, 1)
		end
		trackRight = Vector3.new(-trackForward.Z, 0, trackForward.X)
		trackCenterX = cachedLoopStart.Position.X
		trackFloorY = cachedLoopStart.Position.Y - cachedLoopStart.Size.Y * 0.5
		trackWidth = math.max(18, cachedLoopStart.Size.X)
	else
		local root = getCharacterRoot()
		trackForward = Vector3.new(0, 0, 1)
		trackRight = Vector3.new(1, 0, 0)
		trackCenterX = if root then root.Position.X else 0
		trackFloorY = if root then root.Position.Y - 3 else 63
		trackWidth = DEFAULT_TRACK_WIDTH
	end
end

local function createBossPart(props: {
	Name: string,
	Size: Vector3,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	Shape: Enum.PartType?,
	CanQuery: boolean?,
	Parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Size = props.Size
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = if props.CanQuery ~= nil then props.CanQuery else true
	part.CastShadow = false
	if props.Shape then
		part.Shape = props.Shape
	end
	part.Parent = props.Parent
	return part
end

local function buildProceduralDragonBoss(parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "LocalBossModel"
	model.Parent = parent

	table.clear(bossFlashParts)
	local bodyRed = Color3.fromRGB(204, 38, 52)
	local armorDark = Color3.fromRGB(48, 34, 52)
	local bellyGold = Color3.fromRGB(255, 188, 56)
	local flameOrange = Color3.fromRGB(255, 110, 32)
	local eyeYellow = Color3.fromRGB(255, 238, 86)

	local core = createBossPart({
		Name = "BossCore",
		Size = Vector3.new(8, 7, 10),
		Color = bodyRed,
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})
	model.PrimaryPart = core
	bossCorePart = core
	table.insert(bossFlashParts, { Part = core, BaseColor = bodyRed })

	local chestPlate = createBossPart({
		Name = "ChestPlate",
		Size = Vector3.new(6.2, 4.4, 2.2),
		Color = bellyGold,
		Parent = model,
	})
	chestPlate:SetAttribute("LocalOffset", Vector3.new(0, -1.1, -4.4))
	table.insert(bossFlashParts, { Part = chestPlate, BaseColor = bellyGold })

	local head = createBossPart({
		Name = "DragonHead",
		Size = Vector3.new(5.6, 4.6, 6.2),
		Color = bodyRed,
		Parent = model,
	})
	head:SetAttribute("LocalOffset", Vector3.new(0, 3.6, -5.6))
	table.insert(bossFlashParts, { Part = head, BaseColor = bodyRed })

	local jaw = createBossPart({
		Name = "DragonJaw",
		Size = Vector3.new(3.8, 1.8, 3.6),
		Color = flameOrange,
		Material = Enum.Material.Neon,
		Parent = model,
	})
	jaw:SetAttribute("LocalOffset", Vector3.new(0, 1.9, -7.8))
	bossJawPart = jaw

	local eyeL = createBossPart({
		Name = "EyeL",
		Size = Vector3.new(1.1, 1.0, 0.8),
		Color = eyeYellow,
		Material = Enum.Material.Neon,
		Parent = model,
	})
	eyeL:SetAttribute("LocalOffset", Vector3.new(-1.8, 4.4, -8.4))

	local eyeR = createBossPart({
		Name = "EyeR",
		Size = Vector3.new(1.1, 1.0, 0.8),
		Color = eyeYellow,
		Material = Enum.Material.Neon,
		Parent = model,
	})
	eyeR:SetAttribute("LocalOffset", Vector3.new(1.8, 4.4, -8.4))

	local hornL = createBossPart({
		Name = "HornL",
		Size = Vector3.new(1.1, 3.4, 1.2),
		Color = armorDark,
		Parent = model,
	})
	hornL:SetAttribute("LocalOffset", Vector3.new(-2.2, 6.6, -4.4))

	local hornR = createBossPart({
		Name = "HornR",
		Size = Vector3.new(1.1, 3.4, 1.2),
		Color = armorDark,
		Parent = model,
	})
	hornR:SetAttribute("LocalOffset", Vector3.new(2.2, 6.6, -4.4))

	local wingL = createBossPart({
		Name = "WingL",
		Size = Vector3.new(12, 0.9, 6.5),
		Color = armorDark,
		Parent = model,
	})
	bossLeftWing = wingL
	table.insert(bossFlashParts, { Part = wingL, BaseColor = armorDark })

	local wingR = createBossPart({
		Name = "WingR",
		Size = Vector3.new(12, 0.9, 6.5),
		Color = armorDark,
		Parent = model,
	})
	bossRightWing = wingR
	table.insert(bossFlashParts, { Part = wingR, BaseColor = armorDark })

	local tail = createBossPart({
		Name = "DragonTail",
		Size = Vector3.new(3.2, 2.8, 8.5),
		Color = bodyRed,
		Parent = model,
	})
	tail:SetAttribute("LocalOffset", Vector3.new(0, -1.2, 8.4))
	table.insert(bossFlashParts, { Part = tail, BaseColor = bodyRed })

	return model
end

local function buildProceduralMechaBoss(parent: Instance, isTitan: boolean): Model
	local model = Instance.new("Model")
	model.Name = "LocalBossModel"
	model.Parent = parent

	table.clear(bossFlashParts)
	local hullDark = if isTitan then Color3.fromRGB(48, 22, 58) else Color3.fromRGB(30, 38, 58)
	local trimColor = if isTitan then Color3.fromRGB(255, 132, 42) else Color3.fromRGB(56, 228, 255)
	local coreGlow = if isTitan then Color3.fromRGB(255, 206, 56) else Color3.fromRGB(214, 68, 255)
	local cannonColor = if isTitan then Color3.fromRGB(92, 34, 48) else Color3.fromRGB(46, 56, 84)

	local core = createBossPart({
		Name = "BossCore",
		Size = Vector3.new(9.5, 9.5, 8.5),
		Color = hullDark,
		Material = Enum.Material.Metal,
		Parent = model,
	})
	model.PrimaryPart = core
	bossCorePart = core
	table.insert(bossFlashParts, { Part = core, BaseColor = hullDark })

	local reactor = createBossPart({
		Name = "MechaReactorCore",
		Size = Vector3.new(4.4, 4.4, 1.8),
		Color = coreGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		Parent = model,
	})
	reactor:SetAttribute("LocalOffset", Vector3.new(0, 0.2, -4.4))
	bossJawPart = reactor

	local visorHead = createBossPart({
		Name = "MechaHead",
		Size = Vector3.new(5.8, 3.6, 5.2),
		Color = hullDark,
		Material = Enum.Material.Metal,
		Parent = model,
	})
	visorHead:SetAttribute("LocalOffset", Vector3.new(0, 6.4, -1.2))
	table.insert(bossFlashParts, { Part = visorHead, BaseColor = hullDark })

	local visor = createBossPart({
		Name = "MechaVisor",
		Size = Vector3.new(4.8, 1.2, 0.8),
		Color = trimColor,
		Material = Enum.Material.Neon,
		Parent = model,
	})
	visor:SetAttribute("LocalOffset", Vector3.new(0, 6.5, -3.7))

	local podL = createBossPart({
		Name = "CannonPodL",
		Size = Vector3.new(3.2, 3.2, 8.2),
		Color = cannonColor,
		Material = Enum.Material.Metal,
		Parent = model,
	})
	bossLeftWing = podL
	table.insert(bossFlashParts, { Part = podL, BaseColor = cannonColor })

	local podR = createBossPart({
		Name = "CannonPodR",
		Size = Vector3.new(3.2, 3.2, 8.2),
		Color = cannonColor,
		Material = Enum.Material.Metal,
		Parent = model,
	})
	bossRightWing = podR
	table.insert(bossFlashParts, { Part = podR, BaseColor = cannonColor })

	local crown = createBossPart({
		Name = "MechaHaloRing",
		Size = Vector3.new(12.5, 0.7, 1.4),
		Color = trimColor,
		Material = Enum.Material.Neon,
		Parent = model,
	})
	crown:SetAttribute("LocalOffset", Vector3.new(0, 8.8, 0.6))

	if isTitan then
		local pauldronL = createBossPart({
			Name = "TitanPauldronL",
			Size = Vector3.new(4.2, 4.2, 5.2),
			Color = trimColor,
			Material = Enum.Material.Neon,
			Parent = model,
		})
		pauldronL:SetAttribute("LocalOffset", Vector3.new(-6.2, 5.2, 0.2))

		local pauldronR = createBossPart({
			Name = "TitanPauldronR",
			Size = Vector3.new(4.2, 4.2, 5.2),
			Color = trimColor,
			Material = Enum.Material.Neon,
			Parent = model,
		})
		pauldronR:SetAttribute("LocalOffset", Vector3.new(6.2, 5.2, 0.2))
	end

	return model
end

local function buildProceduralMirrorPatrikBoss(parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "LocalBossModel"
	model.Parent = parent

	table.clear(bossFlashParts)
	local furSilver = Color3.fromRGB(218, 224, 236)
	local furAccent = Color3.fromRGB(168, 178, 198)
	local earTipDark = Color3.fromRGB(36, 40, 54)
	local shadesFrame = Color3.fromRGB(16, 18, 28)

	-- Rigid upright standing hare torso (~15 studs total silhouette)
	local core = createBossPart({
		Name = "BossCore",
		Size = Vector3.new(5.2, 7.6, 3.6),
		Color = furSilver,
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})
	model.PrimaryPart = core
	bossCorePart = core
	table.insert(bossFlashParts, { Part = core, BaseColor = furSilver })

	-- Chest crest (pulses on beat / attack telegraph)
	local crest = createBossPart({
		Name = "MirrorChestCrest",
		Size = Vector3.new(2.8, 2.8, 0.8),
		Color = MIRROR_CABBAGE_COLOR,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		Parent = model,
	})
	crest:SetAttribute("LocalOffset", Vector3.new(0, 0.4, -1.9))
	bossJawPart = crest

	-- Stiff unbothered arms pinned straight at sides
	local armL = createBossPart({
		Name = "MirrorArmL",
		Size = Vector3.new(1.3, 5.4, 1.3),
		Color = furAccent,
		Parent = model,
	})
	armL:SetAttribute("LocalOffset", Vector3.new(-3.3, -0.4, 0))
	table.insert(bossFlashParts, { Part = armL, BaseColor = furAccent })

	local armR = createBossPart({
		Name = "MirrorArmR",
		Size = Vector3.new(1.3, 5.4, 1.3),
		Color = furAccent,
		Parent = model,
	})
	armR:SetAttribute("LocalOffset", Vector3.new(3.3, -0.4, 0))
	table.insert(bossFlashParts, { Part = armR, BaseColor = furAccent })

	-- Standing legs
	local legL = createBossPart({
		Name = "MirrorLegL",
		Size = Vector3.new(1.8, 3.6, 2.2),
		Color = furAccent,
		Parent = model,
	})
	legL:SetAttribute("LocalOffset", Vector3.new(-1.4, -5.4, 0))
	table.insert(bossFlashParts, { Part = legL, BaseColor = furAccent })

	local legR = createBossPart({
		Name = "MirrorLegR",
		Size = Vector3.new(1.8, 3.6, 2.2),
		Color = furAccent,
		Parent = model,
	})
	legR:SetAttribute("LocalOffset", Vector3.new(1.4, -5.4, 0))
	table.insert(bossFlashParts, { Part = legR, BaseColor = furAccent })

	-- Lean upright wild-hare head
	local head = createBossPart({
		Name = "MirrorHead",
		Size = Vector3.new(4.2, 4.0, 4.4),
		Color = furSilver,
		Parent = model,
	})
	head:SetAttribute("LocalOffset", Vector3.new(0, 5.6, -0.3))
	table.insert(bossFlashParts, { Part = head, BaseColor = furSilver })

	-- Neon Sigma Sunglasses (deadpan stare centerpiece)
	local shadesBar = createBossPart({
		Name = "NeonShadesBar",
		Size = Vector3.new(4.6, 1.25, 0.7),
		Color = shadesFrame,
		Material = Enum.Material.Metal,
		Parent = model,
	})
	shadesBar:SetAttribute("LocalOffset", Vector3.new(0, 6.0, -2.55))

	local lensL = createBossPart({
		Name = "NeonLensL",
		Size = Vector3.new(1.75, 0.9, 0.2),
		Color = MIRROR_BASS_MAGENTA,
		Material = Enum.Material.Neon,
		Parent = model,
	})
	lensL:SetAttribute("LocalOffset", Vector3.new(-1.15, 6.0, -2.92))

	local lensR = createBossPart({
		Name = "NeonLensR",
		Size = Vector3.new(1.75, 0.9, 0.2),
		Color = MIRROR_BASS_CYAN,
		Material = Enum.Material.Neon,
		Parent = model,
	})
	lensR:SetAttribute("LocalOffset", Vector3.new(1.15, 6.0, -2.92))

	-- Extra-tall upright hare ears with dark tips
	local earL = createBossPart({
		Name = "MirrorEarL",
		Size = Vector3.new(1.0, 5.2, 0.8),
		Color = furSilver,
		Parent = model,
	})
	earL:SetAttribute("LocalOffset", Vector3.new(-1.2, 10.0, 0.2))
	table.insert(bossFlashParts, { Part = earL, BaseColor = furSilver })

	local earTipL = createBossPart({
		Name = "MirrorEarTipL",
		Size = Vector3.new(1.05, 1.2, 0.85),
		Color = earTipDark,
		Parent = model,
	})
	earTipL:SetAttribute("LocalOffset", Vector3.new(-1.2, 12.6, 0.2))

	local earR = createBossPart({
		Name = "MirrorEarR",
		Size = Vector3.new(1.0, 5.2, 0.8),
		Color = furSilver,
		Parent = model,
	})
	earR:SetAttribute("LocalOffset", Vector3.new(1.2, 10.0, 0.2))
	table.insert(bossFlashParts, { Part = earR, BaseColor = furSilver })

	local earTipR = createBossPart({
		Name = "MirrorEarTipR",
		Size = Vector3.new(1.05, 1.2, 0.85),
		Color = earTipDark,
		Parent = model,
	})
	earTipR:SetAttribute("LocalOffset", Vector3.new(1.2, 12.6, 0.2))

	-- Twin orbiting bass subwoofer neon rings (repurposing wing slots for smooth animation)
	local ringOuter = createBossPart({
		Name = "MirrorBassRingOuter",
		Size = Vector3.new(0.55, 14.0, 14.0),
		Color = MIRROR_BASS_CYAN,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		Transparency = 0.28,
		Parent = model,
	})
	bossLeftWing = ringOuter

	local ringInner = createBossPart({
		Name = "MirrorBassRingInner",
		Size = Vector3.new(0.55, 10.2, 10.2),
		Color = MIRROR_BASS_MAGENTA,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		Transparency = 0.22,
		Parent = model,
	})
	bossRightWing = ringInner

	return model
end

local function rebuildBossVisualForId(bossId: string)
	if not localBossFolder then
		return
	end
	if builtBossVisualId == bossId and bossModel and bossModel.Parent == localBossFolder then
		return
	end

	if bossModel then
		bossModel:Destroy()
		bossModel = nil
	end
	bossCorePart = nil
	bossLeftWing = nil
	bossRightWing = nil
	bossJawPart = nil

	if bossId == "World4PatrikMirror" then
		bossModel = buildProceduralMirrorPatrikBoss(localBossFolder)
	elseif bossId == "World2Mecha" then
		bossModel = buildProceduralMechaBoss(localBossFolder, false)
	elseif bossId == "World3Titan" then
		bossModel = buildProceduralMechaBoss(localBossFolder, true)
	else
		bossModel = buildProceduralDragonBoss(localBossFolder)
	end
	builtBossVisualId = bossId
end

local function ensureLocalBossAssets(bossId: string)
	local parent: Instance = workspace.CurrentCamera or workspace
	if localBossFolder and localBossFolder.Parent == parent then
		rebuildBossVisualForId(bossId)
		return
	end

	if localBossFolder then
		localBossFolder:Destroy()
	end
	builtBossVisualId = nil

	local folder = Instance.new("Folder")
	folder.Name = "ClientLocalBossArena"
	folder.Parent = parent
	localBossFolder = folder

	rebuildBossVisualForId(bossId)

	-- Pre-allocate Fireball / Energy Orb Pool
	table.clear(fireballPool)
	for index = 1, FIREBALL_POOL_SIZE do
		local fb = createBossPart({
			Name = "BossFireball_" .. tostring(index),
			Size = Vector3.new(3.4, 3.4, 3.4),
			Color = DEFAULT_FIREBALL_COLOR,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanQuery = false,
			Parent = folder,
		})
		fb.CFrame = HIDDEN_CFRAME
		fireballPool[index] = {
			Part = fb,
			Active = false,
			Position = Vector3.zero,
			Velocity = Vector3.zero,
			Radius = 1.7,
			ExpiresAt = 0,
			SpinSpeed = 0,
		}
	end

	-- Pre-allocate Vertical Beam Telegraph Squares + Plasma Pillars (World 2 Mecha)
	table.clear(verticalBeamPool)
	for index = 1, VERTICAL_BEAM_POOL_SIZE do
		local pad = createBossPart({
			Name = "BossBeamPad_" .. tostring(index),
			Size = Vector3.new(6, 0.35, 6),
			Color = Color3.fromRGB(255, 48, 128),
			Material = Enum.Material.Neon,
			Transparency = 0.38,
			CanQuery = false,
			Parent = folder,
		})
		pad.CFrame = HIDDEN_CFRAME

		local pillar = createBossPart({
			Name = "BossVerticalBeam_" .. tostring(index),
			Size = Vector3.new(5.4, VERTICAL_BEAM_HEIGHT, 5.4),
			Color = MECHA_ORB_COLOR,
			Material = Enum.Material.Neon,
			Transparency = 0.12,
			CanQuery = false,
			Parent = folder,
		})
		pillar.CFrame = HIDDEN_CFRAME

		verticalBeamPool[index] = {
			PadPart = pad,
			BeamPart = pillar,
			Active = false,
			Position = Vector3.zero,
			StartedAt = 0,
			TelegraphDuration = 1.0,
			ActiveDuration = 0.55,
			HalfWidth = 2.7,
			BeamWidth = 5.4,
			RiseFromGround = false,
		}
	end

	-- Pre-allocate Horizontal Laser Telegraph + Active Beam (World 1 Dragon)
	local telegraph = createBossPart({
		Name = "BossLaserTelegraph",
		Size = Vector3.new(DEFAULT_TRACK_WIDTH, 0.45, 2.0),
		Color = Color3.fromRGB(255, 42, 64),
		Material = Enum.Material.Neon,
		Transparency = 0.42,
		CanQuery = false,
		Parent = folder,
	})
	telegraph.CFrame = HIDDEN_CFRAME
	laserTelegraphPart = telegraph

	local beam = createBossPart({
		Name = "BossLaserBeam",
		Size = Vector3.new(DEFAULT_TRACK_WIDTH, 2.1, 2.2),
		Color = Color3.fromRGB(255, 168, 48),
		Material = Enum.Material.Neon,
		Transparency = 0.05,
		CanQuery = false,
		Parent = folder,
	})
	beam.CFrame = HIDDEN_CFRAME
	laserBeamPart = beam
end

local function clearProjectiles()
	for _, entry in fireballPool do
		entry.Active = false
		entry.Part.CFrame = HIDDEN_CFRAME
	end
	for _, vb in verticalBeamPool do
		vb.Active = false
		vb.PadPart.CFrame = HIDDEN_CFRAME
		vb.BeamPart.CFrame = HIDDEN_CFRAME
	end
	activeLaser.Active = false
	if laserTelegraphPart then
		laserTelegraphPart.CFrame = HIDDEN_CFRAME
	end
	if laserBeamPart then
		laserBeamPart.CFrame = HIDDEN_CFRAME
	end
end

local function hideBossVisuals()
	clearProjectiles()
	if bossModel then
		for _, child in bossModel:GetChildren() do
			if child:IsA("BasePart") then
				child.CFrame = HIDDEN_CFRAME
			end
		end
	end
end

local function updateBossPose(baseCFrame: CFrame, now: number)
	if not bossModel or not bossCorePart then
		return
	end

	bossCorePart.CFrame = baseCFrame

	for _, child in bossModel:GetChildren() do
		if child:IsA("BasePart") and child ~= bossCorePart then
			local offset = child:GetAttribute("LocalOffset")
			if typeof(offset) == "Vector3" then
				child.CFrame = baseCFrame * CFrame.new(offset)
			end
		end
	end

	local isMirrorPatrik = builtBossVisualId == "World4PatrikMirror"
	local isMecha = builtBossVisualId == "World2Mecha" or builtBossVisualId == "World3Titan"
	if isMirrorPatrik then
		-- Ultra-nonchalant rigid standing hare while neon bass subwoofer rings orbit behind him
		local bassPulse = 1 + 0.14 * math.abs(math.sin(now * 7.2))
		if bossLeftWing then
			bossLeftWing.Size = Vector3.new(0.55, 13.6 * bassPulse, 13.6 * bassPulse)
			bossLeftWing.CFrame = baseCFrame
				* CFrame.new(0, 1.2, 4.2)
				* CFrame.Angles(0, math.rad(90), now * 1.4)
		end
		if bossRightWing then
			bossRightWing.Size = Vector3.new(0.55, 9.8 * bassPulse, 9.8 * bassPulse)
			bossRightWing.CFrame = baseCFrame
				* CFrame.new(0, 1.2, 3.2)
				* CFrame.Angles(math.sin(now * 2.2) * 0.25, math.rad(90), -now * 2.1)
		end
	elseif isMecha then
		-- Hovering twin shoulder cannons recoil/bob rhythmically
		local podBob = math.sin(now * 4.5) * 0.65
		if bossLeftWing then
			bossLeftWing.CFrame = baseCFrame * CFrame.new(-6.8, 2.2 + podBob, -1.4)
		end
		if bossRightWing then
			bossRightWing.CFrame = baseCFrame * CFrame.new(6.8, 2.2 - podBob, -1.4)
		end
	else
		local flapAngle = math.sin(now * 6.5) * 0.36
		if bossLeftWing then
			bossLeftWing.CFrame = baseCFrame
				* CFrame.new(-4.0, 1.4, 0.5)
				* CFrame.Angles(0, 0, flapAngle)
				* CFrame.new(-5.5, 0, 0)
		end
		if bossRightWing then
			bossRightWing.CFrame = baseCFrame
				* CFrame.new(4.0, 1.4, 0.5)
				* CFrame.Angles(0, 0, -flapAngle)
				* CFrame.new(5.5, 0, 0)
		end
	end

	-- Hit flash tint + reactor/jaw charge glow telegraph
	local flashing = now < hitFlashUntil
	for _, entry in bossFlashParts do
		entry.Part.Color = if flashing then Color3.fromRGB(255, 255, 255) else entry.BaseColor
	end
	if bossJawPart then
		local charging = activeLaser.Active or (nextAttackAt > 0 and now >= nextAttackAt - 0.38)
		if isMirrorPatrik then
			bossJawPart.Color = if charging then MIRROR_GOLD_CABBAGE_COLOR else MIRROR_CABBAGE_COLOR
		elseif isMecha then
			bossJawPart.Color = if charging
				then Color3.fromRGB(255, 255, 255)
				else Color3.fromRGB(214, 68, 255)
		else
			bossJawPart.Color = if charging
				then Color3.fromRGB(255, 245, 110)
				else Color3.fromRGB(255, 110, 32)
		end
	end
end

local function spawnFireball(
	position: Vector3,
	velocity: Vector3,
	radius: number,
	lifetime: number,
	color: Color3?
)
	for _, entry in fireballPool do
		if not entry.Active then
			entry.Active = true
			entry.Position = position
			entry.Velocity = velocity
			entry.Radius = radius
			entry.ExpiresAt = os.clock() + lifetime
			entry.SpinSpeed = if activeBossId == "World4PatrikMirror" then 6.5 else 0
			entry.Part.Color = color or DEFAULT_FIREBALL_COLOR
			entry.Part.Size = Vector3.new(radius * 2, radius * 2, radius * 2)
			entry.Part.CFrame = CFrame.new(position)
			return
		end
	end
end

local function spawnVerticalBeam(
	position: Vector3,
	telegraphDuration: number,
	activeDuration: number,
	beamWidth: number,
	riseFromGround: boolean?,
	padColor: Color3?,
	beamColor: Color3?
)
	for _, entry in verticalBeamPool do
		if not entry.Active then
			entry.Active = true
			entry.Position = position
			entry.StartedAt = os.clock()
			entry.TelegraphDuration = telegraphDuration
			entry.ActiveDuration = activeDuration
			entry.HalfWidth = beamWidth * 0.5
			entry.BeamWidth = beamWidth
			entry.RiseFromGround = riseFromGround == true
			entry.PadPart.Color = padColor or MECHA_PAD_COLOR
			entry.BeamPart.Color = beamColor or MECHA_ORB_COLOR
			entry.PadPart.Size = Vector3.new(beamWidth + 0.6, 0.35, beamWidth + 0.6)
			entry.PadPart.CFrame = CFrame.new(position.X, trackFloorY + 0.25, position.Z)
			entry.BeamPart.Size = Vector3.new(beamWidth, VERTICAL_BEAM_HEIGHT, beamWidth)
			entry.BeamPart.CFrame = HIDDEN_CFRAME
			return
		end
	end
end

local function startHorizontalLaser(
	telegraphDuration: number,
	activeDuration: number,
	sweepSpeed: number,
	heightOffset: number
)
	local bossPos = if bossCorePart then bossCorePart.Position else Vector3.zero
	activeLaser.Active = true
	activeLaser.Phase = "Telegraph"
	activeLaser.StartedAt = os.clock()
	activeLaser.TelegraphDuration = telegraphDuration
	activeLaser.ActiveDuration = activeDuration
	activeLaser.HeightY = trackFloorY + heightOffset
	activeLaser.SweepSpeed = sweepSpeed
	activeLaser.Forward = trackForward
	activeLaser.Right = trackRight
	activeLaser.TrackWidth = trackWidth
	activeLaser.OriginPos = Vector3.new(trackCenterX, activeLaser.HeightY, bossPos.Z)
	activeLaser.CurrentZ = 0
end

local function runWorld1DragonAttack(ctx: BossAttackContext): number
	local isPhase2 = ctx.Phase >= 2
	local roll = ctx.Rng:NextNumber()
	if roll < 0.62 then
		local laneCount = 5
		local laneStep = (ctx.TrackWidth - 6) / (laneCount - 1)
		local startX = -((laneCount - 1) * laneStep * 0.5)
		local safeLaneA = ctx.Rng:NextInteger(1, laneCount)
		local safeLaneB = if isPhase2 then safeLaneA else ((safeLaneA % laneCount) + 1)

		local speed = if isPhase2 then 66 else 52
		local launchDist = 30
		local spawnCenter = Vector3.new(
			ctx.TrackCenterX,
			ctx.TrackFloorY + 3.0,
			ctx.PlayerRoot.Position.Z
		) + ctx.TrackForward * launchDist
		local velocity = -ctx.TrackForward * speed

		for lane = 1, laneCount do
			if lane ~= safeLaneA and lane ~= safeLaneB then
				local laneX = startX + (lane - 1) * laneStep
				local pos = spawnCenter + ctx.TrackRight * laneX
				ctx.SpawnFireball(pos, velocity, 1.75, 2.4, DEFAULT_FIREBALL_COLOR)
			end
		end

		return if isPhase2 then 1.55 else 2.15
	else
		local telegraphDur = if isPhase2 then 0.90 else 1.15
		local activeDur = 0.95
		local sweepSpeed = if isPhase2 then 64 else 50
		ctx.StartHorizontalLaser(telegraphDur, activeDur, sweepSpeed, 2.1)
		return telegraphDur + activeDur + (if isPhase2 then 0.75 else 1.1)
	end
end

local function runWorld2MechaAttack(ctx: BossAttackContext): number
	local isPhase2 = ctx.Phase >= 2
	local roll = ctx.Rng:NextNumber()

	if roll < 0.52 then
		-- Attack 1: Vertical Orbital Beam Telegraph Squares -> Sky Plasma Pillars
		local beamCount = if isPhase2 then 4 else 3
		local telegraphDur = if isPhase2 then 0.78 else 1.05
		local activeDur = 0.55
		local laneSpread = (ctx.TrackWidth - 7) * 0.5

		for index = 1, beamCount do
			local zAhead = 14 + (index - 1) * 11
			local lateral = ctx.Rng:NextNumber(-laneSpread, laneSpread)
			local strikePos = Vector3.new(
				ctx.TrackCenterX,
				ctx.TrackFloorY,
				ctx.PlayerRoot.Position.Z
			) + ctx.TrackForward * zAhead + ctx.TrackRight * lateral
			ctx.SpawnVerticalBeam(strikePos, telegraphDur, activeDur, 5.4)
		end

		return telegraphDur + activeDur + (if isPhase2 then 0.45 else 0.85)
	else
		-- Attack 2: Cross-Fire Energy Orbs (X-pattern diagonally across the runway)
		local pairCount = if isPhase2 then 3 else 2
		local forwardSpeed = if isPhase2 then 64 else 50
		local crossSpeed = if isPhase2 then 24 else 18
		local edgeOffset = (ctx.TrackWidth - 5) * 0.5

		for pairIdx = 1, pairCount do
			local launchDist = 28 + (pairIdx - 1) * 14
			local center = Vector3.new(
				ctx.TrackCenterX,
				ctx.TrackFloorY + 3.2,
				ctx.PlayerRoot.Position.Z
			) + ctx.TrackForward * launchDist

			local leftOrigin = center - ctx.TrackRight * edgeOffset
			local rightOrigin = center + ctx.TrackRight * edgeOffset
			local leftVel = -ctx.TrackForward * forwardSpeed + ctx.TrackRight * crossSpeed
			local rightVel = -ctx.TrackForward * forwardSpeed - ctx.TrackRight * crossSpeed

			ctx.SpawnFireball(leftOrigin, leftVel, 1.65, 2.3, MECHA_ORB_COLOR)
			ctx.SpawnFireball(rightOrigin, rightVel, 1.65, 2.3, MECHA_ORB_ALT_COLOR)
		end

		return if isPhase2 then 1.3 else 1.85
	end
end

local function spawnTitanLavaPillars(ctx: BossAttackContext, count: number, telegraphDur: number)
	local laneSpread = (ctx.TrackWidth - 6) * 0.5
	for index = 1, count do
		local zAhead = 15 + (index - 1) * 10
		local lateral = ctx.Rng:NextNumber(-laneSpread, laneSpread)
		local strikePos = Vector3.new(ctx.TrackCenterX, ctx.TrackFloorY, ctx.PlayerRoot.Position.Z)
			+ ctx.TrackForward * zAhead
			+ ctx.TrackRight * lateral
		ctx.SpawnVerticalBeam(
			strikePos,
			telegraphDur,
			0.65,
			6.0,
			true,
			LAVA_TELEGRAPH_COLOR,
			LAVA_PILLAR_COLOR
		)
	end
end

local function spawnTitanMeteorShower(ctx: BossAttackContext, count: number, fallSpeed: number)
	local laneSpread = (ctx.TrackWidth - 6) * 0.5
	for index = 1, count do
		local zAhead = 22 + (index - 1) * 8 + ctx.Rng:NextNumber(-2, 3)
		local lateral = ctx.Rng:NextNumber(-laneSpread, laneSpread)
		local dropHeight = 32 + ctx.Rng:NextNumber(0, 12)
		local spawnPos = Vector3.new(
			ctx.TrackCenterX,
			ctx.TrackFloorY + dropHeight,
			ctx.PlayerRoot.Position.Z
		) + ctx.TrackForward * zAhead + ctx.TrackRight * lateral
		local velocity = -ctx.TrackForward * 22 + Vector3.new(0, -fallSpeed, 0)
		ctx.SpawnFireball(spawnPos, velocity, 2.15, 2.2, METEOR_COLOR)
	end
end

local function runWorld3TitanAttack(ctx: BossAttackContext): number
	local phase = ctx.Phase
	if phase >= 3 then
		-- Phase 3 Cosmic Cataclysm: Simultaneous Rising Lava Pillars + Rapid Meteor Barrage!
		spawnTitanLavaPillars(ctx, 4, 0.72)
		spawnTitanMeteorShower(ctx, 5, 38)
		return 1.55
	end

	local isPhase2 = phase >= 2
	local roll = ctx.Rng:NextNumber()
	if roll < 0.52 then
		-- Attack 1: Rising Lava Pillars with pulsing crimson ground telegraph
		local count = if isPhase2 then 5 else 3
		local telegraphDur = if isPhase2 then 0.80 else 1.05
		spawnTitanLavaPillars(ctx, count, telegraphDur)
		return telegraphDur + 0.65 + (if isPhase2 then 0.45 else 0.75)
	else
		-- Attack 2: Flaming Meteor Shower plunging from above onto the track
		local meteorCount = if isPhase2 then 6 else 4
		local fallSpeed = if isPhase2 then 36 else 28
		spawnTitanMeteorShower(ctx, meteorCount, fallSpeed)
		return if isPhase2 then 1.45 else 1.95
	end
end

local function spawnMirrorSpinningCabbages(
	ctx: BossAttackContext,
	laneCount: number,
	speed: number,
	goldenVariant: boolean
)
	local laneStep = (ctx.TrackWidth - 6) / math.max(1, laneCount - 1)
	local startX = -((laneCount - 1) * laneStep * 0.5)
	local safeLane = ctx.Rng:NextInteger(1, laneCount)
	local spawnCenter = Vector3.new(
		ctx.TrackCenterX,
		ctx.TrackFloorY + 3.2,
		ctx.PlayerRoot.Position.Z
	) + ctx.TrackForward * 34
	local velocity = -ctx.TrackForward * speed
	local color = if goldenVariant then MIRROR_GOLD_CABBAGE_COLOR else MIRROR_CABBAGE_COLOR

	for lane = 1, laneCount do
		if lane ~= safeLane then
			local laneX = startX + (lane - 1) * laneStep
			local pos = spawnCenter + ctx.TrackRight * laneX
			ctx.SpawnFireball(pos, velocity, 2.2, 2.4, color)
		end
	end
end

local function spawnMirrorEqualizerBars(
	ctx: BossAttackContext,
	barCount: number,
	telegraphDur: number
)
	local laneSpread = (ctx.TrackWidth - 6) * 0.5
	for idx = 1, barCount do
		local zAhead = 16 + (idx - 1) * 9.5
		local lateral = ctx.Rng:NextNumber(-laneSpread, laneSpread)
		local barColor = MIRROR_EQ_COLORS[((idx - 1) % #MIRROR_EQ_COLORS) + 1]
		local strikePos = Vector3.new(ctx.TrackCenterX, ctx.TrackFloorY, ctx.PlayerRoot.Position.Z)
			+ ctx.TrackForward * zAhead
			+ ctx.TrackRight * lateral
		ctx.SpawnVerticalBeam(
			strikePos,
			telegraphDur,
			0.58,
			5.2,
			true,
			MIRROR_BASS_MAGENTA,
			barColor
		)
	end
end

local function runWorld4PatrikMirrorAttack(ctx: BossAttackContext): number
	local phase = ctx.Phase
	if phase >= 3 then
		-- Phase 3 "Ultra-Nonchalant Bass Cataclysm":
		-- Deadpan stare pause -> RGB Equalizer Pillars + Spinning Golden Kapustochkas + Bass Ring Sweep!
		local roll = ctx.Rng:NextNumber()
		if roll < 0.5 then
			spawnMirrorEqualizerBars(ctx, 4, 0.72)
			spawnMirrorSpinningCabbages(ctx, 5, 68, true)
			return 1.55
		else
			spawnMirrorSpinningCabbages(ctx, 5, 64, false)
			ctx.StartHorizontalLaser(0.85, 0.9, 68, 2.0)
			return 1.95
		end
	end

	local isPhase2 = phase >= 2
	local roll = ctx.Rng:NextNumber()
	if roll < 0.36 then
		-- Attack 1: Spinning Giant Kapustochka Barrage
		spawnMirrorSpinningCabbages(ctx, 5, if isPhase2 then 64 else 52, isPhase2)
		return if isPhase2 then 1.45 else 1.95
	elseif roll < 0.70 then
		-- Attack 2: RGB Equalizer Obstacle Pillars synced to bass beat
		local count = if isPhase2 then 5 else 3
		local telegraphDur = if isPhase2 then 0.76 else 1.0
		spawnMirrorEqualizerBars(ctx, count, telegraphDur)
		return telegraphDur + 0.58 + (if isPhase2 then 0.45 else 0.75)
	else
		-- Attack 3: Deadpan Stare Bass Shockwave Sweep (jumpable neon shockwave across the track)
		local telegraphDur = if isPhase2 then 0.85 else 1.1
		local sweepSpeed = if isPhase2 then 66 else 52
		ctx.StartHorizontalLaser(telegraphDur, 0.95, sweepSpeed, 2.0)
		return telegraphDur + 0.95 + (if isPhase2 then 0.65 else 0.95)
	end
end

local function reportPlayerHit(attackKind: string, knockDir: Vector3)
	local now = os.clock()
	if now - lastPlayerHitSentAt < Config.BossHitInvulnSeconds then
		return
	end
	lastPlayerHitSentAt = now

	if requestBossHitRemote then
		local payload: Types.BossHitPlayerPayload = {
			AttackKind = attackKind,
		}
		requestBossHitRemote:FireServer(payload)
	end

	MovementController.SimulateDisruption("Knockback", knockDir * 16 + Vector3.new(0, 14, 0), 0.35)
end

local function handleSeamlessTrackLoop(root: BasePart, now: number)
	if not cachedLoopStart or not cachedLoopEnd then
		return
	end
	if now - lastLoopAt < LOOP_DEBOUNCE_SECONDS then
		return
	end

	local pastEnd = (root.Position - cachedLoopEnd.Position):Dot(trackForward)
	if pastEnd < 0 then
		return
	end

	lastLoopAt = now
	local character = localPlayer.Character
	if not character then
		return
	end

	local offset = cachedLoopStart.Position - cachedLoopEnd.Position
	local savedVel = root.AssemblyLinearVelocity
	local savedAngVel = root.AssemblyAngularVelocity

	character:PivotTo(root.CFrame + offset)
	root.AssemblyLinearVelocity = savedVel
	root.AssemblyAngularVelocity = savedAngVel

	local camera = workspace.CurrentCamera
	if camera then
		camera.CFrame = camera.CFrame + offset
	end

	for _, entry in fireballPool do
		if entry.Active then
			entry.Position += offset
			entry.Part.CFrame = CFrame.new(entry.Position)
		end
	end
	for _, vb in verticalBeamPool do
		if vb.Active then
			vb.Position += offset
			vb.PadPart.CFrame = CFrame.new(vb.Position.X, trackFloorY + 0.25, vb.Position.Z)
		end
	end
	if activeLaser.Active then
		activeLaser.OriginPos += offset
	end
end

local function updateProjectilesAndLaser(root: BasePart, dt: number, now: number)
	local playerPos = root.Position

	-- 1) Update Fireballs / Energy Orbs
	for _, entry in fireballPool do
		if not entry.Active then
			continue
		end

		if now >= entry.ExpiresAt then
			entry.Active = false
			entry.Part.CFrame = HIDDEN_CFRAME
			continue
		end

		entry.Position += entry.Velocity * dt
		if entry.SpinSpeed > 0 then
			entry.Part.CFrame = CFrame.new(entry.Position)
				* CFrame.Angles(now * entry.SpinSpeed, now * entry.SpinSpeed * 1.3, 0)
		else
			entry.Part.CFrame = CFrame.new(entry.Position)
		end

		local dist = (entry.Position - playerPos).Magnitude
		if dist <= entry.Radius + 2.1 then
			entry.Active = false
			entry.Part.CFrame = HIDDEN_CFRAME
			reportPlayerHit("Projectile", -trackForward)
		end
	end

	-- 2) Update Vertical Orbital Beams (World 2 Mecha) & Rising Lava Pillars (World 3 Titan)
	for _, vb in verticalBeamPool do
		if not vb.Active then
			continue
		end

		local elapsed = now - vb.StartedAt
		if elapsed < vb.TelegraphDuration then
			local pulse = 0.16 + 0.40 * math.abs(math.sin(elapsed * 22))
			vb.PadPart.Transparency = pulse
			vb.PadPart.CFrame = CFrame.new(vb.Position.X, trackFloorY + 0.25, vb.Position.Z)
			vb.BeamPart.CFrame = HIDDEN_CFRAME
		elseif elapsed < vb.TelegraphDuration + vb.ActiveDuration then
			vb.PadPart.Transparency = 0.08
			local activeElapsed = elapsed - vb.TelegraphDuration
			local currentHeight = VERTICAL_BEAM_HEIGHT
			if vb.RiseFromGround then
				local riseAlpha = math.clamp(activeElapsed / 0.18, 0.15, 1)
				currentHeight = VERTICAL_BEAM_HEIGHT * riseAlpha
				vb.BeamPart.Size = Vector3.new(vb.BeamWidth, currentHeight, vb.BeamWidth)
			end
			vb.BeamPart.CFrame =
				CFrame.new(vb.Position.X, trackFloorY + currentHeight * 0.5, vb.Position.Z)

			local dx = math.abs(playerPos.X - vb.Position.X)
			local dz = math.abs(playerPos.Z - vb.Position.Z)
			if dx <= vb.HalfWidth + 1.0 and dz <= vb.HalfWidth + 1.0 then
				local hitKind = if vb.RiseFromGround then "LavaPillar" else "VerticalBeam"
				reportPlayerHit(hitKind, -trackForward)
			end
		else
			vb.Active = false
			vb.PadPart.CFrame = HIDDEN_CFRAME
			vb.BeamPart.CFrame = HIDDEN_CFRAME
		end
	end

	-- 3) Update Horizontal Laser Telegraph / Beam (World 1 Dragon)
	if not activeLaser.Active then
		if laserTelegraphPart then
			laserTelegraphPart.CFrame = HIDDEN_CFRAME
		end
		if laserBeamPart then
			laserBeamPart.CFrame = HIDDEN_CFRAME
		end
		return
	end

	local elapsed = now - activeLaser.StartedAt
	if elapsed < activeLaser.TelegraphDuration then
		activeLaser.Phase = "Telegraph"
		local warnPos = Vector3.new(trackCenterX, activeLaser.HeightY, playerPos.Z)
			+ activeLaser.Forward * 14
		if laserTelegraphPart then
			local pulse = 0.25 + 0.35 * math.abs(math.sin(elapsed * 18))
			laserTelegraphPart.Color = if activeBossId == "World4PatrikMirror"
				then MIRROR_BASS_MAGENTA
				else Color3.fromRGB(255, 42, 64)
			laserTelegraphPart.Size = Vector3.new(activeLaser.TrackWidth, 0.55, 2.2)
			laserTelegraphPart.Transparency = pulse
			laserTelegraphPart.CFrame = CFrame.lookAt(warnPos, warnPos + activeLaser.Forward)
		end
		if laserBeamPart then
			laserBeamPart.CFrame = HIDDEN_CFRAME
		end
		activeLaser.OriginPos = warnPos + activeLaser.Forward * 16
		activeLaser.CurrentZ = 0
	elseif elapsed < activeLaser.TelegraphDuration + activeLaser.ActiveDuration then
		activeLaser.Phase = "Beam"
		if laserTelegraphPart then
			laserTelegraphPart.CFrame = HIDDEN_CFRAME
		end

		activeLaser.CurrentZ += activeLaser.SweepSpeed * dt
		local beamPos = activeLaser.OriginPos - activeLaser.Forward * activeLaser.CurrentZ
		if laserBeamPart then
			laserBeamPart.Color = if activeBossId == "World4PatrikMirror"
				then MIRROR_BASS_CYAN
				else Color3.fromRGB(255, 168, 48)
			laserBeamPart.Size = Vector3.new(activeLaser.TrackWidth, 2.0, 2.2)
			laserBeamPart.CFrame = CFrame.lookAt(beamPos, beamPos + activeLaser.Forward)
		end

		local alongDist = math.abs((playerPos - beamPos):Dot(activeLaser.Forward))
		local lateralDist = math.abs((playerPos - beamPos):Dot(activeLaser.Right))
		local heightAboveBeam = playerPos.Y - activeLaser.HeightY
		if
			alongDist <= 2.4
			and lateralDist <= activeLaser.TrackWidth * 0.5
			and heightAboveBeam <= 2.6
			and heightAboveBeam >= -2.5
		then
			reportPlayerHit("HorizontalLaser", -activeLaser.Forward)
		end
	else
		activeLaser.Active = false
		if laserTelegraphPart then
			laserTelegraphPart.CFrame = HIDDEN_CFRAME
		end
		if laserBeamPart then
			laserBeamPart.CFrame = HIDDEN_CFRAME
		end
	end
end

local function selectAttackHandler(bossId: string): BossAttackPatternHandler
	local custom = customAttackHandlers[bossId]
	if custom then
		return custom
	end
	if bossId == "World4PatrikMirror" then
		return runWorld4PatrikMirrorAttack
	end
	if bossId == "World3Titan" then
		return runWorld3TitanAttack
	end
	if bossId == "World2Mecha" then
		return runWorld2MechaAttack
	end
	return runWorld1DragonAttack
end

local function ensureSpecialGadgetVfxPool()
	local parent: Instance = workspace.CurrentCamera or workspace
	if specialVfxFolder and specialVfxFolder.Parent == parent then
		return
	end
	if specialVfxFolder then
		specialVfxFolder:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "_SpecialGadgetVfxPool"
	folder.Parent = parent
	specialVfxFolder = folder

	table.clear(specialVfxPool)
	for idx = 1, SPECIAL_VFX_POOL_SIZE do
		local beam = createBossPart({
			Name = string.format("SpecialBeam_%d", idx),
			Size = Vector3.new(0.45, 0.45, 4),
			Color = GRAPPLE_ROPE_COLOR,
			Material = Enum.Material.Neon,
			Transparency = 1,
			CanQuery = false,
			Parent = folder,
		})
		beam.CFrame = HIDDEN_CFRAME

		local startCol = createBossPart({
			Name = string.format("SwapStartCol_%d", idx),
			Size = Vector3.new(3.5, 16, 3.5),
			Color = SWAP_FLASH_COLOR,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			Transparency = 1,
			CanQuery = false,
			Parent = folder,
		})
		startCol.CFrame = HIDDEN_CFRAME

		local endCol = createBossPart({
			Name = string.format("SwapEndCol_%d", idx),
			Size = Vector3.new(3.5, 16, 3.5),
			Color = SWAP_FLASH_COLOR,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			Transparency = 1,
			CanQuery = false,
			Parent = folder,
		})
		endCol.CFrame = HIDDEN_CFRAME

		local startRing = createBossPart({
			Name = string.format("SwapStartRing_%d", idx),
			Size = Vector3.new(0.25, 2.2, 2.2),
			Color = SWAP_RING_COLOR,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			Transparency = 1,
			CanQuery = false,
			Parent = folder,
		})
		startRing.CFrame = HIDDEN_CFRAME

		local endRing = createBossPart({
			Name = string.format("SwapEndRing_%d", idx),
			Size = Vector3.new(0.25, 2.2, 2.2),
			Color = SWAP_RING_COLOR,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			Transparency = 1,
			CanQuery = false,
			Parent = folder,
		})
		endRing.CFrame = HIDDEN_CFRAME

		specialVfxPool[idx] = {
			BeamPart = beam,
			StartColumn = startCol,
			EndColumn = endCol,
			StartRing = startRing,
			EndRing = endRing,
			Generation = 0,
		}
	end
end

local function playSpecialGadgetVfx(kind: string, startPos: Vector3, endPos: Vector3)
	ensureSpecialGadgetVfxPool()
	if #specialVfxPool == 0 then
		return
	end

	local slot = specialVfxPool[nextSpecialVfxIndex]
	nextSpecialVfxIndex = (nextSpecialVfxIndex % #specialVfxPool) + 1
	slot.Generation += 1
	local gen = slot.Generation

	local delta = endPos - startPos
	local dist = math.max(0.5, delta.Magnitude)
	local mid = (startPos + endPos) * 0.5
	local beamCf = CFrame.lookAt(mid, endPos)

	if kind == "PositionSwap" then
		-- Twin glowing teleport columns + expanding gold rings + violet warp arc
		slot.BeamPart.Color = SWAP_FLASH_COLOR
		slot.BeamPart.Size = Vector3.new(0.8, 0.8, dist)
		slot.BeamPart.Transparency = 0.22
		slot.BeamPart.CFrame = beamCf

		slot.StartColumn.Color = SWAP_FLASH_COLOR
		slot.StartColumn.Size = Vector3.new(18, 4.2, 4.2)
		slot.StartColumn.Transparency = 0.12
		slot.StartColumn.CFrame = CFrame.new(startPos + Vector3.new(0, 6, 0))
			* CFrame.Angles(0, 0, math.rad(90))

		slot.EndColumn.Color = SWAP_FLASH_COLOR
		slot.EndColumn.Size = Vector3.new(18, 4.2, 4.2)
		slot.EndColumn.Transparency = 0.12
		slot.EndColumn.CFrame = CFrame.new(endPos + Vector3.new(0, 6, 0))
			* CFrame.Angles(0, 0, math.rad(90))

		slot.StartRing.Color = SWAP_RING_COLOR
		slot.StartRing.Size = Vector3.new(0.3, 2.2, 2.2)
		slot.StartRing.Transparency = 0.08
		slot.StartRing.CFrame = CFrame.new(startPos) * CFrame.Angles(0, 0, math.rad(90))

		slot.EndRing.Color = SWAP_RING_COLOR
		slot.EndRing.Size = Vector3.new(0.3, 2.2, 2.2)
		slot.EndRing.Transparency = 0.08
		slot.EndRing.CFrame = CFrame.new(endPos) * CFrame.Angles(0, 0, math.rad(90))

		local fadeInfo = TweenInfo.new(0.52, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(slot.BeamPart, fadeInfo, {
			Transparency = 1,
			Size = Vector3.new(0.1, 0.1, dist),
		}):Play()
		TweenService:Create(slot.StartColumn, fadeInfo, {
			Transparency = 1,
			Size = Vector3.new(22, 0.5, 0.5),
		}):Play()
		TweenService:Create(slot.EndColumn, fadeInfo, {
			Transparency = 1,
			Size = Vector3.new(22, 0.5, 0.5),
		}):Play()
		TweenService:Create(slot.StartRing, fadeInfo, {
			Transparency = 1,
			Size = Vector3.new(0.15, 11, 11),
		}):Play()
		TweenService:Create(slot.EndRing, fadeInfo, {
			Transparency = 1,
			Size = Vector3.new(0.15, 11, 11),
		}):Play()

		task.delay(0.56, function()
			if slot.Generation == gen then
				slot.BeamPart.CFrame = HIDDEN_CFRAME
				slot.StartColumn.CFrame = HIDDEN_CFRAME
				slot.EndColumn.CFrame = HIDDEN_CFRAME
				slot.StartRing.CFrame = HIDDEN_CFRAME
				slot.EndRing.CFrame = HIDDEN_CFRAME
			end
		end)
	else
		-- GrappleHook: bright neon energy tether rope + anchor impact ring at target
		slot.BeamPart.Color = GRAPPLE_ROPE_COLOR
		slot.BeamPart.Size = Vector3.new(0.55, 0.55, dist)
		slot.BeamPart.Transparency = 0.05
		slot.BeamPart.CFrame = beamCf

		slot.EndRing.Color = GRAPPLE_ROPE_COLOR
		slot.EndRing.Size = Vector3.new(0.25, 1.8, 1.8)
		slot.EndRing.Transparency = 0.1
		slot.EndRing.CFrame = CFrame.new(endPos) * CFrame.Angles(0, 0, math.rad(90))

		local fadeInfo = TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(slot.BeamPart, fadeInfo, {
			Transparency = 1,
			Size = Vector3.new(0.12, 0.12, dist),
		}):Play()
		TweenService:Create(slot.EndRing, fadeInfo, {
			Transparency = 1,
			Size = Vector3.new(0.12, 8.5, 8.5),
		}):Play()

		task.delay(0.46, function()
			if slot.Generation == gen then
				slot.BeamPart.CFrame = HIDDEN_CFRAME
				slot.EndRing.CFrame = HIDDEN_CFRAME
			end
		end)
	end
end

local function onSpecialGadgetVfx(raw: unknown)
	if typeof(raw) ~= "table" then
		return
	end
	local data = raw :: { [string]: unknown }
	local kind = data.Kind
	local startPos = data.StartPos
	local endPos = data.EndPos
	if typeof(kind) ~= "string" or typeof(startPos) ~= "Vector3" or typeof(endPos) ~= "Vector3" then
		return
	end
	playSpecialGadgetVfx(kind, startPos, endPos)
end

local function onRenderStepped(dt: number)
	local state = bossState
	if not state or not state.Active then
		return
	end

	local root = getCharacterRoot()
	if not root then
		return
	end

	local now = os.clock()

	handleSeamlessTrackLoop(root, now)

	local bobY = math.sin(now * 2.8) * 1.4
	local swayX = math.sin(now * 1.4) * 3.8
	local forwardAnchor = Vector3.new(
		trackCenterX,
		trackFloorY + BOSS_HOVER_HEIGHT + bobY,
		root.Position.Z
	) + trackForward * BOSS_LEAD_DISTANCE + trackRight * swayX
	local bossCFrame = CFrame.lookAt(
		forwardAnchor,
		Vector3.new(root.Position.X, forwardAnchor.Y - 2, root.Position.Z)
	)
	updateBossPose(bossCFrame, now)

	if now >= nextAttackAt then
		local bossId = activeBossId or "World1Dragon"
		local handler = selectAttackHandler(bossId)
		local cooldown = handler({
			BossId = bossId,
			Phase = state.Phase,
			Rng = bossRng,
			TrackForward = trackForward,
			TrackRight = trackRight,
			TrackCenterX = trackCenterX,
			TrackFloorY = trackFloorY,
			TrackWidth = trackWidth,
			PlayerRoot = root,
			BossCorePosition = forwardAnchor,
			SpawnFireball = spawnFireball,
			StartHorizontalLaser = startHorizontalLaser,
			SpawnVerticalBeam = spawnVerticalBeam,
		})
		nextAttackAt = now + math.max(0.55, cooldown)
	end

	updateProjectilesAndLaser(root, dt, now)
end

local function stopBossLoop()
	if stepConnection then
		stepConnection:Disconnect()
		stepConnection = nil
	end
end

local function startBossLoop()
	if stepConnection then
		return
	end
	stepConnection = RunService.RenderStepped:Connect(onRenderStepped)
end

local function parseBossState(raw: unknown): Types.BossStatePayload?
	if typeof(raw) ~= "table" then
		return nil
	end

	local data = raw :: { [string]: unknown }
	if typeof(data.Active) ~= "boolean" then
		return nil
	end

	return {
		Active = data.Active,
		BossId = if typeof(data.BossId) == "string" then data.BossId else nil,
		Hp = if isFiniteNumber(data.Hp) then data.Hp :: number else 0,
		MaxHp = if isFiniteNumber(data.MaxHp) then data.MaxHp :: number else 0,
		Phase = if isFiniteNumber(data.Phase) then data.Phase :: number else 1,
		Seed = if isFiniteNumber(data.Seed) then data.Seed :: number else 1,
		PlayerHearts = if isFiniteNumber(data.PlayerHearts)
			then data.PlayerHearts :: number
			else Config.DefaultBossHearts,
		Wave = if isFiniteNumber(data.Wave) then data.Wave :: number else nil,
		LootMultiplier = if isFiniteNumber(data.LootMultiplier)
			then data.LootMultiplier :: number
			else nil,
	}
end

local function onBossStateSync(raw: unknown)
	local payload = parseBossState(raw)
	if not payload then
		return
	end

	local wasActive = bossState ~= nil and bossState.Active
	local prevBossId = activeBossId
	bossState = payload

	if not payload.Active then
		activeBossId = nil
		lastBossHp = -1
		stopBossLoop()
		hideBossVisuals()
		if bossHudView then
			bossHudView:SetVisible(false)
		end
		return
	end

	local bossId = payload.BossId or "World1Dragon"
	local bossDef = BossesData.GetById(bossId)
	local displayName = if bossDef then bossDef.DisplayName else bossId

	ensureLocalBossAssets(bossId)

	if not wasActive or prevBossId ~= bossId then
		activeBossId = bossId
		bossRng = Random.new(math.max(1, math.floor(payload.Seed)))
		lastBossHp = payload.Hp
		lastPlayerHitSentAt = 0
		lastLoopAt = 0
		clearProjectiles()

		local gameState = StateController.GetGameState()
		local worldId = if bossDef then bossDef.WorldId else gameState.WorldId
		local isRush = gameState.State == "BossRush" or payload.Wave ~= nil
		resolveTrackAnchors(worldId, isRush)

		nextAttackAt = os.clock() + 1.25
		startBossLoop()
	elseif lastBossHp >= 0 and payload.Hp < lastBossHp then
		hitFlashUntil = os.clock() + 0.09
		lastBossHp = payload.Hp
	end

	if bossHudView then
		bossHudView:Update(payload, displayName)
	end
end

local BossClientController = {
	Order = 55,
}

function BossClientController.IsBossActive(): boolean
	return bossState ~= nil and bossState.Active
end

function BossClientController.GetBossModel(): Model?
	return bossModel
end

function BossClientController.GetBossCorePart(): BasePart?
	if bossState and bossState.Active and bossCorePart and bossCorePart.Parent ~= nil then
		return bossCorePart
	end
	return nil
end

function BossClientController.GetHudView(): BossHudView.BossHudViewInstance?
	return bossHudView
end

function BossClientController.RegisterBossAttackHandler(
	bossId: string,
	handler: BossAttackPatternHandler
)
	customAttackHandlers[bossId] = handler
end

function BossClientController.Init()
	local screenGui = HudController.GetScreenGui()
	local parent: Instance = if screenGui
		then (screenGui:FindFirstChild("HudRoot") or screenGui)
		else localPlayer:WaitForChild("PlayerGui")
	bossHudView = BossHudView.new(parent)
end

function BossClientController.Start()
	requestBossHitRemote = Registry.WaitForEvent(Registry.RemoteNames.RequestBossHitPlayer, 10)
	if not requestBossHitRemote then
		warn("[BossClientController] Timed out waiting for RequestBossHitPlayer remote")
	end

	local syncRemote = Registry.WaitForEvent(Registry.RemoteNames.BossStateSync, 10)
	if syncRemote then
		table.insert(connections, syncRemote.OnClientEvent:Connect(onBossStateSync))
	else
		warn("[BossClientController] Timed out waiting for BossStateSync remote")
	end

	task.spawn(function()
		local specialVfxRemote = Registry.WaitForEvent("SpecialGadgetVfx", 10)
		if specialVfxRemote then
			table.insert(connections, specialVfxRemote.OnClientEvent:Connect(onSpecialGadgetVfx))
		end
	end)

	WeaponAndAimController.RegisterBossTargetProvider(BossClientController.GetBossCorePart)

	table.insert(
		connections,
		workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			if bossState and bossState.Active then
				ensureLocalBossAssets(activeBossId or "World1Dragon")
			end
			if specialVfxFolder then
				ensureSpecialGadgetVfxPool()
			end
		end)
	)
end

function BossClientController.Cleanup()
	stopBossLoop()
	WeaponAndAimController.RegisterBossTargetProvider(nil)

	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)

	if bossHudView then
		bossHudView:Destroy()
		bossHudView = nil
	end

	if localBossFolder then
		localBossFolder:Destroy()
		localBossFolder = nil
	end
	if specialVfxFolder then
		specialVfxFolder:Destroy()
		specialVfxFolder = nil
	end
	bossModel = nil
	bossCorePart = nil
	bossLeftWing = nil
	bossRightWing = nil
	bossJawPart = nil
	builtBossVisualId = nil
	table.clear(bossFlashParts)
	table.clear(fireballPool)
	table.clear(verticalBeamPool)
	table.clear(specialVfxPool)
end

return table.freeze(BossClientController)
