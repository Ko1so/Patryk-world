--!strict
-- [DEV 1] Guided 60-Second FTUE Client Controller (Order = 65, ModuleScript)
-- Renders:
--   1. Animated 3D golden-cyan ground guidance Beam from player feet -> active target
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
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)

type FTUEStep = PupupomppuTypes.FTUEStep

local TIP_SECONDS = 6

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local screenGui: ScreenGui? = nil
local objectiveSlide: HudMode.Slide? = nil
local objectiveLabel: TextLabel? = nil
local objectiveTitle = ""
local shownDistance = -1
local objectiveStroke: UIStroke? = nil

local beamFolder: Folder? = nil
local startAnchorPart: Part? = nil
local targetAnchorPart: Part? = nil
local guideBeam: Beam? = nil
local beaconGui: BillboardGui? = nil
local beaconLabel: TextLabel? = nil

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
	gui.Parent = pg
	screenGui = gui
	globalJanitor:Add(gui)

	local card = Instance.new("Frame")
	card.Name = "FTUEObjectiveCard"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, 10)
	card.AutomaticSize = Enum.AutomaticSize.X
	card.Size = UDim2.fromOffset(0, 38)
	card.BackgroundColor3 = Theme.Palette.ModalBg
	card.BackgroundTransparency = 0.15
	card.BorderSizePixel = 0
	card.Parent = gui
	Theme.AddCorner(card, 19)
	objectiveStroke = Theme.AddBorderStroke(card, Theme.Palette.GoldTop, 2.8, 0)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 18)
	padding.PaddingRight = UDim.new(0, 18)
	padding.Parent = card
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local function fit()
		scale.Scale = HudMode.GetScale(gui.AbsoluteSize)
	end
	globalJanitor:Add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
	fit()

	local label = Instance.new("TextLabel")
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = ""
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextSize = 20
	label.Parent = card
	Theme.AddTextOutline(label, 2.4, Theme.Palette.OutlineBlack)
	objectiveLabel = label

	local slide = HudMode.CreateSlide(card, UDim2.fromOffset(0, -80), function(mode)
		return mode == "Lobby"
	end, false)
	globalJanitor:Add(slide.Destroy)
	objectiveSlide = slide
end

local function showObjective(text: string, accent: Color3)
	objectiveTitle = text
	shownDistance = -1
	if objectiveLabel and objectiveStroke and objectiveSlide then
		objectiveLabel.Text = text
		objectiveStroke.Color = accent
		objectiveSlide.SetWanted(true)
	end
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

	local sPart = Instance.new("Part")
	sPart.Name = "StartAnchor"
	sPart.Size = Vector3.new(0.5, 0.5, 0.5)
	sPart.Transparency = 1
	sPart.Anchored = true
	sPart.CanCollide = false
	sPart.CanQuery = false
	sPart.CanTouch = false
	sPart.CastShadow = false
	sPart.Parent = folder
	startAnchorPart = sPart

	local tPart = Instance.new("Part")
	tPart.Name = "TargetAnchor"
	tPart.Size = Vector3.new(0.5, 0.5, 0.5)
	tPart.Transparency = 1
	tPart.Anchored = true
	tPart.CanCollide = false
	tPart.CanQuery = false
	tPart.CanTouch = false
	tPart.CastShadow = false
	tPart.Parent = folder
	targetAnchorPart = tPart

	local att0 = Instance.new("Attachment")
	att0.Parent = sPart
	local att1 = Instance.new("Attachment")
	att1.Parent = tPart

	local beam = Instance.new("Beam")
	beam.Name = "FTUEFloorBeam"
	beam.Attachment0 = att0
	beam.Attachment1 = att1
	beam.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(48, 208, 232)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(245, 194, 42)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(72, 224, 118)),
	})
	beam.Width0 = 0.72
	beam.Width1 = 1.15
	beam.LightEmission = 0.25
	beam.LightInfluence = 0.35
	beam.FaceCamera = true
	beam.Segments = 16
	beam.CurveSize0 = 2.5
	beam.CurveSize1 = 2.5
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.85, 0.38),
		NumberSequenceKeypoint.new(1, 0.65),
	})
	beam.Enabled = false
	beam.Parent = folder
	guideBeam = beam

	local bb = Instance.new("BillboardGui")
	bb.Name = "FTUETargetBeacon"
	bb.Adornee = tPart
	bb.Size = UDim2.fromScale(13, 3.2)
	bb.StudsOffset = Vector3.new(0, 9.5, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 2200
	bb.Enabled = false
	bb.Parent = tPart
	beaconGui = bb

	local bLbl = Instance.new("TextLabel")
	bLbl.Size = UDim2.fromScale(1, 1)
	bLbl.BackgroundColor3 = Color3.fromRGB(16, 22, 36)
	bLbl.BackgroundTransparency = 0.12
	bLbl.Font = Enum.Font.FredokaOne
	bLbl.Text = "GO HERE!"
	bLbl.TextColor3 = Color3.fromRGB(255, 228, 72)
	bLbl.TextScaled = true
	bLbl.Parent = bb
	Theme.AddCorner(bLbl, 10)
	Theme.AddBorderStroke(bLbl, Theme.Palette.GoldTop, 3.0, 0)
	Theme.AddTextOutline(bLbl, 2.8, Theme.Palette.OutlineBlack)
	beaconLabel = bLbl
end

local function hide3DGuide()
	if guideBeam then
		guideBeam.Enabled = false
	end
	if beaconGui then
		beaconGui.Enabled = false
	end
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
		showObjective(
			title,
			if step == "ESCAPE"
				then Theme.Palette.OrangeTop
				elseif step == "HATCH" then Theme.Palette.LimeTop
				else Theme.Palette.GoldTop
		)
		if beaconLabel then
			beaconLabel.Text = if step == "LAUNCH"
				then "SPACE JUMP PAD!"
				elseif step == "ESCAPE" then string.format(
					"BRONZE GATE (%dm)!",
					GameConfig.GATE_INTERVAL_STUDS
				)
				else "HATCH FIRST PET (3s)!"
		end
		return
	end

	-- Completed or skipped
	hide3DGuide()
	if step == "COMPLETED" and showTip then
		local myGen = tipHideGen
		showObjective(title, Theme.Palette.LimeTop)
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
	if not targetPos or not root or not root.Parent then
		hide3DGuide()
		return
	end

	ensure3DGuideBeam()
	if startAnchorPart and targetAnchorPart and guideBeam and beaconGui then
		pulseClock += dt * 4.5
		startAnchorPart.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.2, 0))
		targetAnchorPart.CFrame = CFrame.new(targetPos + Vector3.new(0, 2.0, 0))
		guideBeam.Width0 = 0.68 + 0.16 * math.sin(pulseClock)
		guideBeam.Width1 = 1.08 + 0.24 * math.sin(pulseClock)
		guideBeam.Enabled = true
		beaconGui.Enabled = true
	end

	if objectiveLabel then
		local distance = math.floor((root.Position - targetPos).Magnitude + 0.5)
		if distance ~= shownDistance then
			shownDistance = distance
			objectiveLabel.Text = string.format("%s · %dm", objectiveTitle, distance)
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
	objectiveLabel = nil
	objectiveStroke = nil
	beamFolder = nil
	guideBeam = nil
	beaconGui = nil
end

return table.freeze(FTUEController)
