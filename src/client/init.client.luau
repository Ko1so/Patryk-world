--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

type ModuleLifecycle = Registry.ModuleLifecycle

type LoadedController = {
	Name: string,
	Order: number,
	Module: ModuleLifecycle,
}

local DEFAULT_ORDER = 100

local controllers: { LoadedController } = {}

local function safeInvoke(controllerName: string, hookName: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn(
			string.format(
				"[ClientBootstrap] %s.%s failed: %s",
				controllerName,
				hookName,
				tostring(err)
			)
		)
	end
end

local function loadControllers()
	local folder = script:FindFirstChild("Controllers")
	if not folder then
		return
	end

	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("ModuleScript") then
			local ok, result = pcall(require, child)
			if not ok then
				warn(
					string.format(
						"[ClientBootstrap] Failed to require Controllers.%s: %s",
						child.Name,
						tostring(result)
					)
				)
			elseif typeof(result) == "table" then
				local mod = result :: ModuleLifecycle
				local rawOrder = mod.Order
				local order = if typeof(rawOrder) == "number" then rawOrder else DEFAULT_ORDER
				table.insert(controllers, {
					Name = child.Name,
					Order = order,
					Module = mod,
				})
			end
		end
	end
end

local function bootstrap()
	loadControllers()

	table.sort(controllers, function(a: LoadedController, b: LoadedController): boolean
		if a.Order ~= b.Order then
			return a.Order < b.Order
		end
		return a.Name < b.Name
	end)

	for _, entry in ipairs(controllers) do
		local initFn = entry.Module.Init
		if typeof(initFn) == "function" then
			safeInvoke(entry.Name, "Init", initFn)
		end
	end

	for _, entry in ipairs(controllers) do
		local startFn = entry.Module.Start
		if typeof(startFn) == "function" then
			safeInvoke(entry.Name, "Start", startFn)
		end
	end

	print(string.format("[PatricksMemeParkour Client] Bootstrapped %d controllers", #controllers))
end

bootstrap()
