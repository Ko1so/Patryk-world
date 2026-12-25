--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

type LoadedController = {
	Name: string,
	Order: number,
	Module: Types.ModuleLifecycle,
}

local DEFAULT_ORDER = 100

local function collectControllers(): { LoadedController }
	local loaded: { LoadedController } = {}
	local controllersFolder = script:FindFirstChild("Controllers")
	if not controllersFolder then
		return loaded
	end

	for _, child in controllersFolder:GetChildren() do
		if not child:IsA("ModuleScript") then
			continue
		end

		local required = (require :: any)(child)
		if typeof(required) ~= "table" then
			warn(
				string.format(
					"[Client] Skipped 'Controllers.%s' (did not return a table)",
					child.Name
				)
			)
			continue
		end

		local lifecycle = required :: Types.ModuleLifecycle
		local order = if typeof(lifecycle.Order) == "number" then lifecycle.Order else DEFAULT_ORDER

		table.insert(loaded, {
			Name = child.Name,
			Order = order,
			Module = lifecycle,
		})
	end

	table.sort(loaded, function(a: LoadedController, b: LoadedController): boolean
		if a.Order ~= b.Order then
			return a.Order < b.Order
		end
		return a.Name < b.Name
	end)

	return loaded
end

local function bootstrap()
	local controllers = collectControllers()

	for _, entry in controllers do
		if entry.Module.Init then
			entry.Module.Init()
		end
	end

	for _, entry in controllers do
		if entry.Module.Start then
			entry.Module.Start()
		end
	end

	print(
		string.format(
			"[%s Client v%s] Bootstrapped (%d controllers)",
			Config.AppName,
			Config.Version,
			#controllers
		)
	)
end

bootstrap()
