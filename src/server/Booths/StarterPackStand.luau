--!strict
-- M19-27: Voxel Starter Pack Shrine (StarterPackPedestal) in the style of the M19-24/25 voxel booths.
-- Built from merged VoxelKit blocks (zero cylinders/spheres): 4-ring stepped PlazaParts base, voxel
-- altar cabinet with gold-framed panels & angled front offer console, 4 booth-style corner pillars
-- with glowing emerald voxel tips, and an open golden voxel crown arch framing the rotating 3D
-- showcase egg (Brainrot / Festive) driven by LobbyConversionController.
--
-- Preserves 100% of LobbyConversionController and StationPromptController contracts:
--   Model "StarterPackPedestal" (tag "StarterPackPedestal", ModelStreamingMode = Atomic)
--   -> direct child BasePart "ShowcaseAnchor" -> ProximityPrompt "StarterPackPrompt"

local CollectionService = game:GetService("CollectionService")

local PlazaParts = require(script.Parent:WaitForChild("PlazaParts") :: ModuleScript)
local VoxelKit = require(script.Parent:WaitForChild("VoxelKit") :: ModuleScript)

type Paint = VoxelKit.Paint

local v3 = Vector3.new
local block = VoxelKit.Block
local paint = VoxelKit.Paint
local NEON = Enum.Material.Neon

local STATION = "StarterPackPedestal"

local CYAN = paint("28B8E8")
local CYAN_DARK = paint("197DA8")
local CYAN_LIGHT = paint("3CE2FF", NEON)
local GREEN_LIGHT = paint("4CFF88", NEON)
local YELLOW_LIGHT = paint("FFE650", NEON)
local GOLD = paint("FFD24C")
local WHITE = paint("F8FCFF")
local DARK = paint("23283C")

local BASE_RADIUS = 6.2
local FLOOR = PlazaParts.BaseTop -- 1.4
local ALTAR_W = 5.4
local ALTAR_TOP = FLOOR + 1.75 -- 3.15
local PILLAR_X = 3.95
local PILLAR_Z = 3.35
local CROWN_Y = 10.45

local STAR = {
	"..#..",
	"#####",
	".###.",
	".#.#.",
}

local function buildSidePanel(parent: Instance, face: CFrame, zFace: number)
	block(parent, face, v3(0, FLOOR + 0.88, -zFace), v3(3.0, 1.12, 0.1), GOLD)
	block(parent, face, v3(0, FLOOR + 0.88, -zFace - 0.04), v3(2.55, 0.62, 0.1), CYAN_DARK)
	block(parent, face, v3(0, FLOOR + 0.88, -zFace - 0.04), v3(2.15, 0.86, 0.1), CYAN_DARK)
end

local function buildAltar(altar: Instance, frame: CFrame)
	block(altar, frame, v3(0, FLOOR + 0.2, 0), v3(ALTAR_W + 0.4, 0.4, ALTAR_W + 0.4), DARK)
	block(altar, frame, v3(0, FLOOR + 0.92, 0), v3(ALTAR_W, 1.15, ALTAR_W), WHITE)
	block(altar, frame, v3(0, ALTAR_TOP - 0.12, 0), v3(ALTAR_W + 0.3, 0.32, ALTAR_W + 0.3), GOLD)

	local c = ALTAR_W * 0.5
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			block(altar, frame, v3(sx * c, FLOOR + 0.24, sz * c), v3(1.1, 0.48, 1.1), GOLD)
			block(altar, frame, v3(sx * c, FLOOR + 0.92, sz * c), v3(0.82, 1.1, 0.82), CYAN)
		end
	end

	for _, turn in { 90, -90, 180 } do
		local face = frame * CFrame.Angles(0, math.rad(turn), 0)
		buildSidePanel(altar, face, ALTAR_W * 0.5)
	end

	-- Stepped golden nest ring around ShowcaseAnchor
	VoxelKit.Disc(altar, frame, 2.35, ALTAR_TOP, 0.16, GOLD)

	-- Angled front offer console
	local console = VoxelKit.At(frame, v3(0, FLOOR + 0.92, -3.35), 0, -24)
	block(altar, console, v3(0, 0, 0.08), v3(3.35, 1.85, 0.6), GOLD)
	block(altar, console, Vector3.zero, v3(3.05, 1.62, 0.8), DARK)
	block(altar, console, v3(0, 0.26, -0.39), v3(2.45, 0.72, 0.12), GREEN_LIGHT)
	local leds = { CYAN_LIGHT, YELLOW_LIGHT, CYAN_LIGHT }
	for i = 1, 3 do
		block(altar, console, v3((i - 2) * 0.78, -0.44, -0.39), v3(0.5, 0.24, 0.12), leds[i])
	end
end

local function buildPillarsAndCrown(station: Model, frame: CFrame)
	local pavilion = VoxelKit.Group(station, "Pavilion", frame)
	local pillarH = CROWN_Y - FLOOR
	local midY = FLOOR + pillarH * 0.5

	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local px, pz = sx * PILLAR_X, sz * PILLAR_Z
			block(pavilion, frame, v3(px, FLOOR + 0.3, pz), v3(1.55, 0.6, 1.55), GOLD)
			block(pavilion, frame, v3(px, FLOOR + 1.05, pz), v3(1.28, 0.9, 1.28), WHITE)
			block(pavilion, frame, v3(px, midY + 0.3, pz), v3(1.02, pillarH - 2.2, 1.02), CYAN)
			block(
				pavilion,
				frame,
				v3(px, midY + 0.3, pz),
				v3(0.32, pillarH - 3.2, 1.10),
				CYAN_LIGHT
			)
			block(
				pavilion,
				frame,
				v3(px, midY + 0.3, pz),
				v3(1.10, pillarH - 3.2, 0.32),
				CYAN_LIGHT
			)
			block(pavilion, frame, v3(px, CROWN_Y - 0.75, pz), v3(1.26, 0.45, 1.26), WHITE)
			block(pavilion, frame, v3(px, CROWN_Y - 0.26, pz), v3(1.58, 0.52, 1.58), GOLD)

			-- Inward stepped golden corbels + glowing emerald voxel gem cap
			block(
				pavilion,
				frame,
				v3(px - sx * 0.65, CROWN_Y - 0.75, pz - sz * 0.55),
				v3(0.65, 0.42, 0.65),
				GOLD
			)
			local gem = VoxelKit.At(frame, v3(px, CROWN_Y + 0.48, pz), 45)
			block(pavilion, gem, Vector3.zero, v3(0.82, 0.82, 0.82), GREEN_LIGHT)
		end
	end

	-- Open Voxel Royal Crown Frame above the floating showcase egg
	local spanX = PILLAR_X * 2 + 1.4
	local spanZ = PILLAR_Z * 2 + 1.4
	for _, sz in { -1, 1 } do
		block(pavilion, frame, v3(0, CROWN_Y + 0.22, sz * PILLAR_Z), v3(spanX, 0.48, 0.92), GOLD)
		block(
			pavilion,
			frame,
			v3(0, CROWN_Y + 0.58, sz * PILLAR_Z),
			v3(spanX - 1.6, 0.30, 0.68),
			CYAN
		)
		block(
			pavilion,
			frame,
			v3(0, CROWN_Y + 0.22, sz * (PILLAR_Z + 0.47)),
			v3(spanX - 2.4, 0.22, 0.12),
			YELLOW_LIGHT
		)
	end
	for _, sx in { -1, 1 } do
		block(pavilion, frame, v3(sx * PILLAR_X, CROWN_Y + 0.22, 0), v3(0.92, 0.48, spanZ), GOLD)
		block(
			pavilion,
			frame,
			v3(sx * PILLAR_X, CROWN_Y + 0.58, 0),
			v3(0.68, 0.30, spanZ - 1.4),
			CYAN
		)
	end

	-- Front & back voxel star crest on the crown lintel
	for _, sz in { -1, 1 } do
		local crest = VoxelKit.At(frame, v3(0, CROWN_Y + 0.95, sz * PILLAR_Z))
		VoxelKit.Sprite(pavilion, crest, STAR, 0.28, 0.24, { ["#"] = GOLD }, 0.05)
		VoxelKit.Sprite(pavilion, crest, STAR, 0.28, 0.30, { ["#"] = YELLOW_LIGHT })
	end

	-- Subtle floating voxel sparkles flanking the showcase egg (client-animated)
	for index, sx in { -1, 1 } do
		local spot = VoxelKit.At(frame, v3(sx * 2.85, 7.6 + (index - 1) * 0.5, -1.6))
		local spark = VoxelKit.Group(station, "VoxelSpark_" .. tostring(index), spot)
		VoxelKit.Sprite(spark, spot, STAR, 0.18, 0.18, { ["#"] = YELLOW_LIGHT })
		spark:AddTag("VoxelItemFloat")
	end
end

local StarterPackStand = {}

-- `frame`: floor of the station, front = local -Z facing the center of the plaza
function StarterPackStand.Build(parent: Instance, frame: CFrame)
	local station = PlazaParts.NewStation(parent, STATION, frame)
	PlazaParts.BuildBase(station, frame, BASE_RADIUS, { CYAN_LIGHT, DARK, WHITE, GOLD })
	PlazaParts.AddHull(station, frame, v3(0, FLOOR + 1.0, 0), v3(ALTAR_W + 0.8, 2.0, ALTAR_W + 0.8))

	-- Direct child "ShowcaseAnchor" + child ProximityPrompt required by LobbyConversionController
	local anchor = block(
		station,
		frame,
		v3(0, ALTAR_TOP + 0.16, 0),
		v3(3.2, 0.24, 3.2),
		CYAN_LIGHT,
		"ShowcaseAnchor"
	)
	anchor.CastShadow = false
	station.PrimaryPart = anchor

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "StarterPackPrompt"
	prompt.ActionText = "View Starter Pack"
	prompt.ObjectText = "Starter Pack"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 15
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor

	buildAltar(VoxelKit.Group(station, "Altar", frame), frame)
	buildPillarsAndCrown(station, frame)

	CollectionService:AddTag(station, STATION)
end

return table.freeze(StarterPackStand)
