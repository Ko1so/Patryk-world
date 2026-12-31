-- Stress test of the hatch system. Runs on the CLIENT during a playtest in the local test place:
--   eval_client_runtime: return require(game.ReplicatedStorage.HatchTests.hatch_client:Clone())
-- then read the runtime logs with the filter "[HatchTest]".
-- Attributes on ReplicatedStorage: HatchTestEgg and HatchTestPet pick the egg, HatchTestPart runs one part only:
-- "skip" (15 s), "multi" (15 s), "row" (30 s, 20 hatches) or "death" (8 s).
-- Every line ends with "clean" when the game got everything back.
local Store = game:GetService("ReplicatedStorage")
local EGG = Store:GetAttribute("HatchTestEgg") or "Sample"
local PET = Store:GetAttribute("HatchTestPet") or "Comet Fennec"
local PART = Store:GetAttribute("HatchTestPart")

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local P = Players.LocalPlayer
local Hatch = P.PlayerScripts.Client.Hatch
local Director = require(Hatch.HatchDirector)
local View = require(Hatch.HatchView)
View.HideCard()
local front = P.PlayerGui.HatchFront

local function say(text)
	print("[HatchTest] " .. text)
end

local function hatch(chance, count, extra)
	for i = 1, count or 1 do
		local request = {
			EggRarity = EGG,
			PetName = PET,
			BaseName = PET,
			PetRarity = EGG,
			Chance = if i == 1 then chance else 0.5,
			CashPerSec = 1234,
			IsNew = i == 1,
			IsHuge = false,
			IsSecret = false,
		}
		for key, value in extra or {} do
			request[key] = value
		end
		Director.Queue(request)
	end
end

local function leftovers()
	local camera = workspace.CurrentCamera
	local bad = {}
	local function check(ok, name)
		if not ok then
			table.insert(bad, name)
		end
	end
	check(not workspace:FindFirstChild("HatchStage"), "stage")
	check(not P.PlayerGui:FindFirstChild("HatchInput"), "input")
	check(camera.CameraType == Enum.CameraType.Custom, "camera type")
	check(math.abs(camera.FieldOfView - 70) < 0.5, "fov " .. camera.FieldOfView)
	check(not Lighting:FindFirstChild("HatchBloom"), "bloom")
	check(not Lighting:FindFirstChild("HatchColor"), "colour")
	check(P.PlayerGui.PupuLobbyDock.Enabled, "dock hidden")
	check(game:GetService("ProximityPromptService").Enabled, "prompts off")
	check(game:GetService("GuiService").TouchControlsEnabled, "touch off")
	check(P:GetAttribute("CinematicSilence") == nil, "music off")
	check(not P.PlayerGui.HatchBack.Enabled, "hatch screen open")
	return if #bad == 0 then "clean" else "LEFT: " .. table.concat(bad, ", ")
end

local function idle(seconds)
	local deadline = os.clock() + seconds
	while Director.IsBusy() and os.clock() < deadline do
		task.wait(0.05)
	end
	task.wait(0.5)
	return leftovers()
end

local function card(seconds)
	local deadline = os.clock() + seconds
	while not front.Card.Visible and os.clock() < deadline do
		task.wait()
	end
	return front.Card.Visible
end

-- Without meshes or a show module the director falls back to a plain card. Every check below would then pass while
-- nothing was tested, so the run stops here instead.
local function hasShow()
	hatch(0.005)
	local deadline = os.clock() + 6
	while not workspace:FindFirstChild("HatchStage") and os.clock() < deadline do
		task.wait()
	end
	local found = workspace:FindFirstChild("HatchStage") ~= nil
	Director.Stop()
	idle(5)
	return found
end

local parts = {}

function parts.skip()
	for _, at in { 0.6, 0.9, 1.3, 1.9 } do
		hatch(0.5)
		task.wait(at)
		View.OnTap()
		local from = os.clock()
		local shown = card(3)
		local took = os.clock() - from
		task.wait(0.6)
		View.OnTap()
		say(
			string.format(
				"common, tap at %.1f s: card=%s after %.2f s, %s",
				at,
				tostring(shown),
				took,
				idle(5)
			)
		)
	end

	hatch(0.005)
	task.wait(1.6)
	View.OnTap()
	task.wait(0.4)
	local warned = front.Skip.Hint.Visible and not front.Card.Visible
	View.OnTap()
	local skipped = card(1)
	task.wait(0.6)
	View.OnContinue()
	say(`legendary: first tap only warns={warned}, second skips={skipped}, {idle(5)}`)

	hatch(0.005)
	task.wait(1.6)
	View.OnSkip()
	skipped = card(1)
	task.wait(0.6)
	View.OnContinue()
	say(`legendary: button skips={skipped}, {idle(5)}`)

	hatch(0.05)
	local deadline = os.clock() + 6
	while os.clock() < deadline and Director.IsBusy() do
		View.OnTap()
		task.wait(0.03)
	end
	say(`tapping all the time: {idle(6)}`)
end

function parts.multi()
	hatch(0.5)
	task.wait(1.2)
	hatch(0.05)
	task.wait(0.4)
	hatch(0.5)
	local shows = 0
	local deadline = os.clock() + 30
	while Director.IsBusy() and os.clock() < deadline do
		View.OnSkip()
		if card(1) then
			shows += 1
			task.wait(0.55)
			View.OnContinue()
			task.wait(0.4)
		end
	end
	say(`hatches during a hatch: {shows} shows (expected 2), {idle(5)}`)

	hatch(0.5, 8)
	task.wait(3.2)
	say(
		`8 at once: card={front.Card.Visible}, parts on stage={#workspace.HatchStage:GetChildren()}`
	)
	View.OnContinue()
	say(`8 at once: {idle(5)}`)

	-- A show that breaks in the middle
	hatch(0.05)
	task.wait(1.5)
	workspace.HatchStage:Destroy()
	say(`stage destroyed in the middle: {idle(12)}`)

	-- Launch or run while the show plays
	hatch(0.05)
	task.wait(1.5)
	P:SetAttribute("InRunZone", true)
	local HudMode = require(P.PlayerScripts.Client.UI.HudMode)
	task.wait(0.4)
	local mode = HudMode.Get()
	P:SetAttribute("InRunZone", nil)
	say(`left the lobby ({mode}): {idle(5)}`)
end

function parts.row()
	local before = #game:GetService("SoundService"):GetDescendants()
	local memory = game:GetService("Stats"):GetTotalMemoryUsageMb()
	local worst, frames, slow = 0, 0, 0
	local watch = game:GetService("RunService").RenderStepped:Connect(function(dt)
		frames += 1
		worst = math.max(worst, dt)
		if dt > 1 / 30 then
			slow += 1
		end
	end)
	for i = 1, 20 do
		hatch(if i % 5 == 0 then 0.05 else 0.5)
		task.wait(0.8)
		View.OnSkip()
		card(4)
		task.wait(0.5)
		View.OnContinue()
		idle(4)
	end
	watch:Disconnect()
	say(
		string.format(
			"20 in a row: %s, sound objects %d -> %d, memory %.0f -> %.0f MB, worst frame %.0f ms, %d of %d frames over 33 ms",
			leftovers(),
			before,
			#game:GetService("SoundService"):GetDescendants(),
			memory,
			game:GetService("Stats"):GetTotalMemoryUsageMb(),
			worst * 1000,
			slow,
			frames
		)
	)
end

function parts.death()
	-- Death in the middle, then the hatch that waited for the respawn
	hatch(0.05)
	task.wait(1.6)
	P.Character.Humanoid.Health = 0
	task.wait(0.6)
	say(`died in the middle: stage gone={workspace:FindFirstChild("HatchStage") == nil}`)
	hatch(0.5)
	task.wait(0.5)
	say(`hatch while dead waits={Director.IsBusy()}`)
	P.CharacterAdded:Wait()
	local shown = card(12)
	task.wait(0.6)
	View.OnContinue()
	say(
		`after the respawn it plays={shown}, {idle(5)}, camera on the new character={workspace.CurrentCamera.CameraSubject == P.Character:FindFirstChildOfClass(
			"Humanoid"
		)}`
	)
end

task.spawn(function()
	if not hasShow() then
		say(`FAIL: {EGG} has no show in this place, only the plain card played. DONE`)
		return
	end
	for _, name in { "skip", "multi", "row", "death" } do
		if not PART or PART == name then
			parts[name]()
		end
	end
	say("DONE")
end)
return "started"
