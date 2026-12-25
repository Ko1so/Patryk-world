--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local REMOTES_FOLDER_NAME = "Remotes"

local Remotes = {}

function Remotes.GetOrCreateFolder(): Folder
	local existing = ReplicatedStorage:FindFirstChild(REMOTES_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end

	local folder = Instance.new("Folder")
	folder.Name = REMOTES_FOLDER_NAME
	folder.Parent = ReplicatedStorage
	return folder
end

function Remotes.GetOrCreateEvent(name: string): RemoteEvent
	local folder = Remotes.GetOrCreateFolder()
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end

	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = folder
	return event
end

function Remotes.WaitForEvent(name: string, timeoutSeconds: number?): RemoteEvent?
	local timeout = timeoutSeconds or 10
	local folder = ReplicatedStorage:WaitForChild(REMOTES_FOLDER_NAME, timeout)
	if not folder or not folder:IsA("Folder") then
		return nil
	end

	local event = folder:WaitForChild(name, timeout)
	if event and event:IsA("RemoteEvent") then
		return event
	end

	return nil
end

return Remotes
