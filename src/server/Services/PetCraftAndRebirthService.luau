--!strict
-- [DEV 2] M12-02: Deprecates legacy Coin-based Craft/Rebirth service cleanly!
-- Forwards legacy RequestRebirth -> RebirthService & RequestCraftPet -> PetFuseService
-- so there are ZERO conflicting Coins/RebirthCount/EquippedTrail attribute overwrites.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local PetFuseService = require(script.Parent:WaitForChild("PetFuseService") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)
local RebirthService = require(script.Parent:WaitForChild("RebirthService") :: ModuleScript)

export type PetTier = "Normal" | "Shiny" | "Golden"

local globalConnections: { RBXScriptConnection } = {}

local PetCraftAndRebirthService = {
	Order = 34,
}

function PetCraftAndRebirthService.GetPetTier(player: Player, instanceId: string): PetTier
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return "Normal"
	end
	for _, pet in profile.Pets do
		if pet.Uid == instanceId then
			if pet.FuseTier == 2 then
				return "Golden"
			elseif pet.FuseTier == 1 then
				return "Shiny"
			end
			break
		end
	end
	return "Normal"
end

function PetCraftAndRebirthService.GetPetTierMultiplier(player: Player, instanceId: string): number
	local tier = PetCraftAndRebirthService.GetPetTier(player, instanceId)
	if tier == "Golden" then
		return 5.0
	elseif tier == "Shiny" then
		return 2.5
	end
	return 1.0
end

function PetCraftAndRebirthService.GetRebirthCount(player: Player): number
	local profile = PlotAndEconomyService.GetProfile(player)
	return if profile and profile.Rebirths then profile.Rebirths else 0
end

function PetCraftAndRebirthService.Init()
	local craftRemote = Registry.GetOrCreateEvent("RequestCraftPet")
	local rebirthRemote = Registry.GetOrCreateEvent("RequestRebirth")

	table.insert(
		globalConnections,
		craftRemote.OnServerEvent:Connect(function(player: Player, payload: unknown)
			if not RateLimitGuard.Allow(player, "LegacyCraftPet", 0.35) then
				return
			end
			local tier: "Golden" | "Rainbow" = "Golden"
			if typeof(payload) == "table" then
				local rawTier = (payload :: { [string]: unknown }).TargetTier
				if rawTier == "Rainbow" or rawTier == "Prismatic" then
					tier = "Rainbow"
				end
			end
			PetFuseService.TryFuse(player, tier)
		end)
	)

	table.insert(
		globalConnections,
		rebirthRemote.OnServerEvent:Connect(function(player: Player)
			if not RateLimitGuard.Allow(player, "LegacyRebirth", 0.75) then
				return
			end
			RebirthService.TryRebirth(player)
		end)
	)
end

function PetCraftAndRebirthService.Start() end

function PetCraftAndRebirthService.OnPlayerAdded(_player: Player) end

function PetCraftAndRebirthService.OnPlayerRemoving(_player: Player) end

function PetCraftAndRebirthService.OnShutdown()
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)
end

return table.freeze(PetCraftAndRebirthService)
