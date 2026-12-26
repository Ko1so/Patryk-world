--!strict
-- Lane A (LOBBY Client): PlotPetMeadowController (Order = 59)
-- Renders stylized 3D Bunny/Patrik pet models for EVERY player's equipped pets roaming &
-- bunny-hopping cheerfully inside their own circular Safe Pet Meadow (PetEnclosure)!
--   - Zero Humanoids, zero physics collisions (pure Anchored Parts updated at 60 FPS)
--   - Distinct multi-part models per rarity (Common -> Mythic) + Extraction Tier sheen
--     (Silver / Golden / Diamond / Prismatic)
--   - Auto-LOD friendly: parented inside each Plot's PetEnclosure so ZoneVisibilityController
--     automatically suppresses pet particles during InRun for locked 60 FPS!

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type HatchedPetRecord = PupupomppuTypes.HatchedPetRecord
type PlotSummary = PupupomppuTypes.PlotSummary

type PetSubPart = {
	Part: Part,
	Offset: CFrame,
	EarSide: number?, -- -1 left ear, +1 right ear for lively ear wiggle
}

type RoamingPet = {
	Uid: string,
	PlotIndex: number,
	Record: HatchedPetRecord,
	Model: Model,
	Parts: { PetSubPart },
	Center: Vector3,
	FloorY: number,
	RoamRadius: number,
	PosXZ: Vector2,
	TargetXZ: Vector2,
	Yaw: number,
	Speed: number,
	HopPhase: number,
	PauseUntil: number,
	Seed: number,
}

local ROAM_RADIUS_PADDING = 2.6
local HOP_FREQUENCY = 6.2
local HOP_HEIGHT = 1.15

local RARITY_PALETTE: { [EggRarity]: { Body: Color3, Belly: Color3, EarInner: Color3, Scale: number } } =
	{
		Common = {
			Body = Color3.fromRGB(232, 246, 255),
			Belly = Color3.fromRGB(255, 255, 255),
			EarInner = Color3.fromRGB(115, 224, 255),
			Scale = 1.0,
		},
		Rare = {
			Body = Color3.fromRGB(98, 232, 148),
			Belly = Color3.fromRGB(228, 255, 236),
			EarInner = Color3.fromRGB(55, 255, 165),
			Scale = 1.08,
		},
		Epic = {
			Body = Color3.fromRGB(158, 92, 255),
			Belly = Color3.fromRGB(232, 214, 255),
			EarInner = Color3.fromRGB(75, 235, 255),
			Scale = 1.16,
		},
		Legendary = {
			Body = Color3.fromRGB(255, 198, 52),
			Belly = Color3.fromRGB(255, 244, 198),
			EarInner = Color3.fromRGB(255, 130, 35),
			Scale = 1.26,
		},
		Mythic = {
			Body = Color3.fromRGB(242, 78, 238),
			Belly = Color3.fromRGB(255, 224, 255),
			EarInner = Color3.fromRGB(80, 255, 245),
			Scale = 1.38,
		},
	}

local globalJanitor = Janitor.new()
local rng = Random.new()
local activePetsByKey: { [string]: RoamingPet } = {}
local latestPlots: { PlotSummary } = {}
local initialized = false

local function makePetPart(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function detectTierPrefix(petName: string): (string?, Color3?)
	if string.sub(petName, 1, 10) == "Prismatic " then
		return "Prismatic", Color3.fromRGB(255, 95, 248)
	elseif string.sub(petName, 1, 8) == "Diamond " then
		return "Diamond", Color3.fromRGB(115, 235, 255)
	elseif string.sub(petName, 1, 7) == "Golden " then
		return "Golden", Color3.fromRGB(255, 215, 65)
	elseif string.sub(petName, 1, 7) == "Silver " then
		return "Silver", Color3.fromRGB(215, 228, 245)
	end
	return nil, nil
end

local function getPlotEnclosureInfo(plotIndex: number): (Instance?, Vector3?, number?, number?)
	local worldFolder = Workspace:FindFirstChild("World")
	local lobby = if worldFolder then worldFolder:FindFirstChild("Lobby") else nil
	local plots = if lobby then lobby:FindFirstChild("Plots") else nil
	local plotModel = if plots then plots:FindFirstChild("Plot_" .. tostring(plotIndex)) else nil
	if not plotModel then
		return nil, nil, nil, nil
	end
	local enclosure = plotModel:FindFirstChild("PetEnclosure")
	local bounds = if enclosure then enclosure:FindFirstChild("BoundsPart") else nil
	if not enclosure or not bounds or not bounds:IsA("BasePart") then
		return nil, nil, nil, nil
	end

	-- BoundsPart is a flat cylinder rotated 90 deg on Z -> Diameter is Size.Y (or Size.Z), Height is Size.X
	local radius = math.max(5, math.min(bounds.Size.Y, bounds.Size.Z) * 0.5 - ROAM_RADIUS_PADDING)
	local floorY = bounds.Position.Y + bounds.Size.X * 0.5
	return enclosure, bounds.Position, floorY, radius
end

local function buildStylizedBunnyPet(
	parent: Instance,
	record: HatchedPetRecord
): (Model, { PetSubPart })
	local pal = RARITY_PALETTE[record.Rarity] or RARITY_PALETTE.Common
	local tierPrefix, tierColor = detectTierPrefix(record.Name)
	local s = pal.Scale

	local bodyColor = pal.Body
	local bodyMat = Enum.Material.SmoothPlastic
	if tierPrefix == "Golden" then
		bodyColor = Color3.fromRGB(255, 206, 52)
		bodyMat = Enum.Material.Metal
	elseif tierPrefix == "Silver" then
		bodyColor = Color3.fromRGB(214, 224, 238)
		bodyMat = Enum.Material.Metal
	elseif tierPrefix == "Diamond" then
		bodyColor = Color3.fromRGB(115, 235, 255)
		bodyMat = Enum.Material.Glass
	elseif tierPrefix == "Prismatic" then
		bodyColor = Color3.fromRGB(255, 110, 248)
		bodyMat = Enum.Material.Neon
	end

	local model = Instance.new("Model")
	model.Name = "RoamingPet_" .. record.Uid
	model.Parent = parent

	local parts: { PetSubPart } = {}
	local function add(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		mat: Enum.Material?,
		shape: Enum.PartType?,
		earSide: number?
	): Part
		local p = makePetPart(model, name, size * s, color, mat, shape)
		table.insert(parts, {
			Part = p,
			Offset = CFrame.new(offset.Position * s) * (offset - offset.Position),
			EarSide = earSide,
		})
		return p
	end

	-- Cute plump bunny torso + soft belly + fluffy tail + bouncy feet
	local body = add(
		"Body",
		Vector3.new(1.75, 1.55, 2.05),
		CFrame.new(0, 1.05, 0),
		bodyColor,
		bodyMat,
		Enum.PartType.Ball
	)
	model.PrimaryPart = body

	add(
		"Belly",
		Vector3.new(1.2, 1.05, 1.4),
		CFrame.new(0, 0.95, -0.35),
		pal.Belly,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	add(
		"Tail",
		Vector3.new(0.72, 0.72, 0.72),
		CFrame.new(0, 0.92, 1.02),
		Color3.fromRGB(255, 255, 255),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	add("FootL", Vector3.new(0.55, 0.36, 0.82), CFrame.new(-0.55, 0.22, -0.2), pal.Belly)
	add("FootR", Vector3.new(0.55, 0.36, 0.82), CFrame.new(0.55, 0.22, -0.2), pal.Belly)

	-- Expressive bunny head, cheeks, eyes & pink nose
	local head = add(
		"Head",
		Vector3.new(1.52, 1.42, 1.48),
		CFrame.new(0, 2.02, -0.58),
		bodyColor,
		bodyMat,
		Enum.PartType.Ball
	)
	add(
		"EyeL",
		Vector3.new(0.24, 0.30, 0.16),
		CFrame.new(-0.34, 2.12, -1.26),
		Color3.fromRGB(16, 20, 28),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	add(
		"EyeR",
		Vector3.new(0.24, 0.30, 0.16),
		CFrame.new(0.34, 2.12, -1.26),
		Color3.fromRGB(16, 20, 28),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	add(
		"CheekL",
		Vector3.new(0.28, 0.18, 0.14),
		CFrame.new(-0.54, 1.88, -1.14),
		Color3.fromRGB(255, 142, 175),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	add(
		"CheekR",
		Vector3.new(0.28, 0.18, 0.14),
		CFrame.new(0.54, 1.88, -1.14),
		Color3.fromRGB(255, 142, 175),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	add(
		"Nose",
		Vector3.new(0.22, 0.16, 0.16),
		CFrame.new(0, 1.94, -1.32),
		Color3.fromRGB(255, 120, 165),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)

	-- Tall bouncy Bunny Ears (animated independently in RenderStepped!)
	add(
		"EarL",
		Vector3.new(0.38, 1.45, 0.34),
		CFrame.new(-0.42, 3.15, -0.42) * CFrame.Angles(math.rad(-10), 0, math.rad(12)),
		bodyColor,
		bodyMat,
		nil,
		-1
	)
	add(
		"EarInnerL",
		Vector3.new(0.20, 1.05, 0.16),
		CFrame.new(-0.42, 3.15, -0.52) * CFrame.Angles(math.rad(-10), 0, math.rad(12)),
		pal.EarInner,
		Enum.Material.Neon,
		nil,
		-1
	)
	add(
		"EarR",
		Vector3.new(0.38, 1.45, 0.34),
		CFrame.new(0.42, 3.15, -0.42) * CFrame.Angles(math.rad(-10), 0, math.rad(-12)),
		bodyColor,
		bodyMat,
		nil,
		1
	)
	add(
		"EarInnerR",
		Vector3.new(0.20, 1.05, 0.16),
		CFrame.new(0.42, 3.15, -0.52) * CFrame.Angles(math.rad(-10), 0, math.rad(-12)),
		pal.EarInner,
		Enum.Material.Neon,
		nil,
		1
	)

	-- Rarity Flair: Epic cyber visor, Legendary Patrik shades + Crown, Mythic Prismatic Halo!
	if record.Rarity == "Epic" then
		add(
			"CyberVisor",
			Vector3.new(1.12, 0.32, 0.24),
			CFrame.new(0, 2.12, -1.24),
			Color3.fromRGB(0, 235, 255),
			Enum.Material.Neon
		)
	elseif record.Rarity == "Legendary" or record.Rarity == "Mythic" then
		-- Iconic deadpan Patrik Shades + Golden Crown!
		add(
			"PatrikShades",
			Vector3.new(1.18, 0.34, 0.24),
			CFrame.new(0, 2.12, -1.24),
			Color3.fromRGB(20, 22, 30),
			Enum.Material.SmoothPlastic
		)
		add(
			"CrownBase",
			Vector3.new(0.95, 0.36, 0.95),
			CFrame.new(0, 2.86, -0.58),
			Color3.fromRGB(255, 212, 48),
			Enum.Material.Neon
		)
		if record.Rarity == "Mythic" then
			add(
				"MythicHalo",
				Vector3.new(0.18, 1.9, 1.9),
				CFrame.new(0, 3.55, -0.58) * CFrame.Angles(0, 0, math.rad(90)),
				Color3.fromRGB(80, 255, 248),
				Enum.Material.Neon,
				Enum.PartType.Cylinder
			)
		end
	end

	-- Sparkle aura for Rare+ or Silver/Golden/Diamond/Prismatic pets (auto-LOD'd by ZoneVisibilityController!)
	if record.Rarity == "Legendary" or record.Rarity == "Mythic" or tierColor ~= nil then
		local eggDef = EggConfig.GetByRarity(record.Rarity)
		local sparkCol = tierColor or (if eggDef then eggDef.BeaconColor else pal.EarInner)
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "PetSparkles"
		pe.Color = ColorSequence.new(sparkCol, Color3.fromRGB(255, 255, 255))
		pe.Size = NumberSequence.new(0.32, 0)
		pe.Lifetime = NumberRange.new(0.6, 1.2)
		pe.Rate = 8
		pe.Speed = NumberRange.new(1.5, 3.5)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.LightEmission = 1
		pe.Parent = body
	end

	-- Crisp floating Name & $/s tag cleanly above the bunny's ears
	local eggDef = EggConfig.GetByRarity(record.Rarity)
	local tagAccent = tierColor
		or (if eggDef then eggDef.BeaconColor else Color3.fromRGB(255, 255, 255))
	local bb = Instance.new("BillboardGui")
	bb.Name = "PetTag"
	bb.Size = UDim2.fromScale(5.6, 1.7)
	bb.StudsOffset = Vector3.new(0, 2.6 * s, 0)
	bb.MaxDistance = 60
	bb.AlwaysOnTop = false
	bb.Parent = head

	local nLbl = Instance.new("TextLabel")
	nLbl.Size = UDim2.fromScale(1, 0.58)
	nLbl.BackgroundTransparency = 1
	nLbl.Font = Enum.Font.FredokaOne
	nLbl.Text = record.Name
	nLbl.TextColor3 = tagAccent
	nLbl.TextStrokeColor3 = Color3.fromRGB(16, 20, 28)
	nLbl.TextStrokeTransparency = 0.15
	nLbl.TextScaled = true
	nLbl.Parent = bb

	local rLbl = Instance.new("TextLabel")
	rLbl.Size = UDim2.fromScale(1, 0.42)
	rLbl.Position = UDim2.fromScale(0, 0.56)
	rLbl.BackgroundTransparency = 1
	rLbl.Font = Enum.Font.GothamBlack
	rLbl.Text = string.format("+$%d/s", record.CashPerSec)
	rLbl.TextColor3 = Color3.fromRGB(115, 255, 130)
	rLbl.TextStrokeColor3 = Color3.fromRGB(16, 20, 28)
	rLbl.TextStrokeTransparency = 0.2
	rLbl.TextScaled = true
	rLbl.Parent = bb

	return model, parts
end

local function randomPointInDisk(radius: number): Vector2
	local angle = rng:NextNumber(0, math.pi * 2)
	local dist = math.sqrt(rng:NextNumber()) * radius
	return Vector2.new(math.cos(angle) * dist, math.sin(angle) * dist)
end

local function syncMeadowPets(plots: { PlotSummary })
	latestPlots = plots
	local seenKeys: { [string]: boolean } = {}

	for _, summary in plots do
		local equipped = summary.EquippedPets
		if typeof(equipped) ~= "table" or #equipped == 0 then
			continue
		end

		local enclosure, center, floorY, roamRadius = getPlotEnclosureInfo(summary.PlotIndex)
		if not enclosure or not center or not floorY or not roamRadius then
			continue
		end

		for _, rec in equipped do
			if typeof(rec) ~= "table" or typeof(rec.Uid) ~= "string" then
				continue
			end
			local key = string.format("%d_%s", summary.PlotIndex, rec.Uid)
			seenKeys[key] = true

			if activePetsByKey[key] == nil then
				local model, parts = buildStylizedBunnyPet(enclosure, rec)
				local startXZ = randomPointInDisk(roamRadius * 0.85)
				local targetXZ = randomPointInDisk(roamRadius * 0.92)
				activePetsByKey[key] = {
					Uid = rec.Uid,
					PlotIndex = summary.PlotIndex,
					Record = rec,
					Model = model,
					Parts = parts,
					Center = center,
					FloorY = floorY,
					RoamRadius = roamRadius,
					PosXZ = startXZ,
					TargetXZ = targetXZ,
					Yaw = rng:NextNumber(0, math.pi * 2),
					Speed = rng:NextNumber(5.2, 7.6),
					HopPhase = rng:NextNumber(0, math.pi * 2),
					PauseUntil = 0,
					Seed = rng:NextNumber(0, 100),
				}
			end
		end
	end

	-- Remove unequipped or released-plot pets cleanly
	for key, pet in activePetsByKey do
		if not seenKeys[key] or pet.Model.Parent == nil then
			pet.Model:Destroy()
			activePetsByKey[key] = nil
		end
	end
end

local function stepRoamingPets(dt: number)
	local now = os.clock()
	local clampedDt = math.min(dt, 0.1)

	for key, pet in activePetsByKey do
		if pet.Model.Parent == nil then
			activePetsByKey[key] = nil
			continue
		end

		local isHopping = false
		local hopY = 0
		local pitchTilt = 0

		if now >= pet.PauseUntil then
			local delta = pet.TargetXZ - pet.PosXZ
			local dist = delta.Magnitude
			if dist < 1.1 then
				-- Arrived! Pause playfully and pick a new meadow spot
				pet.PauseUntil = now + rng:NextNumber(1.1, 2.7)
				pet.TargetXZ = randomPointInDisk(pet.RoamRadius * 0.92)
			else
				isHopping = true
				local dir = delta / dist
				local stepDist = math.min(dist, pet.Speed * clampedDt)
				pet.PosXZ += dir * stepDist

				-- Smooth yaw rotation toward hop direction (note: -Z is forward in Roblox CFrame)
				local desiredYaw = math.atan2(-dir.X, -dir.Y)
				local diff = ((desiredYaw - pet.Yaw + math.pi) % (math.pi * 2)) - math.pi
				pet.Yaw += diff * math.min(1, clampedDt * 8.5)

				pet.HopPhase += clampedDt * HOP_FREQUENCY
				local sVal = math.abs(math.sin(pet.HopPhase))
				hopY = sVal * HOP_HEIGHT
				pitchTilt = math.cos(pet.HopPhase) * math.rad(10)
			end
		else
			-- Gentle cute idle breathing bob while resting in the meadow
			hopY = (0.5 + 0.5 * math.sin(now * 3.4 + pet.Seed)) * 0.14
		end

		local worldPos =
			Vector3.new(pet.Center.X + pet.PosXZ.X, pet.FloorY + hopY, pet.Center.Z + pet.PosXZ.Y)
		local rootCf = CFrame.new(worldPos)
			* CFrame.Angles(0, pet.Yaw, 0)
			* CFrame.Angles(pitchTilt, 0, 0)
		local earWave = math.sin(now * (if isHopping then 12 else 4) + pet.Seed) * math.rad(10)

		for _, sub in pet.Parts do
			if sub.EarSide then
				sub.Part.CFrame = rootCf * sub.Offset * CFrame.Angles(earWave * sub.EarSide, 0, 0)
			else
				sub.Part.CFrame = rootCf * sub.Offset
			end
		end
	end
end

local PlotPetMeadowController = {
	Order = 59,
}

function PlotPetMeadowController.GetRoamingPetCount(): number
	local n = 0
	for _ in activePetsByKey do
		n += 1
	end
	return n
end

function PlotPetMeadowController.Init()
	if initialized then
		return
	end
	initialized = true
end

function PlotPetMeadowController.Start()
	local plotsSync = Remotes.WaitForEvent(Remotes.EventNames.PlotsSync, 10)
	if plotsSync then
		globalJanitor:Add(plotsSync.OnClientEvent:Connect(function(payload: unknown)
			if typeof(payload) == "table" then
				syncMeadowPets(payload :: { PlotSummary })
			end
		end))
	end

	-- Re-sync if Workspace/World is added after client join
	globalJanitor:Add(Workspace.ChildAdded:Connect(function(child: Instance)
		if child.Name == "World" and #latestPlots > 0 then
			task.delay(0.5, function()
				syncMeadowPets(latestPlots)
			end)
		end
	end))

	-- Fetch initial plot summaries on join so already-equipped pets spawn immediately!
	task.spawn(function()
		local initFn = Remotes.GetFunction(Remotes.FunctionNames.RequestInitialState)
		local ok, data = pcall(function()
			return initFn:InvokeServer()
		end)
		if ok and typeof(data) == "table" then
			local plots = (data :: { [string]: unknown }).Plots
			if typeof(plots) == "table" then
				syncMeadowPets(plots :: { PlotSummary })
			end
		end
	end)

	globalJanitor:Add(RunService.RenderStepped:Connect(stepRoamingPets))
end

function PlotPetMeadowController.Cleanup()
	globalJanitor:Cleanup()
	for _, pet in activePetsByKey do
		pet.Model:Destroy()
	end
	table.clear(activePetsByKey)
end

return table.freeze(PlotPetMeadowController)
