--!strict
-- Run on the CLIENT once, before server_bugs.luau. Remembers what the server sends, so the server test can ask what
-- the player was really told. Uses the unused server -> client direction of an existing RemoteFunction.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("Remotes")

type Message = { Name: string, Payload: { [string]: any } }

local MAX_MESSAGES = 200
local messages: { Message } = {}

local RECORDED =
	{ "Pupu_EggHatched", "Pupu_HeistAlert", "Pupu_ProgressionNotice", "Pupu_FTUEStateSync" }
for _, name in RECORDED do
	local remote = remotes:WaitForChild(name) :: RemoteEvent
	remote.OnClientEvent:Connect(function(payload: unknown)
		if typeof(payload) == "table" then
			table.insert(messages, { Name = name, Payload = payload :: any })
			if #messages > MAX_MESSAGES then
				table.remove(messages, 1)
			end
		end
	end)
end

local bridge = remotes:WaitForChild("Pupu_RequestInitialState") :: RemoteFunction
-- ("Fire", remote name, ...) sends a remote like the real client does; anything else returns the messages
bridge.OnClientInvoke = function(command: unknown, name: unknown, ...: any): any
	if command == "Fire" then
		(remotes:WaitForChild(name :: string) :: RemoteEvent):FireServer(...)
		return true
	end
	local result = messages
	messages = {}
	return result
end

return "recording"
