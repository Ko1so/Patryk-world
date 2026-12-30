--!strict
-- Lane C (JUOKSU Client): FlowParkourHudView (Order = 58)
-- M16-04 clean run HUD. During a run the screen shows only:
--   - Top centre: the next gate, how far it is, and a slim line with all five gates
--   - Bottom centre: the carried egg, its shields and the flow bar
--   - Bottom right: SLIDE and DASH (HeistHudView adds BAT and TRAP to the same cluster)
-- Layout follows the Figma frames "Run / Desktop" and "Run / Phone".

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local MovementController = require(
	script.Parent.Parent:WaitForChild("ParkourEngine"):WaitForChild("MovementController") :: ModuleScript
)
local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local RunActions = require(script.Parent:WaitForChild("RunActions") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

local FLOW_COLORS = {
	[1] = Color3.fromRGB(165, 225, 255),
	[2] = Color3.fromRGB(80, 255, 130),
	[3] = Color3.fromRGB(255, 215, 75),
}
local TRACK_COLOR = Color3.fromRGB(22, 26, 34)
local GATE_BAR_SIZE = Vector2.new(440, 48)
-- Never wider than this share of the screen
local GATE_BAR_MAX_SHARE = 0.86
local GATE_DOT_SIZE = 18
local GATE_TOP = 10
local CHIP_BOTTOM = 14
local MAX_SHIELD_PIPS = 8
local FLOW_BAR_WIDTH = 190
local UPDATE_SECONDS = 0.05

type GateDot = { Frame: Frame, Distance: number, Color: Color3 }

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local screenGui: ScreenGui? = nil
local gatePop: UIScale? = nil
local gateLabel: TextLabel? = nil
local gateDistance: TextLabel? = nil
local gateFill: Frame? = nil
local gateDots: { GateDot } = {}
local lastGate = ""

local eggSlide: HudMode.Slide? = nil
local eggLabel: TextLabel? = nil
local eggStroke: UIStroke? = nil
local shieldRow: Frame? = nil
local shieldPips: { Frame } = {}
local flowLabel: TextLabel? = nil
local flowFill: Frame? = nil

local dashAction: RunActions.Action? = nil
local cachedPortals: { BasePart } = {}
local initialized = false

local function refreshPortalCache()
	table.clear(cachedPortals)
	for _, inst in CollectionService:GetTagged(Remotes.Tags.ExtractionPortal) do
		if inst:IsA("BasePart") then
			table.insert(cachedPortals, inst)
		end
	end
end

local function getNextAheadPortalInfo(pos: Vector3): (number, string, number, Color3)
	local bestAheadDist = math.huge
	local bestLabel = "MYTHIC END GATE"
	local bestMult = 5.0
	local bestColor = GameConfig.Colors.ExtractionPortal

	for _, portal in cachedPortals do
		if portal.Parent then
			-- Highway runs straight toward -Z: portals with Z <= pos.Z + 12 are ahead of the player!
			if portal.Position.Z <= pos.Z + 12 then
				local d = math.max(0, pos.Z - portal.Position.Z)
				if d < bestAheadDist then
					bestAheadDist = d
					local lbl = portal:GetAttribute("TierLabel")
					local mult = portal:GetAttribute("QualityMultiplier")
					local col = portal:GetAttribute("AccentColor")
					bestLabel = if typeof(lbl) == "string" then lbl else "EXTRACTION GATE"
					bestMult = if typeof(mult) == "number" then mult else 1.0
					bestColor = if typeof(col) == "Color3"
						then col
						else GameConfig.Colors.ExtractionPortal
				end
			end
		end
	end

	if bestAheadDist < math.huge then
		return bestAheadDist, bestLabel, bestMult, bestColor
	end
	-- Gates are 1,800 studs apart, so the next one is often not streamed in yet
	local startZ = GameConfig.WorldCoordinates.DropInStart.Z
	local ran = startZ - pos.Z
	local tiers = GameConfig.ExtractionPortalTiers
	local nextTier = tiers[#tiers]
	for _, tier in tiers do
		if tier.DistanceStuds >= ran - 12 then
			nextTier = tier
			break
		end
	end
	return math.max(0, nextTier.DistanceStuds - ran),
		nextTier.Label,
		nextTier.QualityMultiplier,
		nextTier.Color
end

local function makeText(
	parent: Instance,
	size: number,
	alignment: Enum.TextXAlignment,
	outline: number
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = ""
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = size
	label.TextXAlignment = alignment
	label.Parent = parent
	Theme.AddTextOutline(label, outline)
	return label
end

local function makeBar(parent: Instance, height: number): (Frame, Frame)
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Size = UDim2.new(1, 0, 0, height)
	track.BackgroundColor3 = TRACK_COLOR
	track.BorderSizePixel = 0
	track.Parent = parent
	Theme.AddCorner(track, height / 2)
	Theme.AddBorderStroke(track, nil, 2.6)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BorderSizePixel = 0
	fill.Parent = track
	Theme.AddCorner(fill, height / 2)
	return track, fill
end

local function buildGateBar(gui: ScreenGui): UIScale
	local bar = Instance.new("Frame")
	bar.Name = "GateBar"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, GATE_TOP)
	bar.Size = UDim2.fromOffset(GATE_BAR_SIZE.X, GATE_BAR_SIZE.Y)
	bar.BackgroundTransparency = 1
	bar.Parent = gui
	local fitScale = Instance.new("UIScale")
	fitScale.Parent = bar

	local texts = Instance.new("Frame")
	texts.Name = "Texts"
	texts.AnchorPoint = Vector2.new(0.5, 0.5)
	texts.Position = UDim2.new(0.5, 0, 0, 14)
	texts.Size = UDim2.new(1, 0, 0, 28)
	texts.BackgroundTransparency = 1
	texts.Parent = bar
	local pop = Instance.new("UIScale")
	pop.Parent = texts
	gatePop = pop
	local name = makeText(texts, 22, Enum.TextXAlignment.Left, 3)
	name.Name = "GateName"
	name.Size = UDim2.fromScale(0.78, 1)
	gateLabel = name
	local distance = makeText(texts, 22, Enum.TextXAlignment.Right, 3)
	distance.Name = "GateDistance"
	distance.AnchorPoint = Vector2.new(1, 0)
	distance.Position = UDim2.fromScale(1, 0)
	distance.Size = UDim2.fromScale(0.3, 1)
	gateDistance = distance

	local track, fill = makeBar(bar, 10)
	track.Position = UDim2.fromOffset(0, 34)
	gateFill = fill
	local total = GameConfig.WorldCoordinates.TrackTotalLengthStuds
	for _, tier in GameConfig.ExtractionPortalTiers do
		local dot = Instance.new("Frame")
		dot.Name = "Gate"
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromScale(math.clamp(tier.DistanceStuds / total, 0, 1), 0.5)
		dot.Size = UDim2.fromOffset(GATE_DOT_SIZE, GATE_DOT_SIZE)
		dot.BackgroundColor3 = tier.Color
		dot.BorderSizePixel = 0
		dot.ZIndex = 3
		dot.Parent = track
		Theme.AddCorner(dot, GATE_DOT_SIZE / 2)
		Theme.AddBorderStroke(dot, nil, 2.6)
		table.insert(gateDots, { Frame = dot, Distance = tier.DistanceStuds, Color = tier.Color })
	end
	HudMode.CreateSlide(bar, UDim2.fromOffset(0, -120), function(mode)
		return mode == "Run"
	end)
	return fitScale
end

local function buildEggChip(gui: ScreenGui): UIScale
	local chip = Instance.new("Frame")
	chip.Name = "EggChip"
	chip.AnchorPoint = Vector2.new(0.5, 1)
	chip.Position = UDim2.new(0.5, 0, 1, -CHIP_BOTTOM)
	chip.AutomaticSize = Enum.AutomaticSize.XY
	chip.BackgroundColor3 = Theme.Palette.ModalBg
	chip.BackgroundTransparency = 0.25
	chip.BorderSizePixel = 0
	chip.Parent = gui
	Theme.AddCorner(chip, 18)
	eggStroke = Theme.AddBorderStroke(chip, nil, 2.6)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 16)
	padding.PaddingRight = UDim.new(0, 16)
	padding.PaddingTop = UDim.new(0, 7)
	padding.PaddingBottom = UDim.new(0, 9)
	padding.Parent = chip
	local column = Instance.new("UIListLayout")
	column.HorizontalAlignment = Enum.HorizontalAlignment.Center
	column.Padding = UDim.new(0, 6)
	column.SortOrder = Enum.SortOrder.LayoutOrder
	column.Parent = chip
	local fitScale = Instance.new("UIScale")
	fitScale.Parent = chip

	local row = Instance.new("Frame")
	row.Name = "EggRow"
	row.LayoutOrder = 1
	row.AutomaticSize = Enum.AutomaticSize.XY
	row.BackgroundTransparency = 1
	row.Parent = chip
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	rowLayout.Padding = UDim.new(0, 10)
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Parent = row
	local name = makeText(row, 20, Enum.TextXAlignment.Center, 2.8)
	name.Name = "EggName"
	name.LayoutOrder = 1
	name.AutomaticSize = Enum.AutomaticSize.X
	name.Size = UDim2.fromOffset(0, 24)
	eggLabel = name

	local pips = Instance.new("Frame")
	pips.Name = "Shields"
	pips.LayoutOrder = 2
	pips.AutomaticSize = Enum.AutomaticSize.X
	pips.Size = UDim2.fromOffset(0, 18)
	pips.BackgroundTransparency = 1
	pips.Parent = row
	shieldRow = pips
	local pipLayout = Instance.new("UIListLayout")
	pipLayout.FillDirection = Enum.FillDirection.Horizontal
	pipLayout.Padding = UDim.new(0, 5)
	pipLayout.Parent = pips
	for i = 1, MAX_SHIELD_PIPS do
		local pip = Instance.new("Frame")
		pip.Size = UDim2.fromOffset(14, 18)
		pip.BorderSizePixel = 0
		pip.Visible = false
		pip.Parent = pips
		Theme.AddCorner(pip, 5)
		Theme.AddBorderStroke(pip, nil, 2)
		shieldPips[i] = pip
	end
	local flow = makeText(row, 17, Enum.TextXAlignment.Center, 2.4)
	flow.Name = "FlowTier"
	flow.LayoutOrder = 3
	flow.AutomaticSize = Enum.AutomaticSize.X
	flow.Size = UDim2.fromOffset(0, 24)
	flowLabel = flow

	local flowHolder = Instance.new("Frame")
	flowHolder.Name = "Flow"
	flowHolder.LayoutOrder = 2
	flowHolder.Size = UDim2.fromOffset(FLOW_BAR_WIDTH, 7)
	flowHolder.BackgroundTransparency = 1
	flowHolder.Parent = chip
	local _, fill = makeBar(flowHolder, 7)
	flowFill = fill

	eggSlide = HudMode.CreateSlide(chip, UDim2.fromOffset(0, 140), function(mode)
		return mode == "Run"
	end, false)
	return fitScale
end

local function buildHud()
	if screenGui then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuFlowHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 13
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	screenGui = gui
	globalJanitor:Add(gui)

	local barScale = buildGateBar(gui)
	local chipScale = buildEggChip(gui)
	local function fit()
		local screen = gui.AbsoluteSize
		local scale = HudMode.GetScale(screen)
		barScale.Scale = math.min(scale, screen.X * GATE_BAR_MAX_SHARE / GATE_BAR_SIZE.X)
		chipScale.Scale = scale
	end
	globalJanitor:Add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
	fit()

	dashAction = RunActions.Add({
		Id = "Dash",
		Label = "DASH",
		Key = "Q",
		TopColor = Theme.Palette.CyanTop,
		BottomColor = Theme.Palette.CyanBottom,
		OnActivated = function()
			MovementController.RequestDash()
		end,
	})
	RunActions.Add({
		Id = "Slide",
		Label = "SLIDE",
		Key = "C",
		TopColor = Theme.Palette.GoldTop,
		BottomColor = Theme.Palette.GoldBottom,
		OnActivated = function()
			MovementController.RequestSlide()
		end,
	})
end

local function updateGateBar(position: Vector3)
	local distance, label, multiplier, color = getNextAheadPortalInfo(position)
	local total = GameConfig.WorldCoordinates.TrackTotalLengthStuds
	local ran = math.clamp(GameConfig.WorldCoordinates.DropInStart.Z - position.Z, 0, total)
	if gateLabel then
		local shortName = string.gsub(label, " %b()", "")
		gateLabel.Text = if HudMode.IsInTutorial()
			then "RUN TO THE " .. shortName .. "!"
			else string.format("%s · %.4gx", shortName, multiplier)
		gateLabel.TextColor3 = color
	end
	if gateDistance then
		gateDistance.Text = string.format("%dm", math.floor(distance + 0.5))
	end
	if gateFill then
		gateFill.Size = UDim2.fromScale(ran / math.max(1, total), 1)
		gateFill.BackgroundColor3 = color
	end
	if label ~= lastGate then
		lastGate = label
		if gatePop then
			gatePop.Scale = 1.18
			TweenService:Create(
				gatePop,
				TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1 }
			):Play()
		end
		-- Gates already passed fade back, the next one is the biggest dot
		for _, dot in gateDots do
			local passed = dot.Distance < ran - 12
			local isNext = not passed and math.abs(dot.Distance - ran - distance) < 30
			local size = if isNext then GATE_DOT_SIZE + 6 else GATE_DOT_SIZE
			dot.Frame.Size = UDim2.fromOffset(size, size)
			dot.Frame.BackgroundColor3 = if passed
				then dot.Color:Lerp(TRACK_COLOR, 0.65)
				else dot.Color
		end
	end
end

local function updateEggChip(flowTier: number, flowDecay: number)
	local flowColor = FLOW_COLORS[flowTier] or FLOW_COLORS[1]
	local rarity = localPlayer:GetAttribute("CarriedEggRarity")
	local def = if typeof(rarity) == "string" and EggConfig.IsValidRarity(rarity)
		then EggConfig.GetByRarity(rarity)
		else nil
	local shieldsRaw = localPlayer:GetAttribute("CarriedEggShields")
	local maxRaw = localPlayer:GetAttribute("CarriedEggMaxShields")
	local shields = if def and typeof(shieldsRaw) == "number" then shieldsRaw else 0
	local maxShields = if def and typeof(maxRaw) == "number" then maxRaw else 0
	-- No shields left: the next hit takes the egg
	local exposed = def ~= nil and shields <= 0
	if eggSlide then
		-- Nothing to protect and no speed bonus running: nothing to show
		eggSlide.SetWanted(def ~= nil or flowTier > 1)
	end
	if eggLabel then
		eggLabel.Text = if def then string.upper(def.DisplayName) else "NO EGG"
		eggLabel.TextColor3 = if exposed
			then GameConfig.Colors.BorderDanger
			elseif def then def.BeaconColor
			else Color3.fromRGB(190, 200, 220)
	end
	if eggStroke then
		eggStroke.Color = if exposed
			then GameConfig.Colors.BorderDanger
			else Theme.Palette.OutlineBlack
	end
	if shieldRow then
		shieldRow.Visible = maxShields > 0
	end
	for i, pip in shieldPips do
		pip.Visible = i <= maxShields
		pip.BackgroundColor3 = if i <= shields then Theme.Palette.CyanTop else TRACK_COLOR
	end
	if flowLabel then
		flowLabel.Text = string.format("FLOW %dx", flowTier)
		flowLabel.TextColor3 = flowColor
		flowLabel.Visible = flowTier > 1
	end
	if flowFill then
		flowFill.Size = UDim2.fromScale(if flowTier > 1 then flowDecay else 0, 1)
		flowFill.BackgroundColor3 = flowColor
	end
end

local function updateHud()
	if HudMode.Get() ~= "Run" then
		return
	end
	local telemetry = MovementController.GetTelemetry()
	updateEggChip(math.clamp(telemetry.FlowTier, 1, 3), telemetry.FlowDecayAlpha)
	if dashAction then
		dashAction.SetCooldown(telemetry.DashCooldown, 1)
	end
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		updateGateBar(root.Position)
	end
end

local FlowParkourHudView = {
	Order = 58,
}

function FlowParkourHudView.Init()
	if initialized then
		return
	end
	initialized = true
	refreshPortalCache()
	buildHud()
end

function FlowParkourHudView.Start()
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal(Remotes.Tags.ExtractionPortal)
			:Connect(refreshPortalCache)
	)
	globalJanitor:Add(
		CollectionService:GetInstanceRemovedSignal(Remotes.Tags.ExtractionPortal)
			:Connect(refreshPortalCache)
	)

	-- Lightweight 20 Hz UI refresh (zero per-frame text formatting churn!)
	local accum = 0
	globalJanitor:Add(RunService.RenderStepped:Connect(function(dt: number)
		accum += dt
		if accum < UPDATE_SECONDS then
			return
		end
		accum = 0
		updateHud()
	end))
end

function FlowParkourHudView.Cleanup()
	globalJanitor:Cleanup()
	table.clear(cachedPortals)
end

return table.freeze(FlowParkourHudView)
