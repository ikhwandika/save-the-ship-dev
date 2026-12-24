--!strict
-- FishPuff (V2.2): Swells and deflates Pufferfish tagged "FishPuff" near the camera.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Config = require(script.Parent:WaitForChild("FishingConfig"))

local FishPuff = {}

local TAG = "FishPuff"

type Fish = {
	slim: Vector3,
	full: Vector3,
	shown: Vector3,
	at: Vector3,
	k: number,
	vel: number,
	born: number,
	live: boolean,
}
local fish: { [BasePart]: Fish } = {}

local function add(inst: Instance)
	if not inst:IsA("BasePart") or fish[inst] then
		return
	end
	local slim = inst:GetAttribute("PuffSlim")
	if typeof(slim) ~= "Vector3" then
		return
	end
	fish[inst] = { slim = slim, full = inst.Size, shown = inst.Size, at = Vector3.one, k = 1, vel = 0, born = 0, live = false }
end

local function step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local c = Config.Puff
	local eye, now = cam.CFrame.Position, os.clock()
	dt = math.min(dt, 1 / 30)
	for part, f in fish do
		if not part:IsDescendantOf(workspace) or (part.Position - eye).Magnitude > c.Range then
			f.live = false
			continue
		end
		if not f.live then
			f.live, f.born, f.k, f.vel = true, now, 0, 0
		end
		if part.Size ~= f.shown then
			f.full = part.Size / f.at
		end
		local t = (now - f.born + c.SlimTime - c.FirstPuff) % (c.SlimTime + c.FullTime)
		local goal = if t >= c.SlimTime then 1 else 0
		local w, damp = 6, 1
		if goal == 1 then
			w, damp = 24, 0.36
		end
		f.vel += (w * w * (goal - f.k) - 2 * damp * w * f.vel) * dt
		f.k = math.max(f.k + f.vel * dt, -0.1)
		f.at = f.slim:Lerp(Vector3.one, f.k)
		local size = f.full * f.at
		if (size - part.Size).Magnitude > 0.002 then
			part.Size = size
		end
		f.shown = part.Size
	end
end

function FishPuff.start()
	if not Config.Puff.Enabled then
		return
	end
	for _, inst in CollectionService:GetTagged(TAG) do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(inst)
		fish[inst :: BasePart] = nil
	end)
	RunService.PreRender:Connect(step)
end

return FishPuff
