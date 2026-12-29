--!strict
-- M12-12: 3D stage for the climb of the Space-Launch (client-only, no Init/Start: pure helper).
-- Takeoff crater, thruster plume, orbiting energy comets, warp gates at every biome border and a
-- recycled field of clouds, crystals or asteroids that the player shoots past.
-- Everything is created once per launch, then only moved, and removed by Destroy().

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local SkyBiomeConfig = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("SkyBiomeConfig") :: ModuleScript
)

export type SkyAscentStage = {
	Step: (center: Vector3, progress: number, now: number, dt: number) -> (),
	SetAccent: (color: Color3) -> (),
	Stop: () -> (),
	Destroy: () -> (),
}

type Gate = {
	Y: number,
	Radius: number,
	Parts: { Part },
	PassedAt: number?,
	Gone: boolean,
	Spin: number,
}

type Drifter = { Part: Part, Spin: Vector3, Offset: Vector3 }

local GATE_SEGMENTS = 14
local GATE_RADIUS = 25
local GATE_BURST_SECONDS = 0.5
local DRIFTER_COUNT = 30
local DRIFTER_AHEAD = 165
local DRIFTER_BEHIND = 60
local COMET_COUNT = 3
local CRATER_ROCKS = 14
local TAU = math.pi * 2
local WHITE = Color3.new(1, 1, 1)

local function makeGhostPart(name: string, size: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local SkyAscentStage = {}

function SkyAscentStage.new(startPos: Vector3, column: Vector3, apexY: number): SkyAscentStage
	local folder = Instance.new("Folder")
	folder.Name = "ClientSkyAscentStage"
	folder.Parent = Workspace

	local rng = Random.new()
	local accent = SkyBiomeConfig.GetBiomeForAltitude(startPos.Y).AccentColor
	local stopped = false
	local moveParts: { BasePart } = {}
	local moveCFrames: { CFrame } = {}
	local function queueMove(part: BasePart, cf: CFrame)
		table.insert(moveParts, part)
		table.insert(moveCFrames, cf)
	end

	-- Takeoff: rocks blown out of the ground
	for i = 1, CRATER_ROCKS do
		local rock = makeGhostPart("CraterRock", Vector3.one * rng:NextNumber(0.9, 2.4), folder)
		rock.Material = Enum.Material.Slate
		rock.Color = Color3.fromRGB(122, 104, 86)
		local yaw = i / CRATER_ROCKS * TAU + rng:NextNumber(-0.2, 0.2)
		local out = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
		local floor = startPos - Vector3.new(0, 3, 0)
		rock.CFrame = CFrame.new(floor + out * 2)
		local up = TweenService:Create(
			rock,
			TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				CFrame = CFrame.new(floor + out * 9 + Vector3.new(0, rng:NextNumber(6, 13), 0))
					* CFrame.Angles(yaw * 2, yaw, 1),
			}
		)
		up.Completed:Once(function()
			TweenService
				:Create(rock, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					CFrame = CFrame.new(floor + out * 16) * CFrame.Angles(yaw * 4, yaw, 3),
					Transparency = 1,
				})
				:Play()
		end)
		up:Play()
		Debris:AddItem(rock, 1.1)
	end

	-- Thruster: flame core, sparks and a fat smoke column left behind
	local thruster = makeGhostPart("Thruster", Vector3.new(1.6, 0.4, 1.6), folder)
	thruster.Transparency = 1
	thruster.CFrame = CFrame.new(startPos)
	local flame = Instance.new("ParticleEmitter")
	flame.Texture = "rbxasset://textures/particles/fire_main.dds"
	flame.EmissionDirection = Enum.NormalId.Bottom
	flame.LightEmission = 1
	flame.LightInfluence = 0
	flame.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3.4),
		NumberSequenceKeypoint.new(0.4, 4.6),
		NumberSequenceKeypoint.new(1, 0),
	})
	flame.Lifetime = NumberRange.new(0.18, 0.4)
	flame.Speed = NumberRange.new(28, 54)
	flame.SpreadAngle = Vector2.new(9, 9)
	flame.Rate = 110
	flame.Parent = thruster
	local plume = Instance.new("ParticleEmitter")
	plume.Texture = "rbxasset://textures/particles/smoke_main.dds"
	plume.EmissionDirection = Enum.NormalId.Bottom
	plume.Size = NumberSequence.new(3, 13)
	plume.Transparency = NumberSequence.new(0.45, 1)
	plume.Lifetime = NumberRange.new(0.8, 1.4)
	plume.Speed = NumberRange.new(4, 12)
	plume.SpreadAngle = Vector2.new(35, 35)
	plume.RotSpeed = NumberRange.new(-70, 70)
	plume.Rate = 45
	plume.Parent = thruster
	local glow = Instance.new("PointLight")
	glow.Brightness = 5
	glow.Range = 30
	glow.Shadows = false
	glow.Parent = thruster

	-- Comets spiral around the player and draw a helix behind them
	local comets: { Part } = {}
	local cometTrails: { Trail } = {}
	for i = 1, COMET_COUNT do
		local comet = makeGhostPart("Comet", Vector3.one * 0.9, folder)
		comet.Shape = Enum.PartType.Ball
		comet.Material = Enum.Material.Neon
		comet.CFrame = CFrame.new(startPos)
		local top = Instance.new("Attachment")
		top.Position = Vector3.new(0, 0, 0.55)
		top.Parent = comet
		local bottom = Instance.new("Attachment")
		bottom.Position = Vector3.new(0, 0, -0.55)
		bottom.Parent = comet
		local trail = Instance.new("Trail")
		trail.Attachment0 = top
		trail.Attachment1 = bottom
		trail.LightEmission = 1
		trail.FaceCamera = true
		trail.Lifetime = 0.55
		trail.WidthScale = NumberSequence.new(1, 0)
		trail.Transparency = NumberSequence.new(0, 1)
		trail.Parent = comet
		comets[i] = comet
		cometTrails[i] = trail
	end

	-- Warp gates hang at every biome border this launch will actually cross
	local gates: { Gate } = {}
	for _, biome in SkyBiomeConfig.Biomes do
		if biome.MinY <= startPos.Y + 20 or biome.MinY >= apexY then
			continue
		end
		local parts: { Part } = {}
		for i = 1, GATE_SEGMENTS do
			local segment = makeGhostPart(
				"WarpGate",
				Vector3.new(TAU * GATE_RADIUS / GATE_SEGMENTS * 0.72, 2.2, 1.6),
				folder
			)
			segment.Material = Enum.Material.Neon
			segment.Color = if i % 2 == 0 then biome.AccentColor else WHITE
			segment.CFrame = CFrame.new(column.X, biome.MinY, column.Z)
			parts[i] = segment
		end
		table.insert(gates, {
			Y = biome.MinY,
			Radius = GATE_RADIUS,
			Parts = parts,
			PassedAt = nil,
			Gone = false,
			Spin = if #gates % 2 == 0 then 1 else -1,
		})
	end

	-- Look of a drifting object depends on the sky it is in
	local drifters: { Drifter } = {}
	local function placeDrifter(drifter: Drifter, y: number)
		local part = drifter.Part
		if y > apexY + 30 then
			-- Nothing may float in front of the egg reveal
			part.Transparency = 1
			drifter.Offset = Vector3.new(column.X, -50, column.Z)
			drifter.Spin = Vector3.zero
			return
		end
		local order = SkyBiomeConfig.GetBiomeForAltitude(math.max(0, y)).Order
		local yaw = rng:NextNumber(0, TAU)
		local radius = rng:NextNumber(24, 74)
		if order <= 2 then
			part.Shape = Enum.PartType.Ball
			part.Material = Enum.Material.SmoothPlastic
			part.Color = WHITE
			part.Transparency = 0.12
			part.Size = Vector3.one * rng:NextNumber(6, 15)
		elseif order <= 4 then
			part.Shape = Enum.PartType.Block
			part.Material = Enum.Material.Neon
			part.Color = accent:Lerp(WHITE, 0.25)
			part.Transparency = 0.1
			part.Size = Vector3.new(1, rng:NextNumber(6, 15), 1)
		else
			local isStar = rng:NextNumber() < 0.35
			part.Shape = Enum.PartType.Block
			part.Material = if isStar then Enum.Material.Neon else Enum.Material.Slate
			part.Color = if isStar then accent else Color3.fromRGB(92, 78, 104)
			part.Transparency = 0
			part.Size = Vector3.new(1, 0.8, 1.15)
				* (if isStar then rng:NextNumber(1, 2) else rng:NextNumber(4, 11))
		end
		drifter.Offset =
			Vector3.new(column.X + math.sin(yaw) * radius, y, column.Z + math.cos(yaw) * radius)
		drifter.Spin = if order <= 4
			then Vector3.zero
			else Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(-3, 3), 0)
		part.CFrame = CFrame.new(drifter.Offset)
	end
	for _ = 1, DRIFTER_COUNT do
		local part = makeGhostPart("Drifter", Vector3.one, folder)
		local drifter: Drifter = { Part = part, Spin = Vector3.zero, Offset = Vector3.zero }
		table.insert(drifters, drifter)
		placeDrifter(drifter, startPos.Y + rng:NextNumber(35, DRIFTER_AHEAD))
	end

	local stage = {} :: SkyAscentStage

	function stage.SetAccent(color: Color3)
		accent = color
		flame.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, WHITE),
			ColorSequenceKeypoint.new(0.35, color),
			ColorSequenceKeypoint.new(1, color:Lerp(Color3.fromRGB(255, 90, 30), 0.5)),
		})
		plume.Color = ColorSequence.new(color:Lerp(WHITE, 0.65), WHITE)
		glow.Color = color
		for i, comet in comets do
			local tone = color:Lerp(WHITE, (i - 1) / COMET_COUNT * 0.7)
			comet.Color = tone
			cometTrails[i].Color = ColorSequence.new(tone)
		end
	end
	stage.SetAccent(accent)

	function stage.Step(center: Vector3, progress: number, now: number, dt: number)
		if stopped then
			return
		end
		table.clear(moveParts)
		table.clear(moveCFrames)
		queueMove(thruster, CFrame.new(center - Vector3.new(0, 3, 0)))

		-- Helix starts wide and slow, then tightens into a drill toward the apex
		local radius = 6.5 - 3.4 * progress
		local spin = now * (7 + 9 * progress)
		for i, comet in comets do
			local yaw = spin + i / COMET_COUNT * TAU
			queueMove(
				comet,
				CFrame.new(
					center
						+ Vector3.new(
							math.sin(yaw) * radius,
							math.sin(now * 4 + i * 2) * 2.2,
							math.cos(yaw) * radius
						)
				)
			)
		end

		for _, gate in gates do
			if gate.Gone then
				continue
			end
			if not gate.PassedAt and center.Y >= gate.Y then
				gate.PassedAt = now
			end
			local burst = 0
			local passedAt = gate.PassedAt
			if passedAt then
				burst = math.clamp((now - passedAt) / GATE_BURST_SECONDS, 0, 1)
			end
			-- Contracts as the player nears it, then is blown open by the crossing
			local near = 1 - math.clamp((gate.Y - center.Y) / 200, 0, 1)
			local gateRadius = GATE_RADIUS * (1.35 - 0.45 * near) + 70 * burst
			local angle = now * (1.2 + 3 * near) * gate.Spin
			local middle = Vector3.new(column.X, gate.Y, column.Z)
			for i, part in gate.Parts do
				local yaw = angle + i / GATE_SEGMENTS * TAU
				local out = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
				queueMove(
					part,
					CFrame.lookAt(middle + out * gateRadius, middle)
						* CFrame.Angles(math.sin(now * 3 + i) * 0.35, 0, burst * 4)
				)
				if burst > 0 then
					part.Transparency = burst
				end
			end
			if burst >= 1 then
				gate.Gone = true
				for _, part in gate.Parts do
					part.Transparency = 1
				end
			end
		end

		for _, drifter in drifters do
			if drifter.Offset.Y < center.Y - DRIFTER_BEHIND and drifter.Offset.Y > 0 then
				placeDrifter(drifter, center.Y + rng:NextNumber(90, DRIFTER_AHEAD))
			elseif drifter.Spin ~= Vector3.zero then
				queueMove(
					drifter.Part,
					drifter.Part.CFrame * CFrame.Angles(drifter.Spin.X * dt, drifter.Spin.Y * dt, 0)
				)
			end
		end
		Workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	-- Apex: engines off and the sky is cleared for the egg reveal
	function stage.Stop()
		if stopped then
			return
		end
		stopped = true
		flame.Enabled = false
		plume.Enabled = false
		glow.Enabled = false
		for i, comet in comets do
			comet.Transparency = 1
			cometTrails[i].Enabled = false
		end
		local fade = TweenInfo.new(0.35)
		for _, drifter in drifters do
			TweenService:Create(drifter.Part, fade, { Transparency = 1 }):Play()
		end
		for _, gate in gates do
			for _, part in gate.Parts do
				part.Transparency = 1
			end
		end
	end

	function stage.Destroy()
		stopped = true
		folder:Destroy()
	end

	return stage
end

return table.freeze(SkyAscentStage)
