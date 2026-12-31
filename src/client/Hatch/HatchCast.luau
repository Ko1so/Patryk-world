--!strict
-- M18: where the surface of a mesh really is. Copies the mesh parts of an egg for a moment to a place far from the map
-- and asks the engine; everything else is worked out by HatchShell itself.

local Workspace = game:GetService("Workspace")

local HatchShell = require(script.Parent:WaitForChild("HatchShell"))
local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))

type ModelDef = HatchTypes.ModelDef
type MeshDef = HatchTypes.MeshDef

local PLACE = Vector3.new(-6000, 2400, 9500)
local REACH = 40

local HatchCast = {}

-- The second result takes the copies away again
function HatchCast.New(def: ModelDef): (HatchShell.Cast?, () -> ())
	local copies: { [MeshDef]: RaycastParams } = {}
	local folder = Instance.new("Folder")
	folder.Name = "HatchCast"
	folder.Archivable = false
	for _, mesh in def.Meshes do
		local source = mesh.Source
		if
			not source
			or not (source:IsA("MeshPart") or source:IsA("PartOperation"))
			or source.CollisionFidelity == Enum.CollisionFidelity.Box
		then
			continue
		end
		local copy = source:Clone() :: BasePart
		copy:ClearAllChildren()
		copy.Anchored = true
		copy.CanCollide = false
		copy.CanTouch = false
		copy.CanQuery = true
		copy.Transparency = 1
		copy.Size = mesh.Size
		copy.CFrame = CFrame.new(PLACE + mesh.Offset) * (mesh.Turn or CFrame.identity)
		copy.Parent = folder
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { copy }
		copies[mesh] = params
	end
	if next(copies) == nil then
		folder:Destroy()
		return nil, function() end
	end
	folder.Parent = Workspace
	return function(mesh: MeshDef, from: Vector3, way: Vector3): number?
		local params = copies[mesh]
		local hit = if params then Workspace:Raycast(PLACE + from, way * REACH, params) else nil
		return if hit then hit.Distance else nil
	end, function()
		folder:Destroy()
	end
end

return table.freeze(HatchCast)
