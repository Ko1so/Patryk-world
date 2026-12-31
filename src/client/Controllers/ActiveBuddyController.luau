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
local SettingsController = require(script.Parent:WaitForChild("SettingsController") :: ModuleScript)

local HatchPetIdle =
	require(script.Parent.Parent:WaitForChild("Hatch"):WaitForChild("HatchPetIdle") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type ActiveBuddyVisualPayload = PupupomppuTypes.ActiveBuddyVisualPayload

type BuddyEntry = {
	UserId: number,
	Payload: ActiveBuddyVisualPayload,
	Model: Model,
	AuraModel: Model?,
	Parts: { PetVisualBuilder.PetSubPart },
	AuraParts: { PetVisualBuilder.AuraSubPart },
	CurrentCFrame: CFrame,
	InitializedPos: boolean,
	Phase: number,
	PrismaticParts: { BasePart }?,
	Idle: HatchPetIdle.Idle?,
}

local MAX_SHOULDER_SCALE = 1.75
local SHOULDER_OFFSET = Vector3.new(3.2, 2.2, 2.4)
local LERP_RATE = 10.5
-- Buddies further from the camera than this keep their last pose
local IDLE_DISTANCE = 90

local globalJanitor = Janitor.new()
local buddyFolder: Folder? = nil
local buddiesByUserId: { [number]: BuddyEntry } = {}
-- Kept also for hidden buddies, so the setting can bring them back
local payloadsByUserId: { [number]: ActiveBuddyVisualPayload } = {}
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
	buddiesByUserId[userId] = nil
end

local function buildBuddyFor(payload: ActiveBuddyVisualPayload)
	local userId = payload.UserId
	destroyBuddy(userId)
	payloadsByUserId[userId] = payload

	if userId ~= Players.LocalPlayer.UserId and not SettingsController.Get("OtherPets") then
		return
	end
	if not payload.PetUid or not payload.Name or not payload.Rarity then
		return
	end

	local folder = ensureBuddyFolder()
	local naturalScale =
		PetVisualBuilder.GetPetScale(payload.Rarity, payload.WeightKg, payload.IsHuge)
	local shoulderScale = math.clamp(naturalScale * 0.62, 0.58, MAX_SHOULDER_SCALE)

	-- PetVisualBuilder owns DarkMatter (10x), CosmicPrismatic (20x) & Lv 99 Ascended Crown VFX (0 raw Highlights)
	local built = PetVisualBuilder.Build(folder, payload.Name, payload.Rarity, {
		ModelName = string.format("ActiveBuddy_%d", userId),
		ScaleOverride = shoulderScale,
		WeightKg = payload.WeightKg,
		IsHuge = payload.IsHuge,
		EvolutionTier = payload.EvolutionTier,
		Level = payload.Level,
	})
	sanitizeNoPhysics(built.Model)

	local auraModel: Model? = nil
	local auraParts: { PetVisualBuilder.AuraSubPart } = {}
	if typeof(payload.Mutation) == "string" and PetVisualBuilder.HasAura(payload.Mutation) then
		auraModel, auraParts =
			PetVisualBuilder.BuildMutationAura(folder, payload.Mutation, shoulderScale, 0)
		if auraModel then
			sanitizeNoPhysics(auraModel)
		end
	end

	local phase = (userId % 31) * 0.37
	buddiesByUserId[userId] = {
		UserId = userId,
		Payload = payload,
		Model = built.Model,
		AuraModel = auraModel,
		Parts = built.Parts,
		AuraParts = auraParts,
		CurrentCFrame = CFrame.new(0, -500, 0),
		InitializedPos = false,
		Phase = phase,
		PrismaticParts = built.PrismaticParts,
		Idle = HatchPetIdle.New(built, phase),
	}
end

local function stepBuddies(dt: number)
	if next(buddiesByUserId) == nil then
		return
	end

	local now = os.clock()
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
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

		if entry.PrismaticParts then
			PetVisualBuilder.StepPrismaticColor(entry.PrismaticParts, now, entry.Phase)
		end

		local baseCf = entry.CurrentCFrame
		if entry.Idle and (baseCf.Position - eye).Magnitude < IDLE_DISTANCE then
			entry.Idle.Step(now)
		end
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
		payloadsByUserId[player.UserId] = nil
	end))
	SettingsController.Observe("OtherPets", function()
		for userId, payload in payloadsByUserId do
			if userId ~= Players.LocalPlayer.UserId then
				buildBuddyFor(payload)
			end
		end
	end)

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
