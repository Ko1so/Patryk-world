--!strict
-- M12-12: Nightmare Hare animation states (pure helper): fills a ChaserRig pose for one frame.
-- ChaserRig.Step blends toward the result, so states may switch at any moment.

local PupupomppuTypes = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PupupomppuTypes") :: ModuleScript
)
local ChaserRig = require(script.Parent:WaitForChild("ChaserRig") :: ModuleScript)

type AIGuardAction = PupupomppuTypes.AIGuardAction

local rad = math.rad

local function set(
	pose: ChaserRig.Pose,
	name: ChaserRig.JointName,
	pitch: number,
	yaw: number?,
	roll: number?
)
	pose.Angles[name] = Vector3.new(rad(pitch), rad(yaw or 0), rad(roll or 0))
end

local function setLegs(pose: ChaserRig.Pose, thigh: number, shin: number, foot: number)
	set(pose, "ThighL", thigh)
	set(pose, "ThighR", thigh)
	set(pose, "ShinL", shin)
	set(pose, "ShinR", shin)
	set(pose, "FootL", foot)
	set(pose, "FootR", foot)
end

local function setEars(pose: ChaserRig.Pose, pitch: number, spread: number)
	set(pose, "EarL", pitch, 0, spread)
	set(pose, "EarR", pitch, 0, -spread)
end

-- Bounding gallop: both arms reach and slam together, legs kick half a cycle later
local function gallop(pose: ChaserRig.Pose, phase: number)
	local reach = math.sin(phase)
	local lag = math.sin(phase - 0.55)
	local kick = math.sin(phase + math.pi * 0.85)
	pose.Height = 0.5 + math.max(0, math.sin(phase + 0.6)) * 1.5
	pose.Lean = rad(-3 + reach * 9)
	pose.Bank = rad(math.sin(phase * 0.5) * 4)
	set(pose, "Pelvis", 0)
	set(pose, "Chest", 4 - reach * 11)
	set(pose, "Head", 6 - reach * 7, math.sin(phase * 0.5) * 7)
	set(pose, "Jaw", -14 - math.abs(lag) * 16)
	setEars(pose, 46 + reach * 14, 8)
	set(pose, "UpperArmL", 18 + reach * 52, 0, -6)
	set(pose, "UpperArmR", 18 + lag * 52, 0, 6)
	set(pose, "LowerArmL", 14 - math.min(0, reach) * 48)
	set(pose, "LowerArmR", 14 - math.min(0, lag) * 48)
	set(pose, "ThighL", kick * 42)
	set(pose, "ThighR", math.sin(phase + math.pi * 0.85 - 0.4) * 42)
	set(pose, "ShinL", -12 - math.max(0, kick) * 38)
	set(pose, "ShinR", -12 - math.max(0, kick) * 38)
	set(pose, "FootL", kick * 26)
	set(pose, "FootR", kick * 26)
end

local ChaserPoses = {}

-- stateTime: seconds since this action started. captureAlpha: 0..1 through the grab.
function ChaserPoses.Fill(
	pose: ChaserRig.Pose,
	action: AIGuardAction,
	phase: number,
	stateTime: number,
	captureAlpha: number
)
	if action == "Emerge" then
		-- Claws first out of the rift, then a long roar at the sky
		local rise = math.clamp(stateTime / 0.55, 0, 1)
		local shake = math.sin(stateTime * 46) * 5 * rise
		pose.Height = -15 * (1 - rise) ^ 2
		pose.Lean = rad(26 * rise)
		pose.Bank = 0
		set(pose, "Chest", 24)
		set(pose, "Head", 22, shake)
		set(pose, "Jaw", -58)
		setEars(pose, 34, 20)
		set(pose, "UpperArmL", 150 - rise * 95, 0, -48)
		set(pose, "UpperArmR", 150 - rise * 95, 0, 48)
		set(pose, "LowerArmL", 30)
		set(pose, "LowerArmR", 30)
		setLegs(pose, -24, -4, 0)
	elseif action == "Windup" then
		-- Rears up with both arms overhead: the player's cue to dash
		pose.Height = 1.2
		pose.Lean = rad(38)
		pose.Bank = 0
		set(pose, "Chest", 20)
		set(pose, "Head", -30)
		set(pose, "Jaw", -52)
		setEars(pose, 20, 26)
		set(pose, "UpperArmL", 118, 0, -34)
		set(pose, "UpperArmR", 118, 0, 34)
		set(pose, "LowerArmL", 38)
		set(pose, "LowerArmR", 38)
		setLegs(pose, -34, -6, 2)
	elseif action == "Swing" then
		pose.Height = 0
		pose.Lean = rad(-16)
		pose.Bank = 0
		set(pose, "Chest", -12)
		set(pose, "Head", 24)
		set(pose, "Jaw", -44)
		setEars(pose, 62, 6)
		set(pose, "UpperArmL", 58, 0, 22)
		set(pose, "UpperArmR", 58, 0, -22)
		set(pose, "LowerArmL", 6)
		set(pose, "LowerArmR", 6)
		setLegs(pose, 22, -10, 4)
	elseif action == "Stunned" then
		-- Slumped and dizzy
		local sway = math.sin(stateTime * 5.5)
		pose.Height = -1.3
		pose.Lean = rad(-6)
		pose.Bank = rad(sway * 7)
		set(pose, "Chest", -10)
		set(pose, "Head", -26, sway * 26, math.cos(stateTime * 5.5) * 16)
		set(pose, "Jaw", -20)
		setEars(pose, -22, 34)
		set(pose, "UpperArmL", 24, 0, -26)
		set(pose, "UpperArmR", 24, 0, 26)
		set(pose, "LowerArmL", 26)
		set(pose, "LowerArmR", 26)
		setLegs(pose, 26, -36, 18)
	elseif action == "Grab" then
		-- Snatch (0..0.2), lift to the face and roar (0.2..0.68), bite (0.68+)
		local lift = math.clamp((captureAlpha - 0.08) / 0.3, 0, 1)
		lift = lift * lift * (3 - 2 * lift)
		local bite = captureAlpha >= 0.68
		local tremble = math.sin(stateTime * 42) * 3 * lift
		pose.Height = 0.6 * lift
		pose.Lean = rad(34 * lift)
		pose.Bank = 0
		set(pose, "Chest", 10)
		set(pose, "Head", if bite then -46 else -14 + tremble)
		set(pose, "Jaw", if bite then 4 else -22 - 44 * lift)
		setEars(pose, if bite then 60 else 24, 22)
		set(pose, "UpperArmL", 40, 0, -50)
		set(pose, "LowerArmL", 44)
		set(pose, "UpperArmR", 46 - 20 * lift, 0, 6 - 38 * lift)
		set(pose, "LowerArmR", 10 + 26 * lift, 0, -20 * lift)
		setLegs(pose, -30, -6, 2)
	else
		gallop(pose, phase)
		if action == "Jump" then
			pose.Height += 1.6
			pose.Lean += rad(14)
		elseif action == "Slide" then
			pose.Height = -1.8
			pose.Lean = rad(-10)
		elseif action == "WallRunLeft" then
			pose.Bank = rad(-30)
		elseif action == "WallRunRight" then
			pose.Bank = rad(30)
		end
	end
end

return table.freeze(ChaserPoses)
