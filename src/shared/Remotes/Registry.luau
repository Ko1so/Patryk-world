--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.Parent:WaitForChild("Config") :: ModuleScript)

local REMOTES_FOLDER_NAME = "Remotes"

local RemoteNames = table.freeze({
	-- Client -> Server
	RequestTeleport = "RequestTeleport",
	RequestFireWeapon = "RequestFireWeapon",
	RequestUseGadget = "RequestUseGadget",
	RequestCollectCoin = "RequestCollectCoin",
	RequestBossHitPlayer = "RequestBossHitPlayer",
	RequestBuyGear = "RequestBuyGear",
	RequestEquipGear = "RequestEquipGear",
	RequestStartBossRush = "RequestStartBossRush",

	-- Server -> Client
	ProfileUpdated = "ProfileUpdated",
	StateChanged = "StateChanged",
	ApplyDisruption = "ApplyDisruption",
	BossStateSync = "BossStateSync",
	EquippedGearSync = "EquippedGearSync",
	ToastNotification = "ToastNotification",
	CollectibleCollected = "CollectibleCollected",
})

local CollectionTags = table.freeze({
	Checkpoint = "Checkpoint",
	KillBrick = "KillBrick",
	SpeedPad = "SpeedPad",
	BouncePad = "BouncePad",
	Coin = "Coin",
	ItemBox = "ItemBox",
	MovingPlatform = "MovingPlatform",
	BossTrigger = "BossTrigger",
	BossLoopStart = "BossLoopStart",
	BossLoopEnd = "BossLoopEnd",
	WorldPortal = "WorldPortal",
	BossRushPortal = "BossRushPortal",
	ShoeShop = "ShoeShop",
	WeaponShop = "WeaponShop",
	PetShop = "PetShop",
})

local Limits = table.freeze({
	MaxInteractDistanceStuds = Config.MaxInteractDistanceStuds,
	DefaultCooldownSeconds = Config.DefaultActionCooldownSeconds,
	TeleportCooldownSeconds = Config.TeleportCooldownSeconds,
	MaxEquippedPets = Config.MaxEquippedPets,
	AntiStunlockSeconds = Config.AntiStunlockSeconds,
	BossHitInvulnSeconds = Config.BossHitInvulnSeconds,
	DefaultBossHearts = Config.DefaultBossHearts,
	StudsPerMeter = Config.StudsPerMeter,
	MetersPerStud = Config.MetersPerStud,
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

function Registry.CreateAllRemotes()
	Registry.GetOrCreateFolder()
	for _, remoteName in RemoteNames do
		Registry.GetOrCreateEvent(remoteName)
	end
end

return table.freeze(Registry)
