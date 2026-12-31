--!strict
-- M18: how an egg of any model cracks and breaks. Glowing lines run over its real surface from the side of the viewer to
-- the back; at the pop w_eggshell of the World pack takes its place, stretched to its size and painted in its colours.
-- Works on a ModelDef alone, so the offline preview shows the same.

local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))

type ModelDef = HatchTypes.ModelDef
type MeshDef = HatchTypes.MeshDef
type PartDef = HatchTypes.PartDef

-- Exact distance to a mesh whose shape only the game knows; nil = guess
export type Cast = (mesh: MeshDef, from: Vector3, way: Vector3) -> number?

local SHELL = "w_eggshell"
-- From where the egg is measured, and the first crack: on the side of the viewer, a little beside the middle
local FAR = 12
local FIRST = Vector3.new(0.22, 0.16, -1).Unit
local BRANCHES, STEPS = 6, 8
local REACH = math.rad(138)
local WIDTH, DEPTH = 0.062, 0.16
local TINY = 1e-6
local PALE = Color3.new(1, 1, 1)

local HatchShell = {}

local function hitBall(from: Vector3, way: Vector3, half: Vector3): number?
	local o, d = from / half, way / half
	local a, b, c = d:Dot(d), o:Dot(d), o:Dot(o) - 1
	local root = b * b - a * c
	return if root >= 0 then (-b - math.sqrt(root)) / a else nil
end

local function hitBox(from: Vector3, way: Vector3, half: Vector3): number?
	local near: number, far: number = -math.huge, math.huge
	for axis = 1, 3 do
		local o = if axis == 1 then from.X elseif axis == 2 then from.Y else from.Z
		local d = if axis == 1 then way.X elseif axis == 2 then way.Y else way.Z
		local h = if axis == 1 then half.X elseif axis == 2 then half.Y else half.Z
		if math.abs(d) < TINY then
			if math.abs(o) > h then
				return nil
			end
			continue
		end
		local a, b = (-h - o) / d, (h - o) / d
		near = math.max(near, math.min(a, b))
		far = math.min(far, math.max(a, b))
	end
	return if near <= far then near else nil
end

-- Distance along the ray to a mesh of the def, from outside
local function hitMesh(mesh: MeshDef, from: Vector3, way: Vector3, cast: Cast?): number?
	if cast and mesh.Name == "part:Mesh" then
		local exact = cast(mesh, from, way)
		if exact then
			return exact
		end
	end
	local frame = CFrame.new(mesh.Offset) * (mesh.Turn or CFrame.identity)
	local o, d = frame:PointToObjectSpace(from), frame:VectorToObjectSpace(way)
	local half = (mesh.Size / 2):Max(Vector3.one * 0.005)
	if mesh.Name == "part:Block" or mesh.Name == "part:Wedge" then
		return hitBox(o, d, half)
	elseif mesh.Name == "part:Cylinder" then
		-- Along X: near enough as the narrower of the two
		return hitBall(o, d, half * Vector3.new(1.4, 1, 1)) and hitBox(o, d, half)
	end
	return hitBall(o, d, half)
end

local function volumeOf(mesh: MeshDef): number
	return mesh.Size.X * mesh.Size.Y * mesh.Size.Z
end

-- The first mesh that a ray meets. Nearly clear things count as air.
function HatchShell.Probe(
	meshes: { MeshDef },
	from: Vector3,
	way: Vector3,
	cast: Cast?
): (number?, MeshDef?)
	local best, found: MeshDef? = math.huge, nil
	for _, mesh in meshes do
		if (mesh.Alpha or 0) < 0.6 then
			local distance = hitMesh(mesh, from, way, cast)
			if distance and distance > 0 and distance < best then
				best, found = distance, mesh
			end
		end
	end
	return if found then best else nil, found
end

-- The egg itself without rings, wings and stars
local function getBody(egg: ModelDef): ({ MeshDef }, Vector3, Vector3)
	local most = 0
	for _, mesh in egg.Meshes do
		if (mesh.Alpha or 0) < 0.6 then
			most = math.max(most, volumeOf(mesh))
		end
	end
	local body: { MeshDef } = {}
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, mesh in egg.Meshes do
		if (mesh.Alpha or 0) < 0.6 and volumeOf(mesh) >= most * 0.4 then
			table.insert(body, mesh)
			local turn = mesh.Turn or CFrame.identity
			local x, y, z =
				turn.XVector * mesh.Size.X, turn.YVector * mesh.Size.Y, turn.ZVector * mesh.Size.Z
			local half = Vector3.new(
				math.abs(x.X) + math.abs(y.X) + math.abs(z.X),
				math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y),
				math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)
			) / 2
			low = low:Min(mesh.Offset - half)
			high = high:Max(mesh.Offset + half)
		end
	end
	if #body == 0 then
		return egg.Meshes, egg.Center, egg.Size
	end
	return body, (low + high) / 2, high - low
end

-- `angle` away from the first crack, `around` its middle
local function direction(angle: number, around: number): Vector3
	local side = FIRST:Cross(Vector3.yAxis).Unit
	local up = side:Cross(FIRST)
	return FIRST * math.cos(angle)
		+ (side * math.cos(around) + up * math.sin(around)) * math.sin(angle)
end

local function newCracks(egg: ModelDef, cast: Cast?): ModelDef
	local rng = Random.new(#egg.Meshes * 31 + 7)
	local body, middle = getBody(egg)
	local def: ModelDef =
		{ Name = "cracks", Size = egg.Size, Center = egg.Center, Parts = {}, Meshes = {} }
	local count = 0
	local function pointAt(way: Vector3): Vector3?
		local distance = HatchShell.Probe(body, middle + way * FAR, -way, cast)
		return if distance then middle + way * (FAR - distance) else nil
	end
	local function line(from: Vector3, to: Vector3, at: number, thick: number)
		local a, b = pointAt(from), pointAt(to)
		if not a or not b or (b - a).Magnitude < 0.02 then
			return
		end
		count += 1
		local name = `crack{count}`
		local center = (a + b) / 2
		-- Its broad side stands in the shell, so only a thin line looks out, however round the shell is
		local out = (from + to).Unit
		def.Parts[name] = { Joint = center, At = at }
		table.insert(def.Meshes, {
			Name = "part:Block",
			Part = name,
			Kind = "glow",
			Color = PALE,
			Size = Vector3.new(WIDTH * thick, DEPTH, (b - a).Magnitude + WIDTH * thick * 0.6),
			Offset = center - out * (DEPTH / 2 - 0.05),
			Turn = CFrame.lookAt(Vector3.zero, b - a, out).Rotation,
		})
	end
	for branch = 1, BRANCHES do
		local around = (branch - 1 + rng:NextNumber(-0.22, 0.22)) / BRANCHES * math.pi * 2
		local far = REACH * rng:NextNumber(0.72, 1)
		local last = FIRST
		local swing = if rng:NextNumber() < 0.5 then -1 else 1
		for i = 1, STEPS do
			local share = i / STEPS
			swing = -swing
			local sway = swing * rng:NextNumber(0.1, 0.27) * (1.5 - 0.8 * share)
			local way = direction(far * share, around + sway)
			-- The front is broken early, the back only at the end
			local at = 0.04 + 0.86 * (share - 1 / STEPS) ^ 1.15
			line(last, way, at, 1.35 - 0.7 * share)
			if i > 1 and i < STEPS and (i + branch) % 2 == 0 then
				local fork = direction(
					far * (share + 0.1),
					around + sway + swing * rng:NextNumber(0.3, 0.46) / math.sin(far * share + 0.2)
				)
				line(way, fork, math.min(at + 0.12, 0.92), 0.62)
			end
			last = way
		end
	end
	return def
end

local function newShards(egg: ModelDef, shell: ModelDef, light: Color3, cast: Cast?): ModelDef
	local _, middle, size = getBody(egg)
	local stretch = size / shell.Size
	local def = table.clone(shell)
	def.Name = "eggshell"
	def.Size = size
	def.Center = middle
	def.Parts, def.Meshes = {}, {}
	local colors: { [string]: Color3 } = {}
	for name, part in shell.Parts do
		local at = middle + (part.Joint - shell.Center) * stretch
		def.Parts[name] = { Joint = at, Parent = part.Parent }
		if string.sub(name, 1, 5) ~= "shard" then
			continue
		end
		local way = at - middle
		local reach = way.Magnitude * 1.3 + 0.15
		way = if way.Magnitude > 0.01 then way.Unit else Vector3.yAxis
		-- What the player sees there; pieces that float far outside are no shell
		local _, mesh = HatchShell.Probe(egg.Meshes, middle + way * reach, -way, cast)
		local color = if mesh then mesh.Color else light
		local source = mesh and mesh.Source
		if source and mesh and mesh.Name == "part:Mesh" and HatchShell.IsPainted(source) then
			-- A picture has no single colour: the light of this egg says it best
			color = light
		end
		colors[name] = color
	end
	for _, mesh in shell.Meshes do
		local own = table.clone(mesh)
		own.Size = mesh.Size * stretch
		own.Offset = middle + (mesh.Offset - shell.Center) * stretch
		own.Color = colors[mesh.Part] or mesh.Color
		table.insert(def.Meshes, own)
	end
	return def
end

-- True when a texture covers the colour of the part
function HatchShell.IsPainted(part: BasePart): boolean
	if part:FindFirstChildWhichIsA("SurfaceAppearance") then
		return true
	end
	return part:IsA("MeshPart") and part.TextureID ~= ""
end

function HatchShell.New(
	egg: ModelDef,
	world: { [string]: ModelDef }?,
	light: Color3?,
	cast: Cast?
): HatchTypes.StandIn
	local shell = world and world[SHELL]
	return {
		Cracks = newCracks(egg, cast),
		Shards = if shell then newShards(egg, shell, light or PALE, cast) else nil,
	}
end

return table.freeze(HatchShell)
