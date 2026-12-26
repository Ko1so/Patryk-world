--!strict

export type HazardType = "Water" | "Acid" | "Lava" | "Void"

export type BiomeLightingPreset = {
	ClockTime: number,
	Brightness: number,
	Ambient: Color3,
	OutdoorAmbient: Color3,
	FogColor: Color3,
	AtmosphereDensity: number,
	AtmosphereColor: Color3,
	AtmosphereDecay: Color3,
	AtmosphereGlare: number,
	AtmosphereHaze: number,
	BloomIntensity: number,
	Saturation: number,
	Contrast: number,
	TintColor: Color3,
	CloudCover: number,
	CelestialBodiesShown: boolean,
	StarCount: number,
}

export type BiomePalette = {
	TopColor: Color3,
	TopMaterial: Enum.Material,
	CliffColor: Color3,
	CliffMaterial: Enum.Material,
	RampColor: Color3,
	RampMaterial: Enum.Material,
	BeamColor: Color3,
	BeamMaterial: Enum.Material,
	HazardColor: Color3,
	HazardMaterial: Enum.Material,
	HazardTransparency: number,
	AccentColor: Color3,
	ArchColor: Color3,
	ArchMaterial: Enum.Material,
	PropPrimaryColor: Color3,
	PropSecondaryColor: Color3,
	UseOutlineSelectionBox: boolean,
	OutlineColor: Color3,
}

export type BiomeDef = {
	Id: string,
	WorldId: string,
	BossId: string,
	Order: number,
	DisplayName: string,
	Subtitle: string,
	RequiredQuestsToUnlock: number,
	WalkSpeed: number,
	JumpHeight: number,
	JumpPower: number,
	HazardType: HazardType,
	Origin: Vector3,
	LightingPreset: BiomeLightingPreset,
	Palette: BiomePalette,
}

local ROBLOX_GRAVITY = 196.2

local function jumpPowerFromHeight(jumpHeight: number): number
	return math.floor(math.sqrt(2 * ROBLOX_GRAVITY * jumpHeight) * 10 + 0.5) / 10
end

local testLabLighting: BiomeLightingPreset = table.freeze({
	ClockTime = 13.0,
	Brightness = 2.6,
	Ambient = Color3.fromRGB(132, 138, 148),
	OutdoorAmbient = Color3.fromRGB(172, 182, 198),
	FogColor = Color3.fromRGB(228, 236, 248),
	AtmosphereDensity = 0.14,
	AtmosphereColor = Color3.fromRGB(224, 234, 248),
	AtmosphereDecay = Color3.fromRGB(168, 186, 212),
	AtmosphereGlare = 0.08,
	AtmosphereHaze = 0.35,
	BloomIntensity = 0.22,
	Saturation = 0.08,
	Contrast = 0.06,
	TintColor = Color3.fromRGB(255, 255, 255),
	CloudCover = 0.20,
	CelestialBodiesShown = true,
	StarCount = 1000,
})

local lobbyLighting: BiomeLightingPreset = table.freeze({
	ClockTime = 14.5,
	Brightness = 2.35,
	Ambient = Color3.fromRGB(78, 88, 108),
	OutdoorAmbient = Color3.fromRGB(128, 148, 178),
	FogColor = Color3.fromRGB(185, 222, 255),
	AtmosphereDensity = 0.22,
	AtmosphereColor = Color3.fromRGB(185, 222, 255),
	AtmosphereDecay = Color3.fromRGB(108, 148, 205),
	AtmosphereGlare = 0.12,
	AtmosphereHaze = 0.75,
	BloomIntensity = 0.35,
	Saturation = 0.16,
	Contrast = 0.08,
	TintColor = Color3.fromRGB(255, 252, 246),
	CloudCover = 0.48,
	CelestialBodiesShown = true,
	StarCount = 2000,
})

local biomeList: { BiomeDef } = {
	table.freeze({
		Id = "GrassyKapustochkaHills",
		WorldId = "World1",
		BossId = "World1Dragon",
		Order = 1,
		DisplayName = "Grassy Kapustochka Hills",
		Subtitle = "Rolling green hills, wide ramps & bright oasis water",
		RequiredQuestsToUnlock = 0,
		WalkSpeed = 34,
		JumpHeight = 9.4,
		JumpPower = jumpPowerFromHeight(9.4),
		HazardType = "Water",
		Origin = Vector3.new(0, 16, 1800),
		LightingPreset = table.freeze({
			ClockTime = 13.5,
			Brightness = 2.55,
			Ambient = Color3.fromRGB(82, 102, 92),
			OutdoorAmbient = Color3.fromRGB(128, 162, 195),
			FogColor = Color3.fromRGB(162, 218, 255),
			AtmosphereDensity = 0.20,
			AtmosphereColor = Color3.fromRGB(172, 222, 255),
			AtmosphereDecay = Color3.fromRGB(96, 152, 218),
			AtmosphereGlare = 0.16,
			AtmosphereHaze = 0.65,
			BloomIntensity = 0.25,
			Saturation = 0.20,
			Contrast = 0.08,
			TintColor = Color3.fromRGB(255, 254, 248),
			CloudCover = 0.42,
			CelestialBodiesShown = true,
			StarCount = 1500,
		}),
		Palette = table.freeze({
			TopColor = Color3.fromRGB(78, 178, 68),
			TopMaterial = Enum.Material.Grass,
			CliffColor = Color3.fromRGB(126, 86, 54),
			CliffMaterial = Enum.Material.Slate,
			RampColor = Color3.fromRGB(88, 188, 76),
			RampMaterial = Enum.Material.Grass,
			BeamColor = Color3.fromRGB(145, 98, 60),
			BeamMaterial = Enum.Material.WoodPlanks,
			HazardColor = Color3.fromRGB(36, 152, 232),
			HazardMaterial = Enum.Material.SmoothPlastic,
			HazardTransparency = 0.18,
			AccentColor = Color3.fromRGB(95, 235, 110),
			ArchColor = Color3.fromRGB(142, 150, 160),
			ArchMaterial = Enum.Material.Slate,
			PropPrimaryColor = Color3.fromRGB(112, 74, 44),
			PropSecondaryColor = Color3.fromRGB(54, 158, 62),
			UseOutlineSelectionBox = false,
			OutlineColor = Color3.fromRGB(255, 255, 255),
		}),
	}),

	table.freeze({
		Id = "SlavicDesertCanyon",
		WorldId = "World2",
		BossId = "World2Mecha",
		Order = 2,
		DisplayName = "Slavic Desert Canyon",
		Subtitle = "Golden sandstone mesas, dune ramps & turquoise oasis",
		RequiredQuestsToUnlock = 1,
		WalkSpeed = 36,
		JumpHeight = 9.8,
		JumpPower = jumpPowerFromHeight(9.8),
		HazardType = "Water",
		Origin = Vector3.new(2200, 16, 1800),
		LightingPreset = table.freeze({
			ClockTime = 15.8,
			Brightness = 2.85,
			Ambient = Color3.fromRGB(118, 96, 72),
			OutdoorAmbient = Color3.fromRGB(186, 152, 112),
			FogColor = Color3.fromRGB(255, 224, 178),
			AtmosphereDensity = 0.24,
			AtmosphereColor = Color3.fromRGB(255, 220, 172),
			AtmosphereDecay = Color3.fromRGB(215, 154, 96),
			AtmosphereGlare = 0.28,
			AtmosphereHaze = 1.05,
			BloomIntensity = 0.30,
			Saturation = 0.18,
			Contrast = 0.10,
			TintColor = Color3.fromRGB(255, 245, 228),
			CloudCover = 0.22,
			CelestialBodiesShown = true,
			StarCount = 1500,
		}),
		Palette = table.freeze({
			TopColor = Color3.fromRGB(232, 192, 122),
			TopMaterial = Enum.Material.Sand,
			CliffColor = Color3.fromRGB(192, 128, 72),
			CliffMaterial = Enum.Material.Sandstone,
			RampColor = Color3.fromRGB(224, 178, 108),
			RampMaterial = Enum.Material.Sandstone,
			BeamColor = Color3.fromRGB(168, 108, 62),
			BeamMaterial = Enum.Material.Brick,
			HazardColor = Color3.fromRGB(26, 182, 198),
			HazardMaterial = Enum.Material.SmoothPlastic,
			HazardTransparency = 0.16,
			AccentColor = Color3.fromRGB(255, 196, 68),
			ArchColor = Color3.fromRGB(184, 118, 66),
			ArchMaterial = Enum.Material.Sandstone,
			PropPrimaryColor = Color3.fromRGB(64, 156, 72),
			PropSecondaryColor = Color3.fromRGB(205, 144, 84),
			UseOutlineSelectionBox = false,
			OutlineColor = Color3.fromRGB(255, 230, 160),
		}),
	}),

	table.freeze({
		Id = "CabbageAcidFactory",
		WorldId = "World3",
		BossId = "World3Titan",
		Order = 3,
		DisplayName = "Cabbage Acid Factory",
		Subtitle = "Steel catwalks, concrete ramps & bubbling green acid",
		RequiredQuestsToUnlock = 2,
		WalkSpeed = 38,
		JumpHeight = 10.2,
		JumpPower = jumpPowerFromHeight(10.2),
		HazardType = "Acid",
		Origin = Vector3.new(-2200, 16, 1800),
		LightingPreset = table.freeze({
			ClockTime = 17.6,
			Brightness = 1.95,
			Ambient = Color3.fromRGB(64, 86, 68),
			OutdoorAmbient = Color3.fromRGB(84, 118, 86),
			FogColor = Color3.fromRGB(108, 168, 112),
			AtmosphereDensity = 0.34,
			AtmosphereColor = Color3.fromRGB(122, 195, 128),
			AtmosphereDecay = Color3.fromRGB(58, 98, 64),
			AtmosphereGlare = 0.08,
			AtmosphereHaze = 1.65,
			BloomIntensity = 0.48,
			Saturation = 0.12,
			Contrast = 0.14,
			TintColor = Color3.fromRGB(236, 255, 238),
			CloudCover = 0.65,
			CelestialBodiesShown = false,
			StarCount = 0,
		}),
		Palette = table.freeze({
			TopColor = Color3.fromRGB(96, 104, 112),
			TopMaterial = Enum.Material.Concrete,
			CliffColor = Color3.fromRGB(54, 60, 68),
			CliffMaterial = Enum.Material.Metal,
			RampColor = Color3.fromRGB(114, 122, 130),
			RampMaterial = Enum.Material.DiamondPlate,
			BeamColor = Color3.fromRGB(86, 94, 102),
			BeamMaterial = Enum.Material.Metal,
			HazardColor = Color3.fromRGB(95, 255, 65),
			HazardMaterial = Enum.Material.Neon,
			HazardTransparency = 0.08,
			AccentColor = Color3.fromRGB(105, 255, 78),
			ArchColor = Color3.fromRGB(62, 68, 76),
			ArchMaterial = Enum.Material.Metal,
			PropPrimaryColor = Color3.fromRGB(68, 76, 84),
			PropSecondaryColor = Color3.fromRGB(90, 245, 70),
			UseOutlineSelectionBox = false,
			OutlineColor = Color3.fromRGB(110, 255, 85),
		}),
	}),

	table.freeze({
		Id = "PatrikDarkVoid",
		WorldId = "World4",
		BossId = "World4PatrikMirror",
		Order = 4,
		DisplayName = "Patrik Dark Void",
		Subtitle = "Pitch-black phonk dimension, monoliths & white/cyan edges",
		RequiredQuestsToUnlock = 3,
		WalkSpeed = 42,
		JumpHeight = 10.8,
		JumpPower = jumpPowerFromHeight(10.8),
		HazardType = "Void",
		Origin = Vector3.new(0, 16, -2200),
		LightingPreset = table.freeze({
			ClockTime = 0.5,
			Brightness = 1.25,
			Ambient = Color3.fromRGB(26, 30, 44),
			OutdoorAmbient = Color3.fromRGB(34, 42, 62),
			FogColor = Color3.fromRGB(8, 10, 18),
			AtmosphereDensity = 0.36,
			AtmosphereColor = Color3.fromRGB(12, 16, 28),
			AtmosphereDecay = Color3.fromRGB(4, 6, 12),
			AtmosphereGlare = 0.0,
			AtmosphereHaze = 2.0,
			BloomIntensity = 0.58,
			Saturation = 0.22,
			Contrast = 0.18,
			TintColor = Color3.fromRGB(235, 246, 255),
			CloudCover = 0.0,
			CelestialBodiesShown = false,
			StarCount = 4500,
		}),
		Palette = table.freeze({
			TopColor = Color3.fromRGB(18, 20, 28),
			TopMaterial = Enum.Material.SmoothPlastic,
			CliffColor = Color3.fromRGB(10, 12, 18),
			CliffMaterial = Enum.Material.SmoothPlastic,
			RampColor = Color3.fromRGB(22, 26, 38),
			RampMaterial = Enum.Material.SmoothPlastic,
			BeamColor = Color3.fromRGB(16, 20, 30),
			BeamMaterial = Enum.Material.SmoothPlastic,
			HazardColor = Color3.fromRGB(4, 5, 10),
			HazardMaterial = Enum.Material.SmoothPlastic,
			HazardTransparency = 0.0,
			AccentColor = Color3.fromRGB(0, 240, 255),
			ArchColor = Color3.fromRGB(16, 18, 28),
			ArchMaterial = Enum.Material.SmoothPlastic,
			PropPrimaryColor = Color3.fromRGB(14, 16, 24),
			PropSecondaryColor = Color3.fromRGB(0, 235, 255),
			UseOutlineSelectionBox = true,
			OutlineColor = Color3.fromRGB(210, 248, 255),
		}),
	}),
}

local byId: { [string]: BiomeDef } = {}
local byWorldId: { [string]: BiomeDef } = {}
for _, def in biomeList do
	byId[def.Id] = def
	byWorldId[def.WorldId] = def
end

local BiomeConfig = {
	Gravity = ROBLOX_GRAVITY,
	LobbyLighting = lobbyLighting,
	List = table.freeze(biomeList),
	ById = table.freeze(byId),
	ByWorldId = table.freeze(byWorldId),
}

function BiomeConfig.GetById(idOrWorldId: string): BiomeDef?
	return byId[idOrWorldId] or byWorldId[idOrWorldId]
end

function BiomeConfig.GetByWorldId(worldId: string): BiomeDef?
	return byWorldId[worldId] or byId[worldId]
end

function BiomeConfig.GetLightingPreset(worldOrBiomeId: string?): BiomeLightingPreset
	if worldOrBiomeId == "TestLab" then
		return testLabLighting
	end
	if worldOrBiomeId then
		local biome = BiomeConfig.GetById(worldOrBiomeId)
		if biome then
			return biome.LightingPreset
		end
	end
	return lobbyLighting
end

-- Calculates maximum flat jump distance & fair safe gap (<= 58% of theoretical max)
function BiomeConfig.ComputeMaxJumpReach(walkSpeed: number, jumpHeight: number): number
	local airTime = 2 * math.sqrt(2 * jumpHeight / ROBLOX_GRAVITY)
	return walkSpeed * airTime
end

function BiomeConfig.ComputeSafeGap(biome: BiomeDef, speedMultiplier: number?): number
	local mult = speedMultiplier or 1.0
	local maxReach = BiomeConfig.ComputeMaxJumpReach(biome.WalkSpeed * mult, biome.JumpHeight)
	-- 56% of theoretical reach guarantees comfortable, momentum-first Speed Run 4 clears
	return math.floor(maxReach * 0.56 * 10 + 0.5) / 10
end

return table.freeze(BiomeConfig)
