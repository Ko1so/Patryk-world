--!strict
-- M17-02: the player's settings on this device (Order = 20). Other modules read them with Get and
-- Observe. A change works at once and is saved shortly after the last one.
-- Must not require other controllers: they all may require this one.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SettingsConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("SettingsConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)

type SettingId = SettingsConfig.SettingId
type SettingValue = SettingsConfig.SettingValue

local SAVE_DELAY_SECONDS = 1.2

local values: { [string]: SettingValue } = {}
local observers: { [string]: { (value: any) -> () } } = {}
local hasLoaded = false
local saveQueued = false
local connection: RBXScriptConnection? = nil

local SettingsController = {
	Order = 20,
}

local function getDefault(id: string): SettingValue
	local def = SettingsConfig.GetById(id)
	assert(def, "Unknown setting " .. id)
	return def.Default
end

local function apply(id: string, value: SettingValue): boolean
	if values[id] == value then
		return false
	end
	values[id] = value
	for _, callback in observers[id] or {} do
		callback(value)
	end
	return true
end

local function queueSave()
	if saveQueued then
		return
	end
	saveQueued = true
	task.delay(SAVE_DELAY_SECONDS, function()
		saveQueued = false
		Remotes.GetEvent(Remotes.EventNames.RequestSaveSettings)
			:FireServer(SettingsConfig.Sanitize(values))
	end)
end

function SettingsController.Get(id: SettingId): any
	return values[id]
end

-- Runs now and on every change
function SettingsController.Observe(id: SettingId, callback: (value: any) -> ())
	local list = observers[id]
	if not list then
		list = {}
		observers[id] = list
	end
	table.insert(list, callback)
	callback(values[id])
end

function SettingsController.Set(id: SettingId, value: SettingValue)
	if SettingsConfig.IsValid(id, value) and apply(id, value) then
		-- The player has decided, so a profile that arrives later must not overrule it
		hasLoaded = true
		queueSave()
	end
end

function SettingsController.Reset()
	for _, def in SettingsConfig.List do
		SettingsController.Set(def.Id, def.Default)
	end
end

-- Flashes and shakes also follow the Roblox menu's own "reduce motion" switch
function SettingsController.AllowsFlashes(): boolean
	return values.ScreenFlashes == true and not GuiService.ReducedMotionEnabled
end

function SettingsController.AllowsShake(): boolean
	return values.CameraShake == true and not GuiService.ReducedMotionEnabled
end

function SettingsController.AllowsSpeedEffects(): boolean
	return values.SpeedEffects == true and not GuiService.ReducedMotionEnabled
end

local function load(profile: unknown)
	if hasLoaded or typeof(profile) ~= "table" then
		return
	end
	hasLoaded = true
	for id, value in SettingsConfig.Sanitize((profile :: { [string]: unknown }).Settings) do
		apply(id, value)
	end
end

function SettingsController.Start()
	local profileRemote = Remotes.WaitForEvent(Remotes.EventNames.ProfileSync, 10)
	if profileRemote then
		connection = profileRemote.OnClientEvent:Connect(load)
	end
	task.spawn(function()
		local requestState = Remotes.GetFunction(Remotes.FunctionNames.RequestInitialState)
		local ok, state = pcall(function()
			return requestState:InvokeServer()
		end)
		if ok and typeof(state) == "table" then
			load((state :: { [string]: unknown }).Profile)
		end
	end)
end

function SettingsController.Cleanup()
	if connection then
		connection:Disconnect()
		connection = nil
	end
end

for _, def in SettingsConfig.List do
	values[def.Id] = getDefault(def.Id)
end

return table.freeze(SettingsController)
