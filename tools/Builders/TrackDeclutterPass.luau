--!strict
-- M20-04: calms the escape track down. Every part of the road carried small decorations, so that
-- the obstacles and the edge of the road were hard to pick out at running speed.
--
--   - Props (barrels, lanterns, urns...) on obstacles, on slide bars and on wall-run walls go.
--   - One of three props beside a road stays, together with its shelf.
--   - Stripes and small braces on piers, pads and wall-run pylons go, and so do the cross-lines
--     on the deck. The parts that carry the road stay.
--   - The side walls lose their smallest details and part of the repeated ones.
--
-- Only touches parts without collision and without tags, so the way the track plays cannot change.
--
-- Called at the end of EscapeTrackWorldBuilder.Build. It also works on a finished track in Studio:
-- a folder that is already done has the attribute DeclutterPass, so a second run changes nothing.
-- It requires no other module.

local CollectionService = game:GetService("CollectionService")

export type Report = {
	PartsRemoved: number,
	PropsRemoved: number,
	PropsKept: number,
	-- Parts per name, for checking a run
	ByName: { [string]: number },
	-- Parts that a rule named but that collide or have a tag
	Skipped: { [string]: number },
}

type Thinning = { Names: { string }, Link: number, KeepOneOf: number }

local DONE_ATTRIBUTE = "DeclutterPass"

local PROP_KEEP_ONE_OF = 3
-- Parts of one prop lie this close to each other, props lie further apart
local PROP_LINK = 2.6
local PROP_LINK_HEIGHT = 5
-- From the middle of a prop to the middle of its shelf
local SHELF_REACH = 2.6
local SHELF_REACH_HEIGHT = 5
-- From the shelf to the corbel under it
local CORBEL_REACH = 2.5

local function toSet(names: { string }): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, name in names do
		set[name] = true
	end
	return set
end

-- Parts of TrackDetailKit.AddProp. The walls use some of the same names, but inside their own
-- models; props lie directly in the biome folder.
local PROP_NAMES = toSet({
	"BarrelBand",
	"BarrelBody",
	"BarrelOoze",
	"BarrelTop",
	"BlossomCrown",
	"BlossomTrunk",
	"BlossomUrn",
	"BlossomUrnRim",
	"BrazierBowl",
	"BrazierFlame",
	"BrazierFoot",
	"BrazierStem",
	"ClamPearl",
	"ClamSand",
	"ClamShellLow",
	"ClamShellTop",
	"ColumnBroken",
	"ColumnDrum",
	"ColumnFoot",
	"ColumnMoss",
	"CoralBranch",
	"CoralRock",
	"CoralTip",
	"CrateBand",
	"CrateBig",
	"CrystalRock",
	"CrystalShard",
	"DinoEgg",
	"DinoEggSpot",
	"EyeIris",
	"EyeOrb",
	"EyePedestal",
	"EyePedestalTrim",
	"EyePupil",
	"FernLeaf",
	"FernPot",
	"FireBowl",
	"FireBowlStem",
	"FireFlame",
	"FireFlameCore",
	"FountainBowl",
	"FountainSpray",
	"FountainStem",
	"FountainTop",
	"FountainWater",
	"HayBale",
	"HayBaleTop",
	"HayRope",
	"KelpLeaf",
	"KelpRock",
	"KelpStem",
	"LanternCap",
	"LanternFoot",
	"LanternGlow",
	"LanternPost",
	"LanternSnow",
	"LanternTray",
	"LavaCrack",
	"LavaRock",
	"LavaSpike",
	"MushroomCap",
	"MushroomSpot",
	"MushroomStem",
	"NestRing",
	"OrbCapital",
	"OrbColumn",
	"OrbGlow",
	"OrbPlinth",
	"PineLayer",
	"PineSnow",
	"PineTrunk",
	"PumpkinCore",
	"PumpkinEye",
	"PumpkinSide",
	"PumpkinSmile",
	"PumpkinStem",
	"RopeCoil",
	"SignFoot",
	"SignPlate",
	"SignPost",
	"SignSymbol",
	"SkullEye",
	"SkullHead",
	"SkullHorn",
	"SkullJaw",
	"UrnBand",
	"UrnBody",
	"UrnFoot",
	"UrnLip",
	"UrnNeck",
	"VentElbow",
	"VentFlange",
	"VentGlow",
	"VentPipe",
})

local REMOVED_NAMES = toSet({
	-- Shared parts of the road
	"BracketBrace",
	"DeckInlay",
	"DeckInlayPlate",
	"PadBand",
	"PadGlowBand",
	"PierBand",
	"PierBrace",
	"PierTie",
	"WallCrossBrace",
	"WallCrossTie",
	"WallPylonCap",
	"WallPylonGlow",
	-- Trim on the arches that TrackArchPass keeps
	"BarnHay",
	"BarnPumpkin",
	"DinoRibKnuckle",
	"GlacierShard",
	"HellHornRing",
	"HellHornThorn",
	"RibLeaves",
	"RiggingRope",
	"RoyalBlossom",
	"RoyalColumnRing",
	"ShadowPylonBand",
	"ShadowPylonShard",
	-- Ancient Ruins
	"ColonnadeRing",
	"PyramidRune",
	"PyramidRuneCore",
	"RuinsMoss",
	-- Deep Waters
	"AnemoneStalk",
	"AnemoneTip",
	"ReefBubble",
	-- Nuclear Wasteland: the truss hung across the whole view
	"NukeTrussBridge",
	"NukeTrussTower",
	"NukeTrussTrim",
	"ReactorHazardStripe",
	"ReactorPipeFlange",
	"RubbleBlock",
	"RuinTowerRebar",
	"ToxicBarrelBand",
	-- Shadow Realm
	"ShadowLancetBar",
	"ShadowLancetRose",
	"ShadowPinnacleOrb",
	"ShadowSucker",
	-- Mythical Paradise
	"PalaceDentil",
	"PalaceFlowers",
	"PalaceGarland",
	"PalaceStar",
	"PalaceWaterStreak",
	"RoyalMedianCrystal",
	-- Hell
	"HellTowerMerlon",
	"WallFallFoam",
	"WallFallStreak",
	-- Prehistoric Forest
	"FossilRib",
	"FossilSpine",
	"JungleVine",
	"JungleVineLeaf",
	-- Winter
	"WinterIceFacet",
	-- Phantom Harbor
	"CliffStone",
	"HarborMist",
	"WarehouseDoorBrace",
	-- Harvest Fields
	"HaySwirl",
	"HaySwirlCore",
	"PumpkinRib",
})

-- Repeated wall details. Parts nearer to each other than Link (seen from above) form one group.
local THINNED: { Thinning } = {
	{ Names = { "CoralBranch" }, Link = 9, KeepOneOf = 2 },
	{ Names = { "KelpStalk", "KelpLeaf" }, Link = 7, KeepOneOf = 2 },
	{ Names = { "CrystalShaft", "CrystalTip" }, Link = 7, KeepOneOf = 2 },
	{ Names = { "WallTreeTrunk", "WallTreeLeaf" }, Link = 8, KeepOneOf = 2 },
	{ Names = { "JungleFern" }, Link = 6, KeepOneOf = 2 },
	{ Names = { "WinterIcicle" }, Link = 1, KeepOneOf = 2 },
	{ Names = { "DistantMast", "DistantYard", "DistantSail" }, Link = 6, KeepOneOf = 3 },
	{ Names = { "CornStalk", "CornLeaf", "CornCob" }, Link = 2.5, KeepOneOf = 2 },
}

local function groupParts(parts: { BasePart }, link: number, linkHeight: number): { { BasePart } }
	local parents: { number } = {}
	for index in parts do
		parents[index] = index
	end
	local function findRoot(index: number): number
		while parents[index] ~= index do
			index = parents[index]
		end
		return index
	end
	for i, part in parts do
		for j = 1, i - 1 do
			local offset = part.Position - parts[j].Position
			if
				offset.X * offset.X + offset.Z * offset.Z < link * link
				and math.abs(offset.Y) < linkHeight
			then
				parents[findRoot(i)] = findRoot(j)
			end
		end
	end
	local byRoot: { [number]: { BasePart } } = {}
	local groups: { { BasePart } } = {}
	for index, part in parts do
		local root = findRoot(index)
		local group = byRoot[root]
		if not group then
			group = {}
			byRoot[root] = group
			table.insert(groups, group)
		end
		table.insert(group, part)
	end
	return groups
end

local function getMiddle(parts: { BasePart }): Vector3
	local sum = Vector3.zero
	for _, part in parts do
		sum += part.Position
	end
	return sum / #parts
end

-- In running order. Without a fixed order a rebuild would keep other groups each time.
local function sortAlongTrack(groups: { { BasePart } })
	local middles: { [{ BasePart }]: Vector3 } = {}
	for _, group in groups do
		middles[group] = getMiddle(group)
	end
	table.sort(groups, function(a, b)
		local first, second = middles[a], middles[b]
		if first.Z ~= second.Z then
			return first.Z > second.Z
		end
		return first.X < second.X
	end)
end

local function takeNear(parts: { BasePart }, position: Vector3, reach: number): BasePart?
	for _, part in parts do
		local offset = part.Position - position
		if
			offset.X * offset.X + offset.Z * offset.Z < reach * reach
			and math.abs(offset.Y) < SHELF_REACH_HEIGHT
		then
			return part
		end
	end
	return nil
end

local function remove(part: BasePart, report: Report)
	if part.CanCollide or #CollectionService:GetTags(part) > 0 then
		report.Skipped[part.Name] = (report.Skipped[part.Name] or 0) + 1
		return
	end
	report.ByName[part.Name] = (report.ByName[part.Name] or 0) + 1
	report.PartsRemoved += 1
	part:Destroy()
end

local function thinProps(folder: Instance, report: Report)
	local props: { BasePart } = {}
	local shelves: { BasePart } = {}
	local corbels: { BasePart } = {}
	for _, child in folder:GetChildren() do
		if not child:IsA("BasePart") then
			continue
		end
		if PROP_NAMES[child.Name] then
			table.insert(props, child)
		elseif child.Name == "PropShelf" then
			table.insert(shelves, child)
		elseif child.Name == "PropCorbel" then
			table.insert(corbels, child)
		end
	end
	local groups = groupParts(props, PROP_LINK, PROP_LINK_HEIGHT)
	sortAlongTrack(groups)
	local shelfCount = 0
	for _, group in groups do
		local shelf = takeNear(shelves, getMiddle(group), SHELF_REACH)
		if shelf then
			shelfCount += 1
			if shelfCount % PROP_KEEP_ONE_OF == 1 then
				report.PropsKept += 1
				continue
			end
			local corbel = takeNear(corbels, shelf.Position, CORBEL_REACH)
			if corbel then
				remove(corbel, report)
			end
			remove(shelf, report)
		end
		for _, part in group do
			remove(part, report)
		end
		report.PropsRemoved += 1
	end
end

local function thinWall(wall: Instance, rule: Thinning, report: Report)
	local names = toSet(rule.Names)
	local parts: { BasePart } = {}
	for _, child in wall:GetDescendants() do
		if child:IsA("BasePart") and names[child.Name] then
			table.insert(parts, child)
		end
	end
	local groups = groupParts(parts, rule.Link, math.huge)
	sortAlongTrack(groups)
	for index, group in groups do
		if index % rule.KeepOneOf == 1 then
			continue
		end
		for _, part in group do
			remove(part, report)
		end
	end
end

local TrackDeclutterPass = {}

-- track: Workspace.World.EscapeTrack
function TrackDeclutterPass.Run(track: Instance): Report
	local report: Report = {
		PartsRemoved = 0,
		PropsRemoved = 0,
		PropsKept = 0,
		ByName = {},
		Skipped = {},
	}
	for _, folder in track:GetChildren() do
		if
			not string.match(folder.Name, "^Biome_%d+_%a+_%d$")
			or folder:GetAttribute(DONE_ATTRIBUTE)
		then
			continue
		end
		thinProps(folder, report)
		for _, part in folder:GetDescendants() do
			if part:IsA("BasePart") and REMOVED_NAMES[part.Name] then
				remove(part, report)
			end
		end
		for _, wall in folder:GetChildren() do
			if wall:IsA("Model") then
				for _, rule in THINNED do
					thinWall(wall, rule, report)
				end
			end
		end
		folder:SetAttribute(DONE_ATTRIBUTE, true)
	end
	return report
end

return table.freeze(TrackDeclutterPass)
