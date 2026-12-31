--!strict
-- M19-27: Voxel Server Boost Totem (ServerBoostTotem) in the style of the M19-24/25 voxel booths.
-- Built from merged VoxelKit blocks (zero cylinders/spheres): stepped PlazaParts base, voxel shrine
-- pedestal with dual 2x Luck / 2x Cash front console, winged gold-and-cyan voxel cyber-obelisk with
-- pixel-art lightning bolts (⚡), stepped striped booth cornice & 4 golden voxel claws cradling the
-- animated ApexCrystal & ApexCrystalInner.
--
-- Preserves 100% of LobbyConversionController and StationPromptController contracts:
--   Model "ServerBoostTotem" (tag "ServerBoostTotem", ModelStreamingMode = Atomic)
--   -> direct child BasePart "TotemBase" (bottom at Y = 0 for shockwave ground origin)
--   -> direct child BasePart "ApexCrystal" & "ApexCrystalInner" (60 FPS spin/bob + 220-stud sky beam!)
--   -> ProximityPrompt "BoostTotemPrompt"

local CollectionService = game:GetService("CollectionService")

local PlazaParts = require(script.Parent:WaitForChild("PlazaParts") :: ModuleScript)
local VoxelKit = require(script.Parent:WaitForChild("VoxelKit") :: ModuleScript)

type Paint = VoxelKit.Paint

local v3 = Vector3.new
local block = VoxelKit.Block
local paint = VoxelKit.Paint
local NEON = Enum.Material.Neon

local STATION = "ServerBoostTotem"

local CYAN = paint("24B8E8")
local CYAN_DARK = paint("16759E")
local CYAN_LIGHT = paint("3CE6FF", NEON)
local GREEN_LIGHT = paint("4CFF88", NEON)
local YELLOW_LIGHT = paint("FFE650", NEON)
local GOLD = paint("FFD24C")
local GOLD_DARK = paint("E09A1E")
local WHITE = paint("F8FCFF")
local DARK = paint("23283C")

local BASE_RADIUS = 6.6
local FLOOR = PlazaParts.BaseTop -- 1.4
local PED_W = 5.6
local PED_TOP = FLOOR + 3.6 -- 5.0
local SHAFT_W = 4.0
local SHAFT_TOP = 13.0
local CROWN_TOP = 15.1
local CRYSTAL_Y = 19.2

local BOLT = {
	"...####",
	"..####.",
	".#####.",
	"...###.",
	"..###..",
	".##....",
}

local function buildPedestal(ped: Instance, frame: CFrame)
	local midY = (FLOOR + PED_TOP) * 0.5
	local h = PED_TOP - FLOOR
	block(ped, frame, v3(0, FLOOR + 0.24, 0), v3(PED_W + 0.5, 0.48, PED_W + 0.5), DARK)
	block(ped, frame, v3(0, midY, 0), v3(PED_W, h - 0.5, PED_W), WHITE)
	block(ped, frame, v3(0, PED_TOP - 0.2, 0), v3(PED_W + 0.4, 0.42, PED_W + 0.4), GOLD)

	local c = PED_W * 0.5
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			block(ped, frame, v3(sx * c, FLOOR + 0.34, sz * c), v3(1.25, 0.68, 1.25), GOLD)
			block(ped, frame, v3(sx * c, midY, sz * c), v3(0.92, h - 0.8, 0.92), CYAN)
			block(ped, frame, v3(sx * c, midY, sz * c), v3(0.32, h - 1.4, 0.98), CYAN_LIGHT)
			block(ped, frame, v3(sx * c, midY, sz * c), v3(0.98, h - 1.4, 0.32), CYAN_LIGHT)
		end
	end

	-- Recessed gold-framed side panels
	for _, turn in { 90, -90, 180 } do
		local face = frame * CFrame.Angles(0, math.rad(turn), 0)
		block(ped, face, v3(0, midY, -c), v3(3.1, 2.0, 0.1), GOLD)
		block(ped, face, v3(0, midY, -c - 0.04), v3(2.6, 1.5, 0.1), CYAN_DARK)
	end

	-- Angled front dual-boost console (2x Luck green + 2x Cash gold screens!)
	local console = VoxelKit.At(frame, v3(0, FLOOR + 1.55, -3.45), 0, -22)
	block(ped, console, v3(0, 0, 0.08), v3(3.8, 2.0, 0.6), GOLD)
	block(ped, console, Vector3.zero, v3(3.48, 1.74, 0.82), DARK)
	block(ped, console, v3(-0.82, 0.24, -0.40), v3(1.38, 0.78, 0.12), GREEN_LIGHT)
	block(ped, console, v3(0.82, 0.24, -0.40), v3(1.38, 0.78, 0.12), YELLOW_LIGHT)
	for i = 1, 3 do
		local col = if i == 1 then GREEN_LIGHT elseif i == 2 then CYAN_LIGHT else YELLOW_LIGHT
		block(ped, console, v3((i - 2) * 0.95, -0.48, -0.40), v3(0.58, 0.24, 0.12), col)
	end
end

local function buildWingedTower(tower: Instance, frame: CFrame)
	local h = SHAFT_TOP - PED_TOP
	local midY = PED_TOP + h * 0.5

	-- Core obelisk shaft with gold corner trims & vertical neon energy conduits
	block(tower, frame, v3(0, midY, 0), v3(SHAFT_W, h, SHAFT_W), DARK)
	local sc = SHAFT_W * 0.5
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			block(tower, frame, v3(sx * sc, midY, sz * sc), v3(0.82, h, 0.82), GOLD)
			block(tower, frame, v3(sx * sc, midY, sz * sc), v3(0.28, h - 1.2, 0.90), CYAN_LIGHT)
			block(tower, frame, v3(sx * sc, midY, sz * sc), v3(0.90, h - 1.2, 0.28), CYAN_LIGHT)
		end
	end

	-- Horizontal gold collar bands dividing the tower into 3 tiers
	for _, bandY in { PED_TOP + 2.5, PED_TOP + 5.2 } do
		block(tower, frame, v3(0, bandY, 0), v3(SHAFT_W + 0.55, 0.44, SHAFT_W + 0.55), GOLD)
		block(tower, frame, v3(0, bandY, 0), v3(SHAFT_W + 0.70, 0.18, SHAFT_W + 0.70), YELLOW_LIGHT)
	end

	-- 3 Pairs of Stepped Voxel Golden Booster Wings on Left & Right (iconic silhouette!)
	local wingSpecs = {
		{ Y = PED_TOP + 1.45, Span = 2.15, H = 1.05 },
		{ Y = PED_TOP + 4.05, Span = 2.75, H = 1.15 },
		{ Y = PED_TOP + 6.65, Span = 3.35, H = 1.25 },
	}
	for _, w in wingSpecs do
		for _, side in { -1, 1 } do
			local wx = side * (sc + w.Span * 0.5)
			block(tower, frame, v3(wx, w.Y, 0), v3(w.Span, w.H, 1.35), GOLD)
			block(
				tower,
				frame,
				v3(wx + side * 0.35, w.Y + 0.32, 0),
				v3(w.Span * 0.7, 0.48, 1.1),
				GOLD_DARK
			)
			block(tower, frame, v3(wx, w.Y, 0), v3(w.Span - 0.3, 0.32, 1.46), CYAN_LIGHT)
		end
	end

	-- Front & back pixel-art Lightning Bolt (⚡) emblems
	for _, turn in { 0, 180 } do
		local face = frame * CFrame.Angles(0, math.rad(turn), 0)
		local boltSpot = VoxelKit.At(face, v3(0, midY + 0.15, -(sc + 0.14)))
		VoxelKit.Sprite(tower, boltSpot, BOLT, 0.42, 0.22, { ["#"] = GOLD_DARK }, 0.06)
		VoxelKit.Sprite(tower, boltSpot, BOLT, 0.42, 0.30, { ["#"] = YELLOW_LIGHT })
	end
end

local function buildCrownAndClaws(crown: Instance, frame: CFrame)
	-- Stepped striped booth-style temple cornice
	block(crown, frame, v3(0, SHAFT_TOP + 0.22, 0), v3(4.9, 0.44, 4.9), DARK)
	block(crown, frame, v3(0, SHAFT_TOP + 0.68, 0), v3(5.6, 0.48, 5.6), GOLD)
	local steps = { 5.0, 4.0, 3.0 }
	for idx, w in steps do
		local y = SHAFT_TOP + 0.92 + (idx - 0.5) * 0.36
		local col = if idx % 2 == 1 then CYAN else WHITE
		block(crown, frame, v3(0, y, 0), v3(w, 0.36, w), col)
	end
	block(crown, frame, v3(0, CROWN_TOP + 0.14, 0), v3(3.4, 0.28, 3.4), CYAN_LIGHT)

	-- 4 Angled Voxel Golden Energy Claws cradling the floating ApexCrystal
	for i = 0, 3 do
		local turn = frame * CFrame.Angles(0, math.rad(45 + i * 90), 0)
		local low = VoxelKit.At(turn, v3(0, CROWN_TOP + 1.4, -2.15), 0, 18)
		block(crown, low, Vector3.zero, v3(0.78, 2.6, 0.78), GOLD)
		block(crown, low, Vector3.zero, v3(0.32, 2.1, 0.86), CYAN_LIGHT)
		local tip = VoxelKit.At(turn, v3(0, CROWN_TOP + 3.45, -2.05), 0, -24)
		block(crown, tip, Vector3.zero, v3(0.64, 1.9, 0.64), GOLD)
		block(crown, tip, v3(0, 0.92, 0), v3(0.52, 0.52, 0.52), YELLOW_LIGHT)
	end
end

local ServerBoostVoxelTotem = {}

-- `frame`: floor of the station, front = local -Z facing the center of the plaza
function ServerBoostVoxelTotem.Build(parent: Instance, frame: CFrame)
	local station = PlazaParts.NewStation(parent, STATION, frame)
	PlazaParts.AddPrompt(station, frame, {
		Name = "BoostTotemPrompt",
		Action = "Boost the Server!",
		Object = "2x Server Luck & 2x Server Cash (+15m)",
		Spot = v3(0, 4.0, -4.2),
	})
	PlazaParts.BuildBase(station, frame, BASE_RADIUS, { GOLD, DARK, WHITE, CYAN })

	-- Direct child "TotemBase" (bottom at Y = 0) required by LobbyConversionController shockwave
	local totemBase =
		PlazaParts.AddHull(station, frame, v3(0, 0.7, 0), v3(PED_W + 0.8, 1.4, PED_W + 0.8))
	totemBase.Name = "TotemBase"
	PlazaParts.AddHull(station, frame, v3(0, 8.2, 0), v3(PED_W + 0.4, 13.6, PED_W + 0.4))

	buildPedestal(VoxelKit.Group(station, "Pedestal", frame), frame)
	buildWingedTower(VoxelKit.Group(station, "Tower", frame), frame)
	buildCrownAndClaws(VoxelKit.Group(station, "Crown", frame), frame)

	-- Direct children "ApexCrystal" & "ApexCrystalInner" animated at 60 FPS by LobbyConversionController
	local crystal =
		block(station, frame, v3(0, CRYSTAL_Y, 0), v3(2.45, 2.45, 2.45), CYAN_LIGHT, "ApexCrystal")
	crystal.CFrame = crystal.CFrame * CFrame.Angles(math.rad(45), 0, math.rad(45))
	crystal.CastShadow = false

	local inner = block(
		station,
		frame,
		v3(0, CRYSTAL_Y, 0),
		v3(1.45, 3.7, 1.45),
		YELLOW_LIGHT,
		"ApexCrystalInner"
	)
	inner.CastShadow = false

	CollectionService:AddTag(station, STATION)
end

return table.freeze(ServerBoostVoxelTotem)
