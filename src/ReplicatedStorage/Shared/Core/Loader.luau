--!strict
-- Loader: Deterministic 2-phase (Init -> Start) bootstrapper for Server services & Client controllers.

export type LifecycleModule = {
	Init: ((...any) -> ())?,
	Start: ((...any) -> ())?,
}

export type ModuleEntry = {
	Name: string,
	Module: LifecycleModule,
}

export type ModuleStatus = {
	initialized: boolean,
	started: boolean,
	failed: boolean,
	errorMessage: string?,
}

local Loader = {}

local _statuses: { [string]: ModuleStatus } = {}

function Loader.Bootstrap(entries: { ModuleEntry }, context: any?): { [string]: ModuleStatus }
	local readyForStart: { ModuleEntry } = {}

	-- Phase 1: Synchronous Init in deterministic order.
	for _, entry in ipairs(entries) do
		local status: ModuleStatus = {
			initialized = false,
			started = false,
			failed = false,
			errorMessage = nil,
		}
		_statuses[entry.Name] = status

		local mod = entry.Module
		if type(mod) ~= "table" then
			status.failed = true
			status.errorMessage = "Module entry is not a table"
			warn(string.format("[Loader][Init] %s: %s", entry.Name, status.errorMessage :: string))
			continue
		end

		local initFn = mod.Init
		if type(initFn) == "function" then
			local co = coroutine.create(function()
				initFn(context)
			end)
			local ok, err = coroutine.resume(co)
			if not ok then
				status.failed = true
				status.errorMessage = tostring(err)
				warn(string.format("[Loader][Init] %s: %s", entry.Name, tostring(err)))
				continue
			end
			if coroutine.status(co) ~= "dead" then
				pcall(task.cancel, co)
				status.failed = true
				status.errorMessage = "Yielded during Init()"
				warn(string.format("[Loader][Init] %s yielded during Init(); marking failed. Move yielding work to Start().", entry.Name))
				continue
			end
		end

		status.initialized = true
		table.insert(readyForStart, entry)
	end

	-- Phase 2: Asynchronous Start via task.spawn so yielding loops never block siblings.
	for _, entry in ipairs(readyForStart) do
		local status = _statuses[entry.Name]
		local startFn = entry.Module.Start
		if type(startFn) == "function" then
			status.started = true
			task.spawn(function()
				local ok, err = pcall(startFn, context)
				if not ok then
					status.started = false
					status.failed = true
					status.errorMessage = tostring(err)
					warn(string.format("[Loader][Start] %s: %s", entry.Name, tostring(err)))
				end
			end)
		else
			status.started = true
		end
	end

	return Loader.GetStatus()
end

function Loader.GetStatus(): { [string]: ModuleStatus }
	local snapshot: { [string]: ModuleStatus } = {}
	for name, st in pairs(_statuses) do
		snapshot[name] = {
			initialized = st.initialized,
			started = st.started,
			failed = st.failed,
			errorMessage = st.errorMessage,
		}
	end
	return snapshot
end

return Loader
