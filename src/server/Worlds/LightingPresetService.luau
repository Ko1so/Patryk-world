--!strict

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

local ATMOSPHERE_NAME = "PatrykAtmosphere"
local BLOOM_NAME = "PatrykBloom"
local COLOR_CORRECTION_NAME = "PatrykColorCorrection"
local SUN_RAYS_NAME = "PatrykSunRays"
local SKY_NAME = "PatrykSky"
local CLOUDS_NAME = "PatrykClouds"

local initialized = false

local function getOrCreateByClass(
	parent: Instance,
	className: string,
	defaultName: string
): Instance
	local existing = parent:FindFirstChildOfClass(className)
	if existing then
		return existing
	end
	local created = Instance.new(className)
	created.Name = defaultName
	created.Parent = parent
	return created
end

local function applyStylizedLighting()
	-- Vibrant Stylized Hit-Game daylight preset with crisp sky, volumetric clouds & rich contrast
	Lighting.ClockTime = 14.8
	Lighting.GeographicLatitude = 32
	Lighting.Brightness = 2.35
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.7
	Lighting.Ambient = Color3.fromRGB(72, 82, 102)
	Lighting.OutdoorAmbient = Color3.fromRGB(122, 140, 168)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 246, 228)
	Lighting.ColorShift_Bottom = Color3.fromRGB(155, 192, 238)
	Lighting.ShadowSoftness = 0.28

	local sky = getOrCreateByClass(Lighting, "Sky", SKY_NAME) :: Sky
	sky.CelestialBodiesShown = true
	sky.SunAngularSize = 18
	sky.MoonAngularSize = 12
	sky.StarCount = 3000

	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		local clouds = getOrCreateByClass(terrain, "Clouds", CLOUDS_NAME) :: Clouds
		clouds.Enabled = true
		clouds.Cover = 0.52
		clouds.Density = 0.45
		clouds.Color = Color3.fromRGB(246, 250, 255)
	end

	local atmosphere = getOrCreateByClass(Lighting, "Atmosphere", ATMOSPHERE_NAME) :: Atmosphere
	atmosphere.Density = 0.22
	atmosphere.Offset = 0.22
	atmosphere.Color = Color3.fromRGB(185, 222, 255)
	atmosphere.Decay = Color3.fromRGB(108, 148, 205)
	atmosphere.Glare = 0.12
	atmosphere.Haze = 0.8

	local bloom = getOrCreateByClass(Lighting, "BloomEffect", BLOOM_NAME) :: BloomEffect
	bloom.Enabled = true
	bloom.Intensity = 0.45
	bloom.Size = 22
	bloom.Threshold = 1.65

	local colorCorrection = getOrCreateByClass(
		Lighting,
		"ColorCorrectionEffect",
		COLOR_CORRECTION_NAME
	) :: ColorCorrectionEffect
	colorCorrection.Enabled = true
	colorCorrection.Brightness = 0.02
	colorCorrection.Contrast = 0.09
	colorCorrection.Saturation = 0.18
	colorCorrection.TintColor = Color3.fromRGB(255, 252, 246)

	local sunRays = getOrCreateByClass(Lighting, "SunRaysEffect", SUN_RAYS_NAME) :: SunRaysEffect
	sunRays.Enabled = true
	sunRays.Intensity = 0.055
	sunRays.Spread = 0.35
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
