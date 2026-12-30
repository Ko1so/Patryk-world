--!strict
-- [DEV 2] M12-02: Revived AchievementAndTitleService (Order = 37) on PlotAndEconomyService Cash!
-- Speedrun-for-Pets Achievements & Overhead Titles: First Heist, Egg Yoinker, Mythic Runner,
-- Titanic Breeder, Ascended, Index Legend & Clutch Thief (Egg Thief Mastery Lv 50)!
-- Persisted in profile.UnlockedTitles/EquippedTitle.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local MasteryService = require(script.Parent:WaitForChild("MasteryService") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)

export type SpeedrunTitleDef = {
	Id: string,
	TitleText: string,
	Description: string,
	GoalCount: number,
	RewardCash: number,
	Color: Color3,
	UnlockQuote: string,
}

local BILLBOARD_NAME = "PatrikTitleBillboard"

local TITLE_DEFS: { SpeedrunTitleDef } = table.freeze({
	table.freeze({
		Id = "FirstHeist",
		TitleText = "[FIRST HEIST]",
		Description = "Extract your first Sky Egg safely to Home",
		GoalCount = 1,
		RewardCash = 1000,
		Color = Color3.fromRGB(88, 248, 132),
		UnlockQuote = "First egg secured. The heist begins.",
	}),
	table.freeze({
		Id = "ClutchThief", -- saved id from before M15-06, do not rename
		TitleText = "[EGG YOINKER]",
		Description = "Steal 1 Sky Egg from a rival in PvP",
		GoalCount = 1,
		RewardCash = 2500,
		Color = Color3.fromRGB(255, 118, 64),
		UnlockQuote = "Yoinked. *ear twitch* Respect.",
	}),
	table.freeze({
		Id = "MythicRunner",
		TitleText = "[MYTHIC RUNNER]",
		Description = "Own a Mythic or Cosmic rarity Pet",
		GoalCount = 1,
		RewardCash = 5000,
		Color = Color3.fromRGB(255, 86, 244),
		UnlockQuote = "Mythic speed. Unstoppable.",
	}),
	table.freeze({
		Id = "TitanicBreeder",
		TitleText = "[TITANIC BREEDER]",
		Description = "Hatch a TITANIC (40+ kg), HUGE, or SECRET Pet",
		GoalCount = 1,
		RewardCash = 10000,
		Color = Color3.fromRGB(255, 212, 54),
		UnlockQuote = "Massive unit. Ground is shaking.",
	}),
	table.freeze({
		Id = "RebirthMaster", -- saved id from before M15-02, do not rename
		TitleText = "[ASCENDED]",
		Description = "Reach Player Level 25",
		GoalCount = 25,
		RewardCash = 7500,
		Color = Color3.fromRGB(64, 224, 255),
		UnlockQuote = "*slow blink* Ascended. Faster now.",
	}),
	table.freeze({
		Id = "IndexLegend",
		TitleText = "[INDEX LEGEND]",
		Description = "Discover 15+ unique Pets in the Egg Index",
		GoalCount = 15,
		RewardCash = 4000,
		Color = Color3.fromRGB(255, 234, 112),
		UnlockQuote = "Pet collector supreme.",
	}),
	table.freeze({
		Id = "MasteryClutchThief",
		TitleText = "[CLUTCH THIEF]",
		Description = "Reach Egg Thief Mastery Lv 50",
		GoalCount = 50,
		RewardCash = 25000,
		Color = Color3.fromRGB(255, 72, 96),
		UnlockQuote = "*slow nod* They never saw you.",
	}),
})

local TITLE_BY_ID: { [string]: SpeedrunTitleDef } = {}
for _, def in TITLE_DEFS do
	TITLE_BY_ID[def.Id] = def
end

local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local globalConnections: { RBXScriptConnection } = {}
local titlesSyncRemote: RemoteEvent? = nil
local memeEventRemote: RemoteEvent? = nil

local function getTitleMaps(player: Player): ({ [string]: boolean }, string)
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return {}, "None"
	end
	if not profile.UnlockedTitles then
		profile.UnlockedTitles = {}
	end
	local eq = if typeof(profile.EquippedTitle) == "string" and #profile.EquippedTitle > 0
		then profile.EquippedTitle
		else "None"
	return profile.UnlockedTitles :: { [string]: boolean }, eq
end

local function computeProgress(player: Player, id: string): number
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return 0
	end
	if id == "FirstHeist" then
		return profile.TotalExtractions
	elseif id == "ClutchThief" then
		return profile.TotalSteals
	elseif id == "MythicRunner" then
		for _, pet in profile.Pets do
			if EggConfig.IsAtLeast(pet.Rarity, "Mythic") then
				return 1
			end
		end
		return 0
	elseif id == "TitanicBreeder" then
		for _, pet in profile.Pets do
			if
				pet.IsHuge == true
				or pet.IsSecret == true
				or (typeof(pet.WeightKg) == "number" and pet.WeightKg >= 40.1)
			then
				return 1
			end
		end
		return 0
	elseif id == "RebirthMaster" then
		-- Anyone who had rebirthed already earned this title
		return if (profile.Rebirths or 0) > 0 then 25 else profile.PlayerLevel or 1
	elseif id == "IndexLegend" then
		return PlotAndEconomyService.GetDiscoveredIndexCount(player)
	elseif id == "MasteryClutchThief" then
		return MasteryService.GetLevel(player, "EggThief")
	end
	return 0
end

local function updateOverheadTitleBillboard(player: Player, equippedId: string)
	local character = player.Character
	if not character then
		return
	end
	local head = character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end

	local existing = head:FindFirstChild(BILLBOARD_NAME)
	local def = if equippedId ~= "None" then TITLE_BY_ID[equippedId] else nil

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
		billboard.Size = UDim2.fromOffset(220, 34)
		billboard.StudsOffset = Vector3.new(0, 2.8, 0)
		billboard.MaxDistance = 90
		billboard.AlwaysOnTop = false
		billboard.Adornee = head
		billboard.Parent = head

		local label = Instance.new("TextLabel")
		label.Name = "TitleLabel"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.TextStrokeTransparency = 0.15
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
	if player.Parent ~= Players then
		return
	end
	local unlocked, equippedId = getTitleMaps(player)
	local eqDef = if equippedId ~= "None" then TITLE_BY_ID[equippedId] else nil
	local titleText = if eqDef then eqDef.TitleText else ""

	player:SetAttribute("EquippedTitle", equippedId)
	player:SetAttribute("EquippedTitleText", titleText)
	updateOverheadTitleBillboard(player, equippedId)

	if titlesSyncRemote then
		local progressMap: { [string]: number } = {}
		for _, def in TITLE_DEFS do
			progressMap[def.Id] = math.min(def.GoalCount, computeProgress(player, def.Id))
		end
		titlesSyncRemote:FireClient(player, {
			EquippedTitle = equippedId,
			EquippedTitleText = titleText,
			UnlockedTitles = table.clone(unlocked),
			Progress = progressMap,
			Definitions = TITLE_DEFS,
		})
	end
end

local AchievementAndTitleService = {
	Order = 37,
	Definitions = TITLE_DEFS,
}

function AchievementAndTitleService.Evaluate(player: Player)
	if player.Parent ~= Players then
		return
	end
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return
	end
	local unlocked, equippedId = getTitleMaps(player)
	local unlockedAny = false

	for _, def in TITLE_DEFS do
		if not unlocked[def.Id] then
			local progress = computeProgress(player, def.Id)
			if progress >= def.GoalCount then
				unlocked[def.Id] = true
				unlockedAny = true

				if equippedId == "None" then
					equippedId = def.Id
					profile.EquippedTitle = def.Id
				end

				PlotAndEconomyService.AddCash(player, def.RewardCash)
				if memeEventRemote and player.Parent == Players then
					memeEventRemote:FireClient(player, {
						Kind = "TitleUnlock",
						Caption = string.format(
							"TITLE UNLOCKED: %s (+%s Cash)! %s",
							def.TitleText,
							PetMutationConfig.FormatCash(def.RewardCash),
							def.UnlockQuote
						),
						Amount = def.RewardCash,
					})
				end
			end
		end
	end

	if unlockedAny then
		PlotAndEconomyService.SyncProfileNow(player)
	end
	syncState(player)
end

function AchievementAndTitleService.EquipTitle(player: Player, titleId: string): (boolean, string)
	local profile = PlotAndEconomyService.GetProfile(player)
	if not profile then
		return false, "Profile loading..."
	end
	local unlocked = getTitleMaps(player)
	if titleId ~= "None" then
		local def = TITLE_BY_ID[titleId]
		if not def then
			return false, "Unknown title."
		end
		if not unlocked[titleId] then
			return false, "Title is still locked!"
		end
		profile.EquippedTitle = titleId
	else
		profile.EquippedTitle = "None"
	end

	PlotAndEconomyService.SyncProfileNow(player)
	syncState(player)
	return true, "Updated title!"
end

local function onRequestEquipTitle(player: Player, payload: unknown)
	if not RateLimitGuard.Allow(player, "EquipTitle", 0.25) then
		return
	end
	local rawId: unknown = nil
	if typeof(payload) == "table" then
		rawId = (payload :: { [string]: unknown }).TitleId
	elseif typeof(payload) == "string" then
		rawId = payload
	end
	if not RateLimitGuard.IsValidString(rawId, 48) then
		return
	end
	AchievementAndTitleService.EquipTitle(player, rawId :: string)
end

local function onRequestTitlesState(player: Player)
	if not RateLimitGuard.Allow(player, "TitlesState", 0.35) then
		return
	end
	AchievementAndTitleService.Evaluate(player)
end

function AchievementAndTitleService.Init()
	titlesSyncRemote = Registry.GetOrCreateEvent("TitlesSync")
	memeEventRemote = Registry.GetOrCreateEvent("PatrikMemeEvent")

	local equipRemote = Registry.GetOrCreateEvent("RequestEquipTitle")
	local stateRemote = Registry.GetOrCreateEvent("RequestTitlesState")
	table.insert(globalConnections, equipRemote.OnServerEvent:Connect(onRequestEquipTitle))
	table.insert(globalConnections, stateRemote.OnServerEvent:Connect(onRequestTitlesState))
end

function AchievementAndTitleService.Start()
	local busMod = script.Parent:FindFirstChild("GameEventBus")
	if busMod and busMod:IsA("ModuleScript") then
		local ok, bus = pcall(require, busMod)
		if ok and typeof(bus) == "table" and typeof(bus.Connect) == "function" then
			local function evalPlayer(p: any)
				if typeof(p) == "Instance" and p:IsA("Player") then
					AchievementAndTitleService.Evaluate(p)
				end
			end
			pcall(bus.Connect, "HeistExtracted", evalPlayer)
			pcall(bus.Connect, "PetHatched", evalPlayer)
			pcall(bus.Connect, "EggStolen", evalPlayer)
			pcall(bus.Connect, "MasteryLevelUp", evalPlayer)
		end
	end
end

function AchievementAndTitleService.OnPlayerAdded(player: Player)
	task.defer(function()
		if player.Parent ~= Players then
			return
		end
		local conns: { RBXScriptConnection } = {}
		table.insert(
			conns,
			player.CharacterAdded:Connect(function()
				task.defer(function()
					if player.Parent == Players then
						local _, eq = getTitleMaps(player)
						updateOverheadTitleBillboard(player, eq)
					end
				end)
			end)
		)
		table.insert(
			conns,
			player:GetAttributeChangedSignal("PlayerLevel"):Connect(function()
				AchievementAndTitleService.Evaluate(player)
			end)
		)
		table.insert(
			conns,
			player:GetAttributeChangedSignal("IndexDiscoveredCount"):Connect(function()
				AchievementAndTitleService.Evaluate(player)
			end)
		)
		playerConnections[player] = conns

		AchievementAndTitleService.Evaluate(player)
	end)
end

function AchievementAndTitleService.OnPlayerRemoving(player: Player)
	local conns = playerConnections[player]
	if conns then
		for _, conn in conns do
			conn:Disconnect()
		end
		playerConnections[player] = nil
	end
end

function AchievementAndTitleService.OnShutdown()
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)

	for player, conns in playerConnections do
		for _, conn in conns do
			conn:Disconnect()
		end
		playerConnections[player] = nil
	end
end

return table.freeze(AchievementAndTitleService)
