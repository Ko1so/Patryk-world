--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local PetsData = require(DataFolder:WaitForChild("Pets") :: ModuleScript)
local ShoesData = require(DataFolder:WaitForChild("Shoes") :: ModuleScript)
local WeaponsData = require(DataFolder:WaitForChild("Weapons") :: ModuleScript)

local BossService = require(script.Parent:WaitForChild("BossService") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local StatService = require(script.Parent:WaitForChild("StatService") :: ModuleScript)

local DUPLICATE_DROP_COINS = 150
local SHOP_COOLDOWN_SECONDS = 0.25

local lastShopActionAt: { [Player]: number } = {}
local connections: { RBXScriptConnection } = {}
local equippedGearSyncRemote: RemoteEvent? = nil

local function checkCooldown(player: Player): boolean
	local now = os.clock()
	local prev = lastShopActionAt[player] or 0
	if now - prev < SHOP_COOLDOWN_SECONDS then
		return false
	end
	lastShopActionAt[player] = now
	return true
end

local function countEquippedPets(profile: Types.PlayerProfile): number
	local count = 0
	for _, petInst in profile.OwnedPets do
		if petInst.Equipped then
			count += 1
		end
	end
	return count
end

local function buildEquippedGearMap(): Types.EquippedGearMap
	local map: Types.EquippedGearMap = {}
	for _, player in Players:GetPlayers() do
		local profile = PlayerDataService.GetProfile(player)
		if profile then
			local petIds: { string } = {}
			for _, petInst in profile.OwnedPets do
				if petInst.Equipped then
					table.insert(petIds, petInst.PetId)
				end
			end
			map[player.UserId] = {
				ShoeId = profile.EquippedShoe,
				WeaponId = profile.EquippedWeapon,
				PetIds = petIds,
			}
		end
	end
	return map
end

local ShopService = {
	Order = 42,
}

function ShopService.BroadcastEquippedGear()
	if not equippedGearSyncRemote then
		return
	end
	equippedGearSyncRemote:FireAllClients(buildEquippedGearMap())
end

function ShopService.GrantBossDrop(
	player: Player,
	category: Types.GearCategory,
	itemId: string
): boolean
	local profile = PlayerDataService.GetProfile(player)
	if not profile then
		return false
	end

	if category == "Shoe" then
		if not ShoesData.GetById(itemId) then
			return false
		end
		if profile.OwnedShoes[itemId] then
			PlayerDataService.AddCoins(player, DUPLICATE_DROP_COINS)
			return false
		end
		profile.OwnedShoes[itemId] = true
		PlayerDataService.MarkDirty(player)
		PlayerDataService.SyncToClient(player)
		return true
	elseif category == "Weapon" then
		if not WeaponsData.GetById(itemId) then
			return false
		end
		if profile.OwnedWeapons[itemId] then
			PlayerDataService.AddCoins(player, DUPLICATE_DROP_COINS)
			return false
		end
		profile.OwnedWeapons[itemId] = true
		PlayerDataService.MarkDirty(player)
		PlayerDataService.SyncToClient(player)
		return true
	elseif category == "Pet" then
		if not PetsData.GetById(itemId) then
			return false
		end
		local autoEquip = countEquippedPets(profile) < Config.MaxEquippedPets
		table.insert(profile.OwnedPets, {
			InstanceId = HttpService:GenerateGUID(false),
			PetId = itemId,
			Equipped = autoEquip,
		})
		PlayerDataService.MarkDirty(player)
		PlayerDataService.SyncToClient(player)
		if autoEquip then
			StatService.ApplyPlayerStats(player)
			ShopService.BroadcastEquippedGear()
		end
		return true
	end

	return false
end

local function onRequestBuyGear(player: Player, payload: unknown)
	if typeof(payload) ~= "table" or not checkCooldown(player) then
		return
	end

	local data = payload :: { [string]: unknown }
	local category = data.Category
	local itemId = data.ItemId
	if
		typeof(category) ~= "string"
		or typeof(itemId) ~= "string"
		or #itemId == 0
		or #itemId > 64
	then
		return
	end

	local profile = PlayerDataService.GetProfile(player)
	if not profile then
		return
	end

	if category == "Shoe" then
		local def = ShoesData.GetById(itemId)
		if not def or def.BossDropOnly then
			return
		end
		if profile.OwnedShoes[itemId] then
			PlayerDataService.SendToast(player, "Info", "Omistat jo nämä kengät!")
			return
		end
		if not PlayerDataService.SpendCoins(player, def.Cost) then
			PlayerDataService.SendToast(player, "Error", "Ei tarpeeksi kolikoita!")
			return
		end
		profile.OwnedShoes[itemId] = true
		profile.EquippedShoe = itemId
		PlayerDataService.MarkDirty(player)
		PlayerDataService.SyncToClient(player)
		StatService.ApplyPlayerStats(player)
		ShopService.BroadcastEquippedGear()
		PlayerDataService.SendToast(
			player,
			"Reward",
			string.format("Ostit kengät: %s!", def.DisplayName)
		)
	elseif category == "Weapon" then
		local def = WeaponsData.GetById(itemId)
		if not def or def.BossDropOnly then
			return
		end
		if profile.OwnedWeapons[itemId] then
			PlayerDataService.SendToast(player, "Info", "Omistat jo tämän aseen!")
			return
		end
		if not PlayerDataService.SpendCoins(player, def.Cost) then
			PlayerDataService.SendToast(player, "Error", "Ei tarpeeksi kolikoita!")
			return
		end
		profile.OwnedWeapons[itemId] = true
		profile.EquippedWeapon = itemId
		PlayerDataService.MarkDirty(player)
		PlayerDataService.SyncToClient(player)
		ShopService.BroadcastEquippedGear()
		PlayerDataService.SendToast(
			player,
			"Reward",
			string.format("Ostit aseen: %s!", def.DisplayName)
		)
	elseif category == "Pet" then
		local def = PetsData.GetById(itemId)
		if not def or def.BossDropOnly then
			return
		end
		if not PlayerDataService.SpendCoins(player, def.Cost) then
			PlayerDataService.SendToast(player, "Error", "Ei tarpeeksi kolikoita!")
			return
		end
		local autoEquip = countEquippedPets(profile) < Config.MaxEquippedPets
		table.insert(profile.OwnedPets, {
			InstanceId = HttpService:GenerateGUID(false),
			PetId = itemId,
			Equipped = autoEquip,
		})
		PlayerDataService.MarkDirty(player)
		PlayerDataService.SyncToClient(player)
		StatService.ApplyPlayerStats(player)
		ShopService.BroadcastEquippedGear()
		PlayerDataService.SendToast(
			player,
			"Reward",
			string.format("Sait petin: %s!", def.DisplayName)
		)
	end
end

local function onRequestEquipGear(player: Player, payload: unknown)
	if typeof(payload) ~= "table" or not checkCooldown(player) then
		return
	end

	local data = payload :: { [string]: unknown }
	local category = data.Category
	local targetId = data.ItemIdOrInstanceId
	local equip = data.Equip
	if
		typeof(category) ~= "string"
		or typeof(targetId) ~= "string"
		or #targetId == 0
		or #targetId > 64
		or typeof(equip) ~= "boolean"
	then
		return
	end

	local profile = PlayerDataService.GetProfile(player)
	if not profile then
		return
	end

	if category == "Shoe" then
		if not equip or profile.OwnedShoes[targetId] ~= true or not ShoesData.GetById(targetId) then
			return
		end
		profile.EquippedShoe = targetId
		PlayerDataService.MarkDirty(player)
		PlayerDataService.SyncToClient(player)
		StatService.ApplyPlayerStats(player)
		ShopService.BroadcastEquippedGear()
	elseif category == "Weapon" then
		if
			not equip
			or profile.OwnedWeapons[targetId] ~= true
			or not WeaponsData.GetById(targetId)
		then
			return
		end
		profile.EquippedWeapon = targetId
		PlayerDataService.MarkDirty(player)
		PlayerDataService.SyncToClient(player)
		ShopService.BroadcastEquippedGear()
	elseif category == "Pet" then
		local found: Types.PetInstance? = nil
		for _, petInst in profile.OwnedPets do
			if petInst.InstanceId == targetId then
				found = petInst
				break
			end
		end
		if not found then
			return
		end

		if equip and not found.Equipped then
			if countEquippedPets(profile) >= Config.MaxEquippedPets then
				PlayerDataService.SendToast(
					player,
					"Error",
					string.format(
						"Enintään %d pettiä voi olla varustettuna!",
						Config.MaxEquippedPets
					)
				)
				return
			end
			found.Equipped = true
		elseif not equip and found.Equipped then
			found.Equipped = false
		else
			return
		end

		PlayerDataService.MarkDirty(player)
		PlayerDataService.SyncToClient(player)
		StatService.ApplyPlayerStats(player)
		ShopService.BroadcastEquippedGear()
	end
end

function ShopService.Init()
	equippedGearSyncRemote = Registry.GetOrCreateEvent(Registry.RemoteNames.EquippedGearSync)
	local buyRemote = Registry.GetOrCreateEvent(Registry.RemoteNames.RequestBuyGear)
	local equipRemote = Registry.GetOrCreateEvent(Registry.RemoteNames.RequestEquipGear)

	table.insert(connections, buyRemote.OnServerEvent:Connect(onRequestBuyGear))
	table.insert(connections, equipRemote.OnServerEvent:Connect(onRequestEquipGear))

	BossService.RegisterLootDropHandler(ShopService.GrantBossDrop)
end

function ShopService.Start() end

function ShopService.OnPlayerAdded(_player: Player)
	ShopService.BroadcastEquippedGear()
end

function ShopService.OnPlayerRemoving(player: Player)
	lastShopActionAt[player] = nil
	task.defer(ShopService.BroadcastEquippedGear)
end

function ShopService.OnShutdown()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
end

return table.freeze(ShopService)
