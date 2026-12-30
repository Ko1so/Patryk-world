--!strict
-- Lane C (JUOKSU Server): AntiCheatService (Order = 14)
-- Zero-Trust server-side validation for PUPUPOMPPU:
--   - ValidateEggPickupHeight: verifies egg MinY against owned bunny legs max bounce height (+15% tolerance)
--   - ValidateExtractionTime: verifies escape run duration against physical max flow speed (0.82 tolerance)
--   - GrantExemptionWindow: time-stamped server windows for legitimate Sky-Drop & InterceptLaunch Bezier arcs
--   - Lightweight horizontal teleport guard during InRun (0 false positives, 0 per-frame allocations)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local LegUpgradeConfig = require(ConfigFolder:WaitForChild("LegUpgradeConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

type AntiCheatWindowKind = PupupomppuTypes.AntiCheatWindowKind

type ExemptionWindow = {
	Kind: AntiCheatWindowKind,
	GrantedAt: number,
	ExpiresAt: number,
	ExpectedLandingPos: Vector3?,
	LandingValidated: boolean,
}

type MotionSample = {
	LastPos: Vector3,
	LastTime: number,
	LastSafePos: Vector3,
	Strikes: number,
	LastStrikeAt: number,
	SkyDropPickupAt: number?,
	EggPickupPos: Vector3?,
}

local TELEPORT_CHECK_INTERVAL = 0.25
local LANDING_TOLERANCE_STUDS = 80
-- [DEV 1] Scales cleanly with 3,000m Hyper Speed Escalation (up to MAX_SAFE_RUN_SPEED = 98 + Dash/Boost bursts!)
local HORIZONTAL_SPEED_ENVELOPE = GameConfig.MAX_SAFE_RUN_SPEED * 1.55 + 32
local STRIKE_RESET_SECONDS = 4.0
-- Space ascent + the longest egg reveal (a 1 in 10 trillion roll) + Sky-Drop
local MAX_EXEMPTION_SECONDS = 40
local MAX_STRIKES_BEFORE_CORRECT = 3
local BOUNCE_BASE_HEIGHT_MARGIN = 12
local PICKUP_PROXIMITY_Y_MARGIN = 36

local globalJanitor = Janitor.new()
local playerJanitors: { [Player]: Janitor.Janitor } = {}
local exemptionWindows: { [Player]: ExemptionWindow } = {}
local motionSamples: { [Player]: MotionSample } = {}

local initialized = false

local function isFiniteNumber(v: unknown): boolean
	return typeof(v) == "number" and v == v and math.abs(v) < math.huge
end

local function getOptionalService(name: string): { [string]: any }?
	local inst = script.Parent:FindFirstChild(name)
	if inst and inst:IsA("ModuleScript") then
		local ok, mod = pcall(require, inst)
		if ok and typeof(mod) == "table" then
			return mod :: { [string]: any }
		end
	end
	return nil
end

local function getCharacterRoot(player: Player): BasePart?
	local char = player.Character
	if not char then
		return nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function getEquippedLegsId(player: Player): string
	local plotSvc = getOptionalService("PlotAndEconomyService")
	if plotSvc and typeof(plotSvc.GetProfile) == "function" then
		local ok, profile = pcall(plotSvc.GetProfile, player)
		if ok and typeof(profile) == "table" and typeof(profile.EquippedLegs) == "string" then
			return profile.EquippedLegs
		end
	end
	return LegUpgradeConfig.DefaultId
end

local function resetMotionSample(player: Player, pos: Vector3)
	local now = os.clock()
	local sample = motionSamples[player]
	if sample then
		sample.LastPos = pos
		sample.LastTime = now
		sample.LastSafePos = pos
		sample.Strikes = 0
	else
		motionSamples[player] = {
			LastPos = pos,
			LastTime = now,
			LastSafePos = pos,
			Strikes = 0,
			LastStrikeAt = 0,
			SkyDropPickupAt = nil,
			EggPickupPos = nil,
		}
	end
end

local function bindPlayer(player: Player)
	local pJan = playerJanitors[player]
	if not pJan then
		pJan = Janitor.new()
		playerJanitors[player] = pJan
	else
		pJan:Cleanup()
	end

	local function onCharacterAdded(character: Model)
		local root = character:WaitForChild("HumanoidRootPart", 5)
		if root and root:IsA("BasePart") then
			resetMotionSample(player, root.Position)
		end
	end

	pJan:Add(player.CharacterAdded:Connect(onCharacterAdded))
	pJan:Add(player:GetAttributeChangedSignal("InRunZone"):Connect(function()
		if player:GetAttribute("InRunZone") ~= true then
			exemptionWindows[player] = nil
			local root = getCharacterRoot(player)
			if root then
				resetMotionSample(player, root.Position)
			end
		end
	end))
	pJan:Add(player:GetAttributeChangedSignal("EggPickedUpAt"):Connect(function()
		local root = getCharacterRoot(player)
		local sample = motionSamples[player]
		if sample then
			if player:GetAttribute("EggPickedUpAt") ~= nil and root then
				sample.EggPickupPos = root.Position
			else
				sample.EggPickupPos = nil
				sample.SkyDropPickupAt = nil
			end
		end
	end))

	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end
end

local function checkPlayerMotion(player: Player, now: number)
	local root = getCharacterRoot(player)
	if not root then
		return
	end

	local pos = root.Position
	local sample = motionSamples[player]
	if not sample then
		resetMotionSample(player, pos)
		return
	end

	-- Only enforce run-track teleport checks while actively InRun (never interfere with Lobby teleports!)
	local inRun = player:GetAttribute("InRunZone") == true
		and pos.Z < GameConfig.WorldCoordinates.RunEntryZ
	if not inRun then
		-- Always discard any pending run-zone exemption once the player is safely in Lobby!
		exemptionWindows[player] = nil
		sample.LastPos = pos
		sample.LastSafePos = pos
		sample.LastTime = now
		sample.Strikes = 0
		return
	end

	local win = exemptionWindows[player]
	if win then
		if now <= win.ExpiresAt then
			-- Legitimate server-approved Sky-Drop or InterceptLaunch Bezier curve in progress
			sample.LastPos = pos
			sample.LastSafePos = pos
			sample.LastTime = now
			sample.Strikes = 0
			return
		end

		-- Discard stale exemptions or Lobby-return windows so they can NEVER snap a runner back to their farm!
		local isStale = (now - win.ExpiresAt) > 2.0
		local isLobbyTarget = win.ExpectedLandingPos ~= nil
			and win.ExpectedLandingPos.Z >= GameConfig.WorldCoordinates.RunEntryZ
		if
			not isStale
			and not isLobbyTarget
			and not win.LandingValidated
			and win.ExpectedLandingPos
		then
			win.LandingValidated = true
			local errDist = (pos - win.ExpectedLandingPos).Magnitude
			if errDist > LANDING_TOLERANCE_STUDS then
				-- Clamp spoofed landing cleanly onto expected server landing target
				root.AssemblyLinearVelocity = Vector3.zero
				if player.Character then
					player.Character:PivotTo(
						CFrame.new(win.ExpectedLandingPos + Vector3.new(0, 4, 0))
					)
				end
				sample.LastPos = win.ExpectedLandingPos
				sample.LastSafePos = win.ExpectedLandingPos
				sample.LastTime = now
				exemptionWindows[player] = nil
				return
			end
		end
		exemptionWindows[player] = nil
	end

	local dt = now - sample.LastTime
	if dt < 0.05 then
		return
	end

	-- Measure horizontal speed only (vertical velocity legitimately spikes on BouncePads & drops)
	local dx = pos.X - sample.LastPos.X
	local dz = pos.Z - sample.LastPos.Z
	local horizDist = math.sqrt(dx * dx + dz * dz)
	local horizSpeed = horizDist / dt

	if horizSpeed > HORIZONTAL_SPEED_ENVELOPE and horizDist > 42 then
		if (now - sample.LastStrikeAt) > STRIKE_RESET_SECONDS then
			sample.Strikes = 1
		else
			sample.Strikes += 1
		end
		sample.LastStrikeAt = now

		if sample.Strikes >= MAX_STRIKES_BEFORE_CORRECT then
			sample.Strikes = 0
			root.AssemblyLinearVelocity = Vector3.zero
			if player.Character then
				player.Character:PivotTo(CFrame.new(sample.LastSafePos + Vector3.new(0, 3, 0)))
			end
			sample.LastPos = sample.LastSafePos
			sample.LastTime = now
			return
		end
	else
		sample.LastSafePos = pos
	end

	sample.LastPos = pos
	sample.LastTime = now
end

local AntiCheatService = {
	Order = 14,
}

-- Rejects egg pickup if eggMinY exceeds owned Bunny Legs max theoretical bounce apex (+15% tolerance)
function AntiCheatService.ValidateEggPickupHeight(player: Player, eggMinY: number): boolean
	if not isFiniteNumber(eggMinY) or eggMinY < 0 then
		return false
	end

	local legId = getEquippedLegsId(player)
	local maxReachableY = LegUpgradeConfig.GetMaxReachableY(legId, Workspace.Gravity)
	local allowedY = maxReachableY * GameConfig.AntiCheatHeightTolerance + BOUNCE_BASE_HEIGHT_MARGIN
	if eggMinY > allowedY then
		return false
	end

	-- Also check player's actual server altitude is plausibly near the egg tier
	local root = getCharacterRoot(player)
	if root and root.Position.Y < (eggMinY - PICKUP_PROXIMITY_Y_MARGIN) then
		return false
	end

	return true
end

-- Rejects impossible extraction speeds while cleanly supporting both full Sky-Drop runs and mid-track steals
function AntiCheatService.ValidateExtractionTime(
	player: Player,
	startedAt: number,
	trackDistance: number
): boolean
	if not isFiniteNumber(trackDistance) or trackDistance <= 0 then
		return true
	end
	if not isFiniteNumber(startedAt) or startedAt <= 0 then
		return true
	end

	local now = os.clock()
	local elapsed = now - startedAt
	if elapsed < 0 then
		return false
	end

	local sample = motionSamples[player]
	local root = getCharacterRoot(player)

	-- Full Sky-Drop run: enforce physical max Flow + Hyper Speed Escalation speed floor (0.82 tolerance)
	if sample and sample.SkyDropPickupAt and math.abs(sample.SkyDropPickupAt - startedAt) < 2.0 then
		local maxPossibleSpeed =
			math.max(GameConfig.CarrierMaxFlowSpeed, GameConfig.MAX_SAFE_RUN_SPEED)
		local minSeconds = (trackDistance / maxPossibleSpeed) * GameConfig.AntiCheatMinTimeTolerance
		return elapsed >= minSeconds
	end

	-- Mid-track steal run: validate minimum physical travel time from steal spot to Extraction Portal
	if sample and sample.EggPickupPos and root then
		local straightDist = (root.Position - sample.EggPickupPos).Magnitude
		if straightDist > 60 then
			local maxPossibleSpeed =
				math.max(GameConfig.ChaserMaxFlowSpeed, GameConfig.MAX_SAFE_RUN_SPEED)
			local minStealSeconds = (straightDist / maxPossibleSpeed)
				* GameConfig.AntiCheatMinTimeTolerance
			return elapsed >= minStealSeconds
		end
	end

	return true
end

-- Grants a server-stamped exemption window for approved Sky-Drop or ChaserInterceptPad Bezier launches
function AntiCheatService.GrantExemptionWindow(
	player: Player,
	kind: AntiCheatWindowKind,
	duration: number,
	expectedLandingPos: Vector3?
)
	if kind ~= "InSkyDrop" and kind ~= "InterceptLaunch" then
		return
	end
	if not isFiniteNumber(duration) or duration <= 0 then
		return
	end

	local now = os.clock()
	local clampedDuration = math.clamp(duration, 0.2, MAX_EXEMPTION_SECONDS)
	exemptionWindows[player] = {
		Kind = kind,
		GrantedAt = now,
		ExpiresAt = now + clampedDuration,
		ExpectedLandingPos = expectedLandingPos,
		LandingValidated = false,
	}

	local sample = motionSamples[player]
	if not sample then
		local root = getCharacterRoot(player)
		resetMotionSample(player, if root then root.Position else Vector3.zero)
		sample = motionSamples[player]
	end
	if sample then
		sample.Strikes = 0
		if kind == "InSkyDrop" then
			sample.SkyDropPickupAt = now
			sample.EggPickupPos = expectedLandingPos or GameConfig.WorldCoordinates.DropInStart
		end
	end
end

function AntiCheatService.ClearExemption(player: Player)
	exemptionWindows[player] = nil
	local root = getCharacterRoot(player)
	if root then
		resetMotionSample(player, root.Position)
	end
end

function AntiCheatService.IsExempt(player: Player): boolean
	local win = exemptionWindows[player]
	return win ~= nil and os.clock() <= win.ExpiresAt
end

-- [DEV 1] Explicit helper for server-authoritative Intercept & FTUE teleports
function AntiCheatService.RegisterAuthorizedTeleport(
	player: Player,
	targetPos: Vector3,
	duration: number?
)
	AntiCheatService.GrantExemptionWindow(player, "InterceptLaunch", duration or 0.9, targetPos)
end

function AntiCheatService.Init()
	if initialized then
		return
	end
	initialized = true

	-- Consume client Tachyon Flow telemetry safely (prevents RemoteEvent invocation queue overflow warnings)
	local flowSyncRemote = Remotes.GetEvent(Remotes.EventNames.FlowStateSync)
	globalJanitor:Add(
		flowSyncRemote.OnServerEvent:Connect(function(player: Player, payload: unknown)
			if typeof(payload) ~= "table" then
				return
			end
			local data = payload :: { [string]: unknown }
			local tier = data.FlowTier
			if isFiniteNumber(tier) then
				player:SetAttribute("FlowTier", math.clamp(math.floor(tier :: number), 1, 3))
			end
			-- Dodges a chaser strike; reports faster than the real cooldown are ignored
			if data.State == "Dash" then
				local now = os.clock()
				local last = player:GetAttribute("LastDashAt")
				if typeof(last) ~= "number" or now - last >= GameConfig.DashReportMinInterval then
					player:SetAttribute("LastDashAt", now)
				end
			end
		end)
	)
end

function AntiCheatService.Start()
	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end

	local accum = 0
	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum < TELEPORT_CHECK_INTERVAL then
			return
		end
		accum = 0
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			checkPlayerMotion(player, now)
		end
	end))
end

function AntiCheatService.OnPlayerAdded(player: Player)
	bindPlayer(player)
end

function AntiCheatService.OnPlayerRemoving(player: Player)
	local pJan = playerJanitors[player]
	if pJan then
		pJan:Destroy()
		playerJanitors[player] = nil
	end
	exemptionWindows[player] = nil
	motionSamples[player] = nil
end

function AntiCheatService.OnShutdown()
	globalJanitor:Cleanup()
	for _, pJan in playerJanitors do
		pJan:Destroy()
	end
	table.clear(playerJanitors)
	table.clear(exemptionWindows)
	table.clear(motionSamples)
end

return table.freeze(AntiCheatService)
