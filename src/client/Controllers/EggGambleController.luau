--!strict
-- M12-08: Space-Launch Egg Gamble cinematic (Order = 56, driven by SkyBiomeController).
-- Structure inspired by "Throw An Egg Into Space", built around our own launch:
--   Ascent  : an egg rockets up with the player and EVOLVES at every biome that raises the base egg,
--             through warp gates and drifting sky debris (M12-12: SkyAscentStage / SkyAscentView)
--   Spin    : at the apex a ring of 3D eggs spins around the player (slots match the real odds)
--   Implode : the whole ring is sucked into a black hole
--   Climb   : the world drains of colour, the egg is a black shape with a glowing outline and jumps up
--             one rarity at a time while its real "1 IN N" chance counts up. Will it jump again?
--   Break   : only for 1 IN 10 billion and rarer. The sky collapses, the screen cracks, silence
--   Reveal  : the winning egg bursts forward. Rarer rolls add layers (EggSpectacleStage)
--   Grab    : the egg flies into the player's arms, then the Sky-Drop starts
-- How big all of this gets depends only on the real odds of the roll (EggGambleConfig levels):
-- a sure egg or a 1 IN 3.7 is quick and calm, a 1 IN 10 trillion breaks reality.
-- The server rolled the egg before any of this plays. The client only presents the result.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local EggGambleConfig = require(ConfigFolder:WaitForChild("EggGambleConfig") :: ModuleScript)
local SkyBiomeConfig = require(ConfigFolder:WaitForChild("SkyBiomeConfig") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local UiFolder = ClientRoot:WaitForChild("UI")
local EggGambleStage = require(UiFolder:WaitForChild("EggGambleStage") :: ModuleScript)
local EggGambleView = require(UiFolder:WaitForChild("EggGambleView") :: ModuleScript)
local EggSpectacleStage = require(UiFolder:WaitForChild("EggSpectacleStage") :: ModuleScript)
local HudMode = require(UiFolder:WaitForChild("HudMode") :: ModuleScript)
local RealityBreakView = require(UiFolder:WaitForChild("RealityBreakView") :: ModuleScript)
local SkyAscentStage = require(UiFolder:WaitForChild("SkyAscentStage") :: ModuleScript)
local SkyAscentView = require(UiFolder:WaitForChild("SkyAscentView") :: ModuleScript)
local CameraEngine =
	require(ClientRoot:WaitForChild("ParkourEngine"):WaitForChild("CameraEngine") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type Phase = "Ascent" | "Spin" | "Implode" | "Climb" | "Break" | "Reveal" | "Grab" | "Done"

export type GambleInfo = {
	Root: BasePart,
	StartPos: Vector3,
	ColumnCenter: Vector3,
	ApexY: number,
	TimingLabel: string,
	TimingMultiplier: number,
	Duration: number,
	BaseRarity: EggRarity,
	UpgradeRarity: EggRarity?,
	UpgradeChance: number,
	RewardRarity: EggRarity,
	LuckyUpgrade: boolean,
}

type Session = {
	Info: GambleInfo,
	Janitor: Janitor.Janitor,
	Stage: EggGambleStage.EggGambleStage,
	Ascent: SkyAscentStage.SkyAscentStage,
	BiomeColor: Color3,
	LastAltitudeTick: number,
	LastTickSoundAt: number,
	Mystery: ColorCorrectionEffect?,
	Phase: Phase,
	PhaseStartedAt: number,
	StartedAt: number,
	CameraYaw: number,
	HeroRarity: EggRarity,
	HeroPoppedAt: number,
	SlotRarities: { EggRarity },
	WinnerIndex: number,
	SpinTotal: number,
	LastTickIndex: number,
	RingsPlayed: number,
	BackdropStrength: number,
	-- Every egg from the sure one up to the rolled one, with the real chances
	Ladder: { SkyBiomeConfig.LadderStep },
	ClimbSteps: number,
	ClimbIndex: number,
	-- 1..EggGambleConfig.MaxLevel from the real chance of the roll
	Level: number,
	Reveal: EggGambleConfig.RevealLevel,
	Spectacle: EggSpectacleStage.EggSpectacleStage?,
	RealityBreak: RealityBreakView.RealityBreakView?,
	CrackHits: number,
	CounterTick: number,
	Aftershocks: number,
	SpecialYawSpeed: number,
}

local RENDER_STEP_NAME = "PupuEggGambleCinematic"
local FIRST_EGG: EggRarity = "Common"
local TAU = math.pi * 2

local CAMERA_BLEND_IN_SECONDS = 0.35
local CAMERA_BLEND_OUT_SECONDS = 0.4
local ASCENT_YAW_SPEED = math.rad(34)
local APEX_YAW_SPEED = math.rad(7)
-- Worm's-eye blast-off that pulls back as the speed builds
local LIFTOFF_CAMERA = table.freeze({ Distance = 10, Height = -7, LookHeight = 9 })
local ASCENT_CAMERA = table.freeze({ Distance = 24, Height = -9, LookHeight = 13 })
local APEX_CAMERA = table.freeze({ Distance = 25, Height = 5.5, LookHeight = 2.4 })
local BREAK_CAMERA_DISTANCE = 18
local BREAK_ROLL = math.rad(16)
-- Pushes in on the silhouette, then snaps back to make room for the spectacle
local CLIMB_CAMERA_DISTANCE = 21.5
-- Aims above the egg so it stays clear of the title
local CLIMB_LOOK_LIFT = 2.2
local REVEAL_CAMERA_STEP = 1.3
local CAMERA_SHOT_RATE = 6
local ASCENT_SHOT_RATE = 1.7
local ASCENT_ROLL = math.rad(7)
local GATE_CAMERA_KICK = 9
local MAX_ASCENT_CAMERA_DISTANCE = 44
local ALTITUDE_TICK_STUDS = 60
-- Deep-space climbs pass hundreds of ticks a second
local MIN_TICK_SECONDS = 0.05
local MYSTERY_TINT = Color3.fromRGB(150, 128, 255)

local HERO_ASCENT_HEIGHT = 6
local HERO_ASCENT_SCALE = 1.25
local HERO_REVEAL_SCALE = 1.75
-- The rarest egg is shown this much bigger, so it stays the star among its own effects
local HERO_POWER_SCALE = 1.1
local HERO_GROW_SECONDS = 0.8
local HERO_REVEAL_FORWARD = 11
local HERO_REVEAL_HEIGHT = 2.5
local HERO_CARRY_SCALE = 0.8
local HERO_POP_SECONDS = 0.35
local HERO_FLY_IN_SECONDS = 0.26
local RING_INTERVAL_SECONDS = 0.11
local BACKDROP_BEHIND_STUDS = 27
-- Ordinary rolls keep the area's sky visible, the rarest happen in black space
local BACKDROP_STRENGTH = 0.62
-- The galaxy and the area landmark stand between the egg and the backdrop
local SPECTACLE_BACKDROP_STUDS = 125
local CAMERA_WHIP_SPEED = math.rad(330)
-- When the rarest reveals: the void starts white and clears to space
local WHITE_VOID_SECONDS = 1.1
local AFTERSHOCK_SECONDS = 1.7
-- Share of the break that each beat ends at (level 9+): cracks, black hole, darkness, then the count
local CRACK_SHARE = 0.36
local COLLAPSE_SHARE = 0.62
local COUNT_START_SHARE = 0.66
local COUNT_END_SHARE = 0.92
local CRACK_HITS = 3
local COUNTER_TICKS = 26
-- From this level on, the break ends in darkness and the odds count up there
local BLACKOUT_LEVEL = 9
local CAMERA_WHIP_DECAY = 3.2
local SKIP_LOCK_SECONDS = 0.25
-- Longer than any phase, but finite so the animation maths never sees inf/NaN
local SKIP_AHEAD_SECONDS = 10

local SFX = table.freeze({
	Tick = table.freeze({ Id = "rbxasset://sounds/volume_slider.ogg", Volume = 0.6 }),
	Pop = table.freeze({ Id = "rbxasset://sounds/action_jump.mp3", Volume = 0.55 }),
	Boom = table.freeze({ Id = "rbxasset://sounds/impact_explosion_03.mp3", Volume = 0.55 }),
	Bass = table.freeze({ Id = "rbxassetid://9119713951", Volume = 0.7 }),
})

-- World pillars that share the launch column and would glare through the eggs
local COLUMN_PART_NAMES = { "MythicSkyPillar", "MythicSkyPillarCore" }
-- HUD hidden while the eggs own the screen (chat, touch controls and modals are left alone)
local HIDDEN_HUD_NAMES = {
	"PupupomppuLobbyGui",
	"PupuFlowHud",
	"PupuHeistHud",
	"PupuFTUEHud",
	"TachyonParkourHud",
	"PatrykFlowMeter",
	"PatrikMemeBannerGui",
	"WeaponAimGui",
}

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()
local rng = Random.new()

local session: Session? = nil
local view: EggGambleView.EggGambleView? = nil
local ascentView: SkyAscentView.SkyAscentView? = nil
local sounds: { [string]: Sound } = {}

-- Camera shot survives the session briefly so control blends back instead of snapping
local cameraWeight = 0
local cameraRoot: BasePart? = nil
local cameraYaw = 0
local shotDistance = LIFTOFF_CAMERA.Distance
local shotHeight = LIFTOFF_CAMERA.Height
local shotLookHeight = LIFTOFF_CAMERA.LookHeight
local cameraRoll = 0

local function getAccent(rarity: EggRarity): Color3
	local def = EggConfig.GetByRarity(rarity)
	return if def then def.BeaconColor else Color3.new(1, 1, 1)
end

local function yawToDirection(yaw: number): Vector3
	return Vector3.new(math.sin(yaw), 0, math.cos(yaw))
end

local function approach(current: number, target: number, rate: number, dt: number): number
	return current + (target - current) * (1 - math.exp(-rate * math.min(dt, 0.1)))
end

local function playSound(name: string, speed: number)
	local sound = sounds[name]
	if sound and localPlayer:GetAttribute("SfxMuted") ~= true then
		sound.PlaybackSpeed = speed
		sound.TimePosition = 0
		sound:Play()
	end
end

local function shake(intensity: number, duration: number)
	if not GuiService.ReducedMotionEnabled then
		CameraEngine.TriggerShake(intensity, duration)
	end
end

local function setPhase(s: Session, phase: Phase)
	s.Phase = phase
	s.PhaseStartedAt = os.clock()
end

local function getRevealPosition(s: Session, center: Vector3): Vector3
	return center
		+ yawToDirection(s.CameraYaw) * HERO_REVEAL_FORWARD
		+ Vector3.new(0, HERO_REVEAL_HEIGHT, 0)
end

-- 0 for an ordinary roll, 1 for the rarest there is
local function getPower(level: number): number
	return (level - 1) / (EggGambleConfig.MaxLevel - 1)
end

local function getStepPower(s: Session, index: number): number
	return getPower(EggGambleConfig.GetLevelForChance(s.Ladder[index].Chance))
end

local function getRevealScale(s: Session, elapsed: number): number
	local grown = 1 - (1 - math.clamp(elapsed / HERO_GROW_SECONDS, 0, 1)) ^ 3
	return HERO_REVEAL_SCALE * (1 + HERO_POWER_SCALE * getPower(s.Level) * grown)
end

-- How far the area's own sky has given way to black space, 0..1
local function getVoidAmount(s: Session): number
	if s.Phase == "Climb" then
		return getStepPower(s, math.max(1, s.ClimbIndex))
	end
	return if s.Phase == "Break" or s.Phase == "Reveal" then getPower(s.Level) else 0
end

local function getHeroPopScale(s: Session, now: number): number
	local t = math.clamp((now - s.HeroPoppedAt) / HERO_POP_SECONDS, 0, 1)
	return 1 + math.sin(t * math.pi) * 0.55
end

-- Saturated, slightly bright grade that settles back to neutral after each reveal
local function playColorPunch(s: Session, brightness: number, saturation: number, seconds: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	-- Parented to the camera so BiomeLightingController keeps sole ownership of Lighting's own effect
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "EggGambleGrade"
	grade.Brightness = brightness
	grade.Saturation = saturation
	grade.Parent = camera
	s.Janitor:Add(grade)
	TweenService:Create(
		grade,
		TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Brightness = 0, Saturation = 0 }
	):Play()
end

local function hideColumnParts(s: Session)
	local world = Workspace:FindFirstChild("World")
	local skyRings = if world then world:FindFirstChild("SkyRings") else nil
	if not skyRings then
		return
	end
	for _, name in COLUMN_PART_NAMES do
		local part = skyRings:FindFirstChild(name, true)
		if part and part:IsA("BasePart") then
			part.LocalTransparencyModifier = 1
			s.Janitor:Add(function()
				part.LocalTransparencyModifier = 0
			end)
		end
	end
end

local function hideHud(s: Session)
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	for _, name in HIDDEN_HUD_NAMES do
		local gui = playerGui:FindFirstChild(name)
		if gui and gui:IsA("ScreenGui") and gui.Enabled then
			gui.Enabled = false
			s.Janitor:Add(function()
				gui.Enabled = true
			end)
		end
	end
end

local function clearMystery(s: Session)
	if s.Mystery then
		s.Mystery:Destroy()
		s.Mystery = nil
	end
end

-- The world loses its colour as the chance shrinks
local function setMystery(s: Session, power: number, accent: Color3)
	local grade = s.Mystery
	if grade then
		grade.Saturation = -0.35 - 0.65 * math.min(1, power * 1.6)
		grade.Contrast = 0.05 + 0.3 * power
		grade.TintColor = Color3.new(1, 1, 1)
			:Lerp(MYSTERY_TINT:Lerp(accent, 0.45), 0.25 + 0.75 * power)
	end
end

-- One jump of the climb: a new black shape and its name. The hit follows the odds, not the step count.
local function showClimbStep(s: Session, center: Vector3, index: number)
	s.ClimbIndex = index
	local rarity = s.Ladder[index].Rarity
	local accent = getAccent(rarity)
	local position = getRevealPosition(s, center)
	local power = getStepPower(s, index)
	s.Stage.SetHero(rarity, accent)
	s.Stage.SetHeroSilhouette(true, accent:Lerp(Color3.new(1, 1, 1), 0.35))
	s.HeroRarity = rarity
	s.HeroPoppedAt = os.clock()
	setMystery(s, power, accent)
	if view then
		view.ShowClimb(string.upper(rarity), accent, 0.12 + 0.75 * power)
		view.SetCinematicBars(true, power)
	end
	if index == 1 then
		return
	end
	playSound("Pop", 0.8 + index * 0.09)
	if power <= 0 then
		return
	end
	s.Stage.PlayRing(position, accent, 4, 14 + 34 * power, 0.45)
	s.Stage.Burst(position, accent, 6 + math.floor(34 * power))
	shake(0.25 + 1.9 * power, 0.22)
	playSound("Boom", 1.5 - 0.9 * power)
	if power >= 0.4 then
		playSound("Bass", 1.1 - 0.6 * power)
	end
	if view and power >= 0.2 then
		view.Flash(accent, 0.08 + 0.28 * power)
	end
end

local function startClimb(s: Session, center: Vector3)
	s.Stage.SetPointer(nil, Color3.new(1, 1, 1))
	s.Stage.SetVoidCore(nil, 0)
	s.Stage.SetRays(nil, Color3.new(1, 1, 1), 1, 0)
	s.Stage.HideCarousel()
	local camera = Workspace.CurrentCamera
	if camera then
		local grade = Instance.new("ColorCorrectionEffect")
		grade.Name = "EggGambleMystery"
		grade.Parent = camera
		s.Mystery = grade
		s.Janitor:Add(grade)
	end
	playSound("Pop", 0.6)
	showClimbStep(s, center, 1)
	setPhase(s, "Climb")
end

local function getRevealTag(s: Session): string
	local info = s.Info
	local step = s.Ladder[s.ClimbSteps + 1]
	if info.UpgradeChance <= 0 then
		return "JUMP HIGHER FOR RARER EGGS!"
	elseif s.ClimbSteps > 0 then
		return SkyBiomeConfig.FormatOneIn(step.Chance) .. "!"
	end
	local nextStep = s.Ladder[2]
	return if nextStep
		then string.format(
			"NEXT: %s %s",
			string.upper(nextStep.Rarity),
			SkyBiomeConfig.FormatOneIn(nextStep.Chance)
		)
		else ""
end

local function startReveal(s: Session, center: Vector3)
	local info = s.Info
	local rarity = info.RewardRarity
	local accent = getAccent(rarity)
	local reveal = s.Reveal
	local level = s.Level
	local power = getPower(level)
	local eggDef = EggConfig.GetByRarity(rarity)
	local revealPos = getRevealPosition(s, center)

	clearMystery(s)
	s.Stage.SetVoidCore(nil, 0)
	s.Stage.SetHero(rarity, accent)
	s.HeroRarity = rarity
	s.RingsPlayed = 0
	s.Aftershocks = 0
	s.Stage.Burst(revealPos, accent, reveal.BurstCount)
	-- The music drops back in on the bang
	localPlayer:SetAttribute("CinematicSilence", nil)
	local broken = s.RealityBreak
	if broken then
		broken.HideCounter()
		broken.SetBlackout(0)
		broken.Shatter(accent)
	end

	if level == 1 then
		playSound("Pop", 1.25)
	else
		shake(reveal.Shake, 0.3 + 0.1 * level)
		playColorPunch(s, reveal.FlashAlpha * 0.3, 0.45, reveal.RevealSeconds * 0.6)
		playSound("Boom", 1.4 - 0.09 * level)
	end
	if level >= 4 then
		playSound("Bass", 1.05 - 0.06 * level)
	end
	if not GuiService.ReducedMotionEnabled then
		if level >= 3 then
			CameraEngine.TriggerFovPunch(4 + level * 2.4, 0.5 + 0.08 * level)
		end
		if level >= 6 then
			s.SpecialYawSpeed = CAMERA_WHIP_SPEED * (0.7 + 0.6 * power)
		end
	end

	if view then
		view.HideOdds()
		view.SetCinematicBars(true, power)
		if reveal.FlashAlpha > 0 then
			view.Flash(accent:Lerp(Color3.new(1, 1, 1), 0.6), reveal.FlashAlpha)
		end
		view.ShowReveal(
			rarity,
			if eggDef then eggDef.DisplayName else rarity,
			getRevealTag(s),
			accent,
			s.ClimbSteps > 0,
			power
		)
	end
	setPhase(s, "Reveal")
end

-- The last jump has landed. Ordinary rolls are shown right away, the rarest ones break the sky first.
local function startBreak(s: Session, center: Vector3)
	if s.Reveal.BreakSeconds <= 0 then
		startReveal(s, center)
		return
	end
	s.CrackHits = 0
	s.CounterTick = 0
	-- The music stops
	localPlayer:SetAttribute("CinematicSilence", true)
	playSound("Bass", 0.4)
	if view and s.Level >= BLACKOUT_LEVEL then
		view.HideTitles()
	end
	setPhase(s, "Break")
end

local function startImplode(s: Session, center: Vector3)
	s.Stage.SetPointer(nil, Color3.new(1, 1, 1))
	s.Stage.HideHero()
	if view then
		view.HideOdds()
	end
	-- Shockwave runs inward: everything is being pulled into the void
	s.Stage.PlayRing(
		getRevealPosition(s, center),
		Color3.new(1, 1, 1),
		34,
		6,
		EggGambleConfig.ImplosionSeconds
	)
	playSound("Pop", 0.4)
	setPhase(s, "Implode")
end

local function finish(s: Session)
	if session ~= s then
		return
	end
	session = nil
	s.Phase = "Done"
	s.Janitor:Cleanup()
	localPlayer:SetAttribute("CinematicSilence", nil)
	HudMode.SetLaunching(false)
	if view then
		view.Reset()
	end
	if ascentView then
		ascentView.Hide()
	end
end

local function stepAscent(s: Session, center: Vector3, now: number, dt: number)
	local elapsed = now - s.StartedAt
	local rise = math.clamp(elapsed / 0.4, 0, 1)
	local height = HERO_ASCENT_HEIGHT * (1 - (1 - rise) ^ 3) + math.sin(elapsed * 5) * 0.5
	-- Spin speeds up through the climb so the apex feels like a release
	local progress = math.clamp(elapsed / s.Info.Duration, 0, 1)
	local spin = elapsed * 4 + progress * progress * 16
	local wobble = math.sin(elapsed * 17) * 0.12 * progress
	s.Stage.PlaceHero(
		CFrame.new(center + Vector3.new(0, height, 0)) * CFrame.Angles(wobble, spin, wobble),
		HERO_ASCENT_SCALE * getHeroPopScale(s, now)
	)

	s.Ascent.Step(center, progress, now, dt)
	if ascentView then
		-- Endless jumps fly to MaxVisualApexY but count up to their real height
		local heightScale = math.max(1, s.Info.ApexY / SkyBiomeConfig.MaxVisualApexY)
		ascentView.SetAltitude(center.Y * heightScale, s.BiomeColor)
	end
	local tick = math.floor(center.Y / ALTITUDE_TICK_STUDS)
	if tick > s.LastAltitudeTick and now - s.LastTickSoundAt >= MIN_TICK_SECONDS then
		s.LastAltitudeTick = tick
		s.LastTickSoundAt = now
		playSound("Tick", 0.7 + progress * 1.4)
	end
end

local function stepSpin(s: Session, center: Vector3, now: number)
	local t = math.clamp((now - s.PhaseStartedAt) / EggGambleConfig.SpinSeconds, 0, 1)
	local spinAngle = s.SpinTotal * (1 - (1 - t) ^ 3.2)
	local open = 1 - (1 - math.clamp(t / 0.18, 0, 1)) ^ 3
	local radius = EggGambleConfig.CarouselRadius * open
	s.Stage.PlaceCarousel(center, s.CameraYaw, spinAngle, radius, 0.6, 0)

	-- Hero egg shrinks into the middle as the ring opens
	if open < 1 then
		s.Stage.PlaceHero(
			CFrame.new(center + Vector3.new(0, HERO_ASCENT_HEIGHT * (1 - open), 0)),
			HERO_ASCENT_SCALE * (1 - open)
		)
	else
		s.Stage.HideHero()
	end

	-- Whichever egg is at the front right now drives the tick, pointer and odds highlight
	local count = #s.SlotRarities
	local step = TAU / count
	local tickIndex = math.floor(spinAngle / step + 0.5)
	local front = s.SlotRarities[-tickIndex % count + 1]
	local accent = getAccent(front)
	s.Stage.SetPointer(
		center + yawToDirection(s.CameraYaw) * radius + Vector3.new(0, 3.9, 0),
		accent
	)
	if tickIndex ~= s.LastTickIndex then
		s.LastTickIndex = tickIndex
		playSound("Tick", 0.9 + t * 0.9)
		if view then
			view.HighlightOdds(front)
		end
	end

	if t >= 1 then
		startImplode(s, center)
	end
end

local function stepImplode(s: Session, center: Vector3, now: number)
	local t = math.clamp((now - s.PhaseStartedAt) / EggGambleConfig.ImplosionSeconds, 0, 1)
	local pull = t * t
	local target = getRevealPosition(s, center)
	s.Stage.PlaceCarousel(
		center:Lerp(target, pull),
		s.CameraYaw,
		s.SpinTotal + pull * TAU * 1.5,
		EggGambleConfig.CarouselRadius * (1 - pull),
		0.6 * (1 - pull),
		pull * TAU
	)
	s.Stage.SetVoidCore(target, 6.5 * math.sin(math.min(1, t * 1.15) * math.pi * 0.5))
	s.Stage.SetRays(target, Color3.fromHSV((now * 0.6) % 1, 0.7, 1), 9 + 8 * t, now * 420)
	if t >= 1 then
		startClimb(s, center)
	end
end

local function stepClimb(s: Session, center: Vector3, now: number)
	local steps = s.ClimbSteps
	local climbSeconds = EggGambleConfig.GetClimbSeconds(steps, s.Level)
	local holdSeconds = s.Reveal.HoldSeconds
	local elapsed = now - s.PhaseStartedAt
	local climbed = elapsed - EggGambleConfig.ClimbStartSeconds
	local total = EggGambleConfig.ClimbStartSeconds + climbSeconds + holdSeconds

	-- Which rarity is showing now. A skip lands on the last one without playing the ones between.
	local share = if steps > 0 then math.clamp(climbed / climbSeconds, 0, 1) else 0
	local index = 1
	if steps > 0 and climbed >= 0 then
		while index <= steps and share >= EggGambleConfig.GetClimbStepStart(index, steps) do
			index += 1
		end
	end
	if index ~= s.ClimbIndex then
		showClimbStep(s, center, index)
	end

	if view and s.Info.UpgradeChance > 0 then
		if index == 1 then
			view.SetClimbOdds("YOUR EGG... OR BETTER?")
		else
			-- Counts from the last chance to this one, never past the real number
			local from = EggGambleConfig.GetClimbStepStart(index - 1, steps)
			local to = EggGambleConfig.GetClimbStepStart(index, steps)
			local t = math.clamp((share - from) / ((to - from) * 0.75), 0, 1)
			local before, after = s.Ladder[index - 1].Chance, s.Ladder[index].Chance
			view.SetClimbOdds(SkyBiomeConfig.FormatOneIn(before * (after / before) ^ t))
		end
	end

	-- Swells a little with every jump, then trembles harder until it bursts into colour
	local hold =
		math.clamp((elapsed - EggGambleConfig.ClimbStartSeconds - climbSeconds) / holdSeconds, 0, 1)
	local power = getStepPower(s, index)
	local tremble = math.sin(now * 58) * (0.08 * power + (0.04 + 0.2 * power) * hold)
	s.Stage.PlaceHero(
		CFrame.new(getRevealPosition(s, center) + Vector3.new(tremble, 0, 0))
			* CFrame.Angles(tremble, s.CameraYaw + elapsed * 1.6, tremble),
		HERO_REVEAL_SCALE * (0.66 + 0.2 * power + 0.2 * hold * hold) * getHeroPopScale(s, now)
	)
	if elapsed >= total then
		startBreak(s, center)
	end
end

-- Cracks -> black hole -> darkness and a lonely number counting up -> silence -> startReveal
local function stepBreak(s: Session, center: Vector3, now: number)
	local t = math.clamp((now - s.PhaseStartedAt) / s.Reveal.BreakSeconds, 0, 1)
	local target = getRevealPosition(s, center)
	local toCamera = yawToDirection(s.CameraYaw)
	local accent = getAccent(s.Info.RewardRarity)
	local broken = s.RealityBreak
	local goesDark = s.Level >= BLACKOUT_LEVEL and broken ~= nil

	local crackEnd = if goesDark then CRACK_SHARE else 0
	local collapseEnd = if goesDark then COLLAPSE_SHARE else 1
	if broken and t < 1 then
		local hits = math.min(CRACK_HITS, math.ceil(t / CRACK_SHARE * CRACK_HITS))
		if hits > s.CrackHits then
			s.CrackHits = hits
			broken.SetCracks(hits / CRACK_HITS)
			shake(1 + hits * 0.6, 0.3)
			playSound("Boom", 1.7 - 0.3 * hits)
		end
	end

	-- Everything falls into the hole behind the egg, and in the end the egg falls too
	local pull = math.clamp((t - crackEnd) / (collapseEnd - crackEnd), 0, 1)
	if pull < 1 or not goesDark then
		local hole = target - toCamera * 9
		s.Stage.SetVoidCore(hole, 3 + 17 * pull * pull)
		s.Stage.SetRays(hole, accent, 24 + 22 * pull, now * (160 + 400 * pull))
		if s.Spectacle then
			s.Spectacle.StepCollapse(hole, toCamera, pull)
		end
		local shrink = 1 - pull ^ 4
		local tremble = math.sin(now * 70) * (0.1 + 0.3 * pull)
		s.Stage.PlaceHero(
			CFrame.new(target:Lerp(hole, pull ^ 4) + Vector3.new(tremble, 0, 0))
				* CFrame.Angles(pull * 6, s.CameraYaw + pull * 9, tremble),
			math.max(0.1, HERO_REVEAL_SCALE * 1.05 * shrink)
		)
	end

	if broken and goesDark then
		broken.SetBlackout((t - collapseEnd + 0.06) / 0.06)
		if t >= COUNT_START_SHARE then
			local count =
				math.clamp((t - COUNT_START_SHARE) / (COUNT_END_SHARE - COUNT_START_SHARE), 0, 1)
			broken.SetCounter(count, accent)
			local tick = math.floor(count * COUNTER_TICKS)
			if tick > s.CounterTick then
				s.CounterTick = tick
				playSound("Tick", 0.6 + count * 1.6)
			end
		end
	end

	if t >= 1 then
		startReveal(s, center)
	end
end

local function stepReveal(s: Session, center: Vector3, now: number)
	local reveal = s.Reveal
	local level = s.Level
	local elapsed = now - s.PhaseStartedAt
	local target = getRevealPosition(s, center)
	local fly = 1 - (1 - math.clamp(elapsed / HERO_FLY_IN_SECONDS, 0, 1)) ^ 3
	local accent = if level >= 5
		then Color3.fromHSV((now * 0.55) % 1, 0.62, 1)
		else getAccent(s.Info.RewardRarity)

	-- Bursts out of the silhouette in full colour, overshooting its scale
	local overshoot = math.sin(math.clamp(elapsed / 0.4, 0, 1) * math.pi)
		* (0.25 + 0.75 * getPower(level))
	s.Stage.PlaceHero(
		CFrame.new(target + Vector3.new(0, math.sin(elapsed * 4) * 0.2, 0))
			* CFrame.Angles(math.sin(elapsed * 3) * 0.1, s.CameraYaw + elapsed * 2.6, 0),
		getRevealScale(s, elapsed) + overshoot
	)

	local behind = target - yawToDirection(s.CameraYaw) * (3.5 + 0.8 * level)
	if reveal.RayStuds > 0 then
		s.Stage.SetRays(behind, accent, reveal.RayStuds * (0.35 + 0.65 * fly), elapsed * 55)
	end
	if level >= 3 then
		s.Stage.SetPillar(behind, accent, 1 + 0.35 * level * fly + math.sin(elapsed * 22) * 0.35)
	end
	if level >= 5 and view then
		view.SetTitleColor(accent:Lerp(Color3.new(1, 1, 1), 0.35))
	end
	if s.RingsPlayed < reveal.RingCount and elapsed >= s.RingsPlayed * RING_INTERVAL_SECONDS then
		s.RingsPlayed += 1
		s.Stage.PlayRing(target, accent, 3, 16 + s.RingsPlayed * 7, 0.6)
	end
	if level >= EggGambleConfig.MaxLevel then
		s.Stage.SetBackdropGlow(1 - elapsed / WHITE_VOID_SECONDS)
	end
	-- The biggest reveals keep hitting instead of fading out after the first bang
	local remaining = reveal.RevealSeconds - elapsed
	if level >= 8 and remaining > 1 and elapsed >= (s.Aftershocks + 1) * AFTERSHOCK_SECONDS then
		s.Aftershocks += 1
		s.Stage.Burst(target, accent, reveal.BurstCount // 2)
		s.Stage.PlayRing(target, accent, 4, 90, 0.8)
		s.Stage.PlayRing(target, Color3.new(1, 1, 1), 2, 60, 0.6)
		shake(reveal.Shake * 0.5, 0.35)
		playSound("Boom", 0.65)
		if view then
			view.Flash(accent, 0.25)
		end
	end
	local spectacle = s.Spectacle
	if spectacle then
		-- Clears away in the last moments so the grab is easy to read
		local fade = math.clamp((elapsed - reveal.RevealSeconds + 0.25) / 0.25, 0, 1)
		spectacle.Step(target, yawToDirection(s.CameraYaw), elapsed, fade)
	end

	if elapsed >= reveal.RevealSeconds then
		if spectacle then
			spectacle.Hide()
		end
		s.Stage.SetBackdropGlow(0)
		s.Stage.SetRays(nil, accent, 1, 0)
		s.Stage.SetPillar(nil, accent, 1)
		s.Stage.SetTrailEnabled(true)
		playSound("Pop", 1.1)
		if view then
			view.Reset()
		end
		setPhase(s, "Grab")
	end
end

local function stepGrab(s: Session, center: Vector3, now: number)
	local t = math.clamp((now - s.PhaseStartedAt) / EggGambleConfig.GrabSeconds, 0, 1)
	local eased = t * t
	-- Same spot the server attaches the carried egg to, so the swap is not noticeable
	local fullScale = getRevealScale(s, s.Reveal.RevealSeconds)
	local chest = center + yawToDirection(s.CameraYaw) * 1.55 + Vector3.new(0, 0.3, 0)
	s.Stage.PlaceHero(
		CFrame.new(getRevealPosition(s, center):Lerp(chest, eased))
			* CFrame.Angles(0, s.CameraYaw + t * TAU, 0),
		fullScale + (HERO_CARRY_SCALE - fullScale) * eased
	)
	if t >= 1 then
		shake(0.5, 0.2)
		finish(s)
	end
end

local function stepCamera(dt: number)
	local s = session
	local target = if s then 1 else 0
	if cameraWeight == target and target == 0 then
		cameraRoot = nil
		return
	end
	local seconds = if s then CAMERA_BLEND_IN_SECONDS else CAMERA_BLEND_OUT_SECONDS
	local delta = dt / seconds
	cameraWeight = if target == 1
		then math.min(1, cameraWeight + delta)
		else math.max(0, cameraWeight - delta)

	local camera = Workspace.CurrentCamera
	local root = cameraRoot
	if not camera or not root or not root.Parent then
		cameraWeight = 0
		return
	end

	local shot = if s and s.Phase ~= "Ascent" then APEX_CAMERA else ASCENT_CAMERA
	if s then
		local isAscent = s.Phase == "Ascent"
		local rate = if isAscent then ASCENT_SHOT_RATE else CAMERA_SHOT_RATE
		local distance = shot.Distance
		if s.Phase == "Climb" then
			local pushed = getStepPower(s, math.max(1, s.ClimbIndex))
			distance += (CLIMB_CAMERA_DISTANCE - distance) * pushed
		elseif s.Phase == "Break" then
			distance = BREAK_CAMERA_DISTANCE
		elseif s.Phase == "Reveal" then
			distance += (s.Level - 1) * REVEAL_CAMERA_STEP
		end
		shotDistance = approach(shotDistance, distance, rate, dt)
		shotHeight = approach(shotHeight, shot.Height, rate, dt)
		local lookLift = if s.Phase == "Climb" or s.Phase == "Break" then CLIMB_LOOK_LIFT else 0
		shotLookHeight = approach(shotLookHeight, shot.LookHeight + lookLift, rate, dt)
		local roll = 0
		if not GuiService.ReducedMotionEnabled then
			if isAscent then
				roll = math.sin((os.clock() - s.StartedAt) * 1.9) * ASCENT_ROLL
			elseif s.Phase == "Break" then
				roll = BREAK_ROLL
			end
		end
		cameraRoll = approach(cameraRoll, roll, CAMERA_SHOT_RATE, dt)
		cameraYaw = s.CameraYaw
	end
	local center = root.Position
	local position = center
		+ yawToDirection(cameraYaw) * shotDistance
		+ Vector3.new(0, shotHeight, 0)
	local cinematic = CFrame.lookAt(position, center + Vector3.new(0, shotLookHeight, 0))
		* CFrame.Angles(0, 0, cameraRoll)
	-- CameraType stays Custom: this only overrides the frame, so control can never get stuck
	local smooth = cameraWeight * cameraWeight * (3 - 2 * cameraWeight)
	camera.CFrame = camera.CFrame:Lerp(cinematic, smooth)
end

local EggGambleController = {
	Order = 56,
}

local function step(dt: number)
	local s = session
	if s then
		local root = s.Info.Root
		if not root.Parent then
			EggGambleController.Abort()
		else
			local now = os.clock()
			local center = root.Position
			s.CameraYaw += dt * ((if s.Phase == "Ascent" then ASCENT_YAW_SPEED else APEX_YAW_SPEED) + s.SpecialYawSpeed)
			s.SpecialYawSpeed *= math.exp(-CAMERA_WHIP_DECAY * dt)
			if s.Phase == "Ascent" then
				stepAscent(s, center, now, dt)
			elseif s.Phase == "Spin" then
				stepSpin(s, center, now)
			elseif s.Phase == "Implode" then
				stepImplode(s, center, now)
			elseif s.Phase == "Climb" then
				stepClimb(s, center, now)
			elseif s.Phase == "Break" then
				stepBreak(s, center, now)
			elseif s.Phase == "Reveal" then
				stepReveal(s, center, now)
			elseif s.Phase == "Grab" then
				stepGrab(s, center, now)
			end
			if s.RealityBreak then
				s.RealityBreak.Step(dt)
			end
			if session == s then
				if s.Phase ~= "Ascent" then
					-- Fades in with the ring and clears as the egg is grabbed
					local target = if s.Phase == "Grab"
						then 0
						else BACKDROP_STRENGTH + (1 - BACKDROP_STRENGTH) * getVoidAmount(s)
					s.BackdropStrength = approach(s.BackdropStrength, target, 7, dt)
					local toCamera = yawToDirection(s.CameraYaw)
					local behind = if s.Spectacle
							and (s.Phase == "Reveal" or s.Phase == "Break")
						then SPECTACLE_BACKDROP_STUDS
						else BACKDROP_BEHIND_STUDS
					s.Stage.SetBackdrop(center - toCamera * behind, center, s.BackdropStrength)
				end
				local isApexShot = s.Phase == "Climb" or s.Phase == "Break" or s.Phase == "Reveal"
				s.Stage.StepRings(now, if isApexShot then getRevealPosition(s, center) else nil)
			end
		end
	end
	stepCamera(dt)
	-- After the camera, because the wind is placed around it
	if session and session.Phase == "Ascent" and ascentView then
		-- The climb is fastest at liftoff and slows into the apex, and so does the wind
		local progress = math.clamp((os.clock() - session.StartedAt) / session.Info.Duration, 0, 1)
		ascentView.StepWind((1 - progress) ^ 0.7, session.BiomeColor, dt)
	end
end

local function onSkip()
	local s = session
	if not s or (os.clock() - s.PhaseStartedAt) < SKIP_LOCK_SECONDS then
		return
	end
	-- Each phase ends through its own normal exit, so skipping can never miss a cleanup step
	if s.Phase ~= "Ascent" and s.Phase ~= "Grab" and s.Phase ~= "Done" then
		s.PhaseStartedAt = os.clock() - SKIP_AHEAD_SECONDS
	end
end

-- Builds the ring order: real odds decide how many slots show the upgrade
local function layOutCarousel(s: Session)
	local info = s.Info
	local upgrade = info.UpgradeRarity
	local upgradeSlots = if upgrade
		then EggGambleConfig.GetUpgradeSlotCount(info.UpgradeChance)
		else 0
	if upgradeSlots == 0 or not upgrade then
		return
	end
	local total = EggGambleConfig.CarouselSlots
	for i = 1, total do
		s.SlotRarities[i] = if i <= upgradeSlots then upgrade else info.BaseRarity
	end
	rng:Shuffle(s.SlotRarities)

	local winners: { number } = {}
	for i, rarity in s.SlotRarities do
		-- An egg that climbs further than one tier still leaves the wheel as an upgrade
		if (rarity == upgrade) == (info.RewardRarity ~= info.BaseRarity) then
			table.insert(winners, i)
		end
	end
	if #winners == 0 then
		table.clear(s.SlotRarities)
		return
	end
	s.WinnerIndex = winners[rng:NextInteger(1, #winners)]
	-- Whole turns plus the exact offset that parks the winner at the front
	s.SpinTotal = TAU * EggGambleConfig.SpinTurns - (s.WinnerIndex - 1) * (TAU / total)
end

function EggGambleController.Begin(info: GambleInfo)
	EggGambleController.Abort()
	local now = os.clock()
	local janitor = Janitor.new()
	local stage = EggGambleStage.new()
	janitor:Add(stage.Destroy)
	local ascent = SkyAscentStage.new(
		info.StartPos,
		info.ColumnCenter,
		math.min(info.ApexY, SkyBiomeConfig.MaxVisualApexY)
	)
	janitor:Add(ascent.Destroy)
	local biomeColor = SkyBiomeConfig.GetBiomeForAltitude(info.StartPos.Y).AccentColor

	local yaw = 0
	local camera = Workspace.CurrentCamera
	if camera then
		local offset = camera.CFrame.Position - info.Root.Position
		yaw = math.atan2(offset.X, offset.Z)
	end

	local ladder = SkyBiomeConfig.GetRewardLadder(info.BaseRarity, info.UpgradeChance)
	local climbSteps, chance =
		SkyBiomeConfig.GetRollResult(info.BaseRarity, info.RewardRarity, info.UpgradeChance)
	local level = EggGambleConfig.GetLevelForChance(chance)
	if ladder[climbSteps + 1].Rarity ~= info.RewardRarity then
		-- A bonus gave an egg this jump could not roll by itself: show it without any odds
		ladder = { { Rarity = info.RewardRarity, Chance = 1 } }
	end

	local s: Session = {
		Info = info,
		Janitor = janitor,
		Stage = stage,
		Ascent = ascent,
		BiomeColor = biomeColor,
		LastAltitudeTick = 0,
		LastTickSoundAt = 0,
		Mystery = nil,
		Phase = "Ascent",
		PhaseStartedAt = now,
		StartedAt = now,
		CameraYaw = yaw,
		HeroRarity = FIRST_EGG,
		HeroPoppedAt = now,
		SlotRarities = {},
		WinnerIndex = 0,
		SpinTotal = 0,
		LastTickIndex = 0,
		RingsPlayed = 0,
		BackdropStrength = 0,
		Ladder = ladder,
		ClimbSteps = climbSteps,
		ClimbIndex = 0,
		Level = level,
		Reveal = EggGambleConfig.GetReveal(level),
		Spectacle = nil,
		RealityBreak = nil,
		CrackHits = 0,
		CounterTick = 0,
		Aftershocks = 0,
		SpecialYawSpeed = 0,
	}
	session = s
	cameraRoot = info.Root
	shotDistance = LIFTOFF_CAMERA.Distance
	shotHeight = LIFTOFF_CAMERA.Height
	shotLookHeight = LIFTOFF_CAMERA.LookHeight
	cameraRoll = 0
	HudMode.SetLaunching(true)
	hideHud(s)
	if ascentView then
		ascentView.Begin(
			info.TimingLabel,
			info.TimingMultiplier,
			if info.TimingLabel == "PERFECT!"
				then Color3.fromRGB(80, 255, 130)
				else Color3.fromRGB(255, 210, 60)
		)
	end
	if not GuiService.ReducedMotionEnabled then
		CameraEngine.TriggerFovPunch(18, 1)
	end
	playSound("Boom", 0.7)

	stage.SetHero(FIRST_EGG, getAccent(FIRST_EGG))
	stage.PlaceHero(CFrame.new(info.Root.Position), 0.3)
	stage.SetTrailEnabled(true)
	hideColumnParts(s)
	playSound("Pop", 0.8)

	-- Build one carousel egg per frame during the climb so the apex never hitches
	layOutCarousel(s)
	janitor:Add(task.spawn(function()
		for _, rarity in s.SlotRarities do
			task.wait()
			stage.AddSlot(rarity)
		end
		if level >= 4 then
			task.wait()
			local spectacle =
				EggSpectacleStage.new(info.RewardRarity, level, getAccent(info.RewardRarity))
			s.Spectacle = spectacle
			janitor:Add(spectacle.Destroy)
		end
		if level >= BLACKOUT_LEVEL then
			task.wait()
			local broken = RealityBreakView.new(level, chance)
			s.RealityBreak = broken
			janitor:Add(broken.Destroy)
		end
	end))

	janitor:Add(
		UserInputService.InputBegan:Connect(function(input: InputObject, _gameProcessed: boolean)
			if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
				onSkip()
			end
		end)
	)
end

-- Crossed a biome border: blow through its warp gate, and evolve the egg if this sky guarantees a better one
function EggGambleController.EnterBiome(rarity: EggRarity, biomeName: string, biomeColor: Color3)
	local s = session
	if not s or s.Phase ~= "Ascent" then
		return
	end
	s.BiomeColor = biomeColor
	s.Ascent.SetAccent(biomeColor)
	shotDistance = math.min(MAX_ASCENT_CAMERA_DISTANCE, shotDistance + GATE_CAMERA_KICK)
	if view then
		view.Flash(biomeColor:Lerp(Color3.new(1, 1, 1), 0.4), 0.4)
	end
	if ascentView then
		ascentView.StampBiome(biomeName, biomeColor)
	end
	if not GuiService.ReducedMotionEnabled then
		CameraEngine.TriggerFovPunch(16, 0.6)
	end
	shake(1.1, 0.35)
	playSound("Boom", 1.3)
	if s.HeroRarity == rarity then
		return
	end
	s.HeroRarity = rarity
	s.HeroPoppedAt = os.clock()
	local accent = getAccent(rarity)
	local position = s.Info.Root.Position + Vector3.new(0, HERO_ASCENT_HEIGHT, 0)
	s.Stage.SetHero(rarity, accent)
	s.Stage.PlayRing(position, accent, 2, 18, 0.45)
	s.Stage.Burst(position, accent, 16)
	playSound("Pop", 1 + (table.find(EggConfig.Order, rarity) or 1) * 0.08)
	if view then
		view.PopEvolve(rarity, accent)
	end
end

function EggGambleController.ReachApex()
	local s = session
	if not s or s.Phase ~= "Ascent" then
		return
	end
	s.Stage.SetTrailEnabled(false)
	s.Ascent.Stop()
	if ascentView then
		ascentView.Hide()
	end
	local info = s.Info
	if view then
		view.SetCinematicBars(true)
		view.SetSkipVisible(true)
	end
	shake(0.6, 0.25)

	local upgrade = info.UpgradeRarity
	if #s.SlotRarities > 0 and upgrade then
		if view then
			local chips: { EggGambleView.OddsChip } = {
				{
					Rarity = info.BaseRarity,
					Color = getAccent(info.BaseRarity),
					Odds = "GUARANTEED",
				},
			}
			-- The next egg up and the best one of all
			local top = #s.Ladder
			for _, index in if top > 2 then { 2, top } else { top } do
				local option = s.Ladder[index]
				if index > 1 and option then
					table.insert(chips, {
						Rarity = option.Rarity,
						Color = getAccent(option.Rarity),
						Odds = SkyBiomeConfig.FormatOneIn(option.Chance),
					})
				end
			end
			view.ShowOdds(chips)
		end
		setPhase(s, "Spin")
	else
		startClimb(s, info.Root.Position)
	end
end

function EggGambleController.IsPlaying(): boolean
	return session ~= nil
end

-- True once the result is on screen, so the HUD never spoils the spin
function EggGambleController.IsRevealed(): boolean
	local s = session
	return s == nil or s.Phase == "Reveal" or s.Phase == "Grab"
end

-- Full length of the show at the apex, 0 when none is playing
function EggGambleController.GetApexHoldSeconds(): number
	local s = session
	return if s
		then EggGambleConfig.GetApexHoldSeconds(
			s.Info.UpgradeChance,
			s.ClimbSteps,
			s.Ladder[s.ClimbSteps + 1].Chance
		)
		else 0
end

function EggGambleController.GetVoidAmount(): number
	return if session then getVoidAmount(session) else 0
end

-- Horizontal direction from the player toward the cinematic camera
function EggGambleController.GetFacing(): Vector3
	return yawToDirection(if session then session.CameraYaw else cameraYaw)
end

-- Immediate teardown (respawn, or the server started the Sky-Drop first)
function EggGambleController.Abort()
	local s = session
	if s then
		finish(s)
	end
end

function EggGambleController.Init()
	for name, def in SFX :: { [string]: { Id: string, Volume: number } } do
		local sound = Instance.new("Sound")
		sound.Name = "PupuEggGamble" .. name
		sound.SoundId = def.Id
		sound.Volume = def.Volume
		sound.Parent = SoundService
		sounds[name] = sound
		globalJanitor:Add(sound)
	end
end

function EggGambleController.Start()
	view = EggGambleView.new(onSkip)
	ascentView = SkyAscentView.new()
	-- After Roblox's camera scripts, before CameraEngine (+5) so its shake still applies on top
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 3, step)
	globalJanitor:Add(function()
		RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
	end)
end

function EggGambleController.Cleanup()
	EggGambleController.Abort()
	globalJanitor:Cleanup()
	if view then
		view.Destroy()
		view = nil
	end
	if ascentView then
		ascentView.Destroy()
		ascentView = nil
	end
	table.clear(sounds)
end

return table.freeze(EggGambleController)
