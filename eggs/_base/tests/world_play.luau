--!strict
-- What only a playtest can show of the world shows. Runs on the CLIENT, about two minutes:
--   return require(game.ReplicatedStorage.HatchTests.world_play:Clone())("Common")       -- the egg, by its rarity
-- Then read the client log with the filter "[WorldPlay]". Every line should end with "clean".
-- It plays each tier to its card, then skips and stops in the middle, and compares light, camera, screens and leftovers
-- with the state before. Look yourself at: the own character, the counter, the pane at the beginning and the end, sound.
local Store = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local PromptService = game:GetService("ProximityPromptService")

local Hatch = (Players.LocalPlayer :: any).PlayerScripts.Client.Hatch
local Director = require(Hatch.HatchDirector) :: any
local View = require(Hatch.HatchView) :: any
local EggConfig = require((Store :: any).Shared.Config.EggConfig) :: any
local HatchConfig = require((Store :: any).Shared.Config.HatchConfig) :: any

type State = { [string]: any }
type Seen = {
	Stage: boolean,
	Veil: boolean,
	Actor: string,
	Counter: string,
	Frames: number,
	Slow: number,
	Worst: number,
}

local LIGHT = {
	"Ambient",
	"Brightness",
	"ClockTime",
	"ColorShift_Top",
	"ExposureCompensation",
	"FogEnd",
	"FogStart",
	"OutdoorAmbient",
}
local CHANCE = { Common = 0.3, Rare = 1 / 40, Legendary = 1 / 1001, Secret = 1 / 259987 }

local function say(text: string)
	print("[WorldPlay] " .. text)
end

local function snapshot(): State
	local state: State = {}
	for _, name in LIGHT do
		state["Lighting." .. name] = (Lighting :: any)[name]
	end
	for _, item in Lighting:GetChildren() do
		state["Lighting child " .. item.Name] = if item:IsA("PostEffect")
			then item.Enabled
			elseif item:IsA("Atmosphere") then item.Density
			else true
	end
	for _, gui in (Players.LocalPlayer :: any).PlayerGui:GetChildren() do
		if gui:IsA("ScreenGui") then
			state["screen " .. gui.Name] = gui.Enabled
		end
	end
	local camera = workspace.CurrentCamera :: Camera
	state["camera type"] = camera.CameraType
	state["camera subject"] = camera.CameraSubject
	state["field of view"] = camera.FieldOfView
	state["stage"] = workspace:FindFirstChild("HatchStage", true) ~= nil
	state["veil"] = workspace:FindFirstChild("HatchVeil", true) ~= nil
	state["prompts"] = PromptService.Enabled
	state["touch controls"] = GuiService.TouchControlsEnabled
	state["music off"] = Players.LocalPlayer:GetAttribute("CinematicSilence")
	return state
end

local function same(a: any, b: any): boolean
	if typeof(a) == "number" and typeof(b) == "number" then
		-- The game's own day may go on during the show
		return math.abs(a - b) < 0.3
	end
	return a == b
end

local function compare(before: State): string
	local now = snapshot()
	local bad: { string } = {}
	for name, value in before do
		if not same(value, now[name]) then
			table.insert(bad, `{name}: {value} -> {now[name]}`)
		end
	end
	for name, value in now do
		if before[name] == nil and value then
			table.insert(bad, `{name}: new, {value}`)
		end
	end
	return if #bad == 0 then "clean" else "LEFT: " .. table.concat(bad, "; ")
end

local function waitFor(seconds: number, isDone: () -> boolean): boolean
	local deadline = os.clock() + seconds
	while not isDone() and os.clock() < deadline do
		task.wait()
	end
	return isDone()
end

local function hasCard(): boolean
	return (Players.LocalPlayer :: any).PlayerGui.HatchFront.Card.Visible
end

local function isIdle(): boolean
	return not Director.IsBusy() and workspace:FindFirstChild("HatchVeil", true) == nil
end

local function hatch(egg: string, tier: string, count: number)
	local def = EggConfig.GetByRarity(egg)
	local names: { string } = if def then def.PetNames else { "Comet Fennec" }
	for i = 1, count do
		local name = names[(i - 1) % #names + 1]
		Director.Queue({
			EggRarity = egg,
			PetName = name,
			BaseName = name,
			PetRarity = if def then def.Rarity else egg,
			Chance = if i == 1 then (CHANCE :: any)[tier] else 0.4,
			CashPerSec = 1234,
			IsNew = i == 1,
			IsHuge = false,
			IsSecret = tier == "Secret" and i == 1,
		})
	end
end

-- Watches from the first frame until the returned function is called
local function watch(): () -> Seen
	local seen: Seen = {
		Stage = false,
		Veil = false,
		Actor = "none",
		Counter = "",
		Frames = 0,
		Slow = 0,
		Worst = 0,
	}
	local counter = (Players.LocalPlayer :: any).PlayerGui.HatchFront.Counter
	local connection = RunService.RenderStepped:Connect(function(dt)
		local stage = workspace:FindFirstChild("HatchStage")
		seen.Veil = seen.Veil or workspace:FindFirstChild("HatchVeil") ~= nil
		if not stage then
			return
		end
		seen.Stage = true
		if seen.Actor == "none" and stage:FindFirstChild("HatchActor") then
			seen.Actor = "own avatar"
		end
		if counter.Visible then
			seen.Counter = counter.Number.Text
		end
		seen.Frames += 1
		seen.Worst = math.max(seen.Worst, dt)
		if dt > 1 / 30 then
			seen.Slow += 1
		end
	end)
	return function(): Seen
		connection:Disconnect()
		return seen
	end
end

local function playTier(egg: string, tier: string, count: number)
	local before = snapshot()
	local stop = watch()
	hatch(egg, tier, count)
	local shown = waitFor(20, hasCard)
	task.wait(1.2)
	View.OnContinue()
	waitFor(6, isIdle)
	task.wait(0.4)
	local seen = stop()
	local wanted = if tier == "Common"
		then ""
		else HatchConfig.FormatOdds(1 / (CHANCE :: any)[tier])
	say(
		string.format(
			"%s x%d: stage=%s card=%s veil=%s character=%s counter=%q%s, %d frames, %d over 33 ms, worst %.0f ms, %s",
			tier,
			count,
			tostring(seen.Stage),
			tostring(shown),
			tostring(seen.Veil),
			seen.Actor,
			seen.Counter,
			if seen.Counter == wanted then "" else ` WRONG, expected "{wanted}"`,
			seen.Frames,
			seen.Slow,
			seen.Worst * 1000,
			compare(before)
		)
	)
end

local function breakOff(egg: string, at: number, how: "skip" | "stop")
	local before = snapshot()
	hatch(egg, "Legendary", 1)
	waitFor(6, function()
		return workspace:FindFirstChild("HatchStage") ~= nil
	end)
	task.wait(at)
	local shown = true
	if how == "stop" then
		Director.Stop()
	else
		View.OnSkip()
		shown = waitFor(2, hasCard)
		task.wait(0.6)
		View.OnContinue()
	end
	waitFor(6, isIdle)
	task.wait(0.4)
	say(`Legendary, {how} at {at} s: card={shown}, {compare(before)}`)
end

return function(egg: string?): string
	local key = egg or "Common"
	task.spawn(function()
		Director.Stop()
		-- Builds the screens of the show, so they are part of the state before
		View.HideCard()
		waitFor(5, isIdle)
		for _, tier in { "Common", "Rare", "Legendary", "Secret" } do
			playTier(key, tier, 1)
		end
		playTier(key, "Rare", 8)
		for _, at in { 0.5, 1.5, 3, 5.7, 6.8 } do
			breakOff(key, at, "skip")
		end
		for _, at in { 0.1, 2, 6 } do
			breakOff(key, at, "stop")
		end
		say("DONE")
	end)
	return "started"
end
