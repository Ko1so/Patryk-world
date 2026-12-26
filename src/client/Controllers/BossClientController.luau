--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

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
	SpawnFireball: (position: Vector3, velocity: Vector3, radius: number, lifetime: number) -> (),
	StartHorizontalLaser: (
		telegraphDuration: number,
		activeDuration: number,
		sweepSpeed: number,
		heightOffset: number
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

local FIREBALL_POOL_SIZE = 18
local HIDDEN_CFRAME = CFrame.new(0, -10000, 0)
local BOSS_LEAD_DISTANCE = 36
local BOSS_HOVER_HEIGHT = 9.5
local DEFAULT_TRACK_WIDTH = 28
local LOOP_DEBOUNCE_SECONDS = 0.6

local localPlayer = Players.LocalPlayer

local bossState: Types.BossStatePayload? = nil
local bossRng: Random = Random.new(1)
local activeBossId: string? = nil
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
		-- Loop anchor parts are centered at floorY + size.Y/2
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
		Material = Enum.Material.SmoothPlastic,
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

local function ensureLocalBossAssets()
	local parent: Instance = workspace.CurrentCamera or workspace
	if localBossFolder and localBossFolder.Parent == parent then
		return
	end

	if localBossFolder then
		localBossFolder:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "ClientLocalBossArena"
	folder.Parent = parent
	localBossFolder = folder

	bossModel = buildProceduralDragonBoss(folder)

	-- Pre-allocate Fireball Pool (zero hot-path Instance.new/Destroy)
	table.clear(fireballPool)
	for index = 1, FIREBALL_POOL_SIZE do
		local fb = createBossPart({
			Name = "BossFireball_" .. tostring(index),
			Size = Vector3.new(3.4, 3.4, 3.4),
			Color = Color3.fromRGB(255, 118, 28),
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
		}
	end

	-- Pre-allocate Horizontal Laser Telegraph + Active Beam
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

	-- Animated flapping wings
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

	-- Hit flash tint + jaw charge glow telegraph right before attacks
	local flashing = now < hitFlashUntil
	for _, entry in bossFlashParts do
		entry.Part.Color = if flashing then Color3.fromRGB(255, 255, 255) else entry.BaseColor
	end
	if bossJawPart then
		local charging = activeLaser.Active or (nextAttackAt > 0 and now >= nextAttackAt - 0.38)
		bossJawPart.Color = if charging
			then Color3.fromRGB(255, 245, 110)
			else Color3.fromRGB(255, 110, 32)
	end
end

local function spawnFireball(position: Vector3, velocity: Vector3, radius: number, lifetime: number)
	for _, entry in fireballPool do
		if not entry.Active then
			entry.Active = true
			entry.Position = position
			entry.Velocity = velocity
			entry.Radius = radius
			entry.ExpiresAt = os.clock() + lifetime
			entry.Part.Size = Vector3.new(radius * 2, radius * 2, radius * 2)
			entry.Part.CFrame = CFrame.new(position)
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
	-- Alternate deterministically between Fireball Rows and Telegraphed Horizontal Laser Sweep
	local roll = ctx.Rng:NextNumber()
	if roll < 0.62 then
		-- Fireball Row across the 28-stud track leaving a clear dodge gap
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
				ctx.SpawnFireball(pos, velocity, 1.75, 2.4)
			end
		end

		return if isPhase2 then 1.55 else 2.15
	else
		-- Telegraphed Horizontal Laser Sweep (jumpable low height)
		local telegraphDur = if isPhase2 then 0.90 else 1.15
		local activeDur = 0.95
		local sweepSpeed = if isPhase2 then 64 else 50
		ctx.StartHorizontalLaser(telegraphDur, activeDur, sweepSpeed, 2.1)
		return telegraphDur + activeDur + (if isPhase2 then 0.75 else 1.1)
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

	-- Crisp local hit feedback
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

	-- Shift player seamlessly preserving exact lateral position, height, facing, and velocity
	character:PivotTo(root.CFrame + offset)
	root.AssemblyLinearVelocity = savedVel
	root.AssemblyAngularVelocity = savedAngVel

	-- Shift camera by the exact same offset to eliminate visual snap
	local camera = workspace.CurrentCamera
	if camera then
		camera.CFrame = camera.CFrame + offset
	end

	-- Shift all active projectiles and laser along with the player
	for _, entry in fireballPool do
		if entry.Active then
			entry.Position += offset
			entry.Part.CFrame = CFrame.new(entry.Position)
		end
	end
	if activeLaser.Active then
		activeLaser.OriginPos += offset
	end
end

local function updateProjectilesAndLaser(root: BasePart, dt: number, now: number)
	local playerPos = root.Position

	-- Update Fireballs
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
		entry.Part.CFrame = CFrame.new(entry.Position)

		local dist = (entry.Position - playerPos).Magnitude
		if dist <= entry.Radius + 2.1 then
			entry.Active = false
			entry.Part.CFrame = HIDDEN_CFRAME
			reportPlayerHit("FireballRow", -trackForward)
		end
	end

	-- Update Horizontal Laser Telegraph / Beam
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
		-- Red pulsing telegraph warning line right ahead of the player at jumpable height
		activeLaser.Phase = "Telegraph"
		local warnPos = Vector3.new(trackCenterX, activeLaser.HeightY, playerPos.Z)
			+ activeLaser.Forward * 14
		if laserTelegraphPart then
			local pulse = 0.25 + 0.35 * math.abs(math.sin(elapsed * 18))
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
			laserBeamPart.Size = Vector3.new(activeLaser.TrackWidth, 2.0, 2.2)
			laserBeamPart.CFrame = CFrame.lookAt(beamPos, beamPos + activeLaser.Forward)
		end

		-- Hit check: jumpable! Player clears the beam if feet/root are high enough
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

	-- 1) Seamless loop check
	handleSeamlessTrackLoop(root, now)

	-- 2) Glide local boss ahead of player along the track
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

	-- 3) Deterministic attack pattern scheduling
	if now >= nextAttackAt then
		local bossId = activeBossId or "World1Dragon"
		local handler = customAttackHandlers[bossId] or runWorld1DragonAttack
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
		})
		nextAttackAt = now + math.max(0.6, cooldown)
	end

	-- 4) Advance pooled fireballs + laser & check collisions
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

	ensureLocalBossAssets()

	-- Detect brand new boss encounter or new Boss Rush wave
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

		-- Grace window before the first attack so the player sees the dragon enter cleanly
		nextAttackAt = os.clock() + 1.35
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

	-- Connect local boss core to WeaponAndAimController for Auto-Aim lock-on
	WeaponAndAimController.RegisterBossTargetProvider(BossClientController.GetBossCorePart)

	table.insert(
		connections,
		workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			if bossState and bossState.Active then
				ensureLocalBossAssets()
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
	bossModel = nil
	bossCorePart = nil
	bossLeftWing = nil
	bossRightWing = nil
	bossJawPart = nil
	table.clear(bossFlashParts)
	table.clear(fireballPool)
end

return table.freeze(BossClientController)
