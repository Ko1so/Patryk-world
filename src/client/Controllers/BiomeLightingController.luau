--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local BiomeConfig = require(ConfigFolder:WaitForChild("BiomeConfig") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local TRANSITION_DURATION_SECONDS = 0.85

local localPlayer = Players.LocalPlayer
local activeTweens: { Tween } = {}
local connections: { RBXScriptConnection } = {}
local currentAppliedId: string? = nil

local function cancelActiveTweens()
	for _, tween in activeTweens do
		tween:Cancel()
	end
	table.clear(activeTweens)
end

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

local function tweenProp(instance: Instance, info: TweenInfo, props: { [string]: any })
	local tween = TweenService:Create(instance, info, props)
	table.insert(activeTweens, tween)
	tween:Play()
end

local function applyBiomeLighting(worldOrBiomeId: string, instant: boolean)
	if currentAppliedId == worldOrBiomeId and not instant then
		return
	end
	currentAppliedId = worldOrBiomeId

	local preset = BiomeConfig.GetLightingPreset(worldOrBiomeId)
	cancelActiveTweens()

	local atmosphere = getOrCreateByClass(Lighting, "Atmosphere", "PatrykAtmosphere") :: Atmosphere
	local bloom = getOrCreateByClass(Lighting, "BloomEffect", "PatrykBloom") :: BloomEffect
	local colorCorrection = getOrCreateByClass(
		Lighting,
		"ColorCorrectionEffect",
		"PatrykColorCorrection"
	) :: ColorCorrectionEffect
	local sky = getOrCreateByClass(Lighting, "Sky", "PatrykSky") :: Sky

	bloom.Enabled = true
	bloom.Threshold = 1.95
	bloom.Size = 20
	colorCorrection.Enabled = true
	sky.CelestialBodiesShown = preset.CelestialBodiesShown
	sky.MoonAngularSize = 22
	sky.StarCount = preset.StarCount

	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	local clouds = if terrain then terrain:FindFirstChildOfClass("Clouds") else nil

	if instant then
		Lighting.ClockTime = preset.ClockTime
		Lighting.Brightness = preset.Brightness
		Lighting.Ambient = preset.Ambient
		Lighting.OutdoorAmbient = preset.OutdoorAmbient
		Lighting.FogColor = preset.FogColor

		atmosphere.Density = preset.AtmosphereDensity
		atmosphere.Color = preset.AtmosphereColor
		atmosphere.Decay = preset.AtmosphereDecay
		atmosphere.Glare = preset.AtmosphereGlare
		atmosphere.Haze = preset.AtmosphereHaze

		bloom.Intensity = preset.BloomIntensity

		colorCorrection.Saturation = preset.Saturation
		colorCorrection.Contrast = preset.Contrast
		colorCorrection.TintColor = preset.TintColor

		if clouds then
			clouds.Enabled = preset.CloudCover > 0.01
			clouds.Cover = preset.CloudCover
		end
		return
	end

	local info =
		TweenInfo.new(TRANSITION_DURATION_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	tweenProp(Lighting, info, {
		ClockTime = preset.ClockTime,
		Brightness = preset.Brightness,
		Ambient = preset.Ambient,
		OutdoorAmbient = preset.OutdoorAmbient,
		FogColor = preset.FogColor,
	})

	tweenProp(atmosphere, info, {
		Density = preset.AtmosphereDensity,
		Color = preset.AtmosphereColor,
		Decay = preset.AtmosphereDecay,
		Glare = preset.AtmosphereGlare,
		Haze = preset.AtmosphereHaze,
	})

	tweenProp(bloom, info, {
		Intensity = preset.BloomIntensity,
	})

	tweenProp(colorCorrection, info, {
		Saturation = preset.Saturation,
		Contrast = preset.Contrast,
		TintColor = preset.TintColor,
	})

	if clouds then
		clouds.Enabled = preset.CloudCover > 0.01
		tweenProp(clouds, info, {
			Cover = preset.CloudCover,
		})
	end
end

local BiomeLightingController = {
	Order = 64,
}

function BiomeLightingController.SetBiome(worldOrBiomeId: string, instant: boolean?)
	applyBiomeLighting(worldOrBiomeId, instant == true)
end

function BiomeLightingController.Init()
	if Workspace:FindFirstChild("World") then
		return
	end
	local initialWorld = localPlayer:GetAttribute("CurrentWorldId")
	local targetId = if typeof(initialWorld) == "string" and #initialWorld > 0
		then initialWorld
		else "Lobby"
	applyBiomeLighting(targetId, true)
end

function BiomeLightingController.Start()
	if Workspace:FindFirstChild("World") then
		return
	end
	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("CurrentWorldId"):Connect(function()
			local worldAttr = localPlayer:GetAttribute("CurrentWorldId")
			if typeof(worldAttr) == "string" and #worldAttr > 0 then
				applyBiomeLighting(worldAttr, false)
			end
		end)
	)

	local stateRemote = Registry.WaitForEvent(Registry.RemoteNames.StateChanged, 10)
	if stateRemote then
		table.insert(
			connections,
			stateRemote.OnClientEvent:Connect(function(payload: unknown)
				if typeof(payload) ~= "table" then
					return
				end
				local worldId = (payload :: { [string]: unknown }).WorldId
				if typeof(worldId) == "string" and #worldId > 0 then
					applyBiomeLighting(worldId, false)
				end
			end)
		)
	end
end

function BiomeLightingController.OnShutdown()
	cancelActiveTweens()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
end

return table.freeze(BiomeLightingController)
