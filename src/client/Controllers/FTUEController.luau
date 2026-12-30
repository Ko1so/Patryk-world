--!strict
-- [DEV 1] Guided 60-Second FTUE Client Controller (Order = 65, ModuleScript)
-- Renders:
--   1. Animated golden-cyan guide line from player feet -> active target. In the lobby it lies on
--      the paved paths (LobbyGuideRibbon); on the track it points straight at the next gate.
--      (Step 1: Golden Space Jump Pad -> Step 2: Bronze Gate 1,800m -> Step 3: EggIncubator_1!)
--   2. Floating high-visibility 3D Target Beacon BillboardGui above active objective
--   3. A slim objective line at the top of the lobby with the live distance. During the run the
--      gate bar (FlowParkourHudView) says where to go, so this one steps aside.
-- Offers and gifts hide themselves during the tutorial (LobbyDock HideInTutorial).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local UIFolder = script.Parent.Parent:WaitForChild("UI")
local HudMode = require(UIFolder:WaitForChild("HudMode") :: ModuleScript)
local LobbyGuideRibbon = require(UIFolder:WaitForChild("LobbyGuideRibbon") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(UIFolder:WaitForChild("UiKit") :: ModuleScript)

type FTUEStep = PupupomppuTypes.FTUEStep

-- `Goal` replaces the server's longer title: the pill must fit beside the level card on phones
type Look = { Icon: string, Accent: Color3, Goal: string? }

local TIP_SECONDS = 6
local GOAL_HEIGHT = 42
local GOAL_TOP = 12
local LOBBY_MAX_Y = 60
local LOOKS: { [string]: Look } = {
	LAUNCH = {
		Icon = "Rocket",
		Accent = Theme.Tones.Gold.Top,
		Goal = "1/3 Jump on the golden pad!",
	},
	ESCAPE = {
		Icon = "Flag",
		Accent = Theme.Tones.Orange.Top,
		Goal = "2/3 Run to the bronze gate!",
	},
	HATCH = {
		Icon = "Egg",
		Accent = Theme.Tones.Lime.Top,
		Goal = "3/3 Hatch your egg at home!",
	},
	COMPLETED = { Icon = "Star", Accent = Theme.Tones.Lime.Top },
}

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local screenGui: ScreenGui? = nil
local objectiveSlide: HudMode.Slide? = nil
local objective: UiKit.Pill? = nil
local objectiveTitle = ""
local shownDistance = -1

local beamFolder: Folder? = nil
local targetAnchorPart: Part? = nil
local targetRing: Part? = nil
local targetArrowParts: { { Part: Part, LocalOffset: CFrame } } = {}
local guideRibbon: LobbyGuideRibbon.Ribbon? = nil
local beaconGui: BillboardGui? = nil
local beaconLabel: TextLabel? = nil
local beaconDistLabel: TextLabel? = nil

local currentStep: FTUEStep = "NONE"
local currentTargetPos: Vector3? = nil
local tipHideGen = 0
local pulseClock = 0
local cachedRoot: BasePart? = nil
local initialized = false

local function bindCharacterRoot(character: Model?)
	cachedRoot = nil
	if not character then
		return
	end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		cachedRoot = hrp
		return
	end
	task.spawn(function()
		local waited = character:WaitForChild("HumanoidRootPart", 8)
		if localPlayer.Character == character and waited and waited:IsA("BasePart") then
			cachedRoot = waited
		end
	end)
end

local function isFTUEActiveNow(): boolean
	return currentStep == "LAUNCH" or currentStep == "ESCAPE" or currentStep == "HATCH"
end

local function buildUi()
	if screenGui then
		return
	end
	local pg = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuFTUEHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 16
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = pg
	screenGui = gui
	globalJanitor:Add(gui)

	local pill = UiKit.Pill(gui, GOAL_HEIGHT, LOOKS.LAUNCH.Accent, LOOKS.LAUNCH.Icon)
	local card = pill.Instance
	card.Name = "Objective"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 8, 0, GOAL_TOP)
	objective = pill
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local slide = HudMode.CreateSlide(card, UDim2.fromOffset(0, -100), function(mode)
		return mode == "Lobby"
	end, false)
	HudMode.ObserveScale(gui, function(newScale, screen)
		scale.Scale = newScale
		slide.SetHome(UDim2.new(HudMode.GetLobbyCenter(screen), 8, 0, GOAL_TOP * newScale))
	end)
	globalJanitor:Add(slide.Destroy)
	objectiveSlide = slide
end

local function showObjective(text: string, look: Look)
	objectiveTitle = text
	shownDistance = -1
	if objective and objectiveSlide then
		objective.Label.Text = text
		objective.Stroke.Color = look.Accent
		objective.SetIcon(look.Icon)
		objectiveSlide.SetWanted(true)
	end
end

local function makeMarkerPart(
	parent: Instance,
	name: string,
	size: Vector3,
	material: Enum.Material,
	color: Color3,
	shape: Enum.PartType?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = CFrame.new(0, -5000, 0)
	part.Color = color
	part.Material = material
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		part.Shape = shape
	end
	part.Parent = parent
	return part
end

local function ensure3DGuideBeam()
	if beamFolder and beamFolder.Parent then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "PupuFTUEGuide3D"
	folder.Parent = Workspace
	beamFolder = folder
	globalJanitor:Add(folder)

	local tPart = makeMarkerPart(
		folder,
		"TargetAnchor",
		Vector3.new(0.5, 0.5, 0.5),
		Enum.Material.SmoothPlastic,
		Color3.new(1, 1, 1),
		nil
	)
	targetAnchorPart = tPart

	-- Soft pulsing ground halo at the objective
	targetRing = makeMarkerPart(
		folder,
		"TargetRing",
		Vector3.new(0.22, 8.5, 8.5),
		Enum.Material.Neon,
		LOOKS.LAUNCH.Accent,
		Enum.PartType.Cylinder
	)

	-- Classic top-game bouncing 3D downward arrow (▼) floating high above the objective
	table.clear(targetArrowParts)
	local arrowSpecs: { { Name: string, Size: Vector3, Offset: CFrame } } = {
		{
			Name = "ArrowShaft",
			Size = Vector3.new(1.5, 3.4, 1.5),
			Offset = CFrame.new(0, 3.05, 0),
		},
		{
			Name = "ArrowWingL",
			Size = Vector3.new(1.45, 3.4, 1.45),
			Offset = CFrame.new(-1.12, 1.05, 0) * CFrame.Angles(0, 0, math.rad(42)),
		},
		{
			Name = "ArrowWingR",
			Size = Vector3.new(1.45, 3.4, 1.45),
			Offset = CFrame.new(1.12, 1.05, 0) * CFrame.Angles(0, 0, math.rad(-42)),
		},
	}
	for _, spec in arrowSpecs do
		local p = makeMarkerPart(
			folder,
			spec.Name,
			spec.Size,
			Enum.Material.Neon,
			LOOKS.LAUNCH.Accent,
			nil
		)
		table.insert(targetArrowParts, { Part = p, LocalOffset = spec.Offset })
	end

	guideRibbon = LobbyGuideRibbon.new(folder)

	-- Clean, box-free floating title + distance above the 3D arrow (never clutters the lobby)
	local bb = Instance.new("BillboardGui")
	bb.Name = "FTUETargetBeacon"
	bb.Adornee = tPart
	bb.Size = UDim2.fromScale(12, 3.0)
	bb.StudsOffset = Vector3.new(0, 15.5, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 900
	bb.Enabled = false
	bb.Parent = tPart
	beaconGui = bb

	local bLbl = Instance.new("TextLabel")
	bLbl.Name = "Title"
	bLbl.Size = UDim2.fromScale(1, 0.58)
	bLbl.Position = UDim2.fromScale(0, 0)
	bLbl.BackgroundTransparency = 1
	bLbl.Font = Theme.Fonts.Title
	bLbl.Text = "JUMP PAD"
	bLbl.TextColor3 = Color3.fromRGB(255, 232, 92)
	bLbl.TextScaled = true
	bLbl.Parent = bb
	Theme.AddTextOutline(bLbl, 3.5, Theme.Palette.OutlineBlack)
	beaconLabel = bLbl

	local dLbl = Instance.new("TextLabel")
	dLbl.Name = "Dist"
	dLbl.Size = UDim2.fromScale(1, 0.42)
	dLbl.Position = UDim2.fromScale(0, 0.56)
	dLbl.BackgroundTransparency = 1
	dLbl.Font = Theme.Fonts.Title
	dLbl.Text = ""
	dLbl.TextColor3 = Color3.new(1, 1, 1)
	dLbl.TextScaled = true
	dLbl.Parent = bb
	Theme.AddTextOutline(dLbl, 3.0, Theme.Palette.OutlineBlack)
	beaconDistLabel = dLbl
end

local function hide3DGuide()
	if guideRibbon then
		guideRibbon.Hide()
	end
	if beaconGui then
		beaconGui.Enabled = false
	end
	if targetRing then
		targetRing.Transparency = 1
	end
	for _, entry in targetArrowParts do
		entry.Part.Transparency = 1
	end
end

-- Never while flying, and the lobby's guide never on the track. The launch terrace counts as lobby
-- here, although the HUD is already in run mode there.
local function canGuideFrom(position: Vector3): boolean
	local mode = HudMode.Get()
	if currentStep == "ESCAPE" then
		return mode == "Run"
	end
	return mode ~= "Launch"
		and position.Z > GameConfig.WorldCoordinates.DropInStart.Z
		and position.Y < LOBBY_MAX_Y
end

local function getGateText(gatePosition: Vector3): string
	local distance = GameConfig.WorldCoordinates.DropInStart.Z - gatePosition.Z
	for _, tier in GameConfig.ExtractionPortalTiers do
		if distance <= tier.DistanceStuds + 100 then
			return string.format("%s (%dm)!", tier.Label, tier.DistanceStuds)
		end
	end
	return "GATE!"
end

local function onFTUEStateSync(payload: unknown)
	if typeof(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: unknown }
	local step = if typeof(data.Step) == "string" then data.Step :: FTUEStep else "NONE"
	local title = if typeof(data.Title) == "string" then data.Title :: string else ""
	local targetPos = if typeof(data.TargetPosition) == "Vector3"
		then data.TargetPosition :: Vector3
		else nil
	local showTip = data.ShowCelebrateTip == true

	currentStep = step
	currentTargetPos = targetPos

	local isActive = step == "LAUNCH" or step == "ESCAPE" or step == "HATCH"
	tipHideGen += 1

	if isActive then
		ensure3DGuideBeam()
		local look = LOOKS[step]
		showObjective(look.Goal or title, look)
		if beaconLabel then
			beaconLabel.Text = if step == "LAUNCH"
				then "SPACE JUMP PAD"
				elseif step == "ESCAPE" and targetPos then getGateText(targetPos)
				else "HATCH EGG (3s)"
			beaconLabel.TextColor3 = look.Accent:Lerp(Color3.new(1, 1, 1), 0.25)
		end
		return
	end

	-- Completed or skipped
	hide3DGuide()
	if step == "COMPLETED" and showTip then
		local myGen = tipHideGen
		showObjective(title, LOOKS.COMPLETED)
		task.delay(TIP_SECONDS, function()
			if tipHideGen == myGen and objectiveSlide then
				objectiveSlide.SetWanted(false)
			end
		end)
	elseif objectiveSlide then
		objectiveSlide.SetWanted(false)
	end
end

local function stepFrame(dt: number)
	if not isFTUEActiveNow() then
		return
	end

	local targetPos = currentTargetPos
	local root = cachedRoot
	if not targetPos or not root or not root.Parent or not canGuideFrom(root.Position) then
		hide3DGuide()
		return
	end

	ensure3DGuideBeam()
	local look = LOOKS[currentStep] or LOOKS.LAUNCH
	local accent = look.Accent
	local studsLeft = (root.Position - targetPos).Magnitude
	if targetAnchorPart and guideRibbon and beaconGui then
		pulseClock += dt * 4.2
		local pulse = math.sin(pulseClock)
		local targetBase = targetPos + Vector3.new(0, 0.2, 0)
		targetAnchorPart.CFrame = CFrame.new(targetPos + Vector3.new(0, 2.0, 0))
		beaconGui.Enabled = true

		-- Update pulsing ground ring and bouncing 3D target arrow
		local ring = targetRing
		if ring then
			local ringScale = 8.4 + 1.6 * (0.5 + 0.5 * pulse)
			ring.Size = Vector3.new(0.22, ringScale, ringScale)
			ring.CFrame = CFrame.new(targetBase) * CFrame.Angles(0, 0, math.rad(90))
			ring.Color = accent
			ring.Transparency = 0.35 + 0.3 * (0.5 + 0.5 * pulse)
		end
		local arrowBob = 10.0 + 1.4 * pulse
		local arrowBase = CFrame.new(targetPos + Vector3.new(0, arrowBob, 0))
			* CFrame.Angles(0, pulseClock * 0.45, 0)
		local arrowColor = accent:Lerp(Color3.new(1, 1, 1), 0.14)
		for _, entry in targetArrowParts do
			entry.Part.Color = arrowColor
			entry.Part.Transparency = 0.08
			entry.Part.CFrame = arrowBase * entry.LocalOffset
		end

		local plotIndex = localPlayer:GetAttribute("PlotIndex")
		if currentStep == "ESCAPE" then
			studsLeft = guideRibbon.ShowStraight(root.Position, targetPos, accent, dt)
		elseif currentStep == "HATCH" and typeof(plotIndex) == "number" then
			studsLeft = guideRibbon.ShowToHome(root.Position, plotIndex, targetPos, accent, dt)
		else
			studsLeft = guideRibbon.ShowToLaunch(root.Position, targetPos, accent, dt)
		end
	end

	local distance = math.floor(studsLeft + 0.5)
	if distance ~= shownDistance then
		shownDistance = distance
		if objective then
			objective.Label.Text = string.format("%s  %dm", objectiveTitle, distance)
		end
		if beaconDistLabel then
			beaconDistLabel.Text = string.format("%dm", distance)
		end
	end
end

local FTUEController = {
	Order = 65,
}

function FTUEController.Init()
	if initialized then
		return
	end
	initialized = true
	buildUi()
end

function FTUEController.Start()
	local syncRemote = Remotes.WaitForEvent(Remotes.EventNames.FTUEStateSync, 10)
	if syncRemote then
		globalJanitor:Add(syncRemote.OnClientEvent:Connect(onFTUEStateSync))
	end

	bindCharacterRoot(localPlayer.Character)
	globalJanitor:Add(localPlayer.CharacterAdded:Connect(bindCharacterRoot))
	globalJanitor:Add(localPlayer.CharacterRemoving:Connect(function()
		cachedRoot = nil
	end))

	globalJanitor:Add(RunService.RenderStepped:Connect(stepFrame))
end

function FTUEController.Cleanup()
	cachedRoot = nil
	globalJanitor:Cleanup()
	screenGui = nil
	objectiveSlide = nil
	objective = nil
	beamFolder = nil
	targetAnchorPart = nil
	targetRing = nil
	table.clear(targetArrowParts)
	guideRibbon = nil
	beaconGui = nil
	beaconLabel = nil
	beaconDistLabel = nil
end

return table.freeze(FTUEController)
