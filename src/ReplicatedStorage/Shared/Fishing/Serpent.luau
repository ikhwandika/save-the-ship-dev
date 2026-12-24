--!strict
-- Serpent (V2.2): Real Vanta trail-following spine for Leviathan with deltaShipHorizCF advection.

local Serpent = {}

local STEP = 0.5

type Mesh = { part: BasePart, off: CFrame, bones: { Bone }, jaw: Bone? }

export type Rig = {
	body: BasePart,
	meshes: { Mesh },
	n: number,
	undo: { CFrame },
	gap: { number },
	at: { number },
	long: number,
	scale: number,
	rootIn: CFrame,
	trail: { Vector3 },
	head: Vector3,
	pos: { Vector3 },
	tan: { Vector3 },
	up: { Vector3 },
	frame: { CFrame },
	fresh: boolean,
}

local function spine(part: Instance): ({ Bone }, Bone?)
	local bones: { Bone } = {}
	local root = part:FindFirstChild("Root")
	if not (root and root:IsA("Bone")) then
		return bones, nil
	end
	table.insert(bones, root)
	local at: Instance = root
	while true do
		local nxt = at:FindFirstChild("S" .. #bones)
		if not (nxt and nxt:IsA("Bone")) then
			break
		end
		table.insert(bones, nxt)
		at = nxt
	end
	local jaw = root:FindFirstChild("Jaw")
	return bones, if jaw and jaw:IsA("Bone") then jaw else nil
end

function Serpent.new(body: BasePart, headDown: number, scale: number): Rig?
	local bones, jaw = spine(body)
	local n = #bones
	if n < 4 then
		return nil
	end
	local meshes: { Mesh } = { { part = body, off = CFrame.identity, bones = bones, jaw = jaw } }
	for _, p in ipairs(body:GetDescendants()) do
		if p:IsA("BasePart") then
			local b, j = spine(p)
			if #b == n then
				table.insert(meshes, { part = p, off = body.CFrame:ToObjectSpace(p.CFrame), bones = b, jaw = j })
			end
		end
	end
	local rest: { Vector3 } = {}
	local cf = CFrame.identity
	for i, b in ipairs(bones) do
		cf *= b.CFrame
		rest[i] = cf.Position
	end
	local undo: { CFrame } = {}
	local gap: { number } = { 0 }
	local at: { number } = { 0 }
	for i = 1, n do
		local t: Vector3
		if i == 1 then
			local a = math.rad(headDown)
			t = Vector3.new(0, -math.sin(a), -math.cos(a))
		elseif i == n then
			t = (rest[n - 1] - rest[n]).Unit
		else
			t = (rest[i - 1] - rest[i + 1]).Unit
		end
		undo[i] = CFrame.lookAt(Vector3.zero, t, Vector3.yAxis):Inverse()
		if i > 1 then
			gap[i] = (rest[i] - rest[i - 1]).Magnitude
			at[i] = at[i - 1] + gap[i]
		end
	end
	return {
		body = body,
		meshes = meshes,
		n = n,
		undo = undo,
		gap = gap,
		at = at,
		long = at[n],
		scale = scale,
		rootIn = bones[1].CFrame,
		trail = {},
		head = Vector3.zero,
		pos = table.create(n, Vector3.zero),
		tan = table.create(n, -Vector3.zAxis),
		up = table.create(n, Vector3.yAxis),
		frame = table.create(n, CFrame.identity),
		fresh = true,
	}
end

function Serpent.advect(rig: Rig, deltaHorizCF: CFrame)
	rig.head = deltaHorizCF:PointToWorldSpace(rig.head)
	for i = 1, #rig.trail do
		rig.trail[i] = deltaHorizCF:PointToWorldSpace(rig.trail[i])
	end
	for i = 1, rig.n do
		rig.pos[i] = deltaHorizCF:PointToWorldSpace(rig.pos[i])
		rig.tan[i] = deltaHorizCF:VectorToWorldSpace(rig.tan[i])
		rig.up[i] = deltaHorizCF:VectorToWorldSpace(rig.up[i])
	end
end

function Serpent.lay(rig: Rig, head: Vector3, back: Vector3)
	table.clear(rig.trail)
	local count = math.ceil((rig.long + 4) / STEP)
	for i = count, 1, -1 do
		table.insert(rig.trail, head + back * (i * STEP))
	end
	rig.head = head
	rig.fresh = true
end

function Serpent.feed(rig: Rig, head: Vector3)
	local trail = rig.trail
	local last = trail[#trail]
	if not last or (head - last).Magnitude >= STEP then
		table.insert(trail, head)
		local keep = math.ceil((rig.long + 6) / STEP) + 2
		while #trail > keep do
			table.remove(trail, 1)
		end
	end
	rig.head = head
end

function Serpent.joints(rig: Rig)
	local trail, pos, at = rig.trail, rig.pos, rig.at
	local from = rig.head
	local k = #trail
	local gone = 0
	pos[1] = from
	for i = 2, rig.n do
		local want = at[i]
		while k >= 1 do
			local to = trail[k]
			local seg = (to - from).Magnitude
			if gone + seg >= want and seg > 1e-4 then
				pos[i] = from:Lerp(to, (want - gone) / seg)
				break
			end
			gone += seg
			from = to
			k -= 1
		end
		if k < 1 then
			local before = pos[i - 1]
			local way = if i > 2 then (before - pos[i - 2]) else -Vector3.zAxis
			pos[i] = before + (if way.Magnitude > 1e-4 then way.Unit else -Vector3.zAxis) * rig.gap[i]
		end
	end
end

function Serpent.chain(rig: Rig, most: number?)
	local pos, gap = rig.pos, rig.gap
	local last: Vector3? = nil
	for i = 2, rig.n do
		local way = pos[i] - pos[i - 1]
		if way.Magnitude > 1e-4 then
			local dir = way.Unit
			local bend = if most and last then math.acos(math.clamp(last:Dot(dir), -1, 1)) else 0
			local knee = if most then most * 0.6 else 0
			if most and last and bend > knee then
				local axis = last:Cross(dir)
				if axis.Magnitude < 1e-4 then
					axis = last:Cross(if math.abs(last.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis)
				end
				local room = most - knee
				local soft = knee + room * (1 - math.exp(-(bend - knee) / room))
				dir = CFrame.fromAxisAngle(axis.Unit, soft):VectorToWorldSpace(last)
			end
			pos[i] = pos[i - 1] + dir * gap[i]
			last = dir
		end
	end
end

local function across(v: Vector3, t: Vector3): Vector3?
	local w = v - t * v:Dot(t)
	return if w.Magnitude > 1e-3 then w.Unit else nil
end

function Serpent.pose(rig: Rig, nose: Vector3, back: Vector3?, jaw: number, dt: number)
	local n, pos, tan, up, frame = rig.n, rig.pos, rig.tan, rig.up, rig.frame
	for i = 1, n do
		local t: Vector3
		if i == 1 then
			t = nose
		elseif i == n then
			t = pos[n - 1] - pos[n]
		else
			t = pos[i - 1] - pos[i + 1]
		end
		tan[i] = if t.Magnitude > 1e-4 then t.Unit else tan[i]
	end
	local ease = if rig.fresh then 1 else 1 - math.exp(-10 * dt)
	local carried = Vector3.yAxis
	for i = 1, n do
		local t = tan[i]
		local level = across(Vector3.yAxis, t)
		local want: Vector3?
		if i == 1 then
			want = (if back then across(back, t) else nil) or (if math.abs(t.Y) < 0.9 then level else nil)
		else
			local on = across(carried, t)
			local steep = math.clamp((math.abs(t.Y) - 0.55) / 0.3, 0, 1)
			steep = steep * steep * (3 - 2 * steep)
			if on and level then
				local mix = level:Lerp(on, steep)
				want = if mix.Magnitude > 1e-3 then mix.Unit else on
			else
				want = on or level
			end
		end
		local was = across(up[i], t) or want or Vector3.yAxis
		local now = if want then was:Lerp(want, ease) else was
		now = across(now, t) or was
		up[i] = now
		carried = if want then want else now
		frame[i] = CFrame.lookAt(pos[i], pos[i] + t, now)
	end
	rig.fresh = false
	local undo = rig.undo
	local headCf = frame[1] * undo[1]
	local bodyCf = headCf * rig.rootIn:Inverse()
	rig.body.CFrame = bodyCf
	local open = CFrame.Angles(-jaw, 0, 0)
	for _, m in ipairs(rig.meshes) do
		local parent = bodyCf * m.off
		for i, b in ipairs(m.bones) do
			local world = frame[i] * undo[i]
			b.Transform = (parent * b.CFrame):Inverse() * world
			parent = world
		end
		if m.jaw then
			m.jaw.Transform = open
		end
	end
end

return Serpent
