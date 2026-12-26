--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local HudController = require(script.Parent:WaitForChild("HudController") :: ModuleScript)
local StateController = require(script.Parent:WaitForChild("StateController") :: ModuleScript)

export type GhostSample = {
	Time: number,
	Position: Vector3,
}

export type GhostRunData = {
	WorldId: string,
	BestTime: number,
	Samples: { GhostSample },
}

local DEFAULT_SAMPLE_INTERVAL = 0.25
local MAX_LOCAL_SAMPLES = 240
local HIDDEN_CFRAME = CFrame.new(0, -10000, 0)
local GHOST_COLOR = Color3.fromRGB(64, 240, 255)
local GHOST_HEAD_COLOR = Color3.fromRGB(145, 255, 220)

local localPlayer = Players.LocalPlayer

local ghostRunsByWorld: { [string]: GhostRunData } = {}
local activeRunWorldId = ""
local activeRunStartAt: number? = nil
local isParkourActive = false

-- Local fallback recorder so players see their own PB ghost immediately even before server sync
local recordingWorldId = ""
local recordingSamples: { GhostSample } = {}
local lastRecordAt = 0

-- Hologram ghost runner parts (pre-allocated, zero per-frame Instance.new)
local ghostFolder: Folder? = nil
local ghostModel: Model? = nil
local ghostParts: { { Part: BasePart, Offset: CFrame } } = {}
local currentGhostCFrame = HIDDEN_CFRAME
local ghostVisible = false

-- Compact PB DELTA HUD pill (mounted below top-center SpeedrunTimer)
local deltaPill: Frame? = nil
local deltaLabel: TextLabel? = nil
local deltaStroke: UIStroke? = nil

local requestGhostRemote: RemoteEvent? = nil
local connections: { RBXScriptConnection } = {}
local unsubscribeState: (() -> ())? = nil

local function isFiniteNumber(v: unknown): boolean
	return typeof(v) == "number" and v == v and math.abs(v) < math.huge
end

local function isFiniteVector3(v: unknown): boolean
	if typeof(v) ~= "Vector3" then
		return false
	end
	local vec = v :: Vector3
	return isFiniteNumber(vec.X) and isFiniteNumber(vec.Y) and isFiniteNumber(vec.Z)
end

local function parsePosition(raw: unknown): Vector3?
	if isFiniteVector3(raw) then
		return raw :: Vector3
	end
	if typeof(raw) == "table" then
		local t = raw :: { [any]: unknown }
		local x = t.X or t.x or t[1]
		local y = t.Y or t.y or t[2]
		local z = t.Z or t.z or t[3]
		if isFiniteNumber(x) and isFiniteNumber(y) and isFiniteNumber(z) then
			return Vector3.new(x :: number, y :: number, z :: number)
		end
	end
	return nil
end

local function parseGhostPayload(raw: unknown): { GhostRunData }
	local results: { GhostRunData } = {}
	if typeof(raw) ~= "table" then
		return results
	end

	local function parseSingle(worldKey: string?, entryRaw: unknown)
		if typeof(entryRaw) ~= "table" then
			return
		end
		local entry = entryRaw :: { [string]: unknown }
		local worldId = if typeof(entry.WorldId) == "string"
			then entry.WorldId :: string
			else (worldKey or "")
		if #worldId == 0 then
			return
		end

		local rawPoints = entry.Samples or entry.Points or entry.Path
		if typeof(rawPoints) ~= "table" then
			return
		end

		local interval = if isFiniteNumber(entry.SampleInterval)
				and (entry.SampleInterval :: number) > 0.02
			then entry.SampleInterval :: number
			else DEFAULT_SAMPLE_INTERVAL

		local samples: { GhostSample } = {}
		for idx, ptRaw in rawPoints :: { unknown } do
			local pos: Vector3? = nil
			local tVal: number = (idx - 1) * interval

			if isFiniteVector3(ptRaw) then
				pos = ptRaw :: Vector3
			elseif typeof(ptRaw) == "table" then
				local pt = ptRaw :: { [string]: unknown }
				pos = parsePosition(pt.Position or pt.Pos or pt.P or pt)
				local rawT = pt.Time or pt.T
				if isFiniteNumber(rawT) and (rawT :: number) >= 0 then
					tVal = rawT :: number
				end
			end

			if pos then
				table.insert(samples, {
					Time = tVal,
					Position = pos,
				})
			end
		end

		if #samples < 2 then
			return
		end

		table.sort(samples, function(a: GhostSample, b: GhostSample): boolean
			return a.Time < b.Time
		end)

		local lastSampleTime = samples[#samples].Time
		local bestTime = if isFiniteNumber(entry.BestTime)
				and (entry.BestTime :: number) > 0
			then entry.BestTime :: number
			else math.max(0.1, lastSampleTime)

		table.insert(results, {
			WorldId = worldId,
			BestTime = bestTime,
			Samples = samples,
		})
	end

	local data = raw :: { [any]: unknown }
	if data.WorldId ~= nil or data.Points ~= nil or data.Samples ~= nil or data.Path ~= nil then
		parseSingle(nil, data)
	elseif typeof(data.Ghosts) == "table" then
		for k, v in data.Ghosts :: { [any]: unknown } do
			parseSingle(if typeof(k) == "string" then k else nil, v)
		end
	else
		for k, v in data do
			if typeof(k) == "string" and typeof(v) == "table" then
				parseSingle(k, v)
			end
		end
	end

	return results
end

local function makeGhostPart(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	transparency: number
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Transparency = transparency
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.CFrame = HIDDEN_CFRAME
	part.Parent = parent
	return part
end

local function setGhostPose(rootCf: CFrame)
	currentGhostCFrame = rootCf
	for _, item in ghostParts do
		item.Part.CFrame = rootCf * item.Offset
	end
end

local function hideGhost()
	if not ghostVisible then
		return
	end
	ghostVisible = false
	setGhostPose(HIDDEN_CFRAME)
end

local function ensureGhostRig()
	local parent: Instance = workspace.CurrentCamera or workspace
	if
		ghostFolder
		and ghostFolder.Parent == parent
		and ghostModel
		and ghostModel.Parent == ghostFolder
	then
		return
	end

	if ghostFolder then
		ghostFolder:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "_PatrikSpeedrunGhost"
	folder.Parent = parent
	ghostFolder = folder

	local model = Instance.new("Model")
	model.Name = "PbGhostRunner"
	model.Parent = folder
	ghostModel = model

	table.clear(ghostParts)
	local torso = makeGhostPart(model, "GhostTorso", Vector3.new(1.9, 2.0, 0.95), GHOST_COLOR, 0.56)
	local head =
		makeGhostPart(model, "GhostHead", Vector3.new(1.2, 1.2, 1.2), GHOST_HEAD_COLOR, 0.48)
	local earL =
		makeGhostPart(model, "GhostEarL", Vector3.new(0.28, 1.1, 0.28), GHOST_HEAD_COLOR, 0.45)
	local earR =
		makeGhostPart(model, "GhostEarR", Vector3.new(0.28, 1.1, 0.28), GHOST_HEAD_COLOR, 0.45)
	local legL = makeGhostPart(model, "GhostLegL", Vector3.new(0.75, 1.8, 0.75), GHOST_COLOR, 0.62)
	local legR = makeGhostPart(model, "GhostLegR", Vector3.new(0.75, 1.8, 0.75), GHOST_COLOR, 0.62)
	local ring =
		makeGhostPart(model, "GhostHalo", Vector3.new(2.6, 0.14, 2.6), GHOST_HEAD_COLOR, 0.4)
	ring.Shape = Enum.PartType.Cylinder

	local tagGui = Instance.new("BillboardGui")
	tagGui.Name = "GhostTag"
	tagGui.Size = UDim2.fromOffset(96, 24)
	tagGui.StudsOffset = Vector3.new(0, 2.2, 0)
	tagGui.AlwaysOnTop = true
	tagGui.Adornee = head
	tagGui.Parent = head

	local tagLbl = Instance.new("TextLabel")
	tagLbl.Size = UDim2.fromScale(1, 1)
	tagLbl.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	tagLbl.BackgroundTransparency = 0.25
	tagLbl.Font = UIConfig.Fonts.Heading
	tagLbl.Text = "PB GHOST"
	tagLbl.TextColor3 = GHOST_COLOR
	tagLbl.TextSize = 12
	tagLbl.Parent = tagGui

	local tagCorner = Instance.new("UICorner")
	tagCorner.CornerRadius = UDim.new(0, 6)
	tagCorner.Parent = tagLbl

	table.insert(ghostParts, { Part = torso, Offset = CFrame.new(0, 0.2, 0) })
	table.insert(ghostParts, { Part = head, Offset = CFrame.new(0, 1.85, 0) })
	table.insert(ghostParts, { Part = earL, Offset = CFrame.new(-0.32, 2.85, 0) })
	table.insert(ghostParts, { Part = earR, Offset = CFrame.new(0.32, 2.85, 0) })
	table.insert(ghostParts, { Part = legL, Offset = CFrame.new(-0.48, -1.6, 0) })
	table.insert(ghostParts, { Part = legR, Offset = CFrame.new(0.48, -1.6, 0) })
	table.insert(
		ghostParts,
		{ Part = ring, Offset = CFrame.new(0, -2.55, 0) * CFrame.Angles(0, 0, math.rad(90)) }
	)

	model.PrimaryPart = torso
	ghostVisible = false
	setGhostPose(HIDDEN_CFRAME)
end

local function buildDeltaHud()
	local screenGui = HudController.GetScreenGui()
	local parent: Instance = if screenGui
		then (screenGui:FindFirstChild("HudRoot") or screenGui)
		else localPlayer:WaitForChild("PlayerGui")

	local existing = parent:FindFirstChild("PbDeltaPill")
	if existing then
		existing:Destroy()
	end

	local pill = Instance.new("Frame")
	pill.Name = "PbDeltaPill"
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Position = UDim2.new(0.5, 0, 0, 66)
	pill.Size = UDim2.fromOffset(172, 26)
	pill.BackgroundColor3 = UIConfig.Colors.PanelBgDark
	pill.BackgroundTransparency = 0.14
	pill.BorderSizePixel = 0
	pill.Visible = false
	pill.ZIndex = 15
	pill.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UIConfig.CornerRadius.Small
	corner.Parent = pill

	local stroke = Instance.new("UIStroke")
	stroke.Color = UIConfig.Colors.AccentGreen
	stroke.Thickness = UIConfig.StrokeThickness.Thin
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = pill

	local label = Instance.new("TextLabel")
	label.Name = "DeltaText"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = UIConfig.Fonts.Mono
	label.Text = "PB DELTA  -0.00s"
	label.TextColor3 = UIConfig.Colors.AccentGreen
	label.TextSize = 13
	label.ZIndex = 16
	label.Parent = pill

	deltaPill = pill
	deltaLabel = label
	deltaStroke = stroke
end

local function sampleGhostAtTime(samples: { GhostSample }, elapsed: number): (Vector3, Vector3)
	local count = #samples
	if elapsed <= samples[1].Time then
		local look = if count >= 2
			then samples[2].Position - samples[1].Position
			else Vector3.new(0, 0, -1)
		return samples[1].Position, look
	end
	if elapsed >= samples[count].Time then
		local look = if count >= 2
			then samples[count].Position - samples[count - 1].Position
			else Vector3.new(0, 0, -1)
		return samples[count].Position, look
	end

	-- Binary search for surrounding sample interval
	local lo = 1
	local hi = count
	while hi - lo > 1 do
		local mid = math.floor((lo + hi) * 0.5)
		if samples[mid].Time <= elapsed then
			lo = mid
		else
			hi = mid
		end
	end

	local a = samples[lo]
	local b = samples[hi]
	local span = math.max(0.001, b.Time - a.Time)
	local alpha = math.clamp((elapsed - a.Time) / span, 0, 1)
	local pos = a.Position:Lerp(b.Position, alpha)
	local dir = b.Position - a.Position
	return pos, dir
end

-- Estimate time delta by finding the ghost sample closest to the player's current position
local function computePbDeltaSeconds(
	samples: { GhostSample },
	playerPos: Vector3,
	elapsed: number
): number
	local bestDistSq = math.huge
	local matchedGhostTime = elapsed

	for i = 1, #samples do
		local diff = samples[i].Position - playerPos
		local dSq = diff.X * diff.X + diff.Y * diff.Y + diff.Z * diff.Z
		if dSq < bestDistSq then
			bestDistSq = dSq
			matchedGhostTime = samples[i].Time
		end
	end

	-- Negative delta means ahead of PB (faster!), positive means behind PB
	return elapsed - matchedGhostTime
end

local function onStateSnapshot(snapshot: StateController.StateSnapshot)
	local gs = snapshot.GameState
	local wasParkour = isParkourActive
	local prevWorld = activeRunWorldId

	-- If leaving Parkour after a clean run, capture a local fallback PB ghost if none exists
	if wasParkour and gs.State ~= "Parkour" and #recordingSamples >= 8 and #prevWorld > 0 then
		local runDuration = recordingSamples[#recordingSamples].Time
		local existing = ghostRunsByWorld[prevWorld]
		if not existing or (runDuration > 3 and runDuration < existing.BestTime) then
			local copied: { GhostSample } = table.create(#recordingSamples)
			for i, s in recordingSamples do
				copied[i] = { Time = s.Time, Position = s.Position }
			end
			ghostRunsByWorld[prevWorld] = {
				WorldId = prevWorld,
				BestTime = runDuration,
				Samples = copied,
			}
		end
	end

	isParkourActive = gs.State == "Parkour"
	activeRunWorldId = gs.WorldId
	activeRunStartAt = gs.RunStartTime

	if isParkourActive then
		if (not wasParkour) or prevWorld ~= activeRunWorldId then
			table.clear(recordingSamples)
			recordingWorldId = activeRunWorldId
			lastRecordAt = 0
			if requestGhostRemote and #activeRunWorldId > 0 then
				requestGhostRemote:FireServer({ WorldId = activeRunWorldId })
			end
		end
	else
		hideGhost()
		if deltaPill then
			deltaPill.Visible = false
		end
	end
end

local function onRenderStepped(dt: number)
	if not isParkourActive or activeRunStartAt == nil then
		hideGhost()
		if deltaPill then
			deltaPill.Visible = false
		end
		return
	end

	local now = os.clock()
	local elapsed = math.max(0, now - activeRunStartAt)

	-- Record local path at ~4 Hz for instant fallback PB ghost
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if
		root
		and root:IsA("BasePart")
		and recordingWorldId == activeRunWorldId
		and #recordingSamples < MAX_LOCAL_SAMPLES
		and (now - lastRecordAt) >= DEFAULT_SAMPLE_INTERVAL
	then
		lastRecordAt = now
		table.insert(recordingSamples, {
			Time = elapsed,
			Position = root.Position,
		})
	end

	local ghostData = ghostRunsByWorld[activeRunWorldId]
	if not ghostData or #ghostData.Samples < 2 then
		hideGhost()
		if deltaPill then
			deltaPill.Visible = false
		end
		return
	end

	ensureGhostRig()
	local samplePos, sampleDir = sampleGhostAtTime(ghostData.Samples, elapsed)
	local flatDir = Vector3.new(sampleDir.X, 0, sampleDir.Z)
	local targetCf = if flatDir.Magnitude > 0.05
		then CFrame.lookAt(samplePos, samplePos + flatDir)
		else CFrame.new(samplePos)

	if not ghostVisible or currentGhostCFrame.Position.Y < -5000 then
		ghostVisible = true
		setGhostPose(targetCf)
	else
		local alpha = 1 - math.exp(-14 * math.clamp(dt, 0, 0.1))
		setGhostPose(currentGhostCFrame:Lerp(targetCf, alpha))
	end

	-- Update PB DELTA pill
	if deltaPill and deltaLabel and deltaStroke and root and root:IsA("BasePart") then
		deltaPill.Visible = true
		local delta = computePbDeltaSeconds(ghostData.Samples, root.Position, elapsed)
		local sign = if delta <= 0 then "-" else "+"
		deltaLabel.Text = string.format("PB DELTA %s%.2fs", sign, math.abs(delta))
		if delta <= 0 then
			deltaLabel.TextColor3 = UIConfig.Colors.AccentGreen
			deltaStroke.Color = UIConfig.Colors.AccentGreen
		else
			deltaLabel.TextColor3 = UIConfig.Colors.AccentRed
			deltaStroke.Color = UIConfig.Colors.AccentRed
		end
	end
end

local SpeedrunGhostController = {
	Order = 71,
}

function SpeedrunGhostController.SetGhostData(data: GhostRunData)
	if #data.WorldId == 0 or #data.Samples < 2 then
		return
	end
	ghostRunsByWorld[data.WorldId] = data
end

function SpeedrunGhostController.GetGhostData(worldId: string): GhostRunData?
	return ghostRunsByWorld[worldId]
end

function SpeedrunGhostController.IsGhostVisible(): boolean
	return ghostVisible
end

function SpeedrunGhostController.Init()
	ensureGhostRig()
	buildDeltaHud()
end

function SpeedrunGhostController.Start()
	unsubscribeState = StateController.Subscribe(onStateSnapshot)
	onStateSnapshot(StateController.GetSnapshot())

	table.insert(
		connections,
		workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			ensureGhostRig()
		end)
	)
	table.insert(connections, RunService.RenderStepped:Connect(onRenderStepped))

	task.spawn(function()
		requestGhostRemote = Registry.WaitForEvent("RequestSpeedrunGhost", 10)
		local syncRemote = Registry.WaitForEvent("SpeedrunGhostSync", 10)
		if syncRemote then
			table.insert(
				connections,
				syncRemote.OnClientEvent:Connect(function(payload: unknown)
					local parsedList = parseGhostPayload(payload)
					for _, runData in parsedList do
						ghostRunsByWorld[runData.WorldId] = runData
					end
				end)
			)
		end
		if requestGhostRemote and isParkourActive and #activeRunWorldId > 0 then
			requestGhostRemote:FireServer({ WorldId = activeRunWorldId })
		end
	end)
end

function SpeedrunGhostController.Cleanup()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	if unsubscribeState then
		unsubscribeState()
		unsubscribeState = nil
	end
	if ghostFolder then
		ghostFolder:Destroy()
		ghostFolder = nil
	end
	ghostModel = nil
	table.clear(ghostParts)
	if deltaPill then
		deltaPill:Destroy()
		deltaPill = nil
	end
	deltaLabel = nil
	deltaStroke = nil
end

return table.freeze(SpeedrunGhostController)
