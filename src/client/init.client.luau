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
local SCAN_FOLDERS = { "Controllers", "ParkourEngine", "AI", "Performance", "UI" }

local function collectControllers(): { LoadedController }
	local loaded: { LoadedController } = {}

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
				continue
			end

			local lifecycle = required :: Types.ModuleLifecycle
			-- Pure helper/view libraries inside UI/ParkourEngine without Init/Start are skipped cleanly
			if folderName ~= "Controllers" and lifecycle.Init == nil and lifecycle.Start == nil then
				continue
			end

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
