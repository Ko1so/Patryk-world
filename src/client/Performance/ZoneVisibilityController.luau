--!strict
-- Lane A (LOBBY Client Performance LOD):
-- When the local player enters InRun (Z < -2), locally disables all Lobby Plot pet
-- ParticleEmitters and Beams to keep PC & Mobile locked at 60 FPS; restores them
-- immediately upon returning to the Safe Home Lobby. Zero per-frame GetDescendants().

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local CHECK_INTERVAL_SECONDS = 0.15

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local plotsJanitor = Janitor.new()

-- Event-driven cache of Lobby plot ParticleEmitters & Beams (original Enabled state preserved)
local cachedEffects: { [Instance]: boolean } = {}
local lobbyEffectsSuppressed = false
local cachedRoot: BasePart? = nil

local function isLodTarget(inst: Instance): boolean
	return inst:IsA("ParticleEmitter") or inst:IsA("Beam")
end

local function registerEffect(inst: Instance)
	if not isLodTarget(inst) or cachedEffects[inst] ~= nil then
		return
	end
	local origEnabled = (inst :: any).Enabled == true
	cachedEffects[inst] = origEnabled
	if lobbyEffectsSuppressed then
		(inst :: any).Enabled = false
	end
end

local function unregisterEffect(inst: Instance)
	cachedEffects[inst] = nil
end

local function setLobbyEffectsSuppressed(suppress: boolean)
	if lobbyEffectsSuppressed == suppress then
		return
	end
	lobbyEffectsSuppressed = suppress

	for inst, origEnabled in cachedEffects do
		if inst.Parent == nil then
			cachedEffects[inst] = nil
		else
			(inst :: any).Enabled = if suppress then false else origEnabled
		end
	end
end

local function watchPlotsFolder(plotsFolder: Instance)
	plotsJanitor:Cleanup()
	table.clear(cachedEffects)

	for _, desc in plotsFolder:GetDescendants() do
		registerEffect(desc)
	end
	plotsJanitor:Add(plotsFolder.DescendantAdded:Connect(registerEffect))
	plotsJanitor:Add(plotsFolder.DescendantRemoving:Connect(unregisterEffect))
end

local function tryBindLobbyPlots()
	local worldFolder = Workspace:FindFirstChild("World")
	local lobby = if worldFolder then worldFolder:FindFirstChild("Lobby") else nil
	local plots = if lobby then lobby:FindFirstChild("Plots") else nil
	if plots then
		watchPlotsFolder(plots)
	end
end

local function bindCharacter(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 5)
	if root and root:IsA("BasePart") then
		cachedRoot = root
	end
end

local ZoneVisibilityController = {
	Order = 56,
}

function ZoneVisibilityController.IsLobbyLodSuppressed(): boolean
	return lobbyEffectsSuppressed
end

function ZoneVisibilityController.Init()
	tryBindLobbyPlots()
end

function ZoneVisibilityController.Start()
	-- Re-bind cleanly if Workspace/World/Lobby/Plots is built after client join
	janitor:Add(Workspace.ChildAdded:Connect(function(child: Instance)
		if child.Name == "World" then
			task.defer(tryBindLobbyPlots)
		end
	end))

	janitor:Add(localPlayer.CharacterAdded:Connect(bindCharacter))
	janitor:Add(localPlayer.CharacterRemoving:Connect(function()
		cachedRoot = nil
		setLobbyEffectsSuppressed(false)
	end))
	if localPlayer.Character then
		task.spawn(bindCharacter, localPlayer.Character)
	end

	-- React immediately when server toggles InRunZone attribute
	janitor:Add(localPlayer:GetAttributeChangedSignal("InRunZone"):Connect(function()
		local inRun = localPlayer:GetAttribute("InRunZone") == true
		setLobbyEffectsSuppressed(inRun)
	end))

	-- Lightweight Z-threshold check (every 0.15s, zero allocations)
	local accum = 0
	janitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum < CHECK_INTERVAL_SECONDS then
			return
		end
		accum = 0

		local root = cachedRoot
		if not root or not root.Parent then
			return
		end
		local inRunAttr = localPlayer:GetAttribute("InRunZone") == true
		local inRunPos = root.Position.Z < GameConfig.WorldCoordinates.RunEntryZ
		setLobbyEffectsSuppressed(inRunAttr or inRunPos)
	end))
end

function ZoneVisibilityController.Cleanup()
	setLobbyEffectsSuppressed(false)
	janitor:Cleanup()
	plotsJanitor:Cleanup()
	table.clear(cachedEffects)
	cachedRoot = nil
end

return table.freeze(ZoneVisibilityController)
