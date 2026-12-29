--!strict
-- Lane B (HYPPY Server): CollisionService (Order = 12)
-- Configures PhysicsService collision groups (SafeZone, InRun, OneWayReturnWall, AIGuard, DroppedEgg),
-- eliminates player-to-player body-blocking, protects R15 Accessories via Character.DescendantAdded
-- managed by Janitor, enforces CanCollide = false on welded carried eggs, and atomically transitions
-- players into InRun when crossing Z < -2 (RunEntryZ).

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local GROUPS = Remotes.CollisionGroups
local RUN_ENTRY_Z = GameConfig.WorldCoordinates.RunEntryZ
local VOID_FALL_Y = GameConfig.VoidFallY
local ONE_WAY_WALL_TAG = Remotes.Tags.OneWayWall
local SAFE_ZONE_GRACE_SECONDS = 1.5
local LOBBY_AUTO_HEAL_Z = 4.0

local globalJanitor = Janitor.new()
local playerJanitors: { [Player]: Janitor.Janitor } = {}
local charJanitors: { [Player]: Janitor.Janitor } = {}
local playerInRun: { [Player]: boolean } = {}
local safeZoneGraceUntil: { [Player]: number } = {}
local transitionLocks: { [Player]: boolean } = {}

local runZoneChangedRemote: RemoteEvent? = nil
local initialized = false

local function registerGroupSafe(groupName: string)
	pcall(function()
		PhysicsService:RegisterCollisionGroup(groupName)
	end)
end

local function setCollidableSafe(groupA: string, groupB: string, collidable: boolean)
	pcall(function()
		PhysicsService:CollisionGroupSetCollidable(groupA, groupB, collidable)
	end)
end

local function configureCollisionMatrix()
	registerGroupSafe(GROUPS.SafeZone)
	registerGroupSafe(GROUPS.InRun)
	registerGroupSafe(GROUPS.OneWayReturnWall)
	registerGroupSafe(GROUPS.AIGuard)
	registerGroupSafe(GROUPS.DroppedEgg)

	-- Zero player-to-player body-blocking anywhere in Lobby or Escape Track
	setCollidableSafe(GROUPS.SafeZone, GROUPS.SafeZone, false)
	setCollidableSafe(GROUPS.InRun, GROUPS.InRun, false)
	setCollidableSafe(GROUPS.SafeZone, GROUPS.InRun, false)

	-- One-Way Border: SafeZone players pass freely into Jump Zone; InRun players are blocked from walking back
	setCollidableSafe(GROUPS.SafeZone, GROUPS.OneWayReturnWall, false)
	setCollidableSafe(GROUPS.InRun, GROUPS.OneWayReturnWall, true)

	-- Physics-free AI Guards & Dropped Eggs never collide with players or the one-way wall
	setCollidableSafe(GROUPS.AIGuard, GROUPS.SafeZone, false)
	setCollidableSafe(GROUPS.AIGuard, GROUPS.InRun, false)
	setCollidableSafe(GROUPS.AIGuard, GROUPS.OneWayReturnWall, false)
	setCollidableSafe(GROUPS.AIGuard, GROUPS.AIGuard, false)

	setCollidableSafe(GROUPS.DroppedEgg, GROUPS.SafeZone, false)
	setCollidableSafe(GROUPS.DroppedEgg, GROUPS.InRun, false)
	setCollidableSafe(GROUPS.DroppedEgg, GROUPS.OneWayReturnWall, false)
	setCollidableSafe(GROUPS.DroppedEgg, GROUPS.AIGuard, false)
	setCollidableSafe(GROUPS.DroppedEgg, GROUPS.DroppedEgg, false)
end

local function applyGroupToPart(part: BasePart, groupName: string)
	-- Carried egg visuals welded to the back must ALWAYS stay non-collidable!
	if part:GetAttribute("IsCarriedEggVisual") == true or part.Name == "CarriedEggVisual" then
		part.CanCollide = false
		pcall(function()
			part.CollisionGroup = GROUPS.DroppedEgg
		end)
		return
	end
	pcall(function()
		part.CollisionGroup = groupName
	end)
end

local function applyGroupToCharacter(character: Model, groupName: string)
	for _, desc in character:GetDescendants() do
		if desc:IsA("BasePart") then
			applyGroupToPart(desc, groupName)
		end
	end
end

local function configureOneWayWall(inst: Instance)
	if inst:IsA("BasePart") then
		pcall(function()
			inst.CollisionGroup = GROUPS.OneWayReturnWall
		end)
	end
end

local CollisionService = {
	Order = 12,
}

function CollisionService.IsPlayerInRun(player: Player): boolean
	return playerInRun[player] == true
end

function CollisionService.ConfigureEggPart(inst: Instance)
	if inst:IsA("BasePart") then
		inst.CanCollide = false
		pcall(function()
			inst.CollisionGroup = GROUPS.DroppedEgg
		end)
	end
	for _, desc in inst:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.CanCollide = false
			pcall(function()
				desc.CollisionGroup = GROUPS.DroppedEgg
			end)
		end
	end
end

function CollisionService.ConfigureGuardPart(inst: Instance)
	if inst:IsA("BasePart") then
		inst.CanCollide = false
		pcall(function()
			inst.CollisionGroup = GROUPS.AIGuard
		end)
	end
	for _, desc in inst:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.CanCollide = false
			pcall(function()
				desc.CollisionGroup = GROUPS.AIGuard
			end)
		end
	end
end

function CollisionService.SetPlayerSafeZone(player: Player)
	local wasInRun = playerInRun[player] == true
	playerInRun[player] = false
	safeZoneGraceUntil[player] = os.clock() + SAFE_ZONE_GRACE_SECONDS
	player:SetAttribute("InRunZone", false)

	local char = player.Character
	if char then
		applyGroupToCharacter(char, GROUPS.SafeZone)
	end

	if wasInRun and runZoneChangedRemote and player.Parent == Players then
		runZoneChangedRemote:FireClient(player, {
			InRun = false,
		})
	end
end

function CollisionService.SetPlayerInRun(player: Player)
	if transitionLocks[player] or playerInRun[player] == true then
		return
	end
	transitionLocks[player] = true
	safeZoneGraceUntil[player] = nil
	playerInRun[player] = true
	player:SetAttribute("InRunZone", true)

	local char = player.Character
	if char then
		applyGroupToCharacter(char, GROUPS.InRun)
	end

	if runZoneChangedRemote and player.Parent == Players then
		runZoneChangedRemote:FireClient(player, {
			InRun = true,
		})
	end
	transitionLocks[player] = nil
end

local function bindCharacter(player: Player, character: Model)
	local prevCharJan = charJanitors[player]
	if prevCharJan then
		prevCharJan:Cleanup()
	end
	local cJan = Janitor.new()
	charJanitors[player] = cJan

	-- Fresh spawns always begin cleanly in SafeZone
	playerInRun[player] = false
	player:SetAttribute("InRunZone", false)
	applyGroupToCharacter(character, GROUPS.SafeZone)

	-- R15 Accessory & late-attached part protection (prevents Accessory handles breaking OneWayReturnWall!)
	cJan:Add(character.DescendantAdded:Connect(function(desc: Instance)
		if desc:IsA("BasePart") then
			local group = if playerInRun[player] then GROUPS.InRun else GROUPS.SafeZone
			applyGroupToPart(desc, group)
		end
	end))
end

local function stepBorderWatch()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		if transitionLocks[player] then
			continue
		end
		local char = player.Character
		if not char then
			continue
		end
		local root = char:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			continue
		end
		local pos = root.Position
		if playerInRun[player] then
			-- Self-heal: if an empty-handed player is clearly back inside Safe Home Lobby (Z > 4),
			-- guarantee InRunZone NEVER gets stuck true across client/server teleport replication!
			if pos.Z > LOBBY_AUTO_HEAL_Z and player:GetAttribute("CarriedEggRarity") == nil then
				CollisionService.SetPlayerSafeZone(player)
			end
		else
			-- Respect safe-zone return grace window while PivotTo(homeCf) replicates to client!
			if now < (safeZoneGraceUntil[player] or 0) then
				continue
			end
			if pos.Z < RUN_ENTRY_Z and pos.Y > VOID_FALL_Y then
				CollisionService.SetPlayerInRun(player)
			end
		end
	end
end

function CollisionService.Init()
	if initialized then
		return
	end
	initialized = true

	configureCollisionMatrix()
	runZoneChangedRemote = Remotes.GetEvent(Remotes.EventNames.RunZoneChanged)
end

function CollisionService.Start()
	for _, inst in CollectionService:GetTagged(ONE_WAY_WALL_TAG) do
		configureOneWayWall(inst)
	end
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal(ONE_WAY_WALL_TAG):Connect(configureOneWayWall)
	)
	globalJanitor:Add(RunService.Heartbeat:Connect(stepBorderWatch))
end

function CollisionService.OnPlayerAdded(player: Player)
	local pJan = Janitor.new()
	playerJanitors[player] = pJan

	playerInRun[player] = false
	player:SetAttribute("InRunZone", false)

	pJan:Add(player.CharacterAdded:Connect(function(character: Model)
		bindCharacter(player, character)
	end))

	if player.Character then
		bindCharacter(player, player.Character)
	end
end

function CollisionService.OnPlayerRemoving(player: Player)
	playerInRun[player] = nil
	safeZoneGraceUntil[player] = nil
	transitionLocks[player] = nil

	local cJan = charJanitors[player]
	if cJan then
		cJan:Destroy()
		charJanitors[player] = nil
	end
	local pJan = playerJanitors[player]
	if pJan then
		pJan:Destroy()
		playerJanitors[player] = nil
	end
end

function CollisionService.OnShutdown()
	globalJanitor:Cleanup()
	for player, cJan in charJanitors do
		cJan:Destroy()
		charJanitors[player] = nil
	end
	for player, pJan in playerJanitors do
		pJan:Destroy()
		playerJanitors[player] = nil
	end
	table.clear(playerInRun)
	table.clear(safeZoneGraceUntil)
	table.clear(transitionLocks)
end

return table.freeze(CollisionService)
