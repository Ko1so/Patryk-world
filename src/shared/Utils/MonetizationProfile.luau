--!strict
-- [DEV 3] Copies the DEV 3 profile fields from a raw DataStore table into a reconciled profile.
-- PlotAndEconomyService.reconcileProfile calls this on every load; without it receipts, gifts, pass
-- progress and paid spins would be dropped on the next join.

local PupupomppuTypes =
	require(script.Parent.Parent:WaitForChild("PupupomppuTypes") :: ModuleScript)

type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile

local MAX_KEY_LENGTH = 128

local function readCount(value: unknown): number?
	if typeof(value) == "number" and value == value and value >= 0 and value < math.huge then
		return math.floor(value)
	end
	return nil
end

local function readString(value: unknown): string?
	if typeof(value) == "string" and #value > 0 and #value <= MAX_KEY_LENGTH then
		return value
	end
	return nil
end

local function readFlags(value: unknown): { [string]: boolean }
	local flags: { [string]: boolean } = {}
	if typeof(value) == "table" then
		for key, enabled in value :: { [any]: any } do
			if enabled == true and readString(key) then
				flags[key] = true
			end
		end
	end
	return flags
end

local MonetizationProfile = {}

function MonetizationProfile.ReconcileInto(base: PupupomppuProfile, raw: unknown)
	local data: { [string]: any } = if typeof(raw) == "table" then raw :: any else {}

	base.ProcessedReceipts = readFlags(data.ProcessedReceipts)
	base.StarterPackClaimed = data.StarterPackClaimed == true
	base.GiftedPasses = readFlags(data.GiftedPasses)
	base.ForeverPackStep = math.max(1, readCount(data.ForeverPackStep) or 1)
	base.ForeverPackDayKey = readString(data.ForeverPackDayKey)
	base.SeasonPassSeasonId = readString(data.SeasonPassSeasonId)
	base.SeasonPassXP = readCount(data.SeasonPassXP) or 0
	base.SeasonPassPremium = data.SeasonPassPremium == true
	base.ClaimedFreeTiers = readFlags(data.ClaimedFreeTiers)
	base.ClaimedPremiumTiers = readFlags(data.ClaimedPremiumTiers)
	base.LifetimeRobuxSpent = readCount(data.LifetimeRobuxSpent) or 0
	base.BonusWheelSpins = readCount(data.BonusWheelSpins) or 0
	base.PersonalLuckUntil = readCount(data.PersonalLuckUntil) or 0
	base.InstantHatchCredits = readCount(data.InstantHatchCredits) or 0

	local targets: { [string]: PupupomppuTypes.PendingGiftTarget } = {}
	if typeof(data.PendingGiftTargets) == "table" then
		for productKey, target in data.PendingGiftTargets :: { [any]: any } do
			local key = readString(productKey)
			if key and typeof(target) == "table" then
				local userId = readCount(target.UserId)
				if userId and userId > 0 then
					targets[key] = {
						UserId = userId,
						Name = readString(target.Name) or "a friend",
					}
				end
			end
		end
	end
	base.PendingGiftTargets = targets

	local owed: { [string]: number } = {}
	if typeof(data.OwedServerItems) == "table" then
		for productId, rawCount in data.OwedServerItems :: { [any]: any } do
			local key = readString(productId)
			local count = readCount(rawCount)
			if key and count and count > 0 then
				owed[key] = math.min(count, 100)
			end
		end
	end
	base.OwedServerItems = owed
end

return table.freeze(MonetizationProfile)
