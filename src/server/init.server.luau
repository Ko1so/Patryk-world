--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local NetFolder = Shared:FindFirstChild("Net")
local PupuRemotes = if NetFolder and NetFolder:FindFirstChild("Remotes")
	then require(NetFolder:FindFirstChild("Remotes") :: ModuleScript)
	else nil
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

type LoadedModule = {
	Name: string,
	Order: number,
	Module: Types.ModuleLifecycle,
}

local SCAN_FOLDERS = { "Services", "Worlds" }
local DEFAULT_ORDER = 100

local function collectModules(): { LoadedModule }
	local loaded: { LoadedModule } = {}

	for _, folderName in SCAN_FOLDERS do
		local folder = script:FindFirstChild(folderName)
		if not folder then
			continue
		end

		for _, child in folder:GetChildren() do
			if not child:IsA("ModuleScript") then
				continue
			end

			local required = (require :: any)(child)
			if typeof(required) ~= "table" then
				warn(
					string.format(
						"[Server] Skipped '%s.%s' (did not return a table)",
						folderName,
						child.Name
					)
				)
				continue
			end

			local lifecycle = required :: Types.ModuleLifecycle
			local order = if typeof(lifecycle.Order) == "number"
				then lifecycle.Order
				else DEFAULT_ORDER

			table.insert(loaded, {
				Name = string.format("%s.%s", folderName, child.Name),
				Order = order,
				Module = lifecycle,
			})
		end
	end

	table.sort(loaded, function(a: LoadedModule, b: LoadedModule): boolean
		if a.Order ~= b.Order then
			return a.Order < b.Order
		end
		return a.Name < b.Name
	end)

	return loaded
end

local function bootstrap()
	Registry.CreateAllRemotes()
	if PupuRemotes and typeof(PupuRemotes.EnsureAll) == "function" then
		PupuRemotes.EnsureAll()
	end

	local modules = collectModules()

	for _, entry in modules do
		if entry.Module.Init then
			entry.Module.Init()
		end
	end

	for _, entry in modules do
		if entry.Module.Start then
			entry.Module.Start()
		end
	end

	local function handlePlayerAdded(player: Player)
		for _, entry in modules do
			local onAdded = entry.Module.OnPlayerAdded
			if onAdded then
				local ok, err = pcall(onAdded, player)
				if not ok then
					warn(
						string.format(
							"[Server] OnPlayerAdded error in %s: %s",
							entry.Name,
							tostring(err)
						)
					)
				end
			end
		end
	end

	local function handlePlayerRemoving(player: Player)
		for index = #modules, 1, -1 do
			local entry = modules[index]
			local onRemoving = entry.Module.OnPlayerRemoving
			if onRemoving then
				local ok, err = pcall(onRemoving, player)
				if not ok then
					warn(
						string.format(
							"[Server] OnPlayerRemoving error in %s: %s",
							entry.Name,
							tostring(err)
						)
					)
				end
			end
		end
	end

	Players.PlayerAdded:Connect(function(player: Player)
		task.spawn(handlePlayerAdded, player)
	end)

	Players.PlayerRemoving:Connect(handlePlayerRemoving)

	for _, player in Players:GetPlayers() do
		task.spawn(handlePlayerAdded, player)
	end

	game:BindToClose(function()
		for index = #modules, 1, -1 do
			local entry = modules[index]
			local onShutdown = entry.Module.OnShutdown
			if onShutdown then
				local ok, err = pcall(onShutdown)
				if not ok then
					warn(
						string.format(
							"[Server] OnShutdown error in %s: %s",
							entry.Name,
							tostring(err)
						)
					)
				end
			end
		end
	end)

	print(
		string.format(
			"[%s Server v%s] Bootstrapped (%d modules)",
			Config.AppName,
			Config.Version,
			#modules
		)
	)
end

bootstrap()
