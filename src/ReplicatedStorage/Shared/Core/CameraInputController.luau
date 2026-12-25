--!strict
-- CameraInputController: Cross-place single-writer arbiter for CurrentCamera.CameraType,
-- CurrentCamera.FieldOfView, UserInputService.MouseBehavior, and reactive PreferredInput / ViewportDisplaySize.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Core = Shared:WaitForChild("Core")
local Signal = require(Core:WaitForChild("Signal"))
local Trove = require(Shared:WaitForChild("Core"):WaitForChild("Trove"))

export type InputMode = "Touch" | "Gamepad" | "KeyboardMouse"
export type DisplaySize = "Compact" | "Regular" | "Large"

type CameraTypeLayer = {
	Priority: number,
	Order: number,
	CameraType: Enum.CameraType,
}

type MouseBehaviorLayer = {
	Priority: number,
	Order: number,
	Behavior: Enum.MouseBehavior,
}

type FOVLayer = {
	Priority: number,
	Order: number,
	Fov: number,
}

local Priority = table.freeze({
	Base = 0,
	-- CameraType tiers
	PumpMinigame = 30,
	Helm = 50,
	Cutscene = 90,
	-- MouseBehavior tiers
	WeaponAim = 40,
	HelmMouse = 60,
	Modal = 80,
	-- Structured namespaces for explicit disambiguation
	CameraType = table.freeze({
		Base = 0,
		PumpMinigame = 30,
		Helm = 50,
		Cutscene = 90,
	}),
	MouseBehavior = table.freeze({
		Base = 0,
		WeaponAim = 40,
		Helm = 60,
		Modal = 80,
	}),
})

local BASE_FOV = 70
local MIN_FOV = 40
local MAX_FOV = 95
local RENDER_STEP_NAME = "STS_CameraFOVGate"

local CameraInputController = {}
CameraInputController.Priority = Priority
CameraInputController.OnInputModeChanged = Signal.new() :: Signal.Signal<InputMode, InputMode>
CameraInputController.OnDisplaySizeChanged = Signal.new() :: Signal.Signal<DisplaySize, DisplaySize>

local _initialized = false
local _trove = Trove.new()
local _camTrove = Trove.new()
local _nextOrder = 0

local _camTypeLayers: { [string]: CameraTypeLayer } = {}
local _mouseLayers: { [string]: MouseBehaviorLayer } = {}
local _fovLayers: { [string]: FOVLayer } = {}
local _fovOffsets: { [string]: number } = {}
local _currentFov = BASE_FOV

local _cachedInputMode: InputMode = "KeyboardMouse"
local _cachedDisplaySize: DisplaySize = "Regular"

local function computeInputMode(): InputMode
	local ok, pref = pcall(function()
		return UserInputService.PreferredInput
	end)
	if ok and pref ~= nil then
		if pref == Enum.PreferredInput.Touch then
			return "Touch"
		elseif pref == Enum.PreferredInput.Gamepad then
			return "Gamepad"
		elseif pref == Enum.PreferredInput.KeyboardAndMouse then
			return "KeyboardMouse"
		end
	end

	-- Fallback when PreferredInput is unavailable
	local lastType = UserInputService:GetLastInputType()
	if lastType == Enum.UserInputType.Touch then
		return "Touch"
	elseif string.sub(lastType.Name, 1, 7) == "Gamepad" then
		return "Gamepad"
	end
	return "KeyboardMouse"
end

local function computeDisplaySize(): DisplaySize
	local ok, disp = pcall(function()
		return GuiService.ViewportDisplaySize
	end)
	if ok and disp ~= nil then
		if disp == Enum.DisplaySize.Small then
			return "Compact"
		elseif disp == Enum.DisplaySize.Medium then
			return "Regular"
		elseif disp == Enum.DisplaySize.Large then
			return "Large"
		end
	end

	local cam = Workspace.CurrentCamera
	local width = if cam then cam.ViewportSize.X else 1280
	if width < 720 then
		return "Compact"
	elseif width < 1280 then
		return "Regular"
	end
	return "Large"
end

local function refreshInputMode()
	local nextMode = computeInputMode()
	if nextMode ~= _cachedInputMode then
		local prev = _cachedInputMode
		_cachedInputMode = nextMode
		CameraInputController.OnInputModeChanged:Fire(nextMode, prev)
	end
end

local function refreshDisplaySize()
	local nextSize = computeDisplaySize()
	if nextSize ~= _cachedDisplaySize then
		local prev = _cachedDisplaySize
		_cachedDisplaySize = nextSize
		CameraInputController.OnDisplaySizeChanged:Fire(nextSize, prev)
	end
end

local function resolveCameraType(): Enum.CameraType
	local best: Enum.CameraType = Enum.CameraType.Custom
	local bestPrio = -math.huge
	local bestOrder = -1
	for _, layer in pairs(_camTypeLayers) do
		if layer.Priority > bestPrio or (layer.Priority == bestPrio and layer.Order > bestOrder) then
			best = layer.CameraType
			bestPrio = layer.Priority
			bestOrder = layer.Order
		end
	end
	return best
end

local function applyCameraType()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local target = resolveCameraType()
	if cam.CameraType ~= target then
		cam.CameraType = target
	end
end

local function resolveMouseBehavior(): Enum.MouseBehavior
	local best: Enum.MouseBehavior = Enum.MouseBehavior.Default
	local bestPrio = -math.huge
	local bestOrder = -1
	for _, layer in pairs(_mouseLayers) do
		if layer.Priority > bestPrio or (layer.Priority == bestPrio and layer.Order > bestOrder) then
			best = layer.Behavior
			bestPrio = layer.Priority
			bestOrder = layer.Order
		end
	end
	return best
end

local function applyMouseBehavior()
	if not RunService:IsClient() then
		return
	end
	local target = resolveMouseBehavior()
	if UserInputService.MouseBehavior ~= target then
		UserInputService.MouseBehavior = target
	end
end

local function stepFOV(dt: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	-- Do not fight Scriptable cameras unless Helm, Cutscene, or MiniGame explicitly registered an FOV layer
	if cam.CameraType ~= Enum.CameraType.Custom and _fovLayers["Helm"] == nil and _fovLayers["Cutscene"] == nil and _fovLayers["MiniGame"] == nil then
		_currentFov = 0
		return
	end
	local goal = CameraInputController.GetTargetFOV()
	if _currentFov == 0 then
		_currentFov = cam.FieldOfView
	end
	local alpha = 1 - math.exp(-12 * math.clamp(dt, 1 / 240, 0.1))
	_currentFov += (goal - _currentFov) * alpha
	if math.abs(cam.FieldOfView - _currentFov) > 0.05 then
		cam.FieldOfView = _currentFov
	end
end

local function bindCurrentCamera()
	_camTrove:Clean()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	applyCameraType()
	refreshDisplaySize()
	_camTrove:Connect(cam:GetPropertyChangedSignal("ViewportSize"), refreshDisplaySize)
end

function CameraInputController.Init()
	if _initialized then
		return
	end
	_initialized = true

	_cachedInputMode = computeInputMode()
	_cachedDisplaySize = computeDisplaySize()

	if not RunService:IsClient() then
		return
	end

	pcall(function()
		_trove:Connect(UserInputService:GetPropertyChangedSignal("PreferredInput"), refreshInputMode)
	end)
	pcall(function()
		_trove:Connect(GuiService:GetPropertyChangedSignal("ViewportDisplaySize"), refreshDisplaySize)
	end)
	_trove:Connect(Workspace:GetPropertyChangedSignal("CurrentCamera"), bindCurrentCamera)
	bindCurrentCamera()

	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 2, stepFOV)
	_trove:Add(function()
		pcall(function()
			RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
		end)
	end)
end

function CameraInputController.SetCameraTypeLayer(id: string, priority: number, camType: Enum.CameraType)
	if not _initialized then
		CameraInputController.Init()
	end
	local existing = _camTypeLayers[id]
	if existing and existing.Priority == priority and existing.CameraType == camType then
		applyCameraType()
		return
	end
	_nextOrder += 1
	_camTypeLayers[id] = {
		Priority = priority,
		Order = _nextOrder,
		CameraType = camType,
	}
	applyCameraType()
end

function CameraInputController.ClearCameraTypeLayer(id: string)
	if not _initialized then
		CameraInputController.Init()
	end
	if _camTypeLayers[id] == nil then
		return
	end
	_camTypeLayers[id] = nil
	applyCameraType()
end

function CameraInputController.GetResolvedCameraType(): Enum.CameraType
	return resolveCameraType()
end

function CameraInputController.SetMouseBehaviorLayer(id: string, priority: number, behavior: Enum.MouseBehavior)
	if not _initialized then
		CameraInputController.Init()
	end
	local existing = _mouseLayers[id]
	if existing and existing.Priority == priority and existing.Behavior == behavior then
		applyMouseBehavior()
		return
	end
	_nextOrder += 1
	_mouseLayers[id] = {
		Priority = priority,
		Order = _nextOrder,
		Behavior = behavior,
	}
	applyMouseBehavior()
end

function CameraInputController.ClearMouseBehaviorLayer(id: string)
	if not _initialized then
		CameraInputController.Init()
	end
	if _mouseLayers[id] == nil then
		return
	end
	_mouseLayers[id] = nil
	applyMouseBehavior()
end

function CameraInputController.GetResolvedMouseBehavior(): Enum.MouseBehavior
	return resolveMouseBehavior()
end

function CameraInputController.SetFOVLayer(id: string, priority: number, fov: number)
	if not _initialized then
		CameraInputController.Init()
	end
	if fov ~= fov or math.abs(fov) == math.huge then
		return
	end
	local clamped = math.clamp(fov, MIN_FOV, MAX_FOV)
	local existing = _fovLayers[id]
	if existing and existing.Priority == priority and math.abs(existing.Fov - clamped) < 1e-4 then
		return
	end
	_nextOrder += 1
	_fovLayers[id] = {
		Priority = priority,
		Order = _nextOrder,
		Fov = clamped,
	}
end

function CameraInputController.ClearFOVLayer(id: string)
	if not _initialized then
		CameraInputController.Init()
	end
	_fovLayers[id] = nil
end

function CameraInputController.SetFOVOffset(id: string, offset: number)
	if not _initialized then
		CameraInputController.Init()
	end
	if offset ~= offset or math.abs(offset) == math.huge then
		return
	end
	if math.abs(offset) < 1e-4 then
		_fovOffsets[id] = nil
	else
		_fovOffsets[id] = math.clamp(offset, -20, 20)
	end
end

function CameraInputController.ClearFOVOffset(id: string)
	if not _initialized then
		CameraInputController.Init()
	end
	_fovOffsets[id] = nil
end

function CameraInputController.GetTargetFOV(): number
	local bestPriority = -math.huge
	local bestOrder = -1
	local bestFov = BASE_FOV
	for _, entry in pairs(_fovLayers) do
		if entry.Priority > bestPriority or (entry.Priority == bestPriority and entry.Order > bestOrder) then
			bestPriority = entry.Priority
			bestOrder = entry.Order
			bestFov = entry.Fov
		end
	end
	local offsetSum = 0
	for _, off in pairs(_fovOffsets) do
		offsetSum += off
	end
	return math.clamp(bestFov + offsetSum, MIN_FOV, MAX_FOV)
end

function CameraInputController.GetInputMode(): InputMode
	if not _initialized then
		CameraInputController.Init()
	end
	return _cachedInputMode
end

function CameraInputController.IsTouchInput(): boolean
	return CameraInputController.GetInputMode() == "Touch"
end

function CameraInputController.IsGamepadInput(): boolean
	return CameraInputController.GetInputMode() == "Gamepad"
end

function CameraInputController.GetDisplaySize(): DisplaySize
	if not _initialized then
		CameraInputController.Init()
	end
	return _cachedDisplaySize
end

function CameraInputController.ClearTransientLayers()
	table.clear(_camTypeLayers)
	table.clear(_mouseLayers)
	table.clear(_fovLayers)
	table.clear(_fovOffsets)
	applyCameraType()
	applyMouseBehavior()
end

if RunService:IsClient() then
	CameraInputController.Init()
end

return CameraInputController
