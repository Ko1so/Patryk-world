--!strict
-- M18: covers the screen while the stage and the game change places, and uncovers it again. With the pieces of
-- HatchVeil when the show wants them, else (and with reduced motion) with the flat cover of HatchView.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HatchModels = require(Shared:WaitForChild("Utils"):WaitForChild("HatchModels"))
local HatchAudio = require(script.Parent:WaitForChild("HatchAudio"))
local HatchStage = require(script.Parent:WaitForChild("HatchStage"))
local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))
local HatchVeil = require(script.Parent:WaitForChild("HatchVeil"))
local HatchView = require(script.Parent:WaitForChild("HatchView"))

export type Way = "In" | "Out"

type Cover = {
	Palette: HatchTypes.Palette,
	Veil: HatchVeil.Veil?,
	Phase: HatchVeil.Phase,
	From: number,
	IsClosed: boolean,
}

local STEP_NAME = "HatchVeil"
-- Behind the step of the director, which moves the camera
local STEP_PRIORITY = Enum.RenderPriority.Last.Value + 2
local FADE_IN_SECONDS = 0.14
local FADE_OUT_SECONDS = 0.24

type Noise = { Name: string, Speed: number?, Volume: number? }
local SOUNDS: { [string]: { [HatchVeil.Phase]: Noise } } = {
	Glass = {
		Closing = { Name = "GlassClonk", Volume = 0.8 },
		Opening = { Name = "GlassRain", Volume = 0.7 },
		Breaking = { Name = "GlassShatter", Volume = 0.9 },
	},
	Pieces = {
		Closing = { Name = "FlutterMany", Volume = 0.8 },
		Breaking = { Name = "FlutterMany", Volume = 0.8, Speed = 1.15 },
	},
}

local cover: Cover? = nil

local HatchCover = {}

local function draw(now: Cover)
	local camera = Workspace.CurrentCamera
	local veil = now.Veil
	if not camera or not veil then
		return
	end
	local size = camera.ViewportSize
	local alpha = math.clamp((os.clock() - now.From) / HatchVeil.Seconds[now.Phase], 0, 1)
	if alpha >= 1 and not now.IsClosed then
		HatchCover.Drop()
		return
	end
	veil:Draw(now.Phase, alpha, {
		CF = camera.CFrame,
		Fov = camera.FieldOfView,
		Aspect = size.X / math.max(size.Y, 1),
	})
end

local function begin(now: Cover, phase: HatchVeil.Phase): number
	now.Phase, now.From = phase, os.clock()
	local veil = now.Veil
	local noise = if veil then SOUNDS[veil.Style] and SOUNDS[veil.Style][phase] else nil
	if noise then
		HatchAudio.Play(noise.Name, { Speed = noise.Speed, Volume = noise.Volume }, nil)
	end
	return HatchVeil.Seconds[phase]
end

function HatchCover.IsClosed(): boolean
	return cover ~= nil and (cover :: Cover).IsClosed
end

-- Takes everything away at once: death, an error, a launch
function HatchCover.Drop()
	RunService:UnbindFromRenderStep(STEP_NAME)
	local now = cover
	cover = nil
	if now and now.Veil then
		now.Veil:Destroy()
	end
end

-- Covers the picture. Returns the seconds until nothing can be seen any more, and whether pieces do it.
-- When the last show left its cover closed, the next one simply uses it.
function HatchCover.Close(
	way: Way,
	palette: HatchTypes.Palette,
	spec: HatchTypes.VeilSpec?,
	packs: { HatchModels.PackDef },
	quality: number
): (number, boolean)
	if HatchCover.IsClosed() then
		return 0, (cover :: Cover).Veil ~= nil
	end
	HatchCover.Drop()
	local veil: HatchVeil.Veil? = nil
	if spec and spec.Style ~= "Fade" and not GuiService.ReducedMotionEnabled then
		local layer = HatchStage.NewLayer()
		local ok, made = pcall(
			HatchVeil.New,
			layer,
			spec,
			palette,
			function(name: string): HatchTypes.ModelDef?
				for _, pack in packs do
					if pack[name] and HatchModels.HasMeshes(pack[name]) then
						return pack[name]
					end
				end
				return nil
			end,
			quality
		)
		if ok and made then
			veil = made
		else
			layer.Destroy()
			if not ok then
				warn(`[Hatch] the veil cannot be built: {made}`)
			end
		end
	end
	local now: Cover = {
		Palette = palette,
		Veil = veil,
		Phase = "Closing",
		From = os.clock(),
		IsClosed = true,
	}
	cover = now
	if not veil then
		HatchView.CoverIn(palette.Cover, palette.Dark, FADE_IN_SECONDS)
		return FADE_IN_SECONDS, false
	end
	local seconds = begin(now, if way == "In" then "Closing" else "Breaking")
	RunService:BindToRenderStep(STEP_NAME, STEP_PRIORITY, function()
		local ok, problem = pcall(draw, now)
		if not ok then
			warn(`[Hatch] the veil stopped: {problem}`)
			HatchCover.Drop()
		end
	end)
	return seconds, true
end

-- Uncovers what is behind it now. Returns the seconds until the cover is gone.
function HatchCover.Open(way: Way): number
	local now = cover
	if not now then
		return 0
	end
	now.IsClosed = false
	if now.Veil then
		return begin(now, if way == "In" then "Opening" else "Falling")
	end
	cover = nil
	-- Closing the view took the flat cover away with everything else
	HatchView.Open()
	HatchView.CoverIn(now.Palette.Cover, now.Palette.Dark, 0)
	HatchView.CoverOut(FADE_OUT_SECONDS)
	return FADE_OUT_SECONDS
end

return HatchCover
