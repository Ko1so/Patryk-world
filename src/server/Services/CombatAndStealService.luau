--!strict
-- Lane B (HYPPY Server): CombatAndStealService (Order = 30)
-- Server-authoritative Steal an Egg PvP & Edge-Case protection:
--   - CarrotBat: range <= 11 stud, facing dot > 0.35, 1.0s cooldown, lateral knockback + -1 shield
--   - StickyCabbage: max 3 active / player, 35% slow for 2.5s, 25s lifetime
--   - Carrier Hit (outside HitIFrames 0.65s & DropInInvuln 1.5s): -1 shield -> 0.55s stumble + knockback
--   - 0 Shields (Player Hit): safe FloorY + 3 drop (NEVER falls into void!) + 0.45s pickup delay -> steal alert!
--   - Chaser strike (M12-12): last shield -> the monster grabs the player and eats the egg, then the server
--     sends them home. Earlier shield -> shield breaks. Tutorial -> thrown clear with the egg kept.
--   - Mandatory Edge Cases: Combat Log (PlayerRemoving -> 15s waypoint drop), Humanoid.Died, Void Fall (Y < -80)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local ToolConfig = require(ConfigFolder:WaitForChild("ToolConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local EggModelFactory = require(UtilsFolder:WaitForChild("EggModelFactory") :: ModuleScript)
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local BounceAndEggService =
	require(script.Parent:WaitForChild("BounceAndEggService") :: ModuleScript)
local CollisionService = require(script.Parent:WaitForChild("CollisionService") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type AIGuardHitOutcome = PupupomppuTypes.AIGuardHitOutcome

type ActiveTrap = {
	Owner: Player,
	Part: Part,
	Triggered: boolean,
	Janitor: Janitor.Janitor,
}

type DroppedEggRecord = {
	EggId: string,
	Rarity: EggRarity,
	Part: Part,
	PickupReadyAt: number,
	Claimed: boolean,
	DroppedByPlayer: Player?,
	DroppedBountyStreak: number,
	Janitor: Janitor.Janitor,
}

local DROPPED_EGG_DEFAULT_LIFETIME = 30
local VOID_CHECK_INTERVAL = 0.25
local ESCAPE_PROBE_STUDS = { 6, 12, 18, 24 }

local globalJanitor = Janitor.new()
local playerJanitors: { [Player]: Janitor.Janitor } = {}
local lastBatUseAt: { [Player]: number } = {}
local lastCabbageUseAt: { [Player]: number } = {}
local activeTrapsByPlayer: { [Player]: { ActiveTrap } } = {}
local droppedEggs: { [string]: DroppedEggRecord } = {}
local voidLocks: { [Player]: boolean } = {}
local dropCounter = 0

local combatFeedbackRemote: RemoteEvent? = nil
local heistAlertRemote: RemoteEvent? = nil
local clutchStealVfxRemote: RemoteEvent? = nil

local initialized = false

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

local function findNearestWaypointFloorPos(refPos: Vector3): Vector3
	local worldFolder = Workspace:FindFirstChild("World")
	local waypoints = if worldFolder then worldFolder:FindFirstChild("TrackWaypoints") else nil
	if waypoints then
		local bestPos: Vector3? = nil
		local bestDist = math.huge
		for _, node in waypoints:GetChildren() do
			if node:IsA("BasePart") then
				local d = (node.Position - refPos).Magnitude
				if d < bestDist then
					bestDist = d
					local rawFloor = node:GetAttribute("FloorY")
					local floorY = if typeof(rawFloor) == "number"
						then rawFloor
						else node.Position.Y
					bestPos = Vector3.new(node.Position.X, floorY + 3.0, node.Position.Z)
				end
			end
		end
		if bestPos then
			return bestPos
		end
	end

	-- Fallback: safe elevated DropInStart or JumpZone floor
	return Vector3.new(
		math.clamp(refPos.X, -120, 120),
		math.max(3.0, refPos.Y),
		math.min(-15, refPos.Z)
	)
end

-- Guarantees dropped eggs NEVER fall into the void: Raycasts downward onto solid floor,
-- otherwise snaps cleanly to the nearest TrackWaypoint at FloorY + 3!
local function resolveSafeEggDropPosition(originPos: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excludes: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(excludes, p.Character)
		end
	end
	params.FilterDescendantsInstances = excludes

	local hit = Workspace:Raycast(originPos + Vector3.new(0, 4, 0), Vector3.new(0, -45, 0), params)
	if
		hit
		and hit.Instance
		and hit.Instance.CanCollide
		and hit.Position.Y > GameConfig.VoidFallY + 20
	then
		return Vector3.new(hit.Position.X, hit.Position.Y + 3.0, hit.Position.Z)
	end

	return findNearestWaypointFloorPos(originPos)
end

local function clearAIGuardsFor(player: Player)
	local threatSvc = getOptionalService("ThreatDirectorService")
	if threatSvc and typeof(threatSvc.ClearGuardsForCarrier) == "function" then
		pcall(threatSvc.ClearGuardsForCarrier, player)
	end
end

local function returnPlayerSafeHome(player: Player)
	local homeCf = PlotAndEconomyService.GetPlotSpawnCFrame(player)
	if homeCf and player.Character then
		local root = player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
		player.Character:PivotTo(homeCf)
	end
	CollisionService.SetPlayerSafeZone(player)
end

local function getDistanceToNearestExtractionGate(pos: Vector3): number
	local bestDist = math.huge
	for _, portal in CollectionService:GetTagged(Remotes.Tags.ExtractionPortal) do
		if portal:IsA("BasePart") and portal.Parent then
			local d = (portal.Position - pos).Magnitude
			if d < bestDist then
				bestDist = d
			end
		end
	end
	return bestDist
end

local function spawnDroppedEgg(
	eggId: string,
	rarity: EggRarity,
	nearPos: Vector3,
	lifetimeSeconds: number,
	useWaypointSnap: boolean,
	droppedByPlayer: Player?,
	droppedBountyStreak: number?
)
	local eggDef = EggConfig.GetByRarity(rarity)
	if not eggDef then
		return
	end

	dropCounter += 1
	local dropKey = string.format("%s_Drop_%d", eggId, dropCounter)
	local safePos = if useWaypointSnap
		then findNearestWaypointFloorPos(nearPos)
		else resolveSafeEggDropPosition(nearPos)

	local dJan = Janitor.new()
	local built = EggModelFactory.BuildEggModel(rarity, {
		Name = "DroppedEgg_" .. rarity,
		Scale = 1.05,
		CFrame = CFrame.new(safePos),
		Anchored = true,
		AllowTouch = true,
		IsCarried = false,
		IncludeGlow = true,
	})
	local part = built.Core
	part:SetAttribute("Rarity", rarity)
	part:SetAttribute("IsDroppedEgg", true)
	built.Model:SetAttribute("IsDroppedEgg", true)
	CollisionService.ConfigureEggPart(built.Model)
	built.Model.Parent = Workspace
	dJan:Add(built.Model)

	-- Floating steal beacon billboard above the dropped egg
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(9.5, 2.6)
	gui.StudsOffset = Vector3.new(0, 4.2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 240
	gui.Parent = part

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.Text = string.format("STEAL %s!", string.upper(eggDef.DisplayName))
	lbl.TextColor3 = eggDef.BeaconColor
	lbl.TextStrokeTransparency = 0.15
	lbl.TextScaled = true
	lbl.Parent = gui

	local record: DroppedEggRecord = {
		EggId = eggId,
		Rarity = rarity,
		Part = part,
		PickupReadyAt = os.clock() + GameConfig.EggDropPickupDelay,
		Claimed = false,
		DroppedByPlayer = droppedByPlayer,
		DroppedBountyStreak = droppedBountyStreak or 0,
		Janitor = dJan,
	}
	droppedEggs[dropKey] = record

	local function canClaim(player: Player): boolean
		return not record.Claimed
			and CollisionService.IsPlayerInRun(player)
			and BounceAndEggService.GetCarriedEgg(player) == nil
	end

	local function claim(stealer: Player)
		-- Atomic claim: zero duplicate steals even on same-frame touch!
		record.Claimed = true
		droppedEggs[dropKey] = nil
		local stealPos = part.Position
		record.Janitor:Destroy()

		BounceAndEggService.AssignCarriedEgg(stealer, eggId, rarity, true)

		-- [DEV 1] Clutch Steal detection (< 160 studs from ANY Extraction Gate OR Mythic/Cosmic) + GameEventBus!
		local victim = record.DroppedByPlayer
		local isRealSteal = victim ~= nil and victim ~= stealer
		local distToGate = getDistanceToNearestExtractionGate(stealPos)
		local isMythicPlus = rarity == "Mythic" or rarity == "Cosmic"
		local isAtLeast = (EggConfig :: any).IsAtLeast
		if typeof(isAtLeast) == "function" then
			local ok, res = pcall(isAtLeast, rarity, "Mythic")
			if ok and typeof(res) == "boolean" then
				isMythicPlus = res
			end
		end
		local isClutch = distToGate <= GameConfig.ClutchStealGateRadiusStuds or isMythicPlus

		local eventBus = getOptionalService("GameEventBus")
		if eventBus and typeof(eventBus.Fire) == "function" and isRealSteal then
			pcall(eventBus.Fire, "EggStolen", stealer, victim, rarity, distToGate, isClutch)
		end

		-- [M15 DEV 1] Award PvP Bounty (Cash + 2x PvP XP) if victim had an active 3+ Streak!
		if isRealSteal and victim and record.DroppedBountyStreak >= GameConfig.BountyMinStreak then
			local hotStreakSvc = getOptionalService("HotStreakService")
			if hotStreakSvc and typeof(hotStreakSvc.AwardBountyForStreak) == "function" then
				pcall(
					hotStreakSvc.AwardBountyForStreak,
					stealer,
					victim,
					record.DroppedBountyStreak,
					rarity
				)
			end
		end

		if isClutch and isRealSteal and clutchStealVfxRemote then
			clutchStealVfxRemote:FireAllClients({
				ThiefUserId = stealer.UserId,
				ThiefName = stealer.DisplayName,
				VictimUserId = if victim then victim.UserId else 0,
				VictimName = if victim then victim.DisplayName else "",
				Rarity = rarity,
				DistanceToGate = math.floor(distToGate + 0.5),
			})
		end
	end

	-- Touched fires only when the contact begins, and a thief often gets here before the pickup delay
	-- ends. The first of them gets the egg when it does; the one who dropped it has to touch it again.
	local earlyThieves: { Player } = {}
	dJan:Add(part.Touched:Connect(function(hit: BasePart)
		local model = hit.Parent
		if not model or not model:IsA("Model") then
			return
		end
		local stealer = Players:GetPlayerFromCharacter(model)
		if not stealer or not canClaim(stealer) then
			return
		end
		if os.clock() >= record.PickupReadyAt then
			claim(stealer)
		elseif stealer ~= droppedByPlayer and not table.find(earlyThieves, stealer) then
			table.insert(earlyThieves, stealer)
		end
	end))
	dJan:Add(task.delay(GameConfig.EggDropPickupDelay, function()
		for _, stealer in earlyThieves do
			if getCharacterRoot(stealer) and canClaim(stealer) then
				claim(stealer)
				return
			end
		end
	end))

	dJan:Add(task.delay(lifetimeSeconds, function()
		if not record.Claimed and droppedEggs[dropKey] == record then
			record.Claimed = true
			droppedEggs[dropKey] = nil
			record.Janitor:Destroy()
		end
	end))
end

local function breakShield(
	target: Player,
	root: BasePart,
	newShields: number,
	impulse: Vector3,
	fromGuard: boolean
)
	BounceAndEggService.UpdateCarriedShields(target, newShields, os.clock() + GameConfig.HitIFrames)
	-- ParkourEngine on the target's client applies the chaser's throw to the speed they already have
	if not fromGuard then
		root.AssemblyLinearVelocity = impulse
	end
	if combatFeedbackRemote then
		combatFeedbackRemote:FireClient(target, {
			Kind = "ShieldBreak",
			RemainingShields = newShields,
			Impulse = impulse,
			StumbleDuration = GameConfig.StumbleDuration,
			HitPosition = root.Position,
			FromGuard = fromGuard,
		})
	end
end

-- The egg is already gone. Pin the player in the monster's hand, then send them home.
-- Clients move the pinned character along with the hand while CapturedByGuard is set.
local function captureCarrier(target: Player, root: BasePart, rarity: EggRarity, guardId: number)
	local character = target.Character
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
	target:SetAttribute("CapturedByGuard", guardId)
	if combatFeedbackRemote then
		combatFeedbackRemote:FireClient(target, {
			Kind = "MonsterCapture",
			GuardId = guardId,
			Rarity = rarity,
			Duration = GameConfig.AIGuardCaptureSeconds,
			HitPosition = root.Position,
		})
	end

	task.delay(GameConfig.AIGuardCaptureSeconds, function()
		target:SetAttribute("CapturedByGuard", nil)
		root.Anchored = false
		-- Left, reset or respawned meanwhile: the normal spawn flow already took over
		if
			target.Parent ~= Players
			or target.Character ~= character
			or not getCharacterRoot(target)
		then
			return
		end
		returnPlayerSafeHome(target)
		local eggDef = EggConfig.GetByRarity(rarity)
		if heistAlertRemote and eggDef then
			heistAlertRemote:FireClient(target, {
				Kind = "EggConfiscated",
				PlayerName = target.DisplayName,
				Rarity = rarity,
				Message = string.format(
					"The Nightmare Hare ate your %s! Cash out at a gate, or DASH when it rears up.",
					eggDef.DisplayName
				),
				AccentColor = GameConfig.Colors.BorderDanger,
				Personal = true,
			})
		end
	end)
end

-- True when a player thrown this way passes over and lands on solid track
local function hasGroundAlong(root: BasePart, direction: Vector3, character: Instance?): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if character then { character } else {}
	params.RespectCanCollide = true
	for _, distance in ESCAPE_PROBE_STUDS do
		local above = root.Position + direction * distance + Vector3.new(0, 8, 0)
		if not Workspace:Raycast(above, Vector3.new(0, -28, 0), params) then
			return false
		end
	end
	return true
end

-- Throws the player along the track, away from the monster, but never into a gap:
-- without solid ground ahead they only hop on the spot.
local function computeEscapeImpulse(target: Player, root: BasePart, guardPos: Vector3): Vector3
	local up = Vector3.new(0, GameConfig.AIGuardEscapeUpSpeed, 0)
	local directions: { Vector3 } = {}
	local function addDirection(offset: Vector3)
		local flat = Vector3.new(offset.X, 0, offset.Z)
		if flat.Magnitude > 0.1 then
			table.insert(directions, flat.Unit)
		end
	end

	local threatSvc = getOptionalService("ThreatDirectorService")
	if threatSvc then
		local nearest = threatSvc.FindClosestWaypointIndex(root.Position)
		for ahead = 1, 2 do
			local node = threatSvc.GetWaypointData(nearest + ahead)
			if node then
				addDirection(node.Pos - root.Position)
			end
		end
	end
	addDirection(root.Position - guardPos)

	for _, direction in directions do
		if hasGroundAlong(root, direction, target.Character) then
			return direction * GameConfig.AIGuardEscapeForwardSpeed + up
		end
	end
	return up
end

-- A first-run player is only safe until the Bronze Gate (M12-18)
local function isGuardTutorial(target: Player, pos: Vector3): boolean
	local threatSvc = getOptionalService("ThreatDirectorService")
	if threatSvc and typeof(threatSvc.IsTutorialRun) == "function" then
		return threatSvc.IsTutorialRun(target, pos) == true
	end
	return target:GetAttribute("IsInFTUE") == true
end

local function applyGuardStrike(
	target: Player,
	guardPos: Vector3,
	guardId: number
): AIGuardHitOutcome
	local carried = BounceAndEggService.GetCarriedEgg(target)
	local root = getCharacterRoot(target)
	local now = os.clock()
	if not carried or not root or now < carried.InvulnUntil or now < carried.HitIFramesUntil then
		return "Missed"
	end

	local impulse = computeEscapeImpulse(target, root, guardPos)

	-- Before the Bronze Gate a new player's first egg is never taken: they get the scare and a
	-- head start instead
	if isGuardTutorial(target, root.Position) then
		BounceAndEggService.UpdateCarriedShields(
			target,
			carried.Shields,
			now + GameConfig.HitIFrames
		)
		if combatFeedbackRemote then
			combatFeedbackRemote:FireClient(target, {
				Kind = "TutorialEscape",
				Impulse = impulse,
				HitPosition = root.Position,
			})
		end
		return "TutorialEscape"
	end

	if carried.Shields > 1 then
		breakShield(target, root, carried.Shields - 1, impulse, true)
		return "ShieldBroken"
	end

	local cleared = BounceAndEggService.ClearCarriedEgg(target, "AIConfiscated")
	if not cleared then
		return "Missed"
	end
	clearAIGuardsFor(target)
	-- [M15 DEV 1] Losing egg to Nightmare Hare breaks Hot Streak & triggers 12s Streak Restore offer!
	local hotStreakSvc = getOptionalService("HotStreakService")
	if hotStreakSvc and typeof(hotStreakSvc.OnStreakLost) == "function" then
		pcall(hotStreakSvc.OnStreakLost, target, "NightmareHare")
	end
	captureCarrier(target, root, cleared.Rarity, guardId)
	return "Captured"
end

local function applyCarrierHit(attacker: Player, target: Player, hitSourcePos: Vector3): boolean
	-- [DEV 1] 100% PvP & AI-confiscation protection during Guided 60s FTUE!
	if target:GetAttribute("IsInFTUE") == true then
		return false
	end
	local carried = BounceAndEggService.GetCarriedEgg(target)
	if not carried then
		return false
	end

	local now = os.clock()
	if now < carried.InvulnUntil or now < carried.HitIFramesUntil then
		return false
	end

	local targetRoot = getCharacterRoot(target)
	if not targetRoot then
		return false
	end

	local newShields = carried.Shields - 1

	-- Lateral knockback + stumble feedback
	local delta = targetRoot.Position - hitSourcePos
	local flat = Vector3.new(delta.X, 0, delta.Z)
	local pushDir = if flat.Magnitude > 0.1 then flat.Unit else targetRoot.CFrame.RightVector
	local lateralVel = pushDir * ToolConfig.CarrotBat.LateralKnockback
		+ Vector3.new(0, ToolConfig.CarrotBat.UpwardKnockback, 0)

	if newShields > 0 then
		-- Shield absorbed the hit! Break 1 shield + knockback + stumble + i-frames
		breakShield(target, targetRoot, newShields, lateralVel, false)
		if combatFeedbackRemote and attacker.Parent == Players then
			combatFeedbackRemote:FireClient(attacker, {
				Kind = "HitConfirmed",
				TargetUserId = target.UserId,
				ShieldBroken = true,
				HitPosition = targetRoot.Position,
			})
		end
		return true
	end

	-- 0 Shields left!
	local cleared = BounceAndEggService.ClearCarriedEgg(target, "PlayerHitDrop")
	if not cleared then
		return false
	end

	clearAIGuardsFor(target)
	local eggDef = EggConfig.GetByRarity(cleared.Rarity)

	-- [M15 DEV 1] Capture victim's Bounty streak BEFORE breaking streak so the thief claims the bounty
	-- AND victim immediately receives the 12s Robux Streak Restore offer!
	local lostBountyStreak = 0
	local hotStreakSvc = getOptionalService("HotStreakService")
	if hotStreakSvc and typeof(hotStreakSvc.OnStreakLost) == "function" then
		local ok, lost = pcall(hotStreakSvc.OnStreakLost, target, "PlayerSteal")
		if ok and typeof(lost) == "number" then
			lostBountyStreak = lost
		end
	end

	-- Player hit at 0 shields: drop egg safely at FloorY + 3 for mid-escape Steal!
	targetRoot.AssemblyLinearVelocity = lateralVel
	spawnDroppedEgg(
		cleared.EggId,
		cleared.Rarity,
		targetRoot.Position,
		DROPPED_EGG_DEFAULT_LIFETIME,
		false,
		target,
		lostBountyStreak
	)

	if combatFeedbackRemote then
		combatFeedbackRemote:FireClient(target, {
			Kind = "EggDropped",
			Rarity = cleared.Rarity,
			Impulse = lateralVel,
			StumbleDuration = GameConfig.StumbleDuration,
			HitPosition = targetRoot.Position,
		})
		if attacker.Parent == Players then
			combatFeedbackRemote:FireClient(attacker, {
				Kind = "HitConfirmed",
				TargetUserId = target.UserId,
				EggDropped = true,
				HitPosition = targetRoot.Position,
			})
		end
	end

	if heistAlertRemote and eggDef then
		heistAlertRemote:FireAllClients({
			Kind = "EggDropped",
			PlayerName = target.DisplayName,
			Rarity = cleared.Rarity,
			Message = string.format(
				"%s DROPPED A %s ON THE TRACK! GRAB IT!",
				target.DisplayName,
				string.upper(eggDef.DisplayName)
			),
			AccentColor = eggDef.BeaconColor,
		})
	end

	return true
end

local function handleCarrotBatUse(attacker: Player)
	if not CollisionService.IsPlayerInRun(attacker) then
		return
	end
	local now = os.clock()
	-- [DEV 1] Enforce 0.55s post-Intercept spawn settle lock before Carrot Bat can hit!
	local settleUntil = attacker:GetAttribute("InterceptSettleUntil")
	if typeof(settleUntil) == "number" and now < settleUntil then
		return
	end
	if (now - (lastBatUseAt[attacker] or 0)) < ToolConfig.CarrotBat.CooldownSeconds then
		return
	end

	local attackerRoot = getCharacterRoot(attacker)
	if not attackerRoot then
		return
	end

	lastBatUseAt[attacker] = now
	if combatFeedbackRemote then
		combatFeedbackRemote:FireClient(attacker, {
			Kind = "CarrotBatSwing",
			HitPosition = attackerRoot.Position + attackerRoot.CFrame.LookVector * 4,
		})
	end

	local look = Vector3.new(attackerRoot.CFrame.LookVector.X, 0, attackerRoot.CFrame.LookVector.Z)
	if look.Magnitude < 0.01 then
		return
	end
	look = look.Unit

	local bestTarget: Player? = nil
	local bestDist = ToolConfig.CarrotBat.RangeStuds
	for _, candidate in Players:GetPlayers() do
		if candidate == attacker or not CollisionService.IsPlayerInRun(candidate) then
			continue
		end
		if BounceAndEggService.GetCarriedEgg(candidate) == nil then
			continue
		end
		local candRoot = getCharacterRoot(candidate)
		if not candRoot then
			continue
		end
		local delta = candRoot.Position - attackerRoot.Position
		local dist = delta.Magnitude
		if dist <= bestDist and dist > 0.01 then
			local flatDir = Vector3.new(delta.X, 0, delta.Z)
			local dot = if flatDir.Magnitude > 0.01 then look:Dot(flatDir.Unit) else 1
			if dot >= ToolConfig.CarrotBat.MinFacingDot then
				bestDist = dist
				bestTarget = candidate
			end
		end
	end

	if bestTarget then
		applyCarrierHit(attacker, bestTarget, attackerRoot.Position)
	end
end

local function handleStickyCabbageUse(owner: Player)
	if not CollisionService.IsPlayerInRun(owner) then
		return
	end
	local profile = PlotAndEconomyService.GetProfile(owner)
	if not profile or not profile.OwnedTools.StickyCabbage then
		return
	end

	local now = os.clock()
	local toolDef = ToolConfig.GetTool("StickyCabbage")
	local cooldown = if toolDef then toolDef.CooldownSeconds else 4.0
	if (now - (lastCabbageUseAt[owner] or 0)) < cooldown then
		return
	end

	local root = getCharacterRoot(owner)
	if not root then
		return
	end

	lastCabbageUseAt[owner] = now

	local list = activeTrapsByPlayer[owner]
	if not list then
		list = {}
		activeTrapsByPlayer[owner] = list
	end
	-- Enforce max 3 active traps per player (recycle oldest cleanly)
	while #list >= ToolConfig.StickyCabbage.MaxActivePerPlayer do
		local oldest = table.remove(list, 1)
		if oldest then
			oldest.Triggered = true
			oldest.Janitor:Destroy()
		end
	end

	local dropOrigin = root.Position + root.CFrame.LookVector * 6
	local groundPos = resolveSafeEggDropPosition(dropOrigin) - Vector3.new(0, 2.5, 0)

	local tJan = Janitor.new()
	local trapPart = Instance.new("Part")
	trapPart.Name = "StickyCabbageTrap"
	trapPart.Shape = Enum.PartType.Cylinder
	trapPart.Size = Vector3.new(0.75, 6.2, 6.2)
	trapPart.CFrame = CFrame.new(groundPos) * CFrame.Angles(0, 0, math.rad(90))
	trapPart.Color = Color3.fromRGB(92, 235, 96)
	trapPart.Material = Enum.Material.Neon
	trapPart.Transparency = 0.22
	trapPart.Anchored = true
	trapPart.CanCollide = false
	trapPart.CastShadow = false
	CollisionService.ConfigureEggPart(trapPart)
	trapPart.Parent = Workspace
	tJan:Add(trapPart)

	local trap: ActiveTrap = {
		Owner = owner,
		Part = trapPart,
		Triggered = false,
		Janitor = tJan,
	}
	table.insert(list, trap)

	local function destroyTrap()
		if trap.Triggered then
			return
		end
		trap.Triggered = true
		local idx = table.find(list, trap)
		if idx then
			table.remove(list, idx)
		end
		trap.Janitor:Destroy()
	end

	tJan:Add(trapPart.Touched:Connect(function(hit: BasePart)
		if trap.Triggered then
			return
		end
		local model = hit.Parent
		if not model or not model:IsA("Model") then
			return
		end
		local victim = Players:GetPlayerFromCharacter(model)
		if
			not victim
			or victim == owner
			or victim:GetAttribute("IsInFTUE") == true
			or not CollisionService.IsPlayerInRun(victim)
		then
			return
		end

		destroyTrap()
		victim:SetAttribute(
			"StickySlowUntil",
			os.clock() + ToolConfig.StickyCabbage.SlowDurationSeconds
		)
		if combatFeedbackRemote then
			combatFeedbackRemote:FireClient(victim, {
				Kind = "StickyCabbageHit",
				SlowMultiplier = ToolConfig.StickyCabbage.SlowSpeedMultiplier,
				Duration = ToolConfig.StickyCabbage.SlowDurationSeconds,
				HitPosition = trapPart.Position,
			})
		end
	end))

	tJan:Add(task.delay(ToolConfig.StickyCabbage.TrapLifetimeSeconds, destroyTrap))

	if combatFeedbackRemote then
		combatFeedbackRemote:FireClient(owner, {
			Kind = "StickyCabbagePlaced",
			HitPosition = groundPos,
		})
	end
end

local CombatAndStealService = {
	Order = 30,
}

-- Called by Lane C ThreatDirectorService when a CFrame AI guard strikes the carrier
function CombatAndStealService.ApplyAIGuardHit(
	target: Player,
	guardPos: Vector3,
	guardId: number
): AIGuardHitOutcome
	return applyGuardStrike(target, guardPos, guardId)
end

-- Unified edge-case handler for Combat Log (PlayerRemoving), Humanoid.Died, and Void Fall (Y < -80)
function CombatAndStealService.HandleCarrierEdgeDrop(
	player: Player,
	reason: "CombatLog" | "Died" | "VoidFall"
)
	-- [DEV 1] FTUE Step 2 Void-Fall Safety: NEVER lose your first egg — rescue back onto safe waypoint!
	-- Without an egg (e.g. a fall off the Launch Terrace) the player goes home like everyone else.
	if
		reason == "VoidFall"
		and player:GetAttribute("IsInFTUE") == true
		and player:GetAttribute("CarriedEggRarity") ~= nil
		and player.Parent == Players
	then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local refPos = if root and root:IsA("BasePart")
			then root.Position
			else GameConfig.WorldCoordinates.DropInStart
		local safePos = findNearestWaypointFloorPos(refPos)
		local antiCheat = getOptionalService("AntiCheatService")
		if antiCheat and typeof(antiCheat.RegisterAuthorizedTeleport) == "function" then
			pcall(antiCheat.RegisterAuthorizedTeleport, player, safePos, 0.8)
		end
		if root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
		if player.Character then
			player.Character:PivotTo(CFrame.new(safePos + Vector3.new(0, 3, 0)))
		end
		return
	end

	local carried = BounceAndEggService.ClearCarriedEgg(player, reason)
	clearAIGuardsFor(player)

	-- [M15 DEV 1] Non-FTUE death or void-fall during a heist breaks Hot Streak & offers 12s Streak Restore!
	local lostBountyStreak = 0
	if
		carried
		and (reason == "Died" or reason == "VoidFall")
		and player:GetAttribute("IsInFTUE") ~= true
	then
		local hotStreakSvc = getOptionalService("HotStreakService")
		if hotStreakSvc and typeof(hotStreakSvc.OnStreakLost) == "function" then
			local ok, lost = pcall(hotStreakSvc.OnStreakLost, player, reason)
			if ok and typeof(lost) == "number" then
				lostBountyStreak = lost
			end
		end
	end

	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local refPos = if root and root:IsA("BasePart")
		then root.Position
		else GameConfig.WorldCoordinates.DropInStart

	if carried then
		local isSoloVoid = reason == "VoidFall" and #Players:GetPlayers() <= 1
		if not isSoloVoid then
			spawnDroppedEgg(
				carried.EggId,
				carried.Rarity,
				refPos,
				GameConfig.CombatLogEggLifetimeSeconds,
				true,
				player,
				lostBountyStreak
			)
		end
	end

	if reason == "VoidFall" and player.Parent == Players then
		returnPlayerSafeHome(player)
	elseif reason == "Died" and player.Parent == Players then
		CollisionService.SetPlayerSafeZone(player)
	end
end

local function bindPlayerDeathGuard(player: Player, character: Model)
	local pJan = playerJanitors[player]
	if not pJan then
		return
	end
	local hum = character:WaitForChild("Humanoid", 5)
	if hum and hum:IsA("Humanoid") then
		pJan:Add(
			hum.Died:Connect(function()
				CombatAndStealService.HandleCarrierEdgeDrop(player, "Died")
			end),
			nil,
			"DeathConn"
		)
	end
end

function CombatAndStealService.Init()
	if initialized then
		return
	end
	initialized = true

	combatFeedbackRemote = Remotes.GetEvent(Remotes.EventNames.CombatFeedback)
	heistAlertRemote = Remotes.GetEvent(Remotes.EventNames.HeistAlert)
	clutchStealVfxRemote = Remotes.GetEvent(Remotes.EventNames.ClutchStealVFX)

	local useToolRemote = Remotes.GetEvent(Remotes.EventNames.RequestUseTool)
	globalJanitor:Add(useToolRemote.OnServerEvent:Connect(function(player: Player, payload: unknown)
		local toolId = if typeof(payload) == "table"
			then (payload :: { [string]: unknown }).ToolId
			else payload
		if toolId == "CarrotBat" then
			handleCarrotBatUse(player)
		elseif toolId == "StickyCabbage" then
			handleStickyCabbageUse(player)
		end
	end))
end

function CombatAndStealService.Start()
	-- Void Fall (Y < -80) edge-case monitor
	local accum = 0
	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum < VOID_CHECK_INTERVAL then
			return
		end
		accum = 0

		for _, player in Players:GetPlayers() do
			if voidLocks[player] or not CollisionService.IsPlayerInRun(player) then
				continue
			end
			local root = getCharacterRoot(player)
			if root and root.Position.Y < GameConfig.VoidFallY then
				voidLocks[player] = true
				CombatAndStealService.HandleCarrierEdgeDrop(player, "VoidFall")
				task.delay(0.6, function()
					voidLocks[player] = nil
				end)
			end
		end
	end))
end

function CombatAndStealService.OnPlayerAdded(player: Player)
	local pJan = Janitor.new()
	playerJanitors[player] = pJan

	pJan:Add(player.CharacterAdded:Connect(function(character: Model)
		bindPlayerDeathGuard(player, character)
	end))
	if player.Character then
		bindPlayerDeathGuard(player, player.Character)
	end
end

function CombatAndStealService.OnPlayerRemoving(player: Player)
	-- Edge Case #1: Combat Logging! Drop egg safely to nearest waypoint for 15s & clear AI guards!
	CombatAndStealService.HandleCarrierEdgeDrop(player, "CombatLog")

	lastBatUseAt[player] = nil
	lastCabbageUseAt[player] = nil
	voidLocks[player] = nil

	local traps = activeTrapsByPlayer[player]
	if traps then
		for _, trap in traps do
			trap.Triggered = true
			trap.Janitor:Destroy()
		end
		activeTrapsByPlayer[player] = nil
	end

	local pJan = playerJanitors[player]
	if pJan then
		pJan:Destroy()
		playerJanitors[player] = nil
	end
end

function CombatAndStealService.OnShutdown()
	globalJanitor:Cleanup()
	for key, record in droppedEggs do
		record.Claimed = true
		record.Janitor:Destroy()
		droppedEggs[key] = nil
	end
	for player, traps in activeTrapsByPlayer do
		for _, trap in traps do
			trap.Triggered = true
			trap.Janitor:Destroy()
		end
		activeTrapsByPlayer[player] = nil
	end
	for player, pJan in playerJanitors do
		pJan:Destroy()
		playerJanitors[player] = nil
	end
end

return table.freeze(CombatAndStealService)
