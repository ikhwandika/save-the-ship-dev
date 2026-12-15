--!strict
-- NavigationService (VS-02a): server-authoritative helm, throttle and guided corridor (GDI-L2-Q02).
-- Owns ship X/Z/heading/speed. One helmsman at a time; unattended ship holds a guided course.
-- Heading convention: yaw 0 = bow toward -Z, yaw > 0 turns toward -X (port). steer +1 = turn right (starboard).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShipConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ShipConfig"))

local NavigationService = {}

export type NavState = {
	X: number,
	Z: number,
	Yaw: number,
	Speed: number,
	Throttle: number,
	Progress: number,
	Lateral: number,
	Helmsman: string,
}

local _x = 0
local _z = 0
local _yaw = 0
local _speed = 0
local _throttle: number = ShipConfig.DefaultThrottle
local _steer = 0
local _helmsman: Player? = nil
local _helmPart: BasePart? = nil
local _prompt: ProximityPrompt? = nil
local _saved: { WalkSpeed: number, JumpHeight: number, JumpPower: number }? = nil
local _lastInputAt: { [Player]: number } = {}

local function maxThrottle(): number
	return #ShipConfig.ThrottleSpeeds - 1
end

local function updatePrompt()
	local prompt = _prompt
	if not prompt then
		return
	end
	local helmsman = _helmsman
	prompt.ActionText = if helmsman then "Leave the Helm" else "Take the Helm"
	prompt.ObjectText = if helmsman then "Helm: " .. helmsman.DisplayName else "Ship's Wheel"
end

local function releaseHelm()
	local player = _helmsman
	_helmsman = nil
	_steer = 0
	if player then
		player:SetAttribute("VS02_IsHelmsman", false)
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local saved = _saved
		if humanoid and saved then
			humanoid.WalkSpeed = saved.WalkSpeed
			humanoid.JumpHeight = saved.JumpHeight
			humanoid.JumpPower = saved.JumpPower
		end
	end
	_saved = nil
	updatePrompt()
end

local function canHoldHelm(player: Player): boolean
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local helm = _helmPart
	if not (character and humanoid and hrp and helm and hrp:IsA("BasePart")) then
		return false
	end
	if humanoid.Health <= 0 or character:GetAttribute("VS01_Ragdolled") == true then
		return false
	end
	return (hrp.Position - helm.Position).Magnitude <= ShipConfig.HelmMaxDistance
end

local function acquireHelm(player: Player)
	if not canHoldHelm(player) then
		return
	end
	local character = player.Character :: Model
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	_saved = { WalkSpeed = humanoid.WalkSpeed, JumpHeight = humanoid.JumpHeight, JumpPower = humanoid.JumpPower }
	humanoid.WalkSpeed = 0
	humanoid.JumpHeight = 0
	humanoid.JumpPower = 0
	_helmsman = player
	_steer = 0
	player:SetAttribute("VS02_IsHelmsman", true)
	updatePrompt()
end

local function onPromptTriggered(player: Player)
	if _helmsman == player then
		releaseHelm()
	elseif _helmsman == nil then
		acquireHelm(player)
	end
end

function NavigationService.Init(remotesFolder: Folder)
	local existing = remotesFolder:FindFirstChild("VS02_HelmInput")
	local remote: RemoteEvent
	if existing and existing:IsA("RemoteEvent") then
		remote = existing
	else
		remote = Instance.new("RemoteEvent")
		remote.Name = "VS02_HelmInput"
		remote.Parent = remotesFolder
	end

	remote.OnServerEvent:Connect(function(player: Player, steer: any, throttle: any)
		if player ~= _helmsman then
			return
		end
		if typeof(steer) ~= "number" or typeof(throttle) ~= "number" then
			return
		end
		if steer ~= steer or throttle ~= throttle then
			return
		end
		local now = os.clock()
		if now - (_lastInputAt[player] or 0) < ShipConfig.HelmInputMinInterval then
			return
		end
		_lastInputAt[player] = now
		_steer = math.clamp(steer, -1, 1)
		_throttle = math.clamp(math.floor(throttle + 0.5), 0, maxThrottle())
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		_lastInputAt[player] = nil
		if _helmsman == player then
			releaseHelm()
		end
	end)
end

-- Called every time the vessel is (re)built: wires the "Take the Helm" prompt onto the helm console collider.
function NavigationService.AttachVessel(vessel: Model)
	local colliders = vessel:FindFirstChild("Colliders")
	local helm = if colliders then colliders:FindFirstChild("Col_HelmConsole") else nil
	if not (helm and helm:IsA("BasePart")) then
		warn("[NavigationService] Col_HelmConsole missing; helm prompt not created.")
		return
	end
	_helmPart = helm

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HelmPrompt"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = helm
	prompt.Triggered:Connect(onPromptTriggered)
	_prompt = prompt
	updatePrompt()
end

function NavigationService.Reset()
	releaseHelm()
	_x = 0
	_z = 0
	_yaw = 0
	_throttle = ShipConfig.DefaultThrottle
	_speed = ShipConfig.ThrottleSpeeds[_throttle + 1]
	_steer = 0
end

function NavigationService.GetSpeed(): number
	return _speed
end

function NavigationService.Step(dt: number): NavState
	local helmsman = _helmsman
	if helmsman and (helmsman.Parent == nil or not canHoldHelm(helmsman)) then
		releaseHelm()
		helmsman = nil
	end

	local targetSpeed: number = ShipConfig.ThrottleSpeeds[_throttle + 1]
	local accel = ShipConfig.NavAccel * dt
	if _speed < targetSpeed then
		_speed = math.min(targetSpeed, _speed + accel)
	else
		_speed = math.max(targetSpeed, _speed - accel)
	end

	local half = ShipConfig.CorridorHalfWidth
	local edgeFrac = math.abs(_x) / half
	local yawRate = 0
	if helmsman then
		-- steer +1 = right = negative yaw; slower ship turns slower (min 25%)
		yawRate = -_steer * math.rad(ShipConfig.MaxTurnRateDeg) * math.clamp(_speed / 12, 0.25, 1.25)
	end

	-- Guided Course: unattended ship steers back to the centerline; helmsman only gets a nudge near the edge.
	local guide = 0
	if not helmsman then
		guide = 1
	elseif edgeFrac > 0.8 then
		guide = math.clamp((edgeFrac - 0.8) / 0.2, 0, 1) * 1.5
	end
	if guide > 0 then
		local desired = math.clamp(_x * 0.008, -math.rad(30), math.rad(30))
		yawRate += math.clamp(desired - _yaw, -1, 1) * math.rad(ShipConfig.GuideTurnRateDeg) * guide
	end

	local maxHeading = math.rad(ShipConfig.MaxHeadingDeg)
	_yaw = math.clamp(_yaw + yawRate * dt, -maxHeading, maxHeading)

	_x += -math.sin(_yaw) * _speed * dt
	_z += -math.cos(_yaw) * _speed * dt

	local hardLimit = half + 10
	if math.abs(_x) > hardLimit then
		_x = math.sign(_x) * hardLimit
	end

	return {
		X = _x,
		Z = _z,
		Yaw = _yaw,
		Speed = _speed,
		Throttle = _throttle,
		Progress = -_z,
		Lateral = _x,
		Helmsman = if helmsman then helmsman.DisplayName else "",
	}
end

return NavigationService
