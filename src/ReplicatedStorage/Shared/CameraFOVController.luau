--!strict
-- CameraFOVController (V2.2): Single-gate priority FOV arbiter for Workspace.CurrentCamera
-- so Weapon ADS, Sprint, ToolAction, Helm, and CastCamera never fight or overwrite each other.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraFOVController = {}

type LayerEntry = {
	Priority: number,
	Fov: number,
}

local BASE_FOV = 70
local MIN_FOV = 40
local MAX_FOV = 95

local _layers: { [string]: LayerEntry } = {}
local _offsets: { [string]: number } = {}
local _started = false
local _currentFov = BASE_FOV

function CameraFOVController.SetLayer(name: string, priority: number, fov: number)
	if fov ~= fov or math.abs(fov) == math.huge then
		return
	end
	_layers[name] = {
		Priority = priority,
		Fov = math.clamp(fov, MIN_FOV, MAX_FOV),
	}
end

function CameraFOVController.ClearLayer(name: string)
	_layers[name] = nil
end

function CameraFOVController.SetOffset(name: string, offset: number)
	if offset ~= offset or math.abs(offset) == math.huge then
		return
	end
	if math.abs(offset) < 1e-4 then
		_offsets[name] = nil
	else
		_offsets[name] = math.clamp(offset, -20, 20)
	end
end

function CameraFOVController.ClearOffset(name: string)
	_offsets[name] = nil
end

function CameraFOVController.GetTargetFOV(): number
	local bestPriority = -1
	local bestFov = BASE_FOV
	for _, entry in pairs(_layers) do
		if entry.Priority >= bestPriority then
			bestPriority = entry.Priority
			bestFov = entry.Fov
		end
	end
	local offsetSum = 0
	for _, off in pairs(_offsets) do
		offsetSum += off
	end
	return math.clamp(bestFov + offsetSum, MIN_FOV, MAX_FOV)
end

function CameraFOVController.Step(dt: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	-- Do not fight Scriptable cutscenes unless Helm explicitly registered a layer
	if cam.CameraType ~= Enum.CameraType.Custom and _layers["Helm"] == nil then
		return
	end
	local goal = CameraFOVController.GetTargetFOV()
	if _currentFov == 0 then
		_currentFov = cam.FieldOfView
	end
	local alpha = 1 - math.exp(-12 * math.clamp(dt, 1 / 240, 0.1))
	_currentFov += (goal - _currentFov) * alpha
	if math.abs(cam.FieldOfView - _currentFov) > 0.05 then
		cam.FieldOfView = _currentFov
	end
end

function CameraFOVController.Start()
	if _started or not RunService:IsClient() then
		return
	end
	_started = true
	RunService:BindToRenderStep("STS_CameraFOVGate", Enum.RenderPriority.Camera.Value + 2, function(dt: number)
		CameraFOVController.Step(dt)
	end)
end

if RunService:IsClient() then
	CameraFOVController.Start()
end

return CameraFOVController
