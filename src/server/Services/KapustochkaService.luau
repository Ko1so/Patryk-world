--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local ConfigFolder = Shared:WaitForChild("Config")
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local PupuRemotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local PatrikQuests = require(DataFolder:WaitForChild("PatrikQuests") :: ModuleScript)

local FlowMomentumService =
	require(script.Parent:WaitForChild("FlowMomentumService") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)

type PlayerKapustochkaState = {
	HeldCount: number,
	TotalCollected: number,
	GoldenCollected: number,
	ClaimedQuests: { [string]: boolean },
}

local KAPUSTOCHKA_TAG = "Kapustochka"
local PATRIK_NPC_TAG = "PatrikNpc"
local RESPAWN_SECONDS = 25
local MAX_PICKUP_DISTANCE = 20
local MAX_TURNIN_DISTANCE = 26

local PUPU_NORMAL_LETTUCE_CASH = 35
local PUPU_NORMAL_LETTUCE_POWER = 2
local PUPU_GOLDEN_LETTUCE_CASH = 125
local PUPU_GOLDEN_LETTUCE_POWER = 6
local LETTUCE_WAYPOINT_STRIDE = 4
local LETTUCE_SWEEP_INTERVAL = 0.1

local cachedEventBus: any = nil
local checkedEventBus = false

local function getGameEventBus(): any
	if checkedEventBus then
		return cachedEventBus
	end
	checkedEventBus = true
	local inst = script.Parent:FindFirstChild("GameEventBus")
	if inst and inst:IsA("ModuleScript") then
		local ok, mod = pcall(require, inst)
		if ok and typeof(mod) == "table" then
			cachedEventBus = mod
		end
	end
	return cachedEventBus
end

-- [M15 DEV 1] Active Buddy expands run-track Kapustochka pickup magnet from 6 studs -> 18 studs!
local function getPlayerMagnetRadius(player: Player): number
	local buddyId = player:GetAttribute("ActiveBuddyPetId")
	if typeof(buddyId) == "string" and #buddyId > 0 then
		return GameConfig.BuddyKapustochkaMagnetStuds
	end
	return GameConfig.BaseKapustochkaMagnetStuds
end

type CachedRunLettuce = {
	Model: Model,
	Core: BasePart,
	Position: Vector3,
}

local playerStates: { [Player]: PlayerKapustochkaState } = {}
local nodeCooldowns: { [Player]: { [string]: number } } = {}
local nodeParts: { [Instance]: RBXScriptConnection } = {}
local runLettuceCache: { CachedRunLettuce } = {}
local globalConnections: { RBXScriptConnection } = {}

local memeEventRemote: RemoteEvent? = nil
local questStateRemote: RemoteEvent? = nil
local collectibleCollectedRemote: RemoteEvent? = nil
local pupuNoticeRemote: RemoteEvent? = nil

local function getPlayerFromHit(hit: BasePart): Player?
	local model = hit.Parent
	if not model or not model:IsA("Model") then
		return nil
	end
	return Players:GetPlayerFromCharacter(model)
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

local function resolvePart(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	if inst:IsA("Model") then
		return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart")
	end
	return nil
end

local function getOrCreateState(player: Player): PlayerKapustochkaState
	local existing = playerStates[player]
	if existing then
		return existing
	end
	local created: PlayerKapustochkaState = {
		HeldCount = 0,
		TotalCollected = 0,
		GoldenCollected = 0,
		ClaimedQuests = {},
	}
	playerStates[player] = created
	return created
end

local function countTotalBossKills(player: Player): number
	local profile = PlayerDataService.GetProfile(player)
	if not profile then
		return 0
	end
	local total = 0
	for _, count in profile.DefeatedBosses do
		total += count
	end
	return total
end

local function getQuestProgress(player: Player, def: PatrikQuests.PatrikQuestDef): number
	local state = getOrCreateState(player)
	if def.GoalKind == "Kapustochka" then
		return state.TotalCollected
	elseif def.GoalKind == "GoldenKapustochka" then
		return state.GoldenCollected
	else
		return countTotalBossKills(player)
	end
end

local function syncState(player: Player)
	local state = getOrCreateState(player)
	player:SetAttribute("KapustochkaCount", state.HeldCount)
	player:SetAttribute("TotalKapustochka", state.TotalCollected)
	player:SetAttribute("GoldenKapustochka", state.GoldenCollected)

	if questStateRemote and player.Parent == Players then
		local progressMap: { [string]: number } = {}
		for _, def in PatrikQuests.List do
			progressMap[def.Id] = math.min(def.GoalCount, getQuestProgress(player, def))
		end
		questStateRemote:FireClient(player, {
			HeldCount = state.HeldCount,
			TotalCollected = state.TotalCollected,
			GoldenCollected = state.GoldenCollected,
			Progress = progressMap,
			Claimed = state.ClaimedQuests,
		})
	end
end

local function isNearAnyPatrikNpc(player: Player): boolean
	local root = getCharacterRoot(player)
	if not root then
		return false
	end

	local tagged = CollectionService:GetTagged(PATRIK_NPC_TAG)
	if #tagged == 0 then
		-- Graceful fallback if no Patrik NPC exists in a minimal test place
		return true
	end

	for _, npc in tagged do
		local part = resolvePart(npc)
		if part and (part.Position - root.Position).Magnitude <= MAX_TURNIN_DISTANCE then
			return true
		end
	end
	return false
end

local function fireMemeEvent(player: Player, kind: string, caption: string, amount: number?)
	if memeEventRemote and player.Parent == Players then
		memeEventRemote:FireClient(player, {
			Kind = kind,
			Caption = caption,
			Amount = amount or 1,
		})
	end
end

local function collectKapustochka(player: Player, inst: Instance, part: BasePart)
	local root = getCharacterRoot(player)
	if not root then
		return
	end

	local maxDist = math.max(MAX_PICKUP_DISTANCE, getPlayerMagnetRadius(player) + 4)
	if (root.Position - part.Position).Magnitude > maxDist then
		return
	end

	local rawNodeId = inst:GetAttribute("NodeId")
	local nodeId = if typeof(rawNodeId) == "string" and rawNodeId ~= ""
		then rawNodeId
		else inst:GetFullName()

	local perPlayer = nodeCooldowns[player]
	if not perPlayer then
		perPlayer = {}
		nodeCooldowns[player] = perPlayer
	end

	local now = os.clock()
	if now < (perPlayer[nodeId] or 0) then
		return
	end
	perPlayer[nodeId] = now + RESPAWN_SECONDS

	local isGolden = inst:GetAttribute("IsGolden") == true
	local rawVal = inst:GetAttribute("Value")
	local value = if typeof(rawVal) == "number"
			and rawVal == rawVal
			and rawVal > 0
		then math.floor(rawVal)
		else (if isGolden then 3 else 1)

	local state = getOrCreateState(player)
	state.HeldCount += value
	state.TotalCollected += value
	if isGolden then
		state.GoldenCollected += 1
	end

	local isPupu = Workspace:FindFirstChild("World") ~= nil

	if isPupu then
		local cashGain = if isGolden then PUPU_GOLDEN_LETTUCE_CASH else PUPU_NORMAL_LETTUCE_CASH
		local powerGain = if isGolden then PUPU_GOLDEN_LETTUCE_POWER else PUPU_NORMAL_LETTUCE_POWER
		PlotAndEconomyService.AddCash(player, cashGain)
		PlotAndEconomyService.AddJumpPower(player, powerGain)
		-- [M15 DEV 1] Emit KapustochkaCollected so DEV 2 adds to Overclock/XP fuel inventory & PlayerXP!
		local bus = getGameEventBus()
		if bus and typeof(bus.Fire) == "function" then
			pcall(bus.Fire, "KapustochkaCollected", player, isGolden, 1)
		end
	else
		FlowMomentumService.AddSurge(player, 0.28)
	end
	syncState(player)

	if collectibleCollectedRemote and player.Parent == Players then
		collectibleCollectedRemote:FireClient(player, {
			Target = inst,
			NodeId = nodeId,
			Kind = if isGolden then "GoldenKapustochka" else "Kapustochka",
			RespawnSeconds = RESPAWN_SECONDS,
		})
	end

	local caption = if isGolden then "GOLDEN LETTUCE! (+3)" else string.format("LETTUCE +%d", value)
	fireMemeEvent(
		player,
		if isGolden then "GoldenKapustochka" else "KapustochkaPickup",
		caption,
		value
	)

	if isPupu then
		if pupuNoticeRemote and player.Parent == Players then
			local cashGain = if isGolden then PUPU_GOLDEN_LETTUCE_CASH else PUPU_NORMAL_LETTUCE_CASH
			pupuNoticeRemote:FireClient(player, {
				Message = if isGolden
					then string.format(
						"Golden cabbage! +$%d, %d for Patrik",
						cashGain,
						state.HeldCount
					)
					else string.format(
						"Cabbage! +$%d, %d for Patrik",
						cashGain,
						state.HeldCount
					),
				AccentColor = if isGolden
					then Color3.fromRGB(255, 214, 62)
					else Color3.fromRGB(82, 244, 128),
			})
		end
	else
		PlayerDataService.SendToast(
			player,
			"Reward",
			if isGolden
				then "Golden Kapustochka! (+3) Bring to Patrik."
				else string.format("Kapustochka +%d! Bring to Patrik.", value)
		)
	end
end

local function buildLettuceModel(
	parent: Instance,
	nodeId: string,
	pos: Vector3,
	isGolden: boolean
): Model
	local model = Instance.new("Model")
	model.Name = nodeId
	model:SetAttribute("NodeId", nodeId)
	model:SetAttribute("IsGolden", isGolden)
	model:SetAttribute("Value", if isGolden then 3 else 1)
	model.Parent = parent

	local coreColor = if isGolden
		then Color3.fromRGB(255, 224, 72)
		else Color3.fromRGB(96, 238, 108)
	local leafColor = if isGolden then Color3.fromRGB(246, 186, 42) else Color3.fromRGB(54, 198, 72)
	local scale = if isGolden then 1.25 else 1.0

	-- Crisp inner lettuce core (PrimaryPart / Touch trigger)
	local core = Instance.new("Part")
	core.Name = "LettuceCore"
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.new(2.2, 2.0, 2.2) * scale
	core.CFrame = CFrame.new(pos)
	core.Color = coreColor
	core.Material = Enum.Material.Neon
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CastShadow = false
	core.Parent = model
	model.PrimaryPart = core

	-- 4 layered stylized outer lettuce leaves wrapping the glowing core!
	for i = 0, 3 do
		local ang = i * (math.pi * 0.5)
		local leaf = Instance.new("Part")
		leaf.Name = "Leaf_" .. tostring(i + 1)
		leaf.Shape = Enum.PartType.Ball
		leaf.Size = Vector3.new(1.85, 1.55, 0.85) * scale
		leaf.CFrame = CFrame.new(pos)
			* CFrame.Angles(0, ang, 0)
			* CFrame.new(0, 0.1 * scale, -0.85 * scale)
			* CFrame.Angles(math.rad(-22), 0, 0)
		leaf.Color = leafColor
		leaf.Material = Enum.Material.SmoothPlastic
		leaf.Anchored = true
		leaf.CanCollide = false
		leaf.CanQuery = false
		leaf.CanTouch = false
		leaf.CastShadow = false
		leaf.Parent = model
	end

	local light = Instance.new("PointLight")
	light.Color = coreColor
	light.Brightness = if isGolden then 2.4 else 1.4
	light.Range = if isGolden then 18 else 12
	light.Shadows = false
	light.Parent = core

	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Color = ColorSequence.new(coreColor, Color3.fromRGB(255, 255, 255))
	sparkle.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45 * scale),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparkle.Lifetime = NumberRange.new(0.5, 0.9)
	sparkle.Rate = if isGolden then 14 else 7
	sparkle.Speed = NumberRange.new(1.5, 3.8)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.LightEmission = 0.9
	sparkle.Parent = core

	CollectionService:AddTag(model, KAPUSTOCHKA_TAG)
	return model
end

local function populateRunZoneLettuces()
	local world = Workspace:FindFirstChild("World")
	if not world then
		return
	end
	local wpFolder = world:FindFirstChild("TrackWaypoints")
	if not wpFolder then
		return
	end

	local existing = world:FindFirstChild("RunLettuces")
	if existing then
		existing:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "RunLettuces"
	folder.Parent = world

	local nodes: { { Order: number, Part: BasePart } } = {}
	for _, child in wpFolder:GetChildren() do
		if child:IsA("BasePart") then
			local ord = child:GetAttribute("Order")
			if typeof(ord) == "number" and ord >= 1 then
				table.insert(nodes, { Order = math.floor(ord), Part = child })
			end
		end
	end
	table.sort(nodes, function(a, b)
		return a.Order < b.Order
	end)

	local laneOffsets = { 0, -6, 6, -4, 4 }
	table.clear(runLettuceCache)
	local spawnedCount = 0
	for i = 3, #nodes, LETTUCE_WAYPOINT_STRIDE do
		local entry = nodes[i]
		spawnedCount += 1
		local isGolden = (spawnedCount % 5) == 0
		local lateral = laneOffsets[((spawnedCount - 1) % #laneOffsets) + 1]
		local floorAttr = entry.Part:GetAttribute("FloorY")
		local baseY = if typeof(floorAttr) == "number"
			then (floorAttr :: number) + 3.4
			else entry.Part.Position.Y + 1.2
		local pos = Vector3.new(entry.Part.Position.X + lateral, baseY, entry.Part.Position.Z)
		local nodeId = string.format("RunLettuce_%03d", spawnedCount)
		local model = buildLettuceModel(folder, nodeId, pos, isGolden)
		if model.PrimaryPart then
			table.insert(runLettuceCache, {
				Model = model,
				Core = model.PrimaryPart,
				Position = pos,
			})
		end
	end

	-- [M20-01] Hand-placed lines on the fast routes: invisible parts, "Golden" attribute optional
	for index, point in CollectionService:GetTagged(PupuRemotes.Tags.TrackLettucePoint) do
		if point:IsA("BasePart") and point:IsDescendantOf(world) then
			local nodeId = string.format("RunLettuceLine_%03d", index)
			local isGolden = point:GetAttribute("Golden") == true
			local model = buildLettuceModel(folder, nodeId, point.Position, isGolden)
			if model.PrimaryPart then
				table.insert(runLettuceCache, {
					Model = model,
					Core = model.PrimaryPart,
					Position = point.Position,
				})
			end
		end
	end
end

local function bindKapustochka(inst: Instance)
	if nodeParts[inst] then
		return
	end
	local part = resolvePart(inst)
	if not part then
		return
	end

	nodeParts[inst] = part.Touched:Connect(function(hit: BasePart)
		local player = getPlayerFromHit(hit)
		if not player then
			return
		end
		collectKapustochka(player, inst, part)
	end)
end

local function onRequestTurnInKapustochka(player: Player, _payload: unknown)
	if
		not RateLimitGuard.Allow(player, "TurnInKapustochka", Config.DefaultActionCooldownSeconds)
	then
		return
	end

	if not isNearAnyPatrikNpc(player) then
		PlayerDataService.SendToast(player, "Info", "Walk up to Patrik to offer Kapustochka.")
		return
	end

	local state = getOrCreateState(player)
	if state.HeldCount <= 0 then
		PlayerDataService.SendToast(player, "Info", 'Patrik: "...No kapustochka."')
		return
	end

	local turnedIn = state.HeldCount
	state.HeldCount = 0

	local multAttr = player:GetAttribute("CoinMultiplier")
	local mult = if typeof(multAttr) == "number" and multAttr > 0 then multAttr else 1
	local reward = math.max(1, math.round(turnedIn * PatrikQuests.CoinsPerTurnInKapustochka * mult))

	PlayerDataService.AddCoins(player, reward)
	syncState(player)

	fireMemeEvent(player, "KapustochkaTurnIn", "*slow blink* ...Acceptable kapustochka.", turnedIn)
	PlayerDataService.SendToast(
		player,
		"Reward",
		string.format('Patrik: "*slow blink* ...Acceptable kapustochka." (+%d Coins)', reward)
	)
end

local function onRequestClaimPatrikQuest(player: Player, payload: unknown)
	if not RateLimitGuard.Allow(player, "ClaimPatrikQuest", 0.4) then
		return
	end
	if typeof(payload) ~= "table" then
		return
	end

	local questId = (payload :: { [string]: unknown }).QuestId
	if not RateLimitGuard.IsValidString(questId, 48) then
		return
	end

	local def = PatrikQuests.GetById(questId :: string)
	if not def then
		return
	end

	local state = getOrCreateState(player)
	if state.ClaimedQuests[def.Id] then
		PlayerDataService.SendToast(player, "Info", 'Patrik: "...Already paid."')
		return
	end

	local progress = getQuestProgress(player, def)
	if progress < def.GoalCount then
		PlayerDataService.SendToast(player, "Error", 'Patrik: "' .. def.GiveLine .. '"')
		return
	end

	state.ClaimedQuests[def.Id] = true
	PlayerDataService.AddCoins(player, def.RewardCoins)
	syncState(player)

	fireMemeEvent(player, "PatrikQuestComplete", def.CompleteLine, def.RewardCoins)
	PlayerDataService.SendToast(
		player,
		"Unlock",
		string.format('Patrik: "%s" (+%d Coins)', def.CompleteLine, def.RewardCoins)
	)
end

local KapustochkaService = {
	Order = 33,
}

function KapustochkaService.GetHeldCount(player: Player): number
	local state = playerStates[player]
	return if state then state.HeldCount else 0
end

function KapustochkaService.ConsumeHeldForPupupomppu(player: Player): number
	local state = playerStates[player]
	if not state or state.HeldCount <= 0 then
		return 0
	end
	local count = state.HeldCount
	state.HeldCount = 0
	syncState(player)
	return count
end

function KapustochkaService.Init()
	memeEventRemote = Registry.GetOrCreateEvent("PatrikMemeEvent")
	questStateRemote = Registry.GetOrCreateEvent("PatrikQuestStateSync")
	collectibleCollectedRemote =
		Registry.GetOrCreateEvent(Registry.RemoteNames.CollectibleCollected)
	pupuNoticeRemote = PupuRemotes.GetEvent(PupuRemotes.EventNames.GamepassNotice)
	local turnInRemote = Registry.GetOrCreateEvent("RequestTurnInKapustochka")
	local claimRemote = Registry.GetOrCreateEvent("RequestClaimPatrikQuest")

	table.insert(globalConnections, turnInRemote.OnServerEvent:Connect(onRequestTurnInKapustochka))
	table.insert(globalConnections, claimRemote.OnServerEvent:Connect(onRequestClaimPatrikQuest))
end

function KapustochkaService.Start()
	for _, inst in CollectionService:GetTagged(KAPUSTOCHKA_TAG) do
		bindKapustochka(inst)
	end
	table.insert(
		globalConnections,
		CollectionService:GetInstanceAddedSignal(KAPUSTOCHKA_TAG):Connect(bindKapustochka)
	)
	table.insert(
		globalConnections,
		CollectionService:GetInstanceRemovedSignal(KAPUSTOCHKA_TAG):Connect(function(inst: Instance)
			local conn = nodeParts[inst]
			if conn then
				conn:Disconnect()
				nodeParts[inst] = nil
			end
		end)
	)

	-- Spawn collectible Lettuces (Kapustochka) dynamically along the Escape Highway in Pupupomppu mode!
	if Workspace:FindFirstChild("World") then
		populateRunZoneLettuces()
		local world = Workspace:FindFirstChild("World")
		if world then
			table.insert(
				globalConnections,
				world.ChildAdded:Connect(function(child: Instance)
					if child.Name == "TrackWaypoints" then
						task.defer(populateRunZoneLettuces)
					end
				end)
			)
		end

		-- Reliable 10 Hz high-speed pickup sweep so runners at 70 studs/s never tunnel past a Lettuce!
		local sweepAccum = 0
		table.insert(
			globalConnections,
			RunService.Heartbeat:Connect(function(dt: number)
				sweepAccum += dt
				if sweepAccum < LETTUCE_SWEEP_INTERVAL or #runLettuceCache == 0 then
					return
				end
				sweepAccum = 0
				for _, player in Players:GetPlayers() do
					local root = getCharacterRoot(player)
					if not root or root.Position.Z >= 0 then
						continue
					end
					local pPos = root.Position
					local magnetRadius = getPlayerMagnetRadius(player)
					for _, item in runLettuceCache do
						if
							item.Model.Parent
							and (item.Position - pPos).Magnitude <= magnetRadius
						then
							collectKapustochka(player, item.Model, item.Core)
						end
					end
				end
			end)
		)
	end
end

function KapustochkaService.OnPlayerAdded(player: Player)
	getOrCreateState(player)
	syncState(player)
end

function KapustochkaService.OnPlayerRemoving(player: Player)
	playerStates[player] = nil
	nodeCooldowns[player] = nil
end

function KapustochkaService.OnShutdown()
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)

	for inst, conn in nodeParts do
		conn:Disconnect()
		nodeParts[inst] = nil
	end
end

return table.freeze(KapustochkaService)
