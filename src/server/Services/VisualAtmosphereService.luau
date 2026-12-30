--!strict
-- [DEV 1] M13-01: Top-100 "Vibrant Stylized" Server Lighting & Idempotent Post-Processing (Order = 13).
-- Eliminates blown-out white/pink plaza glare by establishing low afternoon sun (ClockTime = 15.7,
-- Brightness = 2.0, ExposureCompensation = -0.10) and idempotent named Lighting effects with
-- StylizedBloom.Threshold = 1.25 (so ONLY true Neon blooms, never stone floors or light clothing!).
-- Note: scripts cannot touch Lighting.Technology. The soft shadow edges need shadow maps, which the place
-- gets from LightingStyle = Soft with PrioritizeLightingQuality = true.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local BLOOM_NAME = "StylizedBloom"
local COLOR_NAME = "StylizedColor"
local ATMOSPHERE_NAME = "StylizedAtmosphere"
local SUNRAYS_NAME = "StylizedSunRays"

local initialized = false

-- Reuses an existing named effect (or upgrades the first matching class instance) and removes duplicates
-- so Lighting effects NEVER stack across reloads or legacy builders!
local function ensureSingleNamedEffect(className: string, targetName: string): Instance
	local keeper: Instance? = Lighting:FindFirstChild(targetName)
	if keeper and keeper.ClassName ~= className then
		keeper:Destroy()
		keeper = nil
	end

	for _, child in Lighting:GetChildren() do
		if child.ClassName == className then
			if not keeper then
				child.Name = targetName
				keeper = child
			elseif child ~= keeper then
				child:Destroy()
			end
		end
	end

	if not keeper then
		local created = Instance.new(className)
		created.Name = targetName
		created.Parent = Lighting
		keeper = created
	end

	return keeper :: Instance
end

local function applyVibrantStylizedBaseline()
	-- 1. Core Daylight & Depth Shadows
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.6
	Lighting.Brightness = 2.0
	Lighting.ExposureCompensation = -0.10
	Lighting.ClockTime = 15.7
	Lighting.Ambient = Color3.fromRGB(145, 172, 210)
	Lighting.OutdoorAmbient = Color3.fromRGB(155, 182, 220)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 238, 205)
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.45

	-- 2. Idempotent Post-Processing Stack (100% deduplicated)
	local bloom = ensureSingleNamedEffect("BloomEffect", BLOOM_NAME) :: BloomEffect
	bloom.Enabled = true
	bloom.Threshold = 1.25
	bloom.Intensity = 0.38
	bloom.Size = 20

	local colorCorr =
		ensureSingleNamedEffect("ColorCorrectionEffect", COLOR_NAME) :: ColorCorrectionEffect
	colorCorr.Enabled = true
	colorCorr.Brightness = 0.03
	colorCorr.Contrast = 0.08
	colorCorr.Saturation = 0.23
	colorCorr.TintColor = Color3.fromRGB(255, 250, 244)

	local atmo = ensureSingleNamedEffect("Atmosphere", ATMOSPHERE_NAME) :: Atmosphere
	atmo.Density = 0.20
	atmo.Offset = 0.25
	atmo.Color = Color3.fromRGB(190, 226, 255)
	atmo.Decay = Color3.fromRGB(255, 238, 215)
	atmo.Glare = 0.20
	atmo.Haze = 1.15

	local sunRays = ensureSingleNamedEffect("SunRaysEffect", SUNRAYS_NAME) :: SunRaysEffect
	sunRays.Enabled = true
	sunRays.Intensity = 0.05
	sunRays.Spread = 0.70
end

local VisualAtmosphereService = {
	Order = 13,
}

function VisualAtmosphereService.Init()
	if initialized then
		return
	end
	if Workspace:FindFirstChild("World") == nil then
		return
	end
	initialized = true
	applyVibrantStylizedBaseline()
end

function VisualAtmosphereService.Start()
	if Workspace:FindFirstChild("World") ~= nil then
		applyVibrantStylizedBaseline()
	end
end

return table.freeze(VisualAtmosphereService)
