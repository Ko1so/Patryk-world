--!strict
-- M20-01: the fast upper routes of the escape track. A bounce pad on a hub throws the runner onto a
-- short high deck with gaps, boosts and a line of lettuces. Under it runs an unbroken lower deck, so a
-- missed jump costs time and never the egg.
--
-- Works on the saved track in Studio: it only owns the "HighLine_*" folders and replaces its own work,
-- so a second run changes nothing else. It requires no other module, so its text can be pasted into
-- loadstring. EscapeTrackWorldBuilder.Build calls it last.

export type Report = { Parts: number, Lettuces: number }

-- ToX: the deck turns toward this x on the way
type Deck = { From: number, To: number, ToX: number? }

local CollectionService = game:GetService("CollectionService")

local M = Enum.Material
local rgb = Color3.fromRGB
local v3 = Vector3.new

local FOLDER_PREFIX = "HighLine_"

-- Ancient Ruins, between hub 1 (z -425) and hub 2 (z -725): the empty air between the main road and
-- the east side route. All z values are world positions; the runner moves toward -Z.
local RUINS = {
	Id = "AncientRuins",
	X = 33,
	HubY = 22,
	PadZ = -428,
	PadSize = v3(13, 0.5, 11),
	Rise = 27, -- 9 studs above the upper deck: lands at 60-82 studs/s with room to spare
	UpperY = 40,
	UpperWidth = 10,
	-- 20 and 22 stud gaps: a base-speed jump at zone 1 clears 25
	-- The last deck turns over the main road, so the drop at its end lands on the racing line of hub 2
	Upper = {
		{ From = -458, To = -530 },
		{ From = -550, To = -602 },
		{ From = -624, To = -676, ToX = 20 },
	} :: { Deck },
	LowerY = 27,
	LowerWidth = 12,
	LowerFrom = -472,
	LowerTo = -668,
	HubExitZ = -446.9, -- back edge of hub 1
	HubEntryZ = -703.1, -- front edge of hub 2
	PierBottomY = -6,
	Stone = rgb(204, 188, 152),
	StoneMaterial = M.Sandstone,
	Paving = rgb(168, 166, 146),
	PavingMaterial = M.Cobblestone,
	Trim = rgb(224, 208, 170),
	TrimMaterial = M.Limestone,
	Accent = rgb(82, 238, 224),
}

type Theme = typeof(RUINS)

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

-- Middle of the deck's top surface, looking down the deck
local function getDeckFrame(x: number, topY: number, span: Deck): (CFrame, number)
	local from, to = v3(x, topY, span.From), v3(span.ToX or x, topY, span.To)
	return CFrame.lookAt((from + to) * 0.5, to), (to - from).Magnitude
end

local function deck(
	parent: Instance,
	name: string,
	x: number,
	topY: number,
	width: number,
	span: Deck,
	t: Theme
)
	local frame, length = getDeckFrame(x, topY, span)
	local cf = frame * CFrame.new(0, -1, 0)
	box(parent, name, v3(width, 2, length), cf, t.Stone, t.StoneMaterial, {
		Collide = true,
		Query = true,
		Shadow = true,
	})
	for _, side in { -1, 1 } do
		box(
			parent,
			"HighLineCurb",
			v3(0.9, 1.3, length),
			cf * CFrame.new(side * (width * 0.5 + 0.35), 0.7, 0),
			t.Trim,
			t.TrimMaterial
		)
	end
end

-- Flush ramp between two heights, as one tilted slab
local function ramp(parent: Instance, x: number, width: number, a: Vector2, b: Vector2, t: Theme)
	-- a and b are (z, topY)
	local from, to = v3(x, a.Y, a.X), v3(x, b.Y, b.X)
	local cf = CFrame.lookAt((from + to) * 0.5, to) * CFrame.new(0, -1, 0)
	box(parent, "HighLineRamp", v3(width, 2, (to - from).Magnitude), cf, t.Stone, t.StoneMaterial, {
		Collide = true,
		Query = true,
		Shadow = true,
	})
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

local function bouncePad(parent: Instance, t: Theme)
	local cf = CFrame.new(t.X, t.HubY, t.PadZ)
	box(
		parent,
		"BouncePadFrame",
		t.PadSize + v3(1.6, -0.1, 1.6),
		cf * CFrame.new(0, 0.05, 0),
		t.Trim,
		t.TrimMaterial
	)
	local pad = box(
		parent,
		"TrackBouncePad",
		t.PadSize,
		cf * CFrame.new(0, 0.12, 0),
		t.Accent,
		M.Neon,
		{ Query = true, Transparency = 0.1 }
	)
	pad:SetAttribute("Rise", t.Rise)
	CollectionService:AddTag(pad, "TrackBounce")
	for i = 0, 2 do
		local tip = v3(0, 0.45, -3.6 + i * 3.2)
		for _, side in { -1, 1 } do
			local tail = tip + v3(side * 3.6, 0, 2.4)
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
	-- Two obelisks frame the pad, so the way up shows from the start of the hub
	for _, side in { -1, 1 } do
		local base = cf * CFrame.new(side * (t.PadSize.X * 0.5 + 2.2), 0, -t.PadSize.Z * 0.5)
		box(
			parent,
			"ObeliskFoot",
			v3(3, 1.4, 3),
			base * CFrame.new(0, 0.7, 0),
			t.Trim,
			t.TrimMaterial
		)
		box(
			parent,
			"ObeliskShaft",
			v3(2, 11, 2),
			base * CFrame.new(0, 6.9, 0),
			t.Stone,
			t.StoneMaterial,
			{ Shadow = true }
		)
		box(
			parent,
			"ObeliskGem",
			v3(1.7, 1.7, 1.7),
			base * CFrame.new(0, 13.4, 0) * CFrame.Angles(math.rad(45), 0, math.rad(35)),
			t.Accent,
			M.Glass,
			{ Transparency = 0.1 }
		)
	end
end

-- Roman piers: they carry both decks and stand outside the running width
local function pier(parent: Instance, z: number, topY: number, t: Theme)
	local reach = t.LowerWidth * 0.5 + 1.2
	local height = topY - 2 - t.PierBottomY
	for _, side in { -1, 1 } do
		local x = t.X + side * reach
		box(
			parent,
			"AqueductPier",
			v3(1.8, height, 4),
			CFrame.new(x, t.PierBottomY + height * 0.5, z),
			t.Paving,
			t.PavingMaterial,
			{ Shadow = true }
		)
		box(
			parent,
			"AqueductCapital",
			v3(2.6, 1.2, 5),
			CFrame.new(x, topY - 2.6, z),
			t.Trim,
			t.TrimMaterial
		)
	end
	for _, beamY in { t.LowerY - 2.7, topY - 2.7 } do
		box(
			parent,
			"AqueductBeam",
			v3(reach * 2, 1.4, 3),
			CFrame.new(t.X, beamY, z),
			t.Paving,
			t.PavingMaterial
		)
	end
end

-- Shallow arches along both sides of the upper deck, drawn with three slabs each
local function archRow(parent: Instance, span: Deck, t: Theme)
	local frame, length = getDeckFrame(t.X, t.UpperY, span)
	local count = math.max(2, math.round(length / 16))
	local step = length / count
	for i = 1, count do
		local z = length * 0.5 - (i - 0.5) * step
		for _, side in { -1, 1 } do
			local x = side * (t.UpperWidth * 0.5 - 0.3)
			for _, lean in { -1, 1 } do
				box(
					parent,
					"AqueductArch",
					v3(0.8, 1.2, step * 0.4),
					frame
						* CFrame.new(x, -3.2, z + lean * step * 0.32)
						* CFrame.Angles(math.rad(lean * 32), 0, 0),
					t.Trim,
					t.TrimMaterial
				)
			end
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

local function buildRuins(track: Instance): number
	local t = RUINS
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_PREFIX .. t.Id
	folder.Parent = track

	bouncePad(folder, t)
	for index, span in t.Upper do
		deck(folder, "HighLineDeck_" .. index, t.X, t.UpperY, t.UpperWidth, span, t)
		archRow(folder, span, t)
		-- A bright lip on both ends: here the jump starts, there it lands
		local frame, length = getDeckFrame(t.X, t.UpperY, span)
		for _, side in { -1, 1 } do
			box(
				folder,
				"HighLineLip",
				v3(t.UpperWidth, 0.12, 1.2),
				frame * CFrame.new(0, 0.07, side * (length * 0.5 - 0.6)),
				t.Accent,
				M.SmoothPlastic
			)
		end
	end

	deck(
		folder,
		"CatchDeck",
		t.X,
		t.LowerY,
		t.LowerWidth,
		{ From = t.LowerFrom, To = t.LowerTo },
		t
	)
	ramp(
		folder,
		t.X,
		t.LowerWidth,
		Vector2.new(t.HubExitZ, t.HubY),
		Vector2.new(t.LowerFrom, t.LowerY),
		t
	)
	ramp(
		folder,
		t.X,
		t.LowerWidth,
		Vector2.new(t.LowerTo, t.LowerY),
		Vector2.new(t.HubEntryZ, t.HubY),
		t
	)

	for _, z in { -470, -500, -526, -554, -578, -598, -628, -640 } do
		pier(folder, z, t.UpperY, t)
	end

	-- Speed on both decks: the upper one is clearly faster
	boost(folder, CFrame.new(t.X, t.UpperY, -512), 8, 14)
	boost(folder, CFrame.new(t.X, t.UpperY, -584), 8, 14)
	local lastFrame, lastLength = getDeckFrame(t.X, t.UpperY, t.Upper[#t.Upper])
	boost(folder, lastFrame, 8, 14)
	boost(folder, CFrame.new(t.X, t.LowerY, -570), 9, 16)

	-- The line shows the path: along the deck, over both gaps, and gold at the end
	local y = t.UpperY + 3.4
	local count = 0
	for _, point in
		{
			v3(t.X, y, -492),
			v3(t.X, y, -524),
			v3(t.X, y + 4.5, -540),
			v3(t.X, y, -560),
			v3(t.X, y, -594),
			v3(t.X, y + 4.5, -613),
			v3(t.X, y, -634),
		}
	do
		lettuce(folder, point, false)
		count += 1
	end
	lettuce(folder, (lastFrame * CFrame.new(0, 3.4, 8 - lastLength * 0.5)).Position, true)
	return count + 1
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
	local lettuces = buildRuins(track)
	return { Parts = partCount, Lettuces = lettuces }
end

return table.freeze(HighLineBuilder)
