--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local PatrikQuests = require(DataFolder:WaitForChild("PatrikQuests") :: ModuleScript)

local FlowMomentumService =
	require(script.Parent:WaitForChild("FlowMomentumService") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)

type PlayerKapustochkaState = {
	HeldCount: number,
	TotalCollected: number,
	GoldenCollected: number,
	ClaimedQuests: { [string]: boolean },
}

local KAPUSTOCHKA_TAG = "Kapustochka"
local PATRIK_NPC_TAG = "PatrikNpc"
local RESPAWN_SECONDS = 30
local MAX_PICKUP_DISTANCE = 18
local MAX_TURNIN_DISTANCE = 26

local playerStates: { [Player]: PlayerKapustochkaState } = {}
local nodeCooldowns: { [Player]: { [string]: number } } = {}
local nodeParts: { [Instance]: RBXScriptConnection } = {}
local globalConnections: { RBXScriptConnection } = {}

local memeEventRemote: RemoteEvent? = nil
local questStateRemote: RemoteEvent? = nil
local collectibleCollectedRemote: RemoteEvent? = nil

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

	if (root.Position - part.Position).Magnitude > MAX_PICKUP_DISTANCE then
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

	FlowMomentumService.AddSurge(player, 0.28)
	syncState(player)

	if collectibleCollectedRemote and player.Parent == Players then
		collectibleCollectedRemote:FireClient(player, {
			Target = inst,
			NodeId = nodeId,
			Kind = if isGolden then "GoldenKapustochka" else "Kapustochka",
			RespawnSeconds = RESPAWN_SECONDS,
		})
	end

	local caption = if isGolden
		then "GOLDEN KAPUSTOCHKA! (+3)"
		else string.format("KAPUSTOCHKA +%d", value)
	fireMemeEvent(
		player,
		if isGolden then "GoldenKapustochka" else "KapustochkaPickup",
		caption,
		value
	)
	PlayerDataService.SendToast(
		player,
		"Reward",
		if isGolden
			then "Golden Kapustochka! (+3) Bring to Patrik."
			else string.format("Kapustochka +%d! Bring to Patrik.", value)
	)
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

function KapustochkaService.Init()
	memeEventRemote = Registry.GetOrCreateEvent("PatrikMemeEvent")
	questStateRemote = Registry.GetOrCreateEvent("PatrikQuestStateSync")
	collectibleCollectedRemote =
		Registry.GetOrCreateEvent(Registry.RemoteNames.CollectibleCollected)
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
