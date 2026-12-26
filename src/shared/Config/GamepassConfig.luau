--!strict
-- Robux Gamepass definitions for PUPUPOMPPU (M10-07).
-- To enable real Robux purchases in live Roblox servers, create each Gamepass in
-- Roblox Creator Hub -> Monetization -> Passes and paste its numeric ID into GamePassId.
-- While GamePassId == 0 in Roblox Studio, clicking Buy unlocks a Studio Dev-Test preview!

export type GamepassId =
	"VIP"
	| "DoubleCash"
	| "DoublePower"
	| "SuperLucky"
	| "ExtraPetSlots"
	| "InstantHatch"

export type GamepassDef = {
	Id: GamepassId,
	DisplayName: string,
	ShortTag: string,
	RobuxPrice: number,
	GamePassId: number,
	AccentColor: Color3,
	BadgeText: string,
	Description: string,
}

local list: { GamepassDef } = {
	table.freeze({
		Id = "VIP" :: GamepassId,
		DisplayName = "VIP Crown",
		ShortTag = "BEST VALUE",
		RobuxPrice = 299,
		GamePassId = 0,
		AccentColor = Color3.fromRGB(255, 206, 54),
		BadgeText = "VIP",
		Description = "1.5x Cash & 1.5x Jump Power (stacks with 2x passes!) + Gold VIP HUD Badge.",
	}),
	table.freeze({
		Id = "DoubleCash" :: GamepassId,
		DisplayName = "2x Cash Boost",
		ShortTag = "POPULAR",
		RobuxPrice = 199,
		GamePassId = 0,
		AccentColor = Color3.fromRGB(52, 232, 118),
		BadgeText = "2X $",
		Description = "Permanently doubles Cash/s earned by all Equipped Pets in your Safe Meadow!",
	}),
	table.freeze({
		Id = "DoublePower" :: GamepassId,
		DisplayName = "2x Jump Power",
		ShortTag = "FAST TRAIN",
		RobuxPrice = 149,
		GamePassId = 0,
		AccentColor = Color3.fromRGB(64, 196, 255),
		BadgeText = "2X UP",
		Description = "Doubles every Dance Pad & leg training rep to reach Space Biomes twice as fast!",
	}),
	table.freeze({
		Id = "SuperLucky" :: GamepassId,
		DisplayName = "Super Lucky",
		ShortTag = "+50% LUCK",
		RobuxPrice = 249,
		GamePassId = 0,
		AccentColor = Color3.fromRGB(196, 108, 255),
		BadgeText = "LUCK",
		Description = "+50% Space Jump Luck — dramatically boosts Rare, Epic, Legendary & Mythic Egg rolls!",
	}),
	table.freeze({
		Id = "ExtraPetSlots" :: GamepassId,
		DisplayName = "+4 Pet Slots",
		ShortTag = "ARMY",
		RobuxPrice = 229,
		GamePassId = 0,
		AccentColor = Color3.fromRGB(255, 118, 186),
		BadgeText = "+4 PET",
		Description = "Instantly adds +4 Pet Equip Slots (up to 16 roaming pets in your Safe Meadow!).",
	}),
	table.freeze({
		Id = "InstantHatch" :: GamepassId,
		DisplayName = "Fast Hatch & Auto",
		ShortTag = "CONVENIENCE",
		RobuxPrice = 179,
		GamePassId = 0,
		AccentColor = Color3.fromRGB(255, 146, 62),
		BadgeText = "AUTO",
		Description = "2x Faster Egg Incubators + Auto-Collect Safe Cash straight into your wallet!",
	}),
}

local byId: { [string]: GamepassDef } = {}
local byGamePassId: { [number]: GamepassDef } = {}

for _, def in list do
	byId[def.Id] = def
	if def.GamePassId > 0 then
		byGamePassId[def.GamePassId] = def
	end
end

local GamepassConfig = {
	List = table.freeze(list),
}

function GamepassConfig.GetById(id: string): GamepassDef?
	return byId[id]
end

function GamepassConfig.GetByGamePassId(gamePassId: number): GamepassDef?
	return byGamePassId[gamePassId]
end

return table.freeze(GamepassConfig)
