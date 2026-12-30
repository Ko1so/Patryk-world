--!strict
-- M19-04: the short live line on every lobby station's sign ("UPGRADE READY!", "2:31").
-- Pure helper (no Init/Start). Anyone may set a station's line; StationStatusController shows it.

export type Status = {
	Text: string,
	-- Ready: something to do here right now. Timer: counts down. Info: good to know.
	Kind: "Ready" | "Timer" | "Info",
}

type Callback = (station: string, status: Status?) -> ()

local statuses: { [string]: Status } = {}
local callbacks: { [number]: Callback } = {}
local nextCallbackId = 0

local StationStatus = {}

function StationStatus.Get(station: string): Status?
	return statuses[station]
end

-- `station` is a key of LobbyLayoutConfig.Signs or Boards; nil hides the line
function StationStatus.Set(station: string, status: Status?)
	local old = StationStatus.Get(station)
	if old and status and old.Text == status.Text and old.Kind == status.Kind or old == status then
		return
	end
	if status then
		statuses[station] = status
	else
		statuses[station] = nil
	end
	for _, callback in callbacks do
		callback(station, status)
	end
end

-- Runs now for every line there is and then on every change. Returns the function that stops it.
function StationStatus.Observe(callback: Callback): () -> ()
	nextCallbackId += 1
	local id = nextCallbackId
	callbacks[id] = callback
	for station, status in statuses do
		callback(station, status)
	end
	return function()
		callbacks[id] = nil
	end
end

return table.freeze(StationStatus)
