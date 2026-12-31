--!strict
-- Shared 3D Pet Visual Builder (M10-26)
-- Builds stylized 3D Bunny/Patrik pet models with rich theme-accurate accessories for ALL 9 rarities
-- and 64 unique pets (Christmas Santa hats/antlers/top-hats, Brainrot pixel MLG shades/glitch cubes/
-- shark fins/bomber wings, YouTuber/Streamer RGB gaming headsets/ring-lights/Play Buttons/chonky CaseHop,
-- Cosmic Saturn rings & galaxy haloes, plus Extraction Tier finishes: Silver/Golden/Diamond/Prismatic).
-- M16-01: the 60 deep-space pets are Sculta/Blender meshes (see SpaceModels); until those are uploaded
-- they fall back to the bunny below in the pet's own colours.
-- Shared by BOTH PlotPetMeadowController (60 FPS roaming meadow pets) AND EggHatchOverlayController!

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EggConfig = require(Shared:WaitForChild("Config"):WaitForChild("EggConfig") :: ModuleScript)
local SpaceEggConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("SpaceEggConfig") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local DropInModels = require(script.Parent:WaitForChild("DropInModels"))
local HatchModels = require(script.Parent:WaitForChild("HatchModels"))
local SpaceModels = require(script.Parent:WaitForChild("SpaceModels") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity

export type PetSubPart = {
	Part: BasePart,
	Offset: CFrame,
	EarSide: number?,
}

export type SavedPartLook = {
	Part: BasePart,
	Color: Color3,
	Material: Enum.Material,
}

-- What HatchPetIdle needs to move the parts of an M18 pet; Parts has one entry per mesh of Def
export type HatchRig = {
	Def: HatchModels.ModelDef,
	BaseName: string,
	Rarity: string,
	Root: CFrame,
	Scale: number,
	Parts: { PetSubPart },
}

export type BuiltPetModel = {
	Model: Model,
	Body: BasePart,
	Head: BasePart,
	Parts: { PetSubPart },
	SavedLooks: { SavedPartLook },
	AccentColor: Color3,
	TierColor: Color3?,
	Scale: number,
	IsCosmicPrismatic: boolean?,
	PrismaticParts: { BasePart }?,
	Hatch: HatchRig?,
	-- Of a model whose height is not that of the bunny
	Height: number?,
}

-- [DEV 3] Aura pieces orbit the pet: CFrame = root * Angles(0, clock * SpinSpeed, 0) * Offset
export type AuraSubPart = {
	Part: Part,
	Offset: CFrame,
	SpinSpeed: number,
}

type RarityPalette = {
	Body: Color3,
	Belly: Color3,
	EarInner: Color3,
	Accent: Color3,
	Scale: number,
}

local RARITY_PALETTE: { [EggRarity]: RarityPalette } = {
	Common = {
		Body = Color3.fromRGB(232, 246, 255),
		Belly = Color3.fromRGB(255, 255, 255),
		EarInner = Color3.fromRGB(115, 224, 255),
		Accent = Color3.fromRGB(115, 224, 255),
		Scale = 1.0,
	},
	Rare = {
		Body = Color3.fromRGB(98, 232, 148),
		Belly = Color3.fromRGB(228, 255, 236),
		EarInner = Color3.fromRGB(55, 255, 165),
		Accent = Color3.fromRGB(72, 242, 146),
		Scale = 1.06,
	},
	Festive = {
		Body = Color3.fromRGB(232, 46, 58),
		Belly = Color3.fromRGB(250, 252, 255),
		EarInner = Color3.fromRGB(64, 238, 108),
		Accent = Color3.fromRGB(255, 82, 92),
		Scale = 1.12,
	},
	Epic = {
		Body = Color3.fromRGB(158, 92, 255),
		Belly = Color3.fromRGB(232, 214, 255),
		EarInner = Color3.fromRGB(75, 235, 255),
		Accent = Color3.fromRGB(196, 108, 255),
		Scale = 1.15,
	},
	Brainrot = {
		Body = Color3.fromRGB(134, 246, 56),
		Belly = Color3.fromRGB(238, 255, 212),
		EarInner = Color3.fromRGB(255, 58, 216),
		Accent = Color3.fromRGB(132, 255, 58),
		Scale = 1.20,
	},
	Legendary = {
		Body = Color3.fromRGB(255, 198, 52),
		Belly = Color3.fromRGB(255, 244, 198),
		EarInner = Color3.fromRGB(255, 130, 35),
		Accent = Color3.fromRGB(255, 212, 62),
		Scale = 1.24,
	},
	Creator = {
		Body = Color3.fromRGB(242, 52, 68),
		Belly = Color3.fromRGB(248, 250, 255),
		EarInner = Color3.fromRGB(58, 234, 255),
		Accent = Color3.fromRGB(255, 62, 78),
		Scale = 1.28,
	},
	Mythic = {
		Body = Color3.fromRGB(242, 78, 238),
		Belly = Color3.fromRGB(255, 224, 255),
		EarInner = Color3.fromRGB(80, 255, 245),
		Accent = Color3.fromRGB(255, 88, 245),
		Scale = 1.34,
	},
	Cosmic = {
		Body = Color3.fromRGB(34, 26, 86),
		Belly = Color3.fromRGB(142, 118, 255),
		EarInner = Color3.fromRGB(82, 242, 255),
		Accent = Color3.fromRGB(98, 224, 255),
		Scale = 1.42,
	},
}
for _, area in SpaceEggConfig.Areas do
	RARITY_PALETTE[area.Rarity :: EggRarity] = {
		Body = area.Color,
		Belly = area.Color:Lerp(Color3.new(1, 1, 1), 0.72),
		EarInner = area.Color:Lerp(Color3.new(1, 1, 1), 0.4),
		Accent = area.Color,
		Scale = area.PetScale,
	}
end

local function makePart(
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
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local HUGE_SCALE = 3.5
local MAX_WEIGHT_SCALE = 2.4
local MAX_SCALED_WEIGHT_KG = 100

type TierLook = { Prefix: string, Tier: string, Color: Color3 }

local TIER_LOOKS: { TierLook } = table.freeze({
	{ Prefix = "Cosmic ", Tier = "CosmicPrismatic", Color = Color3.fromRGB(72, 245, 255) },
	{ Prefix = "Dark Matter ", Tier = "DarkMatter", Color = Color3.fromRGB(142, 62, 255) },
	{ Prefix = "Prismatic ", Tier = "Prismatic", Color = Color3.fromRGB(255, 95, 248) },
	{ Prefix = "Rainbow ", Tier = "Prismatic", Color = Color3.fromRGB(255, 95, 248) },
	{ Prefix = "Diamond ", Tier = "Diamond", Color = Color3.fromRGB(115, 235, 255) },
	{ Prefix = "Golden ", Tier = "Golden", Color = Color3.fromRGB(255, 215, 65) },
	{ Prefix = "Silver ", Tier = "Silver", Color = Color3.fromRGB(215, 228, 245) },
})

-- Only words in front of the pet's own name count, so "Prismatic Hare" is a normal pet
local function detectTierPrefix(rawName: string): (string?, Color3?, string)
	local baseName = EggConfig.GetBasePetName(rawName)
	local prefix = string.sub(rawName, 1, #rawName - #baseName)
	prefix = string.gsub(prefix, "^[Hh][Uu][Gg][Ee] ", "") -- "HUGE " (heist) or "Huge " (exclusive)
	for _, look in TIER_LOOKS do
		if string.sub(prefix, 1, #look.Prefix) == look.Prefix then
			return look.Tier, look.Color, baseName
		end
	end
	return nil, nil, baseName
end

-- The names a pet's model may go by. The full saved name comes first: "Huge" belongs to the name of
-- some exclusive pets, and an evolution puts its own word behind it ("Huge Dark Matter Cyber Patrik").
local function getModelNames(petName: string): { string }
	local fullName = EggConfig.GetCurrentPetName(petName)
	local baseName = EggConfig.GetBasePetName(fullName)
	local hugePrefix = string.match(fullName, "^Huge ") or ""
	return { fullName, hugePrefix .. baseName, baseName }
end

-- The M18 model of a pet and the name it goes by
local function findHatchModel(petName: string, rarity: string): (HatchModels.ModelDef?, string)
	local names = getModelNames(petName)
	for _, name in names do
		local def = HatchModels.FindPet(name, rarity)
		if def then
			return def, name
		end
	end
	return nil, names[#names]
end

-- A file that somebody put into Assets/PetModels
local function findDropIn(petName: string): Instance?
	for _, name in getModelNames(petName) do
		local found = DropInModels.Find("PetModels", name)
		if found then
			return found
		end
	end
	return nil
end

local function hasWord(text: string, word: string): boolean
	return string.find(string.lower(text), string.lower(word), 1, true) ~= nil
end

-- Extraction finishes for the mesh pets' skin (the bunny has the same four below)
local TIER_FINISHES: { [string]: { Color: Color3, Material: Enum.Material } } = {
	Golden = { Color = Color3.fromRGB(255, 206, 52), Material = Enum.Material.Metal },
	Silver = { Color = Color3.fromRGB(214, 224, 238), Material = Enum.Material.Metal },
	Diamond = { Color = Color3.fromRGB(115, 235, 255), Material = Enum.Material.Glass },
	Prismatic = { Color = Color3.fromRGB(255, 110, 248), Material = Enum.Material.Neon },
	DarkMatter = { Color = Color3.fromRGB(24, 10, 44), Material = Enum.Material.Neon },
	CosmicPrismatic = { Color = Color3.fromRGB(72, 245, 255), Material = Enum.Material.Neon },
}
-- PlotPetMeadowController hangs the name tag this far (times scale) above "Head"
local TAG_ABOVE_HEAD = 2.65
local TAG_ABOVE_MODEL = 0.8
-- An M18 pet of scale 1 fits in here, about as big as the bunny with its ears
local HATCH_PET_HEIGHT = 3.7
local HATCH_PET_WIDTH = 4.4
local DROP_IN_PET = Vector3.new(HATCH_PET_WIDTH, HATCH_PET_HEIGHT, HATCH_PET_WIDTH)
local PREVIEW_MAX_SIZE = Vector3.new(5.4, 4.1, 5.4)

local PetVisualBuilder = {}

-- [M15 DEV 3] Zero-Highlight DarkMatter (10x), CosmicPrismatic (20x) & Lv 99 Ascended Crown VFX.
-- All extra geometry is anchored, non-colliding, and registered in built.Parts for single BulkMoveTo.
local function applyEvolutionAndCrownVFX(
	built: BuiltPetModel,
	evolutionTier: string?,
	level: number?
)
	local s = built.Scale
	local model = built.Model
	local body = built.Body

	-- Find Head offset inside built.Parts so Lv 99 Crown aligns cleanly on both bunny & space-mesh pets
	local headOffset = CFrame.new(0, 2.35 * s, -0.55 * s)
	for _, sub in built.Parts do
		if sub.Part == built.Head then
			headOffset = sub.Offset
			break
		end
	end

	local function attachSubPart(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		mat: Enum.Material,
		shape: Enum.PartType?
	): Part
		local p = makePart(model, name, size, color, mat, shape)
		p.CFrame = offset
		table.insert(built.Parts, { Part = p, Offset = offset })
		table.insert(built.SavedLooks, { Part = p, Color = color, Material = mat })
		return p
	end

	if evolutionTier == "DarkMatter" then
		local dmColor = Color3.fromRGB(24, 10, 44)
		body.Color = dmColor
		body.Material = Enum.Material.Neon
		built.TierColor = Color3.fromRGB(142, 62, 255)
		for _, look in built.SavedLooks do
			if look.Part == body then
				look.Color = dmColor
				look.Material = Enum.Material.Neon
				break
			end
		end

		local pe = Instance.new("ParticleEmitter")
		pe.Name = "DarkMatterPlasma"
		pe.Color = ColorSequence.new(Color3.fromRGB(122, 36, 224), Color3.fromRGB(16, 4, 30))
		pe.Size = NumberSequence.new(0.34 * s, 0)
		pe.Lifetime = NumberRange.new(0.55, 0.95)
		pe.Rate = 12
		pe.Speed = NumberRange.new(1.2, 2.8)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.LightEmission = 0.65
		pe.Parent = body

		local light = Instance.new("PointLight")
		light.Name = "DarkMatterGlow"
		light.Color = Color3.fromRGB(128, 44, 238)
		light.Range = math.min(12, 6.5 * s)
		light.Brightness = 1.25
		light.Shadows = false
		light.Parent = body
	elseif evolutionTier == "CosmicPrismatic" then
		body.Material = Enum.Material.Neon
		built.TierColor = Color3.fromRGB(72, 245, 255)
		built.IsCosmicPrismatic = true
		local prismaticParts: { BasePart } = { body }

		local pe = Instance.new("ParticleEmitter")
		pe.Name = "CosmicPrismaticShards"
		pe.Color = ColorSequence.new(Color3.fromRGB(255, 224, 72), Color3.fromRGB(68, 240, 255))
		pe.Size = NumberSequence.new(0.38 * s, 0)
		pe.Lifetime = NumberRange.new(0.55, 1.05)
		pe.Rate = 16
		pe.Speed = NumberRange.new(1.6, 3.4)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.LightEmission = 0.95
		pe.Parent = body

		-- Flanking gold-cyan floating prism diamonds (zero Highlight!)
		local bodyPos = Vector3.new(0, 1.45 * s, 0)
		for _, sub in built.Parts do
			if sub.Part == body then
				bodyPos = sub.Offset.Position
				break
			end
		end
		for _, side in { -1, 1 } do
			local shard = attachSubPart(
				if side < 0 then "CosmicShardL" else "CosmicShardR",
				Vector3.new(0.32, 0.56, 0.32) * s,
				CFrame.new(bodyPos + Vector3.new(side * 1.55 * s, 0.75 * s, 0))
					* CFrame.Angles(math.rad(35), math.rad(45), math.rad(side * 22)),
				if side < 0 then Color3.fromRGB(255, 224, 72) else Color3.fromRGB(68, 240, 255),
				Enum.Material.Neon,
				Enum.PartType.Block
			)
			table.insert(prismaticParts, shard)
		end

		built.PrismaticParts = prismaticParts
	end

	-- Lv 99 Ascended Golden 3D Crown (zero raw Highlights!)
	if typeof(level) == "number" and level >= 99 then
		-- M18 pets can have horns or tall ears, so their crown floats just above them
		local hatch = built.Hatch
		local crownBaseY = if hatch
			then hatch.Def.Size.Y * hatch.Scale + 0.22 * s - (headOffset.Y - hatch.Root.Y)
			elseif built.Height then 0.22 * s + (TAG_ABOVE_HEAD - TAG_ABOVE_MODEL) * s
			else 1.02 * s
		local goldCol = Color3.fromRGB(255, 214, 48)
		local gemCol = Color3.fromRGB(72, 245, 255)
		local crownOrigin = CFrame.new(headOffset.Position + Vector3.new(0, crownBaseY, 0))

		attachSubPart(
			"Lv99CrownBand",
			Vector3.new(0.28 * s, 0.96 * s, 0.96 * s),
			crownOrigin * CFrame.Angles(0, 0, math.rad(90)),
			goldCol,
			Enum.Material.Neon,
			Enum.PartType.Cylinder
		)
		for idx = 0, 2 do
			local ang = idx * (math.pi * 2 / 3)
			local spOffset = crownOrigin
				* CFrame.new(math.cos(ang) * 0.34 * s, 0.24 * s, math.sin(ang) * 0.34 * s)
			attachSubPart(
				"Lv99CrownSpike_" .. tostring(idx + 1),
				Vector3.new(0.18 * s, 0.36 * s, 0.18 * s),
				spOffset,
				goldCol,
				Enum.Material.Neon,
				Enum.PartType.Block
			)
		end
		attachSubPart(
			"Lv99CrownGem",
			Vector3.one * (0.26 * s),
			crownOrigin * CFrame.new(0, 0.22 * s, -0.46 * s),
			gemCol,
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
	end
end

function PetVisualBuilder.StepPrismaticColor(parts: { BasePart }?, now: number, phase: number)
	if not parts then
		return
	end
	for i = 1, #parts do
		local p = parts[i]
		if p.Parent then
			local hue = (now * 0.38 + phase + (i - 1) * 0.22) % 1
			p.Color = Color3.fromHSV(hue, 0.78, 1.0)
		end
	end
end

local function buildSpacePet(
	model: Model,
	pet: SpaceEggConfig.SpacePetDef,
	palette: RarityPalette,
	tierPrefix: string?,
	tierColor: Color3?,
	s: number,
	yShift: number
): BuiltPetModel?
	local slots = SpaceModels.Copy(pet.Model, s, pet.Colors)
	if not slots then
		return nil
	end
	local skinSlot = SpaceModels.GetSkinSlot(pet.Model)
	local finish = if tierPrefix then TIER_FINISHES[tierPrefix] else nil
	local lift = CFrame.new(0, yShift, 0)
	local parts: { PetSubPart } = {}
	local savedLooks: { SavedPartLook } = {}
	local body: BasePart? = nil
	for _, slot in slots do
		local part = slot.Part
		if slot.Slot == skinSlot then
			body = part
			if finish then
				part.Color = finish.Color
				part.Material = finish.Material
			elseif pet.Material then
				part.Material = pet.Material
			end
		end
		local offset = lift * slot.Offset
		part.CFrame = offset
		part.Parent = model
		table.insert(parts, { Part = part, Offset = offset })
		table.insert(savedLooks, { Part = part, Color = part.Color, Material = part.Material })
	end

	local height = SpaceModels.GetSize(pet.Model).Y
	local head = makePart(
		model,
		"Head",
		Vector3.one * 0.2,
		palette.Accent,
		Enum.Material.SmoothPlastic,
		nil,
		1
	)
	local headOffset = lift * CFrame.new(0, (height + TAG_ABOVE_MODEL - TAG_ABOVE_HEAD) * s, 0)
	head.CFrame = headOffset
	table.insert(parts, { Part = head, Offset = headOffset })
	model.PrimaryPart = body
	return {
		Model = model,
		Body = body or head,
		Head = head,
		Parts = parts,
		SavedLooks = savedLooks,
		AccentColor = palette.Accent,
		TierColor = tierColor,
		Scale = s,
	}
end

-- A finish recolours the coat of an M18 pet; its face, clothes, glow and glass keep their own colours
local function buildHatchPet(
	model: Model,
	def: HatchModels.ModelDef,
	baseName: string,
	rarity: string,
	palette: RarityPalette,
	tierPrefix: string?,
	tierColor: Color3?,
	s: number,
	yShift: number
): BuiltPetModel?
	local fit = s
		* math.min(
			HATCH_PET_HEIGHT / def.Size.Y,
			HATCH_PET_WIDTH / math.max(def.Size.X, def.Size.Z)
		)
	local root = CFrame.new(0, yShift, 0)
	local finish = if tierPrefix then TIER_FINISHES[tierPrefix] else nil
	local parts: { PetSubPart } = {}
	local rigParts: { PetSubPart } = {}
	local savedLooks: { SavedPartLook } = {}
	local body: BasePart? = nil
	local bodyVolume = 0
	for _, mesh in def.Meshes do
		local part = HatchModels.CloneMesh(mesh)
		if not part then
			return nil
		end
		part.Size = mesh.Size * fit
		part.CastShadow = false
		if mesh.Coat and finish then
			part.Color = finish.Color
			part.Material = finish.Material
		end
		if mesh.Kind == "skin" then
			local volume = mesh.Size.X * mesh.Size.Y * mesh.Size.Z
			if volume > bodyVolume then
				body = part
				bodyVolume = volume
			end
		end
		local sub: PetSubPart = { Part = part, Offset = root * CFrame.new(mesh.Offset * fit) }
		part.CFrame = sub.Offset
		part.Parent = model
		table.insert(parts, sub)
		table.insert(rigParts, sub)
		table.insert(savedLooks, { Part = part, Color = part.Color, Material = part.Material })
	end

	local head = makePart(
		model,
		"Head",
		Vector3.one * 0.2,
		palette.Accent,
		Enum.Material.SmoothPlastic,
		nil,
		1
	)
	local headOffset = root
		* CFrame.new(0, def.Size.Y * fit + (TAG_ABOVE_MODEL - TAG_ABOVE_HEAD) * s, 0)
	head.CFrame = headOffset
	table.insert(parts, { Part = head, Offset = headOffset })
	model.PrimaryPart = body or head
	return {
		Model = model,
		Body = body or head,
		Head = head,
		Parts = parts,
		SavedLooks = savedLooks,
		AccentColor = palette.Accent,
		TierColor = tierColor,
		Scale = s,
		Hatch = {
			Def = def,
			BaseName = baseName,
			Rarity = rarity,
			Root = root,
			Scale = fit,
			Parts = rigParts,
		},
	}
end

local function volumeOf(part: BasePart): number
	return part.Size.X * part.Size.Y * part.Size.Z
end

-- A finish recolours the parts with the attribute Coat; without any it takes the biggest part and all in its colour
local function buildDropInPet(
	model: Model,
	copy: DropInModels.Copy,
	palette: RarityPalette,
	tierPrefix: string?,
	tierColor: Color3?,
	s: number,
	yShift: number
): BuiltPetModel
	local root = CFrame.new(0, yShift, 0)
	local finish = if tierPrefix then TIER_FINISHES[tierPrefix] else nil
	local biggest: DropInModels.Piece? = nil
	local hasCoat = false
	for _, piece in copy.Pieces do
		hasCoat = hasCoat or piece.Part:GetAttribute("Coat") == true
		if piece.IsSeen and (not biggest or volumeOf(piece.Part) > volumeOf(biggest.Part)) then
			biggest = piece
		end
	end
	local coatColor = if biggest then biggest.Part.Color else nil
	local parts: { PetSubPart } = {}
	local savedLooks: { SavedPartLook } = {}
	local body: BasePart? = nil
	for _, piece in copy.Pieces do
		local part = piece.Part
		local isCoat = if hasCoat
			then part:GetAttribute("Coat") == true
			else part.Color == coatColor and part.Material ~= Enum.Material.Neon and piece.IsSeen
		if finish and isCoat then
			part = DropInModels.Paint(part, finish.Color, finish.Material)
		end
		if piece == biggest then
			body = part
		end
		local offset = root * piece.Offset
		part.CFrame = offset
		part.Parent = model
		table.insert(parts, {
			Part = part,
			Offset = offset,
			EarSide = if string.find(part.Name, "^[Ee]ar")
				then (if piece.Offset.X < 0 then -1 else 1)
				else nil,
		})
		table.insert(savedLooks, { Part = part, Color = part.Color, Material = part.Material })
	end
	local head = makePart(
		model,
		"TagHolder",
		Vector3.one * 0.2,
		palette.Accent,
		Enum.Material.SmoothPlastic,
		nil,
		1
	)
	local headOffset = root * CFrame.new(0, copy.Size.Y + (TAG_ABOVE_MODEL - TAG_ABOVE_HEAD) * s, 0)
	head.CFrame = headOffset
	table.insert(parts, { Part = head, Offset = headOffset })
	model.PrimaryPart = body or head
	return {
		Model = model,
		Body = body or head,
		Head = head,
		Parts = parts,
		SavedLooks = savedLooks,
		AccentColor = palette.Accent,
		TierColor = tierColor,
		Scale = s,
	}
end

-- Largest scale (up to 1) at which the pet still fits the hatch screen
function PetVisualBuilder.GetPreviewScale(petName: string): number
	if findDropIn(petName) then
		return 1
	end
	local _, _, baseName = detectTierPrefix(petName)
	local pet = SpaceEggConfig.GetPet(baseName)
	if not pet or not SpaceModels.IsReady(pet.Model) then
		return 1
	end
	local size = SpaceModels.GetSize(pet.Model)
	return math.min(
		1,
		PREVIEW_MAX_SIZE.X / size.X,
		PREVIEW_MAX_SIZE.Y / size.Y,
		PREVIEW_MAX_SIZE.Z / size.Z
	)
end

function PetVisualBuilder.GetRarityPalette(rarity: EggRarity): RarityPalette
	return RARITY_PALETTE[rarity] or RARITY_PALETTE.Common
end

-- [DEV 3] 1 kg = 1.0x up to 100 kg = 2.4x. Pets saved before weights existed stay at 1.0x.
function PetVisualBuilder.GetWeightScale(weightKg: number?): number
	local kg = math.clamp(weightKg or 1, 1, MAX_SCALED_WEIGHT_KG)
	return 1 + (MAX_WEIGHT_SCALE - 1) * (kg - 1) / (MAX_SCALED_WEIGHT_KG - 1)
end

function PetVisualBuilder.GetPetScale(
	rarity: EggRarity,
	weightKg: number?,
	isHuge: boolean?
): number
	if isHuge then
		return HUGE_SCALE
	end
	return PetVisualBuilder.GetRarityPalette(rarity).Scale
		* PetVisualBuilder.GetWeightScale(weightKg)
end

function PetVisualBuilder.Build(
	parent: Instance,
	petName: string,
	rarity: EggRarity,
	options: {
		ModelName: string?,
		ScaleOverride: number?,
		YShift: number?,
		WeightKg: number?,
		IsHuge: boolean?,
		EvolutionTier: string?,
		Level: number?,
	}?
): BuiltPetModel
	local opts = options or ({} :: any)
	local pal = RARITY_PALETTE[rarity] or RARITY_PALETTE.Common
	local tierPrefix, tierColor, baseName = detectTierPrefix(petName)
	local effectiveEvolution: string? = opts.EvolutionTier
	if not effectiveEvolution then
		if tierPrefix == "DarkMatter" or tierPrefix == "CosmicPrismatic" then
			effectiveEvolution = tierPrefix
		end
	elseif effectiveEvolution == "DarkMatter" or effectiveEvolution == "CosmicPrismatic" then
		tierPrefix = effectiveEvolution
		tierColor = if effectiveEvolution == "CosmicPrismatic"
			then Color3.fromRGB(72, 245, 255)
			else Color3.fromRGB(142, 62, 255)
	end
	-- Every offset below is measured from the ground (y = 0), so scaling never sinks a pet
	local s = opts.ScaleOverride or PetVisualBuilder.GetPetScale(rarity, opts.WeightKg, opts.IsHuge)
	local yShift = opts.YShift or 0

	local bodyColor = pal.Body
	local bellyColor = pal.Belly
	local earInner = pal.EarInner
	local bodyMat = Enum.Material.SmoothPlastic
	local chonkX = 1.0

	-- Per-pet iconic color & silhouette overrides!
	if hasWord(baseName, "Rudolph") then
		bodyColor = Color3.fromRGB(154, 98, 56)
		bellyColor = Color3.fromRGB(224, 186, 146)
	elseif hasWord(baseName, "Frosty") or hasWord(baseName, "Polar") then
		bodyColor = Color3.fromRGB(242, 248, 255)
		bellyColor = Color3.fromRGB(215, 238, 255)
	elseif hasWord(baseName, "Gingerbread") then
		bodyColor = Color3.fromRGB(178, 108, 52)
		bellyColor = Color3.fromRGB(248, 246, 240)
	elseif hasWord(baseName, "Grinch") or hasWord(baseName, "Elf") then
		bodyColor = Color3.fromRGB(78, 208, 68)
		bellyColor = Color3.fromRGB(235, 52, 62)
	elseif hasWord(baseName, "Tralalero") then
		bodyColor = Color3.fromRGB(78, 168, 244)
		bellyColor = Color3.fromRGB(242, 250, 255)
	elseif hasWord(baseName, "Bombardiro") then
		bodyColor = Color3.fromRGB(88, 128, 76)
		bellyColor = Color3.fromRGB(184, 198, 162)
	elseif hasWord(baseName, "Tung Tung") then
		bodyColor = Color3.fromRGB(192, 134, 82)
		bellyColor = Color3.fromRGB(228, 186, 134)
	elseif hasWord(baseName, "Grimace") then
		bodyColor = Color3.fromRGB(142, 58, 218)
		bellyColor = Color3.fromRGB(224, 188, 255)
	elseif hasWord(baseName, "Cappuccino") then
		bodyColor = Color3.fromRGB(142, 92, 62)
		bellyColor = Color3.fromRGB(246, 232, 212)
	elseif hasWord(baseName, "Ballerina") then
		bodyColor = Color3.fromRGB(255, 164, 214)
		bellyColor = Color3.fromRGB(255, 242, 250)
	elseif hasWord(baseName, "CaseHop") then
		bodyColor = Color3.fromRGB(54, 118, 218)
		bellyColor = Color3.fromRGB(236, 142, 62)
		chonkX = 1.52 -- Legendary extra-chonky CaseHop silhouette!
	elseif hasWord(baseName, "MrFeast") then
		bodyColor = Color3.fromRGB(48, 214, 255)
		bellyColor = Color3.fromRGB(255, 78, 178)
	elseif hasWord(baseName, "IShowHop") then
		bodyColor = Color3.fromRGB(224, 34, 42)
		bellyColor = Color3.fromRGB(28, 30, 38)
	elseif hasWord(baseName, "Kai") then
		bodyColor = Color3.fromRGB(142, 62, 244)
		bellyColor = Color3.fromRGB(255, 214, 58)
	elseif hasWord(baseName, "Flamingo") then
		bodyColor = Color3.fromRGB(255, 108, 186)
		bellyColor = Color3.fromRGB(255, 206, 232)
	elseif hasWord(baseName, "Kreek") then
		bodyColor = Color3.fromRGB(218, 42, 48)
		bellyColor = Color3.fromRGB(36, 38, 46)
	elseif hasWord(baseName, "Sketch") then
		bodyColor = Color3.fromRGB(48, 122, 248)
		bellyColor = Color3.fromRGB(246, 248, 255)
	elseif hasWord(baseName, "Pizza") then
		bodyColor = Color3.fromRGB(248, 198, 68)
		bellyColor = Color3.fromRGB(232, 62, 48)
	elseif hasWord(baseName, "Taco") then
		bodyColor = Color3.fromRGB(242, 186, 62)
		bellyColor = Color3.fromRGB(88, 212, 74)
	elseif hasWord(baseName, "Boba") then
		bodyColor = Color3.fromRGB(226, 186, 146)
		bellyColor = Color3.fromRGB(48, 34, 28)
	elseif hasWord(baseName, "Black Hole") then
		bodyColor = Color3.fromRGB(14, 12, 22)
		bellyColor = Color3.fromRGB(255, 136, 48)
	elseif hasWord(baseName, "Neon Phonk") then
		bodyColor = Color3.fromRGB(150, 44, 255)
		bellyColor = Color3.fromRGB(38, 255, 236)
	elseif hasWord(baseName, "Kapustochka Knight") then
		bodyColor = Color3.fromRGB(84, 176, 74)
		bellyColor = Color3.fromRGB(206, 214, 226)
	elseif hasWord(baseName, "Deadpan") then
		bodyColor = Color3.fromRGB(148, 104, 70)
		bellyColor = Color3.fromRGB(236, 214, 184)
	elseif hasWord(baseName, "Void Cabbage") then
		bodyColor = Color3.fromRGB(46, 18, 62)
		bellyColor = Color3.fromRGB(96, 226, 108)
	elseif hasWord(baseName, "Kapustochka Emperor") then
		bodyColor = Color3.fromRGB(96, 214, 84)
		bellyColor = Color3.fromRGB(255, 214, 72)
	elseif hasWord(baseName, "Golden Patrik") then
		bodyColor = Color3.fromRGB(255, 206, 52)
		bellyColor = Color3.fromRGB(255, 244, 196)
		bodyMat = Enum.Material.Metal
	elseif hasWord(baseName, "Phonk Sovereign") then
		bodyColor = Color3.fromRGB(104, 30, 214)
		bellyColor = Color3.fromRGB(255, 62, 196)
	elseif hasWord(baseName, "Void Bunny") then
		bodyColor = Color3.fromRGB(24, 14, 44)
		bellyColor = Color3.fromRGB(255, 64, 212)
	elseif hasWord(baseName, "Cyber Patrik") then
		bodyColor = Color3.fromRGB(34, 40, 58)
		bellyColor = Color3.fromRGB(0, 235, 255)
		earInner = Color3.fromRGB(255, 62, 196)
	elseif hasWord(baseName, "Courier") then
		bodyColor = Color3.fromRGB(196, 148, 92)
		bellyColor = Color3.fromRGB(64, 126, 226)
	elseif hasWord(baseName, "Lockpick") then
		bodyColor = Color3.fromRGB(58, 62, 74)
		bellyColor = Color3.fromRGB(255, 206, 62)
	elseif hasWord(baseName, "Getaway") then
		bodyColor = Color3.fromRGB(150, 98, 60)
		bellyColor = Color3.fromRGB(236, 60, 60)
	end

	local hatchDef, hatchName = findHatchModel(petName, rarity)
	if hatchDef then
		local hatchModel = Instance.new("Model")
		hatchModel.Name = opts.ModelName or ("PetModel_" .. baseName)
		hatchModel.Parent = parent
		local hatchPet = buildHatchPet(
			hatchModel,
			hatchDef,
			hatchName,
			rarity,
			pal,
			tierPrefix,
			tierColor,
			s,
			yShift
		)
		if hatchPet then
			applyEvolutionAndCrownVFX(hatchPet, effectiveEvolution, opts.Level)
			return hatchPet
		end
		hatchModel:Destroy()
	end

	local dropIn = findDropIn(petName)
	local dropInCopy = if dropIn then DropInModels.Copy(dropIn, DROP_IN_PET, s) else nil
	if dropInCopy then
		local dropInModel = Instance.new("Model")
		dropInModel.Name = opts.ModelName or ("PetModel_" .. baseName)
		dropInModel.Parent = parent
		local dropInPet =
			buildDropInPet(dropInModel, dropInCopy, pal, tierPrefix, tierColor, s, yShift)
		dropInPet.Height = dropInCopy.Size.Y
		applyEvolutionAndCrownVFX(dropInPet, effectiveEvolution, opts.Level)
		return dropInPet
	end

	local spacePet = SpaceEggConfig.GetPet(baseName)
	if spacePet then
		local colors = spacePet.Colors or {} :: SpaceEggConfig.SlotColors
		local skinSlot = SpaceModels.GetSkinSlot(spacePet.Model)
		bodyColor = colors[skinSlot] or SpaceModels.GetColor(spacePet.Model, skinSlot) or bodyColor
		bellyColor = colors.belly or SpaceModels.GetColor(spacePet.Model, "belly") or bellyColor
		earInner = colors.accent or SpaceModels.GetColor(spacePet.Model, "accent") or earInner
	end

	-- Extraction Tier metallic/prismatic finish overrides base material!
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
	model.Name = opts.ModelName or ("PetModel_" .. baseName)
	model.Parent = parent

	local meshPet = if spacePet
		then buildSpacePet(model, spacePet, pal, tierPrefix, tierColor, s, yShift)
		else nil
	if meshPet then
		applyEvolutionAndCrownVFX(meshPet, effectiveEvolution, opts.Level)
		return meshPet
	end

	local parts: { PetSubPart } = {}
	local savedLooks: { SavedPartLook } = {}

	local function add(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		mat: Enum.Material?,
		shape: Enum.PartType?,
		earSide: number?
	): Part
		local p = makePart(model, name, size * s, color, mat, shape)
		local scaledOffset = CFrame.new(0, yShift, 0)
			* (CFrame.new(offset.Position * s) * (offset - offset.Position))
		p.CFrame = scaledOffset
		table.insert(parts, {
			Part = p,
			Offset = scaledOffset,
			EarSide = earSide,
		})
		table.insert(savedLooks, {
			Part = p :: BasePart,
			Color = color,
			Material = mat or Enum.Material.SmoothPlastic,
		})
		return p
	end

	-- Core Bunny Body, Belly, Tail & Feet (with CaseHop chonk multiplier!)
	local body = add(
		"Body",
		Vector3.new(1.75 * chonkX, 1.55, 2.05 * math.min(1.25, chonkX)),
		CFrame.new(0, 1.05, 0),
		bodyColor,
		bodyMat,
		Enum.PartType.Ball
	)
	model.PrimaryPart = body

	add(
		"Belly",
		Vector3.new(1.2 * chonkX, 1.05, 1.4),
		CFrame.new(0, 0.95, -0.35),
		bellyColor,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	add(
		"Tail",
		Vector3.new(0.72, 0.72, 0.72),
		CFrame.new(0, 0.92, 1.02 * math.min(1.2, chonkX)),
		Color3.fromRGB(255, 255, 255),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	local footColor = if hasWord(baseName, "Tralalero")
		then Color3.fromRGB(48, 178, 255)
		else bellyColor
	add("FootL", Vector3.new(0.58, 0.38, 0.88), CFrame.new(-0.55 * chonkX, 0.22, -0.2), footColor)
	add("FootR", Vector3.new(0.58, 0.38, 0.88), CFrame.new(0.55 * chonkX, 0.22, -0.2), footColor)

	-- Expressive Bunny Head, Eyes, Cheeks & Nose
	local head = add(
		"Head",
		Vector3.new(1.52 * math.min(1.18, chonkX), 1.42, 1.48),
		CFrame.new(0, 2.02, -0.58),
		bodyColor,
		bodyMat,
		Enum.PartType.Ball
	)
	add(
		"EyeL",
		Vector3.new(0.24, 0.30, 0.16),
		CFrame.new(-0.34, 2.12, -1.26),
		if rarity == "Cosmic" then Color3.fromRGB(82, 246, 255) else Color3.fromRGB(16, 20, 28),
		if rarity == "Cosmic" then Enum.Material.Neon else Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	add(
		"EyeR",
		Vector3.new(0.24, 0.30, 0.16),
		CFrame.new(0.34, 2.12, -1.26),
		if rarity == "Cosmic" then Color3.fromRGB(82, 246, 255) else Color3.fromRGB(16, 20, 28),
		if rarity == "Cosmic" then Enum.Material.Neon else Enum.Material.SmoothPlastic,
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

	-- Special Noses (Glowing Red Rudolph Nose / Frosty Carrot Nose / Classic Pink Nose)
	if hasWord(baseName, "Rudolph") then
		add(
			"RudolphNose",
			Vector3.new(0.38, 0.36, 0.38),
			CFrame.new(0, 1.96, -1.36),
			Color3.fromRGB(255, 32, 42),
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
	elseif hasWord(baseName, "Frosty") then
		add(
			"CarrotNose",
			Vector3.new(0.24, 0.24, 0.72),
			CFrame.new(0, 1.96, -1.56),
			Color3.fromRGB(255, 134, 28),
			Enum.Material.SmoothPlastic
		)
	else
		add(
			"Nose",
			Vector3.new(0.22, 0.16, 0.16),
			CFrame.new(0, 1.94, -1.32),
			Color3.fromRGB(255, 120, 165),
			Enum.Material.SmoothPlastic,
			Enum.PartType.Ball
		)
	end

	-- Tall Bouncy Bunny Ears
	add(
		"EarL",
		Vector3.new(0.38, 1.45, 0.34),
		CFrame.new(-0.42, 3.15, -0.42) * CFrame.Angles(math.rad(-10), 0, math.rad(12)),
		bodyColor,
		bodyMat,
		nil,
		-1
	)
	add(
		"EarInnerL",
		Vector3.new(0.20, 1.05, 0.16),
		CFrame.new(-0.42, 3.15, -0.52) * CFrame.Angles(math.rad(-10), 0, math.rad(12)),
		earInner,
		Enum.Material.Neon,
		nil,
		-1
	)
	add(
		"EarR",
		Vector3.new(0.38, 1.45, 0.34),
		CFrame.new(0.42, 3.15, -0.42) * CFrame.Angles(math.rad(-10), 0, math.rad(-12)),
		bodyColor,
		bodyMat,
		nil,
		1
	)
	add(
		"EarInnerR",
		Vector3.new(0.20, 1.05, 0.16),
		CFrame.new(0.42, 3.15, -0.52) * CFrame.Angles(math.rad(-10), 0, math.rad(-12)),
		earInner,
		Enum.Material.Neon,
		nil,
		1
	)

	-- ==========================================================================
	-- THEME-SPECIFIC 3D ACCESSORIES (Christmas / Brainrot / Creator / Cosmic!)
	-- ==========================================================================
	if rarity == "Festive" then
		if hasWord(baseName, "Rudolph") then
			-- 3D Reindeer Antlers!
			for _, side in { -1, 1 } do
				add(
					"AntlerMain_" .. tostring(side),
					Vector3.new(0.16, 1.05, 0.16),
					CFrame.new(side * 0.62, 2.95, -0.55) * CFrame.Angles(0, 0, math.rad(-side * 24)),
					Color3.fromRGB(112, 72, 38)
				)
				add(
					"AntlerFork_" .. tostring(side),
					Vector3.new(0.14, 0.55, 0.14),
					CFrame.new(side * 0.92, 3.18, -0.55) * CFrame.Angles(0, 0, math.rad(-side * 55)),
					Color3.fromRGB(112, 72, 38)
				)
			end
		elseif hasWord(baseName, "Frosty") then
			-- Classic Black Snowman Top Hat + Red Ribbon!
			add(
				"TopHatBrim",
				Vector3.new(1.32, 0.16, 1.32),
				CFrame.new(0, 2.74, -0.58),
				Color3.fromRGB(22, 24, 30)
			)
			add(
				"TopHatBody",
				Vector3.new(0.86, 0.88, 0.86),
				CFrame.new(0, 3.20, -0.58),
				Color3.fromRGB(22, 24, 30)
			)
			add(
				"TopHatBand",
				Vector3.new(0.90, 0.18, 0.90),
				CFrame.new(0, 2.90, -0.58),
				Color3.fromRGB(238, 42, 54),
				Enum.Material.Neon
			)
		else
			-- Iconic Red & White Santa / Elf Hat with Fluffy Pom-Pom!
			local hatCol = if hasWord(baseName, "Elf")
				then Color3.fromRGB(42, 198, 76)
				else Color3.fromRGB(232, 34, 48)
			add(
				"SantaHatBrim",
				Vector3.new(1.24, 0.28, 1.24),
				CFrame.new(0, 2.72, -0.58),
				Color3.fromRGB(250, 252, 255)
			)
			add(
				"SantaHatCone",
				Vector3.new(0.88, 0.82, 0.88),
				CFrame.new(0.12, 3.16, -0.56) * CFrame.Angles(0, 0, math.rad(-18)),
				hatCol,
				Enum.Material.SmoothPlastic,
				Enum.PartType.Ball
			)
			add(
				"SantaHatPom",
				Vector3.new(0.42, 0.42, 0.42),
				CFrame.new(0.56, 3.38, -0.54),
				Color3.fromRGB(255, 255, 255),
				Enum.Material.Neon,
				Enum.PartType.Ball
			)
			if hasWord(baseName, "Santa") then
				add(
					"SantaBeard",
					Vector3.new(0.96, 0.56, 0.34),
					CFrame.new(0, 1.66, -1.24),
					Color3.fromRGB(252, 252, 255),
					Enum.Material.SmoothPlastic,
					Enum.PartType.Ball
				)
			end
		end
	elseif rarity == "Brainrot" then
		-- Pixel MLG Deal-With-It Sunglasses + Floating Glitch Cubes!
		add(
			"MlgShades",
			Vector3.new(1.30, 0.36, 0.26),
			CFrame.new(0, 2.12, -1.28),
			Color3.fromRGB(14, 16, 22)
		)
		add(
			"MlgGlintL",
			Vector3.new(0.24, 0.14, 0.30),
			CFrame.new(-0.36, 2.16, -1.30),
			Color3.fromRGB(255, 255, 255),
			Enum.Material.Neon
		)
		add(
			"MlgGlintR",
			Vector3.new(0.24, 0.14, 0.30),
			CFrame.new(0.24, 2.16, -1.30),
			Color3.fromRGB(255, 255, 255),
			Enum.Material.Neon
		)
		add(
			"GlitchCubeL",
			Vector3.new(0.42, 0.42, 0.42),
			CFrame.new(-1.35, 2.35, -0.20) * CFrame.Angles(math.rad(25), math.rad(35), 0),
			Color3.fromRGB(255, 58, 212),
			Enum.Material.Neon
		)
		add(
			"GlitchCubeR",
			Vector3.new(0.38, 0.38, 0.38),
			CFrame.new(1.32, 1.85, 0.25) * CFrame.Angles(math.rad(-20), math.rad(45), 0),
			Color3.fromRGB(132, 255, 52),
			Enum.Material.Neon
		)
		if hasWord(baseName, "Bombardiro") then
			add(
				"BomberWings",
				Vector3.new(3.4, 0.18, 0.85),
				CFrame.new(0, 1.35, 0.05),
				Color3.fromRGB(76, 108, 66)
			)
		elseif hasWord(baseName, "Tralalero") then
			add(
				"SharkFin",
				Vector3.new(0.22, 0.88, 0.72),
				CFrame.new(0, 2.02, 0.45) * CFrame.Angles(math.rad(-24), 0, 0),
				Color3.fromRGB(58, 148, 232)
			)
		elseif hasWord(baseName, "Ballerina") then
			add(
				"TutuRing",
				Vector3.new(0.22, 2.45, 2.45),
				CFrame.new(0, 0.85, 0) * CFrame.Angles(0, 0, math.rad(90)),
				Color3.fromRGB(255, 132, 206),
				Enum.Material.Neon,
				Enum.PartType.Cylinder
			)
		elseif hasWord(baseName, "Tung Tung") then
			add(
				"MiniBat",
				Vector3.new(0.26, 1.65, 0.26),
				CFrame.new(1.18, 1.55, -0.45) * CFrame.Angles(math.rad(14), 0, math.rad(-18)),
				Color3.fromRGB(214, 156, 86),
				Enum.Material.Wood
			)
		else
			add(
				"SigmaCrown",
				Vector3.new(0.92, 0.34, 0.92),
				CFrame.new(0, 2.86, -0.58),
				Color3.fromRGB(255, 214, 52),
				Enum.Material.Neon
			)
		end
	elseif rarity == "Creator" then
		-- YouTuber / Streamer 3D RGB Gaming Headphones + Red Play Button Chest + Ring-Light!
		local headsetR = 0.86 * math.min(1.15, chonkX)
		add(
			"HeadsetCupL",
			Vector3.new(0.32, 0.68, 0.62),
			CFrame.new(-headsetR, 2.08, -0.58),
			Color3.fromRGB(26, 28, 38)
		)
		add(
			"HeadsetGlowL",
			Vector3.new(0.36, 0.44, 0.42),
			CFrame.new(-headsetR - 0.04, 2.08, -0.58),
			Color3.fromRGB(48, 238, 255),
			Enum.Material.Neon
		)
		add(
			"HeadsetCupR",
			Vector3.new(0.32, 0.68, 0.62),
			CFrame.new(headsetR, 2.08, -0.58),
			Color3.fromRGB(26, 28, 38)
		)
		add(
			"HeadsetGlowR",
			Vector3.new(0.36, 0.44, 0.42),
			CFrame.new(headsetR + 0.04, 2.08, -0.58),
			Color3.fromRGB(255, 68, 198),
			Enum.Material.Neon
		)
		add(
			"HeadsetBand",
			Vector3.new(headsetR * 2 + 0.24, 0.20, 0.28),
			CFrame.new(0, 2.80, -0.58),
			Color3.fromRGB(26, 28, 38)
		)
		-- Glowing Red Play Button badge on chest!
		add(
			"PlayBadge",
			Vector3.new(0.76, 0.54, 0.22),
			CFrame.new(0, 1.05, -0.98),
			Color3.fromRGB(242, 34, 48),
			Enum.Material.Neon
		)
		add(
			"PlayTri",
			Vector3.new(0.28, 0.28, 0.26),
			CFrame.new(0, 1.05, -1.02),
			Color3.fromRGB(255, 255, 255),
			Enum.Material.Neon
		)
		-- Floating Studio Ring-Light behind the streamer!
		add(
			"RingLight",
			Vector3.new(0.16, 2.15, 2.15),
			CFrame.new(0, 2.35, 0.68) * CFrame.Angles(0, math.rad(90), 0),
			Color3.fromRGB(255, 252, 245),
			Enum.Material.Neon,
			Enum.PartType.Cylinder
		)
	elseif rarity == "Cosmic" or spacePet then
		-- Angled Saturn Galaxy Ring + Astral Halo + Glowing Cosmic Crown!
		add(
			"SaturnBelt",
			Vector3.new(0.16, 3.25, 3.25),
			CFrame.new(0, 1.25, 0) * CFrame.Angles(math.rad(16), 0, math.rad(76)),
			Color3.fromRGB(78, 242, 255),
			Enum.Material.Neon,
			Enum.PartType.Cylinder
		)
		add(
			"CosmicCrown",
			Vector3.new(0.95, 0.36, 0.95),
			CFrame.new(0, 2.88, -0.58),
			Color3.fromRGB(255, 218, 68),
			Enum.Material.Neon
		)
		add(
			"CosmicHalo",
			Vector3.new(0.18, 2.1, 2.1),
			CFrame.new(0, 3.65, -0.58) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(255, 86, 242),
			Enum.Material.Neon,
			Enum.PartType.Cylinder
		)
	elseif rarity == "Epic" then
		add(
			"CyberVisor",
			Vector3.new(1.12, 0.32, 0.24),
			CFrame.new(0, 2.12, -1.24),
			Color3.fromRGB(0, 235, 255),
			Enum.Material.Neon
		)
	elseif rarity == "Legendary" or rarity == "Mythic" then
		add(
			"PatrikShades",
			Vector3.new(1.18, 0.34, 0.24),
			CFrame.new(0, 2.12, -1.24),
			Color3.fromRGB(20, 22, 30)
		)
		add(
			"CrownBase",
			Vector3.new(0.95, 0.36, 0.95),
			CFrame.new(0, 2.86, -0.58),
			Color3.fromRGB(255, 212, 48),
			Enum.Material.Neon
		)
		if rarity == "Mythic" then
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

	local builtResult: BuiltPetModel = {
		Model = model,
		Body = body,
		Head = head,
		Parts = parts,
		SavedLooks = savedLooks,
		AccentColor = pal.Accent,
		TierColor = tierColor,
		Scale = s,
	}
	applyEvolutionAndCrownVFX(builtResult, effectiveEvolution, opts.Level)
	return builtResult
end

type AuraStyle = {
	Color: Color3,
	Secondary: Color3,
	RingRadius: number,
	RingHeight: number,
	RingTilt: number,
	Segments: number,
	SegmentSize: Vector3,
	SpinSpeed: number,
	HasShell: boolean,
	LightEmission: number,
	Rise: number,
}

-- Mutation auras. Deliberately no Highlight instances: the client may only show 31 of them and
-- BorderlandsOutlineController already manages that budget.
local AURA_STYLES: { [string]: AuraStyle } = {
	Radioactive = {
		Color = Color3.fromRGB(110, 255, 60),
		Secondary = Color3.fromRGB(200, 255, 120),
		RingRadius = 1.9,
		RingHeight = 0.35,
		RingTilt = 0,
		Segments = 6,
		SegmentSize = Vector3.new(1.0, 0.14, 0.2),
		SpinSpeed = 1.2,
		HasShell = true,
		LightEmission = 0.9,
		Rise = 3,
	},
	PhonkOvercharged = {
		Color = Color3.fromRGB(176, 58, 255),
		Secondary = Color3.fromRGB(255, 120, 250),
		RingRadius = 2.0,
		RingHeight = 1.4,
		RingTilt = 18,
		Segments = 8,
		SegmentSize = Vector3.new(0.9, 0.16, 0.16),
		SpinSpeed = 5,
		HasShell = false,
		LightEmission = 1,
		Rise = 0,
	},
	VoidTouched = {
		Color = Color3.fromRGB(150, 16, 110),
		Secondary = Color3.fromRGB(24, 4, 30),
		RingRadius = 2.1,
		RingHeight = 1.1,
		RingTilt = -12,
		Segments = 6,
		SegmentSize = Vector3.new(1.3, 0.3, 0.3),
		SpinSpeed = -1.8,
		HasShell = true,
		LightEmission = 0,
		Rise = 0.5,
	},
	KapustochkaBlessed = {
		Color = Color3.fromRGB(255, 208, 56),
		Secondary = Color3.fromRGB(140, 236, 96),
		RingRadius = 0.95,
		RingHeight = 4.7,
		RingTilt = 0,
		Segments = 6,
		SegmentSize = Vector3.new(0.28, 0.7, 0.2),
		SpinSpeed = 0.9,
		HasShell = false,
		LightEmission = 0.8,
		Rise = -1,
	},
}

function PetVisualBuilder.HasAura(mutation: string?): boolean
	return mutation ~= nil and AURA_STYLES[mutation] ~= nil
end

function PetVisualBuilder.GetAuraColor(mutation: string?): Color3?
	local style = if mutation then AURA_STYLES[mutation] else nil
	return if style then style.Color else nil
end

-- Builds the aura as its own Model so callers can keep it out of outlined pet groups.
function PetVisualBuilder.BuildMutationAura(
	parent: Instance,
	mutation: string,
	scale: number,
	yShift: number?
): (Model?, { AuraSubPart })
	local style = AURA_STYLES[mutation]
	if not style then
		return nil, {}
	end
	local model = Instance.new("Model")
	model.Name = "MutationAura_" .. mutation
	local lift = CFrame.new(0, yShift or 0, 0)
	local parts: { AuraSubPart } = {}
	local tilt = CFrame.Angles(math.rad(style.RingTilt), 0, 0)
	for index = 1, style.Segments do
		local segment = makePart(
			model,
			"AuraRing",
			style.SegmentSize * scale,
			if index % 2 == 0 then style.Secondary else style.Color,
			Enum.Material.Neon
		)
		local offset = lift
			* CFrame.new(0, style.RingHeight * scale, 0)
			* tilt
			* CFrame.Angles(0, index / style.Segments * math.pi * 2, 0)
			* CFrame.new(0, 0, -style.RingRadius * scale)
		segment.CFrame = offset
		table.insert(parts, { Part = segment, Offset = offset, SpinSpeed = style.SpinSpeed })
	end

	local core = makePart(
		model,
		"AuraCore",
		Vector3.one * (4.2 * scale),
		style.Color,
		Enum.Material.ForceField,
		Enum.PartType.Ball,
		if style.HasShell then 0.35 else 1
	)
	local coreOffset = lift * CFrame.new(0, 1.7 * scale, 0)
	core.CFrame = coreOffset
	table.insert(parts, { Part = core, Offset = coreOffset, SpinSpeed = 0 })

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "AuraParticles"
	emitter.Color = ColorSequence.new(style.Color, style.Secondary)
	emitter.LightEmission = style.LightEmission
	emitter.Size = NumberSequence.new(0.34 * scale, 0)
	emitter.Lifetime = NumberRange.new(0.7, 1.3)
	emitter.Rate = 10
	emitter.Speed = NumberRange.new(1, 2.5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, style.Rise * 2, 0)
	emitter.Parent = core

	local light = Instance.new("PointLight")
	light.Color = style.Color
	light.Range = math.min(16, 7 * scale)
	light.Brightness = 1.4
	light.Shadows = false
	light.Parent = core

	model.Parent = parent
	return model, parts
end

return table.freeze(PetVisualBuilder)
