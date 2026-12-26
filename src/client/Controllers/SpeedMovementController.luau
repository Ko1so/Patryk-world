--!strict

-- Lightweight Speed Run 4 character physics guard.
-- Note:
--   - Auto-Jump, Coyote Time, Jump Buffering & Ledge Step-Up Assist are owned exclusively by FlowParkourController.
--   - Unified Camera.FieldOfView (Speed + Flow + Turbo + Phonk Bass pulse) is owned exclusively by FeedbackController.
-- Keeping a single owner per system prevents competing RenderStepped FOV lerps and duplicate jump triggers.

local Players = game:GetService("Players")

local localPlayer = Players.LocalPlayer

local charConnections: { RBXScriptConnection } = {}
local globalConnections: { RBXScriptConnection } = {}

local function clearCharacterBinding()
	for _, conn in charConnections do
		conn:Disconnect()
	end
	table.clear(charConnections)
end

local function bindCharacter(character: Model)
	clearCharacterBinding()

	local hum = character:WaitForChild("Humanoid", 8)
	if not hum or not hum:IsA("Humanoid") then
		return
	end

	-- Enforce unified Roblox JumpHeight physics (UseJumpPower = false) on client spawn
	hum.UseJumpPower = false
	table.insert(
		charConnections,
		hum:GetPropertyChangedSignal("UseJumpPower"):Connect(function()
			if hum.UseJumpPower then
				hum.UseJumpPower = false
			end
		end)
	)
end

local SpeedMovementController = {
	Order = 73,
}

function SpeedMovementController.Init() end

function SpeedMovementController.Start()
	if localPlayer.Character then
		task.spawn(bindCharacter, localPlayer.Character)
	end

	table.insert(globalConnections, localPlayer.CharacterAdded:Connect(bindCharacter))
	table.insert(globalConnections, localPlayer.CharacterRemoving:Connect(clearCharacterBinding))
end

function SpeedMovementController.OnShutdown()
	clearCharacterBinding()
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)
end

return table.freeze(SpeedMovementController)
