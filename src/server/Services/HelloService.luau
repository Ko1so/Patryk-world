--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)

export type HelloServiceApi = {
	Init: () -> (),
	Start: () -> (),
	GetGreeting: (playerName: string) -> string,
}

local initialized = false
local started = false

local HelloService = {}

function HelloService.GetGreeting(playerName: string): string
	return string.format(
		"Hello, %s! Welcome to %s v%s.",
		playerName,
		Config.AppName,
		Config.Version
	)
end

function HelloService.Init()
	if initialized then
		return
	end
	initialized = true
end

function HelloService.Start()
	if started then
		return
	end
	if not initialized then
		HelloService.Init()
	end
	started = true
	print(string.format("[HelloService] Ready — %s", HelloService.GetGreeting("Roblox Studio")))
end

return table.freeze(HelloService) :: HelloServiceApi
