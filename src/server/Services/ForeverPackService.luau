--!strict
-- [DEV 3] Forever Pack progress (Order = 17.4). The step lives in the profile and resets at 00:00 UTC.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DevProductConfig = require(ConfigFolder:WaitForChild("DevProductConfig") :: ModuleScript)
local ForeverPackConfig = require(ConfigFolder:WaitForChild("ForeverPackConfig") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local DevProductService = require(script.Parent:WaitForChild("DevProductService") :: ModuleScript)
local MonetizationProfileService =
	require(script.Parent:WaitForChild("MonetizationProfileService") :: ModuleScript)
local PolicyGateService = require(script.Parent:WaitForChild("PolicyGateService") :: ModuleScript)
local RewardGrantService = require(script.Parent:WaitForChild("RewardGrantService") :: ModuleScript)

type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile

local SECONDS_PER_DAY = 86400
local CLAIM_COOLDOWN_SECONDS = 0.4
local GOLD = Color3.fromRGB(255, 212, 54)

local globalJanitor = Janitor.new()
local lastClaimAt: { [Player]: number } = {}
local syncRemote: RemoteEvent? = nil

local ForeverPackService = {
	Order = 17.4,
}

local function serverNow(): number
	return math.floor(Workspace:GetServerTimeNow())
end

local function refreshDay(profile: PupupomppuProfile): number
	local today = ForeverPackConfig.GetDayKey(serverNow())
	if profile.ForeverPackDayKey ~= today then
		profile.ForeverPackDayKey = today
		profile.ForeverPackStep = 1
	end
	return profile.ForeverPackStep or 1
end

local function sync(player: Player)
	local profile = MonetizationProfileService.Get(player)
	local remote = syncRemote
	if not profile or not remote or player.Parent ~= Players then
		return
	end
	local step = refreshDay(profile)
	local now = serverNow()
	remote:FireClient(player, {
		Step = step,
		ResetsAt = now - now % SECONDS_PER_DAY + SECONDS_PER_DAY,
	})
	player:SetAttribute("ForeverPackFreeReady", ForeverPackConfig.Resolve(step).ProductKey == nil)
end

local function onStepRequest(player: Player)
	local now = os.clock()
	if now - (lastClaimAt[player] or 0) < CLAIM_COOLDOWN_SECONDS then
		return
	end
	lastClaimAt[player] = now

	local profile = MonetizationProfileService.Get(player)
	if not profile then
		return
	end
	local step = refreshDay(profile)
	local def, cycle = ForeverPackConfig.Resolve(step)
	if def.ProductKey then
		DevProductService.PromptProduct(player, def.ProductKey :: any)
		return
	end
	local rewards = ForeverPackConfig.GetRewards(def, cycle, PolicyGateService.IsRestricted(player))
	if RewardGrantService.Grant(player, rewards) then
		profile.ForeverPackStep = step + 1
		MonetizationProfileService.RequestSave(player)
		DevProductService.Notify(player, "FREE REWARD: " .. rewards[1].Label .. "!", GOLD)
		sync(player)
	end
end

function ForeverPackService.Init()
	syncRemote = Remotes.GetEvent(Remotes.EventNames.ForeverPackSync)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestForeverPackStep).OnServerEvent
			:Connect(onStepRequest)
	)

	for _, stepDef in ForeverPackConfig.Steps do
		if not stepDef.ProductKey then
			continue
		end
		DevProductService.Register(stepDef.ProductKey :: any, {
			CanBuy = function(player: Player): (boolean, string?)
				local profile = MonetizationProfileService.Get(player)
				if not profile then
					return false, nil
				end
				local current, cycle = ForeverPackConfig.Resolve(refreshDay(profile))
				if current.Step ~= stepDef.Step then
					return false, "Claim the earlier Forever Pack rewards first!"
				end
				return RewardGrantService.CanGrant(
					player,
					ForeverPackConfig.GetRewards(
						stepDef,
						cycle,
						PolicyGateService.IsRestricted(player)
					)
				)
			end,
			Grant = function(player: Player, profile: PupupomppuProfile): boolean
				local step = refreshDay(profile)
				local current, cycle = ForeverPackConfig.Resolve(step)
				local rewards = ForeverPackConfig.GetRewards(
					stepDef,
					cycle,
					PolicyGateService.IsRestricted(player)
				)
				if not RewardGrantService.Grant(player, rewards, "Shop") then
					return false
				end
				-- A receipt can arrive after the daily reset; the reward is still owed.
				if current.Step == stepDef.Step then
					profile.ForeverPackStep = step + 1
				end
				return true
			end,
			AfterSave = function(player: Player, def: DevProductConfig.DevProductDef)
				DevProductService.Notify(player, "FOREVER PACK STEP UNLOCKED!", def.AccentColor)
				sync(player)
			end,
		})
	end
end

function ForeverPackService.Start()
	-- One wake-up per UTC day to push the reset to everyone online.
	globalJanitor:Add(task.spawn(function()
		while true do
			task.wait(SECONDS_PER_DAY - serverNow() % SECONDS_PER_DAY + 1)
			for _, player in Players:GetPlayers() do
				sync(player)
			end
		end
	end))
end

function ForeverPackService.OnPlayerAdded(player: Player)
	sync(player)
end

function ForeverPackService.OnPlayerRemoving(player: Player)
	lastClaimAt[player] = nil
end

function ForeverPackService.OnShutdown()
	globalJanitor:Cleanup()
end

return table.freeze(ForeverPackService)
