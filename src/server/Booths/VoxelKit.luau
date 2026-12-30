--!strict
-- M19-24: building blocks for the voxel shop booths. Everything is a plain Part: same-coloured voxels
-- are merged into as few boxes as possible, so a booth stays around 200 parts.
--
-- Positions are seen by the customer in front of the booth: +X = right, +Y = up, +Z = away from them.
-- The model's front is its local -Z, so the customer's right is local -X; only this file knows that.

export type Paint = {
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
}

type Rect = { Symbol: string, Column: number, Row: number, Width: number, Height: number }

-- Smaller parts than this (cubic studs) cast no shadow
local SHADOW_VOLUME = 2.5
-- Half width and half depth of the boxes that together make a stepped circle, as shares of the radius
local ROUND_LARGE =
	table.freeze({ { 0.97, 0.26 }, { 0.86, 0.52 }, { 0.71, 0.71 }, { 0.52, 0.86 }, { 0.26, 0.97 } })
local ROUND_SMALL = table.freeze({ { 0.98, 0.4 }, { 0.74, 0.74 }, { 0.4, 0.98 } })

local VoxelKit = {}

function VoxelKit.Paint(hex: string, material: Enum.Material?, transparency: number?): Paint
	return { Color = Color3.fromHex(hex), Material = material, Transparency = transparency }
end

-- A new frame inside `frame`. `roll` turns counter-clockwise as the customer sees it, `pitch` leans
-- the top away from them. Degrees.
function VoxelKit.At(frame: CFrame, position: Vector3, roll: number?, pitch: number?): CFrame
	return frame
		* CFrame.new(-position.X, position.Y, position.Z)
		* CFrame.Angles(math.rad(pitch or 0), 0, 0)
		* CFrame.Angles(0, 0, -math.rad(roll or 0))
end

function VoxelKit.Block(
	parent: Instance,
	frame: CFrame,
	position: Vector3,
	size: Vector3,
	paint: Paint,
	name: string?
): Part
	local material = paint.Material or Enum.Material.SmoothPlastic
	local transparency = paint.Transparency or 0
	local part = Instance.new("Part")
	part.Name = name or "Voxel"
	part.Size = size
	part.CFrame = frame * CFrame.new(-position.X, position.Y, position.Z)
	part.Color = paint.Color
	part.Material = material
	part.Transparency = transparency
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = material == Enum.Material.SmoothPlastic
		and transparency == 0
		and size.X * size.Y * size.Z >= SHADOW_VOLUME
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- Merges equal neighbours of a drawing into rectangles. "." is empty.
local function mergeRects(rows: { string }): { Rect }
	local rects: { Rect } = {}
	local used: { { [number]: boolean } } = {}
	for index in rows do
		used[index] = {}
	end
	local function canUse(row: number, column: number, symbol: string): boolean
		return rows[row] ~= nil
			and not used[row][column]
			and string.sub(rows[row], column, column) == symbol
	end
	for row, line in rows do
		for column = 1, #line do
			local symbol = string.sub(line, column, column)
			if symbol == "." or used[row][column] then
				continue
			end
			local width = 1
			while canUse(row, column + width, symbol) do
				width += 1
			end
			local height = 1
			local fits = true
			while fits do
				for offset = 0, width - 1 do
					fits = fits and canUse(row + height, column + offset, symbol)
				end
				if fits then
					height += 1
				end
			end
			for y = row, row + height - 1 do
				for x = column, column + width - 1 do
					used[y][x] = true
				end
			end
			table.insert(rects, {
				Symbol = symbol,
				Column = column,
				Row = row,
				Width = width,
				Height = height,
			})
		end
	end
	return rects
end

-- A pixel drawing standing in `frame`, centred on it and facing the customer. `grow` widens every
-- box, which makes an outline when a second drawing is put over the first.
function VoxelKit.Sprite(
	parent: Instance,
	frame: CFrame,
	rows: { string },
	unit: number,
	depth: number,
	paints: { [string]: Paint },
	grow: number?
)
	local margin = (grow or 0) * 2
	for _, rect in mergeRects(rows) do
		local x = (rect.Column - 1 + rect.Width / 2 - #rows[1] / 2) * unit
		local y = (#rows / 2 - (rect.Row - 1) - rect.Height / 2) * unit
		VoxelKit.Block(
			parent,
			frame,
			Vector3.new(x, y, 0),
			Vector3.new(rect.Width * unit + margin, rect.Height * unit + margin, depth),
			paints[rect.Symbol]
		)
	end
end

-- A stepped circle lying in `frame`; `bottom` is the height of its underside
function VoxelKit.Disc(
	parent: Instance,
	frame: CFrame,
	radius: number,
	bottom: number,
	height: number,
	paint: Paint
)
	for _, half in if radius >= 3.5 then ROUND_LARGE else ROUND_SMALL do
		VoxelKit.Block(
			parent,
			frame,
			Vector3.new(0, bottom + height / 2, 0),
			Vector3.new(half[1] * radius * 2, height, half[2] * radius * 2),
			paint
		)
	end
end

-- A small egg standing on `position`: three boxes and a stripe
function VoxelKit.SmallEgg(
	parent: Instance,
	frame: CFrame,
	position: Vector3,
	width: number,
	paint: Paint,
	stripe: Paint?
)
	local height = width * 1.3
	local center = position + Vector3.new(0, height / 2, 0)
	VoxelKit.Block(parent, frame, center, Vector3.new(width * 0.62, height, width * 0.62), paint)
	VoxelKit.Block(
		parent,
		frame,
		center - Vector3.new(0, height * 0.06, 0),
		Vector3.new(width, height * 0.56, width),
		paint
	)
	if stripe then
		VoxelKit.Block(
			parent,
			frame,
			center - Vector3.new(0, height * 0.08, 0),
			Vector3.new(width + 0.06, height * 0.18, width + 0.06),
			stripe
		)
	end
end

function VoxelKit.Group(parent: Instance, name: string, pivot: CFrame): Model
	local model = Instance.new("Model")
	model.Name = name
	model.WorldPivot = pivot
	model.Parent = parent
	return model
end

return table.freeze(VoxelKit)
