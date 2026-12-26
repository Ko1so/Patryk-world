--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

local WORLD_ID = "World1"
local BOSS_ID = "World1Dragon"
local DEFAULT_ORIGIN = Vector3.new(0, 63, 737.5)
local TRACK_WIDTH = 64

local initialized = false

local function createPart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	Shape: Enum.PartType?,
	Parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.Anchored = true
	part.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		part.Shape = props.Shape
	end
	part.Parent = props.Parent
	return part
end

local function addSign(
	parent: BasePart,
	title: string,
	subtitle: string,
	accentColor: Color3,
	studsOffset: Vector3
)
	local gui = Instance.new("BillboardGui")
	gui.Name = "SignGui"
	gui.Size = UDim2.fromScale(12, 3.2)
	gui.StudsOffset = studsOffset
	gui.AlwaysOnTop = false
	gui.MaxDistance = 100
	gui.Parent = parent

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(20, 22, 32)
	frame.BackgroundTransparency = 0.14
	frame.BorderSizePixel = 0
	frame.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 9)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = accentColor
	stroke.Thickness = 2
	stroke.Parent = frame

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(1, -10, 0.56, 0)
	titleLabel.Position = UDim2.fromOffset(5, 3)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.FredokaOne
	titleLabel.Text = title
	titleLabel.TextColor3 = accentColor
	titleLabel.TextScaled = true
	titleLabel.Parent = frame

	local subLabel = Instance.new("TextLabel")
	subLabel.Size = UDim2.new(1, -10, 0.36, 0)
	subLabel.Position = UDim2.new(0, 5, 0.58, 0)
	subLabel.BackgroundTransparency = 1
	subLabel.Font = Enum.Font.GothamBold
	subLabel.Text = subtitle
	subLabel.TextColor3 = Color3.fromRGB(235, 240, 250)
	subLabel.TextScaled = true
	subLabel.Parent = frame
end

-- Low open-sky edge stone lanterns along the boss runway (ZERO tall pillars or overhead ceiling beams!)
local function addLoopFrameDecor(parent: Instance, center: Vector3, prefix: string)
	local halfW = TRACK_WIDTH * 0.5 + 1.4
	for _, side in { -1, 1 } do
		createPart({
			Name = prefix .. (if side < 0 then "_BollardL" else "_BollardR"),
			Size = Vector3.new(2.4, 2.4, 2.4),
			CFrame = CFrame.new(center + Vector3.new(side * halfW, 1.2, 0)),
			Color = Color3.fromRGB(92, 98, 112),
			Material = Enum.Material.Cobblestone,
			Parent = parent,
		})
		local sconce = createPart({
			Name = prefix .. (if side < 0 then "_LanternL" else "_LanternR"),
			Size = Vector3.new(1.5, 1.4, 1.5),
			CFrame = CFrame.new(center + Vector3.new(side * halfW, 3.1, 0)),
			Color = Color3.fromRGB(255, 206, 105),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = parent,
		})
		sconce.CastShadow = false
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 208, 118)
		light.Brightness = 1.4
		light.Range = 38
		light.Shadows = false
		light.Parent = sconce
	end
end

local function buildWorld1BossTrack()
	local worldsFolder = Workspace:FindFirstChild("Worlds")
	if not worldsFolder then
		worldsFolder = Instance.new("Folder")
		worldsFolder.Name = "Worlds"
		worldsFolder.Parent = Workspace
	end

	local worldFolder = worldsFolder:FindFirstChild(WORLD_ID)
	if not worldFolder then
		worldFolder = Instance.new("Folder")
		worldFolder.Name = WORLD_ID
		worldFolder.Parent = worldsFolder
	end

	local bossTrackFolder = worldFolder:FindFirstChild("BossTrack")
	if not bossTrackFolder then
		bossTrackFolder = Instance.new("Folder")
		bossTrackFolder.Name = "BossTrack"
		bossTrackFolder.Parent = worldFolder
	end

	if bossTrackFolder:FindFirstChild("BossLoopStart") then
		return
	end

	local rawOrigin = worldFolder:GetAttribute("BossTrackOrigin")
	local O: Vector3 = if typeof(rawOrigin) == "Vector3" then rawOrigin else DEFAULT_ORIGIN

	local runwayFolder = Instance.new("Folder")
	runwayFolder.Name = "Runway"
	runwayFolder.Parent = bossTrackFolder

	local obstaclesFolder = Instance.new("Folder")
	obstaclesFolder.Name = "Obstacles"
	obstaclesFolder.Parent = bossTrackFolder

	-- Main continuous grounded dragon boss runway (spacious 64-stud wide x 960-stud long open-sky arena!)
	local totalLen = 960
	local floor = createPart({
		Name = "BossRunwayFloor",
		Size = Vector3.new(TRACK_WIDTH + 0.6, 2.2, totalLen),
		CFrame = CFrame.new(O + Vector3.new(0, -1.1, totalLen * 0.5)),
		Color = Color3.fromRGB(78, 178, 68),
		Material = Enum.Material.Grass,
		Parent = runwayFolder,
	})
	floor:SetAttribute("TrackWidth", TRACK_WIDTH)
	floor:SetAttribute("KapustochkaRainZone", true)
	-- Deep grounded cliff foundation plunging down into the turquoise water sea
	createPart({
		Name = "BossRunwayCliffUpper",
		Size = Vector3.new(TRACK_WIDTH - 0.2, 16, totalLen - 0.2),
		CFrame = CFrame.new(O + Vector3.new(0, -10.2, totalLen * 0.5)),
		Color = Color3.fromRGB(126, 86, 54),
		Material = Enum.Material.Slate,
		Parent = runwayFolder,
	})
	createPart({
		Name = "BossRunwayCliffBedrock",
		Size = Vector3.new(TRACK_WIDTH - 1.4, 28, totalLen - 0.6),
		CFrame = CFrame.new(O + Vector3.new(0, -32.2, totalLen * 0.5)),
		Color = Color3.fromRGB(76, 62, 50),
		Material = Enum.Material.Slate,
		Parent = runwayFolder,
	})

	-- Stone curb rails & subtle center lane guide
	local railX = TRACK_WIDTH * 0.5 + 0.6
	createPart({
		Name = "LeftLavaRail",
		Size = Vector3.new(1.2, 1.4, totalLen),
		CFrame = CFrame.new(O + Vector3.new(-railX, 0.7, totalLen * 0.5)),
		Color = Color3.fromRGB(132, 140, 150),
		Material = Enum.Material.Slate,
		Parent = runwayFolder,
	})
	createPart({
		Name = "RightLavaRail",
		Size = Vector3.new(1.2, 1.4, totalLen),
		CFrame = CFrame.new(O + Vector3.new(railX, 0.7, totalLen * 0.5)),
		Color = Color3.fromRGB(132, 140, 150),
		Material = Enum.Material.Slate,
		Parent = runwayFolder,
	})
	createPart({
		Name = "CenterGuideStripe",
		Size = Vector3.new(1.4, 0.14, totalLen),
		CFrame = CFrame.new(O + Vector3.new(0, 0.07, totalLen * 0.5)),
		Color = Color3.fromRGB(220, 198, 154),
		Material = Enum.Material.Sandstone,
		CanCollide = false,
		Parent = runwayFolder,
	})

	-- Clean open-sky low lantern bollards every 60 studs (zero pillars or ceiling beams!)
	for zOff = 12, 900, 60 do
		addLoopFrameDecor(
			runwayFolder,
			O + Vector3.new(0, 0, zOff),
			string.format("Bollard_%d", zOff)
		)
	end

	-- BossLoopStart anchor (Z_rel = 12)
	local loopStart = createPart({
		Name = "BossLoopStart",
		Size = Vector3.new(TRACK_WIDTH, 14, 4),
		CFrame = CFrame.new(O + Vector3.new(0, 7, 12)),
		Color = Color3.fromRGB(255, 150, 45),
		Material = Enum.Material.Neon,
		Transparency = 0.88,
		CanCollide = false,
		Parent = bossTrackFolder,
	})
	loopStart:SetAttribute("WorldId", WORLD_ID)
	loopStart:SetAttribute("BossId", BOSS_ID)
	loopStart:SetAttribute("TrackWidth", TRACK_WIDTH)
	CollectionService:AddTag(loopStart, Registry.CollectionTags.BossLoopStart)

	-- BossLoopEnd anchor (Z_rel = 900 — 3x longer epic chase before seamless loop!)
	local loopEnd = createPart({
		Name = "BossLoopEnd",
		Size = Vector3.new(TRACK_WIDTH, 16, 4),
		CFrame = CFrame.new(O + Vector3.new(0, 8, 900)),
		Color = Color3.fromRGB(255, 90, 45),
		Material = Enum.Material.Neon,
		Transparency = 0.88,
		CanCollide = false,
		Parent = bossTrackFolder,
	})
	loopEnd:SetAttribute("WorldId", WORLD_ID)
	loopEnd:SetAttribute("BossId", BOSS_ID)
	loopEnd:SetAttribute("TrackWidth", TRACK_WIDTH)
	CollectionService:AddTag(loopEnd, Registry.CollectionTags.BossLoopEnd)

	-- Spaced low jump hurdles, dodge cover blocks & 3 SpeedPads across the full 900-stud runway
	for idx, zHurdle in { 84, 240, 420, 600, 780 } do
		createPart({
			Name = string.format("JumpHurdle_%02d", idx),
			Size = Vector3.new(TRACK_WIDTH - 8, 2.6, 2.4),
			CFrame = CFrame.new(O + Vector3.new(0, 1.3, zHurdle)),
			Color = Color3.fromRGB(235, 90, 50),
			Material = Enum.Material.SmoothPlastic,
			Parent = obstaclesFolder,
		})
	end

	for idx, zSide in { 140, 340, 520, 700, 840 } do
		createPart({
			Name = string.format("DodgeCover_%02dL", idx),
			Size = Vector3.new(8, 5.5, 4.5),
			CFrame = CFrame.new(O + Vector3.new(-20, 2.75, zSide)),
			Color = Color3.fromRGB(85, 65, 92),
			Parent = obstaclesFolder,
		})
		createPart({
			Name = string.format("DodgeCover_%02dR", idx),
			Size = Vector3.new(8, 5.5, 4.5),
			CFrame = CFrame.new(O + Vector3.new(20, 2.75, zSide)),
			Color = Color3.fromRGB(85, 65, 92),
			Parent = obstaclesFolder,
		})
	end

	for idx, zCenter in { 290, 650 } do
		createPart({
			Name = string.format("DodgeCover_%02dCenter", idx),
			Size = Vector3.new(10, 6.0, 5),
			CFrame = CFrame.new(O + Vector3.new(0, 3.0, zCenter)),
			Color = Color3.fromRGB(95, 70, 98),
			Parent = obstaclesFolder,
		})
	end

	for idx, zSpeed in { 190, 470, 740 } do
		local bossSpeedPad = createPart({
			Name = string.format("BossTrackSpeedPad_%02d", idx),
			Size = Vector3.new(18, 0.35, 14),
			CFrame = CFrame.new(O + Vector3.new(0, 0.175, zSpeed)),
			Color = Color3.fromRGB(0, 225, 255),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = obstaclesFolder,
		})
		bossSpeedPad:SetAttribute("Multiplier", 1.38)
		bossSpeedPad:SetAttribute("Duration", 2.2)
		CollectionService:AddTag(bossSpeedPad, Registry.CollectionTags.SpeedPad)
	end

	-- Bonus coins spaced along the 900-stud boss straightaway
	local coinPositions = {
		Vector3.new(0, 4.5, 84),
		Vector3.new(0, 3.2, 160),
		Vector3.new(-10, 3.2, 290),
		Vector3.new(10, 3.2, 290),
		Vector3.new(0, 4.5, 420),
		Vector3.new(0, 3.2, 540),
		Vector3.new(-10, 3.2, 650),
		Vector3.new(10, 3.2, 650),
		Vector3.new(0, 4.5, 780),
	}
	for idx, relPos in coinPositions do
		local nodeId = string.format("W1Boss_Coin_%02d", idx)
		local coin = createPart({
			Name = nodeId,
			Size = Vector3.new(0.6, 2.4, 2.4),
			CFrame = CFrame.new(O + relPos) * CFrame.Angles(0, math.rad(90), 0),
			Color = Color3.fromRGB(255, 210, 45),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Shape = Enum.PartType.Cylinder,
			Parent = obstaclesFolder,
		})
		coin:SetAttribute("WorldId", WORLD_ID)
		coin:SetAttribute("NodeId", nodeId)
		coin:SetAttribute("Value", 15)
		CollectionService:AddTag(coin, Registry.CollectionTags.Coin)
	end

	-- Bonus Golden Kapustochka hovering past BossLoopEnd
	local bossCabbage = createPart({
		Name = "W1_Kapustochka_07",
		Size = Vector3.new(2.2, 2.0, 2.2),
		CFrame = CFrame.new(O + Vector3.new(0, 3.8, 916)),
		Color = Color3.fromRGB(255, 215, 55),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Shape = Enum.PartType.Ball,
		Parent = obstaclesFolder,
	})
	bossCabbage.CastShadow = false
	bossCabbage:SetAttribute("WorldId", WORLD_ID)
	bossCabbage:SetAttribute("NodeId", "W1_Kapustochka_07")
	bossCabbage:SetAttribute("IsGolden", true)
	bossCabbage:SetAttribute("Value", 3)
	CollectionService:AddTag(bossCabbage, "Kapustochka")

	-- Seamless World 2 Gate past BossLoopEnd (Z_rel = 936)
	local gatePos = O + Vector3.new(0, 0, 936)
	createPart({
		Name = "World2Gate_LeftPillar",
		Size = Vector3.new(3, 15, 3.5),
		CFrame = CFrame.new(gatePos + Vector3.new(-8, 7.5, 0)),
		Color = Color3.fromRGB(30, 38, 56),
		Parent = runwayFolder,
	})
	createPart({
		Name = "World2Gate_RightPillar",
		Size = Vector3.new(3, 15, 3.5),
		CFrame = CFrame.new(gatePos + Vector3.new(8, 7.5, 0)),
		Color = Color3.fromRGB(30, 38, 56),
		Parent = runwayFolder,
	})
	createPart({
		Name = "World2Gate_TopBeam",
		Size = Vector3.new(19, 2.8, 4),
		CFrame = CFrame.new(gatePos + Vector3.new(0, 16.4, 0)),
		Color = Color3.fromRGB(0, 230, 255),
		Material = Enum.Material.Neon,
		Parent = runwayFolder,
	})

	local world2Gate = createPart({
		Name = "World2Gate",
		Size = Vector3.new(13, 14, 3),
		CFrame = CFrame.new(gatePos + Vector3.new(0, 7, 0)),
		Color = Color3.fromRGB(0, 215, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.35,
		CanCollide = false,
		Parent = bossTrackFolder,
	})
	world2Gate:SetAttribute("TargetWorldId", "World2")
	CollectionService:AddTag(world2Gate, Registry.CollectionTags.WorldPortal)

	local w2Prompt = Instance.new("ProximityPrompt")
	w2Prompt.Name = "EnterWorld2Prompt"
	w2Prompt.ActionText = "Enter World 2"
	w2Prompt.ObjectText = "World 2: Cyber Neon Arena"
	w2Prompt.HoldDuration = 0
	w2Prompt.MaxActivationDistance = 14
	w2Prompt.RequiresLineOfSight = false
	w2Prompt.Parent = world2Gate

	addSign(
		world2Gate,
		"WORLD 2: CYBER NEON ARENA",
		"Seamless gate — unlocks as soon as the Dragon Boss falls!",
		Color3.fromRGB(0, 235, 255),
		Vector3.new(0, 11.5, 0)
	)

	-- Safety KillBrick below the boss track
	local killFloor = createPart({
		Name = "BossTrackKillBrick",
		Size = Vector3.new(120, 2, totalLen + 60),
		CFrame = CFrame.new(O + Vector3.new(0, -18, totalLen * 0.5)),
		Color = Color3.fromRGB(235, 65, 35),
		Material = Enum.Material.Neon,
		Transparency = 0.55,
		CanCollide = false,
		Parent = bossTrackFolder,
	})
	killFloor.CastShadow = false
	killFloor:SetAttribute("WorldId", WORLD_ID)
	CollectionService:AddTag(killFloor, Registry.CollectionTags.KillBrick)
end

local World1BossTrackBuilder: Types.ModuleLifecycle = {
	Order = 22,
}

function World1BossTrackBuilder.Init()
	if initialized or workspace:FindFirstChild("World") then
		return
	end
	initialized = true
	buildWorld1BossTrack()
end

return table.freeze(World1BossTrackBuilder)
