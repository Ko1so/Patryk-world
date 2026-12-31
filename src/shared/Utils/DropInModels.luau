--!strict
-- M18: egg and pet models that somebody simply put into the project as a file:
--   src/shared/Assets/EggModels/<Rarity>.rbxm     src/shared/Assets/PetModels/<Pet name>.rbxm
-- EggModelFactory and PetVisualBuilder ask here before they build a model out of parts, so the whole game and the hatch
-- shows use the same one. nil while there is no such file. How to make one: docs/HATCH_MODELS.md.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")

export type Kind = "EggModels" | "PetModels"
export type Piece = {
	Part: BasePart,
	-- From the bottom centre of the model, front to -Z, sizes already changed
	Offset: CFrame,
	-- Takes part in measuring; hitboxes and invisible cores do not
	IsSeen: boolean,
}
export type Copy = {
	Pieces: { Piece },
	-- After scaling
	Size: Vector3,
	Template: Instance,
}

local CLEAR = 0.97
-- More would cost too much in a meadow full of pets
local MAX_PIECES = 150
local FRONTS: { [string]: CFrame } = {
	["-Z"] = CFrame.identity,
	["+Z"] = CFrame.Angles(0, math.pi, 0),
	["+X"] = CFrame.Angles(0, math.pi / 2, 0),
	["-X"] = CFrame.Angles(0, -math.pi / 2, 0),
}
local KEPT = {
	"DataModelMesh",
	"SurfaceAppearance",
	"Decal",
	"ParticleEmitter",
	"Attachment",
	"Light",
}

local reported: { [string]: boolean } = {}

local DropInModels = {}

local function report(template: Instance, problem: string)
	local text = `[DropInModels] {template.Name}: {problem}`
	if not reported[text] then
		reported[text] = true
		warn(text)
	end
end

function DropInModels.Find(kind: Kind, name: string): Instance?
	local assets = Shared:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild(kind)
	local found = folder and folder:FindFirstChild(name)
	if not found then
		return nil
	end
	if found:IsA("BasePart") or found:FindFirstChildWhichIsA("BasePart", true) then
		return found
	end
	report(found, "there is no part in this file, the old model is used")
	return nil
end

local function isKept(item: Instance): boolean
	for _, className in KEPT do
		if item:IsA(className) then
			return true
		end
	end
	return false
end

local function halfOf(cf: CFrame, size: Vector3): Vector3
	local x, y, z = cf.XVector * size.X, cf.YVector * size.Y, cf.ZVector * size.Z
	return Vector3.new(
		math.abs(x.X) + math.abs(y.X) + math.abs(z.X),
		math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y),
		math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)
	) / 2
end

local function resize(part: BasePart, by: number)
	part.Size *= by
	for _, item in part:GetChildren() do
		if item:IsA("SpecialMesh") then
			item.Offset *= by
			if item.MeshType == Enum.MeshType.FileMesh then
				item.Scale *= by
			end
		elseif item:IsA("DataModelMesh") then
			item.Offset *= by
		elseif item:IsA("Attachment") then
			item.Position *= by
		end
	end
end

-- Loose, anchored, harmless copies of all parts; `limit` is the box the model has to fill, times `scale`
function DropInModels.Copy(template: Instance, limit: Vector3, scale: number): Copy?
	local front = template:GetAttribute("Front")
	local turn = if typeof(front) == "string" then FRONTS[front] else CFrame.identity
	if not turn then
		report(template, `Front is "{front}", it can be -Z, +Z, +X or -X`)
		turn = CFrame.identity
	end
	local sources: { BasePart } = {}
	if template:IsA("BasePart") then
		table.insert(sources, template)
	end
	for _, item in template:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(sources, item)
		end
	end
	if #sources > MAX_PIECES then
		report(template, `{#sources} parts, only the {MAX_PIECES} biggest are used`)
		table.sort(sources, function(a: BasePart, b: BasePart)
			return a.Size.Magnitude > b.Size.Magnitude
		end)
		for i = #sources, MAX_PIECES + 1, -1 do
			sources[i] = nil
		end
	end
	local pieces: { Piece } = {}
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, source in sources do
		local part = source:Clone()
		for _, item in part:GetDescendants() do
			if item.Parent and not isKept(item) then
				item:Destroy()
			end
		end
		local isSeen = part.Transparency < CLEAR
		local offset = turn * source.CFrame
		if isSeen then
			local half = halfOf(offset, part.Size)
			low = low:Min(offset.Position - half)
			high = high:Max(offset.Position + half)
		end
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		part.CastShadow = false
		table.insert(pieces, { Part = part, Offset = offset, IsSeen = isSeen })
	end
	if low.X == math.huge then
		report(template, "all parts are invisible, the old model is used")
		return nil
	end
	local size = high - low
	local own = template:GetAttribute("Size")
	local fit = math.min(
		limit.X / math.max(size.X, 0.05),
		limit.Y / math.max(size.Y, 0.05),
		limit.Z / math.max(size.Z, 0.05)
	) * scale * (if typeof(own) == "number" then math.clamp(own, 0.2, 3) else 1)
	local foot = Vector3.new((low.X + high.X) / 2, low.Y, (low.Z + high.Z) / 2)
	for _, piece in pieces do
		resize(piece.Part, fit)
		piece.Offset = piece.Offset.Rotation + (piece.Offset.Position - foot) * fit
	end
	return { Pieces = pieces, Size = size * fit, Template = template }
end

-- Recolours a part for gold, diamond and so on, also one with a texture over its colour. Use the part it returns: a mesh
-- part cannot tint its texture, so it comes back as a plain part with the same mesh.
function DropInModels.Paint(part: BasePart, color: Color3, material: Enum.Material): BasePart
	if part:IsA("MeshPart") and part.TextureID ~= "" and part.MeshId ~= "" then
		local own = Instance.new("Part")
		own.Name = part.Name
		own.Size = part.Size
		own.Transparency = part.Transparency
		own.Anchored = true
		own.CanCollide = false
		own.CanTouch = false
		own.CanQuery = false
		own.Massless = true
		own.CastShadow = false
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = part.MeshId
		mesh.TextureId = part.TextureID
		mesh.Scale = part.Size / part.MeshSize
		mesh.Parent = own
		for _, item in part:GetChildren() do
			item.Parent = own
		end
		part:Destroy()
		part = own
	end
	part.Color = color
	part.Material = material
	if part:IsA("PartOperation") then
		part.UsePartColor = true
	end
	for _, item in part:GetChildren() do
		if item:IsA("SurfaceAppearance") then
			item.Color = color
		elseif item:IsA("SpecialMesh") then
			item.VertexColor = Vector3.new(color.R, color.G, color.B)
		end
	end
	return part
end

return table.freeze(DropInModels)
