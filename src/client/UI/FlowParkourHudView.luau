--!strict
-- Lane C (JUOKSU Client): FlowParkourHudView (Order = 58)
-- M16-04, M17-01: clean run HUD. During a run the screen shows only:
--   - Top centre: the next gate, how far it is, and a bar with all five gates and the player's face
--   - Bottom centre: the carried egg, its shields and the flow bar
--   - Bottom right: SLIDE and DASH (HeistHudView adds BAT and TRAP to the same cluster)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local MovementController = require(
	script.Parent.Parent:WaitForChild("ParkourEngine"):WaitForChild("MovementController") :: ModuleScript
)
local RunRecordController = require(
	script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("RunRecordController") :: ModuleScript
)
local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local Portraits = require(script.Parent:WaitForChild("Portraits") :: ModuleScript)
local RunActions = require(script.Parent:WaitForChild("RunActions") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)

local WHITE = Color3.new(1, 1, 1)
local FLOW_COLORS = {
	[1] = Theme.Tones.Cyan.Top,
	[2] = Theme.Tones.Lime.Top,
	[3] = Theme.Tones.Gold.Top,
}
local GATE_BAR_SIZE = Vector2.new(460, 62)
-- Never wider than this share of the screen
local GATE_BAR_MAX_SHARE = 0.86
local GATE_TRACK_HEIGHT = 16
local GATE_DOT_SIZE = 22
local GATE_TOP = 8
local FACE_SIZE = 38
local RECORD_MARK_SIZE = Vector2.new(6, 28)
local CHIP_BOTTOM = 14
local CHIP_HEIGHT = 58
-- Phones: between the thumbstick and the action buttons
local CHIP_CENTER_PHONE = 0.41
local EGG_SIZE = 72
local MAX_SHIELD_PIPS = 8
local SHIELD_SIZE = 27
local LOST_SHIELD_COLOR = Color3.fromRGB(70, 74, 104)
local FLOW_BAR_SIZE = Vector2.new(120, 13)
local UPDATE_SECONDS = 0.05
local POP_INFO = TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

type GateDot = { Frame: Frame, Distance: number, Color: Color3 }

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local screenGui: ScreenGui? = nil
local gateSlide: HudMode.Slide? = nil
local gatePop: UIScale? = nil
local gateLabel: TextLabel? = nil
local gateDistance: TextLabel? = nil
local gateFill: Frame? = nil
local gateFace: Frame? = nil
local gateDots: { GateDot } = {}
local recordMark: Frame? = nil
local lastGate = ""

local eggSlide: HudMode.Slide? = nil
local eggHolder: Frame? = nil
local eggLabel: TextLabel? = nil
local eggStroke: UIStroke? = nil
local shownEgg: PupupomppuTypes.EggRarity? = nil
local shieldRow: Frame? = nil
local shieldPips: { ImageLabel } = {}
local flowGroup: Frame? = nil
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
	local multiplier = nextTier.QualityMultiplier
	-- The end gate pays its own multiplier only on a busy public server (FriendBoostService)
	if
		nextTier.Tier == #tiers
		and Workspace:GetAttribute("PublicServerBonusesUnlocked") == false
	then
		multiplier = tiers[#tiers - 1].QualityMultiplier
	end
	return math.max(0, nextTier.DistanceStuds - ran), nextTier.Label, multiplier, nextTier.Color
end

-- A dark groove with a fill whose colour can change while it is running
local function makeBar(parent: Instance, height: number): (Frame, Frame)
	local track = UiKit.Well(parent, UDim2.new(1, 0, 0, height), nil, nil, height / 2)
	track.Name = "Track"
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BorderSizePixel = 0
	fill.ZIndex = 2
	fill.Parent = track
	Theme.AddCorner(fill, height / 2)
	Theme.AddBevel(fill, Theme.Palette.Ink, 3, 0.35).Transparency = 0.6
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
	texts.Position = UDim2.new(0.5, 0, 0, 16)
	texts.Size = UDim2.new(1, 0, 0, 32)
	texts.BackgroundTransparency = 1
	texts.Parent = bar
	local pop = Instance.new("UIScale")
	pop.Parent = texts
	gatePop = pop
	gateLabel = UiKit.Text(texts, {
		Name = "GateName",
		Text = "",
		Size = UDim2.fromScale(0.74, 1),
		AlignX = Enum.TextXAlignment.Left,
		Max = 23,
		Outline = 3.2,
		Wrap = false,
	})
	local distance = UiKit.Text(texts, {
		Name = "GateDistance",
		Text = "",
		Size = UDim2.fromScale(0.26, 1),
		Position = UDim2.fromScale(1, 0),
		Anchor = Vector2.new(1, 0),
		AlignX = Enum.TextXAlignment.Right,
		Max = 26,
		Outline = 3.4,
		Wrap = false,
	})
	distance.FontFace = Theme.Fonts.Number
	gateDistance = distance

	local track, fill = makeBar(bar, GATE_TRACK_HEIGHT)
	track.Position = UDim2.fromOffset(0, 41)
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
		dot.ZIndex = 6
		Theme.AddCorner(dot, GATE_DOT_SIZE)
		Theme.AddBorderStroke(dot, nil, 3)
		Theme.AddBevel(dot, Theme.Palette.Ink, 3, 0.25).Transparency = 0.6
		dot.Parent = track
		table.insert(gateDots, { Frame = dot, Distance = tier.DistanceStuds, Color = tier.Color })
	end
	-- The player's own record: a gold line across the bar
	local mark = Instance.new("Frame")
	mark.Name = "PersonalBest"
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Size = UDim2.fromOffset(RECORD_MARK_SIZE.X, RECORD_MARK_SIZE.Y)
	mark.BackgroundColor3 = Theme.Tones.Gold.Top
	mark.BorderSizePixel = 0
	mark.ZIndex = 7
	mark.Visible = false
	Theme.AddCorner(mark, 3)
	Theme.AddBorderStroke(mark, nil, 2.4)
	mark.Parent = track
	recordMark = mark
	gateFace = UiKit.Headshot(track, localPlayer.UserId, FACE_SIZE)
	gateSlide = HudMode.CreateSlide(bar, UDim2.fromOffset(0, -140), function(mode)
		return mode == "Run"
	end, false)
	return fitScale
end

local function buildEggChip(gui: ScreenGui): UIScale
	local chip = Instance.new("Frame")
	chip.Name = "EggChip"
	chip.AnchorPoint = Vector2.new(0.5, 1)
	chip.Position = UDim2.new(0.5, 0, 1, -CHIP_BOTTOM)
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.Size = UDim2.fromOffset(0, CHIP_HEIGHT)
	chip.BackgroundColor3 = Theme.Palette.Well
	chip.BackgroundTransparency = 0.15
	chip.BorderSizePixel = 0
	chip.Parent = gui
	Theme.AddCorner(chip, 19)
	eggStroke = Theme.AddBorderStroke(chip, nil, 3.2)
	local fitScale = Instance.new("UIScale")
	fitScale.Parent = chip

	local row = Instance.new("Frame")
	row.Name = "Row"
	row.AutomaticSize = Enum.AutomaticSize.X
	row.Size = UDim2.fromScale(0, 1)
	row.BackgroundTransparency = 1
	row.Parent = chip
	UiKit.List(row, 12, Enum.FillDirection.Horizontal).VerticalAlignment =
		Enum.VerticalAlignment.Center
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 18)
	padding.Parent = row

	-- The egg itself, taller than the plate
	local holder = Instance.new("Frame")
	holder.Name = "Egg"
	holder.LayoutOrder = 1
	holder.Size = UDim2.fromOffset(EGG_SIZE - 20, 1)
	holder.BackgroundTransparency = 1
	holder.Parent = row
	eggHolder = holder

	local column = Instance.new("Frame")
	column.Name = "EggInfo"
	column.LayoutOrder = 2
	column.AutomaticSize = Enum.AutomaticSize.X
	column.Size = UDim2.fromScale(0, 1)
	column.BackgroundTransparency = 1
	column.Parent = row
	local columnLayout = UiKit.List(column, 1)
	columnLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	local function makeLabel(parent: Instance, size: number): TextLabel
		local label = Instance.new("TextLabel")
		label.AutomaticSize = Enum.AutomaticSize.X
		label.Size = UDim2.fromOffset(0, size + 4)
		label.BackgroundTransparency = 1
		label.Font = Theme.Fonts.Title
		label.Text = ""
		label.TextColor3 = WHITE
		label.TextSize = size
		label.Parent = parent
		Theme.AddTextOutline(label, 2.8)
		return label
	end
	local name = makeLabel(column, 19)
	name.Name = "EggName"
	name.LayoutOrder = 1
	eggLabel = name

	local pips = Instance.new("Frame")
	pips.Name = "Shields"
	pips.LayoutOrder = 2
	pips.AutomaticSize = Enum.AutomaticSize.X
	pips.Size = UDim2.fromOffset(0, SHIELD_SIZE)
	pips.BackgroundTransparency = 1
	pips.Parent = column
	shieldRow = pips
	UiKit.List(pips, 1, Enum.FillDirection.Horizontal)
	for i = 1, MAX_SHIELD_PIPS do
		local pip = Theme.CreateIcon(pips, "Shield", UDim2.fromOffset(SHIELD_SIZE, SHIELD_SIZE))
		pip.Name = "Shield"
		pip.LayoutOrder = i
		pip.Visible = false
		shieldPips[i] = pip
	end

	local flow = Instance.new("Frame")
	flow.Name = "Flow"
	flow.LayoutOrder = 3
	flow.Size = UDim2.new(0, FLOW_BAR_SIZE.X, 1, 0)
	flow.BackgroundTransparency = 1
	flow.Parent = row
	flowGroup = flow
	local flowText = UiKit.Text(flow, {
		Name = "FlowTier",
		Text = "",
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.fromOffset(0, 8),
		Max = 19,
		Wrap = false,
	})
	flowLabel = flowText
	local track, fill = makeBar(flow, FLOW_BAR_SIZE.Y)
	track.Position = UDim2.fromOffset(0, 34)
	flowFill = fill

	eggSlide = HudMode.CreateSlide(chip, UDim2.fromOffset(0, 160), function(mode)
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
	HudMode.ObserveScale(gui, function(scale, screen)
		barScale.Scale = math.min(scale, screen.X * GATE_BAR_MAX_SHARE / GATE_BAR_SIZE.X)
		chipScale.Scale = scale
		local onPhone = HudMode.IsTouch() and HudMode.IsLow(screen)
		if eggSlide then
			eggSlide.SetHome(
				UDim2.new(if onPhone then CHIP_CENTER_PHONE else 0.5, 0, 1, -CHIP_BOTTOM)
			)
		end
	end)

	dashAction = RunActions.Add({
		Id = "Dash",
		Label = "DASH",
		Key = "Q",
		Icon = "Dash",
		Tone = "Cyan",
		OnActivated = function()
			MovementController.RequestDash()
		end,
	})
	RunActions.Add({
		Id = "Slide",
		Label = "SLIDE",
		Key = "C",
		Icon = "Slide",
		Tone = "Gold",
		OnActivated = function()
			MovementController.RequestSlide()
		end,
	})
end

local function updateGateBar(position: Vector3)
	local hasEgg = localPlayer:GetAttribute("CarriedEggRarity") ~= nil
	if gateSlide then
		-- The launch terrace is part of the run zone, but the race to a gate starts with the egg.
		-- Thieves land on the track without one and still need to know where they are.
		gateSlide.SetWanted(hasEgg or position.Z < GameConfig.WorldCoordinates.DropInStart.Z)
	end
	local distance, label, multiplier, color = getNextAheadPortalInfo(position)
	local total = GameConfig.WorldCoordinates.TrackTotalLengthStuds
	local ran = math.clamp(GameConfig.WorldCoordinates.DropInStart.Z - position.Z, 0, total)
	if gateLabel then
		local shortName = string.gsub(label, " %b()", "")
		gateLabel.Text = if hasEgg and HudMode.IsInTutorial()
			then "RUN TO THE " .. shortName .. "!"
			else string.format("%s  %.4gx", shortName, multiplier)
		gateLabel.TextColor3 = color:Lerp(WHITE, 0.2)
	end
	if gateDistance then
		gateDistance.Text = string.format("%dm", math.floor(distance + 0.5))
	end
	local progress = ran / math.max(1, total)
	if gateFill and gateFace then
		gateFill.Size = UDim2.fromScale(progress, 1)
		gateFill.BackgroundColor3 = color
		gateFace.Position = UDim2.fromScale(progress, 0.5)
	end
	if recordMark then
		local record = RunRecordController.GetTarget()
		recordMark.Visible = record ~= nil
		if record then
			recordMark.Position = UDim2.fromScale(math.clamp(record / total, 0, 1), 0.5)
		end
	end
	if label ~= lastGate then
		lastGate = label
		if gatePop then
			gatePop.Scale = 1.18
			TweenService:Create(gatePop, POP_INFO, { Scale = 1 }):Play()
		end
		-- Gates already passed fade back, the next one is the biggest dot
		for _, dot in gateDots do
			local passed = dot.Distance < ran - 12
			local isNext = not passed and math.abs(dot.Distance - ran - distance) < 30
			local size = if isNext then GATE_DOT_SIZE + 7 else GATE_DOT_SIZE
			dot.Frame.Size = UDim2.fromOffset(size, size)
			dot.Frame.BackgroundColor3 = if passed
				then dot.Color:Lerp(Theme.Palette.Well, 0.6)
				else dot.Color
		end
	end
end

local function showEggPicture(rarity: PupupomppuTypes.EggRarity?)
	if rarity == shownEgg or not eggHolder then
		return
	end
	shownEgg = rarity
	UiKit.Clear(eggHolder)
	eggHolder.Visible = rarity ~= nil
	if rarity then
		Portraits.Egg(
			eggHolder,
			rarity,
			UDim2.fromOffset(EGG_SIZE, EGG_SIZE),
			UDim2.new(0.5, 0, 0.5, -8)
		)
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
	showEggPicture(if def then def.Rarity else nil)
	if eggLabel then
		eggLabel.Text = if def then string.upper(def.DisplayName) else "NO EGG"
		eggLabel.TextColor3 = if exposed
			then Theme.Tones.Red.Top
			elseif def then def.BeaconColor:Lerp(WHITE, 0.2)
			else Theme.Palette.TextMuted
	end
	if eggStroke then
		eggStroke.Color = if exposed then Theme.Tones.Red.Bottom else Theme.Palette.Ink
	end
	if shieldRow then
		shieldRow.Visible = maxShields > 0
	end
	for i, pip in shieldPips do
		pip.Visible = i <= maxShields
		pip.ImageColor3 = if i <= shields then WHITE else LOST_SHIELD_COLOR
	end
	if flowGroup then
		flowGroup.Visible = flowTier > 1
	end
	if flowLabel then
		flowLabel.Text = string.format("FLOW %dx", flowTier)
		flowLabel.TextColor3 = flowColor
	end
	if flowFill then
		flowFill.Size = UDim2.fromScale(if flowTier > 1 then flowDecay else 0, 1)
		flowFill.BackgroundColor3 = flowColor
	end
end

local function updateHud()
	if HudMode.Get() ~= "Run" then
		-- The next run starts without the last run's gate and egg on the screen
		if gateSlide then
			gateSlide.SetWanted(false)
		end
		if eggSlide then
			eggSlide.SetWanted(false)
		end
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
