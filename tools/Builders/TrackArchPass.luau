--!strict
-- M20-03: thins out the theme arches over the main road of the escape track. There was one about
-- every 60 studs and its opening was at camera height, so arches kept flashing through the view.
--
-- Keeps at most one arch in the first and the last part of a biome and enlarges it, so that the
-- camera passes under it even in a jump. The middle part has the upper route, so it keeps none.
--
-- Called at the end of EscapeTrackWorldBuilder.Build. It also works on a finished track in Studio:
-- a folder that is already done has the attribute ArchPass, so a second run changes nothing. It
-- requires no other module.

export type Report = { Kept: number, Removed: number, PartsRemoved: number }

local DONE_ATTRIBUTE = "ArchPass"
local ARCH_SCALE = 1.8
-- Every part of an arch lies in one thin slice across the road
local SLICE_HALF_DEPTH = 3
local SLICE_HALF_WIDTH = 24
-- The king post hangs this far under the road
local KING_POST_DROP = 7
local DIAMOND_ROOF_Y = 20

local ARCH_NAMES: { [string]: boolean } = {}
for _, name in
	{
		"ArchCrossbeam",
		"ArchKingPost",
		"ArchPlinth",
		"ArchPlinthStep",
		"ArchTruss",
		-- Ancient Ruins
		"TempleBand",
		"TempleCapital",
		"TempleCornice",
		"TempleGlyph",
		"TempleLintel",
		"TempleMoss",
		"TemplePillar",
		"TempleRuneStrip",
		"TempleStep",
		"TempleSunCore",
		"TempleSunDisc",
		-- Deep Waters
		"CoralArchBarnacle",
		"CoralArchBranch",
		"CoralArchCollar",
		"CoralArchLeg",
		"CoralArchPearl",
		"CoralArchSeg",
		"CoralArchShell",
		"CoralArchTip",
		-- Nuclear Wasteland
		"HazardBeam",
		"HazardBrace",
		"HazardGlow",
		"HazardPillar",
		"HazardPillarStripe",
		"HazardPipe",
		"HazardSiren",
		"HazardSirenBase",
		-- Shadow Realm
		"ShadowDiamondEdge",
		"ShadowPylon",
		"ShadowPylonBand",
		"ShadowPylonRune",
		"ShadowPylonShard",
		"ShadowPylonTip",
		-- Mythical Paradise
		"RoyalArchBeam",
		"RoyalBlossom",
		"RoyalCapital",
		"RoyalColumn",
		"RoyalColumnRing",
		"RoyalCrownCrest",
		"RoyalCrownGem",
		"RoyalCrownPoint",
		-- Hell
		"HellHornBase",
		"HellHornRing",
		"HellHornThorn",
		"HellHornTip",
		"HellHornVein",
		-- Prehistoric Forest
		"DinoRibKnuckle",
		"DinoRibLower",
		"DinoRibTip",
		"DinoRibUpper",
		"RibLeaves",
		-- Winter
		"GlacierCrystalCore",
		"GlacierDrift",
		"GlacierShard",
		"GlacierSnow",
		"GlacierSpire",
		-- Phantom Harbor
		"RiggingPost",
		"RiggingRope",
		"RiggingSpar",
		"RiggingWheel",
		"RiggingWheelHub",
		-- Harvest Fields
		"BarnBrace",
		"BarnCrest",
		"BarnHay",
		"BarnKingPost",
		"BarnPost",
		"BarnPumpkin",
		"BarnRafter",
		"BarnShingle",
		"BarnTieBeam",
		"BarnTrim",
	}
do
	ARCH_NAMES[name] = true
end

-- Hangs down into the opening: removed from the arches that stay as well
local HANGING_NAMES: { [string]: boolean } = {}
for _, name in
	{
		"CoralArchKelp",
		"HazardDrip",
		"HazardSign",
		"HazardSignFace",
		"HazardSignMark",
		"HellChain",
		"HellGateSkull",
		"HellGateSkullEye",
		"LampCap",
		"LampChain",
		"LampTray",
		"RibVine",
		"RiggingSail",
		"RiggingShroud",
		"RiggingSkull",
		"RoyalSwag",
		"SpectralLamp",
		"TempleVine",
		"BarnLamp",
		"BarnLampRope",
	}
do
	HANGING_NAMES[name] = true
end

type Arch = { Frame: CFrame, Parts: { BasePart }, Hanging: { BasePart } }

local function findArches(folder: Instance): { Arch }
	local arches: { Arch } = {}
	for _, child in folder:GetChildren() do
		if child:IsA("BasePart") and child.Name == "ArchKingPost" then
			table.insert(arches, {
				Frame = child.CFrame * CFrame.new(0, KING_POST_DROP, 0),
				Parts = {},
				Hanging = {},
			})
		end
	end
	for _, child in folder:GetChildren() do
		if not child:IsA("BasePart") then
			continue
		end
		local isHanging = HANGING_NAMES[child.Name] == true
		if not isHanging and not ARCH_NAMES[child.Name] then
			continue
		end
		for _, arch in arches do
			local offset = arch.Frame:PointToObjectSpace(child.Position)
			if math.abs(offset.Z) < SLICE_HALF_DEPTH and math.abs(offset.X) < SLICE_HALF_WIDTH then
				table.insert(if isHanging then arch.Hanging else arch.Parts, child)
				break
			end
		end
	end
	return arches
end

-- The arch nearest to the middle of its part of the biome
local function pickKept(arches: { Arch }): Arch?
	local sum = 0
	for _, arch in arches do
		sum += arch.Frame.Position.Z
	end
	local middle = sum / math.max(1, #arches)
	local best: Arch? = nil
	local bestDistance = math.huge
	for _, arch in arches do
		local distance = math.abs(arch.Frame.Position.Z - middle)
		if distance < bestDistance then
			best = arch
			bestDistance = distance
		end
	end
	return best
end

-- Returns how many parts it removed
local function enlarge(arch: Arch): number
	local removed = 0
	for _, part in arch.Parts do
		local offset = arch.Frame:ToObjectSpace(part.CFrame)
		-- The lower half of the diamond reaches down to the camera; the upper half makes a roof
		if part.Name == "ShadowDiamondEdge" and offset.Y < DIAMOND_ROOF_Y then
			part:Destroy()
			removed += 1
			continue
		end
		part.Size *= ARCH_SCALE
		part.CFrame = arch.Frame * (offset.Rotation + offset.Position * ARCH_SCALE)
	end
	return removed
end

local TrackArchPass = {}

-- track: Workspace.World.EscapeTrack
function TrackArchPass.Run(track: Instance): Report
	local report: Report = { Kept = 0, Removed = 0, PartsRemoved = 0 }
	for _, folder in track:GetChildren() do
		local biome, section = string.match(folder.Name, "^Biome_%d+_(%a+)_(%d)$")
		if not biome or folder:GetAttribute(DONE_ATTRIBUTE) then
			continue
		end
		local arches = findArches(folder)
		-- The middle has an upper route, and the end of the last biome has the finale route
		local hasRoute = section == "2" or (biome == "HarvestFields" and section == "3")
		local kept = if hasRoute then nil else pickKept(arches)
		for _, arch in arches do
			for _, part in arch.Hanging do
				part:Destroy()
				report.PartsRemoved += 1
			end
			if arch == kept then
				report.PartsRemoved += enlarge(arch)
				report.Kept += 1
				continue
			end
			for _, part in arch.Parts do
				part:Destroy()
				report.PartsRemoved += 1
			end
			report.Removed += 1
		end
		folder:SetAttribute(DONE_ATTRIBUTE, true)
	end
	return report
end

return table.freeze(TrackArchPass)
