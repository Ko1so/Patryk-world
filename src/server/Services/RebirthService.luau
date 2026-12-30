--!strict
-- Rebirth was replaced by Player Level in M15-02. This stub answers old Rebirth requests without
-- touching the profile. Old saves are converted in PlotAndEconomyService.ReconcileProfile.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript
)

local REPLACED_MESSAGE = "Rebirth has been replaced by Endless Leveling & Overclocking!"

local rebirthResultRemote: RemoteEvent? = nil
local requestConnection: RBXScriptConnection? = nil

local RebirthService = {
	Order = 23,
}

function RebirthService.TryRebirth(player: Player): (boolean, string)
	if rebirthResultRemote and player.Parent == Players then
		rebirthResultRemote:FireClient(player, { Success = false, Message = REPLACED_MESSAGE })
	end
	return false, REPLACED_MESSAGE
end

function RebirthService.Init()
	rebirthResultRemote = Remotes.GetEvent(Remotes.EventNames.RebirthResult)
	requestConnection = Remotes.GetEvent(Remotes.EventNames.RequestRebirth).OnServerEvent
		:Connect(function(player: Player)
			RebirthService.TryRebirth(player)
		end)
end

function RebirthService.OnShutdown()
	if requestConnection then
		requestConnection:Disconnect()
		requestConnection = nil
	end
end

return table.freeze(RebirthService)
