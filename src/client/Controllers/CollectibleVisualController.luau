--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

type CachedPart = {
	Part: BasePart,
	OrigTransparency: number,
	LocalCF: CFrame,
}

type TrackedCollectible = {
	Root: Instance,
	AnchorPart: BasePart,
	OriginCF: CFrame,
	Kind: string,
	Phase: number,
	SpinSpeed: number,
	Parts: { CachedPart },
	Lights: { { Light: Light, OrigEnabled: boolean } },
	Emitters: { { Emitter: ParticleEmitter, OrigEnabled: boolean } },
	Guis: { { Gui: LayerCollector, OrigEnabled: boolean } },
	Despawned: boolean,
	Generation: number,
}

local WATCHED_TAGS = {
	Registry.CollectionTags.Coin,
	Registry.CollectionTags.ItemBox,
	"Kapustochka",
}
local ANIMATE_RADIUS_STUDS = 210
local ANIMATE_RADIUS_SQ = ANIMATE_RADIUS_STUDS * ANIMATE_RADIUS_STUDS

local trackedByInst: { [Instance]: TrackedCollectible } = {}
local trackedList: { TrackedCollectible } = {}
local bulkParts: { BasePart } = {}
local bulkCFrames: { CFrame } = {}
local connections: { RBXScriptConnection } = {}
local animClock = 0

local function resolveAnchorPart(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	if inst:IsA("Model") then
		return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart")
	end
	return nil
end

local function spawnPickupBurst(worldPos: Vector3, kind: string)
	local color = if kind == "ItemBox"
		then Color3.fromRGB(255, 168, 42)
		elseif kind == "GoldenKapustochka" then Color3.fromRGB(255, 224, 64)
		elseif kind == "Kapustochka" then Color3.fromRGB(95, 245, 118)
		else Color3.fromRGB(255, 218, 62)

	local burstAnchor = Instance.new("Part")
	burstAnchor.Name = "CollectiblePickupBurst"
	burstAnchor.Size = Vector3.new(0.4, 0.4, 0.4)
	burstAnchor.CFrame = CFrame.new(worldPos)
	burstAnchor.Transparency = 1
	burstAnchor.Anchored = true
	burstAnchor.CanCollide = false
	burstAnchor.CanQuery = false
	burstAnchor.CanTouch = false
	burstAnchor.Parent = Workspace

	-- Expanding neon shockwave ring
	local ring = Instance.new("Part")
	ring.Name = "PickupRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.22, 1.8, 1.8)
	ring.CFrame = CFrame.new(worldPos) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = color
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.1
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Parent = burstAnchor

	local ringTween = TweenService:Create(
		ring,
		TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = Vector3.new(0.1, 7.2, 7.2),
			Transparency = 1,
		}
	)
	ringTween:Play()

	-- Crisp radial sparkle burst
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color, Color3.fromRGB(255, 255, 235))
	emitter.LightEmission = 1
	emitter.Speed = NumberRange.new(10, 20)
	emitter.Lifetime = NumberRange.new(0.28, 0.48)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Rate = 0
	emitter.Parent = burstAnchor
	emitter:Emit(16)

	task.delay(0.58, function()
		if burstAnchor.Parent then
			burstAnchor:Destroy()
		end
	end)
end

local function setEntryVisible(entry: TrackedCollectible, visible: boolean)
	for _, cached in entry.Parts do
		if cached.Part.Parent then
			cached.Part.Transparency = if visible then cached.OrigTransparency else 1
		end
	end
	for _, item in entry.Lights do
		if item.Light.Parent then
			item.Light.Enabled = if visible then item.OrigEnabled else false
		end
	end
	for _, item in entry.Emitters do
		if item.Emitter.Parent then
			item.Emitter.Enabled = if visible then item.OrigEnabled else false
		end
	end
	for _, item in entry.Guis do
		if item.Gui.Parent then
			item.Gui.Enabled = if visible then item.OrigEnabled else false
		end
	end
end

local function registerCollectible(inst: Instance, defaultKind: string)
	if trackedByInst[inst] then
		return
	end
	local anchor = resolveAnchorPart(inst)
	if not anchor then
		return
	end

	local kindAttr = inst:GetAttribute("CollectibleKind")
	local kind = if typeof(kindAttr) == "string" and #kindAttr > 0 then kindAttr else defaultKind

	local originCF = anchor.CFrame
	local parts: { CachedPart } = {}
	local lights: { { Light: Light, OrigEnabled: boolean } } = {}
	local emitters: { { Emitter: ParticleEmitter, OrigEnabled: boolean } } = {}
	local guis: { { Gui: LayerCollector, OrigEnabled: boolean } } = {}

	local function cacheNode(node: Instance)
		if node:IsA("BasePart") then
			table.insert(parts, {
				Part = node,
				OrigTransparency = node.Transparency,
				LocalCF = originCF:ToObjectSpace(node.CFrame),
			})
		elseif node:IsA("Light") then
			table.insert(lights, {
				Light = node,
				OrigEnabled = node.Enabled,
			})
		elseif node:IsA("ParticleEmitter") then
			table.insert(emitters, {
				Emitter = node,
				OrigEnabled = node.Enabled,
			})
		elseif node:IsA("BillboardGui") or node:IsA("SurfaceGui") then
			table.insert(guis, {
				Gui = node,
				OrigEnabled = node.Enabled,
			})
		end
	end

	cacheNode(inst)
	for _, desc in inst:GetDescendants() do
		cacheNode(desc)
	end

	local pos = originCF.Position
	local phase = (pos.X * 0.13 + pos.Z * 0.17) % (math.pi * 2)
	local spinSpeed = if kind == "ItemBox" then 1.45 elseif kind == "Coin" then 2.4 else 1.75

	local entry: TrackedCollectible = {
		Root = inst,
		AnchorPart = anchor,
		OriginCF = originCF,
		Kind = kind,
		Phase = phase,
		SpinSpeed = spinSpeed,
		Parts = parts,
		Lights = lights,
		Emitters = emitters,
		Guis = guis,
		Despawned = false,
		Generation = 0,
	}

	trackedByInst[inst] = entry
	table.insert(trackedList, entry)
end

local function unregisterCollectible(inst: Instance)
	local entry = trackedByInst[inst]
	if not entry then
		return
	end
	trackedByInst[inst] = nil
	local idx = table.find(trackedList, entry)
	if idx then
		local last = #trackedList
		trackedList[idx] = trackedList[last]
		trackedList[last] = nil
	end
end

local function handleCollectibleCollected(payload: unknown)
	if typeof(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: unknown }
	local target = data.Target
	if typeof(target) ~= "Instance" then
		return
	end

	local kind = if typeof(data.Kind) == "string" then data.Kind else "Coin"
	local rawRespawn = data.RespawnSeconds
	local respawnSec = if typeof(rawRespawn) == "number"
			and rawRespawn == rawRespawn
			and rawRespawn > 0
		then math.clamp(rawRespawn, 1, 120)
		else 15

	local entry = trackedByInst[target]
	if not entry then
		registerCollectible(target, kind)
		entry = trackedByInst[target]
	end
	if not entry then
		return
	end

	entry.Generation += 1
	local myGen = entry.Generation
	entry.Despawned = true
	setEntryVisible(entry, false)
	spawnPickupBurst(entry.OriginCF.Position, kind)

	task.delay(respawnSec, function()
		if entry.Generation ~= myGen or not entry.Root.Parent then
			return
		end
		entry.Despawned = false
		setEntryVisible(entry, true)
		spawnPickupBurst(entry.OriginCF.Position, kind)
	end)
end

local function stepAnimations(dt: number)
	local count = #trackedList
	if count == 0 or dt <= 0 then
		return
	end

	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos = cam.CFrame.Position

	animClock += dt
	table.clear(bulkParts)
	table.clear(bulkCFrames)
	local writeIdx = 0

	for i = 1, count do
		local entry = trackedList[i]
		if entry.Despawned or not entry.Root.Parent then
			continue
		end

		local originPos = entry.OriginCF.Position
		local dx = originPos.X - camPos.X
		local dy = originPos.Y - camPos.Y
		local dz = originPos.Z - camPos.Z
		if (dx * dx + dy * dy + dz * dz) > ANIMATE_RADIUS_SQ then
			continue
		end

		local bobY = math.sin(animClock * 2.6 + entry.Phase) * 0.45
		local yaw = animClock * entry.SpinSpeed + entry.Phase
		local animatedRootCF = CFrame.new(originPos + Vector3.new(0, bobY, 0))
			* CFrame.Angles(0, yaw, 0)

		for _, cached in entry.Parts do
			-- Keep the root hitbox stationary at OriginCF; animate all visual child parts smoothly!
			if cached.Part ~= entry.AnchorPart and cached.Part.Parent then
				writeIdx += 1
				bulkParts[writeIdx] = cached.Part
				bulkCFrames[writeIdx] = animatedRootCF * cached.LocalCF
			end
		end
	end

	if writeIdx > 0 then
		Workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local CollectibleVisualController = {
	Order = 66,
}

function CollectibleVisualController.Init()
	for _, tagName in WATCHED_TAGS do
		for _, inst in CollectionService:GetTagged(tagName) do
			registerCollectible(inst, tagName)
		end

		table.insert(
			connections,
			CollectionService:GetInstanceAddedSignal(tagName):Connect(function(inst: Instance)
				registerCollectible(inst, tagName)
			end)
		)
		table.insert(
			connections,
			CollectionService:GetInstanceRemovedSignal(tagName):Connect(function(inst: Instance)
				unregisterCollectible(inst)
			end)
		)
	end
end

function CollectibleVisualController.Start()
	local remote = Registry.WaitForEvent(Registry.RemoteNames.CollectibleCollected, 10)
	if remote then
		table.insert(connections, remote.OnClientEvent:Connect(handleCollectibleCollected))
	end

	table.insert(connections, RunService.RenderStepped:Connect(stepAnimations))
end

function CollectibleVisualController.OnShutdown()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	table.clear(trackedByInst)
	table.clear(trackedList)
end

return table.freeze(CollectibleVisualController)
