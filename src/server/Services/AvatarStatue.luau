--!strict
-- M19-05: turns a Roblox user into a still statue (champion podium, event sponsor avatar).
-- CreateHumanoidModelFromUserIdAsync returns loose parts: the joints put the head and the hair in
-- place only when the unanchored model enters a WorldModel or the Workspace. Anchoring before that
-- freezes the head hundreds of studs away, so every model is assembled first and checked after.

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local LOAD_ATTEMPTS = 3
local RETRY_SECONDS = 2
local ASSEMBLE_FRAMES = 10
-- Studs from the torso in an unscaled avatar. Big wings reach about 8.
local MAX_HEAD_DISTANCE = 4
local MAX_ACCESSORY_DISTANCE = 14

local AvatarStatue = {}

local workshop: WorldModel? = nil

local function getWorkshop(): WorldModel
	local current = workshop
	if current and current.Parent then
		return current
	end
	local created = Instance.new("WorldModel")
	created.Name = "AvatarStatueWorkshop"
	created.Parent = ServerStorage
	workshop = created
	return created
end

local function findPart(model: Model, name: string): BasePart?
	local part = model:FindFirstChild(name)
	return if part and part:IsA("BasePart") then part else nil
end

local function findTorso(model: Model): BasePart?
	return findPart(model, "UpperTorso") or findPart(model, "Torso")
end

function AvatarStatue.IsAssembled(model: Model): boolean
	local head, torso = findPart(model, "Head"), findTorso(model)
	if not head or not torso or not findPart(model, "HumanoidRootPart") then
		return false
	end
	local reach = MAX_HEAD_DISTANCE * model:GetScale()
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and (part.Position - torso.Position).Magnitude > reach then
			return false
		end
	end
	return true
end

local function loadModel(userId: number): Model?
	for attempt = 1, LOAD_ATTEMPTS do
		local ok, model = pcall(function()
			return Players:CreateHumanoidModelFromUserIdAsync(userId)
		end)
		if ok and model then
			return model
		end
		if attempt < LOAD_ATTEMPTS then
			task.wait(RETRY_SECONDS * attempt)
		end
	end
	-- Roblox's avatar service is down: copy the character when the player is here
	local player = Players:GetPlayerByUserId(userId)
	local character = if player then player.Character else nil
	if not character then
		return nil
	end
	local wasArchivable = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = wasArchivable
	return copy
end

local function removeExtras(model: Model)
	for _, item in model:GetDescendants() do
		if
			item:IsA("LuaSourceContainer")
			or item:IsA("ForceField")
			or item:IsA("BackpackItem")
			or item:IsA("LayerCollector")
			or item:IsA("ProximityPrompt")
			or item:IsA("Sound")
		then
			item:Destroy()
		end
	end
end

local function freeze(model: Model, torso: BasePart)
	for _, accessory in model:GetChildren() do
		local handle = if accessory:IsA("Accoutrement")
			then accessory:FindFirstChildWhichIsA("BasePart")
			else nil
		if
			handle
			and (handle.Position - torso.Position).Magnitude
				> MAX_ACCESSORY_DISTANCE * model:GetScale()
		then
			accessory:Destroy()
		end
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanTouch = false
			item.CanQuery = false
		elseif item:IsA("Humanoid") then
			item.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			item.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			item.EvaluateStateMachine = false
		end
	end
end

-- Yields. Returns an anchored, unparented model, or nil when no whole avatar could be made.
function AvatarStatue.Create(userId: number): Model?
	local model = loadModel(userId)
	if not model then
		return nil
	end
	removeExtras(model)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = false
		end
	end
	model.Parent = getWorkshop()
	local frames = 0
	while not AvatarStatue.IsAssembled(model) and frames < ASSEMBLE_FRAMES do
		task.wait()
		frames += 1
	end
	local torso = findTorso(model)
	if not torso or not AvatarStatue.IsAssembled(model) then
		warn(string.format("[AvatarStatue] The avatar of %d did not come together", userId))
		model:Destroy()
		return nil
	end
	freeze(model, torso)
	model.Parent = nil
	return model
end

-- Puts the soles of a statue on `top` (centre of the surface) looking along its LookVector.
function AvatarStatue.StandOn(model: Model, top: CFrame, scale: number)
	local root = findPart(model, "HumanoidRootPart")
	if not root then
		return
	end
	model:ScaleTo(scale)
	local lowest = 0
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			local offset = root.CFrame:ToObjectSpace(part.CFrame)
			local half = part.Size / 2
			local reach = math.abs(offset.RightVector.Y) * half.X
				+ math.abs(offset.UpVector.Y) * half.Y
				+ math.abs(offset.LookVector.Y) * half.Z
			lowest = math.min(lowest, offset.Position.Y - reach)
		end
	end
	local target = top * CFrame.new(0, -lowest, 0)
	model:PivotTo(target * root.CFrame:ToObjectSpace(model:GetPivot()))
end

return table.freeze(AvatarStatue)
