--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

-- Refactored per docs/SPEEDRUN_WORLD_DESIGN.md:
-- Zero neon trim borders on terrain platforms, zero copy-pasted floating voxel islands,
-- zero ForceField overrides on Water/Acid/Lava/Void hazard floors.
-- Preserves crisp interactive lighting & subtle particles for pads, portals, coins & boxes only.

local initialized = false

local function addLight(parent: BasePart, color: Color3, brightness: number, range: number)
	if parent:FindFirstChildOfClass("PointLight") then
		return
	end
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Shadows = false
	light.Parent = parent
end

local function addSparkles(
	parent: BasePart,
	color: Color3,
	rate: number,
	speedMin: number,
	speedMax: number,
	sizeStart: number
)
	if parent:FindFirstChild("PolishParticles") then
		return
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "PolishParticles"
	emitter.Color = ColorSequence.new(color)
	emitter.Rate = rate
	emitter.Speed = NumberRange.new(speedMin, speedMax)
	emitter.Lifetime = NumberRange.new(0.55, 1.15)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(30, 30)
	emitter.LightEmission = 0.8
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, sizeStart),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = parent
end

local function polishInteractiveElements()
	local tags = Registry.CollectionTags

	for _, inst in CollectionService:GetTagged(tags.BouncePad) do
		local part = if inst:IsA("BasePart") then inst else inst:FindFirstChildWhichIsA("BasePart")
		if part then
			addLight(part, part.Color, 1.8, 18)
			addSparkles(part, part.Color, 10, 10, 18, 0.45)
		end
	end

	for _, inst in CollectionService:GetTagged(tags.SpeedPad) do
		local part = if inst:IsA("BasePart") then inst else inst:FindFirstChildWhichIsA("BasePart")
		if part then
			addLight(part, Color3.fromRGB(45, 225, 255), 1.6, 18)
			addSparkles(part, Color3.fromRGB(120, 240, 255), 8, 6, 12, 0.4)
		end
	end

	for _, inst in CollectionService:GetTagged(tags.Checkpoint) do
		local part = if inst:IsA("BasePart") then inst else inst:FindFirstChildWhichIsA("BasePart")
		if part then
			addLight(part, part.Color, 1.6, 20)
			addSparkles(part, part.Color, 6, 4, 8, 0.4)
		end
	end

	for _, tag in { tags.WorldPortal, tags.BossRushPortal } do
		for _, inst in CollectionService:GetTagged(tag) do
			local part = if inst:IsA("BasePart")
				then inst
				else inst:FindFirstChildWhichIsA("BasePart")
			if part then
				addLight(part, part.Color, 2.2, 26)
				addSparkles(part, part.Color, 16, 4, 9, 0.62)
				if not part:FindFirstChild("PortalSwirlEmitter") then
					local swirl = Instance.new("ParticleEmitter")
					swirl.Name = "PortalSwirlEmitter"
					swirl.Color = ColorSequence.new(part.Color, Color3.fromRGB(255, 255, 255))
					swirl.LightEmission = 1
					swirl.Rate = 18
					swirl.Speed = NumberRange.new(2, 6)
					swirl.Lifetime = NumberRange.new(0.7, 1.35)
					swirl.SpreadAngle = Vector2.new(180, 180)
					swirl.RotSpeed = NumberRange.new(-140, 140)
					swirl.Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.15),
						NumberSequenceKeypoint.new(0.45, 0.55),
						NumberSequenceKeypoint.new(1, 0),
					})
					swirl.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.8),
						NumberSequenceKeypoint.new(0.3, 0.15),
						NumberSequenceKeypoint.new(1, 1),
					})
					swirl.Parent = part
				end
			end
		end
	end

	-- Bubbling acid mist on World 3 Acid Waterfalls
	local worldsFolder = Workspace:FindFirstChild("Worlds")
	local world3 = if worldsFolder then worldsFolder:FindFirstChild("World3") else nil
	if world3 then
		for _, desc in world3:GetDescendants() do
			if
				desc:IsA("BasePart")
				and string.find(desc.Name, "AcidWaterfall_", 1, true)
				and not desc:FindFirstChild("AcidMistEmitter")
			then
				local mist = Instance.new("ParticleEmitter")
				mist.Name = "AcidMistEmitter"
				mist.Color =
					ColorSequence.new(Color3.fromRGB(110, 255, 82), Color3.fromRGB(195, 255, 165))
				mist.LightEmission = 0.85
				mist.Rate = 10
				mist.Speed = NumberRange.new(3, 8)
				mist.Lifetime = NumberRange.new(1.0, 2.1)
				mist.SpreadAngle = Vector2.new(85, 85)
				mist.Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.7),
					NumberSequenceKeypoint.new(1, 2.2),
				})
				mist.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.35),
					NumberSequenceKeypoint.new(1, 1),
				})
				mist.Parent = desc
			end
		end
	end

	for _, inst in CollectionService:GetTagged(tags.Coin) do
		local part = if inst:IsA("BasePart") then inst else inst:FindFirstChildWhichIsA("BasePart")
		if part then
			addSparkles(part, Color3.fromRGB(255, 228, 95), 3, 2, 4, 0.3)
		end
	end

	for _, inst in CollectionService:GetTagged(tags.ItemBox) do
		local part = if inst:IsA("BasePart") then inst else inst:FindFirstChildWhichIsA("BasePart")
		if part then
			addLight(part, Color3.fromRGB(255, 210, 65), 1.5, 16)
			addSparkles(part, Color3.fromRGB(255, 225, 110), 5, 3, 6, 0.38)
		end
	end
end

local function groundLobbyFoundation()
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby then
		return
	end
	if
		lobby:FindFirstChild("LobbyGroundedBase")
		or lobby:FindFirstChild("IslandBedrockStratum", true)
	then
		return
	end

	-- Grounded deep stone foundation under the Lobby plaza (no neon clutter!)
	local base = Instance.new("Part")
	base.Name = "LobbyGroundedBase"
	base.Size = Vector3.new(86, 36, 86)
	base.CFrame = CFrame.new(0, -22, 0)
	base.Color = Color3.fromRGB(72, 80, 94)
	base.Material = Enum.Material.Slate
	base.Anchored = true
	base.CanCollide = false
	base.CanQuery = false
	base.TopSurface = Enum.SurfaceType.Smooth
	base.BottomSurface = Enum.SurfaceType.Smooth
	base.Parent = lobby
end

local WorldVisualPolishService: Types.ModuleLifecycle = {
	Order = 26,
}

function WorldVisualPolishService.Init() end

function WorldVisualPolishService.Start()
	if initialized or workspace:FindFirstChild("World") then
		return
	end
	initialized = true

	polishInteractiveElements()
	groundLobbyFoundation()
end

return table.freeze(WorldVisualPolishService)
