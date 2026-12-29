--!strict
-- Lane C (JUOKSU Client): 60 FPS physics-free chaser renderer (Order = 55)
-- Subscribes to ThreatDirectorService's 18 Hz UnreliableRemoteEvent snapshots and renders each guard as
-- a Nightmare Hare (ChaserRig + ChaserPoses): rift entrance, gallop, telegraphed strike, stun and grab.
-- Runs for every player's guards, so bystanders see the same chase. Screen effects that only concern
-- the hunted player live in ChaserScareController.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local ChaserPoses = require(script.Parent:WaitForChild("ChaserPoses") :: ModuleScript)
local ChaserRig = require(script.Parent:WaitForChild("ChaserRig") :: ModuleScript)

type AIGuardAction = PupupomppuTypes.AIGuardAction
type AIGuardSnapshot = PupupomppuTypes.AIGuardSnapshot

export type RenderedGuard = {
	Id: number,
	Rig: ChaserRig.ChaserRig,
	Pose: ChaserRig.Pose,
	Scale: number,
	TargetUserId: number,
	CurrentPos: Vector3,
	TargetPos: Vector3,
	Speed: number,
	CurrentLook: Vector3,
	TargetLook: Vector3,
	Root: CFrame,
	Action: AIGuardAction,
	ActionStartedAt: number,
	CaptureAlpha: number,
	Fade: number,
	Phase: number,
	StepSound: Sound,
	RoarSound: Sound,
	LastSeenAt: number,
}

local GUARD_TIMEOUT_SECONDS = 1.2
local INTERP_RATE = 18
local TURN_RATE = 11
-- Snapshots carry a point at character-root height; the rig's origin is on the floor
local ROOT_TO_FLOOR = Vector3.new(0, -3, 0)
local GALLOP_RATE = 11.5
local ANIMATE_DISTANCE = 420
local TAU = math.pi * 2
-- A hare between the camera and the local player turns see-through so they can still steer
local FADE_AMOUNT = 0.85
local FADE_RATE = 14
local BODY_CENTER_HEIGHT = 7
local BODY_RADIUS = 9

local STEP_SOUND = "rbxasset://sounds/impact_explosion_03.mp3"
local ROAR_SOUND = "rbxasset://sounds/impact_explosion_03.mp3"
local RIFT_RED = Color3.fromRGB(255, 38, 28)

local globalJanitor = Janitor.new()
local guardsFolder: Folder? = nil
local renderedGuards: { [number]: RenderedGuard } = {}
local initialized = false

local function ensureGuardsFolder(): Folder
	if guardsFolder and guardsFolder.Parent then
		return guardsFolder
	end
	local folder = Instance.new("Folder")
	folder.Name = "ClientAIGuards"
	folder.Parent = Workspace
	guardsFolder = folder
	globalJanitor:Add(folder)
	return folder
end

local function makeSound(parent: Instance, id: string, volume: number, range: number): Sound
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
	sound.RollOffMinDistance = 14
	sound.RollOffMaxDistance = range
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.Parent = parent
	return sound
end

local function playAt(sound: Sound, speed: number)
	if Players.LocalPlayer:GetAttribute("MusicMuted") ~= true then
		sound.PlaybackSpeed = speed
		sound.TimePosition = 0
		sound:Play()
	end
end

local function makeRiftDisc(parent: Instance, name: string, color: Color3): Part
	local disc = Instance.new("Part")
	disc.Name = name
	disc.Shape = Enum.PartType.Cylinder
	disc.Size = Vector3.new(0.2, 1, 1)
	disc.Color = color
	disc.Material = Enum.Material.Neon
	disc.Anchored = true
	disc.CanCollide = false
	disc.CanQuery = false
	disc.CanTouch = false
	disc.CastShadow = false
	disc.Parent = parent
	return disc
end

-- Black hole in the air with a burning rim; the hare climbs out of it
local function playRift(floorPos: Vector3, scale: number)
	local container = ensureGuardsFolder()
	local rim = makeRiftDisc(container, "RiftRim", RIFT_RED)
	local hole = makeRiftDisc(container, "RiftHole", Color3.new(0, 0, 0))
	local flat = CFrame.Angles(0, 0, math.pi / 2)
	rim.CFrame = CFrame.new(floorPos) * flat
	hole.CFrame = CFrame.new(floorPos + Vector3.new(0, 0.12, 0)) * flat

	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(RIFT_RED, Color3.fromRGB(255, 170, 60))
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Size = NumberSequence.new(1.1 * scale, 0)
	sparks.Lifetime = NumberRange.new(0.5, 1.1)
	sparks.Speed = NumberRange.new(18, 42)
	sparks.EmissionDirection = Enum.NormalId.Right
	sparks.SpreadAngle = Vector2.new(38, 38)
	sparks.Rate = 0
	sparks.Parent = rim
	sparks:Emit(50)

	local open = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local close = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local small = Vector3.new(0.2, 0.2, 0.2)
	TweenService:Create(rim, open, { Size = Vector3.new(0.2, 17, 17) * scale }):Play()
	TweenService:Create(hole, open, { Size = Vector3.new(0.2, 14.5, 14.5) * scale }):Play()
	task.delay(GameConfig.AIGuardEmergeSeconds, function()
		TweenService:Create(rim, close, { Size = small }):Play()
		local shut = TweenService:Create(hole, close, { Size = small })
		shut.Completed:Once(function()
			rim:Destroy()
			hole:Destroy()
		end)
		shut:Play()
	end)
end

local LEAD_BASE_SECONDS = 0.2
local LEAD_MAX_DISTANCE = 90
local LEAD_MAX_SPEED = 120
local LEAD_RUN_GAP = 14
local LEAD_STRIKE_GAP = 9
local PACK_SPREAD = 5

local function onActionStarted(guard: RenderedGuard)
	local pitch = 1 / math.max(0.5, guard.Scale)
	local action = guard.Action
	if action == "Emerge" then
		playRift(guard.TargetPos + ROOT_TO_FLOOR, guard.Scale)
		playAt(guard.RoarSound, 0.42 * pitch)
	elseif action == "Windup" then
		playAt(guard.RoarSound, 0.62 * pitch)
	elseif action == "Swing" then
		playAt(guard.StepSound, 0.9 * pitch)
	elseif action == "Grab" then
		playAt(guard.RoarSound, 0.36 * pitch)
	end
	guard.Rig.SetEffectsEnabled(action ~= "Stunned")
end

local function createGuard(snap: AIGuardSnapshot, now: number): RenderedGuard
	local scale = if typeof(snap.Scale) == "number" then math.clamp(snap.Scale, 0.3, 2) else 1
	local rig = ChaserRig.new(Workspace, ensureGuardsFolder(), scale, true)
	local look = if snap.LookDir.Magnitude > 1e-3 then snap.LookDir.Unit else Vector3.zAxis * -1
	local soundParent = rig.Model:FindFirstChildWhichIsA("BasePart") or rig.Model
	local guard: RenderedGuard = {
		Id = snap.Id,
		Rig = rig,
		Pose = ChaserRig.newPose(),
		Scale = scale,
		TargetUserId = snap.TargetUserId,
		CurrentPos = snap.Position,
		TargetPos = snap.Position,
		Speed = 0,
		CurrentLook = look,
		TargetLook = look,
		Root = CFrame.new(snap.Position),
		Action = snap.Action,
		ActionStartedAt = now,
		CaptureAlpha = 0,
		Fade = 0,
		Phase = (snap.Id * 1.37) % TAU,
		StepSound = makeSound(soundParent, STEP_SOUND, 0.35 * scale, 130),
		RoarSound = makeSound(soundParent, ROAR_SOUND, 0.9 * scale, 260),
		LastSeenAt = now,
	}
	onActionStarted(guard)
	return guard
end

local function destroyGuard(id: number)
	local guard = renderedGuards[id]
	if guard then
		guard.Rig.Destroy()
		renderedGuards[id] = nil
	end
end

local function onSnapshotsReceived(rawList: unknown)
	if typeof(rawList) ~= "table" then
		return
	end
	local list = rawList :: { AIGuardSnapshot }
	local now = os.clock()
	local seenIds: { [number]: boolean } = {}

	for _, snap in list do
		if typeof(snap) ~= "table" or typeof(snap.Id) ~= "number" then
			continue
		end
		if typeof(snap.Position) ~= "Vector3" or typeof(snap.LookDir) ~= "Vector3" then
			continue
		end

		seenIds[snap.Id] = true
		local guard = renderedGuards[snap.Id]
		if guard then
			local elapsed = now - guard.LastSeenAt
			if elapsed > 0.01 then
				local speed = (snap.Position - guard.TargetPos).Magnitude / elapsed
				guard.Speed += (math.min(speed, LEAD_MAX_SPEED) - guard.Speed) * 0.3
			end
			guard.TargetPos = snap.Position
			if snap.LookDir.Magnitude > 1e-3 then
				guard.TargetLook = snap.LookDir.Unit
			end
			guard.LastSeenAt = now
			if guard.Action ~= snap.Action then
				guard.Action = snap.Action
				guard.ActionStartedAt = now
				onActionStarted(guard)
			end
		else
			renderedGuards[snap.Id] = createGuard(snap, now)
		end
	end

	-- Remove guards no longer present in the server snapshot
	for id in renderedGuards do
		if not seenIds[id] then
			destroyGuard(id)
		end
	end
end

-- The server anchored the caught player, so every client can carry the body in the hand it draws
local function holdCapturedPlayer(guard: RenderedGuard)
	local player = Players:GetPlayerByUserId(guard.TargetUserId)
	if not player or player:GetAttribute("CapturedByGuard") ~= guard.Id then
		return
	end
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return
	end
	local hand = guard.Rig.GetHandCFrame().Position
	local face = guard.Rig.GetJoint("Head").Position
	local toFace = Vector3.new(face.X - hand.X, 0, face.Z - hand.Z)
	if toFace.Magnitude < 0.1 then
		toFace = -guard.CurrentLook
	end
	local kick = math.sin(os.clock() * 24) * 0.16
	root.CFrame = CFrame.lookAt(hand, hand + toFace) * CFrame.Angles(kick, 0, kick * 0.7)
end

local function blocksView(guard: RenderedGuard, viewPos: Vector3, playerPos: Vector3): boolean
	local toPlayer = playerPos - viewPos
	local length = toPlayer.Magnitude
	if length < 0.1 or guard.Action == "Grab" then
		return false
	end
	local direction = toPlayer / length
	local center = guard.CurrentPos
		+ ROOT_TO_FLOOR
		+ Vector3.new(0, BODY_CENTER_HEIGHT * guard.Scale, 0)
	local along = (center - viewPos):Dot(direction)
	local radius = BODY_RADIUS * guard.Scale
	if along < -radius or along > length then
		return false
	end
	return (viewPos + direction * along - center).Magnitude < radius
end

-- The server sees this player late and its snapshots arrive late, so at full speed a hare that is
-- about to strike would be drawn 20+ studs too far back. Draw our own hunters where they really are.
local function getDrawTarget(guard: RenderedGuard, playerRoot: BasePart?): Vector3
	if not playerRoot or guard.TargetUserId ~= Players.LocalPlayer.UserId then
		return guard.TargetPos
	end
	if guard.Action == "Grab" then
		return guard.CurrentPos
	end
	local toPlayer = playerRoot.Position - guard.TargetPos
	local distance = toPlayer.Magnitude
	if distance > LEAD_MAX_DISTANCE or distance < 0.1 then
		return guard.TargetPos
	end
	local isStriking = guard.Action == "Windup" or guard.Action == "Swing"
	local keepAway = if isStriking then LEAD_STRIKE_GAP else LEAD_RUN_GAP
	local lead = guard.Speed * (Players.LocalPlayer:GetNetworkPing() + LEAD_BASE_SECONDS)
	-- Fades in with distance so a hare never jumps forward when it enters the range
	lead *= math.clamp((LEAD_MAX_DISTANCE - distance) / 30, 0, 1)
	local position = guard.TargetPos
		+ toPlayer / distance * math.clamp(distance - keepAway, 0, lead)
	-- A pack closing in on the same runner spreads out instead of overlapping
	local side = guard.CurrentLook:Cross(Vector3.yAxis) * ((guard.Id % 3) - 1) * PACK_SPREAD
	return position + side * math.clamp((LEAD_MAX_DISTANCE - distance) / 30, 0, 1)
end

local function onRenderStepped(dt: number)
	local now = os.clock()
	local moveAlpha = 1 - math.exp(-INTERP_RATE * math.min(dt, 0.1))
	local turnAlpha = 1 - math.exp(-TURN_RATE * math.min(dt, 0.1))
	local camera = Workspace.CurrentCamera
	local viewPos = if camera then camera.CFrame.Position else Vector3.zero
	local fadeAlpha = 1 - math.exp(-FADE_RATE * math.min(dt, 0.1))
	local character = Players.LocalPlayer.Character
	local playerRoot = if character then character.PrimaryPart else nil

	for id, guard in renderedGuards do
		if (now - guard.LastSeenAt) > GUARD_TIMEOUT_SECONDS then
			destroyGuard(id)
			continue
		end

		guard.CurrentPos = guard.CurrentPos:Lerp(getDrawTarget(guard, playerRoot), moveAlpha)
		local blendedLook = guard.CurrentLook:Lerp(guard.TargetLook, turnAlpha)
		if blendedLook.Magnitude > 1e-3 then
			guard.CurrentLook = blendedLook.Unit
		end
		local floorPos = guard.CurrentPos + ROOT_TO_FLOOR
		guard.Root = CFrame.lookAt(floorPos, floorPos + guard.CurrentLook)

		local distance = (viewPos - guard.CurrentPos).Magnitude
		if distance > ANIMATE_DISTANCE and guard.Action ~= "Grab" then
			continue
		end

		local stateTime = now - guard.ActionStartedAt
		local lastPhase = guard.Phase
		guard.Phase += dt * GALLOP_RATE / math.sqrt(guard.Scale)
		guard.CaptureAlpha = if guard.Action == "Grab"
			then math.clamp(stateTime / GameConfig.AIGuardCaptureSeconds, 0, 1)
			else 0
		ChaserPoses.Fill(guard.Pose, guard.Action, guard.Phase, stateTime, guard.CaptureAlpha)
		-- Strikes and bites must snap; everything else flows
		local rate = if guard.Action == "Swing" or guard.CaptureAlpha > 0.68
			then 34
			elseif guard.Action == "Emerge" then 24
			else 15
		guard.Rig.Step(guard.Root, guard.Pose, rate, dt)
		local wantedFade = if playerRoot and blocksView(guard, viewPos, playerRoot.Position)
			then FADE_AMOUNT
			else 0
		guard.Fade += (wantedFade - guard.Fade) * fadeAlpha
		guard.Rig.SetFade(guard.Fade)

		-- One heavy footfall per bound, when the front claws hit the ground
		local isRunning = guard.Action ~= "Emerge"
			and guard.Action ~= "Windup"
			and guard.Action ~= "Swing"
			and guard.Action ~= "Stunned"
			and guard.Action ~= "Grab"
		if isRunning and math.floor(guard.Phase / TAU) ~= math.floor(lastPhase / TAU) then
			playAt(guard.StepSound, 1.5 / math.max(0.5, guard.Scale))
		end
		if guard.Action == "Grab" then
			holdCapturedPlayer(guard)
		end
	end
end

local AIGuardRenderer = {
	Order = 55,
}

function AIGuardRenderer.GetRenderedGuardCount(): number
	local count = 0
	for _ in renderedGuards do
		count += 1
	end
	return count
end

function AIGuardRenderer.GetGuard(id: number): RenderedGuard?
	return renderedGuards[id]
end

-- Closest guard hunting this player, with its distance in studs
function AIGuardRenderer.GetClosestHunter(userId: number, from: Vector3): (RenderedGuard?, number)
	local closest: RenderedGuard? = nil
	local closestDistance = math.huge
	for _, guard in renderedGuards do
		if guard.TargetUserId == userId then
			local distance = (guard.CurrentPos - from).Magnitude
			if distance < closestDistance then
				closest = guard
				closestDistance = distance
			end
		end
	end
	return closest, closestDistance
end

function AIGuardRenderer.Init()
	if initialized then
		return
	end
	initialized = true
end

function AIGuardRenderer.Start()
	local snapshotsRemote =
		Remotes.WaitForUnreliableEvent(Remotes.UnreliableEventNames.AIGuardSnapshots, 10)
	if snapshotsRemote then
		globalJanitor:Add(snapshotsRemote.OnClientEvent:Connect(onSnapshotsReceived))
	end
	globalJanitor:Add(RunService.RenderStepped:Connect(onRenderStepped))
end

function AIGuardRenderer.Cleanup()
	for id in renderedGuards do
		destroyGuard(id)
	end
	globalJanitor:Cleanup()
end

return table.freeze(AIGuardRenderer)
