--!strict
-- M11-07b: Server-Authoritative Pet Golden (2.5x) & Rainbow (5.0x) Fuse Machine Service (Order = 20).
-- Fuels pet-collection demand and egg hatching by letting players fuse:
--   - 5x Standard pets of the same rarity -> 1x GOLDEN pet (2.5x Cash/s!)
--   - 5x GOLDEN pets of the same rarity   -> 1x RAINBOW (Prismatic) pet (5.0x Cash/s!)
-- Protected by atomic per-player locks (zero duplication exploits!) and fires the 3D Hatch Reveal!

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type HatchedPetRecord = PupupomppuTypes.HatchedPetRecord
type EggRarity = PupupomppuTypes.EggRarity

local FUSE_REQUIRED_COUNT = 5
local GOLDEN_MULT = 2.5
local RAINBOW_MULT = 2.0 -- On top of Golden (2.5x * 2.0 = 5.0x base!)

local globalJanitor = Janitor.new()
local fuseLocks: { [Player]: boolean } = {}
local rng = Random.new()

local fuseResultRemote: RemoteEvent? = nil
local eggHatchedRemote: RemoteEvent? = nil

local function isGoldenPet(name: string): boolean
	return string.sub(name, 1, 7) == "Golden "
end

local function isRainbowOrPrismatic(name: string): boolean
	return string.sub(name, 1, 8) == "Rainbow " or string.sub(name, 1, 10) == "Prismatic "
end

local function stripPrefix(name: string): string
	for _, p in { "Prismatic ", "Rainbow ", "Diamond ", "Golden ", "Silver " } do
		if string.sub(name, 1, #p) == p then
			return string.sub(name, #p + 1)
		end
	end
	return name
end

local function sendResult(player: Player, ok: boolean, message: string, accent: Color3)
	if fuseResultRemote and player.Parent == Players then
		fuseResultRemote:FireClient(player, {
			Success = ok,
			Message = message,
			AccentColor = accent,
		})
	end
end

local function tryFuse(player: Player, targetTier: "Golden" | "Rainbow")
	if fuseLocks[player] or player:GetAttribute("InRunZone") == true then
		return
	end
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return
	end
	fuseLocks[player] = true

	-- Group eligible pets by rarity, picking the highest-rarity eligible group with >= 5 pets!
	local byRarity: { [EggRarity]: { HatchedPetRecord } } = {}
	for _, pet in profile.Pets do
		local eligible = if targetTier == "Golden"
			then (not isGoldenPet(pet.Name) and not isRainbowOrPrismatic(pet.Name))
			else isGoldenPet(pet.Name)
		if eligible then
			local list = byRarity[pet.Rarity]
			if not list then
				list = {}
				byRarity[pet.Rarity] = list
			end
			table.insert(list, pet)
		end
	end

	local chosenRarity: EggRarity? = nil
	local chosenGroup: { HatchedPetRecord }? = nil
	for i = #EggConfig.Order, 1, -1 do
		local r = EggConfig.Order[i]
		local g = byRarity[r]
		if g and #g >= FUSE_REQUIRED_COUNT then
			chosenRarity = r
			chosenGroup = g
			break
		end
	end

	if not chosenRarity or not chosenGroup then
		fuseLocks[player] = nil
		sendResult(
			player,
			false,
			if targetTier == "Golden"
				then "Need 5 standard pets of the same rarity to fuse a GOLDEN Pet (2.5x)!"
				else "Need 5 GOLDEN pets of the same rarity to fuse a RAINBOW Pet (5.0x)!",
			Color3.fromRGB(255, 130, 82)
		)
		return
	end

	-- Consume the 5 lowest-earning pets in that group so players keep their strongest variants!
	table.sort(chosenGroup, function(a, b)
		return a.CashPerSec < b.CashPerSec
	end)

	local consumeSet: { [string]: boolean } = {}
	local avgRate = 0
	local bestBaseName = stripPrefix(chosenGroup[FUSE_REQUIRED_COUNT].Name)
	for i = 1, FUSE_REQUIRED_COUNT do
		consumeSet[chosenGroup[i].Uid] = true
		avgRate += chosenGroup[i].CashPerSec
	end
	avgRate /= FUSE_REQUIRED_COUNT

	-- Remove consumed pets from Pets & EquippedPetUids atomically
	for i = #profile.Pets, 1, -1 do
		if consumeSet[profile.Pets[i].Uid] then
			table.remove(profile.Pets, i)
		end
	end
	for i = #profile.EquippedPetUids, 1, -1 do
		if consumeSet[profile.EquippedPetUids[i]] then
			table.remove(profile.EquippedPetUids, i)
		end
	end

	local newPrefix = if targetTier == "Golden" then "Golden " else "Prismatic "
	local newMult = if targetTier == "Golden" then GOLDEN_MULT else RAINBOW_MULT
	local newName = newPrefix .. bestBaseName
	local newRate = math.max(2, math.floor(avgRate * newMult + 0.5))
	local newUid =
		string.format("fuse_%d_%d_%d", player.UserId, os.time(), rng:NextInteger(1000, 9999))

	local fusedPet: HatchedPetRecord = {
		Uid = newUid,
		Name = newName,
		Rarity = chosenRarity,
		CashPerSec = newRate,
	}
	table.insert(profile.Pets, fusedPet)
	local isNew = profile.DiscoveredPetNames[newName] ~= true
	profile.DiscoveredPetNames[newName] = true

	-- Auto-equip best pets so the shiny new Golden/Rainbow pet hops straight into the Meadow!
	PlotAndEconomyService.EquipBestPets(player)

	local accent = if targetTier == "Golden"
		then Color3.fromRGB(255, 212, 54)
		else Color3.fromRGB(255, 86, 244)
	sendResult(
		player,
		true,
		string.format("FUSE SUCCESS! Created %s (+$%d/s)!", newName, newRate),
		accent
	)

	if eggHatchedRemote and player.Parent == Players then
		eggHatchedRemote:FireClient(player, {
			PetName = newName,
			Rarity = chosenRarity,
			CashPerSec = newRate,
			IsNew = isNew,
			AutoEquipped = true,
			SoldForOverflow = false,
			SellValue = 0,
		})
	end

	fuseLocks[player] = nil
end

local function bindFuseMachine(machine: Instance)
	local glass = machine:FindFirstChild("FusionChamber")
	local base = machine:FindFirstChild("FuseBase")
	local goldPrompt = if glass then glass:FindFirstChild("FuseGoldenPrompt") else nil
	local rainPrompt = if base then base:FindFirstChild("FuseRainbowPrompt") else nil

	if goldPrompt and goldPrompt:IsA("ProximityPrompt") then
		globalJanitor:Add(goldPrompt.Triggered:Connect(function(player: Player)
			tryFuse(player, "Golden")
		end))
	end
	if rainPrompt and rainPrompt:IsA("ProximityPrompt") then
		globalJanitor:Add(rainPrompt.Triggered:Connect(function(player: Player)
			tryFuse(player, "Rainbow")
		end))
	end
end

local PetFuseService = {
	Order = 20,
}

function PetFuseService.Init()
	fuseResultRemote = Remotes.GetEvent(Remotes.EventNames.PetFuseResult)
	eggHatchedRemote = Remotes.GetEvent(Remotes.EventNames.EggHatched)

	local reqRemote = Remotes.GetEvent(Remotes.EventNames.RequestFusePets)
	globalJanitor:Add(reqRemote.OnServerEvent:Connect(function(player: Player, rawTier: unknown)
		if rawTier == "Golden" or rawTier == "Rainbow" then
			tryFuse(player, rawTier)
		end
	end))
end

function PetFuseService.Start()
	for _, m in CollectionService:GetTagged("PetFuseMachine") do
		bindFuseMachine(m)
	end
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal("PetFuseMachine"):Connect(bindFuseMachine)
	)
end

function PetFuseService.OnPlayerRemoving(player: Player)
	fuseLocks[player] = nil
end

function PetFuseService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(fuseLocks)
end

return table.freeze(PetFuseService)
