--!strict
-- [DEV 3] Paid-random-item compliance gate (Order = 12).
--   * Caches PolicyService's ArePaidRandomItemsRestricted per player. Unknown counts as restricted.
--   * Any random or odds-changing Robux item must have its numeric odds shown and confirmed before
--     the Roblox checkout opens. The server remembers what was shown; a client cannot skip it.

local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local PaidOddsConfig = require(ConfigFolder:WaitForChild("PaidOddsConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

export type PurchaseKind = "Product" | "Pass"
export type GateResult = "Open" | "AwaitingConfirmation" | "Blocked"

type PendingDisclosure = { Kind: PurchaseKind, Id: string, ExpiresAt: number }

local RESTRICTED_ATTRIBUTE = "PaidRandomItemsRestricted"
local MAX_ATTEMPTS = 4
local DISCLOSURE_LIFETIME_SECONDS = 180

local globalJanitor = Janitor.new()
local restrictedByPlayer: { [Player]: boolean } = {}
local pendingDisclosures: { [Player]: PendingDisclosure } = {}
local confirmHandlers: { [PurchaseKind]: (Player, string) -> () } = {}
local disclosureRemote: RemoteEvent? = nil
local noticeRemote: RemoteEvent? = nil

local PolicyGateService = {
	Order = 12,
}

function PolicyGateService.IsRestricted(player: Player): boolean
	return restrictedByPlayer[player] ~= false
end

-- The confirm handler opens the actual checkout for that purchase kind.
function PolicyGateService.OnConfirmed(kind: PurchaseKind, handler: (Player, string) -> ())
	confirmHandlers[kind] = handler
end

function PolicyGateService.Check(
	player: Player,
	kind: PurchaseKind,
	id: string,
	displayName: string,
	robuxPrice: number
): GateResult
	if not PaidOddsConfig.IsRandom(id) then
		return "Open"
	end
	if PolicyGateService.IsRestricted(player) then
		if PaidOddsConfig.HasFixedVersion(id) then
			return "Open"
		end
		if noticeRemote then
			noticeRemote:FireClient(player, {
				Message = "Sorry, this item is unavailable in your region. Try the Direct Bundles!",
				AccentColor = Color3.fromRGB(255, 198, 68),
			})
		end
		return "Blocked"
	end

	pendingDisclosures[player] = {
		Kind = kind,
		Id = id,
		ExpiresAt = os.clock() + DISCLOSURE_LIFETIME_SECONDS,
	}
	if disclosureRemote then
		disclosureRemote:FireClient(player, {
			Id = id,
			DisplayName = displayName,
			RobuxPrice = robuxPrice,
		})
	end
	return "AwaitingConfirmation"
end

local function onConfirm(player: Player, rawId: unknown)
	local pending = pendingDisclosures[player]
	if not pending or typeof(rawId) ~= "string" or rawId ~= pending.Id then
		return
	end
	pendingDisclosures[player] = nil
	if os.clock() > pending.ExpiresAt or PolicyGateService.IsRestricted(player) then
		return
	end
	local handler = confirmHandlers[pending.Kind]
	if handler then
		handler(player, pending.Id)
	end
end

local function resolvePolicy(player: Player)
	for attempt = 1, MAX_ATTEMPTS do
		local ok, info = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if player.Parent ~= Players then
			return
		end
		if ok and typeof(info) == "table" then
			local restricted = info.ArePaidRandomItemsRestricted ~= false
			restrictedByPlayer[player] = restricted
			player:SetAttribute(RESTRICTED_ATTRIBUTE, restricted)
			return
		end
		task.wait(2 ^ attempt)
	end
	warn("[PolicyGateService] Policy lookup failed; paid random items stay hidden for this player.")
end

-- Studio-only helper so both compliance branches can be playtested.
function PolicyGateService.SetRestrictedForTesting(player: Player, restricted: boolean)
	assert(RunService:IsStudio(), "SetRestrictedForTesting is Studio-only")
	restrictedByPlayer[player] = restricted
	player:SetAttribute(RESTRICTED_ATTRIBUTE, restricted)
end

function PolicyGateService.Init()
	disclosureRemote = Remotes.GetEvent(Remotes.EventNames.PurchaseDisclosure)
	noticeRemote = Remotes.GetEvent(Remotes.EventNames.DevProductNotice)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.ConfirmDisclosedPurchase).OnServerEvent
			:Connect(onConfirm)
	)
end

function PolicyGateService.OnPlayerAdded(player: Player)
	player:SetAttribute(RESTRICTED_ATTRIBUTE, true)
	task.spawn(resolvePolicy, player)
end

function PolicyGateService.OnPlayerRemoving(player: Player)
	restrictedByPlayer[player] = nil
	pendingDisclosures[player] = nil
end

function PolicyGateService.OnShutdown()
	globalJanitor:Cleanup()
end

return table.freeze(PolicyGateService)
