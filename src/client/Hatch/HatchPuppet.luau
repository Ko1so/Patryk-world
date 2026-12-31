--!strict
-- M18: a posable model without any Instances. Shows write CF, Scale, Pose...; Solve() turns that into one CFrame,
-- size, colour and transparency per mesh. The stage (or the offline preview) puts the result on screen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HatchConfig = require(Shared:WaitForChild("Config"):WaitForChild("HatchConfig"))
local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))

type Puppet = HatchTypes.Puppet
type ModelDef = HatchTypes.ModelDef
type BlockSpec = HatchTypes.BlockSpec

local ONE = Vector3.one
local GLASS_ALPHA = HatchConfig.GlassTransparency
-- Glowing things and skies are not lit, so a dimmed stage has to darken them itself
local DARK = Color3.fromRGB(7, 6, 16)
local UNLIT: { [string]: boolean } = { glow = true, sky = true }

-- A veil or an aura that is thinner than this is no part of a black shape
local NEARLY_CLEAR = 0.6

local HatchPuppet = {}

function HatchPuppet.New(def: ModelDef): Puppet
	local count = #def.Meshes
	return {
		Def = def,
		CF = CFrame.identity,
		Scale = ONE,
		Add = CFrame.identity,
		AddScale = ONE,
		Visible = true,
		Alpha = 0,
		Fade = 0,
		Tint = Color3.new(1, 1, 1),
		TintAmount = 0,
		Pose = {},
		PartScale = {},
		PartTint = {},
		PartAlpha = {},
		Hidden = {},
		KeepGlow = false,
		Grow = 0,
		Solid = false,
		GlowTint = nil,
		Dim = 1,
		IsSame = false,
		Last = nil,
		OutCF = table.create(count, CFrame.identity),
		OutSize = table.create(count, ONE),
		OutAlpha = table.create(count, 0),
		OutColor = table.create(count, Color3.new(1, 1, 1)),
		Handle = nil,
	}
end

-- A single plain part as a model, so blocks and meshes are moved by the same code
function HatchPuppet.BlockDef(spec: BlockSpec): ModelDef
	return {
		Name = "Block",
		Size = spec.Size,
		Center = Vector3.zero,
		Parts = { block = { Joint = Vector3.zero } },
		Meshes = {
			{
				Name = "Block",
				Part = "block",
				Kind = "block",
				Color = spec.Color,
				Size = spec.Size,
				Offset = Vector3.zero,
				Unlit = spec.Material == "Neon",
			},
		},
	}
end

-- One part of a model as a model of its own, with its joint in the origin
function HatchPuppet.PartDef(def: ModelDef, part: string): ModelDef
	local joint = def.Parts[part].Joint
	local meshes: { HatchTypes.MeshDef } = {}
	local size, center = Vector3.zero, Vector3.zero
	for _, mesh in def.Meshes do
		if mesh.Part == part then
			local own = table.clone(mesh)
			own.Offset = mesh.Offset - joint
			table.insert(meshes, own)
			size, center = size:Max(mesh.Size), own.Offset
		end
	end
	return {
		Name = `{def.Name}_{part}`,
		Size = size,
		Center = center,
		Parts = { [part] = { Joint = Vector3.zero } },
		Meshes = meshes,
	}
end

-- The same model, all of it glowing: for outlines and ghosts
function HatchPuppet.GlowDef(def: ModelDef): ModelDef
	local copy = table.clone(def)
	copy.Name = def.Name .. "_glow"
	copy.Meshes = {}
	for i, mesh in def.Meshes do
		local own = table.clone(mesh)
		own.Kind = "glow"
		own.Unlit = nil
		own.Alpha = nil
		copy.Meshes[i] = own
	end
	return copy
end

-- Length of a turned unit axis after the model is stretched: exact for parts that are not turned
local function stretch(axis: Vector3, scale: Vector3): number
	return (axis * scale).Magnitude
end

local function solvePart(puppet: Puppet, name: string, done: { [string]: CFrame }): CFrame
	local ready = done[name]
	if ready then
		return ready
	end
	local part = puppet.Def.Parts[name]
	local parent = if part.Parent then solvePart(puppet, part.Parent, done) else CFrame.identity
	local pose = puppet.Pose[name]
	local result = if pose
		then parent * CFrame.new(part.Joint) * pose * CFrame.new(-part.Joint)
		else parent
	done[name] = result
	return result
end

HatchPuppet.PartFrame = solvePart

-- A puppet whose parts are not posed looks the same as long as these few values are the same
local function isUnchanged(puppet: Puppet, dim: number): boolean
	local last = puppet.Last
	if not last then
		last = {}
		puppet.Last = last
	end
	local isHidden = not puppet.Visible or puppet.Alpha >= 1 or puppet.Fade >= 1
	local isPlain = next(puppet.Pose) == nil
		and next(puppet.PartScale) == nil
		and next(puppet.PartTint) == nil
		and next(puppet.PartAlpha) == nil
		and next(puppet.Hidden) == nil
	local isSame = last.IsHidden == isHidden
		and (
			isHidden
			or (
				isPlain
				and last.IsPlain
				and last.CF == puppet.CF
				and last.Add == puppet.Add
				and last.Scale == puppet.Scale
				and last.AddScale == puppet.AddScale
				and last.Alpha == puppet.Alpha
				and last.Fade == puppet.Fade
				and last.Tint == puppet.Tint
				and last.TintAmount == puppet.TintAmount
				and last.GlowTint == puppet.GlowTint
				and last.Dim == dim
				and last.Solid == puppet.Solid
			)
		)
	if not isSame then
		last.IsHidden, last.IsPlain = isHidden, isPlain
		last.CF, last.Add = puppet.CF, puppet.Add
		last.Scale, last.AddScale = puppet.Scale, puppet.AddScale
		last.Alpha, last.Tint, last.TintAmount = puppet.Alpha, puppet.Tint, puppet.TintAmount
		last.GlowTint, last.Dim, last.Fade = puppet.GlowTint, dim, puppet.Fade
		last.Solid = puppet.Solid
	end
	return isSame
end

-- `dim`: 0 = as painted, 1 = everything that glows is nearly dark
function HatchPuppet.Solve(puppet: Puppet, scratch: { [string]: CFrame }, dim: number?)
	local dark = (dim or 0) * puppet.Dim
	puppet.IsSame = isUnchanged(puppet, dark)
	if puppet.IsSame then
		return
	end
	if not puppet.Visible or puppet.Alpha >= 1 or puppet.Fade >= 1 then
		for i in puppet.OutAlpha do
			puppet.OutAlpha[i] = 1
		end
		return
	end
	table.clear(scratch)
	local root = puppet.CF * puppet.Add
	local scale = puppet.Scale * puppet.AddScale
	local isUniform = scale == ONE
	for i, mesh in puppet.Def.Meshes do
		if puppet.Hidden[mesh.Part] then
			puppet.OutAlpha[i] = 1
			continue
		end
		local frame = solvePart(puppet, mesh.Part, scratch)
		local offset = mesh.Offset
		local size = mesh.Size
		local partScale = puppet.PartScale[mesh.Part]
		if partScale then
			local joint = puppet.Def.Parts[mesh.Part].Joint
			offset = joint + (offset - joint) * partScale
			size *= partScale
		end
		local inModel = frame * CFrame.new(offset)
		if mesh.Turn then
			inModel *= mesh.Turn
		end
		if not isUniform then
			size = Vector3.new(
				size.X * stretch(inModel.XVector, scale),
				size.Y * stretch(inModel.YVector, scale),
				size.Z * stretch(inModel.ZVector, scale)
			)
			inModel = inModel.Rotation + inModel.Position * scale
		end
		puppet.OutCF[i] = root * inModel
		puppet.OutSize[i] = Vector3.new(
			math.max(math.abs(size.X) + puppet.Grow, 0.001),
			math.max(math.abs(size.Y) + puppet.Grow, 0.001),
			math.max(math.abs(size.Z) + puppet.Grow, 0.001)
		)
		local base = mesh.Alpha or (if mesh.Kind == "glass" then GLASS_ALPHA else 0)
		if puppet.Solid then
			base = if base > NEARLY_CLEAR then 1 else 0
		end
		local gone = 1 - (1 - math.clamp(puppet.Alpha, 0, 1)) * (1 - puppet.Fade)
		local partAlpha = puppet.PartAlpha[mesh.Part]
		if partAlpha then
			gone = 1 - (1 - gone) * (1 - math.clamp(partAlpha, 0, 1))
		end
		puppet.OutAlpha[i] = base + (1 - base) * gone
		local color = puppet.PartTint[mesh.Part] or mesh.Color
		if puppet.KeepGlow and mesh.Kind == "glow" then
			color = puppet.GlowTint or color
		elseif puppet.TintAmount > 0 then
			color = color:Lerp(puppet.Tint, math.clamp(puppet.TintAmount, 0, 1))
		end
		if dark > 0 and (mesh.Unlit or UNLIT[mesh.Kind]) then
			color = color:Lerp(DARK, math.clamp(dark, 0, 1))
		end
		puppet.OutColor[i] = color
	end
end

-- Where a point of a part is on the stage right now (for sparks from a horn, light in a lamp...)
function HatchPuppet.PointOf(puppet: Puppet, partName: string, point: Vector3?): CFrame
	local part = puppet.Def.Parts[partName]
	if not part then
		return puppet.CF * puppet.Add
	end
	local inModel = solvePart(puppet, partName, {}) * CFrame.new(point or part.Joint)
	local scale = puppet.Scale * puppet.AddScale
	return puppet.CF * puppet.Add * (inModel.Rotation + inModel.Position * scale)
end

return HatchPuppet
