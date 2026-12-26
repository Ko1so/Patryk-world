--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local COYOTE_TIME_SECONDS = 0.12
local JUMP_BUFFER_SECONDS = 0.12
local JUMP_REFIRE_DEBOUNCE = 0.12

local BASE_FOV = 70
local MAX_FOV_BONUS = 12
local MIN_FOV_SPEED = 20
local MAX_FOV_SPEED = 54
local FOV_SMOOTH_RATE = 8.5

local localPlayer = Players.LocalPlayer

local currentHumanoid: Humanoid? = nil
local currentRoot: BasePart? = nil
local charConnections: { RBXScriptConnection } = {}
local globalConnections: { RBXScriptConnection } = {}

local wasGrounded = true
local lastGroundedAt = 0
local jumpedSinceGrounded = false
local jumpBufferedUntil = 0
local lastJumpAt = 0
local isAlive = false

local function clearCharacterBinding()
	for _, conn in charConnections do
		conn:Disconnect()
	end
	table.clear(charConnections)
	currentHumanoid = nil
	currentRoot = nil
	isAlive = false
	wasGrounded = true
	jumpedSinceGrounded = false
	jumpBufferedUntil = 0
end

local function executeCrispJump(hum: Humanoid, root: BasePart)
	local now = os.clock()
	if (now - lastJumpAt) < JUMP_REFIRE_DEBOUNCE then
		return
	end

	lastJumpAt = now
	jumpedSinceGrounded = true
	jumpBufferedUntil = 0

	-- Enforce unified Roblox JumpHeight physics (UseJumpPower = false)
	hum.UseJumpPower = false
	local jumpHeight = math.max(4, hum.JumpHeight)
	local upSpeed = math.sqrt(2 * Workspace.Gravity * jumpHeight)
	local vel = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(vel.X, math.max(vel.Y, upSpeed), vel.Z)
	hum:ChangeState(Enum.HumanoidStateType.Jumping)
end

local function bindCharacter(character: Model)
	clearCharacterBinding()

	local hum = character:WaitForChild("Humanoid", 8)
	local root = character:WaitForChild("HumanoidRootPart", 8)
	if not hum or not hum:IsA("Humanoid") or not root or not root:IsA("BasePart") then
		return
	end

	currentHumanoid = hum
	currentRoot = root
	isAlive = hum.Health > 0
	wasGrounded = hum.FloorMaterial ~= Enum.Material.Air
	lastGroundedAt = os.clock()
	jumpedSinceGrounded = false
	jumpBufferedUntil = 0

	table.insert(
		charConnections,
		hum.Died:Connect(function()
			clearCharacterBinding()
		end)
	)
end

local function onJumpRequest()
	if not isAlive then
		return
	end
	local hum = currentHumanoid
	local root = currentRoot
	if not hum or not hum.Parent or not root or not root.Parent then
		return
	end

	local now = os.clock()
	local onGround = hum.FloorMaterial ~= Enum.Material.Air

	if onGround then
		jumpedSinceGrounded = true
		lastJumpAt = now
		return
	end

	-- Coyote Time: 0.12s grace jump right after running off a ledge
	if not jumpedSinceGrounded and (now - lastGroundedAt) <= COYOTE_TIME_SECONDS then
		executeCrispJump(hum, root)
		return
	end

	-- Jump Buffering: 0.12s pre-land jump input queue
	jumpBufferedUntil = now + JUMP_BUFFER_SECONDS
end

local function onRenderStepped(dt: number)
	local hum = currentHumanoid
	local root = currentRoot
	local camera = Workspace.CurrentCamera

	if not isAlive or not hum or not hum.Parent or not root or not root.Parent then
		if camera then
			local alpha = math.clamp(dt * FOV_SMOOTH_RATE, 0, 1)
			camera.FieldOfView += (BASE_FOV - camera.FieldOfView) * alpha
		end
		return
	end

	local now = os.clock()
	local onGround = hum.FloorMaterial ~= Enum.Material.Air

	if onGround then
		lastGroundedAt = now
		if not wasGrounded then
			jumpedSinceGrounded = false
			-- Fire buffered jump immediately on touchdown
			if now <= jumpBufferedUntil then
				executeCrispJump(hum, root)
			end
		end
	end
	wasGrounded = onGround

	-- Dynamic Speed Run 4 FOV kick scaled smoothly by horizontal velocity
	if camera then
		local vel = root.AssemblyLinearVelocity
		local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
		local speedRatio =
			math.clamp((horizSpeed - MIN_FOV_SPEED) / (MAX_FOV_SPEED - MIN_FOV_SPEED), 0, 1)
		local targetFov = BASE_FOV + speedRatio * MAX_FOV_BONUS
		local alpha = math.clamp(dt * FOV_SMOOTH_RATE, 0, 1)
		camera.FieldOfView += (targetFov - camera.FieldOfView) * alpha
	end
end

local SpeedMovementController = {
	Order = 72,
}

function SpeedMovementController.Init() end

function SpeedMovementController.Start()
	if localPlayer.Character then
		task.spawn(bindCharacter, localPlayer.Character)
	end

	table.insert(globalConnections, localPlayer.CharacterAdded:Connect(bindCharacter))
	table.insert(globalConnections, localPlayer.CharacterRemoving:Connect(clearCharacterBinding))
	table.insert(globalConnections, UserInputService.JumpRequest:Connect(onJumpRequest))
	table.insert(globalConnections, RunService.RenderStepped:Connect(onRenderStepped))
end

function SpeedMovementController.OnShutdown()
	clearCharacterBinding()
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)
end

return table.freeze(SpeedMovementController)
