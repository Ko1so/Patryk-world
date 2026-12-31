--!strict
-- Lane A (LOBBY Client): PlotPetMeadowController (Order = 59)
-- Renders stylized 3D Bunny/Patrik pet models for EVERY player's equipped pets roaming &
-- bunny-hopping cheerfully inside their own circular Safe Pet Meadow (PetEnclosure)!
--   - Zero Humanoids, zero physics collisions (pure Anchored Parts updated at 60 FPS)
--   - Distinct multi-part models per rarity (Common -> Mythic) + Extraction Tier sheen
--     (Silver / Golden / Diamond / Prismatic)
--   - Auto-LOD friendly: parented inside each Plot's PetEnclosure so ZoneVisibilityController
--     automatically suppresses pet particles during InRun for locked 60 FPS!

local Players = game:GetService("Players")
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
local PetVisualBuilder = require(UtilsFolder:WaitForChild("PetVisualBuilder") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local SettingsController = require(script.Parent:WaitForChild("SettingsController") :: ModuleScript)

local HatchPetIdle =
	require(script.Parent.Parent:WaitForChild("Hatch"):WaitForChild("HatchPetIdle") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type HatchedPetRecord = PupupomppuTypes.HatchedPetRecord
type PlotSummary = PupupomppuTypes.PlotSummary
type PetSubPart = PetVisualBuilder.PetSubPart
type AuraSubPart = PetVisualBuilder.AuraSubPart

type RoamingPet = {
	Uid: string,
	PlotIndex: number,
	Record: HatchedPetRecord,
	Model: Model,
	Parts: { PetSubPart },
	AuraModel: Model?,
	AuraParts: { AuraSubPart },
	PrismaticParts: { BasePart }?,
	Idle: HatchPetIdle.Idle?,
	LookKey: string,
	Scale: number,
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
local MAX_HOP_SCALE = 1.8
local MIN_ROAM_RADIUS = 1.5
-- Pets further from the camera than this keep their last pose
local IDLE_DISTANCE = 90
local EXTRA_PADDING_PER_SCALE = 1.4
-- Auras live outside PlotRoamingPetsModel so the group's outline Highlight does not wrap them
local AURA_CONTAINER_NAME = "PetAuras"

local globalJanitor = Janitor.new()
local rng = Random.new()
local activePetsByKey: { [string]: RoamingPet } = {}
local latestPlots: { PlotSummary } = {}
local initialized = false
-- Reused every frame by BulkMoveTo
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}

-- Rebuild a pet when anything visible about it changes (enchant, fuse, evolution, level, mutation)
local function getLookKey(record: HatchedPetRecord): string
	return string.format(
		"%s|%d|%s|%s|%s|%d|%d",
		record.Name,
		record.WeightKg or 0,
		record.Mutation or "",
		record.EvolutionTier or "",
		tostring(record.IsHuge == true),
		record.Level or 1,
		record.CashPerSec
	)
end

local function destroyPet(pet: RoamingPet)
	pet.Model:Destroy()
	if pet.AuraModel then
		pet.AuraModel:Destroy()
	end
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
): PetVisualBuilder.BuiltPetModel
	local built = PetVisualBuilder.Build(parent, record.Name, record.Rarity, {
		ModelName = "RoamingPet_" .. record.Uid,
		WeightKg = record.WeightKg,
		IsHuge = record.IsHuge,
		EvolutionTier = record.EvolutionTier,
		Level = record.Level,
	})
	local s = built.Scale

	-- Tag Flex Pets (Huge, Secret, Mutated, DarkMatter/CosmicPrismatic, or Lv99) for HighlightBudgetManager <= 24!
	local isFlexPet = record.IsHuge == true
		or record.IsSecret == true
		or record.Mutation ~= nil
		or record.EvolutionTier == "DarkMatter"
		or record.EvolutionTier == "CosmicPrismatic"
		or (typeof(record.Level) == "number" and record.Level >= 99)
	local eggDef = EggConfig.GetByRarity(record.Rarity)
	local tagAccent = built.TierColor
		or (if eggDef then eggDef.BeaconColor else Color3.fromRGB(255, 255, 255))
	built.Model:SetAttribute("IsFlexPet", isFlexPet)
	built.Model:SetAttribute("FlexAccentColor", tagAccent)

	-- Sparkle aura for Festive/Brainrot/Creator/Legendary/Mythic/Cosmic or Tiered pets (auto-LOD'd!)
	if record.Rarity ~= "Common" and record.Rarity ~= "Rare" or built.TierColor ~= nil then
		local sparkCol = built.TierColor
			or (if eggDef then eggDef.BeaconColor else built.AccentColor)
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "PetSparkles"
		pe.Color = ColorSequence.new(sparkCol, Color3.fromRGB(255, 255, 255))
		pe.Size = NumberSequence.new(0.32, 0)
		pe.Lifetime = NumberRange.new(0.6, 1.2)
		pe.Rate = 8
		pe.Speed = NumberRange.new(1.5, 3.5)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.LightEmission = 1
		pe.Parent = built.Body
	end

	-- M13-02 Billboard Standard: AlwaysOnTop = false, stud-sized, MaxDistance = 26, readable dark pill
	local bb = Instance.new("BillboardGui")
	bb.Name = "PetTag"
	local tagScale = math.clamp(s, 1, 2.0)
	bb.Size = UDim2.fromScale(5.2 * tagScale, 1.6 * tagScale)
	bb.StudsOffset = Vector3.new(0, 2.65 * s, 0)
	bb.MaxDistance = 26
	bb.AlwaysOnTop = false
	bb.Parent = built.Head

	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.Size = UDim2.fromScale(1, 1)
	pill.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	pill.BackgroundTransparency = 0.22
	pill.BorderSizePixel = 0
	pill.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = pill

	local stroke = Instance.new("UIStroke")
	stroke.Color = tagAccent
	stroke.Thickness = 1.6
	stroke.Parent = pill

	local petLv = if typeof(record.Level) == "number" and record.Level >= 1
		then math.floor(record.Level)
		else 1
	local lvBadge = if petLv >= 99
		then " 👑Lv99"
		elseif petLv >= 25 then string.format(" ★Lv%d", petLv)
		elseif petLv > 1 then string.format(" Lv%d", petLv)
		else ""
	local nLbl = Instance.new("TextLabel")
	nLbl.Size = UDim2.fromScale(0.92, 0.54)
	nLbl.Position = UDim2.fromScale(0.04, 0.04)
	nLbl.BackgroundTransparency = 1
	nLbl.Font = Enum.Font.GothamBlack
	nLbl.Text = record.Name .. lvBadge
	nLbl.TextColor3 = tagAccent
	nLbl.TextStrokeColor3 = Color3.fromRGB(16, 20, 28)
	nLbl.TextStrokeTransparency = 0.12
	nLbl.TextScaled = true
	nLbl.Parent = pill
	local nConstraint = Instance.new("UITextSizeConstraint")
	nConstraint.MinTextSize = 8
	nConstraint.MaxTextSize = 24
	nConstraint.Parent = nLbl

	local rLbl = Instance.new("TextLabel")
	rLbl.Size = UDim2.fromScale(0.92, 0.40)
	rLbl.Position = UDim2.fromScale(0.04, 0.56)
	rLbl.BackgroundTransparency = 1
	rLbl.Font = Enum.Font.GothamBlack
	rLbl.Text = if record.WeightKg
		then string.format("+$%d/s · %d kg", record.CashPerSec, math.floor(record.WeightKg + 0.5))
		else string.format("+$%d/s", record.CashPerSec)
	rLbl.TextColor3 = Color3.fromRGB(115, 255, 130)
	rLbl.TextStrokeColor3 = Color3.fromRGB(16, 20, 28)
	rLbl.TextStrokeTransparency = 0.18
	rLbl.TextScaled = true
	rLbl.Parent = pill
	local rConstraint = Instance.new("UITextSizeConstraint")
	rConstraint.MinTextSize = 7
	rConstraint.MaxTextSize = 20
	rConstraint.Parent = rLbl

	return built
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
		elseif
			summary.OwnerUserId ~= Players.LocalPlayer.UserId
			and not SettingsController.Get("OtherPets")
		then
			continue
		end

		local enclosure, center, floorY, roamRadius = getPlotEnclosureInfo(summary.PlotIndex)
		if not enclosure or not center or not floorY or not roamRadius then
			continue
		end

		-- Group all roaming pets of this plot inside one Model so 1 Borderlands Highlight outlines all pets cleanly!
		local petsContainer = enclosure:FindFirstChild("PlotRoamingPetsModel")
		if not petsContainer or not petsContainer:IsA("Model") then
			local m = Instance.new("Model")
			m.Name = "PlotRoamingPetsModel"
			m.Parent = enclosure
			petsContainer = m
		end

		local auraContainer = enclosure:FindFirstChild(AURA_CONTAINER_NAME)
		if not auraContainer then
			local folder = Instance.new("Folder")
			folder.Name = AURA_CONTAINER_NAME
			folder.Parent = enclosure
			auraContainer = folder
		end

		for _, rec in equipped do
			if typeof(rec) ~= "table" or typeof(rec.Uid) ~= "string" then
				continue
			end
			local key = string.format("%d_%s", summary.PlotIndex, rec.Uid)
			seenKeys[key] = true

			local lookKey = getLookKey(rec)
			local existing = activePetsByKey[key]
			if existing and existing.LookKey ~= lookKey then
				destroyPet(existing)
				activePetsByKey[key] = nil
				existing = nil
			end
			if existing == nil then
				local built = buildStylizedBunnyPet(petsContainer :: Instance, rec)
				local scale = built.Scale
				local seed = rng:NextNumber(0, 100)
				local auraModel: Model? = nil
				local auraParts: { AuraSubPart } = {}
				if rec.Mutation then
					auraModel, auraParts = PetVisualBuilder.BuildMutationAura(
						auraContainer :: Instance,
						rec.Mutation,
						scale
					)
				end
				-- Bigger pets stay further from the fence
				local petRadius = math.max(
					MIN_ROAM_RADIUS,
					roamRadius - math.max(0, scale - 1) * EXTRA_PADDING_PER_SCALE
				)
				local startXZ = randomPointInDisk(petRadius * 0.85)
				local targetXZ = randomPointInDisk(petRadius * 0.92)
				activePetsByKey[key] = {
					Uid = rec.Uid,
					PlotIndex = summary.PlotIndex,
					Record = rec,
					Model = built.Model,
					Parts = built.Parts,
					AuraModel = auraModel,
					AuraParts = auraParts,
					PrismaticParts = built.PrismaticParts,
					Idle = HatchPetIdle.New(built, seed),
					LookKey = lookKey,
					Scale = scale,
					Center = center,
					FloorY = floorY,
					RoamRadius = petRadius,
					PosXZ = startXZ,
					TargetXZ = targetXZ,
					Yaw = rng:NextNumber(0, math.pi * 2),
					Speed = rng:NextNumber(5.2, 7.6),
					HopPhase = rng:NextNumber(0, math.pi * 2),
					PauseUntil = 0,
					Seed = seed,
				}
			end
		end
	end

	-- Remove unequipped or released-plot pets cleanly
	for key, pet in activePetsByKey do
		if not seenKeys[key] or pet.Model.Parent == nil then
			destroyPet(pet)
			activePetsByKey[key] = nil
		end
	end
end

local function stepRoamingPets(dt: number)
	local now = os.clock()
	local clampedDt = math.min(dt, 0.1)
	local moveCount = 0
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	table.clear(moveParts)
	table.clear(moveFrames)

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
				hopY = sVal * HOP_HEIGHT * math.min(MAX_HOP_SCALE, pet.Scale)
				pitchTilt = math.cos(pet.HopPhase) * math.rad(10)
			end
		else
			-- Gentle cute idle breathing bob while resting in the meadow
			hopY = (0.5 + 0.5 * math.sin(now * 3.4 + pet.Seed)) * 0.14
		end

		if pet.PrismaticParts then
			PetVisualBuilder.StepPrismaticColor(pet.PrismaticParts, now, pet.Seed)
		end

		local worldPos =
			Vector3.new(pet.Center.X + pet.PosXZ.X, pet.FloorY + hopY, pet.Center.Z + pet.PosXZ.Y)
		local rootCf = CFrame.new(worldPos)
			* CFrame.Angles(0, pet.Yaw, 0)
			* CFrame.Angles(pitchTilt, 0, 0)
		if pet.Idle and (worldPos - eye).Magnitude < IDLE_DISTANCE then
			pet.Idle.Step(now)
		end
		local earWave = math.sin(now * (if isHopping then 12 else 4) + pet.Seed) * math.rad(10)

		for _, sub in pet.Parts do
			moveCount += 1
			moveParts[moveCount] = sub.Part
			moveFrames[moveCount] = if sub.EarSide
				then rootCf * sub.Offset * CFrame.Angles(earWave * sub.EarSide, 0, 0)
				else rootCf * sub.Offset
		end
		local auraCf = CFrame.new(worldPos)
		for _, aura in pet.AuraParts do
			moveCount += 1
			moveParts[moveCount] = aura.Part
			moveFrames[moveCount] = auraCf * CFrame.Angles(0, now * aura.SpinSpeed, 0) * aura.Offset
		end
	end
	if moveCount > 0 then
		Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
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

	SettingsController.Observe("OtherPets", function()
		if #latestPlots > 0 then
			syncMeadowPets(latestPlots)
		end
	end)

	globalJanitor:Add(RunService.RenderStepped:Connect(stepRoamingPets))
end

function PlotPetMeadowController.Cleanup()
	globalJanitor:Cleanup()
	for _, pet in activePetsByKey do
		destroyPet(pet)
	end
	table.clear(activePetsByKey)
end

return table.freeze(PlotPetMeadowController)
