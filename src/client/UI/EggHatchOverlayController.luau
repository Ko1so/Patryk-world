--!strict
-- Lane A (LOBBY Client): 3D Egg Hatching & New Pet Silhouette Spin Reveal Cinematic (Order = 62, M10-16).
-- Flow when claiming an Incubator:
--   1. 3D Egg pops onto the center of the screen over glowing rotating rarity sunburst rays.
--   2. Egg rocks back-and-forth with escalating intensity & speed as glowing cracks light up.
--   3. EXPLOSIVE POP! Screen flash + 28 confetti shards + camera shake as the egg bursts open.
--   4. If IsNew == true: 3D Pet pops out first as a dramatic PITCH-BLACK SILHOUETTE ("???" + "NEW PET!"),
--      then spins a fast 360 deg flourish -> mid-spin flash reveals the full vibrant 3D model,
--      pops the real Pet Name onto screen, and fires a second golden confetti burst!
--   5. If duplicate (IsNew == false): pops straight out as the full-color spinning 3D pet!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local SkyBiomeConfig = require(ConfigFolder:WaitForChild("SkyBiomeConfig") :: ModuleScript)
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local EggModelFactory = require(UtilsFolder:WaitForChild("EggModelFactory") :: ModuleScript)
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PetVisualBuilder = require(UtilsFolder:WaitForChild("PetVisualBuilder") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local CameraEngine = require(
	script.Parent.Parent:WaitForChild("ParkourEngine"):WaitForChild("CameraEngine") :: ModuleScript
)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type EggHatchedPayload = PupupomppuTypes.EggHatchedPayload

type SavedPartLook = {
	Part: BasePart,
	Color: Color3,
	Material: Enum.Material,
}

type PetSubPart = {
	Part: BasePart,
	Offset: CFrame,
}

type HatchPhase = "Idle" | "EggPopIn" | "EggWobble" | "SilhouetteHold" | "SpinReveal" | "Showcase"

local function getRarityAccent(rarity: EggRarity): Color3
	return PetVisualBuilder.GetRarityPalette(rarity).Accent
end

local CONFETTI_COUNT = 28
local CONFETTI_COLORS = {
	Color3.fromRGB(255, 216, 62),
	Color3.fromRGB(72, 232, 255),
	Color3.fromRGB(255, 84, 152),
	Color3.fromRGB(76, 244, 132),
	Color3.fromRGB(186, 108, 255),
	Color3.fromRGB(255, 255, 255),
}

local EGG_POP_DURATION = 0.34
local EGG_WOBBLE_DURATION = 1.78
local SPIN_REVEAL_DURATION = 0.68
local SHOWCASE_AUTO_CLOSE_SECONDS = 5.2
local QUEUED_AUTO_CLOSE_SECONDS = 1.8
local MAX_QUEUED_HATCHES = 24
local TITANIC_WEIGHT_KG = 40
-- 1 in 50 or rarer pets count up to their odds before they are shown
local RARE_PET_CHANCE = 0.02
-- Everything about the reveal grows with the odds: nothing extra for a common pet, all of it for
-- 1 in 10^FULL_DRAMA_DIGITS
local FULL_DRAMA_DIGITS = 4
local MUTATION_DRAMA = 0.45
local UNIQUE_DRAMA = 0.85
local MIN_SILHOUETTE_SECONDS = 0.5
local MAX_SILHOUETTE_SECONDS = 2.5
local HUGE_PREVIEW_SCALE = 1.28
local STAGE_FOV = 42
local DRAMATIC_FOV = 25
local RAY_TRANSPARENCY = 0.82
local DRAMATIC_RAY_TRANSPARENCY = 0.45

-- Room for the badge at the top and the button at the bottom
local CONTENT_SIZE = Vector2.new(560, 620)

local STUDIO_AMBIENT = Color3.fromRGB(196, 208, 228)
local STUDIO_LIGHT = Color3.fromRGB(255, 250, 242)
local SILHOUETTE_COLOR = Color3.fromRGB(6, 8, 14)

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local rng = Random.new()

local screenGui: ScreenGui? = nil
local backdrop: TextButton? = nil
local raysContainer: Frame? = nil
local rayFrames: { Frame } = {}
local viewport: ViewportFrame? = nil
local worldModel: WorldModel? = nil
local vpCamera: Camera? = nil
local flashOverlay: Frame? = nil
local confettiLayer: Frame? = nil
local confettiPieces: { Frame } = {}

local topBadge: TextLabel? = nil
local topBadgeScale: UIScale? = nil
local nameLabel: TextLabel? = nil
local nameScale: UIScale? = nil
local subLabel: TextLabel? = nil
local continueBtn: TextButton? = nil

-- Active 3D models inside ViewportFrame
local activeEggModel: Model? = nil
local eggSubParts: { PetSubPart } = {}
local eggCrackParts: { Part } = {}
local activePetModel: Model? = nil
local petSubParts: { PetSubPart } = {}
local petSavedLooks: { SavedPartLook } = {}

-- Cinematic playback state machine
local phase: HatchPhase = "Idle"
local phaseStartedAt = 0
local sequenceId = 0
local activePayload: EggHatchedPayload? = nil
local silhouetteRevealed = false
local canDismiss = false
local rayAngle = 0
local showcaseClock = 0
local initialized = false
-- Multi-egg packs arrive as several events in one frame and are shown one after another
local hatchQueue: { EggHatchedPayload } = {}
local shockwaves: { Frame } = {}
local auraSubParts: { PetVisualBuilder.AuraSubPart } = {}

local function isTitanic(payload: EggHatchedPayload): boolean
	return (payload.WeightKg or 0) > TITANIC_WEIGHT_KG
end

-- Secret pets replace the egg's normal pet, so their name has no egg odds
local function getPetChance(payload: EggHatchedPayload): number?
	return if payload.IsSecret then nil else EggConfig.GetPetChance(payload.PetName)
end

local function isRarePull(payload: EggHatchedPayload): boolean
	local chance = getPetChance(payload)
	return chance ~= nil and chance <= RARE_PET_CHANCE
end

-- 0 for an everyday pet, 1 for the rarest
local function getDrama(payload: EggHatchedPayload): number
	local chance = getPetChance(payload)
	local drama = if chance and chance > 0 then -math.log10(chance) / FULL_DRAMA_DIGITS else 0
	if payload.Mutation then
		drama = math.max(drama, MUTATION_DRAMA)
	end
	if payload.IsHuge or payload.IsSecret or isTitanic(payload) then
		drama = math.max(drama, UNIQUE_DRAMA)
	end
	return math.clamp(drama, 0, 1)
end

local function getSilhouetteSeconds(payload: EggHatchedPayload): number
	return MIN_SILHOUETTE_SECONDS
		+ (MAX_SILHOUETTE_SECONDS - MIN_SILHOUETTE_SECONDS) * getDrama(payload)
end

local function isSpecial(payload: EggHatchedPayload): boolean
	return payload.Mutation ~= nil
		or payload.IsHuge == true
		or payload.IsSecret == true
		or isTitanic(payload)
		or isRarePull(payload)
end

local function getRevealAccent(payload: EggHatchedPayload): Color3
	return PetVisualBuilder.GetAuraColor(payload.Mutation) or getRarityAccent(payload.Rarity)
end

local function getSpecialTitle(payload: EggHatchedPayload): string
	if payload.IsSecret then
		return "SECRET PET!!!"
	elseif payload.IsHuge then
		return "HUGE PET!!!"
	elseif isRarePull(payload) then
		return SkyBiomeConfig.FormatOneIn(getPetChance(payload) or 1) .. " PET!!!"
	elseif isTitanic(payload) then
		return "TITANIC PET!!"
	end
	return "MUTATED PET!!"
end

local function addCorner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function clearViewportModels()
	if activeEggModel then
		activeEggModel:Destroy()
		activeEggModel = nil
	end
	if activePetModel then
		activePetModel:Destroy()
		activePetModel = nil
	end
	table.clear(eggSubParts)
	table.clear(eggCrackParts)
	table.clear(petSubParts)
	table.clear(auraSubParts)
	table.clear(petSavedLooks)
end

local function makeVpPart(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function build3DEgg(rarity: EggRarity)
	if not worldModel then
		return
	end

	local built = EggModelFactory.BuildEggModel(rarity, {
		Name = "HatchingEgg3D",
		Scale = 1.12,
		CFrame = CFrame.identity,
		Anchored = true,
		AllowTouch = false,
		IsCarried = false,
		IncludeGlow = false,
	})
	local model = built.Model
	model.Parent = worldModel
	activeEggModel = model

	for _, entry in built.SubParts do
		table.insert(eggSubParts, { Part = entry.Part, Offset = entry.Offset })
	end

	local function addCrackPart(name: string, size: Vector3, offset: CFrame): Part
		local p = makeVpPart(model, name, size, Color3.fromRGB(255, 250, 210), Enum.Material.Neon)
		p.CFrame = offset
		p.Transparency = 1
		table.insert(eggSubParts, { Part = p, Offset = offset })
		table.insert(eggCrackParts, p)
		return p
	end

	-- Glowing crack seams revealed during escalating wobble!
	addCrackPart(
		"Crack1",
		Vector3.new(1.85, 0.22, 0.26),
		CFrame.new(0, 0.28, 1.44) * CFrame.Angles(0, 0, math.rad(22))
	)
	addCrackPart(
		"Crack2",
		Vector3.new(1.65, 0.22, 0.26),
		CFrame.new(0.28, -0.22, 1.46) * CFrame.Angles(0, 0, math.rad(-28))
	)
	addCrackPart(
		"Crack3",
		Vector3.new(1.35, 0.20, 0.26),
		CFrame.new(-0.38, -0.58, 1.38) * CFrame.Angles(0, 0, math.rad(35))
	)
end

local function build3DPet(payload: EggHatchedPayload)
	if not worldModel then
		return
	end
	local built = PetVisualBuilder.Build(worldModel, payload.PetName, payload.Rarity, {
		ModelName = "HatchedPet3D",
		ScaleOverride = PetVisualBuilder.GetPreviewScale(payload.PetName)
			* (if payload.IsHuge then HUGE_PREVIEW_SCALE else 1.0),
		YShift = -1.65,
	})
	activePetModel = built.Model
	if payload.Mutation then
		local _, auraParts =
			PetVisualBuilder.BuildMutationAura(built.Model, payload.Mutation, built.Scale, -1.65)
		auraSubParts = auraParts
	end
	for _, entry in built.Parts do
		table.insert(petSubParts, { Part = entry.Part, Offset = entry.Offset })
	end
	for _, look in built.SavedLooks do
		table.insert(petSavedLooks, {
			Part = look.Part,
			Color = look.Color,
			Material = look.Material,
		})
	end
end

local function setPetSilhouetteMode(isSilhouette: boolean)
	if viewport then
		if isSilhouette then
			viewport.Ambient = Color3.fromRGB(0, 0, 0)
			viewport.LightColor = Color3.fromRGB(0, 0, 0)
		else
			viewport.Ambient = STUDIO_AMBIENT
			viewport.LightColor = STUDIO_LIGHT
		end
	end
	for _, entry in petSavedLooks do
		if entry.Part.Parent then
			if isSilhouette then
				entry.Part.Color = SILHOUETTE_COLOR
				entry.Part.Material = Enum.Material.SmoothPlastic
			else
				entry.Part.Color = entry.Color
				entry.Part.Material = entry.Material
			end
		end
	end
end

local function setAuraVisible(visible: boolean)
	for _, aura in auraSubParts do
		local shown = visible and aura.Part.Name ~= "AuraCore"
		aura.Part.Transparency = if shown then 0 else 1
	end
end

local function poseAura(rootCf: CFrame)
	local spin = os.clock()
	for _, aura in auraSubParts do
		aura.Part.CFrame = rootCf * CFrame.Angles(0, spin * aura.SpinSpeed, 0) * aura.Offset
	end
end

local function setModelPose(parts: { PetSubPart }, rootCf: CFrame)
	for _, item in parts do
		if item.Part.Parent then
			item.Part.CFrame = rootCf * item.Offset
		end
	end
end

local function triggerFlash(color: Color3, peakAlpha: number, duration: number)
	if not flashOverlay then
		return
	end
	flashOverlay.BackgroundColor3 = color
	flashOverlay.BackgroundTransparency = peakAlpha
	flashOverlay.Visible = true
	local tw = TweenService:Create(
		flashOverlay,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ BackgroundTransparency = 1 }
	)
	tw.Completed:Once(function()
		if flashOverlay and flashOverlay.BackgroundTransparency >= 0.98 then
			flashOverlay.Visible = false
		end
	end)
	tw:Play()
end

-- Expanding colored rings behind the pet
local function triggerShockwaves(color: Color3, count: number)
	for index = 1, math.min(count, #shockwaves) do
		local ring = shockwaves[index]
		local stroke = ring:FindFirstChildOfClass("UIStroke")
		if stroke then
			task.delay((index - 1) * 0.16, function()
				ring.Size = UDim2.fromOffset(60, 60)
				ring.Visible = true
				stroke.Color = color
				stroke.Transparency = 0
				local info = TweenInfo.new(0.75, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
				TweenService:Create(ring, info, { Size = UDim2.fromOffset(980, 980) }):Play()
				TweenService:Create(stroke, info, { Transparency = 1 }):Play()
			end)
		end
	end
end

local function triggerDramaticReveal(payload: EggHatchedPayload)
	local accent = getRevealAccent(payload)
	local drama = getDrama(payload)
	triggerShockwaves(accent, 1 + math.floor(2 * drama + 0.5))
	CameraEngine.TriggerShake(0.4 + 1.6 * drama, 0.3 + 0.4 * drama)
	for _, ray in rayFrames do
		ray.BackgroundColor3 = accent
		ray.BackgroundTransparency = RAY_TRANSPARENCY
			+ (DRAMATIC_RAY_TRANSPARENCY - RAY_TRANSPARENCY) * drama
	end
	if vpCamera then
		vpCamera.FieldOfView = STAGE_FOV + (DRAMATIC_FOV - STAGE_FOV) * drama
		TweenService:Create(
			vpCamera,
			TweenInfo.new(0.9, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out),
			{ FieldOfView = STAGE_FOV }
		):Play()
	end
end

local function triggerConfettiBurst(spread: number, share: number)
	if not confettiLayer then
		return
	end
	for i = 1, math.ceil(#confettiPieces * share) do
		local piece = confettiPieces[i]
		piece.Visible = true
		piece.Position = UDim2.fromScale(0.5, 0.48)
		piece.Rotation = rng:NextNumber(0, 360)
		piece.BackgroundTransparency = 0

		local ang = rng:NextNumber(0, math.pi * 2)
		local dist = rng:NextNumber(0.16, spread)
		local targetX = 0.5 + math.cos(ang) * dist
		local targetY = 0.48 + math.sin(ang) * dist * 1.15
		TweenService:Create(
			piece,
			TweenInfo.new(
				rng:NextNumber(0.75, 1.15),
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out
			),
			{
				Position = UDim2.fromScale(targetX, targetY),
				Rotation = piece.Rotation + rng:NextNumber(-360, 360),
				BackgroundTransparency = 1,
			}
		):Play()
	end
end

local function popLabelScale(scaleObj: UIScale?, fromScale: number)
	if not scaleObj then
		return
	end
	scaleObj.Scale = fromScale
	TweenService:Create(
		scaleObj,
		TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
end

local startHatchSequence: (payload: EggHatchedPayload, skipEgg: boolean?) -> ()

local function closeOverlay()
	phase = "Idle"
	canDismiss = false
	activePayload = nil
	clearViewportModels()
	local queued = table.remove(hatchQueue, 1)
	if queued then
		startHatchSequence(queued, true)
		return
	end
	if screenGui then
		screenGui.Enabled = false
	end
end

local function revealFinalPetDetails(payload: EggHatchedPayload)
	local special = isSpecial(payload)
	local accentCol = getRevealAccent(payload)
	setPetSilhouetteMode(false)
	setAuraVisible(true)
	local drama = getDrama(payload)
	triggerFlash(
		if special then accentCol else Color3.fromRGB(255, 248, 200),
		0.7 - 0.6 * drama,
		0.35 + 0.3 * drama
	)
	if special then
		triggerDramaticReveal(payload)
	end
	triggerConfettiBurst(0.3 + 0.3 * drama, 0.35 + 0.65 * drama)

	if topBadge then
		topBadge.Visible = true
		local chance = getPetChance(payload)
		local title = if payload.IsNew then "NEW PET!" else string.upper(payload.Rarity) .. " PET!"
		topBadge.Text = if special
			then getSpecialTitle(payload)
			elseif chance then title .. " " .. SkyBiomeConfig.FormatOneIn(chance)
			else title
		topBadge.BackgroundColor3 = if payload.IsNew and not special
			then Color3.fromRGB(255, 204, 48)
			else accentCol
		topBadge.TextColor3 = Color3.fromRGB(255, 255, 255)
		popLabelScale(topBadgeScale, 0.4)
	end
	if nameLabel then
		nameLabel.Visible = true
		nameLabel.Text = string.upper(payload.PetName)
		nameLabel.TextColor3 = accentCol
		popLabelScale(nameScale, 0.35)
	end
	if subLabel then
		subLabel.Visible = true
		if payload.SoldForOverflow then
			subLabel.Text = string.format("BAG FULL · AUTO-SOLD FOR +$%d CASH!", payload.SellValue)
			subLabel.TextColor3 = Color3.fromRGB(255, 218, 92)
		elseif payload.AutoEquipped then
			subLabel.Text = string.format(
				"%s · +$%d/s · EQUIPPED IN YOUR MEADOW!",
				string.upper(payload.Rarity),
				payload.CashPerSec
			)
			subLabel.TextColor3 = Color3.fromRGB(120, 255, 165)
		else
			subLabel.Text = string.format(
				"%s · +$%d/s · ADDED TO PET BAG!",
				string.upper(payload.Rarity),
				payload.CashPerSec
			)
			subLabel.TextColor3 = Color3.fromRGB(215, 232, 255)
		end
		if payload.Mutation then
			subLabel.Text = string.upper(payload.Mutation) .. " · " .. subLabel.Text
		end
		if payload.WeightKg then
			subLabel.Text =
				string.format("%d KG · %s", math.floor(payload.WeightKg + 0.5), subLabel.Text)
		end
	end
	if continueBtn then
		continueBtn.Visible = true
	end
	canDismiss = true
end

-- The silhouette build-up is for single hatches and rare pulls; ordinary pets from the rest of a
-- multi-egg pack go straight to the showcase, so a 10-egg pack does not lock the screen for long.
local function hasSilhouette(payload: EggHatchedPayload, fromQueue: boolean?): boolean
	return isSpecial(payload) or (payload.IsNew and not fromQueue)
end

local function enterPetPopPhase(payload: EggHatchedPayload, fromQueue: boolean?)
	if activeEggModel then
		activeEggModel:Destroy()
		activeEggModel = nil
	end
	table.clear(eggSubParts)
	table.clear(eggCrackParts)

	build3DPet(payload)
	local drama = getDrama(payload)
	triggerFlash(Color3.fromRGB(255, 255, 255), 0.6 - 0.5 * drama, 0.35)
	CameraEngine.TriggerShake(0.25 + 0.9 * drama, 0.3)

	if hasSilhouette(payload, fromQueue) then
		-- NEW PET: Pop out as pitch-black mystery silhouette first!
		setPetSilhouetteMode(true)
		setAuraVisible(false)
		silhouetteRevealed = false
		phase = "SilhouetteHold"
		phaseStartedAt = os.clock()

		if topBadge then
			topBadge.Visible = true
			topBadge.Text = if payload.IsNew then "NEW PET UNLOCKED!" else "WAIT... WHAT IS THIS?"
			topBadge.BackgroundColor3 = Color3.fromRGB(255, 204, 48)
			topBadge.TextColor3 = Color3.fromRGB(255, 255, 255)
			popLabelScale(topBadgeScale, 0.45)
		end
		if nameLabel then
			nameLabel.Visible = true
			nameLabel.Text = "???"
			nameLabel.TextColor3 = Color3.fromRGB(255, 224, 110)
			popLabelScale(nameScale, 0.5)
		end
		if subLabel then
			subLabel.Visible = true
			subLabel.Text = "MYSTERY SILHOUETTE — REVEALING..."
			subLabel.TextColor3 = Color3.fromRGB(210, 224, 248)
		end
	else
		-- Duplicate pet: pop straight into full color showcase!
		silhouetteRevealed = true
		phase = "Showcase"
		phaseStartedAt = os.clock()
		showcaseClock = 0
		revealFinalPetDetails(payload)
	end
end

startHatchSequence = function(payload: EggHatchedPayload, skipEgg: boolean?)
	if not screenGui then
		return
	end
	sequenceId += 1
	local mySeq = sequenceId
	activePayload = payload
	canDismiss = false
	silhouetteRevealed = false
	showcaseClock = 0

	clearViewportModels()
	build3DEgg(payload.Rarity)

	local accentCol = getRarityAccent(payload.Rarity)
	for _, r in rayFrames do
		r.BackgroundColor3 = accentCol
		r.BackgroundTransparency = RAY_TRANSPARENCY
	end
	if vpCamera then
		vpCamera.FieldOfView = STAGE_FOV
	end
	if viewport then
		viewport.Ambient = STUDIO_AMBIENT
		viewport.LightColor = STUDIO_LIGHT
	end
	if topBadge then
		topBadge.Visible = true
		topBadge.Text = string.upper(payload.Rarity) .. " EGG"
		topBadge.BackgroundColor3 = accentCol
		topBadge.TextColor3 = Color3.fromRGB(255, 255, 255)
		popLabelScale(topBadgeScale, 0.5)
	end
	if nameLabel then
		nameLabel.Visible = true
		nameLabel.Text = "HATCHING..."
		nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	end
	if subLabel then
		subLabel.Visible = true
		subLabel.Text = "Hold on — something is moving inside!"
		subLabel.TextColor3 = Color3.fromRGB(205, 222, 248)
	end
	if continueBtn then
		continueBtn.Visible = false
	end

	-- Close Lobby Hub modal cleanly if open so the hatching cinematic has center stage
	local playerGui = localPlayer:FindFirstChild("PlayerGui")
	local lobbyGui = if playerGui then playerGui:FindFirstChild("PupupomppuLobbyGui") else nil
	if lobbyGui then
		local modal = lobbyGui:FindFirstChild("LobbyModalWrapper")
			or lobbyGui:FindFirstChild("LobbyModal")
		local scrim = lobbyGui:FindFirstChild("ModalBackdrop")
		if modal and modal:IsA("GuiObject") then
			modal.Visible = false
		end
		if scrim and scrim:IsA("GuiObject") then
			scrim.Visible = false
		end
	end

	screenGui.Enabled = true
	if backdrop then
		backdrop.BackgroundTransparency = 1
		TweenService:Create(
			backdrop,
			TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ BackgroundTransparency = 0.22 }
		):Play()
	end

	phase = "EggPopIn"
	phaseStartedAt = os.clock()
	if skipEgg then
		enterPetPopPhase(payload, true)
	end

	-- Safety auto-close after showcase completes so player is never stuck
	local totalMaxTime = (if skipEgg then 0 else EGG_POP_DURATION + EGG_WOBBLE_DURATION)
		+ (if hasSilhouette(payload, skipEgg)
			then getSilhouetteSeconds(payload) + SPIN_REVEAL_DURATION
			else 0)
		+ (if #hatchQueue > 0 then QUEUED_AUTO_CLOSE_SECONDS else SHOWCASE_AUTO_CLOSE_SECONDS)
	task.delay(totalMaxTime, function()
		if sequenceId == mySeq and phase == "Showcase" then
			closeOverlay()
		end
	end)
end

local function onRenderStepped(dt: number)
	if phase == "Idle" or not activePayload then
		return
	end

	local now = os.clock()
	local elapsed = now - phaseStartedAt
	local payload = activePayload :: EggHatchedPayload

	-- Rotate background sunburst rays smoothly
	rayAngle = (rayAngle + dt * (if phase == "EggWobble" then 42 else 22)) % 360
	if raysContainer then
		raysContainer.Rotation = rayAngle
	end

	if phase == "EggPopIn" then
		local t = math.clamp(elapsed / EGG_POP_DURATION, 0, 1)
		-- Back-out elastic pop onto screen!
		local c1 = 1.70158
		local c3 = c1 + 1
		local ease = 1 + c3 * math.pow(t - 1, 3) + c1 * math.pow(t - 1, 2)
		local camDist = 14 - 5.4 * ease
		if vpCamera then
			vpCamera.CFrame = CFrame.lookAt(Vector3.new(0, 0.35, camDist), Vector3.new(0, 0, 0))
		end
		setModelPose(eggSubParts, CFrame.Angles(0, (1 - t) * math.rad(90), 0))
		if t >= 1 then
			phase = "EggWobble"
			phaseStartedAt = now
		end
	elseif phase == "EggWobble" then
		local t = math.clamp(elapsed / EGG_WOBBLE_DURATION, 0, 1)
		-- Escalating wobble speed (7 -> 34 rad/s) AND angle (10 -> 38 deg)!
		local phaseIntegral = t * 11 + t * t * 18
		local wobbleAngle = math.sin(phaseIntegral) * math.rad(10 + 28 * t * t)
		local hopY = math.abs(math.sin(phaseIntegral)) * (0.2 + 0.55 * t)
		local swellDist = 8.6 - t * 1.15 -- Camera zooms slightly closer as egg swells to pop!
		if vpCamera then
			vpCamera.CFrame = CFrame.lookAt(Vector3.new(0, 0.35, swellDist), Vector3.new(0, 0, 0))
		end

		setModelPose(
			eggSubParts,
			CFrame.new(0, hopY, 0)
				* CFrame.Angles(0, math.sin(phaseIntegral * 0.5) * math.rad(16), wobbleAngle)
		)

		-- Light up glowing cracks progressively in second half of wobble!
		if t > 0.45 then
			local crackAlpha = math.clamp((t - 0.45) / 0.5, 0, 1)
			for _, crack in eggCrackParts do
				crack.Transparency = 1 - crackAlpha
			end
			if nameLabel then
				nameLabel.Text = if t > 0.78 then "ABOUT TO POP!!" else "IT'S CRACKING!"
			end
		end

		if t >= 1 then
			enterPetPopPhase(payload)
		end
	elseif phase == "SilhouetteHold" then
		local t = math.clamp(elapsed / getSilhouetteSeconds(payload), 0, 1)
		-- Rare pulls count up to their real odds before the pet is shown
		if nameLabel and isRarePull(payload) then
			local chance = getPetChance(payload) or 1
			nameLabel.Text = SkyBiomeConfig.FormatOneIn(chance ^ math.min(1, t / 0.75)) .. "?!"
		end
		-- Dramatic pop-in & suspenseful slow sway of the pitch-black mystery silhouette!
		local popT = math.clamp(elapsed / 0.28, 0, 1)
		local popZoom = 12.0 - 4.2 * (1 - math.pow(1 - popT, 3))
		if vpCamera then
			vpCamera.CFrame = CFrame.lookAt(Vector3.new(0, 0.5, popZoom), Vector3.new(0, 0.15, 0))
		end
		local swayYaw = math.pi + math.sin(elapsed * 4.5) * math.rad(14)
		local hoverY = math.sin(elapsed * 5.0) * 0.16
		setModelPose(petSubParts, CFrame.new(0, hoverY, 0) * CFrame.Angles(0, swayYaw, 0))

		if t >= 1 then
			phase = "SpinReveal"
			phaseStartedAt = now
		end
	elseif phase == "SpinReveal" then
		local t = math.clamp(elapsed / SPIN_REVEAL_DURATION, 0, 1)
		-- Fast dramatic 360 deg spin -> mid-spin (t >= 0.5) explodes into full color & pops name!
		local ease = if t < 0.5 then 8 * t * t * t * t else 1 - math.pow(-2 * t + 2, 4) / 2
		local spinYaw = math.pi + ease * math.pi * 2
		local hopY = math.sin(t * math.pi) * 0.85
		if vpCamera then
			vpCamera.CFrame = CFrame.lookAt(Vector3.new(0, 0.5, 7.6), Vector3.new(0, 0.15, 0))
		end
		setModelPose(petSubParts, CFrame.new(0, hopY, 0) * CFrame.Angles(0, spinYaw, 0))
		poseAura(CFrame.new(0, hopY, 0))

		if t >= 0.5 and not silhouetteRevealed then
			silhouetteRevealed = true
			revealFinalPetDetails(payload)
		end

		if t >= 1 then
			phase = "Showcase"
			phaseStartedAt = now
			showcaseClock = 0
		end
	elseif phase == "Showcase" then
		showcaseClock += dt
		local yaw = math.pi + math.sin(showcaseClock * 1.6) * math.rad(26)
		local bob = math.abs(math.sin(showcaseClock * 3.8)) * 0.34
		if vpCamera then
			vpCamera.CFrame = CFrame.lookAt(Vector3.new(0, 0.5, 7.6), Vector3.new(0, 0.15, 0))
		end
		setModelPose(petSubParts, CFrame.new(0, bob, 0) * CFrame.Angles(0, yaw, 0))
		poseAura(CFrame.new(0, bob, 0))
	end
end

local function buildUi()
	if screenGui then
		return
	end
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuEggHatchGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 30
	gui.Enabled = false
	gui.Parent = playerGui
	screenGui = gui
	janitor:Add(gui)

	local bg = Instance.new("TextButton")
	bg.Name = "HatchBackdrop"
	-- Oversized so the dimming also covers the safe-area margins and the top bar
	bg.AnchorPoint = Vector2.new(0.5, 0.5)
	bg.Position = UDim2.fromScale(0.5, 0.5)
	bg.Size = UDim2.fromScale(1.5, 1.5)
	bg.BackgroundColor3 = Color3.fromRGB(6, 10, 22)
	bg.BackgroundTransparency = 0.34
	bg.BorderSizePixel = 0
	bg.Text = ""
	bg.AutoButtonColor = false
	bg.ZIndex = 1
	bg.Parent = gui
	backdrop = bg
	janitor:Add(bg.Activated:Connect(function()
		if canDismiss then
			closeOverlay()
		end
	end))

	-- Everything but the dimming, confetti and flash sits on one stage that shrinks to fit the screen,
	-- so the name and the AWESOME! button are never cut off on phones
	local content = Instance.new("Frame")
	content.Name = "HatchContent"
	content.AnchorPoint = Vector2.new(0.5, 0.5)
	content.Position = UDim2.fromScale(0.5, 0.5)
	content.Size = UDim2.fromOffset(CONTENT_SIZE.X, CONTENT_SIZE.Y)
	content.BackgroundTransparency = 1
	content.ZIndex = 2
	content.Parent = gui
	local contentScale = Instance.new("UIScale")
	contentScale.Parent = content
	local function fitContent()
		local size = gui.AbsoluteSize
		contentScale.Scale =
			math.clamp(math.min(size.X / CONTENT_SIZE.X, size.Y / CONTENT_SIZE.Y), 0.3, 1)
	end
	fitContent()
	janitor:Add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitContent))

	-- Radiant rotating sunburst rays behind the 3D egg/pet stage
	local rays = Instance.new("Frame")
	rays.Name = "SunburstRays"
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.47)
	rays.Size = UDim2.fromOffset(540, 540)
	rays.BackgroundTransparency = 1
	rays.ZIndex = 2
	rays.Parent = content
	raysContainer = rays

	-- Soft center spotlight disk so pitch-black silhouettes have unmistakable contrast
	local glowDisk = Instance.new("Frame")
	glowDisk.Name = "CenterSpotlight"
	glowDisk.AnchorPoint = Vector2.new(0.5, 0.5)
	glowDisk.Position = UDim2.fromScale(0.5, 0.5)
	glowDisk.Size = UDim2.fromOffset(270, 270)
	glowDisk.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	glowDisk.BackgroundTransparency = 0.72
	glowDisk.BorderSizePixel = 0
	glowDisk.Parent = rays
	addCorner(glowDisk, 135)
	table.insert(rayFrames, glowDisk)

	table.clear(rayFrames)
	for i = 1, 10 do
		local ray = Instance.new("Frame")
		ray.Name = "Ray_" .. tostring(i)
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.fromOffset(42, 480)
		ray.Rotation = (i - 1) * 18
		ray.BackgroundColor3 = Color3.fromRGB(255, 212, 62)
		ray.BackgroundTransparency = 0.82
		ray.BorderSizePixel = 0
		ray.Parent = rays

		local rg = Instance.new("UIGradient")
		rg.Rotation = 90
		rg.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		rg.Parent = ray
		table.insert(rayFrames, ray)
	end

	table.clear(shockwaves)
	for index = 1, 3 do
		local ring = Instance.new("Frame")
		ring.Name = "Shockwave" .. tostring(index)
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.47)
		ring.BackgroundTransparency = 1
		ring.Visible = false
		ring.ZIndex = 3
		ring.Parent = content
		addCorner(ring, 1000)
		Theme.AddBorderStroke(ring, Color3.new(1, 1, 1), 14, 0)
		table.insert(shockwaves, ring)
	end

	-- Centered 3D ViewportFrame Stage
	local vp = Instance.new("ViewportFrame")
	vp.Name = "HatchViewport3D"
	vp.AnchorPoint = Vector2.new(0.5, 0.5)
	vp.Position = UDim2.fromScale(0.5, 0.47)
	vp.Size = UDim2.fromOffset(440, 380)
	vp.BackgroundTransparency = 1
	vp.Ambient = STUDIO_AMBIENT
	vp.LightColor = STUDIO_LIGHT
	vp.LightDirection = Vector3.new(-0.4, -0.7, -1)
	vp.ZIndex = 4
	vp.Parent = content
	viewport = vp

	local wm = Instance.new("WorldModel")
	wm.Parent = vp
	worldModel = wm

	local cam = Instance.new("Camera")
	cam.FieldOfView = STAGE_FOV
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 0.5, 8.2), Vector3.new(0, 0, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam
	vpCamera = cam

	-- Top Rarity / NEW PET Studded Cartoon Badge Pill
	local badge = Instance.new("TextLabel")
	badge.Name = "TopBadge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.new(0.5, 0, 0.5, -226)
	badge.Size = UDim2.fromOffset(330, 44)
	badge.BackgroundColor3 = Theme.Palette.GoldTop
	badge.BorderSizePixel = 0
	badge.Font = Enum.Font.FredokaOne
	badge.Text = "NEW PET UNLOCKED!"
	badge.TextColor3 = Color3.fromRGB(255, 255, 255)
	badge.TextSize = 23
	badge.ZIndex = 6
	badge.Parent = content
	Theme.AddCorner(badge, 12)
	Theme.AddBorderStroke(badge, Theme.Palette.OutlineBlack, 3.8, 0)
	Theme.AddTextOutline(badge, 3.0, Theme.Palette.OutlineBlack)
	topBadge = badge

	local bScale = Instance.new("UIScale")
	bScale.Parent = badge
	topBadgeScale = bScale

	-- Giant Bold Outlined Pet Name Reveal Label
	local nLbl = Instance.new("TextLabel")
	nLbl.Name = "PetNameReveal"
	nLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	nLbl.Position = UDim2.new(0.5, 0, 0.5, 168)
	nLbl.Size = UDim2.fromOffset(540, 58)
	nLbl.BackgroundTransparency = 1
	nLbl.Font = Enum.Font.FredokaOne
	nLbl.Text = "???"
	nLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	nLbl.TextScaled = true
	nLbl.ZIndex = 6
	nLbl.Parent = content
	Theme.AddTextOutline(nLbl, 4.2, Theme.Palette.OutlineBlack)
	nameLabel = nLbl

	local nScale = Instance.new("UIScale")
	nScale.Parent = nLbl
	nameScale = nScale

	-- Subtext (Rarity + $/s + Meadow status)
	local sLbl = Instance.new("TextLabel")
	sLbl.Name = "PetStatsSubtitle"
	sLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	sLbl.Position = UDim2.new(0.5, 0, 0.5, 212)
	sLbl.Size = UDim2.fromOffset(500, 30)
	sLbl.BackgroundTransparency = 1
	sLbl.Font = Enum.Font.FredokaOne
	sLbl.Text = ""
	sLbl.TextColor3 = Color3.fromRGB(255, 240, 145)
	sLbl.TextSize = 18
	sLbl.ZIndex = 6
	sLbl.Parent = content
	Theme.AddTextOutline(sLbl, 2.8, Theme.Palette.OutlineBlack)
	subLabel = sLbl

	-- Studded Cartoon Continue Button
	local cBtn = Instance.new("TextButton")
	cBtn.Name = "ContinueButton"
	cBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	cBtn.Position = UDim2.new(0.5, 0, 0.5, 264)
	cBtn.Size = UDim2.fromOffset(224, 52)
	cBtn.Font = Enum.Font.FredokaOne
	cBtn.Text = "AWESOME!"
	cBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	cBtn.TextSize = 26
	cBtn.Visible = false
	cBtn.ZIndex = 7
	cBtn.Parent = content
	Theme.StyleStudButton(
		cBtn,
		Theme.Palette.LimeTop,
		Theme.Palette.LimeBottom,
		Theme.Palette.OutlineGreen,
		12,
		0.45
	)
	Theme.AddTextOutline(cBtn, 3.2, Theme.Palette.OutlineBlack)
	continueBtn = cBtn
	janitor:Add(cBtn.Activated:Connect(function()
		if canDismiss then
			closeOverlay()
		end
	end))

	-- Pooled radial confetti burst layer
	local cLayer = Instance.new("Frame")
	cLayer.Name = "ConfettiLayer"
	cLayer.Size = UDim2.fromScale(1, 1)
	cLayer.BackgroundTransparency = 1
	cLayer.ZIndex = 8
	cLayer.Parent = gui
	confettiLayer = cLayer

	table.clear(confettiPieces)
	for i = 1, CONFETTI_COUNT do
		local piece = Instance.new("Frame")
		piece.Name = "Shard_" .. tostring(i)
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.Size = UDim2.fromOffset(12, 12)
		piece.BackgroundColor3 = CONFETTI_COLORS[((i - 1) % #CONFETTI_COLORS) + 1]
		piece.BorderSizePixel = 0
		piece.Visible = false
		piece.Parent = cLayer
		addCorner(piece, 3)
		table.insert(confettiPieces, piece)
	end

	-- Full-screen reveal flash overlay
	local flash = Instance.new("Frame")
	flash.Name = "RevealFlash"
	-- Oversized like the backdrop, so the safe-area margins flash too
	flash.AnchorPoint = Vector2.new(0.5, 0.5)
	flash.Position = UDim2.fromScale(0.5, 0.5)
	flash.Size = UDim2.fromScale(1.5, 1.5)
	flash.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Visible = false
	flash.ZIndex = 12
	flash.Parent = gui
	flashOverlay = flash
end

local EggHatchOverlayController = {
	Order = 62,
}

function EggHatchOverlayController.PlayPreview(payload: EggHatchedPayload)
	startHatchSequence(payload)
end

function EggHatchOverlayController.Init()
	if initialized then
		return
	end
	initialized = true
	buildUi()
end

function EggHatchOverlayController.Start()
	local hatchedRemote = Remotes.WaitForEvent(Remotes.EventNames.EggHatched, 10)
	if hatchedRemote then
		janitor:Add(hatchedRemote.OnClientEvent:Connect(function(raw: unknown)
			if typeof(raw) ~= "table" then
				return
			end
			local d = raw :: { [string]: any }
			if typeof(d.PetName) ~= "string" or not EggConfig.IsValidRarity(d.Rarity) then
				return
			end
			local payload: EggHatchedPayload = {
				PetName = d.PetName,
				Rarity = d.Rarity :: EggRarity,
				CashPerSec = if typeof(d.CashPerSec) == "number" then d.CashPerSec else 1,
				IsNew = d.IsNew == true,
				AutoEquipped = d.AutoEquipped == true,
				SoldForOverflow = d.SoldForOverflow == true,
				SellValue = if typeof(d.SellValue) == "number" then d.SellValue else 0,
				WeightKg = if typeof(d.WeightKg) == "number" then d.WeightKg else nil,
				Mutation = if typeof(d.Mutation) == "string" then d.Mutation else nil,
				IsHuge = d.IsHuge == true,
				IsSecret = d.IsSecret == true,
			}
			if phase == "Idle" then
				startHatchSequence(payload, false)
			elseif #hatchQueue < MAX_QUEUED_HATCHES then
				table.insert(hatchQueue, payload)
			end
		end))
	end

	janitor:Add(RunService.RenderStepped:Connect(onRenderStepped))
end

function EggHatchOverlayController.Cleanup()
	table.clear(hatchQueue)
	closeOverlay()
	janitor:Cleanup()
	table.clear(rayFrames)
	table.clear(confettiPieces)
	screenGui = nil
end

return table.freeze(EggHatchOverlayController)
