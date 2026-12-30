--!strict
-- Centralized, typed RemoteEvent / UnreliableRemoteEvent / RemoteFunction registry for PUPUPOMPPU.
-- Automatically creates all required instances in ReplicatedStorage/Remotes on the server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

local EventNames = table.freeze({
	-- Lobby / Safe Home (Lane A)
	ProfileSync = "Pupu_ProfileSync",
	PlotsSync = "Pupu_PlotsSync",
	RequestCollectCash = "Pupu_RequestCollectCash",
	RequestPlaceEggInIncubator = "Pupu_RequestPlaceEggInIncubator",
	RequestClaimIncubator = "Pupu_RequestClaimIncubator",
	EggHatched = "Pupu_EggHatched",
	RequestBuyLegUpgrade = "Pupu_RequestBuyLegUpgrade",
	RequestEquipLegUpgrade = "Pupu_RequestEquipLegUpgrade",
	RequestBuyGear = "Pupu_RequestBuyGear",
	RequestBuyEgg = "Pupu_RequestBuyEgg",
	RequestEquipTrail = "Pupu_RequestEquipTrail",
	RequestBuyDance = "Pupu_RequestBuyDance",
	RequestEquipDance = "Pupu_RequestEquipDance",
	RequestToggleEquipPet = "Pupu_RequestToggleEquipPet",
	RequestEquipBestPets = "Pupu_RequestEquipBestPets",
	RequestUpgradePetSlots = "Pupu_RequestUpgradePetSlots",
	GamepassSync = "Pupu_GamepassSync",
	RequestPromptGamepass = "Pupu_RequestPromptGamepass",
	GamepassNotice = "Pupu_GamepassNotice",
	RequestPromptDevProduct = "Pupu_RequestPromptDevProduct",
	DevProductNotice = "Pupu_DevProductNotice",
	ServerBoostSync = "Pupu_ServerBoostSync",
	PlaytimeGiftsSync = "Pupu_PlaytimeGiftsSync",
	RequestClaimPlaytimeGift = "Pupu_RequestClaimPlaytimeGift",
	RequestFusePets = "Pupu_RequestFusePets",
	PetFuseResult = "Pupu_PetFuseResult",
	VipChestSync = "Pupu_VipChestSync",
	ExtractionCelebration = "Pupu_ExtractionCelebration",
	NoCampRelocate = "Pupu_NoCampRelocate",

	-- Jump / Sky Heist / Steal PvP (Lane B)
	RequestBounceLaunch = "Pupu_RequestBounceLaunch",
	RequestTrainPower = "Pupu_RequestTrainPower",
	RequestStopTraining = "Pupu_RequestStopTraining",
	RequestUpgradeDancePad = "Pupu_RequestUpgradeDancePad",
	RequestDanceBoostClick = "Pupu_RequestDanceBoostClick",
	DanceOverdriveSync = "Pupu_DanceOverdriveSync",
	TrainingSessionChanged = "Pupu_TrainingSessionChanged",
	PowerTrained = "Pupu_PowerTrained",
	SkyLaunchApproved = "Pupu_SkyLaunchApproved",
	RequestClaimApexEgg = "Pupu_RequestClaimApexEgg",
	RequestInterceptLaunch = "Pupu_RequestInterceptLaunch",
	RequestPickupEgg = "Pupu_RequestPickupEgg",
	RequestUseTool = "Pupu_RequestUseTool",
	SkyDropApproved = "Pupu_SkyDropApproved",
	InterceptApproved = "Pupu_InterceptApproved",
	CarriedEggSync = "Pupu_CarriedEggSync",
	HeistAlert = "Pupu_HeistAlert",
	CombatFeedback = "Pupu_CombatFeedback",
	MythicTimerSync = "Pupu_MythicTimerSync",
	RunZoneChanged = "Pupu_RunZoneChanged",

	-- Tachyon Flow & AI (Lane C)
	FlowStateSync = "Pupu_FlowStateSync",

	-- [DEV 1] Live Intercept Alert PvP, Clutch Steal VFX & Guided 60s FTUE
	InterceptAlert = "Pupu_InterceptAlert",
	RequestIntercept = "Pupu_RequestIntercept",
	ClutchStealVFX = "Pupu_ClutchStealVFX",
	FTUEStateSync = "Pupu_FTUEStateSync",

	-- [DEV 2] Economy, Global Restock Shop, Rebirth, Pet Enchant, Lock & Index Milestones
	RequestBuyRestockItem = "Pupu_RequestBuyRestockItem",
	RestockShopSync = "Pupu_RestockShopSync",
	RequestRebirth = "Pupu_RequestRebirth",
	RebirthResult = "Pupu_RebirthResult",
	RequestEnchantPet = "Pupu_RequestEnchantPet",
	EnchantPetResult = "Pupu_EnchantPetResult",
	RequestTogglePetLock = "Pupu_RequestTogglePetLock",
	RequestClaimIndexMilestone = "Pupu_RequestClaimIndexMilestone",
	IndexMilestoneResult = "Pupu_IndexMilestoneResult",
	-- [M15 DEV 2] Player Level, incubator slots, Pet Leveling & Overclock Lab
	BuyIncubatorSlot = "Pupu_BuyIncubatorSlot",
	ProgressionNotice = "Pupu_ProgressionNotice",
	FeedPetXP = "Pupu_FeedPetXP",
	PetLevelResult = "Pupu_PetLevelResult",
	OverclockBreed = "Pupu_OverclockBreed",
	OverclockBreedResult = "Pupu_OverclockBreedResult",
	RollPetEnchant = "Pupu_RollPetEnchant",
	OverclockEnchant = "Pupu_OverclockEnchant",
	RequestProgressionSnapshot = "Pupu_RequestProgressionSnapshot",
	ProgressionSnapshotSync = "Pupu_ProgressionSnapshotSync",

	-- [DEV 3] Monetization, live events & social
	PurchaseDisclosure = "Pupu_PurchaseDisclosure",
	ConfirmDisclosedPurchase = "Pupu_ConfirmDisclosedPurchase",
	RequestGiftProduct = "Pupu_RequestGiftProduct",
	ForeverPackSync = "Pupu_ForeverPackSync",
	RequestForeverPackStep = "Pupu_RequestForeverPackStep",
	SeasonPassSync = "Pupu_SeasonPassSync",
	RequestClaimSeasonTier = "Pupu_RequestClaimSeasonTier",
	RequestEventAdminAction = "Pupu_RequestEventAdminAction",

	-- [M15 DEV 1] Hot Streak Restore (12s offer, prompt request, dismiss)
	StreakRestoreOfferEvent = "StreakRestoreOfferEvent",
	RequestStreakRestorePrompt = "RequestStreakRestorePrompt",
	DismissStreakRestore = "DismissStreakRestore",

	-- [M15 DEV 3] Active Buddy 3D follower & Bounty visual sync
	SetActiveBuddy = "SetActiveBuddy",
	ActiveBuddySyncEvent = "ActiveBuddySyncEvent",
	BountyStateSyncEvent = "BountyStateSyncEvent",

	-- M17-02: the client sends its whole settings table
	RequestSaveSettings = "Pupu_RequestSaveSettings",
})

local UnreliableEventNames = table.freeze({
	AIGuardSnapshots = "Pupu_AIGuardSnapshots",
})

local FunctionNames = table.freeze({
	RequestInitialState = "Pupu_RequestInitialState",
})

local CollectionTags = table.freeze({
	OneWayWall = "OneWayWall",
	BouncePad = "BouncePad",
	LegTrainingPad = "LegTrainingPad",
	PlotTrainingPad = "PlotTrainingPad",
	ChaserInterceptPad = "ChaserInterceptPad",
	WallRun = "WallRun",
	SlideGate = "SlideGate",
	VaultBlock = "VaultBlock",
	BoostRamp = "BoostRamp",
	TrackBounce = "TrackBounce",
	TrackLettucePoint = "TrackLettucePoint",
	NoCampZone = "NoCampZone",
	ExtractionPortal = "ExtractionPortal",
	EggSpawnAnchor = "EggSpawnAnchor",
	ShopLegs = "Shop_Legs",
	ShopGear = "Shop_Gear",
	BoardEggIndex = "Board_EggIndex",
})

local CollisionGroups = table.freeze({
	SafeZone = "SafeZone",
	InRun = "InRun",
	OneWayReturnWall = "OneWayReturnWall",
	AIGuard = "AIGuard",
	DroppedEgg = "DroppedEgg",
})

local function getOrCreateFolder(): Folder
	local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	if RunService:IsServer() then
		local folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
		return folder
	end
	return ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

local Remotes = {
	EventNames = EventNames,
	UnreliableEventNames = UnreliableEventNames,
	FunctionNames = FunctionNames,
	Tags = CollectionTags,
	CollisionGroups = CollisionGroups,
}

function Remotes.GetEvent(name: string): RemoteEvent
	local folder = getOrCreateFolder()
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end
	if RunService:IsServer() then
		local ev = Instance.new("RemoteEvent")
		ev.Name = name
		ev.Parent = folder
		return ev
	end
	return folder:WaitForChild(name) :: RemoteEvent
end

function Remotes.GetUnreliableEvent(name: string): UnreliableRemoteEvent
	local folder = getOrCreateFolder()
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA("UnreliableRemoteEvent") then
		return existing
	end
	if RunService:IsServer() then
		local ev = Instance.new("UnreliableRemoteEvent")
		ev.Name = name
		ev.Parent = folder
		return ev
	end
	return folder:WaitForChild(name) :: UnreliableRemoteEvent
end

function Remotes.GetFunction(name: string): RemoteFunction
	local folder = getOrCreateFolder()
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA("RemoteFunction") then
		return existing
	end
	if RunService:IsServer() then
		local fn = Instance.new("RemoteFunction")
		fn.Name = name
		fn.Parent = folder
		return fn
	end
	return folder:WaitForChild(name) :: RemoteFunction
end

function Remotes.WaitForEvent(name: string, timeoutSeconds: number?): RemoteEvent?
	local folder = getOrCreateFolder()
	local inst = folder:WaitForChild(name, timeoutSeconds or 10)
	if inst and inst:IsA("RemoteEvent") then
		return inst
	end
	return nil
end

function Remotes.WaitForUnreliableEvent(
	name: string,
	timeoutSeconds: number?
): UnreliableRemoteEvent?
	local folder = getOrCreateFolder()
	local inst = folder:WaitForChild(name, timeoutSeconds or 10)
	if inst and inst:IsA("UnreliableRemoteEvent") then
		return inst
	end
	return nil
end

function Remotes.EnsureAll()
	if not RunService:IsServer() then
		return
	end
	getOrCreateFolder()
	for _, name in EventNames do
		Remotes.GetEvent(name)
	end
	for _, name in UnreliableEventNames do
		Remotes.GetUnreliableEvent(name)
	end
	for _, name in FunctionNames do
		Remotes.GetFunction(name)
	end
end

return table.freeze(Remotes)
