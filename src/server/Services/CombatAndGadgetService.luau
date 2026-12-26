--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local GadgetsData = require(DataFolder:WaitForChild("Gadgets") :: ModuleScript)
local WeaponsData = require(DataFolder:WaitForChild("Weapons") :: ModuleScript)

local ParkourService = require(script.Parent:WaitForChild("ParkourService") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local PlayerStateManager = require(script.Parent:WaitForChild("PlayerStateManager") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)
local StatService = require(script.Parent:WaitForChild("StatService") :: ModuleScript)

export type BossDamageHandler = (player: Player, weaponDef: Types.WeaponDef) -> ()

local PVP_SLOW_MULTIPLIER = 0.72
local BANANA_SLOW_MULTIPLIER = 0.55
local BANANA_LIFETIME_SECONDS = 15.0
local BANANA_OWNER_GRACE_SECONDS = 1.0
local SHOCKWAVE_RADIUS_STUDS = 24.0
local COIN_MAGNET_TICK_SECONDS = 0.25
local FIRE_RATE_TOLERANCE = 0.9

local rng = Random.new()
local enabledGadgetPool: { Types.GadgetId } = GadgetsData.AllPool

local lastDisruptedAt: { [Player]: number } = {}
local shieldGenerations: { [Player]: number } = {}
local magnetGenerations: { [Player]: number } = {}
local itemBoxCooldowns: { [Player]: { [string]: number } } = {}
local itemBoxConnections: { [Instance]: RBXScriptConnection } = {}
local globalConnections: { RBXScriptConnection } = {}

local bossDamageHandler: BossDamageHandler? = nil
local applyDisruptionRemote: RemoteEvent? = nil
local collectibleCollectedRemote: RemoteEvent? = nil

local function getPlayerFromHit(hit: BasePart): Player?
	local model = hit.Parent
	if not model or not model:IsA("Model") then
		return nil
	end
	return Players:GetPlayerFromCharacter(model)
end

local function getCharacterRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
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

local CombatAndGadgetService = {
	Order = 35,
}

function CombatAndGadgetService.RegisterBossDamageHandler(handler: BossDamageHandler)
	bossDamageHandler = handler
end

function CombatAndGadgetService.SetEnabledGadgetPool(pool: { Types.GadgetId })
	if #pool > 0 then
		enabledGadgetPool = pool
	end
end

function CombatAndGadgetService.ApplyDisruptionToPlayer(
	target: Player,
	kind: Types.DisruptionKind,
	impulse: Vector3,
	duration: number
): boolean
	if target.Parent ~= Players then
		return false
	end

	-- Shield absorbs one disruption cleanly
	if target:GetAttribute("ShieldActive") == true then
		target:SetAttribute("ShieldActive", false)
		PlayerDataService.SendToast(target, "Info", "Suojakilpi esti osuman!")
		return false
	end

	local now = os.clock()
	local lastHit = lastDisruptedAt[target] or 0
	if now - lastHit < Config.AntiStunlockSeconds then
		return false
	end
	lastDisruptedAt[target] = now

	if applyDisruptionRemote then
		local payload: Types.DisruptionPayload = {
			Kind = kind,
			Impulse = impulse,
			Duration = duration,
		}
		applyDisruptionRemote:FireClient(target, payload)
	end

	if kind == "BananaSlip" then
		StatService.ApplyTempBuff(target, "BananaSlipSlow", BANANA_SLOW_MULTIPLIER, 1.0, duration)
	elseif kind == "Knockback" or kind == "Slow" then
		StatService.ApplyTempBuff(target, "PvpSlow", PVP_SLOW_MULTIPLIER, 1.0, duration)
	end

	return true
end

local function getEquippedWeapon(player: Player): Types.WeaponDef?
	local profile = PlayerDataService.GetProfile(player)
	local weaponId = if profile then profile.EquippedWeapon else WeaponsData.DefaultId
	return WeaponsData.GetById(weaponId) or WeaponsData.GetById(WeaponsData.DefaultId)
end

local function onRequestFireWeapon(player: Player, payload: unknown)
	if typeof(payload) ~= "table" then
		return
	end

	local weaponDef = getEquippedWeapon(player)
	if not weaponDef then
		return
	end

	local minInterval = (1 / math.max(0.5, weaponDef.FireRate)) * FIRE_RATE_TOLERANCE
	if not RateLimitGuard.Allow(player, "FireWeapon", minInterval) then
		return
	end

	local data = payload :: { [string]: unknown }
	if data.AimOrigin ~= nil and not RateLimitGuard.IsFiniteVector3(data.AimOrigin) then
		return
	end
	if data.AimDirection ~= nil and not RateLimitGuard.IsFiniteVector3(data.AimDirection) then
		return
	end

	local targetType = data.TargetType
	if not RateLimitGuard.IsValidString(targetType, 16) then
		return
	end
	local shooterState = PlayerStateManager.GetState(player)

	if targetType == "Boss" then
		if shooterState ~= "BossFight" and shooterState ~= "BossRush" then
			return
		end
		if bossDamageHandler then
			bossDamageHandler(player, weaponDef)
		end
		return
	end

	if targetType ~= "Player" then
		return
	end

	if shooterState ~= "Parkour" then
		return
	end

	local targetUserId = data.TargetUserId
	if not RateLimitGuard.IsFiniteInt(targetUserId) then
		return
	end

	local targetPlayer = Players:GetPlayerByUserId(targetUserId :: number)
	if not targetPlayer or targetPlayer == player then
		return
	end

	if PlayerStateManager.GetState(targetPlayer) ~= "Parkour" then
		return
	end
	if PlayerStateManager.GetWorldId(targetPlayer) ~= PlayerStateManager.GetWorldId(player) then
		return
	end

	local shooterRoot = getCharacterRoot(player)
	local targetRoot = getCharacterRoot(targetPlayer)
	if not shooterRoot or not targetRoot then
		return
	end

	local delta = targetRoot.Position - shooterRoot.Position
	local dist = delta.Magnitude
	if dist <= 0.01 or dist > weaponDef.RangeStuds then
		return
	end

	local flatDir = Vector3.new(delta.X, 0, delta.Z)
	local pushDir = if flatDir.Magnitude > 0.01 then flatDir.Unit else Vector3.new(0, 0, -1)
	local impulse = pushDir * weaponDef.PvpKnockback + Vector3.new(0, 14, 0)

	CombatAndGadgetService.ApplyDisruptionToPlayer(
		targetPlayer,
		"Knockback",
		impulse,
		weaponDef.PvpSlowDuration
	)
end

local function spawnBananaTrap(owner: Player, gadgetDef: Types.GadgetDef)
	local root = getCharacterRoot(owner)
	if not root then
		return
	end

	local spawnPos = root.Position - root.CFrame.LookVector * 5 + Vector3.new(0, -1.5, 0)
	local peel = Instance.new("Part")
	peel.Name = "BananaPeelTrap"
	peel.Shape = Enum.PartType.Cylinder
	peel.Size = Vector3.new(0.8, 2.4, 2.4)
	peel.CFrame = CFrame.new(spawnPos) * CFrame.Angles(0, 0, math.rad(90))
	peel.Color = Color3.fromRGB(255, 224, 52)
	peel.Material = Enum.Material.SmoothPlastic
	peel.Anchored = true
	peel.CanCollide = false
	peel.CanQuery = false
	peel.Parent = workspace

	local spawnedAt = os.clock()
	local triggered = false
	local touchConn: RBXScriptConnection? = nil

	touchConn = peel.Touched:Connect(function(hit: BasePart)
		if triggered then
			return
		end

		local victim = getPlayerFromHit(hit)
		if not victim then
			return
		end

		if victim == owner and (os.clock() - spawnedAt) < BANANA_OWNER_GRACE_SECONDS then
			return
		end

		if PlayerStateManager.GetState(victim) ~= "Parkour" then
			return
		end

		local victimRoot = getCharacterRoot(victim)
		if not victimRoot then
			return
		end

		triggered = true
		if touchConn then
			touchConn:Disconnect()
			touchConn = nil
		end

		local sideDir = victimRoot.CFrame.RightVector * (if rng:NextNumber() < 0.5 then -1 else 1)
		local impulse = sideDir * gadgetDef.Power + Vector3.new(0, 18, 0)
		CombatAndGadgetService.ApplyDisruptionToPlayer(
			victim,
			"BananaSlip",
			impulse,
			gadgetDef.Duration
		)

		peel:Destroy()
	end)

	task.delay(BANANA_LIFETIME_SECONDS, function()
		if touchConn then
			touchConn:Disconnect()
			touchConn = nil
		end
		if peel.Parent then
			peel:Destroy()
		end
	end)
end

local function activateShockwave(owner: Player, gadgetDef: Types.GadgetDef)
	local ownerRoot = getCharacterRoot(owner)
	if not ownerRoot then
		return
	end

	local ownerWorld = PlayerStateManager.GetWorldId(owner)
	for _, other in Players:GetPlayers() do
		if other == owner or PlayerStateManager.GetState(other) ~= "Parkour" then
			continue
		end
		if PlayerStateManager.GetWorldId(other) ~= ownerWorld then
			continue
		end

		local otherRoot = getCharacterRoot(other)
		if not otherRoot then
			continue
		end

		local delta = otherRoot.Position - ownerRoot.Position
		if delta.Magnitude <= SHOCKWAVE_RADIUS_STUDS then
			local flat = Vector3.new(delta.X, 0, delta.Z)
			local pushDir = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(1, 0, 0)
			local impulse = pushDir * gadgetDef.Power + Vector3.new(0, 18, 0)
			CombatAndGadgetService.ApplyDisruptionToPlayer(
				other,
				"Shockwave",
				impulse,
				gadgetDef.Duration
			)
		end
	end
end

local function activateShield(player: Player, gadgetDef: Types.GadgetDef)
	local nextGen = (shieldGenerations[player] or 0) + 1
	shieldGenerations[player] = nextGen
	player:SetAttribute("ShieldActive", true)

	task.delay(gadgetDef.Duration, function()
		if shieldGenerations[player] == nextGen and player.Parent == Players then
			player:SetAttribute("ShieldActive", false)
		end
	end)
end

local function activateCoinMagnet(player: Player, gadgetDef: Types.GadgetDef)
	local nextGen = (magnetGenerations[player] or 0) + 1
	magnetGenerations[player] = nextGen
	local radius = gadgetDef.Power
	player:SetAttribute("CoinMagnetRadius", radius)

	task.spawn(function()
		local expiresAt = os.clock() + gadgetDef.Duration
		while
			os.clock() < expiresAt
			and magnetGenerations[player] == nextGen
			and player.Parent == Players
		do
			local root = getCharacterRoot(player)
			if root then
				for _, inst in CollectionService:GetTagged(Registry.CollectionTags.Coin) do
					local part = resolveTouchPart(inst)
					if part and (part.Position - root.Position).Magnitude <= radius then
						local rawNode = inst:GetAttribute("NodeId")
						local nodeId = if typeof(rawNode) == "string" and rawNode ~= ""
							then rawNode
							else inst:GetFullName()
						ParkourService.CollectCoinForPlayer(player, nodeId, radius)
					end
				end
			end
			task.wait(COIN_MAGNET_TICK_SECONDS)
		end

		if magnetGenerations[player] == nextGen and player.Parent == Players then
			player:SetAttribute("CoinMagnetRadius", 0)
		end
	end)
end

local function spawnSmokeBomb(owner: Player, gadgetDef: Types.GadgetDef)
	local root = getCharacterRoot(owner)
	if not root then
		return
	end

	local cloudPos = root.Position - root.CFrame.LookVector * 6 + Vector3.new(0, 2, 0)
	local cloud = Instance.new("Part")
	cloud.Name = "SmokeBombCloud"
	cloud.Shape = Enum.PartType.Ball
	cloud.Size = Vector3.new(gadgetDef.Power, gadgetDef.Power, gadgetDef.Power)
	cloud.CFrame = CFrame.new(cloudPos)
	cloud.Color = Color3.fromRGB(45, 48, 56)
	cloud.Material = Enum.Material.SmoothPlastic
	cloud.Transparency = 0.25
	cloud.Anchored = true
	cloud.CanCollide = false
	cloud.CanQuery = false
	cloud.Parent = workspace

	local touchConn = cloud.Touched:Connect(function(hit: BasePart)
		local victim = getPlayerFromHit(hit)
		if not victim or victim == owner then
			return
		end
		if PlayerStateManager.GetState(victim) ~= "Parkour" then
			return
		end
		CombatAndGadgetService.ApplyDisruptionToPlayer(victim, "SmokeBlind", Vector3.zero, 2.0)
	end)

	task.delay(gadgetDef.Duration, function()
		touchConn:Disconnect()
		if cloud.Parent then
			cloud:Destroy()
		end
	end)
end

local function onRequestUseGadget(player: Player, _payload: unknown)
	if not RateLimitGuard.Allow(player, "UseGadget", Config.DefaultActionCooldownSeconds) then
		return
	end

	local activeGadget = PlayerStateManager.GetActiveGadget(player)
	if not activeGadget then
		return
	end

	local state = PlayerStateManager.GetState(player)
	if state == "Lobby" then
		return
	end

	local gadgetDef = GadgetsData.GetById(activeGadget)
	if not gadgetDef then
		PlayerStateManager.SetActiveGadget(player, nil)
		return
	end

	-- Clear slot immediately to prevent double activation
	PlayerStateManager.SetActiveGadget(player, nil)

	if activeGadget == "TurboBoost" then
		StatService.ApplyTempBuff(player, "TurboBoost", gadgetDef.Power, 1.0, gadgetDef.Duration)
		player:SetAttribute("TurboActive", true)
		task.delay(gadgetDef.Duration, function()
			if player.Parent == Players then
				player:SetAttribute("TurboActive", false)
			end
		end)
		PlayerDataService.SendToast(player, "Info", "Turbo Boost aktivoitu!")
	elseif activeGadget == "BananaPeel" then
		spawnBananaTrap(player, gadgetDef)
		PlayerDataService.SendToast(player, "Info", "Banaaninkuori pudotettu!")
	elseif activeGadget == "Shockwave" then
		activateShockwave(player, gadgetDef)
		PlayerDataService.SendToast(player, "Info", "Shockwave laukaistu!")
	elseif activeGadget == "Shield" then
		activateShield(player, gadgetDef)
		PlayerDataService.SendToast(player, "Info", "Suojakilpi aktivoitu!")
	elseif activeGadget == "CoinMagnet" then
		activateCoinMagnet(player, gadgetDef)
		PlayerDataService.SendToast(player, "Info", "Kolikkomagneetti aktivoitu!")
	elseif activeGadget == "SmokeBomb" then
		spawnSmokeBomb(player, gadgetDef)
		PlayerDataService.SendToast(player, "Info", "Savupommi pudotettu!")
	end
end

local function bindItemBox(inst: Instance)
	local part = resolveTouchPart(inst)
	if not part then
		return
	end

	local rawBoxId = inst:GetAttribute("BoxId")
	local boxId = if typeof(rawBoxId) == "string" and rawBoxId ~= ""
		then rawBoxId
		else inst:GetFullName()

	local conn = part.Touched:Connect(function(hit: BasePart)
		local player = getPlayerFromHit(hit)
		if not player then
			return
		end

		if PlayerStateManager.GetState(player) ~= "Parkour" then
			return
		end

		if PlayerStateManager.GetActiveGadget(player) ~= nil then
			return
		end

		local perPlayer = itemBoxCooldowns[player]
		if not perPlayer then
			perPlayer = {}
			itemBoxCooldowns[player] = perPlayer
		end

		local now = os.clock()
		if now < (perPlayer[boxId] or 0) then
			return
		end
		perPlayer[boxId] = now + Config.ItemBoxRespawnSeconds

		local chosenId = enabledGadgetPool[rng:NextInteger(1, #enabledGadgetPool)]
		PlayerStateManager.SetActiveGadget(player, chosenId)

		if collectibleCollectedRemote and player.Parent == Players then
			collectibleCollectedRemote:FireClient(player, {
				Target = inst,
				NodeId = boxId,
				Kind = "ItemBox",
				RespawnSeconds = Config.ItemBoxRespawnSeconds,
			})
		end

		local def = GadgetsData.GetById(chosenId)
		local label = if def then def.DisplayName else chosenId
		PlayerDataService.SendToast(player, "Reward", string.format("Picked up Gadget: %s!", label))
	end)

	itemBoxConnections[inst] = conn
end

function CombatAndGadgetService.Init()
	applyDisruptionRemote = Registry.GetOrCreateEvent(Registry.RemoteNames.ApplyDisruption)
	collectibleCollectedRemote =
		Registry.GetOrCreateEvent(Registry.RemoteNames.CollectibleCollected)
	local fireRemote = Registry.GetOrCreateEvent(Registry.RemoteNames.RequestFireWeapon)
	local useGadgetRemote = Registry.GetOrCreateEvent(Registry.RemoteNames.RequestUseGadget)

	table.insert(globalConnections, fireRemote.OnServerEvent:Connect(onRequestFireWeapon))
	table.insert(globalConnections, useGadgetRemote.OnServerEvent:Connect(onRequestUseGadget))
end

function CombatAndGadgetService.Start()
	local tag = Registry.CollectionTags.ItemBox
	for _, inst in CollectionService:GetTagged(tag) do
		bindItemBox(inst)
	end

	table.insert(
		globalConnections,
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst: Instance)
			bindItemBox(inst)
		end)
	)

	table.insert(
		globalConnections,
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst: Instance)
			local conn = itemBoxConnections[inst]
			if conn then
				conn:Disconnect()
				itemBoxConnections[inst] = nil
			end
		end)
	)
end

function CombatAndGadgetService.OnPlayerAdded(player: Player)
	player:SetAttribute("TurboActive", false)
	player:SetAttribute("ShieldActive", false)
	player:SetAttribute("CoinMagnetRadius", 0)
end

function CombatAndGadgetService.OnPlayerRemoving(player: Player)
	lastDisruptedAt[player] = nil
	shieldGenerations[player] = nil
	magnetGenerations[player] = nil
	itemBoxCooldowns[player] = nil
end

function CombatAndGadgetService.OnShutdown()
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)

	for inst, conn in itemBoxConnections do
		conn:Disconnect()
		itemBoxConnections[inst] = nil
	end
end

return table.freeze(CombatAndGadgetService)
