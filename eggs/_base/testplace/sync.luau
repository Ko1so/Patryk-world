-- Puts the content of sync.rbxm (see sync.sh) into the open test place. Runs in Edit, only in the place "eggtest".
local TEST_PLACE = 95153069228824

local Store = game:GetService("ReplicatedStorage")
local Scripts = game:GetService("StarterPlayer").StarterPlayerScripts
assert(game.PlaceId == TEST_PLACE, "this is not the test place")
local sync = game:GetService("ServerStorage"):FindFirstChild("M18Sync")
assert(sync, "import sync.rbxm into ServerStorage first")

local PLACES = {
	{ "Server", game:GetService("ServerScriptService"), "Server" },
	{ "Client", Scripts, "Client" },
	{ "Shared", Store, "Shared" },
	{ "HatchTests", Store, "HatchTests" },
	{ "DevMeshData", Store, "HatchDevMeshes" },
	{ "DevMeshLoader", game:GetService("ReplicatedFirst"), "HatchDevMeshes" },
}
local moved = {}
for _, place in PLACES do
	local new = sync:FindFirstChild(place[1])
	assert(new, place[1] .. " is missing in sync.rbxm")
	for _, old in place[2]:GetChildren() do
		if old.Name == place[3] then
			old:Destroy()
		end
	end
	new.Name = place[3]
	new.Parent = place[2]
	table.insert(moved, `{place[3]} ({#new:GetDescendants()})`)
end
sync:Destroy()
return "synced: " .. table.concat(moved, ", ")
