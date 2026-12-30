--!strict
-- M20-03: records how far each player has carried an egg from the start of the track.
-- The server measures it. Only a run that began at the start counts: someone who jumps into the middle
-- of the track to steal an egg has not run that far.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

local CHECK_SECONDS = 0.5
-- A run is under way once the runner has been seen on this first stretch
local START_STRETCH = 400
-- Faster than this between two checks is a teleport, not running
local MAX_STUDS_PER_SECOND = 220

local globalJanitor = Janitor.new()
-- The last distance of a run that counts; nil when the player is not on one
local lastDistance: { [Player]: number } = {}

local function measure(player: Player): number?
	if player:GetAttribute("InRunZone") ~= true then
		return nil
	end
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return nil
	end
	return GameConfig.WorldCoordinates.DropInStart.Z - root.Position.Z
end

local function check(player: Player, elapsed: number)
	local distance = measure(player)
	if not distance then
		lastDistance[player] = nil
		return
	end
	local last = lastDistance[player]
	if last == nil then
		if distance < START_STRETCH then
			lastDistance[player] = distance
		end
		return
	end
	if math.abs(distance - last) > MAX_STUDS_PER_SECOND * elapsed then
		lastDistance[player] = nil
		return
	end
	lastDistance[player] = distance
	if player:GetAttribute("CarriedEggRarity") ~= nil then
		PlotAndEconomyService.RecordBestRunDistance(player, distance)
	end
end

local RunRecordService = {
	Order = 60,
}

function RunRecordService.Start()
	local waited = 0
	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		waited += dt
		if waited < CHECK_SECONDS then
			return
		end
		local elapsed = waited
		waited = 0
		for _, player in Players:GetPlayers() do
			check(player, elapsed)
		end
	end))
end

function RunRecordService.OnPlayerRemoving(player: Player)
	lastDistance[player] = nil
end

function RunRecordService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(lastDistance)
end

return table.freeze(RunRecordService)
