--!strict
-- Lane C (JUOKSU Client): FlowParkourHudView (Order = 58)
-- Mobile-safe (CoreUISafeInsets) Tachyon Flow HUD shown cleanly during InRun:
--   - Bottom-Left Flow Combo Card (FLOW 1x/2x/3x, 3.2s decay bar, live STUDS/S & parkour state)
--   - Top-Right Extraction Distance Tracker (distance in studs to nearest ExtractionPortal)
--   - Bottom-Right Ergonomic SLIDE [C] button positioned clear of Jump & HeistCombatButtons!

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local MovementController = require(
	script.Parent.Parent:WaitForChild("ParkourEngine"):WaitForChild("MovementController") :: ModuleScript
)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

local FLOW_COLORS = {
	[1] = Color3.fromRGB(165, 225, 255),
	[2] = Color3.fromRGB(80, 255, 130),
	[3] = Color3.fromRGB(255, 215, 75),
}

local STATE_LABELS: { [string]: string } = {
	AutoSprint = "SPRINT",
	Airborne = "AIRBORNE",
	AirBounce = "SKY LAUNCH",
	SkyDrop = "SKY DROP!",
	InterceptLaunch = "INTERCEPT!",
	WallRun = "WALL RUN",
	Dash = "DASH!",
	Slide = "SLIDE",
	Vault = "VAULT",
	Stumbled = "STUMBLED!",
}

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local screenGui: ScreenGui? = nil
local flowCard: Frame? = nil
local flowTitleLabel: TextLabel? = nil
local flowSpeedLabel: TextLabel? = nil
local flowStateLabel: TextLabel? = nil
local flowBarFill: Frame? = nil
local flowCardStroke: UIStroke? = nil

local distCard: Frame? = nil
local distBiomeLabel: TextLabel? = nil
local distLabel: TextLabel? = nil
local distFill: Frame? = nil
local distCardStroke: UIStroke? = nil

local dashButton: TextButton? = nil
local slideButton: TextButton? = nil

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

local function getCurrentRandomizedBiome(posZ: number): (string?, Color3?)
	local world = workspace:FindFirstChild("World")
	local track = if world then world:FindFirstChild("EscapeTrack") else nil
	if not track then
		return nil, nil
	end
	for i = 1, 10 do
		local raw = track:GetAttribute("BiomeSlot_" .. tostring(i))
		if typeof(raw) == "string" then
			local parts = string.split(raw, "|")
			if #parts >= 4 then
				local name = parts[1]
				local zStart = tonumber(parts[2])
				local zEnd = tonumber(parts[3])
				local rgb = string.split(parts[4], ",")
				if zStart and zEnd and posZ <= zStart + 10 and posZ >= zEnd - 10 then
					local r = tonumber(rgb[1]) or 255
					local g = tonumber(rgb[2]) or 215
					local b = tonumber(rgb[3]) or 100
					return name, Color3.fromRGB(r, g, b)
				end
			end
		end
	end
	return nil, nil
end

local function getNextAheadPortalInfo(pos: Vector3): (number, string, string, number, Color3)
	local bestAheadDist = math.huge
	local bestLabel = "MYTHIC END GATE"
	local bestBiome = "CYBER OVERDRIVE"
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
					local biome = portal:GetAttribute("BiomeName")
					local mult = portal:GetAttribute("QualityMultiplier")
					local col = portal:GetAttribute("AccentColor")
					bestLabel = if typeof(lbl) == "string" then lbl else "EXTRACTION GATE"
					bestBiome = if typeof(biome) == "string" then biome else "ESCAPE HIGHWAY"
					bestMult = if typeof(mult) == "number" then mult else 1.0
					bestColor = if typeof(col) == "Color3"
						then col
						else GameConfig.Colors.ExtractionPortal
				end
			end
		end
	end

	if bestAheadDist < math.huge then
		return bestAheadDist, bestLabel, bestBiome, bestMult, bestColor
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
		nextTier.BiomeName,
		nextTier.QualityMultiplier,
		nextTier.Color
end

local function buildHud()
	if screenGui then
		return
	end
	local pg = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuFlowHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 13
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = pg
	screenGui = gui
	globalJanitor:Add(gui)

	-- 1. Bottom-Left Studded Cartoon Flow Combo & Speed Card
	local fCard = Instance.new("Frame")
	fCard.Name = "FlowComboCard"
	fCard.AnchorPoint = Vector2.new(0, 1)
	fCard.Position = UDim2.new(0, 18, 1, -172)
	fCard.Size = UDim2.fromOffset(232, 80)
	fCard.BackgroundColor3 = Theme.Palette.ModalBg
	fCard.BackgroundTransparency = 0.08
	fCard.BorderSizePixel = 0
	fCard.Visible = false
	fCard.Parent = gui
	flowCard = fCard
	Theme.AddCorner(fCard, 12)
	flowCardStroke = Theme.AddBorderStroke(fCard, FLOW_COLORS[1], 3.4, 0)
	Theme.AddStudSurface(fCard, 12, 0.72, 24, false)

	local fTitle = Instance.new("TextLabel")
	fTitle.Name = "FlowTitle"
	fTitle.Position = UDim2.fromOffset(12, 6)
	fTitle.Size = UDim2.new(0.55, 0, 0, 28)
	fTitle.BackgroundTransparency = 1
	fTitle.Font = Enum.Font.FredokaOne
	fTitle.Text = "FLOW 1x"
	fTitle.TextColor3 = FLOW_COLORS[1]
	fTitle.TextSize = 25
	fTitle.TextXAlignment = Enum.TextXAlignment.Left
	fTitle.ZIndex = 4
	fTitle.Parent = fCard
	Theme.AddTextOutline(fTitle, 2.8, Theme.Palette.OutlineBlack)
	flowTitleLabel = fTitle

	local fState = Instance.new("TextLabel")
	fState.Name = "StateTag"
	fState.Position = UDim2.new(0.55, 0, 0, 8)
	fState.Size = UDim2.new(0.45, -10, 0, 22)
	fState.BackgroundTransparency = 1
	fState.Font = Enum.Font.FredokaOne
	fState.Text = "SPRINT"
	fState.TextColor3 = Theme.Palette.CyanTop
	fState.TextSize = 15
	fState.TextXAlignment = Enum.TextXAlignment.Right
	fState.ZIndex = 4
	fState.Parent = fCard
	Theme.AddTextOutline(fState, 2.4, Theme.Palette.OutlineBlack)
	flowStateLabel = fState

	local fSpeed = Instance.new("TextLabel")
	fSpeed.Name = "SpeedLabel"
	fSpeed.Position = UDim2.fromOffset(12, 35)
	fSpeed.Size = UDim2.new(1, -24, 0, 18)
	fSpeed.BackgroundTransparency = 1
	fSpeed.Font = Enum.Font.FredokaOne
	fSpeed.Text = "52 STUDS/S"
	fSpeed.TextColor3 = Color3.fromRGB(255, 255, 255)
	fSpeed.TextSize = 14
	fSpeed.TextXAlignment = Enum.TextXAlignment.Left
	fSpeed.ZIndex = 4
	fSpeed.Parent = fCard
	Theme.AddTextOutline(fSpeed, 2.2, Theme.Palette.OutlineBlack)
	flowSpeedLabel = fSpeed

	local barTrack = Instance.new("Frame")
	barTrack.Name = "DecayTrack"
	barTrack.Position = UDim2.fromOffset(12, 58)
	barTrack.Size = UDim2.new(1, -24, 0, 12)
	barTrack.BackgroundColor3 = Color3.fromRGB(22, 26, 34)
	barTrack.BorderSizePixel = 0
	barTrack.ZIndex = 4
	barTrack.Parent = fCard
	Theme.AddCorner(barTrack, 6)
	Theme.AddBorderStroke(barTrack, Theme.Palette.OutlineBlack, 2.2, 0)

	local bFill = Instance.new("Frame")
	bFill.Name = "DecayFill"
	bFill.Size = UDim2.fromScale(0, 1)
	bFill.BackgroundColor3 = FLOW_COLORS[1]
	bFill.BorderSizePixel = 0
	bFill.ZIndex = 5
	bFill.Parent = barTrack
	Theme.AddCorner(bFill, 5)
	flowBarFill = bFill

	-- 2. Top-Right Studded Cartoon Biome & Extraction Portal Tracker
	local dCard = Instance.new("Frame")
	dCard.Name = "ExtractionDistanceCard"
	dCard.AnchorPoint = Vector2.new(1, 0)
	dCard.Position = UDim2.new(1, -18, 0, 92)
	dCard.Size = UDim2.fromOffset(322, 74)
	dCard.BackgroundColor3 = Theme.Palette.ModalBg
	dCard.BackgroundTransparency = 0.08
	dCard.BorderSizePixel = 0
	dCard.Visible = false
	dCard.Parent = gui
	distCard = dCard
	Theme.AddCorner(dCard, 12)
	distCardStroke = Theme.AddBorderStroke(dCard, GameConfig.Colors.ExtractionPortal, 3.4, 0)
	Theme.AddStudSurface(dCard, 12, 0.72, 24, false)

	local bLbl = Instance.new("TextLabel")
	bLbl.Name = "BiomeLabel"
	bLbl.Position = UDim2.fromOffset(12, 5)
	bLbl.Size = UDim2.new(1, -24, 0, 18)
	bLbl.BackgroundTransparency = 1
	bLbl.Font = Enum.Font.FredokaOne
	bLbl.Text = "ZONE: CASTLE MEADOWS"
	bLbl.TextColor3 = Theme.Palette.LimeTop
	bLbl.TextSize = 14
	bLbl.TextXAlignment = Enum.TextXAlignment.Left
	bLbl.ZIndex = 4
	bLbl.Parent = dCard
	Theme.AddTextOutline(bLbl, 2.2, Theme.Palette.OutlineBlack)
	distBiomeLabel = bLbl

	local dLbl = Instance.new("TextLabel")
	dLbl.Name = "DistanceLabel"
	dLbl.Position = UDim2.fromOffset(12, 24)
	dLbl.Size = UDim2.new(1, -24, 0, 24)
	dLbl.BackgroundTransparency = 1
	dLbl.Font = Enum.Font.FredokaOne
	dLbl.Text = "NEXT: BRONZE GATE (1.0x)"
	dLbl.TextColor3 = Color3.fromRGB(255, 232, 92)
	dLbl.TextScaled = true
	dLbl.TextXAlignment = Enum.TextXAlignment.Left
	dLbl.ZIndex = 4
	dLbl.Parent = dCard
	Theme.AddTextOutline(dLbl, 2.4, Theme.Palette.OutlineBlack)
	distLabel = dLbl

	local dTrack = Instance.new("Frame")
	dTrack.Position = UDim2.fromOffset(12, 53)
	dTrack.Size = UDim2.new(1, -24, 0, 12)
	dTrack.BackgroundColor3 = Color3.fromRGB(22, 26, 34)
	dTrack.BorderSizePixel = 0
	dTrack.ZIndex = 4
	dTrack.Parent = dCard
	Theme.AddCorner(dTrack, 6)
	Theme.AddBorderStroke(dTrack, Theme.Palette.OutlineBlack, 2.2, 0)

	local dFill = Instance.new("Frame")
	dFill.Size = UDim2.fromScale(0.2, 1)
	dFill.BackgroundColor3 = GameConfig.Colors.ExtractionPortal
	dFill.BorderSizePixel = 0
	dFill.ZIndex = 5
	dFill.Parent = dTrack
	Theme.AddCorner(dFill, 5)
	distFill = dFill

	-- 3. Studded Cartoon DASH [Q] & SLIDE [C / CTRL] Action Buttons
	local dBtn = Instance.new("TextButton")
	dBtn.Name = "DashActionButton"
	dBtn.AnchorPoint = Vector2.new(1, 1)
	dBtn.Position = UDim2.new(1, -18, 1, -176)
	dBtn.Size = UDim2.fromOffset(102, 58)
	dBtn.Text = ""
	dBtn.Visible = false
	dBtn.ZIndex = 2
	dBtn.Parent = gui
	Theme.StyleStudButton(
		dBtn,
		Theme.Palette.CyanTop,
		Theme.Palette.CyanBottom,
		Theme.Palette.OutlineCyan,
		11,
		0.42
	)
	dashButton = dBtn

	local dbTitle = Instance.new("TextLabel")
	dbTitle.Position = UDim2.fromOffset(0, 6)
	dbTitle.Size = UDim2.new(1, 0, 0, 28)
	dbTitle.BackgroundTransparency = 1
	dbTitle.Font = Enum.Font.FredokaOne
	dbTitle.Text = "DASH"
	dbTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	dbTitle.TextSize = 23
	dbTitle.ZIndex = 5
	dbTitle.Parent = dBtn
	Theme.AddTextOutline(dbTitle, 3.0, Theme.Palette.OutlineBlack)

	local dbSub = Instance.new("TextLabel")
	dbSub.Position = UDim2.fromOffset(0, 34)
	dbSub.Size = UDim2.new(1, 0, 0, 18)
	dbSub.BackgroundTransparency = 1
	dbSub.Font = Enum.Font.FredokaOne
	dbSub.Text = "[Q]"
	dbSub.TextColor3 = Color3.fromRGB(255, 245, 165)
	dbSub.TextSize = 14
	dbSub.ZIndex = 5
	dbSub.Parent = dBtn
	Theme.AddTextOutline(dbSub, 2.2, Theme.Palette.OutlineBlack)

	globalJanitor:Add(dBtn.Activated:Connect(function()
		MovementController.RequestDash()
	end))

	local sBtn = Instance.new("TextButton")
	sBtn.Name = "SlideActionButton"
	sBtn.AnchorPoint = Vector2.new(1, 1)
	sBtn.Position = UDim2.new(1, -18, 1, -108)
	sBtn.Size = UDim2.fromOffset(102, 58)
	sBtn.Text = ""
	sBtn.Visible = false
	sBtn.ZIndex = 2
	sBtn.Parent = gui
	Theme.StyleStudButton(
		sBtn,
		Theme.Palette.GoldTop,
		Theme.Palette.GoldBottom,
		Theme.Palette.OutlineGold,
		11,
		0.42
	)
	slideButton = sBtn

	local sbTitle = Instance.new("TextLabel")
	sbTitle.Position = UDim2.fromOffset(0, 6)
	sbTitle.Size = UDim2.new(1, 0, 0, 28)
	sbTitle.BackgroundTransparency = 1
	sbTitle.Font = Enum.Font.FredokaOne
	sbTitle.Text = "SLIDE"
	sbTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	sbTitle.TextSize = 23
	sbTitle.ZIndex = 5
	sbTitle.Parent = sBtn
	Theme.AddTextOutline(sbTitle, 3.0, Theme.Palette.OutlineBlack)

	local sbSub = Instance.new("TextLabel")
	sbSub.Position = UDim2.fromOffset(0, 34)
	sbSub.Size = UDim2.new(1, 0, 0, 18)
	sbSub.BackgroundTransparency = 1
	sbSub.Font = Enum.Font.FredokaOne
	sbSub.Text = "[C / CTRL]"
	sbSub.TextColor3 = Color3.fromRGB(255, 250, 220)
	sbSub.TextSize = 13
	sbSub.ZIndex = 5
	sbSub.Parent = sBtn
	Theme.AddTextOutline(sbSub, 2.2, Theme.Palette.OutlineBlack)

	globalJanitor:Add(sBtn.Activated:Connect(function()
		MovementController.RequestSlide()
	end))
end

local function updateHud()
	local tel = MovementController.GetTelemetry()
	local show = tel.InPupuMode and tel.InRunZone

	if flowCard then
		flowCard.Visible = show
	end
	if distCard then
		distCard.Visible = show
	end
	if dashButton then
		dashButton.Visible = tel.InPupuMode
	end
	if slideButton then
		slideButton.Visible = tel.InPupuMode
	end

	if not show then
		return
	end

	local tier = math.clamp(tel.FlowTier, 1, 3)
	local accent = FLOW_COLORS[tier] or FLOW_COLORS[1]

	if flowTitleLabel then
		flowTitleLabel.Text = string.format("FLOW %dx", tier)
		flowTitleLabel.TextColor3 = accent
	end
	if flowCardStroke then
		flowCardStroke.Color = accent
	end
	if flowStateLabel then
		flowStateLabel.Text = STATE_LABELS[tel.State] or "RUN"
		flowStateLabel.TextColor3 = if tel.State == "Stumbled"
			then Color3.fromRGB(255, 85, 85)
			else GameConfig.Colors.WallRun
	end
	if flowSpeedLabel then
		local role = if tel.IsCarrier then "CARRIER" else "CHASER"
		local char = localPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		local hyperTag = ""
		if root and root:IsA("BasePart") then
			local dist = math.max(0, GameConfig.WorldCoordinates.DropInStart.Z - root.Position.Z)
			local zIdx = math.clamp(
				math.floor(dist / GameConfig.GATE_INTERVAL_STUDS) + 1,
				1,
				#GameConfig.HyperSpeedZoneMultipliers
			)
			local zMult = GameConfig.HyperSpeedZoneMultipliers[zIdx] or 1.0
			if zMult > 1.01 then
				hyperTag = string.format(" · %.2fx", zMult)
			end
		end
		flowSpeedLabel.Text = string.format(
			"%d STUDS/S · %s%s",
			math.floor(tel.SpeedStudsPerSec + 0.5),
			role,
			hyperTag
		)
	end
	if flowBarFill then
		flowBarFill.Size = UDim2.fromScale(if tier > 1 then tel.FlowDecayAlpha else 0.08, 1)
		flowBarFill.BackgroundColor3 = accent
	end

	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		local dist, nextLabel, fallbackBiome, nextMult, nextColor =
			getNextAheadPortalInfo(root.Position)
		local liveBiome, liveBiomeColor = getCurrentRandomizedBiome(root.Position.Z)
		local biomeName = liveBiome or fallbackBiome
		local biomeColor = liveBiomeColor or nextColor
		local totalLen = GameConfig.WorldCoordinates.TrackTotalLengthStuds
		local ranStuds =
			math.clamp(GameConfig.WorldCoordinates.DropInStart.Z - root.Position.Z, 0, totalLen)
		if distBiomeLabel then
			distBiomeLabel.Text = "ZONE: " .. string.upper(biomeName)
			distBiomeLabel.TextColor3 = biomeColor
		end
		if distCardStroke then
			distCardStroke.Color = biomeColor
		end
		if distLabel then
			local shortName = string.gsub(nextLabel, " %b()", "")
			distLabel.Text = string.format(
				"NEXT: %s (%.2fx) · %dm",
				shortName,
				nextMult,
				math.floor(dist + 0.5)
			)
			distLabel.TextColor3 = nextColor
		end
		if distFill then
			local progress = math.clamp(ranStuds / math.max(1, totalLen), 0.04, 1)
			distFill.Size = UDim2.fromScale(progress, 1)
			distFill.BackgroundColor3 = nextColor
		end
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
		if accum < 0.05 then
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
