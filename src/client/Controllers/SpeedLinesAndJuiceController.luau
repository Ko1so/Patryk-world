--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local ShoesData = require(DataFolder:WaitForChild("Shoes") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local UIFolder = ClientRoot:WaitForChild("UI")
local DamageNumberView = require(UIFolder:WaitForChild("DamageNumberView") :: ModuleScript)
local SpeedLinesView = require(UIFolder:WaitForChild("SpeedLinesView") :: ModuleScript)
local SettingsController = require(script.Parent:WaitForChild("SettingsController") :: ModuleScript)

type BurstAnchor = {
	Part: BasePart,
	Emitter: ParticleEmitter,
}

local BURST_POOL_SIZE = 8
local SPEED_LINES_START_STUDS = 22
local SPEED_LINES_FULL_STUDS = 48
local BOUNCE_DEBOUNCE_SECONDS = 0.32
local DEFAULT_BOUNCE_VELOCITY = 85

local RARITY_TRAIL_COLORS: { [string]: ColorSequence } = {
	Common = ColorSequence.new(Color3.fromRGB(220, 240, 255), Color3.fromRGB(160, 210, 255)),
	Rare = ColorSequence.new(Color3.fromRGB(70, 255, 195), Color3.fromRGB(45, 180, 255)),
	Epic = ColorSequence.new(Color3.fromRGB(255, 145, 50), Color3.fromRGB(255, 65, 85)),
	Legendary = ColorSequence.new(Color3.fromRGB(255, 220, 60), Color3.fromRGB(235, 65, 255)),
}

local localPlayer = Players.LocalPlayer
local rng = Random.new()

local connections: { RBXScriptConnection } = {}
local bouncePadConnections: { [Instance]: RBXScriptConnection } = {}
local sonicRampConnections: { [Instance]: RBXScriptConnection } = {}
local burstFolder: Folder? = nil
local burstPool: { BurstAnchor } = {}
local nextBurstIndex = 1

local currentRoot: BasePart? = nil
local currentHumanoid: Humanoid? = nil
local footDustEmitter: ParticleEmitter? = nil
local speedTrail: Trail? = nil

local shakeStrength = 0
local lastBounceAt = 0
local lastSonicLaunchAt = 0
local lastCoins = 0
local lastBossHp = 0
local lastBossId: string? = nil

local function initBurstPool()
	if burstFolder then
		return
	end

	local container = Instance.new("Folder")
	container.Name = "_PatrykJuiceBursts"
	container.Parent = workspace.CurrentCamera or workspace
	burstFolder = container

	table.clear(burstPool)
	for i = 1, BURST_POOL_SIZE do
		local part = Instance.new("Part")
		part.Name = "Burst_" .. tostring(i)
		part.Size = Vector3.new(0.4, 0.4, 0.4)
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CFrame = CFrame.new(0, -500, 0)
		part.Parent = container

		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Rate = 0
		emitter.Speed = NumberRange.new(10, 22)
		emitter.Lifetime = NumberRange.new(0.25, 0.5)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Drag = 4
		emitter.LightEmission = 0.7
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.65),
			NumberSequenceKeypoint.new(1, 0),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Parent = part

		table.insert(burstPool, {
			Part = part,
			Emitter = emitter,
		})
	end
end

local function emitBurst(worldPos: Vector3, color: Color3, count: number)
	if #burstPool == 0 then
		return
	end

	local slot = burstPool[nextBurstIndex]
	nextBurstIndex = (nextBurstIndex % #burstPool) + 1

	slot.Part.CFrame = CFrame.new(worldPos)
	slot.Emitter.Color = ColorSequence.new(color)
	slot.Emitter:Emit(count)
end

local function addCameraShake(amount: number)
	shakeStrength = math.min(1.2, math.max(shakeStrength, amount))
end

local function applyBouncePadLaunch(bounceVel: number, padPos: Vector3?)
	local now = os.clock()
	if now - lastBounceAt < BOUNCE_DEBOUNCE_SECONDS then
		return
	end

	local root = currentRoot
	local hum = currentHumanoid
	if not root or not root.Parent or not hum or not hum.Parent then
		return
	end

	lastBounceAt = now
	local clampedVel = math.clamp(bounceVel, 20, 220)
	hum:ChangeState(Enum.HumanoidStateType.Jumping)
	local curVel = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(curVel.X, clampedVel, curVel.Z)

	emitBurst(padPos or root.Position, Color3.fromRGB(90, 255, 190), 18)
	addCameraShake(0.28)
end

local function applySonicRampLaunch(launchVel: Vector3, padPos: Vector3?)
	local now = os.clock()
	if now - lastSonicLaunchAt < 0.5 then
		return
	end

	local root = currentRoot
	local hum = currentHumanoid
	if not root or not root.Parent or not hum or not hum.Parent then
		return
	end

	lastSonicLaunchAt = now
	hum:ChangeState(Enum.HumanoidStateType.Jumping)
	root.AssemblyLinearVelocity = launchVel

	emitBurst(padPos or root.Position, Color3.fromRGB(0, 232, 255), 24)
	emitBurst(root.Position, Color3.fromRGB(255, 218, 62), 14)
	addCameraShake(0.38)
end

local function bindClientSonicRamp(inst: Instance)
	if sonicRampConnections[inst] then
		return
	end
	local part: BasePart? = if inst:IsA("BasePart")
		then inst
		elseif inst:IsA("Model") then (inst.PrimaryPart or inst:FindFirstChildWhichIsA(
			"BasePart"
		))
		else nil
	if not part then
		return
	end

	sonicRampConnections[inst] = part.Touched:Connect(function(hit: BasePart)
		local char = localPlayer.Character
		if not char or not hit:IsDescendantOf(char) then
			return
		end
		local rawFwd = inst:GetAttribute("LaunchForward")
		local launchFwd = if typeof(rawFwd) == "number"
				and rawFwd == rawFwd
				and rawFwd > 0
			then rawFwd
			else 108
		local rawUp = inst:GetAttribute("LaunchUp")
		local launchUp = if typeof(rawUp) == "number"
				and rawUp == rawUp
				and rawUp > 0
			then rawUp
			else 68
		local rawDir = inst:GetAttribute("LaunchDir")
		local dir = if typeof(rawDir) == "Vector3" and (rawDir :: Vector3).Magnitude > 0.1
			then Vector3.new((rawDir :: Vector3).X, 0, (rawDir :: Vector3).Z).Unit
			else Vector3.new(0, 0, 1)
		applySonicRampLaunch(dir * launchFwd + Vector3.new(0, launchUp, 0), part.Position)
	end)
end

local function bindClientBouncePad(inst: Instance)
	-- Never physically bounce players on Pupupomppu's Space Jump Launch Pad (timed minigame only!)
	if workspace:FindFirstChild("World") ~= nil then
		return
	end
	if bouncePadConnections[inst] then
		return
	end
	local part: BasePart? = if inst:IsA("BasePart")
		then inst
		elseif inst:IsA("Model") then (inst.PrimaryPart or inst:FindFirstChildWhichIsA(
			"BasePart"
		))
		else nil
	if not part then
		return
	end

	bouncePadConnections[inst] = part.Touched:Connect(function(hit: BasePart)
		if workspace:FindFirstChild("World") ~= nil then
			return
		end
		local char = localPlayer.Character
		if not char or not hit:IsDescendantOf(char) then
			return
		end
		local rawVel = inst:GetAttribute("BounceVelocity")
		local bounceVel = if typeof(rawVel) == "number"
				and rawVel == rawVel
				and rawVel > 0
			then rawVel
			else DEFAULT_BOUNCE_VELOCITY
		applyBouncePadLaunch(bounceVel, part.Position)
	end)
end

local function refreshShoeTrailColor()
	if not speedTrail then
		return
	end
	local shoeId = localPlayer:GetAttribute("EquippedShoe")
	local def = if typeof(shoeId) == "string" then ShoesData.GetById(shoeId) else nil
	local rarity = if def then def.Rarity else "Common"
	speedTrail.Color = RARITY_TRAIL_COLORS[rarity] or RARITY_TRAIL_COLORS.Common
end

local function attachCharacterEffects(character: Model)
	currentRoot = nil
	currentHumanoid = nil
	footDustEmitter = nil
	speedTrail = nil

	local root = character:WaitForChild("HumanoidRootPart", 5)
	local hum = character:WaitForChild("Humanoid", 5)
	if not root or not root:IsA("BasePart") or not hum or not hum:IsA("Humanoid") then
		return
	end

	currentRoot = root
	currentHumanoid = hum

	-- Foot dust particle emitter at character base
	local dustAtt = Instance.new("Attachment")
	dustAtt.Name = "JuiceFootAttachment"
	dustAtt.Position = Vector3.new(0, -2.6, 0)
	dustAtt.Parent = root

	local dust = Instance.new("ParticleEmitter")
	dust.Name = "RunDustEmitter"
	dust.Enabled = true
	dust.Rate = 0
	dust.Speed = NumberRange.new(2, 6)
	dust.Lifetime = NumberRange.new(0.22, 0.45)
	dust.SpreadAngle = Vector2.new(45, 45)
	dust.Color = ColorSequence.new(Color3.fromRGB(235, 240, 250))
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.5, 0.65),
		NumberSequenceKeypoint.new(1, 0),
	})
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.Parent = dustAtt
	footDustEmitter = dust

	-- Stylized speed trail behind player
	local topAtt = Instance.new("Attachment")
	topAtt.Name = "JuiceTrailTop"
	topAtt.Position = Vector3.new(0, 0.9, 0.6)
	topAtt.Parent = root

	local botAtt = Instance.new("Attachment")
	botAtt.Name = "JuiceTrailBottom"
	botAtt.Position = Vector3.new(0, -1.8, 0.6)
	botAtt.Parent = root

	local trail = Instance.new("Trail")
	trail.Name = "ShoeSpeedTrail"
	trail.Attachment0 = topAtt
	trail.Attachment1 = botAtt
	trail.Lifetime = 0.28
	trail.MinLength = 0.2
	trail.LightEmission = 0.6
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Enabled = false
	trail.Parent = root
	speedTrail = trail

	refreshShoeTrailColor()
end

local function onRenderStepped(dt: number)
	DamageNumberView.Step(dt)

	local root = currentRoot
	local hum = currentHumanoid
	local isTurbo = localPlayer:GetAttribute("TurboActive") == true
	local intensity = 0

	if root and root.Parent and hum and hum.Parent then
		local vel = root.AssemblyLinearVelocity
		local horizSpeed = math.sqrt(vel.X * vel.X + vel.Z * vel.Z)

		if horizSpeed > SPEED_LINES_START_STUDS then
			intensity = math.clamp(
				(horizSpeed - SPEED_LINES_START_STUDS)
					/ (SPEED_LINES_FULL_STUDS - SPEED_LINES_START_STUDS),
				0,
				1
			)
		end
		if isTurbo then
			intensity = math.max(intensity, 0.85)
		end

		-- Foot dust only when moving quickly on ground
		if footDustEmitter then
			local onGround = hum.FloorMaterial ~= Enum.Material.Air
			if onGround and horizSpeed > 12 then
				footDustEmitter.Rate = math.clamp(horizSpeed * 0.9, 10, 36)
			else
				footDustEmitter.Rate = 0
			end
		end

		-- Speed trail activates at brisk sprint or turbo
		if speedTrail then
			speedTrail.Enabled = isTurbo or horizSpeed > 21
		end

		-- Decaying camera micro-shake (Camera.FieldOfView is unified solely in FeedbackController)
		-- ParkourEngine.CameraEngine owns CameraOffset whenever the World track exists (M12-13)
		if workspace:FindFirstChild("World") ~= nil then
			shakeStrength = 0
		elseif shakeStrength > 0.005 then
			hum.CameraOffset = Vector3.new(
				rng:NextNumber(-shakeStrength, shakeStrength),
				rng:NextNumber(-shakeStrength, shakeStrength),
				0
			)
			shakeStrength = math.max(0, shakeStrength - dt * 3.8)
		elseif hum.CameraOffset.Magnitude > 0.001 then
			hum.CameraOffset = Vector3.zero
		end
	end

	if not SettingsController.AllowsSpeedEffects() then
		intensity = 0
	end
	SpeedLinesView.Update(intensity, dt, isTurbo)
end

local SpeedLinesAndJuiceController = {
	Order = 66,
}

function SpeedLinesAndJuiceController.Init()
	SpeedLinesView.Init()
	DamageNumberView.Init()
	initBurstPool()
end

function SpeedLinesAndJuiceController.Start()
	local rawCoins = localPlayer:GetAttribute("Coins")
	lastCoins = if typeof(rawCoins) == "number" then rawCoins else 0

	local rawBossHp = localPlayer:GetAttribute("ActiveBossHp")
	lastBossHp = if typeof(rawBossHp) == "number" then rawBossHp else 0
	local rawBossId = localPlayer:GetAttribute("ActiveBossId")
	lastBossId = if typeof(rawBossId) == "string" then rawBossId else nil

	if localPlayer.Character then
		task.spawn(attachCharacterEffects, localPlayer.Character)
	end
	table.insert(connections, localPlayer.CharacterAdded:Connect(attachCharacterEffects))

	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("EquippedShoe"):Connect(refreshShoeTrailColor)
	)

	-- Client-authoritative BouncePad physics response (0 ms latency + server remote backup)
	-- Note: Per-biome Lighting & Atmosphere transitions are owned exclusively by BiomeLightingController.
	for _, inst in CollectionService:GetTagged(Registry.CollectionTags.BouncePad) do
		bindClientBouncePad(inst)
	end
	table.insert(
		connections,
		CollectionService:GetInstanceAddedSignal(Registry.CollectionTags.BouncePad)
			:Connect(bindClientBouncePad)
	)
	table.insert(
		connections,
		CollectionService:GetInstanceRemovedSignal(Registry.CollectionTags.BouncePad)
			:Connect(function(inst: Instance)
				local conn = bouncePadConnections[inst]
				if conn then
					conn:Disconnect()
					bouncePadConnections[inst] = nil
				end
			end)
	)

	-- Coin sparkle burst on coin gain
	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("Coins"):Connect(function()
			local current = localPlayer:GetAttribute("Coins")
			if typeof(current) ~= "number" then
				return
			end
			local delta = current - lastCoins
			lastCoins = current
			if delta > 0 and currentRoot and currentRoot.Parent then
				emitBurst(
					currentRoot.Position + Vector3.new(0, 1.5, 0),
					Color3.fromRGB(255, 215, 65),
					10
				)
			end
		end)
	)

	-- Floating boss damage numbers when ActiveBossHp decreases
	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("ActiveBossHp"):Connect(function()
			local curBossId = localPlayer:GetAttribute("ActiveBossId")
			local curHp = localPlayer:GetAttribute("ActiveBossHp")
			if typeof(curBossId) ~= "string" or typeof(curHp) ~= "number" then
				lastBossId = nil
				lastBossHp = 0
				return
			end

			if curBossId == lastBossId and lastBossHp > 0 and curHp < lastBossHp then
				local dmg = lastBossHp - curHp
				if currentRoot and currentRoot.Parent then
					local hitPos = currentRoot.Position
						+ currentRoot.CFrame.LookVector * 18
						+ Vector3.new(0, 4, 0)
					DamageNumberView.Spawn(hitPos, dmg, dmg >= 50)
					emitBurst(hitPos, Color3.fromRGB(255, 120, 45), 8)
					addCameraShake(if dmg >= 50 then 0.35 else 0.16)
				end
			end

			lastBossId = curBossId
			lastBossHp = curHp
		end)
	)

	-- PvP disruption sparks & camera shake
	task.spawn(function()
		local disruptRemote = Registry.WaitForEvent(Registry.RemoteNames.ApplyDisruption, 10)
		if disruptRemote then
			table.insert(
				connections,
				disruptRemote.OnClientEvent:Connect(function(_payload: unknown)
					if currentRoot and currentRoot.Parent then
						emitBurst(currentRoot.Position, Color3.fromRGB(255, 70, 70), 16)
					end
					addCameraShake(0.65)
				end)
			)
		end

		local bounceRemote = Registry.WaitForEvent("BouncePadImpulse", 10)
		if bounceRemote then
			table.insert(
				connections,
				bounceRemote.OnClientEvent:Connect(function(payload: unknown)
					if workspace:FindFirstChild("World") ~= nil or typeof(payload) ~= "table" then
						return
					end
					local data = payload :: { [string]: unknown }
					local vel = if typeof(data.Velocity) == "number"
						then data.Velocity :: number
						else DEFAULT_BOUNCE_VELOCITY
					local padPos = if typeof(data.PadPosition) == "Vector3"
						then data.PadPosition :: Vector3
						else nil
					applyBouncePadLaunch(vel, padPos)
				end)
			)
		end

		for _, inst in CollectionService:GetTagged("SonicLaunchRamp") do
			bindClientSonicRamp(inst)
		end
		table.insert(
			connections,
			CollectionService:GetInstanceAddedSignal("SonicLaunchRamp"):Connect(bindClientSonicRamp)
		)
		table.insert(
			connections,
			CollectionService:GetInstanceRemovedSignal("SonicLaunchRamp")
				:Connect(function(inst: Instance)
					local conn = sonicRampConnections[inst]
					if conn then
						conn:Disconnect()
						sonicRampConnections[inst] = nil
					end
				end)
		)

		local sonicRemote = Registry.WaitForEvent("SonicLaunchImpulse", 10)
		if sonicRemote then
			table.insert(
				connections,
				sonicRemote.OnClientEvent:Connect(function(payload: unknown)
					if typeof(payload) ~= "table" then
						return
					end
					local data = payload :: { [string]: unknown }
					if typeof(data.Velocity) == "Vector3" then
						local padPos = if typeof(data.PadPosition) == "Vector3"
							then data.PadPosition :: Vector3
							else nil
						applySonicRampLaunch(data.Velocity :: Vector3, padPos)
					end
				end)
			)
		end

		local specialRemote = Registry.WaitForEvent("SpecialGadgetVfx", 10)
		if specialRemote then
			table.insert(
				connections,
				specialRemote.OnClientEvent:Connect(function(payload: unknown)
					if typeof(payload) ~= "table" then
						return
					end
					local data = payload :: { [string]: unknown }
					local startPos = data.StartPos
					local endPos = data.EndPos
					local color = if data.Kind == "PositionSwap"
						then Color3.fromRGB(190, 90, 255)
						else Color3.fromRGB(70, 230, 255)
					if typeof(startPos) == "Vector3" then
						emitBurst(startPos, color, 14)
					end
					if typeof(endPos) == "Vector3" then
						emitBurst(endPos, color, 14)
					end
				end)
			)
		end
	end)

	table.insert(connections, RunService.RenderStepped:Connect(onRenderStepped))
end

function SpeedLinesAndJuiceController.Cleanup()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	for inst, conn in bouncePadConnections do
		conn:Disconnect()
		bouncePadConnections[inst] = nil
	end
	for inst, conn in sonicRampConnections do
		conn:Disconnect()
		sonicRampConnections[inst] = nil
	end
	SpeedLinesView.Destroy()
	DamageNumberView.Destroy()
	if burstFolder then
		burstFolder:Destroy()
		burstFolder = nil
	end
	table.clear(burstPool)
end

return table.freeze(SpeedLinesAndJuiceController)
