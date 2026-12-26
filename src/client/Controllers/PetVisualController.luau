--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local UIFolder = ClientRoot:WaitForChild("UI")
local PetModelFactory = require(UIFolder:WaitForChild("PetModelFactory") :: ModuleScript)
local BossClientController =
	require(script.Parent:WaitForChild("BossClientController") :: ModuleScript)
local StateController = require(script.Parent:WaitForChild("StateController") :: ModuleScript)

type ActivePetEntry = {
	PetId: string,
	Visual: PetModelFactory.PetVisualModel,
	CurrentCFrame: CFrame,
	SlotIndex: number,
	NextAssistShotAt: number,
}

local SLOT_OFFSETS: { Vector3 } = {
	Vector3.new(-3.2, 2.2, 3.4),
	Vector3.new(3.2, 2.2, 3.4),
	Vector3.new(0, 3.8, 4.4),
}

local ASSIST_BOLT_POOL_SIZE = 6
local ASSIST_SHOT_INTERVAL_SECONDS = 1.15
local ASSIST_BOLT_DURATION = 0.14
local ASSIST_FADE_INFO =
	TweenInfo.new(ASSIST_BOLT_DURATION, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local HIDDEN_CFRAME = CFrame.new(0, -10000, 0)

local localPlayer = Players.LocalPlayer

local visualsFolder: Folder? = nil
local playerPets: { [number]: { ActivePetEntry } } = {}
local latestSyncedPetIds: { [number]: { string } } = {}

local assistBolts: { Part } = {}
local assistBoltCursor = 1

local connections: { RBXScriptConnection } = {}
local renderConnection: RBXScriptConnection? = nil
local unsubscribeState: (() -> ())? = nil

local function ensureVisualsFolder(): Folder
	local parent: Instance = workspace.CurrentCamera or workspace
	if visualsFolder and visualsFolder.Parent == parent then
		return visualsFolder
	end

	if visualsFolder then
		visualsFolder:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "ClientPetVisuals"
	folder.Parent = parent
	visualsFolder = folder

	-- Pre-allocate pooled assist bolts (zero per-frame Instance.new/Destroy)
	table.clear(assistBolts)
	for index = 1, ASSIST_BOLT_POOL_SIZE do
		local bolt = Instance.new("Part")
		bolt.Name = "PetAssistBolt_" .. tostring(index)
		bolt.Anchored = true
		bolt.CanCollide = false
		bolt.CanTouch = false
		bolt.CanQuery = false
		bolt.CastShadow = false
		bolt.Material = Enum.Material.Neon
		bolt.Size = Vector3.new(0.18, 0.18, 1)
		bolt.Transparency = 1
		bolt.CFrame = HIDDEN_CFRAME
		bolt.Parent = folder
		assistBolts[index] = bolt
	end
	assistBoltCursor = 1

	return folder
end

local function spawnAssistBolt(origin: Vector3, targetPos: Vector3, color: Color3)
	if #assistBolts == 0 then
		return
	end

	local delta = targetPos - origin
	local length = math.clamp(delta.Magnitude, 1, 140)
	local mid = origin + delta.Unit * (length * 0.5)

	local bolt = assistBolts[assistBoltCursor]
	assistBoltCursor = (assistBoltCursor % #assistBolts) + 1

	bolt.Color = color
	bolt.Size = Vector3.new(0.18, 0.18, length)
	bolt.CFrame = CFrame.lookAt(mid, targetPos)
	bolt.Transparency = 0.05

	local tween = TweenService:Create(bolt, ASSIST_FADE_INFO, { Transparency = 1 })
	tween.Completed:Once(function()
		if bolt.Transparency >= 0.99 then
			bolt.CFrame = HIDDEN_CFRAME
		end
	end)
	tween:Play()
end

local function clearPetsForUser(userId: number)
	local list = playerPets[userId]
	if not list then
		return
	end
	for _, entry in list do
		if entry.Visual.Model.Parent ~= nil then
			entry.Visual.Model:Destroy()
		end
	end
	playerPets[userId] = nil
end

local function petListMatches(existing: { ActivePetEntry }?, petIds: { string }): boolean
	if not existing or #existing ~= #petIds then
		return false
	end
	for index, petId in petIds do
		if existing[index].PetId ~= petId then
			return false
		end
	end
	return true
end

local function getCharacterRoot(player: Player): BasePart?
	local char = player.Character
	if not char then
		return nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function applyPetsForUser(userId: number, rawPetIds: { string })
	local clamped: { string } = {}
	for index = 1, math.min(#rawPetIds, Config.MaxEquippedPets) do
		local id = rawPetIds[index]
		if typeof(id) == "string" and #id > 0 then
			table.insert(clamped, id)
		end
	end

	latestSyncedPetIds[userId] = clamped

	if petListMatches(playerPets[userId], clamped) then
		return
	end

	clearPetsForUser(userId)
	if #clamped == 0 then
		return
	end

	local folder = ensureVisualsFolder()
	local owner = Players:GetPlayerByUserId(userId)
	local ownerRoot = if owner then getCharacterRoot(owner) else nil
	local now = os.clock()

	local entries: { ActivePetEntry } = table.create(#clamped)
	for slotIndex, petId in clamped do
		local visual = PetModelFactory.Create(petId, folder)
		local offset = SLOT_OFFSETS[slotIndex] or SLOT_OFFSETS[1]
		local startCFrame = if ownerRoot
			then ownerRoot.CFrame * CFrame.new(offset)
			else HIDDEN_CFRAME
		PetModelFactory.SetPose(visual, startCFrame)

		entries[slotIndex] = {
			PetId = petId,
			Visual = visual,
			CurrentCFrame = startCFrame,
			SlotIndex = slotIndex,
			NextAssistShotAt = now + 0.35 * slotIndex,
		}
	end

	playerPets[userId] = entries
end

local function onEquippedGearSync(raw: unknown)
	if typeof(raw) ~= "table" then
		return
	end

	local seenUsers: { [number]: boolean } = {}
	for rawUserId, rawEntry in raw :: { [unknown]: unknown } do
		local userId: number? = if typeof(rawUserId) == "number"
			then rawUserId
			elseif typeof(rawUserId) == "string" then tonumber(rawUserId)
			else nil
		if userId and typeof(rawEntry) == "table" then
			seenUsers[userId] = true
			local rawPets = (rawEntry :: { [string]: unknown }).PetIds
			local ids: { string } = {}
			if typeof(rawPets) == "table" then
				for _, item in rawPets :: { unknown } do
					if typeof(item) == "string" then
						table.insert(ids, item)
					end
				end
			end
			applyPetsForUser(userId, ids)
		end
	end

	-- Remove visuals for players no longer in sync map
	for userId in playerPets do
		if not seenUsers[userId] and userId ~= localPlayer.UserId then
			clearPetsForUser(userId)
			latestSyncedPetIds[userId] = nil
		end
	end
end

local function syncLocalPetsFromProfile(profile: Types.PlayerProfile)
	local ids: { string } = {}
	for _, petInst in profile.OwnedPets do
		if petInst.Equipped then
			table.insert(ids, petInst.PetId)
		end
	end
	applyPetsForUser(localPlayer.UserId, ids)
end

local function onRenderStepped(dt: number)
	local now = os.clock()
	local lerpAlpha = 1 - math.exp(-8.5 * math.clamp(dt, 0, 0.1))

	local bossActive = BossClientController.IsBossActive()
	local bossCore = if bossActive then BossClientController.GetBossCorePart() else nil

	for userId, entries in playerPets do
		local owner = Players:GetPlayerByUserId(userId)
		local root = if owner then getCharacterRoot(owner) else nil
		if not root then
			for _, entry in entries do
				PetModelFactory.SetPose(entry.Visual, HIDDEN_CFRAME)
			end
			continue
		end

		local isLocal = owner == localPlayer

		for _, entry in entries do
			local baseOffset = SLOT_OFFSETS[entry.SlotIndex] or SLOT_OFFSETS[1]
			local bob = math.sin(now * 3.8 + entry.SlotIndex * 1.9) * 0.45
			local targetPos = (root.CFrame * CFrame.new(
				baseOffset.X,
				baseOffset.Y + bob,
				baseOffset.Z
			)).Position

			local lookTarget: Vector3
			if isLocal and bossCore then
				lookTarget = bossCore.Position
			else
				lookTarget = targetPos + root.CFrame.LookVector * 8
			end

			local targetCFrame = CFrame.lookAt(targetPos, lookTarget)
			if entry.CurrentCFrame.Position.Y < -5000 then
				entry.CurrentCFrame = targetCFrame
			else
				entry.CurrentCFrame = entry.CurrentCFrame:Lerp(targetCFrame, lerpAlpha)
			end

			PetModelFactory.SetPose(entry.Visual, entry.CurrentCFrame)

			-- Visual assist shots toward local boss during BossFight / BossRush
			if isLocal and bossCore and now >= entry.NextAssistShotAt then
				entry.NextAssistShotAt = now + ASSIST_SHOT_INTERVAL_SECONDS
				spawnAssistBolt(
					entry.CurrentCFrame.Position,
					bossCore.Position,
					entry.Visual.ShotColor
				)
			end
		end
	end
end

local PetVisualController = {
	Order = 60,
}

function PetVisualController.GetRenderedPetCount(userId: number): number
	local list = playerPets[userId]
	return if list then #list else 0
end

function PetVisualController.Init()
	if workspace:FindFirstChild("World") ~= nil then
		return
	end
	ensureVisualsFolder()
end

function PetVisualController.Start()
	if workspace:FindFirstChild("World") ~= nil then
		return
	end
	local syncRemote = Registry.WaitForEvent(Registry.RemoteNames.EquippedGearSync, 10)
	if syncRemote then
		table.insert(connections, syncRemote.OnClientEvent:Connect(onEquippedGearSync))
	else
		warn("[PetVisualController] Timed out waiting for EquippedGearSync remote")
	end

	unsubscribeState = StateController.Subscribe(function(snapshot: StateController.StateSnapshot)
		syncLocalPetsFromProfile(snapshot.Profile)
	end)
	syncLocalPetsFromProfile(StateController.GetProfile())

	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			clearPetsForUser(player.UserId)
			latestSyncedPetIds[player.UserId] = nil
		end)
	)

	table.insert(
		connections,
		workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			ensureVisualsFolder()
			local snapshotIds = table.clone(latestSyncedPetIds)
			for userId, ids in snapshotIds do
				clearPetsForUser(userId)
				applyPetsForUser(userId, ids)
			end
		end)
	)

	renderConnection = RunService.RenderStepped:Connect(onRenderStepped)
end

function PetVisualController.Cleanup()
	if renderConnection then
		renderConnection:Disconnect()
		renderConnection = nil
	end

	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)

	if unsubscribeState then
		unsubscribeState()
		unsubscribeState = nil
	end

	for userId in table.clone(playerPets) do
		clearPetsForUser(userId)
	end
	table.clear(latestSyncedPetIds)

	if visualsFolder then
		visualsFolder:Destroy()
		visualsFolder = nil
	end
	table.clear(assistBolts)
end

return table.freeze(PetVisualController)
