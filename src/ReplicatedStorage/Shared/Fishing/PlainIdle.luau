--!strict
-- PlainIdle (V2.2): Fades Roblox animation pack Core/Idle tracks while holding a fishing rod still
-- so RodPose's 2-hand idle pose stays clean.

local Config = require(script.Parent:WaitForChild("FishingConfig"))

local PlainIdle = {}

local FADE_IN, FADE_OUT = 0.3, 0.2
local STILL = 0.8

type State = { char: Model, quiet: { [AnimationTrack]: boolean } }
local states: { [Tool]: State } = {}

local function on(): boolean
	local rod = (Config :: any).Rod
	return rod == nil or rod.PlainIdle ~= false
end

local function wake(st: State)
	for t in st.quiet do
		if t.IsPlaying then
			t:AdjustWeight(1, FADE_OUT)
		end
	end
	table.clear(st.quiet)
end

function PlainIdle.stop(tool: Tool)
	local s = states[tool]
	if s then
		states[tool] = nil
		wake(s)
	end
end

function PlainIdle.step(tool: Tool, char: Model)
	local s = states[tool]
	if s and s.char ~= char then
		PlainIdle.stop(tool)
		s = nil
	end
	if not on() then
		if s then
			PlainIdle.stop(tool)
		end
		return
	end
	if not s then
		s = { char = char, quiet = {} }
		states[tool] = s
	end
	local st = s :: State
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not (hum and animator and root and root:IsA("BasePart")) then
		return
	end
	local v = root.AssemblyLinearVelocity
	local state = hum:GetState()
	local grounded = state == Enum.HumanoidStateType.Running
		or state == Enum.HumanoidStateType.RunningNoPhysics
		or state == Enum.HumanoidStateType.Landed
	local still = grounded and Vector3.new(v.X, 0, v.Z).Magnitude < STILL and hum.MoveDirection.Magnitude < 0.05
	if not still then
		wake(st)
		return
	end
	for _, t in animator:GetPlayingAnimationTracks() do
		if t.WeightTarget > 0.01 and (t.Priority == Enum.AnimationPriority.Core or t.Priority == Enum.AnimationPriority.Idle) then
			t:AdjustWeight(0.0001, FADE_IN)
			st.quiet[t] = true
		end
	end
end

return PlainIdle
