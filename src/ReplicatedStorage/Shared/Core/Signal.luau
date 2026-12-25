--!strict
-- Signal: Lightweight, pure-Luau, re-entrancy-safe event signal (zero BindableEvent).

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

export type Signal<T...> = {
	Connect: (self: Signal<T...>, fn: (T...) -> ()) -> Connection,
	Once: (self: Signal<T...>, fn: (T...) -> ()) -> Connection,
	Wait: (self: Signal<T...>) -> T...,
	Fire: (self: Signal<T...>, T...) -> (),
	DisconnectAll: (self: Signal<T...>) -> (),
	Destroy: (self: Signal<T...>) -> (),
}

-- Pooled coroutine runner so yielding or erroring listeners never block sibling listeners.
local freeRunnerThread: thread? = nil

local function acquireRunnerThreadAndCallEventHandler(fn: (...any) -> (), ...: any)
	local acquiredRunnerThread = freeRunnerThread
	freeRunnerThread = nil
	local ok, err = pcall(fn, ...)
	if not ok then
		warn("[Signal] Listener error:", tostring(err))
	end
	freeRunnerThread = acquiredRunnerThread
end

local function runEventHandlerInFreeThread(...: any)
	acquireRunnerThreadAndCallEventHandler(...)
	while true do
		acquireRunnerThreadAndCallEventHandler(coroutine.yield())
	end
end

type InternalConnection = {
	Connected: boolean,
	_signal: any,
	_fn: (...any) -> (),
	_next: InternalConnection?,
	Disconnect: (self: InternalConnection) -> (),
}

local ConnectionMT = {}
ConnectionMT.__index = ConnectionMT

function ConnectionMT.Disconnect(self: InternalConnection)
	if not self.Connected then
		return
	end
	self.Connected = false

	local sig = self._signal
	if not sig then
		return
	end
	self._signal = nil

	if sig._head == self then
		sig._head = self._next
	else
		local prev: InternalConnection? = sig._head
		while prev and prev._next ~= self do
			prev = prev._next
		end
		if prev then
			prev._next = self._next
		end
	end
	self._next = nil
end

local Signal = {}
Signal.__index = Signal

function Signal.new<T...>(): Signal<T...>
	local self = setmetatable({
		_head = nil :: InternalConnection?,
		_waiters = {} :: { [thread]: boolean },
		_destroyed = false,
	}, Signal)
	return (self :: any) :: Signal<T...>
end

function Signal.Connect(self: any, fn: (...any) -> ()): Connection
	assert(type(fn) == "function", "[Signal] Connect expects a function")
	local conn: InternalConnection = setmetatable({
		Connected = not self._destroyed,
		_signal = if self._destroyed then nil else self,
		_fn = fn,
		_next = nil :: InternalConnection?,
	}, ConnectionMT) :: any

	if not self._destroyed then
		conn._next = self._head
		self._head = conn
	end

	return (conn :: any) :: Connection
end

function Signal.Once(self: any, fn: (...any) -> ()): Connection
	assert(type(fn) == "function", "[Signal] Once expects a function")
	local conn: Connection
	conn = self:Connect(function(...: any)
		conn:Disconnect()
		fn(...)
	end)
	return conn
end

function Signal.Wait(self: any): ...any
	if self._destroyed then
		return
	end
	local waitingCoroutine = coroutine.running()
	self._waiters[waitingCoroutine] = true
	local conn: Connection
	conn = self:Connect(function(...: any)
		conn:Disconnect()
		self._waiters[waitingCoroutine] = nil
		task.spawn(waitingCoroutine, ...)
	end)
	return coroutine.yield()
end

function Signal.Fire(self: any, ...: any)
	if self._destroyed then
		return
	end

	-- Snapshot active listeners first for deterministic re-entrancy safety.
	local snapshot: { InternalConnection } = {}
	local node: InternalConnection? = self._head
	while node do
		table.insert(snapshot, node)
		node = node._next
	end

	for i = 1, #snapshot do
		local conn = snapshot[i]
		if conn.Connected then
			if not freeRunnerThread then
				freeRunnerThread = coroutine.create(runEventHandlerInFreeThread)
			end
			task.spawn(freeRunnerThread :: thread, conn._fn, ...)
		end
	end
end

function Signal.DisconnectAll(self: any)
	local node: InternalConnection? = self._head
	self._head = nil
	while node do
		local nextNode = node._next
		node.Connected = false
		node._signal = nil
		node._next = nil
		node = nextNode
	end
	if self._waiters then
		local current = coroutine.running()
		for waiter in pairs(self._waiters) do
			self._waiters[waiter] = nil
			if waiter ~= current and coroutine.status(waiter) == "suspended" then
				pcall(task.cancel, waiter)
			end
		end
	end
end

function Signal.Destroy(self: any)
	if self._destroyed then
		return
	end
	self._destroyed = true
	self:DisconnectAll()
end

return Signal
