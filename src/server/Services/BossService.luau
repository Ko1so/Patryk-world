--!strict

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local BossesData = require(DataFolder:WaitForChild("Bosses") :: ModuleScript)
local PetsData = require(DataFolder:WaitForChild("Pets") :: ModuleScript)
local ShoesData = require(DataFolder:WaitForChild("Shoes") :: ModuleScript)
local WeaponsData = require(DataFolder:WaitForChild("Weapons") :: ModuleScript)
local WorldsData = require(DataFolder:WaitForChild("Worlds") :: ModuleScript)

local CombatAndGadgetService =
	require(script.Parent:WaitForChild("CombatAndGadgetService") :: ModuleScript)
local LeaderboardService = require(script.Parent:WaitForChild("LeaderboardService") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local PlayerStateManager = require(script.Parent:WaitForChild("PlayerStateManager") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)
local SpeedrunGhostService =
	require(script.Parent:WaitForChild("SpeedrunGhostService") :: ModuleScript)

export type BossSession = {
	BossId: string,
	WorldId: string,
	Hp: number,
	MaxHp: number,
	Phase: number,
	Seed: number,
	PlayerHearts: number,
	LastPlayerHitAt: number,
	StartCFrame: CFrame?,
	RunStartTime: number?,
	IsRush: boolean,
	RushMode: ("Gauntlet" | "Single")?,
	Wave: number?,
	LootMultiplier: number,
}

export type LootDropHandler = (
	player: Player,
	category: Types.GearCategory,
	itemId: string
) -> boolean

local TRIGGER_DEBOUNCE_SECONDS = 1.0
local RUSH_COOLDOWN_SECONDS = 1.0
local RUSH_NEXT_WAVE_DELAY = 1.5
local PET_DPS_TICK_SECONDS = 1.0
local START_SPAWN_OFFSET = Vector3.new(0, 4, 0)

local rng = Random.new()
local activeSessions: { [Player]: BossSession } = {}
local triggerDebounces: { [Player]: number } = {}
local triggerConnections: { [Instance]: RBXScriptConnection } = {}
local playerStateConnections: { [Player]: RBXScriptConnection } = {}
local globalConnections: { RBXScriptConnection } = {}

local bossStateSyncRemote: RemoteEvent? = nil
local memeEventRemote: RemoteEvent? = nil
local lootDropHandler: LootDropHandler? = nil
local petDpsThread: thread? = nil
local shuttingDown = false

local function getPlayerFromHit(hit: BasePart): Player?
	local model = hit.Parent
	if not model or not model:IsA("Model") then
		return nil
	end
	return Players:GetPlayerFromCharacter(model)
end

local function resolveTouchPart(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	if inst:IsA("Model") then
		return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart")
	end
	return nil
end

local function syncBossState(player: Player, session: BossSession?)
	if not bossStateSyncRemote or player.Parent ~= Players then
		return
	end

	local payload: Types.BossStatePayload
	if session then
		payload = {
			Active = true,
			BossId = session.BossId,
			Hp = math.max(0, math.ceil(session.Hp)),
			MaxHp = session.MaxHp,
			Phase = session.Phase,
			Seed = session.Seed,
			PlayerHearts = session.PlayerHearts,
			Wave = session.Wave,
			LootMultiplier = session.LootMultiplier,
		}
	else
		payload = {
			Active = false,
			BossId = nil,
			Hp = 0,
			MaxHp = 0,
			Phase = 1,
			Seed = 0,
			PlayerHearts = Config.DefaultBossHearts,
			Wave = nil,
			LootMultiplier = nil,
		}
	end

	player:SetAttribute("ActiveBossId", if session then session.BossId else nil)
	player:SetAttribute("ActiveBossHp", payload.Hp)
	player:SetAttribute("ActiveBossHearts", payload.PlayerHearts)

	bossStateSyncRemote:FireClient(player, payload)
end

local function grantFallbackDrop(
	player: Player,
	category: Types.GearCategory,
	itemId: string
): boolean
	local profile = PlayerDataService.GetProfile(player)
	if not profile then
		return false
	end

	if category == "Shoe" then
		local def = ShoesData.GetById(itemId)
		if not def then
			return false
		end
		if profile.OwnedShoes[itemId] then
			PlayerDataService.AddCoins(player, 150)
			return false
		end
		profile.OwnedShoes[itemId] = true
		PlayerDataService.MarkDirty(player)
		PlayerDataService.SyncToClient(player)
		return true
	elseif category == "Weapon" then
		local def = WeaponsData.GetById(itemId)
		if not def then
			return false
		end
		if profile.OwnedWeapons[itemId] then
			PlayerDataService.AddCoins(player, 150)
			return false
		end
		profile.OwnedWeapons[itemId] = true
		PlayerDataService.MarkDirty(player)
		PlayerDataService.SyncToClient(player)
		return true
	elseif category == "Pet" then
		local def = PetsData.GetById(itemId)
		if not def then
			return false
		end
		table.insert(profile.OwnedPets, {
			InstanceId = HttpService:GenerateGUID(false),
			PetId = itemId,
			Equipped = false,
		})
		PlayerDataService.MarkDirty(player)
		PlayerDataService.SyncToClient(player)
		return true
	end

	return false
end

local function rollWeightedLoot(lootTable: { Types.BossLootEntry }): Types.BossLootEntry?
	local totalWeight = 0
	for _, entry in lootTable do
		totalWeight += math.max(0, entry.Weight)
	end
	if totalWeight <= 0 then
		return nil
	end

	local roll = rng:NextNumber(0, totalWeight)
	local accum = 0
	for _, entry in lootTable do
		accum += math.max(0, entry.Weight)
		if roll <= accum then
			return entry
		end
	end

	return lootTable[#lootTable]
end

local function getItemDisplayName(category: Types.GearCategory, itemId: string): string
	if category == "Shoe" then
		local def = ShoesData.GetById(itemId)
		return if def then def.DisplayName else itemId
	elseif category == "Weapon" then
		local def = WeaponsData.GetById(itemId)
		return if def then def.DisplayName else itemId
	else
		local def = PetsData.GetById(itemId)
		return if def then def.DisplayName else itemId
	end
end

local BossService = {
	Order = 40,
}

function BossService.RegisterLootDropHandler(handler: LootDropHandler)
	lootDropHandler = handler
end

function BossService.GetActiveSession(player: Player): BossSession?
	return activeSessions[player]
end

function BossService.CancelBossFight(player: Player)
	if not activeSessions[player] then
		return
	end
	activeSessions[player] = nil
	syncBossState(player, nil)
end

local function getUnlockedBossIds(profile: Types.PlayerProfile): { string }
	local unlocked: { string } = {}
	for _, def in BossesData.List do
		if (profile.DefeatedBosses[def.Id] or 0) > 0 then
			table.insert(unlocked, def.Id)
		end
	end
	return unlocked
end

local function findBossRushSpawnCFrame(): CFrame?
	local arena = workspace:FindFirstChild("BossRushArena")
	if not arena then
		return nil
	end
	local spawnObj = arena:FindFirstChild("Spawn") or arena:FindFirstChild("SpawnLocation")
	if spawnObj and spawnObj:IsA("BasePart") then
		return spawnObj.CFrame + START_SPAWN_OFFSET
	end
	return nil
end

function BossService.StartBossFight(
	player: Player,
	bossId: string,
	startCFrame: CFrame?,
	isRush: boolean?,
	wave: number?,
	lootMultiplier: number?,
	rushMode: ("Gauntlet" | "Single")?
): boolean
	local bossDef = BossesData.GetById(bossId)
	if not bossDef then
		return false
	end

	local waveNum = if wave and wave >= 1 then math.floor(wave) else 1
	local hpScale = if isRush and rushMode == "Gauntlet" then 1 + (waveNum - 1) * 0.15 else 1.0
	local scaledMaxHp = math.round(bossDef.MaxHp * hpScale)
	local capturedRunStart = if not isRush then PlayerStateManager.GetRunStartTime(player) else nil

	local session: BossSession = {
		BossId = bossDef.Id,
		WorldId = bossDef.WorldId,
		Hp = scaledMaxHp,
		MaxHp = scaledMaxHp,
		Phase = 1,
		Seed = rng:NextInteger(1, 2_000_000_000),
		PlayerHearts = Config.DefaultBossHearts,
		LastPlayerHitAt = 0,
		StartCFrame = startCFrame,
		RunStartTime = capturedRunStart,
		IsRush = isRush == true,
		RushMode = rushMode,
		Wave = if isRush then waveNum else nil,
		LootMultiplier = if lootMultiplier and lootMultiplier > 0 then lootMultiplier else 1.0,
	}

	activeSessions[player] = session

	local nextState: Types.PlayerGameState = if session.IsRush then "BossRush" else "BossFight"
	PlayerStateManager.SetState(player, nextState, bossDef.WorldId, nil)
	syncBossState(player, session)

	if session.IsRush then
		PlayerDataService.SendToast(
			player,
			"Info",
			string.format(
				"Boss Rush Wave %d: %s (Loot %.2fx)!",
				waveNum,
				bossDef.DisplayName,
				session.LootMultiplier
			)
		)
	else
		local startMsg = if bossDef.Id == "World4PatrikMirror"
			then 'Mirror Patrik: "...You brought noise."'
			else string.format("Boss fight started: %s!", bossDef.DisplayName)
		PlayerDataService.SendToast(player, "Info", startMsg)
		if bossDef.Id == "World4PatrikMirror" and memeEventRemote and player.Parent == Players then
			memeEventRemote:FireClient(player, {
				Kind = "MirrorBossStart",
				Caption = "...You brought noise.",
				Amount = 1,
			})
		end
	end
	return true
end

local function handleBossDefeated(player: Player, session: BossSession)
	local bossDef = BossesData.GetById(session.BossId)
	activeSessions[player] = nil
	syncBossState(player, nil)

	if not bossDef then
		PlayerStateManager.SetState(player, "Parkour", session.WorldId, nil)
		return
	end

	local coinMultAttr = player:GetAttribute("CoinMultiplier")
	local coinMult = if typeof(coinMultAttr) == "number" and coinMultAttr > 0
		then coinMultAttr
		else 1
	local coinReward =
		math.max(1, math.round(bossDef.CoinReward * coinMult * session.LootMultiplier))

	PlayerDataService.AddCoins(player, coinReward)
	PlayerDataService.RecordBossDefeat(player, bossDef.Id)
	PlayerDataService.SendToast(
		player,
		"Reward",
		string.format("%s defeated! +%d Coins", bossDef.DisplayName, coinReward)
	)

	if memeEventRemote and player.Parent == Players then
		local caption = if bossDef.Id == "World4PatrikMirror"
			then "*slow blink* The mirror fell. Still standing."
			else "The boss fell. I did not move. Good."
		memeEventRemote:FireClient(player, {
			Kind = "BossDefeat",
			Caption = caption,
			Amount = 1,
		})
	end

	-- Unlock next world seamlessly
	if bossDef.UnlocksWorldId then
		local newlyUnlocked = PlayerDataService.UnlockWorld(player, bossDef.UnlocksWorldId)
		player:SetAttribute("Unlocked_" .. bossDef.UnlocksWorldId, true)
		if newlyUnlocked then
			local nextWorldDef = WorldsData.GetById(bossDef.UnlocksWorldId)
			local worldLabel = if nextWorldDef
				then nextWorldDef.DisplayName
				else bossDef.UnlocksWorldId
			PlayerDataService.SendToast(
				player,
				"Unlock",
				string.format("New world unlocked: %s! Portal open!", worldLabel)
			)
		end
	end

	-- Roll rare boss gear drop
	local dropChance = math.min(0.85, bossDef.RareDropChance * session.LootMultiplier)
	if #bossDef.LootTable > 0 and rng:NextNumber() <= dropChance then
		local entry = rollWeightedLoot(bossDef.LootTable)
		if entry then
			local granted = if lootDropHandler
				then lootDropHandler(player, entry.Category, entry.ItemId)
				else grantFallbackDrop(player, entry.Category, entry.ItemId)
			local displayName = getItemDisplayName(entry.Category, entry.ItemId)
			if granted then
				PlayerDataService.SendToast(
					player,
					"Unlock",
					string.format("RARE BOSS DROP: %s!", displayName)
				)
			else
				PlayerDataService.SendToast(
					player,
					"Reward",
					string.format("Duplicate drop (%s) -> +150 Coins!", displayName)
				)
			end
		end
	end

	if not session.IsRush then
		local runStart = session.RunStartTime or PlayerStateManager.GetRunStartTime(player)
		if runStart then
			local elapsed = os.clock() - runStart
			if elapsed > 0 then
				LeaderboardService.SubmitSpeedrunTime(player, session.WorldId, elapsed)
			end
			if
				elapsed > 0 and PlayerDataService.UpdateBestTime(player, session.WorldId, elapsed)
			then
				SpeedrunGhostService.CommitRunIfBest(player, session.WorldId, elapsed)
				PlayerDataService.SendToast(
					player,
					"Unlock",
					string.format("NEW SPEEDRUN PB (%s): %.2fs!", session.WorldId, elapsed)
				)
			end
		end
		PlayerStateManager.SetState(player, "Parkour", session.WorldId, nil)
	else
		local completedWave = session.Wave or 1
		PlayerDataService.UpdateBestBossRushWave(player, completedWave)
		LeaderboardService.SubmitBossRushWave(player, completedWave)

		if session.RushMode == "Gauntlet" then
			local profile = PlayerDataService.GetProfile(player)
			local unlocked = if profile then getUnlockedBossIds(profile) else {}
			if #unlocked > 0 then
				local nextWave = completedWave + 1
				local nextBossId = unlocked[((nextWave - 1) % #unlocked) + 1]
				local nextMult = BossesData.GetRushLootMultiplier(nextWave)
				task.delay(RUSH_NEXT_WAVE_DELAY, function()
					if
						player.Parent == Players
						and PlayerStateManager.GetState(player) == "BossRush"
					then
						BossService.StartBossFight(
							player,
							nextBossId,
							session.StartCFrame,
							true,
							nextWave,
							nextMult,
							"Gauntlet"
						)
					end
				end)
				return
			end
		end

		PlayerStateManager.TeleportPlayerTo(player, "Lobby")
	end
end

local function applyDamageToBoss(player: Player, rawDamage: number)
	local session = activeSessions[player]
	if not session or rawDamage <= 0 then
		return
	end

	session.Hp = math.max(0, session.Hp - rawDamage)

	local bossDef = BossesData.GetById(session.BossId)
	if
		bossDef
		and session.Phase == 1
		and session.Hp > 0
		and session.Hp <= session.MaxHp * bossDef.Phase2Threshold
	then
		session.Phase = 2
		PlayerDataService.SendToast(
			player,
			"Info",
			if bossDef.Id == "World4PatrikMirror"
				then 'Mirror Patrik: "*ear twitch* Louder."'
				else string.format("%s — PHASE 2!", bossDef.DisplayName)
		)
	elseif
		bossDef
		and session.Phase == 2
		and bossDef.MaxHp >= 4000
		and session.Hp > 0
		and session.Hp <= session.MaxHp * 0.25
	then
		session.Phase = 3
		PlayerDataService.SendToast(
			player,
			"Info",
			if bossDef.Id == "World4PatrikMirror"
				then 'Mirror Patrik: "...Maximum bass. Still standing."'
				else string.format("%s — ENRAGED PHASE 3!", bossDef.DisplayName)
		)
	end

	if session.Hp <= 0 then
		handleBossDefeated(player, session)
	else
		syncBossState(player, session)
	end
end

local function onWeaponFireBoss(player: Player, weaponDef: Types.WeaponDef)
	local session = activeSessions[player]
	if not session then
		return
	end

	applyDamageToBoss(player, weaponDef.BossDamage)
end

local function onRequestBossHitPlayer(player: Player, payload: unknown)
	if not RateLimitGuard.Allow(player, "BossHitPlayer", 0.1) then
		return
	end
	if typeof(payload) ~= "table" then
		return
	end

	local attackKind = (payload :: { [string]: unknown }).AttackKind
	if not RateLimitGuard.IsValidString(attackKind, 48) then
		return
	end

	local session = activeSessions[player]
	if not session then
		return
	end

	local now = os.clock()
	if now - session.LastPlayerHitAt < Config.BossHitInvulnSeconds then
		return
	end
	session.LastPlayerHitAt = now

	session.PlayerHearts = math.max(0, session.PlayerHearts - 1)
	if session.PlayerHearts > 0 then
		syncBossState(player, session)
		return
	end

	-- Player lost all boss hearts -> reset instance & return to start of boss track / world
	local returnCFrame = session.StartCFrame
	local worldId = session.WorldId
	local wasRush = session.IsRush
	activeSessions[player] = nil
	syncBossState(player, nil)

	if wasRush then
		PlayerStateManager.TeleportPlayerTo(player, "Lobby")
	elseif returnCFrame then
		PlayerStateManager.TeleportToCFrame(player, returnCFrame + START_SPAWN_OFFSET)
		PlayerStateManager.SetState(player, "Parkour", worldId, nil)
	else
		PlayerStateManager.TeleportPlayerTo(player, worldId)
	end

	PlayerDataService.SendToast(player, "Error", "Knocked out by the boss! Try again!")
end

local function bindBossTrigger(inst: Instance)
	local part = resolveTouchPart(inst)
	if not part then
		return
	end

	local conn = part.Touched:Connect(function(hit: BasePart)
		local player = getPlayerFromHit(hit)
		if not player then
			return
		end

		if activeSessions[player] then
			return
		end

		local state = PlayerStateManager.GetState(player)
		if state ~= "Parkour" then
			return
		end

		local now = os.clock()
		if now - (triggerDebounces[player] or 0) < TRIGGER_DEBOUNCE_SECONDS then
			return
		end
		triggerDebounces[player] = now

		local rawBossId = inst:GetAttribute("BossId")
		local bossId: string? = if typeof(rawBossId) == "string" and rawBossId ~= ""
			then rawBossId
			else nil
		if not bossId then
			local rawWorld = inst:GetAttribute("WorldId")
			if typeof(rawWorld) == "string" then
				local def = BossesData.GetByWorldId(rawWorld)
				bossId = if def then def.Id else nil
			end
		end

		if bossId then
			BossService.StartBossFight(player, bossId, part.CFrame, false, nil, 1.0)
		end
	end)

	triggerConnections[inst] = conn
end

local function onRequestStartBossRush(player: Player, payload: unknown)
	if not RateLimitGuard.Allow(player, "StartBossRush", RUSH_COOLDOWN_SECONDS) then
		return
	end
	if typeof(payload) ~= "table" then
		return
	end

	if activeSessions[player] then
		return
	end

	local profile = PlayerDataService.GetProfile(player)
	if not profile then
		return
	end

	local unlocked = getUnlockedBossIds(profile)
	if #unlocked == 0 then
		PlayerDataService.SendToast(
			player,
			"Error",
			"Defeat at least one boss first to unlock Boss Rush!"
		)
		return
	end

	local data = payload :: { [string]: unknown }
	local mode = data.Mode
	if mode ~= "Gauntlet" and mode ~= "Single" then
		return
	end

	local chosenBossId: string? = nil
	if mode == "Single" then
		local reqBoss = data.BossId
		if
			not RateLimitGuard.IsValidString(reqBoss, 48)
			or (profile.DefeatedBosses[reqBoss :: string] or 0) <= 0
		then
			PlayerDataService.SendToast(
				player,
				"Error",
				"Selected boss is not unlocked for Boss Rush yet!"
			)
			return
		end
		chosenBossId = reqBoss :: string
	else
		chosenBossId = unlocked[1]
	end

	if not chosenBossId then
		return
	end

	local arenaSpawn = findBossRushSpawnCFrame()
	if arenaSpawn then
		PlayerStateManager.TeleportToCFrame(player, arenaSpawn)
	end

	local mult = if mode == "Single" then 1.15 else BossesData.GetRushLootMultiplier(1)
	BossService.StartBossFight(
		player,
		chosenBossId,
		arenaSpawn,
		true,
		1,
		mult,
		mode :: "Gauntlet" | "Single"
	)
end

function BossService.Init()
	bossStateSyncRemote = Registry.GetOrCreateEvent(Registry.RemoteNames.BossStateSync)
	memeEventRemote = Registry.GetOrCreateEvent("PatrikMemeEvent")
	local hitRemote = Registry.GetOrCreateEvent(Registry.RemoteNames.RequestBossHitPlayer)
	local rushRemote = Registry.GetOrCreateEvent(Registry.RemoteNames.RequestStartBossRush)

	table.insert(globalConnections, hitRemote.OnServerEvent:Connect(onRequestBossHitPlayer))
	table.insert(globalConnections, rushRemote.OnServerEvent:Connect(onRequestStartBossRush))
	CombatAndGadgetService.RegisterBossDamageHandler(onWeaponFireBoss)
end

function BossService.Start()
	local tag = Registry.CollectionTags.BossTrigger
	for _, inst in CollectionService:GetTagged(tag) do
		bindBossTrigger(inst)
	end

	table.insert(
		globalConnections,
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst: Instance)
			bindBossTrigger(inst)
		end)
	)

	table.insert(
		globalConnections,
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst: Instance)
			local conn = triggerConnections[inst]
			if conn then
				conn:Disconnect()
				triggerConnections[inst] = nil
			end
		end)
	)

	-- Passive Pet Boss DPS ticker (lightweight 1 Hz loop)
	if not petDpsThread then
		petDpsThread = task.spawn(function()
			while not shuttingDown do
				task.wait(PET_DPS_TICK_SECONDS)
				if shuttingDown then
					break
				end
				for player, session in activeSessions do
					if player.Parent == Players and session.Hp > 0 then
						local petDps = player:GetAttribute("PetBossDps")
						if typeof(petDps) == "number" and petDps > 0 then
							applyDamageToBoss(player, petDps * PET_DPS_TICK_SECONDS)
						end
					end
				end
			end
		end)
	end
end

function BossService.OnPlayerAdded(player: Player)
	local profile = PlayerDataService.GetProfile(player)
	for _, worldDef in WorldsData.List do
		local unlocked = worldDef.DefaultUnlocked
			or (profile ~= nil and profile.UnlockedWorlds[worldDef.Id] == true)
		player:SetAttribute("Unlocked_" .. worldDef.Id, unlocked)
	end

	playerStateConnections[player] = player
		:GetAttributeChangedSignal("GameState")
		:Connect(function()
			local st = player:GetAttribute("GameState")
			if st == "Lobby" and activeSessions[player] then
				BossService.CancelBossFight(player)
			end
		end)
end

function BossService.OnPlayerRemoving(player: Player)
	local conn = playerStateConnections[player]
	if conn then
		conn:Disconnect()
		playerStateConnections[player] = nil
	end
	activeSessions[player] = nil
	triggerDebounces[player] = nil
end

function BossService.OnShutdown()
	shuttingDown = true
	if petDpsThread then
		task.cancel(petDpsThread)
		petDpsThread = nil
	end

	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)

	for inst, conn in triggerConnections do
		conn:Disconnect()
		triggerConnections[inst] = nil
	end

	for player, conn in playerStateConnections do
		conn:Disconnect()
		playerStateConnections[player] = nil
	end
end

return table.freeze(BossService)
