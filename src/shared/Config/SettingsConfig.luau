--!strict
-- M17-02: every player setting. The settings window is drawn from this list, the server only stores
-- values that pass `IsValid`, and only the ones that differ from the default.

export type SettingId =
	"MusicVolume"
	| "SfxVolume"
	| "CameraShake"
	| "SpeedEffects"
	| "ScreenFlashes"
	| "LowDetail"
	| "HudSize"
	| "ScaryScenes"
	| "OtherPets"
	| "MemePopups"

export type SettingValue = boolean | number | string
export type SettingKind = "Slider" | "Toggle" | "Choice"
export type SettingTab = "Sound" | "Screen" | "Game"

export type SettingDef = {
	Id: SettingId,
	Tab: SettingTab,
	Kind: SettingKind,
	Default: SettingValue,
	Label: string,
	Detail: string,
	Icon: string,
	-- Kind "Choice" only
	Options: { { Id: string, Label: string } }?,
}

local LIST: { SettingDef } = table.freeze({
	table.freeze({
		Id = "MusicVolume",
		Tab = "Sound",
		Kind = "Slider",
		Default = 1,
		Label = "Music",
		Detail = "Songs in the lobby, on the track and on the dance pad",
		Icon = "Music",
	}),
	table.freeze({
		Id = "SfxVolume",
		Tab = "Sound",
		Kind = "Slider",
		Default = 1,
		Label = "Sounds",
		Detail = "Steps, hits, eggs, buttons and the hare",
		Icon = "Speaker",
	}),
	table.freeze({
		Id = "HudSize",
		Tab = "Screen",
		Kind = "Choice",
		Default = "Normal",
		Label = "Button size",
		Detail = "Menus and buttons on the screen",
		Icon = "Screen",
		Options = table.freeze({
			table.freeze({ Id = "Small", Label = "SMALL" }),
			table.freeze({ Id = "Normal", Label = "NORMAL" }),
			table.freeze({ Id = "Big", Label = "BIG" }),
		}),
	}),
	table.freeze({
		Id = "LowDetail",
		Tab = "Screen",
		Kind = "Toggle",
		Default = false,
		Label = "Fast mode",
		Detail = "No shadows or glow. Turn on if the game lags",
		Icon = "Bolt",
	}),
	table.freeze({
		Id = "CameraShake",
		Tab = "Screen",
		Kind = "Toggle",
		Default = true,
		Label = "Camera shake",
		Detail = "Hits and big landings shake the camera",
		Icon = "Rocket",
	}),
	table.freeze({
		Id = "SpeedEffects",
		Tab = "Screen",
		Kind = "Toggle",
		Default = true,
		Label = "Speed effects",
		Detail = "Lines and a wider view when you run fast",
		Icon = "Dash",
	}),
	table.freeze({
		Id = "ScreenFlashes",
		Tab = "Screen",
		Kind = "Toggle",
		Default = true,
		Label = "Screen flashes",
		Detail = "Turn off if bright flashes bother you",
		Icon = "Star",
	}),
	table.freeze({
		Id = "ScaryScenes",
		Tab = "Game",
		Kind = "Toggle",
		Default = true,
		Label = "Scary hare scenes",
		Detail = "The close-up when the hare catches you",
		Icon = "Hare",
	}),
	table.freeze({
		Id = "OtherPets",
		Tab = "Game",
		Kind = "Toggle",
		Default = true,
		Label = "Other players' pets",
		Detail = "Hide them to make the game run faster",
		Icon = "Paw",
	}),
	table.freeze({
		Id = "MemePopups",
		Tab = "Game",
		Kind = "Toggle",
		Default = true,
		Label = "Patrik popups",
		Detail = "His comments in the middle of the screen",
		Icon = "Bunny",
	}),
}) :: any

local byId: { [string]: SettingDef } = {}
for _, def in LIST do
	byId[def.Id] = def
end

local SettingsConfig = {
	List = LIST,
	-- HudSize -> how much bigger or smaller the interface is drawn
	HudScales = table.freeze({ Small = 0.88, Normal = 1, Big = 1.14 } :: { [string]: number }),
}

function SettingsConfig.GetById(id: string): SettingDef?
	return byId[id]
end

function SettingsConfig.IsValid(id: unknown, value: unknown): boolean
	local def = if typeof(id) == "string" then byId[id] else nil
	if not def then
		return false
	elseif def.Kind == "Toggle" then
		return typeof(value) == "boolean"
	elseif def.Kind == "Slider" then
		return typeof(value) == "number" and value == value and value >= 0 and value <= 1
	end
	for _, option in def.Options or {} do
		if option.Id == value then
			return true
		end
	end
	return false
end

-- Copies only known, valid values that are not the default. Safe for any saved or sent data.
function SettingsConfig.Sanitize(raw: unknown): { [string]: SettingValue }
	local clean: { [string]: SettingValue } = {}
	if typeof(raw) == "table" then
		for _, def in LIST do
			local value = (raw :: { [string]: unknown })[def.Id]
			if SettingsConfig.IsValid(def.Id, value) and value ~= def.Default then
				clean[def.Id] = value :: SettingValue
			end
		end
	end
	return clean
end

return table.freeze(SettingsConfig)
