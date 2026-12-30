--!strict
-- M11-03: Developer Products Config (Ethical High-ARPDAU Monetization — 49..199 R$ sweet spot + Anchor Pricing).
-- Create each Developer Product in Roblox Creator Hub -> Monetization -> Developer Products and
-- paste its numeric ProductId here. While ProductId == 0 in Roblox Studio, clicking Buy runs a
-- clean Studio Dev-Test fulfillment so every reward & VFX can be verified immediately!

export type DevProductId =
	"StarterPack99"
	| "ServerLuck2x15m"
	| "ServerCash2x15m"
	| "ExtraSpin1"
	| "ExtraSpin5"
	| "InstantHatchAll"
	| "ExclusiveEggPack"
	| "CashBundleSmall"
	| "CashBundleMega"
	| "TriggerPhonkFever10m"
	| "TriggerMeteorShower10m"
	| "ForeverStep49"
	| "ForeverStep99"
	| "ForeverStep199"
	| "ForeverStep399"
	| "SeasonPremium"
	| "SeasonSkipTier"
	| "SeasonUnlockAll"
	| "ExclusiveEgg1"
	| "ExclusiveEgg3"
	| "ExclusiveEgg10"
	| "ExclusiveDirect1"
	| "ExclusiveDirect2"
	| "ExclusiveDirect3"
	| "Gift_VIP"
	| "Gift_DoubleCash"
	| "Gift_DoublePower"
	| "Gift_SuperLucky"
	| "Gift_ExtraPetSlots"
	| "Gift_InstantHatch"
	| "Gift_StarterPack99"
	| "Gift_ExclusiveEggPack"
	| "Gift_CashBundleSmall"
	| "Gift_CashBundleMega"
	-- [M15 DEV 3] Deterministic 12s Hot Streak Restore tiers (0% RNG)
	| "StreakRestore_T1"
	| "StreakRestore_T2"
	| "StreakRestore_T3"
	| "StreakRestore_T4"
	| "StreakRestore_T5"

export type DevProductDef = {
	Id: DevProductId,
	DisplayName: string,
	ShortTag: string,
	Category: "Starter"
		| "ServerBoost"
		| "Convenience"
		| "Bundle"
		| "Event"
		| "ForeverPack"
		| "SeasonPass"
		| "Exclusive"
		| "Gift"
		| "StreakRestore",
	RobuxPrice: number,
	ProductId: number,
	AccentColor: Color3,
	BadgeText: string,
	OneTimeOnly: boolean,
	Description: string,
	-- [DEV 3] Gift products: which gamepass or product the recipient receives
	GiftPassId: string?,
	GiftProductId: string?,
}

local LIST: { DevProductDef } = {
	table.freeze({
		Id = "StarterPack99" :: DevProductId,
		DisplayName = "Starter Pack",
		ShortTag = "ONE-TIME",
		Category = "Starter",
		RobuxPrice = 99,
		ProductId = 0,
		AccentColor = Color3.fromRGB(72, 245, 118),
		BadgeText = "ONE-TIME",
		OneTimeOnly = true,
		Description = "1x Brainrot Egg + 1x Festive Egg + $2,500 Cash + 15m 2x Heat!",
	}),
	table.freeze({
		Id = "ServerLuck2x15m" :: DevProductId,
		DisplayName = "2x Server Luck (15m)",
		ShortTag = "GIFT SERVER",
		Category = "ServerBoost",
		RobuxPrice = 99,
		ProductId = 0,
		AccentColor = Color3.fromRGB(82, 248, 128),
		BadgeText = "2X LUCK",
		OneTimeOnly = false,
		Description = "Activates 2x Egg Luck for EVERYONE in the server for 15 minutes + Golden Shoutout!",
	}),
	table.freeze({
		Id = "ServerCash2x15m" :: DevProductId,
		DisplayName = "2x Server Cash (15m)",
		ShortTag = "GIFT SERVER",
		Category = "ServerBoost",
		RobuxPrice = 149,
		ProductId = 0,
		AccentColor = Color3.fromRGB(255, 212, 54),
		BadgeText = "2X CASH",
		OneTimeOnly = false,
		Description = "Doubles ALL Pet Cash/s for EVERYONE in the server for 15 minutes + Fireworks!",
	}),
	table.freeze({
		Id = "InstantHatchAll" :: DevProductId,
		DisplayName = "Instant Hatch All",
		ShortTag = "SKIP WAIT",
		Category = "Convenience",
		RobuxPrice = 49,
		ProductId = 0,
		AccentColor = Color3.fromRGB(68, 224, 255),
		BadgeText = "INSTANT",
		OneTimeOnly = false,
		Description = "Immediately finishes ALL active Eggs in your Plot Incubators right now!",
	}),
	table.freeze({
		Id = "ExtraSpin1" :: DevProductId,
		DisplayName = "+1 Lucky Wheel Spin",
		ShortTag = "IMPULSE",
		Category = "Convenience",
		RobuxPrice = 29,
		ProductId = 0,
		AccentColor = Color3.fromRGB(255, 168, 52),
		BadgeText = "1 SPIN",
		OneTimeOnly = false,
		Description = "Grants +1 instant bonus spin on the Daily Prize Wheel!",
	}),
	table.freeze({
		Id = "ExtraSpin5" :: DevProductId,
		DisplayName = "5x Wheel Spin Pack",
		ShortTag = "5 SPINS",
		Category = "Convenience",
		RobuxPrice = 99,
		ProductId = 0,
		AccentColor = Color3.fromRGB(255, 102, 224),
		BadgeText = "5 SPINS",
		OneTimeOnly = false,
		Description = "Grants +5 instant spins on the Daily Prize Wheel for big egg jackpots!",
	}),
	table.freeze({
		Id = "ExclusiveEggPack" :: DevProductId,
		DisplayName = "Creator & Brainrot Pack",
		ShortTag = "HOT PACK",
		Category = "Bundle",
		RobuxPrice = 199,
		ProductId = 0,
		AccentColor = Color3.fromRGB(255, 64, 88),
		BadgeText = "2 EGGS",
		OneTimeOnly = false,
		Description = "Instant 1x Creator PlayButton Egg + 1x Sigma Brainrot Egg + $5,000 Cash!",
	}),
	table.freeze({
		Id = "CashBundleSmall" :: DevProductId,
		DisplayName = "Cash Vault ($25,000)",
		ShortTag = "$25K CASH",
		Category = "Bundle",
		RobuxPrice = 149,
		ProductId = 0,
		AccentColor = Color3.fromRGB(76, 242, 146),
		BadgeText = "$25K",
		OneTimeOnly = false,
		Description = "Instant $25,000 Cash straight into your Safe Wallet for Eggs, Trails & Slots!",
	}),
	table.freeze({
		Id = "CashBundleMega" :: DevProductId,
		DisplayName = "Multiverse Whale Vault",
		ShortTag = "ULTIMATE",
		Category = "Bundle",
		RobuxPrice = 1499,
		ProductId = 0,
		AccentColor = Color3.fromRGB(168, 92, 255),
		BadgeText = "MEGA",
		OneTimeOnly = false,
		Description = "1x Cosmic Egg + 1x Mythic Egg + 1x Creator Egg + $250,000 Cash + 15m Server Luck!",
	}),
}

-- [DEV 3] Creator Hub ProductIds for the products below. Paste each real ID here; 0 = not created yet
-- (Studio gives a free test purchase, live servers say "coming soon").
local SPECIAL_PRODUCT_IDS: { [string]: number } = {
	TriggerPhonkFever10m = 0,
	TriggerMeteorShower10m = 0,
	ForeverStep49 = 0,
	ForeverStep99 = 0,
	ForeverStep199 = 0,
	ForeverStep399 = 0,
	SeasonPremium = 0,
	SeasonSkipTier = 0,
	SeasonUnlockAll = 0,
	ExclusiveEgg1 = 0,
	ExclusiveEgg3 = 0,
	ExclusiveEgg10 = 0,
	ExclusiveDirect1 = 0,
	ExclusiveDirect2 = 0,
	ExclusiveDirect3 = 0,
	Gift_VIP = 0,
	Gift_DoubleCash = 0,
	Gift_DoublePower = 0,
	Gift_SuperLucky = 0,
	Gift_ExtraPetSlots = 0,
	Gift_InstantHatch = 0,
	Gift_StarterPack99 = 0,
	Gift_ExclusiveEggPack = 0,
	Gift_CashBundleSmall = 0,
	Gift_CashBundleMega = 0,
	-- [M15 DEV 3] 5 deterministic Streak Restore products (paste Creator Hub ProductIds here)
	StreakRestore_T1 = 0,
	StreakRestore_T2 = 0,
	StreakRestore_T3 = 0,
	StreakRestore_T4 = 0,
	StreakRestore_T5 = 0,
}

-- [DEV 3] Products sold from their own screens. Kept out of List so the generic Robux shop tab
-- does not show gift, event, pass and pack-step products as loose cards.
local function special(
	id: DevProductId,
	category: "Event" | "ForeverPack" | "SeasonPass" | "Exclusive" | "Gift" | "StreakRestore",
	price: number,
	name: string,
	description: string,
	accent: Color3,
	giftPassId: string?,
	giftProductId: string?
): DevProductDef
	return table.freeze({
		Id = id,
		DisplayName = name,
		ShortTag = string.upper(category),
		Category = category,
		RobuxPrice = price,
		ProductId = SPECIAL_PRODUCT_IDS[id] or 0,
		AccentColor = accent,
		BadgeText = string.upper(category),
		OneTimeOnly = false,
		Description = description,
		GiftPassId = giftPassId,
		GiftProductId = giftProductId,
	} :: DevProductDef)
end

local GOLD = Color3.fromRGB(255, 212, 54)
local VIOLET = Color3.fromRGB(186, 82, 255)
local EMERALD = Color3.fromRGB(92, 240, 120)
local PINK = Color3.fromRGB(255, 102, 224)

local SPECIAL_LIST: { DevProductDef } = {
	special(
		"TriggerPhonkFever10m",
		"Event",
		399,
		"Trigger 2x Phonk Fever (10m)",
		"+100% Egg Luck and Phonk Overcharged mutations for the whole server!",
		VIOLET
	),
	special(
		"TriggerMeteorShower10m",
		"Event",
		799,
		"Trigger Kapustochka Meteor Shower (10m)",
		"+200% Egg Luck and Kapustochka Blessed mutations for the whole server!",
		EMERALD
	),
	special(
		"ForeverStep49",
		"ForeverPack",
		49,
		"Forever Pack: Step 2",
		"The next reward on your Forever Pack track.",
		GOLD
	),
	special(
		"ForeverStep99",
		"ForeverPack",
		99,
		"Forever Pack: Step 4",
		"The next reward on your Forever Pack track.",
		GOLD
	),
	special(
		"ForeverStep199",
		"ForeverPack",
		199,
		"Forever Pack: Step 6",
		"The next reward on your Forever Pack track.",
		GOLD
	),
	special(
		"ForeverStep399",
		"ForeverPack",
		399,
		"Forever Pack: Step 8",
		"The next reward on your Forever Pack track.",
		GOLD
	),
	special(
		"SeasonPremium",
		"SeasonPass",
		399,
		"Patrik's Heist Pass: Premium",
		"Unlocks the Premium reward track for this season.",
		GOLD
	),
	special(
		"SeasonSkipTier",
		"SeasonPass",
		99,
		"Heist Pass: Skip 1 Tier",
		"Moves your Heist Pass forward by one tier.",
		GOLD
	),
	special(
		"SeasonUnlockAll",
		"SeasonPass",
		1499,
		"Heist Pass: Unlock All",
		"Unlocks Premium and all 30 tiers of this season.",
		GOLD
	),
	special(
		"ExclusiveEgg1",
		"Exclusive",
		249,
		"1x Exclusive Egg",
		"Hatches 1 Exclusive Pet instantly.",
		PINK
	),
	special(
		"ExclusiveEgg3",
		"Exclusive",
		699,
		"3x Exclusive Egg",
		"Hatches 3 Exclusive Pets instantly.",
		PINK
	),
	special(
		"ExclusiveEgg10",
		"Exclusive",
		1999,
		"10x Exclusive Egg",
		"Hatches 10 Exclusive Pets instantly.",
		PINK
	),
	special(
		"ExclusiveDirect1",
		"Exclusive",
		249,
		"Neon Phonk Patrik",
		"You get exactly: Neon Phonk Patrik.",
		PINK
	),
	special(
		"ExclusiveDirect2",
		"Exclusive",
		699,
		"Knight Duo Bundle",
		"You get exactly: Kapustochka Knight + Neon Phonk Patrik.",
		PINK
	),
	special(
		"ExclusiveDirect3",
		"Exclusive",
		1999,
		"Deadpan Trio Bundle",
		"You get exactly: Deadpan Patrik + Kapustochka Knight + Neon Phonk Patrik.",
		PINK
	),
	special("Gift_VIP", "Gift", 299, "Gift: VIP Crown", "Sends VIP Crown.", GOLD, "VIP"),
	special(
		"Gift_DoubleCash",
		"Gift",
		199,
		"Gift: 2x Cash Boost",
		"Sends 2x Cash Boost.",
		GOLD,
		"DoubleCash"
	),
	special(
		"Gift_DoublePower",
		"Gift",
		149,
		"Gift: 2x Jump Power",
		"Sends 2x Jump Power.",
		GOLD,
		"DoublePower"
	),
	special(
		"Gift_SuperLucky",
		"Gift",
		249,
		"Gift: Super Lucky",
		"Sends Super Lucky.",
		GOLD,
		"SuperLucky"
	),
	special(
		"Gift_ExtraPetSlots",
		"Gift",
		229,
		"Gift: +4 Pet Slots",
		"Sends +4 Pet Slots.",
		GOLD,
		"ExtraPetSlots"
	),
	special(
		"Gift_InstantHatch",
		"Gift",
		179,
		"Gift: Fast Hatch & Auto",
		"Sends Fast Hatch & Auto.",
		GOLD,
		"InstantHatch"
	),
	special(
		"Gift_StarterPack99",
		"Gift",
		99,
		"Gift: Starter Pack",
		"Sends the Starter Pack.",
		GOLD,
		nil,
		"StarterPack99"
	),
	special(
		"Gift_ExclusiveEggPack",
		"Gift",
		199,
		"Gift: Creator & Brainrot Pack",
		"Sends the Creator & Brainrot Pack.",
		GOLD,
		nil,
		"ExclusiveEggPack"
	),
	special(
		"Gift_CashBundleSmall",
		"Gift",
		149,
		"Gift: Cash Vault ($25,000)",
		"Sends $25,000 Cash.",
		GOLD,
		nil,
		"CashBundleSmall"
	),
	special(
		"Gift_CashBundleMega",
		"Gift",
		1499,
		"Gift: Multiverse Whale Vault",
		"Sends the Multiverse Whale Vault.",
		GOLD,
		nil,
		"CashBundleMega"
	),
	-- [M15 DEV 3] 5 Deterministic Hot Streak Restore tiers (0% RNG -> compliance-safe worldwide!)
	special(
		"StreakRestore_T1",
		"StreakRestore",
		29,
		"Restore Hot Streak (2-3x)",
		"Restores your lost 2-3x Hot Streak immediately!",
		Color3.fromRGB(255, 148, 42)
	),
	special(
		"StreakRestore_T2",
		"StreakRestore",
		49,
		"Restore Hot Streak (4-6x)",
		"Restores your lost 4-6x Hot Streak immediately!",
		Color3.fromRGB(255, 128, 36)
	),
	special(
		"StreakRestore_T3",
		"StreakRestore",
		99,
		"Restore Hot Streak (7-10x)",
		"Restores your lost 7-10x Hot Streak immediately!",
		Color3.fromRGB(255, 98, 48)
	),
	special(
		"StreakRestore_T4",
		"StreakRestore",
		199,
		"Restore Hot Streak (11-19x)",
		"Restores your lost 11-19x Hot Streak immediately!",
		Color3.fromRGB(255, 72, 92)
	),
	special(
		"StreakRestore_T5",
		"StreakRestore",
		399,
		"Restore Hot Streak (20x+)",
		"Restores your legendary 20x+ Hot Streak immediately!",
		Color3.fromRGB(255, 86, 232)
	),
}

local BY_ID: { [string]: DevProductDef } = {}
local BY_PRODUCT_ID: { [number]: DevProductDef } = {}
local DUPLICATE_PRODUCT_IDS: { string } = {}

for _, source in { LIST, SPECIAL_LIST } do
	for _, def in source do
		BY_ID[def.Id] = def
		if def.ProductId > 0 then
			local existing = BY_PRODUCT_ID[def.ProductId]
			if existing then
				table.insert(
					DUPLICATE_PRODUCT_IDS,
					string.format("%d (%s and %s)", def.ProductId, existing.Id, def.Id)
				)
			end
			BY_PRODUCT_ID[def.ProductId] = def
		end
	end
end

local DevProductConfig = {
	List = table.freeze(LIST),
	SpecialList = table.freeze(SPECIAL_LIST),
	DuplicateProductIds = table.freeze(DUPLICATE_PRODUCT_IDS),
}

function DevProductConfig.GetById(id: string): DevProductDef?
	return BY_ID[id]
end

function DevProductConfig.GetByProductId(productId: number): DevProductDef?
	return BY_PRODUCT_ID[productId]
end

return table.freeze(DevProductConfig)
