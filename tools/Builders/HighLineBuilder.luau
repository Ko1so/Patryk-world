--!strict
-- M20-01, M20-02: the fast upper routes of the escape track, one signature idea per biome. A bounce pad
-- on a hub throws the runner onto a high deck with a line of lettuces. Under it runs an unbroken lower
-- deck, so a mistake costs time and never the egg.
--
-- Works on the saved track in Studio: it only owns the "HighLine_*" folders and replaces its own work,
-- so a second run changes nothing else. It requires no other module. Slide gates and spike walls are
-- copies of the ones on the main road. EscapeTrackWorldBuilder.Build calls it last.

export type Report = { Parts: number, Lettuces: number, Routes: number }

-- All "D" values are studs from the exit edge of the route's first hub; the runner moves toward -Z
type Pad = { D: number, Rise: number }
type Deck = {
	From: number,
	To: number,
	Y: number,
	ToY: number?, -- a slope
	ToX: number?, -- turns away from the route's line, back toward the main road
	Gates: { number }?,
	Vaults: { number }?,
	Boosts: { number }?,
	Pad: Pad?, -- the last studs of the deck bounce the runner to the next one
}
type Wall = { From: number, To: number, Side: number, Y: number }
type Style = {
	Stone: Color3,
	StoneMaterial: Enum.Material,
	Paving: Color3,
	PavingMaterial: Enum.Material,
	Trim: Color3,
	TrimMaterial: Enum.Material,
	Accent: Color3,
	PierBottomY: number,
}
type Route = {
	Id: string,
	BaseZ: number,
	Line: { Vector2 }, -- (D, x): the middle of both decks
	HubPad: Pad,
	HubPadX: number?, -- beside the line, clear of the boost on the hub
	Upper: { Deck },
	Walls: { Wall }?,
	Lettuces: { Vector2 }?, -- (D, height above the hub); default: one per deck and gap
	Style: Style,
	Decorate: (parent: Instance, route: Route) -> (),
}
-- An extra obstacle on the main road, where a late biome had none
type MainBeat = { Kind: "SlideGate" | "VaultBlock", Z: number }

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local M = Enum.Material
local rgb = Color3.fromRGB
local v2 = Vector2.new
local v3 = Vector3.new

local FOLDER_PREFIX = "HighLine_"
local MAIN_ROAD_FOLDER = FOLDER_PREFIX .. "MainRoad"
local FIRST_BASE_Z = -446.9 -- exit edge of the first hub of Ancient Ruins; the next biome is 900 on
local BIOME_LENGTH = 900
local SEGMENT_LENGTH = 300

local HUB_Y = 22
local HUB_GAP = 256.2 -- hub exit to the next hub's front edge
local UPPER_WIDTH = 10
local LOWER_WIDTH = 12
local LOWER_Y = 27
local LOWER_FROM = 25
local LOWER_TO = 221
local HUB_PAD_SIZE = v3(13, 0.5, 11)
local DECK_PAD_LENGTH = 10
local WALL_HEIGHT = 17
local WALL_OFFSET = 5.6 -- a runner who leaves one wall reaches the next one on the other side
local LETTUCE_HEIGHT = 3.4
local GAP_LETTUCE_HEIGHT = 7.9

local partCount = 0

type PartProps = {
	Collide: boolean?,
	Query: boolean?,
	Transparency: number?,
	Shape: Enum.PartType?,
	Shadow: boolean?,
}

local function box(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	props: PartProps?
): Part
	local options: PartProps = props or {}
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material
	part.CanCollide = options.Collide == true
	part.CanQuery = options.Query == true
	part.CanTouch = false
	part.CastShadow = options.Shadow == true
	part.Transparency = options.Transparency or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if options.Shape then
		part.Shape = options.Shape
	end
	part.Parent = parent
	partCount += 1
	return part
end

-- A beam between two points
local function beam(
	parent: Instance,
	name: string,
	from: Vector3,
	to: Vector3,
	thickness: number,
	color: Color3,
	material: Enum.Material,
	props: PartProps?
): Part
	local size = v3(thickness, thickness, (to - from).Magnitude)
	return box(parent, name, size, CFrame.lookAt((from + to) * 0.5, to), color, material, props)
end

-------------------------------------------------------------------------------
-- Route geometry
-------------------------------------------------------------------------------

local function lineX(route: Route, d: number): number
	local line = route.Line
	for i = 1, #line - 1 do
		local a, b = line[i], line[i + 1]
		if d <= b.X then
			return a.Y + (b.Y - a.Y) * math.clamp((d - a.X) / (b.X - a.X), 0, 1)
		end
	end
	return line[#line].Y
end

local function at(route: Route, d: number, y: number): Vector3
	return v3(lineX(route, d), y, route.BaseZ - d)
end

-- Middle of the deck's top surface, looking down the deck
local function getDeckFrame(route: Route, deck: Deck): (CFrame, number)
	local from = at(route, deck.From, deck.Y)
	local to = at(route, deck.To, deck.ToY or deck.Y)
	if deck.ToX then
		to = v3(deck.ToX, to.Y, to.Z)
	end
	return CFrame.lookAt((from + to) * 0.5, to), (to - from).Magnitude
end

local function onDeck(route: Route, deck: Deck, d: number): CFrame
	local frame, length = getDeckFrame(route, deck)
	return frame * CFrame.new(0, 0, length * (0.5 - (d - deck.From) / (deck.To - deck.From)))
end

local function slab(
	parent: Instance,
	name: string,
	width: number,
	frame: CFrame,
	length: number,
	s: Style
)
	box(
		parent,
		name,
		v3(width, 2, length),
		frame * CFrame.new(0, -1, 0),
		s.Stone,
		s.StoneMaterial,
		{
			Collide = true,
			Query = true,
			Shadow = true,
		}
	)
end

local function curbs(parent: Instance, width: number, frame: CFrame, length: number, s: Style)
	for _, side in { -1, 1 } do
		box(
			parent,
			"HighLineCurb",
			v3(0.9, 1.3, length),
			frame * CFrame.new(side * (width * 0.5 + 0.35), -0.3, 0),
			s.Trim,
			s.TrimMaterial
		)
	end
end

-- The unbroken lower deck with a flush ramp at both hubs
local function lowerDeck(parent: Instance, route: Route)
	local s = route.Style
	local points = { at(route, 0, HUB_Y), at(route, LOWER_FROM, LOWER_Y) }
	for _, knot in route.Line do
		if knot.X > LOWER_FROM and knot.X < LOWER_TO then
			table.insert(points, at(route, knot.X, LOWER_Y))
		end
	end
	table.insert(points, at(route, LOWER_TO, LOWER_Y))
	table.insert(points, at(route, HUB_GAP, HUB_Y))
	for i = 1, #points - 1 do
		local from, to = points[i], points[i + 1]
		local frame, length = CFrame.lookAt((from + to) * 0.5, to), (to - from).Magnitude
		if i == 1 or i == #points - 1 then
			slab(parent, "HighLineRamp", LOWER_WIDTH, frame, length, s)
		else
			-- A little overlap closes the outer corner of a bend
			local extra = if #points > 4 then 0.8 else 0
			slab(parent, "CatchDeck", LOWER_WIDTH, frame, length + extra, s)
			curbs(parent, LOWER_WIDTH, frame, length, s)
		end
	end
end

-- Same look and tag as the boosts on the main road
local function boost(parent: Instance, cf: CFrame, width: number, length: number)
	local pad = box(
		parent,
		"BoostRamp",
		v3(width, 0.22, length),
		cf * CFrame.new(0, 0.12, 0),
		rgb(14, 24, 20),
		M.SmoothPlastic,
		{ Query = true, Transparency = 0.18 }
	)
	CollectionService:AddTag(pad, "BoostRamp")
	for i = 0, 2 do
		local tip = v3(0, 0.24, -length * 0.5 + 2 + i * (length - 3) / 3)
		for _, side in { -1, 1 } do
			local tail = tip + v3(side * width * 0.36, 0, 2.2)
			box(
				parent,
				"BoostChevron",
				v3(0.9, 0.26, (tail - tip).Magnitude + 0.3),
				cf * CFrame.lookAt((tip + tail) * 0.5, tip),
				rgb(135, 255, 115),
				M.SmoothPlastic
			)
		end
	end
end

-- cf: middle of the pad on the deck, looking where it throws
local function bouncePad(parent: Instance, cf: CFrame, size: Vector3, rise: number, s: Style)
	box(
		parent,
		"BouncePadFrame",
		size + v3(1.6, -0.1, 1.6),
		cf * CFrame.new(0, 0.05, 0),
		s.Trim,
		s.TrimMaterial
	)
	local pad = box(
		parent,
		"TrackBouncePad",
		size,
		cf * CFrame.new(0, 0.12, 0),
		s.Accent,
		M.Neon,
		{ Query = true, Transparency = 0.1 }
	)
	pad:SetAttribute("Rise", rise)
	CollectionService:AddTag(pad, "TrackBounce")
	for i = 0, 2 do
		local tip = v3(0, 0.45, -size.Z * 0.33 + i * size.Z * 0.29)
		for _, side in { -1, 1 } do
			local tail = tip + v3(side * size.X * 0.28, 0, size.Z * 0.22)
			box(
				parent,
				"BouncePadArrow",
				v3(1.1, 0.16, (tail - tip).Magnitude + 0.4),
				cf * CFrame.lookAt((tip + tail) * 0.5, tip),
				Color3.new(1, 1, 1),
				M.SmoothPlastic
			)
		end
	end
end

-- The way up: a pad between two obelisks, so it shows from the start of the hub
local function hubPad(parent: Instance, route: Route)
	local s = route.Style
	local from = at(route, route.HubPad.D, HUB_Y)
	if route.HubPadX then
		from = v3(route.HubPadX, from.Y, from.Z)
	end
	local first = route.Upper[1]
	local target = onDeck(route, first, (first.From + first.To) * 0.5).Position
	local cf = CFrame.lookAt(from, v3(target.X, from.Y, target.Z))
	bouncePad(parent, cf, HUB_PAD_SIZE, route.HubPad.Rise, s)
	for _, side in { -1, 1 } do
		local base = cf * CFrame.new(side * (HUB_PAD_SIZE.X * 0.5 + 2.2), 0, -HUB_PAD_SIZE.Z * 0.5)
		box(
			parent,
			"ObeliskFoot",
			v3(3, 1.4, 3),
			base * CFrame.new(0, 0.7, 0),
			s.Trim,
			s.TrimMaterial
		)
		box(
			parent,
			"ObeliskShaft",
			v3(2, 11, 2),
			base * CFrame.new(0, 6.9, 0),
			s.Stone,
			s.StoneMaterial,
			{ Shadow = true }
		)
		box(
			parent,
			"ObeliskGem",
			v3(1.7, 1.7, 1.7),
			base * CFrame.new(0, 13.4, 0) * CFrame.Angles(math.rad(45), 0, math.rad(35)),
			s.Accent,
			M.Glass,
			{ Transparency = 0.1 }
		)
	end
end

-------------------------------------------------------------------------------
-- Obstacles
-------------------------------------------------------------------------------

type TemplatePart = { Part: BasePart, Offset: CFrame }
type Template = { Width: number, CenterY: number, Parts: { TemplatePart } }

local TEMPLATES = {
	SlideGate = { Width = 16.9, CenterY = 6.5, Prefixes = { "SlideGate", "SlideDownArrow" } },
	VaultBlock = { Width = 14, CenterY = 1.4, Prefixes = { "Vault" } },
}
local TEMPLATE_RADIUS = 14 -- no other obstacle stands this close
-- These keep their own width when the obstacle gets narrower
local FIXED_SIZE = {
	SlideDownArrow = true,
	SlideGatePillar = true,
	SlideGateFoot = true,
	SlideGateBeacon = true,
	VaultEndPost = true,
	VaultEndBeacon = true,
}

local templates: { [string]: Template } = {}

local function hasPrefix(name: string, prefixes: { string }): boolean
	for _, prefix in prefixes do
		if string.sub(name, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

local function isOwnWork(instance: Instance, track: Instance): boolean
	local current: Instance? = instance
	while current and current ~= track do
		if string.sub(current.Name, 1, #FOLDER_PREFIX) == FOLDER_PREFIX then
			return true
		end
		current = current.Parent
	end
	return current == nil
end

local function findTemplate(track: Instance, kind: string): Template
	local spec = TEMPLATES[kind]
	for _, tagged in CollectionService:GetTagged(kind) do
		if
			tagged:IsA("BasePart")
			and tagged.Parent
			and tagged:IsDescendantOf(track)
			and not isOwnWork(tagged, track)
			and math.abs(tagged.Size.X - spec.Width) < 0.06
		then
			local parts: { TemplatePart } = {}
			for _, other in tagged.Parent:GetChildren() do
				if
					other:IsA("BasePart")
					and hasPrefix(other.Name, spec.Prefixes)
					and (other.Position - tagged.Position).Magnitude < TEMPLATE_RADIUS
				then
					table.insert(parts, {
						Part = other,
						Offset = tagged.CFrame:ToObjectSpace(other.CFrame),
					})
				end
			end
			return { Width = spec.Width, CenterY = spec.CenterY, Parts = parts }
		end
	end
	error("[HighLineBuilder] No " .. kind .. " on the main road to copy")
end

-- cf: middle of the obstacle on the deck
local function obstacle(parent: Instance, kind: string, cf: CFrame, width: number)
	local template = templates[kind]
	local scale = width / template.Width
	local center = cf * CFrame.new(0, template.CenterY, 0)
	for _, item in template.Parts do
		local copy = item.Part:Clone()
		if not FIXED_SIZE[copy.Name] then
			copy.Size = v3(copy.Size.X * scale, copy.Size.Y, copy.Size.Z)
		end
		local offset = item.Offset
		copy.CFrame = center * (offset - offset.Position + offset.Position * v3(scale, 1, 1))
		copy.Parent = parent
		partCount += 1
	end
end

-- Side: 1 = right of the runner. The wall's foot is level with the decks it joins.
local function runWall(parent: Instance, route: Route, wall: Wall)
	local s = route.Style
	local from, to = at(route, wall.From, wall.Y), at(route, wall.To, wall.Y)
	local length = (to - from).Magnitude
	local cf = CFrame.lookAt((from + to) * 0.5, to) * CFrame.new(wall.Side * WALL_OFFSET, 0, 0)
	local part = box(
		parent,
		if wall.Side < 0 then "WallRunLeft" else "WallRunRight",
		v3(2.2, WALL_HEIGHT, length),
		cf * CFrame.new(0, WALL_HEIGHT * 0.5, 0),
		s.Paving,
		s.PavingMaterial,
		{ Collide = true, Query = true, Shadow = true }
	)
	CollectionService:AddTag(part, "WallRun")
	for _, y in { 0.6, WALL_HEIGHT - 0.6 } do
		box(
			parent,
			"WallRunFrameBeam",
			v3(2.8, 1.2, length + 1.2),
			cf * CFrame.new(0, y, 0),
			s.Trim,
			s.TrimMaterial
		)
	end
	for _, side in { -1, 1 } do
		box(
			parent,
			"WallRunEndPylon",
			v3(3, WALL_HEIGHT + 2, 1.8),
			cf * CFrame.new(0, (WALL_HEIGHT + 1) * 0.5, side * (length * 0.5 + 0.5)),
			s.Trim,
			s.TrimMaterial
		)
	end
	local innerX = -wall.Side * 1.18
	local count = math.max(3, math.round(length / 12))
	for i = 1, count do
		local z = length * 0.5 - (i - 0.5) * length / count
		local tip = v3(innerX, WALL_HEIGHT * 0.5, z - 2)
		for _, up in { -1, 1 } do
			beam(
				parent,
				"WallRunArrow",
				cf * v3(innerX, WALL_HEIGHT * 0.5 + up * 3.6, z + 2),
				cf * tip,
				0.9,
				s.Accent,
				M.SmoothPlastic
			)
		end
	end
end

-------------------------------------------------------------------------------
-- Upper decks
-------------------------------------------------------------------------------

local function upperDeck(parent: Instance, route: Route, index: number)
	local s = route.Style
	local deck = route.Upper[index]
	local frame, length = getDeckFrame(route, deck)
	slab(parent, "HighLineDeck_" .. index, UPPER_WIDTH, frame, length, s)
	for _, side in { -1, 1 } do
		box(
			parent,
			"HighLineCurb",
			v3(0.9, 1.3, length),
			frame * CFrame.new(side * (UPPER_WIDTH * 0.5 + 0.35), -0.3, 0),
			s.Trim,
			s.TrimMaterial
		)
		-- A bright lip on both ends: here the jump starts, there it lands
		box(
			parent,
			"HighLineLip",
			v3(UPPER_WIDTH, 0.12, 1.2),
			frame * CFrame.new(0, 0.07, side * (length * 0.5 - 0.6)),
			s.Accent,
			M.SmoothPlastic
		)
	end
	for _, d in deck.Boosts or {} do
		boost(parent, onDeck(route, deck, d), 8, 14)
	end
	for _, d in deck.Gates or {} do
		obstacle(parent, "SlideGate", onDeck(route, deck, d), UPPER_WIDTH + 1.4)
	end
	for _, d in deck.Vaults or {} do
		obstacle(parent, "VaultBlock", onDeck(route, deck, d), UPPER_WIDTH - 0.6)
	end
	local pad, nextDeck = deck.Pad, route.Upper[index + 1]
	if pad and nextDeck then
		local cf = onDeck(route, deck, pad.D)
		local target = onDeck(route, nextDeck, (nextDeck.From + nextDeck.To) * 0.5).Position
		bouncePad(
			parent,
			CFrame.lookAt(cf.Position, v3(target.X, cf.Position.Y, target.Z)),
			v3(UPPER_WIDTH - 0.4, 0.5, DECK_PAD_LENGTH),
			pad.Rise,
			s
		)
	end
end

-- Piers carry both decks and stand outside the running width
local function pier(parent: Instance, route: Route, deck: Deck, d: number)
	local s = route.Style
	local center = at(route, d, 0)
	local topY = onDeck(route, deck, d).Position.Y
	-- A deck that turned away from the line no longer rests on its piers
	if math.abs(onDeck(route, deck, d).Position.X - center.X) > 4.5 then
		return
	end
	local reach = LOWER_WIDTH * 0.5 + 1.2
	local height = topY - 2 - s.PierBottomY
	for _, side in { -1, 1 } do
		local x = center.X + side * reach
		box(
			parent,
			"HighLinePier",
			v3(1.8, height, 4),
			CFrame.new(x, s.PierBottomY + height * 0.5, center.Z),
			s.Paving,
			s.PavingMaterial,
			{ Shadow = true }
		)
		box(
			parent,
			"HighLineCapital",
			v3(2.6, 1.2, 5),
			CFrame.new(x, topY - 2.6, center.Z),
			s.Trim,
			s.TrimMaterial
		)
	end
	for _, beamY in { LOWER_Y - 2.7, topY - 2.7 } do
		box(
			parent,
			"HighLineBeam",
			v3(reach * 2, 1.4, 3),
			CFrame.new(center.X, beamY, center.Z),
			s.Paving,
			s.PavingMaterial
		)
	end
end

local function piers(parent: Instance, route: Route)
	for _, deck in route.Upper do
		local span = deck.To - deck.From
		local count = math.max(1, math.floor(span / 22))
		for i = 1, count do
			pier(parent, route, deck, deck.From + span * (i - 0.5) / count)
		end
	end
end

local function lettuce(parent: Instance, position: Vector3, golden: boolean)
	local point = box(
		parent,
		"LettucePoint",
		v3(1, 1, 1),
		CFrame.new(position),
		Color3.new(1, 1, 1),
		M.SmoothPlastic,
		{ Transparency = 1 }
	)
	if golden then
		point:SetAttribute("Golden", true)
	end
	CollectionService:AddTag(point, "TrackLettucePoint")
end

local function isNearObstacle(deck: Deck, d: number): boolean
	for _, list in { deck.Gates or {}, deck.Vaults or {} } do
		for _, other in list do
			if math.abs(other - d) < 9 then
				return true
			end
		end
	end
	return false
end

-- The line shows the path: along the decks, over the gaps, and gold at the end
local function lettuceLine(parent: Instance, route: Route): number
	local count = 0
	local custom = route.Lettuces
	if custom then
		for _, point in custom do
			lettuce(parent, at(route, point.X, HUB_Y + point.Y), false)
			count += 1
		end
	else
		for index, deck in route.Upper do
			local d = deck.From + (deck.To - deck.From) * 0.6
			while isNearObstacle(deck, d) do
				d -= 3
			end
			lettuce(
				parent,
				(onDeck(route, deck, d) * CFrame.new(0, LETTUCE_HEIGHT, 0)).Position,
				false
			)
			count += 1
			local nextDeck = route.Upper[index + 1]
			if nextDeck and nextDeck.From - deck.To > 1 then
				local from = onDeck(route, deck, deck.To).Position
				local to = onDeck(route, nextDeck, nextDeck.From).Position
				lettuce(parent, (from + to) * 0.5 + v3(0, GAP_LETTUCE_HEIGHT, 0), false)
				count += 1
			end
		end
	end
	local last = route.Upper[#route.Upper]
	local frame = onDeck(route, last, last.To - 8)
	lettuce(parent, (frame * CFrame.new(0, LETTUCE_HEIGHT, 0)).Position, true)
	return count + 1
end

-------------------------------------------------------------------------------
-- Decoration: one signature look per biome. None of it collides.
-------------------------------------------------------------------------------

-- Calls visit with a frame on the deck every "step" studs, both sides
local function alongDecks(
	route: Route,
	step: number,
	visit: (frame: CFrame, side: number, index: number, deck: Deck) -> ()
)
	for _, deck in route.Upper do
		local frame, length = getDeckFrame(route, deck)
		local count = math.max(1, math.round(length / step))
		for i = 1, count do
			local cf = frame * CFrame.new(0, 0, length * 0.5 - (i - 0.5) * length / count)
			for _, side in { -1, 1 } do
				visit(cf, side, i, deck)
			end
		end
	end
end

-- Shallow arches along both sides of the upper deck, drawn with two slabs each
local function decorateArches(parent: Instance, route: Route)
	local s = route.Style
	for _, deck in route.Upper do
		local frame, length = getDeckFrame(route, deck)
		local count = math.max(2, math.round(length / 16))
		local step = length / count
		for i = 1, count do
			local z = length * 0.5 - (i - 0.5) * step
			for _, side in { -1, 1 } do
				for _, lean in { -1, 1 } do
					box(
						parent,
						"AqueductArch",
						v3(0.8, 1.2, step * 0.4),
						frame
							* CFrame.new(
								side * (UPPER_WIDTH * 0.5 - 0.3),
								-3.2,
								z + lean * step * 0.32
							)
							* CFrame.Angles(math.rad(lean * 32), 0, 0),
						s.Trim,
						s.TrimMaterial
					)
				end
			end
		end
	end
end

-- Air bubbles that rise past the decks, and coral under them
local function decorateBubbles(parent: Instance, route: Route)
	local s = route.Style
	alongDecks(route, 14, function(cf, side, i)
		local size = 2 + (i * 7 % 5) * 0.5
		box(
			parent,
			"Bubble",
			v3(size, size, size),
			cf * CFrame.new(side * (7.4 + i % 2), 2 + (i * 5 + side) % 7, side * 2),
			rgb(190, 244, 255),
			M.Glass,
			{ Shape = Enum.PartType.Ball, Transparency = 0.45 }
		)
		local root = cf * CFrame.new(side * 4.4, -2, side * 2.5)
		for k = -1, 1 do
			beam(
				parent,
				"HangingCoral",
				root.Position,
				(root * CFrame.new(side * 1.4, -3.4 - (i + k) % 2, k * 1.8)).Position,
				0.8,
				if side > 0 then rgb(255, 122, 148) else s.Accent,
				M.Sand
			)
		end
	end)
end

-- Steel hoops: the deck runs through a broken reactor pipe
local function decorateHoops(parent: Instance, route: Route)
	local s = route.Style
	local radius, sides = 9.4, 10
	alongDecks(route, 20, function(cf, side, i, deck)
		local d = route.BaseZ - cf.Position.Z
		if side < 0 or isNearObstacle(deck, d) then
			return
		end
		local middle = cf * CFrame.new(0, 5.4, 0)
		for k = 0, sides - 1 do
			local a, b = k / sides * math.pi * 2, (k + 1) / sides * math.pi * 2
			beam(
				parent,
				"ReactorHoop",
				middle * v3(math.cos(a) * radius, math.sin(a) * radius, 0),
				middle * v3(math.cos(b) * radius, math.sin(b) * radius, 0),
				1.1,
				if (k + i) % 2 == 0 then s.Trim else rgb(236, 190, 40),
				s.TrimMaterial
			)
		end
	end)
	for _, deck in route.Upper do
		local frame, length = getDeckFrame(route, deck)
		for _, side in { -1, 1 } do
			box(
				parent,
				"CoolantPipe",
				v3(length, 2.2, 2.2),
				frame * CFrame.new(side * 3, -3.1, 0) * CFrame.Angles(0, math.rad(90), 0),
				if side > 0 then rgb(92, 190, 74) else s.Paving,
				M.Metal,
				{ Shape = Enum.PartType.Cylinder }
			)
		end
	end
end

-- Shards that float around the decks and hang under them
local function decorateShards(parent: Instance, route: Route)
	local s = route.Style
	alongDecks(route, 12, function(cf, side, i)
		local tall = 3 + (i * 5 + side) % 4
		box(
			parent,
			"VoidShard",
			v3(1.5, tall, 1.5),
			cf
				* CFrame.new(side * (7.6 + i % 3), -1 + (i * 3) % 6, side * 2)
				* CFrame.Angles(math.rad(i * 23 % 40 - 20), math.rad(45), math.rad(side * 14)),
			if i % 2 == 0 then s.Accent else rgb(118, 62, 190),
			M.Glass,
			{ Transparency = 0.12 }
		)
		box(
			parent,
			"VoidRoot",
			v3(2.6, 5 + i % 3, 2.6),
			cf
				* CFrame.new(side * 2.8, -4.2, side * 3)
				* CFrame.Angles(math.rad(180), math.rad(45), math.rad(side * 8)),
			s.Paving,
			s.PavingMaterial
		)
	end)
end

-- Clouds carry the terraces, and a golden arch opens each one
local function decorateClouds(parent: Instance, route: Route)
	local s = route.Style
	alongDecks(route, 13, function(cf, side, i)
		for k = 0, 1 do
			local size = 6.5 + (i + k * 2) % 3
			box(
				parent,
				"TerraceCloud",
				v3(size, size, size),
				cf * CFrame.new(side * (3.6 + k * 2.2), -4.4 - k * 0.6, k * 5 - 2),
				rgb(255, 252, 250),
				M.SmoothPlastic,
				{ Shape = Enum.PartType.Ball }
			)
		end
	end)
	for _, deck in route.Upper do
		local cf = onDeck(route, deck, deck.To - 3)
		for _, side in { -1, 1 } do
			box(
				parent,
				"SkyArchColumn",
				v3(1.6, 13, 1.6),
				cf * CFrame.new(side * 6.4, 6.5, 0),
				s.Stone,
				s.StoneMaterial,
				{ Shadow = true }
			)
			beam(
				parent,
				"SkyArchRoof",
				cf * v3(side * 7.4, 13, 0),
				cf * v3(0, 16.4, 0),
				1.6,
				s.Accent,
				M.Metal
			)
		end
		box(
			parent,
			"SkyArchStar",
			v3(2.4, 2.4, 2.4),
			cf * CFrame.new(0, 18, 0) * CFrame.Angles(math.rad(45), 0, math.rad(35)),
			s.Accent,
			M.Metal
		)
	end
end

-- Horns lean out from the edge, and glowing lava rock hangs under the blade
local function decorateHorns(parent: Instance, route: Route)
	local s = route.Style
	alongDecks(route, 13, function(cf, side, i)
		local d = route.BaseZ - cf.Position.Z
		if side > 0 and d < 75 then
			return -- the main road's run wall stands here
		end
		local foot = cf * v3(side * 5.6, -1.4, 0)
		local elbow = cf * v3(side * 9, 1.4, 0)
		beam(parent, "ForgeHorn", foot, elbow, 1.8, s.Trim, s.TrimMaterial)
		beam(
			parent,
			"ForgeHornTip",
			elbow,
			cf * v3(side * 9.6, 5 + i % 2, -1.6),
			1.1,
			rgb(226, 202, 170),
			M.Limestone
		)
	end)
	for _, deck in route.Upper do
		local frame, length = getDeckFrame(route, deck)
		box(
			parent,
			"ForgeUnderside",
			v3(6.4, 1.8, length - 3),
			frame * CFrame.new(0, -2.8, 0),
			rgb(255, 96, 34),
			M.CrackedLava
		)
	end
end

-- The route runs over the back of a dinosaur: ribs arch over the deck, vertebrae sit on its edge
local function decorateBones(parent: Instance, route: Route)
	local bone, old = rgb(240, 230, 204), rgb(214, 198, 160)
	alongDecks(route, 11, function(cf, side, i, deck)
		local d = route.BaseZ - cf.Position.Z
		if not isNearObstacle(deck, d) then
			local a = cf * v3(side * 5.4, -1, 0)
			local b = cf * v3(side * 9, 5, 0.6)
			local c = cf * v3(side * 7.6, 11.5, 1.2)
			local tip = cf * v3(side * 3.2, 14.6, 1.6)
			beam(parent, "DinoRib", a, b, 1.4, bone, M.Limestone, { Shadow = true })
			beam(parent, "DinoRib", b, c, 1.2, bone, M.Limestone)
			beam(parent, "DinoRib", c, tip, 0.9, old, M.Limestone)
		end
		box(
			parent,
			"DinoVertebra",
			v3(2.4, 2, 5),
			cf * CFrame.new(side * 3, -3, 4) * CFrame.Angles(0, 0, math.rad(side * 20)),
			if i % 2 == 0 then bone else old,
			M.Limestone
		)
	end)
	-- The skull looks back from the end of the last deck, above the running line
	local last = route.Upper[#route.Upper]
	local cf = onDeck(route, last, last.To) * CFrame.new(0, 17.5, 0)
	box(parent, "DinoSkull", v3(8, 6, 8), cf, bone, M.Limestone, { Shadow = true })
	box(parent, "DinoSnout", v3(6, 3.6, 8), cf * CFrame.new(0, -0.8, 7), bone, M.Limestone)
	for _, side in { -1, 1 } do
		box(
			parent,
			"DinoEye",
			v3(2, 2, 0.5),
			cf * CFrame.new(side * 2.2, 0.9, 4.1),
			rgb(44, 34, 28),
			M.Slate
		)
		beam(
			parent,
			"DinoSkullPost",
			cf * v3(side * 3.6, -2, -1),
			cf * v3(side * 6.4, -19, -1),
			1.4,
			old,
			M.Limestone
		)
		for k = 0, 2 do
			box(
				parent,
				"DinoTooth",
				v3(0.8, 1.6, 0.8),
				cf * CFrame.new(side * 2.5, -3.2, 4.6 + k * 2.4),
				Color3.new(1, 1, 1),
				M.Limestone
			)
		end
	end
end

-- Clear ice rails, icicles under the edge and snow on the posts
local function decorateIce(parent: Instance, route: Route)
	local s = route.Style
	for _, deck in route.Upper do
		local frame, length = getDeckFrame(route, deck)
		for _, side in { -1, 1 } do
			box(
				parent,
				"IceRail",
				v3(0.7, 2.4, length),
				frame * CFrame.new(side * 5.6, 1.4, 0) * CFrame.Angles(0, 0, math.rad(-side * 16)),
				rgb(190, 238, 255),
				M.Glass,
				{ Transparency = 0.35 }
			)
		end
	end
	alongDecks(route, 9, function(cf, side, i)
		for k = 0, 1 do
			local tall = 2.4 + (i * 3 + k * 2) % 4
			box(
				parent,
				"Icicle",
				v3(1.1, tall, 1.1),
				cf * CFrame.new(side * (4.6 - k * 1.6), -2 - tall * 0.5, k * 4 - 2),
				rgb(206, 242, 255),
				M.Ice
			)
		end
		if i % 2 == 0 then
			box(
				parent,
				"SnowCap",
				v3(2.6, 1.6, 2.6),
				cf * CFrame.new(side * 6, 2.9, 0),
				s.Trim,
				M.Snow,
				{ Shape = Enum.PartType.Ball }
			)
		end
	end)
end

-- Masts, ropes and lanterns; the run walls are the sails
local function decorateMasts(parent: Instance, route: Route)
	local s = route.Style
	for _, wall in route.Walls or {} do
		local x = wall.Side * (WALL_OFFSET + 2)
		for _, d in { wall.From + 4, wall.To - 4 } do
			local foot = CFrame.new(at(route, d, wall.Y))
			box(
				parent,
				"SailMast",
				v3(1.8, WALL_HEIGHT + 16, 1.8),
				foot * CFrame.new(x, WALL_HEIGHT * 0.5, 0),
				s.Trim,
				M.Wood,
				{ Shadow = true }
			)
			box(
				parent,
				"SailLantern",
				v3(1.6, 2, 1.6),
				foot * CFrame.new(x, WALL_HEIGHT + 9.2, 0),
				s.Accent,
				M.Glass,
				{ Transparency = 0.1 }
			)
		end
		beam(
			parent,
			"SailYard",
			at(route, wall.From, wall.Y + WALL_HEIGHT + 2) + v3(x, 0, 0),
			at(route, wall.To, wall.Y + WALL_HEIGHT + 2) + v3(x, 0, 0),
			1.2,
			s.Trim,
			M.Wood
		)
	end
	alongDecks(route, 12, function(cf, side, i)
		box(
			parent,
			"PierPost",
			v3(1.1, 4.4, 1.1),
			cf * CFrame.new(side * 6.2, 1, 0),
			s.Trim,
			M.Wood
		)
		if i % 2 == 0 then
			box(
				parent,
				"HangingBarrel",
				v3(3.4, 2.8, 2.8),
				cf * CFrame.new(side * 3, -4.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
				rgb(142, 96, 58),
				M.WoodPlanks,
				{ Shape = Enum.PartType.Cylinder }
			)
		end
	end)
end

local FLAG_COLORS = {
	rgb(255, 92, 84),
	rgb(255, 176, 56),
	rgb(255, 226, 84),
	rgb(108, 214, 98),
	rgb(82, 178, 255),
	rgb(186, 116, 255),
}

-- A harvest fair: hay, pumpkins and rows of coloured flags above the runner
local function decorateFair(parent: Instance, route: Route)
	local s = route.Style
	local flag = 0
	alongDecks(route, 16, function(cf, side, i, deck)
		local d = route.BaseZ - cf.Position.Z
		if isNearObstacle(deck, d) then
			return
		end
		local top = cf * v3(side * 6.4, 12.5, 0)
		beam(parent, "FairPole", cf * v3(side * 6.4, -1, 0), top, 0.9, s.Trim, M.Wood)
		beam(parent, "FairRope", top, cf * v3(0, 11.2, 0), 0.25, s.Trim, M.Fabric)
		for k = 1, 2 do
			flag += 1
			box(
				parent,
				"FairFlag",
				v3(1.7, 2, 0.2),
				cf * CFrame.new(side * (k * 2.4 - 0.9), 10.4 + k * 0.4, 0),
				FLAG_COLORS[flag % #FLAG_COLORS + 1],
				M.Fabric
			)
		end
		if i % 2 == 0 then
			box(
				parent,
				"FairPumpkin",
				v3(3, 3, 3),
				cf * CFrame.new(side * 6.6, 1, 6),
				rgb(255, 134, 36),
				M.SmoothPlastic,
				{ Shape = Enum.PartType.Ball }
			)
		else
			box(
				parent,
				"FairHay",
				v3(2.4, 2.4, 4),
				cf * CFrame.new(side * 6.8, 0, 6),
				rgb(232, 194, 92),
				M.Fabric
			)
		end
	end)
end

-------------------------------------------------------------------------------
-- The routes. Between two decks: a base-speed jump at zone 1 clears 25 studs. A bounce to a deck
-- 18 studs up lands 50-68 studs away, and one of 16 studs between decks lands 45-62 away.
-------------------------------------------------------------------------------

local function baseZ(biome: number): number
	return FIRST_BASE_Z - (biome - 1) * BIOME_LENGTH
end

local ROUTES: { Route } = {
	{
		-- Aqueduct: long decks, two gaps
		Id = "AncientRuins",
		BaseZ = baseZ(1),
		Line = { v2(0, 33), v2(257, 33) },
		HubPad = { D = -18.9, Rise = 27 },
		Upper = {
			{ From = 11, To = 83, Y = 40, Boosts = { 65 } },
			{ From = 103, To = 155, Y = 40, Boosts = { 137 } },
			-- Every last deck turns over the main road, so the drop at its end lands on hub 2's racing line
			{ From = 177, To = 229, Y = 40, ToX = 20, Boosts = { 203 } },
		},
		Lettuces = {
			v2(45, 21.4),
			v2(77, 21.4),
			v2(93, 25.9),
			v2(113, 21.4),
			v2(147, 21.4),
			v2(166, 25.9),
			v2(187, 21.4),
		},
		Style = {
			Stone = rgb(204, 188, 152),
			StoneMaterial = M.Sandstone,
			Paving = rgb(168, 166, 146),
			PavingMaterial = M.Cobblestone,
			Trim = rgb(224, 208, 170),
			TrimMaterial = M.Limestone,
			Accent = rgb(82, 238, 224),
			PierBottomY = -6,
		},
		Decorate = decorateArches,
	},
	{
		-- Bubble hop: every island ends in a pad
		Id = "DeepWaters",
		BaseZ = baseZ(2),
		Line = { v2(0, 15), v2(90, 15), v2(204, 37), v2(257, 37) },
		HubPad = { D = -18.9, Rise = 27 },
		Upper = {
			{ From = 12, To = 64, Y = 40, Pad = { D = 58, Rise = 16 } },
			{ From = 90, To = 138, Y = 44, Pad = { D = 132, Rise = 16 } },
			{ From = 166, To = 232, Y = 40, ToX = 26, Boosts = { 212 } },
		},
		Style = {
			Stone = rgb(86, 170, 196),
			StoneMaterial = M.Cobblestone,
			Paving = rgb(58, 132, 170),
			PavingMaterial = M.Cobblestone,
			Trim = rgb(226, 216, 188),
			TrimMaterial = M.Sand,
			Accent = rgb(64, 236, 255),
			PierBottomY = -34,
		},
		Decorate = decorateBubbles,
	},
	{
		-- Reactor pipe: slide, jump, slide, slide
		Id = "NuclearWasteland",
		BaseZ = baseZ(3),
		Line = { v2(0, 26), v2(90, 24), v2(205, 4), v2(257, -3) },
		HubPad = { D = -18.9, Rise = 27 },
		Upper = {
			{ From = 12, To = 96, Y = 40, Gates = { 78 } },
			{ From = 116, To = 232, Y = 40, ToX = -8, Gates = { 162, 216 }, Boosts = { 188 } },
		},
		Style = {
			Stone = rgb(112, 120, 126),
			StoneMaterial = M.Concrete,
			Paving = rgb(86, 92, 96),
			PavingMaterial = M.Metal,
			Trim = rgb(66, 74, 82),
			TrimMaterial = M.DiamondPlate,
			Accent = rgb(112, 255, 84),
			PierBottomY = -34,
		},
		Decorate = decorateHoops,
	},
	{
		-- Void walls: right, left, deck, right
		Id = "ShadowRealm",
		BaseZ = baseZ(4),
		Line = { v2(0, -13), v2(40, -15), v2(90, -21), v2(180, -35), v2(215, -35), v2(257, -28) },
		HubPad = { D = -18.9, Rise = 27 },
		Upper = {
			{ From = 12, To = 60, Y = 40 },
			{ From = 134, To = 172, Y = 40, Boosts = { 160 } },
			{ From = 206, To = 234, Y = 40, ToX = -24 },
		},
		Walls = {
			{ From = 55, To = 97, Side = 1, Y = 40 },
			{ From = 94, To = 139, Side = -1, Y = 40 },
			{ From = 167, To = 211, Side = 1, Y = 40 },
		},
		Style = {
			Stone = rgb(74, 58, 106),
			StoneMaterial = M.Slate,
			Paving = rgb(58, 44, 88),
			PavingMaterial = M.Slate,
			Trim = rgb(150, 104, 214),
			TrimMaterial = M.Marble,
			Accent = rgb(206, 112, 255),
			PierBottomY = -34,
		},
		Decorate = decorateShards,
	},
	{
		-- Cloud terraces: one giant bounce, then long jumps down
		Id = "MythicalParadise",
		BaseZ = baseZ(5),
		Line = { v2(0, 30), v2(160, 30), v2(240, 41), v2(257, 41) },
		HubPad = { D = -18.9, Rise = 50 },
		HubPadX = 33,
		Upper = {
			{ From = 28, To = 84, Y = 62 },
			{ From = 108, To = 172, Y = 54, Boosts = { 156 } },
			{ From = 196, To = 238, Y = 46, ToX = 32 },
		},
		Style = {
			Stone = rgb(246, 242, 234),
			StoneMaterial = M.Marble,
			Paving = rgb(234, 214, 152),
			PavingMaterial = M.Marble,
			Trim = rgb(255, 214, 96),
			TrimMaterial = M.Metal,
			Accent = rgb(255, 170, 214),
			PierBottomY = -34,
		},
		Decorate = decorateClouds,
	},
	{
		-- The forge: one unbroken blade with a jump-slide-jump rhythm
		Id = "Hell",
		BaseZ = baseZ(6),
		-- Starts far out: the main road's run wall would catch a runner within 10 studs
		Line = { v2(0, -40), v2(75, -40), v2(130, -20), v2(178, -7), v2(257, -7) },
		HubPad = { D = -18.9, Rise = 27 },
		Upper = {
			{ From = 12, To = 76, Y = 40 },
			{ From = 76, To = 130, Y = 40, Vaults = { 94 } },
			{ From = 130, To = 180, Y = 40, Gates = { 142 } },
			{ From = 180, To = 238, Y = 40, ToX = 4, Vaults = { 192 }, Boosts = { 222 } },
		},
		Style = {
			Stone = rgb(92, 72, 74),
			StoneMaterial = M.Slate,
			Paving = rgb(78, 44, 44),
			PavingMaterial = M.Basalt,
			Trim = rgb(58, 36, 40),
			TrimMaterial = M.Basalt,
			Accent = rgb(255, 128, 48),
			PierBottomY = -34,
		},
		Decorate = decorateHorns,
	},
	{
		-- Dinosaur's back: three rising humps, each ends in a jump
		Id = "PrehistoricForest",
		BaseZ = baseZ(7),
		Line = { v2(0, 24), v2(50, 31), v2(75, 31), v2(160, 14), v2(205, 4), v2(257, 3) },
		HubPad = { D = -18.9, Rise = 27 },
		Upper = {
			{ From = 12, To = 72, Y = 38, ToY = 45 },
			{ From = 94, To = 150, Y = 38, ToY = 45, Boosts = { 136 } },
			{ From = 174, To = 232, Y = 38, ToY = 45, ToX = -8, Boosts = { 216 } },
		},
		Style = {
			Stone = rgb(124, 186, 82),
			StoneMaterial = M.Grass,
			Paving = rgb(122, 84, 54),
			PavingMaterial = M.Wood,
			Trim = rgb(236, 224, 196),
			TrimMaterial = M.Limestone,
			Accent = rgb(156, 255, 96),
			PierBottomY = -34,
		},
		Decorate = decorateBones,
	},
	{
		-- Ice slide: the highest start and one long run downhill, the fastest part of the track
		Id = "Winter",
		BaseZ = baseZ(8),
		Line = { v2(0, 38), v2(20, 37), v2(170, 10), v2(257, 10) },
		HubPad = { D = -18.9, Rise = 46 },
		Upper = {
			{ From = 26, To = 152, Y = 58, ToY = 43, Boosts = { 74, 98, 142 }, Gates = { 118 } },
			{ From = 176, To = 236, Y = 38, ToY = 34, ToX = 4, Boosts = { 212 } },
		},
		Style = {
			Stone = rgb(196, 230, 248),
			StoneMaterial = M.Ice,
			Paving = rgb(142, 174, 206),
			PavingMaterial = M.Glacier,
			Trim = rgb(246, 250, 255),
			TrimMaterial = M.Snow,
			Accent = rgb(96, 206, 255),
			PierBottomY = -34,
		},
		Decorate = decorateIce,
	},
	{
		-- Ghost ship: sail, barrel bounce, and a last sail straight to the hub
		Id = "PhantomHarbor",
		BaseZ = baseZ(9),
		Line = { v2(0, 27), v2(150, 27), v2(216, 37), v2(257, 37) },
		HubPad = { D = -18.9, Rise = 27 },
		HubPadX = 36.5,
		Upper = {
			{ From = 12, To = 58, Y = 40 },
			{ From = 96, To = 136, Y = 40, Pad = { D = 130, Rise = 16 } },
			{ From = 162, To = 200, Y = 44, Boosts = { 188 } },
		},
		Walls = {
			{ From = 53, To = 101, Side = 1, Y = 40 },
			{ From = 195, To = 238, Side = -1, Y = 44 },
		},
		Style = {
			Stone = rgb(126, 108, 88),
			StoneMaterial = M.WoodPlanks,
			Paving = rgb(214, 222, 210),
			PavingMaterial = M.Fabric,
			Trim = rgb(74, 62, 54),
			TrimMaterial = M.Wood,
			Accent = rgb(84, 255, 190),
			PierBottomY = -34,
		},
		Decorate = decorateMasts,
	},
	{
		-- The fair, part one: slide, jump and bounce in one line
		Id = "HarvestFields",
		BaseZ = baseZ(10),
		Line = { v2(0, -37), v2(40, -36), v2(180, -13), v2(230, -5), v2(257, -3) },
		HubPad = { D = -18.9, Rise = 27 },
		HubPadX = -38.5,
		Upper = {
			{ From = 12, To = 90, Y = 40, Gates = { 74 } },
			{ From = 110, To = 160, Y = 40, Pad = { D = 154, Rise = 16 } },
			{ From = 188, To = 236, Y = 44, ToX = -8, Boosts = { 216 } },
		},
		Style = {
			Stone = rgb(224, 176, 96),
			StoneMaterial = M.WoodPlanks,
			Paving = rgb(176, 66, 50),
			PavingMaterial = M.WoodPlanks,
			Trim = rgb(250, 240, 220),
			TrimMaterial = M.Wood,
			Accent = rgb(255, 196, 64),
			PierBottomY = -34,
		},
		Decorate = decorateFair,
	},
	{
		-- The fair, part two: the last 300 studs. Highest bounce, a run wall and the long drop to the end
		Id = "HarvestFinale",
		BaseZ = baseZ(10) - SEGMENT_LENGTH,
		Line = { v2(0, 10), v2(40, 8), v2(76, 4), v2(130, 4), v2(160, 7), v2(210, 16), v2(257, 16) },
		HubPad = { D = -18.9, Rise = 46 },
		HubPadX = -10.5,
		Upper = {
			{ From = 26, To = 82, Y = 58, Boosts = { 70 } },
			{ From = 120, To = 164, Y = 58, Boosts = { 150 } },
			{ From = 188, To = 238, Y = 48, ToX = 6, Boosts = { 222 } },
		},
		Walls = { { From = 77, To = 125, Side = 1, Y = 58 } },
		Style = {
			Stone = rgb(255, 214, 112),
			StoneMaterial = M.WoodPlanks,
			Paving = rgb(176, 66, 50),
			PavingMaterial = M.WoodPlanks,
			Trim = rgb(250, 240, 220),
			TrimMaterial = M.Wood,
			Accent = rgb(255, 120, 200),
			PierBottomY = -34,
		},
		Decorate = decorateFair,
	},
}

-- The middle of the last four biomes had no fixed obstacle on the main road. About 40 studs from
-- every TrackHazardPoint.
local MAIN_BEATS: { MainBeat } = {
	{ Kind = "VaultBlock", Z = -5922 },
	{ Kind = "SlideGate", Z = -6012 },
	{ Kind = "SlideGate", Z = -6819 },
	{ Kind = "VaultBlock", Z = -6903 },
	{ Kind = "SlideGate", Z = -7880 },
	{ Kind = "VaultBlock", Z = -8616 },
	{ Kind = "SlideGate", Z = -8694 },
	{ Kind = "VaultBlock", Z = -8778 },
}

-------------------------------------------------------------------------------
-- Build
-------------------------------------------------------------------------------

local function buildRoute(track: Instance, route: Route): number
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_PREFIX .. route.Id
	folder.Parent = track

	hubPad(folder, route)
	lowerDeck(folder, route)
	-- Speed on both decks: the upper one is clearly faster
	local boostD = 123
	local ahead = at(route, boostD + 5, LOWER_Y)
	boost(folder, CFrame.lookAt(at(route, boostD, LOWER_Y), ahead), 9, 16)
	for index in route.Upper do
		upperDeck(folder, route, index)
	end
	for _, wall in route.Walls or {} do
		runWall(folder, route, wall)
	end
	piers(folder, route)
	route.Decorate(folder, route)
	return lettuceLine(folder, route)
end

-- The road under a point, found from the hares' waypoints and a ray
local function findRoad(track: Instance, z: number): CFrame?
	local world = track.Parent
	local waypoints = if world then world:FindFirstChild("TrackWaypoints") else nil
	if not waypoints then
		return nil
	end
	local nearest: BasePart? = nil
	local nearestDistance = math.huge
	for _, node in waypoints:GetChildren() do
		if node:IsA("BasePart") and math.abs(node.Position.Z - z) < nearestDistance then
			nearest = node
			nearestDistance = math.abs(node.Position.Z - z)
		end
	end
	if not nearest then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { track }
	params.RespectCanCollide = true
	local origin = v3(nearest.Position.X, nearest.Position.Y + 6, z)
	local hit = Workspace:Raycast(origin, v3(0, -30, 0), params)
	if not hit or not hit.Instance:IsA("BasePart") then
		return nil
	end
	local road = hit.Instance
	local surface = road.CFrame * CFrame.new(0, road.Size.Y * 0.5, 0)
	local along = (z - surface.Position.Z) / surface.LookVector.Z
	return surface * CFrame.new(0, 0, -along)
end

local function buildMainBeats(track: Instance)
	local folder = Instance.new("Folder")
	folder.Name = MAIN_ROAD_FOLDER
	folder.Parent = track
	for _, beat in MAIN_BEATS do
		local road = findRoad(track, beat.Z)
		if road then
			obstacle(folder, beat.Kind, road, TEMPLATES[beat.Kind].Width)
		else
			warn(string.format("[HighLineBuilder] No road at z %d for %s", beat.Z, beat.Kind))
		end
	end
end

local HighLineBuilder = {}

-- track: Workspace.World.EscapeTrack
function HighLineBuilder.Run(track: Instance): Report
	for _, child in track:GetChildren() do
		if string.sub(child.Name, 1, #FOLDER_PREFIX) == FOLDER_PREFIX then
			child:Destroy()
		end
	end
	partCount = 0
	templates = {
		SlideGate = findTemplate(track, "SlideGate"),
		VaultBlock = findTemplate(track, "VaultBlock"),
	}
	local lettuces = 0
	for _, route in ROUTES do
		lettuces += buildRoute(track, route)
	end
	buildMainBeats(track)
	table.clear(templates)
	return { Parts = partCount, Lettuces = lettuces, Routes = #ROUTES }
end

return table.freeze(HighLineBuilder)
