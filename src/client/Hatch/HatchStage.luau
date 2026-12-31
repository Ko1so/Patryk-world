--!strict
-- M18: puts a hatch show on screen with real parts. The stage stands far away from the map, under the real sky or inside
-- its own sky dome, and nothing on the server changes. This is the game's HatchTypes.Backend.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HatchConfig = require(Shared:WaitForChild("Config"):WaitForChild("HatchConfig"))
local HatchModels = require(Shared:WaitForChild("Utils"):WaitForChild("HatchModels"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))

local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))
local HatchPartCopy = require(script.Parent:WaitForChild("HatchPartCopy"))
local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))

type Puppet = HatchTypes.Puppet
type ModelDef = HatchTypes.ModelDef
type ParticleSpec = HatchTypes.ParticleSpec
type StreamHandle = HatchTypes.StreamHandle
type LightHandle = HatchTypes.LightHandle
type RaysHandle = HatchTypes.RaysHandle
type Look = HatchTypes.Look
type Sun = HatchTypes.Sun

-- Far from every part of the map, which lies behind the viewer: a show under the real sky must not see it.
-- Close enough to the origin for exact positions.
local ORIGIN = Vector3.new(-6000, 900, 9500)
local EMITTERS_PER_SPEC = 3
local GONE = 0.99
local SAME = 1e-4
-- A tint weaker than this needs no film over a textured model
local FILM_LEAST = 0.03
-- Share of the light that a fully dimmed stage loses
local NIGHT = 0.88

local TEXTURES: { [string]: string } = {
	Glow = "rbxasset://textures/particles/forcefield_glow_main.dds",
	Spark = "rbxasset://textures/particles/sparkles_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Fire = "rbxasset://textures/particles/fire_main.dds",
}

local BLOCK_MATERIALS: { [string]: Enum.Material } = {
	Plastic = Enum.Material.SmoothPlastic,
	Neon = Enum.Material.Neon,
	Glass = Enum.Material.Glass,
	Metal = Enum.Material.Metal,
	Foil = Enum.Material.Foil,
	Ice = Enum.Material.Ice,
	Sand = Enum.Material.Sand,
	Wood = Enum.Material.WoodPlanks,
	Fabric = Enum.Material.Fabric,
}

-- The glowing lines on an egg (HatchShell)
local LINE_BLOCK = "part:Block"

local SHAPES: { [string]: Enum.PartType } = {
	Ball = Enum.PartType.Ball,
	Block = Enum.PartType.Block,
	Cylinder = Enum.PartType.Cylinder,
	Wedge = Enum.PartType.Wedge,
}

-- What is on screen now, so only real changes are written
export type Drawn = {
	Part: BasePart,
	IsNeon: boolean,
	Size: Vector3,
	-- Nil until the first draw
	CF: CFrame?,
	-- Nil until the first draw
	Color: Color3?,
	Alpha: number,
	-- Only for a part that was copied from a model (MeshDef.Source)
	Extras: HatchPartCopy.Extras?,
	Base: number,
}
type Emitters = { List: { ParticleEmitter }, Next: number }

export type StageOptions = {
	Quality: number,
	Reduced: boolean,
	Sun: Sun,
	Flash: (color: Color3, strength: number, fade: number) -> (),
	Sound: (name: string, options: HatchTypes.SoundOptions, seconds: number?) -> (),
	Caption: (text: string, color: Color3, seconds: number) -> (),
	Card: () -> (),
	Counter: (counter: HatchTypes.Counter?) -> (),
}

export type Stage = {
	Backend: HatchTypes.Backend,
	-- Takes a finished model onto the stage; the parts belong to the meshes of a puppet in this order
	Adopt: (model: Model, parts: { BasePart }) -> { Drawn },
	-- Writes light and picture settings; call every frame after everything else that writes them
	Hold: () -> (),
	ClearParticles: () -> (),
	Destroy: () -> (),
}

local HatchStage = {}

HatchStage.Origin = ORIGIN

local function toRange(range: { number }): NumberRange
	return NumberRange.new(range[1], math.max(range[2] or range[1], range[1]))
end

local function toNumberSequence(values: { number }): NumberSequence
	if #values == 1 then
		return NumberSequence.new(values[1])
	end
	local points = {}
	for i, value in values do
		points[i] = NumberSequenceKeypoint.new((i - 1) / (#values - 1), value)
	end
	return NumberSequence.new(points)
end

local function toColorSequence(colors: { Color3 }): ColorSequence
	if #colors == 1 then
		return ColorSequence.new(colors[1])
	end
	local points = {}
	for i, color in colors do
		points[i] = ColorSequenceKeypoint.new((i - 1) / (#colors - 1), color)
	end
	return ColorSequence.new(points)
end

local function newEmitter(spec: ParticleSpec, holder: BasePart): ParticleEmitter
	local attachment = Instance.new("Attachment")
	attachment.Parent = holder
	local emitter = Instance.new("ParticleEmitter")
	local light = spec.Light or 1
	local alpha = spec.Alpha or 0
	local spread = spec.Spread or 180
	emitter.Texture = TEXTURES[spec.Texture] or spec.Texture
	emitter.Color = toColorSequence(spec.Colors)
	emitter.Size = toNumberSequence(spec.Size)
	emitter.Lifetime = toRange(spec.Life)
	emitter.Speed = toRange(spec.Speed)
	emitter.SpreadAngle = Vector2.new(spread, spread)
	emitter.Acceleration = spec.Accel or Vector3.zero
	emitter.Drag = spec.Drag or 0
	emitter.Rotation = NumberRange.new(0, 360)
	local spin = spec.Spin or 0
	emitter.RotSpeed = NumberRange.new(-spin, spin)
	emitter.LightEmission = light
	emitter.LightInfluence = 1 - light
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, alpha),
		NumberSequenceKeypoint.new(0.6, alpha),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Rate = spec.Rate or 20
	emitter.Enabled = false
	emitter.Parent = attachment
	return emitter
end

-- Every missing mesh is reported once
local reported: { [string]: boolean } = {}

local function isStageEffect(effect: Instance, own: { Instance }): boolean
	return table.find(own, effect) ~= nil
end

local function getCopiedGroup(puppet: Puppet): Instance?
	for _, item in puppet.Handle :: { Drawn | false } do
		if item and (item :: Drawn).Extras then
			return (item :: Drawn).Part.Parent
		end
	end
	return nil
end

-- Draws puppets as real parts in a folder. `toStage` moves everything to where the stage stands.
local function newLayer(folder: Folder, quality: number, toStage: CFrame): HatchTypes.Layer
	local moving: { BasePart } = {}
	local targets: { CFrame } = {}
	-- Textures hide the colour of their part, so a tint lies over such a model as a film
	local films: { [Puppet]: Highlight | false } = {}

	local function draw(part: BasePart, isNeon: boolean, castShadow: boolean): Drawn
		part.Transparency = 1
		part.CastShadow = castShadow
		part.CFrame = toStage
		part.Parent = folder
		return {
			Part = part,
			IsNeon = isNeon,
			Size = part.Size,
			CF = nil,
			Color = nil,
			Alpha = 1,
			Extras = nil,
			Base = 0,
		}
	end

	-- A model from elsewhere keeps its parts together, so that a Highlight can go around it
	local function copyModel(def: ModelDef): { Drawn | false }
		local group = Instance.new("Model")
		group.Name = "Copied"
		group.Parent = folder
		local drawn: { Drawn | false } = {}
		for i, mesh in def.Meshes do
			local isPlain = mesh.Kind == "glow" and not mesh.Unlit
			local part, extras = HatchPartCopy.New(mesh, isPlain)
			if not part or not extras then
				drawn[i] = false
				continue
			end
			local hasShadow = quality >= 2
				and mesh.Source ~= nil
				and mesh.Source.CastShadow
				and (mesh.Kind == "skin" or mesh.Kind == "metal")
			local shown = draw(part, isPlain, hasShadow)
			part.Parent = group
			shown.Extras, shown.Base = extras, mesh.Alpha or 0
			HatchPartCopy.Follow(extras, part, 1, 0)
			drawn[i] = shown
		end
		return drawn
	end

	local function setFilm(puppet: Puppet)
		local film = films[puppet]
		if film == nil then
			film = false
			local first: BasePart? = nil
			for _, item in puppet.Handle :: { Drawn | false } do
				local extras = item and (item :: Drawn).Extras
				if extras and extras.IsPainted and not (item :: Drawn).IsNeon then
					first = (item :: Drawn).Part
				end
			end
			if first then
				local made = Instance.new("Highlight")
				made.Name = "Film"
				made.OutlineTransparency = 1
				made.DepthMode = Enum.HighlightDepthMode.Occluded
				made.Adornee = first.Parent
				made.Enabled = false
				made.Parent = folder
				film = made
			end
			films[puppet] = film
		end
		if film then
			local shown = film :: Highlight
			-- The black shape has a Highlight of its own
			local amount = if puppet.Visible and not puppet.Solid
				then puppet.TintAmount * (1 - puppet.Alpha)
				else 0
			shown.Enabled = amount > FILM_LEAST
			if shown.Enabled then
				shown.FillColor = puppet.Tint
				shown.FillTransparency = 1 - math.clamp(amount, 0, 1)
			end
		end
	end

	return {
		NewModel = function(def: ModelDef): any
			if def.Meshes[1] and def.Meshes[1].Source then
				return copyModel(def)
			end
			local drawn: { Drawn | false } = {}
			for i, mesh in def.Meshes do
				if mesh.Name == LINE_BLOCK then
					local block = Instance.new("Part")
					block.Anchored = true
					block.CanCollide = false
					block.CanTouch = false
					block.CanQuery = false
					block.Material = Enum.Material.Neon
					block.Size = mesh.Size
					drawn[i] = draw(block, true, false)
					continue
				end
				local part = HatchModels.CloneMesh(mesh)
				if not part then
					if not reported[mesh.Name] then
						reported[mesh.Name] = true
						warn(
							`[Hatch] mesh {mesh.Name} is not in the place, the show goes on without it`
						)
					end
					drawn[i] = false
					continue
				end
				local isGlow = mesh.Kind == "glow"
				local hasShadow = quality >= 2 and (mesh.Kind == "skin" or mesh.Kind == "metal")
				drawn[i] = draw(part, isGlow, hasShadow)
			end
			return drawn
		end,

		NewBlock = function(spec: HatchTypes.BlockSpec, _def: ModelDef): any
			local part = Instance.new("Part")
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Shape = SHAPES[spec.Shape or "Block"] or Enum.PartType.Block
			part.Material = BLOCK_MATERIALS[spec.Material or "Plastic"]
				or Enum.Material.SmoothPlastic
			part.TopSurface = Enum.SurfaceType.Smooth
			part.BottomSurface = Enum.SurfaceType.Smooth
			part.Size = spec.Size
			local isNeon = spec.Material == "Neon"
			return { draw(part, isNeon, quality >= 2 and not isNeon) }
		end,

		Apply = function(puppet: Puppet)
			if puppet.IsSame then
				return
			end
			local first = puppet.Def.Meshes[1]
			if first and first.Source then
				setFilm(puppet)
			end
			for i, item in puppet.Handle :: { Drawn | false } do
				if not item then
					continue
				end
				local shown = item :: Drawn
				local alpha = puppet.OutAlpha[i]
				if alpha >= GONE then
					if shown.Alpha < 1 then
						shown.Alpha = 1
						shown.Part.Transparency = 1
						if shown.Extras then
							HatchPartCopy.Follow(shown.Extras, shown.Part, 1, shown.Base)
						end
					end
					continue
				end
				if math.abs(shown.Alpha - alpha) > 0.004 then
					shown.Alpha = alpha
					shown.Part.Transparency = alpha
				end
				local size = puppet.OutSize[i]
				if (size - shown.Size).Magnitude > SAME then
					shown.Size = size
					shown.Part.Size = size
				end
				local color = puppet.OutColor[i]
				if color ~= shown.Color then
					shown.Color = color
					shown.Part.Color = if shown.IsNeon
						then HatchConfig.ToNeon(color, 1.12)
						else color
				end
				if shown.Extras then
					HatchPartCopy.Follow(shown.Extras, shown.Part, shown.Alpha, shown.Base)
				end
				local cf = puppet.OutCF[i]
				if cf ~= shown.CF then
					shown.CF = cf
					table.insert(moving, shown.Part)
					table.insert(targets, toStage * cf)
				end
			end
		end,

		Commit = function()
			if #moving > 0 then
				Workspace:BulkMoveTo(moving, targets, Enum.BulkMoveMode.FireCFrameChanged)
			end
			table.clear(moving)
			table.clear(targets)
		end,
		Destroy = function()
			folder:Destroy()
		end,
	}
end

-- A layer in front of whatever the camera shows, for the pieces of HatchVeil
function HatchStage.NewLayer(): HatchTypes.Layer
	local folder = Instance.new("Folder")
	folder.Name = "HatchVeil"
	folder.Parent = Workspace
	return newLayer(folder, 1, CFrame.identity)
end

function HatchStage.new(options: StageOptions): Stage
	local janitor = Janitor.new()
	local folder = Instance.new("Folder")
	folder.Name = "HatchStage"
	folder.Parent = Workspace
	janitor:Add(folder)

	-- Holds all attachments (particles, lights, beams)
	local holder = Instance.new("Part")
	holder.Name = "Effects"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.CFrame = CFrame.new(ORIGIN)
	holder.Parent = folder

	local bloom = janitor:Add(Instance.new("BloomEffect"))
	bloom.Name = "HatchBloom"
	bloom.Size = 22
	bloom.Threshold = 1.35
	local picture = janitor:Add(Instance.new("ColorCorrectionEffect"))
	picture.Name = "HatchColor"
	local own: { Instance } = { bloom, picture }
	bloom.Parent = Lighting
	picture.Parent = Lighting

	-- The map's own light, given back at the end
	local before: { [string]: any } = {
		ClockTime = Lighting.ClockTime,
		Brightness = Lighting.Brightness,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		ExposureCompensation = Lighting.ExposureCompensation,
		ColorShift_Top = Lighting.ColorShift_Top,
		FogEnd = Lighting.FogEnd,
		FogStart = Lighting.FogStart,
	}
	local paused: { [PostEffect]: boolean } = {}
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	local haze: { [string]: number }? = if atmosphere
		then {
			Density = atmosphere.Density,
			Haze = atmosphere.Haze,
			Glare = atmosphere.Glare,
		}
		else nil
	local function pause(effect: Instance)
		if
			effect:IsA("PostEffect")
			and not isStageEffect(effect, own)
			and paused[effect] == nil
		then
			paused[effect] = effect.Enabled
		end
	end
	for _, effect in Lighting:GetChildren() do
		pause(effect)
	end
	-- Other code may bring a blur or a tint in the middle of a show
	janitor:Add(Lighting.ChildAdded:Connect(pause))

	local sun = options.Sun
	local function hold()
		local real = math.clamp(sun.Real, 0, 1)
		local power = 1 - NIGHT * math.clamp(sun.Dim, 0, 1)
		local ambient = Color3.new():Lerp(sun.Ambient, power)
		Lighting.ClockTime = sun.ClockTime + (before.ClockTime - sun.ClockTime) * real
		Lighting.Brightness = (sun.SunPower + (before.Brightness - sun.SunPower) * real) * power
		Lighting.Ambient = ambient:Lerp(Color3.new():Lerp(before.Ambient, power), real)
		Lighting.OutdoorAmbient =
			ambient:Lerp(Color3.new():Lerp(before.OutdoorAmbient, power), real)
		-- The real sky cannot be tinted: it gets dark through the exposure
		Lighting.ExposureCompensation = (before.ExposureCompensation - 2 * (1 - power)) * real
		Lighting.ColorShift_Top = Color3.new():Lerp(before.ColorShift_Top, real)
		Lighting.FogEnd = if real > 0.5 then before.FogEnd else 1e5
		Lighting.FogStart = if real > 0.5 then before.FogStart else 1e5
		if atmosphere and haze then
			atmosphere.Density = haze.Density * real
			atmosphere.Haze = haze.Haze * real
			atmosphere.Glare = haze.Glare * real
		end
		-- Every frame: the controller of the lobby light switches them on every frame too
		for effect, wasEnabled in paused do
			effect.Enabled = wasEnabled and real > 0.5
		end
	end
	janitor:Add(function()
		for name, value in before do
			(Lighting :: any)[name] = value
		end
		if atmosphere and haze then
			atmosphere.Density = haze.Density
			atmosphere.Haze = haze.Haze
			atmosphere.Glare = haze.Glare
		end
		for effect, wasEnabled in paused do
			effect.Enabled = wasEnabled
		end
	end)
	hold()

	local layer = newLayer(folder, options.Quality, CFrame.new(ORIGIN))
	local toStage = CFrame.new(ORIGIN)
	local emitters: { [ParticleSpec]: Emitters } = {}
	local outlines: { [Puppet]: { Highlight: Highlight } } = {}

	local backend: HatchTypes.Backend = {
		Reduced = options.Reduced,
		Quality = options.Quality,

		NewModel = layer.NewModel,
		NewBlock = layer.NewBlock,
		Apply = layer.Apply,

		Burst = function(spec: ParticleSpec, cf: CFrame, count: number)
			local pool = emitters[spec]
			if not pool then
				pool = { List = {}, Next = 0 }
				emitters[spec] = pool
			end
			-- Two bursts in one frame need two emitters: the place is read when the frame is drawn
			pool.Next = pool.Next % EMITTERS_PER_SPEC + 1
			local emitter = pool.List[pool.Next]
			if not emitter then
				emitter = newEmitter(spec, holder)
				pool.List[pool.Next] = emitter
			end
			(emitter.Parent :: Attachment).CFrame = cf
			emitter:Emit(count)
		end,

		NewStream = function(stream: StreamHandle): any
			return newEmitter(stream.Spec, holder)
		end,
		ApplyStream = function(stream: StreamHandle)
			local emitter = stream.Handle :: ParticleEmitter
			if emitter.Enabled ~= stream.On then
				emitter.Enabled = stream.On
			end
			if stream.On then
				(emitter.Parent :: Attachment).CFrame = stream.CF
				emitter.Rate = if options.Quality <= 1 then stream.Rate * 0.5 else stream.Rate
			end
		end,

		NewLight = function(_light: LightHandle): any
			local attachment = Instance.new("Attachment")
			attachment.Parent = holder
			local light = Instance.new("PointLight")
			light.Shadows = false
			light.Enabled = false
			light.Parent = attachment
			return light
		end,
		ApplyLight = function(light: LightHandle)
			local object = light.Handle :: PointLight
			local isOn = light.Power > 0.01
			if object.Enabled ~= isOn then
				object.Enabled = isOn
			end
			if isOn then
				(object.Parent :: Attachment).CFrame = light.CF
				object.Color = light.Color
				object.Brightness = light.Power
				object.Range = light.Range
			end
		end,

		NewRays = function(rays: RaysHandle): any
			local centre = Instance.new("Attachment")
			centre.Parent = holder
			local beams = table.create(rays.Count)
			for i = 1, rays.Count do
				local tip = Instance.new("Attachment")
				tip.Parent = holder
				local beam = Instance.new("Beam")
				beam.Attachment0 = centre
				beam.Attachment1 = tip
				beam.FaceCamera = true
				beam.LightEmission = 1
				beam.LightInfluence = 0
				beam.Segments = 1
				beam.Enabled = false
				beam.Parent = holder
				beams[i] = { Beam = beam, Tip = tip }
			end
			return { Centre = centre, Beams = beams, Power = -1 }
		end,
		ApplyRays = function(rays: RaysHandle)
			local handle = rays.Handle
			local isOn = rays.Power > 0.01
			handle.Centre.CFrame = rays.CF
			for i, ray in handle.Beams do
				ray.Beam.Enabled = isOn
				if isOn then
					local angle = rays.Turn + i / rays.Count * math.pi * 2
					ray.Tip.CFrame = rays.CF
						* CFrame.Angles(0, 0, angle)
						* CFrame.new(0, rays.Length, 0)
					-- Rays get thin and vanish before they point into the ground
					local width = rays.Width * math.clamp((math.cos(angle) + 0.35) / 0.5, 0, 1)
					ray.Beam.Width0 = width * 0.15
					ray.Beam.Width1 = width
					ray.Beam.Color = ColorSequence.new(rays.Color)
				end
			end
			if isOn and math.abs(handle.Power - rays.Power) > 0.01 then
				handle.Power = rays.Power
				local fade = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1 - rays.Power * 0.8),
					NumberSequenceKeypoint.new(0.5, 1 - rays.Power * 0.4),
					NumberSequenceKeypoint.new(1, 1),
				})
				for _, ray in handle.Beams do
					ray.Beam.Transparency = fade
				end
			end
		end,

		ApplyLook = function(look: Look)
			bloom.Intensity = look.Bloom
			picture.TintColor = look.Tint
			picture.Brightness = look.Brightness
			picture.Contrast = look.Contrast
			picture.Saturation = look.Saturation
		end,

		ApplySun = function(now: Sun)
			sun = now
		end,

		Outline = function(puppet: Puppet, color: Color3?)
			local known = outlines[puppet]
			for _, item in puppet.Handle :: { Drawn | false } do
				local extras = item and (item :: Drawn).Extras
				if extras then
					HatchPartCopy.SetBlack(extras, (item :: Drawn).Part, color ~= nil)
				end
			end
			if not color then
				if known then
					known.Highlight:Destroy()
					outlines[puppet] = nil
				end
				return
			end
			if not known then
				-- A Highlight wants one instance that holds everything it goes around
				local shape = getCopiedGroup(puppet)
				if not shape then
					local group = Instance.new("Model")
					group.Name = "Outlined"
					for _, item in puppet.Handle :: { Drawn | false } do
						if item then
							(item :: Drawn).Part.Parent = group
						end
					end
					group.Parent = folder
					shape = group
				end
				local highlight = Instance.new("Highlight")
				highlight.FillColor = Color3.fromRGB(8, 7, 14)
				highlight.FillTransparency = 0
				highlight.OutlineTransparency = 0
				highlight.DepthMode = Enum.HighlightDepthMode.Occluded
				highlight.Adornee = shape
				highlight.Parent = shape
				known = { Highlight = highlight }
				outlines[puppet] = known
			end
			known.Highlight.OutlineColor = color
		end,

		Counter = options.Counter,
		Flash = options.Flash,
		Sound = options.Sound,
		Caption = options.Caption,
		Card = options.Card,

		Camera = function(cf: CFrame, fov: number)
			local camera = Workspace.CurrentCamera
			if not camera then
				return
			end
			local screen = camera.ViewportSize
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = toStage * cf
			camera.Focus = CFrame.new(ORIGIN + Vector3.new(0, 2, 0))
			camera.FieldOfView = HatchCamera.Fit(fov, screen.X / math.max(screen.Y, 1))
		end,

		Commit = layer.Commit,
	}

	return {
		Backend = backend,
		Hold = hold,
		Adopt = function(model: Model, parts: { BasePart }): { Drawn }
			local drawn: { Drawn } = {}
			for i, part in parts do
				part.CFrame = toStage
				drawn[i] = {
					Part = part,
					IsNeon = false,
					Size = part.Size,
					CF = nil,
					Color = part.Color,
					Alpha = part.Transparency,
					Extras = nil,
					Base = 0,
				}
			end
			model.Parent = folder
			return drawn
		end,
		ClearParticles = function()
			for _, item in folder:GetDescendants() do
				if item:IsA("ParticleEmitter") then
					item:Clear()
				end
			end
		end,
		Destroy = function()
			janitor:Cleanup()
		end,
	}
end

return table.freeze(HatchStage)
