--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

type ModuleLifecycle = Registry.ModuleLifecycle

type LoadedEntry = {
	Name: string,
	Order: number,
	Module: ModuleLifecycle,
}

local DEFAULT_ORDER = 100
local AUTO_LOAD_FOLDERS = { "Worlds", "Services" }

local loadedModules: { LoadedEntry } = {}

local function safeInvoke(moduleName: string, hookName: string, fn: (...any) -> (), ...: any)
	local ok, err = pcall(fn, ...)
	if not ok then
		warn(
			string.format("[ServerBootstrap] %s.%s failed: %s", moduleName, hookName, tostring(err))
		)
	end
end

local function loadFolderModules(folderName: string)
	local folder = script:FindFirstChild(folderName)
	if not folder then
		return
	end

	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("ModuleScript") then
			local ok, result = pcall(require, child)
			if not ok then
				warn(
					string.format(
						"[ServerBootstrap] Failed to require %s.%s: %s",
						folderName,
						child.Name,
						tostring(result)
					)
				)
			elseif typeof(result) == "table" then
				local mod = result :: ModuleLifecycle
				local rawOrder = mod.Order
				local order = if typeof(rawOrder) == "number" then rawOrder else DEFAULT_ORDER
				table.insert(loadedModules, {
					Name = string.format("%s.%s", folderName, child.Name),
					Order = order,
					Module = mod,
				})
			end
		end
	end
end

local function onPlayerAdded(player: Player)
	for _, entry in ipairs(loadedModules) do
		local handler = entry.Module.OnPlayerAdded
		if typeof(handler) == "function" then
			task.spawn(safeInvoke, entry.Name, "OnPlayerAdded", handler, player)
		end
	end
end

local function onPlayerRemoving(player: Player)
	for index = #loadedModules, 1, -1 do
		local entry = loadedModules[index]
		local handler = entry.Module.OnPlayerRemoving
		if typeof(handler) == "function" then
			safeInvoke(entry.Name, "OnPlayerRemoving", handler, player)
		end
	end
end

local function onShutdown()
	local remaining = 0
	for index = #loadedModules, 1, -1 do
		local entry = loadedModules[index]
		local handler = entry.Module.OnShutdown
		if typeof(handler) == "function" then
			remaining += 1
			task.spawn(function()
				safeInvoke(entry.Name, "OnShutdown", handler)
				remaining -= 1
			end)
		end
	end

	local deadline = os.clock() + 10
	while remaining > 0 and os.clock() < deadline do
		task.wait(0.05)
	end
end

local function bootstrap()
	Registry.CreateAllRemotes()

	for _, folderName in ipairs(AUTO_LOAD_FOLDERS) do
		loadFolderModules(folderName)
	end

	table.sort(loadedModules, function(a: LoadedEntry, b: LoadedEntry): boolean
		if a.Order ~= b.Order then
			return a.Order < b.Order
		end
		return a.Name < b.Name
	end)

	for _, entry in ipairs(loadedModules) do
		local initFn = entry.Module.Init
		if typeof(initFn) == "function" then
			safeInvoke(entry.Name, "Init", initFn)
		end
	end

	for _, entry in ipairs(loadedModules) do
		local startFn = entry.Module.Start
		if typeof(startFn) == "function" then
			safeInvoke(entry.Name, "Start", startFn)
		end
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	game:BindToClose(onShutdown)

	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, player)
	end

	print(
		string.format(
			"[PatricksMemeParkour Server] Bootstrapped %d modules (Remotes ready)",
			#loadedModules
		)
	)
end

bootstrap()
