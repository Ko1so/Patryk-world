--!strict
-- M18: the way into a show and out of it. Many pieces close in front of the camera, the stage and the game change places
-- behind them, and the pieces open again. Everything is a pose for a camera and a share of the time, so the offline
-- preview draws the same pictures. Styles: "Glass" (the mosaic w_shards) and "Pieces" (any small model).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HatchConfig = require(Shared:WaitForChild("Config"):WaitForChild("HatchConfig"))
local HatchEase = require(script.Parent:WaitForChild("HatchEase"))
local HatchPuppet = require(script.Parent:WaitForChild("HatchPuppet"))
local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))

type Puppet = HatchTypes.Puppet
type ModelDef = HatchTypes.ModelDef
type VeilSpec = HatchTypes.VeilSpec

-- Closing: in front of the game. Opening: onto the stage. Breaking: the picture of the stage cracks and is covered.
-- Falling: the pieces drop and the game is behind them.
export type Phase = "Closing" | "Opening" | "Breaking" | "Falling"

export type View = { CF: CFrame, Fov: number, Aspect: number }

type Piece = {
	Puppet: Puppet,
	-- Name of the part in the mosaic; nil for a model of its own
	Part: string?,
	-- Place on the screen: 0.5 is the edge, X to the right, Y up
	Home: Vector3,
	Late: number,
	Axis: Vector3,
	Spin: number,
	Drift: Vector3,
	Size: number,
}

type Fields = {
	Style: string,
	_layer: HatchTypes.Layer,
	_puppets: { Puppet },
	_pieces: { Piece },
	_board: Puppet?,
	_plate: Puppet,
	_line: Puppet?,
	_count: number,
	_scratch: { [string]: CFrame },
}

local DISTANCE = 1.2
-- Nothing may come nearer to the camera than this
local NEAREST = 0.72
-- A little more than the picture, so rounding never shows an edge
local MARGIN = 1.06
local WIDE = 16 / 9
local USUAL_COUNT = 80
local MIN_COUNT, MAX_COUNT = 40, 90
-- Weak phones: the stage is drawn behind the pieces and takes nearly all meshes. Fewer pieces are bigger ones.
local SMALL_SHARE, SMALL_MIN = 0.35, 20
local AROUND = CFrame.Angles(0, math.pi, 0)
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)
local BREAK_SHARE = 0.36
-- The pieces fill the whole picture for a moment: brighter than this they would be a flash
local BRIGHTEST = 0.66

local HatchVeil = {}
HatchVeil.__index = HatchVeil

export type Veil = typeof(setmetatable({} :: Fields, HatchVeil))

HatchVeil.Seconds = table.freeze({
	Closing = HatchConfig.VeilInSeconds,
	Opening = HatchConfig.VeilOpenSeconds,
	Breaking = HatchConfig.VeilOutSeconds * BREAK_SHARE,
	Falling = HatchConfig.VeilOutSeconds * (1 - BREAK_SHARE),
}) :: { [Phase]: number }

local function colorAt(colors: { Color3 }, share: number): Color3
	local place = math.clamp(share, 0, 1) * (#colors - 1)
	local i = math.min(math.floor(place), #colors - 2)
	return colors[i + 1]:Lerp(colors[i + 2], place - i)
end

local function soften(color: Color3): Color3
	local light = color.R * 0.3 + color.G * 0.59 + color.B * 0.11
	return if light > BRIGHTEST then Color3.new():Lerp(color, BRIGHTEST / light) else color
end

local function getColors(spec: VeilSpec, palette: HatchTypes.Palette): { Color3 }
	local given = spec.Colors
	local colors: { Color3 }
	if given and #given >= 2 then
		colors = given
	elseif given and given[1] then
		colors = { given[1], given[1]:Lerp(palette.Dark, 0.3) }
	else
		colors = { palette.Cover:Lerp(palette.Light, 0.3), palette.Cover, palette.Dark }
	end
	local out: { Color3 } = {}
	for i, color in colors do
		out[i] = soften(color)
	end
	return out
end

-- nil when the style is "Fade" or its models are missing: the flat cover of HatchView does it then
function HatchVeil.New(
	layer: HatchTypes.Layer,
	spec: VeilSpec?,
	palette: HatchTypes.Palette,
	findDef: (name: string) -> ModelDef?,
	quality: number?
): Veil?
	if not spec or spec.Style == "Fade" then
		return nil
	end
	local isGlass = spec.Style == "Glass"
	local model = findDef(if isGlass then "w_shards" else (spec.Model or "fx_star"))
	if not model then
		return nil
	end
	local rng = Random.new(11)
	local colors = getColors(spec, palette)
	local puppets: { Puppet } = {}
	local function add(def: ModelDef): Puppet
		local puppet = HatchPuppet.New(def)
		puppet.Handle = layer.NewModel(def)
		table.insert(puppets, puppet)
		return puppet
	end
	local block: HatchTypes.BlockSpec =
		{ Size = Vector3.one, Color = colorAt(colors, 0.6), Material = "Neon" }
	local plateDef = HatchPuppet.BlockDef(block)
	local plate = HatchPuppet.New(plateDef)
	plate.Handle = layer.NewBlock(block, plateDef)
	table.insert(puppets, plate)

	local self: Veil = setmetatable(
		{
			Style = spec.Style,
			_layer = layer,
			_puppets = puppets,
			_pieces = {},
			_board = nil,
			_plate = plate,
			_line = nil,
			_count = 0,
			_scratch = {},
		} :: Fields,
		HatchVeil
	)
	local glow = HatchPuppet.GlowDef(model)
	if isGlass then
		local board = add(glow)
		self._board = board
		local names: { string } = {}
		for name in glow.Parts do
			table.insert(names, name)
		end
		table.sort(names)
		local far = 0.01
		for _, name in names do
			far = math.max(far, glow.Parts[name].Joint.Magnitude)
		end
		for _, name in names do
			local joint = glow.Parts[name].Joint
			-- Neighbours differ a little, so the mosaic can be read while it is closed
			local tone = rng:NextNumber(-0.16, 0.16)
			local color = colorAt(colors, 0.5 - joint.Y)
			board.PartTint[name] = if tone > 0
				then color:Lerp(palette.Light, tone)
				else color:Lerp(palette.Dark, -tone)
			table.insert(self._pieces, {
				Puppet = board,
				Part = name,
				Home = joint,
				Late = joint.Magnitude / far,
				Axis = rng:NextUnitVector(),
				Spin = rng:NextNumber(0.9, 2.2),
				Drift = Vector3.new(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 0.25), 0),
				Size = 1,
			})
		end
		local lineDef = findDef("w_line")
		if lineDef then
			local line = add(lineDef)
			line.Tint, line.TintAmount = spec.Line or palette.Light, 1
			self._line = line
		end
	else
		self._count = math.clamp(spec.Count or USUAL_COUNT, MIN_COUNT, MAX_COUNT)
		if (quality or 3) <= 1 then
			self._count = math.max(math.ceil(self._count * SMALL_SHARE), SMALL_MIN)
		end
		for _ = 1, self._count do
			local puppet = add(glow)
			puppet.TintAmount = 1
			local home = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber())
			-- They are not lit, so the ones behind are darker: that is what makes it a heap and not a wall
			puppet.Tint = soften(
				colorAt(colors, rng:NextNumber())
					:Lerp(palette.Dark, 0.5 * (1 - home.Z))
					:Lerp(palette.Light, 0.25 * home.Z)
			)
			table.insert(self._pieces, {
				Puppet = puppet,
				Part = nil,
				Home = home,
				Late = rng:NextNumber(),
				Axis = rng:NextUnitVector(),
				Spin = rng:NextNumber(1.5, 4),
				Drift = Vector3.new(rng:NextNumber(-0.5, 0.5), rng:NextNumber(-0.2, 0.4), 0),
				Size = 1 / math.max(model.Size.X, model.Size.Y, model.Size.Z),
			})
		end
	end
	return self
end

-- ------------------------------------------------------------------ glass

local function poseGlass(self: Veil, phase: Phase, alpha: number, view: View, high: number)
	local board = self._board :: Puppet
	local isTall = view.Aspect < 1
	local turn = if isTall then AROUND * UPRIGHT else AROUND
	-- One unit of the mosaic is the height of a 16:9 picture; other shapes get it as much bigger as they need
	local wide = high * view.Aspect
	local scale = if isTall then math.max(wide, high / WIDE) else math.max(high, wide / WIDE)
	board.CF = view.CF * CFrame.new(0, 0, -DISTANCE) * turn
	board.Scale = Vector3.one * scale
	board.Visible = true
	local down = turn:VectorToObjectSpace(-Vector3.yAxis)
	local side = turn:VectorToObjectSpace(Vector3.xAxis)
	local room = (DISTANCE - NEAREST) / scale

	local line = self._line
	if line then
		line.CF, line.Scale = board.CF, board.Scale
		line.Visible = phase == "Breaking" and alpha < 1
		line.Alpha = 1 - math.clamp(alpha / 0.25, 0, 1)
	end

	for _, piece in self._pieces do
		local name = piece.Part :: string
		local out = if piece.Home.Magnitude > 0.01 then piece.Home.Unit else side
		local move, angle, gone, size = Vector3.zero, 0, 0, 1
		if phase == "Closing" then
			-- They come from the edges, the middle closes last
			local mine =
				HatchEase.OutCubic(math.clamp((alpha * 1.45 - (1 - piece.Late) * 0.45), 0, 1))
			move = out * 1.2 * (1 - mine) - Vector3.zAxis * room * 0.8 * (1 - mine)
			angle = piece.Spin * (1 - mine)
			gone = 1 - math.clamp(mine * 3, 0, 1)
		elseif phase == "Opening" then
			-- Hit from behind in the middle: they fly past the viewer
			local mine = math.clamp(alpha * 1.4 - piece.Late * 0.4, 0, 1)
			local eased = HatchEase.OutQuad(mine)
			move = out * 1.1 * eased - Vector3.zAxis * room * eased + down * 0.3 * mine * mine
			angle = piece.Spin * mine * 1.3
			gone = math.clamp((mine - 0.55) / 0.45, 0, 1)
		elseif phase == "Breaking" then
			local mine = math.clamp((alpha - 0.2) / 0.8 * 1.6 - piece.Late * 0.6, 0, 1)
			gone = 1 - mine
			size = 0.96 + 0.04 * mine
		else
			local mine =
				math.clamp(alpha * 1.35 - (1 - piece.Late) * 0.18 - piece.Home.Y * 0.1, 0, 1.3)
			local fallen = mine * mine
			move = down * 1.5 * fallen
				+ side * piece.Drift.X * mine
				+ out * 0.12 * mine
				- Vector3.zAxis * room * 0.7 * math.min(mine, 1)
			angle = piece.Spin * mine
			gone = math.clamp((mine - 0.75) / 0.3, 0, 1)
		end
		board.Pose[name] = CFrame.new(move) * CFrame.fromAxisAngle(piece.Axis, angle)
		board.PartAlpha[name] = gone
		board.PartScale[name] = Vector3.one * size
	end
end

-- ------------------------------------------------------------------ pieces

local function posePieces(self: Veil, phase: Phase, alpha: number, view: View, high: number)
	local wide = high * view.Aspect
	-- As many columns as make the cells square; every piece is bigger than its cell
	local columns = math.max(math.floor(math.sqrt(self._count * view.Aspect) + 0.5), 3)
	local rows = math.ceil(self._count / columns)
	local cell = Vector2.new(wide / columns, high / rows)
	local big = math.max(cell.X, cell.Y) * 2.1
	for i, piece in self._pieces do
		local column, row = (i - 1) % columns, (i - 1) // columns
		local home = Vector3.new(
			(column + 0.5 + piece.Home.X * 0.35) * cell.X - wide / 2,
			high / 2 - (row + 0.5 + piece.Home.Y * 0.35) * cell.Y,
			0
		)
		-- A wave from the lower left to the upper right
		local wave = (column / columns + (rows - row) / rows) / 2 * 0.75 + piece.Late * 0.25
		local place, angle, size = home, piece.Spin, 1
		if phase == "Closing" or phase == "Breaking" then
			local mine = HatchEase.OutCubic(math.clamp(alpha * 1.6 - wave * 0.6, 0, 1))
			place += Vector3.new(-0.75 * wide, -0.8 * high, 0) * (1 - mine)
			angle *= 1 - mine
			size = math.clamp(mine * 2, 0, 1)
		else
			local mine = math.clamp(alpha * 1.5 - wave * 0.5, 0, 1)
			local eased = mine * mine
			place += Vector3.new(
				piece.Drift.X * wide + 0.35 * wide,
				(piece.Drift.Y + 0.55) * high,
				0
			) * eased
			angle *= mine
			size = 1 - eased * 0.9
		end
		local puppet = piece.Puppet
		local depth = DISTANCE - piece.Home.Z * (DISTANCE - NEAREST) * 0.55
		-- Nearer pieces are drawn smaller by the same share, so they cover the same cell
		local near = depth / DISTANCE
		puppet.Visible = size > 0.02
		puppet.CF = view.CF
			* CFrame.new(place.X * near, place.Y * near, -depth)
			* AROUND
			* CFrame.Angles(0, 0, piece.Late * math.pi * 2 + angle)
			* CFrame.fromAxisAngle(piece.Axis, angle * 0.35)
		puppet.Scale = Vector3.one * math.max(big * near * piece.Size * size, 0.001)
	end
end

-- ------------------------------------------------------------------ frame

-- `alpha`: share of the time of this phase. Closing and Breaking stay closed at 1.
function HatchVeil.Draw(self: Veil, phase: Phase, alpha: number, view: View)
	local high = 2 * DISTANCE * math.tan(math.rad(view.Fov) / 2) * MARGIN
	local isClosing = phase == "Closing" or phase == "Breaking"
	-- A plate behind the pieces closes the last gaps
	local plate = self._plate
	local cover = if isClosing
		then math.clamp((alpha - 0.6) / 0.35, 0, 1)
		else 1 - math.clamp(alpha / 0.3, 0, 1)
	plate.Alpha = 1 - cover
	plate.Visible = cover > 0.01
	plate.CF = view.CF * CFrame.new(0, 0, -DISTANCE - 0.25)
	plate.Scale = Vector3.new(high * math.max(view.Aspect, 1) * 1.5, high * 1.5, 0.05)
	if self._board then
		poseGlass(self, phase, alpha, view, high)
	else
		posePieces(self, phase, alpha, view, high)
	end
	for _, puppet in self._puppets do
		HatchPuppet.Solve(puppet, self._scratch)
		self._layer.Apply(puppet)
	end
	self._layer.Commit()
end

function HatchVeil.Destroy(self: Veil)
	self._layer.Destroy()
end

return HatchVeil
