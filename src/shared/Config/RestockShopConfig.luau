--!strict
-- [DEV 2] M12-02: 5-Minute Globally Synchronized Restock Shop Config (Grow a Garden style)!
-- Deterministic RNG from cycleId = math.floor(serverTime / 300) guarantees every server worldwide
-- offers the exact same rotating stock at the exact same second!

local ToolConfig = require(script.Parent:WaitForChild("ToolConfig") :: ModuleScript)

export type RestockCategory = "Consumable" | "Egg" | "Trail"

export type RestockItemOffer = {
	Id: string,
	DisplayName: string,
	Description: string,
	Category: RestockCategory,
	PriceCash: number,
	MaxStock: number,
	AccentColor: Color3,
	Tag: string,
	EggRarity: string?,
	TrailId: string?,
	ConsumableKind: string?,
	IsRareHighlight: boolean,
}

local CYCLE_SECONDS = 300 -- 5 minutes global restock!

local CONSUMABLE_POOL: {
	{
		Id: string,
		DisplayName: string,
		Description: string,
		PriceCash: number,
		Chance: number,
		MinStock: number,
		MaxStock: number,
		AccentColor: Color3,
		Tag: string,
		ConsumableKind: string,
		IsRareHighlight: boolean,
	}
} =
	table.freeze({
		table.freeze({
			Id = "StickyCabbagePack",
			DisplayName = "Sticky Cabbage Pack",
			Description = "Unlocks Sticky Cabbage Trap + instant +$250 Heist Supply!",
			PriceCash = 450,
			Chance = 0.85,
			MinStock = 1,
			MaxStock = 2,
			AccentColor = Color3.fromRGB(92, 245, 118),
			Tag = "HEIST GEAR",
			ConsumableKind = "StickyCabbage",
			IsRareHighlight = false,
		}),
		table.freeze({
			Id = "LuckElixir5m",
			DisplayName = "Luck Elixir (5m)",
			Description = "+35% Space Jump & Sky Egg Luck for 5 minutes!",
			PriceCash = 1800,
			Chance = 0.65,
			MinStock = 1,
			MaxStock = 3,
			AccentColor = Color3.fromRGB(72, 232, 255),
			Tag = "RARE ELIXIR",
			ConsumableKind = "LuckElixir",
			IsRareHighlight = true,
		}),
		table.freeze({
			Id = "ExtraShieldPotion",
			DisplayName = "Extra Shield Potion",
			Description = "+1 Bonus Heist Shield on your next Egg Run (max 2)!",
			PriceCash = 2400,
			Chance = 0.55,
			MinStock = 1,
			MaxStock = 2,
			AccentColor = Color3.fromRGB(255, 198, 52),
			Tag = "PVP SHIELD",
			ConsumableKind = "ExtraShield",
			IsRareHighlight = true,
		}),
		table.freeze({
			Id = "LaunchEspresso5m",
			DisplayName = "Speed-to-Launch Espresso (5m)",
			Description = "2x Dance Pad Jump Power training speed for 5 minutes!",
			PriceCash = 1200,
			Chance = 0.78,
			MinStock = 1,
			MaxStock = 3,
			AccentColor = Color3.fromRGB(255, 122, 48),
			Tag = "TRAINING BOOST",
			ConsumableKind = "LaunchEspresso",
			IsRareHighlight = false,
		}),
	})

-- Eligible rare trails for rotating discounted restock slot
local ELIGIBLE_TRAILS: { string } = {}
for _, trailDef in ToolConfig.Trails do
	if trailDef.Id ~= "None" then
		table.insert(ELIGIBLE_TRAILS, trailDef.Id)
	end
end

local RestockShopConfig = {
	CycleSeconds = CYCLE_SECONDS,
}

function RestockShopConfig.GetCycleId(serverTime: number): number
	return math.floor(math.max(0, serverTime) / CYCLE_SECONDS)
end

function RestockShopConfig.GetSecondsUntilNextRestock(serverTime: number): number
	local rem = CYCLE_SECONDS - (math.max(0, serverTime) % CYCLE_SECONDS)
	return math.max(1, math.ceil(rem))
end

-- Deterministic globally-synchronized stock generator (identical on every Roblox server!)
function RestockShopConfig.GenerateCycleOffers(cycleId: number): { RestockItemOffer }
	local rng = Random.new(cycleId * 7919 + 1337)
	local offers: { RestockItemOffer } = {}

	-- 1. Rotating Fusion Eggs (Common always in stock, Rare 70%, Festive 35% 1-2 stock!)
	table.insert(offers, {
		Id = "RestockEgg_Common",
		DisplayName = "Cloud Egg (Fusion Stock)",
		Description = "Guaranteed stock! Hatch & Fuse 5x into Golden Pets!",
		Category = "Egg",
		PriceCash = 135,
		MaxStock = rng:NextInteger(3, 5),
		AccentColor = Color3.fromRGB(75, 225, 255),
		Tag = "IN STOCK",
		EggRarity = "Common",
		TrailId = nil,
		ConsumableKind = nil,
		IsRareHighlight = false,
	})
	if rng:NextNumber() < 0.70 then
		table.insert(offers, {
			Id = "RestockEgg_Rare",
			DisplayName = "Emerald Sky Egg (Fusion Stock)",
			Description = "70% Restock chance — Nature & Food pets!",
			Category = "Egg",
			PriceCash = 590,
			MaxStock = rng:NextInteger(2, 3),
			AccentColor = Color3.fromRGB(75, 245, 115),
			Tag = "LIMITED",
			EggRarity = "Rare",
			TrailId = nil,
			ConsumableKind = nil,
			IsRareHighlight = false,
		})
	end
	if rng:NextNumber() < 0.35 then
		table.insert(offers, {
			Id = "RestockEgg_Festive",
			DisplayName = "North Pole Festive Egg",
			Description = "Rare 35% Restock! Limited Christmas & Santa Patrik pets!",
			Category = "Egg",
			PriceCash = 1280,
			MaxStock = rng:NextInteger(1, 2),
			AccentColor = Color3.fromRGB(255, 74, 88),
			Tag = "RARE STOCK!",
			EggRarity = "Festive",
			TrailId = nil,
			ConsumableKind = nil,
			IsRareHighlight = true,
		})
	end

	-- 2. Heist Gear & Consumables
	for _, cDef in CONSUMABLE_POOL do
		if rng:NextNumber() < cDef.Chance then
			table.insert(offers, {
				Id = cDef.Id,
				DisplayName = cDef.DisplayName,
				Description = cDef.Description,
				Category = "Consumable",
				PriceCash = cDef.PriceCash,
				MaxStock = rng:NextInteger(cDef.MinStock, cDef.MaxStock),
				AccentColor = cDef.AccentColor,
				Tag = cDef.Tag,
				EggRarity = nil,
				TrailId = nil,
				ConsumableKind = cDef.ConsumableKind,
				IsRareHighlight = cDef.IsRareHighlight,
			})
		end
	end

	-- 3. 1 Rotating Discounted Rare Trail (25% off!)
	if #ELIGIBLE_TRAILS > 0 then
		local pickedId = ELIGIBLE_TRAILS[rng:NextInteger(1, #ELIGIBLE_TRAILS)]
		local tDef = ToolConfig.GetTrail(pickedId)
		if tDef then
			local discPrice = math.max(100, math.floor(tDef.Cost * 0.75 + 0.5))
			table.insert(offers, {
				Id = "RestockTrail_" .. tDef.Id,
				DisplayName = tDef.DisplayName .. " (25% OFF)",
				Description = tDef.Description,
				Category = "Trail",
				PriceCash = discPrice,
				MaxStock = 1,
				AccentColor = tDef.Color,
				Tag = "TRAIL DEAL",
				EggRarity = nil,
				TrailId = tDef.Id,
				ConsumableKind = nil,
				IsRareHighlight = true,
			})
		end
	end

	return offers
end

return table.freeze(RestockShopConfig)
