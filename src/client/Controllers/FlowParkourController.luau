--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)

local AUTO_JUMP_MIN_INTERVAL = 0.22
local LEDGE_ASSIST_COOLDOWN = 0.28
local LEDGE_PROBE_DISTANCE = 2.4

local localPlayer = Players.LocalPlayer

local connections: { RBXScriptConnection } = {}
local currentRoot: BasePart? = nil
local currentHum: Humanoid? = nil

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local lastGroundedAt = 0
local lastJumpFiredAt = 0
local jumpBufferedUntil = 0
local jumpedSinceGrounded = false
local wasGrounded = false
local lastLedgeAssistAt = 0

-- Minimal non-intrusive Flow meter UI (bottom-left)
local meterGui: ScreenGui? = nil
local meterFrame: Frame? = nil
local meterFill: Frame? = nil
local meterLabel: TextLabel? = nil

local function buildFlowMeter()
	if meterGui then
		return
	end

	local pg = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "PatrykFlowMeter"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 8
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = pg
	meterGui = gui

	local card = Instance.new("Frame")
	card.Name = "FlowCard"
	card.Position = UDim2.new(0, 14, 1, -64)
	card.Size = UDim2.fromOffset(148, 42)
	card.BackgroundColor3 = Color3.fromRGB(18, 24, 38)
	card.BackgroundTransparency = 0.18
	card.BorderSizePixel = 0
	card.Visible = false
	card.Parent = gui
	meterFrame = card

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(65, 235, 255)
	stroke.Thickness = 2
	stroke.Parent = card

	local lbl = Instance.new("TextLabel")
	lbl.Name = "FlowText"
	lbl.Size = UDim2.new(1, -12, 0, 20)
	lbl.Position = UDim2.fromOffset(6, 3)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.Text = "FLOW x1.00"
	lbl.TextColor3 = Color3.fromRGB(95, 245, 255)
	lbl.TextSize = 15
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = card
	meterLabel = lbl

	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.new(1, -12, 0, 10)
	barBg.Position = UDim2.fromOffset(6, 26)
	barBg.BackgroundColor3 = Color3.fromRGB(10, 14, 24)
	barBg.BorderSizePixel = 0
	barBg.Parent = card

	local bgCorner = Instance.new("UICorner")
	bgCorner.CornerRadius = UDim.new(0, 5)
	bgCorner.Parent = barBg

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(65, 235, 255)
	fill.BorderSizePixel = 0
	fill.Parent = barBg
	meterFill = fill

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 5)
	fillCorner.Parent = fill
end

-- ParkourEngine owns movement and camera whenever the World track exists (single owner, M12-13)
local function isParkourEngineActive(): boolean
	return workspace:FindFirstChild("World") ~= nil
end

local function performCrispJump(hum: Humanoid, root: BasePart)
	local now = os.clock()
	if now - lastJumpFiredAt < AUTO_JUMP_MIN_INTERVAL then
		return
	end
	lastJumpFiredAt = now
	jumpedSinceGrounded = true
	jumpBufferedUntil = 0

	local jumpHeight = math.max(4, hum.JumpHeight)
	local upSpeed = math.sqrt(2 * workspace.Gravity * jumpHeight)

	hum:ChangeState(Enum.HumanoidStateType.Jumping)
	local vel = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(vel.X, math.max(vel.Y, upSpeed), vel.Z)
end

local function tryLedgeStepUpAssist(root: BasePart, hum: Humanoid)
	local now = os.clock()
	if now - lastLedgeAssistAt < LEDGE_ASSIST_COOLDOWN then
		return
	end

	local vel = root.AssemblyLinearVelocity
	local horiz = Vector3.new(vel.X, 0, vel.Z)
	if horiz.Magnitude < 14 or vel.Y > 8 then
		return
	end

	local dir = horiz.Unit
	-- Probe shin level (hits front face of platform ledge)
	local shinOrigin = root.Position + Vector3.new(0, -1.8, 0)
	local shinHit = workspace:Raycast(shinOrigin, dir * LEDGE_PROBE_DISTANCE, rayParams)
	if not shinHit or not shinHit.Instance or not shinHit.Instance.CanCollide then
		return
	end

	-- Confirm chest level is clear (meaning it's a low step-up ledge, not a tall wall)
	local chestOrigin = root.Position + Vector3.new(0, 0.9, 0)
	local chestHit = workspace:Raycast(chestOrigin, dir * (LEDGE_PROBE_DISTANCE + 0.6), rayParams)
	if chestHit then
		return
	end

	-- Confirm ledge top is within Config.LedgeAssistMaxHeight above feet
	local hitPart = shinHit.Instance
	if hitPart:IsA("BasePart") then
		local topY = hitPart.Position.Y + hitPart.Size.Y * 0.5
		local feetY = root.Position.Y - 2.8
		local heightDiff = topY - feetY
		if heightDiff > 0.2 and heightDiff <= Config.LedgeAssistMaxHeight then
			lastLedgeAssistAt = now
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
			root.AssemblyLinearVelocity = Vector3.new(vel.X, math.max(vel.Y, 26), vel.Z)
		end
	end
end

local function bindCharacter(character: Model)
	currentRoot = nil
	currentHum = nil
	wasGrounded = false
	jumpedSinceGrounded = false
	jumpBufferedUntil = 0

	local root = character:WaitForChild("HumanoidRootPart", 5)
	local hum = character:WaitForChild("Humanoid", 5)
	if not root or not root:IsA("BasePart") or not hum or not hum:IsA("Humanoid") then
		return
	end

	currentRoot = root
	currentHum = hum
	rayParams.FilterDescendantsInstances = { character }
end

local function updateFlowMeterUi()
	local card = meterFrame
	if not card then
		return
	end

	local state = localPlayer:GetAttribute("GameState")
	local rawMom = localPlayer:GetAttribute("FlowMomentum")
	local rawMult = localPlayer:GetAttribute("FlowMultiplier")
	local mom = if typeof(rawMom) == "number" then math.clamp(rawMom, 0, 1) else 0
	local mult = if typeof(rawMult) == "number" then rawMult else 1

	local show = state ~= "Lobby" and mom > 0.08
	card.Visible = show
	if not show then
		return
	end

	if meterFill then
		meterFill.Size = UDim2.fromScale(mom, 1)
		meterFill.BackgroundColor3 = if mom >= 0.85
			then Color3.fromRGB(255, 210, 55)
			else Color3.fromRGB(65, 235, 255)
	end
	if meterLabel then
		meterLabel.Text = string.format("FLOW x%.2f", mult)
		meterLabel.TextColor3 = if mom >= 0.85
			then Color3.fromRGB(255, 224, 90)
			else Color3.fromRGB(95, 245, 255)
	end
end

local function onRenderStepped(_dt: number)
	updateFlowMeterUi()
	if isParkourEngineActive() then
		return
	end

	local root = currentRoot
	local hum = currentHum
	if not root or not root.Parent or not hum or not hum.Parent then
		return
	end

	local now = os.clock()
	local onGround = hum.FloorMaterial ~= Enum.Material.Air

	if onGround then
		lastGroundedAt = now
		if not wasGrounded then
			jumpedSinceGrounded = false
		end

		-- Speed Run 4 Auto-Jump (holding Space) OR Jump Buffering right before landing
		local holdingSpace = UserInputService:IsKeyDown(Enum.KeyCode.Space)
			and not UserInputService:GetFocusedTextBox()
		local buffered = now <= jumpBufferedUntil

		if buffered or (holdingSpace and hum.MoveDirection.Magnitude > 0.1) then
			performCrispJump(hum, root)
		end
	else
		-- Airborne ledge step-up assist when sprinting across gaps
		tryLedgeStepUpAssist(root, hum)
	end

	wasGrounded = onGround
end

local function onJumpRequest()
	if isParkourEngineActive() then
		return
	end
	local root = currentRoot
	local hum = currentHum
	if not root or not root.Parent or not hum or not hum.Parent then
		return
	end

	local now = os.clock()
	local onGround = hum.FloorMaterial ~= Enum.Material.Air

	if onGround then
		jumpedSinceGrounded = true
		lastJumpFiredAt = now
		return
	end

	-- Coyote Time: allow full jump briefly after running off a ledge!
	if not jumpedSinceGrounded and (now - lastGroundedAt) <= Config.CoyoteTimeSeconds then
		performCrispJump(hum, root)
		return
	end

	-- Jump Buffering: queue jump so it fires the instant feet touch the next platform!
	jumpBufferedUntil = now + Config.JumpBufferSeconds
end

local FlowParkourController = {
	Order = 68,
}

function FlowParkourController.Init()
	buildFlowMeter()
end

function FlowParkourController.Start()
	if localPlayer.Character then
		task.spawn(bindCharacter, localPlayer.Character)
	end
	table.insert(connections, localPlayer.CharacterAdded:Connect(bindCharacter))
	table.insert(connections, UserInputService.JumpRequest:Connect(onJumpRequest))
	table.insert(connections, RunService.RenderStepped:Connect(onRenderStepped))
end

function FlowParkourController.Cleanup()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	if meterGui then
		meterGui:Destroy()
		meterGui = nil
	end
	currentRoot = nil
	currentHum = nil
end

return table.freeze(FlowParkourController)
