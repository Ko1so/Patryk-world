--!strict
-- Centralized, strict-typed cleanup container (zero memory leaks on respawn / PlayerRemoving).

export type CleanupItem =
	RBXScriptConnection
	| Instance
	| () -> ()
	| thread
	| { Destroy: (any) -> () }
	| { Disconnect: (any) -> () }
	| { Cleanup: (any) -> () }

export type Janitor = {
	Add: <T>(self: Janitor, item: T, methodName: string?, index: any?) -> T,
	Get: (self: Janitor, index: any) -> any?,
	Remove: (self: Janitor, index: any) -> Janitor,
	Cleanup: (self: Janitor) -> (),
	Destroy: (self: Janitor) -> (),
}

type StoredEntry = {
	Item: any,
	MethodName: string?,
}

type JanitorInternal = Janitor & {
	_entries: { [any]: StoredEntry },
	_cleaning: boolean,
	_nextId: number,
}

local JanitorClass = {}
JanitorClass.__index = JanitorClass

local function disposeEntry(entry: StoredEntry)
	local item = entry.Item
	local itemType = typeof(item)

	if itemType == "RBXScriptConnection" then
		(item :: RBXScriptConnection):Disconnect()
	elseif itemType == "Instance" then
		if (item :: Instance).Parent ~= nil then
			(item :: Instance):Destroy()
		end
	elseif itemType == "function" then
		(item :: () -> ())()
	elseif itemType == "thread" then
		if coroutine.running() ~= item then
			pcall(task.cancel, item :: thread)
		end
	elseif itemType == "table" then
		local methodName = entry.MethodName
		if methodName and typeof((item :: any)[methodName]) == "function" then
			(item :: any)[methodName](item)
		elseif typeof((item :: any).Destroy) == "function" then
			(item :: any):Destroy()
		elseif typeof((item :: any).Cleanup) == "function" then
			(item :: any):Cleanup()
		elseif typeof((item :: any).Disconnect) == "function" then
			(item :: any):Disconnect()
		end
	end
end

function JanitorClass.new(): Janitor
	local self: any = setmetatable({
		_entries = {},
		_cleaning = false,
		_nextId = 0,
	}, JanitorClass)
	return self :: Janitor
end

function JanitorClass.Add<T>(self: Janitor, item: T, methodName: string?, index: any?): T
	local internal = self :: JanitorInternal
	local key = index
	if key == nil then
		internal._nextId += 1
		key = internal._nextId
	elseif internal._entries[key] ~= nil then
		self:Remove(key)
	end

	internal._entries[key] = {
		Item = item,
		MethodName = methodName,
	}
	return item
end

function JanitorClass.Get(self: Janitor, index: any): any?
	local internal = self :: JanitorInternal
	local entry = internal._entries[index]
	return if entry then entry.Item else nil
end

function JanitorClass.Remove(self: Janitor, index: any): Janitor
	local internal = self :: JanitorInternal
	local entry = internal._entries[index]
	if entry then
		internal._entries[index] = nil
		disposeEntry(entry)
	end
	return self
end

function JanitorClass.Cleanup(self: Janitor)
	local internal = self :: JanitorInternal
	if internal._cleaning then
		return
	end
	internal._cleaning = true

	local snapshot = internal._entries
	internal._entries = {}

	for _, entry in snapshot do
		disposeEntry(entry)
	end

	internal._cleaning = false
end

function JanitorClass.Destroy(self: Janitor)
	self:Cleanup()
end

return table.freeze(JanitorClass)
