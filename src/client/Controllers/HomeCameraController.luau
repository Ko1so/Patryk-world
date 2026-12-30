--!strict
-- M19-06: when the server puts the player home (join, death, caught, extraction), the camera turns the
-- way the character looks: at the launch gate. Turning a character does not turn Roblox's camera.
-- A sudden jump into the lobby is what tells such a teleport apart from walking home.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LobbyLayoutConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("LobbyLayoutConfig") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)
local HudMode =
	require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("HudMode") :: ModuleScript)
local ChaserScareController =
	require(script.Parent:WaitForChild("ChaserScareController") :: ModuleScript)

local RENDER_STEP_NAME = "PupuHomeCamera"
local TELEPORT_STUDS = 40
-- Added for slow frames, so a hitch while running never counts as a teleport
local MAX_WALK_SPEED = 100
local LOBBY_MAX_Y = 40
local PITCH = math.rad(-15) -- Roblox's own angle for a new character
-- Roblox's camera resets itself once when a character spawns, so one frame is not enough
local HOLD_FRAMES = 3
local FOCUS_NEAR_STUDS = 12
local GIVE_UP_SECONDS = 2.5

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()
local lastRoot: BasePart? = nil
local lastPosition = Vector3.zero
local framesLeft = 0
local giveUpAt = 0

local function isInLobby(position: Vector3): boolean
	return position.Z > LobbyLayoutConfig.Gate.Z and position.Y < LOBBY_MAX_Y
end

local function step(dt: number)
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		lastRoot = nil
		framesLeft = 0
		return
	end
	local position = root.Position
	local wasTeleported = root ~= lastRoot
		or (position - lastPosition).Magnitude > TELEPORT_STUDS + MAX_WALK_SPEED * dt
	lastRoot = root
	lastPosition = position
	if wasTeleported then
		framesLeft = if isInLobby(position) then HOLD_FRAMES else 0
		giveUpAt = os.clock() + GIVE_UP_SECONDS
	end
	if framesLeft == 0 then
		return
	elseif os.clock() > giveUpAt then
		framesLeft = 0
		return
	end

	local camera = Workspace.CurrentCamera
	if
		not camera
		or camera.CameraType ~= Enum.CameraType.Custom
		or HudMode.Get() == "Launch"
		or ChaserScareController.IsCapturing()
	then
		return
	end
	local focus = camera.Focus.Position
	local toGate = (LobbyLayoutConfig.Gate - position) * Vector3.new(1, 0, 1)
	if (focus - position).Magnitude > FOCUS_NEAR_STUDS or toGate.Magnitude < 1 then
		return
	end
	framesLeft -= 1
	-- Roblox's camera script reads its angle back from camera.CFrame, so the player goes on from here
	camera.CFrame = CFrame.new(focus)
		* CFrame.fromOrientation(PITCH, math.atan2(-toGate.X, -toGate.Z), 0)
		* CFrame.new(0, 0, (camera.CFrame.Position - focus).Magnitude)
end

local HomeCameraController = {
	Order = 59,
}

function HomeCameraController.Start()
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 1, step)
	globalJanitor:Add(function()
		RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
	end)
end

function HomeCameraController.Cleanup()
	globalJanitor:Cleanup()
	lastRoot = nil
	framesLeft = 0
end

return table.freeze(HomeCameraController)
