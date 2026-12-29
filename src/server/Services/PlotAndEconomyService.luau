--!strict
-- Lane A (LOBBY Server): Safe Home Plot allocation (100% owner-locked — zero cross-plot theft!),
-- safe DataStoreService:UpdateAsync + retry-backoff + BindToClose persistence, Egg Incubators,
-- CashCollector passive income (8-minute storage cap + 5-minute 2x Heat Multiplier),
-- and server-authoritative Legs/Gear/Trail shops (zero run-speed P2W).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local DanceConfig = require(ConfigFolder:WaitForChild("DanceConfig") :: ModuleScript)
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local LegUpgradeConfig = require(ConfigFolder:WaitForChild("LegUpgradeConfig") :: ModuleScript)
local SkyBiomeConfig = require(ConfigFolder:WaitForChild("SkyBiomeConfig") :: ModuleScript)
local ToolConfig = require(ConfigFolder:WaitForChild("ToolConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local EggModelFactory = require(UtilsFolder:WaitForChild("EggModelFactory") :: ModuleScript)
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local GamepassService = require(script.Parent:WaitForChild("GamepassService") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type IncubatorSlot = PupupomppuTypes.IncubatorSlot
type HatchedPetRecord = PupupomppuTypes.HatchedPetRecord
type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile
type PlotSummary = PupupomppuTypes.PlotSummary
type TrailId = PupupomppuTypes.TrailId

local DATASTORE_NAME = "Pupupomppu_Profile_v2"
local MAX_DATASTORE_RETRIES = 3
local AUTOSAVE_INTERVAL_SECONDS = 90
local PASSIVE_TICK_SECONDS = 1.0
local ACTION_COOLDOWN_SECONDS = 0.25

local profileStore: DataStore? = nil
local useMemoryFallback = false
local memoryProfiles: { [number]: PupupomppuProfile } = {}

local profiles: { [Player]: PupupomppuProfile } = {}
local dirtyPlayers: { [Player]: boolean } = {}
local plotOwnerByIndex: { [number]: Player } = {}
local plotIndexByPlayer: { [Player]: number } = {}
local plotLock = false
local actionCooldowns: { [Player]: number } = {}

local globalJanitor = Janitor.new()
local playerJanitors: { [Player]: Janitor.Janitor } = {}
local rng = Random.new()

local profileSyncRemote: RemoteEvent? = nil
local plotsSyncRemote: RemoteEvent? = nil
local eggHatchedRemote: RemoteEvent? = nil

local function createDefaultProfile(): PupupomppuProfile
	local now = os.time()
	local incubators: { IncubatorSlot } = {}
	for slot = 1, GameConfig.MaxIncubatorsPerPlot do
		incubators[slot] = {
			SlotIndex = slot,
			Rarity = nil,
			StartedAt = 0,
			FinishesAt = 0,
		}
	end

	local eggInventory: { [EggRarity]: number } = {}
	local discoveredRarities: { [EggRarity]: boolean } = {}
	for _, rarity in EggConfig.Order do
		eggInventory[rarity] = 0
		discoveredRarities[rarity] = false
	end

	return {
		SchemaVersion = 2,
		Cash = GameConfig.StartingCash,
		EquippedLegs = LegUpgradeConfig.DefaultId,
		OwnedLegs = {
			[LegUpgradeConfig.DefaultId] = true,
		},
		OwnedTools = {
			CarrotBat = true,
		},
		EquippedTrail = "None",
		OwnedTrails = {
			None = true,
		},
		EquippedDance = DanceConfig.DefaultId,
		OwnedDances = {
			[DanceConfig.DefaultId] = true,
		},
		EggInventory = eggInventory,
		DiscoveredRarities = discoveredRarities,
		DiscoveredPetNames = {},
		Incubators = incubators,
		Pets = {},
		EquippedPetUids = {},
		MaxEquippedPets = GameConfig.StartingPetEquipSlots,
		StoredCollectorCash = 0,
		LastCollectorTickAt = now,
		HeatExpiresAt = 0,
		TotalExtractions = 0,
		TotalSteals = 0,
		JumpPower = SkyBiomeConfig.StartingJumpPower,
		BestAltitude = 0,
		DancePadLevel = 1,
	}
end

local function reconcileProfile(raw: unknown): PupupomppuProfile
	local base = createDefaultProfile()
	if typeof(raw) ~= "table" then
		return base
	end

	local data = raw :: { [string]: any }
	if typeof(data.Cash) == "number" and data.Cash == data.Cash and data.Cash >= 0 then
		base.Cash = math.floor(data.Cash)
	end
	if typeof(data.OwnedLegs) == "table" then
		for legId, owned in data.OwnedLegs do
			if owned == true and LegUpgradeConfig.GetById(tostring(legId)) then
				base.OwnedLegs[tostring(legId)] = true
			end
		end
	end
	if typeof(data.EquippedLegs) == "string" and base.OwnedLegs[data.EquippedLegs] then
		base.EquippedLegs = data.EquippedLegs
	end
	if typeof(data.OwnedTools) == "table" then
		for toolId, owned in data.OwnedTools do
			if owned == true and ToolConfig.GetTool(tostring(toolId)) then
				base.OwnedTools[tostring(toolId)] = true
			end
		end
	end
	if typeof(data.OwnedTrails) == "table" then
		for trailId, owned in data.OwnedTrails do
			if owned == true and ToolConfig.GetTrail(tostring(trailId)) then
				base.OwnedTrails[tostring(trailId)] = true
			end
		end
	end
	if typeof(data.EquippedTrail) == "string" and base.OwnedTrails[data.EquippedTrail] then
		base.EquippedTrail = data.EquippedTrail :: TrailId
	end
	if typeof(data.OwnedDances) == "table" then
		for danceId, owned in data.OwnedDances do
			if owned == true and DanceConfig.GetById(tostring(danceId)) then
				base.OwnedDances[tostring(danceId)] = true
			end
		end
	end
	if typeof(data.EquippedDance) == "string" and base.OwnedDances[data.EquippedDance] then
		base.EquippedDance = data.EquippedDance
	end
	if typeof(data.EggInventory) == "table" then
		for _, rarity in EggConfig.Order do
			local count = data.EggInventory[rarity]
			if typeof(count) == "number" and count == count and count >= 0 then
				base.EggInventory[rarity] = math.floor(count)
			end
		end
	end
	if typeof(data.DiscoveredRarities) == "table" then
		for _, rarity in EggConfig.Order do
			if data.DiscoveredRarities[rarity] == true then
				base.DiscoveredRarities[rarity] = true
			end
		end
	end
	if typeof(data.DiscoveredPetNames) == "table" then
		for petName, discovered in data.DiscoveredPetNames do
			if discovered == true and typeof(petName) == "string" and #petName <= 64 then
				base.DiscoveredPetNames[petName] = true
			end
		end
	end
	if typeof(data.Incubators) == "table" then
		for slot = 1, GameConfig.MaxIncubatorsPerPlot do
			local savedSlot = data.Incubators[slot]
			if typeof(savedSlot) == "table" then
				local r = savedSlot.Rarity
				if EggConfig.IsValidRarity(r) then
					base.Incubators[slot] = {
						SlotIndex = slot,
						Rarity = r :: EggRarity,
						StartedAt = if typeof(savedSlot.StartedAt) == "number"
							then savedSlot.StartedAt
							else os.time(),
						FinishesAt = if typeof(savedSlot.FinishesAt) == "number"
							then savedSlot.FinishesAt
							else os.time(),
					}
				end
			end
		end
	end
	if typeof(data.Pets) == "table" then
		for _, petRaw in data.Pets do
			if #base.Pets >= GameConfig.MaxPetInventory then
				break
			end
			if
				typeof(petRaw) == "table"
				and typeof(petRaw.Uid) == "string"
				and typeof(petRaw.Name) == "string"
				and EggConfig.IsValidRarity(petRaw.Rarity)
				and typeof(petRaw.CashPerSec) == "number"
			then
				table.insert(base.Pets, {
					Uid = petRaw.Uid,
					Name = petRaw.Name,
					Rarity = petRaw.Rarity :: EggRarity,
					CashPerSec = math.max(1, math.floor(petRaw.CashPerSec)),
				})
			end
		end
	end
	if
		typeof(data.MaxEquippedPets) == "number"
		and data.MaxEquippedPets == data.MaxEquippedPets
	then
		base.MaxEquippedPets = math.clamp(
			math.floor(data.MaxEquippedPets),
			GameConfig.StartingPetEquipSlots,
			GameConfig.MaxPetEquipSlots
		)
	end
	local ownedByUid: { [string]: boolean } = {}
	for _, pet in base.Pets do
		ownedByUid[pet.Uid] = true
		base.DiscoveredPetNames[pet.Name] = true
	end
	if typeof(data.EquippedPetUids) == "table" then
		local seen: { [string]: boolean } = {}
		for _, rawUid in data.EquippedPetUids do
			if
				typeof(rawUid) == "string"
				and ownedByUid[rawUid]
				and not seen[rawUid]
				and #base.EquippedPetUids < base.MaxEquippedPets
			then
				seen[rawUid] = true
				table.insert(base.EquippedPetUids, rawUid)
			end
		end
	elseif #base.Pets > 0 then
		-- Legacy save migration: auto-equip best existing pets up to MaxEquippedPets
		local sorted = table.clone(base.Pets)
		table.sort(sorted, function(a, b)
			return a.CashPerSec > b.CashPerSec
		end)
		for i = 1, math.min(#sorted, base.MaxEquippedPets) do
			table.insert(base.EquippedPetUids, sorted[i].Uid)
		end
	end
	if
		typeof(data.StoredCollectorCash) == "number"
		and data.StoredCollectorCash == data.StoredCollectorCash
		and data.StoredCollectorCash >= 0
	then
		base.StoredCollectorCash = math.floor(data.StoredCollectorCash)
	end
	if typeof(data.HeatExpiresAt) == "number" and data.HeatExpiresAt == data.HeatExpiresAt then
		base.HeatExpiresAt = data.HeatExpiresAt
	end
	if typeof(data.TotalExtractions) == "number" then
		base.TotalExtractions = math.max(0, math.floor(data.TotalExtractions))
	end
	if typeof(data.TotalSteals) == "number" then
		base.TotalSteals = math.max(0, math.floor(data.TotalSteals))
	end
	if
		typeof(data.JumpPower) == "number"
		and data.JumpPower == data.JumpPower
		and data.JumpPower >= SkyBiomeConfig.StartingJumpPower
	then
		base.JumpPower = math.clamp(
			math.floor(data.JumpPower),
			SkyBiomeConfig.StartingJumpPower,
			SkyBiomeConfig.MaxJumpPower
		)
	end
	if
		typeof(data.BestAltitude) == "number"
		and data.BestAltitude == data.BestAltitude
		and data.BestAltitude >= 0
	then
		base.BestAltitude = math.floor(data.BestAltitude)
	end
	if
		typeof(data.DancePadLevel) == "number"
		and data.DancePadLevel == data.DancePadLevel
		and data.DancePadLevel >= 1
	then
		base.DancePadLevel =
			math.clamp(math.floor(data.DancePadLevel), 1, SkyBiomeConfig.MaxDancePadLevel)
	end

	base.LastCollectorTickAt = os.time()
	return base
end

local function isActionAllowed(player: Player): boolean
	local now = os.clock()
	local last = actionCooldowns[player] or 0
	if (now - last) < ACTION_COOLDOWN_SECONDS then
		return false
	end
	actionCooldowns[player] = now
	return true
end

local function getEquippedPetRecords(profile: PupupomppuProfile): { HatchedPetRecord }
	local byUid: { [string]: HatchedPetRecord } = {}
	for _, pet in profile.Pets do
		byUid[pet.Uid] = pet
	end
	local result: { HatchedPetRecord } = {}
	for _, uid in profile.EquippedPetUids do
		local rec = byUid[uid]
		if rec then
			table.insert(result, rec)
		end
	end
	return result
end

local function computeBaseCashPerSec(profile: PupupomppuProfile): number
	local total = 0
	for _, pet in getEquippedPetRecords(profile) do
		total += pet.CashPerSec
	end
	return total
end

local function getEffectiveMaxPetSlots(player: Player, profile: PupupomppuProfile): number
	return profile.MaxEquippedPets + GamepassService.GetExtraPetSlots(player)
end

local function getHeatMultiplier(profile: PupupomppuProfile, nowUnix: number): number
	if profile.HeatExpiresAt > nowUnix then
		return GameConfig.HeatMultiplier
	end
	return 1.0
end

local function getServerCashBoostMultiplier(nowUnix: number): number
	local untilTs = Workspace:GetAttribute("ServerCashBoostUntil")
	if typeof(untilTs) == "number" and untilTs > nowUnix then
		return 2.0
	end
	return 1.0
end

local function computeStorageCap(profile: PupupomppuProfile): number
	local baseRate = computeBaseCashPerSec(profile)
	return math.max(0, math.floor(baseRate * GameConfig.CashStorageCapSeconds))
end

local function getPlotModel(plotIndex: number): Model?
	local worldFolder = Workspace:FindFirstChild("World")
	if not worldFolder then
		return nil
	end
	local lobby = worldFolder:FindFirstChild("Lobby")
	if not lobby then
		return nil
	end
	local plots = lobby:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	local model = plots:FindFirstChild("Plot_" .. tostring(plotIndex))
	if model and model:IsA("Model") then
		return model
	end
	return nil
end

local function formatSeconds(sec: number): string
	local clamped = math.max(0, math.ceil(sec))
	local m = math.floor(clamped / 60)
	local s = clamped % 60
	return string.format("%02d:%02d", m, s)
end

local function updatePlotWorldVisuals(plotIndex: number)
	local plotModel = getPlotModel(plotIndex)
	if not plotModel then
		return
	end

	local owner = plotOwnerByIndex[plotIndex]
	local profile = if owner then profiles[owner] else nil
	local now = os.time()

	-- Update OwnerSign
	local ownerSign = plotModel:FindFirstChild("OwnerSign")
	if ownerSign then
		for _, child in ownerSign:GetChildren() do
			if child:IsA("SurfaceGui") then
				local bg = child:FindFirstChild("Bg")
				local t = if bg then bg:FindFirstChild("TitleLabel") else nil
				local s = if bg then bg:FindFirstChild("SubLabel") else nil
				if t and t:IsA("TextLabel") and s and s:IsA("TextLabel") then
					if owner then
						t.Text = string.format("%s's SAFE HOME", string.upper(owner.DisplayName))
						s.Text = string.format("PLOT #%d · 100%% PROTECTED", plotIndex)
					else
						t.Text = string.format("PLOT #%d — OPEN", plotIndex)
						s.Text = "100% SAFE HOME · ZERO THEFT ZONE"
					end
				end
			end
		end
	end

	-- Update CashCollector Billboard
	local collector = plotModel:FindFirstChild("CashCollector")
	local chest = if collector then collector:FindFirstChild("ChestBody") else nil
	local bb = if chest then chest:FindFirstChild("CollectorGui") else nil
	local card = if bb then bb:FindFirstChild("Card") else nil
	if card then
		local titleLbl = card:FindFirstChild("TitleLabel")
		local subLbl = card:FindFirstChild("SubLabel")
		if titleLbl and titleLbl:IsA("TextLabel") and subLbl and subLbl:IsA("TextLabel") then
			if profile and owner then
				local cap = computeStorageCap(profile)
				local mult = getHeatMultiplier(profile, now)
				local gpMult = GamepassService.GetCashMultiplier(owner)
				local rate = math.floor(computeBaseCashPerSec(profile) * mult * gpMult)
				titleLbl.Text = string.format("$%d / $%d", profile.StoredCollectorCash, cap)
				if GamepassService.HasAutoCollect(owner) then
					subLbl.Text = string.format("AUTO-COLLECT ACTIVE · +$%d/s", rate)
				elseif mult > 1.0 then
					local rem = formatSeconds(profile.HeatExpiresAt - now)
					subLbl.Text = string.format("2x HEAT (%s) · +$%d/s", rem, rate)
				else
					subLbl.Text = string.format("+$%d/s · Run track for 2x Heat!", rate)
				end
			else
				titleLbl.Text = "$0 / $0"
				subLbl.Text = "8m Storage Cap · Safe Plot"
			end
		end
	end

	-- Update EggIncubator_1..3 timers & visible eggs
	for slot = 1, GameConfig.MaxIncubatorsPerPlot do
		local incModel = plotModel:FindFirstChild("EggIncubator_" .. tostring(slot))
		if not incModel then
			continue
		end
		local eggAnchor = incModel:FindFirstChild("EggAnchor")
		if not eggAnchor or not eggAnchor:IsA("BasePart") then
			continue
		end

		local slotState = if profile then profile.Incubators[slot] else nil
		local timerGui = eggAnchor:FindFirstChild("TimerGui")
		local tCard = if timerGui then timerGui:FindFirstChild("Card") else nil
		local tTitle = if tCard then tCard:FindFirstChild("TitleLabel") else nil
		local tSub = if tCard then tCard:FindFirstChild("SubLabel") else nil

		local existingVisual = incModel:FindFirstChild("DisplayEggModel")
		if slotState and slotState.Rarity then
			eggAnchor.Transparency = 1
			local displayedRarity = if existingVisual
				then existingVisual:GetAttribute("Rarity")
				else nil
			if displayedRarity ~= slotState.Rarity then
				if existingVisual then
					existingVisual:Destroy()
				end
				local built = EggModelFactory.BuildEggModel(slotState.Rarity, {
					Name = "DisplayEggModel",
					Scale = 0.88,
					CFrame = eggAnchor.CFrame,
					Anchored = true,
					AllowTouch = false,
					IsCarried = false,
					IncludeGlow = true,
				})
				built.Model.Parent = incModel
			end
			local remaining = slotState.FinishesAt - now
			if tTitle and tTitle:IsA("TextLabel") and tSub and tSub:IsA("TextLabel") then
				tTitle.Text = string.upper(slotState.Rarity) .. " EGG"
				tSub.Text = if remaining <= 0
					then "READY! Press E to Hatch!"
					else "Hatching: " .. formatSeconds(remaining)
			end
		else
			eggAnchor.Transparency = 1
			if existingVisual then
				existingVisual:Destroy()
			end
			if tTitle and tTitle:IsA("TextLabel") and tSub and tSub:IsA("TextLabel") then
				tTitle.Text = string.format("INCUBATOR #%d", slot)
				tSub.Text = "EMPTY — Extract an Egg!"
			end
		end
	end

	-- Update Plot-Front Leg Dance-Training Pad tier visuals (M10-05)
	local dancePadModel = plotModel:FindFirstChild("PlotTrainingPad")
	if dancePadModel then
		local padLvl = if profile then profile.DancePadLevel else 1
		local padDef = SkyBiomeConfig.GetDancePadUpgrade(padLvl)
		local disc = dancePadModel:FindFirstChild("DancePadTrigger")
		if disc and disc:IsA("BasePart") then
			disc.Color = padDef.PadColor
			local sign = disc:FindFirstChild("DancePadSign")
			local padCard = if sign then sign:FindFirstChild("Card") else nil
			local st = if padCard then padCard:FindFirstChildOfClass("UIStroke") else nil
			local ttl = if padCard then padCard:FindFirstChild("TitleLabel") else nil
			local sub = if padCard then padCard:FindFirstChild("SubLabel") else nil
			if st then
				st.Color = padDef.PadColor
			end
			if ttl and ttl:IsA("TextLabel") then
				ttl.Text = string.format("LV.%d %s", padDef.Level, string.upper(padDef.DisplayName))
				ttl.TextColor3 = padDef.PadColor
			end
			if sub and sub:IsA("TextLabel") then
				sub.Text =
					string.format("%.2fx Power · Step On to Dance & Train!", padDef.Multiplier)
			end
		end
		local inner = dancePadModel:FindFirstChild("DanceInnerRing")
		if inner and inner:IsA("BasePart") then
			inner.Color = padDef.RingColor
		end
	end
end

local function buildPlotSummaries(): { PlotSummary }
	local now = os.time()
	local summaries: { PlotSummary } = table.create(GameConfig.PlotCount)
	for i = 1, GameConfig.PlotCount do
		local owner = plotOwnerByIndex[i]
		local profile = if owner then profiles[owner] else nil
		if owner and profile then
			local mult = getHeatMultiplier(profile, now)
			local gpMult = GamepassService.GetCashMultiplier(owner)
			local equippedPets = getEquippedPetRecords(profile)
			summaries[i] = {
				PlotIndex = i,
				OwnerUserId = owner.UserId,
				OwnerName = owner.DisplayName,
				StoredCash = profile.StoredCollectorCash,
				CashCap = computeStorageCap(profile),
				HeatRemaining = math.max(0, profile.HeatExpiresAt - now),
				CashPerSecTotal = math.floor(computeBaseCashPerSec(profile) * mult * gpMult),
				PetCount = #equippedPets,
				EquippedPets = equippedPets,
				Incubators = profile.Incubators,
			}
		else
			summaries[i] = {
				PlotIndex = i,
				OwnerUserId = nil,
				OwnerName = nil,
				StoredCash = 0,
				CashCap = 0,
				HeatRemaining = 0,
				CashPerSecTotal = 0,
				PetCount = 0,
				EquippedPets = {},
				Incubators = {},
			}
		end
	end
	return summaries
end

local function syncPlayerProfile(player: Player)
	local profile = profiles[player]
	if not profile or player.Parent ~= Players then
		return
	end
	player:SetAttribute("PupuCash", profile.Cash)
	player:SetAttribute("EquippedLegs", profile.EquippedLegs)
	player:SetAttribute("EquippedTrail", profile.EquippedTrail)
	player:SetAttribute("EquippedDance", profile.EquippedDance)
	player:SetAttribute("PlotIndex", plotIndexByPlayer[player] or 0)
	player:SetAttribute("HeatExpiresAt", profile.HeatExpiresAt)
	player:SetAttribute("DancePadLevel", profile.DancePadLevel)

	if profileSyncRemote then
		profileSyncRemote:FireClient(player, profile)
	end
end

local function broadcastPlots()
	if plotsSyncRemote then
		plotsSyncRemote:FireAllClients(buildPlotSummaries())
	end
end

local function loadProfileAsync(userId: number): PupupomppuProfile
	if useMemoryFallback or not profileStore then
		return reconcileProfile(memoryProfiles[userId])
	end

	local key = "player_" .. tostring(userId)
	for attempt = 1, MAX_DATASTORE_RETRIES do
		local ok, result = pcall(function()
			return (profileStore :: DataStore):GetAsync(key)
		end)
		if ok then
			return reconcileProfile(result)
		end
		local errStr = tostring(result)
		if
			string.find(errStr, "StudioAccessToApisNotAllowed", 1, true)
			or string.find(errStr, "Studio access to APIs is not allowed", 1, true)
		then
			useMemoryFallback = true
			return reconcileProfile(memoryProfiles[userId])
		end
		task.wait(0.5 * attempt)
	end

	warn(
		string.format(
			"[PlotAndEconomyService] Failed to load profile for %d; using fresh fallback.",
			userId
		)
	)
	return createDefaultProfile()
end

-- Always uses DataStoreService:UpdateAsync with retry backoff (never blind SetAsync!).
local function saveProfileAsync(userId: number, profile: PupupomppuProfile): boolean
	memoryProfiles[userId] = profile
	if useMemoryFallback or not profileStore then
		return true
	end

	local key = "player_" .. tostring(userId)
	for attempt = 1, MAX_DATASTORE_RETRIES do
		local ok, err = pcall(function()
			(profileStore :: DataStore):UpdateAsync(key, function(_oldData: any)
				return profile
			end)
		end)
		if ok then
			return true
		end
		local errStr = tostring(err)
		if
			string.find(errStr, "StudioAccessToApisNotAllowed", 1, true)
			or string.find(errStr, "Studio access to APIs is not allowed", 1, true)
		then
			useMemoryFallback = true
			return true
		end
		task.wait(0.5 * attempt)
	end

	warn(string.format("[PlotAndEconomyService] UpdateAsync failed for %d after retries.", userId))
	return false
end

local function allocatePlotAtomic(player: Player): number?
	while plotLock do
		task.wait()
	end
	plotLock = true

	local assigned: number? = nil
	for i = 1, GameConfig.PlotCount do
		if plotOwnerByIndex[i] == nil then
			plotOwnerByIndex[i] = player
			plotIndexByPlayer[player] = i
			assigned = i
			break
		end
	end

	plotLock = false
	return assigned
end

local function releasePlotAtomic(player: Player)
	while plotLock do
		task.wait()
	end
	plotLock = true

	local idx = plotIndexByPlayer[player]
	if idx then
		if plotOwnerByIndex[idx] == player then
			plotOwnerByIndex[idx] = nil
		end
		plotIndexByPlayer[player] = nil
	end

	plotLock = false
	if idx then
		updatePlotWorldVisuals(idx)
	end
end

local PlotAndEconomyService = {
	Order = 15,
}

function PlotAndEconomyService.GetProfile(player: Player): PupupomppuProfile?
	return profiles[player]
end

function PlotAndEconomyService.GetPlotIndex(player: Player): number?
	return plotIndexByPlayer[player]
end

function PlotAndEconomyService.GetPlotSpawnCFrame(player: Player): CFrame?
	local plotIdx = plotIndexByPlayer[player]
	if plotIdx then
		local model = getPlotModel(plotIdx)
		local pad = if model then model:FindFirstChild("SpawnPad") else nil
		if pad and pad:IsA("BasePart") then
			return pad.CFrame + Vector3.new(0, 4, 0)
		end
	end
	local worldFolder = Workspace:FindFirstChild("World")
	local lobby = if worldFolder then worldFolder:FindFirstChild("Lobby") else nil
	local fallback = if lobby then lobby:FindFirstChild("LobbySpawn") else nil
	if fallback and fallback:IsA("BasePart") then
		return fallback.CFrame + Vector3.new(0, 4, 0)
	end
	return CFrame.new(0, 5, 42)
end

function PlotAndEconomyService.ActivateHeatMultiplier(player: Player, durationSeconds: number?)
	local profile = profiles[player]
	if not profile then
		return
	end
	local dur = durationSeconds or GameConfig.HeatDurationSeconds
	local target = os.time() + math.floor(dur)
	if target > profile.HeatExpiresAt then
		profile.HeatExpiresAt = target
		dirtyPlayers[player] = true
		syncPlayerProfile(player)
		local plotIdx = plotIndexByPlayer[player]
		if plotIdx then
			updatePlotWorldVisuals(plotIdx)
		end
	end
end

-- Deposits an extracted egg safely into the player's first open incubator or EggInventory.
function PlotAndEconomyService.DepositExtractedEgg(
	player: Player,
	rarity: EggRarity
): (boolean, boolean)
	local profile = profiles[player]
	local eggDef = EggConfig.GetByRarity(rarity)
	if not profile or not eggDef then
		return false, false
	end

	profile.DiscoveredRarities[rarity] = true
	profile.TotalExtractions += 1

	local placedInIncubator = false
	local now = os.time()
	local hatchSec = math.max(
		3,
		math.floor(eggDef.HatchSeconds * GamepassService.GetHatchTimeMultiplier(player) + 0.5)
	)
	for slot = 1, GameConfig.MaxIncubatorsPerPlot do
		local inc = profile.Incubators[slot]
		if inc and inc.Rarity == nil then
			inc.Rarity = rarity
			inc.StartedAt = now
			inc.FinishesAt = now + hatchSec
			placedInIncubator = true
			break
		end
	end

	if not placedInIncubator then
		profile.EggInventory[rarity] = (profile.EggInventory[rarity] or 0) + 1
	end

	PlotAndEconomyService.ActivateHeatMultiplier(player, GameConfig.HeatDurationSeconds)
	dirtyPlayers[player] = true
	syncPlayerProfile(player)

	local plotIdx = plotIndexByPlayer[player]
	if plotIdx then
		updatePlotWorldVisuals(plotIdx)
	end
	broadcastPlots()
	return true, placedInIncubator
end

function PlotAndEconomyService.CollectPlotCash(player: Player, plotIndexArg: number?): boolean
	if not isActionAllowed(player) then
		return false
	end
	local myPlot = plotIndexByPlayer[player]
	-- 100% Safe Home owner enforcement: never allow collecting another player's chest or while InRun!
	if not myPlot or player:GetAttribute("InRunZone") == true then
		return false
	end
	if plotIndexArg ~= nil and plotIndexArg ~= myPlot then
		return false
	end
	local profile = profiles[player]
	if not profile or profile.StoredCollectorCash <= 0 then
		return false
	end

	profile.Cash += profile.StoredCollectorCash
	profile.StoredCollectorCash = 0
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
	updatePlotWorldVisuals(myPlot)
	broadcastPlots()
	return true
end

function PlotAndEconomyService.InteractIncubator(
	player: Player,
	plotIndexArg: number,
	slotIndex: number,
	preferredRarity: EggRarity?
): boolean
	if not isActionAllowed(player) then
		return false
	end
	local myPlot = plotIndexByPlayer[player]
	-- 100% owner-locked: zero cross-plot interaction & never while InRun!
	if not myPlot or plotIndexArg ~= myPlot or player:GetAttribute("InRunZone") == true then
		return false
	end
	if slotIndex ~= slotIndex or math.abs(slotIndex) == math.huge then
		return false
	end
	if slotIndex < 1 or slotIndex > GameConfig.MaxIncubatorsPerPlot then
		return false
	end
	local profile = profiles[player]
	if not profile then
		return false
	end

	local inc = profile.Incubators[slotIndex]
	local now = os.time()

	-- Case 1: Claim hatched pet if finished
	if inc.Rarity ~= nil then
		if now < inc.FinishesAt then
			return false
		end
		local hatchedRarity = inc.Rarity
		local eggDef = EggConfig.GetByRarity(hatchedRarity)
		if not eggDef then
			inc.Rarity = nil
			return false
		end

		local petName = EggConfig.PickPetName(hatchedRarity, rng)
		local isNewPet = profile.DiscoveredPetNames[petName] ~= true
		profile.DiscoveredPetNames[petName] = true

		local autoEquipped = false
		local soldForOverflow = false
		if #profile.Pets < GameConfig.MaxPetInventory then
			local petRec: HatchedPetRecord = {
				Uid = string.format("%d_%d_%d", player.UserId, now, rng:NextInteger(1000, 9999)),
				Name = petName,
				Rarity = hatchedRarity,
				CashPerSec = eggDef.BaseCashPerSec,
			}
			table.insert(profile.Pets, petRec)
			-- Auto-equip freshly hatched pet if an open equip slot is available!
			if #profile.EquippedPetUids < getEffectiveMaxPetSlots(player, profile) then
				table.insert(profile.EquippedPetUids, petRec.Uid)
				autoEquipped = true
			end
		else
			-- Full inventory gracefully awards full egg sell value instead of losing the egg
			profile.Cash += eggDef.SellValueEstimate
			soldForOverflow = true
		end

		inc.Rarity = nil
		inc.StartedAt = 0
		inc.FinishesAt = 0
		dirtyPlayers[player] = true
		syncPlayerProfile(player)
		updatePlotWorldVisuals(myPlot)
		broadcastPlots()

		if eggHatchedRemote and player.Parent == Players then
			eggHatchedRemote:FireClient(player, {
				PetName = petName,
				Rarity = hatchedRarity,
				CashPerSec = eggDef.BaseCashPerSec,
				IsNew = isNewPet,
				AutoEquipped = autoEquipped,
				SoldForOverflow = soldForOverflow,
				SellValue = if soldForOverflow then eggDef.SellValueEstimate else 0,
			})
		end
		return true
	end

	-- Case 2: Place highest-rarity (or requested) egg from inventory into empty incubator
	local chosenRarity: EggRarity? = nil
	if preferredRarity and (profile.EggInventory[preferredRarity] or 0) > 0 then
		chosenRarity = preferredRarity
	else
		for i = #EggConfig.Order, 1, -1 do
			local r = EggConfig.Order[i]
			if (profile.EggInventory[r] or 0) > 0 then
				chosenRarity = r
				break
			end
		end
	end
	if not chosenRarity then
		return false
	end

	local chosenDef = EggConfig.GetByRarity(chosenRarity)
	if not chosenDef then
		return false
	end

	profile.EggInventory[chosenRarity] -= 1
	inc.Rarity = chosenRarity
	inc.StartedAt = now
	inc.FinishesAt = now
		+ math.max(
			3,
			math.floor(
				chosenDef.HatchSeconds * GamepassService.GetHatchTimeMultiplier(player) + 0.5
			)
		)
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
	updatePlotWorldVisuals(myPlot)
	broadcastPlots()
	return true
end

local function handleBuyLegUpgrade(player: Player, legId: unknown)
	if not isActionAllowed(player) or typeof(legId) ~= "string" then
		return
	end
	local def = LegUpgradeConfig.GetById(legId)
	local profile = profiles[player]
	if not def or not profile then
		return
	end
	if profile.OwnedLegs[def.Id] then
		profile.EquippedLegs = def.Id
		dirtyPlayers[player] = true
		syncPlayerProfile(player)
		return
	end
	if profile.Cash < def.Cost then
		return
	end

	profile.Cash -= def.Cost
	profile.OwnedLegs[def.Id] = true
	profile.EquippedLegs = def.Id
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
end

local function handleEquipLegUpgrade(player: Player, legId: unknown)
	if not isActionAllowed(player) or typeof(legId) ~= "string" then
		return
	end
	local profile = profiles[player]
	if not profile or not profile.OwnedLegs[legId] then
		return
	end
	profile.EquippedLegs = legId
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
end

local function handleBuyGear(player: Player, payload: unknown)
	if not isActionAllowed(player) or typeof(payload) ~= "table" then
		return
	end
	local profile = profiles[player]
	if not profile then
		return
	end
	local data = payload :: { [string]: unknown }
	local kind = data.Kind
	local itemId = data.ItemId
	if typeof(kind) ~= "string" or typeof(itemId) ~= "string" then
		return
	end

	if kind == "Tool" then
		local toolDef = ToolConfig.GetTool(itemId)
		if not toolDef or profile.OwnedTools[toolDef.Id] or profile.Cash < toolDef.Cost then
			return
		end
		profile.Cash -= toolDef.Cost
		profile.OwnedTools[toolDef.Id] = true
		dirtyPlayers[player] = true
		syncPlayerProfile(player)
	elseif kind == "Trail" then
		local trailDef = ToolConfig.GetTrail(itemId)
		if not trailDef then
			return
		end
		if profile.OwnedTrails[trailDef.Id] then
			profile.EquippedTrail = trailDef.Id
			dirtyPlayers[player] = true
			syncPlayerProfile(player)
			return
		end
		if profile.Cash < trailDef.Cost then
			return
		end
		profile.Cash -= trailDef.Cost
		profile.OwnedTrails[trailDef.Id] = true
		profile.EquippedTrail = trailDef.Id
		dirtyPlayers[player] = true
		syncPlayerProfile(player)
	end
end

local function handleEquipTrail(player: Player, trailId: unknown)
	if not isActionAllowed(player) or typeof(trailId) ~= "string" then
		return
	end
	local profile = profiles[player]
	if not profile or not profile.OwnedTrails[trailId] then
		return
	end
	profile.EquippedTrail = trailId :: TrailId
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
end

local function handleBuyEgg(player: Player, rarity: unknown)
	if not isActionAllowed(player) or not EggConfig.IsValidRarity(rarity) then
		return
	end
	local profile = profiles[player]
	local eggDef = EggConfig.GetByRarity(rarity :: string)
	if not profile or not eggDef or typeof(eggDef.ShopPrice) ~= "number" then
		return
	end
	local cost = math.max(1, math.floor(eggDef.ShopPrice))
	if profile.Cash < cost then
		return
	end
	profile.Cash -= cost
	PlotAndEconomyService.AddEggToInventory(player, eggDef.Rarity, 1)
end

local function handleBuyDance(player: Player, danceId: unknown)
	if not isActionAllowed(player) or typeof(danceId) ~= "string" then
		return
	end
	local def = DanceConfig.GetById(danceId)
	local profile = profiles[player]
	if not def or not profile then
		return
	end
	if profile.OwnedDances[def.Id] then
		profile.EquippedDance = def.Id
		dirtyPlayers[player] = true
		syncPlayerProfile(player)
		return
	end
	if profile.Cash < def.Cost then
		return
	end
	profile.Cash -= def.Cost
	profile.OwnedDances[def.Id] = true
	profile.EquippedDance = def.Id
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
end

local function handleEquipDance(player: Player, danceId: unknown)
	if not isActionAllowed(player) or typeof(danceId) ~= "string" then
		return
	end
	local profile = profiles[player]
	if not profile or not profile.OwnedDances[danceId] then
		return
	end
	profile.EquippedDance = danceId
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
end

local function bindPlotPrompts()
	for i = 1, GameConfig.PlotCount do
		local plotModel = getPlotModel(i)
		if not plotModel then
			continue
		end

		local collector = plotModel:FindFirstChild("CashCollector")
		local chest = if collector then collector:FindFirstChild("ChestBody") else nil
		local collectPrompt = if chest then chest:FindFirstChild("CollectCashPrompt") else nil
		if collectPrompt and collectPrompt:IsA("ProximityPrompt") then
			globalJanitor:Add(collectPrompt.Triggered:Connect(function(player: Player)
				PlotAndEconomyService.CollectPlotCash(player, i)
			end))
		end

		for slot = 1, GameConfig.MaxIncubatorsPerPlot do
			local incModel = plotModel:FindFirstChild("EggIncubator_" .. tostring(slot))
			local ped = if incModel then incModel:FindFirstChild("Pedestal") else nil
			local incPrompt = if ped then ped:FindFirstChild("IncubatorPrompt") else nil
			if incPrompt and incPrompt:IsA("ProximityPrompt") then
				globalJanitor:Add(incPrompt.Triggered:Connect(function(player: Player)
					PlotAndEconomyService.InteractIncubator(player, i, slot, nil)
				end))
			end
		end
	end
end

function PlotAndEconomyService.Init()
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok and store then
		profileStore = store
	else
		useMemoryFallback = true
	end

	profileSyncRemote = Remotes.GetEvent(Remotes.EventNames.ProfileSync)
	plotsSyncRemote = Remotes.GetEvent(Remotes.EventNames.PlotsSync)
	eggHatchedRemote = Remotes.GetEvent(Remotes.EventNames.EggHatched)

	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestCollectCash).OnServerEvent
			:Connect(function(player: Player)
				PlotAndEconomyService.CollectPlotCash(player, nil)
			end)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestPlaceEggInIncubator).OnServerEvent
			:Connect(function(player: Player, payload: unknown)
				if typeof(payload) ~= "table" then
					return
				end
				local d = payload :: { [string]: unknown }
				local slot = d.SlotIndex
				local rarity = d.Rarity
				local myPlot = plotIndexByPlayer[player]
				if not myPlot or typeof(slot) ~= "number" then
					return
				end
				local chosen: EggRarity? = if EggConfig.IsValidRarity(rarity)
					then rarity :: EggRarity
					else nil
				PlotAndEconomyService.InteractIncubator(player, myPlot, math.floor(slot), chosen)
			end)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestClaimIncubator).OnServerEvent
			:Connect(function(player: Player, slotIndex: unknown)
				local myPlot = plotIndexByPlayer[player]
				if not myPlot or typeof(slotIndex) ~= "number" then
					return
				end
				PlotAndEconomyService.InteractIncubator(player, myPlot, math.floor(slotIndex), nil)
			end)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestBuyLegUpgrade).OnServerEvent
			:Connect(handleBuyLegUpgrade)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestEquipLegUpgrade).OnServerEvent
			:Connect(handleEquipLegUpgrade)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestBuyGear).OnServerEvent:Connect(handleBuyGear)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestBuyEgg).OnServerEvent:Connect(handleBuyEgg)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestEquipTrail).OnServerEvent
			:Connect(handleEquipTrail)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestBuyDance).OnServerEvent:Connect(handleBuyDance)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestEquipDance).OnServerEvent
			:Connect(handleEquipDance)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestUpgradeDancePad).OnServerEvent
			:Connect(function(player: Player)
				PlotAndEconomyService.TryUpgradeDancePad(player)
			end)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestToggleEquipPet).OnServerEvent
			:Connect(function(player: Player, petUid: unknown)
				if typeof(petUid) == "string" then
					PlotAndEconomyService.ToggleEquipPet(player, petUid)
				end
			end)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestEquipBestPets).OnServerEvent
			:Connect(function(player: Player)
				PlotAndEconomyService.EquipBestPets(player)
			end)
	)
	globalJanitor:Add(
		Remotes.GetEvent(Remotes.EventNames.RequestUpgradePetSlots).OnServerEvent
			:Connect(function(player: Player)
				PlotAndEconomyService.TryUpgradePetSlots(player)
			end)
	)

	local initFn = Remotes.GetFunction(Remotes.FunctionNames.RequestInitialState)
	initFn.OnServerInvoke = function(player: Player)
		return {
			Profile = profiles[player],
			PlotIndex = plotIndexByPlayer[player],
			Plots = buildPlotSummaries(),
			OwnedGamepasses = GamepassService.GetOwnedMap(player),
		}
	end
end

function PlotAndEconomyService.Start()
	bindPlotPrompts()

	-- Immediately refresh economy & visuals whenever a player unlocks a Gamepass mid-session
	GamepassService.OnPassUnlocked(function(player: Player, passId: string)
		local profile = profiles[player]
		if not profile then
			return
		end
		if passId == "InstantHatch" then
			if profile.StoredCollectorCash > 0 then
				profile.Cash += profile.StoredCollectorCash
				profile.StoredCollectorCash = 0
			end
			local now = os.time()
			for slot = 1, GameConfig.MaxIncubatorsPerPlot do
				local inc = profile.Incubators[slot]
				if inc and inc.Rarity and inc.FinishesAt > now then
					local rem = inc.FinishesAt - now
					inc.FinishesAt = now + math.max(1, math.floor(rem * 0.5))
				end
			end
		elseif passId == "ExtraPetSlots" then
			local maxSlots = getEffectiveMaxPetSlots(player, profile)
			local eqSet: { [string]: boolean } = {}
			for _, uid in profile.EquippedPetUids do
				eqSet[uid] = true
			end
			local spares: { HatchedPetRecord } = {}
			for _, pet in profile.Pets do
				if not eqSet[pet.Uid] then
					table.insert(spares, pet)
				end
			end
			table.sort(spares, function(a, b)
				return a.CashPerSec > b.CashPerSec
			end)
			for _, pet in spares do
				if #profile.EquippedPetUids >= maxSlots then
					break
				end
				table.insert(profile.EquippedPetUids, pet.Uid)
			end
		end
		dirtyPlayers[player] = true
		syncPlayerProfile(player)
		local plotIdx = plotIndexByPlayer[player]
		if plotIdx then
			updatePlotWorldVisuals(plotIdx)
		end
		broadcastPlots()
	end)

	-- Passive pet income loop (1 Hz, respects 8-minute storage cap + 2x Heat + Gamepass Multipliers)
	local accum = 0
	local autosaveAccum = 0
	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		autosaveAccum += dt

		if accum >= PASSIVE_TICK_SECONDS then
			local elapsed = accum
			accum = 0
			local now = os.time()

			for player, profile in profiles do
				local baseRate = computeBaseCashPerSec(profile)
				if baseRate > 0 then
					local mult = getHeatMultiplier(profile, now) * getServerCashBoostMultiplier(now)
					local gpMult = GamepassService.GetCashMultiplier(player)
					local earned = math.floor(baseRate * mult * gpMult * elapsed + 0.5)
					if GamepassService.HasAutoCollect(player) then
						local totalAdd = earned + profile.StoredCollectorCash
						if totalAdd > 0 then
							profile.Cash += totalAdd
							profile.StoredCollectorCash = 0
							dirtyPlayers[player] = true
							syncPlayerProfile(player)
						end
					else
						local cap = computeStorageCap(profile)
						if profile.StoredCollectorCash < cap and earned > 0 then
							profile.StoredCollectorCash =
								math.min(cap, profile.StoredCollectorCash + earned)
							dirtyPlayers[player] = true
						end
					end
				end

				local plotIdx = plotIndexByPlayer[player]
				if plotIdx then
					updatePlotWorldVisuals(plotIdx)
				end
			end
		end

		if autosaveAccum >= AUTOSAVE_INTERVAL_SECONDS then
			autosaveAccum = 0
			for player, isDirty in dirtyPlayers do
				if isDirty and profiles[player] then
					dirtyPlayers[player] = nil
					task.spawn(saveProfileAsync, player.UserId, profiles[player])
				end
			end
		end
	end))
end

function PlotAndEconomyService.OnPlayerAdded(player: Player)
	local pJan = Janitor.new()
	playerJanitors[player] = pJan

	local profile = loadProfileAsync(player.UserId)
	if player.Parent ~= Players then
		pJan:Destroy()
		playerJanitors[player] = nil
		return
	end

	profiles[player] = profile
	local plotIdx = allocatePlotAtomic(player)

	-- Teleport character cleanly to their Safe Home Plot SpawnPad on every respawn
	local function onCharacterAdded(character: Model)
		local spawnCf = PlotAndEconomyService.GetPlotSpawnCFrame(player)
		if spawnCf then
			task.defer(function()
				if character.Parent then
					character:PivotTo(spawnCf)
				end
			end)
		end
	end

	pJan:Add(player.CharacterAdded:Connect(onCharacterAdded))
	if player.Character then
		onCharacterAdded(player.Character)
	end

	if plotIdx then
		updatePlotWorldVisuals(plotIdx)
	end
	player:SetAttribute("JumpPower", profile.JumpPower)
	player:SetAttribute("BestAltitude", profile.BestAltitude)
	syncPlayerProfile(player)
	broadcastPlots()
end

function PlotAndEconomyService.GetJumpPower(player: Player): number
	local profile = profiles[player]
	if profile then
		return profile.JumpPower
	end
	return SkyBiomeConfig.StartingJumpPower
end

function PlotAndEconomyService.GetDancePadLevel(player: Player): number
	local profile = profiles[player]
	if profile then
		return profile.DancePadLevel
	end
	return 1
end

function PlotAndEconomyService.TryUpgradeDancePad(player: Player): boolean
	if not isActionAllowed(player) then
		return false
	end
	local profile = profiles[player]
	if not profile then
		return false
	end
	local nextDef = SkyBiomeConfig.GetNextDancePadUpgrade(profile.DancePadLevel)
	if not nextDef then
		return false
	end
	if profile.Cash < nextDef.Cost then
		return false
	end

	profile.Cash -= nextDef.Cost
	profile.DancePadLevel = nextDef.Level
	dirtyPlayers[player] = true
	player:SetAttribute("DancePadLevel", profile.DancePadLevel)
	syncPlayerProfile(player)
	local plotIdx = plotIndexByPlayer[player]
	if plotIdx then
		updatePlotWorldVisuals(plotIdx)
	end
	return true
end

function PlotAndEconomyService.ToggleEquipPet(player: Player, petUid: string): boolean
	if not isActionAllowed(player) or typeof(petUid) ~= "string" or #petUid == 0 then
		return false
	end
	local profile = profiles[player]
	if not profile then
		return false
	end

	-- Verify player owns this pet UID
	local ownsPet = false
	for _, pet in profile.Pets do
		if pet.Uid == petUid then
			ownsPet = true
			break
		end
	end
	if not ownsPet then
		return false
	end

	local existingIdx = table.find(profile.EquippedPetUids, petUid)
	if existingIdx then
		table.remove(profile.EquippedPetUids, existingIdx)
	else
		if #profile.EquippedPetUids >= getEffectiveMaxPetSlots(player, profile) then
			return false
		end
		table.insert(profile.EquippedPetUids, petUid)
	end

	dirtyPlayers[player] = true
	syncPlayerProfile(player)
	local plotIdx = plotIndexByPlayer[player]
	if plotIdx then
		updatePlotWorldVisuals(plotIdx)
	end
	broadcastPlots()
	return true
end

function PlotAndEconomyService.EquipBestPets(player: Player): boolean
	if not isActionAllowed(player) then
		return false
	end
	local profile = profiles[player]
	if not profile then
		return false
	end

	local sorted = table.clone(profile.Pets)
	table.sort(sorted, function(a: HatchedPetRecord, b: HatchedPetRecord): boolean
		if a.CashPerSec ~= b.CashPerSec then
			return a.CashPerSec > b.CashPerSec
		end
		return a.Uid < b.Uid
	end)

	table.clear(profile.EquippedPetUids)
	local limit = math.min(#sorted, getEffectiveMaxPetSlots(player, profile))
	for i = 1, limit do
		table.insert(profile.EquippedPetUids, sorted[i].Uid)
	end

	dirtyPlayers[player] = true
	syncPlayerProfile(player)
	local plotIdx = plotIndexByPlayer[player]
	if plotIdx then
		updatePlotWorldVisuals(plotIdx)
	end
	broadcastPlots()
	return true
end

function PlotAndEconomyService.TryUpgradePetSlots(player: Player): boolean
	if not isActionAllowed(player) then
		return false
	end
	local profile = profiles[player]
	if not profile or profile.MaxEquippedPets >= GameConfig.MaxPetEquipSlots then
		return false
	end

	local nextSlot = profile.MaxEquippedPets + 1
	local cost = GameConfig.PetSlotUpgradeCosts[nextSlot]
	if typeof(cost) ~= "number" or profile.Cash < cost then
		return false
	end

	profile.Cash -= cost
	profile.MaxEquippedPets = nextSlot

	-- Auto-equip highest earning unequipped pet into the newly unlocked slot!
	local eqSet: { [string]: boolean } = {}
	for _, uid in profile.EquippedPetUids do
		eqSet[uid] = true
	end
	local bestSpare: HatchedPetRecord? = nil
	for _, pet in profile.Pets do
		if not eqSet[pet.Uid] then
			if not bestSpare or pet.CashPerSec > bestSpare.CashPerSec then
				bestSpare = pet
			end
		end
	end
	if bestSpare and #profile.EquippedPetUids < getEffectiveMaxPetSlots(player, profile) then
		table.insert(profile.EquippedPetUids, bestSpare.Uid)
	end

	dirtyPlayers[player] = true
	syncPlayerProfile(player)
	local plotIdx = plotIndexByPlayer[player]
	if plotIdx then
		updatePlotWorldVisuals(plotIdx)
	end
	broadcastPlots()
	return true
end

function PlotAndEconomyService.AddCash(player: Player, amount: number): number
	local profile = profiles[player]
	if not profile or typeof(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return if profile then profile.Cash else 0
	end
	profile.Cash += math.floor(amount + 0.5)
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
	return profile.Cash
end

function PlotAndEconomyService.SpendCash(player: Player, amount: number): boolean
	local profile = profiles[player]
	if not profile or typeof(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return false
	end
	local cost = math.floor(amount + 0.5)
	if profile.Cash < cost then
		return false
	end
	profile.Cash -= cost
	dirtyPlayers[player] = true
	syncPlayerProfile(player)
	return true
end

function PlotAndEconomyService.AddEggToInventory(
	player: Player,
	rarity: EggRarity,
	count: number?
): boolean
	local profile = profiles[player]
	local eggDef = EggConfig.GetByRarity(rarity)
	if not profile or not eggDef then
		return false
	end
	local qty = math.max(1, math.floor(count or 1))
	profile.DiscoveredRarities[rarity] = true

	-- Auto-place into an open incubator if available, remainder goes to EggInventory
	local remaining = qty
	local now = os.time()
	local hatchSec = math.max(
		3,
		math.floor(eggDef.HatchSeconds * GamepassService.GetHatchTimeMultiplier(player) + 0.5)
	)
	for slot = 1, GameConfig.MaxIncubatorsPerPlot do
		if remaining <= 0 then
			break
		end
		local inc = profile.Incubators[slot]
		if inc and inc.Rarity == nil then
			inc.Rarity = rarity
			inc.StartedAt = now
			inc.FinishesAt = now + hatchSec
			remaining -= 1
		end
	end
	if remaining > 0 then
		profile.EggInventory[rarity] = (profile.EggInventory[rarity] or 0) + remaining
	end

	dirtyPlayers[player] = true
	syncPlayerProfile(player)
	local plotIdx = plotIndexByPlayer[player]
	if plotIdx then
		updatePlotWorldVisuals(plotIdx)
	end
	broadcastPlots()
	return true
end

function PlotAndEconomyService.AddJumpPower(player: Player, amount: number): number
	local profile = profiles[player]
	if not profile or typeof(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return if profile then profile.JumpPower else SkyBiomeConfig.StartingJumpPower
	end
	local gain = math.max(1, math.floor(amount + 0.5))
	profile.JumpPower = math.clamp(
		profile.JumpPower + gain,
		SkyBiomeConfig.StartingJumpPower,
		SkyBiomeConfig.MaxJumpPower
	)
	dirtyPlayers[player] = true
	player:SetAttribute("JumpPower", profile.JumpPower)
	syncPlayerProfile(player)
	return profile.JumpPower
end

function PlotAndEconomyService.RecordBestAltitude(player: Player, altitudeY: number): number
	local profile = profiles[player]
	if not profile or typeof(altitudeY) ~= "number" or altitudeY ~= altitudeY then
		return if profile then profile.BestAltitude else 0
	end
	local rounded = math.max(0, math.floor(altitudeY + 0.5))
	if rounded > profile.BestAltitude then
		profile.BestAltitude = rounded
		dirtyPlayers[player] = true
		player:SetAttribute("BestAltitude", profile.BestAltitude)
		syncPlayerProfile(player)
	end
	return profile.BestAltitude
end

function PlotAndEconomyService.OnPlayerRemoving(player: Player)
	local profile = profiles[player]
	if profile then
		saveProfileAsync(player.UserId, profile)
	end

	profiles[player] = nil
	dirtyPlayers[player] = nil
	actionCooldowns[player] = nil

	local pJan = playerJanitors[player]
	if pJan then
		pJan:Destroy()
		playerJanitors[player] = nil
	end

	releasePlotAtomic(player)
	broadcastPlots()
end

function PlotAndEconomyService.OnShutdown()
	for player, profile in profiles do
		saveProfileAsync(player.UserId, profile)
	end
	globalJanitor:Cleanup()
	for player, pJan in playerJanitors do
		pJan:Destroy()
		playerJanitors[player] = nil
	end
end

return table.freeze(PlotAndEconomyService)
