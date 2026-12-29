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
local PetVisualBuilder = require(UtilsFolder:WaitForChild("PetVisualBuilder") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type HatchedPetRecord = PupupomppuTypes.HatchedPetRecord
type PlotSummary = PupupomppuTypes.PlotSummary
type PetSubPart = PetVisualBuilder.PetSubPart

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

local globalJanitor = Janitor.new()
local rng = Random.new()
local activePetsByKey: { [string]: RoamingPet } = {}
local latestPlots: { PlotSummary } = {}
local initialized = false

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
	local built = PetVisualBuilder.Build(parent, record.Name, record.Rarity, {
		ModelName = "RoamingPet_" .. record.Uid,
	})
	local s = built.Scale

	-- Sparkle aura for Festive/Brainrot/Creator/Legendary/Mythic/Cosmic or Tiered pets (auto-LOD'd!)
	if record.Rarity ~= "Common" and record.Rarity ~= "Rare" or built.TierColor ~= nil then
		local eggDef = EggConfig.GetByRarity(record.Rarity)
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

	-- Crisp floating Name & $/s tag cleanly above the pet's ears/hat
	local eggDef = EggConfig.GetByRarity(record.Rarity)
	local tagAccent = built.TierColor
		or (if eggDef then eggDef.BeaconColor else Color3.fromRGB(255, 255, 255))
	local bb = Instance.new("BillboardGui")
	bb.Name = "PetTag"
	bb.Size = UDim2.fromScale(5.8, 1.75)
	bb.StudsOffset = Vector3.new(0, 2.75 * s, 0)
	bb.MaxDistance = 64
	bb.AlwaysOnTop = false
	bb.Parent = built.Head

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

	return built.Model, built.Parts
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

		-- Group all roaming pets of this plot inside one Model so 1 Borderlands Highlight outlines all pets cleanly!
		local petsContainer = enclosure:FindFirstChild("PlotRoamingPetsModel")
		if not petsContainer or not petsContainer:IsA("Model") then
			local m = Instance.new("Model")
			m.Name = "PlotRoamingPetsModel"
			m.Parent = enclosure
			petsContainer = m
		end

		for _, rec in equipped do
			if typeof(rec) ~= "table" or typeof(rec.Uid) ~= "string" then
				continue
			end
			local key = string.format("%d_%s", summary.PlotIndex, rec.Uid)
			seenKeys[key] = true

			if activePetsByKey[key] == nil then
				local model, parts = buildStylizedBunnyPet(petsContainer, rec)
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
