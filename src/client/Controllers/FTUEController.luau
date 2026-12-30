--!strict
-- [DEV 1] Guided 60-Second FTUE Client Controller (Order = 65, ModuleScript)
-- Renders:
--   1. Animated 3D golden-cyan ground guidance Beam from player feet -> active target
--      (Step 1: Golden Space Jump Pad -> Step 2: Bronze Gate 1,800m -> Step 3: EggIncubator_1!)
--   2. Floating high-visibility 3D Target Beacon BillboardGui above active objective
--   3. Studded Cartoon Top Objective Pill showing STEP 1/3..3/3 + live distance in meters
--   4. Non-intrusive popup shield while IsInFTUE == true (suppresses Starter/Gifts/Wheel spam
--      until first pet is hatched, then restores them cleanly & shows 6s completion tip!)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local Theme =
	require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("CartoonUiTheme") :: ModuleScript)

type FTUEStep = PupupomppuTypes.FTUEStep

-- Popups suppressed cleanly while player is in their first-60-seconds FTUE loop
local SUPPRESSED_GUI_NAMES: { [string]: boolean } = {
	PupuPlaytimeGifts = true,
	PupuPlaytimeGiftsGui = true,
	PupuLobbyConversionHud = true,
	DailyWheelGui = true,
}

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local screenGui: ScreenGui? = nil
local objectiveCard: Frame? = nil
local objectiveTitle: TextLabel? = nil
local objectiveDist: TextLabel? = nil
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
local suppressedGuis: { [ScreenGui]: boolean } = {}
local guiWatchConns: { RBXScriptConnection } = {}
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

local function watchSingleGuiForSuppression(gui: ScreenGui)
	if not SUPPRESSED_GUI_NAMES[gui.Name] then
		return
	end
	if isFTUEActiveNow() and gui.Enabled then
		gui.Enabled = false
		suppressedGuis[gui] = true
	end
	table.insert(
		guiWatchConns,
		gui:GetPropertyChangedSignal("Enabled"):Connect(function()
			if isFTUEActiveNow() and gui.Enabled then
				gui.Enabled = false
				suppressedGuis[gui] = true
			end
		end)
	)
end

local function setPopupsSuppressed(suppress: boolean)
	local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return
	end
	if suppress then
		for _, child in pg:GetChildren() do
			if child:IsA("ScreenGui") and SUPPRESSED_GUI_NAMES[child.Name] and child.Enabled then
				child.Enabled = false
				suppressedGuis[child] = true
			end
		end
	else
		for gui in suppressedGuis do
			if gui.Parent then
				gui.Enabled = true
			end
		end
		table.clear(suppressedGuis)
	end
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
	card.Position = UDim2.new(0.5, 0, 0, 8)
	card.Size = UDim2.fromOffset(486, 56)
	card.BackgroundColor3 = Theme.Palette.ModalBg
	card.BackgroundTransparency = 0.05
	card.BorderSizePixel = 0
	card.Visible = false
	card.Parent = gui
	objectiveCard = card
	Theme.AddCorner(card, 14)
	objectiveStroke = Theme.AddBorderStroke(card, Theme.Palette.GoldTop, 3.8, 0)
	Theme.AddStudSurface(card, 14, 0.70, 22, false)

	local title = Instance.new("TextLabel")
	title.Name = "TitleLabel"
	title.Position = UDim2.fromOffset(14, 5)
	title.Size = UDim2.new(1, -28, 0, 28)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.Text = ""
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.TextScaled = true
	title.ZIndex = 4
	title.Parent = card
	Theme.AddTextOutline(title, 2.8, Theme.Palette.OutlineBlack)
	objectiveTitle = title

	local dist = Instance.new("TextLabel")
	dist.Name = "DistanceSub"
	dist.Position = UDim2.fromOffset(14, 34)
	dist.Size = UDim2.new(1, -28, 0, 18)
	dist.BackgroundTransparency = 1
	dist.Font = Enum.Font.GothamBlack
	dist.Text = "FOLLOW THE GOLDEN BEAM!"
	dist.TextColor3 = Theme.Palette.GoldTop
	dist.TextSize = 13
	dist.ZIndex = 4
	dist.Parent = card
	objectiveDist = dist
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
	setPopupsSuppressed(isActive)

	if isActive then
		ensure3DGuideBeam()
		if objectiveCard and objectiveTitle and objectiveStroke then
			objectiveTitle.Text = title
			objectiveStroke.Color = if step == "ESCAPE"
				then Color3.fromRGB(255, 168, 52)
				elseif step == "HATCH" then Theme.Palette.LimeTop
				else Theme.Palette.GoldTop
			objectiveCard.Visible = true
		end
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
	if
		step == "COMPLETED"
		and showTip
		and objectiveCard
		and objectiveTitle
		and objectiveDist
		and objectiveStroke
	then
		tipHideGen += 1
		local myGen = tipHideGen
		objectiveTitle.Text = title
		objectiveDist.Text = "FIRST PET HATCHED! +$150 BONUS CASH!"
		objectiveStroke.Color = Theme.Palette.LimeTop
		objectiveCard.Visible = true

		task.delay(6.0, function()
			if tipHideGen ~= myGen or not objectiveCard then
				return
			end
			local tw = TweenService:Create(
				objectiveCard,
				TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = UDim2.new(0.5, 0, 0, -76) }
			)
			tw:Play()
			tw.Completed:Once(function()
				if tipHideGen == myGen and objectiveCard then
					objectiveCard.Visible = false
					objectiveCard.Position = UDim2.new(0.5, 0, 0, 8)
				end
			end)
		end)
	elseif objectiveCard then
		objectiveCard.Visible = false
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

	if objectiveDist then
		local dist = math.floor((root.Position - targetPos).Magnitude + 0.5)
		objectiveDist.Text = string.format("FOLLOW THE GOLDEN BEAM · %dm AWAY", dist)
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
	-- Event-driven popup suppression (zero GetChildren polling in RenderStepped!)
	local pg = localPlayer:WaitForChild("PlayerGui")
	for _, child in pg:GetChildren() do
		if child:IsA("ScreenGui") then
			watchSingleGuiForSuppression(child)
		end
	end
	globalJanitor:Add(pg.ChildAdded:Connect(function(child: Instance)
		if child:IsA("ScreenGui") then
			watchSingleGuiForSuppression(child)
		end
	end))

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
	setPopupsSuppressed(false)
	cachedRoot = nil
	for _, conn in guiWatchConns do
		conn:Disconnect()
	end
	table.clear(guiWatchConns)
	globalJanitor:Cleanup()
	screenGui = nil
	objectiveCard = nil
	beamFolder = nil
	guideBeam = nil
	beaconGui = nil
end

return table.freeze(FTUEController)
