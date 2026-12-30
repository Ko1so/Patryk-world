--!strict
-- M19-24: the frame every shop booth shares: four pillars, a three-sided counter, the back wall with
-- its shelves, the stepped striped roof and the sign frame. Sizes in studs, positions as in VoxelKit.

local VoxelKit = require(script.Parent:WaitForChild("VoxelKit") :: ModuleScript)

type Paint = VoxelKit.Paint

export type Theme = {
	Primary: Paint,
	Trim: Paint, -- pillar collars, roof edge and sign frame
	Gable: Paint, -- the face under the roof edge
	Panel: Paint, -- counter panels and pillar feet
	Cabinet: Paint,
	Shelf: Paint,
	Wall: Paint,
	Neon: Paint,
	Gold: Paint,
	White: Paint,
	Dark: Paint,
	-- Nothing but the wall on the customer's left, for something big to hang there
	HasFreeWall: boolean?,
}

local v3 = Vector3.new
local block = VoxelKit.Block

local PILLAR_X = 5.7
local PILLAR_Z = 3.3
local COUNTER_TOP = 3.4
local EAVES_BOTTOM = 11.5
local ROOF_BOTTOM = 12.5
local ROOF_STEP = 0.4
local ROOF_HALF_WIDTHS = table.freeze({ 6.6, 5.7, 4.8, 3.9, 3 })

local BoothShell = {
	CounterTop = COUNTER_TOP,
	CabinetTop = 3.5,
	ShelfTops = table.freeze({ 5.8, 8 }),
	ShelfZ = 2.4,
	SignCenter = v3(0, 12.7, -4.74),
	SignSize = v3(6.4, 2, 0.2),
	StatusCenter = v3(0, 10.6, -4.5),
	-- Smooth, invisible boxes: nobody gets stuck on the voxel steps
	Hull = table.freeze({
		{ Center = v3(0, 5.75, 0), Size = v3(13.4, 11.5, 8.8) },
		{ Center = v3(0, 12.4, 0), Size = v3(14, 1.8, 9) },
		{ Center = v3(0, 14, 0), Size = v3(9.6, 1.8, 8.8) },
	}),
}

local function buildPillar(shell: Instance, frame: CFrame, theme: Theme, x: number, z: number)
	local function piece(
		bottom: number,
		height: number,
		width: number,
		paint: Paint,
		depth: number?
	)
		return block(
			shell,
			frame,
			v3(x, bottom + height / 2, z),
			v3(width, height, depth or width),
			paint
		)
	end
	local isFront = z < 0
	piece(0, 0.5, 2, theme.Gold)
	piece(0.5, 1.8, 1.6, theme.White)
	piece(2.3, 0.4, 1.8, theme.Trim)
	piece(2.7, 7.8, 1.3, theme.Primary).CanCollide = true
	piece(3.7, 4.6, 0.4, theme.Neon, 1.36)
	piece(9.3, 0.5, 1.7, theme.Trim)
	piece(10.5, 1, 1.9, theme.Gold)
	if isFront then
		piece(9.8, 0.7, 1.4, theme.White)
		piece(3.7, 4.6, 1.36, theme.Neon, 0.4)
		piece(0.95, 0.9, 1, theme.Panel, 1.66)
		piece(0.95, 0.9, 1.66, theme.Panel, 1)
		piece(11, 0.5, 2.2, theme.Gold)
	end
end

local function buildCounter(shell: Instance, frame: CFrame, theme: Theme)
	block(shell, frame, v3(0, 0.25, 0), v3(12.6, 0.5, 7.8), theme.Dark).CanCollide = true
	block(shell, frame, v3(0, 1.7, -3.3), v3(9.8, 2.4, 1.4), theme.Primary).CanCollide = true
	block(shell, frame, v3(0, 3.15, -3.3), v3(9.9, 0.5, 2), theme.White)
	for _, x in { -3.2, 0, 3.2 } do
		block(shell, frame, v3(x, 1.75, -4), v3(2.3, 1.9, 0.1), theme.Gold)
		block(shell, frame, v3(x, 1.75, -4.04), v3(1.9, 1.1, 0.1), theme.Panel)
		block(shell, frame, v3(x, 1.75, -4.04), v3(1.5, 1.5, 0.1), theme.Panel)
	end
	for _, x in { -1.6, 1.6 } do
		block(shell, frame, v3(x, 0.25, -4.05), v3(1, 0.5, 0.7), theme.Gold)
		block(shell, frame, v3(x, 1.7, -4.05), v3(0.7, 2.5, 0.4), theme.Gold)
		block(shell, frame, v3(x, 3.17, -3.3), v3(1, 0.62, 2.12), theme.Gold)
	end
	for _, side in { -1, 1 } do
		block(shell, frame, v3(side * 5.8, 1.7, 0), v3(1.2, 2.4, 5), theme.Primary)
		block(shell, frame, v3(side * 5.8, 3.15, 0), v3(1.8, 0.5, 5), theme.White)
		block(shell, frame, v3(side * 6.4, 1.75, 0), v3(0.1, 1.9, 3.8), theme.Gold)
		block(shell, frame, v3(side * 6.44, 1.75, 0), v3(0.1, 1.3, 3.2), theme.Panel)
	end
end

local function buildBack(shell: Instance, frame: CFrame, theme: Theme)
	block(shell, frame, v3(0, 6, 3.35), v3(10, 11, 0.5), theme.Wall).CanCollide = true
	block(shell, frame, v3(0, 6, 3.7), v3(10, 11, 0.3), theme.Primary)
	block(shell, frame, v3(0, 1.8, 2.4), v3(10, 2.6, 1.4), theme.Cabinet)
	block(shell, frame, v3(0, 3.3, 2.3), v3(10.1, 0.4, 1.7), theme.Shelf)
	for _, side in { -1, 1 } do
		for _, top in if side < 0 and theme.HasFreeWall then {} else BoothShell.ShelfTops do
			local center = v3(side * 2.6, top - 0.15, BoothShell.ShelfZ)
			block(shell, frame, center, v3(4.5, 0.3, 1.5), theme.Shelf)
		end
	end
end

local function buildRoof(shell: Instance, frame: CFrame, theme: Theme)
	block(shell, frame, v3(0, EAVES_BOTTOM + 0.2, 0), v3(13.4, 0.4, 8.5), theme.Dark)
	block(shell, frame, v3(0, 12.2, 0), v3(14, 0.6, 9), theme.Gold).CanCollide = true
	for index, half in ROOF_HALF_WIDTHS do
		local bottom = ROOF_BOTTOM + (index - 1) * ROOF_STEP
		local middle = bottom + ROOF_STEP / 2
		block(shell, frame, v3(0, middle, 0), v3(half * 2, ROOF_STEP, 7.8), theme.Primary)
		for _, z in { -1.9, 1.9 } do
			block(
				shell,
				frame,
				v3(0, middle + 0.03, z),
				v3(half * 2 + 0.08, ROOF_STEP, 1.5),
				theme.White
			)
		end
		-- The edge stands one step above the roof; the gable covers its inner part
		for _, z in { -4.05, 4.05 } do
			block(
				shell,
				frame,
				v3(0, bottom + ROOF_STEP, z),
				v3(half * 2 + 0.3, ROOF_STEP * 2, 0.7),
				theme.Trim
			)
		end
		block(
			shell,
			frame,
			v3(0, middle, -4.05),
			v3((half - 0.8) * 2, ROOF_STEP, 0.78),
			theme.Gable
		)
	end
end

local function buildSignFrame(shell: Instance, frame: CFrame, theme: Theme)
	local center = BoothShell.SignCenter
	block(shell, frame, v3(0, center.Y, -4.5), v3(7.8, 3.1, 0.3), theme.Trim)
	block(shell, frame, v3(0, center.Y, -4.5), v3(8.3, 2.5, 0.3), theme.Trim)
	block(shell, frame, v3(0, center.Y, -4.65), v3(7, 2.6, 0.3), theme.Gold)
end

function BoothShell.Build(shell: Instance, frame: CFrame, theme: Theme)
	for _, x in { -PILLAR_X, PILLAR_X } do
		for _, z in { -PILLAR_Z, PILLAR_Z } do
			buildPillar(shell, frame, theme, x, z)
		end
	end
	buildCounter(shell, frame, theme)
	buildBack(shell, frame, theme)
	buildRoof(shell, frame, theme)
	buildSignFrame(shell, frame, theme)
end

return table.freeze(BoothShell)
