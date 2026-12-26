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
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local CameraEngine = require(
	script.Parent.Parent:WaitForChild("ParkourEngine"):WaitForChild("CameraEngine") :: ModuleScript
)

type EggRarity = PupupomppuTypes.EggRarity
type EggHatchedPayload = PupupomppuTypes.EggHatchedPayload

type SavedPartLook = {
	Part: Part,
	Color: Color3,
	Material: Enum.Material,
}

type PetSubPart = {
	Part: Part,
	Offset: CFrame,
}

type HatchPhase = "Idle" | "EggPopIn" | "EggWobble" | "SilhouetteHold" | "SpinReveal" | "Showcase"

local RARITY_PALETTE: {
	[EggRarity]: { Body: Color3, Belly: Color3, EarInner: Color3, Accent: Color3 },
} =
	{
		Common = {
			Body = Color3.fromRGB(232, 246, 255),
			Belly = Color3.fromRGB(255, 255, 255),
			EarInner = Color3.fromRGB(115, 224, 255),
			Accent = Color3.fromRGB(115, 224, 255),
		},
		Rare = {
			Body = Color3.fromRGB(98, 232, 148),
			Belly = Color3.fromRGB(228, 255, 236),
			EarInner = Color3.fromRGB(55, 255, 165),
			Accent = Color3.fromRGB(72, 242, 146),
		},
		Epic = {
			Body = Color3.fromRGB(158, 92, 255),
			Belly = Color3.fromRGB(232, 214, 255),
			EarInner = Color3.fromRGB(75, 235, 255),
			Accent = Color3.fromRGB(196, 108, 255),
		},
		Legendary = {
			Body = Color3.fromRGB(255, 198, 52),
			Belly = Color3.fromRGB(255, 244, 198),
			EarInner = Color3.fromRGB(255, 130, 35),
			Accent = Color3.fromRGB(255, 212, 62),
		},
		Mythic = {
			Body = Color3.fromRGB(242, 78, 238),
			Belly = Color3.fromRGB(255, 224, 255),
			EarInner = Color3.fromRGB(80, 255, 245),
			Accent = Color3.fromRGB(255, 88, 245),
		},
	}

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
local SILHOUETTE_HOLD_DURATION = 1.05
local SPIN_REVEAL_DURATION = 0.68
local SHOWCASE_AUTO_CLOSE_SECONDS = 5.2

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

local function addCorner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function addStroke(
	parent: GuiObject,
	color: Color3,
	thickness: number,
	transparency: number?
): UIStroke
	local st = Instance.new("UIStroke")
	st.Color = color
	st.Thickness = thickness
	st.Transparency = transparency or 0
	st.Parent = parent
	return st
end

local function detectTierPrefix(petName: string): string?
	if string.sub(petName, 1, 10) == "Prismatic " then
		return "Prismatic"
	elseif string.sub(petName, 1, 8) == "Diamond " then
		return "Diamond"
	elseif string.sub(petName, 1, 7) == "Golden " then
		return "Golden"
	elseif string.sub(petName, 1, 7) == "Silver " then
		return "Silver"
	end
	return nil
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
	local eggDef = EggConfig.GetByRarity(rarity)
	local pal = RARITY_PALETTE[rarity] or RARITY_PALETTE.Common
	local mainColor = if eggDef then eggDef.BeaconColor else pal.Accent

	local model = Instance.new("Model")
	model.Name = "HatchingEgg3D"
	model.Parent = worldModel
	activeEggModel = model

	local function addEggPart(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		mat: Enum.Material?,
		shape: Enum.PartType?,
		isCrack: boolean?
	): Part
		local p = makeVpPart(model, name, size, color, mat, shape)
		p.CFrame = offset
		table.insert(eggSubParts, { Part = p, Offset = offset })
		if isCrack then
			p.Transparency = 1
			table.insert(eggCrackParts, p)
		end
		return p
	end

	-- Main egg shell + decorative glossy bands & spots
	addEggPart(
		"ShellBody",
		Vector3.new(3.0, 3.85, 3.0),
		CFrame.new(0, 0, 0),
		mainColor,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	addEggPart(
		"EggRing",
		Vector3.new(0.32, 3.18, 3.18),
		CFrame.new(0, -0.1, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(255, 255, 255),
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	addEggPart(
		"SpotFront",
		Vector3.new(0.88, 0.88, 0.88),
		CFrame.new(-0.72, 0.65, 1.05),
		pal.Belly,
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	addEggPart(
		"SpotSide",
		Vector3.new(0.68, 0.68, 0.68),
		CFrame.new(0.86, -0.68, 0.98),
		pal.Belly,
		Enum.Material.Neon,
		Enum.PartType.Ball
	)

	-- Glowing crack seams revealed during escalating wobble!
	addEggPart(
		"Crack1",
		Vector3.new(1.85, 0.22, 0.26),
		CFrame.new(0, 0.28, 1.44) * CFrame.Angles(0, 0, math.rad(22)),
		Color3.fromRGB(255, 250, 210),
		Enum.Material.Neon,
		nil,
		true
	)
	addEggPart(
		"Crack2",
		Vector3.new(1.65, 0.22, 0.26),
		CFrame.new(0.28, -0.22, 1.46) * CFrame.Angles(0, 0, math.rad(-28)),
		Color3.fromRGB(255, 250, 210),
		Enum.Material.Neon,
		nil,
		true
	)
	addEggPart(
		"Crack3",
		Vector3.new(1.35, 0.20, 0.26),
		CFrame.new(-0.38, -0.58, 1.38) * CFrame.Angles(0, 0, math.rad(35)),
		Color3.fromRGB(255, 250, 210),
		Enum.Material.Neon,
		nil,
		true
	)
end

local function build3DPet(payload: EggHatchedPayload)
	if not worldModel then
		return
	end
	local pal = RARITY_PALETTE[payload.Rarity] or RARITY_PALETTE.Common
	local tierPrefix = detectTierPrefix(payload.PetName)

	local bodyColor = pal.Body
	local bodyMat = Enum.Material.SmoothPlastic
	if tierPrefix == "Golden" then
		bodyColor = Color3.fromRGB(255, 206, 52)
		bodyMat = Enum.Material.Metal
	elseif tierPrefix == "Silver" then
		bodyColor = Color3.fromRGB(214, 224, 238)
		bodyMat = Enum.Material.Metal
	elseif tierPrefix == "Diamond" then
		bodyColor = Color3.fromRGB(115, 235, 255)
		bodyMat = Enum.Material.Glass
	elseif tierPrefix == "Prismatic" then
		bodyColor = Color3.fromRGB(255, 110, 248)
		bodyMat = Enum.Material.Neon
	end

	local model = Instance.new("Model")
	model.Name = "HatchedPet3D"
	model.Parent = worldModel
	activePetModel = model

	-- Center model vertically around Y = 0 so it sits cleanly in ViewportFrame center
	local yShift = -1.65
	local function add(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		mat: Enum.Material?,
		shape: Enum.PartType?
	): Part
		local p = makeVpPart(model, name, size, color, mat, shape)
		local centeredOffset = CFrame.new(0, yShift, 0) * offset
		p.CFrame = centeredOffset
		table.insert(petSubParts, { Part = p, Offset = centeredOffset })
		table.insert(petSavedLooks, {
			Part = p,
			Color = color,
			Material = mat or Enum.Material.SmoothPlastic,
		})
		return p
	end

	add(
		"Body",
		Vector3.new(1.75, 1.55, 2.05),
		CFrame.new(0, 1.05, 0),
		bodyColor,
		bodyMat,
		Enum.PartType.Ball
	)
	add(
		"Belly",
		Vector3.new(1.2, 1.05, 1.4),
		CFrame.new(0, 0.95, -0.35),
		pal.Belly,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	add(
		"Tail",
		Vector3.new(0.72, 0.72, 0.72),
		CFrame.new(0, 0.92, 1.02),
		Color3.fromRGB(255, 255, 255),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	add("FootL", Vector3.new(0.55, 0.36, 0.82), CFrame.new(-0.55, 0.22, -0.2), pal.Belly)
	add("FootR", Vector3.new(0.55, 0.36, 0.82), CFrame.new(0.55, 0.22, -0.2), pal.Belly)

	add(
		"Head",
		Vector3.new(1.52, 1.42, 1.48),
		CFrame.new(0, 2.02, -0.58),
		bodyColor,
		bodyMat,
		Enum.PartType.Ball
	)
	add(
		"EyeL",
		Vector3.new(0.24, 0.30, 0.16),
		CFrame.new(-0.34, 2.12, -1.26),
		Color3.fromRGB(16, 20, 28),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	add(
		"EyeR",
		Vector3.new(0.24, 0.30, 0.16),
		CFrame.new(0.34, 2.12, -1.26),
		Color3.fromRGB(16, 20, 28),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	add(
		"CheekL",
		Vector3.new(0.28, 0.18, 0.14),
		CFrame.new(-0.54, 1.88, -1.14),
		Color3.fromRGB(255, 142, 175),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	add(
		"CheekR",
		Vector3.new(0.28, 0.18, 0.14),
		CFrame.new(0.54, 1.88, -1.14),
		Color3.fromRGB(255, 142, 175),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	add(
		"Nose",
		Vector3.new(0.22, 0.16, 0.16),
		CFrame.new(0, 1.94, -1.32),
		Color3.fromRGB(255, 120, 165),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)

	add(
		"EarL",
		Vector3.new(0.38, 1.45, 0.34),
		CFrame.new(-0.42, 3.15, -0.42) * CFrame.Angles(math.rad(-10), 0, math.rad(12)),
		bodyColor,
		bodyMat
	)
	add(
		"EarInnerL",
		Vector3.new(0.20, 1.05, 0.16),
		CFrame.new(-0.42, 3.15, -0.52) * CFrame.Angles(math.rad(-10), 0, math.rad(12)),
		pal.EarInner,
		Enum.Material.Neon
	)
	add(
		"EarR",
		Vector3.new(0.38, 1.45, 0.34),
		CFrame.new(0.42, 3.15, -0.42) * CFrame.Angles(math.rad(-10), 0, math.rad(-12)),
		bodyColor,
		bodyMat
	)
	add(
		"EarInnerR",
		Vector3.new(0.20, 1.05, 0.16),
		CFrame.new(0.42, 3.15, -0.52) * CFrame.Angles(math.rad(-10), 0, math.rad(-12)),
		pal.EarInner,
		Enum.Material.Neon
	)

	if payload.Rarity == "Epic" then
		add(
			"CyberVisor",
			Vector3.new(1.12, 0.32, 0.24),
			CFrame.new(0, 2.12, -1.24),
			Color3.fromRGB(0, 235, 255),
			Enum.Material.Neon
		)
	elseif payload.Rarity == "Legendary" or payload.Rarity == "Mythic" then
		add(
			"PatrikShades",
			Vector3.new(1.18, 0.34, 0.24),
			CFrame.new(0, 2.12, -1.24),
			Color3.fromRGB(20, 22, 30),
			Enum.Material.SmoothPlastic
		)
		add(
			"CrownBase",
			Vector3.new(0.95, 0.36, 0.95),
			CFrame.new(0, 2.86, -0.58),
			Color3.fromRGB(255, 212, 48),
			Enum.Material.Neon
		)
		if payload.Rarity == "Mythic" then
			add(
				"MythicHalo",
				Vector3.new(0.18, 1.9, 1.9),
				CFrame.new(0, 3.55, -0.58) * CFrame.Angles(0, 0, math.rad(90)),
				Color3.fromRGB(80, 255, 248),
				Enum.Material.Neon,
				Enum.PartType.Cylinder
			)
		end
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

local function triggerConfettiBurst(spread: number)
	if not confettiLayer then
		return
	end
	for i = 1, #confettiPieces do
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

local function closeOverlay()
	phase = "Idle"
	canDismiss = false
	activePayload = nil
	clearViewportModels()
	if screenGui then
		screenGui.Enabled = false
	end
end

local function revealFinalPetDetails(payload: EggHatchedPayload)
	local pal = RARITY_PALETTE[payload.Rarity] or RARITY_PALETTE.Common
	setPetSilhouetteMode(false)
	triggerFlash(Color3.fromRGB(255, 248, 200), 0.15, 0.45)
	triggerConfettiBurst(0.46)
	CameraEngine.TriggerShake(0.65, 0.25)

	if topBadge then
		topBadge.Visible = true
		topBadge.Text = if payload.IsNew
			then "NEW DISCOVERY!"
			else string.upper(payload.Rarity) .. " PET!"
		topBadge.BackgroundColor3 = if payload.IsNew
			then Color3.fromRGB(255, 204, 48)
			else pal.Accent
		topBadge.TextColor3 = Color3.fromRGB(16, 20, 30)
		popLabelScale(topBadgeScale, 0.4)
	end
	if nameLabel then
		nameLabel.Visible = true
		nameLabel.Text = string.upper(payload.PetName)
		nameLabel.TextColor3 = pal.Accent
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
	end
	if continueBtn then
		continueBtn.Visible = true
	end
	canDismiss = true
end

local function enterPetPopPhase(payload: EggHatchedPayload)
	if activeEggModel then
		activeEggModel:Destroy()
		activeEggModel = nil
	end
	table.clear(eggSubParts)
	table.clear(eggCrackParts)

	build3DPet(payload)
	triggerFlash(Color3.fromRGB(255, 255, 255), 0.08, 0.42)
	triggerConfettiBurst(0.42)
	CameraEngine.TriggerShake(0.95, 0.3)

	if payload.IsNew then
		-- NEW PET: Pop out as pitch-black mystery silhouette first!
		setPetSilhouetteMode(true)
		silhouetteRevealed = false
		phase = "SilhouetteHold"
		phaseStartedAt = os.clock()

		if topBadge then
			topBadge.Visible = true
			topBadge.Text = "NEW PET UNLOCKED!"
			topBadge.BackgroundColor3 = Color3.fromRGB(255, 204, 48)
			topBadge.TextColor3 = Color3.fromRGB(16, 20, 30)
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

local function startHatchSequence(payload: EggHatchedPayload)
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

	local pal = RARITY_PALETTE[payload.Rarity] or RARITY_PALETTE.Common
	for _, r in rayFrames do
		r.BackgroundColor3 = pal.Accent
	end
	if viewport then
		viewport.Ambient = STUDIO_AMBIENT
		viewport.LightColor = STUDIO_LIGHT
	end
	if topBadge then
		topBadge.Visible = true
		topBadge.Text = string.upper(payload.Rarity) .. " EGG"
		topBadge.BackgroundColor3 = pal.Accent
		topBadge.TextColor3 = Color3.fromRGB(16, 20, 30)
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
		local modal = lobbyGui:FindFirstChild("LobbyModal")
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

	-- Safety auto-close after showcase completes so player is never stuck
	local totalMaxTime = EGG_POP_DURATION
		+ EGG_WOBBLE_DURATION
		+ (if payload.IsNew then SILHOUETTE_HOLD_DURATION + SPIN_REVEAL_DURATION else 0)
		+ SHOWCASE_AUTO_CLOSE_SECONDS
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
	local payload = activePayload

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
		local t = math.clamp(elapsed / SILHOUETTE_HOLD_DURATION, 0, 1)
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
	bg.Size = UDim2.fromScale(1, 1)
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

	-- Radiant rotating sunburst rays behind the 3D egg/pet stage
	local rays = Instance.new("Frame")
	rays.Name = "SunburstRays"
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.47)
	rays.Size = UDim2.fromOffset(540, 540)
	rays.BackgroundTransparency = 1
	rays.ZIndex = 2
	rays.Parent = gui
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
	vp.Parent = gui
	viewport = vp

	local wm = Instance.new("WorldModel")
	wm.Parent = vp
	worldModel = wm

	local cam = Instance.new("Camera")
	cam.FieldOfView = 42
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 0.5, 8.2), Vector3.new(0, 0, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam
	vpCamera = cam

	-- Top Rarity / NEW PET Badge Pill
	local badge = Instance.new("TextLabel")
	badge.Name = "TopBadge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.new(0.5, 0, 0.5, -226)
	badge.Size = UDim2.fromOffset(250, 38)
	badge.BackgroundColor3 = Color3.fromRGB(255, 206, 52)
	badge.BorderSizePixel = 0
	badge.Font = Enum.Font.FredokaOne
	badge.Text = "NEW PET UNLOCKED!"
	badge.TextColor3 = Color3.fromRGB(16, 20, 30)
	badge.TextSize = 20
	badge.ZIndex = 6
	badge.Parent = gui
	addCorner(badge, 19)
	addStroke(badge, Color3.fromRGB(255, 255, 255), 2.2, 0.25)
	topBadge = badge

	local bScale = Instance.new("UIScale")
	bScale.Parent = badge
	topBadgeScale = bScale

	-- Giant Bold Pet Name Reveal Label
	local nLbl = Instance.new("TextLabel")
	nLbl.Name = "PetNameReveal"
	nLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	nLbl.Position = UDim2.new(0.5, 0, 0.5, 168)
	nLbl.Size = UDim2.fromOffset(540, 56)
	nLbl.BackgroundTransparency = 1
	nLbl.Font = Enum.Font.FredokaOne
	nLbl.Text = "???"
	nLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	nLbl.TextStrokeColor3 = Color3.fromRGB(10, 14, 24)
	nLbl.TextStrokeTransparency = 0
	nLbl.TextScaled = true
	nLbl.ZIndex = 6
	nLbl.Parent = gui
	nameLabel = nLbl

	local nScale = Instance.new("UIScale")
	nScale.Parent = nLbl
	nameScale = nScale

	-- Subtext (Rarity + $/s + Meadow status)
	local sLbl = Instance.new("TextLabel")
	sLbl.Name = "PetStatsSubtitle"
	sLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	sLbl.Position = UDim2.new(0.5, 0, 0.5, 210)
	sLbl.Size = UDim2.fromOffset(500, 28)
	sLbl.BackgroundTransparency = 1
	sLbl.Font = Enum.Font.GothamBlack
	sLbl.Text = ""
	sLbl.TextColor3 = Color3.fromRGB(210, 230, 255)
	sLbl.TextStrokeColor3 = Color3.fromRGB(10, 14, 24)
	sLbl.TextStrokeTransparency = 0.2
	sLbl.TextSize = 16
	sLbl.ZIndex = 6
	sLbl.Parent = gui
	subLabel = sLbl

	-- Sleek Continue Button
	local cBtn = Instance.new("TextButton")
	cBtn.Name = "ContinueButton"
	cBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	cBtn.Position = UDim2.new(0.5, 0, 0.5, 258)
	cBtn.Size = UDim2.fromOffset(204, 46)
	cBtn.BackgroundColor3 = Color3.fromRGB(48, 218, 118)
	cBtn.BorderSizePixel = 0
	cBtn.Font = Enum.Font.FredokaOne
	cBtn.Text = "AWESOME!"
	cBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	cBtn.TextStrokeColor3 = Color3.fromRGB(14, 26, 18)
	cBtn.TextStrokeTransparency = 0.35
	cBtn.TextSize = 22
	cBtn.Visible = false
	cBtn.ZIndex = 7
	cBtn.Parent = gui
	addCorner(cBtn, 14)
	addStroke(cBtn, Color3.fromRGB(170, 255, 205), 2.0, 0.3)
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
	flash.Size = UDim2.fromScale(1, 1)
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
			startHatchSequence({
				PetName = d.PetName,
				Rarity = d.Rarity :: EggRarity,
				CashPerSec = if typeof(d.CashPerSec) == "number" then d.CashPerSec else 1,
				IsNew = d.IsNew == true,
				AutoEquipped = d.AutoEquipped == true,
				SoldForOverflow = d.SoldForOverflow == true,
				SellValue = if typeof(d.SellValue) == "number" then d.SellValue else 0,
			})
		end))
	end

	janitor:Add(RunService.RenderStepped:Connect(onRenderStepped))
end

function EggHatchOverlayController.Cleanup()
	closeOverlay()
	janitor:Cleanup()
	table.clear(rayFrames)
	table.clear(confettiPieces)
	screenGui = nil
end

return table.freeze(EggHatchOverlayController)
