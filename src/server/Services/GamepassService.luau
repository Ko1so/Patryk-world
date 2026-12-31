--!strict
-- Server-authoritative Robux Gamepass Service (Order = 13, M10-07).
-- Uses MarketplaceService:UserOwnsGamePassAsync + PromptGamePassPurchase + PromptGamePassPurchaseFinished.
-- When a pass has GamePassId == 0 in Roblox Studio, supports an instant Studio Dev-Test unlock so
-- developers can test every multiplier & UI state before publishing real Creator Hub GamePass IDs.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local GamepassConfig = require(ConfigFolder:WaitForChild("GamepassConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local PolicyGateService = require(script.Parent:WaitForChild("PolicyGateService") :: ModuleScript)

type GamepassId = GamepassConfig.GamepassId
-- `isNew` is true for a purchase or gift that happens now, false for a pass the player already had on join
type UnlockCallback = (player: Player, passId: GamepassId, isNew: boolean) -> ()

local PROMPT_COOLDOWN_SECONDS = 0.5
local EXTRA_PET_SLOTS = 4

local globalJanitor = Janitor.new()
local ownedPasses: { [Player]: { [string]: boolean } } = {}
local lastPromptAt: { [Player]: number } = {}
local unlockCallbacks: { UnlockCallback } = {}
-- Players whose passes Roblox has answered for without an error
local checkedPlayers: { [Player]: boolean } = {}
local checkedCallbacks: { (Player) -> () } = {}
-- [DEV 3] Friend, live-event and personal boosts: each returns (cash bonus, luck bonus), 0 = none
local bonusProviders: { (Player) -> (number, number) } = {}

local gamepassSyncRemote: RemoteEvent? = nil
local gamepassNoticeRemote: RemoteEvent? = nil

local function syncPlayerPasses(player: Player)
	local map = ownedPasses[player]
	if not map or player.Parent ~= Players then
		return
	end
	for _, def in GamepassConfig.List do
		player:SetAttribute("GP_" .. def.Id, map[def.Id] == true)
	end
	if gamepassSyncRemote then
		gamepassSyncRemote:FireClient(player, table.clone(map))
	end
end

local function notifyPlayer(player: Player, message: string, accent: Color3, success: boolean?)
	if gamepassNoticeRemote and player.Parent == Players then
		gamepassNoticeRemote:FireClient(player, {
			Message = message,
			AccentColor = accent,
			Success = success,
		})
	end
end

local function grantPassToPlayer(
	player: Player,
	passId: GamepassId,
	announceText: string?,
	isNew: boolean
)
	local def = GamepassConfig.GetById(passId)
	if not def or player.Parent ~= Players then
		return
	end
	local map = ownedPasses[player]
	if not map then
		map = {}
		ownedPasses[player] = map
	end
	map[def.Id] = true
	syncPlayerPasses(player)

	if announceText then
		notifyPlayer(player, announceText, def.AccentColor)
	end

	for _, cb in unlockCallbacks do
		task.spawn(cb, player, def.Id, isNew)
	end
end

local function openCheckout(player: Player, passId: string)
	local def = GamepassConfig.GetById(passId)
	if not def then
		return
	end
	if def.GamePassId > 0 then
		local ok, err = pcall(function()
			MarketplaceService:PromptGamePassPurchase(player, def.GamePassId)
		end)
		if not ok then
			warn(
				string.format(
					"[GamepassService] PromptGamePassPurchase failed for %s: %s",
					def.Id,
					tostring(err)
				)
			)
			notifyPlayer(
				player,
				"Unable to open Roblox checkout right now.",
				Color3.fromRGB(255, 110, 110),
				false
			)
		end
	elseif RunService:IsStudio() then
		-- Studio Dev-Test unlock so you can verify all gamepass bonuses immediately in Studio!
		grantPassToPlayer(
			player,
			def.Id,
			string.format(
				"STUDIO TEST UNLOCKED: %s! (Set GamePassId in GamepassConfig for live Robux)",
				def.DisplayName
			),
			true
		)
	else
		notifyPlayer(
			player,
			def.DisplayName .. " is coming soon!",
			Color3.fromRGB(255, 198, 68),
			false
		)
	end
end

local function handlePromptRequest(player: Player, rawPassId: unknown)
	if typeof(rawPassId) ~= "string" then
		return
	end
	local now = os.clock()
	if (now - (lastPromptAt[player] or 0)) < PROMPT_COOLDOWN_SECONDS then
		return
	end
	lastPromptAt[player] = now

	local def = GamepassConfig.GetById(rawPassId)
	if not def then
		return
	end

	local map = ownedPasses[player]
	if map and map[def.Id] == true then
		notifyPlayer(player, "You already own " .. def.DisplayName .. "!", def.AccentColor, false)
		syncPlayerPasses(player)
		return
	end

	if def.GamePassId <= 0 and not RunService:IsStudio() then
		notifyPlayer(
			player,
			def.DisplayName .. " is coming soon!",
			Color3.fromRGB(255, 198, 68),
			false
		)
		return
	end

	-- [DEV 3] Passes that change odds show them before the checkout opens
	if
		PolicyGateService.Check(player, "Pass", def.Id, def.DisplayName, def.RobuxPrice) == "Open"
	then
		openCheckout(player, def.Id)
	end
end

local GamepassService = {
	Order = 13,
	MaxExtraPetSlots = EXTRA_PET_SLOTS,
}

function GamepassService.OnPassUnlocked(callback: UnlockCallback)
	table.insert(unlockCallbacks, callback)
end

-- Runs once per join, when Roblox has answered for every pass. Never runs after a failed check.
function GamepassService.OnPassesChecked(callback: (Player) -> ())
	table.insert(checkedCallbacks, callback)
end

function GamepassService.HasCheckedPasses(player: Player): boolean
	return checkedPlayers[player] == true
end

-- [DEV 3] Permanent unlock that did not come from buying the pass (gifts). `isNew` only when the gift arrives
-- now, not when it is restored on a later join.
function GamepassService.GrantEntitlement(
	player: Player,
	passId: string,
	announceText: string?,
	isNew: boolean?
)
	local def = GamepassConfig.GetById(passId)
	if def and not GamepassService.OwnsPass(player, def.Id) then
		grantPassToPlayer(player, def.Id, announceText, isNew == true)
	end
end

function GamepassService.RegisterBonusProvider(provider: (Player) -> (number, number))
	table.insert(bonusProviders, provider)
end

local function sumBonuses(player: Player): (number, number)
	local cash, luck = 0, 0
	for _, provider in bonusProviders do
		local cashBonus, luckBonus = provider(player)
		cash += cashBonus
		luck += luckBonus
	end
	return cash, luck
end

function GamepassService.OwnsPass(player: Player, passId: GamepassId): boolean
	local map = ownedPasses[player]
	return map ~= nil and map[passId] == true
end

function GamepassService.GetOwnedMap(player: Player): { [string]: boolean }
	local map = ownedPasses[player]
	if not map then
		return {}
	end
	return table.clone(map)
end

function GamepassService.GetCashMultiplier(player: Player): number
	local mult = 1.0
	if GamepassService.OwnsPass(player, "VIP") then
		mult *= 1.5
	end
	if GamepassService.OwnsPass(player, "DoubleCash") then
		mult *= 2.0
	end
	return mult * (1 + (sumBonuses(player)))
end

function GamepassService.GetPowerMultiplier(player: Player): number
	local mult = 1.0
	if GamepassService.OwnsPass(player, "VIP") then
		mult *= 1.5
	end
	if GamepassService.OwnsPass(player, "DoublePower") then
		mult *= 2.0
	end
	return mult
end

function GamepassService.GetLuckBonus(player: Player): number
	local _, bonus = sumBonuses(player)
	if GamepassService.OwnsPass(player, "SuperLucky") then
		bonus += 0.50
	end
	return bonus
end

function GamepassService.GetExtraPetSlots(player: Player): number
	if GamepassService.OwnsPass(player, "ExtraPetSlots") then
		return EXTRA_PET_SLOTS
	end
	return 0
end

function GamepassService.GetHatchTimeMultiplier(player: Player): number
	if GamepassService.OwnsPass(player, "InstantHatch") then
		return 0.5
	end
	return 1.0
end

function GamepassService.HasAutoCollect(player: Player): boolean
	return GamepassService.OwnsPass(player, "InstantHatch")
end

function GamepassService.Init()
	gamepassSyncRemote = Remotes.GetEvent(Remotes.EventNames.GamepassSync)
	gamepassNoticeRemote = Remotes.GetEvent(Remotes.EventNames.GamepassNotice)

	PolicyGateService.OnConfirmed("Pass", openCheckout)
	local promptRemote = Remotes.GetEvent(Remotes.EventNames.RequestPromptGamepass)
	globalJanitor:Add(promptRemote.OnServerEvent:Connect(handlePromptRequest))

	globalJanitor:Add(
		MarketplaceService.PromptGamePassPurchaseFinished:Connect(
			function(player: Player, gamePassId: number, wasPurchased: boolean)
				if not wasPurchased or player.Parent ~= Players then
					return
				end
				local def = GamepassConfig.GetByGamePassId(gamePassId)
				if not def then
					return
				end
				grantPassToPlayer(
					player,
					def.Id,
					string.format(
						"UNLOCKED %s! Thank you for supporting Pupupomppu!",
						def.DisplayName
					),
					true
				)
			end
		)
	)
end

function GamepassService.Start() end

function GamepassService.OnPlayerAdded(player: Player)
	local map: { [string]: boolean } = {}
	ownedPasses[player] = map

	for _, def in GamepassConfig.List do
		map[def.Id] = false
	end
	syncPlayerPasses(player)

	-- Query live Roblox ownership per pass with retry + backoff so one transient error never drops a pass
	local unanswered = 0
	for _, def in GamepassConfig.List do
		if def.GamePassId > 0 then
			unanswered += 1
		end
	end
	-- Only once Roblox has answered for every pass is it known which passes the player does not own
	local function onAllAnswered()
		checkedPlayers[player] = true
		for _, callback in checkedCallbacks do
			task.spawn(callback, player)
		end
	end
	if unanswered == 0 then
		onAllAnswered()
	end
	for _, def in GamepassConfig.List do
		if def.GamePassId > 0 then
			task.spawn(function()
				for attempt = 1, 4 do
					if player.Parent ~= Players then
						return
					end
					local ok, owns = pcall(function()
						return MarketplaceService:UserOwnsGamePassAsync(
							player.UserId,
							def.GamePassId
						)
					end)
					if player.Parent ~= Players then
						return
					end
					if ok then
						if owns == true and not map[def.Id] then
							map[def.Id] = true
							syncPlayerPasses(player)
							for _, cb in unlockCallbacks do
								task.spawn(cb, player, def.Id, false)
							end
						end
						unanswered -= 1
						if unanswered == 0 then
							onAllAnswered()
						end
						return
					end
					if attempt < 4 then
						task.wait(2 ^ attempt)
					end
				end
				warn(
					string.format(
						"[GamepassService] Ownership lookup failed for %s (%d)",
						def.Id,
						player.UserId
					)
				)
			end)
		end
	end
end

function GamepassService.OnPlayerRemoving(player: Player)
	ownedPasses[player] = nil
	checkedPlayers[player] = nil
	lastPromptAt[player] = nil
end

function GamepassService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(ownedPasses)
	table.clear(checkedPlayers)
	table.clear(lastPromptAt)
end

return table.freeze(GamepassService)
