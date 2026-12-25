--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

local Services = script:WaitForChild("Services")
local HelloService = require(Services:WaitForChild("HelloService") :: ModuleScript)

local sessions: { [Player]: Types.PlayerSession } = {}

local function onPlayerAdded(player: Player)
	sessions[player] = {
		UserId = player.UserId,
		JoinedAt = os.clock(),
		LastActionAt = 0,
	}
	print(string.format("[HelloService] %s", HelloService.GetGreeting(player.Name)))
end

local function onPlayerRemoving(player: Player)
	sessions[player] = nil
end

local function bootstrap()
	Remotes.GetOrCreateFolder()
	HelloService.Init()
	HelloService.Start()

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	print(string.format("[%s Server v%s] Bootstrapped", Config.AppName, Config.Version))
end

bootstrap()
