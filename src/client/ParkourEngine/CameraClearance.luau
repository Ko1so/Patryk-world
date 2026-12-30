--!strict
-- M20-03: keeps slide gates out of the way of the camera. The runner slides under the bar, but the
-- camera behind them goes through it, and for a moment the gate used to hide everything. While a gate
-- stands between the camera and the runner it all but disappears.
-- Only the look on this screen changes: collisions and hits stay as they are.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

type Gate = { Bar: BasePart, Parts: { BasePart }, Faded: number }

local GATE_TAG = "SlideGate"
-- The gate's own parts lie loose next to its bar, all with these name beginnings
local PART_PREFIXES = { "SlideGate", "SlideBar", "SlideDown" }
local RENDER_STEP_NAME = "PupuCameraClearance"
local FADED = 0.97
-- Fading starts this far before the camera or the runner reaches the gate's plane
local MARGIN = 3
local FADE_RATE = 22
-- Gates further away than this from the camera are skipped
local REACH = 60
local PART_DEPTH = 7
local PART_HEIGHT = 14

local globalJanitor = Janitor.new()
local gates: { [BasePart]: Gate } = {}

local function belongsToGate(name: string): boolean
	for _, prefix in PART_PREFIXES do
		if string.sub(name, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

-- Looked up when the runner gets near, because streaming can bring the parts after the bar
local function collectParts(bar: BasePart): { BasePart }
	local parts = { bar }
	local parent = bar.Parent
	if not parent then
		return parts
	end
	local halfWidth = bar.Size.X * 0.5 + 6
	for _, sibling in parent:GetChildren() do
		if sibling ~= bar and sibling:IsA("BasePart") and belongsToGate(sibling.Name) then
			local offset = bar.CFrame:PointToObjectSpace(sibling.Position)
			if
				math.abs(offset.Z) < PART_DEPTH
				and math.abs(offset.X) < halfWidth
				and math.abs(offset.Y) < PART_HEIGHT
			then
				table.insert(parts, sibling)
			end
		end
	end
	return parts
end

local function isInTheWay(bar: BasePart, cameraAt: Vector3, focusAt: Vector3): boolean
	local fromCamera = bar.CFrame:PointToObjectSpace(cameraAt)
	local fromFocus = bar.CFrame:PointToObjectSpace(focusAt)
	local halfWidth = bar.Size.X * 0.5 + 4
	if math.abs(fromCamera.X) > halfWidth and math.abs(fromFocus.X) > halfWidth then
		return false
	end
	-- On the upper route the gate is far below
	if fromFocus.Y > PART_HEIGHT or fromFocus.Y < -PART_HEIGHT then
		return false
	end
	local near = math.min(fromCamera.Z, fromFocus.Z) - MARGIN
	local far = math.max(fromCamera.Z, fromFocus.Z) + MARGIN
	-- The runner still has to see the gate on the way to it: the focus must be at its plane
	return near < 0 and far > 0
end

local function setFade(gate: Gate, amount: number)
	gate.Faded = amount
	for _, part in gate.Parts do
		part.LocalTransparencyModifier = amount
	end
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local cameraAt = camera.CFrame.Position
	local focusAt = camera.Focus.Position
	local blend = 1 - math.exp(-FADE_RATE * math.min(dt, 0.1))
	for bar, gate in gates do
		local isNear = (bar.Position - cameraAt).Magnitude < REACH
		if not isNear and gate.Faded == 0 then
			continue
		end
		local wanted = if isNear and isInTheWay(bar, cameraAt, focusAt) then FADED else 0
		if wanted == gate.Faded then
			continue
		end
		if gate.Faded == 0 then
			gate.Parts = collectParts(bar)
		end
		local amount = gate.Faded + (wanted - gate.Faded) * blend
		if math.abs(wanted - amount) < 0.01 then
			amount = wanted
		end
		setFade(gate, amount)
	end
end

local function addGate(instance: Instance)
	if instance:IsA("BasePart") then
		gates[instance] = { Bar = instance, Parts = {}, Faded = 0 }
	end
end

local function removeGate(instance: Instance)
	local gate = gates[instance :: BasePart]
	if gate then
		setFade(gate, 0)
		gates[instance :: BasePart] = nil
	end
end

local CameraClearance = {
	Order = 53,
}

function CameraClearance.Start()
	for _, instance in CollectionService:GetTagged(GATE_TAG) do
		addGate(instance)
	end
	globalJanitor:Add(CollectionService:GetInstanceAddedSignal(GATE_TAG):Connect(addGate))
	globalJanitor:Add(CollectionService:GetInstanceRemovedSignal(GATE_TAG):Connect(removeGate))
	-- After CameraEngine, so that it sees the camera's final place
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 8, step)
	globalJanitor:Add(function()
		RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
	end)
end

function CameraClearance.Cleanup()
	globalJanitor:Cleanup()
	for _, gate in gates do
		setFade(gate, 0)
	end
	table.clear(gates)
end

return table.freeze(CameraClearance)
