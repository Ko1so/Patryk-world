--!strict
-- M18: runs the hatch shows. Takes requests, puts hatches that belong together into one show, takes over the screen,
-- plays, skips, and always gives everything back: camera, light, HUD, controls and music.
-- The pet was rolled and saved by the server long before; nothing here can change or lose it.

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local HatchConfig = require(ConfigFolder:WaitForChild("HatchConfig"))
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig"))
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig"))
local EggModelFactory = require(Shared:WaitForChild("Utils"):WaitForChild("EggModelFactory"))
local HatchModels = require(Shared:WaitForChild("Utils"):WaitForChild("HatchModels"))
local PetVisualBuilder = require(Shared:WaitForChild("Utils"):WaitForChild("PetVisualBuilder"))

local SettingsController =
	require(script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("SettingsController"))
local HudMode = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("HudMode"))
local HatchAdopt = require(script.Parent:WaitForChild("HatchAdopt"))
local HatchAudio = require(script.Parent:WaitForChild("HatchAudio"))
local HatchAvatar = require(script.Parent:WaitForChild("HatchAvatar"))
local HatchCast = require(script.Parent:WaitForChild("HatchCast"))
local HatchContext = require(script.Parent:WaitForChild("HatchContext"))
local HatchCover = require(script.Parent:WaitForChild("HatchCover"))
local HatchFrame = require(script.Parent:WaitForChild("HatchFrame"))
local HatchMotions = require(script.Parent:WaitForChild("HatchMotions"))
local HatchPetMotion = require(script.Parent:WaitForChild("HatchPetMotion"))
local HatchReveal = require(script.Parent:WaitForChild("HatchReveal"))
local HatchShell = require(script.Parent:WaitForChild("HatchShell"))
local HatchStage = require(script.Parent:WaitForChild("HatchStage"))
local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))
local HatchView = require(script.Parent:WaitForChild("HatchView"))

type Tier = HatchConfig.Tier
type Show = HatchReveal.Show
type PetMotion = HatchTypes.PetMotion

export type Request = {
	-- The egg that opens: picks the show
	EggRarity: string,
	-- With gate, fuse and HUGE words, as the player reads it
	PetName: string,
	-- Without them: picks model and movement
	BaseName: string,
	PetRarity: string,
	-- Share of this pet in its egg; nil when it was not rolled
	Chance: number?,
	CashPerSec: number,
	IsNew: boolean,
	IsHuge: boolean,
	IsSecret: boolean,
	-- Bought or earned, never from an incubator: plays the vault show
	IsExclusive: boolean?,
	Note: string?,
}

type Entry = { Request: Request, Tier: Tier, Chance: number }

type Session = {
	Entries: { Entry },
	Tier: Tier,
	State: "Cover" | "Show" | "Leaving" | "Done",
	Time: number,
	StartedAt: number,
	Timing: HatchTypes.Timing,
	Context: HatchContext.Context?,
	Stage: HatchStage.Stage?,
	Palette: HatchTypes.Palette,
	Veil: HatchTypes.VeilSpec?,
	Quality: number,
	Packs: { HatchModels.PackDef },
	WantsSkip: boolean,
	CardAt: number?,
	ConfirmUntil: number,
}

local WORLD = "World"
-- Giants, props and skies of a show; the egg and its pets have packs of their own and may come later
local SHOW_PREFIX = "Show"
local SECRET_PROPS = "ShowSecrets"
-- Parts of a model that is not from a pack: the star of the show, and the others of a multi-hatch
local MAX_HERO_PARTS, MAX_OTHER_PARTS = 120, 36
-- EggModelFactory builds eggs for a viewer on the other side
local EGG_TURN = CFrame.Angles(0, math.pi, 0)
-- After every other camera and lighting step (VisualAtmosphereController writes at Last)
local STEP_PRIORITY = Enum.RenderPriority.Last.Value + 1
local STEP_NAME = "HatchShow"
local MIN_CARD_SECONDS = 0.45
local CONFIRM_SECONDS = 2.5
local WATCHDOG_SECONDS = 8
local MAX_FRAME = 0.1
local FX = "Fx"
local SLOW_FRAME = 1 / 26

local FALLBACK_PALETTE: HatchTypes.Palette = {
	Cover = Color3.fromRGB(78, 96, 190),
	Main = Color3.fromRGB(120, 150, 255),
	Accent = Color3.fromRGB(255, 214, 90),
	Light = Color3.fromRGB(255, 255, 255),
	Dark = Color3.fromRGB(24, 26, 62),
}
local FALLBACK_TIMING: HatchTypes.Timing = { Pop = 0, Card = 0.05, Settle = 0.1 }

local HIDDEN_CORE_GUI = {
	Enum.CoreGuiType.PlayerList,
	Enum.CoreGuiType.Chat,
	Enum.CoreGuiType.Backpack,
	Enum.CoreGuiType.EmotesMenu,
}
-- Roblox's own touch buttons; switched off through GuiService instead
local KEPT_SCREENS: { [string]: boolean } = { TouchGui = true }

local localPlayer = Players.LocalPlayer
local rng = Random.new()

local session: Session? = nil
local waiting: { Entry } = {}
local groupToken = 0
local averageFrame = 1 / 60
local giveBackScreen: (() -> ())? = nil

-- Every show uses these
local BASE_SOUNDS = {
	"Pop",
	"RevealCommon",
	"RevealRare",
	"RevealLegendary",
	"RevealSecret",
	"TierNote",
	"Skip",
	"CardIn",
	"CountTick",
	"Sparkle",
	"ChimeNote",
	"EyesOpen",
	"GlassClonk",
	"GlassRain",
	"GlassShatter",
	"FlutterMany",
}

local HatchDirector = {}

-- ------------------------------------------------------------------ what to play

-- What the show of an egg needs, but only when every mesh of it is in the place. Not the egg and not the pets: those can
-- be any model.
local function findShow(rarity: string): (Show?, HatchModels.PackDef?)
	local pack = HatchModels.FindWholePack(SHOW_PREFIX .. rarity)
	if not pack then
		-- One pack for everything, as the sample has it
		pack = HatchModels.FindWholePack(rarity)
		pack = if pack and pack.dome then pack else nil
	end
	if not pack or not HatchModels.FindWholePack(FX) or not HatchModels.FindWholePack(WORLD) then
		return nil, nil
	end
	local show = HatchMotions.GetShow(rarity)
	return show, if show then pack else nil
end

type StageEgg = {
	Def: HatchModels.ModelDef,
	Shards: HatchModels.ModelDef?,
	Cracks: HatchModels.ModelDef?,
}

-- The finished egg of a pack; else the model that the rest of the game shows: a dropped-in file or the one built from parts
local function getEgg(rarity: string, light: Color3): StageEgg?
	local egg = HatchModels.Find(rarity, "egg")
	local shards = HatchModels.Find(rarity, "shards")
	if egg and shards then
		return { Def = egg, Shards = shards, Cracks = nil }
	end
	local built = EggModelFactory.BuildEggModel(rarity :: any, { Name = "HatchEgg" })
	local def = HatchAdopt.Egg(built.Model, EGG_TURN, MAX_HERO_PARTS)
	if not def then
		return nil
	end
	-- For a shell with a picture on it: a file may say its colour, else the egg's own light is the best guess
	local config = EggConfig.GetByRarity(rarity)
	local shellColor = built.Model:GetAttribute("ShellColor")
	local cast, release = HatchCast.New(def)
	local ok, broken = pcall(
		HatchShell.New,
		def,
		HatchModels.GetPack(WORLD),
		if typeof(shellColor) == "Color3"
			then shellColor
			elseif config then config.BeaconColor
			else light,
		cast
	)
	release()
	if not ok then
		warn(`[Hatch] the {rarity} egg cannot crack: {broken}`)
		return { Def = def, Shards = nil, Cracks = nil }
	end
	return { Def = def, Shards = broken.Shards, Cracks = broken.Cracks }
end

-- The model of a pet and its pack. Without a pack it is the model that the rest of the game shows.
local function getPet(
	request: Request,
	maxParts: number
): (HatchModels.ModelDef?, HatchModels.PackDef?)
	local def, home = HatchModels.FindPet(request.BaseName, request.PetRarity)
	local isPlain = request.PetName == request.BaseName
		or request.PetName == "HUGE " .. request.BaseName
	if def and isPlain then
		return def, home
	end
	local folder = Instance.new("Folder")
	local ok, built = pcall(
		PetVisualBuilder.Build :: any,
		folder,
		request.PetName,
		request.PetRarity,
		{ IsHuge = false, ScaleOverride = 1 }
	)
	if not ok then
		warn(`[Hatch] {request.PetName} cannot be built: {built}`)
		return def, home
	end
	if not def then
		return HatchAdopt.Pet(built.Model, maxParts), nil
	end
	local rig = built.Hatch
	if not rig then
		return def, home
	end
	-- A golden or diamond one: the meshes of the pack with the finish that the builder gave its coat
	local own = table.clone(def)
	own.Meshes = {}
	for i, mesh in def.Meshes do
		local copy = table.clone(mesh)
		local part = rig.Parts[i] and rig.Parts[i].Part
		if part then
			copy.Source = part
			copy.Color = part.Color
			copy.Alpha = part.Transparency
			copy.Unlit = part.Material == Enum.Material.Neon
			copy.Kind = if copy.Unlit
				then "glow"
				elseif mesh.Kind == "glow" then "skin"
				else mesh.Kind
		end
		own.Meshes[i] = copy
	end
	return own, home
end

-- How a pet moves: its own way from pets.luau, or the way of all pets that have none
local function findMotion(baseName: string, rarity: string, def: HatchModels.ModelDef?): PetMotion?
	local own = HatchMotions.FindPet(baseName, rarity)
	if own and HatchModels.FindPet(baseName, rarity) then
		return own
	end
	return if def then HatchPetMotion.For(def) else nil
end

local function getQuality(): number
	if averageFrame > SLOW_FRAME or SettingsController.Get("LowDetail") == true then
		return 1
	end
	local level = UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	if level == 0 then
		return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
			then 2
			else 3
	end
	return if level <= 3 then 1 elseif level <= 6 then 2 else 3
end

local function isReady(): boolean
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return HudMode.Get() == "Lobby" and humanoid ~= nil and humanoid.Health > 0
end

-- ------------------------------------------------------------------ taking over the screen

local function getControls(): any?
	local scripts = localPlayer:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("PlayerModule")
	if not module then
		return nil
	end
	local ok, controls = pcall(function()
		return (require :: any)(module):GetControls()
	end)
	return if ok then controls else nil
end

local function newInput(): InputContext
	local context = Instance.new("InputContext")
	context.Name = "HatchInput"
	context.Priority = 5000
	context.Sink = true
	local press = Instance.new("InputAction")
	press.Name = "HatchPress"
	press.Type = Enum.InputActionType.Bool
	press.Parent = context
	for _, key in
		{
			Enum.KeyCode.Space,
			Enum.KeyCode.Return,
			Enum.KeyCode.E,
			Enum.KeyCode.ButtonA,
			Enum.KeyCode.ButtonB,
		}
	do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = press
	end
	press.Pressed:Connect(function()
		if HatchView.OnTap then
			HatchView.OnTap()
		end
	end)
	context.Parent = localPlayer:WaitForChild("PlayerGui")
	return context
end

local function takeScreen()
	if giveBackScreen then
		return
	end
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local hidden: { ScreenGui } = {}
	local function hide(gui: Instance)
		if
			gui:IsA("ScreenGui")
			and gui.Enabled
			and not KEPT_SCREENS[gui.Name]
			and not HatchView.IsOwnScreen(gui)
		then
			gui.Enabled = false
			table.insert(hidden, gui)
		end
	end
	HatchView.Open()
	for _, gui in playerGui:GetChildren() do
		hide(gui)
	end
	local added = playerGui.ChildAdded:Connect(hide)

	local core: { [Enum.CoreGuiType]: boolean } = {}
	for _, kind in HIDDEN_CORE_GUI do
		core[kind] = StarterGui:GetCoreGuiEnabled(kind)
		StarterGui:SetCoreGuiEnabled(kind, false)
	end
	local hadPrompts = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
	local hadTouch = GuiService.TouchControlsEnabled
	GuiService.TouchControlsEnabled = false
	local selected = GuiService.SelectedObject
	GuiService.SelectedObject = nil
	local controls = getControls()
	if controls then
		controls:Disable()
	end
	local input = newInput()

	local camera = Workspace.CurrentCamera
	local view = if camera then camera.CFrame else nil
	local fov = if camera then camera.FieldOfView else 70

	giveBackScreen = function()
		giveBackScreen = nil
		added:Disconnect()
		input:Destroy()
		local now = Workspace.CurrentCamera
		if now then
			local character = localPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				now.CameraSubject = humanoid
			end
			now.FieldOfView = fov
			now.CameraType = Enum.CameraType.Custom
			if view then
				now.CFrame = view
			end
		end
		for _, gui in hidden do
			gui.Enabled = true
		end
		for kind, wasEnabled in core do
			if wasEnabled then
				StarterGui:SetCoreGuiEnabled(kind, true)
			end
		end
		ProximityPromptService.Enabled = hadPrompts
		GuiService.TouchControlsEnabled = hadTouch
		if selected and selected:IsDescendantOf(game) then
			GuiService.SelectedObject = selected
		end
		if controls then
			controls:Enable()
		end
		localPlayer:SetAttribute("CinematicSilence", nil)
		HatchView.Close()
	end
end

-- ------------------------------------------------------------------ the card

local function getOthers(entries: { Entry }): { { Name: string, Tier: Tier, Count: number } }
	local list: { { Name: string, Tier: Tier, Count: number } } = {}
	for i = 2, #entries do
		local entry = entries[i]
		local found = false
		for _, item in list do
			if item.Name == entry.Request.PetName then
				item.Count += 1
				found = true
				break
			end
		end
		if not found then
			table.insert(list, { Name = entry.Request.PetName, Tier = entry.Tier, Count = 1 })
		end
	end
	return list
end

local function showCard(s: Session, portrait: Model?)
	local hero = s.Entries[1]
	local request = hero.Request
	s.CardAt = os.clock()
	HatchView.ShowCard({
		Tier = hero.Tier,
		Label = if request.IsExclusive then HatchConfig.ExclusiveLabel else nil,
		Name = request.PetName,
		-- The same text as the last number of the counter
		Odds = if request.Chance then HatchConfig.FormatOdds(1 / request.Chance) else nil,
		Cash = `+{PetMutationConfig.FormatCash(request.CashPerSec)}/s`,
		IsNew = request.IsNew,
		Note = request.Note,
		Others = getOthers(s.Entries),
		Portrait = portrait,
	})
	HatchAudio.Play("CardIn", {}, nil)
end

-- ------------------------------------------------------------------ session

local startNext: () -> ()

local function dropStage(s: Session)
	RunService:UnbindFromRenderStep(STEP_NAME)
	local stage = s.Stage
	s.Stage = nil
	s.Context = nil
	if stage then
		stage.Destroy()
	end
end

-- Leaves at once: death, a launch, an error. The pets are safe in the profile.
local function abort(s: Session)
	if s.State == "Done" then
		return
	end
	s.State = "Done"
	session = nil
	dropStage(s)
	HatchCover.Drop()
	HatchAudio.StopAll(0.1)
	if giveBackScreen then
		giveBackScreen()
	end
	task.defer(startNext)
end

local function finish(s: Session)
	if s.State == "Leaving" or s.State == "Done" then
		return
	end
	s.State = "Leaving"
	HatchAudio.StopAll(0.25)
	local seconds, isVeil = HatchCover.Close("Out", s.Palette, s.Veil, s.Packs, s.Quality)
	if isVeil then
		-- The card is flat and would lie on top of the breaking picture
		HatchView.HideCard()
	end
	task.delay(seconds + 0.02, function()
		if s.State ~= "Leaving" then
			return
		end
		s.State = "Done"
		session = nil
		dropStage(s)
		HatchView.HideCard()
		if #waiting > 0 and isReady() then
			-- The next show opens behind the same cover
			startNext()
			return
		end
		local give = giveBackScreen
		if not give then
			HatchCover.Drop()
			return
		end
		give()
		task.delay(HatchCover.Open("Out") + 0.05, function()
			if session == nil and giveBackScreen == nil then
				HatchView.Close()
			end
		end)
	end)
end

local function step(s: Session, dt: number)
	local context = s.Context
	if not context or not s.Stage then
		return
	end
	if HudMode.Get() ~= "Lobby" then
		abort(s)
		return
	end
	local isSeeking = false
	s.Time += math.min(dt, MAX_FRAME)
	if s.WantsSkip then
		s.WantsSkip = false
		if s.Time < s.Timing.Settle then
			s.Time = s.Timing.Settle
			isSeeking = true
			s.Stage.ClearParticles()
		end
	end
	context:Step(s.Time, dt, isSeeking)
	s.Stage.Hold()
	local now = os.clock()
	if s.ConfirmUntil > 0 and now > s.ConfirmUntil then
		s.ConfirmUntil = 0
		if not s.CardAt then
			HatchView.SetSkip("Skip")
		end
	end
	local showcase = HatchConfig.ShowcaseSeconds[s.Tier]
	if
		(s.CardAt and now - s.CardAt > showcase)
		or now - s.StartedAt > s.Timing.Settle + showcase + WATCHDOG_SECONDS
	then
		finish(s)
	end
end

local function bindStep(s: Session)
	RunService:UnbindFromRenderStep(STEP_NAME)
	RunService:BindToRenderStep(STEP_NAME, STEP_PRIORITY, function(dt: number)
		averageFrame += (dt - averageFrame) * 0.05
		xpcall(step, function(problem: any)
			warn(`[Hatch] show stopped: {debug.traceback(tostring(problem))}`)
			task.defer(abort, s)
		end, s, dt)
	end)
end

local function skip(s: Session)
	if s.State ~= "Show" or s.CardAt then
		return
	end
	s.WantsSkip = true
	HatchAudio.StopAll(0.12)
	HatchAudio.Play("Skip", {}, nil)
end

local function press(isButton: boolean)
	local s = session
	if not s or s.State ~= "Show" then
		return
	end
	local now = os.clock()
	if s.CardAt then
		if now - s.CardAt >= MIN_CARD_SECONDS then
			finish(s)
		end
		return
	end
	if now - s.StartedAt < HatchConfig.SkipGraceSeconds then
		return
	end
	-- One stray tap must not cost a player the best moment of the week
	local isPrecious = s.Tier == "Legendary" or s.Tier == "Secret"
	if isPrecious and not isButton and s.ConfirmUntil == 0 then
		s.ConfirmUntil = now + CONFIRM_SECONDS
		HatchView.SetSkip("Confirm")
		return
	end
	skip(s)
end

local function loadAsync(defs: { HatchModels.ModelDef })
	local wanted: { Instance } = {}
	local isKnown: { [string]: boolean } = {}
	for _, def in defs do
		for _, mesh in def.Meshes do
			if mesh.Source then
				if mesh.Name == "part:Mesh" then
					table.insert(wanted, mesh.Source)
				end
				continue
			end
			local template = if isKnown[mesh.Name] then nil else HatchModels.GetTemplate(mesh.Name)
			isKnown[mesh.Name] = true
			if template then
				table.insert(wanted, template)
			end
		end
	end
	ContentProvider:PreloadAsync(wanted)
end

-- Everything a show of this egg may use, while there is time for it
local function preloadAsync(rarity: string)
	for _, name in { SHOW_PREFIX .. rarity, rarity, FX, WORLD } do
		local defs: { HatchModels.ModelDef } = {}
		for key, def in HatchModels.GetPack(name) or {} do
			if string.sub(key, 1, 4) ~= "pet:" then
				table.insert(defs, def)
			end
		end
		loadAsync(defs)
	end
end

-- Waits for exactly what this show has put on the stage, also what a secret pet brought along
local function waitForMeshes(context: HatchContext.Context)
	local defs: { HatchModels.ModelDef } = {}
	for _, puppet in context._puppets do
		if puppet ~= context.Actor then
			table.insert(defs, puppet.Def)
		end
	end
	local isLoaded = false
	task.spawn(function()
		pcall(loadAsync, defs)
		isLoaded = true
	end)
	local deadline = os.clock() + HatchConfig.MaxPreloadSeconds
	while not isLoaded and os.clock() < deadline do
		task.wait()
	end
end

local function getScreen(s: Session): HatchFrame.Screen
	local camera = workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	return {
		Aspect = size.X / math.max(size.Y, 1),
		CardTop = HatchView.GetCardTop(s.Entries[1].Request.Note ~= nil, #getOthers(s.Entries)),
	}
end

-- What every show may use besides its own pack
local function getSharedPacks(): { HatchModels.PackDef }
	local packs = { HatchModels.GetPack(FX) :: HatchModels.PackDef }
	if HatchModels.Find(WORLD, "w_ground") then
		table.insert(packs, HatchModels.GetPack(WORLD) :: HatchModels.PackDef)
	end
	return packs
end

local function playShow(s: Session, show: Show, pack: HatchModels.PackDef): boolean
	local pets: { HatchTypes.ShowPet } = {}
	-- Which entry each of them is
	local order: { number } = {}
	local packs = table.clone(s.Packs)
	for i, entry in s.Entries do
		if i > HatchConfig.MaxLineup then
			break
		end
		local request = entry.Request
		local def, home = getPet(request, if i == 1 then MAX_HERO_PARTS else MAX_OTHER_PARTS)
		if def then
			if i == 1 and home and home ~= pack then
				-- A secret or exclusive pet brings props of its own
				table.insert(packs, 2, home)
			end
			if i == 1 and request.IsSecret then
				local props = HatchModels.FindWholePack(SECRET_PROPS)
				if props then
					table.insert(packs, 2, props)
				end
			end
			table.insert(order, i)
			table.insert(pets, {
				Name = request.PetName,
				BaseName = request.BaseName,
				Tier = entry.Tier,
				Chance = request.Chance,
				IsHuge = request.IsHuge,
				Def = def,
			})
		elseif i == 1 then
			-- No model of the best pet: a show without its star makes no sense
			return false
		end
	end
	local config = show.Config
	local egg = getEgg(s.Entries[1].Request.EggRarity, config.CoreColor or config.Palette.Light)
	if not egg then
		return false
	end
	local sun = HatchContext.NewSun(config)
	local stage = HatchStage.new({
		Quality = s.Quality,
		Reduced = GuiService.ReducedMotionEnabled,
		Sun = sun,
		Flash = function(color: Color3, strength: number, fade: number)
			if SettingsController.AllowsFlashes() then
				HatchView.Flash(color, strength, fade)
			end
		end,
		Sound = HatchAudio.Play,
		Caption = HatchView.Caption,
		Counter = HatchView.SetCounter,
		Card = function()
			showCard(s, nil)
		end,
	})
	s.Stage = stage
	local context = HatchContext.new({
		Tier = s.Tier,
		Timing = s.Timing,
		Palette = config.Palette,
		Look = config.Look,
		CoreColor = config.CoreColor,
		Packs = packs,
		EggDef = egg.Def,
		ShardsDef = egg.Shards,
		CracksDef = egg.Cracks,
		Pets = pets,
		Seed = rng:NextInteger(1, 1e6),
		Sun = sun,
		MakeActor = function(): HatchContext.ActorModel?
			local avatar = HatchAvatar.Copy()
			if not avatar then
				return nil
			end
			return { Def = avatar.Def, Handle = stage.Adopt(avatar.Model, avatar.Parts) }
		end,
		Screen = getScreen(s),
		Backend = stage.Backend,
	})
	context.Cam.CanShake = SettingsController.AllowsShake()
	context.CanFlash = SettingsController.AllowsFlashes()
	s.Context = context
	local motions: { [string]: PetMotion } = {}
	HatchReveal.Compose(context, show, function(baseName: string)
		if motions[baseName] then
			return motions[baseName]
		end
		for i, info in pets do
			if info.BaseName == baseName then
				local motion = findMotion(baseName, s.Entries[order[i]].Request.PetRarity, info.Def)
				if motion then
					motions[baseName] = motion
				end
				return motion
			end
		end
		return nil
	end)
	waitForMeshes(context)
	return true
end

-- Without meshes the player still sees at once what hatched
local function playCardOnly(s: Session)
	local request = s.Entries[1].Request
	local folder = Instance.new("Folder")
	local ok, built = pcall(
		PetVisualBuilder.Build :: any,
		folder,
		request.PetName,
		request.PetRarity,
		{ IsHuge = false }
	)
	s.Timing = FALLBACK_TIMING
	showCard(s, if ok then built.Model else nil)
	folder:Destroy()
	task.delay(HatchConfig.ShowcaseSeconds[s.Tier], function()
		finish(s)
	end)
end

local function run(s: Session)
	local rarity = s.Entries[1].Request.EggRarity
	local show, pack = findShow(rarity)
	if show and pack then
		s.Palette = show.Config.Palette
		s.Timing = show.Config.Timing[s.Tier]
		s.Veil = show.Config.Veil
		s.Packs = getSharedPacks()
		local eggPack = HatchModels.GetPack(rarity)
		if eggPack and eggPack ~= pack then
			table.insert(s.Packs, 1, eggPack)
		end
		table.insert(s.Packs, 1, pack)
	end
	takeScreen()
	HatchAudio.Begin()
	task.wait((HatchCover.Close("In", s.Palette, s.Veil, s.Packs, s.Quality)))
	if s.State ~= "Cover" then
		return
	end
	-- Also taken away again: the show before this one may have been a rarer one
	localPlayer:SetAttribute(
		"CinematicSilence",
		if s.Tier == "Legendary" or s.Tier == "Secret" then true else nil
	)
	local hasShow = false
	if show and pack then
		local ok, result = xpcall(playShow, debug.traceback, s, show, pack)
		hasShow = ok and result
		if not ok then
			warn(`[Hatch] {rarity} show cannot start: {result}`)
		end
	end
	if s.State ~= "Cover" then
		return
	end
	s.State = "Show"
	s.StartedAt = os.clock()
	if hasShow then
		bindStep(s)
		HatchCover.Open("In")
		if s.Timing.Settle > 2.6 then
			HatchView.SetSkip("Skip")
		end
	else
		dropStage(s)
		playCardOnly(s)
	end
end

local function byImpact(a: Entry, b: Entry): boolean
	local tierA, tierB = HatchConfig.GetTierIndex(a.Tier), HatchConfig.GetTierIndex(b.Tier)
	if tierA ~= tierB then
		return tierA > tierB
	end
	return a.Chance < b.Chance
end

startNext = function()
	if session or #waiting == 0 then
		return
	end
	if not isReady() then
		HatchCover.Drop()
		if giveBackScreen then
			giveBackScreen()
		end
		return
	end
	-- Everything that came from the same kind of egg is one show
	local rarity = waiting[1].Request.EggRarity
	local entries: { Entry } = {}
	for i = #waiting, 1, -1 do
		if waiting[i].Request.EggRarity == rarity then
			table.insert(entries, 1, table.remove(waiting, i) :: Entry)
		end
	end
	table.sort(entries, byImpact)
	local s: Session = {
		Entries = entries,
		Tier = entries[1].Tier,
		State = "Cover",
		Time = 0,
		StartedAt = os.clock(),
		Timing = FALLBACK_TIMING,
		Palette = FALLBACK_PALETTE,
		Veil = nil,
		-- One level for the whole show: pieces cannot come or go in the middle
		Quality = getQuality(),
		Packs = {},
		WantsSkip = false,
		CardAt = nil,
		ConfirmUntil = 0,
		Context = nil,
		Stage = nil,
	}
	session = s
	task.spawn(function()
		xpcall(run, function(problem: any)
			warn(`[Hatch] {debug.traceback(tostring(problem))}`)
			task.defer(abort, s)
		end, s)
	end)
end

-- ------------------------------------------------------------------ public

function HatchDirector.Queue(request: Request)
	table.insert(waiting, {
		Request = request,
		Tier = HatchConfig.GetTier(
			request.Chance,
			request.IsHuge,
			request.IsSecret,
			request.IsExclusive
		),
		Chance = request.Chance or 1,
	})
	groupToken += 1
	local token = groupToken
	task.delay(HatchConfig.GroupSeconds, function()
		if groupToken == token then
			startNext()
		end
	end)
end

function HatchDirector.IsBusy(): boolean
	return session ~= nil or #waiting > 0
end

-- Loads the meshes of an egg while it is still in the incubator
function HatchDirector.Preload(rarity: string)
	task.spawn(pcall, preloadAsync, rarity)
	local show = findShow(rarity)
	if show then
		task.spawn(pcall, HatchAudio.PreloadAsync, BASE_SOUNDS)
		task.spawn(pcall, HatchAudio.PreloadAsync, show.Config.Sounds or {})
	end
end

function HatchDirector.Stop()
	table.clear(waiting)
	local s = session
	if s then
		abort(s)
	end
end

function HatchDirector.Start()
	-- Builds the screens now, so the first hatch does not have to
	HatchView.Close()
	HatchView.OnTap = function()
		press(false)
	end
	HatchView.OnSkip = function()
		press(true)
	end
	HatchView.OnContinue = function()
		press(true)
	end
	HudMode.Observe(function(mode)
		if mode == "Lobby" then
			startNext()
		elseif session then
			abort(session)
		end
	end)
	local function onCharacter(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Connect(function()
				if session then
					abort(session)
				end
			end)
			-- Hatches that waited for the respawn
			startNext()
		end
	end
	localPlayer.CharacterAdded:Connect(onCharacter)
	if localPlayer.Character then
		task.spawn(onCharacter, localPlayer.Character)
	end
end

return table.freeze(HatchDirector)
