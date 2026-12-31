--!strict
-- M18: copies one part of a model from elsewhere (MeshDef.Source) for the stage: shape, colour, texture and its own
-- particles. Joints, scripts, lights, highlights, sounds and signs stay behind. Also paints such a copy black and back.

local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))

type MeshDef = HatchTypes.MeshDef

type Picture = { Object: Decal, Alpha: number }
type Emitter = { Object: ParticleEmitter, IsScaled: boolean }

-- What a copied part has besides itself
export type Extras = {
	-- Size of the part that was copied
	Size: Vector3,
	-- A mesh by id does not follow the size of its part
	FileMesh: SpecialMesh?,
	FileScale: Vector3,
	Pictures: { Picture },
	Emitters: { Emitter },
	-- A texture covers its colour, so a tint needs a film over it
	IsPainted: boolean,
	IsBlack: boolean,
	-- What is taken off while it is black
	Texture: string,
	Surface: SurfaceAppearance?,
	Reflectance: number,
	Alpha: number,
}

local MAX_EMITTERS, MAX_RATE = 2, 20
local GONE = 0.99

local HatchPartCopy = {}

local function isKept(item: Instance, isPlain: boolean): boolean
	if item:IsA("DataModelMesh") then
		return true
	end
	return not isPlain
		and (
			item:IsA("SurfaceAppearance")
			or item:IsA("Decal")
			or item:IsA("ParticleEmitter")
			or item:IsA("Attachment")
		)
end

-- `isPlain`: only the shape, glowing, for a bright edge
function HatchPartCopy.New(mesh: MeshDef, isPlain: boolean): (BasePart?, Extras?)
	local source = mesh.Source
	if not source then
		return nil, nil
	end
	local wasArchivable = source.Archivable
	source.Archivable = true
	local copy = source:Clone()
	source.Archivable = wasArchivable
	if not copy then
		return nil, nil
	end
	local part = copy :: BasePart
	local extras: Extras = {
		Size = source.Size,
		FileMesh = nil,
		FileScale = Vector3.one,
		Pictures = {},
		Emitters = {},
		IsPainted = false,
		IsBlack = false,
		Texture = "",
		Surface = nil,
		Reflectance = part.Reflectance,
		Alpha = -1,
	}
	for _, item in part:GetDescendants() do
		if item.Parent and not isKept(item, isPlain) then
			item:Destroy()
		end
	end
	for _, item in part:GetDescendants() do
		if item:IsA("Decal") then
			table.insert(extras.Pictures, { Object = item, Alpha = item.Transparency })
		elseif item:IsA("SurfaceAppearance") then
			extras.Surface = item
			extras.IsPainted = true
		elseif item:IsA("ParticleEmitter") then
			if item.Enabled and #extras.Emitters < MAX_EMITTERS then
				item.Enabled = false
				item.Rate = math.min(item.Rate, MAX_RATE)
				table.insert(extras.Emitters, { Object = item, IsScaled = false })
			else
				item:Destroy()
			end
		elseif item:IsA("SpecialMesh") then
			if item.MeshType == Enum.MeshType.FileMesh then
				extras.FileMesh, extras.FileScale = item, item.Scale
				if isPlain then
					item.TextureId = ""
				end
				extras.Texture = item.TextureId
				extras.IsPainted = item.TextureId ~= ""
			else
				-- The def has the drawn size and place already
				item.Scale, item.Offset = Vector3.one, Vector3.zero
			end
		elseif item:IsA("DataModelMesh") then
			item.Scale, item.Offset = Vector3.one, Vector3.zero
		end
	end
	if part:IsA("MeshPart") then
		if isPlain then
			part.TextureID = ""
		end
		extras.Texture = part.TextureID
		extras.IsPainted = extras.IsPainted or part.TextureID ~= ""
	elseif part:IsA("PartOperation") then
		-- Else a union ignores every tint
		if not part.UsePartColor then
			extras.IsPainted = true
			part.UsePartColor = isPlain
		end
	elseif part:IsA("Part") and part.Shape == Enum.PartType.Ball then
		-- A ball part stays round when the model is squashed, a sphere in a block does not
		part.Shape = Enum.PartType.Block
		if not part:FindFirstChildWhichIsA("DataModelMesh") then
			local sphere = Instance.new("SpecialMesh")
			sphere.MeshType = Enum.MeshType.Sphere
			sphere.Parent = part
		end
	end
	for _, tag in part:GetTags() do
		part:RemoveTag(tag)
	end
	for name in part:GetAttributes() do
		part:SetAttribute(name, nil)
	end
	part.Name = "HatchPart"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.LocalTransparencyModifier = 0
	part.Size = mesh.Size
	if isPlain then
		part.Material = Enum.Material.Neon
		part.Reflectance = 0
	end
	return part, extras
end

local function scaleEmitter(emitter: ParticleEmitter, by: number)
	local points = emitter.Size.Keypoints
	for i, point in points do
		points[i] = NumberSequenceKeypoint.new(point.Time, point.Value * by, point.Envelope * by)
	end
	emitter.Size = NumberSequence.new(points)
	emitter.Speed = NumberRange.new(emitter.Speed.Min * by, emitter.Speed.Max * by)
	emitter.Acceleration *= by
end

-- Called when transparency or size of the copy have changed
function HatchPartCopy.Follow(extras: Extras, part: BasePart, alpha: number, base: number)
	local fileMesh = extras.FileMesh
	if fileMesh then
		fileMesh.Scale = extras.FileScale * (part.Size / extras.Size)
	end
	if alpha == extras.Alpha then
		return
	end
	extras.Alpha = alpha
	-- Decals do not fade with their part
	local left = if alpha >= GONE or extras.IsBlack
		then 0
		else math.clamp((1 - alpha) / math.max(1 - base, 0.01), 0, 1)
	for _, picture in extras.Pictures do
		picture.Object.Transparency = 1 - (1 - picture.Alpha) * left
	end
	for _, emitter in extras.Emitters do
		local isOn = left > 0.5
		if isOn and not emitter.IsScaled then
			emitter.IsScaled = true
			scaleEmitter(
				emitter.Object,
				part.Size.Magnitude / math.max(extras.Size.Magnitude, 0.01)
			)
		end
		emitter.Object.Enabled = isOn
		if not isOn then
			emitter.Object:Clear()
		end
	end
end

-- Black means black: no texture, no picture, no shine, no sparks
function HatchPartCopy.SetBlack(extras: Extras, part: BasePart, isBlack: boolean)
	if extras.IsBlack == isBlack then
		return
	end
	extras.IsBlack = isBlack
	extras.Alpha = -1
	part.Reflectance = if isBlack then 0 else extras.Reflectance
	local fileMesh, surface = extras.FileMesh, extras.Surface
	if fileMesh then
		fileMesh.TextureId = if isBlack then "" else extras.Texture
	elseif part:IsA("MeshPart") then
		part.TextureID = if isBlack then "" else extras.Texture
	elseif part:IsA("PartOperation") and extras.IsPainted then
		part.UsePartColor = isBlack
	end
	if surface then
		surface.Parent = if isBlack then nil else part
	end
end

return table.freeze(HatchPartCopy)
