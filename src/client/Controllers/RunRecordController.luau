--!strict
-- M20-03: the player's own record on the track. A gold line lies across the road where the longest run
-- ended, with a flag at both edges. Everything here is local: each player sees only their own line.
-- The server measures the record (RunRecordService) and tells it in the attribute BestRunDistance.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local Client = script.Parent.Parent
local CameraEngine =
	require(Client:WaitForChild("ParkourEngine"):WaitForChild("CameraEngine") :: ModuleScript)
local UI = Client:WaitForChild("UI")
local HudMode = require(UI:WaitForChild("HudMode") :: ModuleScript)
local Theme = require(UI:WaitForChild("CartoonUiTheme") :: ModuleScript)
local Toasts = require(UI:WaitForChild("Toasts") :: ModuleScript)

-- Shorter runs than this are not worth a line
local MIN_RECORD = 300
-- The end gate is the end of the track: nothing left to beat
local MAX_RECORD = GameConfig.WorldCoordinates.TrackTotalLengthStuds - 60
local CHECK_SECONDS = 0.1
-- The road has streamed in by this distance
local PLACE_DISTANCE = 450
local PLACE_RETRY_SECONDS = 0.5
local LINE_WIDTH = 17
local FLAG_HEIGHT = 7
-- A record over a gap moves back to the nearest road
local ROAD_STEP = 6
local ROAD_STEPS = 12
local GOLD = Color3.fromRGB(255, 204, 64)
local POLE = Color3.fromRGB(58, 48, 74)

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

-- The record when this run began, so the line stays put while the server's number climbs
local target = 0
local isRunning = false
local isBeaten = false
local marker: Folder? = nil
local nextPlaceAt = 0

local function getSavedRecord(): number
	local best = localPlayer:GetAttribute("BestRunDistance")
	return if typeof(best) == "number" then best else 0
end

local function removeMarker()
	if marker then
		marker:Destroy()
		marker = nil
	end
end

local function getLaneX(z: number): (number?, number)
	local world = Workspace:FindFirstChild("World")
	local waypoints = if world then world:FindFirstChild("TrackWaypoints") else nil
	local nearest: BasePart? = nil
	local nearestDistance = 40
	if waypoints then
		for _, node in waypoints:GetChildren() do
			if node:IsA("BasePart") then
				local distance = math.abs(node.Position.Z - z)
				if distance < nearestDistance then
					nearest = node
					nearestDistance = distance
				end
			end
		end
	end
	if nearest then
		return nearest.Position.X, nearest.Position.Y
	end
	return nil, 0
end

local function findRoad(z: number): CFrame?
	local world = Workspace:FindFirstChild("World")
	local track = if world then world:FindFirstChild("EscapeTrack") else nil
	if not track then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { track }
	params.RespectCanCollide = true
	for step = 0, ROAD_STEPS do
		local at = z + step * ROAD_STEP
		local x, y = getLaneX(at)
		if x then
			local hit = Workspace:Raycast(Vector3.new(x, y + 5, at), Vector3.new(0, -14, 0), params)
			-- Flat enough to be road, not the side of an obstacle
			if hit and hit.Normal.Y > 0.8 then
				return CFrame.new(hit.Position)
			end
		end
	end
	return nil
end

local function makePart(parent: Instance, size: Vector3, frame: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = "RecordLine"
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function buildMarker(road: CFrame)
	removeMarker()
	local folder = Instance.new("Folder")
	folder.Name = "PersonalBestLine"
	makePart(folder, Vector3.new(LINE_WIDTH, 0.12, 1.6), road * CFrame.new(0, 0.1, 0), GOLD)
	for _, side in { -1, 1 } do
		local x = side * (LINE_WIDTH * 0.5 + 0.8)
		makePart(
			folder,
			Vector3.new(0.5, FLAG_HEIGHT, 0.5),
			road * CFrame.new(x, FLAG_HEIGHT * 0.5, 0),
			POLE
		)
		local flag = makePart(
			folder,
			Vector3.new(4.2, 2.4, 0.25),
			road * CFrame.new(x + side * 2.1, FLAG_HEIGHT - 1.3, 0),
			GOLD
		)
		-- The sign hangs on the outer side, so it never covers the road
		if side == 1 then
			local sign = Instance.new("BillboardGui")
			sign.Name = "RecordSign"
			sign.Adornee = flag
			sign.Size = UDim2.fromScale(13, 4)
			sign.StudsOffset = Vector3.new(8, -0.5, 0)
			sign.MaxDistance = 420
			sign.Parent = flag
			local text = Instance.new("TextLabel")
			text.Size = UDim2.fromScale(1, 1)
			text.BackgroundTransparency = 1
			text.Font = Theme.Fonts.Title
			text.Text = string.format("YOUR BEST\n%dm", target)
			text.TextColor3 = Color3.new(1, 1, 1)
			text.TextScaled = true
			text.Parent = sign
			Theme.AddTextOutline(text, 3)
		end
	end
	folder.Parent = Workspace
	marker = folder
end

local function beginRun()
	isRunning = true
	isBeaten = false
	target = getSavedRecord()
	nextPlaceAt = 0
end

local function endRun()
	isRunning = false
	removeMarker()
	local best = getSavedRecord()
	if best > target and best >= MIN_RECORD then
		Toasts.Show(string.format("NEW BEST RUN: %dm!", best), Theme.Tones.Gold.Top)
	end
	target = 0
end

local function step()
	local hasEgg = localPlayer:GetAttribute("CarriedEggRarity") ~= nil
	local shouldRun = hasEgg and HudMode.Get() == "Run"
	if shouldRun ~= isRunning then
		if shouldRun then
			beginRun()
		else
			endRun()
		end
	end
	if not isRunning or HudMode.IsInTutorial() then
		return
	end
	if target < MIN_RECORD or target > MAX_RECORD or isBeaten then
		return
	end
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return
	end
	local startZ = GameConfig.WorldCoordinates.DropInStart.Z
	local left = target - (startZ - root.Position.Z)
	if left <= 0 then
		isBeaten = true
		CameraEngine.TriggerFovPunch(7, 0.4)
		Toasts.Show("NEW PERSONAL BEST!", Theme.Tones.Gold.Top)
		return
	end
	local now = os.clock()
	if not marker and left < PLACE_DISTANCE and now >= nextPlaceAt then
		nextPlaceAt = now + PLACE_RETRY_SECONDS
		local road = findRoad(startZ - target)
		if road then
			buildMarker(road)
		end
	end
end

local RunRecordController = {
	Order = 57,
}

-- The record this run tries to beat; nil when there is none to show
function RunRecordController.GetTarget(): number?
	if not isRunning or HudMode.IsInTutorial() or target < MIN_RECORD or target > MAX_RECORD then
		return nil
	end
	return target
end

function RunRecordController.Start()
	local waited = 0
	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		waited += dt
		if waited >= CHECK_SECONDS then
			waited = 0
			step()
		end
	end))
end

function RunRecordController.Cleanup()
	globalJanitor:Cleanup()
	removeMarker()
end

return table.freeze(RunRecordController)
