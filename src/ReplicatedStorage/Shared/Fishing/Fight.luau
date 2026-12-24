--!strict
--[[
	VANTA SYSTEMS
	Original system by Vanta Systems.

	Free for use and modification inside Roblox experiences.
	Redistribution, resale, re-uploading and repackaging are prohibited.

	See VANTA_LICENSE for full terms.
]]
-- the hooked fish in click-fast mode. A tug of war. It swims: it has a heading that turns in a curve and a speed
-- that builds and fades, so it never snaps from spot to spot. It runs AWAY from you, out and to one side. The line
-- holds it, so it strains on the end of it, swings over in an arc, and takes line back (the float is dragged out).
-- Every click hauls it in again (you win that line back, and more) and angers it: an angry fish bolts more often,
-- swims faster, turns harder, swings wider and takes more line. Rest and it calms down. The last quarter of the
-- bar it is spent and comes in to where the catch starts.
-- A rarer fish fights harder (Config.Fight.Fury): its runs are faster, longer and wider, it takes more line and
-- it never quite calms down. It does not change its mind more often: that reads as a twitch, not as strength.
-- Looks only: the server owns the catch. Every client plays its own fight for every rod it sees.

local Config = require(script.Parent:WaitForChild("FishingConfig"))

local Fight = {}

export type State = {
	strength: number, -- the fish's Speed in Config.Fish (0.7 Minnow ... 1.7 a Mythic)
	fury: number, -- its rarity's number in Config.Fight.Fury (1 = normal)
	rage: number, -- 0..1: up with every click, down when you rest
	p: number, -- the bar, eased twice: line is wound in, the pull builds and fades, the fish does not jump
	p1: number,
	tired: number, -- 1 = full of fight, 0 = spent (the end of the bar)
	pos: Vector3?, -- the fish, on the water
	shore: Vector3?, -- the water under the rod's tip, eased (the tip shakes with every click, the fish must not)
	head: number, -- its heading, radians: 0 = straight away from you, + = to your right
	speed: number,
	goal: number, -- the speed it is building to
	wander: number, -- where it wants to go, from "straight out along the line": +-90 deg = across, past that = at you
	turnIn: number, -- seconds until it picks a new way
	cool: number, -- seconds until a click can make it bolt again
	look: number, -- seconds until it looks ahead for the bank again
	blocked: boolean, -- no open water either way
	fresh: boolean, -- just hooked: its first bolt has no turn to make
	side: number, -- studs across from the line of your cast (+ = your right)
	give: number, -- studs of line it has taken back
	giveShown: number, -- the same, eased
	strain: number, -- 0..1: how hard it pulls on a tight line right now (the rod and the body feel it)
	vel: Vector3, -- studs / s on the water
	ran: boolean, -- it bolted this frame
	runDir: Vector3, -- the way it bolted, in the world
	wakeAt: number,
	rng: Random,
}

function Fight.new(): State
	return {
		strength = 1,
		fury = 1,
		rage = 0,
		p = 0,
		p1 = 0,
		tired = 1,
		pos = nil,
		shore = nil,
		head = 0,
		speed = 0,
		goal = 0,
		wander = 1.3,
		turnIn = 0,
		cool = 0,
		look = 0,
		blocked = false,
		fresh = true,
		side = 0,
		give = 0,
		giveShown = 0,
		strain = 0,
		vel = Vector3.zero,
		ran = false,
		runDir = Vector3.zAxis,
		wakeAt = 0,
		rng = Random.new(),
	}
end

-- the reel starts. strength = the fish's Speed, fury = its rarity's number in Config.Fight.Fury
function Fight.start(f: State, strength: number, fury: number?)
	f.strength = math.clamp(strength, 0.4, 2.5)
	f.fury = math.clamp(fury or 1, 0.4, 3)
	f.rage, f.p, f.p1, f.tired = 0.2, 0, 0, 1 -- the bar eases up from 0: the first line comes in as the hook sets
	f.pos, f.shore = nil, nil
	f.wander = (if f.rng:NextNumber() < 0.5 then 1 else -1) * 1.3
	f.head = f.wander
	f.speed, f.goal = 0, 0
	f.turnIn, f.cool, f.look = 0.05, 0.5, 0 -- hooked: it bolts once before your first click
	f.blocked, f.fresh = false, true
	f.side, f.vel = 0, Vector3.zero
	f.give, f.giveShown, f.strain = 0, 0, 0
end

local function surge(f: State, tired: number): number
	local c = Config.Fight
	return c.Speed * f.strength ^ 0.5 * f.fury ^ 0.35 * (0.7 + 0.8 * f.rage) * (0.35 + 0.65 * tired)
end

-- it leaves the water (Client/Hooked): it picks no new way in the air
function Fight.leap(f: State, air: number)
	f.turnIn = math.max(f.turnIn, air)
	f.cool = math.max(f.cool, air)
end

-- one click on the reel (your own at once; another player's when their bar moves)
function Fight.click(f: State)
	local c = Config.Fight
	f.rage = math.min(1, f.rage + c.RagePerClick)
	f.give *= 0.35 -- you haul back most of the line it took
	if f.cool <= 0 then
		f.turnIn = -1 -- it answers the pull: it bolts (-1 = because of a click)
		f.cool = 1.1 - 0.6 * f.rage
	else
		f.goal = math.max(f.goal, surge(f, f.tired) * 0.6) -- a pull keeps it running
	end
end

-- it picks a way and bolts. theta: where it is, as an angle off your cast's line. swing: how far it may go.
-- most: the line it can take from you now, studs
local function decide(f: State, theta: number, swing: number, tired: number, clicked: boolean, most: number)
	local c = Config.Fight
	local sign = if f.wander >= 0 then 1 else -1
	if theta > swing * 0.6 then
		sign = -1 -- far out on one side: back across
	elseif theta < -swing * 0.6 then
		sign = 1
	elseif f.rng:NextNumber() < (if clicked then 0.35 else 0.7) then
		sign = -sign -- a pulled fish mostly runs harder the same way; left alone it changes its mind
	end
	-- mostly away from you and to one side (it strains on the line, takes some, slides over in an arc);
	-- sometimes flat across; one time in ten it runs at you
	local roll = f.rng:NextNumber()
	local deg = if roll < 0.1 then f.rng:NextNumber(115, 150) elseif roll < 0.3 then f.rng:NextNumber(70, 100) else f.rng:NextNumber(20, 65)
	f.wander = sign * math.rad(deg)
	-- a run away from you rips line off the reel: the float goes out with it, till you haul it back
	f.give = math.min(math.max(most, f.give), f.give + most * 0.6 * math.max(0, math.cos(f.wander)))
	f.turnIn = (c.Rest[2] + (c.Rest[1] - c.Rest[2]) * f.rage) * f.rng:NextNumber(0.75, 1.3) / f.strength ^ 0.5 * f.fury ^ 0.25
	f.goal = surge(f, tired) * f.rng:NextNumber(0.85, 1.1)
	f.ran = true
end

-- its own swimming on the water, studs / s, in the world (not what the line drags it). land: where the bobber landed
function Fight.swim(f: State, land: Vector3): Vector3
	local sh = f.shore
	if not sh then
		return Vector3.zero
	end
	local across = Vector3.new(land.X - sh.X, 0, land.Z - sh.Z)
	local away = if across.Magnitude > 0.01 then across.Unit else -Vector3.zAxis
	local side = Vector3.new(-away.Z, 0, away.X)
	return (side * math.sin(f.head) + away * math.cos(f.head)) * f.speed
end

local function wrap(a: number): number
	return (a + math.pi) % (math.pi * 2) - math.pi
end

-- land: where the bobber landed. shore: the water under the rod's tip. p: the bar, 0..1. water(pos): is that spot
-- open water. Returns the fish, on the water's level
function Fight.step(f: State, land: Vector3, shore: Vector3, p: number, dt: number, water: (Vector3) -> boolean): Vector3
	local c = Config.Fight
	local k = f.strength
	f.ran = false
	-- a rare fish never quite calms down, till it is spent
	local grudge = math.clamp((f.fury - 1) * 0.3, 0, 0.5) * f.tired
	f.rage = math.max(grudge, f.rage - c.Calm / f.fury * dt)
	local ease = 1 - math.exp(-13 * dt)
	f.p1 += (p - f.p1) * ease
	f.p += (f.p1 - f.p) * ease
	local sh = (f.shore or shore):Lerp(shore, 1 - math.exp(-4 * dt))
	f.shore = sh

	-- a flat frame on the water: `away` runs from you out along the cast, `side` is your right
	local across = Vector3.new(land.X - sh.X, 0, land.Z - sh.Z)
	local dist = across.Magnitude
	local away = if dist > 0.01 then across.Unit else -Vector3.zAxis
	local side = Vector3.new(-away.Z, 0, away.X)
	-- it rips line out fast; your haul brings it back with the weight of a fish on it
	f.giveShown += (f.give - f.giveShown) * (1 - math.exp(-(if f.give > f.giveShown then 10 else 6) * dt))
	-- line out: what the bar leaves, and what the fish took back. It can't go past it
	local line = math.max(dist * (1 - 0.8 * math.clamp(f.p, 0, 1)) + f.giveShown, 1)
	local rel = (f.pos or land) - sh
	local x, y = rel:Dot(side), rel:Dot(away)
	local r = math.sqrt(x * x + y * y)
	local theta = math.atan2(x, y)

	-- the last quarter of the bar: it is spent
	local t = math.clamp((f.p - 0.75) / 0.25, 0, 1)
	local tired = 1 - t * t * (3 - 2 * t)
	f.tired = tired
	local reach = c.Reach * k * f.fury ^ 0.5 * (0.65 + 0.95 * f.rage) * tired
	local swing = reach / math.max(r, 2)
	-- the line it can take back: more when it is angry, none when it is spent, never much of a short cast
	local most = math.min(c.Pull * k ^ 0.5 * f.fury ^ 0.8 * (0.5 + 0.5 * f.rage) * tired, dist * math.min(0.18 + 0.07 * f.fury, 0.4))

	f.cool -= dt
	f.look -= dt
	local clicked = f.turnIn < -0.5
	if f.turnIn > 0 then
		f.turnIn -= dt
	end
	if f.turnIn <= 0 then
		decide(f, theta, swing, tired, clicked, most)
	end
	-- out at the end of its swing: it turns back (no new burst, it just comes round)
	if (theta > swing and f.wander > 0) or (theta < -swing and f.wander < 0) then
		f.wander = -f.wander
	end
	-- the bank, a dock, a rock ahead: the other way, then straight back out; no way at all: it holds
	if f.look <= 0 then
		f.look = 0.12
		local here = sh + side * x + away * y
		f.blocked = true
		for _, w in { f.wander, -f.wander, 0 } do
			local a = theta + w
			if water(here + (side * math.sin(a) + away * math.cos(a)) * 2) then
				f.wander, f.blocked = w, false
				break
			end
		end
	end

	-- where it wants to head: its own way while it has fight left, the catch spot as it tires
	local want = theta + f.wander
	local wx, wy = math.sin(want), math.cos(want)
	-- to the catch spot (it weaves a little there: a spent fish is slow, not frozen)
	local cx, cy = math.sin(os.clock() * 1.7) * 0.6 - x, dist * 0.2 - y
	local cd = math.sqrt(cx * cx + cy * cy)
	if tired < 1 and cd > 1e-3 then
		wx = wx * tired + cx / cd * (1 - tired)
		wy = wy * tired + cy / cd * (1 - tired)
	end
	-- it turns in a curve, never on the spot (an angry fish turns harder)
	local turn = c.Turn * f.fury ^ 0.3 * (1 + f.rage) * (1 + 2 * (1 - tired)) * dt
	if f.fresh and f.ran then
		f.fresh = false
		f.head = math.atan2(wx, wy) -- hooked: it is already going that way
	end
	f.head += math.clamp(wrap(math.atan2(wx, wy) - f.head), -turn, turn)
	if f.ran then
		f.runDir = (side * wx + away * wy).Unit
	end

	-- speed: a burst builds, then the water slows it to a cruise
	local cruise = 1.2 * k * (0.4 + 0.6 * tired)
	if f.blocked then
		f.goal, cruise = 0, 0
	elseif tired < 0.5 then
		cruise = math.min(cruise, cd * 3) -- it arrives, it does not circle
	end
	f.goal += (cruise - f.goal) * (1 - math.exp(-1.8 * dt))
	f.speed += math.clamp(f.goal - f.speed, -14 * dt, 40 * dt)
	if tired < 1 then
		-- spent: the nearer the catch spot, the slower. It comes in and stops there
		f.speed = math.min(f.speed, cd * 4 + 14 * tired)
	end

	-- the tail beat: a small S in its path, faster when it swims faster
	local beat = math.sin(os.clock() * 9) * 0.12 * math.min(f.speed / 4, 1)
	local a = f.head + beat
	local x0, y0, r0 = x, y, r
	x += math.sin(a) * f.speed * dt
	y += math.cos(a) * f.speed * dt
	local sx, sy = x, y -- where it swam to, before the line
	-- the line: tight means no further. It slides round on the end of it
	r = math.sqrt(x * x + y * y)
	-- on a tight line, heading out: it strains and takes line back, as much as its anger lets it
	local out = if r > line - 0.05 then math.max(0, math.cos(f.head - theta)) else 0
	f.give = math.min(f.give + out * (f.speed * 0.7 + 1.5) * dt, math.max(most, f.give - 2 * dt))
	local pull = out * math.min(f.speed / (c.Speed * k ^ 0.5), 1)
	f.strain += (pull - f.strain) * (1 - math.exp(-8 * dt))
	if r > line then
		-- the reel has its own speed: line it could not take (the fish was held at a dock's edge) comes in fast,
		-- but it does not teleport
		local to = math.max(line, r0 - (20 + f.speed) * dt)
		x, y = x / r * to, y / r * to
	end

	local pos = sh + side * x + away * y
	pos = Vector3.new(pos.X, land.Y, pos.Z)
	if f.pos and not water(pos) then
		-- the line would drag it under a dock or up the bank. It stays in open water, at the edge: it may slide
		-- along it, but it gets no line back
		if r > r0 and r > 1e-3 then
			sx, sy = sx / r * r0, sy / r * r0
		end
		local slide = sh + side * sx + away * sy
		slide = Vector3.new(slide.X, land.Y, slide.Z)
		if water(slide) then
			x, y, pos = sx, sy, slide
		else
			-- nose on the wall: it flicks round, back out to open water
			x, y, pos = x0, y0, f.pos :: Vector3
			f.head = theta + f.rng:NextNumber(-0.6, 0.6)
			f.speed = math.min(f.speed, 1)
			f.goal = math.max(f.goal, 1.2 * k)
		end
	end
	local last = f.pos
	if last and dt > 1e-4 then
		local v = (pos - last) / dt
		f.vel = f.vel:Lerp(Vector3.new(v.X, 0, v.Z), 1 - math.exp(-14 * dt))
	end
	f.pos = pos
	f.side = x
	return pos
end

function Fight.advect(f: State, deltaHorizCF: CFrame)
	if f.pos then
		f.pos = deltaHorizCF:PointToWorldSpace(f.pos)
	end
	if f.shore then
		f.shore = deltaHorizCF:PointToWorldSpace(f.shore)
	end
	f.runDir = deltaHorizCF:VectorToWorldSpace(f.runDir)
	f.vel = deltaHorizCF:VectorToWorldSpace(f.vel)
end

return Fight
