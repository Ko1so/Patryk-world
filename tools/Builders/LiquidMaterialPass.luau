--!strict
-- Gives every liquid of the world a wet surface: water mirrors the sky, while lava, acid and the dark
-- rivers shine in their own colour. Reflectance mirrors the sky only, never nearby objects.
--   - Changes Material and Reflectance, nothing else. EnvironmentMotionController tells the liquids
--     apart by name and colour, so colours must stay as they are.
--   - Safe to run again: a finished part is left alone.
--   - No requires, so the file can also be pasted into the command bar and run on the saved place.
--   - Runs after TrackMaterialPass, so that liquids get their finish from here.

export type Report = {
	Seen: number,
	Changed: number,
	ByFinish: { [string]: number },
}

type Kind = "Water" | "Lava" | "Toxic" | "Void"
type Role = "Surface" | "Fall" | "Foam" | "Streak"
type Finish = { Material: Enum.Material, Reflectance: number }

local PLASTIC = Enum.Material.SmoothPlastic
-- Foil shines in its own colour. Reflectance mixes in the pale sky, which suits water but turns lava pink.
local FOIL = Enum.Material.Foil

-- Flat surfaces see the most sky and mirror the most. Foam and spray are matte.
local FINISHES: { [Kind]: { [Role]: Finish } } = {
	Water = {
		Surface = { Material = PLASTIC, Reflectance = 0.4 },
		Fall = { Material = PLASTIC, Reflectance = 0.2 },
		Foam = { Material = PLASTIC, Reflectance = 0 },
		Streak = { Material = PLASTIC, Reflectance = 0 },
	},
	Lava = {
		Surface = { Material = FOIL, Reflectance = 0.05 },
		Fall = { Material = FOIL, Reflectance = 0.05 },
		Foam = { Material = FOIL, Reflectance = 0 },
		-- The thin hot lines down a lava fall are the only liquid that still glows
		Streak = { Material = Enum.Material.Neon, Reflectance = 0 },
	},
	Toxic = {
		Surface = { Material = FOIL, Reflectance = 0.05 },
		Fall = { Material = FOIL, Reflectance = 0.05 },
		Foam = { Material = PLASTIC, Reflectance = 0 },
		Streak = { Material = PLASTIC, Reflectance = 0 },
	},
	Void = {
		Surface = { Material = FOIL, Reflectance = 0.1 },
		Fall = { Material = PLASTIC, Reflectance = 0.2 },
		Foam = { Material = PLASTIC, Reflectance = 0 },
		Streak = { Material = PLASTIC, Reflectance = 0 },
	},
}

local ROLES: { [string]: Role } = {
	CanyonRiver = "Surface",
	CanyonFallChannel = "Surface",
	CascadeChannel = "Surface",
	PoolWater = "Surface",
	PalaceBasinWater = "Surface",
	FountainWater = "Surface",
	WallFallPoolTop = "Surface",
	SlimePoolTop = "Surface",
	ToxicPuddle = "Surface",
	OutfallSludge = "Surface",
	HellLavaSeam = "Surface",
	VolcanoLava = "Surface",
	LavaCrack = "Surface",
	CanyonFall = "Fall",
	CascadeSheet = "Fall",
	PalaceWaterfall = "Fall",
	WallFallSheet = "Fall",
	CascadeFoam = "Foam",
	PalaceFoam = "Foam",
	WallFallFoam = "Foam",
	FountainSpray = "Foam",
	CascadeStreak = "Streak",
	PalaceWaterStreak = "Streak",
	WallFallStreak = "Streak",
}

-- Names that say what the liquid is, checked in this order
local KIND_WORDS: { { Word: string, Kind: Kind } } = {
	{ Word = "Lava", Kind = "Lava" },
	{ Word = "Hell", Kind = "Lava" },
	{ Word = "Toxic", Kind = "Toxic" },
	{ Word = "Sludge", Kind = "Toxic" },
	{ Word = "Slime", Kind = "Toxic" },
	{ Word = "Nuclear", Kind = "Toxic" },
	{ Word = "Shadow", Kind = "Void" },
	{ Word = "Phantom", Kind = "Void" },
}

local LiquidMaterialPass = {}

local function getRole(name: string): Role?
	if string.sub(name, -12) == "_GroundRiver" then
		return "Surface"
	end
	return ROLES[name]
end

-- The wall falls share their names between biomes, so there the colour decides
local function getKind(name: string, color: Color3): Kind
	for _, entry in KIND_WORDS do
		if string.find(name, entry.Word, 1, true) then
			return entry.Kind
		end
	end
	local r, g, b = color.R, color.G, color.B
	if r > 0.72 and r > b * 2.1 and g < 0.65 then
		return "Lava"
	elseif g > 0.52 and g > r * 1.35 and g > b * 1.35 then
		return "Toxic"
	end
	return "Water"
end

-- With `dryRun` nothing is changed: the report tells what a real run would do
function LiquidMaterialPass.Run(world: Instance, dryRun: boolean?): Report
	local report: Report = { Seen = 0, Changed = 0, ByFinish = {} }
	for _, inst in world:GetDescendants() do
		if not inst:IsA("BasePart") then
			continue
		end
		local role = getRole(inst.Name)
		if not role then
			continue
		end
		local kind = getKind(inst.Name, inst.Color)
		local finish = FINISHES[kind][role]
		local key = kind .. role
		report.Seen += 1
		report.ByFinish[key] = (report.ByFinish[key] or 0) + 1
		if
			inst.Material == finish.Material
			and math.abs(inst.Reflectance - finish.Reflectance) < 1e-3
		then
			continue
		end
		report.Changed += 1
		if not dryRun then
			inst.Material = finish.Material
			inst.Reflectance = finish.Reflectance
		end
	end
	return report
end

return table.freeze(LiquidMaterialPass)
