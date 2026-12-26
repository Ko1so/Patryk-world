--!strict
-- Cosmetic Dance Pad Dances catalog for PUPUPOMPPU (M10-09, 100% cosmetic / 0% P2W).
-- Optional per-dance music: paste any licensed / cleared Roblox Audio ID (e.g. "rbxassetid://1234567890")
-- into MusicAssetId to automatically play that track while dancing on your Plot Dance Pad!

export type DanceId =
	"BunnyBounce"
	| "GoldenWind"
	| "CabbageShuffle"
	| "BreakSpin"
	| "SigmaMoonwalk"

export type DanceDef = {
	Id: DanceId,
	DisplayName: string,
	Tag: string,
	Cost: number,
	Bpm: number,
	AccentColor: Color3,
	RingColorA: Color3,
	RingColorB: Color3,
	MusicAssetId: string,
	Description: string,
}

local list: { DanceDef } = {
	table.freeze({
		Id = "BunnyBounce" :: DanceId,
		DisplayName = "Bunny High-Knees",
		Tag = "STARTER",
		Cost = 0,
		Bpm = 128,
		AccentColor = Color3.fromRGB(78, 244, 134),
		RingColorA = Color3.fromRGB(80, 255, 130),
		RingColorB = Color3.fromRGB(160, 255, 195),
		MusicAssetId = "rbxassetid://96843863312925", -- Feel Good Funk Music (DistrokidOfficial)
		Description = "Classic energetic high-knee bunny workout hops with pumping arms!",
	}),
	table.freeze({
		Id = "GoldenWind" :: DanceId,
		DisplayName = "Golden Wind Groove",
		Tag = "VIRAL",
		Cost = 500,
		Bpm = 126,
		AccentColor = Color3.fromRGB(255, 86, 224),
		RingColorA = Color3.fromRGB(255, 78, 220),
		RingColorB = Color3.fromRGB(255, 214, 62),
		MusicAssetId = "rbxassetid://134759344282303", -- Cool Funk Celebration (70's vibe) (DistrokidOfficial)
		Description = "Iconic 4-phase anime Torture Dance: side-step lean, diagonal points, squat shimmy & dramatic pose!",
	}),
	table.freeze({
		Id = "CabbageShuffle" :: DanceId,
		DisplayName = "Kapustochka Shuffle",
		Tag = "FUNK",
		Cost = 1200,
		Bpm = 136,
		AccentColor = Color3.fromRGB(64, 232, 168),
		RingColorA = Color3.fromRGB(62, 238, 152),
		RingColorB = Color3.fromRGB(72, 214, 255),
		MusicAssetId = "rbxassetid://94702932704850", -- Dance Floor Funk Vibes (DistrokidOfficial)
		Description = "Rapid electro heel-toe shuffle footwork with crisp arm crossovers & deadpan head bobs.",
	}),
	table.freeze({
		Id = "BreakSpin" :: DanceId,
		DisplayName = "Hyper Windmill",
		Tag = "EPIC",
		Cost = 3500,
		Bpm = 140,
		AccentColor = Color3.fromRGB(68, 206, 255),
		RingColorA = Color3.fromRGB(64, 206, 255),
		RingColorB = Color3.fromRGB(178, 102, 255),
		MusicAssetId = "rbxassetid://76482040932250", -- Disco Funk Party Energy (DistrokidOfficial)
		Description = "Street b-boy top-rock kicks dropping into an airborne 360 spin & power freeze!",
	}),
	table.freeze({
		Id = "SigmaMoonwalk" :: DanceId,
		DisplayName = "Cosmic Moonwalk",
		Tag = "MYTHIC",
		Cost = 10000,
		Bpm = 118,
		AccentColor = Color3.fromRGB(255, 212, 68),
		RingColorA = Color3.fromRGB(255, 212, 68),
		RingColorB = Color3.fromRGB(255, 118, 245),
		MusicAssetId = "rbxassetid://109246051771581", -- Nonstop Funk Groove (DistrokidOfficial)
		Description = "Ultra-smooth moonwalk glide, crisp shoulder pops & legendary golden starlight swagger.",
	}),
}

local byId: { [string]: DanceDef } = {}
for _, def in list do
	byId[def.Id] = def
end

local DanceConfig = {
	DefaultId = "BunnyBounce" :: DanceId,
	List = table.freeze(list),
}

function DanceConfig.GetById(id: string): DanceDef?
	return byId[id]
end

return table.freeze(DanceConfig)
