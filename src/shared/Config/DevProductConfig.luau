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

export type DevProductDef = {
	Id: DevProductId,
	DisplayName: string,
	ShortTag: string,
	Category: "Starter" | "ServerBoost" | "Convenience" | "Bundle",
	RobuxPrice: number,
	ProductId: number,
	AccentColor: Color3,
	BadgeText: string,
	OneTimeOnly: boolean,
	Description: string,
}

local LIST: { DevProductDef } = {
	table.freeze({
		Id = "StarterPack99" :: DevProductId,
		DisplayName = "Starter Pack (75% OFF!)",
		ShortTag = "ONE-TIME",
		Category = "Starter",
		RobuxPrice = 99,
		ProductId = 0,
		AccentColor = Color3.fromRGB(72, 245, 118),
		BadgeText = "75% OFF",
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
		ShortTag = "SAVE 32%",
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
		ShortTag = "POPULAR",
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

local BY_ID: { [string]: DevProductDef } = {}
local BY_PRODUCT_ID: { [number]: DevProductDef } = {}

for _, def in LIST do
	BY_ID[def.Id] = def
	if def.ProductId > 0 then
		BY_PRODUCT_ID[def.ProductId] = def
	end
end

local DevProductConfig = {
	List = table.freeze(LIST),
}

function DevProductConfig.GetById(id: string): DevProductDef?
	return BY_ID[id]
end

function DevProductConfig.GetByProductId(productId: number): DevProductDef?
	return BY_PRODUCT_ID[productId]
end

return table.freeze(DevProductConfig)
