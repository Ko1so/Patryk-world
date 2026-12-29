--!strict
-- [DEV 1] M13-03: Centralized HighlightBudgetManager (Order = 66, HARD CAP = 24 Highlights).
-- Replaces mass static Highlights across the Lobby (which broke Roblox's 31-Highlight engine cap
-- on 8+ player servers and cluttered everyday stations/players/normal pets) with a lean,
-- zero-allocation 24-slot pre-allocated pool governed by a strict 3-tier priority stack:
--   Priority 1 (FTUE):        Active tutorial target (Space Jump Pad / Bronze Gate / Incubator #1)
--                             with a soft golden pulse!
--   Priority 2 (Interaction): Closest interactive station/prompt within < 12 studs of the player!
--   Priority 3 (Flex Pets):   Nearest IsHuge, IsSecret, or Mutated roaming pets by camera distance!
-- Zero leaks: cleans up on Destroying / CharacterRemoving / Cleanup.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local MAX_HIGHLIGHTS = 24
local INTERACT_RADIUS_STUDS = 12
local FLEX_PET_MAX_DISTANCE = 150
local REFRESH_INTERVAL_SECONDS = 0.25

local FTUE_GOLD = Color3.fromRGB(255, 214, 62)
local INTERACT_OUTLINE = Color3.fromRGB(255, 244, 186)

type HighlightRequest = {
	Target: Instance,
	Priority: number, -- 1 = FTUE, 2 = Interaction, 3 = Flex Pet
	SortDist: number,
	FillColor: Color3,
	FillTransparency: number,
	OutlineColor: Color3,
	OutlineTransparency: number,
}

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local pool: { Highlight } = {}
local requests: { HighlightRequest } = {}
local cachedPrompts: { ProximityPrompt } = {}
local promptCacheDirty = true

local cachedRoot: BasePart? = nil
local ftueSlotIndex: number? = nil
local activeCount = 0
local refreshAccum = 0
local pulseClock = 0
local initialized = false

local function getTargetPosition(inst: Instance): Vector3?
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Model") then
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
	end
	return nil
end

local function createPooledHighlight(parent: Instance, idx: number): Highlight
	local hl = Instance.new("Highlight")
	hl.Name = "BudgetHighlight_" .. tostring(idx)
	hl.FillTransparency = 1
	hl.OutlineTransparency = 0.1
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Enabled = false
	hl.Parent = parent
	return hl
end

local function resolveFTUETarget(): Instance?
	if localPlayer:GetAttribute("IsInFTUE") ~= true then
		return nil
	end
	local step = localPlayer:GetAttribute("FTUEStep")
	if step == "LAUNCH" then
		for _, inst in CollectionService:GetTagged(Remotes.Tags.BouncePad) do
			if inst.Parent then
				return if inst.Parent:IsA("Model") then inst.Parent else inst
			end
		end
	elseif step == "ESCAPE" then
		for _, portal in CollectionService:GetTagged(Remotes.Tags.ExtractionPortal) do
			if portal:IsA("BasePart") and portal.Parent then
				local tier = portal:GetAttribute("PortalTier")
				if typeof(tier) == "number" and math.floor(tier) == 1 then
					return if portal.Parent:IsA("Model") then portal.Parent else portal
				end
			end
		end
	elseif step == "HATCH" then
		local plotIdx = localPlayer:GetAttribute("PlotIndex")
		local world = Workspace:FindFirstChild("World")
		local lobby = if world then world:FindFirstChild("Lobby") else nil
		local plots = if lobby then lobby:FindFirstChild("Plots") else nil
		if typeof(plotIdx) == "number" and plots then
			local plotModel = plots:FindFirstChild("Plot_" .. tostring(plotIdx))
			local inc1 = if plotModel then plotModel:FindFirstChild("EggIncubator_1") else nil
			if inc1 and inc1.Parent then
				return inc1
			end
		end
	end
	return nil
end

local function rebuildPromptCache()
	table.clear(cachedPrompts)
	promptCacheDirty = false
	local world = Workspace:FindFirstChild("World")
	local lobby = if world then world:FindFirstChild("Lobby") else nil
	if not lobby then
		return
	end
	for _, desc in lobby:GetDescendants() do
		if desc:IsA("ProximityPrompt") then
			table.insert(cachedPrompts, desc)
		end
	end
end

local function resolveClosestInteractTarget(playerPos: Vector3): (Instance?, number)
	if promptCacheDirty then
		rebuildPromptCache()
	end
	local bestTarget: Instance? = nil
	local bestDist = INTERACT_RADIUS_STUDS

	for i = #cachedPrompts, 1, -1 do
		local prompt = cachedPrompts[i]
		if not prompt.Parent then
			table.remove(cachedPrompts, i)
			continue
		end
		if not prompt.Enabled then
			continue
		end
		local holder = prompt.Parent
		local pos = getTargetPosition(holder)
		if not pos then
			continue
		end
		local dist = (pos - playerPos).Magnitude
		if dist <= bestDist then
			local target: Instance = holder
			local ancModel = holder:FindFirstAncestorOfClass("Model")
			if
				ancModel
				and ancModel.Parent
				and ancModel.Name ~= "Plots"
				and string.sub(ancModel.Name, 1, 5) ~= "Plot_"
			then
				target = ancModel
			end
			bestDist = dist
			bestTarget = target
		end
	end

	return bestTarget, bestDist
end

local function collectFlexPetRequests(camPos: Vector3, seen: { [Instance]: boolean })
	local world = Workspace:FindFirstChild("World")
	local lobby = if world then world:FindFirstChild("Lobby") else nil
	local plots = if lobby then lobby:FindFirstChild("Plots") else nil
	if not plots then
		return
	end

	for _, plotModel in plots:GetChildren() do
		local enc = plotModel:FindFirstChild("PetEnclosure")
		local container = if enc then enc:FindFirstChild("PlotRoamingPetsModel") else nil
		if not container then
			continue
		end
		for _, petModel in container:GetChildren() do
			if not petModel:IsA("Model") or seen[petModel] then
				continue
			end
			if petModel:GetAttribute("IsFlexPet") ~= true then
				continue
			end
			local pos = getTargetPosition(petModel)
			if not pos then
				continue
			end
			local dist = (pos - camPos).Magnitude
			if dist > FLEX_PET_MAX_DISTANCE then
				continue
			end
			local rawAccent = petModel:GetAttribute("FlexAccentColor")
			local accent = if typeof(rawAccent) == "Color3" then rawAccent else FTUE_GOLD
			seen[petModel] = true
			table.insert(requests, {
				Target = petModel,
				Priority = 3,
				SortDist = dist,
				FillColor = accent,
				FillTransparency = 0.86,
				OutlineColor = accent,
				OutlineTransparency = 0.08,
			})
		end
	end
end

local function refreshBudget()
	table.clear(requests)
	ftueSlotIndex = nil

	local root = cachedRoot
	local cam = Workspace.CurrentCamera
	local playerPos = if root and root.Parent
		then root.Position
		elseif cam then cam.CFrame.Position
		else Vector3.zero
	local camPos = if cam then cam.CFrame.Position else playerPos

	local seen: { [Instance]: boolean } = {}

	-- Priority 1: Active FTUE Tutorial Target (soft golden pulse)
	local ftueTarget = resolveFTUETarget()
	if ftueTarget and ftueTarget.Parent then
		seen[ftueTarget] = true
		table.insert(requests, {
			Target = ftueTarget,
			Priority = 1,
			SortDist = 0,
			FillColor = FTUE_GOLD,
			FillTransparency = 0.78,
			OutlineColor = FTUE_GOLD,
			OutlineTransparency = 0.04,
		})
	end

	-- Priority 2: Closest Interactive Station (< 12 studs)
	local interactTarget, interactDist = resolveClosestInteractTarget(playerPos)
	if interactTarget and interactTarget.Parent and not seen[interactTarget] then
		seen[interactTarget] = true
		table.insert(requests, {
			Target = interactTarget,
			Priority = 2,
			SortDist = interactDist,
			FillColor = INTERACT_OUTLINE,
			FillTransparency = 1,
			OutlineColor = INTERACT_OUTLINE,
			OutlineTransparency = 0.14,
		})
	end

	-- Priority 3: Nearest Huge / Secret / Mutated Flex Pets
	collectFlexPetRequests(camPos, seen)

	table.sort(requests, function(a, b)
		if a.Priority ~= b.Priority then
			return a.Priority < b.Priority
		end
		return a.SortDist < b.SortDist
	end)

	local count = math.min(#requests, MAX_HIGHLIGHTS)
	activeCount = count
	for i = 1, MAX_HIGHLIGHTS do
		local hl = pool[i]
		local req = if i <= count then requests[i] else nil
		if req and req.Target.Parent then
			hl.Adornee = req.Target
			hl.FillColor = req.FillColor
			hl.FillTransparency = req.FillTransparency
			hl.OutlineColor = req.OutlineColor
			hl.OutlineTransparency = req.OutlineTransparency
			hl.Enabled = true
			if req.Priority == 1 then
				ftueSlotIndex = i
			end
		else
			hl.Adornee = nil
			hl.Enabled = false
		end
	end
end

local function bindCharacterRoot(character: Model?)
	cachedRoot = nil
	if not character then
		return
	end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		cachedRoot = hrp
		return
	end
	task.spawn(function()
		local waited = character:WaitForChild("HumanoidRootPart", 8)
		if localPlayer.Character == character and waited and waited:IsA("BasePart") then
			cachedRoot = waited
		end
	end)
end

local HighlightBudgetManager = {
	Order = 66,
	MaxHighlights = MAX_HIGHLIGHTS,
}

function HighlightBudgetManager.GetActiveCount(): number
	return activeCount
end

function HighlightBudgetManager.Init()
	if initialized then
		return
	end
	initialized = true

	local existing = Workspace:FindFirstChild("ClientHighlightBudgetPool")
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "ClientHighlightBudgetPool"
	folder.Parent = Workspace
	globalJanitor:Add(folder)

	table.clear(pool)
	for i = 1, MAX_HIGHLIGHTS do
		table.insert(pool, createPooledHighlight(folder, i))
	end
end

function HighlightBudgetManager.Start()
	bindCharacterRoot(localPlayer.Character)
	globalJanitor:Add(localPlayer.CharacterAdded:Connect(function(char: Model)
		bindCharacterRoot(char)
		task.defer(refreshBudget)
	end))
	globalJanitor:Add(localPlayer.CharacterRemoving:Connect(function()
		cachedRoot = nil
		for _, hl in pool do
			hl.Adornee = nil
			hl.Enabled = false
		end
		activeCount = 0
		ftueSlotIndex = nil
	end))

	-- Watch Lobby descendants so newly added station prompts are picked up automatically
	local world = Workspace:FindFirstChild("World")
	local lobby = if world then world:FindFirstChild("Lobby") else nil
	if lobby then
		globalJanitor:Add(lobby.DescendantAdded:Connect(function(desc: Instance)
			if desc:IsA("ProximityPrompt") then
				promptCacheDirty = true
			end
		end))
		globalJanitor:Add(lobby.DescendantRemoving:Connect(function(desc: Instance)
			if desc:IsA("ProximityPrompt") then
				promptCacheDirty = true
			end
		end))
	end

	globalJanitor:Add(localPlayer:GetAttributeChangedSignal("FTUEStep"):Connect(refreshBudget))
	globalJanitor:Add(localPlayer:GetAttributeChangedSignal("IsInFTUE"):Connect(refreshBudget))

	refreshBudget()

	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		-- Gentle golden pulse on Priority 1 FTUE Highlight (zero allocations!)
		local fIdx = ftueSlotIndex
		if fIdx then
			local hl = pool[fIdx]
			if hl and hl.Enabled then
				pulseClock += dt * 3.6
				local wave = 0.5 + 0.5 * math.sin(pulseClock)
				hl.FillTransparency = 0.72 + wave * 0.16
				hl.OutlineTransparency = 0.02 + wave * 0.18
			end
		end

		refreshAccum += dt
		if refreshAccum >= REFRESH_INTERVAL_SECONDS then
			refreshAccum = 0
			refreshBudget()
		end
	end))
end

function HighlightBudgetManager.Cleanup()
	globalJanitor:Cleanup()
	table.clear(pool)
	table.clear(requests)
	table.clear(cachedPrompts)
	cachedRoot = nil
	ftueSlotIndex = nil
	activeCount = 0
end

return table.freeze(HighlightBudgetManager)
