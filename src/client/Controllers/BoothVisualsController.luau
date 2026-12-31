--!strict
-- M19-24: moves the voxel shop booths on the client (Order = 59). The server only builds them.
--   VoxelHeroFloat, VoxelItemFloat, VoxelSlowSpin: Models that bob or turn around their pivot
--   VoxelWheelTurn: Models that turn clockwise like a wheel, seen from their front
--   RestockClockHand: parts inside such a Model; the minute hand goes round once per restock and
--     points at twelve when new stock arrives, the hour hand goes round once an hour
--   RainbowVoxelCore: parts that go round the colour wheel (attribute "Phase")
-- One loop for everything, nothing further than CULL_DISTANCE from the camera. Every frame is worked
-- out from the place the server gave, so nothing drifts.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RestockShopConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("RestockShopConfig") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)
local SettingsController = require(script.Parent:WaitForChild("SettingsController") :: ModuleScript)

type Motion = { Height: number, Seconds: number }

type Rig = {
	Pivot: CFrame,
	Motion: Motion?,
	Spins: boolean,
	Rolls: boolean,
	Phase: number,
	-- Place of every part from the pivot
	Rest: { [BasePart]: CFrame },
	-- Seconds one round of a clock hand takes
	HandSeconds: { [BasePart]: number },
	Connections: { RBXScriptConnection },
}

local HERO_TAG = "VoxelHeroFloat"
local ITEM_TAG = "VoxelItemFloat"
local SPIN_TAG = "VoxelSlowSpin"
local WHEEL_TAG = "VoxelWheelTurn"
local HAND_TAG = "RestockClockHand"
local RAINBOW_TAG = "RainbowVoxelCore"
local MODEL_TAGS = table.freeze({ HERO_TAG, ITEM_TAG, SPIN_TAG, WHEEL_TAG })

local CULL_DISTANCE = 110
local HERO_MOTION: Motion = table.freeze({ Height = 0.35, Seconds = 3.6 })
local ITEM_MOTION: Motion = table.freeze({ Height = 0.12, Seconds = 2.4 })
local SPIN_SECONDS = 9
local WHEEL_SECONDS = 24
local RAINBOW_SECONDS = 5
local RAINBOW_INTERVAL = 1 / 15
local HOUR_SECONDS = 3600
local TURN = math.pi * 2

local janitor = Janitor.new()
local rigs: { [Model]: Rig } = {}
local rainbow: { [BasePart]: number } = {}
local rainbowWait = 0
local isLowDetail = false

-- Reused every frame
local movedParts: { BasePart } = {}
local movedPlaces: { CFrame } = {}

local BoothVisualsController = {
	Order = 59,
}

local function addPart(rig: Rig, item: Instance)
	if not item:IsA("BasePart") or rig.Rest[item] then
		return
	end
	rig.Rest[item] = rig.Pivot:ToObjectSpace(item.CFrame)
	if item:HasTag(HAND_TAG) then
		rig.HandSeconds[item] = if item.Name == "HourHand"
			then HOUR_SECONDS
			else RestockShopConfig.CycleSeconds
	end
end

local function addModel(model: Instance)
	if not model:IsA("Model") or rigs[model] or not model:IsDescendantOf(Workspace) then
		return
	end
	local pivot = model:GetPivot()
	local rig: Rig = {
		Pivot = pivot,
		Motion = if model:HasTag(HERO_TAG)
			then HERO_MOTION
			elseif model:HasTag(ITEM_TAG) then ITEM_MOTION
			else nil,
		Spins = model:HasTag(SPIN_TAG),
		Rolls = model:HasTag(WHEEL_TAG),
		-- Neighbours must not move in step
		Phase = pivot.Position.X * 0.13,
		Rest = {},
		HandSeconds = {},
		Connections = {},
	}
	rigs[model] = rig
	-- Parts can reach the client after their Model
	table.insert(
		rig.Connections,
		model.DescendantAdded:Connect(function(item: Instance)
			addPart(rig, item)
		end)
	)
	for _, item in model:GetDescendants() do
		addPart(rig, item)
	end
end

local function removeModel(model: Instance)
	local rig = rigs[model :: Model]
	if not rig then
		return
	end
	rigs[model :: Model] = nil
	for _, connection in rig.Connections do
		connection:Disconnect()
	end
	-- The same instances can stream back in, so they go away in the place the server gave
	for part, rest in rig.Rest do
		part.CFrame = rig.Pivot * rest
	end
end

local function addRainbow(part: Instance)
	if part:IsA("BasePart") then
		local phase = part:GetAttribute("Phase")
		rainbow[part] = if typeof(phase) == "number" then phase else 0
	end
end

local function moveRig(rig: Rig, clock: number, serverTime: number, isStill: boolean)
	local place = rig.Pivot
	if not isStill then
		local motion = rig.Motion
		if motion then
			local wave = math.sin(clock / motion.Seconds * TURN + rig.Phase)
			place *= CFrame.new(0, wave * motion.Height, 0)
		end
		if rig.Spins then
			place *= CFrame.Angles(0, (clock / SPIN_SECONDS * TURN + rig.Phase) % TURN, 0)
		end
		if rig.Rolls then
			place *= CFrame.Angles(0, 0, clock / WHEEL_SECONDS * TURN % TURN)
		end
	end
	for part, rest in rig.Rest do
		local seconds = rig.HandSeconds[part]
		table.insert(movedParts, part)
		table.insert(
			movedPlaces,
			if seconds
				-- The dial faces the model's front (-Z), so a positive turn is clockwise
				then place * CFrame.Angles(0, 0, serverTime % seconds / seconds * TURN) * rest
				else place * rest
		)
	end
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local clock = os.clock()
	local isStill = isLowDetail or GuiService.ReducedMotionEnabled

	table.clear(movedParts)
	table.clear(movedPlaces)
	local serverTime = Workspace:GetServerTimeNow()
	for _, rig in rigs do
		if (rig.Pivot.Position - eye).Magnitude < CULL_DISTANCE then
			moveRig(rig, clock, serverTime, isStill)
		end
	end
	if #movedParts > 0 then
		Workspace:BulkMoveTo(movedParts, movedPlaces, Enum.BulkMoveMode.FireCFrameChanged)
	end

	rainbowWait -= dt
	if rainbowWait > 0 or isStill then
		return
	end
	rainbowWait = RAINBOW_INTERVAL
	for part, phase in rainbow do
		if (part.Position - eye).Magnitude < CULL_DISTANCE then
			part.Color = Color3.fromHSV((clock / RAINBOW_SECONDS + phase) % 1, 0.7, 1)
		end
	end
end

local function watchTag(tag: string, add: (Instance) -> (), remove: (Instance) -> ())
	janitor:Add(CollectionService:GetInstanceAddedSignal(tag):Connect(add))
	janitor:Add(CollectionService:GetInstanceRemovedSignal(tag):Connect(remove))
	for _, item in CollectionService:GetTagged(tag) do
		add(item)
	end
end

function BoothVisualsController.Start()
	for _, tag in MODEL_TAGS do
		watchTag(tag, addModel, removeModel)
	end
	watchTag(RAINBOW_TAG, addRainbow, function(part)
		rainbow[part :: BasePart] = nil
	end)
	SettingsController.Observe("LowDetail", function(value: any)
		isLowDetail = value == true
	end)
	janitor:Add(RunService.RenderStepped:Connect(step))
end

function BoothVisualsController.Cleanup()
	janitor:Cleanup()
	for model in rigs do
		removeModel(model)
	end
	table.clear(rainbow)
end

return table.freeze(BoothVisualsController)
