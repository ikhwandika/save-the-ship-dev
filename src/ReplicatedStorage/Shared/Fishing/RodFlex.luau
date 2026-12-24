--!strict
-- RodFlex (V2.2): Blank1..n bone flex spring with deltaShipHorizCF advection (immune to ship velocity).

local FishingConfig = require(script.Parent:WaitForChild("FishingConfig"))

local Flex = {}

local DEFAULT = { Freq = 2.6, Damping = 0.32, Max = 55, Gain = 1.5, Side = 0.45, Sag = 0.03, Wave = 0.012, Twist = 3 }

export type State = {
	c: typeof(DEFAULT),
	headLocal: Vector3,
	len: number,
	w2: { number },
	q: Vector3?,
	v: Vector3,
	lastA: Vector3,
	bend: number,
	yaw: number,
	wave: number,
	waveVel: number,
	roll: number,
	rollVel: number,
}

local function numbers(own: any): typeof(DEFAULT)
	local c = table.clone(DEFAULT)
	for _, from in { FishingConfig.Rod.Flex, own } do
		for k, v in pairs(from or {}) do
			(c :: any)[k] = v
		end
	end
	return c
end

local function inPart(bone: Bone): CFrame
	local cf = bone.CFrame
	local p = bone.Parent
	while p and p:IsA("Bone") do
		cf = p.CFrame * cf
		p = p.Parent
	end
	return cf
end

function Flex.new(handle: BasePart, bones: { Bone }, own: any): State
	local n = #bones
	local first = if n > 0 then inPart(bones[1]).Position else Vector3.zero
	local last = if n > 0 then inPart(bones[n]).Position else Vector3.new(0, 0, -1)
	local axis = if (last - first).Magnitude > 1e-3 then (last - first).Unit else Vector3.new(0, 0, -1)
	local half = handle.Size / 2
	local reach = math.huge
	for _, k in ipairs({ "X", "Y", "Z" }) do
		local a = (axis :: any)[k]
		if math.abs(a) > 1e-3 then
			reach = math.min(reach, ((if a > 0 then (half :: any)[k] else -(half :: any)[k]) - (last :: any)[k]) / a)
		end
	end
	reach = if reach == math.huge then 0.3 else math.max(reach, 0.3)
	local head = last + axis * reach * 0.55
	local w2, mean = {}, 0
	for i = 1, n do
		w2[i] = math.cos(math.pi * (i - 0.5) / n)
		mean += w2[i] / n
	end
	local sum = 0
	for i = 1, n do
		w2[i] -= mean
		sum += math.abs(w2[i])
	end
	for i = 1, n do
		w2[i] *= 2 / math.max(sum, 1e-3)
	end
	return {
		c = numbers(own),
		headLocal = head,
		len = math.max((head - first).Magnitude, 0.5),
		w2 = w2,
		q = nil,
		v = Vector3.zero,
		lastA = Vector3.zero,
		bend = 0,
		yaw = 0,
		wave = 0,
		waveVel = 0,
		roll = 0,
		rollVel = 0,
	}
end

function Flex.advect(f: State, deltaHorizCF: CFrame)
	if f.q then
		f.q = deltaHorizCF:PointToWorldSpace(f.q)
		f.lastA = deltaHorizCF:PointToWorldSpace(f.lastA)
		f.v = deltaHorizCF:VectorToWorldSpace(f.v)
	end
end

function Flex.kick(f: State, velocity: Vector3)
	f.v += velocity
end

function Flex.spin(f: State, roll: number, wave: number?)
	if f.c.Twist > 0 then
		f.rollVel += roll
	end
	f.waveVel += wave or 0
end

function Flex.pull(f: State, degrees: number): number
	return f.len * math.rad(degrees) / math.max(f.c.Gain, 0.01)
end

function Flex.step(f: State, handle: BasePart, bones: { Bone }, weights: { number }, pull: Vector3, dt: number)
	local c = f.c
	local cf = handle.CFrame
	local a = cf:PointToWorldSpace(f.headLocal)
	local q = f.q
	if not q or dt <= 0 or (q - a).Magnitude > f.len * 4 then
		q, f.v, f.lastA = a, Vector3.zero, a
	end
	dt = math.clamp(dt, 1e-4, 0.1)
	local q1: Vector3 = q :: Vector3
	local aVel = (a - f.lastA) / dt
	local w = 2 * math.pi * c.Freq
	local rest = Vector3.new(0, -c.Sag * f.len, 0) + pull
	local n = math.clamp(math.ceil(dt * 240), 1, 24)
	local h = dt / n
	for i = 1, n do
		local goal = f.lastA:Lerp(a, i / n) + rest
		f.v += ((goal - q1) * w * w - (f.v - aVel) * 2 * c.Damping * w) * h
		q1 += f.v * h
	end
	f.lastA = a
	local maxRad = math.rad(c.Max)
	local maxOff = f.len * maxRad / c.Gain
	local off = q1 - a
	if off.Magnitude > maxOff then
		q1 = a + off.Unit * maxOff
		f.v = aVel + (f.v - aVel) * 0.5
	end
	f.q = q1

	local d = cf:VectorToObjectSpace(q1 - a)
	local bend = math.clamp(-d.Y / f.len * c.Gain, -maxRad, maxRad)
	local side = c.Side or 0.45
	local yaw = math.clamp(-d.X / f.len * c.Gain * side, -maxRad * side, maxRad * side)
	local bendVel = math.deg(bend - f.bend) / dt
	local yawVel = (yaw - f.yaw) / dt
	f.bend, f.yaw = bend, yaw

	local waveGoal = math.clamp(-bendVel * c.Wave, -14, 14)
	local ww, wr = 2 * math.pi * 6.5, 2 * math.pi * 1.5
	for _ = 1, n do
		f.waveVel += ((waveGoal - f.wave) * ww * ww - f.waveVel * 2 * 0.25 * ww) * h
		f.wave += f.waveVel * h
		f.rollVel += (-f.roll * wr * wr - f.rollVel * 2 * 0.12 * wr + yawVel * c.Twist) * h
		f.roll += f.rollVel * h
	end
	f.wave = math.clamp(f.wave, -20, 20)
	if math.abs(f.roll) > 0.6 then
		f.roll, f.rollVel = math.sign(f.roll) * 0.6, f.rollVel * 0.4
	end

	local count = #bones
	local s = math.rad(f.wave)
	for i, b in ipairs(bones) do
		local wgt = weights[i] or 0
		local t = CFrame.Angles(-bend * wgt - s * (f.w2[i] or 0), yaw * wgt, 0)
		if i == count then
			t *= CFrame.Angles(0, 0, f.roll)
		end
		b.Transform = t
	end
end

return Flex
