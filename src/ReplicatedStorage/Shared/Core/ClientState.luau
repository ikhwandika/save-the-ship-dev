--!strict
-- ClientState: Local-only reactive state store for client controllers (replaces client-side Player:SetAttribute).

local Signal = require(script.Parent:WaitForChild("Signal"))

export type Connection = Signal.Connection
export type ChangeCallback = (newValue: any, oldValue: any) -> ()

local ClientState = {}

local _store: { [string]: any } = {}
local _signals: { [string]: Signal.Signal<any, any> } = {}

local function getOrCreateSignal(key: string): Signal.Signal<any, any>
	local sig = _signals[key]
	if not sig then
		sig = Signal.new()
		_signals[key] = sig
	end
	return sig
end

function ClientState.Get(key: string): any
	return _store[key]
end

function ClientState.Set(key: string, value: any): boolean
	local oldValue = _store[key]
	if oldValue == value then
		return false
	end
	_store[key] = value
	local sig = _signals[key]
	if sig then
		sig:Fire(value, oldValue)
	end
	return true
end

function ClientState.OnChanged(key: string, fn: ChangeCallback): Signal.Connection
	return getOrCreateSignal(key):Connect(fn)
end

function ClientState.Observe(key: string, fn: ChangeCallback): Signal.Connection
	local conn = getOrCreateSignal(key):Connect(fn)
	local current = _store[key]
	if current ~= nil then
		local ok, err = pcall(fn, current, nil)
		if not ok then
			warn(string.format("[ClientState] Observe initial callback error for '%s': %s", key, tostring(err)))
		end
	end
	return conn
end

function ClientState.Reset(keys: { string }?)
	if keys ~= nil then
		for _, key in ipairs(keys) do
			ClientState.Set(key, nil)
		end
		return
	end

	local existingKeys: { string } = {}
	for key in pairs(_store) do
		table.insert(existingKeys, key)
	end
	for _, key in ipairs(existingKeys) do
		ClientState.Set(key, nil)
	end
end

return ClientState
