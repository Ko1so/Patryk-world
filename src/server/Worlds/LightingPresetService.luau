--!strict

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

local ATMOSPHERE_NAME = "PatrykAtmosphere"
local BLOOM_NAME = "PatrykBloom"
local COLOR_CORRECTION_NAME = "PatrykColorCorrection"
local SUN_RAYS_NAME = "PatrykSunRays"

local initialized = false

local function getOrCreateByClass(className: string, defaultName: string): Instance
	local existing = Lighting:FindFirstChildOfClass(className)
	if existing then
		return existing
	end
	local created = Instance.new(className)
	created.Name = defaultName
	created.Parent = Lighting
	return created
end

local function applyStylizedLighting()
	-- Bright, crisp Stylized Hit-Game daylight preset (reuses existing Lighting effects, zero duplicates)
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.0
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.55
	Lighting.Ambient = Color3.fromRGB(58, 66, 82)
	Lighting.OutdoorAmbient = Color3.fromRGB(108, 124, 148)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 248, 236)
	Lighting.ColorShift_Bottom = Color3.fromRGB(165, 195, 230)
	Lighting.ShadowSoftness = 0.35

	local atmosphere = getOrCreateByClass("Atmosphere", ATMOSPHERE_NAME) :: Atmosphere
	atmosphere.Density = 0.22
	atmosphere.Offset = 0.25
	atmosphere.Color = Color3.fromRGB(190, 220, 255)
	atmosphere.Decay = Color3.fromRGB(106, 138, 185)
	atmosphere.Glare = 0.0
	atmosphere.Haze = 0.0

	local bloom = getOrCreateByClass("BloomEffect", BLOOM_NAME) :: BloomEffect
	bloom.Enabled = true
	bloom.Intensity = 0.35
	bloom.Size = 18
	bloom.Threshold = 1.9

	local colorCorrection =
		getOrCreateByClass("ColorCorrectionEffect", COLOR_CORRECTION_NAME) :: ColorCorrectionEffect
	colorCorrection.Enabled = true
	colorCorrection.Brightness = 0.0
	colorCorrection.Contrast = 0.06
	colorCorrection.Saturation = 0.12
	colorCorrection.TintColor = Color3.fromRGB(255, 253, 250)

	local sunRays = getOrCreateByClass("SunRaysEffect", SUN_RAYS_NAME) :: SunRaysEffect
	sunRays.Enabled = true
	sunRays.Intensity = 0.03
	sunRays.Spread = 0.25
end

local LightingPresetService: Types.ModuleLifecycle = {
	Order = 24,
}

function LightingPresetService.Init()
	if initialized then
		return
	end
	initialized = true
	applyStylizedLighting()
end

return table.freeze(LightingPresetService)
