--!strict
-- [DEV 2] M12-02: Exponential Rebirth / Ascension Service (Order = 23).
-- Cost = 50_000 * 4.5^(Rebirths).
-- Resets ONLY Cash, StoredCollectorCash, JumpPower, DancePadLevel, OwnedLegs & EquippedLegs.
-- NEVER resets Pets, Equip Slots, Gamepasses, Trails/Dances, Egg Index, Rebirths, Codes or Titles!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local LegUpgradeConfig = require(ConfigFolder:WaitForChild("LegUpgradeConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local RebirthConfig = require(ConfigFolder:WaitForChild("RebirthConfig") :: ModuleScript)
local SkyBiomeConfig = require(ConfigFolder:WaitForChild("SkyBiomeConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

local globalJanitor = Janitor.new()
local rebirthLocks: { [Player]: boolean } = {}
local rebirthResultRemote: RemoteEvent? = nil

local cachedEventBus: any = nil
local checkedEventBus = false

local function emitRebirthEvent(player: Player, newRebirths: number)
	if not checkedEventBus then
		checkedEventBus = true
		local mod = script.Parent:FindFirstChild("GameEventBus")
		if mod and mod:IsA("ModuleScript") then
			local ok, bus = pcall(require, mod)
			if ok and typeof(bus) == "table" then
				cachedEventBus = bus
			end
		end
	end
	if cachedEventBus and typeof(cachedEventBus.Fire) == "function" then
		pcall(cachedEventBus.Fire, "PlayerRebirthed", player, newRebirths)
	end
end

local RebirthService = {
	Order = 23,
}

function RebirthService.TryRebirth(player: Player): (boolean, string)
	if rebirthLocks[player] then
		return false, "Rebirth already processing..."
	end
	if player:GetAttribute("InRunZone") == true then
		local msg = "Return to your Safe Home Lobby before Rebirthing!"
		if rebirthResultRemote and player.Parent == Players then
			rebirthResultRemote:FireClient(player, { Success = false, Message = msg })
		end
		return false, msg
	end

	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return false, "Profile not loaded yet."
	end

	rebirthLocks[player] = true

	local currentRebirths = profile.Rebirths or 0
	local cost = RebirthConfig.GetNextRebirthCost(currentRebirths)
	if profile.Cash < cost then
		rebirthLocks[player] = nil
		local msg = string.format(
			"Need %s Cash to reach Rebirth #%d!",
			PetMutationConfig.FormatCash(cost),
			currentRebirths + 1
		)
		if rebirthResultRemote and player.Parent == Players then
			rebirthResultRemote:FireClient(player, {
				Success = false,
				Message = msg,
				Rebirths = currentRebirths,
				NextCost = cost,
			})
		end
		return false, msg
	end

	local prevIncubators = RebirthConfig.GetUnlockedIncubatorCount(currentRebirths)

	-- Reset ONLY temporary run progression; NEVER reset Pets, Slots, Gamepasses, Index, Titles, Cosmetics!
	profile.Cash = GameConfig.StartingCash
	profile.StoredCollectorCash = 0
	profile.JumpPower = SkyBiomeConfig.StartingJumpPower
	profile.DancePadLevel = 1
	profile.OwnedLegs = {
		[LegUpgradeConfig.DefaultId] = true,
	}
	profile.EquippedLegs = LegUpgradeConfig.DefaultId
	profile.Rebirths = currentRebirths + 1

	local newRebirths = profile.Rebirths :: number
	local newIncubators = RebirthConfig.GetUnlockedIncubatorCount(newRebirths)
	local newTier = RebirthConfig.GetPlotTier(newRebirths)
	local cashMult = RebirthConfig.GetCashMultiplier(newRebirths)
	local jumpMult = RebirthConfig.GetJumpApexMultiplier(newRebirths)
	local nextCost = RebirthConfig.GetNextRebirthCost(newRebirths)

	PlotAndEconomyService.SyncProfileNow(player)
	emitRebirthEvent(player, newRebirths)

	local extraMsg = if newIncubators > prevIncubators
		then string.format(" + UNLOCKED INCUBATOR #%d!", newIncubators)
		else ""
	local successMsg = string.format(
		"REBIRTH #%d! Permanent %.1fx Cash & %.2fx Jump Apex%s",
		newRebirths,
		cashMult,
		jumpMult,
		extraMsg
	)

	if rebirthResultRemote and player.Parent == Players then
		rebirthResultRemote:FireClient(player, {
			Success = true,
			Message = successMsg,
			Rebirths = newRebirths,
			CashMultiplier = cashMult,
			JumpApexMultiplier = jumpMult,
			UnlockedIncubators = newIncubators,
			PlotTier = newTier.Id,
			PlotTierName = newTier.DisplayName,
			NextCost = nextCost,
		})
	end

	if newRebirths >= 1 then
		PlotAndEconomyService.BroadcastServerBanner(
			string.format(
				"🌟 %s ASCENDED TO REBIRTH #%d (%s · %.1fx Cash)!",
				player.DisplayName,
				newRebirths,
				newTier.DisplayName,
				cashMult
			),
			newTier.AccentColor
		)
	end

	rebirthLocks[player] = nil
	return true, successMsg
end

function RebirthService.Init()
	rebirthResultRemote = Remotes.GetEvent(Remotes.EventNames.RebirthResult)

	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestRebirth).OnServerEvent
			:Connect(function(player: Player)
				RebirthService.TryRebirth(player)
			end)
	)
end

function RebirthService.Start() end

function RebirthService.OnPlayerRemoving(player: Player)
	rebirthLocks[player] = nil
end

function RebirthService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(rebirthLocks)
end

return table.freeze(RebirthService)
