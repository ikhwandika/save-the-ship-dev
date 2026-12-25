--!strict
-- the fishing line. A real one, not a stiff curve:
--   it comes off the reel, runs through the rod's rings (they move with the bend) and leaves at the tip;
--   past the tip it is a rope of small weights. With nothing out, the bobber hangs on it and swings when you
--   walk, turn or wind up. In the throw it trails behind the bobber. On the water it lies on the surface.
--   On a bite it snaps tight and hums; every reel click plucks it.
--   it never gets thinner than about a pixel, so you still see it 40 studs out.
-- Cost: one rope = Config.Line.Nodes points, no raycasts, no parts made after the start. Rods far from the camera
-- get one plain beam. Numbers: Config.Line

local Config = require(script.Parent:WaitForChild("FishingConfig"))

local Line = {}

local DEFAULT = {
	Nodes = 10, -- points on the loose line (more = smoother, a little more work)
	Width = 0.04, -- studs
	MinPixels = 1.2, -- it is drawn at least this wide on screen
	Gravity = 46, -- studs / s^2 on the line
	Drag = 2.4, -- how fast the air stops it (1 / s)
	Hang = 1.4, -- studs of line out when the bobber hangs at the tip
	Slack = 0.1, -- extra line while you wait (0.1 = 10 % more than the straight way): it lies on the water
	Wind = 0.6, -- a slow sway on a loose line (0 = off)
	Hum = 0.22, -- studs: how far a plucked tight line swings (0 = off)
	FarDistance = 220, -- studs from the camera: past this a rod's line is one plain beam
}

export type State = {
	c: typeof(DEFAULT),
	n: number,
	p: { Vector3 }, -- 1 = the tip, n + 1 = the bobber
	old: { Vector3 },
	atts: { Attachment }, -- one per point
	beams: { Beam }, -- one per gap
	rodAtts: { Attachment }, -- reel -> rings (the tip is atts[1])
	rodBeams: { Beam },
	far: Beam,
	isFar: boolean,
	holder: BasePart,
	len: number, -- line out, studs
	tip: Vector3?,
	h: number, -- the last step's length (s)
	free: boolean, -- the bobber hangs on the line (not put somewhere by the game)
	hum: number,
	humAt: number,
	humDir: Vector3,
	widths: { number },
	under: { number }, -- the water under each point this frame (a moving sea)
}

local function numbers(): typeof(DEFAULT)
	local c = table.clone(DEFAULT)
	for k, v in (Config :: any).Line or {} do
		(c :: any)[k] = v
	end
	return c
end

local function beam(a: Attachment, b: Attachment, c: typeof(DEFAULT), segments: number, parent: Instance): Beam
	local m = Instance.new("Beam")
	m.Attachment0, m.Attachment1 = a, b
	m.Width0, m.Width1 = c.Width, c.Width
	m.FaceCamera = true
	m.LightInfluence = 0
	m.Segments = segments
	m.Color = ColorSequence.new(Config.Colors.Line)
	m.Parent = parent
	return m
end

-- rodPoints: how many points the line has on the rod before the tip (the reel's line-out + the rings)
function Line.new(parent: Instance, rodPoints: number): State
	local c = numbers()
	local n = math.clamp(math.floor(c.Nodes), 3, 24)
	local holder = Instance.new("Part")
	holder.Name = "FishingLine"
	holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.05
	holder.CFrame = CFrame.identity -- attachments' CFrame = their place in the world
	local atts, beams, p, old, widths = {}, {}, {}, {}, {}
	for i = 1, n + 1 do
		local a = Instance.new("Attachment")
		a.Parent = holder
		atts[i] = a
		p[i], old[i] = Vector3.zero, Vector3.zero
		widths[i] = c.Width
	end
	for i = 1, n do
		beams[i] = beam(atts[i], atts[i + 1], c, 3, holder)
	end
	local rodAtts, rodBeams = {}, {}
	for i = 1, rodPoints do
		local a = Instance.new("Attachment")
		a.Parent = holder
		rodAtts[i] = a
	end
	for i = 1, rodPoints do
		rodBeams[i] = beam(rodAtts[i], rodAtts[i + 1] or atts[1], c, 1, holder)
	end
	local far = beam(atts[1], atts[n + 1], c, 6, holder)
	far.Enabled = false
	holder.Parent = parent
	return {
		c = c,
		n = n,
		p = p,
		old = old,
		under = {},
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
	for _, b in l.beams do
		b.Enabled = on and not l.isFar
	end
	for _, b in l.rodBeams do
		b.Enabled = on
	end
	l.far.Enabled = on and l.isFar
end

-- pluck a tight line: it hums across `dir` and dies out (a bite, a reel click)
function Line.pluck(l: State, amount: number, dir: Vector3?)
	l.hum = math.min(l.hum + amount, 1.5)
	l.humAt = os.clock()
	if dir and dir.Magnitude > 1e-3 then
		l.humDir = dir.Unit
	end
end

local function hangStraight(l: State, tip: Vector3, bob: Vector3?)
	local n = l.n
	for i = 1, n + 1 do
		local f = (i - 1) / n
		local at = if bob then tip:Lerp(bob, f) else tip - Vector3.new(0, l.len * f, 0)
		l.p[i], l.old[i] = at, at
	end
end

-- every frame, after the rod bent.
--   rod: the line's points on the rod, reel first (world); tip: where it leaves the rod
--   bob: where the game put the bobber, or nil = it hangs on the line
--   out: studs of line the game wants out; rate: how fast the real length goes there (1 / s)
--   floor: the water's height (the line lies on it), or nil
--   wave: on a moving sea, the water's height at a spot (the line lies on the waves, not on one flat level)
-- Returns where the bobber is
function Line.step(
	l: State,
	rod: { Vector3 },
	tip: Vector3,
	bob: Vector3?,
	out: number,
	rate: number,
	floor: number?,
	cam: Camera,
	dt: number,
	wave: ((Vector3) -> number?)?
): Vector3
	local c, n, p, old = l.c, l.n, l.p, l.old
	-- the water under each point, once a frame (a point moves little in one frame)
	local under: { number }? = nil
	if floor and wave then
		local u = l.under
		for i = 2, n do
			local y = wave(p[i])
			u[i] = if y then y + 0.02 else floor
		end
		under = u
	end
	local last = n + 1
	dt = math.clamp(dt, 1e-4, 0.1)
	local tip0 = l.tip
	if not tip0 or (tip0 - tip).Magnitude > 25 then
		-- first frame, or a teleport: no whip across the map
		l.len = if bob then math.max((bob - tip).Magnitude, c.Hang) else c.Hang
		hangStraight(l, tip, bob)
		tip0 = tip
	end
	local tipFrom: Vector3 = tip0 :: Vector3
	local bobFrom = p[last]
	l.free = bob == nil

	-- line out: paid out or wound in smoothly, never shorter than the straight way to a placed bobber
	l.len += (out - l.len) * (1 - math.exp(-rate * dt))
	if bob then
		l.len = math.max(l.len, (bob - tip).Magnitude * 1.002)
	end
	local seg = l.len / n
	local tight = bob ~= nil and l.len < (bob - tip).Magnitude * 1.03

	local steps = math.clamp(math.ceil(dt * 60), 1, 4)
	local h = dt / steps
	local g = Vector3.new(0, -c.Gravity, 0)
	local sway = Vector3.zero
	if c.Wind > 0 and not tight then
		local flat = Vector3.new(p[last].X - tip.X, 0, p[last].Z - tip.Z)
		if flat.Magnitude > 0.5 then
			sway = flat.Unit:Cross(Vector3.yAxis) * c.Wind * math.sin(os.clock() * 1.3)
		end
	end
	for s = 1, steps do
		local keep = math.exp(-c.Drag * h) * (h / l.h)
		local hh = h * h
		for i = 2, n do
			local at = p[i]
			local nextAt = at + (at - old[i]) * keep + (g + sway * math.sin(i * 0.9)) * hh
			old[i], p[i] = at, nextAt
		end
		p[1] = tipFrom:Lerp(tip, s / steps)
		if bob then
			old[last] = p[last] -- so it keeps its speed when the game lets it go
			p[last] = bobFrom:Lerp(bob, s / steps)
		else
			-- the bobber is a weight on the end: less drag than the line, so it swings
			local at = p[last]
			-- while the line is still being wound in, the water and the pull hold it: no wild whip round the tip
			local stop = if l.len > c.Hang * 1.3 then 6 else 1.6
			local move = (at - old[last]) * math.exp(-stop * h) * (h / l.h)
			-- a fast turn whips the tip; the bobber follows on its line but is never fired off like a sling
			local most = 26 * h
			if move.Magnitude > most then
				move = move.Unit * most
			end
			local nextAt = at + move + g * hh
			old[last], p[last] = at, nextAt
		end
		l.h = h
		-- the line's pieces keep their length. The bobber is heavy: the line gives, it hardly does
		for _ = 1, 4 do
			for i = 1, n do
				local a, b = p[i], p[i + 1]
				local d = b - a
				local m = d.Magnitude
				if m > 1e-5 then
					local fix = d * ((m - seg) / m)
					local wa = if i == 1 then 0 else 1
					local wb = if i == n then (if bob then 0 else 0.06) else 1
					local sum = wa + wb
					if sum > 0 then
						p[i] = a + fix * (wa / sum)
						p[i + 1] = b - fix * (wb / sum)
					end
				end
			end
		end
		-- a line cannot stretch: no point is further from the tip than the line between them
		local from = p[1]
		if not bob or not tight then
			for i = 2, if bob then n else last do
				local d = p[i] - from
				local m, most = d.Magnitude, seg * (i - 1)
				if m > most then
					p[i] = from + d * (most / m)
				end
			end
		end
		if floor then
			local drag = math.exp(-7 * h)
			for i = 2, n do
				local at = p[i]
				local top = if under then under[i] else floor
				if at.Y < top then
					-- on the water: it floats, and the water holds it
					local was = old[i]
					p[i] = Vector3.new(at.X, top, at.Z)
					old[i] = Vector3.new(at.X - (at.X - was.X) * drag, top, at.Z - (at.Z - was.Z) * drag)
				end
			end
		end
	end
	l.tip = tip

	-- ---------- draw ----------
	if not cam then
		return tip
	end
	local camAt = cam.CFrame.Position
	local view = cam.ViewportSize.Y
	-- studs that one pixel covers, one stud away
	local pixel = if view > 0 then 2 * math.tan(math.rad(cam.FieldOfView) / 2) / view else 0.002
	local far = (tip - camAt).Magnitude > c.FarDistance
	if far ~= l.isFar then
		l.isFar = far
		for _, b in l.beams do
			b.Enabled = not far
		end
		l.far.Enabled = far
	end
	local function width(at: Vector3): number
		return math.max(c.Width, (at - camAt).Magnitude * pixel * c.MinPixels)
	end
	for i, a in l.rodAtts do
		local at = rod[i] or tip
		a.CFrame = CFrame.new(at)
	end
	if #l.rodBeams > 0 then
		local w = width(tip)
		if math.abs(w - l.widths[1]) > l.widths[1] * 0.08 then
			for _, b in l.rodBeams do
				b.Width0, b.Width1 = w, w
			end
		end
	end
	if far then
		local w = width(tip)
		l.atts[1].CFrame = CFrame.new(tip) * CFrame.Angles(0, 0, -math.pi / 2)
		l.atts[last].CFrame = CFrame.new(p[last]) * CFrame.Angles(0, 0, math.pi / 2)
		local sag = math.max(l.len - (p[last] - tip).Magnitude, 0) * 1.2 + 0.2
		l.far.CurveSize0, l.far.CurveSize1 = sag, sag * 0.5
		l.far.Width0, l.far.Width1 = w, w
		return p[last]
	end

	-- a tight line that was plucked hums: one arc across it, two when it is fresh
	local hum = 0
	if l.hum > 0.002 and c.Hum > 0 then
		local t = os.clock() - l.humAt
		hum = l.hum * math.exp(-5 * t)
		if hum < 0.002 or not tight then
			l.hum, hum = 0, 0
		else
			hum *= c.Hum
		end
	end
	local humT = (os.clock() - l.humAt) * math.pi * 2
	local a1, a2 = hum * math.cos(humT * 11), hum * 0.4 * math.cos(humT * 23)

	local prev = p[1]
	local here = p[1]
	for i = 1, last do
		local nextAt = p[math.min(i + 1, last)]
		if hum > 0 and i < last then
			local f = i / n -- the next point's place on the line
			if i + 1 < last then
				nextAt += l.humDir * (a1 * math.sin(math.pi * f) + a2 * math.sin(2 * math.pi * f))
			end
		end
		-- a smooth curve through the points: each beam leaves along the way from the point before to the one after
		local t = if i == 1 then nextAt - here elseif i == last then here - prev else (nextAt - prev) * 0.5
		local m = t.Magnitude
		local x = if m > 1e-4 then t / m else Vector3.new(0, -1, 0)
		local up = if math.abs(x.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
		local y = up:Cross(x).Unit
		l.atts[i].CFrame = CFrame.fromMatrix(here, x, y)
		local third = m / 3
		if i > 1 then
			l.beams[i - 1].CurveSize1 = third
		end
		if i < last then
			l.beams[i].CurveSize0 = third
		end
		local w = width(here)
		if math.abs(w - l.widths[i]) > l.widths[i] * 0.08 then
			l.widths[i] = w
			if i > 1 then
				l.beams[i - 1].Width1 = w
			end
			if i < last then
				l.beams[i].Width0 = w
			end
		end
		prev, here = here, nextAt
	end
	return p[last]
end

function Line.advect(s: State, deltaHorizCF: CFrame)
	for i = 1, #s.p do
		s.p[i] = deltaHorizCF:PointToWorldSpace(s.p[i])
		s.old[i] = deltaHorizCF:PointToWorldSpace(s.old[i])
	end
	if s.tip then
		s.tip = deltaHorizCF:PointToWorldSpace(s.tip)
	end
	s.humDir = deltaHorizCF:VectorToWorldSpace(s.humDir)
end

return Line
