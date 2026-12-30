--!strict
-- M12-20: Local models for the live biome hazards. Only the runner who triggered a hazard sees it.
-- Every part is anchored and non-colliding: TrackHazardController decides what counts as a hit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HazardConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("HazardConfig") :: ModuleScript)

export type HazardView = {
	Update: (age: number) -> (),
	Impact: () -> (),
	Destroy: () -> (),
}

type PartOpts = {
	Neon: boolean?,
	Transparency: number?,
	Shape: Enum.PartType?,
	Material: Enum.Material?,
}

local ROAD_WIDTH = 16
local DANGER = Color3.fromRGB(255, 58, 40)
local SAFE = Color3.fromRGB(86, 255, 120)
local BARK = Color3.fromRGB(122, 78, 46)
local BARK_DARK = Color3.fromRGB(84, 52, 32)
local WOOD_CUT = Color3.fromRGB(226, 184, 120)
local MOSS = Color3.fromRGB(104, 196, 74)
local SNOW = Color3.fromRGB(244, 250, 255)
local SNOW_BLUE = Color3.fromRGB(172, 218, 250)
local IRON = Color3.fromRGB(34, 36, 46)
local EMBER = Color3.fromRGB(255, 142, 36)
local HAY = Color3.fromRGB(242, 196, 78)
local HAY_DARK = Color3.fromRGB(206, 152, 48)
local TWINE = Color3.fromRGB(196, 62, 48)
local FALL_STUDS = 70
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)

local TrackHazardView = {}

function TrackHazardView.new(spec: HazardConfig.HazardSpec, cf: CFrame): HazardView
	local model = Instance.new("Model")
	model.Name = "TrackHazard_" .. spec.Kind
	local warnings: { BasePart } = {}
	local signGui: BillboardGui? = nil
	local isDestroyed = false

	local function add(size: Vector3, at: CFrame, color: Color3, opts: PartOpts?): Part
		local o: PartOpts = opts or {}
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = o.Neon ~= true and (o.Transparency or 0) < 0.3
		part.Size = size
		part.CFrame = at
		part.Color = color
		part.Material = if o.Neon
			then Enum.Material.Neon
			else (o.Material or Enum.Material.SmoothPlastic)
		part.Transparency = o.Transparency or 0
		part.Shape = o.Shape or Enum.PartType.Block
		part.Parent = model
		return part
	end
	local function addWarning(size: Vector3, at: CFrame, color: Color3, shape: Enum.PartType?)
		local part = add(size, at, color, { Neon = true, Transparency = 0.45, Shape = shape })
		table.insert(warnings, part)
	end
	local function addSign(text: string, offset: Vector3, color: Color3)
		local anchor = add(Vector3.one, cf * CFrame.new(offset), color, { Transparency = 1 })
		local gui = Instance.new("BillboardGui")
		gui.Name = "HazardSign"
		gui.Size = UDim2.fromScale(13, 4.4)
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		gui.Adornee = anchor
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.Text = text
		label.TextColor3 = color
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Color = Color3.fromRGB(20, 14, 24)
		stroke.Parent = label
		label.Parent = gui
		gui.Parent = anchor
		signGui = gui
	end

	-- Parts that move together: each keeps its offset from a pivot
	type Piece = { Part: BasePart, Offset: CFrame }
	local pieces: { Piece } = {}
	local function addPiece(size: Vector3, offset: CFrame, color: Color3, opts: PartOpts?)
		table.insert(pieces, { Part = add(size, cf * offset, color, opts), Offset = offset })
	end
	local function movePieces(pivot: CFrame)
		for _, piece in pieces do
			piece.Part.CFrame = pivot * piece.Offset
		end
	end

	local updateBody: (age: number) -> () = function() end

	if spec.Kind == "Log" then
		local d = HazardConfig.LogDiameter
		local cylinder = Enum.PartType.Cylinder
		addPiece(Vector3.new(17, d, d), CFrame.identity, BARK, {
			Shape = cylinder,
			Material = Enum.Material.Wood,
		})
		for _, x in { -5.5, 0, 5.5 } do
			addPiece(
				Vector3.new(1.1, d + 0.3, d + 0.3),
				CFrame.new(x, 0, 0),
				BARK_DARK,
				{ Shape = cylinder }
			)
		end
		for _, side in { -1, 1 } do
			addPiece(
				Vector3.new(0.3, d * 0.82, d * 0.82),
				CFrame.new(side * 8.6, 0, 0),
				WOOD_CUT,
				{ Shape = cylinder }
			)
			addPiece(
				Vector3.new(0.4, d * 0.4, d * 0.4),
				CFrame.new(side * 8.65, 0, 0),
				BARK,
				{ Shape = cylinder }
			)
		end
		-- Off-center lumps make the rolling readable from far away
		for i, x in { -7, -2.8, 2.6, 7.2 } do
			addPiece(
				Vector3.new(2.4, 0.9, 1.8),
				CFrame.Angles(i * 1.7, 0, 0) * CFrame.new(x, d * 0.5, 0),
				MOSS
			)
		end
		addWarning(
			Vector3.new(ROAD_WIDTH, 0.25, HazardConfig.LogRollStuds * 2),
			cf * CFrame.new(0, 0.2, 0),
			DANGER
		)
		addSign("JUMP!", Vector3.new(0, 7, 0), EMBER)
		updateBody = function(age: number)
			local along = TrackHazardView.GetLogOffset(age)
			movePieces(cf * CFrame.new(0, d * 0.5, along) * CFrame.Angles(along / (d * 0.5), 0, 0))
		end
	elseif spec.Kind == "Avalanche" then
		local length = HazardConfig.AvalancheLength
		local centerX = spec.Side * 4.4
		local rng = Random.new(math.floor(cf.Position.Z))
		addPiece(Vector3.new(8, 3, length), CFrame.new(0, 1.5, 0), SNOW)
		for i = 1, 9 do
			local z = (i - 5) * length / 9
			local size = rng:NextNumber(4, 7)
			addPiece(
				Vector3.new(size, size, size),
				CFrame.new(rng:NextNumber(-1.6, 1.8), rng:NextNumber(2, 3.6), z),
				if i % 3 == 0 then SNOW_BLUE else SNOW,
				{ Shape = Enum.PartType.Ball }
			)
		end
		addWarning(Vector3.new(8, 0.25, length + 4), cf * CFrame.new(spec.Side * 4, 0.2, 0), DANGER)
		addWarning(
			Vector3.new(7, 0.25, length + 4),
			cf * CFrame.new(-spec.Side * 4.2, 0.2, 0),
			SAFE
		)
		addSign(
			if spec.Side < 0 then "GO RIGHT!" else "GO LEFT!",
			Vector3.new(-spec.Side * 4, 5, 0),
			SAFE
		)
		updateBody = function(age: number)
			-- Slides in from the side wall and drops onto its half of the road
			local t = math.clamp(age / HazardConfig.ImpactSeconds, 0, 1)
			local left = 1 - t * t
			movePieces(cf * CFrame.new(centerX + spec.Side * 46 * left, 44 * left, 0))
		end
	elseif spec.Kind == "Cannon" then
		local ball = Enum.PartType.Ball
		local center = CFrame.new(spec.Side * HazardConfig.CannonOffset, 0, 0)
		local diameter = HazardConfig.CannonRadius * 2
		addPiece(Vector3.one * 5, CFrame.identity, IRON, { Shape = ball })
		addPiece(Vector3.one * 5.8, CFrame.identity, EMBER, {
			Shape = ball,
			Neon = true,
			Transparency = 0.6,
		})
		addWarning(
			Vector3.new(0.25, diameter, diameter),
			cf * center * CFrame.new(0, 0.2, 0) * UPRIGHT,
			DANGER,
			Enum.PartType.Cylinder
		)
		addWarning(
			Vector3.new(0.3, diameter * 0.45, diameter * 0.45),
			cf * center * CFrame.new(0, 0.25, 0) * UPRIGHT,
			EMBER,
			Enum.PartType.Cylinder
		)
		updateBody = function(age: number)
			local left = 1 - math.clamp(age / HazardConfig.ImpactSeconds, 0, 1)
			movePieces(
				cf
					* center
					* CFrame.new(spec.Side * 60 * left, 1.4 + FALL_STUDS * left * (2 - left), 0)
			)
		end
	elseif spec.Kind == "HayBale" then
		local h = HazardConfig.BaleHeight
		for i = -1, 1 do
			local x = i * 5.5
			local color = if i == 0 then HAY_DARK else HAY
			addPiece(Vector3.new(5.3, h, 3.6), CFrame.new(x, h * 0.5, 0), color)
			for _, tx in { -1.5, 1.5 } do
				addPiece(Vector3.new(0.35, h + 0.15, 3.75), CFrame.new(x + tx, h * 0.5, 0), TWINE)
			end
		end
		addWarning(Vector3.new(ROAD_WIDTH, 0.25, 12), cf * CFrame.new(0, 0.2, 0), DANGER)
		addSign("JUMP!", Vector3.new(0, 6, 0), EMBER)
		updateBody = function(age: number)
			local t = math.clamp(age / 0.35, 0, 1)
			movePieces(cf * CFrame.new(0, -(h + 1) * (1 - t) ^ 2, 0))
		end
	else
		local bottom = HazardConfig.BarClearance
		local h = HazardConfig.BarHeight
		addPiece(Vector3.new(18, 1.1, 1.4), CFrame.new(0, bottom + 0.55, 0), TWINE)
		addPiece(Vector3.new(18, 0.9, 1.2), CFrame.new(0, bottom + h - 0.45, 0), HAY_DARK)
		for i = -3, 3 do
			addPiece(
				Vector3.new(1.3, h + 1, 0.8),
				CFrame.new(i * 2.6, bottom + h * 0.5 + 0.5, 0),
				if i % 2 == 0 then WOOD_CUT else BARK
			)
		end
		for _, side in { -1, 1 } do
			addPiece(
				Vector3.new(1.4, bottom + h + 2, 1.8),
				CFrame.new(side * 9.2, (bottom + h) * 0.5, 0),
				BARK_DARK
			)
		end
		addWarning(Vector3.new(ROAD_WIDTH, 0.25, 12), cf * CFrame.new(0, 0.2, 0), HAY)
		addSign("SLIDE!", Vector3.new(0, 1.8, -1), HAY)
		updateBody = function(age: number)
			local t = math.clamp(age / 0.35, 0, 1)
			movePieces(cf * CFrame.new(0, 14 * (1 - t) ^ 2, 0))
		end
	end

	updateBody(0)
	model.Parent = Workspace

	local view = {} :: HazardView
	function view.Update(age: number)
		updateBody(age)
		local pulse = 0.4 + 0.22 * math.sin(age * 16)
		for _, part in warnings do
			part.Transparency = pulse
		end
	end
	function view.Impact()
		if spec.Kind == "Cannon" then
			for _, piece in pieces do
				piece.Part.Transparency = 1
			end
			local blast = add(
				Vector3.one * 4,
				cf * CFrame.new(spec.Side * HazardConfig.CannonOffset, 1.5, 0),
				EMBER,
				{ Neon = true, Shape = Enum.PartType.Ball, Transparency = 0.15 }
			)
			TweenService:Create(blast, TweenInfo.new(0.45), {
				Size = Vector3.one * 15,
				Transparency = 1,
			}):Play()
		end
	end
	function view.Destroy()
		if isDestroyed then
			return
		end
		isDestroyed = true
		if signGui then
			signGui.Enabled = false
		end
		model:Destroy()
	end
	return view
end

-- Studs from the hazard point toward the runner (negative = still beyond the point)
function TrackHazardView.GetLogOffset(age: number): number
	return math.min(
		HazardConfig.LogRollStuds,
		-HazardConfig.LogRollStuds + age * HazardConfig.LogRollSpeed
	)
end

return table.freeze(TrackHazardView)
