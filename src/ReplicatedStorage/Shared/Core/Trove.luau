--!strict
-- Trove: Round-scoped lifecycle cleanup container (connections, instances, threads, callbacks, Signal connections, nested Troves).

export type Disconnectable = {
	Disconnect: (self: any) -> (),
}

export type Cleanable = {
	Clean: (self: any) -> (),
}

export type Destroyable = {
	Destroy: (self: any) -> (),
}

export type ConnectableSignal = {
	Connect: (self: any, fn: (...any) -> ()) -> Disconnectable,
}

export type CleanupItem =
	RBXScriptConnection
	| Instance
	| thread
	| (() -> ())
	| Disconnectable
	| Cleanable
	| Destroyable

export type Trove = {
	Add: <T>(self: Trove, item: T & CleanupItem) -> T,
	Connect: (self: Trove, signal: RBXScriptSignal | ConnectableSignal, fn: (...any) -> ()) -> any,
	ConnectSignal: (self: Trove, signal: ConnectableSignal, fn: (...any) -> ()) -> Disconnectable,
	AddThread: (self: Trove, fn: (...any) -> (), ...any) -> thread,
	Clean: (self: Trove) -> (),
}

local Trove = {}
Trove.__index = Trove

function Trove.new(): Trove
	local self = setmetatable({
		_items = {} :: { CleanupItem },
	}, Trove)
	return (self :: any) :: Trove
end

function Trove.Add(self: any, item: CleanupItem): any
	table.insert(self._items, item)
	return item
end

function Trove.Connect(self: any, signal: RBXScriptSignal | ConnectableSignal, fn: (...any) -> ()): any
	local conn = (signal :: any):Connect(fn)
	table.insert(self._items, conn)
	return conn
end

function Trove.ConnectSignal(self: any, signal: ConnectableSignal, fn: (...any) -> ()): Disconnectable
	local conn = signal:Connect(fn)
	table.insert(self._items, conn)
	return conn
end

function Trove.AddThread(self: any, fn: (...any) -> (), ...: any): thread
	local threadHandle = task.spawn(fn, ...)
	table.insert(self._items, threadHandle)
	return threadHandle
end

function Trove.Clean(self: any)
	for i = #self._items, 1, -1 do
		local item = self._items[i]
		self._items[i] = nil
		local itemType = typeof(item)
		if itemType == "RBXScriptConnection" then
			(item :: RBXScriptConnection):Disconnect()
		elseif itemType == "Instance" then
			(item :: Instance):Destroy()
		elseif itemType == "thread" then
			local co = item :: thread
			if coroutine.status(co) ~= "dead" then
				pcall(task.cancel, co)
			end
		elseif itemType == "function" then
			local ok, err = pcall(item :: () -> ())
			if not ok then
				warn("[Trove] Cleanup callback error:", tostring(err))
			end
		elseif itemType == "table" then
			local tbl = item :: { [string]: any }
			if type(tbl.Disconnect) == "function" then
				local ok, err = pcall(tbl.Disconnect, tbl)
				if not ok then
					warn("[Trove] Disconnect cleanup error:", tostring(err))
				end
			elseif type(tbl.Clean) == "function" then
				local ok, err = pcall(tbl.Clean, tbl)
				if not ok then
					warn("[Trove] Clean cleanup error:", tostring(err))
				end
			elseif type(tbl.Destroy) == "function" then
				local ok, err = pcall(tbl.Destroy, tbl)
				if not ok then
					warn("[Trove] Destroy cleanup error:", tostring(err))
				end
			end
		end
	end
end

return Trove
