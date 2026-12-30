--!strict
-- M12-20: Live biome hazards after the Gold Gate (Order = 60).
--   Prehistoric : a log rolls down the road            -> jump
--   Winter      : an avalanche buries half of the road -> switch sides
--   Harbor      : cannon shots on alternating sides    -> weave
--   Harvest     : hay bales and low bars               -> jump, slide
-- Only the runner carrying an egg gets them, rolled anew for every run and simulated on their own
-- client like the rest of the movement. A hit costs flow and speed, never the egg.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HazardConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("HazardConfig") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local ParkourFolder = ClientRoot:WaitForChild("ParkourEngine")
local CameraEngine = require(ParkourFolder:WaitForChild("CameraEngine") :: ModuleScript)
local MovementController = require(ParkourFolder:WaitForChild("MovementController") :: ModuleScript)
local TrackHazardView =
	require(ClientRoot:WaitForChild("UI"):WaitForChild("TrackHazardView") :: ModuleScript)
local ChaserScareController =
	require(script.Parent:WaitForChild("ChaserScareController") :: ModuleScript)

export type ActiveHazard = {
	Order: number,
	Kind: HazardConfig.HazardKind,
	Side: number,
	CFrame: CFrame,
	StartedAt: number,
	HasImpacted: boolean,
	IsSpent: boolean,
	View: TrackHazardView.HazardView,
}

-- Standing height of the character root above the road
local ROOT_HEIGHT = 3
local CLEARED_BEHIND_STUDS = 4
local HIT_RED = Color3.fromRGB(255, 70, 52)

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()
local active: { [number]: ActiveHazard } = {}
local handled: { [number]: boolean } = {} -- points already rolled during this run
local runSeed = 0
local immuneUntil = 0
local hitCount = 0
local impactSound: Sound? = nil

local function clearHazards()
	for _, hazard in active do
		hazard.View.Destroy()
	end
	table.clear(active)
end

local function startRun()
	clearHazards()
	table.clear(handled)
	runSeed = Random.new():NextInteger(1, 1_000_000)
	hitCount = 0
end

local function playImpact(speed: number, volume: number)
	if impactSound and localPlayer:GetAttribute("SfxMuted") ~= true then
		impactSound.PlaybackSpeed = speed
		impactSound.Volume = volume
		impactSound.TimePosition = 0
		impactSound:Play()
	end
end

local function isHit(hazard: ActiveHazard, rootPos: Vector3, age: number): boolean
	local rel = hazard.CFrame:PointToObjectSpace(rootPos)
	if math.abs(rel.X) > HazardConfig.RoadHalfWidth then
		return false -- on a side route
	end
	local feet = rel.Y - ROOT_HEIGHT
	if hazard.Kind == "Log" then
		local offset = rel.Z - TrackHazardView.GetLogOffset(age)
		return math.abs(offset) < 2.6 and feet < HazardConfig.LogDiameter - 1.2
	elseif hazard.Kind == "HayBale" then
		return math.abs(rel.Z) < 2.4 and feet < HazardConfig.BaleHeight - 0.8
	elseif hazard.Kind == "LowBar" then
		return math.abs(rel.Z) < 1.8
			and feet < HazardConfig.BarClearance + HazardConfig.BarHeight
			and MovementController.GetTelemetry().State ~= "Slide"
	end
	if not hazard.HasImpacted then
		return false
	elseif hazard.Kind == "Avalanche" then
		return math.abs(rel.Z) < HazardConfig.AvalancheLength * 0.5
			and rel.X * hazard.Side > 0.8
			and feet < 4.5
	end
	local flat = Vector3.new(rel.X - hazard.Side * HazardConfig.CannonOffset, 0, rel.Z)
	return flat.Magnitude < HazardConfig.CannonRadius - 0.5 and feet < 3
end

local function onHit()
	hitCount += 1
	immuneUntil = os.clock() + HazardConfig.HitImmunitySeconds
	MovementController.ApplyHazardHit()
	playImpact(1.25, 0.8)
	if not GuiService.ReducedMotionEnabled then
		CameraEngine.TriggerShake(1.6, 0.35)
	end
	ChaserScareController.ShowCue("OUCH! FLOW LOST!", HIT_RED, 0.9)
end

local function rollPoint(point: BasePart, order: number, now: number)
	handled[order] = true
	local biome, slot = point:GetAttribute("Biome"), point:GetAttribute("Slot")
	if typeof(biome) ~= "string" or typeof(slot) ~= "number" then
		return
	end
	local spec = HazardConfig.Roll(biome, slot, order, runSeed)
	if spec then
		active[order] = {
			Order = order,
			Kind = spec.Kind,
			Side = spec.Side,
			CFrame = point.CFrame,
			StartedAt = now,
			HasImpacted = false,
			IsSpent = false,
			View = TrackHazardView.new(spec, point.CFrame),
		}
	end
end

local function step()
	if localPlayer:GetAttribute("CarriedEggRarity") == nil then
		return
	end
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return
	end
	local now = os.clock()
	local position = root.Position
	-- The highway always runs toward -Z
	local speed = math.max(0, -root.AssemblyLinearVelocity.Z)
	local reach = math.max(HazardConfig.MinWarningStuds, speed * HazardConfig.WarningSeconds)

	for _, point in CollectionService:GetTagged(HazardConfig.PointTag) do
		local order = point:GetAttribute("Order")
		if typeof(order) ~= "number" or handled[order] or not point:IsA("BasePart") then
			continue
		end
		local ahead = position.Z - point.Position.Z
		if ahead < reach and ahead > 0 then
			rollPoint(point, order, now)
		end
	end

	for order, hazard in active do
		local age = now - hazard.StartedAt
		if position.Z - hazard.CFrame.Position.Z < -HazardConfig.RemoveBehindStuds then
			hazard.View.Destroy()
			active[order] = nil
			continue
		end
		hazard.View.Update(age)
		if not hazard.HasImpacted and age >= HazardConfig.ImpactSeconds then
			hazard.HasImpacted = true
			hazard.View.Impact()
			if hazard.Kind == "Cannon" or hazard.Kind == "Avalanche" then
				playImpact(if hazard.Kind == "Cannon" then 1 else 0.6, 0.35)
			end
		end
		if not hazard.IsSpent and now >= immuneUntil and isHit(hazard, position, age) then
			hazard.IsSpent = true
			onHit()
		elseif
			not hazard.IsSpent and hazard.CFrame.Position.Z - position.Z > CLEARED_BEHIND_STUDS
		then
			hazard.IsSpent = true
			local side = hazard.CFrame:PointToObjectSpace(position).X
			if now >= immuneUntil and math.abs(side) <= HazardConfig.RoadHalfWidth then
				MovementController.ReportHazardCleared()
			end
		end
	end
end

local TrackHazardController = {
	Order = 60,
}

function TrackHazardController.GetActive(): { [number]: ActiveHazard }
	return active
end

function TrackHazardController.GetHitCount(): number
	return hitCount
end

function TrackHazardController.Init()
	local sound = Instance.new("Sound")
	sound.Name = "PupuHazardImpact"
	sound.SoundId = "rbxasset://sounds/impact_explosion_03.mp3"
	sound.Parent = SoundService
	globalJanitor:Add(sound)
	impactSound = sound
end

function TrackHazardController.Start()
	globalJanitor:Add(localPlayer:GetAttributeChangedSignal("CarriedEggRarity"):Connect(function()
		if localPlayer:GetAttribute("CarriedEggRarity") == nil then
			clearHazards()
		else
			startRun()
		end
	end))
	startRun()
	globalJanitor:Add(RunService.PreRender:Connect(step))
end

function TrackHazardController.Cleanup()
	clearHazards()
	globalJanitor:Cleanup()
end

return table.freeze(TrackHazardController)
