--!strict
-- M17-03: small 3D pictures of eggs and pets for cards. Pure helper (no Init/Start).
-- Models are built a few per frame and only once their card is on screen, so a full bag or the whole
-- index opens without a hitch.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UtilsFolder = Shared:WaitForChild("Utils")
local EggModelFactory = require(UtilsFolder:WaitForChild("EggModelFactory") :: ModuleScript)
local PetVisualBuilder = require(UtilsFolder:WaitForChild("PetVisualBuilder") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity

export type PetLook = {
	Name: string,
	Rarity: EggRarity,
	EvolutionTier: string?,
	Level: number?,
	-- Black shape for pets that have not been found yet
	Hidden: boolean?,
}

-- Cards whose picture is built when they scroll into view
export type LazyList = {
	Add: (card: GuiObject, build: () -> ()) -> (),
	Clear: () -> (),
	Refresh: () -> (),
}

type Job = { Viewport: ViewportFrame, Build: () -> Model }

local BUILDS_PER_FRAME = 2
local FOV = 30
-- Room between the model and the edge of the picture
local MARGIN = 1.08
-- Slightly from the side and above
local PET_VIEW = CFrame.Angles(0, math.rad(200), 0) * CFrame.Angles(math.rad(-8), 0, 0)
local EGG_VIEW = CFrame.Angles(math.rad(-6), 0, 0)
local PRELOAD_PIXELS = 120

local queue: { Job } = {}
local worker: RBXScriptConnection? = nil

local Portraits = {}

local function frameModel(viewport: ViewportFrame, model: Model, view: CFrame)
	local center, size = model:GetBoundingBox()
	local radius = math.max(size.X, size.Y, size.Z * 0.7) / 2 * MARGIN
	local distance = radius / math.tan(math.rad(FOV / 2)) + size.Z / 2
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.CFrame = CFrame.new(center.Position) * view * CFrame.new(0, 0, distance)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

local function step()
	for _ = 1, BUILDS_PER_FRAME do
		local job = table.remove(queue, 1)
		if not job then
			break
		end
		-- The card may be gone already
		if job.Viewport:IsDescendantOf(game) then
			local model = job.Build()
			model.Parent = job.Viewport
		end
	end
	if #queue == 0 and worker then
		worker:Disconnect()
		worker = nil
	end
end

local function enqueue(viewport: ViewportFrame, build: () -> Model)
	table.insert(queue, { Viewport = viewport, Build = build })
	if not worker then
		worker = RunService.Heartbeat:Connect(step)
	end
end

local function createViewport(parent: Instance, size: UDim2?, position: UDim2?): ViewportFrame
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Portrait"
	viewport.AnchorPoint = Vector2.new(0.5, 0.5)
	viewport.Position = position or UDim2.fromScale(0.5, 0.5)
	viewport.Size = size or UDim2.fromScale(1, 1)
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(196, 204, 226)
	viewport.LightColor = Color3.fromRGB(255, 250, 240)
	viewport.LightDirection = Vector3.new(-0.5, -1, -0.8)
	viewport.ZIndex = 5
	viewport.Parent = parent
	return viewport
end

function Portraits.Egg(
	parent: Instance,
	rarity: EggRarity,
	size: UDim2?,
	position: UDim2?
): ViewportFrame
	local viewport = createViewport(parent, size, position)
	enqueue(viewport, function()
		local built = EggModelFactory.BuildEggModel(rarity, {
			Name = "EggPicture",
			CFrame = CFrame.Angles(0, math.rad(18), 0),
			Anchored = true,
			AllowTouch = false,
			IncludeGlow = false,
		})
		frameModel(viewport, built.Model, EGG_VIEW)
		return built.Model
	end)
	return viewport
end

function Portraits.Pet(
	parent: Instance,
	look: PetLook,
	size: UDim2?,
	position: UDim2?
): ViewportFrame
	local viewport = createViewport(parent, size, position)
	if look.Hidden then
		viewport.ImageColor3 = Color3.new(0, 0, 0)
		viewport.ImageTransparency = 0.25
	end
	enqueue(viewport, function()
		local built = PetVisualBuilder.Build(viewport, look.Name, look.Rarity, {
			ModelName = "PetPicture",
			ScaleOverride = 1,
			EvolutionTier = look.EvolutionTier,
			Level = look.Level,
		})
		for _, piece in built.Parts do
			piece.Part.Anchored = true
			piece.Part.CFrame = piece.Offset
		end
		frameModel(viewport, built.Model, PET_VIEW)
		return built.Model
	end)
	return viewport
end

function Portraits.CreateLazyList(scroller: ScrollingFrame): LazyList
	local waiting: { [GuiObject]: () -> () } = {}
	local scheduled = false

	local function check()
		scheduled = false
		if next(waiting) == nil or scroller.AbsoluteSize.Y < 1 then
			return
		end
		local top = scroller.AbsolutePosition.Y - PRELOAD_PIXELS
		local bottom = scroller.AbsolutePosition.Y + scroller.AbsoluteSize.Y + PRELOAD_PIXELS
		local ready: { () -> () } = {}
		for card, build in waiting do
			if not card.Parent then
				waiting[card] = nil
			elseif
				card.Visible
				and card.AbsoluteSize.Y > 0
				and card.AbsolutePosition.Y < bottom
				and card.AbsolutePosition.Y + card.AbsoluteSize.Y > top
			then
				waiting[card] = nil
				table.insert(ready, build)
			end
		end
		for _, build in ready do
			build()
		end
	end
	-- Layouts settle a frame after cards are added
	local function schedule()
		if not scheduled then
			scheduled = true
			task.delay(0.05, check)
		end
	end
	scroller:GetPropertyChangedSignal("CanvasPosition"):Connect(schedule)
	scroller:GetPropertyChangedSignal("AbsoluteSize"):Connect(schedule)
	scroller:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(schedule)
	return {
		Add = function(card: GuiObject, build: () -> ())
			waiting[card] = build
			schedule()
		end,
		Clear = function()
			table.clear(waiting)
		end,
		Refresh = schedule,
	}
end

return table.freeze(Portraits)
