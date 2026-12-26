--!strict
-- Lane C (JUOKSU Client): 60 FPS Physics-Free AIGuardRenderer (Order = 55)
-- Subscribes to ThreatDirectorService's 18 Hz UnreliableRemoteEvent snapshots and renders
-- stylized Carrot-Guard Bunny 3D models at locked 60 FPS with zero Humanoids & zero physics jitter!
-- Procedural state animations: Run, Jump, Slide, WallRunLeft, WallRunRight, Swing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

type AIGuardSnapshot = PupupomppuTypes.AIGuardSnapshot
type WaypointAction = PupupomppuTypes.WaypointAction

type RenderedGuard = {
	Id: number,
	Model: Model,
	Torso: Part,
	Head: Part,
	EarL: Part,
	EarR: Part,
	Visor: Part,
	Bat: Part,
	CurrentPos: Vector3,
	TargetPos: Vector3,
	CurrentLook: Vector3,
	TargetLook: Vector3,
	Action: WaypointAction | "Swing",
	Phase: number,
	LastSeenAt: number,
}

local GUARD_TIMEOUT_SECONDS = 1.2
local INTERP_RATE = 18

local globalJanitor = Janitor.new()
local guardsFolder: Folder? = nil
local renderedGuards: { [number]: RenderedGuard } = {}
local initialized = false

local function makeVisualPart(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		part.Shape = shape
	end
	part.Parent = parent
	return part
end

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

local function createGuardVisual(snap: AIGuardSnapshot, now: number): RenderedGuard
	local container = ensureGuardsFolder()
	local model = Instance.new("Model")
	model.Name = "BunnyGuard_" .. tostring(snap.Id)
	model.Parent = container

	local torso =
		makeVisualPart(model, "Torso", Vector3.new(2.2, 2.6, 1.4), Color3.fromRGB(36, 44, 68))
	local head = makeVisualPart(
		model,
		"Head",
		Vector3.new(1.8, 1.8, 1.8),
		Color3.fromRGB(246, 248, 255),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	local visor = makeVisualPart(
		model,
		"Visor",
		Vector3.new(1.45, 0.45, 0.5),
		Color3.fromRGB(255, 88, 60),
		Enum.Material.Neon
	)
	local earL =
		makeVisualPart(model, "EarL", Vector3.new(0.42, 1.85, 0.38), Color3.fromRGB(246, 248, 255))
	local earR =
		makeVisualPart(model, "EarR", Vector3.new(0.42, 1.85, 0.38), Color3.fromRGB(246, 248, 255))
	local bat = makeVisualPart(
		model,
		"CarrotBat",
		Vector3.new(0.55, 3.6, 0.55),
		Color3.fromRGB(255, 138, 36),
		Enum.Material.Neon
	)

	-- Danger aura billboard so carriers spot incoming guards immediately!
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(5.5, 1.5)
	bb.StudsOffset = Vector3.new(0, 3.8, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 160
	bb.Parent = head

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = "SKY GUARD"
	lbl.TextColor3 = Color3.fromRGB(255, 95, 75)
	lbl.TextStrokeTransparency = 0.25
	lbl.TextScaled = true
	lbl.Parent = bb

	model.PrimaryPart = torso

	local look = if snap.LookDir.Magnitude > 1e-3 then snap.LookDir.Unit else Vector3.new(0, 0, -1)

	return {
		Id = snap.Id,
		Model = model,
		Torso = torso,
		Head = head,
		EarL = earL,
		EarR = earR,
		Visor = visor,
		Bat = bat,
		CurrentPos = snap.Position,
		TargetPos = snap.Position,
		CurrentLook = look,
		TargetLook = look,
		Action = snap.Action,
		Phase = (snap.Id * 1.37) % (math.pi * 2),
		LastSeenAt = now,
	}
end

local function destroyGuardVisual(id: number)
	local guard = renderedGuards[id]
	if guard then
		guard.Model:Destroy()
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
		local existing = renderedGuards[snap.Id]
		if existing then
			existing.TargetPos = snap.Position
			if snap.LookDir.Magnitude > 1e-3 then
				existing.TargetLook = snap.LookDir.Unit
			end
			existing.Action = snap.Action
			existing.LastSeenAt = now
		else
			renderedGuards[snap.Id] = createGuardVisual(snap, now)
		end
	end

	-- Remove guards no longer present in the server snapshot
	for id in renderedGuards do
		if not seenIds[id] then
			destroyGuardVisual(id)
		end
	end
end

local function onRenderStepped(dt: number)
	local now = os.clock()
	local alpha = 1 - math.exp(-INTERP_RATE * math.min(dt, 0.1))

	for id, g in renderedGuards do
		if (now - g.LastSeenAt) > GUARD_TIMEOUT_SECONDS then
			destroyGuardVisual(id)
			continue
		end

		g.CurrentPos = g.CurrentPos:Lerp(g.TargetPos, alpha)
		local blendedLook = g.CurrentLook:Lerp(g.TargetLook, alpha)
		if blendedLook.Magnitude > 1e-3 then
			g.CurrentLook = blendedLook.Unit
		end
		g.Phase += dt * 13

		-- State-specific procedural 60 FPS animation (Run / Jump / Slide / WallRun / Swing)
		local bobY = math.abs(math.sin(g.Phase)) * 0.65
		local pitchRad = math.rad(-10)
		local rollRad = math.sin(g.Phase) * math.rad(4)
		local batSwingRad = math.sin(g.Phase) * math.rad(18)

		if g.Action == "Slide" then
			bobY = -1.1
			pitchRad = math.rad(55)
			rollRad = math.rad(12)
		elseif g.Action == "Jump" then
			bobY = 1.6
			pitchRad = math.rad(-16)
		elseif g.Action == "WallRunLeft" then
			bobY = 0.5
			rollRad = math.rad(-28)
		elseif g.Action == "WallRunRight" then
			bobY = 0.5
			rollRad = math.rad(28)
		elseif g.Action == "Swing" then
			bobY = 0.4
			pitchRad = math.rad(-18)
			batSwingRad = math.rad(-105)
		end

		local baseCf = CFrame.lookAt(
			g.CurrentPos + Vector3.new(0, bobY, 0),
			g.CurrentPos + Vector3.new(0, bobY, 0) + g.CurrentLook
		) * CFrame.Angles(pitchRad, 0, rollRad)

		local earSway = math.sin(g.Phase * 1.2) * math.rad(10)

		g.Torso.CFrame = baseCf
		g.Head.CFrame = baseCf * CFrame.new(0, 2.0, -0.05)
		g.Visor.CFrame = baseCf * CFrame.new(0, 2.05, -0.82)
		g.EarL.CFrame = baseCf
			* CFrame.new(-0.52, 3.35, 0.15)
			* CFrame.Angles(math.rad(-18) + earSway, 0, math.rad(-12))
		g.EarR.CFrame = baseCf
			* CFrame.new(0.52, 3.35, 0.15)
			* CFrame.Angles(math.rad(-18) - earSway, 0, math.rad(12))
		g.Bat.CFrame = baseCf
			* CFrame.new(1.55, 0.5, -0.9)
			* CFrame.Angles(batSwingRad, 0, math.rad(-14))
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
	globalJanitor:Cleanup()
	for id in renderedGuards do
		destroyGuardVisual(id)
	end
end

return table.freeze(AIGuardRenderer)
