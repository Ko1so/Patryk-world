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
	-- Rich Twilight Cozy Stylized preset: deep moody indigo night-dusk contrasting warm golden lanterns
	Lighting.ClockTime = 19.35
	Lighting.GeographicLatitude = 36
	Lighting.Brightness = 1.15
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.55
	Lighting.EnvironmentSpecularScale = 0.65
	Lighting.Ambient = Color3.fromRGB(36, 44, 72)
	Lighting.OutdoorAmbient = Color3.fromRGB(58, 72, 112)
	Lighting.ColorShift_Top = Color3.fromRGB(190, 206, 248)
	Lighting.ColorShift_Bottom = Color3.fromRGB(48, 60, 98)
	Lighting.ShadowSoftness = 0.22

	local sky = getOrCreateByClass(Lighting, "Sky", SKY_NAME) :: Sky
	sky.CelestialBodiesShown = true
	sky.SunAngularSize = 18
	sky.MoonAngularSize = 22
	sky.StarCount = 4000

	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		local clouds = getOrCreateByClass(terrain, "Clouds", CLOUDS_NAME) :: Clouds
		clouds.Enabled = true
		clouds.Cover = 0.36
		clouds.Density = 0.42
		clouds.Color = Color3.fromRGB(132, 148, 192)
	end

	local atmosphere = getOrCreateByClass(Lighting, "Atmosphere", ATMOSPHERE_NAME) :: Atmosphere
	atmosphere.Density = 0.34
	atmosphere.Offset = 0.22
	atmosphere.Color = Color3.fromRGB(54, 72, 122)
	atmosphere.Decay = Color3.fromRGB(16, 22, 46)
	atmosphere.Glare = 0.14
	atmosphere.Haze = 1.85

	local bloom = getOrCreateByClass(Lighting, "BloomEffect", BLOOM_NAME) :: BloomEffect
	bloom.Enabled = true
	bloom.Intensity = 0.38
	bloom.Size = 20
	bloom.Threshold = 1.95

	local colorCorrection = getOrCreateByClass(
		Lighting,
		"ColorCorrectionEffect",
		COLOR_CORRECTION_NAME
	) :: ColorCorrectionEffect
	colorCorrection.Enabled = true
	colorCorrection.Brightness = 0.0
	colorCorrection.Contrast = 0.16
	colorCorrection.Saturation = 0.14
	colorCorrection.TintColor = Color3.fromRGB(238, 244, 255)

	local sunRays = getOrCreateByClass(Lighting, "SunRaysEffect", SUN_RAYS_NAME) :: SunRaysEffect
	sunRays.Enabled = true
	sunRays.Intensity = 0.05
	sunRays.Spread = 0.42
end

local LightingPresetService: Types.ModuleLifecycle = {
	Order = 24,
}

function LightingPresetService.Init()
	if initialized then
		return
	end
	if workspace:FindFirstChild("World") then
		return
	end
	initialized = true
	applyStylizedLighting()
end

return table.freeze(LightingPresetService)
