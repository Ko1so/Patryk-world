--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local MovementController = require(script.Parent:WaitForChild("MovementController") :: ModuleScript)

type DebrisChunk = {
	Part: Part,
	Active: boolean,
	Pos: Vector3,
	Vel: Vector3,
	Rot: Vector3,
	AngVel: Vector3,
	BaseSize: Vector3,
	Age: number,
	MaxAge: number,
}

type AmbientPreset = {
	Color: ColorSequence,
	Rate: number,
	Speed: NumberRange,
	Lifetime: NumberRange,
	Size: NumberSequence,
	Acceleration: Vector3,
	LightEmission: number,
	Drag: number,
}

local DEBRIS_POOL_SIZE = 44
local GRAVITY = -78
local RUN_MIN_SPEED = 12
local HARD_LANDING_VEL_Y = -30
local HIGH_FLOW_SPEED = 40
local PARK_CF = CFrame.new(0, -500, 0)

local AMBIENT_PRESETS: { [string]: AmbientPreset } = {
	Lobby = {
		-- Warm glowing twilight fireflies & forest dust motes
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 224, 118)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(132, 255, 148)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 192, 92)),
		}),
		Rate = 22,
		Speed = NumberRange.new(0.8, 2.6),
		Lifetime = NumberRange.new(2.8, 5.2),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.25, 0.34),
			NumberSequenceKeypoint.new(0.75, 0.28),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Acceleration = Vector3.new(0, 0.55, 0),
		LightEmission = 1,
		Drag = 1.2,
	},
	World1 = {
		-- Sunlit floating green leaves & golden meadow pollen
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(108, 228, 92)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(255, 238, 128)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(78, 198, 72)),
		}),
		Rate = 26,
		Speed = NumberRange.new(1.5, 4.5),
		Lifetime = NumberRange.new(2.5, 4.6),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(0.4, 0.42),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Acceleration = Vector3.new(3.5, -1.8, 1.5),
		LightEmission = 0.45,
		Drag = 1.6,
	},
	World2 = {
		-- Golden sunset desert sand gusts
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 212, 132)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(228, 162, 86)),
		}),
		Rate = 30,
		Speed = NumberRange.new(4.0, 9.0),
		Lifetime = NumberRange.new(1.8, 3.2),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.5, 0.36),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Acceleration = Vector3.new(10.0, -0.6, 2.0),
		LightEmission = 0.25,
		Drag = 0.8,
	},
	World3 = {
		-- Rising neon-green acid bubbles & factory steam motes
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(108, 255, 78)),
			ColorSequenceKeypoint.new(0.6, Color3.fromRGB(185, 255, 138)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(78, 225, 68)),
		}),
		Rate = 28,
		Speed = NumberRange.new(2.0, 5.5),
		Lifetime = NumberRange.new(2.2, 4.0),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.18),
			NumberSequenceKeypoint.new(0.5, 0.46),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Acceleration = Vector3.new(0, 4.5, 0),
		LightEmission = 0.95,
		Drag = 1.0,
	},
	World4 = {
		-- Rising cyan & white cosmic phonk glitch pixels
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 240, 255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(185, 95, 255)),
		}),
		Rate = 32,
		Speed = NumberRange.new(2.5, 6.0),
		Lifetime = NumberRange.new(2.0, 3.8),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.24),
			NumberSequenceKeypoint.new(0.6, 0.34),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Acceleration = Vector3.new(0, 5.5, 0),
		LightEmission = 1,
		Drag = 0.6,
	},
}

local RARITY_CONFETTI_COLORS: { [string]: { Color3 } } = {
	Common = {
		Color3.fromRGB(145, 235, 155),
		Color3.fromRGB(255, 230, 110),
		Color3.fromRGB(220, 238, 255),
	},
	Rare = {
		Color3.fromRGB(68, 196, 255),
		Color3.fromRGB(95, 255, 198),
		Color3.fromRGB(255, 235, 115),
	},
	Epic = {
		Color3.fromRGB(205, 95, 255),
		Color3.fromRGB(255, 112, 168),
		Color3.fromRGB(255, 215, 72),
	},
	Legendary = {
		Color3.fromRGB(255, 218, 52),
		Color3.fromRGB(255, 128, 42),
		Color3.fromRGB(95, 255, 138),
		Color3.fromRGB(0, 240, 255),
	},
}

local localPlayer = Players.LocalPlayer
local rng = Random.new()

local vfxFolder: Folder? = nil
local debrisPool: { DebrisChunk } = {}
local nextDebrisIdx = 1
local bulkParts: { BasePart } = {}
local bulkCFrames: { CFrame } = {}

local ambientPart: Part? = nil
local ambientEmitter: ParticleEmitter? = nil
local currentWorldId = "Lobby"

local currentChar: Model? = nil
local currentRoot: BasePart? = nil
local currentHumanoid: Humanoid? = nil
local flowAuraEmitter: ParticleEmitter? = nil

local runChunkAccum = 0
local wasAirborne = false
local minAirVelY = 0
local lastBossPhase = 1

local connections: { RBXScriptConnection } = {}
local unsubscribeAbility: (() -> ())? = nil

local function ensureVfxFolder(): Folder
	if vfxFolder and vfxFolder.Parent then
		return vfxFolder
	end
	local folder = Instance.new("Folder")
	folder.Name = "_PatrykVfx"
	folder.Parent = Workspace.CurrentCamera or Workspace
	vfxFolder = folder
	return folder
end

local function initDebrisPool()
	if #debrisPool > 0 then
		return
	end
	local folder = ensureVfxFolder()
	for i = 1, DEBRIS_POOL_SIZE do
		local p = Instance.new("Part")
		p.Name = "DebrisChunk_" .. tostring(i)
		p.Size = Vector3.new(0.38, 0.38, 0.38)
		p.CFrame = PARK_CF
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = folder

		table.insert(debrisPool, {
			Part = p,
			Active = false,
			Pos = Vector3.new(0, -500, 0),
			Vel = Vector3.zero,
			Rot = Vector3.zero,
			AngVel = Vector3.zero,
			BaseSize = Vector3.new(0.38, 0.38, 0.38),
			Age = 0,
			MaxAge = 0.5,
		})
	end
end

local function spawnDebrisChunk(
	pos: Vector3,
	vel: Vector3,
	color: Color3,
	material: Enum.Material,
	sizeScalar: number,
	maxAge: number
)
	if #debrisPool == 0 then
		return
	end
	local slot = debrisPool[nextDebrisIdx]
	nextDebrisIdx = (nextDebrisIdx % #debrisPool) + 1

	local baseSize = Vector3.new(
		sizeScalar * rng:NextNumber(0.75, 1.35),
		sizeScalar * rng:NextNumber(0.65, 1.15),
		sizeScalar * rng:NextNumber(0.75, 1.35)
	)
	slot.Active = true
	slot.Pos = pos
	slot.Vel = vel
	slot.Rot = Vector3.new(
		rng:NextNumber(0, math.pi * 2),
		rng:NextNumber(0, math.pi * 2),
		rng:NextNumber(0, math.pi * 2)
	)
	slot.AngVel =
		Vector3.new(rng:NextNumber(-10, 10), rng:NextNumber(-10, 10), rng:NextNumber(-10, 10))
	slot.BaseSize = baseSize
	slot.Age = 0
	slot.MaxAge = maxAge

	slot.Part.Color = color
	slot.Part.Material = material
	slot.Part.Size = baseSize
	slot.Part.Transparency = 0
end

local function spawnShockwaveRing(
	worldPos: Vector3,
	color: Color3,
	startDiam: number,
	endDiam: number,
	duration: number
)
	local folder = ensureVfxFolder()
	local ring = Instance.new("Part")
	ring.Name = "VfxRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.24, startDiam, startDiam)
	ring.CFrame = CFrame.new(worldPos) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = color
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.15
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Parent = folder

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

local function sampleGroundUnder(root: BasePart): (Color3, Enum.Material, Vector3)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excludes: { Instance } = {}
	if currentChar then
		table.insert(excludes, currentChar)
	end
	if vfxFolder then
		table.insert(excludes, vfxFolder)
	end
	params.FilterDescendantsInstances = excludes

	local result = Workspace:Raycast(root.Position, Vector3.new(0, -6.0, 0), params)
	if result and result.Instance and result.Instance:IsA("BasePart") then
		local hitPart = result.Instance
		local mat = hitPart.Material
		local col = hitPart.Color

		-- Sparks on industrial metal; glowing cyan shards on dark Void slabs
		if mat == Enum.Material.Metal or mat == Enum.Material.DiamondPlate then
			return Color3.fromRGB(255, 198, 72), Enum.Material.Neon, result.Position
		end
		if currentWorldId == "World4" and col.R < 0.18 and col.G < 0.18 and col.B < 0.25 then
			return Color3.fromRGB(0, 240, 255), Enum.Material.Neon, result.Position
		end
		return col, mat, result.Position
	end

	return Color3.fromRGB(165, 175, 185),
		Enum.Material.SmoothPlastic,
		root.Position - Vector3.new(0, 3.0, 0)
end

local function applyAmbientWorld(worldId: string)
	currentWorldId = worldId
	if not ambientEmitter then
		return
	end
	local preset = AMBIENT_PRESETS[worldId] or AMBIENT_PRESETS.Lobby
	ambientEmitter.Color = preset.Color
	ambientEmitter.Rate = preset.Rate
	ambientEmitter.Speed = preset.Speed
	ambientEmitter.Lifetime = preset.Lifetime
	ambientEmitter.Size = preset.Size
	ambientEmitter.Acceleration = preset.Acceleration
	ambientEmitter.LightEmission = preset.LightEmission
	ambientEmitter.Drag = preset.Drag
end

local function initAmbientEmitter()
	if ambientPart and ambientPart.Parent then
		return
	end
	local folder = ensureVfxFolder()
	local part = Instance.new("Part")
	part.Name = "BiomeAmbientVolume"
	part.Size = Vector3.new(54, 24, 54)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = folder
	ambientPart = part

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "BiomeAmbientParticles"
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.15),
		NumberSequenceKeypoint.new(0.8, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = part
	ambientEmitter = emitter

	applyAmbientWorld(currentWorldId)
end

local function attachFlowAura(root: BasePart)
	if flowAuraEmitter and flowAuraEmitter.Parent then
		flowAuraEmitter:Destroy()
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "FlowMomentumAura"
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 240, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(125, 255, 165)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 224, 72)),
	})
	emitter.LightEmission = 0.9
	emitter.Rate = 0
	emitter.Speed = NumberRange.new(3, 8)
	emitter.Lifetime = NumberRange.new(0.22, 0.42)
	emitter.SpreadAngle = Vector2.new(35, 35)
	emitter.EmissionDirection = Enum.NormalId.Back
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.38),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = root
	flowAuraEmitter = emitter
end

local function bindCharacter(character: Model)
	currentChar = character
	wasAirborne = false
	minAirVelY = 0
	local hum = character:WaitForChild("Humanoid", 5)
	local root = character:WaitForChild("HumanoidRootPart", 5)
	if hum and hum:IsA("Humanoid") then
		currentHumanoid = hum
	end
	if root and root:IsA("BasePart") then
		currentRoot = root
		attachFlowAura(root)
	end
end

local function spawnConfettiBurst(worldPos: Vector3, palette: { Color3 }, count: number)
	for i = 1, count do
		local ang = rng:NextNumber(0, math.pi * 2)
		local speedH = rng:NextNumber(8, 22)
		local vel =
			Vector3.new(math.cos(ang) * speedH, rng:NextNumber(22, 38), math.sin(ang) * speedH)
		local col = palette[((i - 1) % #palette) + 1]
		spawnDebrisChunk(
			worldPos + Vector3.new(rng:NextNumber(-1, 1), 1.0, rng:NextNumber(-1, 1)),
			vel,
			col,
			Enum.Material.Neon,
			rng:NextNumber(0.36, 0.56),
			rng:NextNumber(0.65, 1.05)
		)
	end
end

local function onAbilityUsed(abilityKind: "DoubleJump" | "AirDash")
	local root = currentRoot
	if not root or not root.Parent then
		return
	end
	if abilityKind == "DoubleJump" then
		spawnShockwaveRing(
			root.Position - Vector3.new(0, 2.4, 0),
			Color3.fromRGB(95, 245, 255),
			2.0,
			9.5,
			0.34
		)
		for _ = 1, 6 do
			local ang = rng:NextNumber(0, math.pi * 2)
			spawnDebrisChunk(
				root.Position - Vector3.new(0, 2.2, 0),
				Vector3.new(math.cos(ang) * 11, rng:NextNumber(6, 13), math.sin(ang) * 11),
				Color3.fromRGB(120, 245, 255),
				Enum.Material.Neon,
				0.34,
				0.42
			)
		end
	else
		-- AirDash burst
		spawnShockwaveRing(root.Position, Color3.fromRGB(255, 212, 72), 2.5, 12.0, 0.3)
		local back = -root.CFrame.LookVector
		for _ = 1, 10 do
			local jitter = Vector3.new(
				rng:NextNumber(-0.4, 0.4),
				rng:NextNumber(-0.2, 0.5),
				rng:NextNumber(-0.4, 0.4)
			)
			spawnDebrisChunk(
				root.Position,
				(back + jitter).Unit * rng:NextNumber(16, 28) + Vector3.new(0, 6, 0),
				Color3.fromRGB(255, 224, 92),
				Enum.Material.Neon,
				0.36,
				0.45
			)
		end
	end
end

local function stepVfx(dt: number)
	if dt <= 0 then
		return
	end
	local clampedDt = math.min(dt, 0.05)

	-- Keep ambient volume centered smoothly near the player's camera
	local cam = Workspace.CurrentCamera
	if cam and ambientPart and ambientPart.Parent then
		ambientPart.CFrame = CFrame.new(cam.CFrame.Position + cam.CFrame.LookVector * 14)
	end

	-- Running 3D ground chunks, hard landing craters & Flow momentum aura
	local root = currentRoot
	local hum = currentHumanoid
	if root and root.Parent and hum and hum.Parent and hum.Health > 0 then
		local vel = root.AssemblyLinearVelocity
		local horizVel = Vector3.new(vel.X, 0, vel.Z)
		local horizSpeed = horizVel.Magnitude
		local grounded = hum.FloorMaterial ~= Enum.Material.Air

		if not grounded then
			wasAirborne = true
			if vel.Y < minAirVelY then
				minAirVelY = vel.Y
			end
		elseif wasAirborne then
			wasAirborne = false
			if minAirVelY <= HARD_LANDING_VEL_Y then
				local col, mat, groundPos = sampleGroundUnder(root)
				spawnShockwaveRing(groundPos + Vector3.new(0, 0.15, 0), col, 2.2, 10.5, 0.36)
				for _ = 1, 10 do
					local ang = rng:NextNumber(0, math.pi * 2)
					local spd = rng:NextNumber(9, 19)
					spawnDebrisChunk(
						groundPos + Vector3.new(0, 0.3, 0),
						Vector3.new(
							math.cos(ang) * spd,
							rng:NextNumber(12, 22),
							math.sin(ang) * spd
						),
						col,
						mat,
						rng:NextNumber(0.34, 0.55),
						rng:NextNumber(0.42, 0.65)
					)
				end
			end
			minAirVelY = 0
		end

		if grounded and horizSpeed >= RUN_MIN_SPEED then
			local parkourState = localPlayer:GetAttribute("ParkourMoveState")
			local isSliding = parkourState == "Slide"
			local interval = if isSliding
				then 0.028
				else math.clamp(0.11 - (horizSpeed - RUN_MIN_SPEED) * 0.0022, 0.032, 0.095)
			runChunkAccum += clampedDt
			if runChunkAccum >= interval then
				runChunkAccum = 0
				local col, mat, groundPos = sampleGroundUnder(root)
				local backDir = -horizVel.Unit
				local rightDir = root.CFrame.RightVector
				local chunkCount = if isSliding or horizSpeed >= 38 then 2 else 1
				for _ = 1, chunkCount do
					local sideOff = rightDir * rng:NextNumber(-1.1, 1.1)
					local launchVel = backDir * rng:NextNumber(6, 14)
						+ rightDir * rng:NextNumber(-4.5, 4.5)
						+ Vector3.new(0, rng:NextNumber(10, 19), 0)
					spawnDebrisChunk(
						groundPos + sideOff + Vector3.new(0, 0.25, 0),
						launchVel,
						if isSliding then Color3.fromRGB(0, 232, 255) else col,
						if isSliding then Enum.Material.Neon else mat,
						rng:NextNumber(0.28, 0.48),
						rng:NextNumber(0.36, 0.56)
					)
				end
			end
		elseif not grounded then
			local parkourState = localPlayer:GetAttribute("ParkourMoveState")
			if parkourState == "WallRunL" or parkourState == "WallRunR" then
				runChunkAccum += clampedDt
				if runChunkAccum >= 0.045 then
					runChunkAccum = 0
					local wallSide = if parkourState == "WallRunL" then -1 else 1
					local sparkPos = root.Position + root.CFrame.RightVector * (wallSide * 1.6)
					spawnDebrisChunk(
						sparkPos,
						-root.CFrame.LookVector * rng:NextNumber(8, 16)
							+ Vector3.new(0, rng:NextNumber(4, 11), 0),
						Color3.fromRGB(0, 236, 255),
						Enum.Material.Neon,
						0.3,
						0.36
					)
				end
			else
				runChunkAccum = 0
			end
		else
			runChunkAccum = 0
		end

		if flowAuraEmitter and flowAuraEmitter.Parent then
			local flowAttr = localPlayer:GetAttribute("FlowMomentum")
			local flowRatio = if typeof(flowAttr) == "number" then flowAttr else 0
			local highSpeed = horizSpeed >= HIGH_FLOW_SPEED or flowRatio >= 0.78
			flowAuraEmitter.Rate = if highSpeed then 26 else 0
		end
	end

	-- Step all active 3D debris chunks in one BulkMoveTo call
	table.clear(bulkParts)
	table.clear(bulkCFrames)
	local writeIdx = 0

	for _, slot in debrisPool do
		if slot.Active then
			slot.Age += clampedDt
			if slot.Age >= slot.MaxAge then
				slot.Active = false
				slot.Part.Transparency = 1
				writeIdx += 1
				bulkParts[writeIdx] = slot.Part
				bulkCFrames[writeIdx] = PARK_CF
			else
				slot.Vel += Vector3.new(0, GRAVITY * clampedDt, 0)
				slot.Pos += slot.Vel * clampedDt
				slot.Rot += slot.AngVel * clampedDt

				local t = slot.Age / slot.MaxAge
				local shrink = math.max(0.08, 1 - t * t)
				slot.Part.Size = slot.BaseSize * shrink
				if t > 0.72 then
					slot.Part.Transparency = (t - 0.72) / 0.28
				end

				writeIdx += 1
				bulkParts[writeIdx] = slot.Part
				bulkCFrames[writeIdx] = CFrame.new(slot.Pos)
					* CFrame.Angles(slot.Rot.X, slot.Rot.Y, slot.Rot.Z)
			end
		end
	end

	if writeIdx > 0 then
		Workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local ParticleVfxController = {
	Order = 68,
}

function ParticleVfxController.Init()
	initDebrisPool()
	initAmbientEmitter()

	local initialWorld = localPlayer:GetAttribute("CurrentWorldId")
	if typeof(initialWorld) == "string" and #initialWorld > 0 then
		applyAmbientWorld(initialWorld)
	end

	if localPlayer.Character then
		bindCharacter(localPlayer.Character)
	end
end

function ParticleVfxController.Start()
	table.insert(connections, localPlayer.CharacterAdded:Connect(bindCharacter))

	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("CurrentWorldId"):Connect(function()
			local w = localPlayer:GetAttribute("CurrentWorldId")
			if typeof(w) == "string" and #w > 0 then
				applyAmbientWorld(w)
			end
		end)
	)

	-- Double Jump & Air Dash burst VFX
	if typeof(MovementController.OnAbilityUsed) == "function" then
		unsubscribeAbility = MovementController.OnAbilityUsed(onAbilityUsed)
	end

	-- Disruption / Sawblade / PvP hit impact sparks
	local disruptionRemote = Registry.WaitForEvent(Registry.RemoteNames.ApplyDisruption, 10)
	if disruptionRemote then
		table.insert(
			connections,
			disruptionRemote.OnClientEvent:Connect(function(_payload: unknown)
				local root = currentRoot
				if not root or not root.Parent then
					return
				end
				spawnShockwaveRing(root.Position, Color3.fromRGB(255, 118, 48), 2.0, 11.0, 0.3)
				spawnConfettiBurst(root.Position, {
					Color3.fromRGB(255, 168, 42),
					Color3.fromRGB(255, 86, 52),
					Color3.fromRGB(255, 240, 160),
				}, 12)
			end)
		)
	end

	-- Pet Egg Hatch celebratory world confetti fountain
	local eggRemote = Registry.WaitForEvent("PetEggHatched", 10)
	if eggRemote then
		table.insert(
			connections,
			eggRemote.OnClientEvent:Connect(function(payload: unknown)
				local root = currentRoot
				if not root or not root.Parent then
					return
				end
				local rarity = "Rare"
				if typeof(payload) == "table" then
					local r = (payload :: { [string]: unknown }).Rarity
					if typeof(r) == "string" and RARITY_CONFETTI_COLORS[r] then
						rarity = r
					end
				end
				local palette = RARITY_CONFETTI_COLORS[rarity] or RARITY_CONFETTI_COLORS.Rare
				spawnShockwaveRing(root.Position, palette[1], 2.5, 15.0, 0.45)
				spawnConfettiBurst(root.Position + Vector3.new(0, 1.5, 0), palette, 22)
			end)
		)
	end

	-- Patrik Kapustochka / Quest celebration sparkles
	local memeRemote = Registry.WaitForEvent("PatrikMemeEvent", 10)
	if memeRemote then
		table.insert(
			connections,
			memeRemote.OnClientEvent:Connect(function(_payload: unknown)
				local root = currentRoot
				if not root or not root.Parent then
					return
				end
				spawnConfettiBurst(root.Position + Vector3.new(0, 1.2, 0), {
					Color3.fromRGB(95, 245, 118),
					Color3.fromRGB(255, 224, 68),
					Color3.fromRGB(165, 255, 175),
				}, 10)
			end)
		)
	end

	-- Boss phase transition shockwave burst
	local bossRemote = Registry.WaitForEvent(Registry.RemoteNames.BossStateSync, 10)
	if bossRemote then
		table.insert(
			connections,
			bossRemote.OnClientEvent:Connect(function(payload: unknown)
				if typeof(payload) ~= "table" then
					return
				end
				local phase = (payload :: { [string]: unknown }).Phase
				local active = (payload :: { [string]: unknown }).Active
				if active ~= true then
					lastBossPhase = 1
					return
				end
				if typeof(phase) == "number" and phase > lastBossPhase then
					lastBossPhase = phase
					local root = currentRoot
					if root and root.Parent then
						local ahead = root.Position
							+ root.CFrame.LookVector * 36
							+ Vector3.new(0, 6, 0)
						spawnShockwaveRing(ahead, Color3.fromRGB(255, 78, 52), 4.0, 32.0, 0.55)
						spawnConfettiBurst(ahead, {
							Color3.fromRGB(255, 92, 48),
							Color3.fromRGB(255, 212, 62),
							Color3.fromRGB(255, 62, 165),
						}, 18)
					end
				end
			end)
		)
	end

	table.insert(connections, RunService.RenderStepped:Connect(stepVfx))
end

function ParticleVfxController.OnShutdown()
	if unsubscribeAbility then
		unsubscribeAbility()
		unsubscribeAbility = nil
	end
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	if vfxFolder and vfxFolder.Parent then
		vfxFolder:Destroy()
	end
	vfxFolder = nil
	ambientPart = nil
	ambientEmitter = nil
	table.clear(debrisPool)
end

return table.freeze(ParticleVfxController)
