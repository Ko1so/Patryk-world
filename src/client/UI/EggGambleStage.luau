--!strict
-- M12-08: 3D stage for the Space-Launch Egg Gamble (client-only, no Init/Start: pure helper).
-- Owns every world instance of one cinematic: the hero egg, the egg carousel, shockwave rings,
-- rotating sunburst rays, light pillar, black-hole core and particle bursts.
-- Everything is created once per launch, then only moved, and removed by Destroy().

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UtilsFolder = Shared:WaitForChild("Utils")
local EggModelFactory = require(UtilsFolder:WaitForChild("EggModelFactory") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity

type CarouselSlot = {
	Rarity: EggRarity,
	Built: EggModelFactory.BuiltEgg,
	Hidden: boolean,
}

type RingSlot = {
	Anchor: Part,
	Gui: BillboardGui,
	Stroke: UIStroke,
	StartedAt: number,
	Duration: number,
	StartStuds: number,
	EndStuds: number,
}

export type EggGambleStage = {
	SetHero: (rarity: EggRarity, accent: Color3) -> (),
	PlaceHero: (cf: CFrame, scale: number) -> (),
	HideHero: () -> (),
	SetHeroSilhouette: (enabled: boolean, outlineColor: Color3?) -> (),
	SetTrailEnabled: (enabled: boolean) -> (),
	AddSlot: (rarity: EggRarity) -> (),
	PlaceCarousel: (
		center: Vector3,
		frontYaw: number,
		spinAngle: number,
		radius: number,
		lift: number,
		tumble: number
	) -> (),
	HideSlot: (index: number) -> (),
	HideCarousel: () -> (),
	SetPointer: (position: Vector3?, color: Color3) -> (),
	PlayRing: (
		position: Vector3,
		color: Color3,
		startStuds: number,
		endStuds: number,
		duration: number
	) -> (),
	Burst: (position: Vector3, color: Color3, count: number) -> (),
	SetRays: (position: Vector3?, color: Color3, studs: number, angleDeg: number) -> (),
	SetPillar: (position: Vector3?, color: Color3, width: number) -> (),
	SetVoidCore: (position: Vector3?, diameter: number) -> (),
	SetBackdrop: (position: Vector3, lookAt: Vector3, strength: number) -> (),
	-- 0 = the normal dark sheet, 1 = a white void
	SetBackdropGlow: (amount: number) -> (),
	-- Rings and burst particles stay on `follow` while the camera swings around the egg
	StepRings: (now: number, follow: Vector3?) -> (),
	Destroy: () -> (),
}

local RING_POOL_SIZE = 12
local PILLAR_HEIGHT = 260
local BACKDROP_STUDS = 1100
local BACKDROP_COLOR = Color3.fromRGB(9, 10, 30)
local CAROUSEL_EGG_SCALE = 1.15
-- Anchored parts wait far to the side of the launch column, which now climbs past 60,000 studs
-- (never below FallenPartsDestroyHeight)
local HIDDEN_POSITION = Vector3.new(60_000, 9000, 60_000)
local HIDDEN_CFRAME = CFrame.new(HIDDEN_POSITION)
local CONFETTI_TEXTURE = "rbxasset://textures/particles/SquareParticle.png"

local function makeGhostPart(name: string, size: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = HIDDEN_CFRAME
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Parent = parent
	return part
end

local function makeRays(anchor: Part, transparency: number): (BillboardGui, ImageLabel)
	local gui = Instance.new("BillboardGui")
	gui.Name = "EggRays"
	gui.LightInfluence = 0
	gui.MaxDistance = 400
	gui.Enabled = false
	gui.Size = UDim2.fromScale(10, 10)
	gui.Parent = anchor

	local image = Instance.new("ImageLabel")
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.Size = UDim2.fromScale(1, 1)
	image.BackgroundTransparency = 1
	image.Image = Theme.Assets.SunburstRays
	image.ImageTransparency = transparency
	image.Parent = gui
	return gui, image
end

local EggGambleStage = {}

function EggGambleStage.new(): EggGambleStage
	local folder = Instance.new("Folder")
	folder.Name = "ClientEggGambleStage"
	folder.Parent = Workspace

	local destroyed = false
	local hero: EggModelFactory.BuiltEgg? = nil
	local heroScale = 1
	local slots: { CarouselSlot } = {}
	local nextRing = 1

	-- Reused every frame for BulkMoveTo (no per-frame table allocations)
	local moveParts: { BasePart } = {}
	local moveCFrames: { CFrame } = {}

	-- Hero follower: trail, light and burst emitters live here so evolving eggs can be swapped freely
	local heroAnchor = makeGhostPart("HeroAnchor", Vector3.new(1, 1, 1), folder)
	local heroLight = Instance.new("PointLight")
	heroLight.Range = 26
	heroLight.Brightness = 3
	heroLight.Shadows = false
	heroLight.Enabled = false
	heroLight.Parent = heroAnchor

	local trailLeft = Instance.new("Attachment")
	trailLeft.Position = Vector3.new(-1.1, 0, 0)
	trailLeft.Parent = heroAnchor
	local trailRight = Instance.new("Attachment")
	trailRight.Position = Vector3.new(1.1, 0, 0)
	trailRight.Parent = heroAnchor
	local heroTrail = Instance.new("Trail")
	heroTrail.Attachment0 = trailLeft
	heroTrail.Attachment1 = trailRight
	heroTrail.Lifetime = 0.35
	heroTrail.LightEmission = 1
	heroTrail.FaceCamera = true
	heroTrail.Transparency = NumberSequence.new(0.2, 1)
	heroTrail.WidthScale = NumberSequence.new(1, 0)
	heroTrail.Enabled = false
	heroTrail.Parent = heroAnchor

	local burstAnchor = makeGhostPart("BurstAnchor", Vector3.new(1, 1, 1), folder)
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "Sparkles"
	sparkles.Enabled = false
	sparkles.LightEmission = 1
	sparkles.LightInfluence = 0
	sparkles.Lifetime = NumberRange.new(0.45, 1.0)
	sparkles.Speed = NumberRange.new(16, 40)
	sparkles.Drag = 3
	sparkles.LockedToPart = true
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Size = NumberSequence.new(1.3, 0)
	sparkles.Parent = burstAnchor

	local confetti = Instance.new("ParticleEmitter")
	confetti.Name = "Confetti"
	confetti.Enabled = false
	confetti.Texture = CONFETTI_TEXTURE
	confetti.LightInfluence = 0
	confetti.Lifetime = NumberRange.new(0.8, 1.5)
	confetti.Speed = NumberRange.new(14, 30)
	confetti.Drag = 2.2
	confetti.LockedToPart = true
	confetti.Acceleration = Vector3.new(0, -26, 0)
	confetti.SpreadAngle = Vector2.new(180, 180)
	confetti.Rotation = NumberRange.new(0, 360)
	confetti.RotSpeed = NumberRange.new(-320, 320)
	confetti.Size = NumberSequence.new(0.42, 0.2)
	confetti.Parent = burstAnchor

	-- Two counter-rotating sunburst layers behind the revealed egg
	local rayAnchor = makeGhostPart("RayAnchor", Vector3.new(1, 1, 1), folder)
	local rayGuiA, rayImageA = makeRays(rayAnchor, 0.15)
	local rayGuiB, rayImageB = makeRays(rayAnchor, 0.55)

	local pillar = makeGhostPart("LightPillar", Vector3.new(PILLAR_HEIGHT, 1, 1), folder)
	pillar.Shape = Enum.PartType.Cylinder
	pillar.Material = Enum.Material.Neon

	local voidCore = makeGhostPart("VoidCore", Vector3.new(1, 1, 1), folder)
	voidCore.Shape = Enum.PartType.Ball
	voidCore.Material = Enum.Material.Neon
	voidCore.Color = Color3.new(0, 0, 0)

	-- Dark sheet behind the eggs: keeps them readable against bright biome skies
	local backdrop =
		makeGhostPart("Backdrop", Vector3.new(BACKDROP_STUDS, BACKDROP_STUDS, 0.2), folder)
	backdrop.Material = Enum.Material.Neon
	backdrop.Color = BACKDROP_COLOR

	local pointerAnchor = makeGhostPart("PointerAnchor", Vector3.new(1, 1, 1), folder)
	local pointerGui = Instance.new("BillboardGui")
	pointerGui.Size = UDim2.fromScale(2.6, 2.6)
	pointerGui.LightInfluence = 0
	pointerGui.AlwaysOnTop = true
	pointerGui.Enabled = false
	pointerGui.Parent = pointerAnchor
	local pointerLabel = Instance.new("TextLabel")
	pointerLabel.Size = UDim2.fromScale(1, 1)
	pointerLabel.BackgroundTransparency = 1
	pointerLabel.Font = Enum.Font.FredokaOne
	pointerLabel.Text = "V"
	pointerLabel.TextScaled = true
	pointerLabel.Parent = pointerGui
	Theme.AddTextOutline(pointerLabel, 3)

	local rings: { RingSlot } = {}
	for i = 1, RING_POOL_SIZE do
		local anchor = makeGhostPart("Ring" .. i, Vector3.new(1, 1, 1), folder)
		local gui = Instance.new("BillboardGui")
		gui.LightInfluence = 0
		gui.MaxDistance = 600
		gui.Enabled = false
		gui.Parent = anchor
		local circle = Instance.new("Frame")
		circle.AnchorPoint = Vector2.new(0.5, 0.5)
		circle.Position = UDim2.fromScale(0.5, 0.5)
		circle.Size = UDim2.fromScale(0.86, 0.86)
		circle.BackgroundTransparency = 1
		circle.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = circle
		local stroke = Theme.AddBorderStroke(circle, Color3.new(1, 1, 1), 8, 0)
		rings[i] = {
			Anchor = anchor,
			Gui = gui,
			Stroke = stroke,
			StartedAt = 0,
			Duration = 0,
			StartStuds = 0,
			EndStuds = 0,
		}
	end

	local stage = {} :: EggGambleStage

	function stage.SetHero(rarity: EggRarity, accent: Color3)
		if destroyed then
			return
		end
		if hero then
			hero.Model:Destroy()
		end
		local built = EggModelFactory.BuildEggModel(rarity, {
			Name = "GambleHeroEgg",
			CFrame = heroAnchor.CFrame,
		})
		built.Model.Parent = folder
		hero = built
		heroScale = 1
		heroLight.Color = accent
		heroLight.Enabled = true
		heroTrail.Color = ColorSequence.new(accent, Color3.new(1, 1, 1))
	end

	function stage.PlaceHero(cf: CFrame, scale: number)
		local built = hero
		if not built then
			return
		end
		heroAnchor.CFrame = cf
		-- ScaleTo touches every part, so skip changes too small to see
		if math.abs(scale - heroScale) > 0.01 then
			heroScale = scale
			built.Model:ScaleTo(math.max(0.05, scale))
		end
		built.Model:PivotTo(cf)
	end

	function stage.HideHero()
		heroLight.Enabled = false
		heroTrail.Enabled = false
		if hero then
			hero.Model:Destroy()
			hero = nil
		end
	end

	-- Dropped automatically by the next SetHero, because the outline lives on the egg model
	function stage.SetHeroSilhouette(enabled: boolean, outlineColor: Color3?)
		local built = hero
		if not built then
			return
		end
		heroLight.Enabled = not enabled
		local existing = built.Model:FindFirstChild("Silhouette")
		if enabled and not existing then
			local outline = Instance.new("Highlight")
			outline.Name = "Silhouette"
			outline.FillColor = Color3.new(0, 0, 0)
			outline.FillTransparency = 0
			outline.OutlineColor = outlineColor or Color3.new(1, 1, 1)
			outline.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			outline.Parent = built.Model
		elseif existing and not enabled then
			existing:Destroy()
		end
	end

	function stage.SetTrailEnabled(enabled: boolean)
		heroTrail.Enabled = enabled
	end

	function stage.AddSlot(rarity: EggRarity)
		if destroyed then
			return
		end
		local built = EggModelFactory.BuildEggModel(rarity, {
			Name = "GambleCarouselEgg",
			Scale = CAROUSEL_EGG_SCALE,
			CFrame = HIDDEN_CFRAME,
		})
		built.Model.Parent = folder
		table.insert(slots, { Rarity = rarity, Built = built, Hidden = false })
	end

	function stage.PlaceCarousel(
		center: Vector3,
		frontYaw: number,
		spinAngle: number,
		radius: number,
		lift: number,
		tumble: number
	)
		table.clear(moveParts)
		table.clear(moveCFrames)
		local step = math.pi * 2 / math.max(1, #slots)
		for i, slot in slots do
			if slot.Hidden then
				continue
			end
			local yaw = frontYaw + (i - 1) * step + spinAngle
			local pos = center + Vector3.new(math.sin(yaw) * radius, lift, math.cos(yaw) * radius)
			local cf = CFrame.new(pos) * CFrame.Angles(tumble, yaw, tumble * 0.6)
			for _, sub in slot.Built.SubParts do
				table.insert(moveParts, sub.Part)
				table.insert(moveCFrames, cf * sub.Offset)
			end
		end
		if #moveParts > 0 then
			Workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end

	function stage.HideSlot(index: number)
		local slot = slots[index]
		if slot and not slot.Hidden then
			slot.Hidden = true
			slot.Built.Model:Destroy()
		end
	end

	function stage.HideCarousel()
		for i in slots do
			stage.HideSlot(i)
		end
	end

	function stage.SetPointer(position: Vector3?, color: Color3)
		pointerGui.Enabled = position ~= nil
		if position then
			pointerAnchor.CFrame = CFrame.new(position)
			pointerLabel.TextColor3 = color
		end
	end

	function stage.PlayRing(
		position: Vector3,
		color: Color3,
		startStuds: number,
		endStuds: number,
		duration: number
	)
		local ring = rings[nextRing]
		nextRing = nextRing % RING_POOL_SIZE + 1
		ring.Anchor.CFrame = CFrame.new(position)
		ring.Stroke.Color = color
		ring.Stroke.Transparency = 0
		ring.StartedAt = os.clock()
		ring.Duration = duration
		ring.StartStuds = startStuds
		ring.EndStuds = endStuds
		ring.Gui.Size = UDim2.fromScale(startStuds, startStuds)
		ring.Gui.Enabled = true
	end

	function stage.StepRings(now: number, follow: Vector3?)
		if follow then
			burstAnchor.CFrame = CFrame.new(follow)
		end
		for _, ring in rings do
			if not ring.Gui.Enabled then
				continue
			end
			local t = (now - ring.StartedAt) / ring.Duration
			if t >= 1 then
				ring.Gui.Enabled = false
				continue
			end
			if follow then
				ring.Anchor.CFrame = CFrame.new(follow)
			end
			t = math.max(0, t)
			local eased = 1 - (1 - t) ^ 3
			local studs = ring.StartStuds + (ring.EndStuds - ring.StartStuds) * eased
			ring.Gui.Size = UDim2.fromScale(studs, studs)
			ring.Stroke.Transparency = t * t
			ring.Stroke.Thickness = 2 + 12 * (1 - t)
		end
	end

	function stage.Burst(position: Vector3, color: Color3, count: number)
		burstAnchor.CFrame = CFrame.new(position)
		sparkles.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
		confetti.Color = ColorSequence.new(color)
		sparkles:Emit(count)
		confetti:Emit(math.floor(count * 0.6))
	end

	function stage.SetRays(position: Vector3?, color: Color3, studs: number, angleDeg: number)
		rayGuiA.Enabled = position ~= nil
		rayGuiB.Enabled = position ~= nil
		if position then
			rayAnchor.CFrame = CFrame.new(position)
			rayGuiA.Size = UDim2.fromScale(studs, studs)
			rayGuiB.Size = UDim2.fromScale(studs * 1.35, studs * 1.35)
			rayImageA.ImageColor3 = color
			rayImageB.ImageColor3 = color:Lerp(Color3.new(1, 1, 1), 0.45)
			rayImageA.Rotation = angleDeg
			rayImageB.Rotation = -angleDeg * 0.7
		end
	end

	function stage.SetPillar(position: Vector3?, color: Color3, width: number)
		if position then
			pillar.Size = Vector3.new(PILLAR_HEIGHT, width, width)
			pillar.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.pi / 2)
			pillar.Color = color
			pillar.Transparency = 0.74
		else
			pillar.Transparency = 1
		end
	end

	function stage.SetVoidCore(position: Vector3?, diameter: number)
		if position then
			voidCore.Size = Vector3.one * math.max(0.05, diameter)
			voidCore.CFrame = CFrame.new(position)
			voidCore.Transparency = 0
		else
			voidCore.Transparency = 1
		end
	end

	function stage.SetBackdrop(position: Vector3, lookAt: Vector3, strength: number)
		backdrop.CFrame = CFrame.lookAt(position, lookAt)
		backdrop.Transparency = 1 - math.clamp(strength, 0, 1)
	end

	function stage.SetBackdropGlow(amount: number)
		backdrop.Color = BACKDROP_COLOR:Lerp(Color3.new(1, 1, 1), math.clamp(amount, 0, 1))
	end

	function stage.Destroy()
		if destroyed then
			return
		end
		destroyed = true
		hero = nil
		table.clear(slots)
		table.clear(moveParts)
		table.clear(moveCFrames)
		folder:Destroy()
	end

	return stage
end

return table.freeze(EggGambleStage)
