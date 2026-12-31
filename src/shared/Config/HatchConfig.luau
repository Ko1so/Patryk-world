--!strict
-- M18: tuning of the hatch show. Which show a pet gets, how long it lasts, tier colours, particles and sounds.
-- The server rolls and saves the pet before any of this runs; nothing here changes odds.

export type Tier = "Common" | "Rare" | "Legendary" | "Secret"

local rgb = Color3.fromRGB

local TIER_ORDER: { Tier } = table.freeze({ "Common", "Rare", "Legendary", "Secret" } :: { Tier })

-- Share of the pet inside its egg
local RARE_CHANCE = 0.1
local LEGENDARY_CHANCE = 0.01

local TIER_COLORS: { [Tier]: Color3 } = {
	Common = rgb(255, 255, 255),
	Rare = rgb(70, 190, 255),
	Legendary = rgb(255, 196, 44),
	Secret = rgb(255, 78, 214),
}

local TIER_LABELS: { [Tier]: string } = {
	Common = "COMMON",
	Rare = "RARE",
	Legendary = "LEGENDARY",
	Secret = "SECRET",
}

-- Allowed length of a show in seconds, from the first frame to the pet at rest. Checked by the preview tool.
local TIER_SECONDS: { [Tier]: { Min: number, Max: number } } = {
	Common = { Min = 2, Max = 2.8 },
	Rare = { Min = 4, Max = 5.4 },
	Legendary = { Min = 7, Max = 9 },
	Secret = { Min = 11, Max = 14 },
}
-- From the pop to the card: the climb of the odds needs this long
local POP_TO_CARD: { [Tier]: { Min: number, Max: number } } = {
	Common = { Min = 0.5, Max = 0.7 },
	Rare = { Min = 0.9, Max = 1.3 },
	Legendary = { Min = 1.6, Max = 2.2 },
	Secret = { Min = 2.4, Max = 3.2 },
}

export type LuckWord = { From: number, Text: string, Color: Color3 }

-- The word under the climbing odds. It belongs to the number that is on screen, so it only ever goes up.
local LUCK_WORDS: { LuckWord } = {
	{ From = 1, Text = "", Color = rgb(255, 255, 255) },
	{ From = 10, Text = "NICE!", Color = rgb(122, 224, 255) },
	{ From = 100, Text = "LUCKY!", Color = rgb(134, 255, 122) },
	{ From = 1e3, Text = "SUPER LUCKY!", Color = rgb(255, 214, 74) },
	{ From = 1e4, Text = "MEGA LUCKY!", Color = rgb(255, 150, 60) },
	{ From = 1e5, Text = "ULTRA LUCKY!", Color = rgb(255, 112, 214) },
	{ From = 1e6, Text = "COSMIC LUCK!", Color = rgb(190, 138, 255) },
}

-- What may be on the stage at once (eggs/WORLD_SHOWS.md, section 5). Checked by the preview tool.
local BUDGET: { { Triangles: number, Meshes: number, Pieces: number, Particles: number } } = {
	{ Triangles = 45000, Meshes = 110, Pieces = 35, Particles = 150 },
	{ Triangles = 90000, Meshes = 115, Pieces = 60, Particles = 220 },
	{ Triangles = 120000, Meshes = 150, Pieces = 90, Particles = 300 },
}

local HatchConfig = {
	TierOrder = TIER_ORDER,
	TierColors = TIER_COLORS,
	TierLabels = TIER_LABELS,
	ExclusiveLabel = "EXCLUSIVE",
	TierSeconds = TIER_SECONDS,
	PopToCard = POP_TO_CARD,
	LuckWords = LUCK_WORDS,
	-- By quality level, 1 to 3
	Budget = BUDGET,

	-- Radius of the sky around a world show; the land of the kit reaches 420 studs
	SkyRadius = 440,
	-- The pieces close in front of the live game, and uncover it again
	VeilInSeconds = 0.3,
	VeilOutSeconds = 0.5,
	-- Seconds in which the closed pieces open onto the stage
	VeilOpenSeconds = 0.3,

	-- See-through amount of every "glass" mesh
	GlassTransparency = 0.35,

	-- Hatches that arrive this close together are shown as one multi-hatch
	GroupSeconds = 0.35,
	MaxLineup = 12,
	-- How long the card stays when the player does nothing
	ShowcaseSeconds = { Common = 4.5, Rare = 5.5, Legendary = 8, Secret = 10 } :: { [Tier]: number },
	-- Taps this early belong to the button that opened the egg
	SkipGraceSeconds = 0.25,
	-- The hatch may start this long after it was asked for (models still loading)
	MaxPreloadSeconds = 1.5,

	-- Full-screen flashes: never more than this
	MinSecondsBetweenFlashes = 1,
	MaxFlashesPerShow = 2,
	MaxFlashStrength = 0.55,
	MinFlashFade = 0.3,
}

function HatchConfig.GetTierIndex(tier: Tier): number
	return table.find(TIER_ORDER, tier) or 1
end

-- HUGE pets and very rare rolls get the legendary show; secret pets have their own. Exclusive pets are bought or
-- earned: their odds say nothing about their worth, so they are never "common".
function HatchConfig.GetTier(
	chance: number?,
	isHuge: boolean,
	isSecret: boolean,
	isExclusive: boolean?
): Tier
	if isSecret then
		return "Secret"
	elseif isHuge or (chance and chance < LEGENDARY_CHANCE) then
		return "Legendary"
	elseif isExclusive or (chance and chance < RARE_CHANCE) then
		return "Rare"
	end
	return "Common"
end

-- "1 in 1,001": the one text for the odds in a hatch. The climbing counter and the card both use it.
function HatchConfig.FormatOdds(oneIn: number): string
	if oneIn ~= oneIn or oneIn == math.huge then
		return "1 in ???"
	end
	local value = math.max(oneIn, 1)
	if value < 9.95 then
		return "1 in " .. (string.gsub(string.format("%.1f", value), "%.0$", ""))
	elseif value >= 1e9 then
		return string.format("1 in %.1f BILLION", value / 1e9)
	end
	local grouped = string.gsub(string.reverse(string.format("%.0f", value)), "(%d%d%d)", "%1,")
	return "1 in " .. (string.gsub(string.reverse(grouped), "^,", ""))
end

function HatchConfig.GetLuckWord(oneIn: number): (LuckWord, number)
	-- Rounded like the text of FormatOdds: "1 in 100" always has the word of 100
	local shown = if oneIn < 9.95 then oneIn else math.round(oneIn)
	for i = #LUCK_WORDS, 2, -1 do
		if shown >= LUCK_WORDS[i].From then
			return LUCK_WORDS[i], i
		end
	end
	return LUCK_WORDS[1], 1
end

-- Neon shows colours brighter than they are set. This is the measured curve (set value -> value on screen) and
-- its inverse, so a glow or a sky has the colour the artist picked.
local NEON_CURVE = {
	{ 0, 0 },
	{ 0.1, 0.005 },
	{ 0.15, 0.047 },
	{ 0.2, 0.125 },
	{ 0.25, 0.208 },
	{ 0.3, 0.306 },
	{ 0.35, 0.427 },
	{ 0.4, 0.584 },
	{ 0.45, 0.753 },
	{ 0.5, 0.93 },
	{ 0.52, 1 },
}

local function neonChannel(wanted: number): number
	for i = 2, #NEON_CURVE do
		local low, high = NEON_CURVE[i - 1], NEON_CURVE[i]
		if wanted <= high[2] then
			return low[1] + (high[1] - low[1]) * (wanted - low[2]) / (high[2] - low[2])
		end
	end
	return 0.52
end

-- `boost` above 1 makes the part shine into its surroundings (bloom)
function HatchConfig.ToNeon(color: Color3, boost: number?): Color3
	local gain = boost or 1
	return Color3.new(
		math.min(neonChannel(color.R) * gain, 1),
		math.min(neonChannel(color.G) * gain, 1),
		math.min(neonChannel(color.B) * gain, 1)
	)
end

return table.freeze(HatchConfig)
