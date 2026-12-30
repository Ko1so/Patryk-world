--!strict
-- M19-06 / FTUE Polish: modern top-game tutorial guide path (flowing 3D chevron arrows along the
-- lobby's paved paths + soft ground trail). Uses a prebuilt part pool moved via one BulkMoveTo
-- per frame (zero RenderStepped allocations). Pure helper (no Init/Start), used by FTUEController.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LobbyLayoutConfig = require(
	ReplicatedStorage:WaitForChild("Shared")
		:WaitForChild("Config")
		:WaitForChild("LobbyLayoutConfig") :: ModuleScript
)

-- Points on the ground (Y = 0) and how far along the route each one is
type Route = { Points: { Vector3 }, Lengths: { number }, Total: number }

type Chevron = {
	CoreL: Part,
	CoreR: Part,
	OutlineL: Part,
	OutlineR: Part,
	Visible: boolean,
}

export type Ribbon = {
	-- Each returns the studs left to walk
	ShowToLaunch: (
		rootPosition: Vector3,
		pad: Vector3,
		accent: Color3,
		dt: number
	) -> number,
	ShowToHome: (
		rootPosition: Vector3,
		plotIndex: number,
		incubator: Vector3,
		accent: Color3,
		dt: number
	) -> number,
	ShowStraight: (
		rootPosition: Vector3,
		targetPosition: Vector3,
		accent: Color3,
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

-- Flowing 3D chevron pool
local CHEVRON_COUNT = 16
local CHEVRON_SPACING = 6.0
local FLOW_SPEED = 14.0
local START_CLEARANCE = 3.2
local END_CLEARANCE = 3.8
local STRAIGHT_MAX_STUDS = 54.0

-- Chevron wing geometry (crisp chunky V pointing along +forward / local -Z)
local WING_LENGTH = 2.25
local WING_WIDTH = 0.68
local WING_THICKNESS = 0.18
local OUTLINE_PAD = 0.38
local OUTLINE_THICKNESS = 0.14
local WING_ANGLE = math.rad(38)
local WING_BACK_OFFSET = 0.66
local WING_SIDE_OFFSET = 0.68

-- Subtle ground ribbon underneath the chevrons
local RAIL_PIECES = 12
local RAIL_STEP = 7.5
local RAIL_WIDTH = 0.85

local GROUND_LIFT = 0.38
local RAIL_LIFT = 0.22
-- Onto a kerb or the launch pad, not onto a prop
local STEP_UP = 1.6
local STEP_REACH = 8
local GROUND_REACH = 60
local SWITCH_STUDS = 10
local FOLLOW_RATE = 10
local SNAP_STUDS = 40
local FLAT = Vector3.new(1, 0, 1)
local HIDE_CF = CFrame.new(0, -5000, 0)

local WHITE = Color3.fromRGB(255, 255, 255)
local OUTLINE_COLOR = Color3.fromRGB(20, 22, 34)

-- Precomputed local wing offsets relative to a chevron frame facing local -Z
local CORE_L_LOCAL = CFrame.new(-WING_SIDE_OFFSET, 0.04, WING_BACK_OFFSET)
	* CFrame.Angles(0, -WING_ANGLE, 0)
local CORE_R_LOCAL = CFrame.new(WING_SIDE_OFFSET, 0.04, WING_BACK_OFFSET)
	* CFrame.Angles(0, WING_ANGLE, 0)
local OUT_L_LOCAL = CFrame.new(-WING_SIDE_OFFSET, -0.02, WING_BACK_OFFSET)
	* CFrame.Angles(0, -WING_ANGLE, 0)
local OUT_R_LOCAL = CFrame.new(WING_SIDE_OFFSET, -0.02, WING_BACK_OFFSET)
	* CFrame.Angles(0, WING_ANGLE, 0)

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

local function makeChevronPart(
	parent: Instance,
	name: string,
	size: Vector3,
	material: Enum.Material,
	color: Color3
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = HIDE_CF
	part.Color = color
	part.Material = material
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function railAlpha(t: number): number
	if t <= 0 or t >= 1 then
		return 1
	end
	if t < 0.12 then
		return 1 - (t / 0.12) * 0.32
	end
	return 0.68 + 0.32 * ((t - 0.12) / 0.88)
end

local LobbyGuideRibbon = {}

function LobbyGuideRibbon.new(parent: Instance): Ribbon
	local rootFolder = Instance.new("Folder")
	rootFolder.Name = "GuideChevrons"
	rootFolder.Parent = parent

	-- Subtle thin ground rail under the chevrons
	local railAnchor = Instance.new("Part")
	railAnchor.Name = "GuideRail"
	railAnchor.Size = Vector3.one
	railAnchor.CFrame = CFrame.identity
	railAnchor.Transparency = 1
	railAnchor.Anchored = true
	railAnchor.CanCollide = false
	railAnchor.CanQuery = false
	railAnchor.CanTouch = false
	railAnchor.CastShadow = false
	railAnchor.Parent = rootFolder

	local attachments: { Attachment } = {}
	local beams: { Beam } = {}
	for i = 0, RAIL_PIECES do
		local attachment = Instance.new("Attachment")
		attachment.Parent = railAnchor
		attachments[i + 1] = attachment
		if i > 0 then
			local beam = Instance.new("Beam")
			beam.Attachment0 = attachments[i]
			beam.Attachment1 = attachment
			beam.Transparency =
				NumberSequence.new(railAlpha((i - 1) / RAIL_PIECES), railAlpha(i / RAIL_PIECES))
			beam.Width0 = RAIL_WIDTH
			beam.Width1 = RAIL_WIDTH
			beam.FaceCamera = false
			beam.Segments = 2
			beam.LightEmission = 0.7
			beam.LightInfluence = 0.15
			beam.Enabled = false
			beam.Parent = railAnchor
			beams[i] = beam
		end
	end

	-- Prebuilt 3D chevron pool
	local chevrons: { Chevron } = table.create(CHEVRON_COUNT)
	local coreSize = Vector3.new(WING_WIDTH, WING_THICKNESS, WING_LENGTH)
	local outSize =
		Vector3.new(WING_WIDTH + OUTLINE_PAD, OUTLINE_THICKNESS, WING_LENGTH + OUTLINE_PAD)
	for i = 1, CHEVRON_COUNT do
		chevrons[i] = {
			CoreL = makeChevronPart(
				rootFolder,
				"ChCoreL_" .. tostring(i),
				coreSize,
				Enum.Material.Neon,
				WHITE
			),
			CoreR = makeChevronPart(
				rootFolder,
				"ChCoreR_" .. tostring(i),
				coreSize,
				Enum.Material.Neon,
				WHITE
			),
			OutlineL = makeChevronPart(
				rootFolder,
				"ChOutL_" .. tostring(i),
				outSize,
				Enum.Material.SmoothPlastic,
				OUTLINE_COLOR
			),
			OutlineR = makeChevronPart(
				rootFolder,
				"ChOutR_" .. tostring(i),
				outSize,
				Enum.Material.SmoothPlastic,
				OUTLINE_COLOR
			),
			Visible = false,
		}
	end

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
	local flowPhase = 0
	local waveClock = 0
	local isShown = false
	local lastAccent: Color3? = nil

	-- Reusable scratch buffers (zero per-frame table churn)
	local railSpots: { Vector3 } = table.create(RAIL_PIECES + 1, Vector3.zero)
	local moveParts: { BasePart } = table.create(CHEVRON_COUNT * 4)
	local moveCFrames: { CFrame } = table.create(CHEVRON_COUNT * 4)

	local function setRailColor(accent: Color3)
		if lastAccent == accent then
			return
		end
		lastAccent = accent
		local seq = ColorSequence.new(accent:Lerp(WHITE, 0.25))
		for _, beam in beams do
			beam.Color = seq
		end
	end

	local function hideAllChevrons()
		table.clear(moveParts)
		table.clear(moveCFrames)
		for _, ch in chevrons do
			if ch.Visible then
				ch.Visible = false
				ch.CoreL.Transparency = 1
				ch.CoreR.Transparency = 1
				ch.OutlineL.Transparency = 1
				ch.OutlineR.Transparency = 1
				table.insert(moveParts, ch.CoreL)
				table.insert(moveCFrames, HIDE_CF)
				table.insert(moveParts, ch.CoreR)
				table.insert(moveCFrames, HIDE_CF)
				table.insert(moveParts, ch.OutlineL)
				table.insert(moveCFrames, HIDE_CF)
				table.insert(moveParts, ch.OutlineR)
				table.insert(moveCFrames, HIDE_CF)
			end
		end
		if #moveParts > 0 then
			Workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end

	local function setShown(shown: boolean)
		if isShown ~= shown then
			isShown = shown
			for _, beam in beams do
				beam.Enabled = shown
			end
			if not shown then
				hideAllChevrons()
			end
		end
	end

	local function findGround(x: number, z: number, topY: number, reach: number): number?
		local hit =
			Workspace:Raycast(Vector3.new(x, topY, z), Vector3.new(0, -reach, 0), groundParams)
		return if hit then hit.Position.Y else nil
	end

	local function samplePathXZ(
		route: Route,
		ahead: number,
		left: number,
		offset: Vector3,
		easeStuds: number
	): Vector3
		local t = if ahead <= 0 then 0 else math.min(1, ahead / easeStuds)
		if ahead > 0 and left < 0.01 then
			t = 1
		end
		local smooth = 1 - t * t * (3 - 2 * t)
		local spot = getPoint(route, progress + ahead) + offset * smooth
		return if ahead > 0 then keepOffPatrik(spot) else spot
	end

	local function drawRoute(
		route: Route,
		along: number,
		rootPosition: Vector3,
		accent: Color3,
		dt: number,
		maxVisibleStuds: number,
		useGroundRaycast: boolean
	): number
		if route ~= currentRoute or math.abs(along - progress) > SNAP_STUDS then
			currentRoute = route
			progress = along
		else
			progress += (along - progress) * (1 - math.exp(-FOLLOW_RATE * dt))
		end
		flowPhase = (flowPhase + FLOW_SPEED * dt) % CHEVRON_SPACING
		waveClock += dt * 4.5

		local left = math.max(0, route.Total - progress)
		local visibleSpan = math.min(left, maxVisibleStuds)
		local offset = rootPosition * FLAT - getPoint(route, progress)
		local easeStuds = math.max(0.01, math.min(left, math.max(8, offset.Magnitude * 1.2)))

		if visibleSpan < START_CLEARANCE + 1.0 then
			setShown(false)
			return left + offset.Magnitude
		end

		setRailColor(accent)
		local worldFolder = Workspace:FindFirstChild("World")
		if useGroundRaycast and worldFolder then
			groundParams.FilterDescendantsInstances = { worldFolder }
		end
		local startGround = if useGroundRaycast and worldFolder
			then (findGround(rootPosition.X, rootPosition.Z, rootPosition.Y, GROUND_REACH) or 0)
			else (rootPosition.Y - 2.6)

		-- 1. Update subtle ground rail along the path
		local railGround = startGround
		local railSpan = math.min(visibleSpan, RAIL_PIECES * RAIL_STEP)
		local stepLen = math.max(0.01, (railSpan - START_CLEARANCE) / RAIL_PIECES)
		for i = 0, RAIL_PIECES do
			local ahead = START_CLEARANCE + i * stepLen
			ahead = math.min(left, math.max(0, ahead))
			local spot = samplePathXZ(route, ahead, left, offset, easeStuds)
			if useGroundRaycast and worldFolder and i > 0 then
				railGround = findGround(spot.X, spot.Z, railGround + STEP_UP, STEP_REACH)
					or railGround
			elseif not useGroundRaycast then
				railGround = startGround
			end
			railSpots[i + 1] = Vector3.new(spot.X, railGround + RAIL_LIFT, spot.Z)
		end

		local lastForward = Vector3.xAxis
		for i, spot in railSpots do
			local delta = railSpots[math.min(i + 1, #railSpots)] - railSpots[math.max(i - 1, 1)]
			if delta.Magnitude > 0.05 then
				lastForward = delta.Unit
			end
			local right = lastForward:Cross(Vector3.yAxis)
			if right.Magnitude > 0.01 then
				attachments[i].CFrame = CFrame.fromMatrix(spot, lastForward, right.Unit)
			end
		end

		-- 2. Place flowing 3D chevron arrows via single BulkMoveTo
		table.clear(moveParts)
		table.clear(moveCFrames)
		local chGround = startGround
		local fadeEndDist = math.max(START_CLEARANCE + 2, visibleSpan - END_CLEARANCE)

		for i = 1, CHEVRON_COUNT do
			local ch = chevrons[i]
			local dist = START_CLEARANCE + (i - 1) * CHEVRON_SPACING + flowPhase
			if dist > fadeEndDist or dist > left - END_CLEARANCE then
				if ch.Visible then
					ch.Visible = false
					ch.CoreL.Transparency = 1
					ch.CoreR.Transparency = 1
					ch.OutlineL.Transparency = 1
					ch.OutlineR.Transparency = 1
					table.insert(moveParts, ch.CoreL)
					table.insert(moveCFrames, HIDE_CF)
					table.insert(moveParts, ch.CoreR)
					table.insert(moveCFrames, HIDE_CF)
					table.insert(moveParts, ch.OutlineL)
					table.insert(moveCFrames, HIDE_CF)
					table.insert(moveParts, ch.OutlineR)
					table.insert(moveCFrames, HIDE_CF)
				end
				continue
			end

			local pNow = samplePathXZ(route, dist, left, offset, easeStuds)
			local pNext = samplePathXZ(route, math.min(left, dist + 1.5), left, offset, easeStuds)
			local dir = (pNext - pNow) * FLAT
			if dir.Magnitude < 0.05 then
				dir = lastForward * FLAT
			end
			if dir.Magnitude < 0.05 then
				dir = Vector3.new(0, 0, -1)
			else
				dir = dir.Unit
			end

			if useGroundRaycast and worldFolder then
				chGround = findGround(pNow.X, pNow.Z, chGround + STEP_UP, STEP_REACH) or chGround
			end
			local center = Vector3.new(pNow.X, chGround + GROUND_LIFT, pNow.Z)
			local baseCf = CFrame.lookAt(center, center + dir)

			-- Smooth fade-in near player feet, fade-out near target / far end
			local alphaIn = math.clamp((dist - START_CLEARANCE) / 6.0, 0, 1)
			local alphaOut = math.clamp((fadeEndDist - dist) / 14.0, 0, 1)
			local visibility = math.min(alphaIn, alphaOut)

			-- Traveling brightness pulse flowing forward along the chevrons (keeps vivid contrast on stone)
			local wave = 0.5 + 0.5 * math.sin(dist * 0.28 - waveClock)
			local coreColor = accent:Lerp(WHITE, 0.06 + 0.22 * wave)
			local coreTrans = 1 - visibility * (0.86 + 0.14 * wave)
			local outTrans = 1 - visibility * 0.94

			ch.Visible = true
			ch.CoreL.Color = coreColor
			ch.CoreR.Color = coreColor
			ch.CoreL.Transparency = coreTrans
			ch.CoreR.Transparency = coreTrans
			ch.OutlineL.Transparency = outTrans
			ch.OutlineR.Transparency = outTrans

			table.insert(moveParts, ch.CoreL)
			table.insert(moveCFrames, baseCf * CORE_L_LOCAL)
			table.insert(moveParts, ch.CoreR)
			table.insert(moveCFrames, baseCf * CORE_R_LOCAL)
			table.insert(moveParts, ch.OutlineL)
			table.insert(moveCFrames, baseCf * OUT_L_LOCAL)
			table.insert(moveParts, ch.OutlineR)
			table.insert(moveCFrames, baseCf * OUT_R_LOCAL)
		end

		if #moveParts > 0 then
			Workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
		setShown(true)
		return left + offset.Magnitude
	end

	local ribbon = {} :: Ribbon

	function ribbon.ShowToLaunch(rootPosition: Vector3, pad: Vector3, accent: Color3, dt: number)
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
		return drawRoute(
			launchRoutes[index :: number],
			currentAlong,
			rootPosition,
			accent,
			dt,
			CHEVRON_COUNT * CHEVRON_SPACING,
			true
		)
	end

	function ribbon.ShowToHome(
		rootPosition: Vector3,
		plotIndex: number,
		incubator: Vector3,
		accent: Color3,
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
		return drawRoute(
			route :: Route,
			along,
			rootPosition,
			accent,
			dt,
			CHEVRON_COUNT * CHEVRON_SPACING,
			true
		)
	end

	function ribbon.ShowStraight(
		rootPosition: Vector3,
		targetPosition: Vector3,
		accent: Color3,
		dt: number
	)
		local fromXZ = rootPosition * FLAT
		local toXZ = targetPosition * FLAT
		local route = newRoute({ fromXZ, toXZ })
		return drawRoute(route, 0, rootPosition, accent, dt, STRAIGHT_MAX_STUDS, false)
	end

	function ribbon.Hide()
		setShown(false)
		currentRoute = nil
		launchIndex = nil
	end

	function ribbon.Destroy()
		rootFolder:Destroy()
	end

	return ribbon
end

return table.freeze(LobbyGuideRibbon)
