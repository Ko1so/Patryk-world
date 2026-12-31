--!strict
-- M18: finds the finished egg and pet meshes and tells how big they are and where their parts turn.
-- Numbers come from Shared/Data/HatchModels (generated), meshes from Shared/Assets/HatchPacks/<Pack>.rbxm (uploaded ones,
-- in git) or from ReplicatedStorage.HatchPacks (the test place).
-- Everything returns nil while a pack is missing, so callers can fall back to a simpler look.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = script.Parent.Parent
local DataFolder = Shared:WaitForChild("Data"):WaitForChild("HatchModels")
local HatchConfig = require(Shared:WaitForChild("Config"):WaitForChild("HatchConfig"))

export type PartDef = { Joint: Vector3, Parent: string?, At: number? }
export type MeshDef = {
	Name: string,
	Part: string,
	Kind: string,
	Color: Color3,
	Size: Vector3,
	Offset: Vector3,
	-- The pet's main fur, skin or shell and nothing else: a gold or diamond finish may recolour it
	Coat: boolean?,
	-- Never in a pack: set for the player's character, for plain blocks and for models from elsewhere
	Turn: CFrame?,
	Alpha: number?,
	Unlit: boolean?,
	Source: BasePart?,
}
export type ModelDef = {
	Name: string,
	Size: Vector3,
	Center: Vector3,
	Parts: { [string]: PartDef },
	Meshes: { MeshDef },
}
export type PackDef = { [string]: ModelDef }

local TEMPLATE_FOLDER = "HatchPacks"
local KIND_MATERIALS: { [string]: Enum.Material } = {
	skin = Enum.Material.SmoothPlastic,
	glow = Enum.Material.Neon,
	-- The dome's colours are already converted when the model is packed
	sky = Enum.Material.Neon,
	glass = Enum.Material.Glass,
	metal = Enum.Material.Metal,
}

local packs: { [string]: PackDef } = {}
local templates: { [string]: MeshPart } = {}

local HatchModels = {}

function HatchModels.GetPack(rarity: string): PackDef?
	local known = packs[rarity]
	if known then
		return known
	end
	local module = DataFolder:FindFirstChild(rarity)
	if not module or not module:IsA("ModuleScript") then
		return nil
	end
	local pack = (require :: any)(module) :: PackDef
	packs[rarity] = pack
	return pack
end

function HatchModels.GetTemplate(meshName: string): MeshPart?
	local known = templates[meshName]
	if known and known.Parent then
		return known
	end
	local assets = Shared:FindFirstChild("Assets")
	for _, place in { assets, ReplicatedStorage :: Instance } do
		local folder = place:FindFirstChild(TEMPLATE_FOLDER)
		local found = folder and folder:FindFirstChild(meshName, true)
		if found and found:IsA("MeshPart") then
			templates[meshName] = found
			return found
		end
	end
	return nil
end

-- A pack whose every model can be shown; pets do not count, a missing one only matters when it hatches
function HatchModels.FindWholePack(name: string): PackDef?
	local pack = HatchModels.GetPack(name)
	for key, def in pack or {} do
		if string.sub(key, 1, 4) ~= "pet:" and not HatchModels.HasMeshes(def) then
			return nil
		end
	end
	return pack
end

function HatchModels.HasMeshes(def: ModelDef): boolean
	for _, mesh in def.Meshes do
		if not HatchModels.GetTemplate(mesh.Name) then
			return false
		end
	end
	return true
end

-- The model, but only when all of its meshes are in the place
function HatchModels.Find(rarity: string, key: string): ModelDef?
	local pack = HatchModels.GetPack(rarity)
	local def = pack and pack[key]
	return if def and HatchModels.HasMeshes(def) then def else nil
end

-- The model of a pet, and the pack it belongs to
function HatchModels.FindPet(petName: string, rarity: string): (ModelDef?, PackDef?)
	local key = "pet:" .. petName
	-- Secret and exclusive pets have a rarity of an egg but a pack of their own
	for _, name in { rarity, "Secrets", "Exclusives" } do
		local def = HatchModels.Find(name, key)
		if def then
			return def, HatchModels.GetPack(name)
		end
	end
	return nil, nil
end

-- Copy of one mesh in its finished look, ready to be placed by CFrame
function HatchModels.CloneMesh(mesh: MeshDef): MeshPart?
	local template = HatchModels.GetTemplate(mesh.Name)
	if not template then
		return nil
	end
	local part = template:Clone()
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.Material = KIND_MATERIALS[mesh.Kind] or Enum.Material.SmoothPlastic
	part.Transparency = if mesh.Kind == "glass" then HatchConfig.GlassTransparency else 0
	part.Size = mesh.Size
	part.Color = if mesh.Kind == "glow" then HatchConfig.ToNeon(mesh.Color, 1.12) else mesh.Color
	return part
end

return table.freeze(HatchModels)
