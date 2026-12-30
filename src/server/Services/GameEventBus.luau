--!strict
-- [DEV 1] Lightweight Server-Internal Event Bus (Order = 2)
-- Frozen Pub/Sub contract connecting DEV 1 (Gameplay/PvP/FTUE), DEV 2 (Economy/Mutations/Quests)
-- and DEV 3 (Monetization/Season Pass/Global Events/Analytics) with zero circular dependencies!
--
-- Canonical Topics:
--   "HeistExtracted"     -> (player: Player, eggRarity: string, gateTier: number, remainingShields: number, activeEventId: string?)
--   "EggStolen"          -> (thief: Player, victim: Player, eggRarity: string, distanceToGate: number, isClutch: boolean)
--   "PetHatched"         -> (player: Player, petRecord: any)
--   "GlobalEventChanged" -> (eventId: string?, endsAt: number)
--   "PlayerLevelUp"      -> (player: Player, newLevel: number, jumpPowerMultiplier: number)
--   "DailyQuestClaimed"  -> (player: Player, questId: string)

export type EventHandler = (...any) -> ()

local listenersByTopic: { [string]: { EventHandler } } = {}
local initialized = false

local GameEventBus = {
	Order = 2,
}

function GameEventBus.Connect(topic: string, handler: EventHandler): () -> ()
	assert(
		typeof(topic) == "string" and #topic > 0,
		"GameEventBus topic must be a non-empty string"
	)
	assert(typeof(handler) == "function", "GameEventBus handler must be a function")

	local list = listenersByTopic[topic]
	if not list then
		list = {}
		listenersByTopic[topic] = list
	end
	table.insert(list, handler)

	local disconnected = false
	return function()
		if disconnected then
			return
		end
		disconnected = true
		local active = listenersByTopic[topic]
		if not active then
			return
		end
		local idx = table.find(active, handler)
		if idx then
			table.remove(active, idx)
		end
	end
end

function GameEventBus.Fire(topic: string, ...: any)
	local list = listenersByTopic[topic]
	if not list or #list == 0 then
		return
	end
	-- Iterate over a shallow snapshot so handlers can safely Connect/Disconnect during dispatch
	local snapshot = table.clone(list)
	for _, handler in snapshot do
		local ok, err = pcall(handler, ...)
		if not ok then
			warn(string.format("[GameEventBus] Handler error on '%s': %s", topic, tostring(err)))
		end
	end
end

function GameEventBus.GetListenerCount(topic: string): number
	local list = listenersByTopic[topic]
	return if list then #list else 0
end

function GameEventBus.Init()
	if initialized then
		return
	end
	initialized = true
end

function GameEventBus.OnShutdown()
	table.clear(listenersByTopic)
end

return table.freeze(GameEventBus)
