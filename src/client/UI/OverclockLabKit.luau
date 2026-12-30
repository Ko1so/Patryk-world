--!strict
-- [M15 DEV 3] Shared lab window for OverclockBreederUI and OverclockEnchantUI: pet list, fuel picker,
-- live chance bar, OVERCLOCK button and the charge/reveal scene. Helper library, no Init/Start.
--
-- The request is sent only when the charge scene ends. That keeps banners from spoiling the result
-- and means that cancelling the charge costs nothing. The server still validates and rolls everything.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local MasteryConfig = require(ConfigFolder:WaitForChild("MasteryConfig") :: ModuleScript)
local OverclockConfig = require(ConfigFolder:WaitForChild("OverclockConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local SettingsController = require(
	script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("SettingsController") :: ModuleScript
)
local MonetizationUi = require(script.Parent:WaitForChild("MonetizationUi") :: ModuleScript)
local Portraits = require(script.Parent:WaitForChild("Portraits") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)

export type Pet = PupupomppuTypes.HatchedPetRecord
type Profile = PupupomppuTypes.PupupomppuProfile

export type FuelPayload = {
	FuelCash: number,
	FuelKapustochka: number,
	FuelGoldenKapustochka: number,
	SacrificeUids: { string },
}

export type Quote = {
	Required: number,
	Pity: number,
	Blocked: string?, -- shown on the button when this pet cannot be overclocked
}

export type LabResult = {
	Kind: "Success" | "Critical" | "SafeFail" | "Refused",
	Title: string,
	Message: string,
}

export type LabSpec = {
	GuiName: string,
	Title: string,
	Icon: string,
	Tone: MonetizationUi.ButtonTone,
	DisplayOrder: number,
	HeaderHeight: number,
	MaxFuelPets: number,
	Guarantee: string,
	BuildHeader: (header: Frame) -> (),
	RefreshHeader: (pet: Pet?) -> (),
	GetQuote: (pet: Pet) -> Quote,
	Send: (pet: Pet, fuel: FuelPayload) -> (),
	OpenMastery: () -> (),
}

export type Lab = {
	Open: () -> (),
	Refresh: () -> (),
	GetTarget: () -> Pet?,
	IsBusy: () -> boolean,
	Resolve: (result: LabResult) -> (),
	ShowHint: (text: string, color: Color3?) -> (),
	Cleanup: () -> (),
}

type ListMode = "Target" | "Fuel"
type Phase = "Idle" | "Charging" | "Waiting" | "Result"
type Row = { Stroke: UIStroke, Mark: ImageLabel }

local CHARGE_SECONDS = 2.5
local RESPONSE_TIMEOUT_SECONDS = 6
local RESULT_SECONDS = 4
local RESULT_MIN_SECONDS = 0.5
local CONFIRM_SECONDS = 3
local HINT_SECONDS = 4

local TOUCH = 52 -- smallest comfortable touch target
local GAP = 10
local ROW_HEIGHT = 64
local ROW_PICTURE = 54
local LEFT_SCALE = 0.36
local FOOTER_HEIGHT = 24 + GAP + 32 + GAP + (TOUCH + GAP) * 3 + 64 + GAP + 22

local PRECIOUS_FUEL = 720 -- Legendary and above
local PRECIOUS_LEVEL = 25
local TITANIC_KG = 40.1

local WHITE = Color3.fromRGB(255, 255, 255)
local SOFT = Theme.Palette.TextSoft
local FILL_SHADE = Color3.fromRGB(196, 196, 214)
-- The picture on the scene card stands out over its top edge
local SCENE_PICTURE = 150

local TICK_SOUND = "rbxasset://sounds/volume_slider.ogg"
local WIN_SOUND = "rbxasset://sounds/impact_explosion_03.mp3"
local FAIL_SOUND = "rbxasset://sounds/action_jump.mp3"

local localPlayer = Players.LocalPlayer
local feedJanitor = Janitor.new()
local feedStarted = false
local profile: Profile? = nil
local profileListeners: { () -> () } = {}

local OverclockLabKit = {}

local function setProfile(raw: unknown)
	if typeof(raw) ~= "table" then
		return
	end
	profile = raw :: any
	for _, listener in profileListeners do
		listener()
	end
end

-- One profile feed shared by every lab window. Yields, so call it from Start in its own thread.
function OverclockLabKit.StartFeed()
	if feedStarted then
		return
	end
	feedStarted = true
	local remote = Remotes.WaitForEvent(Remotes.EventNames.ProfileSync, 10)
	if remote then
		feedJanitor:Add(remote.OnClientEvent:Connect(setProfile))
	end
	local initialState = Remotes.GetFunction(Remotes.FunctionNames.RequestInitialState)
	local ok, result = pcall(function()
		return initialState:InvokeServer()
	end)
	-- A ProfileSync that arrived meanwhile is newer than this answer
	if ok and typeof(result) == "table" and not profile then
		setProfile((result :: any).Profile)
	end
end

function OverclockLabKit.GetProfile(): Profile?
	return profile
end

function OverclockLabKit.GetBreederBonuses(): MasteryConfig.BreederBonuses
	local masteries = if profile then profile.Masteries else nil
	local entry = if masteries then masteries.MasterBreeder else nil
	return MasteryConfig.GetBreederBonuses(if entry then entry.Level else 1)
end

function OverclockLabKit.GetEvolution(pet: Pet): OverclockConfig.EvolutionDef
	return OverclockConfig.GetEvolutionDef(
		OverclockConfig.InferEvolutionTier(pet.EvolutionTier, pet.FuseTier, pet.Name)
	)
end

function OverclockLabKit.PityText(pity: number?): string
	return string.format("PITY: +%d%%", math.floor((pity or 0) * 100 + 0.5))
end

function OverclockLabKit.Badge(parent: Instance, size: UDim2, position: UDim2): TextLabel
	local badge = MonetizationUi.Label(parent, {
		Text = OverclockLabKit.PityText(0),
		Size = size,
		Position = position,
		AnchorPoint = Vector2.new(1, 0),
		TextSize = 15,
		Outline = 1.8,
		ZIndex = 7,
	})
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = Theme.Palette.PurpleBottom
	Theme.AddCorner(badge, 8)
	Theme.AddBorderStroke(badge, nil, 2.6)
	return badge
end

-- A place for the target's picture. Call the result with every pet that should be shown there.
function OverclockLabKit.CreatePicture(
	parent: Instance,
	size: UDim2,
	position: UDim2
): (pet: Pet?) -> ()
	local holder = Instance.new("Frame")
	holder.Name = "Picture"
	holder.Size = size
	holder.Position = position
	holder.BackgroundTransparency = 1
	holder.ZIndex = 6
	holder.Parent = parent
	local shown: string? = nil
	return function(pet: Pet?)
		local key = if pet then pet.Uid .. pet.Name .. OverclockLabKit.GetEvolution(pet).Id else ""
		if key == shown then
			return
		end
		shown = key
		UiKit.Clear(holder)
		if pet then
			Portraits.Pet(holder, {
				Name = pet.Name,
				Rarity = pet.Rarity,
				EvolutionTier = OverclockLabKit.GetEvolution(pet).Id,
				Level = pet.Level,
			})
		else
			Theme.CreateIcon(holder, "Bunny", UDim2.fromScale(1, 1))
		end
	end
end

local function rarityColor(rarity: string): Color3
	local def = EggConfig.GetByRarity(rarity :: any)
	return if def then def.BeaconColor else SOFT
end

local function getBuddyUid(current: Profile): string?
	local attribute = localPlayer:GetAttribute("ActiveBuddyPetId")
	if typeof(attribute) == "string" and #attribute > 0 then
		return attribute
	end
	return current.ActiveBuddyPetId
end

-- Same protection rules as the server: it silently skips these pets, so they are never offered.
local function getFuelPets(current: Profile, targetUid: string?): { Pet }
	local buddyUid = getBuddyUid(current)
	local eligible: { Pet } = {}
	for _, pet in current.Pets do
		local protected = pet.Uid == targetUid
			or pet.Uid == buddyUid
			or pet.Locked == true
			or pet.IsHuge == true
			or pet.IsSecret == true
			or table.find(current.EquippedPetUids, pet.Uid) ~= nil
		if not protected then
			table.insert(eligible, pet)
		end
	end
	return eligible
end

local function isPrecious(pet: Pet): boolean
	return pet.Mutation ~= nil
		or pet.Trait ~= nil
		or (pet.Level or 1) >= PRECIOUS_LEVEL
		or (pet.WeightKg or 0) >= TITANIC_KG
		or OverclockLabKit.GetEvolution(pet).Index > 0
		or OverclockConfig.GetSacrificeFuel(pet.Rarity) >= PRECIOUS_FUEL
end

local function describePet(pet: Pet): string
	local level = pet.Level or 1
	local parts = { string.format("Lv %d%s", level, if level >= 25 then "★" else "") }
	table.insert(parts, string.format("%.1f kg", pet.WeightKg or 2.5))
	local mutation = PetMutationConfig.GetMutationDef(pet.Mutation)
	if mutation then
		table.insert(parts, mutation.ShortTag)
	end
	return table.concat(parts, " · ")
end

-- "960000" -> "960.0K", same rounding as Cash
local function fuelText(points: number): string
	return (string.gsub(PetMutationConfig.FormatCash(math.floor(points)), "%$", ""))
end

local function chanceColor(chance: number): Color3
	local red, yellow, green =
		Theme.Palette.RedTop, Theme.Palette.GoldTop, Color3.fromRGB(28, 206, 116)
	if chance < 0.5 then
		return red:Lerp(yellow, chance / 0.5)
	end
	return yellow:Lerp(green, (chance - 0.5) / 0.5)
end

local function newFrame(parent: Instance, size: UDim2, position: UDim2, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.Size = size
	frame.Position = position
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	frame.Parent = parent
	return frame
end

local function newBar(
	parent: Instance,
	size: UDim2,
	position: UDim2,
	zIndex: number
): (Frame, Frame)
	local bar = newFrame(parent, size, position, zIndex)
	bar.BackgroundTransparency = 0
	bar.BackgroundColor3 = Theme.Palette.Well
	Theme.AddCorner(bar, 9)
	Theme.AddBorderStroke(bar, Theme.Palette.OutlineBlack, 2.6, 0)
	local fill = newFrame(bar, UDim2.fromScale(0, 1), UDim2.new(), zIndex + 1)
	fill.BackgroundTransparency = 0
	Theme.AddCorner(fill, 9)
	-- Shades whatever colour the fill has at the moment
	Theme.AddGradient(fill, WHITE, FILL_SHADE)
	return bar, fill
end

function OverclockLabKit.Create(spec: LabSpec): Lab
	local janitor = Janitor.new()
	local modal = MonetizationUi.CreateModal(
		spec.GuiName,
		spec.Title,
		Vector2.new(880, 640),
		spec.Tone,
		spec.DisplayOrder,
		spec.HeaderHeight + GAP + FOOTER_HEIGHT,
		spec.Icon
	)
	janitor:Add(modal.Gui)

	local targetUid: string? = nil
	local listMode: ListMode = "Target"
	local cash, kapustochka, golden = 0, 0, 0
	local selected: { [string]: boolean } = {}
	local rows: { [string]: Row } = {}
	local listSignature = ""
	local confirmUntil = 0
	local hintToken = 0

	local phase: Phase = "Idle"
	local sceneToken = 0
	local shownChance = 0
	local resultShownAt = 0
	local sceneTweens: { Tween } = {}

	local refresh: () -> ()

	---------------------------------------------------------------------------
	-- Left column: target / fuel pets
	---------------------------------------------------------------------------
	local left = newFrame(modal.Body, UDim2.fromScale(LEFT_SCALE, 1), UDim2.new(), 3)
	local right = newFrame(
		modal.Body,
		UDim2.new(1 - LEFT_SCALE, -12, 1, 0),
		UDim2.new(LEFT_SCALE, 12, 0, 0),
		3
	)

	local function setListMode(mode: ListMode)
		listMode = mode
		refresh()
	end
	local targetTab = UiKit.Button(left, {
		Text = "TARGET",
		Tone = "Cyan",
		Size = UDim2.new(0.5, -4, 0, TOUCH),
		Max = 19,
		OnActivated = function()
			setListMode("Target")
		end,
	})
	local fuelTab = UiKit.Button(left, {
		Text = "FUEL PETS",
		Tone = "Navy",
		Size = UDim2.new(0.5, -4, 0, TOUCH),
		Max = 19,
		Position = UDim2.new(0.5, 4, 0, 0),
		OnActivated = function()
			setListMode("Fuel")
		end,
	})
	local list = MonetizationUi.Scroller(
		left,
		UDim2.new(1, 0, 1, -(TOUCH + GAP) * 2),
		UDim2.fromOffset(0, TOUCH + GAP),
		Enum.FillDirection.Vertical
	)
	local pictures = Portraits.CreateLazyList(list)
	local emptyLabel = MonetizationUi.Label(left, {
		Text = "",
		Size = UDim2.new(1, -20, 0, 120),
		Position = UDim2.fromOffset(10, TOUCH + GAP * 3),
		TextSize = 16,
		Color = SOFT,
		Outline = 1.6,
	})
	local masteryButton = UiKit.Button(left, {
		Text = "MASTERY",
		Icon = "Trophy",
		IconSize = 38,
		Tone = "Purple",
		Size = UDim2.new(1, 0, 0, TOUCH),
		Max = 17,
		Position = UDim2.new(0, 0, 1, -TOUCH),
		OnActivated = spec.OpenMastery,
	})

	---------------------------------------------------------------------------
	-- Right column: header (from the spec), chance, fuel, button
	---------------------------------------------------------------------------
	local header = newFrame(right, UDim2.new(1, 0, 0, spec.HeaderHeight), UDim2.new(), 3)
	spec.BuildHeader(header)

	local footer = newFrame(
		right,
		UDim2.new(1, 0, 0, FOOTER_HEIGHT),
		UDim2.fromOffset(0, spec.HeaderHeight + GAP),
		3
	)
	local y = 0
	MonetizationUi.Label(footer, {
		Text = spec.Guarantee,
		Size = UDim2.new(1, 0, 0, 24),
		Color = Theme.Palette.LimeTop,
		TextSize = 18,
	})
	y += 24 + GAP

	local chanceBar, chanceFill = newBar(footer, UDim2.new(1, -4, 0, 32), UDim2.fromOffset(2, y), 4)
	local chanceLabel = MonetizationUi.Label(chanceBar, {
		Text = "",
		Size = UDim2.new(1, -12, 1, -6),
		Position = UDim2.fromOffset(6, 3),
		ZIndex = 7,
	})
	y += 32 + GAP

	-- Cash slider
	local slider = Instance.new("TextButton")
	slider.Name = "CashSlider"
	-- Half a knob of room at both ends
	slider.Size = UDim2.new(1, -112, 0, TOUCH)
	slider.Position = UDim2.fromOffset(16, y)
	slider.BackgroundTransparency = 1
	slider.Text = ""
	slider.AutoButtonColor = false
	slider.ZIndex = 5
	slider.Parent = footer
	local cashLabel = MonetizationUi.Label(slider, {
		Text = "",
		Size = UDim2.new(1, 0, 0, 22),
		AlignX = Enum.TextXAlignment.Left,
	})
	local _, sliderFill = newBar(slider, UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, 29), 5)
	sliderFill.BackgroundColor3 = Theme.Palette.LimeTop
	local knob = newFrame(slider, UDim2.fromOffset(26, 30), UDim2.fromOffset(0, 37), 8)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.BackgroundTransparency = 0
	Theme.AddCorner(knob, 9)
	Theme.AddGradient(knob, WHITE, Color3.fromRGB(206, 218, 242))
	Theme.AddBorderStroke(knob, nil, 3)
	local maxCashButton = MonetizationUi.Button(footer, {
		Text = "MAX",
		Tone = "Lime",
		Size = UDim2.fromOffset(68, TOUCH),
		Position = UDim2.new(1, -68, 0, y),
	})
	y += TOUCH + GAP

	-- Kapustochka steppers
	local function buildStepper(
		icon: string,
		xScale: number,
		onStep: (direction: number) -> ()
	): TextLabel
		local holder = newFrame(
			footer,
			UDim2.new(0.5, -4, 0, TOUCH),
			UDim2.new(xScale, if xScale > 0 then 4 else 0, 0, y),
			4
		)
		MonetizationUi.Button(holder, {
			Text = "-",
			Tone = "Red",
			Size = UDim2.fromOffset(TOUCH, TOUCH),
			OnActivated = function()
				onStep(-1)
			end,
		})
		MonetizationUi.Button(holder, {
			Text = "+",
			Tone = "Lime",
			Size = UDim2.fromOffset(TOUCH, TOUCH),
			Position = UDim2.new(1, -TOUCH, 0, 0),
			OnActivated = function()
				onStep(1)
			end,
		})
		Theme.CreateIcon(
			holder,
			icon,
			UDim2.fromOffset(44, 44),
			UDim2.new(0, TOUCH + 4, 0.5, 0),
			Vector2.new(0, 0.5),
			6
		)
		return MonetizationUi.Label(holder, {
			Text = "",
			Size = UDim2.new(1, -TOUCH * 2 - 58, 1, -12),
			Position = UDim2.fromOffset(TOUCH + 50, 6),
			TextSize = 17,
		})
	end

	local function getQuote(): (Pet?, Quote?)
		local current = profile
		if not current or not targetUid then
			return nil, nil
		end
		for _, pet in current.Pets do
			if pet.Uid == targetUid then
				return pet, spec.GetQuote(pet)
			end
		end
		return nil, nil
	end

	local function countSelected(): number
		local count = 0
		for _ in selected do
			count += 1
		end
		return count
	end

	-- Fuel points without Cash
	local function getItemPoints(): number
		local points = kapustochka * OverclockConfig.KapustochkaNormalFuel
			+ golden * OverclockConfig.KapustochkaGoldenFuel
		local current = profile
		if current then
			for _, pet in current.Pets do
				if selected[pet.Uid] then
					points += OverclockConfig.GetSacrificeFuel(pet.Rarity)
				end
			end
		end
		return points
	end

	-- Points that reach 100%. More than this would be wasted.
	local function getFullPoints(quote: Quote): number
		local missing = OverclockConfig.MaxChance - OverclockConfig.BaseChanceFloor - quote.Pity
		return math.ceil(quote.Required * math.max(0, missing) / 0.90)
	end

	local function getMaxCash(quote: Quote): number
		local current = profile
		local missing = math.max(0, getFullPoints(quote) - getItemPoints())
		return math.max(
			0,
			math.min(
				if current then math.floor(current.Cash) else 0,
				missing * OverclockConfig.CashPerFuelPoint
			)
		)
	end

	-- Drops everything the player no longer owns or may not burn
	local function sanitize()
		local current = profile
		local _, quote = getQuote()
		if not current or not quote then
			cash, kapustochka, golden = 0, 0, 0
			table.clear(selected)
			return
		end
		local stillValid: { [string]: boolean } = {}
		for _, pet in getFuelPets(current, targetUid) do
			if selected[pet.Uid] then
				stillValid[pet.Uid] = true
			end
		end
		selected = stillValid
		kapustochka = math.clamp(kapustochka, 0, math.max(0, current.KapustochkaNormal or 0))
		golden = math.clamp(golden, 0, math.max(0, current.KapustochkaGolden or 0))
		cash = math.clamp(cash, 0, getMaxCash(quote))
	end

	local function getChance(quote: Quote): (number, number)
		local points = getItemPoints() + cash / OverclockConfig.CashPerFuelPoint
		return OverclockConfig.ComputeChance(points, quote.Required, quote.Pity), points
	end

	local hintLabel: TextLabel
	local function showHint(text: string, color: Color3?)
		hintToken += 1
		local token = hintToken
		hintLabel.Text = text
		hintLabel.TextColor3 = color or Theme.Palette.GoldTop
		task.delay(HINT_SECONDS, function()
			if token == hintToken then
				hintLabel.Text = ""
			end
		end)
	end

	local function isFull(): boolean
		local _, quote = getQuote()
		return quote ~= nil and getItemPoints() >= getFullPoints(quote)
	end

	local function stepAmount(owned: number): number
		return math.max(1, math.floor(owned / 10))
	end

	local function canAddFuel(direction: number): boolean
		if direction > 0 and isFull() then
			showHint("Already at 100%. More fuel would be wasted.")
			return false
		end
		return true
	end

	local normalLabel = buildStepper("Cabbage", 0, function(direction: number)
		if canAddFuel(direction) then
			local owned = if profile then profile.KapustochkaNormal or 0 else 0
			kapustochka = math.clamp(kapustochka + direction * stepAmount(owned), 0, owned)
			refresh()
		end
	end)
	local goldenLabel = buildStepper("GoldCabbage", 0.5, function(direction: number)
		if canAddFuel(direction) then
			local owned = if profile then profile.KapustochkaGolden or 0 else 0
			golden = math.clamp(golden + direction * stepAmount(owned), 0, owned)
			refresh()
		end
	end)
	y += TOUCH + GAP

	-- Cheapest plain duplicates first. The best copy of every pet and all rare finds are kept.
	local function selectDupes()
		local current = profile
		local _, quote = getQuote()
		if not current or not quote then
			return
		end
		local isEligible: { [string]: boolean } = {}
		for _, pet in getFuelPets(current, targetUid) do
			isEligible[pet.Uid] = true
		end
		local bestFirst = table.clone(current.Pets)
		table.sort(bestFirst, function(a: Pet, b: Pet): boolean
			return a.CashPerSec > b.CashPerSec
		end)
		local hasBestCopy: { [string]: boolean } = {}
		local dupes: { Pet } = {}
		for _, pet in bestFirst do
			if not hasBestCopy[pet.Name] then
				hasBestCopy[pet.Name] = true
			elseif isEligible[pet.Uid] and not isPrecious(pet) then
				table.insert(dupes, pet)
			end
		end
		table.sort(dupes, function(a: Pet, b: Pet): boolean
			return OverclockConfig.GetSacrificeFuel(a.Rarity)
				< OverclockConfig.GetSacrificeFuel(b.Rarity)
		end)

		table.clear(selected)
		local count = 0
		local points = getItemPoints()
		local full = getFullPoints(quote)
		for _, pet in dupes do
			if count >= spec.MaxFuelPets or points >= full then
				break
			end
			selected[pet.Uid] = true
			points += OverclockConfig.GetSacrificeFuel(pet.Rarity)
			count += 1
		end
		if count == 0 then
			showHint("No plain duplicates to burn right now.")
		end
		refresh()
	end

	MonetizationUi.Button(footer, {
		Text = "SELECT UNLOCKED DUPES",
		Tone = "Cyan",
		Size = UDim2.new(0.66, -4, 0, TOUCH),
		Position = UDim2.fromOffset(0, y),
		OnActivated = selectDupes,
	})
	MonetizationUi.Button(footer, {
		Text = "CLEAR FUEL",
		Tone = "Grey",
		Size = UDim2.new(0.34, -4, 0, TOUCH),
		Position = UDim2.new(0.66, 4, 0, y),
		OnActivated = function()
			cash, kapustochka, golden = 0, 0, 0
			table.clear(selected)
			refresh()
		end,
	})
	y += TOUCH + GAP

	local onGo: () -> ()
	local goButton = UiKit.Button(footer, {
		Name = "OverclockButton",
		Text = "OVERCLOCK!",
		Tone = "Gold",
		Size = UDim2.new(1, -16, 0, 64),
		Position = UDim2.fromOffset(8, y),
		Max = 30,
		OnActivated = function()
			onGo()
		end,
	})
	y += 64 + GAP
	hintLabel = MonetizationUi.Label(footer, {
		Text = "",
		Size = UDim2.new(1, 0, 0, 22),
		Position = UDim2.fromOffset(0, y),
		Outline = 1.8,
	})

	---------------------------------------------------------------------------
	-- Charge and reveal scene, above the window
	---------------------------------------------------------------------------
	local scene = Instance.new("TextButton")
	scene.Name = "OverclockScene"
	scene.AnchorPoint = Vector2.new(0.5, 0.5)
	scene.Position = UDim2.fromScale(0.5, 0.5)
	scene.Size = UDim2.fromScale(1.5, 1.5)
	scene.BackgroundColor3 = Color3.new()
	scene.BackgroundTransparency = 0.3
	scene.Text = ""
	scene.AutoButtonColor = false
	scene.Visible = false
	scene.ZIndex = 40
	scene.Parent = modal.Gui

	local sceneRays = UiKit.Rays(modal.Gui, WHITE, 0.35, UDim2.fromOffset(760, 760))
	sceneRays.Name = "OverclockSceneRays"
	sceneRays.ZIndex = 40
	sceneRays.Visible = false
	UiKit.Spin(sceneRays, 24)

	local sceneCard = MonetizationUi.Card(modal.Gui, UDim2.fromScale(0.9, 0.72), WHITE)
	sceneCard.Name = "OverclockSceneCard"
	sceneCard.AnchorPoint = Vector2.new(0.5, 0.5)
	sceneCard.Position = UDim2.new(0.5, 0, 0.5, 34)
	sceneCard.Visible = false
	sceneCard.ZIndex = 41
	local sceneLimit = Instance.new("UISizeConstraint")
	sceneLimit.MaxSize = Vector2.new(480, 270)
	sceneLimit.Parent = sceneCard
	local sceneScale = Instance.new("UIScale")
	sceneScale.Parent = sceneCard
	local sceneStroke = sceneCard:FindFirstChildOfClass("UIStroke") :: UIStroke
	local showScenePet = OverclockLabKit.CreatePicture(
		sceneCard,
		UDim2.fromOffset(SCENE_PICTURE, SCENE_PICTURE),
		UDim2.new(0.5, -SCENE_PICTURE / 2, 0, -SCENE_PICTURE + 44)
	)
	local sceneTitle = MonetizationUi.Label(sceneCard, {
		Text = "",
		Size = UDim2.new(1, -32, 0, 46),
		Position = UDim2.fromOffset(16, 40),
		Outline = 3.4,
	})
	local sceneMessage = MonetizationUi.Label(sceneCard, {
		Text = "",
		Size = UDim2.new(1, -40, 0, 58),
		Position = UDim2.fromOffset(20, 90),
		TextSize = 19,
	})
	local sceneBar, sceneFill =
		newBar(sceneCard, UDim2.new(1, -48, 0, 26), UDim2.fromOffset(24, 156), 5)
	local sceneButton, sceneButtonLabel = MonetizationUi.Button(sceneCard, {
		Text = "CANCEL",
		Tone = "Grey",
		Size = UDim2.fromOffset(180, TOUCH),
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -14),
	})

	local tickSound = Instance.new("Sound")
	tickSound.Name = "OverclockTick"
	tickSound.SoundId = TICK_SOUND
	tickSound.Volume = 0.55
	tickSound.Parent = SoundService
	janitor:Add(tickSound)
	local endSound = Instance.new("Sound")
	endSound.Name = "OverclockEnd"
	endSound.Volume = 0.5
	endSound.Parent = SoundService
	janitor:Add(endSound)

	local function stopSceneTweens()
		for _, tween in sceneTweens do
			tween:Cancel()
		end
		table.clear(sceneTweens)
		sceneCard.Rotation = 0
		sceneStroke.Thickness = 4
		sceneScale.Scale = 1
	end

	local function playTween(instance: Instance, info: TweenInfo, goal: { [string]: any })
		local tween = TweenService:Create(instance, info, goal)
		table.insert(sceneTweens, tween)
		tween:Play()
	end

	local function closeScene()
		sceneToken += 1
		phase = "Idle"
		stopSceneTweens()
		scene.Visible = false
		sceneRays.Visible = false
		sceneCard.Visible = false
		refresh()
	end

	local function showResult(result: LabResult)
		sceneToken += 1
		local token = sceneToken
		phase = "Result"
		resultShownAt = os.clock()
		stopSceneTweens()
		local won = result.Kind == "Success" or result.Kind == "Critical"
		local color = if result.Kind == "Critical"
			then Theme.Palette.CyanTop
			elseif won then Theme.Palette.LimeTop
			elseif result.Kind == "SafeFail" then Theme.Palette.GoldTop
			else Theme.Palette.RedTop
		sceneTitle.Text = result.Title
		sceneTitle.TextColor3 = color
		sceneMessage.Text = result.Message
		sceneStroke.Color = color
		sceneRays.ImageColor3 = color
		sceneRays.Visible = won
		sceneBar.Visible = false
		sceneButton.Visible = true
		sceneButtonLabel.Text = "CONTINUE"
		sceneScale.Scale = if won then 0.6 else 0.9
		playTween(
			sceneScale,
			TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		)
		endSound.SoundId = if won then WIN_SOUND else FAIL_SOUND
		endSound:Play()
		if result.Kind ~= "Refused" then
			-- The fuel is spent. Start the next attempt empty so nothing burns by accident.
			cash, kapustochka, golden = 0, 0, 0
			table.clear(selected)
		end
		refresh()
		task.delay(RESULT_SECONDS, function()
			if token == sceneToken then
				closeScene()
			end
		end)
	end

	-- Runs when the charge ends: checks that the odds on screen still hold, then asks the server.
	local function commit()
		sanitize()
		local pet, quote = getQuote()
		if not pet or not quote or quote.Blocked then
			closeScene()
			showHint("Your pets changed. Nothing was spent.")
			return
		end
		local chance, points = getChance(quote)
		if points <= 0 or chance + 0.001 < shownChance then
			closeScene()
			showHint("Your fuel changed. Nothing was spent.")
			return
		end
		phase = "Waiting"
		sceneButton.Visible = false
		sceneMessage.Text = "Rolling..."
		local uids: { string } = {}
		for uid in selected do
			table.insert(uids, uid)
		end
		local token = sceneToken
		spec.Send(pet, {
			FuelCash = cash,
			FuelKapustochka = kapustochka,
			FuelGoldenKapustochka = golden,
			SacrificeUids = uids,
		})
		-- The server drops some invalid requests without an answer
		task.delay(RESPONSE_TIMEOUT_SECONDS, function()
			if token == sceneToken and phase == "Waiting" then
				showResult({
					Kind = "Refused",
					Title = "NO ANSWER",
					Message = "The lab did not answer. Your pet is safe. Try again in the Lobby!",
				})
			end
		end)
	end

	local function startCharge(pet: Pet, chance: number)
		sceneToken += 1
		local token = sceneToken
		phase = "Charging"
		shownChance = chance
		stopSceneTweens()
		sceneTitle.Text = "OVERCLOCKING..."
		sceneTitle.TextColor3 = WHITE
		sceneMessage.Text =
			string.format("%d%% chance. Patrik is not worried.", math.floor(chance * 100 + 1e-6))
		sceneStroke.Color = chanceColor(chance)
		sceneFill.BackgroundColor3 = chanceColor(chance)
		sceneFill.Size = UDim2.fromScale(0, 1)
		sceneBar.Visible = true
		sceneButton.Visible = true
		sceneButtonLabel.Text = "CANCEL"
		showScenePet(pet)
		sceneRays.Visible = false
		scene.Visible = true
		sceneCard.Visible = true

		if SettingsController.AllowsShake() then
			local shakes = math.floor(CHARGE_SECONDS / 0.12)
			sceneCard.Rotation = -1.2
			playTween(
				sceneCard,
				TweenInfo.new(0.06, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, shakes, true),
				{ Rotation = 1.2 }
			)
		end
		playTween(
			sceneStroke,
			TweenInfo.new(0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 4, true),
			{ Thickness = 9 }
		)
		playTween(
			sceneFill,
			TweenInfo.new(CHARGE_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Size = UDim2.fromScale(1, 1) }
		)
		task.spawn(function()
			local startedAt = os.clock()
			while token == sceneToken do
				local progress = (os.clock() - startedAt) / CHARGE_SECONDS
				if progress >= 1 then
					commit()
					return
				end
				tickSound.PlaybackSpeed = 0.8 + progress * 1.2
				tickSound:Play()
				task.wait(0.24 - 0.17 * progress)
			end
		end)
	end

	local function onSceneActivated()
		if phase == "Charging" then
			closeScene()
			showHint("Cancelled. Nothing was spent.")
		elseif phase == "Result" and os.clock() - resultShownAt >= RESULT_MIN_SECONDS then
			closeScene()
		end
	end
	janitor:Add(sceneButton.Activated:Connect(onSceneActivated))
	janitor:Add(scene.Activated:Connect(function()
		if phase == "Result" then
			onSceneActivated()
		end
	end))

	---------------------------------------------------------------------------
	-- Pet list
	---------------------------------------------------------------------------
	local function updateRows()
		for uid, row in rows do
			local active = if listMode == "Target" then uid == targetUid else selected[uid] == true
			row.Stroke.Color = if active then Theme.Palette.LimeTop else Theme.Palette.Ink
			row.Mark.Visible = active
		end
	end

	local function onRowActivated(uid: string)
		if phase ~= "Idle" then
			return
		end
		if listMode == "Target" then
			if targetUid ~= uid then
				targetUid = uid
				selected[uid] = nil
			end
		elseif selected[uid] then
			selected[uid] = nil
		elseif countSelected() >= spec.MaxFuelPets then
			showHint(string.format("Up to %d fuel pets per try.", spec.MaxFuelPets))
			return
		elseif canAddFuel(1) then
			selected[uid] = true
		end
		refresh()
	end

	local function buildRow(pet: Pet, order: number)
		local color = rarityColor(pet.Rarity)
		local button = Instance.new("TextButton")
		button.Name = "PetRow"
		button.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
		button.LayoutOrder = order
		button.BorderSizePixel = 0
		button.AutoButtonColor = false
		button.Text = ""
		button.ZIndex = 5
		button.Parent = list
		Theme.AddCorner(button, 12)
		Theme.AddGradient(
			button,
			color:Lerp(Theme.Palette.WindowBottom, 0.55),
			color:Lerp(Theme.Palette.WindowBottom, 0.86)
		)
		local stroke = Theme.AddBorderStroke(button, nil, 3)
		pictures.Add(button, function()
			Portraits.Pet(
				button,
				{
					Name = pet.Name,
					Rarity = pet.Rarity,
					EvolutionTier = OverclockLabKit.GetEvolution(pet).Id,
					Level = pet.Level,
				},
				UDim2.fromOffset(ROW_PICTURE, ROW_PICTURE),
				UDim2.new(0, ROW_PICTURE / 2 + 4, 0.5, 0)
			)
		end)
		MonetizationUi.Label(button, {
			Text = pet.Name,
			Size = UDim2.new(1, -ROW_PICTURE - 48, 0, 28),
			Position = UDim2.fromOffset(ROW_PICTURE + 10, 6),
			TextSize = 18,
			AlignX = Enum.TextXAlignment.Left,
		})
		MonetizationUi.Label(button, {
			Text = if listMode == "Fuel"
				then string.format(
					"%s · +%s fuel%s",
					pet.Rarity,
					fuelText(OverclockConfig.GetSacrificeFuel(pet.Rarity)),
					if isPrecious(pet) then " · RARE FIND" else ""
				)
				else describePet(pet),
			Size = UDim2.new(1, -ROW_PICTURE - 48, 0, 18),
			Position = UDim2.fromOffset(ROW_PICTURE + 10, 36),
			TextSize = 14,
			Font = Theme.Fonts.Body,
			Color = SOFT,
			AlignX = Enum.TextXAlignment.Left,
		})
		local mark = Theme.CreateIcon(
			button,
			"Check",
			UDim2.fromOffset(34, 34),
			UDim2.new(1, -4, 0.5, 0),
			Vector2.new(1, 0.5),
			7
		)
		local uid = pet.Uid
		button.Activated:Connect(function()
			onRowActivated(uid)
		end)
		rows[uid] = { Stroke = stroke, Mark = mark }
	end

	-- Rebuilds only when the pets on the list changed; selection changes just recolor the rows.
	local function refreshList(current: Profile)
		local pets = if listMode == "Target"
			then table.clone(current.Pets)
			else getFuelPets(current, targetUid)
		table.sort(pets, function(a: Pet, b: Pet): boolean
			if a.CashPerSec ~= b.CashPerSec then
				-- Best targets first, cheapest fuel first
				return (a.CashPerSec > b.CashPerSec) == (listMode == "Target")
			end
			return a.Uid < b.Uid
		end)
		local parts: { string } = { listMode }
		for _, pet in pets do
			table.insert(parts, pet.Uid .. pet.Name .. describePet(pet))
		end
		local signature = table.concat(parts, "|")
		if signature ~= listSignature then
			listSignature = signature
			table.clear(rows)
			pictures.Clear()
			MonetizationUi.Clear(list)
			for order, pet in pets do
				buildRow(pet, order)
			end
			emptyLabel.Text = if #pets > 0
				then ""
				elseif listMode == "Target" then "No pets yet. Hatch an egg first!"
				else "No spare pets. Locked, equipped, Huge, Secret and Buddy pets are protected."
		end
		updateRows()
	end

	---------------------------------------------------------------------------
	-- Refresh
	---------------------------------------------------------------------------
	local function hasPreciousFuel(current: Profile): boolean
		for _, pet in current.Pets do
			if selected[pet.Uid] and isPrecious(pet) then
				return true
			end
		end
		return false
	end

	refresh = function()
		if not modal.IsOpen() then
			return
		end
		-- During a charge the screen must keep the odds the player agreed to
		if phase == "Charging" or phase == "Waiting" then
			return
		end
		local current = profile
		if not current then
			emptyLabel.Text = "Loading your pets..."
			goButton.SetText("LOADING...")
			return
		end
		if not getQuote() then
			local best: Pet? = nil
			for _, pet in current.Pets do
				if not best or pet.CashPerSec > best.CashPerSec then
					best = pet
				end
			end
			targetUid = if best then best.Uid else nil
		end
		sanitize()
		refreshList(current)

		local pet, quote = getQuote()
		spec.RefreshHeader(pet)
		if phase == "Result" and pet then
			showScenePet(pet) -- the new look, as soon as the profile has it
		end
		local fuelCount = countSelected()
		fuelTab.SetText(
			if fuelCount > 0 then string.format("FUEL PETS (%d)", fuelCount) else "FUEL PETS"
		)
		local onTarget = listMode == "Target"
		targetTab.SetTone(if onTarget then "Cyan" else "Navy")
		fuelTab.SetTone(if onTarget then "Navy" else "Cyan")
		masteryButton.SetText(
			string.format("MASTER BREEDER Lv %d", OverclockLabKit.GetBreederBonuses().Level)
		)

		normalLabel.Text = string.format("%d / %d", kapustochka, current.KapustochkaNormal or 0)
		goldenLabel.Text = string.format("%d / %d", golden, current.KapustochkaGolden or 0)

		local maxCash = if quote then getMaxCash(quote) else 0
		local fraction = if maxCash > 0 then cash / maxCash else 0
		cashLabel.Text = string.format(
			"CASH FUEL %s / %s",
			PetMutationConfig.FormatCash(cash),
			PetMutationConfig.FormatCash(maxCash)
		)
		sliderFill.Size = UDim2.fromScale(fraction, 1)
		knob.Position = UDim2.new(fraction, 0, 0, 37)

		local ready = false
		if not pet or not quote then
			chanceFill.Size = UDim2.fromScale(0, 1)
			chanceLabel.Text = "Pick a target pet"
			goButton.SetText("PICK A PET")
		elseif quote.Blocked then
			chanceFill.Size = UDim2.fromScale(0, 1)
			chanceLabel.Text = quote.Blocked
			goButton.SetText(quote.Blocked)
		else
			local chance, points = getChance(quote)
			local shown = if points > 0 then chance else 0
			chanceFill.Size = UDim2.fromScale(shown, 1)
			chanceFill.BackgroundColor3 = chanceColor(chance)
			chanceLabel.Text = if points > 0
				then string.format(
					"%d%% CHANCE · %s / %s FUEL",
					math.floor(chance * 100 + 1e-6),
					fuelText(points),
					fuelText(getFullPoints(quote))
				)
				else string.format("ADD FUEL · 0 / %s", fuelText(getFullPoints(quote)))
			ready = points > 0
			goButton.SetText(if not ready
				then "ADD FUEL"
				elseif os.clock() < confirmUntil then "TAP AGAIN TO BURN RARE PETS"
				-- Also on the button: on phones the chance bar can be scrolled out of view
				else string.format("OVERCLOCK! %d%%", math.floor(chance * 100 + 1e-6)))
		end
		goButton.SetIcon(if ready then spec.Icon else nil)
		goButton.SetTone(if ready then "Gold" else "Grey")
	end

	onGo = function()
		local current = profile
		if phase ~= "Idle" or not current then
			return
		end
		sanitize()
		local pet, quote = getQuote()
		if not pet or not quote or quote.Blocked then
			return
		end
		local chance, points = getChance(quote)
		if points <= 0 then
			showHint("Add Cash, Kapustochka or spare pets first.")
			return
		end
		if hasPreciousFuel(current) and os.clock() >= confirmUntil then
			confirmUntil = os.clock() + CONFIRM_SECONDS
			refresh()
			task.delay(CONFIRM_SECONDS + 0.05, refresh)
			return
		end
		confirmUntil = 0
		startCharge(pet, chance)
	end

	---------------------------------------------------------------------------
	-- Cash slider input
	---------------------------------------------------------------------------
	local dragging: InputObject? = nil
	local function setCashFromX(x: number)
		local _, quote = getQuote()
		local width = slider.AbsoluteSize.X
		if not quote or phase ~= "Idle" or width <= 0 then
			return
		end
		local fraction = math.clamp((x - slider.AbsolutePosition.X) / width, 0, 1)
		cash = math.floor(getMaxCash(quote) * fraction)
		refresh()
	end
	janitor:Add(slider.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = input
			setCashFromX(input.Position.X)
		end
	end))
	janitor:Add(UserInputService.InputChanged:Connect(function(input: InputObject)
		local active = dragging
		if not active then
			return
		end
		local isMouseDrag = active.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement
		if input == active or isMouseDrag then
			setCashFromX(input.Position.X)
		end
	end))
	janitor:Add(UserInputService.InputEnded:Connect(function(input: InputObject)
		local active = dragging
		if active and (input == active or input.UserInputType == active.UserInputType) then
			dragging = nil
		end
	end))
	janitor:Add(maxCashButton.Activated:Connect(function()
		local _, quote = getQuote()
		if quote and phase == "Idle" then
			cash = getMaxCash(quote)
			refresh()
		end
	end))

	---------------------------------------------------------------------------
	-- Lifetime
	---------------------------------------------------------------------------
	modal.OnOpenChanged(function(open: boolean)
		dragging = nil
		confirmUntil = 0
		if open then
			listMode = "Target"
			refresh()
		else
			closeScene()
		end
	end)
	-- The labs work only in the Lobby
	janitor:Add(localPlayer:GetAttributeChangedSignal("InRunZone"):Connect(function()
		if localPlayer:GetAttribute("InRunZone") == true then
			modal.SetOpen(false)
		end
	end))
	table.insert(profileListeners, function()
		refresh()
	end)

	return {
		Open = function()
			if localPlayer:GetAttribute("InRunZone") ~= true then
				modal.SetOpen(true)
			end
		end,
		Refresh = refresh,
		GetTarget = function(): Pet?
			local pet = getQuote()
			return pet
		end,
		IsBusy = function(): boolean
			return phase ~= "Idle"
		end,
		Resolve = function(result: LabResult)
			if phase == "Waiting" then
				showResult(result)
			end
		end,
		ShowHint = showHint,
		Cleanup = function()
			sceneToken += 1
			janitor:Cleanup()
		end,
	}
end

function OverclockLabKit.Cleanup()
	feedJanitor:Cleanup()
	table.clear(profileListeners)
	feedStarted = false
end

return table.freeze(OverclockLabKit)
