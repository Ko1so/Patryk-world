--!strict

export type PetVisualModel = {
	Model: Model,
	Root: BasePart,
	SubParts: { { Part: BasePart, Offset: CFrame } },
	ShotColor: Color3,
}

local function makePart(props: {
	Name: string,
	Size: Vector3,
	Color: Color3,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	Transparency: number?,
	Parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Size = props.Size
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	if props.Shape then
		part.Shape = props.Shape
	end
	part.Parent = props.Parent
	return part
end

local function addSubPart(
	model: Model,
	subParts: { { Part: BasePart, Offset: CFrame } },
	props: {
		Name: string,
		Size: Vector3,
		Color: Color3,
		Material: Enum.Material?,
		Shape: Enum.PartType?,
		Transparency: number?,
		Offset: CFrame,
	}
)
	local p = makePart({
		Name = props.Name,
		Size = props.Size,
		Color = props.Color,
		Material = props.Material,
		Shape = props.Shape,
		Transparency = props.Transparency,
		Parent = model,
	})
	table.insert(subParts, { Part = p, Offset = props.Offset })
end

local PetModelFactory = {}

function PetModelFactory.Create(petId: string, parent: Instance): PetVisualModel
	local model = Instance.new("Model")
	model.Name = "PetVisual_" .. petId
	model.Parent = parent

	local subParts: { { Part: BasePart, Offset: CFrame } } = {}
	local root: Part
	local shotColor = Color3.fromRGB(56, 212, 255)

	if petId == "SparkSlime" then
		shotColor = Color3.fromRGB(64, 240, 168)
		root = makePart({
			Name = "PetRoot",
			Size = Vector3.new(1.8, 1.5, 1.8),
			Color = Color3.fromRGB(48, 224, 152),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.12,
			Parent = model,
		})
		addSubPart(model, subParts, {
			Name = "CoreGlow",
			Size = Vector3.new(0.95, 0.85, 0.95),
			Color = shotColor,
			Material = Enum.Material.Neon,
			Offset = CFrame.new(0, 0, 0),
		})
		addSubPart(model, subParts, {
			Name = "EyeL",
			Size = Vector3.new(0.28, 0.32, 0.15),
			Color = Color3.fromRGB(16, 22, 34),
			Offset = CFrame.new(-0.38, 0.15, -0.9),
		})
		addSubPart(model, subParts, {
			Name = "EyeR",
			Size = Vector3.new(0.28, 0.32, 0.15),
			Color = Color3.fromRGB(16, 22, 34),
			Offset = CFrame.new(0.38, 0.15, -0.9),
		})
		addSubPart(model, subParts, {
			Name = "SparkCrest",
			Size = Vector3.new(0.42, 0.55, 0.42),
			Color = Color3.fromRGB(255, 232, 72),
			Material = Enum.Material.Neon,
			Offset = CFrame.new(0, 0.95, 0),
		})
	elseif petId == "TurboCorgi" then
		shotColor = Color3.fromRGB(56, 212, 255)
		root = makePart({
			Name = "PetRoot",
			Size = Vector3.new(1.5, 1.3, 2.2),
			Color = Color3.fromRGB(242, 162, 64),
			Parent = model,
		})
		addSubPart(model, subParts, {
			Name = "Belly",
			Size = Vector3.new(1.35, 0.55, 1.9),
			Color = Color3.fromRGB(250, 248, 240),
			Offset = CFrame.new(0, -0.42, 0),
		})
		addSubPart(model, subParts, {
			Name = "Snout",
			Size = Vector3.new(0.85, 0.65, 0.65),
			Color = Color3.fromRGB(250, 248, 240),
			Offset = CFrame.new(0, -0.1, -1.25),
		})
		addSubPart(model, subParts, {
			Name = "EarL",
			Size = Vector3.new(0.38, 0.65, 0.25),
			Color = Color3.fromRGB(224, 136, 48),
			Offset = CFrame.new(-0.5, 0.9, -0.55),
		})
		addSubPart(model, subParts, {
			Name = "EarR",
			Size = Vector3.new(0.38, 0.65, 0.25),
			Color = Color3.fromRGB(224, 136, 48),
			Offset = CFrame.new(0.5, 0.9, -0.55),
		})
		addSubPart(model, subParts, {
			Name = "TurboCollar",
			Size = Vector3.new(1.62, 0.24, 0.32),
			Color = shotColor,
			Material = Enum.Material.Neon,
			Offset = CFrame.new(0, -0.1, -0.82),
		})
	elseif petId == "EmberDrake" then
		shotColor = Color3.fromRGB(255, 126, 44)
		root = makePart({
			Name = "PetRoot",
			Size = Vector3.new(1.6, 1.4, 2.1),
			Color = Color3.fromRGB(204, 42, 56),
			Parent = model,
		})
		addSubPart(model, subParts, {
			Name = "GoldChest",
			Size = Vector3.new(1.25, 0.85, 0.5),
			Color = Color3.fromRGB(255, 196, 56),
			Offset = CFrame.new(0, -0.25, -0.95),
		})
		addSubPart(model, subParts, {
			Name = "WingL",
			Size = Vector3.new(1.5, 0.18, 1.1),
			Color = Color3.fromRGB(58, 36, 62),
			Offset = CFrame.new(-1.35, 0.35, 0.15) * CFrame.Angles(0, 0, math.rad(18)),
		})
		addSubPart(model, subParts, {
			Name = "WingR",
			Size = Vector3.new(1.5, 0.18, 1.1),
			Color = Color3.fromRGB(58, 36, 62),
			Offset = CFrame.new(1.35, 0.35, 0.15) * CFrame.Angles(0, 0, math.rad(-18)),
		})
		addSubPart(model, subParts, {
			Name = "HornL",
			Size = Vector3.new(0.24, 0.55, 0.24),
			Color = shotColor,
			Material = Enum.Material.Neon,
			Offset = CFrame.new(-0.42, 0.9, -0.55),
		})
		addSubPart(model, subParts, {
			Name = "HornR",
			Size = Vector3.new(0.24, 0.55, 0.24),
			Color = shotColor,
			Material = Enum.Material.Neon,
			Offset = CFrame.new(0.42, 0.9, -0.55),
		})
	elseif petId == "NeonDrone" then
		shotColor = Color3.fromRGB(56, 224, 255)
		root = makePart({
			Name = "PetRoot",
			Size = Vector3.new(1.7, 1.7, 1.7),
			Color = Color3.fromRGB(34, 42, 64),
			Shape = Enum.PartType.Ball,
			Parent = model,
		})
		addSubPart(model, subParts, {
			Name = "OpticLens",
			Size = Vector3.new(0.7, 0.7, 0.35),
			Color = shotColor,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			Offset = CFrame.new(0, 0, -0.78),
		})
		addSubPart(model, subParts, {
			Name = "HaloRing",
			Size = Vector3.new(2.3, 0.22, 2.3),
			Color = Color3.fromRGB(168, 98, 255),
			Material = Enum.Material.Neon,
			Offset = CFrame.new(0, 0.55, 0),
		})
	elseif petId == "OmegaMechPet" then
		shotColor = Color3.fromRGB(255, 206, 48)
		root = makePart({
			Name = "PetRoot",
			Size = Vector3.new(1.85, 1.85, 1.65),
			Color = Color3.fromRGB(38, 34, 52),
			Parent = model,
		})
		addSubPart(model, subParts, {
			Name = "PlasmaCore",
			Size = Vector3.new(0.75, 0.75, 0.35),
			Color = shotColor,
			Material = Enum.Material.Neon,
			Offset = CFrame.new(0, 0.1, -0.82),
		})
		addSubPart(model, subParts, {
			Name = "CannonL",
			Size = Vector3.new(0.42, 0.42, 1.35),
			Color = Color3.fromRGB(224, 54, 72),
			Offset = CFrame.new(-1.12, 0.65, -0.2),
		})
		addSubPart(model, subParts, {
			Name = "CannonR",
			Size = Vector3.new(0.42, 0.42, 1.35),
			Color = Color3.fromRGB(224, 54, 72),
			Offset = CFrame.new(1.12, 0.65, -0.2),
		})
		addSubPart(model, subParts, {
			Name = "GoldCrown",
			Size = Vector3.new(1.4, 0.32, 1.1),
			Color = shotColor,
			Material = Enum.Material.Neon,
			Offset = CFrame.new(0, 1.05, 0),
		})
	else
		root = makePart({
			Name = "PetRoot",
			Size = Vector3.new(1.6, 1.6, 1.6),
			Color = Color3.fromRGB(116, 184, 255),
			Shape = Enum.PartType.Ball,
			Parent = model,
		})
	end

	model.PrimaryPart = root

	return {
		Model = model,
		Root = root,
		SubParts = subParts,
		ShotColor = shotColor,
	}
end

function PetModelFactory.SetPose(visual: PetVisualModel, rootCFrame: CFrame)
	visual.Root.CFrame = rootCFrame
	for _, entry in visual.SubParts do
		entry.Part.CFrame = rootCFrame * entry.Offset
	end
end

return table.freeze(PetModelFactory)
