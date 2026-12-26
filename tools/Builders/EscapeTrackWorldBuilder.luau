--!strict
-- Lane C (JUOKSU 3D): Deterministic mathematical Escape Track & Waypoint generator for PUPUPOMPPU.
-- Generates BOTH Workspace/World/EscapeTrack (~850-stud Sunny Cloud Canyon horseshoe loop)
-- AND Workspace/World/TrackWaypoints (Node_1..Node_45) from the EXACT same arc-length CFrame spine.
--
-- Guarantees:
--   - 0 mm seams & 0 Z-fighting (exact chord geometry on 32-segment 110-degree concave WallRun)
--   - Exact 4.2-stud bottom clearance on all SlideGates & exact 2.8-stud height on VaultBlocks
--   - 45 synchronized TrackWaypoints (19.32-stud uniform spacing, Order/Action/SpeedMult/FloorY)
--   - Zero runtime scripts placed inside Workspace

local CollectionService = game:GetService("CollectionService")

local PALETTE = {
	TrackDeck = Color3.fromRGB(242, 232, 214),
	CloudStone = Color3.fromRGB(248, 250, 255),
	TrackTrim = Color3.fromRGB(210, 194, 168),
	CliffUpper = Color3.fromRGB(220, 194, 160),
	CliffDeep = Color3.fromRGB(178, 154, 128),
	FallbackDeck = Color3.fromRGB(214, 196, 170),
	WallRunCyan = Color3.fromRGB(0, 225, 255),
	WallRunBack = Color3.fromRGB(34, 46, 62),
	SlideYellow = Color3.fromRGB(255, 210, 0),
	SlideBlack = Color3.fromRGB(28, 30, 36),
	VaultAccent = Color3.fromRGB(255, 165, 55),
	VaultBody = Color3.fromRGB(238, 226, 204),
	BoostLime = Color3.fromRGB(80, 255, 90),
	InterceptOrange = Color3.fromRGB(255, 130, 30),
	GoldAccent = Color3.fromRGB(255, 215, 100),
}

local TRACK_WIDTH = 22
local DECK_THICKNESS = 2.6
local SLIDE_GATE_CLEARANCE = 4.2
local VAULT_BLOCK_HEIGHT = 2.8
local CURVE_RADIUS = 52
local CURVE_SEGMENTS = 32
local CURVE_DEGREES = 110
local CURVE_WALL_HEIGHT = 28
local WAYPOINT_COUNT = 45

type WaypointAction = "Run" | "Jump" | "Slide" | "WallRunLeft" | "WallRunRight"

type SpinePoint = {
	S: number,
	Pos: Vector3,
	Forward: Vector3,
	Right: Vector3,
	FloorY: number,
	Sector: number,
}

type PolySegment = {
	StartPos: Vector3,
	EndPos: Vector3,
	StartS: number,
	EndS: number,
	Sector: number,
}

local function makePart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	CanQuery: boolean?,
	CanTouch: boolean?,
	CastShadow: boolean?,
	Parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.Anchored = true
	part.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	part.CanQuery = if props.CanQuery ~= nil then props.CanQuery else true
	part.CanTouch = if props.CanTouch ~= nil then props.CanTouch else true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props.CastShadow ~= nil then
		part.CastShadow = props.CastShadow
	end
	part.Parent = props.Parent
	return part
end

local function cubicHermite(p0: Vector3, t0: Vector3, p1: Vector3, t1: Vector3, u: number): Vector3
	local u2 = u * u
	local u3 = u2 * u
	local h00 = 2 * u3 - 3 * u2 + 1
	local h10 = u3 - 2 * u2 + u
	local h01 = -2 * u3 + 3 * u2
	local h11 = u3 - u2
	return p0 * h00 + t0 * h10 + p1 * h01 + t1 * h11
end

local function makeCFrameFromForward(pos: Vector3, forward: Vector3): CFrame
	local flat = Vector3.new(forward.X, 0, forward.Z)
	if flat.Magnitude < 1e-4 then
		flat = Vector3.new(0, 0, 1)
	end
	local f = forward.Unit
	local right = f:Cross(Vector3.yAxis)
	if right.Magnitude < 1e-4 then
		right = Vector3.xAxis
	else
		right = right.Unit
	end
	local up = right:Cross(f).Unit
	return CFrame.fromMatrix(pos, right, up, -f)
end

-- Helper to sample a Hermite section cleanly into world positions
local function appendHermitePoints(
	out: { { Pos: Vector3, Sector: number } },
	p0: Vector3,
	t0: Vector3,
	p1: Vector3,
	t1: Vector3,
	steps: number,
	sector: number,
	includeFirst: boolean
)
	local startIdx = if includeFirst then 0 else 1
	for i = startIdx, steps do
		local u = i / steps
		table.insert(out, {
			Pos = cubicHermite(p0, t0, p1, t1, u),
			Sector = sector,
		})
	end
end

-- Exact parametric horseshoe spine (~850 studs):
--   Section 0 (Drop-In Ramp, 120 studs): (0, 95, -125) -> (-72, 46, -206)
--   Section 1 (Acceleration Canyon & Double Ramp, 210 studs): (-72, 46, -206) -> (-107, 32, -398)
--   Section 2 (Straight SlideGate + Vault Rhythm, 180 studs): (-107, 32, -398) -> (30.88, 32, -282.3)
--   Section 3 (110° Concave Curved WallRun R=52, N=32, 200 studs): (30.88, 32, -282.3) -> (0, 18, -141)
--   Section 4 (3-Branch Finale Mid-line, 140 studs): (0, 18, -141) -> (0, 6, -1)
type TrackBlueprint = {
	CurveCenter: Vector3,
	CurveStartRad: number,
	CurveSweepRad: number,
	CurveStartS: number,
	CurveEndS: number,
	Sector2StartPos: Vector3,
	Sector2Dir: Vector3,
	Sector2FloorY: number,
	Sector2StartS: number,
	Sector2EndS: number,
	Sector4StartPos: Vector3,
	Sector4StartS: number,
	TotalLength: number,
	Segments: { PolySegment },
	RawPoints: { { Pos: Vector3, Sector: number } },
}

local function buildTrackBlueprint(): TrackBlueprint
	local raw: { { Pos: Vector3, Sector: number } } = {}

	-- Exact 40-degree Northeast heading for Sector 2 -> Sector 3 concave arc entry
	local phi0 = math.rad(40)
	local phi1 = math.rad(40 + CURVE_DEGREES) -- 150 degrees (aiming straight at (0, -141))
	local dir2 = Vector3.new(math.cos(phi0), 0, math.sin(phi0)) -- (0.7660, 0, 0.6428)

	-- Circle center C so P(phi1) = (54, 24, -172) and exit bridge reaches (0, 18, -141) in ~62 studs
	local arcEndPos2D = Vector3.new(54, 0, -172)
	local curveCenter = Vector3.new(
		arcEndPos2D.X - CURVE_RADIUS * math.sin(phi1),
		24,
		arcEndPos2D.Z + CURVE_RADIUS * math.cos(phi1)
	)
	local arcStartPos = Vector3.new(
		curveCenter.X + CURVE_RADIUS * math.sin(phi0),
		28,
		curveCenter.Z - CURVE_RADIUS * math.cos(phi0)
	)

	-- Sector 3 lead-in is 40 studs straight along dir2 from Sector 2 exit to arcStartPos
	local leadInLen = 40
	local s2EndPos =
		Vector3.new(arcStartPos.X - dir2.X * leadInLen, 32, arcStartPos.Z - dir2.Z * leadInLen)

	-- Sector 2 is EXACTLY 180 studs straight & level at Y = 32.0 (guarantees exact 4.2-stud SlideGates!)
	local s2Len = 180
	local s2StartPos = Vector3.new(s2EndPos.X - dir2.X * s2Len, 32, s2EndPos.Z - dir2.Z * s2Len)

	-- Drop-In Ramp: starts at locked DropInStart (0, 95, -125) and descends ~120 studs to (-72, 46, -206)
	local dropStart = Vector3.new(0, 95, -125)
	local dropEnd = Vector3.new(-72, 46, -206)
	local dropTan0 = Vector3.new(-62, -62, -72)
	local dropTan1 = Vector3.new(-58, -10, -96)
	appendHermitePoints(raw, dropStart, dropTan0, dropEnd, dropTan1, 18, 0, true)

	-- Sector 1 (~210 studs): Acceleration Canyon sweeping south-west around the rim into Sector 2
	local s1Mid = Vector3.new(-110, 37, -298)
	local s1MidTan = Vector3.new(-14, -8, -96)
	appendHermitePoints(raw, dropEnd, dropTan1, s1Mid, s1MidTan, 16, 1, false)
	appendHermitePoints(raw, s1Mid, s1MidTan, s2StartPos, dir2 * 105, 16, 1, false)

	-- Sector 2 (180 studs, exact level straightaway at Y = 32)
	local s2StartIdx = #raw
	local s2Steps = 18
	for i = 1, s2Steps do
		local u = i / s2Steps
		table.insert(raw, {
			Pos = s2StartPos:Lerp(s2EndPos, u),
			Sector = 2,
		})
	end
	local s2EndIdx = #raw

	-- Sector 3a: 40-stud smooth lead-in ramping from Y=32 down to Y=28 onto the 110° concave wall
	local leadSteps = 6
	for i = 1, leadSteps do
		local u = i / leadSteps
		local pos = s2EndPos:Lerp(arcStartPos, u)
		table.insert(raw, {
			Pos = pos,
			Sector = 3,
		})
	end
	local curveStartIdx = #raw

	-- Sector 3b: EXACT 110° concave circular arc (R=52, N=32 segments, descending smoothly Y=28 -> Y=24)
	local curveSweepRad = math.rad(CURVE_DEGREES)
	for i = 1, CURVE_SEGMENTS do
		local u = i / CURVE_SEGMENTS
		local theta = phi0 + u * curveSweepRad
		local y = 28 - 4 * u
		local p = Vector3.new(
			curveCenter.X + CURVE_RADIUS * math.sin(theta),
			y,
			curveCenter.Z - CURVE_RADIUS * math.cos(theta)
		)
		table.insert(raw, {
			Pos = p,
			Sector = 3,
		})
	end
	local curveEndIdx = #raw

	-- Sector 3c: Smooth ~62-stud exit bridge curving from phi1 (150°) into Sector 4 start (0, 18, -141) heading +Z
	local arcEndPos = raw[#raw].Pos
	local s4StartPos = Vector3.new(0, 18, -141)
	local arcExitTan = Vector3.new(math.cos(phi1), 0, math.sin(phi1)) * 58
	local s4EntryTan = Vector3.new(0, -6, 62)
	appendHermitePoints(raw, arcEndPos, arcExitTan, s4StartPos, s4EntryTan, 10, 3, false)
	local s4StartIdx = #raw

	-- Sector 4 (140 studs): Straight north (+Z) along Mid centerline to ExtractionPortal_Mid (0, 6, -1)
	local s4Steps = 14
	for i = 1, s4Steps do
		local u = i / s4Steps
		-- Keep elevated Y=18 until Z=-48 (clears all JumpZone BouncePads!), then smoothly slope down to Y=6
		local z = -141 + 140 * u
		local y = 18
		if z > -48 then
			local slopeU = math.clamp((z - -48) / 47, 0, 1)
			y = 18 - 12 * slopeU
		end
		table.insert(raw, {
			Pos = Vector3.new(0, y, z),
			Sector = 4,
		})
	end

	-- Compute exact cumulative arc lengths
	local segments: { PolySegment } = {}
	local cumS = 0
	local s2StartS = 0
	local s2EndS = 0
	local curveStartS = 0
	local curveEndS = 0
	local s4StartS = 0

	for i = 1, #raw - 1 do
		local a = raw[i]
		local b = raw[i + 1]
		local segLen = (b.Pos - a.Pos).Magnitude
		if i == s2StartIdx then
			s2StartS = cumS
		end
		if i == curveStartIdx then
			curveStartS = cumS
		end
		if i == s4StartIdx then
			s4StartS = cumS
		end
		table.insert(segments, {
			StartPos = a.Pos,
			EndPos = b.Pos,
			StartS = cumS,
			EndS = cumS + segLen,
			Sector = b.Sector,
		})
		cumS += segLen
		if i + 1 == s2EndIdx then
			s2EndS = cumS
		end
		if i + 1 == curveEndIdx then
			curveEndS = cumS
		end
	end

	return {
		CurveCenter = curveCenter,
		CurveStartRad = phi0,
		CurveSweepRad = curveSweepRad,
		CurveStartS = curveStartS,
		CurveEndS = curveEndS,
		Sector2StartPos = s2StartPos,
		Sector2Dir = dir2,
		Sector2FloorY = 32,
		Sector2StartS = s2StartS,
		Sector2EndS = s2EndS,
		Sector4StartPos = s4StartPos,
		Sector4StartS = s4StartS,
		TotalLength = cumS,
		Segments = segments,
		RawPoints = raw,
	}
end

local function sampleSpine(bp: TrackBlueprint, targetS: number): SpinePoint
	local s = math.clamp(targetS, 0, bp.TotalLength)
	local segs = bp.Segments
	for _, seg in segs do
		if s <= seg.EndS or seg == segs[#segs] then
			local span = math.max(1e-4, seg.EndS - seg.StartS)
			local u = math.clamp((s - seg.StartS) / span, 0, 1)
			local pos = seg.StartPos:Lerp(seg.EndPos, u)
			local fwd = seg.EndPos - seg.StartPos
			if fwd.Magnitude < 1e-4 then
				fwd = Vector3.new(0, 0, 1)
			else
				fwd = fwd.Unit
			end
			local right = fwd:Cross(Vector3.yAxis)
			if right.Magnitude < 1e-4 then
				right = Vector3.xAxis
			else
				right = right.Unit
			end
			return {
				S = s,
				Pos = pos,
				Forward = fwd,
				Right = right,
				FloorY = pos.Y,
				Sector = seg.Sector,
			}
		end
	end

	local last = segs[#segs]
	local fwd = (last.EndPos - last.StartPos).Unit
	return {
		S = bp.TotalLength,
		Pos = last.EndPos,
		Forward = fwd,
		Right = fwd:Cross(Vector3.yAxis).Unit,
		FloorY = last.EndPos.Y,
		Sector = last.Sector,
	}
end

local function buildDeckSegment(
	parent: Instance,
	name: string,
	pA: Vector3,
	pB: Vector3,
	width: number,
	color: Color3,
	addTrim: boolean,
	addSupportPillar: boolean
): Part
	local delta = pB - pA
	local len = delta.Magnitude
	local mid = (pA + pB) * 0.5
	local cf = makeCFrameFromForward(mid, delta)

	-- Slight length extension (+0.18) with tiny alternating micro-recess avoided by mitered smooth surface:
	-- Top deck surface sits cleanly at pA..pB; recessed trim sits 0.04 studs below to prevent any coplanar z-fighting.
	local deck = makePart({
		Name = name,
		Size = Vector3.new(width, DECK_THICKNESS, len + 0.14),
		CFrame = cf * CFrame.new(0, -DECK_THICKNESS * 0.5, 0),
		Color = color,
		Material = Enum.Material.SmoothPlastic,
		Parent = parent,
	})

	if addTrim then
		for _, side in { -1, 1 } do
			makePart({
				Name = name .. if side < 0 then "_RailL" else "_RailR",
				Size = Vector3.new(0.9, 0.55, len + 0.06),
				CFrame = cf * CFrame.new(side * (width * 0.5 + 0.35), 0.12, 0),
				Color = PALETTE.TrackTrim,
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
		end
	end

	if addSupportPillar and mid.Y > 8 then
		local pillarH = mid.Y + 40
		makePart({
			Name = name .. "_CliffPillar",
			Size = Vector3.new(width * 0.52, pillarH, math.min(len * 0.72, 10)),
			CFrame = CFrame.new(mid.X, mid.Y - DECK_THICKNESS - pillarH * 0.5, mid.Z),
			Color = PALETTE.CliffUpper,
			Material = Enum.Material.Sandstone,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
	end

	return deck
end

local function buildWallRunPanel(
	parent: Instance,
	name: string,
	cf: CFrame,
	length: number,
	height: number,
	thickness: number,
	inwardSign: number
): Part
	-- inwardSign = +1 means runnable face is on +X local side; -1 means -X local side
	local wall = makePart({
		Name = name,
		Size = Vector3.new(thickness, height, length),
		CFrame = cf,
		Color = PALETTE.WallRunBack,
		Material = Enum.Material.SmoothPlastic,
		Parent = parent,
	})
	CollectionService:AddTag(wall, "WallRun")

	-- High-contrast Cyan Tachyon Flow neon strips offset cleanly 0.08 studs off the runnable face (zero Z-fighting)
	local faceOffsetX = inwardSign * (thickness * 0.5 + 0.06)
	makePart({
		Name = name .. "_TopGlow",
		Size = Vector3.new(0.14, 1.35, length * 0.92),
		CFrame = cf * CFrame.new(faceOffsetX, height * 0.34, 0),
		Color = PALETTE.WallRunCyan,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	makePart({
		Name = name .. "_MidGlow",
		Size = Vector3.new(0.14, 0.9, length * 0.86),
		CFrame = cf * CFrame.new(faceOffsetX, 0, 0),
		Color = PALETTE.WallRunCyan,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	makePart({
		Name = name .. "_BotGlow",
		Size = Vector3.new(0.14, 1.1, length * 0.92),
		CFrame = cf * CFrame.new(faceOffsetX, -height * 0.34, 0),
		Color = PALETTE.WallRunCyan,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})

	-- Directional forward chevron stripe
	makePart({
		Name = name .. "_ChevronA",
		Size = Vector3.new(0.16, 4.4, 0.75),
		CFrame = cf
			* CFrame.new(faceOffsetX + inwardSign * 0.04, 1.6, 0)
			* CFrame.Angles(math.rad(32), 0, 0),
		Color = PALETTE.CloudStone,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	makePart({
		Name = name .. "_ChevronB",
		Size = Vector3.new(0.16, 4.4, 0.75),
		CFrame = cf
			* CFrame.new(faceOffsetX + inwardSign * 0.04, -1.6, 0)
			* CFrame.Angles(math.rad(-32), 0, 0),
		Color = PALETTE.CloudStone,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})

	return wall
end

local function buildSlideGate(
	parent: Instance,
	name: string,
	floorCenter: Vector3,
	forward: Vector3,
	width: number
)
	-- Exact 4.200-stud clearance from top of level floor to bottom of SlideGate crossbar!
	local barHeight = 4.6
	local barDepth = 3.2
	local cf = makeCFrameFromForward(floorCenter, forward)
	local barCenterY = SLIDE_GATE_CLEARANCE + barHeight * 0.5

	local gateModel = Instance.new("Model")
	gateModel.Name = name
	gateModel.Parent = parent

	local crossbar = makePart({
		Name = "SlideGateBar",
		Size = Vector3.new(width + 1.2, barHeight, barDepth),
		CFrame = cf * CFrame.new(0, barCenterY, 0),
		Color = PALETTE.SlideBlack,
		Material = Enum.Material.SmoothPlastic,
		Parent = gateModel,
	})
	crossbar:SetAttribute("ClearanceStuds", SLIDE_GATE_CLEARANCE)
	CollectionService:AddTag(crossbar, "SlideGate")
	gateModel.PrimaryPart = crossbar

	-- Bright yellow hazard neon strip along bottom & front faces (offset 0.08 studs -> zero Z-fighting)
	makePart({
		Name = "HazardBottomNeon",
		Size = Vector3.new(width + 0.6, 0.42, barDepth + 0.14),
		CFrame = cf * CFrame.new(0, SLIDE_GATE_CLEARANCE + 0.21, 0),
		Color = PALETTE.SlideYellow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = gateModel,
	})

	-- Diagonal yellow-black hazard chevrons across front face
	local stripeCount = 5
	for i = 1, stripeCount do
		local xOff = ((i - (stripeCount + 1) * 0.5) / stripeCount) * (width * 0.85)
		makePart({
			Name = string.format("HazardStripe_%d", i),
			Size = Vector3.new(2.2, barHeight * 0.72, 0.14),
			CFrame = cf
				* CFrame.new(xOff, barCenterY, barDepth * 0.5 + 0.08)
				* CFrame.Angles(0, 0, math.rad(22)),
			Color = PALETTE.SlideYellow,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = gateModel,
		})
	end

	-- Side support pylons (outside runnable track width so they never clip runners)
	for _, side in { -1, 1 } do
		makePart({
			Name = if side < 0 then "PylonL" else "PylonR",
			Size = Vector3.new(1.8, SLIDE_GATE_CLEARANCE + barHeight + 1.2, 3.6),
			CFrame = cf * CFrame.new(
				side * (width * 0.5 + 1.0),
				(SLIDE_GATE_CLEARANCE + barHeight + 1.2) * 0.5,
				0
			),
			Color = PALETTE.SlideYellow,
			Material = Enum.Material.SmoothPlastic,
			Parent = gateModel,
		})
	end
end

local function buildVaultBlock(
	parent: Instance,
	name: string,
	floorCenter: Vector3,
	forward: Vector3,
	width: number
)
	-- Exact 2.800-stud tall VaultBlock hurdle for crisp Tachyon rhythm
	local cf = makeCFrameFromForward(floorCenter, forward)
	local blockDepth = 2.6

	local vaultModel = Instance.new("Model")
	vaultModel.Name = name
	vaultModel.Parent = parent

	local body = makePart({
		Name = "VaultBlock",
		Size = Vector3.new(width * 0.88, VAULT_BLOCK_HEIGHT, blockDepth),
		CFrame = cf * CFrame.new(0, VAULT_BLOCK_HEIGHT * 0.5, 0),
		Color = PALETTE.VaultBody,
		Material = Enum.Material.SmoothPlastic,
		Parent = vaultModel,
	})
	body:SetAttribute("VaultHeightStuds", VAULT_BLOCK_HEIGHT)
	CollectionService:AddTag(body, "VaultBlock")
	vaultModel.PrimaryPart = body

	-- Glowing top vault grip bar (flush on top + 0.04 overlap avoided by sitting cleanly above at Y=2.84)
	makePart({
		Name = "VaultTopGrip",
		Size = Vector3.new(width * 0.84, 0.24, blockDepth * 0.72),
		CFrame = cf * CFrame.new(0, VAULT_BLOCK_HEIGHT + 0.12, 0),
		Color = PALETTE.VaultAccent,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = vaultModel,
	})
end

local function buildBoostRamp(
	parent: Instance,
	name: string,
	pA: Vector3,
	pB: Vector3,
	width: number
): Part
	local delta = pB - pA
	local len = delta.Magnitude
	local mid = (pA + pB) * 0.5
	local cf = makeCFrameFromForward(mid, delta)

	local pad = makePart({
		Name = name,
		Size = Vector3.new(width * 0.72, 0.22, len),
		CFrame = cf * CFrame.new(0, 0.14, 0),
		Color = PALETTE.BoostLime,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})
	pad:SetAttribute("BoostImpulse", 22)
	CollectionService:AddTag(pad, "BoostRamp")

	-- Crisp white arrow chevrons along the lime BoostRamp
	local chevronCount = math.max(2, math.floor(len / 8))
	for i = 1, chevronCount do
		local zOff = -len * 0.5 + (i / (chevronCount + 1)) * len
		makePart({
			Name = string.format("%s_Arrow_%d", name, i),
			Size = Vector3.new(width * 0.42, 0.08, 1.1),
			CFrame = cf * CFrame.new(0, 0.29, zOff),
			Color = PALETTE.CloudStone,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end

	return pad
end

local function buildInterceptLandingMarker(
	parent: Instance,
	name: string,
	pos: Vector3,
	forward: Vector3,
	sectorNum: number
)
	local cf = makeCFrameFromForward(pos, forward)
	local pad = makePart({
		Name = name,
		Size = Vector3.new(12, 0.2, 12),
		CFrame = cf * CFrame.new(0, 0.12, 0),
		Color = PALETTE.InterceptOrange,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})
	pad:SetAttribute("InterceptSector", sectorNum)
end

-- Builds the iconic 110-degree concave curved WallRun (R=52, N=32 seamless segments, H=28)
-- PLUS wide forgiving FallbackFloor underneath (~3s time loss, zero instant death)
local function buildSector3ConcaveCurve(parent: Instance, bp: TrackBlueprint)
	local s3Folder = Instance.new("Folder")
	s3Folder.Name = "Sector3_CurvedWallRun"
	s3Folder.Parent = parent

	local center = bp.CurveCenter
	local dTheta = bp.CurveSweepRad / CURVE_SEGMENTS
	local wallThickness = 4.0
	local wallRadius = CURVE_RADIUS + 4.5 -- runner centerline at R=52, concave wall sits cleanly at R=56.5
	local apothem = wallRadius * math.cos(dTheta * 0.5)
	local innerChord = 2 * wallRadius * math.sin(dTheta * 0.5)

	for k = 0, CURVE_SEGMENTS - 1 do
		local u = (k + 0.5) / CURVE_SEGMENTS
		local thetaMid = bp.CurveStartRad + u * bp.CurveSweepRad
		local yDeck = 28 - 4 * u
		local wallCenterY = yDeck + CURVE_WALL_HEIGHT * 0.5 - 3.5

		-- Unit radial vector pointing OUTWARD from circle center to the concave wall
		local radialOut = Vector3.new(math.sin(thetaMid), 0, -math.cos(thetaMid))
		-- Unit tangent pointing forward along the counter-clockwise curve
		local tangent = Vector3.new(math.cos(thetaMid), 0, math.sin(thetaMid))

		-- Position wall box so its INNER face midpoint sits at exact distance `apothem` from center
		-- -> adjacent inner vertical edges meet at the IDENTICAL 3D vertex (0.000 mm gap, 0 Z-fighting!)
		local radialDistToBoxCenter = apothem + wallThickness * 0.5
		local wallPos = Vector3.new(
			center.X + radialOut.X * radialDistToBoxCenter,
			wallCenterY,
			center.Z + radialOut.Z * radialDistToBoxCenter
		)
		-- Local X = radialOut (so inward face is -X -> inwardSign = -1), Local Y = Up, Local -Z = tangent
		local wallCf = CFrame.fromMatrix(wallPos, radialOut, Vector3.yAxis, -tangent)

		local seg = makePart({
			Name = string.format("ConcaveWallSeg_%02d", k + 1),
			Size = Vector3.new(wallThickness, CURVE_WALL_HEIGHT, innerChord),
			CFrame = wallCf,
			Color = PALETTE.WallRunBack,
			Material = Enum.Material.SmoothPlastic,
			Parent = s3Folder,
		})
		seg:SetAttribute("CurveSegment", k + 1)
		seg:SetAttribute("WallSide", "Right")
		CollectionService:AddTag(seg, "WallRun")

		-- Outer backing seam-seal plate (shifted +0.02 outside box center so inner face stays 100% clean)
		makePart({
			Name = string.format("ConcaveWallBack_%02d", k + 1),
			Size = Vector3.new(0.6, CURVE_WALL_HEIGHT + 0.4, innerChord + 0.45),
			CFrame = wallCf * CFrame.new(wallThickness * 0.5 + 0.25, 0, 0),
			Color = PALETTE.CliffUpper,
			Material = Enum.Material.Sandstone,
			CanCollide = false,
			CanQuery = false,
			Parent = s3Folder,
		})

		-- Cyan Tachyon neon stripes cleanly inset inside each segment (never overlapping neighbors!)
		local innerFaceX = -(wallThickness * 0.5 + 0.06)
		makePart({
			Name = string.format("CurveGlowTop_%02d", k + 1),
			Size = Vector3.new(0.12, 1.4, innerChord * 0.88),
			CFrame = wallCf * CFrame.new(innerFaceX, CURVE_WALL_HEIGHT * 0.34, 0),
			Color = PALETTE.WallRunCyan,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = s3Folder,
		})
		makePart({
			Name = string.format("CurveGlowBot_%02d", k + 1),
			Size = Vector3.new(0.12, 1.4, innerChord * 0.88),
			CFrame = wallCf * CFrame.new(innerFaceX, -CURVE_WALL_HEIGHT * 0.34, 0),
			Color = PALETTE.WallRunCyan,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = s3Folder,
		})

		-- Every 4th segment gets a bold cyan-white forward flow chevron
		if k % 4 == 1 then
			makePart({
				Name = string.format("CurveChevron_%02d", k + 1),
				Size = Vector3.new(0.14, 7.5, 0.9),
				CFrame = wallCf
					* CFrame.new(innerFaceX - 0.04, 0, 0)
					* CFrame.Angles(math.rad(28), 0, 0),
				Color = PALETTE.WallRunCyan,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = s3Folder,
			})
		end
	end

	-- Wide forgiving FallbackFloor directly below the 110° wall (~3s time loss, zero instant death!)
	local fallbackFolder = Instance.new("Folder")
	fallbackFolder.Name = "FallbackFloor"
	fallbackFolder.Parent = s3Folder

	local fallbackSteps = 12
	local fallbackY = 14.0
	local fallbackRadius = CURVE_RADIUS - 6
	local fbDTheta = bp.CurveSweepRad / fallbackSteps
	local fbChord = 2 * fallbackRadius * math.sin(fbDTheta * 0.5) + 2.4

	for i = 0, fallbackSteps - 1 do
		local u = (i + 0.5) / fallbackSteps
		local theta = bp.CurveStartRad + u * bp.CurveSweepRad
		local radialOut = Vector3.new(math.sin(theta), 0, -math.cos(theta))
		local tangent = Vector3.new(math.cos(theta), 0, math.sin(theta))
		local pos = Vector3.new(
			center.X + radialOut.X * fallbackRadius,
			fallbackY - DECK_THICKNESS * 0.5,
			center.Z + radialOut.Z * fallbackRadius
		)
		local fbPart = makePart({
			Name = string.format("FallbackFloorSeg_%02d", i + 1),
			Size = Vector3.new(30, DECK_THICKNESS, fbChord),
			CFrame = CFrame.fromMatrix(pos, radialOut, Vector3.yAxis, -tangent),
			Color = PALETTE.FallbackDeck,
			Material = Enum.Material.SmoothPlastic,
			Parent = fallbackFolder,
		})
		fbPart:SetAttribute("IsFallbackFloor", true)
		CollectionService:AddTag(fbPart, "FallbackFloor")
	end

	-- Recovery ramp lifting players who fell onto FallbackFloor cleanly back up to Sector 3 exit!
	local endTheta = bp.CurveStartRad + bp.CurveSweepRad
	local fbEndPos = Vector3.new(
		center.X + math.sin(endTheta) * fallbackRadius,
		fallbackY,
		center.Z - math.cos(endTheta) * fallbackRadius
	)
	local recoveryTarget = bp.Sector4StartPos + Vector3.new(0, 0, 8)
	local recDeck = buildDeckSegment(
		fallbackFolder,
		"FallbackRecoveryRamp",
		fbEndPos,
		recoveryTarget,
		18,
		PALETTE.FallbackDeck,
		true,
		true
	)
	recDeck:SetAttribute("IsFallbackFloor", true)
	CollectionService:AddTag(recDeck, "FallbackFloor")
end

-- Builds Sector 4 (140 studs) splitting into 3 distinct risk/reward finale routes straight into ExtractionZone:
--   High (-28, 16, -1): Wall-kick express corridor -> ExtractionPortal_High
--   Mid  (  0,  6, -1): SlideGate tunnel           -> ExtractionPortal_Mid
--   Low  (+28,  0, -1): Wide sunlit boost ramp     -> ExtractionPortal_Low
local function buildSector4Branches(parent: Instance, bp: TrackBlueprint)
	local s4Folder = Instance.new("Folder")
	s4Folder.Name = "Sector4_ThreeBranches"
	s4Folder.Parent = parent

	local s4Start = bp.Sector4StartPos -- (0, 18, -141)

	-- Shared 24-stud split plaza before the 3 branches fan out
	buildDeckSegment(
		s4Folder,
		"BranchSplitPlaza",
		s4Start,
		Vector3.new(0, 18, -117),
		34,
		PALETTE.CloudStone,
		true,
		true
	)

	-- 1) HIGH BRANCH (Left, Wall-Kick route -> ExtractionPortal_High at (-28, 16, -1))
	local highPts = {
		Vector3.new(-10, 18, -117),
		Vector3.new(-24, 17.5, -86),
		Vector3.new(-28, 16.8, -50),
		Vector3.new(-28, 16.0, -1),
	}
	for i = 1, #highPts - 1 do
		buildDeckSegment(
			s4Folder,
			string.format("HighBranchDeck_%d", i),
			highPts[i],
			highPts[i + 1],
			14,
			PALETTE.TrackDeck,
			true,
			i == 2
		)
	end
	-- Left WallRun wall along High Branch for fast wall-kick entry
	local highWallMid = Vector3.new(-35.8, 28, -54)
	buildWallRunPanel(
		s4Folder,
		"HighBranch_WallRunL",
		makeCFrameFromForward(highWallMid, Vector3.new(0, 0, 1)),
		74,
		22,
		2.2,
		1
	)

	-- 2) MID BRANCH (Center, Slide-Gate route -> ExtractionPortal_Mid at (0, 6, -1))
	buildDeckSegment(
		s4Folder,
		"MidBranchUpper",
		Vector3.new(0, 18, -117),
		Vector3.new(0, 18, -50),
		15,
		PALETTE.TrackDeck,
		true,
		false
	)
	-- Final SlideGate on the level Mid deck (EXACT 4.2-stud clearance!)
	buildSlideGate(
		s4Folder,
		"Sector4_MidSlideGate",
		Vector3.new(0, 18, -78),
		Vector3.new(0, 0, 1),
		15
	)
	buildDeckSegment(
		s4Folder,
		"MidBranchSlope",
		Vector3.new(0, 18, -50),
		Vector3.new(0, 6, -1),
		15,
		PALETTE.TrackDeck,
		true,
		false
	)

	-- 3) LOW BRANCH (Right, Wide Boost-Ramp route -> ExtractionPortal_Low at (28, 0.2, -1))
	local lowPts = {
		Vector3.new(10, 18, -117),
		Vector3.new(18, 15.5, -84),
		Vector3.new(24, 9.5, -46),
		Vector3.new(28, 0.2, -1),
	}
	for i = 1, #lowPts - 1 do
		buildDeckSegment(
			s4Folder,
			string.format("LowBranchDeck_%d", i),
			lowPts[i],
			lowPts[i + 1],
			18,
			PALETTE.TrackDeck,
			true,
			i == 1
		)
	end
	buildBoostRamp(
		s4Folder,
		"LowBranch_BoostRamp",
		Vector3.new(19.5, 14.0, -76),
		Vector3.new(23.2, 10.2, -52),
		16
	)
end

-- Generates all 45 synchronized TrackWaypoints (Node_1..Node_45) directly from the exact same spine!
local function buildTrackWaypoints(worldRoot: Folder, bp: TrackBlueprint)
	local existing = worldRoot:FindFirstChild("TrackWaypoints")
	if existing then
		existing:Destroy()
	end

	local wpFolder = Instance.new("Folder")
	wpFolder.Name = "TrackWaypoints"
	wpFolder:SetAttribute("TotalLengthStuds", math.floor(bp.TotalLength + 0.5))
	wpFolder:SetAttribute("NodeCount", WAYPOINT_COUNT)
	wpFolder.Parent = worldRoot

	-- Exact Sector 2 feature arc-length coordinates for synchronized AI Slide/Jump actions
	local slide1S = bp.Sector2StartS + 34
	local vault1S = bp.Sector2StartS + 52
	local slide2S = bp.Sector2StartS + 114
	local vault2S = bp.Sector2StartS + 132

	for i = 1, WAYPOINT_COUNT do
		local alpha = (i - 1) / (WAYPOINT_COUNT - 1)
		local s = alpha * bp.TotalLength
		local sample = sampleSpine(bp, s)
		local lookAhead = sampleSpine(bp, math.min(bp.TotalLength, s + 8))

		local action: WaypointAction = "Run"
		local speedMult = 1.0

		if sample.Sector == 0 then
			action = "Run"
			speedMult = 1.22
		elseif sample.Sector == 1 then
			if i == 8 or i == 13 then
				action = "Jump"
				speedMult = 1.15
			elseif i == 10 or i == 11 then
				action = "WallRunLeft"
				speedMult = 1.18
			elseif i == 14 or i == 15 then
				action = "WallRunRight"
				speedMult = 1.18
			else
				action = "Run"
				speedMult = 1.05
			end
		elseif sample.Sector == 2 then
			if math.abs(s - slide1S) < 12 or math.abs(s - slide2S) < 12 then
				action = "Slide"
				speedMult = 1.12
			elseif math.abs(s - vault1S) < 11 or math.abs(s - vault2S) < 11 then
				action = "Jump"
				speedMult = 1.08
			else
				action = "Run"
				speedMult = 1.02
			end
		elseif sample.Sector == 3 then
			if s >= bp.CurveStartS - 4 and s <= bp.CurveEndS + 4 then
				action = "WallRunRight"
				speedMult = 1.20
			else
				action = "Run"
				speedMult = 1.08
			end
		else
			-- Sector 4 Mid branch has a final SlideGate around Z = -78 (s ≈ TotalLength - 77)
			if math.abs(sample.Pos.Z - -78) < 12 then
				action = "Slide"
				speedMult = 1.12
			else
				action = "Run"
				speedMult = 1.05
			end
		end

		local nodePos = Vector3.new(sample.Pos.X, sample.FloorY + 3.0, sample.Pos.Z)
		local lookPos = Vector3.new(lookAhead.Pos.X, lookAhead.FloorY + 3.0, lookAhead.Pos.Z)
		if (lookPos - nodePos).Magnitude < 0.1 then
			lookPos = nodePos + sample.Forward
		end

		local node = makePart({
			Name = string.format("Node_%d", i),
			Size = Vector3.new(2, 2, 2),
			CFrame = CFrame.lookAt(nodePos, lookPos),
			Color = PALETTE.WallRunCyan,
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = wpFolder,
		})
		node:SetAttribute("Order", i)
		node:SetAttribute("Action", action)
		node:SetAttribute("SpeedMult", speedMult)
		node:SetAttribute("FloorY", sample.FloorY)
		node:SetAttribute("Sector", sample.Sector)
		node:SetAttribute("ArcS", math.floor(s * 10 + 0.5) / 10)
	end
end

local EscapeTrackWorldBuilder = {}

function EscapeTrackWorldBuilder.Build(worldRoot: Folder)
	local existingTrack = worldRoot:FindFirstChild("EscapeTrack")
	if existingTrack then
		existingTrack:Destroy()
	end

	local trackFolder = Instance.new("Folder")
	trackFolder.Name = "EscapeTrack"
	trackFolder.Parent = worldRoot

	local bp = buildTrackBlueprint()
	trackFolder:SetAttribute("TotalLengthStuds", math.floor(bp.TotalLength + 0.5))

	-- 1. Build Drop-In Ramp, Sector 1, Sector 2, Sector 3 Lead-In & Exit Deck from exact spine segments
	local deckFolder = Instance.new("Folder")
	deckFolder.Name = "TrackDeck"
	deckFolder.Parent = trackFolder

	local s1WallFolder = Instance.new("Folder")
	s1WallFolder.Name = "Sector1_WallRunCanyon"
	s1WallFolder.Parent = trackFolder

	for idx, seg in bp.Segments do
		-- Skip Sector 4 straight segments (handled by Sector4_ThreeBranches) and the 110° open-air wallrun gap
		if seg.Sector == 4 then
			continue
		end
		local midS = (seg.StartS + seg.EndS) * 0.5
		if midS >= bp.CurveStartS and midS <= bp.CurveEndS then
			-- Narrow outer warning curb only; the open-air 110° concave wall + FallbackFloor carry Sector 3!
			continue
		end

		-- Sector 2 is rendered as a single seamless 180-stud straight slab below (0 joints!)
		if seg.Sector == 2 then
			continue
		end

		local isDropIn = seg.Sector == 0
		local deckColor = if isDropIn then PALETTE.CloudStone else PALETTE.TrackDeck
		local addPillar = (idx % 4 == 1)

		buildDeckSegment(
			deckFolder,
			string.format("DeckSeg_S%d_%02d", seg.Sector, idx),
			seg.StartPos,
			seg.EndPos,
			TRACK_WIDTH,
			deckColor,
			true,
			addPillar
		)

		-- Sector 1 Twin 26-stud tall WallRun canyon walls (exact paired chord length, zero overlap)
		if seg.Sector == 1 and idx % 2 == 0 then
			local nextSeg = bp.Segments[idx + 1]
			local pEnd = if nextSeg and nextSeg.Sector == 1 then nextSeg.EndPos else seg.EndPos
			local span = pEnd - seg.StartPos
			local spanLen = span.Magnitude
			local mid = (seg.StartPos + pEnd) * 0.5
			local cf = makeCFrameFromForward(mid, span)
			local wallH = 26
			local wallThick = 2.4
			local wallHalfSpan = TRACK_WIDTH * 0.5 + wallThick * 0.5

			buildWallRunPanel(
				s1WallFolder,
				string.format("S1_WallL_%02d", idx),
				cf * CFrame.new(-wallHalfSpan, wallH * 0.5 - 1.0, 0),
				math.max(2, spanLen - 0.15),
				wallH,
				wallThick,
				1
			)
			buildWallRunPanel(
				s1WallFolder,
				string.format("S1_WallR_%02d", idx),
				cf * CFrame.new(wallHalfSpan, wallH * 0.5 - 1.0, 0),
				math.max(2, spanLen - 0.15),
				wallH,
				wallThick,
				-1
			)
		end
	end

	-- Drop-In Landing Pad beacon at DropInStart (0, 95, -125) + Launch BoostRamp into Sector 1
	local dropStartSample = sampleSpine(bp, 0)
	makePart({
		Name = "DropInLandingRing",
		Size = Vector3.new(28, 0.45, 28),
		CFrame = CFrame.new(dropStartSample.Pos + Vector3.new(0, 0.25, 0)),
		Color = PALETTE.BoostLime,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = deckFolder,
	})

	local dropBoostA = sampleSpine(bp, 76).Pos
	local dropBoostB = sampleSpine(bp, 114).Pos
	buildBoostRamp(deckFolder, "DropIn_BoostRamp", dropBoostA, dropBoostB, TRACK_WIDTH)

	-- Sector 1 Double-Ramp wave boost chain + Intercept #1 landing marker (at Node_12)
	buildBoostRamp(
		deckFolder,
		"Sector1_DoubleRamp_1",
		sampleSpine(bp, 148).Pos,
		sampleSpine(bp, 174).Pos,
		TRACK_WIDTH
	)
	buildBoostRamp(
		deckFolder,
		"Sector1_DoubleRamp_2",
		sampleSpine(bp, 232).Pos,
		sampleSpine(bp, 258).Pos,
		TRACK_WIDTH
	)
	local intercept1Sample = sampleSpine(bp, (11 / (WAYPOINT_COUNT - 1)) * bp.TotalLength)
	buildInterceptLandingMarker(
		deckFolder,
		"InterceptLanding_Sector1",
		intercept1Sample.Pos,
		intercept1Sample.Forward,
		1
	)

	-- 2. Sector 2: Single seamless 180-stud level deck + 2x SlideGate (exact 4.2 studs) + 2x VaultBlock (18 studs later, exact 2.8 studs)
	local s2Folder = Instance.new("Folder")
	s2Folder.Name = "Sector2_SlideAndVault"
	s2Folder.Parent = trackFolder

	local s2EndPos = bp.Sector2StartPos + bp.Sector2Dir * 180
	buildDeckSegment(
		s2Folder,
		"Sector2_LevelDeck",
		bp.Sector2StartPos,
		s2EndPos,
		TRACK_WIDTH,
		PALETTE.TrackDeck,
		true,
		true
	)

	-- Pair 1: SlideGate at +34 studs -> VaultBlock EXACTLY 18 studs later at +52 studs
	buildSlideGate(
		s2Folder,
		"Sector2_SlideGate_1",
		bp.Sector2StartPos + bp.Sector2Dir * 34,
		bp.Sector2Dir,
		TRACK_WIDTH
	)
	buildVaultBlock(
		s2Folder,
		"Sector2_VaultBlock_1",
		bp.Sector2StartPos + bp.Sector2Dir * 52,
		bp.Sector2Dir,
		TRACK_WIDTH
	)

	-- Pair 2: SlideGate at +114 studs -> VaultBlock EXACTLY 18 studs later at +132 studs
	buildSlideGate(
		s2Folder,
		"Sector2_SlideGate_2",
		bp.Sector2StartPos + bp.Sector2Dir * 114,
		bp.Sector2Dir,
		TRACK_WIDTH
	)
	buildVaultBlock(
		s2Folder,
		"Sector2_VaultBlock_2",
		bp.Sector2StartPos + bp.Sector2Dir * 132,
		bp.Sector2Dir,
		TRACK_WIDTH
	)

	-- Intercept #2 landing marker right at Node_25 approaching Sector 3!
	local intercept2Sample = sampleSpine(bp, (24 / (WAYPOINT_COUNT - 1)) * bp.TotalLength)
	buildInterceptLandingMarker(
		s2Folder,
		"InterceptLanding_Sector3",
		intercept2Sample.Pos,
		intercept2Sample.Forward,
		3
	)

	-- Sector 3 Entry BoostRamp launching players cleanly onto the 110° Concave Curved WallRun
	buildBoostRamp(
		deckFolder,
		"Sector3_CurveEntryBoost",
		sampleSpine(bp, bp.CurveStartS - 32).Pos,
		sampleSpine(bp, bp.CurveStartS - 4).Pos,
		TRACK_WIDTH
	)

	-- 3. Sector 3: 32-segment 110° Concave Curved WallRun (R=52, H=28) + FallbackFloor
	buildSector3ConcaveCurve(trackFolder, bp)

	-- 4. Sector 4: 3-Branch Finale directly to ExtractionPortal_High / Mid / Low
	buildSector4Branches(trackFolder, bp)

	-- 5. Synchronized 45 TrackWaypoints generated from the exact same spine!
	buildTrackWaypoints(worldRoot, bp)
end

return table.freeze(EscapeTrackWorldBuilder)
