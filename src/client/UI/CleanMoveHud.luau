--!strict
-- M20-01: answers good play during the run. Each obstacle beaten without a mistake pops a short word
-- above the egg chip, counts up a streak and plays a note that climbs with it. A hit ends the streak.
-- It only shows what MovementController.CleanMoved reports: no rewards are decided here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local ParkourEngine = script.Parent.Parent:WaitForChild("ParkourEngine")
local CameraEngine = require(ParkourEngine:WaitForChild("CameraEngine") :: ModuleScript)
local MovementController = require(ParkourEngine:WaitForChild("MovementController") :: ModuleScript)
local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

local WORDS: { [string]: string } = {
	Jump = "CLEAN JUMP!",
	Slide = "CLEAN SLIDE!",
	WallKick = "WALL KICK!",
	Bounce = "SKY ROUTE!",
	Hazard = "DODGED!",
	Dodge = "HARE DODGED!",
}
local SHOW_SECONDS = 0.8
local FADE_INFO = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local POP_INFO = TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
-- Clear of the egg chip (72 px high with its margin) and of the runner's feet
local BOTTOM_OFFSET = 92
local CENTER_PHONE = 0.41
local MILESTONE = 5
-- Major pentatonic, so any two notes in a row sound right
local NOTES = { 1, 9 / 8, 5 / 4, 3 / 2, 5 / 3, 2 }

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local label: TextLabel? = nil
local labelStroke: UIStroke? = nil
local popScale: UIScale? = nil
local note: Sound? = nil
local streak = 0
local token = 0

local function getColor(count: number): Color3
	if count >= MILESTONE * 2 then
		return Theme.Tones.Gold.Top
	elseif count >= MILESTONE then
		return Theme.Tones.Lime.Top
	end
	return Theme.Tones.Cyan.Top
end

local function playNote(count: number)
	if note and localPlayer:GetAttribute("SfxMuted") ~= true then
		note.PlaybackSpeed = NOTES[math.min(count, #NOTES)]
		note.TimePosition = 0
		note:Play()
	end
end

local function show(text: string, color: Color3)
	local currentLabel, currentScale, stroke = label, popScale, labelStroke
	if not currentLabel or not currentScale then
		return
	end
	token += 1
	local shown = token
	currentLabel.Text = text
	currentLabel.TextColor3 = color
	currentLabel.TextTransparency = 0
	if stroke then
		stroke.Transparency = 0
	end
	currentLabel.Visible = true
	currentScale.Scale = 1.35
	TweenService:Create(currentScale, POP_INFO, { Scale = 1 }):Play()
	task.delay(SHOW_SECONDS, function()
		if shown ~= token then
			return
		end
		TweenService:Create(currentLabel, FADE_INFO, { TextTransparency = 1 }):Play()
		if stroke then
			TweenService:Create(stroke, FADE_INFO, { Transparency = 1 }):Play()
		end
	end)
end

local function endStreak()
	streak = 0
end

local function onCleanMove(kind: string)
	if kind == "Hit" then
		endStreak()
		return
	end
	local word = WORDS[kind]
	if not word or not MovementController.GetTelemetry().InRunZone then
		return
	end
	streak += 1
	show(if streak > 1 then string.format("%s x%d", word, streak) else word, getColor(streak))
	playNote(streak)
	if streak % MILESTONE == 0 then
		CameraEngine.TriggerFovPunch(6, 0.35)
	end
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuCleanMoveHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 12
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	globalJanitor:Add(gui)

	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Size = UDim2.fromOffset(420, 40)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	local holderScale = Instance.new("UIScale")
	holderScale.Parent = holder

	local text = Instance.new("TextLabel")
	text.Name = "CleanMove"
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.Position = UDim2.fromScale(0.5, 0.5)
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Theme.Fonts.Title
	text.Text = ""
	text.TextSize = 36
	text.Visible = false
	text.Parent = holder
	Theme.AddTextOutline(text, 3)
	label = text
	labelStroke = text:FindFirstChildOfClass("UIStroke")
	local pop = Instance.new("UIScale")
	pop.Parent = text
	popScale = pop

	HudMode.ObserveScale(gui, function(scale, screen)
		holderScale.Scale = scale
		local onPhone = HudMode.IsTouch() and HudMode.IsLow(screen)
		holder.Position =
			UDim2.new(if onPhone then CENTER_PHONE else 0.5, 0, 1, -BOTTOM_OFFSET * scale)
	end)
end

local CleanMoveHud = {
	Order = 59,
}

function CleanMoveHud.GetStreak(): number
	return streak
end

function CleanMoveHud.Init()
	local sound = Instance.new("Sound")
	sound.Name = "PupuCleanMove"
	sound.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	sound.Volume = 0.35
	sound.Parent = SoundService
	globalJanitor:Add(sound)
	note = sound
end

function CleanMoveHud.Start()
	build()
	globalJanitor:Add(MovementController.CleanMoved:Connect(onCleanMove))
	-- Every egg starts its own streak
	globalJanitor:Add(localPlayer:GetAttributeChangedSignal("CarriedEggRarity"):Connect(endStreak))
end

function CleanMoveHud.Cleanup()
	globalJanitor:Cleanup()
end

return table.freeze(CleanMoveHud)
