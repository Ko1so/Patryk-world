--!strict
-- LOCAL TEST PLACE ONLY. Rebuilds meshes that are not uploaded yet from the data in HatchDevMeshes, under the same
-- names the uploaded ones will have. The game itself never contains this script.

local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local data = ReplicatedStorage:WaitForChild("HatchDevMeshes")
local folder = Instance.new("Folder")
folder.Name = "HatchPacks"
folder.Parent = ReplicatedStorage

local function rebuild(text: string): MeshPart
	local source = EncodingService:Base64Decode(buffer.fromstring(text))
	local mesh = AssetService:CreateEditableMesh()
	local vertexCount, triangleCount = buffer.readu16(source, 0), buffer.readu16(source, 2)
	local vertices, normals, colors = {}, {}, {}
	local at = 4
	for i = 1, vertexCount do
		vertices[i] = mesh:AddVertex(
			Vector3.new(
				buffer.readf32(source, at),
				buffer.readf32(source, at + 4),
				buffer.readf32(source, at + 8)
			)
		)
		normals[i] = mesh:AddNormal(
			Vector3.new(
				buffer.readi16(source, at + 12),
				buffer.readi16(source, at + 14),
				buffer.readi16(source, at + 16)
			).Unit
		)
		colors[i] = mesh:AddColor(
			Color3.fromRGB(
				buffer.readu8(source, at + 18),
				buffer.readu8(source, at + 19),
				buffer.readu8(source, at + 20)
			),
			1
		)
		at += 22
	end
	for _ = 1, triangleCount do
		local a = buffer.readu16(source, at) + 1
		local b = buffer.readu16(source, at + 2) + 1
		local c = buffer.readu16(source, at + 4) + 1
		at += 6
		local face = mesh:AddTriangle(vertices[a], vertices[b], vertices[c])
		if face then
			mesh:SetFaceNormals(face, { normals[a], normals[b], normals[c] })
			mesh:SetFaceColors(face, { colors[a], colors[b], colors[c] })
		end
	end
	-- Clients may only hold a few editable meshes: keep a read-only copy and free the editable one
	local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	mesh:Destroy()
	assert(result == Enum.CreateContentResult.Success, `mesh content: {result}`)
	return AssetService:CreateMeshPartAsync(
		content,
		{ CollisionFidelity = Enum.CollisionFidelity.Box }
	)
end

local modules = data:GetChildren()
table.sort(modules, function(a: Instance, b: Instance)
	-- The shared effects first: every show needs them
	return (if a.Name == "Fx" then "" else a.Name) < (if b.Name == "Fx" then "" else b.Name)
end)
local count, started = 0, os.clock()
local sliceStarted = started
for _, module in modules do
	if not module:IsA("ModuleScript") then
		continue
	end
	for name, text in (require :: any)(module) do
		local part = rebuild(text)
		part.Name = name
		part.Anchored = true
		part.Parent = folder
		count += 1
		if os.clock() - sliceStarted > 0.02 then
			task.wait()
			sliceStarted = os.clock()
		end
	end
	folder:SetAttribute(module.Name, true)
end
print(string.format("[HatchDev] %d meshes rebuilt in %.1f s", count, os.clock() - started))
