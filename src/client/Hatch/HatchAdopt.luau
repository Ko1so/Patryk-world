--!strict
-- M18: turns any egg or pet model into a ModelDef that a show can move, whatever it is built from: Parts, MeshParts,
-- unions, SpecialMeshes. Only measures; the stage copies the parts (MeshDef.Source) and never touches the model itself.
-- The model has to stand upright with its front to -Z. The names of its parts decide what can move by itself, see
-- docs/HATCH_MODELS.md.

local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))

type ModelDef = HatchTypes.ModelDef
type MeshDef = HatchTypes.MeshDef
type PartDef = HatchTypes.PartDef

type Item = {
	Source: BasePart,
	Shape: string,
	CF: CFrame,
	Size: Vector3,
	-- Half of the box around it along the axes of the model
	Half: Vector3,
	Alpha: number,
	Group: string,
}
type Box = { Low: Vector3, High: Vector3 }

-- What every show expects of an egg
local EGG_SIZE = Vector3.new(3.6, 3.9, 3)
-- Rings and wings may stick out this much when the shell would get too small otherwise
local EGG_OVERHANG = 1.2
local EGG_BODY_WIDTH = 2.35
local MAX_PARTS = 120
-- Invisible cores, hitboxes and name tag holders
local CLEAR = 0.97
local ONE = Vector3.one

local EYES = { eye = true, eyes = true, pupil = true, pupils = true, iris = true }
local HEAD: { [string]: boolean } = {}
for _, word in
	string.split(
		"head face nose snout muzzle mouth beak cheek whisker whiskers tongue teeth tooth brow eyebrow eyelid lash "
			.. "horn horns antler antlers hat cap crown tiara hair mane bangs beard mustache mask visor shades glasses "
			.. "sunglasses goggles headset headphones halo bow",
		" "
	)
do
	HEAD[word] = true
end
local LIMBS: { [string]: string } = {
	ear = "ear",
	ears = "ear",
	wing = "wing",
	wings = "wing",
	arm = "arm",
	hand = "arm",
	flipper = "arm",
	fin = "wing",
	leg = "leg",
	foot = "leg",
	feet = "leg",
	paw = "leg",
	boot = "leg",
	shoe = "leg",
}
local TAIL = { tail = true, tails = true }

local HatchAdopt = {}

-- "EarInnerL" -> { "ear", "inner", "l" }
local function getWords(name: string): { string }
	local spaced = string.gsub(name, "(%l)(%u)", "%1 %2")
	local words: { string } = {}
	for word in string.gmatch(spaced, "%a+") do
		table.insert(words, string.lower(word))
	end
	return words
end

local function getGroup(name: string, x: number, half: number): string
	local limb, isHead, isTail = nil, false, false
	for _, word in getWords(name) do
		if EYES[word] then
			return "eyes"
		elseif TAIL[word] then
			isTail = true
		elseif LIMBS[word] then
			limb = limb or LIMBS[word]
		elseif HEAD[word] then
			isHead = true
		end
	end
	if limb then
		-- One piece across the middle cannot flap or step
		if math.abs(x) > half * 0.35 then
			return limb .. (if x > 0 then "L" else "R")
		end
		return if limb == "ear" then "head" else "body"
	end
	return if isTail then "tail" elseif isHead then "head" else "?"
end

local function halfOf(cf: CFrame, size: Vector3): Vector3
	local x, y, z = cf.XVector * size.X, cf.YVector * size.Y, cf.ZVector * size.Z
	return Vector3.new(
		math.abs(x.X) + math.abs(y.X) + math.abs(z.X),
		math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y),
		math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)
	) / 2
end

-- Shape, place and size as they are drawn, not as the Part says
local function readPart(part: BasePart): (string, CFrame, Vector3)
	local size = part.Size
	local mesh = part:FindFirstChildWhichIsA("DataModelMesh")
	if mesh then
		local cf = part.CFrame * CFrame.new(mesh.Offset)
		if mesh:IsA("SpecialMesh") then
			local kind = mesh.MeshType
			if kind == Enum.MeshType.Sphere then
				return "Ball", cf, size * mesh.Scale
			elseif kind == Enum.MeshType.Cylinder then
				return "Cylinder", cf, size * mesh.Scale
			elseif kind == Enum.MeshType.Wedge then
				return "Wedge", cf, size * mesh.Scale
			elseif kind == Enum.MeshType.Brick or kind == Enum.MeshType.Torso then
				return "Block", cf, size * mesh.Scale
			elseif kind == Enum.MeshType.FileMesh then
				-- Its real size is not known, the part around it is the best guess
				return "Mesh", part.CFrame, size
			end
			return "Mesh", cf, size * mesh.Scale
		end
		return if mesh:IsA("BlockMesh") then "Block" else "Mesh", cf, size * mesh.Scale
	end
	if part:IsA("Part") then
		if part.Shape == Enum.PartType.Ball then
			return "Ball", part.CFrame, ONE * math.min(size.X, size.Y, size.Z)
		elseif part.Shape == Enum.PartType.Cylinder then
			local wide = math.min(size.Y, size.Z)
			return "Cylinder", part.CFrame, Vector3.new(size.X, wide, wide)
		elseif part.Shape == Enum.PartType.Wedge then
			return "Wedge", part.CFrame, size
		end
		return "Block", part.CFrame, size
	end
	return if part:IsA("WedgePart")
		then "Wedge"
		elseif part:IsA("MeshPart") or part:IsA("PartOperation") then "Mesh"
		else "Block",
		part.CFrame,
		size
end

local function hasPicture(part: BasePart): boolean
	for _, child in part:GetChildren() do
		if child:IsA("Decal") and child.Transparency < CLEAR then
			return true
		end
	end
	return false
end

local function readItems(model: Instance, turn: CFrame, maxParts: number): { Item }
	local items: { Item } = {}
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or part:IsA("Terrain") then
			continue
		end
		local alpha = part.Transparency
		if alpha > CLEAR then
			if not hasPicture(part) then
				continue
			end
			-- Only its pictures can be seen, but it must not count as hidden
			alpha = 0.98
		end
		local shape, place, size = readPart(part)
		local cf = turn * place
		local half = halfOf(cf, size)
		table.insert(items, {
			Source = part,
			Shape = shape,
			CF = cf,
			Size = size,
			Half = half,
			Alpha = alpha,
			Group = "?",
		})
	end
	if #items > maxParts then
		-- The smallest pieces are missed least
		table.sort(items, function(a: Item, b: Item)
			return a.Half.Magnitude > b.Half.Magnitude
		end)
		for i = #items, maxParts + 1, -1 do
			items[i] = nil
		end
	end
	return items
end

local function boxOf(items: { Item }, group: string?): Box?
	local low, high = ONE * math.huge, ONE * -math.huge
	for _, item in items do
		if not group or item.Group == group then
			low = low:Min(item.CF.Position - item.Half)
			high = high:Max(item.CF.Position + item.Half)
		end
	end
	return if low.X < math.huge then { Low = low, High = high } else nil
end

local function biggest(items: { Item }, group: string?): Item?
	local best: Item? = nil
	local most = 0
	for _, item in items do
		local volume = item.Half.X * item.Half.Y * item.Half.Z
		if (not group or item.Group == group) and volume > most and item.Alpha < 0.8 then
			best, most = item, volume
		end
	end
	return best
end

local function getKind(item: Item): string
	local material = item.Source.Material
	if material == Enum.Material.Neon then
		return "glow"
	elseif
		material == Enum.Material.Glass
		or material == Enum.Material.ForceField
		or item.Alpha > 0.05
	then
		return "glass"
	elseif material == Enum.Material.Metal or material == Enum.Material.Foil then
		return "metal"
	end
	return "skin"
end

-- `scale` and then `shift`: from the place in the model to the place on the stage
local function newDef(name: string, items: { Item }, scale: number, shift: Vector3): ModelDef
	local box = boxOf(items) :: Box
	local size = (box.High - box.Low) * scale
	local def: ModelDef = {
		Name = name,
		Size = size:Max(ONE * 0.05),
		Center = Vector3.new(0, size.Y / 2, 0),
		Parts = {},
		Meshes = {},
	}
	for _, item in items do
		local kind = getKind(item)
		local mesh: MeshDef = {
			Name = "part:" .. item.Shape,
			Part = item.Group,
			Kind = kind,
			Color = item.Source.Color,
			Size = item.Size * scale,
			Offset = item.CF.Position * scale + shift,
			Turn = item.CF.Rotation,
			Alpha = item.Alpha,
			-- Its colour is already the one that the game shows
			Unlit = kind == "glow",
			Source = item.Source,
		}
		table.insert(def.Meshes, mesh)
	end
	return def
end

-- `turn`: brings the front to -Z. EggModelFactory builds eggs for a viewer on the +Z side.
function HatchAdopt.Egg(model: Instance, turn: CFrame?, maxParts: number?): ModelDef?
	local items = readItems(model, turn or CFrame.identity, maxParts or MAX_PARTS)
	local box, body = boxOf(items), biggest(items)
	if not box then
		return nil
	end
	local size = box.High - box.Low
	local function fit(limit: Vector3): number
		return math.min(
			limit.X / math.max(size.X, 0.05),
			limit.Y / math.max(size.Y, 0.05),
			limit.Z / math.max(size.Z, 0.05)
		)
	end
	local scale = fit(EGG_SIZE)
	if body then
		local wanted = EGG_BODY_WIDTH / math.max(body.Half.X * 2, 0.05)
		scale = math.max(scale, math.min(wanted, fit(EGG_SIZE * EGG_OVERHANG)))
	end
	-- The shell stands in the middle, not the box around its ornaments
	local middle = if body then body.CF.Position else (box.Low + box.High) / 2
	local shift = Vector3.new(-middle.X, -box.Low.Y, -middle.Z) * scale
	for _, item in items do
		item.Group = "shell"
	end
	local def = newDef("egg", items, scale, shift)
	def.Parts.shell = { Joint = Vector3.zero }
	return def
end

local function clampInto(point: Vector3, box: Box): Vector3
	return point:Max(box.Low):Min(box.High)
end

function HatchAdopt.Pet(model: Instance, maxParts: number?): ModelDef?
	local items = readItems(model, CFrame.identity, maxParts or MAX_PARTS)
	local all = boxOf(items)
	if not all then
		return nil
	end
	local center = (all.Low + all.High) / 2
	for _, item in items do
		item.Group = getGroup(item.Source.Name, item.CF.Position.X - center.X, item.Half.X)
	end
	-- What sits on the head goes with it: a hat has its own name
	local head = biggest(items, "head")
	for _, item in items do
		if item.Group == "?" then
			local isOnHead = false
			if head and item ~= head then
				local away = (item.CF.Position - head.CF.Position):Abs()
				local room = head.Half * 1.15
				isOnHead = away.X < room.X
					and away.Z < room.Z
					and item.CF.Position.Y > head.CF.Position.Y - head.Half.Y * 0.8
					and away.Y < room.Y * 2
					and item.Half.Magnitude < head.Half.Magnitude * 1.3
			end
			item.Group = if isOnHead then "head" else "body"
		end
	end
	local shift = Vector3.new(-center.X, -all.Low.Y, -center.Z)
	local def = newDef("pet", items, 1, shift)

	local body = boxOf(items, "body") or all
	local bodyMiddle = (body.Low + body.High) / 2
	def.Parts.body = { Joint = Vector3.zero }
	local headMiddle = bodyMiddle
	local function addPart(name: string, parent: string, from: Vector3)
		local box = boxOf(items, name)
		if box then
			local joint = clampInto(from, box)
			-- A little inside, so no gap opens when it turns
			joint = joint:Lerp((box.Low + box.High) / 2, 0.12) + shift
			def.Parts[name] = { Joint = joint, Parent = parent }
		end
	end
	if head then
		headMiddle = head.CF.Position
		local own: Box = { Low = headMiddle - head.Half, High = headMiddle + head.Half }
		def.Parts.head = { Joint = clampInto(bodyMiddle, own) + shift, Parent = "body" }
	else
		-- Words like "crown" without a head under them
		for _, mesh in def.Meshes do
			if mesh.Part == "head" then
				mesh.Part = "body"
			end
		end
	end
	local holder = if head then "head" else "body"
	addPart("earL", holder, headMiddle)
	addPart("earR", holder, headMiddle)
	addPart("tail", "body", bodyMiddle)
	for _, limb in { "wingL", "wingR", "armL", "armR", "legL", "legR" } do
		addPart(limb, "body", bodyMiddle)
	end
	local eyes = boxOf(items, "eyes")
	if eyes then
		def.Parts.eyes = { Joint = (eyes.Low + eyes.High) / 2 + shift, Parent = holder }
	end
	return def
end

return table.freeze(HatchAdopt)
