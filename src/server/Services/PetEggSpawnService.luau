--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local PetEggs = require(DataFolder:WaitForChild("PetEggs") :: ModuleScript)
local PetsData = require(DataFolder:WaitForChild("Pets") :: ModuleScript)
local WorldsData = require(DataFolder:WaitForChild("Worlds") :: ModuleScript)

local FlowMomentumService =
	require(script.Parent:WaitForChild("FlowMomentumService") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)
local ShopService = require(script.Parent:WaitForChild("ShopService") :: ModuleScript)

type ActiveEgg = {
	Id: string,
	WorldId: string,
	Def: PetEggs.PetEggDef,
	Part: Part,
	BasePosition: Vector3,
	Phase: number,
	SpawnedAt: number,
	Claimed: boolean,
	Connections: { RBXScriptConnection },
}

local EGG_FOLDER_NAME = "WorldPetEggs"
local EGG_TAG = "WorldPetEgg"
local MAX_EGGS_PER_WORLD = 3
local EGG_LIFETIME_SECONDS = 50
local EGG_RESPAWN_DELAY_SECONDS = 12
local MAX_HATCH_DISTANCE = 18
local EXCLUDE_SPAWN_RADIUS = 30

local EXCLUDED_TAGS = {
	"StageHazardFloor",
	"StageFinishPortal",
	"KillBrick",
	"BossTrigger",
	"WorldPortal",
	"SpeedPad",
	"BouncePad",
	"MovingPlatform",
	"Coin",
	"ItemBox",
	"Kapustochka",
	"PatrikNpc",
}

local rng = Random.new()
local eggCounter = 0
local animClock = 0
local shuttingDown = false

local activeEggs: { ActiveEgg } = {}
local eggsPerWorld: { [string]: number } = {}
local bulkParts: { BasePart } = {}
local bulkCFrames: { CFrame } = {}
local globalConnections: { RBXScriptConnection } = {}
local maintainThread: thread? = nil

local hatchedRemote: RemoteEvent? = nil
local memeEventRemote: RemoteEvent? = nil

local function getOrCreateEggFolder(): Folder
	local existing = Workspace:FindFirstChild(EGG_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = EGG_FOLDER_NAME
	folder.Parent = Workspace
	return folder
end

local function isExcludedPart(part: BasePart): boolean
	for _, tagName in EXCLUDED_TAGS do
		if CollectionService:HasTag(part, tagName) then
			return true
		end
	end
	return false
end

local function findWorldLandmarks(worldInst: Instance): { Vector3 }
	local landmarks: { Vector3 } = {}
	for _, desc in worldInst:GetDescendants() do
		if desc:IsA("BasePart") then
			if
				desc.Name == "Spawn"
				or desc.Name == "SpawnLocation"
				or CollectionService:HasTag(desc, "StageFinishPortal")
				or CollectionService:HasTag(desc, "BossTrigger")
			then
				table.insert(landmarks, desc.Position)
			end
		end
	end
	return landmarks
end

local function isNearAnyLandmark(pos: Vector3, landmarks: { Vector3 }): boolean
	for _, lm in landmarks do
		local dx = pos.X - lm.X
		local dz = pos.Z - lm.Z
		if (dx * dx + dz * dz) < (EXCLUDE_SPAWN_RADIUS * EXCLUDE_SPAWN_RADIUS) then
			return true
		end
	end
	return false
end

local function collectCandidateDecks(worldId: string): { BasePart }
	local worldsFolder = Workspace:FindFirstChild("Worlds")
	if not worldsFolder then
		return {}
	end
	local worldInst = worldsFolder:FindFirstChild(worldId)
	if not worldInst then
		return {}
	end

	local searchRoot: Instance = worldInst:FindFirstChild("Course") or worldInst
	local landmarks = findWorldLandmarks(worldInst)
	local decks: { BasePart } = {}

	for _, desc in searchRoot:GetDescendants() do
		if
			desc:IsA("Part")
			and desc.Shape == Enum.PartType.Block
			and desc.Anchored
			and desc.CanCollide
			and desc.Transparency < 0.5
			and desc.Size.X >= 10
			and desc.Size.Z >= 10
			and desc.Size.Y <= 6
			and not isExcludedPart(desc)
		then
			local upDot = desc.CFrame.UpVector.Y
			if upDot > 0.95 and not isNearAnyLandmark(desc.Position, landmarks) then
				table.insert(decks, desc)
			end
		end
	end

	return decks
end

local function getCharacterRoot(player: Player): BasePart?
	local char = player.Character
	if not char then
		return nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function getPlayerFromHit(hit: BasePart): Player?
	local model = hit.Parent
	if not model or not model:IsA("Model") then
		return nil
	end
	return Players:GetPlayerFromCharacter(model)
end

local function updateEggCountAttribute()
	Workspace:SetAttribute("ActivePetEggCount", #activeEggs)
end

local function destroyEgg(egg: ActiveEgg)
	for _, conn in egg.Connections do
		conn:Disconnect()
	end
	table.clear(egg.Connections)

	if egg.Part.Parent then
		egg.Part:Destroy()
	end

	local cur = eggsPerWorld[egg.WorldId] or 0
	eggsPerWorld[egg.WorldId] = math.max(0, cur - 1)

	for i = #activeEggs, 1, -1 do
		if activeEggs[i] == egg then
			table.remove(activeEggs, i)
			break
		end
	end
	updateEggCountAttribute()
end

local spawnEggInWorld: (worldId: string) -> boolean

local function tryHatchEgg(player: Player, egg: ActiveEgg)
	if egg.Claimed or not egg.Part.Parent then
		return
	end
	if not RateLimitGuard.Allow(player, "HatchWorldEgg", 0.5) then
		return
	end

	local root = getCharacterRoot(player)
	if not root then
		return
	end
	if (root.Position - egg.Part.Position).Magnitude > MAX_HATCH_DISTANCE then
		return
	end

	egg.Claimed = true
	local eggDef = egg.Def
	local worldId = egg.WorldId
	destroyEgg(egg)

	local petId = PetEggs.RollPetFromEgg(eggDef, rng)
	local petDef = PetsData.GetById(petId)
	local petName = if petDef then petDef.DisplayName else petId
	local rarity = if petDef then petDef.Rarity else eggDef.Rarity

	ShopService.GrantBossDrop(player, "Pet", petId)
	FlowMomentumService.AddSurge(player, 0.3)

	local prevHatched = player:GetAttribute("EggsHatched")
	local nextHatched = (if typeof(prevHatched) == "number" then prevHatched else 0) + 1
	player:SetAttribute("EggsHatched", nextHatched)

	PlayerDataService.SendToast(
		player,
		"Unlock",
		string.format("HATCHED %s: %s (%s)!", eggDef.DisplayName, petName, rarity)
	)

	if hatchedRemote and player.Parent == Players then
		hatchedRemote:FireClient(player, {
			EggId = eggDef.Id,
			EggName = eggDef.DisplayName,
			EggColor = eggDef.ShellColor,
			AccentColor = eggDef.AccentColor,
			PetId = petId,
			PetName = petName,
			Rarity = rarity,
			PatrikQuote = eggDef.HatchQuote,
		})
	end

	if memeEventRemote and player.Parent == Players then
		memeEventRemote:FireClient(player, {
			Kind = "PetEggHatch",
			Caption = eggDef.HatchQuote,
			Amount = 1,
		})
	end

	task.delay(EGG_RESPAWN_DELAY_SECONDS, function()
		if not shuttingDown then
			spawnEggInWorld(worldId)
		end
	end)
end

spawnEggInWorld = function(worldId: string): boolean
	if (eggsPerWorld[worldId] or 0) >= MAX_EGGS_PER_WORLD then
		return false
	end

	local decks = collectCandidateDecks(worldId)
	if #decks == 0 then
		return false
	end

	local deck = decks[rng:NextInteger(1, #decks)]
	local halfX = math.max(1, deck.Size.X * 0.32)
	local halfZ = math.max(1, deck.Size.Z * 0.32)
	local localOffset = Vector3.new(
		rng:NextNumber(-halfX, halfX),
		deck.Size.Y * 0.5 + 2.8,
		rng:NextNumber(-halfZ, halfZ)
	)
	local spawnPos = deck.CFrame:PointToWorldSpace(localOffset)

	-- Avoid spawning right on top of another egg
	for _, other in activeEggs do
		if other.WorldId == worldId and (other.BasePosition - spawnPos).Magnitude < 16 then
			return false
		end
	end

	local eggDef = PetEggs.RollEggForWorld(worldId, rng)
	eggCounter += 1
	local eggId = string.format("%s_Egg_%d", worldId, eggCounter)

	local part = Instance.new("Part")
	part.Name = eggId
	part.Size = Vector3.new(3.2, 4.2, 3.2)
	part.Color = eggDef.ShellColor
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CFrame = CFrame.new(spawnPos)

	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = Vector3.new(0.84, 1.12, 0.84)
	mesh.Parent = part

	local light = Instance.new("PointLight")
	light.Color = eggDef.GlowColor
	light.Range = 16
	light.Brightness = 1.8
	light.Parent = part

	local gui = Instance.new("BillboardGui")
	gui.Name = "EggSign"
	gui.Size = UDim2.fromOffset(175, 44)
	gui.StudsOffset = Vector3.new(0, 3.5, 0)
	gui.MaxDistance = 95
	gui.AlwaysOnTop = false
	gui.Parent = part

	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 0.58)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.Text = eggDef.DisplayName
	title.TextColor3 = eggDef.ShellColor
	title.TextStrokeTransparency = 0.2
	title.TextScaled = true
	title.Parent = gui

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.fromScale(1, 0.42)
	sub.Position = UDim2.fromScale(0, 0.58)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.GothamBold
	sub.Text = "Touch or [E] to Hatch!"
	sub.TextColor3 = Color3.fromRGB(255, 255, 255)
	sub.TextStrokeTransparency = 0.3
	sub.TextScaled = true
	sub.Parent = gui

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Hatch"
	prompt.ObjectText = eggDef.DisplayName
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = part

	part:SetAttribute("WorldId", worldId)
	part:SetAttribute("EggId", eggDef.Id)
	part:SetAttribute("Rarity", eggDef.Rarity)
	part.Parent = getOrCreateEggFolder()
	CollectionService:AddTag(part, EGG_TAG)

	local egg: ActiveEgg = {
		Id = eggId,
		WorldId = worldId,
		Def = eggDef,
		Part = part,
		BasePosition = spawnPos,
		Phase = rng:NextNumber(0, math.pi * 2),
		SpawnedAt = os.clock(),
		Claimed = false,
		Connections = {},
	}

	table.insert(
		egg.Connections,
		part.Touched:Connect(function(hit: BasePart)
			local player = getPlayerFromHit(hit)
			if player then
				tryHatchEgg(player, egg)
			end
		end)
	)
	table.insert(
		egg.Connections,
		prompt.Triggered:Connect(function(player: Player)
			tryHatchEgg(player, egg)
		end)
	)

	table.insert(activeEggs, egg)
	eggsPerWorld[worldId] = (eggsPerWorld[worldId] or 0) + 1
	updateEggCountAttribute()
	return true
end

local function stepEggAnimation(dt: number)
	local count = #activeEggs
	if count == 0 or dt <= 0 then
		return
	end

	animClock += dt
	table.clear(bulkParts)
	table.clear(bulkCFrames)

	local writeIdx = 0
	for i = 1, count do
		local egg = activeEggs[i]
		if not egg.Claimed and egg.Part.Parent then
			local bobY = math.sin(animClock * 2.6 + egg.Phase) * 0.65
			local yaw = animClock * 1.4 + egg.Phase
			writeIdx += 1
			bulkParts[writeIdx] = egg.Part
			bulkCFrames[writeIdx] = CFrame.new(egg.BasePosition + Vector3.new(0, bobY, 0))
				* CFrame.Angles(0, yaw, math.sin(animClock * 2.0 + egg.Phase) * 0.08)
		end
	end

	if writeIdx > 0 then
		Workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function populateAllWorlds()
	for _, worldDef in WorldsData.List do
		local attempts = 0
		while (eggsPerWorld[worldDef.Id] or 0) < MAX_EGGS_PER_WORLD and attempts < 10 do
			attempts += 1
			spawnEggInWorld(worldDef.Id)
		end
	end
end

local PetEggSpawnService = {
	Order = 39,
}

function PetEggSpawnService.GetActiveEggCount(): number
	return #activeEggs
end

function PetEggSpawnService.Init()
	hatchedRemote = Registry.GetOrCreateEvent("PetEggHatched")
	memeEventRemote = Registry.GetOrCreateEvent("PatrikMemeEvent")
end

function PetEggSpawnService.Start()
	table.insert(globalConnections, RunService.Heartbeat:Connect(stepEggAnimation))

	if maintainThread then
		return
	end

	maintainThread = task.spawn(function()
		-- Allow world builders to finish populating Workspace.Worlds
		task.wait(1.2)
		if shuttingDown then
			return
		end
		populateAllWorlds()

		while not shuttingDown do
			task.wait(10)
			if shuttingDown then
				break
			end

			local now = os.clock()
			for i = #activeEggs, 1, -1 do
				local egg = activeEggs[i]
				if (now - egg.SpawnedAt) >= EGG_LIFETIME_SECONDS then
					destroyEgg(egg)
				end
			end

			populateAllWorlds()
		end
	end)
end

function PetEggSpawnService.OnPlayerAdded(player: Player)
	if player:GetAttribute("EggsHatched") == nil then
		player:SetAttribute("EggsHatched", 0)
	end
end

function PetEggSpawnService.OnPlayerRemoving(_player: Player) end

function PetEggSpawnService.OnShutdown()
	shuttingDown = true
	if maintainThread then
		task.cancel(maintainThread)
		maintainThread = nil
	end
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)

	for i = #activeEggs, 1, -1 do
		destroyEgg(activeEggs[i])
	end
end

return table.freeze(PetEggSpawnService)
