--!strict
-- UIManager (CR-05): Single 1920x1080 UIScale policy + DeviceSafeInsets + exclusive bottom-center Modal Stack.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Core = script.Parent.Parent:WaitForChild("Core")
local CameraInputController = require(Core:WaitForChild("CameraInputController"))

local UIManager = {}

local _scales: { UIScale } = {}
local _modals: { [string]: () -> () } = {}
local _modalAllowButtonB: { [string]: boolean } = {}
local _modalAllowPreempt: { [string]: boolean } = {}
local _activeModal: string? = nil
local _lastButtonBModalCloseAt = 0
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
	for i = #_scales, 1, -1 do
		local uiScale = _scales[i]
		if uiScale and uiScale.Parent then
			uiScale.Scale = s
		else
			table.remove(_scales, i)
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

function UIManager.RegisterModal(modalId: string, closeFn: () -> (), allowButtonBClose: boolean?, allowPreempt: boolean?)
	_modals[modalId] = closeFn
	_modalAllowButtonB[modalId] = if allowButtonBClose ~= nil then allowButtonBClose else true
	_modalAllowPreempt[modalId] = if allowPreempt ~= nil then allowPreempt else true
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

function UIManager.NotifyModalOpened(modalId: string): boolean
	if _activeModal and _activeModal ~= modalId then
		if _modalAllowPreempt[_activeModal] == false then
			local intrudeClose = _modals[modalId]
			if intrudeClose then
				task.defer(intrudeClose)
			end
			return false
		end
		local prevId = _activeModal
		_activeModal = modalId
		local closeFn = _modals[prevId]
		if closeFn then
			closeFn()
		end
	else
		_activeModal = modalId
	end
	emitModalState()
	return true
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

function UIManager.WasModalClosedThisFrame(): boolean
	return (os.clock() - _lastButtonBModalCloseAt) < 0.08
end

function UIManager.FocusModal(firstSelectable: GuiObject?)
	if not RunService:IsClient() then
		return
	end
	if not CameraInputController.IsGamepadInput() then
		return
	end
	if firstSelectable and firstSelectable.Parent and firstSelectable.Visible and firstSelectable.Selectable then
		task.defer(function()
			if firstSelectable.Parent and firstSelectable.Visible and CameraInputController.IsGamepadInput() then
				GuiService.SelectedObject = firstSelectable
			end
		end)
	end
end

function UIManager.ClearModalFocus()
	if not RunService:IsClient() then
		return
	end
	if GuiService.SelectedObject ~= nil then
		GuiService.SelectedObject = nil
	end
end

if RunService:IsClient() then
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if input.KeyCode ~= Enum.KeyCode.ButtonB then
			return
		end
		if _activeModal == nil then
			return
		end
		if gameProcessed and UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		local activeId = _activeModal
		if _modalAllowButtonB[activeId] == false then
			return
		end
		local closeFn = _modals[activeId]
		_lastButtonBModalCloseAt = os.clock()
		_activeModal = nil
		if closeFn then
			closeFn()
		end
		UIManager.ClearModalFocus()
		emitModalState()
	end)
end

return UIManager
