--!strict
-- M12-12: Nightmare Hare rig (client-only, no Init/Start: pure helper).
-- One joint hierarchy, two looks:
--   * part-built monster from the tables below (always available, nothing to upload)
--   * imported assets/models/nightmare_hare.glb, if it is placed in ReplicatedStorage/Assets/Models
-- Rest coordinates are studs at scale 1 (Y up, front -Z, feet at Y = 0) and match
-- assets/sculta/nightmare_hare.sculta, whose solids carry the same limb names.
-- Pose() blends toward target joint angles, so every animation state flows into the next.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type JointName =
	"Pelvis"
	| "Chest"
	| "Head"
	| "Jaw"
	| "EarL"
	| "EarR"
	| "UpperArmL"
	| "UpperArmR"
	| "LowerArmL"
	| "LowerArmR"
	| "ThighL"
	| "ThighR"
	| "ShinL"
	| "ShinR"
	| "FootL"
	| "FootR"

-- Joint angles in radians. +Pitch raises a limb forward or tilts the head up.
export type Pose = {
	Height: number,
	Lean: number,
	Bank: number,
	Angles: { [JointName]: Vector3 },
}

export type ChaserRig = {
	Model: Model,
	Step: (root: CFrame, target: Pose, rate: number, dt: number) -> (),
	GetJoint: (name: JointName) -> CFrame,
	GetHandCFrame: () -> CFrame,
	SetSilhouette: (outline: Color3?) -> (),
	SetEffectsEnabled: (enabled: boolean) -> (),
	SetFade: (fade: number) -> (),
	Destroy: () -> (),
}

type JointDef = { Name: JointName, Parent: JointName?, Rest: Vector3 }
type Slot = "Fur" | "Bone" | "Glow"
type Shape = "Ellipsoid" | "Block" | "Wedge" | "Spike"
type PartDef = {
	Joint: JointName,
	Slot: Slot,
	Shape: Shape,
	Position: Vector3,
	Size: Vector3,
	Pitch: number,
	Roll: number,
	Detail: boolean,
}
type RigPart = { Part: BasePart, Joint: number, Offset: CFrame }

local ASSET_NAME = "nightmare_hare"
local REST_HEIGHT = 15.2
-- The exported model is shifted back so its pivot sits in the middle of its footprint
local ASSET_FORWARD_SHIFT = Vector3.new(0, 0, -0.69)

local COLORS: { [Slot]: Color3 } = {
	Fur = Color3.fromRGB(34, 25, 50),
	Bone = Color3.fromRGB(232, 218, 188),
	Glow = Color3.fromRGB(255, 38, 28),
}

-- Parents are listed before their children, so one pass resolves the whole pose
local JOINTS: { JointDef } = {
	{ Name = "Pelvis", Parent = nil, Rest = Vector3.new(0, 5.4, 2.4) },
	{ Name = "Chest", Parent = "Pelvis", Rest = Vector3.new(0, 6.3, 0.9) },
	{ Name = "Head", Parent = "Chest", Rest = Vector3.new(0, 8.2, -2.7) },
	{ Name = "Jaw", Parent = "Head", Rest = Vector3.new(0, 7.4, -3.5) },
	{ Name = "EarL", Parent = "Head", Rest = Vector3.new(-0.9, 9.9, -3.2) },
	{ Name = "EarR", Parent = "Head", Rest = Vector3.new(0.9, 9.9, -3.2) },
	{ Name = "UpperArmL", Parent = "Chest", Rest = Vector3.new(-2.6, 7.4, -1.4) },
	{ Name = "UpperArmR", Parent = "Chest", Rest = Vector3.new(2.6, 7.4, -1.4) },
	{ Name = "LowerArmL", Parent = "UpperArmL", Rest = Vector3.new(-3.1, 4.5, -1.6) },
	{ Name = "LowerArmR", Parent = "UpperArmR", Rest = Vector3.new(3.1, 4.5, -1.6) },
	{ Name = "ThighL", Parent = "Pelvis", Rest = Vector3.new(-1.6, 5.4, 2.6) },
	{ Name = "ThighR", Parent = "Pelvis", Rest = Vector3.new(1.6, 5.4, 2.6) },
	{ Name = "ShinL", Parent = "ThighL", Rest = Vector3.new(-1.9, 3.2, 1.6) },
	{ Name = "ShinR", Parent = "ThighR", Rest = Vector3.new(1.9, 3.2, 1.6) },
	{ Name = "FootL", Parent = "ShinL", Rest = Vector3.new(-1.9, 1.0, 3.3) },
	{ Name = "FootR", Parent = "ShinR", Rest = Vector3.new(1.9, 1.0, 3.3) },
}

-- Imported solids that are not joints themselves ride on one
local ASSET_JOINTS: { [string]: JointName } = {
	Spikes = "Chest",
	Tail = "Pelvis",
	RibGlow = "Chest",
	Eyes = "Head",
	TeethTop = "Head",
	Incisors = "Head",
	TeethBottom = "Jaw",
	ClawsL = "LowerArmL",
	ClawsR = "LowerArmR",
}
local GLOW_ASSETS = { RibGlow = true, Eyes = true }

local HAND_REST = Vector3.new(3.1, 0.9, -3.6)

local jointIndex: { [string]: number } = {}
for i, joint in JOINTS do
	jointIndex[joint.Name] = i
end

local PARTS: { PartDef } = {}

local function add(
	joint: JointName,
	slot: Slot,
	shape: Shape,
	position: Vector3,
	size: Vector3,
	pitch: number?,
	roll: number?,
	detail: boolean?
)
	table.insert(PARTS, {
		Joint = joint,
		Slot = slot,
		Shape = shape,
		Position = position,
		Size = size,
		Pitch = math.rad(pitch or 0),
		Roll = math.rad(roll or 0),
		Detail = detail == true,
	})
end

local v = Vector3.new

-- Body
add("Pelvis", "Fur", "Ellipsoid", v(0, 5.6, 2.6), v(3.8, 3.6, 4.2))
add("Pelvis", "Fur", "Ellipsoid", v(0, 6.0, 1.0), v(3.2, 3.0, 3.6))
add("Pelvis", "Fur", "Ellipsoid", v(0, 6.6, 4.7), v(1.6, 1.6, 1.6))
add("Chest", "Fur", "Ellipsoid", v(0, 6.7, -0.9), v(5.4, 4.6, 4.8))
add("Chest", "Fur", "Ellipsoid", v(0, 8.0, -0.7), v(4.2, 3.0, 3.8))
add("Chest", "Fur", "Ellipsoid", v(0, 7.7, -2.6), v(2.8, 2.8, 3.0))
add("Chest", "Fur", "Ellipsoid", v(-2.4, 7.6, -1.2), v(2.4, 2.4, 2.4))
add("Chest", "Fur", "Ellipsoid", v(2.4, 7.6, -1.2), v(2.4, 2.4, 2.4))
add("Chest", "Bone", "Spike", v(0, 10.0, -0.3), v(0.6, 2.6, 1.2), 24)
add("Chest", "Bone", "Spike", v(0, 9.2, 1.5), v(0.6, 2.6, 1.2), 40)
add("Pelvis", "Bone", "Spike", v(0, 7.9, 3.1), v(0.5, 2.2, 1.0), 52)
for _, side in { -1, 1 } do
	add("Chest", "Bone", "Spike", v(side * 1.5, 9.4, -0.3), v(0.5, 2.0, 0.9), 24, side * 30, true)
	add("Chest", "Bone", "Spike", v(side * 2.6, 8.9, -1.0), v(0.5, 1.8, 0.9), 14, side * 46)
	for i = 0, 2 do
		add(
			"Chest",
			"Glow",
			"Ellipsoid",
			v(side * 2.62, 6.9 - 0.75 * i, -0.9 + 0.55 * i),
			v(0.25, 0.28, 2.3),
			24,
			0,
			true
		)
	end
end

-- Head
add("Head", "Fur", "Ellipsoid", v(0, 9.1, -4.0), v(3.7, 3.1, 3.6))
add("Head", "Fur", "Ellipsoid", v(0, 8.5, -5.6), v(2.8, 1.7, 2.6))
add("Head", "Glow", "Ellipsoid", v(0, 7.75, -4.7), v(1.9, 0.5, 2.4))
for _, side in { -1, 1 } do
	add("Head", "Fur", "Ellipsoid", v(side * 1.25, 8.6, -4.9), v(1.5, 1.6, 2.2))
	add("Head", "Fur", "Block", v(side * 0.85, 10.0, -5.35), v(1.7, 0.45, 0.8), 0, -side * 26)
	add("Head", "Glow", "Ellipsoid", v(side * 0.95, 9.5, -5.5), v(1.15, 0.62, 0.7), 0, -side * 22)
	add("Head", "Bone", "Block", v(side * 0.25, 7.2, -6.5), v(0.44, 1.7, 0.24))
	for _, x in { 0.65, 1.0, 1.35 } do
		add(
			"Head",
			"Bone",
			"Wedge",
			v(side * x, 7.4, -6.35 + 0.55 * x),
			v(0.3, 1.35, 0.42),
			180,
			0,
			x == 1.0
		)
	end
	for _, x in { 0.65, 1.1 } do
		add("Jaw", "Bone", "Wedge", v(side * x, 7.0, -6.2 + 0.5 * x), v(0.28, 1.2, 0.4), 0, 0, true)
	end
end
add("Jaw", "Fur", "Ellipsoid", v(0, 6.5, -4.7), v(2.7, 1.0, 3.4), -10)
add("Jaw", "Fur", "Block", v(0, 6.25, -5.6), v(1.9, 0.5, 1.4), -10)
add("EarL", "Fur", "Ellipsoid", v(-1.25, 12.4, -2.6), v(1.3, 5.8, 0.6), 14, -10)
add("EarL", "Fur", "Ellipsoid", v(-1.75, 13.6, -2.3), v(0.8, 2.2, 0.4), 14, -40)
add("EarL", "Glow", "Ellipsoid", v(-1.25, 12.2, -2.86), v(0.5, 3.9, 0.2), 14, -10, true)
add("EarR", "Fur", "Ellipsoid", v(1.2, 11.7, -2.8), v(1.3, 4.4, 0.6), 14, 10)
add("EarR", "Fur", "Ellipsoid", v(2.1, 13.3, -2.4), v(1.1, 2.2, 0.5), 14, 72)
add("EarR", "Glow", "Ellipsoid", v(1.2, 11.5, -3.06), v(0.5, 3.0, 0.2), 14, 10, true)

-- Limbs
for _, side in { -1, 1 } do
	local suffix = if side < 0 then "L" else "R"
	local upperArm = ("UpperArm" .. suffix) :: JointName
	local lowerArm = ("LowerArm" .. suffix) :: JointName
	add(upperArm, "Fur", "Ellipsoid", v(side * 2.9, 6.1, -1.5), v(1.9, 4.0, 2.0), 0, -side * 8)
	add(upperArm, "Bone", "Wedge", v(side * 3.2, 4.8, -0.2), v(0.5, 2.0, 0.8), 80, 0, true)
	add(lowerArm, "Fur", "Ellipsoid", v(side * 3.1, 2.8, -2.2), v(1.6, 4.0, 1.6), 18)
	add(lowerArm, "Fur", "Ellipsoid", v(side * 3.1, 0.9, -3.2), v(1.9, 1.2, 2.1))
	for _, offset in { -0.66, -0.22, 0.22, 0.66 } do
		add(
			lowerArm,
			"Bone",
			"Wedge",
			v(side * 3.1 + offset, 0.45, -4.5),
			v(0.3, 1.9, 0.5),
			-98,
			0,
			math.abs(offset) < 0.3
		)
	end
	add(
		("Thigh" .. suffix) :: JointName,
		"Fur",
		"Ellipsoid",
		v(side * 1.8, 4.3, 2.3),
		v(2.0, 3.6, 2.8),
		24
	)
	add(
		("Shin" .. suffix) :: JointName,
		"Fur",
		"Ellipsoid",
		v(side * 1.9, 2.1, 2.5),
		v(1.3, 3.5, 1.4),
		-36
	)
	add(
		("Foot" .. suffix) :: JointName,
		"Fur",
		"Ellipsoid",
		v(side * 1.9, 0.62, 2.1),
		v(1.6, 1.24, 4.0)
	)
end
table.freeze(PARTS)

local function stylePart(part: BasePart, slot: Slot)
	part.Color = COLORS[slot]
	part.Material = if slot == "Glow"
		then Enum.Material.Neon
		elseif slot == "Fur" then Enum.Material.Fabric
		else Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = slot == "Fur"
end

local function buildFromParts(model: Model, scale: number, detailed: boolean): { RigPart }
	local built: { RigPart } = {}
	local function insert(def: PartDef, part: BasePart, size: Vector3, rest: CFrame)
		part.Name = def.Joint .. def.Slot
		part.Size = size * scale
		stylePart(part, def.Slot)
		part.Parent = model
		local joint = jointIndex[def.Joint]
		local offset = rest - JOINTS[joint].Rest
		table.insert(built, {
			Part = part,
			Joint = joint,
			Offset = offset.Rotation + offset.Position * scale,
		})
	end

	for _, def in PARTS do
		if def.Detail and not detailed then
			continue
		end
		local rest = CFrame.new(def.Position)
			* CFrame.Angles(0, 0, -def.Roll)
			* CFrame.Angles(def.Pitch, 0, 0)
		if def.Shape == "Ellipsoid" then
			local part = Instance.new("Part")
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
			insert(def, part, def.Size, rest)
		elseif def.Shape == "Block" then
			insert(def, Instance.new("Part"), def.Size, rest)
		elseif def.Shape == "Wedge" then
			insert(def, Instance.new("WedgePart"), def.Size, rest)
		else
			-- Two wedges back to back make a symmetric spike
			local half = Vector3.new(def.Size.X, def.Size.Y, def.Size.Z / 2)
			insert(def, Instance.new("WedgePart"), half, rest * CFrame.new(0, 0, -half.Z / 2))
			insert(
				def,
				Instance.new("WedgePart"),
				half,
				rest * CFrame.new(0, 0, half.Z / 2) * CFrame.Angles(0, math.pi, 0)
			)
		end
	end
	return built
end

local function buildFromAsset(model: Model, scale: number): { RigPart }?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local models = if assets then assets:FindFirstChild("Models") else nil
	local template = if models then models:FindFirstChild(ASSET_NAME) else nil
	if not template or not template:IsA("Model") then
		return nil
	end
	local box, size = template:GetBoundingBox()
	if size.Y <= 0 then
		return nil
	end
	-- Importers disagree about units, so the size comes from the known height
	local unit = REST_HEIGHT / size.Y
	local origin = box * CFrame.new(0, -size.Y / 2, 0)
	local built: { RigPart } = {}
	for _, item in template:GetDescendants() do
		if not item:IsA("BasePart") then
			continue
		end
		local joint = jointIndex[ASSET_JOINTS[item.Name] or item.Name]
		if not joint then
			continue
		end
		local part = item:Clone()
		local slot: Slot = if GLOW_ASSETS[item.Name]
			then "Glow"
			elseif ASSET_JOINTS[item.Name] and item.Name ~= "Tail" then "Bone"
			else "Fur"
		part.Size = item.Size * unit * scale
		stylePart(part, slot)
		part.Parent = model
		local rest = origin:ToObjectSpace(item.CFrame)
		local position = rest.Position * unit + ASSET_FORWARD_SHIFT - JOINTS[joint].Rest
		table.insert(built, {
			Part = part,
			Joint = joint,
			Offset = rest.Rotation + position * scale,
		})
	end
	return if #built > 0 then built else nil
end

local function makeEffects(
	anchor: BasePart,
	scale: number
): { ParticleEmitter | Trail | PointLight }
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(62, 16, 74), Color3.fromRGB(12, 8, 20))
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.6 * scale),
		NumberSequenceKeypoint.new(1, 6.5 * scale),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime = NumberRange.new(0.6, 1.1)
	smoke.Rate = 22
	smoke.Speed = NumberRange.new(1, 4)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.RotSpeed = NumberRange.new(-60, 60)
	smoke.Parent = anchor

	local embers = Instance.new("ParticleEmitter")
	embers.Color = ColorSequence.new(COLORS.Glow, Color3.fromRGB(255, 150, 40))
	embers.LightEmission = 1
	embers.LightInfluence = 0
	embers.Size = NumberSequence.new(0.5 * scale, 0)
	embers.Lifetime = NumberRange.new(0.5, 1)
	embers.Rate = 16
	embers.Speed = NumberRange.new(4, 10)
	embers.SpreadAngle = Vector2.new(180, 180)
	embers.Acceleration = Vector3.new(0, 10, 0)
	embers.Parent = anchor

	local light = Instance.new("PointLight")
	light.Color = COLORS.Glow
	light.Brightness = 3
	light.Range = 22 * scale
	light.Shadows = false
	light.Parent = anchor
	return { smoke, embers, light }
end

-- Red streaks behind both eyes: the part of the monster you still see in the dark
local function makeEyeTrail(eye: BasePart, scale: number): Trail
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, 0.22 * scale, 0)
	top.Parent = eye
	local bottom = Instance.new("Attachment")
	bottom.Position = Vector3.new(0, -0.22 * scale, 0)
	bottom.Parent = eye
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Color = ColorSequence.new(COLORS.Glow)
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.LightEmission = 1
	trail.Lifetime = 0.3
	trail.FaceCamera = true
	trail.Parent = eye
	return trail
end

local ChaserRig = {}

function ChaserRig.newPose(): Pose
	local angles: { [JointName]: Vector3 } = {}
	for _, joint in JOINTS do
		angles[joint.Name] = Vector3.zero
	end
	return { Height = 0, Lean = 0, Bank = 0, Angles = angles }
end

-- world: Workspace, or the WorldModel of a ViewportFrame (no particles or light there)
function ChaserRig.new(
	world: WorldRoot,
	container: Instance,
	scale: number,
	withEffects: boolean
): ChaserRig
	local model = Instance.new("Model")
	model.Name = "NightmareHare"
	local detailed = scale > 0.8
	local rigParts = buildFromAsset(model, scale) or buildFromParts(model, scale, detailed)

	local parts: { BasePart } = table.create(#rigParts)
	local cframes: { CFrame } = table.create(#rigParts, CFrame.identity)
	for i, rigPart in rigParts do
		parts[i] = rigPart.Part
	end

	local current = ChaserRig.newPose()
	local jointCFrames: { CFrame } = table.create(#JOINTS, CFrame.identity)
	local effects: { ParticleEmitter | Trail | PointLight } = {}
	if withEffects then
		for _, rigPart in rigParts do
			local name = JOINTS[rigPart.Joint].Name
			if name == "Chest" and #effects == 0 then
				effects = makeEffects(rigPart.Part, scale)
			end
		end
		for _, part in parts do
			if part.Name == "HeadGlow" and part.Size.X < 1.3 * scale then
				table.insert(effects, makeEyeTrail(part, scale))
			end
		end
	end
	model.Parent = container

	local highlight: Highlight? = nil
	local rig = {} :: ChaserRig
	rig.Model = model

	function rig.Step(root: CFrame, target: Pose, rate: number, dt: number)
		local alpha = 1 - math.exp(-rate * math.min(dt, 0.1))
		current.Height += (target.Height - current.Height) * alpha
		current.Lean += (target.Lean - current.Lean) * alpha
		current.Bank += (target.Bank - current.Bank) * alpha
		local base = root
			* CFrame.new(0, current.Height * scale, 0)
			* CFrame.Angles(0, 0, current.Bank)
		for i, joint in JOINTS do
			local angles = current.Angles[joint.Name]:Lerp(target.Angles[joint.Name], alpha)
			current.Angles[joint.Name] = angles
			local parentCf = base
			local offset = joint.Rest
			local parentName = joint.Parent
			if parentName then
				local parent = jointIndex[parentName]
				parentCf = jointCFrames[parent]
				offset -= JOINTS[parent].Rest
			end
			local pitch = angles.X + (if parentName then 0 else current.Lean)
			jointCFrames[i] = parentCf
				* CFrame.new(offset * scale)
				* CFrame.Angles(pitch, angles.Y, angles.Z)
		end
		for i, rigPart in rigParts do
			cframes[i] = jointCFrames[rigPart.Joint] * rigPart.Offset
		end
		world:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end

	function rig.GetJoint(name: JointName): CFrame
		return jointCFrames[jointIndex[name]]
	end

	function rig.GetHandCFrame(): CFrame
		local index = jointIndex.LowerArmR
		return jointCFrames[index] * CFrame.new((HAND_REST - JOINTS[index].Rest) * scale)
	end

	function rig.SetSilhouette(outline: Color3?)
		if outline then
			local hl = highlight
			if not hl then
				hl = Instance.new("Highlight")
				hl.FillColor = Color3.new(0, 0, 0)
				hl.FillTransparency = 0
				hl.DepthMode = Enum.HighlightDepthMode.Occluded
				hl.Parent = model
				highlight = hl
			end
			(hl :: Highlight).OutlineColor = outline
		elseif highlight then
			highlight:Destroy()
			highlight = nil
		end
	end

	function rig.SetEffectsEnabled(enabled: boolean)
		for _, effect in effects do
			effect.Enabled = enabled
		end
	end

	-- 0 = solid, 1 = invisible. Rounded so an unchanged fade writes no properties.
	local appliedFade = 0
	function rig.SetFade(fade: number)
		local rounded = math.round(math.clamp(fade, 0, 1) * 20) / 20
		if rounded == appliedFade then
			return
		end
		appliedFade = rounded
		for _, part in parts do
			part.LocalTransparencyModifier = rounded
		end
	end

	function rig.Destroy()
		model:Destroy()
	end

	return rig
end

return table.freeze(ChaserRig)
