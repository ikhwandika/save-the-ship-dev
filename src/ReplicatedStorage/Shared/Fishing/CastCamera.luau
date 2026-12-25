--!strict
-- CastCamera (V2.2): Routes all fishing FOV offsets through CameraInputController (no direct FieldOfView overwrites).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local function isReducedMotion(): boolean
	local ok, val = pcall(function()
		return GuiService.ReducedMotionEnabled
	end)
	return ok and val == true
end

local Shared = script.Parent.Parent
local Core = Shared:WaitForChild("Core")
local CameraInputController = require(Core:WaitForChild("CameraInputController"))

local localPlayer = Players.LocalPlayer

local CastCamera = {}

type Pulse = { offset: number, inT: number, hold: number, outT: number, inPow: number }
local PULSES: { [string]: Pulse } = {
	Cast = { offset = 6, inT = 0.1, hold = 0.05, outT = 0.45, inPow = 5 },
	Perfect = { offset = 4, inT = 0.08, hold = 0.1, outT = 0.5, inPow = 4 },
	Heave = { offset = 4, inT = 0.09, hold = 0.05, outT = 0.5, inPow = 5 },
	Catch = { offset = -2.5, inT = 0.05, hold = 0.03, outT = 0.35, inPow = 4 },
}
local CHARGE = { offset = -6, sharpness = 4 }

local _started = false
local _startedPulses: { [string]: number } = {}
local _chargeTarget = 0
local _chargeEased = 0
local _lookAt: Vector3? = nil
local _lookSet = 0
local _lookEased = 0
local _lookOn: CFrame? = nil

local function envelope(p: Pulse, age: number): number?
	if age < 0 then
		return 0
	elseif age < p.inT then
		return p.offset * (1 - (1 - age / p.inT) ^ p.inPow)
	elseif age < p.inT + p.hold then
		return p.offset
	elseif age < p.inT + p.hold + p.outT then
		local a = (age - p.inT - p.hold) / p.outT
		return p.offset * (1 - math.sin(a * math.pi / 2))
	end
	return nil
end

function CastCamera.charge(fill: number)
	_chargeTarget = math.clamp(fill, 0, 1)
end

function CastCamera.cast(perfect: boolean)
	local now = os.clock()
	_startedPulses.Cast = now
	if perfect then
		_startedPulses.Perfect = now
	end
end

function CastCamera.pulse(name: string)
	if PULSES[name] then
		_startedPulses[name] = os.clock()
	end
end

function CastCamera.look(at: Vector3?)
	_lookAt, _lookSet = at, os.clock()
end

function CastCamera.reset()
	_chargeTarget = 0
	_chargeEased = 0
	_lookAt = nil
	table.clear(_startedPulses)
	CameraInputController.ClearFOVOffset("CastCamera")
end

function CastCamera.start()
	if _started or not RunService:IsClient() then
		return
	end
	_started = true

	RunService:BindToRenderStep("FishingCastCameraUndo", Enum.RenderPriority.Camera.Value - 1, function()
		local cam = workspace.CurrentCamera
		if localPlayer:GetAttribute("VS02_IsHelmsman") == true or (cam and cam.CameraType == Enum.CameraType.Scriptable) then
			_lookOn = nil
			return
		end
		if cam and _lookOn then
			cam.CFrame *= _lookOn:Inverse()
		end
		_lookOn = nil
	end)

	RunService:BindToRenderStep("FishingCastCamera", Enum.RenderPriority.Camera.Value + 2, function(dt: number)
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		if localPlayer:GetAttribute("VS02_IsHelmsman") == true or cam.CameraType == Enum.CameraType.Scriptable or isReducedMotion() then
			if _lookOn then
				cam.CFrame *= _lookOn:Inverse()
				_lookOn = nil
			end
			_lookEased = 0
			_chargeEased = 0
			table.clear(_startedPulses)
			CameraInputController.ClearFOVOffset("CastCamera")
			return
		end
		local now = os.clock()
		_chargeEased += (_chargeTarget * CHARGE.offset - _chargeEased) * (1 - math.exp(-CHARGE.sharpness * dt))
		local total = _chargeEased
		for name, at in pairs(_startedPulses) do
			local c = envelope(PULSES[name], now - at)
			if c == nil then
				_startedPulses[name] = nil
			else
				total += c
			end
		end
		CameraInputController.SetFOVOffset("CastCamera", total)

		local want = 0
		if _lookAt and now - _lookSet < 0.2 then
			local p = cam.CFrame:PointToObjectSpace(_lookAt)
			if p.Z < -1 then
				local over = math.atan2(p.Y, -p.Z) - math.rad(cam.FieldOfView / 2) * 0.7
				want = math.clamp(over, 0, math.rad(24))
			end
		end
		_lookEased += (want - _lookEased) * (1 - math.exp(-(if want > _lookEased then 6 else 3.5) * dt))
		if _lookEased > 1e-4 then
			_lookOn = CFrame.Angles(_lookEased, 0, 0)
			cam.CFrame *= _lookOn
		end
	end)
end

return CastCamera
