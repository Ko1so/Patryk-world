--!strict
-- Turns the server's "a pet hatched" message into a request for the hatch shows in Client/Hatch (Order = 62).
-- The pet is already saved when the message arrives; this side only shows it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local RewardConfig = require(ConfigFolder:WaitForChild("RewardConfig") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)

local HatchDirector = require(
	script.Parent.Parent:WaitForChild("Hatch"):WaitForChild("HatchDirector") :: ModuleScript
)

type PlotSummary = PupupomppuTypes.PlotSummary

-- Show and models of the pets that never come out of an incubator
local EXCLUSIVES = "Exclusives"

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local initialized = false
local preloaded: { [string]: boolean } = {}

local function getNumber(value: unknown): number?
	return if typeof(value) == "number" and value == value then value else nil
end

-- What happened to the pet, in one short line
local function getNote(payload: { [string]: any }): string?
	local words: { string } = {}
	local weight = getNumber(payload.WeightKg)
	if weight then
		table.insert(words, string.format("%d kg", math.floor(weight + 0.5)))
	end
	local mutation = PetMutationConfig.GetMutationDef(payload.Mutation)
	if mutation then
		table.insert(words, mutation.DisplayName)
	end
	if payload.SoldForOverflow == true then
		local value = PetMutationConfig.FormatCash(getNumber(payload.SellValue) or 0)
		table.insert(words, `Bag full, sold for {value}`)
	elseif payload.AutoEquipped == true then
		table.insert(words, "Placed in your meadow")
	else
		table.insert(words, "Added to your pets")
	end
	return table.concat(words, "  ·  ")
end

-- An egg takes at least a few seconds to hatch: time enough to load its models
local function preloadOwnEggs(plots: { PlotSummary })
	for _, plot in plots do
		if plot.OwnerUserId ~= localPlayer.UserId then
			continue
		end
		for _, slot in plot.Incubators do
			local rarity = slot.Rarity
			if rarity and not preloaded[rarity] then
				preloaded[rarity] = true
				HatchDirector.Preload(rarity)
			end
		end
	end
end

local EggHatchOverlayController = {
	Order = 62,
}

-- Shows a hatch without the server, for tests. Takes the same table the server sends.
function EggHatchOverlayController.PlayPreview(raw: unknown)
	if typeof(raw) ~= "table" then
		return
	end
	local payload = raw :: { [string]: any }
	local petName = payload.PetName
	if typeof(petName) ~= "string" or not EggConfig.IsValidRarity(payload.Rarity) then
		return
	end
	local isSecret = payload.IsSecret == true
	local baseName = if typeof(payload.BaseName) == "string"
		then payload.BaseName
		elseif isSecret then petName
		else EggConfig.GetBasePetName(petName)
	local isExclusive = RewardConfig.IsExclusivePetName(baseName)
	HatchDirector.Queue({
		EggRarity = if isExclusive
			then EXCLUSIVES
			elseif EggConfig.IsValidRarity(payload.EggId) then payload.EggId
			else payload.Rarity,
		PetName = petName,
		BaseName = baseName,
		PetRarity = payload.Rarity,
		-- Only the server knows whether this pet was rolled. No chance means no odds on screen.
		Chance = getNumber(payload.Chance),
		CashPerSec = getNumber(payload.CashPerSec) or 1,
		IsNew = payload.IsNew == true,
		IsHuge = payload.IsHuge == true,
		IsSecret = isSecret,
		IsExclusive = isExclusive,
		Note = getNote(payload),
	})
end

function EggHatchOverlayController.Init()
	if initialized then
		return
	end
	initialized = true
	HatchDirector.Start()
end

function EggHatchOverlayController.Start()
	janitor:Add(task.spawn(function()
		local hatched = Remotes.WaitForEvent(Remotes.EventNames.EggHatched, 10)
		if hatched then
			janitor:Add(
				hatched.OnClientEvent:Connect(EggHatchOverlayController.PlayPreview),
				nil,
				"Hatched"
			)
		end
		local plots = Remotes.WaitForEvent(Remotes.EventNames.PlotsSync, 10)
		if plots then
			janitor:Add(plots.OnClientEvent:Connect(preloadOwnEggs), nil, "Plots")
		end
	end))
end

function EggHatchOverlayController.Cleanup()
	HatchDirector.Stop()
	janitor:Cleanup()
end

return table.freeze(EggHatchOverlayController)
