--!strict
-- M19-24: the big icon floating over each booth's roof and the stepped circle on the ground in front
-- of the counter. The icon moves on the client (BoothVisualsController).

local VoxelKit = require(script.Parent:WaitForChild("VoxelKit") :: ModuleScript)
local BoothShell = require(script.Parent:WaitForChild("BoothShell") :: ModuleScript)

type Paint = VoxelKit.Paint
type Theme = BoothShell.Theme

local v3 = Vector3.new
local block = VoxelKit.Block
local NEON = Enum.Material.Neon

local BRIGHT_YELLOW = VoxelKit.Paint("FFD83C", NEON)
local ORANGE = VoxelKit.Paint("FF9A1E")
local CLOCK_FACE = VoxelKit.Paint("E4F8FF")
local CLOCK_INK = VoxelKit.Paint("1E3C8C")

-- Studs above the station's floor; bobs clear of the roof's edge
local ICON_CENTER = v3(0, 17.3, -2.4)
local PAD_CENTER = v3(0, 0, -9.6)
local PAD_RADIUS = 4.5
-- The paving under the pads ends at 0.22
local PAD_BOTTOM = 0.02
local PAD_TOP = 0.3
local PAD_LAYER = 0.035

local STAR = {
	"..#..",
	"#####",
	".###.",
	".#.#.",
}
local PAW = {
	"..#.#..",
	"..#.#..",
	"#.....#",
	"#.###.#",
	".#####.",
	".#####.",
}
local BOLT = {
	"....#####",
	"...#####.",
	"..#####..",
	".#######.",
	"...####..",
	"..####...",
	"..###....",
	".###.....",
	".##......",
}
local CLOVER = {
	".##.##.",
	"###.###",
	"###.###",
	"...O...",
	"###.###",
	"###.###",
	".##.##.",
	"...#...",
	"..##...",
}
local CLOCK_HANDS = {
	"...#...",
	"...#...",
	"...#...",
	"...####",
	".......",
	".......",
	".......",
}

local BoothIcons = {}

local function addGlitter(icon: Instance, frame: CFrame, paint: Paint)
	local spots = { v3(-2.5, 1, 0.3), v3(2.4, 1.5, -0.4), v3(2.6, -0.8, 0.5), v3(-2.2, -1.3, -0.3) }
	for index, spot in spots do
		local size = if index % 2 == 0 then 0.35 else 0.25
		block(icon, frame, spot, v3(size, size, size), paint, "Glitter")
	end
end

local function buildEgg(icon: Instance, frame: CFrame, theme: Theme)
	-- From the bottom up
	local radii = { 0.85, 1.25, 1.45, 1.45, 1.25, 0.95, 0.55 }
	local layer = 0.5
	for index, radius in radii do
		local y = (index - 0.5 - #radii / 2) * layer
		block(icon, frame, v3(0, y, 0), v3(radius * 2, layer, radius * 1.2), theme.Primary)
		block(icon, frame, v3(0, y, 0), v3(radius * 1.2, layer, radius * 2), theme.Primary)
	end
	for _, turn in { 0, 180 } do
		local face = frame * CFrame.Angles(0, math.rad(turn), 0)
		local star = VoxelKit.At(face, v3(0, -0.1, -1.4))
		VoxelKit.Sprite(icon, star, STAR, 0.32, 0.3, { ["#"] = theme.Gold })
	end
	for _, side in { -1, 1 } do
		block(icon, frame, v3(side * 1.45, 0.1, 0), v3(0.2, 0.6, 0.6), theme.Gold)
	end
	addGlitter(icon, frame, BRIGHT_YELLOW)
end

local function buildClock(icon: Instance, frame: CFrame, theme: Theme)
	local dial = VoxelKit.At(frame, Vector3.zero, 0, -90)
	VoxelKit.Disc(icon, dial, 1.95, -0.4, 0.8, theme.Gold)
	VoxelKit.Disc(icon, dial, 1.55, -0.45, 0.9, CLOCK_FACE)
	for index = 0, 3 do
		local tick = VoxelKit.At(frame, Vector3.zero, index * 90)
		block(icon, tick, v3(0, 1.25, -0.46), v3(0.18, 0.35, 0.1), CLOCK_INK)
	end
	-- Both point at twelve; the client turns them around the icon's pivot
	local minute =
		block(icon, frame, v3(0, 0.5, -0.56), v3(0.22, 1.25, 0.12), CLOCK_INK, "MinuteHand")
	minute:AddTag("RestockClockHand")
	local hour = block(icon, frame, v3(0, 0.35, -0.52), v3(0.3, 0.85, 0.12), CLOCK_INK, "HourHand")
	hour:AddTag("RestockClockHand")
	block(icon, frame, v3(0, 0, -0.56), v3(0.4, 0.4, 0.2), theme.Gold)
	addGlitter(icon, frame, theme.Neon)
end

local function buildBolt(icon: Instance, frame: CFrame, _theme: Theme)
	VoxelKit.Sprite(icon, frame, BOLT, 0.4, 0.7, { ["#"] = ORANGE }, 0.1)
	VoxelKit.Sprite(icon, frame, BOLT, 0.4, 0.86, { ["#"] = BRIGHT_YELLOW })
	addGlitter(icon, frame, BRIGHT_YELLOW)
end

local function buildClover(icon: Instance, frame: CFrame, theme: Theme)
	VoxelKit.Sprite(icon, frame, CLOVER, 0.42, 0.7, { ["#"] = theme.Gold, O = theme.Neon })
	addGlitter(icon, frame, BRIGHT_YELLOW)
end

type Icon = {
	Build: (Instance, CFrame, Theme) -> (),
	Pad: { string },
	PadUnit: number,
	Spins: boolean,
}

local ICONS: { [string]: Icon } = {
	INDEX = { Build = buildEgg, Pad = PAW, PadUnit = 0.6, Spins = true },
	-- A clock has to be readable, so it only floats
	RESTOCK = { Build = buildClock, Pad = CLOCK_HANDS, PadUnit = 0.5, Spins = false },
	GEAR = { Build = buildBolt, Pad = BOLT, PadUnit = 0.42, Spins = true },
	LEGS = { Build = buildClover, Pad = CLOVER, PadUnit = 0.52, Spins = true },
}

function BoothIcons.BuildRooftop(booth: Instance, id: string, frame: CFrame, theme: Theme)
	local icon = ICONS[id]
	local center = VoxelKit.At(frame, ICON_CENTER)
	local model = VoxelKit.Group(booth, "RooftopIcon", center)
	icon.Build(model, center, theme)
	model:AddTag("VoxelHeroFloat")
	if icon.Spins then
		model:AddTag("VoxelSlowSpin")
	end
end

-- `core` is the middle of the circle, `mark` the drawing on it
function BoothIcons.BuildFloorPad(
	booth: Instance,
	id: string,
	frame: CFrame,
	theme: Theme,
	core: Paint,
	mark: Paint
)
	local icon = ICONS[id]
	local center = VoxelKit.At(frame, PAD_CENTER)
	local model = VoxelKit.Group(booth, "FloorPad", center)
	local top = PAD_TOP
	for index, ring in { theme.Trim, theme.White, theme.Gold, core } do
		VoxelKit.Disc(
			model,
			center,
			PAD_RADIUS - (index - 1) * 0.55,
			PAD_BOTTOM,
			top - PAD_BOTTOM,
			ring
		)
		top += PAD_LAYER
	end
	local flat = VoxelKit.At(center, v3(0, top - 0.05, 0), 0, 90)
	VoxelKit.Sprite(model, flat, icon.Pad, icon.PadUnit, 0.1, { ["#"] = mark, O = mark })
end

return table.freeze(BoothIcons)
