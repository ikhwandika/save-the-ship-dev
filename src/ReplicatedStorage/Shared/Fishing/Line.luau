--!strict
-- Line (V2.2): Verlet fishing line with per-frame deltaShipHorizCF advection so the rope rides cleanly with S.S. Mayday.

local FishingConfig = require(script.Parent:WaitForChild("FishingConfig"))
local Water = require(script.Parent:WaitForChild("Water"))

local Line = {}

export type State = {
	c: any,
	n: number,
	p: { Vector3 },
	old: { Vector3 },
	atts: { Attachment },
	beams: { Beam },
	rodAtts: { Attachment },
	rodBeams: { Beam },
	far: Beam,
	isFar: boolean,
	holder: BasePart,
	len: number,
	tip: Vector3?,
	h: number,
	free: boolean,
	hum: number,
	humAt: number,
	humDir: Vector3,
	widths: { number },
}

local function makeBeam(a: Attachment, b: Attachment, c: any, segments: number, parent: Instance): Beam
	local m = Instance.new("Beam")
	m.Attachment0, m.Attachment1 = a, b
	m.Width0, m.Width1 = c.Width, c.Width
	m.FaceCamera = true
	m.LightInfluence = 0
	m.Segments = segments
	m.Color = ColorSequence.new(FishingConfig.Colors.Line)
	m.Parent = parent
	return m
end

function Line.new(parent: Instance, rodPoints: number): State
	local c = FishingConfig.Line
	local n = math.clamp(math.floor(c.Nodes), 3, 24)
	local holder = Instance.new("Part")
	holder.Name = "FishingLine"
	holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.05
	holder.CFrame = CFrame.identity
	local atts, beams, p, old, widths = {}, {}, {}, {}, {}
	for i = 1, n + 1 do
		local a = Instance.new("Attachment")
		a.Parent = holder
		atts[i] = a
		p[i], old[i] = Vector3.zero, Vector3.zero
		widths[i] = c.Width
	end
	for i = 1, n do
		beams[i] = makeBeam(atts[i], atts[i + 1], c, 3, holder)
	end
	local rodAtts, rodBeams = {}, {}
	for i = 1, rodPoints do
		local a = Instance.new("Attachment")
		a.Parent = holder
		rodAtts[i] = a
	end
	for i = 1, rodPoints do
		rodBeams[i] = makeBeam(rodAtts[i], rodAtts[i + 1] or atts[1], c, 1, holder)
	end
	local far = makeBeam(atts[1], atts[n + 1], c, 6, holder)
	far.Enabled = false
	holder.Parent = parent
	return {
		c = c,
		n = n,
		p = p,
		old = old,
		atts = atts,
		beams = beams,
		rodAtts = rodAtts,
		rodBeams = rodBeams,
		far = far,
		isFar = false,
		holder = holder,
		len = c.Hang,
		tip = nil,
		h = 1 / 60,
		free = true,
		hum = 0,
		humAt = 0,
		humDir = Vector3.yAxis,
		widths = widths,
	}
end

function Line.destroy(l: State)
	l.holder:Destroy()
end

function Line.show(l: State, on: boolean)
	for _, b in ipairs(l.beams) do
		b.Enabled = on and not l.isFar
	end
	for _, b in ipairs(l.rodBeams) do
		b.Enabled = on
	end
	l.far.Enabled = on and l.isFar
end

function Line.pluck(l: State, amount: number, dir: Vector3?)
	l.hum = math.min(l.hum + amount, 1.5)
	l.humAt = os.clock()
	if dir and dir.Magnitude > 1e-3 then
		l.humDir = dir.Unit
	end
end

-- Advect Verlet rope points by deltaShipHorizCF every frame so moving ship doesn't induce drag/stretch
function Line.advect(l: State, deltaHorizCF: CFrame)
	if not l.tip then
		return
	end
	for i = 1, l.n + 1 do
		l.p[i] = deltaHorizCF:PointToWorldSpace(l.p[i])
		l.old[i] = deltaHorizCF:PointToWorldSpace(l.old[i])
	end
	l.tip = deltaHorizCF:PointToWorldSpace(l.tip)
	l.humDir = deltaHorizCF:VectorToWorldSpace(l.humDir)
end

function Line.step(l: State, tip: Vector3, bobPos: Vector3?, tight: boolean, rodWorldPts: { Vector3 }, camPos: Vector3, dt: number)
	local c = l.c
	local n = l.n
	local seaY = Water.seaLevel()

	if not l.tip or (l.tip - tip).Magnitude > 20 then
		l.tip = tip
		local tail = bobPos or (tip - Vector3.new(0, c.Hang, 0))
		for i = 1, n + 1 do
			local pt = tip:Lerp(tail, (i - 1) / n)
			l.p[i], l.old[i] = pt, pt
		end
	end
	l.tip = tip

	local h = math.clamp(dt, 1 / 240, 0.05)
	local drag = math.exp(-c.Drag * h)
	local g = Vector3.new(0, -c.Gravity, 0) * (h * h)

	if tight and bobPos then
		l.free = false
		l.len = (bobPos - tip).Magnitude
		l.hum = math.max(0, l.hum - 2.2 * h)
		local osc = math.sin((os.clock() - l.humAt) * 42) * l.hum * c.Hum
		for i = 1, n + 1 do
			local u = (i - 1) / n
			local arch = math.sin(u * math.pi) * osc
			local pt = tip:Lerp(bobPos, u) + l.humDir * arch
			l.p[i], l.old[i] = pt, pt
		end
	else
		l.free = (bobPos == nil)
		local targetLen = if bobPos then (bobPos - tip).Magnitude * (1 + c.Slack) else c.Hang
		l.len += (targetLen - l.len) * math.min(1, 10 * h)
		local seg = l.len / n

		l.p[1], l.old[1] = tip, tip
		if bobPos then
			l.p[n + 1], l.old[n + 1] = bobPos, bobPos
		end

		for i = 2, (if bobPos then n else n + 1) do
			local cur = l.p[i]
			local vel = (cur - l.old[i]) * drag
			l.old[i] = cur
			local nxt = cur + vel + g
			if nxt.Y < seaY + 0.04 then
				nxt = Vector3.new(nxt.X, seaY + 0.04, nxt.Z)
			end
			l.p[i] = nxt
		end

		local iters = 5
		for _ = 1, iters do
			l.p[1] = tip
			if bobPos then
				l.p[n + 1] = bobPos
			end
			for i = 1, n do
				local a, b = l.p[i], l.p[i + 1]
				local diff = b - a
				local d = diff.Magnitude
				if d > 1e-4 then
					local corr = diff * ((d - seg) / d)
					if i == 1 then
						l.p[i + 1] -= corr
					elseif bobPos and i == n then
						l.p[i] += corr
					else
						l.p[i] += corr * 0.5
						l.p[i + 1] -= corr * 0.5
					end
				end
			end
		end
	end

	local distToCam = (tip - camPos).Magnitude
	local nowFar = distToCam > c.FarDistance
	if nowFar ~= l.isFar then
		l.isFar = nowFar
		for _, b in ipairs(l.beams) do
			b.Enabled = not nowFar
		end
		l.far.Enabled = nowFar
	end

	for i = 1, n + 1 do
		l.atts[i].WorldPosition = l.p[i]
	end
	for i = 1, #l.rodAtts do
		local wp = rodWorldPts[i] or tip
		l.rodAtts[i].WorldPosition = wp
	end
end

return Line
