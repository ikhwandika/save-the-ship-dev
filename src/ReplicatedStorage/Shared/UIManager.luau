--!strict
-- UIManager (CR-05): Single 1920x1080 UIScale policy + DeviceSafeInsets + exclusive bottom-center Modal Stack.

local Workspace = game:GetService("Workspace")

local UIManager = {}

local _scales: { UIScale } = {}
local _modals: { [string]: () -> () } = {}
local _activeModal: string? = nil
local _boundCamera = false

local function computeScale(): number
	local cam = Workspace.CurrentCamera
	if not cam then
		return 1
	end
	local vp = cam.ViewportSize
	if vp.X <= 0 or vp.Y <= 0 then
		return 1
	end
	return math.clamp(math.min(vp.X / 1920, vp.Y / 1080), 0.58, 1.12)
end

local function refreshAllScales()
	local s = computeScale()
	for _, uiScale in ipairs(_scales) do
		if uiScale.Parent then
			uiScale.Scale = s
		end
	end
end

function UIManager.RegisterScreenGui(gui: ScreenGui)
	if not gui then
		return
	end
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local uiScale = gui:FindFirstChildOfClass("UIScale")
	if not uiScale then
		uiScale = Instance.new("UIScale")
		uiScale.Parent = gui
	end
	uiScale.Scale = computeScale()
	table.insert(_scales, uiScale)

	if not _boundCamera then
		_boundCamera = true
		local vpConn: RBXScriptConnection? = nil
		local function bindCam(cam: Camera?)
			if vpConn then
				vpConn:Disconnect()
				vpConn = nil
			end
			if cam then
				vpConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(refreshAllScales)
				refreshAllScales()
			end
		end
		bindCam(Workspace.CurrentCamera)
		Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			bindCam(Workspace.CurrentCamera)
		end)
	end
end

local _modalListeners: { (boolean) -> () } = {}

function UIManager.RegisterModal(modalId: string, closeFn: () -> ())
	_modals[modalId] = closeFn
end

function UIManager.OnModalStateChanged(cb: (boolean) -> ()): () -> ()
	table.insert(_modalListeners, cb)
	return function()
		local idx = table.find(_modalListeners, cb)
		if idx then
			table.remove(_modalListeners, idx)
		end
	end
end

local function emitModalState()
	local isOpen = _activeModal ~= nil
	for _, cb in ipairs(_modalListeners) do
		task.spawn(cb, isOpen)
	end
end

function UIManager.NotifyModalOpened(modalId: string)
	if _activeModal and _activeModal ~= modalId then
		local closeFn = _modals[_activeModal]
		if closeFn then
			closeFn()
		end
	end
	_activeModal = modalId
	emitModalState()
end

function UIManager.NotifyModalClosed(modalId: string)
	if _activeModal == modalId then
		_activeModal = nil
		emitModalState()
	end
end

function UIManager.IsAnyModalOpen(): boolean
	return _activeModal ~= nil
end

return UIManager
