--!strict
-- M19-25: the FREE GIFTS chest in the style of the shop booths. The lid stands open, so everyone sees
-- the gifts inside, and one gift floats above it (BoothVisualsController).

local VoxelKit = require(script.Parent:WaitForChild("VoxelKit") :: ModuleScript)
local PlazaParts = require(script.Parent:WaitForChild("PlazaParts") :: ModuleScript)

type Paint = VoxelKit.Paint

local v3 = Vector3.new
local block = VoxelKit.Block
local paint = VoxelKit.Paint
local NEON = Enum.Material.Neon

local STATION = "FreeRewardsChest"
local TAG = "PlaytimeGiftChest"

local RED = paint("F0435C")
local RED_DARK = paint("C22A48")
local WHITE = paint("FFFAF6")
local GOLD = paint("FFD24C")
local DARK = paint("23283C")
local GREEN = paint("3CD868")
local GREEN_LIGHT = paint("4CFF7C", NEON)
local COINS = paint("FFDC46", NEON)
local COIN = paint("FFBE28")
local BLUE = paint("28A0FF")
local PURPLE = paint("9E64FF")
local MINT = paint("5AD8C8")
local PINK = paint("FF9EC4")

local BASE_RADIUS = 5.8
local FLOOR = PlazaParts.BaseTop
local WIDTH = 6.4
local DEPTH = 4.2
local RIM_TOP = FLOOR + 3.4
local LID_OPEN = 66 -- degrees
local FLOAT_CENTER = v3(0, 10.6, 0)

local STAR = {
	"..#..",
	"#####",
	".###.",
	".#.#.",
}

-- A wrapped gift standing on `position`
local function buildGift(
	parent: Instance,
	frame: CFrame,
	position: Vector3,
	width: number,
	wrap: Paint,
	ribbon: Paint
)
	local spot = VoxelKit.At(frame, position)
	local height = width * 0.85
	local band = width * 0.24
	block(parent, spot, v3(0, height * 0.4, 0), v3(width, height * 0.8, width), wrap)
	block(
		parent,
		spot,
		v3(0, height * 0.88, 0),
		v3(width * 1.12, height * 0.24, width * 1.12),
		wrap
	)
	block(parent, spot, v3(0, height * 0.51, 0), v3(band, height * 1.04, width * 1.16), ribbon)
	block(parent, spot, v3(0, height * 0.51, 0), v3(width * 1.16, height * 1.04, band), ribbon)
	for _, side in { -1, 1 } do
		local loop = v3(side * width * 0.23, height * 1.14, 0)
		block(parent, spot, loop, v3(width * 0.3, width * 0.24, band), ribbon)
	end
end

local function buildPanel(body: Instance, face: CFrame, x: number, z: number, width: number)
	block(body, face, v3(x, FLOOR + 1.65, -z), v3(width, 1.6, 0.1), GOLD)
	block(body, face, v3(x, FLOOR + 1.65, -z - 0.05), v3(width - 0.4, 0.8, 0.1), RED_DARK)
	block(body, face, v3(x, FLOOR + 1.65, -z - 0.05), v3(width - 0.8, 1.2, 0.1), RED_DARK)
end

local function buildBody(body: Instance, frame: CFrame)
	local halfWidth, halfDepth = WIDTH / 2, DEPTH / 2
	block(body, frame, v3(0, FLOOR + 1.6, 0), v3(WIDTH - 0.4, 2.8, DEPTH - 0.4), RED)
	block(body, frame, v3(0, FLOOR + 0.4, 0), v3(WIDTH, 0.4, DEPTH), WHITE)
	block(body, frame, v3(0, RIM_TOP - 0.25, 0), v3(WIDTH + 0.1, 0.5, DEPTH + 0.1), GOLD)
	for _, x in { -halfWidth, halfWidth } do
		for _, z in { -halfDepth, halfDepth } do
			block(body, frame, v3(x, FLOOR + 0.3, z), v3(1.3, 0.6, 1.3), GOLD)
			block(body, frame, v3(x, FLOOR + 1.7, z), v3(0.9, 2.4, 0.9), WHITE)
			block(body, frame, v3(x, FLOOR + 1.7, z), v3(0.96, 1.5, 0.35), GREEN_LIGHT)
			block(body, frame, v3(x, FLOOR + 1.7, z), v3(0.35, 1.5, 0.96), GREEN_LIGHT)
			block(body, frame, v3(x, RIM_TOP - 0.25, z), v3(1.2, 0.7, 1.2), GOLD)
		end
	end
	for _, turn in { 0, 180 } do
		local face = frame * CFrame.Angles(0, math.rad(turn), 0)
		for _, side in { -1, 1 } do
			buildPanel(body, face, side * 1.7, halfDepth - 0.18, 1.7)
		end
	end
	for _, turn in { 90, -90 } do
		local face = frame * CFrame.Angles(0, math.rad(turn), 0)
		buildPanel(body, face, 0, halfWidth - 0.18, 2.5)
	end

	-- The lock
	local front = -halfDepth
	block(body, frame, v3(0, FLOOR + 2.3, front), v3(1.5, 1.9, 0.5), GOLD)
	block(body, frame, v3(0, FLOOR + 2.3, front), v3(1.9, 1.3, 0.5), GOLD)
	block(body, frame, v3(0, FLOOR + 2.3, front - 0.1), v3(1.1, 1.1, 0.5), DARK)
	local gem = VoxelKit.At(frame, v3(0, FLOOR + 2.3, front - 0.2), 45)
	block(body, gem, Vector3.zero, v3(0.65, 0.65, 0.5), GREEN_LIGHT)
end

-- Built closed around its hinge, then tilted. Stepped and striped like the roofs of the booths.
local function buildLid(lid: Instance, frame: CFrame)
	local hinge = VoxelKit.At(frame, v3(0, RIM_TOP, DEPTH / 2), 0, LID_OPEN)
	local middle = -DEPTH / 2
	block(lid, hinge, v3(0, 0.25, middle), v3(WIDTH + 0.1, 0.5, DEPTH + 0.1), GOLD)
	for index, depth in { 3.9, 3.4, 2.5, 1.4 } do
		local y = 0.5 + (index - 0.5) * 0.4
		block(lid, hinge, v3(0, y, middle), v3(WIDTH - 0.4, 0.4, depth), RED)
		for _, x in { -1.45, 1.45 } do
			block(lid, hinge, v3(x, y + 0.03, middle), v3(0.9, 0.4, depth + 0.08), WHITE)
		end
		for _, x in { -WIDTH / 2 + 0.25, WIDTH / 2 - 0.25 } do
			block(lid, hinge, v3(x, y + 0.06, middle), v3(0.6, 0.4, depth + 0.16), GOLD)
		end
	end
	block(lid, hinge, v3(0, 0.15, -DEPTH - 0.1), v3(1.3, 1, 0.4), GOLD)
	-- The lining, seen from the front because the lid is open
	block(lid, hinge, v3(0, -0.02, middle), v3(WIDTH - 0.7, 0.1, DEPTH - 0.7), DARK)
	local star = VoxelKit.At(hinge, v3(0, -0.1, middle - 0.45), 0, -90)
	VoxelKit.Sprite(lid, star, STAR, 0.4, 0.14, { ["#"] = COINS })
end

local function buildTreasure(treasure: Instance, frame: CFrame)
	block(treasure, frame, v3(0, RIM_TOP, 0), v3(WIDTH - 0.8, 0.14, DEPTH - 0.8), COINS)
	local heap = RIM_TOP + 0.05
	local coins =
		{ v3(-0.7, 0.2, -1.2), v3(0.65, 0.15, -1.35), v3(2.5, 0.15, -1.1), v3(-2.5, 0.2, -1.25) }
	for index, spot in coins do
		local pile = VoxelKit.At(frame, spot + v3(0, heap, 0))
		VoxelKit.Disc(treasure, pile, 0.45, -0.2, 0.3 + index % 2 * 0.15, COIN)
	end
	buildGift(treasure, frame, v3(-1.8, heap, -0.3), 1.5, BLUE, WHITE)
	buildGift(treasure, frame, v3(1.8, heap, -0.3), 1.4, PURPLE, GOLD)
	VoxelKit.SmallEgg(treasure, frame, v3(0, heap, -0.3), 1.5, MINT, PINK)
end

local function buildFloatingGift(station: Instance, frame: CFrame)
	local center = VoxelKit.At(frame, FLOAT_CENTER)
	local gift = VoxelKit.Group(station, "FloatingGift", center)
	buildGift(gift, center, v3(0, -0.95, 0), 1.9, RED, GOLD)
	for index, spot in { v3(-1.9, 0.7, 0.2), v3(1.8, 1, -0.3), v3(1.9, -0.7, 0.3) } do
		local size = 0.24 + index % 2 * 0.1
		block(gift, center, spot, v3(size, size, size), COINS, "Glitter")
	end
	gift:AddTag("VoxelHeroFloat")
	gift:AddTag("VoxelSlowSpin")
end

local GiftChest = {}

-- `frame`: floor of the station, front = local -Z
function GiftChest.Build(parent: Instance, frame: CFrame)
	local station = PlazaParts.NewStation(parent, STATION, frame)
	PlazaParts.AddPrompt(station, frame, {
		Name = "PlaytimeChestPrompt",
		Action = "Open Playtime Gifts!",
		Object = "12 Free Timed Rewards (Eggs, Cash & Spins!)",
		Spot = v3(0, 3.6, -3.4),
	})
	PlazaParts.BuildBase(station, frame, BASE_RADIUS, { RED, WHITE, GOLD, GREEN })
	PlazaParts.AddHull(station, frame, v3(0, FLOOR + 2.4, 0.3), v3(WIDTH + 1, 4.8, DEPTH + 1.6))
	buildBody(VoxelKit.Group(station, "Body", frame), frame)
	buildLid(VoxelKit.Group(station, "Lid", frame), frame)
	buildTreasure(VoxelKit.Group(station, "Treasure", frame), frame)
	buildGift(station, frame, v3(-3.7, FLOOR, -2.7), 1.2, GREEN, WHITE)
	buildGift(station, frame, v3(3.6, FLOOR, -2.8), 1, BLUE, GOLD)
	buildFloatingGift(station, frame)
	station:AddTag(TAG)
end

return table.freeze(GiftChest)
