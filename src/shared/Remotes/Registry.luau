--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local REMOTES_FOLDER_NAME = "Remotes"

export type ModuleLifecycle = {
	Order: number?,
	Init: (() -> ())?,
	Start: (() -> ())?,
	OnPlayerAdded: ((Player) -> ())?,
	OnPlayerRemoving: ((Player) -> ())?,
	OnShutdown: (() -> ())?,
}

local RemoteNames = table.freeze({
	RequestMissionAction = "RequestMissionAction",
	RequestCollectItem = "RequestCollectItem",
	RequestCatchTarget = "RequestCatchTarget",
	RequestTeleport = "RequestTeleport",
	RequestBuyUpgrade = "RequestBuyUpgrade",
	RequestHatchEgg = "RequestHatchEgg",
	RequestTogglePet = "RequestTogglePet",
	ProfileUpdated = "ProfileUpdated",
	EquippedPetsSync = "EquippedPetsSync",
	ToastNotification = "ToastNotification",
})

local CollectionTags = table.freeze({
	PatrickNpc = "PatrickNpc",
	WorldPortal = "WorldPortal",
	ParkourCheckpoint = "ParkourCheckpoint",
	ParkourGoal = "ParkourGoal",
	KillBrick = "KillBrick",
	MovingPlatform = "MovingPlatform",
	MissionCollectible = "MissionCollectible",
	ChaseTargetRoot = "ChaseTargetRoot",
	UpgradeStation = "UpgradeStation",
	PetEggStand = "PetEggStand",
})

local Limits = table.freeze({
	MaxInteractDistanceStuds = 18,
	CatchDistanceStuds = 14,
	DefaultCooldownSeconds = 0.25,
	TeleportCooldownSeconds = 0.75,
	MaxEquippedPets = 3,
	World2RequiredMissions = 3,
	StudsPerMeter = 1 / 0.28,
	MetersPerStud = 0.28,
})

local Registry = {
	RemoteNames = RemoteNames,
	CollectionTags = CollectionTags,
	Limits = Limits,
}

function Registry.GetOrCreateFolder(): Folder
	local existing = ReplicatedStorage:FindFirstChild(REMOTES_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end

	local folder = Instance.new("Folder")
	folder.Name = REMOTES_FOLDER_NAME
	folder.Parent = ReplicatedStorage
	return folder
end

function Registry.GetOrCreateEvent(name: string): RemoteEvent
	local folder = Registry.GetOrCreateFolder()
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end

	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = folder
	return event
end

function Registry.WaitForEvent(name: string, timeoutSeconds: number?): RemoteEvent?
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

function Registry.CreateAllRemotes(): ()
	Registry.GetOrCreateFolder()
	for _, remoteName in pairs(RemoteNames) do
		Registry.GetOrCreateEvent(remoteName)
	end
end

return table.freeze(Registry)
