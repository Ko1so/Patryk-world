--!strict
-- One-shot deterministic MCP World Orchestrator for PUPUPOMPPU (MVP v2).
-- Run via Roblox Studio MCP (execute_luau in Edit mode) or Command Bar.
-- NEVER leave this script inside Workspace at runtime.
--
-- Brownfield-safe: archives conflicting legacy Workspace parts into ServerStorage/LegacyBackup
-- instead of destroying custom developer assets.

local Lighting = game:GetService("Lighting")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

type BuilderFn = (worldRoot: Folder) -> ()

local LEGACY_ARCHIVE_NAMES = {
	"Lobby",
	"Worlds",
	"BossRushArena",
	"Baseplate",
	"SpawnLocation",
}

local function archiveLegacyWorkspaceObjects()
	local backup = ServerStorage:FindFirstChild("LegacyBackup")
	if not backup then
		local folder = Instance.new("Folder")
		folder.Name = "LegacyBackup"
		folder.Parent = ServerStorage
		backup = folder
	end

	local movedCount = 0
	for _, name in LEGACY_ARCHIVE_NAMES do
		local existing = Workspace:FindFirstChild(name)
		if existing then
			local targetName = name
			local suffix = 1
			while (backup :: Instance):FindFirstChild(targetName) do
				suffix += 1
				targetName = string.format("%s_%d", name, suffix)
			end
			existing.Name = targetName
			existing.Parent = backup
			movedCount += 1
		end
	end

	if movedCount > 0 then
		print(
			string.format(
				"[BuildWorld] Archived %d legacy Workspace object(s) to ServerStorage/LegacyBackup.",
				movedCount
			)
		)
	end
end

local function configureSunnyCloudCanyonLighting()
	-- Sunny Cloud Canyon / Sky-Parkour look: bright, juicy, high-contrast Tachyon Flow readability
	pcall(function()
		Lighting.Technology = Enum.Technology.Future
	end)
	Lighting.Brightness = 3.0
	Lighting.ClockTime = 10.5
	Lighting.GlobalShadows = true
	Lighting.Ambient = Color3.fromRGB(110, 128, 162)
	Lighting.OutdoorAmbient = Color3.fromRGB(115, 138, 185)
	Lighting.ExposureCompensation = 0.08

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Name = "SunnyCloudCanyonAtmosphere"
		atmosphere.Parent = Lighting
	end
	atmosphere.Density = 0.20
	atmosphere.Offset = 0.25
	atmosphere.Color = Color3.fromRGB(200, 220, 245)
	atmosphere.Decay = Color3.fromRGB(130, 168, 220)
	atmosphere.Glare = 0.14
	atmosphere.Haze = 0.65

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "SunnyCloudCanyonBloom"
		bloom.Parent = Lighting
	end
	bloom.Enabled = true
	bloom.Intensity = 0.28
	bloom.Size = 18
	bloom.Threshold = 1.15

	local colorCorrection = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if not colorCorrection then
		colorCorrection = Instance.new("ColorCorrectionEffect")
		colorCorrection.Name = "SunnyCloudCanyonColor"
		colorCorrection.Parent = Lighting
	end
	colorCorrection.Enabled = true
	colorCorrection.Saturation = 0.14
	colorCorrection.Contrast = 0.06
	colorCorrection.TintColor = Color3.fromRGB(255, 253, 248)
end

local function ensureWorldHierarchy(): Folder
	local existing = Workspace:FindFirstChild("World")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local worldRoot = Instance.new("Folder")
	worldRoot.Name = "World"
	worldRoot.Parent = Workspace
	return worldRoot
end

local BuildWorld = {}

function BuildWorld.Run(builders: {
	Lobby: BuilderFn?,
	LaunchTerrace: BuilderFn?,
	JumpAndSky: BuilderFn?,
	EscapeTrack: BuilderFn?,
}?)
	archiveLegacyWorkspaceObjects()
	configureSunnyCloudCanyonLighting()

	local worldRoot = ensureWorldHierarchy()
	local map = builders or {}

	if map.Lobby then
		map.Lobby(worldRoot)
		print("[BuildWorld] Built Workspace/World/Lobby + ExtractionZone (Lane A).")
	end
	if map.LaunchTerrace then
		map.LaunchTerrace(worldRoot)
		print("[BuildWorld] Built Workspace/World/BorderAndJumpZone (Lane B).")
	end
	if map.JumpAndSky then
		map.JumpAndSky(worldRoot)
		print("[BuildWorld] Built Workspace/World/SkyRings (Lane B).")
	end
	if map.EscapeTrack then
		map.EscapeTrack(worldRoot)
		print("[BuildWorld] Built Workspace/World/EscapeTrack + TrackWaypoints (Lane C).")
	end

	print("[BuildWorld] PUPUPOMPPU World orchestration complete.")
end

return table.freeze(BuildWorld)
