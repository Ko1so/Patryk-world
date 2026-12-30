--!strict
-- M11-04 / M11-05 / M19-07 / M19-08 Client Controller: LobbyConversionController (Order = 63).
--   1. Floats & rotates prebuilt 3D Egg Showcases (Brainrot & Festive only) atop StarterPackPedestal
--      with zero RenderStepped Instance creation.
--   2. Wires StarterPackPedestal, DailySpinStand, and ServerBoostTotem ProximityPrompts.
--   3. Animates the ServerBoostTotem apex crystal, halo, dual sky-pillar energy beams, orbiting
--      rings, rising sparks, and activation shockwave whenever 2x Server Luck or 2x Server Cash
--      is running (respects LowDetail setting).
--   4. Shows a live ServerBoostPill with per-boost sponsor credits from Workspace attributes.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local EggModelFactory = require(UtilsFolder:WaitForChild("EggModelFactory") :: ModuleScript)
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local ControllersFolder = ClientRoot:WaitForChild("Controllers")
local DailyHubController =
	require(ControllersFolder:WaitForChild("DailyHubController") :: ModuleScript)
local MonetizationDockController =
	require(ControllersFolder:WaitForChild("MonetizationDockController") :: ModuleScript)
local SettingsController =
	require(ControllersFolder:WaitForChild("SettingsController") :: ModuleScript)
local StationPromptController =
	require(ControllersFolder:WaitForChild("StationPromptController") :: ModuleScript)
local UIFolder = ClientRoot:WaitForChild("UI")
local HubState = require(UIFolder:WaitForChild("Hub"):WaitForChild("HubState") :: ModuleScript)
local ExclusiveShopView = require(UIFolder:WaitForChild("ExclusiveShopView") :: ModuleScript)
local LobbyDock = require(UIFolder:WaitForChild("LobbyDock") :: ModuleScript)
local ServerBoostView = require(UIFolder:WaitForChild("ServerBoostView") :: ModuleScript)
local StarterPackView = require(UIFolder:WaitForChild("StarterPackView") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type ShowcaseEgg = {
	Model: Model,
	SubParts: { EggModelFactory.EggSubPartOffset },
}

type TotemRig = {
	Model: Instance,
	OriginPos: Vector3,
	Crystal: BasePart?,
	CrystalBase: CFrame?,
	CrystalInner: BasePart?,
	CrystalInnerBase: CFrame?,
	Halo: BasePart?,
	HaloBase: CFrame?,
	BeamCore: Beam,
	BeamAura: Beam,
	OrbitRingA: Part,
	OrbitRingB: Part,
	ShockRing: Part,
	Sparks: ParticleEmitter,
	VfxFolder: Folder,
}

-- Only the eggs that are actually inside StarterPack99
local SHOWCASE_CYCLE: { EggRarity } = { "Brainrot", "Festive" }
local CYCLE_SECONDS = 4.5
local SPARK_TEX = "rbxasset://textures/particles/sparkles_main.dds"
local LUCK_COLOR = Color3.fromRGB(76, 250, 142)
local LUCK_ACCENT = Color3.fromRGB(58, 232, 255)
local CASH_COLOR = Color3.fromRGB(255, 214, 54)
local CASH_ACCENT = Color3.fromRGB(255, 246, 168)
local WHITE = Color3.fromRGB(255, 255, 255)

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local showcaseAnchor: BasePart? = nil
local showcasePrompt: ProximityPrompt? = nil
local showcaseEggs: { ShowcaseEgg } = {}
local showcaseIdx = 1

local totemRigs: { [Instance]: TotemRig } = {}
local shockwaveClock = -1
local lastKnownLuckUntil = 0
local lastKnownCashUntil = 0
local lowDetailEnabled = false

local boostBanner: Frame? = nil
local boostLabel: TextLabel? = nil
local initialized = false

local function readAttrNumber(inst: Instance, name: string): number
	local value = inst:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function readAttrString(inst: Instance, name: string): string
	local value = inst:GetAttribute(name)
	return if typeof(value) == "string" then value else ""
end

local function clearShowcaseEggs()
	for _, entry in showcaseEggs do
		entry.Model:Destroy()
	end
	table.clear(showcaseEggs)
end

local function showShowcaseIndex(index: number)
	local anchor = showcaseAnchor
	local targetParent = if anchor then anchor.Parent else nil
	for i, entry in showcaseEggs do
		entry.Model.Parent = if i == index then targetParent else nil
	end
end

local function buildShowcaseEggs()
	clearShowcaseEggs()
	local anchor = showcaseAnchor
	if not anchor or not anchor.Parent then
		return
	end
	for _, rarity in SHOWCASE_CYCLE do
		local built = EggModelFactory.BuildEggModel(rarity, {
			Name = "StarterPedestalDisplayEgg_" .. rarity,
			Scale = 1.55,
			CFrame = anchor.CFrame + Vector3.new(0, 4.0, 0),
			Anchored = true,
			AllowTouch = false,
			IsCarried = false,
			IncludeGlow = false, -- its light would tint the whole plaza
		})
		table.insert(showcaseEggs, {
			Model = built.Model,
			SubParts = built.SubParts,
		})
	end
	showcaseIdx = 1
	showShowcaseIndex(showcaseIdx)
end

local function refreshPedestalPrompt()
	local prompt = showcasePrompt
	if not prompt or not prompt.Parent then
		return
	end
	local inTutorial = localPlayer:GetAttribute("IsInFTUE") == true
	prompt.Enabled = not inTutorial
	if localPlayer:GetAttribute("StarterPackOwned") == true then
		prompt.ActionText = "Open Offers"
		prompt.ObjectText = "Starter Pack Owned"
	elseif
		localPlayer:GetAttribute("PaidRandomItemsChecked") == true
		and localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false
	then
		prompt.ActionText = "View Exclusive Pets"
		prompt.ObjectText = "Starter Pack"
	else
		prompt.ActionText = "View Starter Pack"
		prompt.ObjectText = "Starter Pack"
	end
end

-- The pedestal's parts stream in after the pedestal itself, and can stream out and back in later
local function bindStarterPedestal(pedestal: Instance)
	local function useAnchor(child: Instance)
		if child.Name == "ShowcaseAnchor" and child:IsA("BasePart") then
			showcaseAnchor = child
			buildShowcaseEggs()
			local prompt = child:FindFirstChildOfClass("ProximityPrompt")
			if prompt then
				showcasePrompt = prompt
				refreshPedestalPrompt()
			end
			globalJanitor:Add(child.ChildAdded:Connect(function(nested: Instance)
				if nested:IsA("ProximityPrompt") then
					showcasePrompt = nested
					refreshPedestalPrompt()
				end
			end))
		end
	end
	globalJanitor:Add(pedestal.ChildAdded:Connect(useAnchor))
	for _, child in pedestal:GetChildren() do
		useAnchor(child)
	end
end

local function makeVfxPart(
	parent: Instance,
	name: string,
	size: Vector3,
	shape: Enum.PartType?,
	color: Color3
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Neon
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

local function destroyTotemRig(totem: Instance)
	local rig = totemRigs[totem]
	if rig then
		rig.VfxFolder:Destroy()
		totemRigs[totem] = nil
	end
end

local function buildTotemRig(totem: Instance)
	if totemRigs[totem] then
		return
	end
	local crystal = totem:FindFirstChild("ApexCrystal")
	local base = totem:FindFirstChild("TotemBase")
	local anchorPart = if crystal and crystal:IsA("BasePart")
		then crystal
		elseif base and base:IsA("BasePart") then base
		else nil
	if not anchorPart then
		return
	end

	local originPos = if base and base:IsA("BasePart")
		then base.Position - Vector3.new(0, base.Size.Y * 0.5, 0)
		else anchorPart.Position - Vector3.new(0, 20, 0)
	local crystalPos = if crystal and crystal:IsA("BasePart")
		then crystal.Position
		else originPos + Vector3.new(0, 20, 0)

	local vfxFolder = Instance.new("Folder")
	vfxFolder.Name = "BoostTotemClientVFX"
	vfxFolder.Parent = totem

	local beamAnchor = makeVfxPart(vfxFolder, "BeamAnchor", Vector3.one, nil, WHITE)
	beamAnchor.CFrame = CFrame.new(crystalPos)

	local attBottom = Instance.new("Attachment")
	attBottom.Position = Vector3.zero
	attBottom.Axis = Vector3.new(0, 1, 0)
	attBottom.Parent = beamAnchor

	local attTop = Instance.new("Attachment")
	attTop.Position = Vector3.new(0, 220, 0)
	attTop.Axis = Vector3.new(0, 1, 0)
	attTop.Parent = beamAnchor

	local function createSkyBeam(
		name: string,
		width0: number,
		width1: number,
		trans0: number,
		transMid: number
	): Beam
		local beam = Instance.new("Beam")
		beam.Name = name
		beam.Attachment0 = attBottom
		beam.Attachment1 = attTop
		beam.Width0 = width0
		beam.Width1 = width1
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Segments = 16
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, trans0),
			NumberSequenceKeypoint.new(0.45, transMid),
			NumberSequenceKeypoint.new(0.82, math.min(0.95, transMid + 0.34)),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Enabled = false
		beam.Parent = beamAnchor
		return beam
	end

	local beamCore = createSkyBeam("BoostSkyBeamCore", 3.6, 5.2, 0.08, 0.28)
	local beamAura = createSkyBeam("BoostSkyBeamAura", 9.0, 15.5, 0.42, 0.68)

	local orbitRingA = makeVfxPart(
		vfxFolder,
		"BoostOrbitRingA",
		Vector3.new(0.32, 11.5, 11.5),
		Enum.PartType.Cylinder,
		LUCK_COLOR
	)
	local orbitRingB = makeVfxPart(
		vfxFolder,
		"BoostOrbitRingB",
		Vector3.new(0.28, 15.0, 15.0),
		Enum.PartType.Cylinder,
		CASH_COLOR
	)
	local shockRing = makeVfxPart(
		vfxFolder,
		"BoostShockRing",
		Vector3.new(0.35, 14, 14),
		Enum.PartType.Cylinder,
		CASH_COLOR
	)

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "BoostSkySparks"
	sparks.Texture = SPARK_TEX
	sparks.Color = ColorSequence.new(WHITE, CASH_COLOR)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.05),
		NumberSequenceKeypoint.new(0.7, 0.55),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.8, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	sparks.Lifetime = NumberRange.new(2.0, 3.6)
	sparks.Rate = 38
	sparks.Speed = NumberRange.new(24, 48)
	sparks.SpreadAngle = Vector2.new(26, 26)
	sparks.Acceleration = Vector3.new(0, 14, 0)
	sparks.RotSpeed = NumberRange.new(-150, 150)
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.Enabled = false
	sparks.Parent = beamAnchor

	local crystalPart = if crystal and crystal:IsA("BasePart") then crystal else nil
	local inner = totem:FindFirstChild("ApexCrystalInner")
	local innerPart = if inner and inner:IsA("BasePart") then inner else nil
	local halo = totem:FindFirstChild("ApexHalo")
	local haloPart = if halo and halo:IsA("BasePart") then halo else nil

	totemRigs[totem] = {
		Model = totem,
		OriginPos = originPos,
		Crystal = crystalPart,
		CrystalBase = if crystalPart then crystalPart.CFrame else nil,
		CrystalInner = innerPart,
		CrystalInnerBase = if innerPart then innerPart.CFrame else nil,
		Halo = haloPart,
		HaloBase = if haloPart then haloPart.CFrame else nil,
		BeamCore = beamCore,
		BeamAura = beamAura,
		OrbitRingA = orbitRingA,
		OrbitRingB = orbitRingB,
		ShockRing = shockRing,
		Sparks = sparks,
		VfxFolder = vfxFolder,
	}
end

local function bindBoostTotem(totem: Instance)
	buildTotemRig(totem)
	globalJanitor:Add(totem.ChildAdded:Connect(function(child: Instance)
		if
			child.Name == "ApexCrystal"
			or child.Name == "ApexCrystalInner"
			or child.Name == "ApexHalo"
			or child.Name == "TotemBase"
		then
			task.defer(function()
				if totem.Parent then
					destroyTotemRig(totem)
					buildTotemRig(totem)
				end
			end)
		end
	end))
end

local function buildBoostPill()
	local pill, label = LobbyDock.AddPill("ServerBoostPill", 1, Theme.Palette.GoldTop)
	boostBanner = pill
	boostLabel = label
end

local function formatTimer(sec: number): string
	local s = math.max(0, math.ceil(sec))
	return string.format("%02d:%02d", math.floor(s / 60), s % 60)
end

local function triggerShockwave()
	shockwaveClock = 0
	for _, rig in totemRigs do
		if not lowDetailEnabled and rig.Sparks.Parent then
			rig.Sparks:Emit(40)
		end
	end
end

local function updateTotemVisuals(
	nowClock: number,
	dt: number,
	luckActive: boolean,
	cashActive: boolean
)
	local anyActive = luckActive or cashActive
	local primaryColor = if luckActive and cashActive
		then CASH_COLOR:Lerp(LUCK_COLOR, 0.5 + 0.5 * math.sin(nowClock * 2.2))
		elseif cashActive then CASH_COLOR
		else LUCK_COLOR
	local secondaryColor = if luckActive and cashActive
		then LUCK_ACCENT
		elseif cashActive then CASH_ACCENT
		else LUCK_ACCENT

	if shockwaveClock >= 0 then
		shockwaveClock += dt
		if shockwaveClock > 1.35 then
			shockwaveClock = -1
		end
	end

	for totem, rig in totemRigs do
		if totem.Parent == nil then
			destroyTotemRig(totem)
			continue
		end

		-- Gentle idle float & spin; energized faster spin when a boost is running
		local spinSpeed = if anyActive then 2.4 else 0.75
		local bobY = math.sin(nowClock * (if anyActive then 3.2 else 1.7))
			* (if anyActive then 0.65 else 0.35)

		if rig.Crystal and rig.Crystal.Parent and rig.CrystalBase then
			rig.Crystal.CFrame = CFrame.new(rig.CrystalBase.Position + Vector3.new(0, bobY, 0))
				* CFrame.Angles(math.rad(45), nowClock * spinSpeed, math.rad(45))
			if anyActive then
				rig.Crystal.Color = primaryColor
			end
		end
		if rig.CrystalInner and rig.CrystalInner.Parent and rig.CrystalInnerBase then
			rig.CrystalInner.CFrame = CFrame.new(
				rig.CrystalInnerBase.Position + Vector3.new(0, bobY, 0)
			) * CFrame.Angles(0, -nowClock * spinSpeed * 1.3, 0)
			if anyActive then
				rig.CrystalInner.Color = secondaryColor
			end
		end
		if rig.Halo and rig.Halo.Parent and rig.HaloBase then
			rig.Halo.CFrame = CFrame.new(rig.HaloBase.Position + Vector3.new(0, bobY * 0.7, 0))
				* CFrame.Angles(
					math.rad(18 + math.sin(nowClock * 1.6) * 10),
					nowClock * (if anyActive then 1.8 else 0.5),
					math.rad(90)
				)
			if anyActive then
				rig.Halo.Color = secondaryColor
			end
		end

		-- Sky energy pillar beams
		rig.BeamCore.Enabled = anyActive
		rig.BeamAura.Enabled = anyActive and not lowDetailEnabled
		if anyActive then
			local pulse = 0.5 + 0.5 * math.sin(nowClock * 4.5)
			rig.BeamCore.Color = ColorSequence.new(WHITE, primaryColor)
			rig.BeamAura.Color = ColorSequence.new(primaryColor, secondaryColor)
			rig.BeamCore.Width0 = 3.8 + 1.1 * pulse
			rig.BeamCore.Width1 = 6.2 + 2.0 * pulse
			rig.BeamAura.Width0 = 9.0 + 2.4 * pulse
			rig.BeamAura.Width1 = 16.0 + 4.5 * pulse
		end

		-- Counter-rotating orbit energy rings
		local showRings = anyActive and not lowDetailEnabled
		local apexPos = if rig.CrystalBase
			then rig.CrystalBase.Position + Vector3.new(0, bobY, 0)
			else rig.OriginPos + Vector3.new(0, 20 + bobY, 0)
		if showRings then
			rig.OrbitRingA.Transparency = 0.35
			rig.OrbitRingA.Color = primaryColor
			rig.OrbitRingA.CFrame = CFrame.new(apexPos)
				* CFrame.Angles(math.rad(34), nowClock * 1.9, math.rad(90))
			rig.OrbitRingB.Transparency = 0.48
			rig.OrbitRingB.Color = secondaryColor
			rig.OrbitRingB.CFrame = CFrame.new(apexPos)
				* CFrame.Angles(math.rad(-34), -nowClock * 1.4, math.rad(90))
		else
			rig.OrbitRingA.Transparency = 1
			rig.OrbitRingB.Transparency = 1
		end

		-- Rising sparks
		rig.Sparks.Enabled = anyActive and not lowDetailEnabled
		if anyActive then
			rig.Sparks.Color = ColorSequence.new(WHITE, primaryColor)
		end

		-- Expanding floor shockwave burst on boost activation
		if shockwaveClock >= 0 and not lowDetailEnabled then
			local t = math.clamp(shockwaveClock / 1.35, 0, 1)
			local eased = 1 - (1 - t) * (1 - t)
			local diameter = 14 + eased * 68
			rig.ShockRing.Size = Vector3.new(0.35, diameter, diameter)
			rig.ShockRing.CFrame = CFrame.new(rig.OriginPos + Vector3.new(0, 0.3, 0))
				* CFrame.Angles(0, 0, math.rad(90))
			rig.ShockRing.Color = primaryColor
			rig.ShockRing.Transparency = 0.15 + eased * 0.85
		else
			rig.ShockRing.Transparency = 1
		end
	end
end

local LobbyConversionController = {
	Order = 63,
}

function LobbyConversionController.Init()
	if initialized then
		return
	end
	initialized = true
	buildBoostPill()
	SettingsController.Observe("LowDetail", function(value: any)
		lowDetailEnabled = value == true
	end)
end

function LobbyConversionController.Start()
	for _, ped in CollectionService:GetTagged("StarterPackPedestal") do
		bindStarterPedestal(ped)
	end
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal("StarterPackPedestal"):Connect(bindStarterPedestal)
	)

	for _, totem in CollectionService:GetTagged("ServerBoostTotem") do
		bindBoostTotem(totem)
	end
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal("ServerBoostTotem"):Connect(bindBoostTotem)
	)
	globalJanitor:Add(
		CollectionService:GetInstanceRemovedSignal("ServerBoostTotem"):Connect(destroyTotemRig)
	)

	StationPromptController.Bind("DailySpinStand", DailyHubController.OpenWheel)
	StationPromptController.Bind("ServerBoostTotem", ServerBoostView.Open)
	StationPromptController.Bind("StarterPackPedestal", function()
		if localPlayer:GetAttribute("IsInFTUE") == true then
			return
		end
		if localPlayer:GetAttribute("StarterPackOwned") == true then
			MonetizationDockController.OpenOffers()
		elseif
			localPlayer:GetAttribute("PaidRandomItemsChecked") == true
			and localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false
		then
			ExclusiveShopView.Open()
		else
			StarterPackView.Open()
		end
	end)

	for _, attr in
		{ "IsInFTUE", "StarterPackOwned", "PaidRandomItemsRestricted", "PaidRandomItemsChecked" }
	do
		globalJanitor:Add(
			localPlayer:GetAttributeChangedSignal(attr):Connect(refreshPedestalPrompt)
		)
	end

	-- Trigger activation shockwave whenever a server boost is newly started or extended
	local function checkBoostExtended()
		local luckUntil = readAttrNumber(Workspace, "ServerLuckBoostUntil")
		local cashUntil = readAttrNumber(Workspace, "ServerCashBoostUntil")
		if luckUntil > lastKnownLuckUntil + 5 or cashUntil > lastKnownCashUntil + 5 then
			triggerShockwave()
		end
		lastKnownLuckUntil = luckUntil
		lastKnownCashUntil = cashUntil
	end
	lastKnownLuckUntil = readAttrNumber(Workspace, "ServerLuckBoostUntil")
	lastKnownCashUntil = readAttrNumber(Workspace, "ServerCashBoostUntil")
	globalJanitor:Add(
		Workspace:GetAttributeChangedSignal("ServerLuckBoostUntil"):Connect(checkBoostExtended)
	)
	globalJanitor:Add(
		Workspace:GetAttributeChangedSignal("ServerCashBoostUntil"):Connect(checkBoostExtended)
	)

	-- Keep listener harmlessly connected for compatibility
	local boostRemote = Remotes.WaitForEvent(Remotes.EventNames.ServerBoostSync, 10)
	if boostRemote then
		globalJanitor:Add(boostRemote.OnClientEvent:Connect(function()
			checkBoostExtended()
		end))
	end

	-- Cycle the two prebuilt showcase eggs outside RenderStepped (zero frame-loop allocations)
	globalJanitor:Add(task.spawn(function()
		while true do
			task.wait(CYCLE_SECONDS)
			if #showcaseEggs > 1 and showcaseAnchor and showcaseAnchor.Parent then
				showcaseIdx = (showcaseIdx % #showcaseEggs) + 1
				showShowcaseIndex(showcaseIdx)
			end
		end
	end))

	globalJanitor:Add(RunService.RenderStepped:Connect(function(dt: number)
		local nowClock = os.clock()
		local nowServer = HubState.GetServerTime()

		-- 1. Rotate & float active prebuilt 3D Showcase Egg on StarterPackPedestal
		local anchor = showcaseAnchor
		local activeEgg = showcaseEggs[showcaseIdx]
		if anchor and anchor.Parent and activeEgg then
			local bobY = math.sin(nowClock * 2.4) * 0.45
			local rootCf = CFrame.new(anchor.Position + Vector3.new(0, 3.8 + bobY, 0))
				* CFrame.Angles(0, nowClock * 1.1, 0)
			for _, sub in activeEgg.SubParts do
				if sub.Part.Parent then
					sub.Part.CFrame = rootCf * sub.Offset
				end
			end
		end

		-- 2. Live server boost state & epic totem 3D VFX
		local luckRem = math.max(0, readAttrNumber(Workspace, "ServerLuckBoostUntil") - nowServer)
		local cashRem = math.max(0, readAttrNumber(Workspace, "ServerCashBoostUntil") - nowServer)
		updateTotemVisuals(nowClock, dt, luckRem > 0, cashRem > 0)

		-- 3. Live server boost pill (per-boost sponsor credits & PHONK 2x Cash included!)
		if boostBanner and boostLabel then
			if luckRem > 0 or cashRem > 0 then
				boostBanner.Visible = true
				local luckSponsor = readAttrString(Workspace, "ServerLuckSponsor")
				local cashSponsor = readAttrString(Workspace, "ServerCashSponsor")
				local parts: { string } = {}
				if luckRem > 0 then
					local by = if #luckSponsor > 0 then " (" .. luckSponsor .. ")" else ""
					table.insert(parts, "2x SERVER LUCK " .. formatTimer(luckRem) .. by)
				end
				if cashRem > 0 then
					local by = if #cashSponsor > 0 then " (" .. cashSponsor .. ")" else ""
					table.insert(parts, "2x SERVER CASH " .. formatTimer(cashRem) .. by)
				end
				boostLabel.Text = table.concat(parts, "  |  ")
			else
				boostBanner.Visible = false
			end
		end
	end))
end

function LobbyConversionController.Cleanup()
	globalJanitor:Cleanup()
	clearShowcaseEggs()
	for totem in totemRigs do
		destroyTotemRig(totem)
	end
	showcasePrompt = nil
end

return table.freeze(LobbyConversionController)
