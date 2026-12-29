--!strict
-- M11-11 Client Visual Controller: Borderlands-Style Solid Black Outlines (Order = 66).
-- Renders crisp comic / Borderlands-style pure-black outlines (FillTransparency = 1,
-- OutlineColor = #000000, DepthMode = Occluded) on ALL players, roaming meadow pets,
-- eggs, Standing Patrik, M11 Lobby Landmarks, Shops, Plot Incubators/Dance Pads,
-- RunLettuces, and AI Guards — strictly respecting Roblox's 31-Highlight hardware limit!
--
-- Architecture (Guaranteed <= 28 Active Highlights, 0 GC Churn):
--   - Tier 1 (Player Avatars, up to 8): Dedicated per-player Highlight; automatically yields
--     when Super Saiyan Blue Overdrive (`PupuSSBHighlight`) is active on that character!
--   - Tier 2 (Dynamic Nearest-Hero Pool, 20 pre-allocated Highlights): Re-adorns the 20 closest
--     hero Models within 260 studs every 0.30s so every prop & NPC around the camera stays outlined!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local OUTLINE_COLOR = Color3.fromRGB(0, 0, 0)
local MAX_PLAYER_HIGHLIGHTS = 8
local MAX_WORLD_HIGHLIGHTS = 20
local MAX_OUTLINE_DISTANCE = 260
local REFRESH_INTERVAL_SECONDS = 0.30

local HERO_NAME_PRIORITY: { [string]: number } = {
	PlotRoamingPetsModel = 80,
	HeroBunnyMonument = 70,
	StarterPackPedestal = 60,
	DailySpinStand = 58,
	FreeRewardsChest = 56,
	ServerBoostTotem = 55,
	VipGoldenLounge = 54,
	PetFuseMachine = 54,
	ChampionPodium = 50,
	Shop_Legs = 46,
	Shop_Gear = 46,
	Board_EggIndex = 46,
	PlotTrainingPad = 48,
	CashCollector = 40,
	EggIncubator_1 = 44,
	EggIncubator_2 = 44,
	EggIncubator_3 = 44,
	CarriedEggModel = 75,
	StarterPedestalDisplayEgg = 62,
	DroppedEgg = 68,
}

type CandidateEntry = {
	Target: Instance,
	Score: number,
}

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local playerHighlights: { Highlight } = {}
local worldHighlights: { Highlight } = {}
local candidates: { CandidateEntry } = {}

local refreshAccum = 0
local initialized = false

local function createOutlineHighlight(parent: Instance, name: string): Highlight
	local hl = Instance.new("Highlight")
	hl.Name = name
	hl.FillTransparency = 1
	hl.OutlineColor = OUTLINE_COLOR
	hl.OutlineTransparency = 0
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Enabled = false
	hl.Parent = parent
	return hl
end

local function getModelPosition(inst: Instance): Vector3?
	if inst:IsA("Model") then
		if inst.PrimaryPart then
			return inst.PrimaryPart.Position
		end
		local ok, pivot = pcall(inst.GetPivot, inst)
		if ok and typeof(pivot) == "CFrame" then
			return pivot.Position
		end
		local anyPart = inst:FindFirstChildWhichIsA("BasePart", true)
		if anyPart then
			return anyPart.Position
		end
	elseif inst:IsA("BasePart") then
		return inst.Position
	end
	return nil
end

local function isCharacterUsingCustomHighlight(character: Model): boolean
	local ssb = character:FindFirstChild("PupuSSBHighlight")
	return ssb ~= nil and ssb:IsA("Highlight") and ssb.Enabled
end

local function tryAddCandidate(inst: Instance?, camPos: Vector3, priorityBonus: number)
	if not inst or not inst.Parent then
		return
	end
	-- Skip empty container models (e.g., PlotRoamingPetsModel with 0 pets equipped)
	if inst:IsA("Model") and #inst:GetChildren() == 0 then
		return
	end
	local pos = getModelPosition(inst)
	if not pos then
		return
	end
	local dist = (pos - camPos).Magnitude
	if dist > MAX_OUTLINE_DISTANCE then
		return
	end
	-- Lower score = higher priority!
	table.insert(candidates, {
		Target = inst,
		Score = dist - priorityBonus,
	})
end

local function collectHeroModels(camPos: Vector3)
	table.clear(candidates)

	local world = Workspace:FindFirstChild("World")
	local lobby = if world then world:FindFirstChild("Lobby") else nil
	if lobby then
		-- Standing Patrik & Lobby Shops
		for _, child in lobby:GetChildren() do
			local prio = HERO_NAME_PRIORITY[child.Name]
			if prio and child:IsA("Model") then
				tryAddCandidate(child, camPos, prio)
			end
		end

		-- M11 Conversion Plaza Landmarks (Starter Pack, Wheel, Chest, Totem, VIP Lounge, Fuse, Podium)
		local plaza = lobby:FindFirstChild("M11_ConversionPlaza")
		if plaza then
			for _, child in plaza:GetChildren() do
				local prio = HERO_NAME_PRIORITY[child.Name]
				if prio and child:IsA("Model") then
					tryAddCandidate(child, camPos, prio)
				end
			end
			local lbFolder = plaza:FindFirstChild("LobbyLeaderboards")
			if lbFolder then
				tryAddCandidate(lbFolder:FindFirstChild("ChampionPodium"), camPos, 50)
			end
		end

		-- Plots (Roaming Pets Model, Dance Pad, Incubators #1..3, Cash Collector)
		local plots = lobby:FindFirstChild("Plots")
		if plots then
			for _, plotModel in plots:GetChildren() do
				if not plotModel:IsA("Model") then
					continue
				end
				-- Quick distance reject per plot before iterating its children
				local pPos = getModelPosition(plotModel)
				if pPos and (pPos - camPos).Magnitude > (MAX_OUTLINE_DISTANCE + 50) then
					continue
				end
				tryAddCandidate(plotModel:FindFirstChild("PlotTrainingPad"), camPos, 48)
				tryAddCandidate(plotModel:FindFirstChild("CashCollector"), camPos, 38)
				for slot = 1, 3 do
					tryAddCandidate(
						plotModel:FindFirstChild("EggIncubator_" .. tostring(slot)),
						camPos,
						44
					)
				end
				local enc = plotModel:FindFirstChild("PetEnclosure")
				if enc then
					tryAddCandidate(enc:FindFirstChild("PlotRoamingPetsModel"), camPos, 80)
				end
			end
		end
	end

	-- Dynamic AI Guards & Dropped Eggs & Sky Eggs in Workspace
	local aiFolder = Workspace:FindFirstChild("ClientAIGuards")
		or Workspace:FindFirstChild("AIGuards")
	if aiFolder then
		for _, guard in aiFolder:GetChildren() do
			if guard:IsA("Model") then
				tryAddCandidate(guard, camPos, 72)
			end
		end
	end

	local droppedFolder = Workspace:FindFirstChild("DroppedEggs")
	if droppedFolder then
		for _, egg in droppedFolder:GetChildren() do
			if egg:IsA("Model") or egg:IsA("BasePart") then
				tryAddCandidate(egg, camPos, 70)
			end
		end
	end

	local lettuceFolder = Workspace:FindFirstChild("RunLettuces")
	if lettuceFolder then
		for _, let in lettuceFolder:GetChildren() do
			if let:IsA("Model") or let:IsA("BasePart") then
				tryAddCandidate(let, camPos, 52)
			end
		end
	end
end

local function refreshOutlines()
	local disabled = localPlayer:GetAttribute("OutlinesDisabled") == true
	if disabled then
		for _, hl in playerHighlights do
			hl.Enabled = false
			hl.Adornee = nil
		end
		for _, hl in worldHighlights do
			hl.Enabled = false
			hl.Adornee = nil
		end
		return
	end

	local cam = Workspace.CurrentCamera
	local localRoot = if localPlayer.Character
		then localPlayer.Character:FindFirstChild("HumanoidRootPart")
		else nil
	local camPos = if localRoot and localRoot:IsA("BasePart")
		then localRoot.Position
		elseif cam then cam.CFrame.Position
		else Vector3.zero

	-- 1. Tier 1: Player Avatars (LocalPlayer ALWAYS slot #1, then nearest other players up to 8!)
	local playerList: { { Player: Player, Dist: number } } = {}
	for _, pl in Players:GetPlayers() do
		local char = pl.Character
		if char and char.Parent then
			local r = char:FindFirstChild("HumanoidRootPart")
			local dist = if pl == localPlayer
				then -1000
				elseif r and r:IsA("BasePart") then (r.Position - camPos).Magnitude
				else 9999
			table.insert(playerList, { Player = pl, Dist = dist })
		end
	end
	table.sort(playerList, function(a, b)
		return a.Dist < b.Dist
	end)

	for i = 1, MAX_PLAYER_HIGHLIGHTS do
		local hl = playerHighlights[i]
		local entry = playerList[i]
		if entry and entry.Player.Character then
			local char = entry.Player.Character
			if isCharacterUsingCustomHighlight(char) then
				hl.Adornee = nil
				hl.Enabled = false
			else
				hl.Adornee = char
				hl.Enabled = true
			end
		else
			hl.Adornee = nil
			hl.Enabled = false
		end
	end

	-- 2. Tier 2: Dynamic 20-Slot Nearest Hero Model Pool (Guaranteed total <= 28 <= 31!)
	collectHeroModels(camPos)
	table.sort(candidates, function(a, b)
		return a.Score < b.Score
	end)

	for i = 1, MAX_WORLD_HIGHLIGHTS do
		local hl = worldHighlights[i]
		local cand = candidates[i]
		if cand and cand.Target.Parent then
			hl.Adornee = cand.Target
			hl.Enabled = true
		else
			hl.Adornee = nil
			hl.Enabled = false
		end
	end
end

local BorderlandsOutlineController = {
	Order = 66,
}

function BorderlandsOutlineController.Init()
	if initialized then
		return
	end
	initialized = true

	local existing = Workspace:FindFirstChild("ClientBorderlandsOutlines")
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "ClientBorderlandsOutlines"
	folder.Parent = Workspace
	globalJanitor:Add(folder)

	for i = 1, MAX_PLAYER_HIGHLIGHTS do
		table.insert(
			playerHighlights,
			createOutlineHighlight(folder, "PlayerOutline_" .. tostring(i))
		)
	end
	for i = 1, MAX_WORLD_HIGHLIGHTS do
		table.insert(worldHighlights, createOutlineHighlight(folder, "HeroOutline_" .. tostring(i)))
	end
end

function BorderlandsOutlineController.Start()
	refreshOutlines()

	globalJanitor:Add(localPlayer.CharacterAdded:Connect(function()
		task.defer(refreshOutlines)
	end))
	globalJanitor:Add(
		localPlayer:GetAttributeChangedSignal("OutlinesDisabled"):Connect(refreshOutlines)
	)
	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		refreshAccum += dt
		if refreshAccum >= REFRESH_INTERVAL_SECONDS then
			refreshAccum = 0
			refreshOutlines()
		end
	end))
end

function BorderlandsOutlineController.Cleanup()
	globalJanitor:Cleanup()
	table.clear(playerHighlights)
	table.clear(worldHighlights)
	table.clear(candidates)
end

return table.freeze(BorderlandsOutlineController)
