--!strict
-- M17-02: saves the player's settings in the profile (Order = 46). The client applies a change at once
-- and sends the whole set shortly after; nothing here changes gameplay.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SettingsConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("SettingsConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)

local MIN_SAVE_INTERVAL_SECONDS = 0.25

local globalJanitor = Janitor.new()

local SettingsService = {
	Order = 46,
}

function SettingsService.Init()
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestSaveSettings).OnServerEvent
			:Connect(function(player: Player, raw: unknown)
				if not RateLimitGuard.Allow(player, "SaveSettings", MIN_SAVE_INTERVAL_SECONDS) then
					return
				end
				local profile = PlotAndEconomyService.GetProfile(player)
				if profile then
					profile.Settings = SettingsConfig.Sanitize(raw)
				end
			end)
	)
end

function SettingsService.Cleanup()
	globalJanitor:Cleanup()
end

return table.freeze(SettingsService)
