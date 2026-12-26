--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local WorldsData = require(DataFolder:WaitForChild("Worlds") :: ModuleScript)

local FlowMomentumService =
	require(script.Parent:WaitForChild("FlowMomentumService") :: ModuleScript)
local PlayerStateManager = require(script.Parent:WaitForChild("PlayerStateManager") :: ModuleScript)

type ObstacleKind = "Slider" | "Spinner" | "PopBarrier" | "PulseGate"

type WorldDifficultyConfig = {
	Count: number,
	SpeedMultiplier: number,
	KnockbackPower: number,
	ColorA: Color3,
	ColorB: Color3,
	Material: Enum.Material,
}

type MovingPartSpec = {
	Part: BasePart,
	LocalCF: CFrame,
	SpinsLocalZ: boolean?,
}

type DynamicObstacle = {
	WorldId: string,
	Kind: ObstacleKind,
	Model: Model,
	Part: Part,
	MovingParts: { MovingPartSpec },
	OriginCFrame: CFrame,
	SlideAxis: Vector3,
	Amplitude: number,
	Speed: number,
	SpinRate: number,
	Phase: number,
	KnockbackPower: number,
	TouchConn: RBXScriptConnection,
}

local OBSTACLE_FOLDER_NAME = "DynamicObstacles"
local OBSTACLE_TAG = "DynamicObstacle"
local HIT_DEBOUNCE_SECONDS = 0.55
local EXCLUDE_LANDMARK_RADIUS = 38
local RESHUFFLE_INTERVAL_SECONDS = 120

local EXCLUDED_TAGS = {
	"StageHazardFloor",
	"StageFinishPortal",
	"KillBrick",
	"BossTrigger",
	"WorldPortal",
	"SpeedPad",
	"BouncePad",
	"MovingPlatform",
	"Coin",
	"ItemBox",
	"Kapustochka",
	"PatrikNpc",
	"ParkourWallRun",
	"ParkourVault",
	"ParkourSwingBar",
	"ParkourSlideGate",
	"SonicLaunchRamp",
}

local WORLD_DIFFICULTY: { [string]: WorldDifficultyConfig } = {
	World1 = table.freeze({
		Count = 8,
		SpeedMultiplier = 1.0,
		KnockbackPower = 118,
		ColorA = Color3.fromRGB(235, 92, 48),
		ColorB = Color3.fromRGB(255, 196, 56),
		Material = Enum.Material.SmoothPlastic,
	}),
	World2 = table.freeze({
		Count = 11,
		SpeedMultiplier = 1.35,
		KnockbackPower = 128,
		ColorA = Color3.fromRGB(255, 88, 62),
		ColorB = Color3.fromRGB(255, 168, 42),
		Material = Enum.Material.Metal,
	}),
	World3 = table.freeze({
		Count = 14,
		SpeedMultiplier = 1.65,
		KnockbackPower = 138,
		ColorA = Color3.fromRGB(110, 255, 72),
		ColorB = Color3.fromRGB(255, 62, 118),
		Material = Enum.Material.Neon,
	}),
	World4 = table.freeze({
		Count = 17,
		SpeedMultiplier = 2.0,
		KnockbackPower = 148,
		ColorA = Color3.fromRGB(245, 65, 255),
		ColorB = Color3.fromRGB(56, 235, 255),
		Material = Enum.Material.Neon,
	}),
}

local KINDS: { ObstacleKind } = { "Slider", "Spinner", "PopBarrier", "PulseGate" }

local rng = Random.new()
local simClock = 0
local obstacleCounter = 0
local shuttingDown = false

local obstacles: { DynamicObstacle } = {}
local lastHitAt: { [Player]: number } = {}
local bulkParts: { BasePart } = {}
local bulkCFrames: { CFrame } = {}
local globalConnections: { RBXScriptConnection } = {}
local reshuffleThread: thread? = nil

local disruptionRemote: RemoteEvent? = nil

local function getOrCreateFolder(): Folder
	local existing = Workspace:FindFirstChild(OBSTACLE_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = OBSTACLE_FOLDER_NAME
	folder.Parent = Workspace
	return folder
end

local function isExcludedPart(part: BasePart): boolean
	for _, tagName in EXCLUDED_TAGS do
		if CollectionService:HasTag(part, tagName) then
			return true
		end
	end
	return false
end

local function findLandmarks(worldInst: Instance): { Vector3 }
	local out: { Vector3 } = {}
	for _, desc in worldInst:GetDescendants() do
		if desc:IsA("BasePart") then
			if
				desc.Name == "Spawn"
				or desc.Name == "SpawnLocation"
				or CollectionService:HasTag(desc, "StageFinishPortal")
				or CollectionService:HasTag(desc, "BossTrigger")
			then
				table.insert(out, desc.Position)
			end
		end
	end
	return out
end

local function isNearLandmark(pos: Vector3, landmarks: { Vector3 }): boolean
	local r2 = EXCLUDE_LANDMARK_RADIUS * EXCLUDE_LANDMARK_RADIUS
	for _, lm in landmarks do
		local dx = pos.X - lm.X
		local dz = pos.Z - lm.Z
		if (dx * dx + dz * dz) < r2 then
			return true
		end
	end
	return false
end

local function collectDeckParts(worldId: string): { BasePart }
	local worldsFolder = Workspace:FindFirstChild("Worlds")
	if not worldsFolder then
		return {}
	end
	local worldInst = worldsFolder:FindFirstChild(worldId)
	if not worldInst then
		return {}
	end

	local searchRoot: Instance = worldInst:FindFirstChild("Course") or worldInst
	local landmarks = findLandmarks(worldInst)
	local decks: { BasePart } = {}

	for _, desc in searchRoot:GetDescendants() do
		if
			desc:IsA("Part")
			and desc.Shape == Enum.PartType.Block
			and desc.Anchored
			and desc.CanCollide
			and desc.Transparency < 0.5
			and desc.Size.X >= 14
			and desc.Size.Z >= 14
			and desc.Size.Y <= 6
			and not isExcludedPart(desc)
		then
			if desc.CFrame.UpVector.Y > 0.95 and not isNearLandmark(desc.Position, landmarks) then
				table.insert(decks, desc)
			end
		end
	end

	return decks
end

local function getPlayerFromHit(hit: BasePart): Player?
	local model = hit.Parent
	if not model or not model:IsA("Model") then
		return nil
	end
	return Players:GetPlayerFromCharacter(model)
end

local function getCharacterRoot(player: Player): BasePart?
	local char = player.Character
	if not char then
		return nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function onObstacleHit(obstacle: DynamicObstacle, hit: BasePart)
	local player = getPlayerFromHit(hit)
	if not player then
		return
	end
	if PlayerStateManager.GetState(player) ~= "Parkour" then
		return
	end

	local now = os.clock()
	if (now - (lastHitAt[player] or 0)) < HIT_DEBOUNCE_SECONDS then
		return
	end
	lastHitAt[player] = now

	local root = getCharacterRoot(player)
	if not root then
		return
	end

	-- Reset Flow momentum & ricochet player violently sideways off the course!
	FlowMomentumService.ResetMomentum(player)

	local delta = root.Position - obstacle.OriginCFrame.Position
	local trackRight = obstacle.OriginCFrame.RightVector
	local sideDot = delta:Dot(trackRight)
	local sideSign = if math.abs(sideDot) > 0.35
		then (if sideDot >= 0 then 1 else -1)
		else (if rng:NextNumber() < 0.5 then -1 else 1)

	local pushDir = (trackRight * (sideSign * 0.92) - obstacle.OriginCFrame.LookVector * 0.38)
	local flat = Vector3.new(pushDir.X, 0, pushDir.Z)
	if flat.Magnitude < 0.1 then
		flat = Vector3.new(sideSign, 0, -0.35).Unit
	else
		flat = flat.Unit
	end

	local impulse = flat * obstacle.KnockbackPower + Vector3.new(0, 48, 0)
	root.AssemblyLinearVelocity = impulse

	if disruptionRemote and player.Parent == Players then
		local payload: Types.DisruptionPayload = {
			Kind = "Knockback",
			Impulse = impulse,
			Duration = 0.85,
		}
		disruptionRemote:FireClient(player, payload)
	end
end

local function updateCountAttribute()
	Workspace:SetAttribute("DynamicObstacleCount", #obstacles)
end

local function clearWorldObstacles(worldId: string)
	for i = #obstacles, 1, -1 do
		local obs = obstacles[i]
		if obs.WorldId == worldId then
			obs.TouchConn:Disconnect()
			if obs.Model.Parent then
				obs.Model:Destroy()
			end
			table.remove(obstacles, i)
		end
	end
	updateCountAttribute()
end

local function makeVisualPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	if material == Enum.Material.Neon then
		p.CastShadow = false
	end
	p.Parent = parent
	return p
end

local function makeVisualWedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material
	w.Anchored = true
	w.CanCollide = false
	w.CanQuery = false
	w.CanTouch = false
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Parent = parent
	return w
end

local function buildSawbladeVisuals(
	model: Model,
	originCF: CFrame,
	deckBasePos: Vector3,
	deckRight: Vector3,
	deckUp: Vector3,
	amplitude: number,
	accentColor: Color3
): { MovingPartSpec }
	local moving: { MovingPartSpec } = {}
	local railCF = CFrame.fromMatrix(deckBasePos + Vector3.new(0, 0.22, 0), deckRight, deckUp)
	local railLen = amplitude * 2 + 5.5
	local steelDark = Color3.fromRGB(48, 54, 64)
	local steelBright = Color3.fromRGB(186, 196, 210)

	-- Static floor track rail & bolted end-stops anchored to the deck
	makeVisualPart(
		model,
		"SawTrackRail",
		Vector3.new(railLen, 0.44, 1.8),
		railCF,
		steelDark,
		Enum.Material.DiamondPlate
	)
	makeVisualPart(
		model,
		"SawTrackSlot",
		Vector3.new(railLen - 1.2, 0.48, 0.45),
		railCF,
		Color3.fromRGB(18, 20, 26),
		Enum.Material.Metal
	)
	for _, side in { -1, 1 } do
		makeVisualPart(
			model,
			"SawTrackBumper",
			Vector3.new(1.2, 1.35, 2.2),
			railCF * CFrame.new(side * (railLen * 0.5), 0.55, 0),
			steelDark,
			Enum.Material.Metal
		)
		makeVisualPart(
			model,
			"SawTrackLamp",
			Vector3.new(0.6, 0.45, 1.4),
			railCF * CFrame.new(side * (railLen * 0.5), 1.35, 0),
			accentColor,
			Enum.Material.Neon
		)
	end

	-- Spinning circular sawblade disc + 8 sharp radial saw teeth + glowing center hub
	local discLocal = CFrame.Angles(0, math.rad(90), 0)
	local disc = makeVisualPart(
		model,
		"SawBladeDisc",
		Vector3.new(0.45, 7.6, 7.6),
		originCF * discLocal,
		steelBright,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	table.insert(moving, { Part = disc, LocalCF = discLocal, SpinsLocalZ = true })

	local hub = makeVisualPart(
		model,
		"SawBladeHub",
		Vector3.new(0.88, 2.4, 2.4),
		originCF * discLocal,
		steelDark,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	table.insert(moving, { Part = hub, LocalCF = discLocal, SpinsLocalZ = true })

	local coreRing = makeVisualPart(
		model,
		"SawBladeCoreGlow",
		Vector3.new(0.98, 1.25, 1.25),
		originCF * discLocal,
		accentColor,
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	table.insert(moving, { Part = coreRing, LocalCF = discLocal, SpinsLocalZ = true })

	-- Grinding hot orange-gold rail sparks spraying out where the circular saw slices the steel rail!
	local sparkAnchorLocal = CFrame.new(0, -3.2, 0)
	local sparkAnchor = makeVisualPart(
		model,
		"SawSparkOrigin",
		Vector3.new(0.4, 0.4, 0.4),
		originCF * sparkAnchorLocal,
		accentColor,
		Enum.Material.SmoothPlastic,
		nil,
		1
	)
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "SawRailSparks"
	sparks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 245, 185)),
		ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 162, 38)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 68, 22)),
	})
	sparks.LightEmission = 1
	sparks.Rate = 22
	sparks.Speed = NumberRange.new(8, 18)
	sparks.Lifetime = NumberRange.new(0.22, 0.45)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.SpreadAngle = Vector2.new(65, 65)
	sparks.Acceleration = Vector3.new(0, -32, 0)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.32),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	sparks.Parent = sparkAnchor
	table.insert(moving, { Part = sparkAnchor, LocalCF = sparkAnchorLocal })

	local toothCount = 8
	for tIdx = 0, toothCount - 1 do
		local ang = (tIdx / toothCount) * math.pi * 2
		local toothLocal = CFrame.Angles(0, 0, ang)
			* CFrame.new(0.35, 4.15, 0)
			* CFrame.Angles(0, math.rad(90), 0)
		local tooth = makeVisualWedge(
			model,
			"SawTooth_" .. tostring(tIdx + 1),
			Vector3.new(0.38, 1.45, 1.35),
			originCF * toothLocal,
			if (tIdx % 2) == 0 then accentColor else steelBright,
			if (tIdx % 2) == 0 then Enum.Material.Neon else Enum.Material.Metal
		)
		table.insert(moving, { Part = tooth, LocalCF = toothLocal, SpinsLocalZ = true })
	end

	return moving
end

local function buildRotorBladeVisuals(
	model: Model,
	originCF: CFrame,
	deckBasePos: Vector3,
	deckRight: Vector3,
	deckUp: Vector3,
	beamLen: number,
	accentColor: Color3
): { MovingPartSpec }
	local moving: { MovingPartSpec } = {}
	local baseCF = CFrame.fromMatrix(deckBasePos, deckRight, deckUp)
	local steelDark = Color3.fromRGB(46, 52, 62)
	local steelBlade = Color3.fromRGB(168, 178, 194)

	-- Static bolted turret pedestal anchored cleanly to the deck
	makeVisualPart(
		model,
		"RotorBasePlate",
		Vector3.new(0.85, 5.2, 5.2),
		baseCF * CFrame.new(0, 0.42, 0) * CFrame.Angles(0, 0, math.rad(90)),
		steelDark,
		Enum.Material.DiamondPlate,
		Enum.PartType.Cylinder
	)
	makeVisualPart(
		model,
		"RotorShaft",
		Vector3.new(4.2, 2.2, 2.2),
		baseCF * CFrame.new(0, 2.1, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(64, 70, 82),
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	makeVisualPart(
		model,
		"RotorBeaconCap",
		Vector3.new(1.5, 1.5, 1.5),
		baseCF * CFrame.new(0, 4.4, 0),
		accentColor,
		Enum.Material.Neon,
		Enum.PartType.Ball
	)

	-- Rotating twin-scythe metallic razor blades (100% aligned with hitbox & fair jump timing)
	local armLen = beamLen * 0.5
	local hubLocal = CFrame.Angles(0, 0, math.rad(90))
	local hub = makeVisualPart(
		model,
		"RotorHubCollar",
		Vector3.new(1.5, 3.2, 3.2),
		originCF * hubLocal,
		steelDark,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	table.insert(moving, { Part = hub, LocalCF = hubLocal })

	for _, side in { -1, 1 } do
		local yaw = if side > 0 then 0 else math.pi
		local bladeLocal = CFrame.Angles(0, yaw, 0) * CFrame.new(armLen * 0.5, 0, 0)
		local blade = makeVisualPart(
			model,
			"RotorBladeBody_" .. (if side > 0 then "R" else "L"),
			Vector3.new(armLen, 0.55, 1.85),
			originCF * bladeLocal,
			steelBlade,
			Enum.Material.Metal
		)
		table.insert(moving, { Part = blade, LocalCF = bladeLocal })

		local edgeLocal = CFrame.Angles(0, yaw, 0) * CFrame.new(armLen * 0.52, 0, 1.05)
		local edge = makeVisualPart(
			model,
			"RotorBladeEdge_" .. (if side > 0 then "R" else "L"),
			Vector3.new(armLen * 0.94, 0.3, 0.42),
			originCF * edgeLocal,
			accentColor,
			Enum.Material.Neon
		)
		table.insert(moving, { Part = edge, LocalCF = edgeLocal })

		local tipLocal = CFrame.Angles(0, yaw, 0)
			* CFrame.new(armLen + 0.9, 0, 0.25)
			* CFrame.Angles(0, math.rad(90), math.rad(90))
		local tip = makeVisualWedge(
			model,
			"RotorBladeTip_" .. (if side > 0 then "R" else "L"),
			Vector3.new(0.55, 2.2, 2.0),
			originCF * tipLocal,
			steelBlade,
			Enum.Material.Metal
		)
		table.insert(moving, { Part = tip, LocalCF = tipLocal })
	end

	return moving
end

local function buildSpikedCrusherVisuals(
	model: Model,
	originCF: CFrame,
	deckBasePos: Vector3,
	deckRight: Vector3,
	deckUp: Vector3,
	wallWidth: number,
	accentColor: Color3
): { MovingPartSpec }
	local moving: { MovingPartSpec } = {}
	local slotCF = CFrame.fromMatrix(deckBasePos + Vector3.new(0, 0.16, 0), deckRight, deckUp)
	local steelDark = Color3.fromRGB(50, 56, 66)

	-- Static floor trapdoor housing frame
	makeVisualPart(
		model,
		"CrusherSlotFrame",
		Vector3.new(wallWidth + 1.6, 0.34, 3.4),
		slotCF,
		steelDark,
		Enum.Material.DiamondPlate
	)

	-- Moving armored steel crusher body + warning chevron stripe + row of sharp top saw teeth
	local body = makeVisualPart(
		model,
		"CrusherPlate",
		Vector3.new(wallWidth, 4.4, 2.2),
		originCF,
		Color3.fromRGB(64, 70, 82),
		Enum.Material.DiamondPlate
	)
	table.insert(moving, { Part = body, LocalCF = CFrame.identity })

	local stripeLocal = CFrame.new(0, 1.25, 0)
	local stripe = makeVisualPart(
		model,
		"CrusherHazardStripe",
		Vector3.new(wallWidth + 0.15, 0.65, 2.38),
		originCF * stripeLocal,
		accentColor,
		Enum.Material.Neon
	)
	table.insert(moving, { Part = stripe, LocalCF = stripeLocal })

	local spikeCount = math.max(4, math.floor(wallWidth / 3.2))
	for sIdx = 1, spikeCount do
		local frac = (sIdx - 0.5) / spikeCount - 0.5
		local spikeLocal = CFrame.new(frac * (wallWidth - 1.4), 3.05, 0)
			* CFrame.Angles(0, math.rad(90), 0)
		local spike = makeVisualWedge(
			model,
			"CrusherSpike_" .. tostring(sIdx),
			Vector3.new(1.5, 1.75, 1.65),
			originCF * spikeLocal,
			Color3.fromRGB(196, 206, 220),
			Enum.Material.Metal
		)
		table.insert(moving, { Part = spike, LocalCF = spikeLocal })
	end

	return moving
end

local function buildPlasmaBladeGateVisuals(
	model: Model,
	originCF: CFrame,
	gateWidth: number,
	accentColor: Color3
): { MovingPartSpec }
	local moving: { MovingPartSpec } = {}
	local steelDark = Color3.fromRGB(42, 48, 58)

	-- Twin armored emitter pylons on ends of the sweeping energy blade
	for _, side in { -1, 1 } do
		local podLocal = CFrame.new(side * (gateWidth * 0.5), 0, 0)
		local pod = makeVisualPart(
			model,
			"PlasmaEmitterPod",
			Vector3.new(1.8, 3.0, 2.2),
			originCF * podLocal,
			steelDark,
			Enum.Material.Metal
		)
		table.insert(moving, { Part = pod, LocalCF = podLocal })
	end

	-- Dual-layer razor plasma beam (white-hot core + glowing outer blade)
	local core = makeVisualPart(
		model,
		"PlasmaBladeCore",
		Vector3.new(gateWidth - 1.2, 0.65, 0.65),
		originCF,
		Color3.fromRGB(255, 250, 238),
		Enum.Material.Neon
	)
	table.insert(moving, { Part = core, LocalCF = CFrame.identity })

	local sheath = makeVisualPart(
		model,
		"PlasmaBladeSheath",
		Vector3.new(gateWidth - 0.8, 1.75, 1.25),
		originCF,
		accentColor,
		Enum.Material.Neon,
		nil,
		0.35
	)
	table.insert(moving, { Part = sheath, LocalCF = CFrame.identity })

	return moving
end

local function isAnyPlayerInWorld(worldId: string): boolean
	for _, player in Players:GetPlayers() do
		if PlayerStateManager.GetWorldId(player) == worldId then
			return true
		end
	end
	return false
end

local function populateWorldObstacles(worldId: string)
	clearWorldObstacles(worldId)

	local cfg = WORLD_DIFFICULTY[worldId] or WORLD_DIFFICULTY.World1
	local decks = collectDeckParts(worldId)
	if #decks == 0 then
		return
	end

	local folder = getOrCreateFolder()
	local spawnedPositions: { Vector3 } = {}
	local created = 0
	local attempts = 0

	while created < cfg.Count and attempts < cfg.Count * 6 do
		attempts += 1
		local deck = decks[rng:NextInteger(1, #decks)]
		local kind = KINDS[rng:NextInteger(1, #KINDS)]

		local offsetZ = rng:NextNumber(-deck.Size.Z * 0.28, deck.Size.Z * 0.28)
		local deckTopY = deck.Size.Y * 0.5
		local baseWorldPos = deck.CFrame:PointToWorldSpace(Vector3.new(0, deckTopY, offsetZ))

		-- Keep obstacles spaced out enough to stay readable & fair at speed
		local tooClose = false
		for _, prevPos in spawnedPositions do
			if (prevPos - baseWorldPos).Magnitude < 22 then
				tooClose = true
				break
			end
		end
		if tooClose then
			continue
		end

		obstacleCounter += 1
		local useAltColor = (created % 2 == 1)
		local color = if useAltColor then cfg.ColorB else cfg.ColorA

		local obsModel = Instance.new("Model")
		obsModel.Name = string.format("%s_Obs_%s_%d", worldId, kind, obstacleCounter)
		obsModel.Parent = folder

		-- Invisible touch hitbox root (exact knockback feel without physics snag/flings)
		local part = Instance.new("Part")
		part.Name = "Hitbox"
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CastShadow = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth

		local deckWidth = math.min(deck.Size.X, 56)
		local originCF: CFrame
		local slideAxis = deck.CFrame.RightVector
		local amplitude = math.max(5, deckWidth * 0.32)
		local baseSpeed = rng:NextNumber(1.6, 2.5) * cfg.SpeedMultiplier
		local spinRate = 0
		local movingParts: { MovingPartSpec }

		if kind == "Slider" then
			-- Sliding Spinning Circular Sawblade on floor track rail
			part.Size = Vector3.new(7.8, 7.6, 1.8)
			originCF = CFrame.fromMatrix(
				baseWorldPos + Vector3.new(0, 3.8, 0),
				deck.CFrame.RightVector,
				deck.CFrame.UpVector
			)
			spinRate = 7.5 * cfg.SpeedMultiplier
			movingParts = buildSawbladeVisuals(
				obsModel,
				originCF,
				baseWorldPos,
				deck.CFrame.RightVector,
				deck.CFrame.UpVector,
				amplitude,
				color
			)
		elseif kind == "Spinner" then
			-- Rotating Quad-Blade Razor Propeller on bolted steel turret
			local beamLen = math.clamp(deckWidth * 0.48, 16, 26)
			part.Size = Vector3.new(beamLen, 2.2, 2.6)
			originCF = CFrame.fromMatrix(
				baseWorldPos + Vector3.new(0, 2.4, 0),
				deck.CFrame.RightVector,
				deck.CFrame.UpVector
			)
			baseSpeed = rng:NextNumber(1.5, 2.2) * cfg.SpeedMultiplier
			movingParts = buildRotorBladeVisuals(
				obsModel,
				originCF,
				baseWorldPos,
				deck.CFrame.RightVector,
				deck.CFrame.UpVector,
				beamLen,
				color
			)
		elseif kind == "PopBarrier" then
			-- Pop-Up Spiked Crusher / Sawtooth Guillotine
			local wallWidth = math.clamp(deckWidth * 0.52, 12, 26)
			part.Size = Vector3.new(wallWidth, 6.2, 2.4)
			originCF = CFrame.fromMatrix(
				baseWorldPos + Vector3.new(0, 0.2, 0),
				deck.CFrame.RightVector,
				deck.CFrame.UpVector
			)
			slideAxis = Vector3.new(0, 1, 0)
			amplitude = 3.2
			movingParts = buildSpikedCrusherVisuals(
				obsModel,
				originCF,
				baseWorldPos,
				deck.CFrame.RightVector,
				deck.CFrame.UpVector,
				wallWidth,
				color
			)
		else
			-- Twin-Pylon Sweeping Plasma Blade Gate
			local gateWidth = math.clamp(deckWidth * 0.42, 10, 20)
			part.Size = Vector3.new(gateWidth, 2.4, 1.8)
			originCF = CFrame.fromMatrix(
				baseWorldPos + Vector3.new(0, 3.2, 0),
				deck.CFrame.RightVector,
				deck.CFrame.UpVector
			)
			amplitude = math.max(6, deckWidth * 0.28)
			baseSpeed = rng:NextNumber(2.1, 3.0) * cfg.SpeedMultiplier
			movingParts = buildPlasmaBladeGateVisuals(obsModel, originCF, gateWidth, color)
		end

		part.CFrame = originCF
		part:SetAttribute("WorldId", worldId)
		part:SetAttribute("ObstacleKind", kind)
		part.Parent = obsModel
		obsModel.PrimaryPart = part
		CollectionService:AddTag(part, OBSTACLE_TAG)

		local obs: DynamicObstacle = {
			WorldId = worldId,
			Kind = kind,
			Model = obsModel,
			Part = part,
			MovingParts = movingParts,
			OriginCFrame = originCF,
			SlideAxis = slideAxis,
			Amplitude = amplitude,
			Speed = baseSpeed,
			SpinRate = spinRate,
			Phase = rng:NextNumber(0, math.pi * 2),
			KnockbackPower = cfg.KnockbackPower,
			TouchConn = part.Touched:Connect(function(_hit: BasePart) end),
		}

		obs.TouchConn:Disconnect()
		obs.TouchConn = part.Touched:Connect(function(hit: BasePart)
			onObstacleHit(obs, hit)
		end)

		table.insert(obstacles, obs)
		table.insert(spawnedPositions, baseWorldPos)
		created += 1
	end

	updateCountAttribute()
end

local function stepObstacles(dt: number)
	local count = #obstacles
	if count == 0 or dt <= 0 then
		return
	end

	simClock += dt
	table.clear(bulkParts)
	table.clear(bulkCFrames)

	local writeIdx = 0
	for i = 1, count do
		local obs = obstacles[i]
		if obs.Part.Parent then
			local targetCF: CFrame
			if obs.Kind == "Spinner" then
				targetCF = obs.OriginCFrame * CFrame.Angles(0, simClock * obs.Speed + obs.Phase, 0)
			else
				local wave = math.sin(simClock * obs.Speed + obs.Phase)
				targetCF = obs.OriginCFrame + obs.SlideAxis * (wave * obs.Amplitude)
			end
			writeIdx += 1
			bulkParts[writeIdx] = obs.Part
			bulkCFrames[writeIdx] = targetCF

			local spinCF = if obs.SpinRate > 0
				then targetCF * CFrame.Angles(0, 0, simClock * obs.SpinRate + obs.Phase)
				else targetCF

			for _, mp in obs.MovingParts do
				if mp.Part.Parent then
					writeIdx += 1
					bulkParts[writeIdx] = mp.Part
					bulkCFrames[writeIdx] = (if mp.SpinsLocalZ then spinCF else targetCF)
						* mp.LocalCF
				end
			end
		end
	end

	if writeIdx > 0 then
		Workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local RandomObstacleService = {
	Order = 41,
}

function RandomObstacleService.GetObstacleCount(): number
	return #obstacles
end

function RandomObstacleService.ReshuffleWorld(worldId: string)
	if WorldsData.GetById(worldId) then
		populateWorldObstacles(worldId)
	end
end

function RandomObstacleService.Init()
	disruptionRemote = Registry.GetOrCreateEvent(Registry.RemoteNames.ApplyDisruption)
end

function RandomObstacleService.Start()
	table.insert(globalConnections, RunService.Heartbeat:Connect(stepObstacles))

	if reshuffleThread then
		return
	end

	reshuffleThread = task.spawn(function()
		-- Wait briefly so SpeedRunMapBuilder finishes constructing all worlds
		task.wait(1.4)
		if shuttingDown then
			return
		end

		for _, worldDef in WorldsData.List do
			populateWorldObstacles(worldDef.Id)
		end

		while not shuttingDown do
			task.wait(RESHUFFLE_INTERVAL_SECONDS)
			if shuttingDown then
				break
			end
			for _, worldDef in WorldsData.List do
				if not isAnyPlayerInWorld(worldDef.Id) then
					populateWorldObstacles(worldDef.Id)
				end
			end
		end
	end)
end

function RandomObstacleService.OnPlayerAdded(_player: Player) end

function RandomObstacleService.OnPlayerRemoving(player: Player)
	lastHitAt[player] = nil
end

function RandomObstacleService.OnShutdown()
	shuttingDown = true
	if reshuffleThread then
		task.cancel(reshuffleThread)
		reshuffleThread = nil
	end
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)

	for i = #obstacles, 1, -1 do
		local obs = obstacles[i]
		obs.TouchConn:Disconnect()
		if obs.Model.Parent then
			obs.Model:Destroy()
		end
	end
	table.clear(obstacles)
	updateCountAttribute()
end

return table.freeze(RandomObstacleService)
