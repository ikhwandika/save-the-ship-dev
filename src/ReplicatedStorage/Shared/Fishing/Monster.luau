--!strict
-- Monster (V2.2): Real Vanta Leviathan (underwater humps, tail slaps, 28-stud leap over angler)
-- with deltaShipHorizCF advection for moving S.S. Mayday.

local TweenService = game:GetService("TweenService")

local FishingConfig = require(script.Parent:WaitForChild("FishingConfig"))
local Serpent = require(script.Parent:WaitForChild("Serpent"))
local Water = require(script.Parent:WaitForChild("Water"))
local WaterFx = require(script.Parent:WaitForChild("WaterFx"))

local Monster = {}

local SWIM = 17
local FAST = 44
local TURN = 1
local WIDE = 38
local LONG = 17
local FAR, NEAR = 64, 50
local LOOK = 16
local DEEP = 10
local RIDE = 3
local HUMP = 1.7
local HUMP_EVERY = 46
local SWAY = 3.2
local WAVE = 0.62
local SLIP = 1.15
local TAIL = 11
local UP, HELD, DOWN = 0.5, 0.1, 0.18
local WAIT = 0.45
local OUT_NEAR, OUT_FAR = 34, 60
local AIR = 1
local HIGH = 28
local NOSE = 0.19
local MOUTH = Vector3.new(0, -0.012, -0.15)
local BEND = math.rad(24)
local GRACE = 0.4

type Dive = {
	p0: Vector3,
	t0: Vector3,
	p1: Vector3,
	t1: Vector3,
	t: number,
	time: number,
	pow: number,
}

type Flight = {
	from: Vector3,
	to: Vector3,
	t: number,
	time: number,
	high: number,
}

export type State = {
	rig: Serpent.Rig,
	body: BasePart,
	parts: { BasePart },
	u: number,
	mode: string,
	clock: number,
	age: number,
	pos: Vector3,
	dir: Vector3,
	speed: number,
	surge: number,
	gone: number,
	surface: number,
	floor: number,
	bait: Vector3,
	away: Vector3,
	who: Vector3?,
	lap: number,
	centre: number,
	hooked: boolean,
	hump: number,
	sway: number,
	kick: number,
	flip: number,
	jaw: number,
	jawVel: number,
	reel: number,
	slapAt: number,
	slap: number,
	loose: number,
	caught: boolean,
	hauled: (() -> ())?,
	landed: (() -> ())?,
	over: number,
	dive: Dive?,
	flight: Flight?,
	wetAt: number,
	ringAt: number,
	mouth: Vector3,
	lift: Vector3?,
	pull: Vector3,
	event: string?,
	eventAt: Vector3,
	airTime: number,
	done: boolean,
}

local SIDE: { Vector3 } = {}

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-4 then f.Unit else Vector3.zero
end

local function smooth(a: number, b: number, x: number): number
	local k = math.clamp((x - a) / (b - a), 0, 1)
	return k * k * (3 - 2 * k)
end

local function turn(dir: Vector3, want: Vector3, most: number): Vector3
	local angle = math.acos(math.clamp(dir:Dot(want), -1, 1))
	if angle < 1e-4 then
		return want
	end
	local axis = dir:Cross(want)
	if axis.Magnitude < 1e-4 then
		axis = dir:Cross(Vector3.yAxis)
		if axis.Magnitude < 1e-4 then
			axis = Vector3.xAxis
		end
	end
	return (CFrame.fromAxisAngle(axis.Unit, math.min(angle, most)) * dir).Unit
end

function Monster.advect(m: State, deltaHorizCF: CFrame)
	if m.done then
		return
	end
	m.pos = deltaHorizCF:PointToWorldSpace(m.pos)
	m.dir = deltaHorizCF:VectorToWorldSpace(m.dir)
	m.bait = deltaHorizCF:PointToWorldSpace(m.bait)
	m.away = deltaHorizCF:VectorToWorldSpace(m.away)
	m.mouth = deltaHorizCF:PointToWorldSpace(m.mouth)
	if m.who then
		m.who = deltaHorizCF:PointToWorldSpace(m.who)
	end
	if m.lift then
		m.lift = deltaHorizCF:PointToWorldSpace(m.lift)
	end
	if m.dive then
		m.dive.p0 = deltaHorizCF:PointToWorldSpace(m.dive.p0)
		m.dive.p1 = deltaHorizCF:PointToWorldSpace(m.dive.p1)
		m.dive.t0 = deltaHorizCF:VectorToWorldSpace(m.dive.t0)
		m.dive.t1 = deltaHorizCF:VectorToWorldSpace(m.dive.t1)
	end
	if m.flight then
		m.flight.from = deltaHorizCF:PointToWorldSpace(m.flight.from)
		m.flight.to = deltaHorizCF:PointToWorldSpace(m.flight.to)
	end
	Serpent.advect(m.rig, deltaHorizCF)
end

function Monster.fits(_bait: Vector3, _away: Vector3, _parent: Instance, _long: number): boolean
	return true
end

function Monster.new(body: BasePart, scale: number, _parent: Instance, bait: Vector3, away: Vector3, floor: number): State?
	local c = FishingConfig.Monster
	local rig = Serpent.new(body, c.HeadDown or 24, scale)
	if not rig then
		return nil
	end
	local parts: { BasePart } = { body }
	for _, p in ipairs(body:GetDescendants()) do
		if p:IsA("BasePart") then
			table.insert(parts, p)
		end
	end
	local u = scale * 2 / 90
	local side = Vector3.new(away.Z, 0, -away.X) * (if math.random() < 0.5 then 1 else -1)
	local deep = math.min(16 * u, floor - 3 * u)
	local from = bait + away * (34 * u) + side * (16 * u) - Vector3.new(0, deep, 0)
	local dir = (bait - Vector3.new(0, deep * 0.6, 0) - from).Unit
	Serpent.lay(rig, from, -dir)
	local tail = c.Tail
	local m: State = {
		rig = rig,
		body = body,
		parts = parts,
		u = u,
		mode = "come",
		clock = 0,
		age = 0,
		pos = from,
		dir = dir,
		speed = FAST * u,
		surge = 0,
		gone = 0,
		surface = bait.Y,
		floor = floor,
		bait = bait,
		away = away,
		who = nil,
		lap = 0,
		centre = FAR * u,
		hooked = false,
		hump = 0,
		sway = 1,
		kick = 0,
		flip = if math.random() < 0.5 then 1 else -1,
		jaw = 0,
		jawVel = 0,
		reel = 0,
		slapAt = (tail and tail.First or 1.6) * (0.8 + 0.4 * math.random()),
		slap = -1,
		loose = 0,
		caught = false,
		hauled = nil,
		landed = nil,
		over = 0.55,
		dive = nil,
		flight = nil,
		wetAt = 0,
		ringAt = 0,
		mouth = from,
		lift = nil,
		pull = Vector3.zero,
		event = nil,
		eventAt = bait,
		airTime = 0,
		done = false,
	}
	Serpent.joints(rig)
	Serpent.pose(rig, dir, nil, 0, 1 / 60)
	return m
end

local function go(m: State, mode: string)
	m.mode, m.clock = mode, 0
end

local function call(m: State, which: "hauled" | "landed")
	local f = if which == "hauled" then m.hauled else m.landed
	if which == "hauled" then
		m.hauled = nil
	else
		m.landed = nil
	end
	if f then
		task.spawn(f)
	end
end

function Monster.destroy(m: State)
	m.hauled = nil
	call(m, "landed")
	m.done = true
	m.lift = nil
end

function Monster.angler(m: State, at: Vector3)
	m.who = at
end

local function wet(at: Vector3, surface: number): Vector3
	return Water.ride(Vector3.new(at.X, surface, at.Z))
end

function Monster.click(m: State)
	if not m.hooked or m.caught then
		return
	end
	m.flip = -m.flip
	m.kick = math.min(m.kick + 0.6, 1)
	m.surge = math.min(m.surge + 0.3 * SWIM * m.u, 0.9 * SWIM * m.u)
	if FishingConfig.Monster.Splash ~= false and m.age - m.wetAt > 0.12 then
		local rig = m.rig
		local i = math.clamp(math.floor(rig.n * (0.35 + 0.4 * math.random())), 2, rig.n)
		if math.abs(rig.pos[i].Y - m.surface) < 3 * m.u then
			m.wetAt = m.age
			WaterFx.thrash(wet(rig.pos[i], m.surface))
		end
	end
end

function Monster.caught(m: State, landed: () -> (), hauled: (() -> ())?)
	if m.caught then
		task.spawn(landed)
		return
	end
	m.caught, m.landed, m.hauled = true, landed, hauled
	m.hooked = true
	m.slap = -1
	go(m, "run")
end

function Monster.showing(m: State): boolean
	return m.caught and not m.done
end

local function fade(m: State, time: number)
	local info = TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, p in ipairs(m.parts) do
		TweenService:Create(p, info, { Transparency = 1 }):Play()
	end
	m.over = time + 0.05
end

local function mark(m: State, from: Vector3, who: Vector3): Vector3
	local out = flat(from - who)
	if out.Magnitude < 0.5 then
		out = m.away
	end
	local reach = NOSE * m.rig.scale
	return who + out * (0.45 * reach) + Vector3.new(0, 0.85 * reach, 0)
end

local function arc(f: Flight, k: number): (Vector3, Vector3)
	local span = f.to - f.from
	local at = f.from + span * k + Vector3.new(0, 4 * f.high * k * (1 - k), 0)
	return at, (span + Vector3.new(0, 4 * f.high * (1 - 2 * k), 0)).Unit
end

function Monster.step(m: State, hook: Vector3?, surface: number, away: Vector3, strain: number, tired: number, biting: boolean, dt: number)
	if m.done then
		return
	end
	local c = FishingConfig.Monster
	local leap = c.Leap or {}
	dt = math.min(dt, 1 / 20)
	local u, rig = m.u, m.rig
	m.surface, m.away = surface, away
	m.clock += dt
	m.age += dt
	local side = Vector3.new(away.Z, 0, -away.X)
	local who = m.who or (m.bait - away * 26)
	local mode = m.mode
	local deepest = surface - math.max(m.floor - 3 * u, 4 * u)
	local deep = math.min((c.Deep or DEEP) * u, surface - deepest)
	local splash = c.Splash ~= false

	if not hook and not m.caught and mode ~= "away" and mode ~= "fade" then
		m.loose += dt
		if m.loose > GRACE then
			m.lift, m.hooked = nil, false
			m.slap = -1
			go(m, "away")
			mode = "away"
		end
	end

	local humpTo, swayTo, jawTo = 0, 1, 0.1
	if mode == "come" then
		local at = (hook or m.bait) - Vector3.new(0, deep, 0)
		local span = at - m.pos
		m.dir = turn(m.dir, span.Unit, 3 * dt)
		m.speed = FAST * u
		humpTo = 0.5
		if span.Magnitude < 5 * u or m.clock > 2.5 then
			m.hooked = hook ~= nil
			m.event, m.eventAt = "in", wet(m.pos, surface)
			m.lap = if m.dir:Dot(side) > 0 then 0.3 else math.pi + 0.3
			go(m, "fight")
		end
	elseif mode == "fight" then
		m.reel += if biting then 0 else dt
		m.centre += ((NEAR + (FAR - NEAR) * math.clamp(tired, 0, 1)) * u - m.centre) * (1 - math.exp(-1.5 * dt))
		local mid = Vector3.new(who.X, surface, who.Z) + away * m.centre
		local at = mid
		for _ = 1, 24 do
			at = mid + side * (WIDE * u * math.sin(m.lap)) + away * (LONG * u * math.sin(2 * m.lap))
			if (Vector3.new(at.X, 0, at.Z) - Vector3.new(m.pos.X, 0, m.pos.Z)).Magnitude > LOOK * u then
				break
			end
			m.lap += 0.03
		end
		local level = math.clamp((surface - deep - m.pos.Y) / (8 * u), -0.45, 0.45)
		local want = (flat(at - m.pos) + Vector3.new(0, level, 0)).Unit
		local goal = (if biting then 0.7 * SWIM else SWIM * (1 + 0.3 * strain)) * u + m.surge
		m.speed += (goal - m.speed) * (1 - math.exp(-3 * dt))
		m.dir = turn(m.dir, want, TURN * math.max(m.speed / (SWIM * u), 0.6) * dt)
		humpTo = if biting then 0.6 else 1
		local tail = c.Tail
		if tail and tail.Enabled ~= false and not biting and m.hooked and hook and m.slap < 0 and m.reel >= m.slapAt then
			local tip = rig.pos[rig.n]
			local near = (Vector3.new(tip.X, 0, tip.Z) - Vector3.new(who.X, 0, who.Z)).Magnitude < 24 * u
			if near then
				m.slapAt = m.reel + 0.5
			else
				m.slapAt = m.reel + (tail.Every or 4) * (0.8 + 0.45 * math.random())
				m.slap = 0
				m.event, m.eventAt = "wind", wet(tip, surface)
			end
		end
	elseif mode == "run" then
		local air, high = leap.Air or AIR, (leap.High or HIGH) * u
		local d = m.dive
		if not d then
			local cast = Vector3.new(m.bait.X - who.X, 0, m.bait.Z - who.Z):Dot(away)
			local out = Vector3.new(who.X, surface, who.Z) + away * math.clamp(cast, OUT_NEAR * u, OUT_FAR * u)
			local first = (mark(m, out, who) - out) + Vector3.new(0, 4 * high, 0)
			local reach = math.clamp(0.9 * (out - m.pos).Magnitude, 26 * u, 70 * u)
			local time = leap.Wait or WAIT
			d = {
				p0 = m.pos,
				t0 = (m.dir - Vector3.new(0, 0.7, 0)).Unit * reach,
				p1 = out,
				t1 = first.Unit * reach,
				t = 0,
				time = time,
				pow = math.clamp(first.Magnitude / air * time / reach, 0.7, 3),
			}
			m.dive = d
		end
		d.t += dt
		local k = math.min(d.t / d.time, 1)
		local s = k ^ d.pow
		local s2, s3 = s * s, s * s * s
		local at = d.p0 * (2 * s3 - 3 * s2 + 1) + d.t0 * (s3 - 2 * s2 + s) + d.p1 * (3 * s2 - 2 * s3) + d.t1 * (s3 - s2)
		local way = d.p0 * (6 * s2 - 6 * s) + d.t0 * (3 * s2 - 4 * s + 1) + d.p1 * (6 * s - 6 * s2) + d.t1 * (3 * s2 - 2 * s)
		m.speed = (at - m.pos).Magnitude / dt
		m.pos = at
		if way.Magnitude > 1e-3 then
			m.dir = way.Unit
		end
		swayTo = 0.4
		jawTo = 0.5 * k
		if k >= 1 then
			local to = mark(m, d.p1, who)
			local first = (to - d.p1) + Vector3.new(0, 4 * high, 0)
			m.flight = { from = d.p1, to = to, t = 0, time = air, high = high }
			m.dir, m.speed = first.Unit, first.Magnitude / air
			m.airTime = air
			m.event, m.eventAt = "out", wet(d.p1, surface)
			if splash then
				WaterFx.breach(wet(d.p1, surface), 4, true)
			end
			call(m, "hauled")
			go(m, "fly")
		end
	elseif mode == "fly" then
		swayTo = 0.3
		jawTo = 1
		local f = m.flight :: Flight
		f.t += dt
		if f.t >= f.time then
			fade(m, 0.2)
			call(m, "landed")
			go(m, "fade")
		end
	elseif mode == "away" then
		local want = (away * 0.8 + side * (0.4 * m.flip) - Vector3.new(0, 0.45, 0)).Unit
		m.speed += (FAST * u - m.speed) * (1 - math.exp(-4 * dt))
		m.dir = turn(m.dir, want, 2.2 * dt)
		if m.clock > 1.3 then
			fade(m, 0.5)
			go(m, "fade")
		end
	elseif mode == "fade" then
		swayTo = 0
		local f = m.flight
		if f then
			f.t += dt
			jawTo = -0.1
		else
			m.speed *= math.exp(-3 * dt)
		end
		if m.clock > m.over then
			m.done, m.lift = true, nil
			call(m, "landed")
			return
		end
	end
	mode = m.mode
	local flight = m.flight

	if flight then
		m.pos, m.dir = arc(flight, flight.t / flight.time)
	elseif mode ~= "run" then
		m.pos += m.dir * (m.speed * dt)
	end
	if mode == "run" then
		m.pos = Vector3.new(m.pos.X, math.max(m.pos.Y, deepest), m.pos.Z)
	elseif mode == "come" or mode == "fight" or mode == "away" then
		if m.pos.Y < deepest then
			m.pos = Vector3.new(m.pos.X, deepest, m.pos.Z)
			local level = flat(m.dir)
			if level.Magnitude > 0.5 then
				m.dir = level
			end
		end
	end
	m.gone += m.speed * dt
	m.surge *= math.exp(-0.9 * dt)
	m.kick *= math.exp(-3 * dt)
	m.hump += (humpTo - m.hump) * (1 - math.exp(-(if humpTo > m.hump then 1.6 else 4) * dt))
	m.sway += (swayTo - m.sway) * (1 - math.exp(-4 * dt))
	m.jawVel += (-160 * (m.jaw - jawTo) - 15 * m.jawVel) * dt
	m.jaw = math.clamp(m.jaw + m.jawVel * dt, -0.1, 1.1)

	Serpent.feed(rig, m.pos)
	Serpent.joints(rig)
	local pos, n = rig.pos, rig.n
	for i = 1, n do
		local t = if i == 1 then pos[1] - pos[2] elseif i == n then pos[n - 1] - pos[n] else pos[i - 1] - pos[i + 1]
		local r = Vector3.new(-t.Z, 0, t.X)
		SIDE[i] = if r.Magnitude > 1e-3 then r.Unit else (SIDE[i - 1] or Vector3.xAxis)
	end
	local nose = m.dir
	local back: Vector3? = nil

	if not flight and m.hump > 0.01 then
		local kv = 2 * math.pi / (HUMP_EVERY * u)
		local high = HUMP * u * (1 + 0.45 * m.kick)
		for i = 2, n do
			local share = rig.at[i] / rig.long
			local w = m.hump * smooth(0.12, 0.34, share) * (1 - 0.5 * smooth(0.86, 1, share))
			local ride = surface - RIDE * u + high * math.sin(kv * (m.gone - rig.at[i]))
			pos[i] = Vector3.new(pos[i].X, pos[i].Y + (ride - pos[i].Y) * w, pos[i].Z)
		end
	end
	if m.sway > 0.01 then
		local kl = 2 * math.pi / (WAVE * rig.long)
		local wideAll = SWAY * u * m.sway * (1 + 0.5 * m.kick)
		for i = 2, n do
			local share = rig.at[i] / rig.long
			pos[i] += SIDE[i] * (wideAll * (0.1 + 0.9 * share ^ 1.6) * math.sin(kl * (m.gone * SLIP - rig.at[i])))
		end
	end
	if not flight and m.slap >= 0 then
		m.slap += dt
		local t = m.slap
		local up: number
		if t < UP then
			up = 1 - (1 - t / UP) ^ 3
		elseif t < UP + HELD then
			up = 1
		else
			up = 1 - math.clamp((t - UP - HELD) / DOWN, 0, 1) ^ 2
		end
		local most = ((c.Tail and c.Tail.High) or TAIL) * u
		for i = 2, n do
			local share = rig.at[i] / rig.long
			if share > 0.66 then
				local k = ((share - 0.66) / 0.34) ^ 1.5
				pos[i] += Vector3.new(0, most * k * up, 0) + SIDE[i] * (0.3 * most * k * up * m.flip)
			end
		end
		if t >= UP + HELD + DOWN then
			m.slap = -1
			m.event, m.eventAt = "in", wet(pos[n], surface)
		end
	end
	Serpent.chain(rig, BEND)
	if flight then
		back = Vector3.yAxis
	end

	Serpent.pose(rig, nose, back, m.jaw, dt)
	m.mouth = rig.frame[1] * (MOUTH * rig.scale)
	m.lift = if m.hooked and mode ~= "fade" then m.mouth else nil
	m.pull = flat(nose)

	if splash and mode ~= "fade" and m.speed > 4 * u then
		local steepAt: Vector3? = nil
		local softAt: Vector3? = nil
		for i = 2, n do
			local a, b = pos[i - 1].Y - surface, pos[i].Y - surface
			if (a > 0) ~= (b > 0) then
				local at = pos[i - 1]:Lerp(pos[i], a / (a - b))
				if math.abs(rig.tan[i].Y) > 0.5 then
					steepAt = steepAt or at
				elseif not softAt or math.random() < 0.4 then
					softAt = at
				end
			end
		end
		if steepAt and m.age - m.wetAt > 0.15 then
			m.wetAt = m.age
			WaterFx.thrash(wet(steepAt, surface))
		elseif softAt and m.age - m.ringAt > 0.45 then
			m.ringAt = m.age
			WaterFx.ripple(wet(softAt, surface))
		end
	end
end

return Monster
