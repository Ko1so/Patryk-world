--!strict
-- [DEV 3] Access to DEV 1's GameEventBus (TEAM_SETUP_PROMPT 2.4). The bus lands in another PR, so
-- the team contract allows an optional require: without it, events stay inside this module.

type Handler = (...any) -> ()

local localHandlers: { [string]: { Handler } } = {}

local busModule = script.Parent:FindFirstChild("GameEventBus")
local bus: any = if busModule then (require :: any)(busModule) else nil

local EventBusBridge = {}

function EventBusBridge.Connect(topic: string, handler: Handler): () -> ()
	if bus then
		return bus.Connect(topic, handler)
	end
	local list = localHandlers[topic]
	if not list then
		list = {}
		localHandlers[topic] = list
	end
	table.insert(list, handler)
	return function()
		local index = table.find(list, handler)
		if index then
			table.remove(list, index)
		end
	end
end

function EventBusBridge.Fire(topic: string, ...: any)
	if bus then
		bus.Fire(topic, ...)
		return
	end
	for _, handler in table.clone(localHandlers[topic] or {}) do
		task.spawn(handler, ...)
	end
end

return table.freeze(EventBusBridge)
