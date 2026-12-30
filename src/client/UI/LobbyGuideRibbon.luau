--!strict
-- M19-06: the tutorial's line on the lobby ground. It follows the paved paths of LobbyLayoutConfig, so
-- it goes round the stalls and Patrik, and slides forward with the player instead of jumping from one
-- waypoint to the next. Pure helper (no Init/Start), used by FTUEController.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LobbyLayoutConfig = require(
	ReplicatedStorage:WaitForChild("Shared")
		:WaitForChild("Config")
		:WaitForChild("LobbyLayoutConfig") :: ModuleScript
)

-- Points on the ground (Y = 0) and how far along the route each one is
type Route = { Points: { Vector3 }, Lengths: { number }, Total: number }

export type Ribbon = {
	-- Each returns the studs left to walk
	ShowToLaunch: (rootPosition: Vector3, pad: Vector3, width: number, dt: number) -> number,
	ShowToHome: (
		rootPosition: Vector3,
		plotIndex: number,
		incubator: Vector3,
		width: number,
		dt: number
	) -> number,
	Hide: () -> (),
	Destroy: () -> (),
}

-- Which path starts at the opening of each plot
local PLOT_PATHS = {
	"Path_NorthPlotWest",
	"Path_MiddlePlotWest",
	"Path_SouthPlotWest",
	"Path_BackPlotWest",
	"Path_BackPlotEast",
	"Path_SouthPlotEast",
	"Path_MiddlePlotEast",
	"Path_NorthPlotEast",
}
local GATE_PATH = "Path_Gate"
local PATRIK_CLEARANCE = 26
local PATRIK_RADIUS = 21
local INCUBATOR_STOP_SHORT = 4.5

local PIECES = 10
local PIECE_STUDS = 4
local GROUND_LIFT = 0.3
-- Onto a kerb or the launch pad, not onto a prop
local STEP_UP = 1.5
local STEP_REACH = 8
local GROUND_REACH = 60
-- Another path must be this much closer before the line moves over to it
local SWITCH_STUDS = 10
local FOLLOW_RATE = 10
local SNAP_STUDS = 40
local FLAT = Vector3.new(1, 0, 1)
local COLORS = {
	Color3.fromRGB(48, 208, 232),
	Color3.fromRGB(245, 194, 42),
	Color3.fromRGB(72, 224, 118),
}

local function getPath(name: string): LobbyLayoutConfig.Path
	for _, path in LobbyLayoutConfig.Paths do
		if path.Name == name then
			return path
		end
	end
	error("[LobbyGuideRibbon] Unknown lobby path: " .. name)
end

local function newRoute(points: { Vector3 }): Route
	local lengths = { 0 }
	for i = 2, #points do
		lengths[i] = lengths[i - 1] + (points[i] - points[i - 1]).Magnitude
	end
	return { Points = points, Lengths = lengths, Total = lengths[#points] }
end

local function getClosestOnLine(a: Vector3, b: Vector3, position: Vector3): (Vector3, number)
	local along = b - a
	local alpha = math.clamp((position - a):Dot(along) / math.max(1e-3, along:Dot(along)), 0, 1)
	return a + along * alpha, alpha
end

-- From the opening of the plot to the middle of the gate
local function getPlotPoints(plotIndex: number): { Vector3 }
	local gate = getPath(GATE_PATH)
	local path = getPath(PLOT_PATHS[plotIndex] or PLOT_PATHS[1])
	local points = { path.From, path.To }
	if path.To.Z > gate.From.Z then
		-- This path ends on the plaza: cross it beside Patrik
		local center = LobbyLayoutConfig.PlazaCenter
		local closest = getClosestOnLine(path.To, gate.From, center)
		local away = closest - center
		if away.Magnitude < PATRIK_CLEARANCE and away.Magnitude > 0.1 then
			table.insert(points, center + away.Unit * PATRIK_CLEARANCE)
		end
		table.insert(points, gate.From)
	end
	table.insert(points, gate.To)
	return points
end

local function getPoint(route: Route, distance: number): Vector3
	local points, lengths = route.Points, route.Lengths
	for i = 2, #points do
		if distance <= lengths[i] then
			local length = math.max(1e-3, lengths[i] - lengths[i - 1])
			return points[i - 1]:Lerp(points[i], (distance - lengths[i - 1]) / length)
		end
	end
	return points[#points]
end

-- Closest place on the route: how far along it is and how far away the player stands
local function project(route: Route, position: Vector3, fromPoint: number): (number, number)
	local bestAlong, bestGap = 0, math.huge
	for i = fromPoint + 1, #route.Points do
		local a, b = route.Points[i - 1], route.Points[i]
		local closest, alpha = getClosestOnLine(a, b, position)
		local gap = (position - closest).Magnitude
		if gap < bestGap then
			bestAlong = route.Lengths[i - 1] + (b - a).Magnitude * alpha
			bestGap = gap
		end
	end
	return bestAlong, bestGap
end

local function keepOffPatrik(spot: Vector3): Vector3
	local center = LobbyLayoutConfig.PlazaCenter
	local away = spot - center
	return if away.Magnitude < PATRIK_RADIUS and away.Magnitude > 0.1
		then center + away.Unit * PATRIK_RADIUS
		else spot
end

-- North of the gate or behind the stalls: the paths are on the other side of the stalls
local function isBehindStalls(position: Vector3): boolean
	if position.Z < LobbyLayoutConfig.Gate.Z then
		return true
	end
	for _, wing in LobbyLayoutConfig.Wings do
		local place = CFrame.new(wing.Center) * CFrame.Angles(0, math.rad(wing.Yaw), 0)
		local spot = place:PointToObjectSpace(position)
		if spot.Z < 0 and math.abs(spot.X) < wing.Width / 2 then
			return true
		end
	end
	return false
end

local function getColor(alpha: number): Color3
	return if alpha < 0.5
		then COLORS[1]:Lerp(COLORS[2], alpha * 2)
		else COLORS[2]:Lerp(COLORS[3], alpha * 2 - 1)
end

local function getFade(alpha: number): number
	return if alpha <= 0 or alpha >= 1 then 1 else 0.2 + 0.35 * alpha
end

local LobbyGuideRibbon = {}

function LobbyGuideRibbon.new(parent: Instance): Ribbon
	local anchor = Instance.new("Part")
	anchor.Name = "GuideRibbon"
	anchor.Size = Vector3.one
	anchor.CFrame = CFrame.identity
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false

	local attachments: { Attachment } = {}
	local beams: { Beam } = {}
	for i = 0, PIECES do
		local attachment = Instance.new("Attachment")
		attachment.Parent = anchor
		attachments[i + 1] = attachment
		if i > 0 then
			local beam = Instance.new("Beam")
			beam.Attachment0 = attachments[i]
			beam.Attachment1 = attachment
			beam.Color = ColorSequence.new(getColor((i - 1) / PIECES), getColor(i / PIECES))
			beam.Transparency = NumberSequence.new(getFade((i - 1) / PIECES), getFade(i / PIECES))
			beam.FaceCamera = false
			beam.Segments = 2
			beam.LightEmission = 0.25
			beam.LightInfluence = 0.35
			beam.Enabled = false
			beam.Parent = anchor
			beams[i] = beam
		end
	end
	anchor.Parent = parent

	local groundParams = RaycastParams.new()
	groundParams.FilterType = Enum.RaycastFilterType.Include
	groundParams.RespectCanCollide = true

	local launchRoutes: { Route } = {}
	local launchPad: Vector3? = nil
	local launchIndex: number? = nil
	local homeRoute: Route? = nil
	local homeIncubator: Vector3? = nil
	local currentRoute: Route? = nil
	local progress = 0
	local isShown = false
	local spots: { Vector3 } = table.create(PIECES + 1, Vector3.zero)

	local function setShown(shown: boolean)
		if isShown ~= shown then
			isShown = shown
			for _, beam in beams do
				beam.Enabled = shown
			end
		end
	end

	local function findGround(x: number, z: number, topY: number, reach: number): number?
		local hit =
			Workspace:Raycast(Vector3.new(x, topY, z), Vector3.new(0, -reach, 0), groundParams)
		return if hit then hit.Position.Y else nil
	end

	local function draw(
		route: Route,
		along: number,
		rootPosition: Vector3,
		width: number,
		dt: number
	): number
		if route ~= currentRoute or math.abs(along - progress) > SNAP_STUDS then
			currentRoute = route
			progress = along
		else
			progress += (along - progress) * (1 - math.exp(-FOLLOW_RATE * dt))
		end
		local left = math.max(0, route.Total - progress)
		-- Starts at the feet and eases over to the path within about as many studs as it is away
		local offset = rootPosition * FLAT - getPoint(route, progress)
		local easeStuds = math.max(0.01, math.min(left, math.max(8, offset.Magnitude * 1.2)))

		groundParams.FilterDescendantsInstances = { Workspace:FindFirstChild("World") :: any }
		local ground = findGround(rootPosition.X, rootPosition.Z, rootPosition.Y, GROUND_REACH) or 0
		for i = 0, PIECES do
			local ahead = math.min(left, i * PIECE_STUDS)
			local t = if i == 0 then 0 else math.min(1, ahead / easeStuds)
			if i > 0 and left < 0.01 then
				t = 1
			end
			local spot = getPoint(route, progress + ahead) + offset * (1 - t * t * (3 - 2 * t))
			if i > 0 then
				spot = keepOffPatrik(spot)
				ground = findGround(spot.X, spot.Z, ground + STEP_UP, STEP_REACH) or ground
			end
			spots[i + 1] = Vector3.new(spot.X, ground + GROUND_LIFT, spot.Z)
		end

		local forward = Vector3.xAxis
		for i, spot in spots do
			local ahead = spots[math.min(i + 1, #spots)] - spots[math.max(i - 1, 1)]
			if ahead.Magnitude > 0.05 then
				forward = ahead.Unit
			end
			local right = forward:Cross(Vector3.yAxis)
			if right.Magnitude > 0.01 then
				-- A beam is as wide as its attachments' Y axis: sideways makes it lie flat
				attachments[i].CFrame = CFrame.fromMatrix(spot, forward, right.Unit)
			end
		end
		for _, beam in beams do
			beam.Width0 = width
			beam.Width1 = width
		end
		setShown(true)
		return left + offset.Magnitude
	end

	local ribbon = {} :: Ribbon

	function ribbon.ShowToLaunch(rootPosition: Vector3, pad: Vector3, width: number, dt: number)
		if pad ~= launchPad then
			launchPad = pad
			launchIndex = nil
			for plotIndex = 1, #PLOT_PATHS do
				local points = getPlotPoints(plotIndex)
				table.insert(points, pad * FLAT)
				launchRoutes[plotIndex] = newRoute(points)
			end
		end
		local position = rootPosition * FLAT
		local onlyLastLeg = isBehindStalls(position)
		local bestIndex, bestAlong, bestGap = 1, 0, math.huge
		local currentAlong, currentGap = 0, math.huge
		for index, route in launchRoutes do
			local fromPoint = if onlyLastLeg then #route.Points - 1 else 1
			local along, gap = project(route, position, fromPoint)
			if gap < bestGap then
				bestIndex, bestAlong, bestGap = index, along, gap
			end
			if index == launchIndex then
				currentAlong, currentGap = along, gap
			end
		end
		local index = launchIndex
		if index == nil or currentGap > bestGap + SWITCH_STUDS then
			index = bestIndex
			launchIndex = bestIndex
			currentAlong = bestAlong
		end
		return draw(launchRoutes[index :: number], currentAlong, rootPosition, width, dt)
	end

	function ribbon.ShowToHome(
		rootPosition: Vector3,
		plotIndex: number,
		incubator: Vector3,
		width: number,
		dt: number
	)
		local route = homeRoute
		if not route or incubator ~= homeIncubator then
			homeIncubator = incubator
			local toGate = getPlotPoints(plotIndex)
			local points: { Vector3 } = {}
			for i = #toGate, 1, -1 do
				table.insert(points, toGate[i])
			end
			local opening = toGate[1]
			local egg = incubator * FLAT
			table.insert(points, egg + (opening - egg).Unit * INCUBATOR_STOP_SHORT)
			route = newRoute(points)
			homeRoute = route
		end
		local along = project(route :: Route, rootPosition * FLAT, 1)
		return draw(route :: Route, along, rootPosition, width, dt)
	end

	function ribbon.Hide()
		setShown(false)
		currentRoute = nil
		launchIndex = nil
	end

	function ribbon.Destroy()
		anchor:Destroy()
	end

	return ribbon
end

return table.freeze(LobbyGuideRibbon)
