--!strict
-- [M15 DEV 3] ActiveBuddyController (Order = 67)
-- Renders every player's selected 3D Active Buddy hovering smoothly beside their right shoulder
-- across Lobby, Space Jump, and the Escape Highway at locked 60 FPS:
--   - Zero Physics: Anchored=true, CanCollide=false, CanTouch=false, CanQuery=false, CastShadow=false
--   - Camera-safe shoulder scale cap (max 1.75x even for 3.5x Huge pets!)
--   - Zero raw Highlights (100% compliant with HighlightBudgetManager <= 24 cap)
--   - Single Workspace:BulkMoveTo per frame with pre-allocated scratch tables (zero per-frame allocs!)
--   - Lightweight DarkMatter / CosmicPrismatic / Lv99 Crown visual flair on the shoulder pet

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PetVisualBuilder = require(UtilsFolder:WaitForChild("PetVisualBuilder") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type ActiveBuddyVisualPayload = PupupomppuTypes.ActiveBuddyVisualPayload

type BuddyEntry = {
	UserId: number,
	Payload: ActiveBuddyVisualPayload,
	Model: Model,
	AuraModel: Model?,
	Parts: { PetVisualBuilder.PetSubPart },
	AuraParts: { PetVisualBuilder.AuraSubPart },
	CrownPart: Part?,
	CrownOffset: CFrame?,
	CurrentCFrame: CFrame,
	InitializedPos: boolean,
	Phase: number,
	IsCosmicPrismatic: boolean,
	PrismaticBody: Part?,
}

local MAX_SHOULDER_SCALE = 1.75
local SHOULDER_OFFSET = Vector3.new(3.2, 2.2, 2.4)
local LERP_RATE = 10.5

local globalJanitor = Janitor.new()
local buddyFolder: Folder? = nil
local buddiesByUserId: { [number]: BuddyEntry } = {}
local partsScratch: { BasePart } = {}
local cframesScratch: { CFrame } = {}
local initialized = false

local function ensureBuddyFolder(): Folder
	if buddyFolder and buddyFolder.Parent then
		return buddyFolder
	end
	local f = Instance.new("Folder")
	f.Name = "ClientActiveBuddies"
	f.Parent = Workspace
	buddyFolder = f
	globalJanitor:Add(f)
	return f
end

local function sanitizeNoPhysics(container: Instance)
	for _, desc in container:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
			desc.CastShadow = false
		end
	end
end

local function destroyBuddy(userId: number)
	local existing = buddiesByUserId[userId]
	if not existing then
		return
	end
	if existing.Model.Parent then
		existing.Model:Destroy()
	end
	if existing.AuraModel and existing.AuraModel.Parent then
		existing.AuraModel:Destroy()
	end
	if existing.CrownPart and existing.CrownPart.Parent then
		existing.CrownPart:Destroy()
	end
	buddiesByUserId[userId] = nil
end

local function applyEvolutionFlair(
	built: PetVisualBuilder.BuiltPetModel,
	evolutionTier: string?,
	scale: number
): boolean
	if evolutionTier == "DarkMatter" then
		built.Body.Color = Color3.fromRGB(26, 12, 46)
		built.Body.Material = Enum.Material.Neon
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "DarkMatterPlasma"
		pe.Color = ColorSequence.new(Color3.fromRGB(92, 26, 168), Color3.fromRGB(18, 6, 32))
		pe.Size = NumberSequence.new(0.32 * scale, 0)
		pe.Lifetime = NumberRange.new(0.5, 0.9)
		pe.Rate = 12
		pe.Speed = NumberRange.new(1.2, 2.8)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.LightEmission = 0.65
		pe.Parent = built.Body
		return false
	elseif evolutionTier == "CosmicPrismatic" then
		built.Body.Material = Enum.Material.Neon
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "CosmicPrismaticShards"
		pe.Color = ColorSequence.new(Color3.fromRGB(255, 224, 72), Color3.fromRGB(68, 240, 255))
		pe.Size = NumberSequence.new(0.36 * scale, 0)
		pe.Lifetime = NumberRange.new(0.55, 1.0)
		pe.Rate = 16
		pe.Speed = NumberRange.new(1.6, 3.4)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.LightEmission = 0.95
		pe.Parent = built.Body
		return true
	end
	return false
end

local function buildBuddyFor(payload: ActiveBuddyVisualPayload)
	local userId = payload.UserId
	destroyBuddy(userId)

	if not payload.PetUid or not payload.Name or not payload.Rarity then
		return
	end

	local folder = ensureBuddyFolder()
	local naturalScale =
		PetVisualBuilder.GetPetScale(payload.Rarity, payload.WeightKg, payload.IsHuge)
	local shoulderScale = math.clamp(naturalScale * 0.62, 0.58, MAX_SHOULDER_SCALE)

	local built = PetVisualBuilder.Build(folder, payload.Name, payload.Rarity, {
		ModelName = string.format("ActiveBuddy_%d", userId),
		ScaleOverride = shoulderScale,
		WeightKg = payload.WeightKg,
		IsHuge = payload.IsHuge,
	})
	sanitizeNoPhysics(built.Model)

	local isPrismatic = applyEvolutionFlair(built, payload.EvolutionTier, shoulderScale)

	local auraModel: Model? = nil
	local auraParts: { PetVisualBuilder.AuraSubPart } = {}
	if typeof(payload.Mutation) == "string" and PetVisualBuilder.HasAura(payload.Mutation) then
		auraModel, auraParts =
			PetVisualBuilder.BuildMutationAura(folder, payload.Mutation, shoulderScale, 0)
		if auraModel then
			sanitizeNoPhysics(auraModel)
		end
	end

	-- Lv 99 Ascended Golden Crown (zero Highlight!)
	local crownPart: Part? = nil
	local crownOffset: CFrame? = nil
	if typeof(payload.Level) == "number" and payload.Level >= 99 then
		local crown = Instance.new("Part")
		crown.Name = "Lv99AscendedCrown"
		crown.Shape = Enum.PartType.Cylinder
		crown.Size = Vector3.new(0.42 * shoulderScale, 1.15 * shoulderScale, 1.15 * shoulderScale)
		crown.Color = Color3.fromRGB(255, 218, 56)
		crown.Material = Enum.Material.Neon
		crown.Anchored = true
		crown.CanCollide = false
		crown.CanTouch = false
		crown.CanQuery = false
		crown.CastShadow = false
		crown.Parent = built.Model
		crownPart = crown
		crownOffset = CFrame.new(0, 3.35 * shoulderScale, -0.45 * shoulderScale)
			* CFrame.Angles(0, 0, math.rad(90))
	end

	buddiesByUserId[userId] = {
		UserId = userId,
		Payload = payload,
		Model = built.Model,
		AuraModel = auraModel,
		Parts = built.Parts,
		AuraParts = auraParts,
		CrownPart = crownPart,
		CrownOffset = crownOffset,
		CurrentCFrame = CFrame.new(0, -500, 0),
		InitializedPos = false,
		Phase = (userId % 31) * 0.37,
		IsCosmicPrismatic = isPrismatic,
		PrismaticBody = if isPrismatic then built.Body else nil,
	}
end

local function stepBuddies(dt: number)
	if next(buddiesByUserId) == nil then
		return
	end

	local now = os.clock()
	local alpha = 1 - math.exp(-LERP_RATE * math.min(dt, 0.1))
	local writeCount = 0

	for userId, entry in buddiesByUserId do
		local owner = Players:GetPlayerByUserId(userId)
		local char = if owner then owner.Character else nil
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if not owner or not root or not root:IsA("BasePart") then
			continue
		end

		local bobY = math.sin(now * 4.0 + entry.Phase) * 0.45
		local targetCf = root.CFrame
			* CFrame.new(SHOULDER_OFFSET.X, SHOULDER_OFFSET.Y + bobY, SHOULDER_OFFSET.Z)
		if not entry.InitializedPos then
			entry.CurrentCFrame = targetCf
			entry.InitializedPos = true
		else
			entry.CurrentCFrame = entry.CurrentCFrame:Lerp(targetCf, alpha)
		end

		if entry.IsCosmicPrismatic and entry.PrismaticBody and entry.PrismaticBody.Parent then
			local hue = (now * 0.35 + entry.Phase) % 1
			entry.PrismaticBody.Color = Color3.fromHSV(hue, 0.78, 1.0)
		end

		local baseCf = entry.CurrentCFrame
		for i = 1, #entry.Parts do
			local sub = entry.Parts[i]
			if sub.Part.Parent then
				writeCount += 1
				partsScratch[writeCount] = sub.Part
				cframesScratch[writeCount] = baseCf * sub.Offset
			end
		end

		for i = 1, #entry.AuraParts do
			local a = entry.AuraParts[i]
			if a.Part.Parent then
				writeCount += 1
				partsScratch[writeCount] = a.Part
				cframesScratch[writeCount] = baseCf
					* CFrame.Angles(0, now * a.SpinSpeed, 0)
					* a.Offset
			end
		end

		if entry.CrownPart and entry.CrownOffset and entry.CrownPart.Parent then
			writeCount += 1
			partsScratch[writeCount] = entry.CrownPart
			cframesScratch[writeCount] = baseCf * entry.CrownOffset
		end
	end

	if writeCount > 0 then
		for j = #partsScratch, writeCount + 1, -1 do
			partsScratch[j] = nil
			cframesScratch[j] = nil
		end
		Workspace:BulkMoveTo(partsScratch, cframesScratch, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local ActiveBuddyController = {
	Order = 67,
}

function ActiveBuddyController.Init()
	if initialized then
		return
	end
	initialized = true
end

function ActiveBuddyController.Start()
	globalJanitor:Add(Players.PlayerRemoving:Connect(function(player: Player)
		destroyBuddy(player.UserId)
	end))

	globalJanitor:Add(RunService.RenderStepped:Connect(stepBuddies))

	task.spawn(function()
		local syncRemote = Remotes.WaitForEvent(Remotes.EventNames.ActiveBuddySyncEvent, 20)
		if syncRemote then
			globalJanitor:Add(syncRemote.OnClientEvent:Connect(function(payload: any)
				if typeof(payload) ~= "table" or typeof(payload.UserId) ~= "number" then
					return
				end
				buildBuddyFor(payload :: ActiveBuddyVisualPayload)
			end))
		end
	end)
end

return table.freeze(ActiveBuddyController)
