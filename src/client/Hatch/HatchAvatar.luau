--!strict
-- M18: copies the player's character for a show: his own body, clothes and accessories as plain parts without joints,
-- and a ModelDef that tells the puppet where every part turns. HatchActor then moves it like any other model, so it does
-- not matter whether the rig in the game has Motor6Ds or AnimationConstraints, and nothing of the character itself is
-- touched. nil when the character cannot be copied: the show then uses w_dummy.

local Players = game:GetService("Players")

local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))

type ModelDef = HatchTypes.ModelDef
type MeshDef = HatchTypes.MeshDef
type PartDef = HatchTypes.PartDef

export type Avatar = { Model: Model, Parts: { BasePart }, Def: ModelDef }

-- As tall as w_dummy: the shows are framed for this height
local HEIGHT = 5.2
-- Wider than this, arms included, he would cover the egg: then he stays a little smaller
local MAX_WIDTH = 6
local MIN_SCALE, MAX_SCALE = 0.15, 3.5
local MAX_ACCESSORIES = 24

-- Part, its parent and the attachment both share
local JOINTS: { { Part: string, Parent: string, Attachment: string } } = {
	{ Part = "UpperTorso", Parent = "LowerTorso", Attachment = "WaistRigAttachment" },
	{ Part = "Head", Parent = "UpperTorso", Attachment = "NeckRigAttachment" },
	{ Part = "LeftUpperArm", Parent = "UpperTorso", Attachment = "LeftShoulderRigAttachment" },
	{ Part = "LeftLowerArm", Parent = "LeftUpperArm", Attachment = "LeftElbowRigAttachment" },
	{ Part = "LeftHand", Parent = "LeftLowerArm", Attachment = "LeftWristRigAttachment" },
	{ Part = "RightUpperArm", Parent = "UpperTorso", Attachment = "RightShoulderRigAttachment" },
	{ Part = "RightLowerArm", Parent = "RightUpperArm", Attachment = "RightElbowRigAttachment" },
	{ Part = "RightHand", Parent = "RightLowerArm", Attachment = "RightWristRigAttachment" },
	{ Part = "LeftUpperLeg", Parent = "LowerTorso", Attachment = "LeftHipRigAttachment" },
	{ Part = "LeftLowerLeg", Parent = "LeftUpperLeg", Attachment = "LeftKneeRigAttachment" },
	{ Part = "LeftFoot", Parent = "LeftLowerLeg", Attachment = "LeftAnkleRigAttachment" },
	{ Part = "RightUpperLeg", Parent = "LowerTorso", Attachment = "RightHipRigAttachment" },
	{ Part = "RightLowerLeg", Parent = "RightUpperLeg", Attachment = "RightKneeRigAttachment" },
	{ Part = "RightFoot", Parent = "RightLowerLeg", Attachment = "RightAnkleRigAttachment" },
}

-- The six parts of an R6 body play the R15 parts that start at the same joint; elbows and knees stay straight.
-- `At` is the joint in the torso's space.
local R6: { { Own: string, Part: string, At: Vector3, Rest: Vector3 } } = {
	{ Own = "Head", Part = "Head", At = Vector3.new(0, 1, 0), Rest = Vector3.new(0, 1.5, 0) },
	{
		Own = "Left Arm",
		Part = "LeftUpperArm",
		At = Vector3.new(-1.25, 0.6, 0),
		Rest = Vector3.new(-1.5, 0, 0),
	},
	{
		Own = "Right Arm",
		Part = "RightUpperArm",
		At = Vector3.new(1.25, 0.6, 0),
		Rest = Vector3.new(1.5, 0, 0),
	},
	{
		Own = "Left Leg",
		Part = "LeftUpperLeg",
		At = Vector3.new(-0.5, -1, 0),
		Rest = Vector3.new(-0.5, -2, 0),
	},
	{
		Own = "Right Leg",
		Part = "RightUpperLeg",
		At = Vector3.new(0.5, -1, 0),
		Rest = Vector3.new(0.5, -2, 0),
	},
}

-- What stays in the copy; everything else (scripts, sounds, name tags, tools, forces, joints) goes
local KEPT = {
	"BasePart",
	"Humanoid",
	"Clothing",
	"ShirtGraphic",
	"BodyColors",
	"CharacterMesh",
	"Accoutrement",
	"DataModelMesh",
	"Decal",
	"SurfaceAppearance",
	"WrapTarget",
	"WrapLayer",
	"WrapDeformer",
	"FaceControls",
	"Bone",
	"Attachment",
	"HumanoidDescription",
}

local HatchAvatar = {}

local function isKept(item: Instance): boolean
	for _, className in KEPT do
		if item:IsA(className) then
			return true
		end
	end
	return false
end

local function copyOf(character: Model): Model?
	local wasArchivable = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = wasArchivable
	return copy :: Model?
end

-- The body part an accessory is fixed to. Roblox uses a RigidConstraint today, older characters have a weld
local function findHolder(copy: Model, handle: BasePart): BasePart?
	for _, joint in handle:GetDescendants() do
		local first: Instance?, second: Instance? = nil, nil
		if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then
			first, second = joint.Part0, joint.Part1
		elseif joint:IsA("RigidConstraint") then
			first = joint.Attachment0 and joint.Attachment0.Parent
			second = joint.Attachment1 and joint.Attachment1.Parent
		end
		local holder = if first == handle then second else first
		if holder and holder:IsA("BasePart") and holder.Parent == copy then
			return holder
		end
	end
	return nil
end

-- Where every accessory sits on the body part it is worn on
local function readAccessories(
	copy: Model
): { { Handle: BasePart, Holder: BasePart, Offset: CFrame } }
	local out = {}
	for _, item in copy:GetChildren() do
		local handle = if item:IsA("Accessory") then item:FindFirstChild("Handle") else nil
		if not handle or not handle:IsA("BasePart") or #out >= MAX_ACCESSORIES then
			continue
		end
		local holder = findHolder(copy, handle)
		if holder then
			table.insert(out, {
				Handle = handle,
				Holder = holder,
				Offset = holder.CFrame:ToObjectSpace(handle.CFrame),
			})
		end
	end
	return out
end

type Rest = {
	Parts: { [string]: PartDef },
	Places: { [BasePart]: CFrame },
	Names: { [BasePart]: string },
}

local function findAttachment(part: Instance?, name: string): Attachment?
	local found = part and part:FindFirstChild(name)
	return if found and found:IsA("Attachment") then found else nil
end

-- Builds the body standing straight, out of the attachments that both sides of a joint share
local function restR15(copy: Model): Rest?
	local root = copy:FindFirstChild("LowerTorso")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local rest: Rest = {
		Parts = { LowerTorso = { Joint = Vector3.zero } },
		Places = { [root] = CFrame.identity },
		Names = { [root] = "LowerTorso" },
	}
	for _, joint in JOINTS do
		local part, parent = copy:FindFirstChild(joint.Part), copy:FindFirstChild(joint.Parent)
		local own, other =
			findAttachment(part, joint.Attachment), findAttachment(parent, joint.Attachment)
		if
			not (
				part
				and part:IsA("BasePart")
				and parent
				and parent:IsA("BasePart")
				and own
				and other
			)
		then
			return nil
		end
		local place = rest.Places[parent] * other.CFrame * own.CFrame:Inverse()
		rest.Places[part] = place
		rest.Names[part] = joint.Part
		rest.Parts[joint.Part] = { Joint = (place * own.CFrame).Position, Parent = joint.Parent }
	end
	return rest
end

local function restR6(copy: Model): Rest?
	local torso = copy:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then
		return nil
	end
	local size = torso.Size / Vector3.new(2, 2, 1)
	-- One torso: hips and waist are the same part, so it bends at the hips
	local hip = Vector3.new(0, -1, 0) * size
	local rest: Rest = {
		Parts = {
			LowerTorso = { Joint = hip },
			UpperTorso = { Joint = hip, Parent = "LowerTorso" },
		},
		Places = { [torso] = CFrame.identity },
		Names = { [torso] = "UpperTorso" },
	}
	for _, limb in R6 do
		local part = copy:FindFirstChild(limb.Own)
		if part and part:IsA("BasePart") then
			rest.Places[part] = CFrame.new(limb.Rest * size)
			rest.Names[part] = limb.Part
			rest.Parts[limb.Part] = {
				Joint = limb.At * size,
				Parent = if string.find(limb.Part, "Leg") then "LowerTorso" else "UpperTorso",
			}
		end
	end
	return if rest.Parts.Head then rest else nil
end

local function strip(copy: Model)
	for _, item in copy:GetDescendants() do
		if item.Parent and not isKept(item) then
			item:Destroy()
		end
	end
	for _, item in copy:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanTouch = false
			item.CanQuery = false
			item.Massless = true
			-- The camera scripts hide the character of a player in first person
			item.LocalTransparencyModifier = 0
		elseif item:IsA("Humanoid") then
			item.RequiresNeck = false
			item.BreakJointsOnDeath = false
			item.EvaluateStateMachine = false
			item.AutomaticScalingEnabled = false
			item.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			item.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
	end
end

local function build(character: Model): Avatar?
	local copy = copyOf(character)
	if not copy then
		return nil
	end
	copy.Name = "HatchActor"
	local isR6 = copy:FindFirstChild("Torso") ~= nil
	local function readRest(): Rest?
		return if isR6 then restR6(copy) else restR15(copy)
	end
	-- Lowest and highest point, and the width
	local function measure(rest: Rest): (number, number, number)
		local low, high, half = math.huge, -math.huge, 0
		for part, place in rest.Places do
			low = math.min(low, place.Y - part.Size.Y / 2)
			high = math.max(high, place.Y + part.Size.Y / 2)
			half = math.max(half, math.abs(place.X) + part.Size.X / 2)
		end
		return low, high, half * 2
	end
	local first = readRest()
	if not first then
		copy:Destroy()
		return nil
	end
	local accessories = readAccessories(copy)
	strip(copy)
	local low, high, wide = measure(first)
	local scale = math.clamp(
		math.min(HEIGHT / math.max(high - low, 0.1), MAX_WIDTH / math.max(wide, 0.1)),
		MIN_SCALE,
		MAX_SCALE
	)
	if math.abs(scale - 1) > 0.01 then
		copy:ScaleTo(copy:GetScale() * scale)
	else
		scale = 1
	end
	local rest = readRest()
	if not rest then
		copy:Destroy()
		return nil
	end
	low, high, wide = measure(rest)

	-- Feet on the ground, as in every other model
	local lift = Vector3.new(0, -low, 0)
	local def: ModelDef = {
		Name = "avatar",
		Size = Vector3.new(wide, high - low, 2 * scale),
		Center = Vector3.new(0, (high - low) / 2, 0),
		Parts = {},
		Meshes = {},
	}
	for name, part in rest.Parts do
		def.Parts[name] = { Joint = part.Joint + lift, Parent = part.Parent }
	end
	local parts: { BasePart } = {}
	local function add(part: BasePart, name: string, place: CFrame, kind: string)
		table.insert(parts, part)
		table.insert(
			def.Meshes,
			{
				Name = name,
				Part = name,
				Kind = kind,
				Color = part.Color,
				Size = part.Size,
				Offset = place.Position + lift,
				Turn = place.Rotation,
				Alpha = part.Transparency,
				-- Glowing clothes have to be darkened with the stage, like every other glow
				Unlit = part.Material == Enum.Material.Neon,
			} :: MeshDef
		)
	end
	for part, place in rest.Places do
		add(part, rest.Names[part], place, "skin")
	end
	for _, item in accessories do
		local place, name = rest.Places[item.Holder], rest.Names[item.Holder]
		if place and name and item.Handle:IsDescendantOf(copy) then
			local offset = item.Offset.Rotation + item.Offset.Position * scale
			add(item.Handle, name, place * offset, "extra")
		end
	end
	-- Everything that has no place in the pose would hang in the air
	for _, item in copy:GetDescendants() do
		if item:IsA("BasePart") and not table.find(parts, item) then
			item:Destroy()
		end
	end
	return { Model = copy, Parts = parts, Def = def }
end

function HatchAvatar.Copy(): Avatar?
	local character = Players.LocalPlayer.Character
	if not character then
		return nil
	end
	local ok, made = pcall(build, character)
	if not ok then
		warn(`[Hatch] the character cannot be copied: {made}`)
		return nil
	end
	return made
end

return table.freeze(HatchAvatar)
