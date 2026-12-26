--!strict

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local TitlesData = require(DataFolder:WaitForChild("TitlesAndAchievements") :: ModuleScript)

local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)
local StageService = require(script.Parent:WaitForChild("StageService") :: ModuleScript)

type PlayerTitlesState = {
	StageClears: number,
	FlawlessStreak: number,
	BestFlawlessStreak: number,
	RunHadFall: boolean,
	UnlockedTitles: { [string]: boolean },
	EquippedTitle: string,
	Dirty: boolean,
}

local DATASTORE_NAME = "PatrykWorld_Titles_v1"
local BILLBOARD_NAME = "PatrikTitleBillboard"

local playerStates: { [Player]: PlayerTitlesState } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local globalConnections: { RBXScriptConnection } = {}

local dataStore: DataStore? = nil
local memoryFallback = false

local titlesSyncRemote: RemoteEvent? = nil
local memeEventRemote: RemoteEvent? = nil

local function createDefaultState(): PlayerTitlesState
	return {
		StageClears = 0,
		FlawlessStreak = 0,
		BestFlawlessStreak = 0,
		RunHadFall = false,
		UnlockedTitles = {},
		EquippedTitle = "None",
		Dirty = false,
	}
end

local function sanitizeState(raw: unknown): PlayerTitlesState
	local state = createDefaultState()
	if typeof(raw) ~= "table" then
		return state
	end

	local tbl = raw :: { [string]: unknown }
	if RateLimitGuard.IsFiniteNumber(tbl.StageClears) then
		state.StageClears = math.max(0, math.floor(tbl.StageClears :: number))
	end
	if RateLimitGuard.IsFiniteNumber(tbl.BestFlawlessStreak) then
		state.BestFlawlessStreak = math.max(0, math.floor(tbl.BestFlawlessStreak :: number))
	end
	if typeof(tbl.UnlockedTitles) == "table" then
		for id, unlocked in tbl.UnlockedTitles :: { [unknown]: unknown } do
			if typeof(id) == "string" and unlocked == true and TitlesData.GetById(id) then
				state.UnlockedTitles[id] = true
			end
		end
	end
	if typeof(tbl.EquippedTitle) == "string" then
		local eq = tbl.EquippedTitle :: string
		if eq == "None" or (TitlesData.GetById(eq) ~= nil and state.UnlockedTitles[eq] == true) then
			state.EquippedTitle = eq
		end
	end

	return state
end

local function loadState(userId: number): PlayerTitlesState
	if memoryFallback or not dataStore then
		return createDefaultState()
	end

	local key = string.format("titles_%d", userId)
	local ok, result = pcall(function()
		return (dataStore :: DataStore):GetAsync(key)
	end)
	if not ok then
		local errStr = tostring(result)
		if RunService:IsStudio() and string.find(errStr, "API", 1, true) then
			memoryFallback = true
		end
		return createDefaultState()
	end

	return sanitizeState(result)
end

local function saveState(userId: number, state: PlayerTitlesState)
	if memoryFallback or not dataStore or not state.Dirty then
		return
	end

	state.Dirty = false
	local key = string.format("titles_%d", userId)
	local payload = {
		StageClears = state.StageClears,
		BestFlawlessStreak = state.BestFlawlessStreak,
		UnlockedTitles = state.UnlockedTitles,
		EquippedTitle = state.EquippedTitle,
	}

	local ok, err = pcall(function()
		(dataStore :: DataStore):SetAsync(key, payload)
	end)
	if not ok then
		local errStr = tostring(err)
		if RunService:IsStudio() and string.find(errStr, "API", 1, true) then
			memoryFallback = true
		end
	end
end

local function getOrCreateState(player: Player): PlayerTitlesState
	local existing = playerStates[player]
	if existing then
		return existing
	end
	local created = createDefaultState()
	playerStates[player] = created
	return created
end

local function getGoalProgress(
	player: Player,
	state: PlayerTitlesState,
	def: TitlesData.TitleAchievementDef
): number
	if def.GoalKind == "StageClears" then
		return state.StageClears
	elseif def.GoalKind == "TotalKapustochka" then
		local attr = player:GetAttribute("TotalKapustochka")
		return if typeof(attr) == "number" then math.max(0, math.floor(attr)) else 0
	elseif def.GoalKind == "BestFlawlessStreak" then
		return math.max(state.FlawlessStreak, state.BestFlawlessStreak)
	elseif def.GoalKind == "MirrorBossDefeats" then
		local profile = PlayerDataService.GetProfile(player)
		if not profile then
			return 0
		end
		return profile.DefeatedBosses.World4PatrikMirror or 0
	elseif def.GoalKind == "RebirthCount" then
		local attr = player:GetAttribute("RebirthCount")
		return if typeof(attr) == "number" then math.max(0, math.floor(attr)) else 0
	elseif def.GoalKind == "BestBossRushWave" then
		local profile = PlayerDataService.GetProfile(player)
		return if profile then profile.BestBossRushWave else 0
	end
	return 0
end

local function updateOverheadTitleBillboard(player: Player, state: PlayerTitlesState)
	local character = player.Character
	if not character then
		return
	end
	local head = character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end

	local existing = head:FindFirstChild(BILLBOARD_NAME)
	local def = if state.EquippedTitle ~= "None"
		then TitlesData.GetById(state.EquippedTitle)
		else nil

	if not def then
		if existing then
			existing:Destroy()
		end
		return
	end

	local billboard: BillboardGui
	if existing and existing:IsA("BillboardGui") then
		billboard = existing
	else
		billboard = Instance.new("BillboardGui")
		billboard.Name = BILLBOARD_NAME
		billboard.Size = UDim2.fromOffset(210, 32)
		billboard.StudsOffset = Vector3.new(0, 2.7, 0)
		billboard.MaxDistance = 85
		billboard.AlwaysOnTop = false
		billboard.Adornee = head
		billboard.Parent = head

		local label = Instance.new("TextLabel")
		label.Name = "TitleLabel"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextStrokeTransparency = 0.25
		label.TextStrokeColor3 = Color3.fromRGB(10, 10, 18)
		label.Parent = billboard
	end

	local label = billboard:FindFirstChild("TitleLabel")
	if label and label:IsA("TextLabel") then
		label.Text = def.TitleText
		label.TextColor3 = def.Color
	end
end

local function syncState(player: Player)
	local state = getOrCreateState(player)
	local equippedDef = if state.EquippedTitle ~= "None"
		then TitlesData.GetById(state.EquippedTitle)
		else nil
	local titleText = if equippedDef then equippedDef.TitleText else ""

	player:SetAttribute("FlawlessStreak", state.FlawlessStreak)
	player:SetAttribute("BestFlawlessStreak", state.BestFlawlessStreak)
	player:SetAttribute("StageClears", state.StageClears)
	player:SetAttribute("EquippedTitle", state.EquippedTitle)
	player:SetAttribute("EquippedTitleText", titleText)

	updateOverheadTitleBillboard(player, state)

	if titlesSyncRemote and player.Parent == Players then
		local progressMap: { [string]: number } = {}
		for _, def in TitlesData.List do
			progressMap[def.Id] = math.min(def.GoalCount, getGoalProgress(player, state, def))
		end

		titlesSyncRemote:FireClient(player, {
			EquippedTitle = state.EquippedTitle,
			EquippedTitleText = titleText,
			UnlockedTitles = table.clone(state.UnlockedTitles),
			Progress = progressMap,
			FlawlessStreak = state.FlawlessStreak,
			BestFlawlessStreak = state.BestFlawlessStreak,
			StageClears = state.StageClears,
			Definitions = TitlesData.List,
		})
	end
end

local function evaluateAchievements(player: Player)
	if player.Parent ~= Players then
		return
	end
	local state = getOrCreateState(player)
	local unlockedAny = false

	for _, def in TitlesData.List do
		if not state.UnlockedTitles[def.Id] then
			local progress = getGoalProgress(player, state, def)
			if progress >= def.GoalCount then
				state.UnlockedTitles[def.Id] = true
				state.Dirty = true
				unlockedAny = true

				if state.EquippedTitle == "None" then
					state.EquippedTitle = def.Id
				end

				PlayerDataService.AddCoins(player, def.RewardCoins)
				PlayerDataService.SendToast(
					player,
					"Unlock",
					string.format("TITLE UNLOCKED: %s (+%d Coins)", def.TitleText, def.RewardCoins)
				)
				if memeEventRemote and player.Parent == Players then
					memeEventRemote:FireClient(player, {
						Kind = "TitleUnlock",
						Caption = def.UnlockQuote,
						Amount = def.RewardCoins,
					})
				end
			end
		end
	end

	if unlockedAny then
		syncState(player)
	end
end

local function onStageFall(player: Player, _worldId: string)
	local state = getOrCreateState(player)
	local hadStreak = state.FlawlessStreak > 0
	state.RunHadFall = true
	state.FlawlessStreak = 0

	if hadStreak then
		PlayerDataService.SendToast(player, "Info", "Flawless Streak reset. Back to Start Line!")
	end
	syncState(player)
end

local function onStageClear(player: Player, _worldId: string, stageOrder: number)
	local state = getOrCreateState(player)
	state.StageClears += 1
	state.Dirty = true

	if not state.RunHadFall then
		state.FlawlessStreak += 1
		if state.FlawlessStreak > state.BestFlawlessStreak then
			state.BestFlawlessStreak = state.FlawlessStreak
		end

		local streakMult = math.clamp(state.FlawlessStreak, 1, TitlesData.MaxFlawlessMultiplier)
		local coinMultAttr = player:GetAttribute("CoinMultiplier")
		local coinMult = if typeof(coinMultAttr) == "number" and coinMultAttr > 0
			then coinMultAttr
			else 1
		local flawlessBonus = math.max(
			1,
			math.round(
				TitlesData.FlawlessBaseBonusCoins * math.max(1, stageOrder) * streakMult * coinMult
			)
		)

		PlayerDataService.AddCoins(player, flawlessBonus)
		PlayerDataService.SendToast(
			player,
			"Reward",
			string.format(
				"FLAWLESS RUN x%d! (+%d Bonus Coins)",
				state.FlawlessStreak,
				flawlessBonus
			)
		)
		if memeEventRemote and player.Parent == Players then
			memeEventRemote:FireClient(player, {
				Kind = "FlawlessRun",
				Caption = string.format(
					"*slow blink* Zero falls (x%d). Acceptable.",
					state.FlawlessStreak
				),
				Amount = state.FlawlessStreak,
			})
		end
	end

	-- Next run starts clean
	state.RunHadFall = false
	evaluateAchievements(player)
	syncState(player)
end

local function onRequestEquipTitle(player: Player, payload: unknown)
	if not RateLimitGuard.Allow(player, "EquipTitle", 0.25) then
		return
	end
	if typeof(payload) ~= "table" then
		return
	end

	local rawId = (payload :: { [string]: unknown }).TitleId
	if not RateLimitGuard.IsValidString(rawId, 48) then
		return
	end

	local titleId = rawId :: string
	local state = getOrCreateState(player)
	if titleId ~= "None" then
		local def = TitlesData.GetById(titleId)
		if not def then
			return
		end
		if not state.UnlockedTitles[titleId] then
			PlayerDataService.SendToast(
				player,
				"Error",
				string.format("Title %s is still locked.", def.TitleText)
			)
			return
		end
	end

	state.EquippedTitle = titleId
	state.Dirty = true
	syncState(player)

	local label = if titleId == "None"
		then "Title hidden."
		else string.format("Equipped title: %s", TitlesData.GetById(titleId).TitleText)
	PlayerDataService.SendToast(player, "Info", label)
end

local function onRequestTitlesState(player: Player, _payload: unknown)
	if not RateLimitGuard.Allow(player, "TitlesState", 0.4) then
		return
	end
	evaluateAchievements(player)
	syncState(player)
end

local AchievementAndTitleService = {
	Order = 37,
}

function AchievementAndTitleService.GetFlawlessStreak(player: Player): number
	local state = playerStates[player]
	return if state then state.FlawlessStreak else 0
end

function AchievementAndTitleService.Init()
	titlesSyncRemote = Registry.GetOrCreateEvent("TitlesSync")
	memeEventRemote = Registry.GetOrCreateEvent("PatrikMemeEvent")

	local equipRemote = Registry.GetOrCreateEvent("RequestEquipTitle")
	local stateRemote = Registry.GetOrCreateEvent("RequestTitlesState")

	table.insert(globalConnections, equipRemote.OnServerEvent:Connect(onRequestEquipTitle))
	table.insert(globalConnections, stateRemote.OnServerEvent:Connect(onRequestTitlesState))

	local ok, storeOrErr = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok and storeOrErr then
		dataStore = storeOrErr :: DataStore
	else
		memoryFallback = true
	end

	StageService.RegisterStageFallHandler(onStageFall)
	StageService.RegisterStageClearHandler(onStageClear)
end

function AchievementAndTitleService.Start() end

function AchievementAndTitleService.OnPlayerAdded(player: Player)
	local loaded = loadState(player.UserId)
	if player.Parent ~= Players then
		return
	end
	playerStates[player] = loaded

	local conns: { RBXScriptConnection } = {}
	table.insert(
		conns,
		player.CharacterAdded:Connect(function()
			task.defer(function()
				if player.Parent == Players then
					updateOverheadTitleBillboard(player, getOrCreateState(player))
				end
			end)
		end)
	)
	table.insert(
		conns,
		player:GetAttributeChangedSignal("CurrentWorldId"):Connect(function()
			local st = getOrCreateState(player)
			st.RunHadFall = false
		end)
	)
	table.insert(
		conns,
		player:GetAttributeChangedSignal("TotalKapustochka"):Connect(function()
			evaluateAchievements(player)
		end)
	)
	table.insert(
		conns,
		player:GetAttributeChangedSignal("RebirthCount"):Connect(function()
			evaluateAchievements(player)
		end)
	)
	table.insert(
		conns,
		player:GetAttributeChangedSignal("GameState"):Connect(function()
			evaluateAchievements(player)
		end)
	)
	playerConnections[player] = conns

	evaluateAchievements(player)
	syncState(player)
end

function AchievementAndTitleService.OnPlayerRemoving(player: Player)
	local conns = playerConnections[player]
	if conns then
		for _, conn in conns do
			conn:Disconnect()
		end
		playerConnections[player] = nil
	end

	local state = playerStates[player]
	playerStates[player] = nil
	if state and state.Dirty then
		saveState(player.UserId, state)
	end
end

function AchievementAndTitleService.OnShutdown()
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)

	for player, state in playerStates do
		if state.Dirty then
			saveState(player.UserId, state)
		end
	end
end

return table.freeze(AchievementAndTitleService)
