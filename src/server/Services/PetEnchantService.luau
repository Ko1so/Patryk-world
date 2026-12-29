--!strict
-- [DEV 2] M12-02: Pet Trait / Enchantment Cash Sink Service (Order = 24).
-- Players spend scaling Cash to roll 1 of 5 high-impact passive traits on any owned pet:
-- MagnetCash, LuckyAura, FastHatch, HeatExtender, HeavyWeight!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

local globalJanitor = Janitor.new()
local enchantLocks: { [Player]: boolean } = {}
local rng = Random.new()
local enchantResultRemote: RemoteEvent? = nil

local PetEnchantService = {
	Order = 24,
}

function PetEnchantService.TryEnchantPet(player: Player, petUid: string): (boolean, string)
	if enchantLocks[player] then
		return false, "Enchanting in progress..."
	end
	if player:GetAttribute("InRunZone") == true then
		return false, "Enchant pets safely in your Home Lobby!"
	end
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return false, "Profile not ready."
	end

	local targetPet = nil
	for _, pet in profile.Pets do
		if pet.Uid == petUid then
			targetPet = pet
			break
		end
	end
	if not targetPet then
		return false, "Pet not found!"
	end

	enchantLocks[player] = true

	local cost = PetMutationConfig.GetEnchantCost(profile.Rebirths or 0, targetPet.Rarity)
	if not PlotAndEconomyService.SpendCash(player, cost) then
		enchantLocks[player] = nil
		local msg = string.format("Need %s Cash to Enchant!", PetMutationConfig.FormatCash(cost))
		if enchantResultRemote and player.Parent == Players then
			enchantResultRemote:FireClient(player, {
				Success = false,
				PetUid = petUid,
				Message = msg,
			})
		end
		return false, msg
	end

	local newTrait = PetMutationConfig.RollRandomTrait(rng, targetPet.Trait)
	targetPet.Trait = newTrait.Id
	PlotAndEconomyService.SyncProfileNow(player)

	local msg = string.format("ENCHANTED %s -> %s!", targetPet.Name, newTrait.DisplayName)
	if enchantResultRemote and player.Parent == Players then
		enchantResultRemote:FireClient(player, {
			Success = true,
			PetUid = petUid,
			TraitId = newTrait.Id,
			TraitName = newTrait.DisplayName,
			TraitDesc = newTrait.ShortDesc,
			TraitColor = newTrait.Color,
			Message = msg,
		})
	end

	enchantLocks[player] = nil
	return true, msg
end

function PetEnchantService.Init()
	enchantResultRemote = Remotes.GetEvent(Remotes.EventNames.EnchantPetResult)

	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestEnchantPet).OnServerEvent
			:Connect(function(player: Player, petUid: unknown)
				if typeof(petUid) == "string" and #petUid > 0 then
					PetEnchantService.TryEnchantPet(player, petUid)
				end
			end)
	)
end

function PetEnchantService.Start() end

function PetEnchantService.OnPlayerRemoving(player: Player)
	enchantLocks[player] = nil
end

function PetEnchantService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(enchantLocks)
end

return table.freeze(PetEnchantService)
