--!strict
-- M12-12: Nightmare Hare chase tension and capture scene for the hunted player (Order = 58).
--   Hunt    : rear-view mirror, red screen edges, heartbeat and footfall shake that grow with proximity
--   Windup  : "DASH!" cue while the monster rears up (the strike can be dodged)
--   Escape  : shield break or tutorial save, thrown forward while the monster is stunned
--   Capture : camera swings in front of the monster, the world turns blood red and it becomes a black
--             silhouette, its jaws close over the screen, then the player is back home
-- Presentation only: the server already decided every outcome.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local AiFolder = ClientRoot:WaitForChild("AI")
local AIGuardRenderer = require(AiFolder:WaitForChild("AIGuardRenderer") :: ModuleScript)
local ChaserRig = require(AiFolder:WaitForChild("ChaserRig") :: ModuleScript)
local ChaserScareView =
	require(ClientRoot:WaitForChild("UI"):WaitForChild("ChaserScareView") :: ModuleScript)
local SettingsController = require(script.Parent:WaitForChild("SettingsController") :: ModuleScript)
local CameraEngine =
	require(ClientRoot:WaitForChild("ParkourEngine"):WaitForChild("CameraEngine") :: ModuleScript)

type Capture = {
	GuardId: number,
	StartedAt: number,
	Duration: number,
	Bitten: boolean,
	Released: boolean,
	Grade: ColorCorrectionEffect,
	Side: number,
	Yaw: number?,
}

local RENDER_STEP_NAME = "PupuChaserScare"
local MIRROR_DISTANCE = 110
local DANGER_DISTANCE = 75
local BITE_ALPHA = 0.68
local SILHOUETTE_ALPHA = 0.36
local CAPTURE_FACE_HEIGHT = 9
-- Below the monster's face
local CAUGHT_CUE_HEIGHT = 0.74
-- Safety net if the release attribute never arrives
local CAPTURE_TIMEOUT_EXTRA_SECONDS = 1.5
local HIDDEN_HUD_NAMES = {
	"PupuLobbyStats",
	"PupuToasts",
	"PupuFlowHud",
	"PupuHeistHud",
	"PupuFTUEHud",
	"TachyonParkourHud",
	"PupuRunActions",
	"PupuLobbyDock",
}

-- Camera angles around the monster's face, tried in order until none of the track is in the way
local CAPTURE_YAWS = { 0, 35, -35, 70, -70, 110, -110 }

local ALERT_RED = Color3.fromRGB(255, 62, 48)
local ESCAPE_GREEN = Color3.fromRGB(110, 255, 130)
local SHIELD_CYAN = Color3.fromRGB(110, 240, 255)
local RAGE_CUE_HEIGHT = 0.3

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()
local captureJanitor = Janitor.new()

local view: ChaserScareView.ChaserScareView? = nil
local mirrorRig: ChaserRig.ChaserRig? = nil
local mirrorScale = 0
local heartbeat: Sound? = nil
local boom: Sound? = nil

local capture: Capture? = nil
local danger = 0
local beatClock = 0
local cuedStrikeAt = 0

local function smoothstep(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

local function play(sound: Sound?, speed: number, volume: number)
	if sound and localPlayer:GetAttribute("SfxMuted") ~= true then
		sound.PlaybackSpeed = speed
		sound.Volume = volume
		sound.TimePosition = 0
		sound:Play()
	end
end

local function getRoot(): BasePart?
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

local function destroyMirrorRig()
	if mirrorRig then
		mirrorRig.Destroy()
		mirrorRig = nil
	end
end

local function hideHunt()
	danger = 0
	if view then
		view.SetMirror(false, CFrame.identity, 0, 0)
		view.SetDanger(0, 0)
	end
	destroyMirrorRig()
end

local function endCapture()
	local scene = capture
	if not scene then
		return
	end
	capture = nil
	captureJanitor:Cleanup()
	if view then
		view.SetCurtain(false)
	end
end

local function beginCapture(guardId: number, duration: number)
	endCapture()
	hideHunt()
	if view and not SettingsController.Get("ScaryScenes") then
		view.ShowCue("CAUGHT!", ALERT_RED, duration * 0.6, CAUGHT_CUE_HEIGHT)
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	-- Parented to the camera so the lighting controllers keep ownership of Lighting's effects
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "ChaserCaptureGrade"
	grade.Parent = camera
	captureJanitor:Add(grade)

	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui then
		for _, name in HIDDEN_HUD_NAMES do
			local gui = playerGui:FindFirstChild(name)
			if gui and gui:IsA("ScreenGui") and gui.Enabled then
				gui.Enabled = false
				captureJanitor:Add(function()
					gui.Enabled = true
				end)
			end
		end
	end

	capture = {
		GuardId = guardId,
		StartedAt = os.clock(),
		Duration = duration,
		Bitten = false,
		Released = false,
		Grade = grade,
		Side = if math.random() < 0.5 then -1 else 1,
		Yaw = nil,
	}
	CameraEngine.TriggerShake(2, 0.5)
	play(boom, 0.55, 0.8)
	if view then
		view.Flash(ALERT_RED, 0.7)
		view.SetCaptureBars(true)
		view.ShowCue("CAUGHT!", ALERT_RED, duration * 0.4, CAUGHT_CUE_HEIGHT)
	end
end

local function getCaptureShot(
	guard: AIGuardRenderer.RenderedGuard,
	side: number,
	yaw: number,
	push: number
): Vector3
	local size = guard.Scale
	local offset = Vector3.new(side * (9 - 5 * push), 3.5 + 5 * push, -(23 - 7 * push)) * size
	return (guard.Root * CFrame.Angles(0, yaw, 0) * CFrame.new(offset)).Position
end

-- Walls and pillars must not hide the monster: take the first clear angle, else the most open one
local function chooseCaptureYaw(guard: AIGuardRenderer.RenderedGuard, side: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignored: { Instance } = { guard.Rig.Model }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignored, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignored
	params.RespectCanCollide = true

	local face = guard.Root.Position + Vector3.new(0, CAPTURE_FACE_HEIGHT * guard.Scale, 0)
	local bestYaw = 0
	local bestOpenness = -1
	for _, degrees in CAPTURE_YAWS do
		local yaw = math.rad(degrees) * side
		local openness = 1
		for _, push in { 0, 0.5, 1 } do
			local toCamera = getCaptureShot(guard, side, yaw, push) - face
			local hit = Workspace:Spherecast(face, 1.5, toCamera, params)
			if hit then
				openness = math.min(openness, hit.Distance / toCamera.Magnitude)
			end
		end
		if openness >= 1 then
			return yaw
		elseif openness > bestOpenness then
			bestOpenness = openness
			bestYaw = yaw
		end
	end
	return bestYaw
end

local function stepCapture(scene: Capture)
	local now = os.clock()
	local elapsed = now - scene.StartedAt
	local released = localPlayer:GetAttribute("CapturedByGuard") == nil and elapsed > 0.3
	if released or elapsed > scene.Duration + CAPTURE_TIMEOUT_EXTRA_SECONDS then
		endCapture()
		return
	end

	local alpha = elapsed / scene.Duration
	local guard = AIGuardRenderer.GetGuard(scene.GuardId)
	local camera = Workspace.CurrentCamera
	if guard and camera then
		-- Low in front of the monster, pushing in toward the open jaws
		local push = smoothstep(alpha / BITE_ALPHA)
		local size = guard.Scale
		local face = guard.Rig.GetJoint("Head").Position
		local yaw = scene.Yaw or chooseCaptureYaw(guard, scene.Side)
		scene.Yaw = yaw
		local position = getCaptureShot(guard, scene.Side, yaw, push)
		local shot = CFrame.lookAt(position, face + Vector3.new(0, 0.5 * size, 0))
			* CFrame.Angles(0, 0, scene.Side * math.rad(9) * push)
		camera.CFrame = camera.CFrame:Lerp(shot, smoothstep(elapsed / 0.18))

		local inSilhouette = alpha >= SILHOUETTE_ALPHA and alpha < BITE_ALPHA + 0.05
		guard.Rig.SetSilhouette(if inSilhouette then ALERT_RED else nil)
	end

	local dread = smoothstep((alpha - 0.2) / 0.2)
	scene.Grade.Saturation = -dread
	scene.Grade.Contrast = 0.35 * dread
	scene.Grade.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 92, 92), dread)

	if not scene.Bitten and alpha >= BITE_ALPHA then
		scene.Bitten = true
		CameraEngine.TriggerShake(2.4, 0.6)
		play(boom, 0.8, 1)
		if view then
			view.SetCurtain(true)
			view.ShowCue("CHOMP!", ALERT_RED, 0.55)
		end
	end
end

local function stepHunt(dt: number)
	local root = getRoot()
	local currentView = view
	if not root or not currentView then
		return
	end
	local guard, distance = AIGuardRenderer.GetClosestHunter(localPlayer.UserId, root.Position)
	if not guard then
		if danger > 0 or mirrorRig then
			hideHunt()
		end
		return
	end

	local target = if guard.Action == "Stunned" or guard.Action == "Emerge"
		then 0
		else 1 - math.clamp((distance - 10) / DANGER_DISTANCE, 0, 1)
	danger += (target - danger) * (1 - math.exp(-6 * math.min(dt, 0.1)))

	-- Heartbeat: two quick thumps per cycle, faster as it closes in
	local lastBeat = beatClock
	beatClock += dt * (1.1 + 2.2 * danger)
	local cycle = beatClock % 1
	local firstThump = math.floor(beatClock) ~= math.floor(lastBeat)
	local secondThump = cycle >= 0.28 and (lastBeat % 1) < 0.28
	if danger > 0.12 and (firstThump or secondThump) then
		play(heartbeat, if firstThump then 0.5 else 0.42, 0.25 + 0.6 * danger)
		if danger > 0.55 and firstThump then
			CameraEngine.TriggerShake(0.2 + 0.35 * danger, 0.14)
		end
	end
	currentView.SetDanger(danger, math.exp(-5 * cycle))

	local showMirror = distance <= MIRROR_DISTANCE
	if showMirror then
		if not mirrorRig or mirrorScale ~= guard.Scale then
			destroyMirrorRig()
			mirrorScale = guard.Scale
			mirrorRig =
				ChaserRig.new(currentView.MirrorWorld, currentView.MirrorWorld, guard.Scale, false)
		end
		local rig = mirrorRig :: ChaserRig.ChaserRig
		rig.Step(guard.Root, guard.Pose, 15, dt)
		local eye = root.Position + Vector3.new(0, 6, 0)
		local focus = guard.CurrentPos + Vector3.new(0, 4 * guard.Scale, 0)
		-- Never closer than the whole head and shoulders fit
		local away = eye - focus
		if away.Magnitude < 24 and away.Magnitude > 0.1 then
			eye = focus + away.Unit * 24
		end
		currentView.SetMirror(true, CFrame.lookAt(eye, focus), distance, danger)
	else
		currentView.SetMirror(false, CFrame.identity, 0, 0)
	end

	if guard.Action == "Windup" and guard.ActionStartedAt ~= cuedStrikeAt then
		cuedStrikeAt = guard.ActionStartedAt
		currentView.ShowCue("DASH!", ALERT_RED, 0.55)
		CameraEngine.TriggerShake(0.7, 0.2)
	end
end

local function step(dt: number)
	local scene = capture
	if scene then
		stepCapture(scene)
	else
		stepHunt(dt)
	end
end

-- ParkourEngine applies the throw itself: it is the only owner of the runner's velocity
local function onEscape(text: string, color: Color3)
	CameraEngine.TriggerShake(1.5, 0.4)
	play(boom, 1.1, 0.6)
	CameraEngine.TriggerFovPunch(14, 0.6)
	if view then
		view.Flash(color, 0.4)
		view.ShowCue(text, color, 1.1)
	end
end

-- A gate was passed: the hares are faster from here on
local function onRage(level: number, cue: unknown)
	if not view or capture or typeof(cue) ~= "string" or cue == "" then
		return
	end
	view.ShowCue(cue, ALERT_RED, 1.6, RAGE_CUE_HEIGHT)
	view.Flash(ALERT_RED, math.clamp(0.12 + level * 0.06, 0, 0.4))
	play(boom, 0.7, 0.8)
	CameraEngine.TriggerShake(1 + level * 0.2, 0.4)
end

local function onCombatFeedback(payload: unknown)
	if typeof(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: unknown }
	if data.Kind == "MonsterCapture" then
		if typeof(data.GuardId) == "number" and typeof(data.Duration) == "number" then
			beginCapture(data.GuardId, math.clamp(data.Duration, 0.5, 6))
		end
	elseif data.Kind == "TutorialEscape" then
		onEscape("LUCKY ESCAPE! RUN!", ESCAPE_GREEN)
	elseif data.Kind == "ShieldBreak" and data.FromGuard == true then
		onEscape("SHIELD BROKEN! RUN!", SHIELD_CYAN)
	elseif data.Kind == "HareRage" and typeof(data.Level) == "number" then
		onRage(data.Level, data.Cue)
	end
end

local function makeSound(name: string): Sound
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = "rbxasset://sounds/impact_explosion_03.mp3"
	sound.Parent = SoundService
	globalJanitor:Add(sound)
	return sound
end

local ChaserScareController = {
	Order = 58,
}

function ChaserScareController.IsCapturing(): boolean
	return capture ~= nil
end

-- Big center-screen cue for other track systems. The chaser's own capture scene comes first.
function ChaserScareController.ShowCue(text: string, color: Color3, seconds: number)
	if view and not capture then
		view.ShowCue(text, color, seconds)
		view.Flash(color, 0.3)
	end
end

function ChaserScareController.Init()
	heartbeat = makeSound("PupuChaserHeartbeat")
	boom = makeSound("PupuChaserBoom")
end

function ChaserScareController.Start()
	view = ChaserScareView.new()
	local combatRemote = Remotes.WaitForEvent(Remotes.EventNames.CombatFeedback, 10)
	if combatRemote then
		globalJanitor:Add(combatRemote.OnClientEvent:Connect(onCombatFeedback))
	end
	globalJanitor:Add(localPlayer.CharacterRemoving:Connect(function()
		endCapture()
		hideHunt()
	end))
	-- After Roblox's camera scripts, before CameraEngine (+5) so its shake still applies on top
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 4, step)
	globalJanitor:Add(function()
		RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
	end)
end

function ChaserScareController.Cleanup()
	endCapture()
	hideHunt()
	globalJanitor:Cleanup()
	if view then
		view.Destroy()
		view = nil
	end
end

return table.freeze(ChaserScareController)
