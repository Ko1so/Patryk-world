--!strict
-- [DEV 3] Client side of the live events (Order = 73): HUD countdown, plaza timer board, sky tint,
-- falling Kapustochka meteors, the giant deadpan Patrik and the sponsor avatar's hover.
-- Reads the Workspace attributes published by GlobalEventScheduler. Everything here is local.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GlobalEventConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("GlobalEventConfig") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)
local UIFolder = script.Parent.Parent:WaitForChild("UI")
local MonetizationUi = require(UIFolder:WaitForChild("MonetizationUi") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)

type Meteor = {
	Core: Part,
	Shell: Part,
	Trail: Trail,
	Burst: ParticleEmitter,
	Position: Vector3,
	Velocity: Vector3,
	GroundY: number,
	State: "Idle" | "Falling" | "Landed",
	StateUntil: number,
}

local METEOR_POOL_SIZE = 8
local METEOR_INTERVAL_SECONDS = 0.45
local METEOR_SPAWN_HEIGHT = 170
local METEOR_FALL_SPEED = 120
local METEOR_MIN_DISTANCE = 25
local METEOR_MAX_DISTANCE = 110
local METEOR_LANDED_SECONDS = 0.9
local HIDDEN_POSITION = Vector3.new(0, -4000, 0)
local GIANT_SCALE = 9
local GIANT_OFFSET = Vector3.new(0, 110, 520)
local PHONK_BEATS_PER_SECOND = 130 / 60

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local eventJanitor = Janitor.new()
local rng = Random.new()
local pillFrame: Frame? = nil
local pillLabel: TextLabel? = nil
local pillStroke: UIStroke? = nil
local boardLabels: { [Instance]: { Title: TextLabel, Countdown: TextLabel, Detail: TextLabel } } =
	{}

local GlobalEventController = {
	Order = 73,
}

local function getRootPosition(): Vector3?
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function makeEffectPart(
	name: string,
	size: number,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Position = HIDDEN_POSITION
	return part
end

local function createMeteor(folder: Folder): Meteor
	local core = makeEffectPart("MeteorCore", 4.2, Color3.fromRGB(150, 255, 96), Enum.Material.Neon)
	local shell =
		makeEffectPart("MeteorLeaves", 5.6, Color3.fromRGB(58, 176, 62), Enum.Material.ForceField)
	shell.Parent = folder
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, 1.9, 0)
	top.Parent = core
	local bottom = Instance.new("Attachment")
	bottom.Position = Vector3.new(0, -1.9, 0)
	bottom.Parent = core
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 226, 84), Color3.fromRGB(70, 230, 90))
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.Lifetime = 0.55
	trail.LightEmission = 1
	trail.Enabled = false
	trail.Parent = core
	local burst = Instance.new("ParticleEmitter")
	burst.Color = ColorSequence.new(Color3.fromRGB(255, 226, 84), Color3.fromRGB(92, 240, 120))
	burst.Size = NumberSequence.new(1.6, 0)
	burst.Lifetime = NumberRange.new(0.5, 0.9)
	burst.Speed = NumberRange.new(16, 34)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.LightEmission = 1
	burst.Rate = 0
	burst.Parent = core
	core.Parent = folder
	return {
		Core = core,
		Shell = shell,
		Trail = trail,
		Burst = burst,
		Position = HIDDEN_POSITION,
		Velocity = Vector3.zero,
		GroundY = 0,
		State = "Idle",
		StateUntil = 0,
	}
end

local function startMeteorShower()
	local folder = Instance.new("Folder")
	folder.Name = "LocalMeteors"
	folder.Parent = Workspace
	eventJanitor:Add(folder)

	local meteors: { Meteor } = {}
	local parts: { BasePart } = {}
	local frames: { CFrame } = {}
	for index = 1, METEOR_POOL_SIZE do
		local meteor = createMeteor(folder)
		meteors[index] = meteor
		parts[index * 2 - 1] = meteor.Core
		parts[index * 2] = meteor.Shell
		frames[index * 2 - 1] = CFrame.new(HIDDEN_POSITION)
		frames[index * 2] = CFrame.new(HIDDEN_POSITION)
	end
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { folder }
	local nextSpawnAt = 0

	eventJanitor:Add(RunService.PreRender:Connect(function(dt: number)
		local now = os.clock()
		if now >= nextSpawnAt then
			nextSpawnAt = now + METEOR_INTERVAL_SECONDS
			local origin = getRootPosition()
			for _, meteor in meteors do
				if meteor.State == "Idle" and origin then
					local angle = rng:NextNumber(0, math.pi * 2)
					local distance = rng:NextNumber(METEOR_MIN_DISTANCE, METEOR_MAX_DISTANCE)
					local target = origin
						+ Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
					local slant =
						Vector3.new(rng:NextNumber(-0.35, 0.35), -1, rng:NextNumber(-0.35, 0.35))
					local start = target - slant * METEOR_SPAWN_HEIGHT
					local hit =
						Workspace:Raycast(start, slant * METEOR_SPAWN_HEIGHT * 1.4, rayParams)
					meteor.GroundY = if hit then hit.Position.Y else origin.Y - 3
					meteor.Velocity = slant * METEOR_FALL_SPEED
					meteor.Position = start
					meteor.State = "Falling"
					meteor.Trail:Clear()
					meteor.Trail.Enabled = true
					break
				end
			end
		end

		for index, meteor in meteors do
			if meteor.State == "Falling" then
				meteor.Position += meteor.Velocity * dt
				if meteor.Position.Y <= meteor.GroundY + 1.5 then
					meteor.Position =
						Vector3.new(meteor.Position.X, meteor.GroundY + 1.5, meteor.Position.Z)
					meteor.State = "Landed"
					meteor.StateUntil = now + METEOR_LANDED_SECONDS
					meteor.Burst:Emit(26)
				end
			elseif meteor.State == "Landed" and now >= meteor.StateUntil then
				meteor.State = "Idle"
				meteor.Trail.Enabled = false
				meteor.Position = HIDDEN_POSITION
			end
			local cframe = CFrame.new(meteor.Position)
				* CFrame.Angles(now * 5 + index, now * 3, index)
			frames[index * 2 - 1] = cframe
			frames[index * 2] = cframe
		end
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end))
end

local function buildGiantPatrik(): Model?
	local world = Workspace:FindFirstChild("World")
	local lobby = if world then world:FindFirstChild("Lobby") else nil
	local monument = if lobby then lobby:FindFirstChild("HeroBunnyMonument") else nil
	if not monument or not monument:IsA("Model") then
		return nil
	end
	local giant = monument:Clone()
	giant.Name = "GiantPatrik"
	for _, tag in CollectionService:GetTags(giant) do
		CollectionService:RemoveTag(giant, tag)
	end
	for _, item in giant:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanTouch = false
			item.CanQuery = false
			item.CastShadow = false
			if string.find(item.Name, "Plinth", 1, true) then
				item:Destroy()
			end
		elseif
			item:IsA("ProximityPrompt")
			or item:IsA("ParticleEmitter")
			or item:IsA("Light")
			or item:IsA("LayerCollector")
			or item:IsA("Highlight")
			or item:IsA("Sound")
		then
			item:Destroy()
		end
	end
	giant:ScaleTo(giant:GetScale() * GIANT_SCALE)
	return giant
end

local function startPhonkSky()
	local giant = buildGiantPatrik()
	if giant then
		giant.Parent = Workspace
		eventJanitor:Add(giant)
	end
	eventJanitor:Add(RunService.PreRender:Connect(function()
		local now = os.clock()
		local beat = 1 - (now * PHONK_BEATS_PER_SECOND) % 1
		Workspace:SetAttribute("PhonkBeatBrightnessPulse", beat * beat * 0.05)
		local origin = getRootPosition()
		if giant and origin then
			-- Stays on the horizon wherever the player is, staring at them
			local position = Vector3.new(origin.X, 0, origin.Z) + GIANT_OFFSET
			giant:PivotTo(CFrame.lookAt(position, origin))
		end
	end))
end

local function applyEvent()
	eventJanitor:Cleanup()
	Workspace:SetAttribute("PhonkBeatBrightnessPulse", 0)
	local id = Workspace:GetAttribute("GlobalEventId")
	local def = if typeof(id) == "string" then GlobalEventConfig.GetById(id) else nil
	if not def then
		return
	end
	if def.Id == GlobalEventConfig.MeteorId then
		startMeteorShower()
	else
		startPhonkSky()
	end
end

local function updateCountdown()
	local now = Workspace:GetServerTimeNow()
	local activeId = Workspace:GetAttribute("GlobalEventId")
	local active = if typeof(activeId) == "string" then GlobalEventConfig.GetById(activeId) else nil
	local nextDef, nextAt = GlobalEventConfig.GetNextAfter(now)
	local shown = active or nextDef

	local text: string
	local detail = shown.Summary
	if active then
		local endsAt = Workspace:GetAttribute("GlobalEventEndsAt")
		local remaining = if typeof(endsAt) == "number" then endsAt - now else 0
		text = string.format(
			"%s %s LIVE · %s",
			active.Icon,
			active.DisplayName,
			MonetizationUi.FormatTime(remaining)
		)
		local sponsor = Workspace:GetAttribute("GlobalEventSponsor")
		if typeof(sponsor) == "string" and sponsor ~= "" then
			detail = "THANK YOU " .. string.upper(sponsor) .. "!"
		end
	else
		text = string.format(
			"%s %s IN %s",
			nextDef.Icon,
			nextDef.DisplayName,
			MonetizationUi.FormatTime(nextAt - now)
		)
	end

	if pillLabel and pillStroke then
		pillLabel.Text = text
		pillStroke.Color = shown.AccentColor
	end
	for _, labels in boardLabels do
		labels.Title.Text = if active then "LIVE NOW" else "NEXT GLOBAL EVENT"
		labels.Countdown.Text = text
		labels.Countdown.TextColor3 = shown.AccentColor
		labels.Detail.Text = detail
	end
end

local function bindBoard(board: Instance)
	local surface = board:FindFirstChildWhichIsA("SurfaceGui", true)
	if not surface then
		return
	end
	local title = surface:FindFirstChild("Title", true)
	local countdown = surface:FindFirstChild("Countdown", true)
	local detail = surface:FindFirstChild("Detail", true)
	if
		title
		and title:IsA("TextLabel")
		and countdown
		and countdown:IsA("TextLabel")
		and detail
		and detail:IsA("TextLabel")
	then
		boardLabels[board] = { Title = title, Countdown = countdown, Detail = detail }
	end
end

local function buildPill()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuGlobalEventHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 12
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	janitor:Add(gui)

	local pill = Instance.new("Frame")
	pill.Name = "EventCountdown"
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Position = UDim2.new(0.5, 0, 0, 14)
	pill.Size = UDim2.fromOffset(344, 36)
	pill.BorderSizePixel = 0
	pill.Visible = localPlayer:GetAttribute("IsInFTUE") ~= true
	pill.Parent = gui
	pillFrame = pill
	Theme.AddCorner(pill, 12)
	Theme.AddGradient(pill, Theme.Palette.CardBgTop, Theme.Palette.CardBgBottom, 90)
	pillStroke = Theme.AddBorderStroke(pill, Theme.Palette.LimeTop, 2.6, 0)
	pillLabel = MonetizationUi.Label(pill, {
		Text = "",
		Size = UDim2.new(1, -20, 1, -8),
		Position = UDim2.fromOffset(10, 4),
	})
	if pillLabel then
		local tSize = Instance.new("UITextSizeConstraint")
		tSize.MinTextSize = 11
		tSize.MaxTextSize = 18
		tSize.Parent = pillLabel
	end

	-- [DEV 1] M14-01: Never overlap FTUEObjectiveCard at top-center while player is in 60s FTUE!
	janitor:Add(localPlayer:GetAttributeChangedSignal("IsInFTUE"):Connect(function()
		if pillFrame then
			pillFrame.Visible = localPlayer:GetAttribute("IsInFTUE") ~= true
		end
	end))
end

function GlobalEventController.Init()
	buildPill()
end

function GlobalEventController.Start()
	for _, board in CollectionService:GetTagged("GlobalEventBoard") do
		bindBoard(board)
	end
	janitor:Add(CollectionService:GetInstanceAddedSignal("GlobalEventBoard"):Connect(bindBoard))
	janitor:Add(
		CollectionService:GetInstanceRemovedSignal("GlobalEventBoard"):Connect(function(board)
			boardLabels[board] = nil
		end)
	)

	janitor:Add(Workspace:GetAttributeChangedSignal("GlobalEventEndsAt"):Connect(function()
		-- The scheduler sets the id right after the end time; wait for both.
		task.defer(applyEvent)
	end))
	applyEvent()

	janitor:Add(task.spawn(function()
		while true do
			updateCountdown()
			-- Wake right after each whole server second so the timer never skips
			task.wait(1 - Workspace:GetServerTimeNow() % 1 + 0.02)
		end
	end))

	local avatar: Model? = nil
	janitor:Add(Workspace.ChildAdded:Connect(function(child: Instance)
		if child.Name == "EventSponsorAvatar" and child:IsA("Model") then
			avatar = child
		end
	end))
	local existing = Workspace:FindFirstChild("EventSponsorAvatar")
	if existing and existing:IsA("Model") then
		avatar = existing
	end
	janitor:Add(RunService.PreRender:Connect(function()
		local model = avatar
		if not model then
			return
		end
		if not model.Parent then
			avatar = nil
			return
		end
		local baseY = model:GetAttribute("BaseY")
		if typeof(baseY) == "number" then
			local now = os.clock()
			local pivot = model:GetPivot().Position
			model:PivotTo(
				CFrame.new(pivot.X, baseY + math.sin(now * 0.9) * 4, pivot.Z)
					* CFrame.Angles(0, math.sin(now * 0.35) * 0.35, 0)
			)
		end
	end))
end

function GlobalEventController.Cleanup()
	eventJanitor:Cleanup()
	janitor:Cleanup()
end

return table.freeze(GlobalEventController)
