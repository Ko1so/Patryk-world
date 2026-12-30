--!strict
-- M19-24: what each shop shows on its counter and shelves. The middle of the counter stays free, so
-- the player at the prompt always sees into the shop.

local VoxelKit = require(script.Parent:WaitForChild("VoxelKit") :: ModuleScript)
local BoothShell = require(script.Parent:WaitForChild("BoothShell") :: ModuleScript)

type Paint = VoxelKit.Paint
type Theme = BoothShell.Theme

local v3 = Vector3.new
local block = VoxelKit.Block
local paint = VoxelKit.Paint
local NEON = Enum.Material.Neon

local COUNTER = BoothShell.CounterTop
local CABINET = BoothShell.CabinetTop
local LOW_SHELF = BoothShell.ShelfTops[1]
local HIGH_SHELF = BoothShell.ShelfTops[2]
local SHELF_Z = BoothShell.ShelfZ - 0.1
local COUNTER_Z = -3.4

local GLASS = paint("BFE4FF", Enum.Material.Glass, 0.86)
local BOTTLE_GLASS = paint("E6F8FF", Enum.Material.Glass, 0.7)
local PAPER = paint("FFF6DC", NEON)
local INK = paint("B06E5A")
local CORK = paint("8C5630")
local WOODEN_BROWN = paint("7A4A2C")
local CARROT = paint("FF8A28")
local CARROT_DARK = paint("E06A14")
local LEAF = paint("2FA84A")
local LEAF_LIGHT = paint("58D060")
local RED = paint("E8324A")
local PINK = paint("FF9EC4")
local CREAM = paint("E8BE8E")
local COFFEE = paint("5A3420")
local STEAM = paint("FFFFFF", nil, 0.45)
local MINT_EGG = paint("5AD8C8")
local PINK_EGG = paint("F07AC8")
local BLUE_EGG = paint("BFE4FF")
local COSMIC = paint("7A46E0")
local COSMIC_LIGHT = paint("B48CFF", NEON)
local LUCK = paint("C24CFF", NEON)
local SHIELD = paint("38B0FF", NEON)
local BOOST = paint("3EE060", NEON)
local CABBAGE = paint("35D030", NEON)
local CABBAGE_LEAF = paint("1E9A34")
local VOLT = paint("FFE63C", NEON)

-- Goods on the shelves and the counter are built small and scaled up from their foot
local GOODS_SCALE = 1.28
local CANISTER_SCALE = 1.2
local SHOE_SCALE = 1.15
local TROPHY_SCALE = 1.1

local STAR = { "..#..", "#####", ".###.", ".#.#." }
local PAW = { ".#.#.", "#...#", ".###.", ".###." }

-- Builds one item standing at `position` and scales it
local function place(
	props: Instance,
	frame: CFrame,
	name: string,
	position: Vector3,
	scale: number,
	build: (Instance, CFrame) -> ()
)
	local spot = VoxelKit.At(frame, position)
	local item = VoxelKit.Group(props, name, spot)
	build(item, spot)
	item:ScaleTo(scale)
end

---------------------------------------------------------------------------------------------------
-- INDEX
---------------------------------------------------------------------------------------------------
local function buildVitrine(props: Instance, frame: CFrame, theme: Theme)
	local width, height, depth = 3.4, 1.7, 1.5
	block(props, frame, v3(0, 0.1, 0), v3(width + 0.2, 0.2, depth + 0.2), theme.Gold)
	block(props, frame, v3(0, 0.2 + height / 2, 0), v3(width, height, depth), GLASS)
	for _, side in { -1, 1 } do
		for _, z in { -1, 1 } do
			block(
				props,
				frame,
				v3(side * width / 2, 0.2 + height / 2, z * depth / 2),
				v3(0.14, height, 0.14),
				theme.Gold
			)
		end
		block(
			props,
			frame,
			v3(0, 0.2 + height, side * depth / 2),
			v3(width + 0.14, 0.16, 0.16),
			theme.Gold
		)
		block(
			props,
			frame,
			v3(side * width / 2, 0.2 + height, 0),
			v3(0.16, 0.16, depth),
			theme.Gold
		)
	end
	VoxelKit.SmallEgg(props, frame, v3(-1.1, 0.2, 0), 0.9, BLUE_EGG, PINK)
	VoxelKit.SmallEgg(props, frame, v3(0, 0.2, 0), 0.9, MINT_EGG, VOLT)
	VoxelKit.SmallEgg(props, frame, v3(1.1, 0.2, 0), 0.9, PINK_EGG, theme.Gold)
end

local function buildBook(props: Instance, frame: CFrame, theme: Theme)
	block(props, frame, v3(0, 0.25, 0), v3(1, 0.5, 0.7), theme.Gold)
	local open = VoxelKit.At(frame, v3(0, 1, 0), 0, 50)
	block(props, open, v3(0, 0, 0.1), v3(2.5, 1.5, 0.15), theme.Primary)
	for _, side in { -1, 1 } do
		block(props, open, v3(side * 0.58, 0, -0.03), v3(1.08, 1.3, 0.2), PAPER)
		block(props, open, v3(side * 0.58, 0.25, -0.1), v3(0.75, 0.13, 0.1), INK)
		block(props, open, v3(side * 0.58, -0.1, -0.1), v3(0.75, 0.13, 0.1), INK)
	end
end

local function buildTrophy(props: Instance, frame: CFrame, theme: Theme, top: { string }?)
	block(props, frame, v3(0, 0.2, 0), v3(1.1, 0.4, 0.8), WOODEN_BROWN)
	if top then
		block(props, frame, v3(0, 0.55, 0), v3(0.35, 0.4, 0.35), theme.Gold)
		local face = VoxelKit.At(frame, v3(0, 1.2, 0))
		VoxelKit.Sprite(props, face, top, 0.25, 0.4, { ["#"] = theme.Gold })
	else
		VoxelKit.SmallEgg(props, frame, v3(0, 0.4, 0), 0.95, theme.Gold)
	end
end

local function buildIndex(props: Instance, frame: CFrame, theme: Theme)
	buildVitrine(props, VoxelKit.At(frame, v3(-3.1, COUNTER, COUNTER_Z)), theme)
	place(props, frame, "Book", v3(3.3, COUNTER, COUNTER_Z), 1.15, function(item, spot)
		buildBook(item, spot, theme)
	end)
	local function trophy(x: number, y: number, top: { string }?)
		place(props, frame, "Trophy", v3(x, y, SHELF_Z), TROPHY_SCALE, function(item, spot)
			buildTrophy(item, spot, theme, top)
		end)
	end
	trophy(-3.6, LOW_SHELF, STAR)
	trophy(-1.6, LOW_SHELF, PAW)
	trophy(1.6, LOW_SHELF)
	trophy(3.6, LOW_SHELF)
	trophy(2.6, HIGH_SHELF)
	trophy(-2.6, HIGH_SHELF)
end

---------------------------------------------------------------------------------------------------
-- RESTOCK
---------------------------------------------------------------------------------------------------
local function buildBottle(props: Instance, frame: CFrame, liquid: Paint, label: Paint)
	block(props, frame, v3(0, 0.45, 0), v3(0.95, 0.9, 0.8), BOTTLE_GLASS)
	block(props, frame, v3(0, 0.4, 0), v3(0.72, 0.62, 0.6), liquid)
	block(props, frame, v3(0, 1.05, 0), v3(0.42, 0.3, 0.42), BOTTLE_GLASS)
	block(props, frame, v3(0, 1.3, 0), v3(0.36, 0.26, 0.36), CORK)
	block(
		props,
		VoxelKit.At(frame, v3(0, 0.42, -0.42), 45),
		Vector3.zero,
		v3(0.34, 0.34, 0.1),
		label
	)
end

local function buildCrate(props: Instance, frame: CFrame, theme: Theme)
	block(props, frame, v3(0, 0.85, 0), v3(1.5, 1.5, 1.5), theme.White)
	block(props, frame, v3(0, 0.85, 0), v3(1.56, 0.4, 1.56), theme.Gold)
	for _, y in { 0.13, 1.57 } do
		block(props, frame, v3(0, y, 0), v3(1.7, 0.26, 1.7), theme.Primary)
	end
	block(props, frame, v3(0, 0.82, -0.82), v3(0.62, 0.62, 0.14), theme.Gold)
	block(props, frame, v3(0, 0.78, -0.88), v3(0.2, 0.32, 0.1), theme.Dark)
end

local function buildEspresso(props: Instance, frame: CFrame)
	block(props, frame, v3(0, 0.07, 0), v3(1.4, 0.14, 1.4), CREAM)
	block(props, frame, v3(0, 0.55, 0), v3(0.95, 0.85, 0.95), CREAM)
	block(props, frame, v3(0, 0.96, 0), v3(0.75, 0.08, 0.75), COFFEE)
	block(props, frame, v3(0.62, 0.55, 0), v3(0.35, 0.45, 0.2), CREAM)
	local above = VoxelKit.At(frame, v3(0, 1.5, 0))
	local steam = VoxelKit.Group(props, "Steam", above)
	block(steam, above, v3(-0.15, -0.2, 0), v3(0.22, 0.22, 0.22), STEAM)
	block(steam, above, v3(0.12, 0.15, 0), v3(0.18, 0.18, 0.18), STEAM)
	block(steam, above, v3(-0.05, 0.5, 0), v3(0.14, 0.14, 0.14), STEAM)
	steam:AddTag("VoxelItemFloat")
end

local function buildRestock(props: Instance, frame: CFrame, theme: Theme)
	local function bottle(x: number, y: number, z: number, liquid: Paint, label: Paint)
		place(props, frame, "Potion", v3(x, y, z), GOODS_SCALE, function(item, spot)
			buildBottle(item, spot, liquid, label)
		end)
	end
	bottle(-3.8, LOW_SHELF, SHELF_Z, LUCK, theme.Gold)
	bottle(-1.6, LOW_SHELF, SHELF_Z, SHIELD, theme.White)
	bottle(1.6, LOW_SHELF, SHELF_Z, LUCK, theme.Gold)
	bottle(3.8, LOW_SHELF, SHELF_Z, BOOST, theme.Gold)
	bottle(-2.7, HIGH_SHELF, SHELF_Z, SHIELD, theme.White)
	bottle(2.7, HIGH_SHELF, SHELF_Z, BOOST, theme.Gold)
	bottle(-4, COUNTER, COUNTER_Z, SHIELD, theme.White)
	bottle(-2.55, COUNTER, COUNTER_Z, LUCK, theme.Gold)
	place(props, frame, "Espresso", v3(3.3, COUNTER, COUNTER_Z), GOODS_SCALE, buildEspresso)
	buildCrate(props, VoxelKit.At(frame, v3(7.8, 0.2, -3.4)), theme)
	buildCrate(props, VoxelKit.At(frame, v3(7.8, 0.2, -1.5)), theme)
	buildCrate(props, VoxelKit.At(frame, v3(7.8, 1.9, -2.4)), theme)
end

---------------------------------------------------------------------------------------------------
-- GEAR
---------------------------------------------------------------------------------------------------
local function buildCarrotBat(props: Instance, frame: CFrame)
	local bat = VoxelKit.At(frame, v3(-2.3, 7.4, 2.75), -50)
	-- Along the bat: the leaves are the grip, the thick end hits
	block(props, bat, v3(0, 2.55, 0), v3(1.1, 0.5, 0.7), CARROT)
	block(props, bat, v3(0, 1.45, 0), v3(1.5, 1.8, 0.9), CARROT)
	block(props, bat, v3(0, 0.15, 0), v3(1.2, 0.9, 0.8), CARROT)
	block(props, bat, v3(0, -0.6, 0), v3(0.85, 0.7, 0.65), CARROT)
	for _, mark in { v3(-0.35, 2, -0.42), v3(0.3, 1.3, -0.42), v3(-0.2, 0.5, -0.38) } do
		block(props, bat, mark, v3(0.8, 0.14, 0.12), CARROT_DARK)
	end
	block(props, bat, v3(0, -1.4, 0), v3(0.42, 1, 0.42), WOODEN_BROWN)
	block(props, bat, v3(0, -2.2, 0), v3(0.5, 0.8, 0.5), LEAF)
	block(props, bat, v3(-0.4, -2.35, 0), v3(0.45, 0.6, 0.4), LEAF_LIGHT)
	block(props, bat, v3(0.4, -2.35, 0), v3(0.45, 0.6, 0.4), LEAF_LIGHT)
end

local function buildCabbage(props: Instance, frame: CFrame, theme: Theme)
	block(props, frame, v3(0, 0.15, 0), v3(1.8, 0.3, 1.2), theme.Dark)
	block(props, frame, v3(0, 0.36, 0), v3(1.5, 0.12, 1), theme.Neon)
	local center = VoxelKit.At(frame, v3(0, 1.35, 0))
	local cabbage = VoxelKit.Group(props, "StickyCabbage", center)
	block(cabbage, center, Vector3.zero, v3(1.5, 0.95, 0.95), CABBAGE)
	block(cabbage, center, Vector3.zero, v3(0.95, 1.4, 0.95), CABBAGE)
	block(cabbage, center, Vector3.zero, v3(0.95, 0.95, 1.4), CABBAGE)
	block(cabbage, center, v3(-0.45, -0.2, -0.45), v3(0.55, 0.75, 0.5), CABBAGE_LEAF)
	block(cabbage, center, v3(0.45, -0.2, -0.45), v3(0.55, 0.75, 0.5), CABBAGE_LEAF)
	cabbage:AddTag("VoxelItemFloat")
end

local function buildCanister(props: Instance, frame: CFrame, theme: Theme, bands: { Paint }?)
	block(props, frame, v3(0, 0.12, 0), v3(0.95, 0.24, 0.95), theme.Dark)
	block(props, frame, v3(0, 1.4, 0), v3(0.95, 0.24, 0.95), theme.Dark)
	for index = 1, 3 do
		local band = block(
			props,
			frame,
			v3(0, 0.24 + (index - 0.5) * 0.35, 0),
			v3(0.78, 0.35, 0.78),
			if bands
				then bands[index]
				else { Color = Color3.fromHSV(index / 3 - 0.2, 0.7, 1), Material = NEON }
		)
		if not bands then
			-- Where on the colour wheel this band starts
			band:SetAttribute("Phase", index / 3 - 0.2)
			band:AddTag("RainbowVoxelCore")
		end
	end
end

local function buildReel(props: Instance, frame: CFrame, theme: Theme)
	for _, x in { -0.45, 0.45 } do
		block(props, frame, v3(x, 0.6, 0), v3(0.2, 1.2, 0.75), theme.Gold)
		block(props, frame, v3(x, 0.6, 0), v3(0.2, 0.75, 1.2), theme.Gold)
	end
	block(props, frame, v3(0, 0.6, 0), v3(0.8, 0.8, 0.8), VOLT)
end

local function buildGear(props: Instance, frame: CFrame, theme: Theme)
	local candy = { RED, theme.White, RED }
	local gold = { theme.Gold, VOLT, theme.Gold }
	local function canister(x: number, y: number, z: number, bands: { Paint }?)
		place(props, frame, "Canister", v3(x, y, z), CANISTER_SCALE, function(item, spot)
			buildCanister(item, spot, theme, bands)
		end)
	end
	buildCarrotBat(props, frame)
	buildCabbage(props, VoxelKit.At(frame, v3(-0.75, CABINET, 2)), theme)
	canister(1.8, LOW_SHELF, SHELF_Z)
	canister(3.4, LOW_SHELF, SHELF_Z, gold)
	canister(1.8, HIGH_SHELF, SHELF_Z, candy)
	canister(3.4, HIGH_SHELF, SHELF_Z)
	canister(-4.1, COUNTER, COUNTER_Z)
	canister(-2.7, COUNTER, COUNTER_Z, candy)
	canister(2.7, COUNTER, COUNTER_Z)
	place(
		props,
		frame,
		"TrailReel",
		v3(4.2, COUNTER, COUNTER_Z),
		CANISTER_SCALE,
		function(item, spot)
			buildReel(item, spot, theme)
		end
	)
end

---------------------------------------------------------------------------------------------------
-- LEGS: shoes point left, so their shape is easy to read
---------------------------------------------------------------------------------------------------
local function buildBunnyPaw(props: Instance, frame: CFrame, body: Paint, sole: Paint, ear: Paint)
	block(props, frame, v3(0, 0.12, 0), v3(1.5, 0.24, 0.95), sole)
	block(props, frame, v3(-0.05, 0.45, 0), v3(1.35, 0.45, 0.9), body)
	block(props, frame, v3(0.25, 0.85, 0), v3(0.8, 0.45, 0.8), body)
	for _, z in { -0.2, 0.2 } do
		block(props, frame, v3(0.3, 1.32, z), v3(0.3, 0.6, 0.22), body)
		block(props, frame, v3(0.14, 1.32, z), v3(0.06, 0.4, 0.12), ear)
	end
end

local function buildLuckBoot(props: Instance, frame: CFrame, theme: Theme)
	block(props, frame, v3(0, 0.12, 0), v3(1.45, 0.24, 0.9), theme.Dark)
	block(props, frame, v3(0, 0.45, 0), v3(1.35, 0.45, 0.8), LEAF)
	block(props, frame, v3(0.3, 1, 0), v3(0.75, 0.9, 0.78), LEAF)
	block(props, frame, v3(0.3, 1.45, 0), v3(0.87, 0.2, 0.88), LEAF_LIGHT)
	block(props, frame, v3(0.3, 0.95, -0.41), v3(0.45, 0.17, 0.08), theme.Gold)
	block(props, frame, v3(0.3, 0.95, -0.41), v3(0.17, 0.45, 0.08), theme.Gold)
end

local function buildVoltRunner(props: Instance, frame: CFrame, theme: Theme)
	block(props, frame, v3(0, 0.14, 0), v3(1.6, 0.28, 0.9), theme.White)
	block(props, frame, v3(-0.05, 0.48, 0), v3(1.4, 0.42, 0.8), VOLT)
	block(props, frame, v3(0.35, 0.85, 0), v3(0.7, 0.4, 0.75), VOLT)
	block(props, frame, v3(-0.05, 0.55, -0.4), v3(0.6, 0.15, 0.1), theme.Dark)
end

local function buildLegs(props: Instance, frame: CFrame, theme: Theme)
	local function shoe(name: string, x: number, y: number, build: (Instance, CFrame) -> ())
		place(props, frame, name, v3(x, y, SHELF_Z), SHOE_SCALE, build)
	end
	local function boot(item: Instance, spot: CFrame)
		buildLuckBoot(item, spot, theme)
	end
	for _, x in { -3.7, -1.6 } do
		shoe("BunnyPaw", x, LOW_SHELF, function(item, spot)
			buildBunnyPaw(item, spot, theme.White, PINK, PINK)
		end)
		shoe("EmeraldLuckBoot", x, HIGH_SHELF, boot)
	end
	for _, x in { 1.6, 3.7 } do
		shoe("VoltLuckRunner", x, LOW_SHELF, function(item, spot)
			buildVoltRunner(item, spot, theme)
		end)
		shoe("EmeraldLuckBoot", x, HIGH_SHELF, boot)
	end

	local stand = VoxelKit.At(frame, v3(3.3, COUNTER, COUNTER_Z))
	block(props, stand, v3(0, 0.12, 0), v3(1.9, 0.24, 1.5), theme.Gold)
	block(props, stand, v3(0, 0.29, 0), v3(1.6, 0.12, 1.2), theme.Neon)
	local pivot = VoxelKit.At(stand, v3(0, 0.6, 0))
	local cosmic = VoxelKit.Group(props, "CosmicBunnySneaker", pivot)
	buildBunnyPaw(cosmic, pivot, COSMIC, COSMIC_LIGHT, PINK)
	for _, side in { -1, 1 } do
		block(cosmic, pivot, v3(-0.25, 0.5, side * 0.46), v3(0.3, 0.3, 0.08), VOLT)
	end
	cosmic:ScaleTo(GOODS_SCALE)
	cosmic:AddTag("VoxelSlowSpin")
end

return table.freeze({
	INDEX = buildIndex,
	RESTOCK = buildRestock,
	GEAR = buildGear,
	LEGS = buildLegs,
} :: { [string]: (Instance, CFrame, Theme) -> () })
