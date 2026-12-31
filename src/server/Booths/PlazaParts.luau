--!strict
-- M19-25: what the gift chest and the prize wheel share: the stepped base, the prompt and the
-- invisible boxes players bump into. Positions as in VoxelKit.

local VoxelKit = require(script.Parent:WaitForChild("VoxelKit") :: ModuleScript)

type Paint = VoxelKit.Paint

export type Prompt = {
	Name: string,
	Action: string,
	Object: string,
	Spot: Vector3,
}

local PROMPT_DISTANCE = 15
local STEP_WIDTH = 0.45

local PlazaParts = {
	-- Height of the base's top above the ground
	BaseTop = 1.4,
}

-- An empty station; the client reaches its tag and its parts at the same time
function PlazaParts.NewStation(parent: Instance, name: string, frame: CFrame): Model
	local model = VoxelKit.Group(parent, name, frame)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return model
end

function PlazaParts.AddHull(station: Model, frame: CFrame, center: Vector3, size: Vector3): Part
	local part = VoxelKit.Block(
		station,
		frame,
		center,
		size,
		{ Color = Color3.new(1, 1, 1), Transparency = 1 },
		"Hull"
	)
	part.CanCollide = true
	part.CanQuery = true
	return part
end

-- Four rings, each one step higher and smaller. The last colour is the floor.
function PlazaParts.BuildBase(station: Model, frame: CFrame, radius: number, rings: { Paint })
	local base = VoxelKit.Group(station, "Base", frame)
	local step = PlazaParts.BaseTop / #rings
	for index, ring in rings do
		VoxelKit.Disc(base, frame, radius - (index - 1) * STEP_WIDTH, 0, index * step, ring)
	end
	local width = (radius - STEP_WIDTH) * 2
	local height = PlazaParts.BaseTop
	-- Two crossed boxes follow the round base well enough to walk on
	for _, size in
		{ Vector3.new(width, height, width * 0.6), Vector3.new(width * 0.6, height, width) }
	do
		PlazaParts.AddHull(station, frame, Vector3.new(0, height / 2, 0), size)
	end
end

function PlazaParts.AddPrompt(station: Model, frame: CFrame, prompt: Prompt)
	local root =
		PlazaParts.AddHull(station, frame, Vector3.new(0, 0.1, 0), Vector3.new(0.2, 0.2, 0.2))
	root.Name = "Root"
	root.CanCollide = false
	station.PrimaryPart = root
	local spot = Instance.new("Attachment")
	spot.Name = "PromptSpot"
	spot.Position = prompt.Spot - Vector3.new(0, 0.1, 0)
	spot.Parent = root
	local trigger = Instance.new("ProximityPrompt")
	trigger.Name = prompt.Name
	trigger.ActionText = prompt.Action
	trigger.ObjectText = prompt.Object
	trigger.MaxActivationDistance = PROMPT_DISTANCE
	trigger.RequiresLineOfSight = false
	trigger.Parent = spot
end

return table.freeze(PlazaParts)
