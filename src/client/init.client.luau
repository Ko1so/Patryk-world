--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)

local function bootstrap()
	print(string.format("[%s Client v%s] Bootstrapped", Config.AppName, Config.Version))
end

bootstrap()
