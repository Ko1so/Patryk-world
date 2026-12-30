--!strict
-- M16-01: gives out copies of the Sculta/Blender space models (pets, eggs and area landmarks).
-- The meshes live in Shared/Assets/SpacePacks as "<model>__<slot>", all standing on y = 0 at the origin.
-- Copy returns nil when a pack is missing, and callers then build their part-based version instead.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SpaceModelLooks =
	require(Shared:WaitForChild("Data"):WaitForChild("SpaceModelLooks") :: ModuleScript)

export type SlotPart = {
	Part: MeshPart,
	Slot: string,
	-- From the model's origin (bottom centre), already scaled
	Offset: CFrame,
}

type SlotTemplate = { Slot: string, Mesh: MeshPart }

local SLOT_MATERIALS: { [string]: Enum.Material } = {
	glow = Enum.Material.Neon,
	glass = Enum.Material.Glass,
	metal = Enum.Material.Metal,
}
local GLASS_TRANSPARENCY = 0.22

local cache: { [string]: { SlotTemplate } } = {}

local function findTemplates(modelName: string): { SlotTemplate }?
	local cached = cache[modelName]
	if cached then
		return cached
	end
	local look = SpaceModelLooks[modelName]
	local assets = Shared:FindFirstChild("Assets")
	local packs = if assets then assets:FindFirstChild("SpacePacks") else nil
	local pack = if packs and look then packs:FindFirstChild(look.Pack) else nil
	if not look or not pack then
		return nil
	end
	local templates: { SlotTemplate } = {}
	for slot in look.Colors do
		local mesh = pack:FindFirstChild(modelName .. "__" .. slot, true)
		if not mesh or not mesh:IsA("MeshPart") then
			-- Still replicating, or a broken pack: never show half a model
			return nil
		end
		table.insert(templates, { Slot = slot, Mesh = mesh })
	end
	cache[modelName] = templates
	return templates
end

local SpaceModels = {}

-- Size in studs at scale 1, also known when the meshes themselves are missing
function SpaceModels.GetSize(modelName: string): Vector3
	local look = SpaceModelLooks[modelName]
	return if look then look.Size else Vector3.new(3, 4, 3)
end

function SpaceModels.GetColor(modelName: string, slot: string): Color3?
	local look = SpaceModelLooks[modelName]
	return if look then look.Colors[slot] else nil
end

function SpaceModels.IsReady(modelName: string): boolean
	return findTemplates(modelName) ~= nil
end

-- The slot that is the animal's skin; extraction finishes (Golden, Diamond...) are painted on it
function SpaceModels.GetSkinSlot(modelName: string): string
	return if SpaceModels.GetColor(modelName, "body") then "body" else "glass"
end

-- Anchored, non-colliding copies of every slot. The caller parents and places them.
function SpaceModels.Copy(
	modelName: string,
	scale: number,
	colors: { [string]: Color3 }?
): { SlotPart }?
	local templates = findTemplates(modelName)
	if not templates then
		return nil
	end
	local result: { SlotPart } = {}
	for _, template in templates do
		local slot = template.Slot
		local part = template.Mesh:Clone()
		part.Name = slot
		part.Size *= scale
		part.Color = (if colors then colors[slot] else nil)
			or SpaceModelLooks[modelName].Colors[slot]
		part.Material = SLOT_MATERIALS[slot] or Enum.Material.SmoothPlastic
		part.Transparency = if slot == "glass" then GLASS_TRANSPARENCY else 0
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Massless = true
		local offset = template.Mesh.CFrame
		table.insert(result, {
			Part = part,
			Slot = slot,
			Offset = CFrame.new(offset.Position * scale) * offset.Rotation,
		})
	end
	return result
end

return table.freeze(SpaceModels)
