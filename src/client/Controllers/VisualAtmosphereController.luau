--!strict
-- [DEV 1] M13-01: Priority-Stack Client VisualAtmosphereController (Order = 74).
-- Drives Lighting & Post-Processing cleanly with zero flicker and zero tug-of-war:
--   Priority 1 (Highest): SpaceBiomeOverride — yields 100% to SkyBiomeController during Space Jump
--                         (IsSpaceLaunching() or altitude > 125) and smoothly blends back on landing!
--   Priority 2:           ActiveLiveEvent — 2.5s TweenService transitions (cancelling prior tweens!)
--                         for KapustochkaMeteorShower and BrainrotInvasion / PhonkFever.
--   Priority 3 (Default): LobbyDefault — Top-100 Vibrant Stylized sunny baseline (Threshold = 1.25).
-- Zero-conflict design: never edits SkyBiomeController.luau or SkyBiomeConfig.luau!

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local SettingsController = require(script.Parent:WaitForChild("SettingsController") :: ModuleScript)
local SkyBiomeController = require(script.Parent:WaitForChild("SkyBiomeController") :: ModuleScript)

type AtmospherePreset = {
	Name: string,
	Brightness: number,
	ExposureCompensation: number,
	ClockTime: number,
	Ambient: Color3,
	OutdoorAmbient: Color3,
	ColorShiftTop: Color3,
	BloomThreshold: number,
	BloomIntensity: number,
	BloomSize: number,
	ColorBrightness: number,
	Contrast: number,
	Saturation: number,
	TintColor: Color3,
	AtmoDensity: number,
	AtmoOffset: number,
	AtmoColor: Color3,
	AtmoDecay: Color3,
	AtmoGlare: number,
	AtmoHaze: number,
	SunRaysIntensity: number,
	SunRaysSpread: number,
}

local BLOOM_NAME = "StylizedBloom"
local COLOR_NAME = "StylizedColor"
local ATMOSPHERE_NAME = "StylizedAtmosphere"
local SUNRAYS_NAME = "StylizedSunRays"
local RENDER_STEP_NAME = "PupuVisualAtmospherePriority"
local SPACE_OVERRIDE_ALTITUDE_Y = 125
local EVENT_TWEEN_SECONDS = 2.5
local LANDING_RETURN_SECONDS = 1.15
-- 0 = knife-sharp, 1 = very blurred. Needs shadow maps: LightingStyle Realistic, or Soft together with
-- PrioritizeLightingQuality (set in the place). Keep in step with VisualAtmosphereService.
local SHADOW_SOFTNESS = 0.6

-- Low afternoon sun gives the walls and trees a lit side; the light blue ambient fills their shadows.
-- Contrast stays low and ColorBrightness lifts the blacks on purpose: more contrast turns the running
-- surface of ShadowRealm and Hell black. Keep in step with VisualAtmosphereService.
local PRESET_LOBBY_DEFAULT: AtmospherePreset = table.freeze({
	Name = "LobbyDefault",
	Brightness = 2.0,
	ExposureCompensation = -0.10,
	ClockTime = 15.7,
	Ambient = Color3.fromRGB(145, 172, 210),
	OutdoorAmbient = Color3.fromRGB(155, 182, 220),
	ColorShiftTop = Color3.fromRGB(255, 238, 205),
	BloomThreshold = 1.25,
	BloomIntensity = 0.38,
	BloomSize = 20,
	ColorBrightness = 0.03,
	Contrast = 0.08,
	Saturation = 0.23,
	TintColor = Color3.fromRGB(255, 250, 244),
	AtmoDensity = 0.20,
	AtmoOffset = 0.25,
	AtmoColor = Color3.fromRGB(190, 226, 255),
	AtmoDecay = Color3.fromRGB(255, 238, 215),
	AtmoGlare = 0.20,
	AtmoHaze = 1.15,
	SunRaysIntensity = 0.05,
	SunRaysSpread = 0.70,
})

local PRESET_METEOR_SHOWER: AtmospherePreset = table.freeze({
	Name = "KapustochkaMeteorShower",
	Brightness = 2.2,
	ExposureCompensation = -0.10,
	ClockTime = 16.7,
	Ambient = Color3.fromRGB(128, 160, 150),
	OutdoorAmbient = Color3.fromRGB(142, 174, 160),
	ColorShiftTop = Color3.fromRGB(240, 255, 218),
	BloomThreshold = 1.25,
	BloomIntensity = 0.55,
	BloomSize = 22,
	ColorBrightness = 0.03,
	Contrast = 0.08,
	Saturation = 0.24,
	TintColor = Color3.fromRGB(240, 255, 230),
	AtmoDensity = 0.26,
	AtmoOffset = 0.24,
	AtmoColor = Color3.fromRGB(220, 245, 200),
	AtmoDecay = Color3.fromRGB(255, 232, 195),
	AtmoGlare = 0.26,
	AtmoHaze = 1.35,
	SunRaysIntensity = 0.12,
	SunRaysSpread = 0.75,
})

-- Night comes from the sky (ClockTime) and the violet tint, not from dark ambient: the moon adds little
-- light, so ambient alone has to keep the running surface of ShadowRealm readable.
local PRESET_PHONK_INVASION: AtmospherePreset = table.freeze({
	Name = "BrainrotInvasion",
	Brightness = 1.85,
	ExposureCompensation = -0.10,
	ClockTime = 20.5,
	Ambient = Color3.fromRGB(128, 112, 178),
	OutdoorAmbient = Color3.fromRGB(144, 126, 198),
	ColorShiftTop = Color3.fromRGB(215, 185, 255),
	BloomThreshold = 1.25,
	BloomIntensity = 0.60,
	BloomSize = 24,
	ColorBrightness = 0.03,
	Contrast = 0.08,
	Saturation = 0.24,
	TintColor = Color3.fromRGB(246, 236, 255),
	AtmoDensity = 0.30,
	AtmoOffset = 0.22,
	AtmoColor = Color3.fromRGB(130, 75, 220),
	AtmoDecay = Color3.fromRGB(185, 90, 255),
	AtmoGlare = 0.18,
	AtmoHaze = 1.55,
	SunRaysIntensity = 0.04,
	SunRaysSpread = 0.65,
})

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local cachedRoot: BasePart? = nil
local cachedBloom: BloomEffect? = nil
local cachedColor: ColorCorrectionEffect? = nil
local cachedAtmo: Atmosphere? = nil
local cachedSunRays: SunRaysEffect? = nil

-- Lightweight proxy ValueObjects tweened cleanly by TweenService so Priority 2/3
-- never fight SkyBiomeController's ground lerp and always cancel prior tweens cleanly!
local proxyFolder: Folder? = nil
local numProxies: { [string]: NumberValue } = {}
local colProxies: { [string]: Color3Value } = {}
local activeTweens: { Tween } = {}

local activePresetName = ""
local wasSpaceOverride = false
local renderStepBound = false
local initialized = false

local function ensureNamedEffect(className: string, name: string): Instance
	local found = Lighting:FindFirstChild(name)
	if found and found.ClassName == className then
		return found
	end
	local byClass = Lighting:FindFirstChildOfClass(className)
	if byClass then
		return byClass
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = Lighting
	return created
end

local function refreshEffectRefs()
	cachedBloom = ensureNamedEffect("BloomEffect", BLOOM_NAME) :: BloomEffect
	cachedColor = ensureNamedEffect("ColorCorrectionEffect", COLOR_NAME) :: ColorCorrectionEffect
	cachedAtmo = ensureNamedEffect("Atmosphere", ATMOSPHERE_NAME) :: Atmosphere
	cachedSunRays = ensureNamedEffect("SunRaysEffect", SUNRAYS_NAME) :: SunRaysEffect
end

local function cancelActiveTweens()
	for _, tw in activeTweens do
		tw:Cancel()
	end
	table.clear(activeTweens)
end

local function makeNumProxy(parent: Instance, key: string, initial: number): NumberValue
	local nv = Instance.new("NumberValue")
	nv.Name = key
	nv.Value = initial
	nv.Parent = parent
	numProxies[key] = nv
	return nv
end

local function makeColProxy(parent: Instance, key: string, initial: Color3): Color3Value
	local cv = Instance.new("Color3Value")
	cv.Name = key
	cv.Value = initial
	cv.Parent = parent
	colProxies[key] = cv
	return cv
end

local function buildProxies(initial: AtmospherePreset)
	if proxyFolder then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "VisualAtmosphereProxies"
	proxyFolder = folder
	globalJanitor:Add(folder)

	makeNumProxy(folder, "Brightness", initial.Brightness)
	makeNumProxy(folder, "ExposureCompensation", initial.ExposureCompensation)
	makeNumProxy(folder, "ClockTime", initial.ClockTime)
	makeNumProxy(folder, "BloomThreshold", initial.BloomThreshold)
	makeNumProxy(folder, "BloomIntensity", initial.BloomIntensity)
	makeNumProxy(folder, "BloomSize", initial.BloomSize)
	makeNumProxy(folder, "ColorBrightness", initial.ColorBrightness)
	makeNumProxy(folder, "Contrast", initial.Contrast)
	makeNumProxy(folder, "Saturation", initial.Saturation)
	makeNumProxy(folder, "AtmoDensity", initial.AtmoDensity)
	makeNumProxy(folder, "AtmoOffset", initial.AtmoOffset)
	makeNumProxy(folder, "AtmoGlare", initial.AtmoGlare)
	makeNumProxy(folder, "AtmoHaze", initial.AtmoHaze)
	makeNumProxy(folder, "SunRaysIntensity", initial.SunRaysIntensity)
	makeNumProxy(folder, "SunRaysSpread", initial.SunRaysSpread)

	makeColProxy(folder, "Ambient", initial.Ambient)
	makeColProxy(folder, "OutdoorAmbient", initial.OutdoorAmbient)
	makeColProxy(folder, "ColorShiftTop", initial.ColorShiftTop)
	makeColProxy(folder, "TintColor", initial.TintColor)
	makeColProxy(folder, "AtmoColor", initial.AtmoColor)
	makeColProxy(folder, "AtmoDecay", initial.AtmoDecay)
end

local function snapshotLiveLightingIntoProxies()
	refreshEffectRefs()
	numProxies.Brightness.Value = Lighting.Brightness
	numProxies.ExposureCompensation.Value = Lighting.ExposureCompensation
	numProxies.ClockTime.Value = Lighting.ClockTime
	colProxies.Ambient.Value = Lighting.Ambient
	colProxies.OutdoorAmbient.Value = Lighting.OutdoorAmbient
	colProxies.ColorShiftTop.Value = Lighting.ColorShift_Top

	if cachedBloom then
		numProxies.BloomThreshold.Value = cachedBloom.Threshold
		numProxies.BloomIntensity.Value = cachedBloom.Intensity
		numProxies.BloomSize.Value = cachedBloom.Size
	end
	if cachedColor then
		numProxies.ColorBrightness.Value = cachedColor.Brightness
		numProxies.Contrast.Value = cachedColor.Contrast
		numProxies.Saturation.Value = cachedColor.Saturation
		colProxies.TintColor.Value = cachedColor.TintColor
	end
	if cachedAtmo then
		numProxies.AtmoDensity.Value = cachedAtmo.Density
		numProxies.AtmoOffset.Value = cachedAtmo.Offset
		numProxies.AtmoGlare.Value = cachedAtmo.Glare
		numProxies.AtmoHaze.Value = cachedAtmo.Haze
		colProxies.AtmoColor.Value = cachedAtmo.Color
		colProxies.AtmoDecay.Value = cachedAtmo.Decay
	end
	if cachedSunRays then
		numProxies.SunRaysIntensity.Value = cachedSunRays.Intensity
		numProxies.SunRaysSpread.Value = cachedSunRays.Spread
	end
end

local function transitionToPreset(preset: AtmospherePreset, duration: number)
	cancelActiveTweens()
	activePresetName = preset.Name

	local numTargets: { [string]: number } = {
		Brightness = preset.Brightness,
		ExposureCompensation = preset.ExposureCompensation,
		ClockTime = preset.ClockTime,
		BloomThreshold = preset.BloomThreshold,
		BloomIntensity = preset.BloomIntensity,
		BloomSize = preset.BloomSize,
		ColorBrightness = preset.ColorBrightness,
		Contrast = preset.Contrast,
		Saturation = preset.Saturation,
		AtmoDensity = preset.AtmoDensity,
		AtmoOffset = preset.AtmoOffset,
		AtmoGlare = preset.AtmoGlare,
		AtmoHaze = preset.AtmoHaze,
		SunRaysIntensity = preset.SunRaysIntensity,
		SunRaysSpread = preset.SunRaysSpread,
	}
	local colTargets: { [string]: Color3 } = {
		Ambient = preset.Ambient,
		OutdoorAmbient = preset.OutdoorAmbient,
		ColorShiftTop = preset.ColorShiftTop,
		TintColor = preset.TintColor,
		AtmoColor = preset.AtmoColor,
		AtmoDecay = preset.AtmoDecay,
	}

	if duration <= 0.01 then
		for k, val in numTargets do
			numProxies[k].Value = val
		end
		for k, col in colTargets do
			colProxies[k].Value = col
		end
		return
	end

	local tweenInfo = TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	for k, val in numTargets do
		local tw = TweenService:Create(numProxies[k], tweenInfo, { Value = val })
		table.insert(activeTweens, tw)
		tw:Play()
	end
	for k, col in colTargets do
		local tw = TweenService:Create(colProxies[k], tweenInfo, { Value = col })
		table.insert(activeTweens, tw)
		tw:Play()
	end
end

local function resolveActiveGroundPreset(): AtmospherePreset
	local gEvent = Workspace:GetAttribute("GlobalEventId")
	local activeEv = Workspace:GetAttribute("ActiveGlobalEventId")
	local liveEv = Workspace:GetAttribute("ActiveLiveEvent")

	local id = if typeof(gEvent) == "string" and #gEvent > 0
		then gEvent
		elseif typeof(activeEv) == "string" and #activeEv > 0 then activeEv
		elseif typeof(liveEv) == "string" and liveEv ~= "None" and #liveEv > 0 then liveEv
		else ""

	if id == "KapustochkaMeteorShower" or id == "KapustochkaRain" then
		return PRESET_METEOR_SHOWER
	elseif id == "BrainrotInvasion" or id == "PhonkFever" or id == "PhonkFever2x" then
		return PRESET_PHONK_INVASION
	end
	return PRESET_LOBBY_DEFAULT
end

local function evaluateGroundEventTransition(duration: number?)
	if wasSpaceOverride then
		return
	end
	local preset = resolveActiveGroundPreset()
	if preset.Name ~= activePresetName then
		transitionToPreset(preset, duration or EVENT_TWEEN_SECONDS)
	end
end

local function applyProxiesToLighting()
	if
		not cachedBloom
		or not cachedBloom.Parent
		or not cachedColor
		or not cachedColor.Parent
		or not cachedAtmo
		or not cachedAtmo.Parent
		or not cachedSunRays
		or not cachedSunRays.Parent
	then
		refreshEffectRefs()
	end

	local isFull = not SettingsController.Get("LowDetail")
	Lighting.GlobalShadows = isFull
	Lighting.ShadowSoftness = SHADOW_SOFTNESS
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.45
	Lighting.Brightness = numProxies.Brightness.Value
	Lighting.ExposureCompensation = numProxies.ExposureCompensation.Value
	Lighting.ClockTime = numProxies.ClockTime.Value
	Lighting.Ambient = colProxies.Ambient.Value
	Lighting.OutdoorAmbient = colProxies.OutdoorAmbient.Value
	Lighting.ColorShift_Top = colProxies.ColorShiftTop.Value

	if cachedBloom then
		cachedBloom.Enabled = isFull
		cachedBloom.Threshold = numProxies.BloomThreshold.Value
		cachedBloom.Intensity = numProxies.BloomIntensity.Value
		cachedBloom.Size = numProxies.BloomSize.Value
	end
	if cachedColor then
		cachedColor.Enabled = true
		-- Honor subtle optional beat pulse from GlobalEventController during Phonk events
		local pulseAttr = Workspace:GetAttribute("PhonkBeatBrightnessPulse")
		local pulse = if typeof(pulseAttr) == "number" then math.clamp(pulseAttr, 0, 0.08) else 0
		cachedColor.Brightness = numProxies.ColorBrightness.Value + pulse
		cachedColor.Contrast = numProxies.Contrast.Value
		cachedColor.Saturation = numProxies.Saturation.Value
		cachedColor.TintColor = colProxies.TintColor.Value
	end
	if cachedAtmo then
		cachedAtmo.Density = numProxies.AtmoDensity.Value
		cachedAtmo.Offset = numProxies.AtmoOffset.Value
		cachedAtmo.Glare = numProxies.AtmoGlare.Value
		cachedAtmo.Haze = numProxies.AtmoHaze.Value
		cachedAtmo.Color = colProxies.AtmoColor.Value
		cachedAtmo.Decay = colProxies.AtmoDecay.Value
	end
	if cachedSunRays then
		cachedSunRays.Enabled = isFull
		cachedSunRays.Intensity = numProxies.SunRaysIntensity.Value
		cachedSunRays.Spread = numProxies.SunRaysSpread.Value
	end
end

local function isSpaceBiomeOverrideActive(): boolean
	if SkyBiomeController.IsSpaceLaunching() then
		return true
	end
	local root = cachedRoot
	if root and root.Parent and root.Position.Y > SPACE_OVERRIDE_ALTITUDE_Y then
		return true
	end
	return false
end

local function stepPriorityRender()
	if Workspace:FindFirstChild("World") == nil then
		return
	end

	local spaceActive = isSpaceBiomeOverrideActive()
	if spaceActive then
		-- Priority 1 (SpaceBiomeOverride): yield completely to SkyBiomeController!
		if not wasSpaceOverride then
			wasSpaceOverride = true
			cancelActiveTweens()
		end
		return
	end

	-- Transitioning back down from Space Jump -> smoothly blend into active Event or LobbyDefault!
	if wasSpaceOverride then
		wasSpaceOverride = false
		snapshotLiveLightingIntoProxies()
		local target = resolveActiveGroundPreset()
		transitionToPreset(target, LANDING_RETURN_SECONDS)
	end

	applyProxiesToLighting()
end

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

local VisualAtmosphereController = {
	Order = 74,
}

function VisualAtmosphereController.GetActiveLayer(): string
	if wasSpaceOverride then
		return "SpaceBiomeOverride"
	end
	return activePresetName
end

function VisualAtmosphereController.Init()
	if initialized then
		return
	end
	initialized = true
	refreshEffectRefs()
	buildProxies(PRESET_LOBBY_DEFAULT)
end

function VisualAtmosphereController.Start()
	if Workspace:FindFirstChild("World") == nil then
		return
	end

	bindCharacterRoot(localPlayer.Character)
	globalJanitor:Add(localPlayer.CharacterAdded:Connect(bindCharacterRoot))
	globalJanitor:Add(localPlayer.CharacterRemoving:Connect(function()
		cachedRoot = nil
	end))

	local initialPreset = resolveActiveGroundPreset()
	transitionToPreset(initialPreset, 0)
	applyProxiesToLighting()

	for _, attrName in { "GlobalEventId", "ActiveGlobalEventId", "ActiveLiveEvent" } do
		globalJanitor:Add(Workspace:GetAttributeChangedSignal(attrName):Connect(function()
			evaluateGroundEventTransition(EVENT_TWEEN_SECONDS)
		end))
	end

	RunService:BindToRenderStep(
		RENDER_STEP_NAME,
		Enum.RenderPriority.Last.Value,
		stepPriorityRender
	)
	renderStepBound = true
end

function VisualAtmosphereController.Cleanup()
	cancelActiveTweens()
	if renderStepBound then
		pcall(function()
			RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
		end)
		renderStepBound = false
	end
	cachedRoot = nil
	globalJanitor:Cleanup()
end

return table.freeze(VisualAtmosphereController)
