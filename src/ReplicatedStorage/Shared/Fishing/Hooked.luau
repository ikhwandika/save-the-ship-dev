--!strict
-- Hooked (V2.2): Real Vanta hooked fish (lunge from deep, leader line, FishBody swim, rare breach jumps,
-- and Leviathan Monster handoff) with deltaShipHorizCF advection.

local Shared = script.Parent.Parent
local FishCatalog = require(Shared:WaitForChild("Config"):WaitForChild("FishCatalog"))
local FishBody = require(script.Parent:WaitForChild("FishBody"))
local FishLook = require(script.Parent:WaitForChild("FishLook"))
local FishingConfig = require(script.Parent:WaitForChild("FishingConfig"))
local Monster = require(script.Parent:WaitForChild("Monster"))
local ShipFrame = require(script.Parent:WaitForChild("ShipFrame"))

local Hooked = {}

local LUNGE = 0.28
local AWAY = 0.7
local TURN = 7
local RISE = 3.5
local SHARK = 6
local RAY = 1.6

export type State = {
	body: BasePart?,
	giant: Monster.State?,
	rig: FishBody.Rig?,
	poseYaw: number,
	posePitch: number,
	poseRoll: number,
	leader: BasePart?,
	nose: number,
	long: number,
	tall: number,
	wide: number,
	leash: number,
	floor: number,
	mouth: Vector3,
	from: Vector3,
	last: Vector3?,
	vel: Vector3,
	head: number,
	turn: number,
	beat: number,
	shake: number,
	shakeVel: number,
	nod: number,
	nodVel: number,
	jerk: number,
	jerkVel: number,
	flash: number,
	flashVel: number,
	flip: number,
	side: number,
	tugAt: number,
	born: number,
	gone: number,
	tried: boolean,
	pull: Vector3,
	tension: number,
	fury: number,
	order: number,
	back: number,
	mass: number,
	clear: boolean,
	room: boolean,
	lookAt: number,
	yaw: number,
	bolted: boolean,
	rise: number,
	fit: boolean,
	selfAt: number,
	jumpAt: number,
	jt: number,
	jWind: number,
	jAir: number,
	jSink: number,
	jDip: number,
	jV0: number,
	jG: number,
	jRun: number,
	jKind: string,
	jRoll: number,
	jStage: number,
	jGo: boolean,
	jAt: Vector3,
	jVel: Vector3,
	above: boolean,
	lift: Vector3?,
	air: number,
	event: string?,
	eventAt: Vector3,
	heft: number,
}

function Hooked.new(): State
	return {
		body = nil,
		giant = nil,
		rig = nil,
		poseYaw = 0,
		posePitch = 0,
		poseRoll = 0,
		leader = nil,
		nose = 1,
		long = 2,
		tall = 1,
		wide = 0.5,
		leash = 1,
		floor = 40,
		mouth = Vector3.zero,
		from = Vector3.zero,
		last = nil,
		vel = Vector3.zero,
		head = 0,
		turn = 0,
		beat = 0,
		shake = 0,
		shakeVel = 0,
		nod = 0,
		nodVel = 0,
		jerk = 0,
		jerkVel = 0,
		flash = 0,
		flashVel = 0,
		flip = 1,
		side = 1,
		tugAt = 0,
		born = 0,
		gone = 0,
		tried = false,
		pull = Vector3.zero,
		tension = 0,
		fury = 1,
		order = 1,
		back = 0.3,
		mass = 1,
		clear = true,
		room = true,
		lookAt = 0,
		yaw = 0,
		bolted = false,
		rise = 0,
		fit = false,
		selfAt = 0,
		jumpAt = 0,
		jt = -1,
		jWind = 0.3,
		jAir = 1,
		jSink = 0.5,
		jDip = 0,
		jV0 = 0,
		jG = 30,
		jRun = 6,
		jKind = "arc",
		jRoll = 0,
		jStage = 0,
		jGo = false,
		jAt = Vector3.zero,
		jVel = Vector3.zero,
		above = false,
		lift = nil,
		air = 0,
		event = nil,
		eventAt = Vector3.zero,
		heft = 1,
	}
end

function Hooked.destroy(s: State)
	if s.giant then
		Monster.destroy(s.giant)
		s.giant = nil
	end
	if s.body then
		s.body:Destroy()
		s.body = nil
	end
	s.rig = nil
	if s.leader then
		s.leader:Destroy()
		s.leader = nil
	end
	s.gone, s.tension, s.pull = 0, 0, Vector3.zero
	s.jt, s.lift, s.event, s.above = -1, nil, nil, false
end

function Hooked.advect(s: State, deltaHorizCF: CFrame)
	if s.giant then
		Monster.advect(s.giant, deltaHorizCF)
	end
	if not (s.body or s.giant) then
		return
	end
	s.mouth = deltaHorizCF:PointToWorldSpace(s.mouth)
	s.from = deltaHorizCF:PointToWorldSpace(s.from)
	if s.last then
		s.last = deltaHorizCF:PointToWorldSpace(s.last)
	end
	if s.lift then
		s.lift = deltaHorizCF:PointToWorldSpace(s.lift)
	end
	s.jAt = deltaHorizCF:PointToWorldSpace(s.jAt)
	s.eventAt = deltaHorizCF:PointToWorldSpace(s.eventAt)
	s.vel = deltaHorizCF:VectorToWorldSpace(s.vel)
	s.jVel = deltaHorizCF:VectorToWorldSpace(s.jVel)
	s.pull = deltaHorizCF:VectorToWorldSpace(s.pull)
end

function Hooked.start(s: State, speciesId: string, weightKg: number, assets: Instance?, parent: Instance, bait: Vector3, away: Vector3)
	Hooked.destroy(s)
	s.tried = true
	local c = FishingConfig.Hooked
	local fish = FishCatalog.Get(speciesId)
	if not c.Enabled or not fish then
		return
	end
	local mc = FishingConfig.Monster
	if fish.Monster and mc and mc.Enabled and fish.Length then
		local long = mc.Length * FishLook.length(weightKg, speciesId) / fish.Length
		local big = FishLook.make(speciesId, fish.Color, weightKg, assets, long)
		big.Name = "HookedMonster"
		big.Anchored = true
		for _, p in ipairs({ big :: Instance, table.unpack(big:GetDescendants()) }) do
			if p:IsA("BasePart") then
				p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
				if not mc.Glow and p.Material == Enum.Material.Neon and p:FindFirstChild("Root") then
					p.Material = Enum.Material.SmoothPlastic
				end
			end
		end
		local giant = Monster.new(big, long / 2, parent, bait, away, 60)
		if giant then
			s.body, s.giant = big, giant
			s.long, s.tall, s.wide = long, big.Size.Y, big.Size.X
			s.born, s.gone = os.clock(), 0
			s.heft = 3.6
			s.mouth = giant.mouth
			big.Parent = parent
			return
		end
		big:Destroy()
	end

	local body = FishLook.make(speciesId, fish.Color, weightKg, assets)
	body.Name = "HookedFish"
	body.Anchored = true
	body.CastShadow = false
	for _, p in ipairs(body:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CastShadow = false
			p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		end
	end

	local leader = Instance.new("Part")
	leader.Name = "HookedLeader"
	leader.Shape = Enum.PartType.Cylinder
	leader.Anchored = true
	leader.CanCollide, leader.CanQuery, leader.CanTouch = false, false, false
	leader.CastShadow = false
	leader.Material = Enum.Material.SmoothPlastic
	leader.Color = FishingConfig.Colors.Line
	leader.Transparency = 1
	leader.Size = Vector3.new(0.1, 0.04, 0.04)
	leader.CFrame = CFrame.new(bait)

	s.floor = 40
	s.body, s.leader = body, leader
	s.long, s.tall, s.wide = body.Size.Z, body.Size.Y, body.Size.X
	s.nose = s.long * 0.47
	s.leash = math.clamp(c.Leader + 0.14 * s.long, 0.6, 2.4)
	s.born, s.gone = os.clock(), 0
	s.from = bait + away * 3 - Vector3.new(0, 3.5, 0)
	s.mouth, s.last, s.vel = s.from, nil, Vector3.zero
	s.head = math.atan2(-away.X, -away.Z)
	s.turn, s.beat, s.shake, s.shakeVel, s.nod, s.nodVel = 0, 0, 0, 0, 0, 0
	s.jerk, s.jerkVel, s.flash, s.flashVel = 0, 0, 0, 0
	s.tugAt = s.born + LUNGE
	s.side = if math.random() < 0.5 then 1 else -1
	s.pull, s.tension = Vector3.zero, 0
	s.order = FishCatalog.RarityOrder[fish.Rarity] or 1
	s.fury = FishingConfig.GetFury(fish.Rarity)
	s.rise, s.fit, s.selfAt, s.jumpAt = 0, false, 0, 0
	s.heft = math.clamp(s.long / 3, 0.6, 3.6)
	s.back = math.clamp(fish.Back or 0.3, 0.05, 0.7)
	s.mass = math.clamp(math.sqrt(2 / math.max(s.long, 0.1)), 0.35, 1.2)
	s.rig = FishBody.new(body, s.order, s.mass)
	s.clear, s.room, s.lookAt = true, true, 0
	s.yaw = s.head
	body.CFrame = CFrame.new(s.mouth)
	body.Parent = parent
	leader.Parent = parent
end

local function yank(s: State, k: number)
	local c = FishingConfig.Hooked
	local hard = (0.8 + 0.25 * s.fury) * s.mass * s.mass * math.sqrt(math.min(s.mass, 1))
	s.jerkVel += 12 * k * c.Yank
	s.shakeVel += s.flip * 15 * k * c.Shake * hard
	s.flashVel += s.flip * 7 * k * c.Shake * hard
	s.nodVel += 5 * k * c.Shake * hard
	s.flip = -s.flip
	if s.rig then
		FishBody.kick(s.rig, k)
	end
end

local function wrap(a: number): number
	return (a + math.pi) % (math.pi * 2) - math.pi
end

local function jumps(s: State): boolean
	local j = FishingConfig.Hooked.Jump
	local minOrder = FishCatalog.RarityOrder[j.From :: any] or 4
	return j ~= nil and j.Enabled and s.room and s.order >= minOrder
end

local function pause(s: State): number
	local j = FishingConfig.Hooked.Jump
	local minOrder = FishCatalog.RarityOrder[j.From :: any] or 4
	local over = math.max(s.order - minOrder, 0)
	return j.Every / (1 + 0.3 * over) * (0.75 + 0.55 * math.random())
end

local function leap(s: State, swim: Vector3): boolean
	local j = FishingConfig.Hooked.Jump
	local minOrder = FishCatalog.RarityOrder[j.From :: any] or 4
	local over = math.max(s.order - minOrder, 0)
	local power = (0.85 + 0.35 * math.random()) * (1 + 0.12 * over) * j.Height
	local apex = (1 + 0.2 * s.long) * power
	local dip = math.min(0.35 * s.tall + 0.3, math.max(s.floor - s.tall, 0))
	local g = (j.Gravity or 70) / (1 + s.long / 30)
	local v0 = math.sqrt(2 * g * (apex + dip))
	local air = 2 * v0 / g
	local wind = 0.14 + 0.01 * s.long
	local to = Vector3.new(math.sin(s.head), 0, math.cos(s.head))
	local speed = math.clamp(swim:Dot(to), 2, 9)
	s.jDip, s.jG, s.jV0, s.jAir, s.jWind = dip, g, v0, air, wind
	s.jGo, s.jVel = false, to * speed
	s.jSink = 0.28 + 0.015 * s.long
	s.jRun = 5 + 0.5 * s.long
	local side = if math.random() < 0.5 then 1 else -1
	if s.wide > s.tall * RAY then
		s.jKind, s.jRoll = "flop", side * math.rad(10) * math.random()
	elseif s.long >= SHARK then
		s.jKind, s.jRoll = "breach", side * math.rad(95 + 60 * math.random())
	elseif math.random() < math.min(0.25 + 0.25 * over, 0.85) then
		s.jKind, s.jRoll = "spin", side * math.pi * 2 * (if over >= 2 and math.random() < 0.5 then 2 else 1)
	else
		s.jKind, s.jRoll = "arc", side * math.rad(15 + 35 * math.random())
	end
	s.jt, s.jStage = 0, 0
	s.air = s.jWind + s.jAir
	s.event = "wind"
	return true
end

function Hooked.bolt(s: State)
	s.bolted = true
end

function Hooked.giant(s: State): boolean
	return s.giant ~= nil
end

function Hooked.jumping(s: State): boolean
	return s.jt >= s.jWind and s.jt < s.jWind + s.jAir
end

function Hooked.quiet(s: State): boolean
	return Hooked.jumping(s) or s.giant ~= nil
end

function Hooked.angler(s: State, at: Vector3)
	if s.giant then
		Monster.angler(s.giant, at)
	end
end

function Hooked.caught(s: State, landed: () -> (), hauled: (() -> ())?): boolean
	if s.giant and not s.giant.done then
		Monster.caught(s.giant, landed, hauled)
		return true
	end
	return false
end

function Hooked.showing(s: State): Vector3?
	local g = s.giant
	return if g and Monster.showing(g) then g.lift or g.mouth else nil
end

function Hooked.click(s: State)
	if s.giant then
		Monster.click(s.giant)
		return
	end
	if s.body and s.gone == 0 then
		yank(s, 1)
	end
end

local function fly(s: State, cf: CFrame, yaw: number, pitch0: number, roll0: number, hook: Vector3, surface: number, dt: number): CFrame
	s.jt += dt
	local air = s.jt - s.jWind
	local y: number
	local w: number
	if air < 0 then
		local k = s.jt / s.jWind
		local e = k * k * (3 - 2 * k)
		y, w, air = -s.jDip * e, e * e, 0
	elseif air < s.jAir then
		y, w = -s.jDip + s.jV0 * air - 0.5 * s.jG * air * air, 1
	else
		local k = (air - s.jAir) / s.jSink
		if k >= 1 then
			s.jt, s.lift, s.above = -1, nil, false
			s.jumpAt = os.clock() + pause(s)
			return cf
		end
		y = -s.jDip * (1 - k) * (1 + 1.6 * math.sin(math.pi * math.min(k * 1.4, 1)))
		y = math.max(y, -math.max(s.floor - s.tall - s.jDip, s.jDip))
		w, air = 1 - k * k * (3 - 2 * k), s.jAir
	end
	local u = air / s.jAir
	local ease = u * u * (3 - 2 * u)
	local vy = s.jV0 - s.jG * air
	local climb = math.atan2(vy, s.jRun)
	local pitch, roll = climb, 0
	local wag = math.rad(13)
	local stiff = if s.rig then 0.35 else 1
	if s.jKind == "breach" then
		pitch = if vy > 0 then math.min(climb, math.rad(62)) else climb * 0.3
		roll = s.jRoll * ease
		wag = math.rad(5)
	elseif s.jKind == "flop" then
		pitch = climb * 0.55
		roll = s.jRoll + math.sin(u * math.pi * 3) * math.rad(14) * (1 - u)
		wag = math.rad(4)
	elseif s.jKind == "spin" then
		roll = if u < 1 then s.jRoll * ease else 0
	else
		roll = s.jRoll * math.sin(u * math.pi)
	end
	local steady = s.head + math.clamp(s.turn * 0.1, -0.5, 0.5)
	local middle = s.mouth - Vector3.new(math.sin(steady), 0, math.cos(steady)) * s.nose
	if s.jt >= s.jWind then
		if not s.jGo then
			s.jGo, s.jAt = true, middle
		end
		middle = s.jAt + s.jVel * air
	end
	local turned = steady + s.shake * 0.3 + math.sin(air * 21 * s.mass) * wag * stiff * math.sin(u * math.pi)
	local pos = cf.Position:Lerp(Vector3.new(middle.X, cf.Position.Y, middle.Z), w) + Vector3.new(0, y, 0)
	local facing = yaw + wrap(turned - yaw) * w
	s.poseYaw, s.posePitch, s.poseRoll = facing, pitch0 + (pitch - pitch0) * w, roll0 + (roll - roll0) * w
	local out = CFrame.lookAt(pos, pos + Vector3.new(math.sin(facing), 0, math.cos(facing)))
		* CFrame.Angles(s.posePitch, 0, 0)
		* CFrame.Angles(0, 0, s.poseRoll)

	local high = pos.Y - surface
	if s.jStage == 0 and s.jt >= s.jWind and high > -0.25 * s.tall then
		s.jStage, s.above = 1, true
		s.event, s.eventAt = "out", Vector3.new(pos.X, surface, pos.Z)
	elseif s.jStage == 1 and vy < 0 and high < 0.25 * s.tall then
		s.jStage, s.above = 2, false
		s.event, s.eventAt = "in", Vector3.new(pos.X, surface, pos.Z)
	end
	local mouth = out * Vector3.new(0, 0, -s.nose)
	local reach = s.leash * 1.2
	local span = hook - mouth
	s.lift = if span.Magnitude > reach then mouth + span.Unit * reach else nil
	return out
end

function Hooked.step(s: State, hook: Vector3?, surface: number, away: Vector3, swim: Vector3, strain: number, tired: number, biting: boolean, dt: number, shipHorizCF: CFrame?)
	local giant = s.giant
	if giant then
		Monster.step(giant, hook, if hook then surface else giant.surface, if hook then away else giant.away, strain, tired, biting, dt)
		if giant.done then
			Hooked.destroy(s)
			return
		end
		s.mouth, s.lift, s.pull = giant.mouth, giant.lift, giant.pull
		s.tension = if giant.lift then 1 else 0
		if giant.event then
			s.event, s.eventAt, s.air = giant.event, giant.eventAt, giant.airTime
			giant.event = nil
		end
		return
	end
	local body, leader = s.body, s.leader
	if not body or not leader then
		return
	end
	local c = FishingConfig.Hooked
	local clock = os.clock()
	local show = math.clamp(c.Show or 0, 0, 2)
	tired = math.clamp(tired, 0, 1)
	local spent = 1 - tired
	local face = Vector3.new(math.sin(s.head), 0, math.cos(s.head))

	if not hook or s.gone ~= 0 then
		if s.gone == 0 then
			s.gone = clock
			s.vel = face * 8
			s.tension = 0
			s.jt, s.lift = -1, nil
			leader.Transparency = 1
		end
		local k = (clock - s.gone) / AWAY
		if k > 1 then
			Hooked.destroy(s)
			return
		end
		local fade = math.clamp(k * 2 - 1, 0, 1)
		if fade > 0 then
			body.Transparency = fade
			for _, p in ipairs(body:GetDescendants()) do
				if p:IsA("BasePart") then
					p.Transparency = fade
				end
			end
		end
		s.vel = s.vel:Lerp(face * 18, 1 - math.exp(-6 * dt))
		local down = math.min(4 * dt, math.max(0, s.mouth.Y - (surface - s.floor + s.tall * 0.5)))
		s.mouth += s.vel * dt - Vector3.new(0, down, 0)
		s.beat += dt * 22
		local rig = s.rig
		local yaw = s.head + (if rig then FishBody.swim(rig, dt, s.beat, 1, false) else math.sin(s.beat) * math.rad(12))
		local to = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
		body.CFrame = CFrame.lookAt(s.mouth, s.mouth + to) * CFrame.Angles(math.rad(-10), 0, 0) * CFrame.new(0, 0, s.nose)
		if rig then
			FishBody.pose(rig, dt, yaw, math.rad(-10), 0)
		end
		return
	end

	local last = s.last
	if last and dt > 1e-4 then
		local v = (hook - last) / dt
		s.vel = s.vel:Lerp(Vector3.new(v.X, 0, v.Z), 1 - math.exp(-12 * dt))
	end
	s.last = hook
	local age = (clock - s.born) / LUNGE
	local fast = swim.Magnitude

	local turned = 0
	if age >= 1 then
		local raw = away * (0.5 + spent) - (s.vel - swim) * 0.35 - s.vel * (0.3 * spent)
		if fast > 0.05 then
			raw += swim / fast * ((0.6 + fast / 6) * tired)
		end
		if raw.Magnitude > 0.05 then
			local most = if s.above then 0 else TURN * s.mass ^ 1.5 * dt
			turned = math.clamp(wrap(math.atan2(raw.X, raw.Z) - s.head), -most, most)
			s.head += turned
		end
		if biting and clock >= s.tugAt then
			s.tugAt = clock + 0.16 + 0.12 * math.random()
			yank(s, 0.45)
		end
	end

	s.fit = age >= 1 and not biting and tired > 0.45
	if s.fit and s.jt < 0 then
		if s.selfAt == 0 then
			s.selfAt = clock + 0.6 + 0.8 * math.random()
		elseif s.fury > 1.1 and clock >= s.selfAt then
			s.selfAt = clock + (1.4 + 1.2 * math.random()) / s.fury
			yank(s, 0.3 + 0.25 * (s.fury - 1))
			s.event, s.eventAt = "thrash", Vector3.new(s.mouth.X, surface, s.mouth.Z)
		end
		if jumps(s) then
			if s.jumpAt == 0 then
				s.jumpAt = clock + 0.4 + 0.5 * math.random()
			elseif clock >= s.jumpAt + (if s.bolted then 0 else 0.6) and not leap(s, swim) then
				s.jumpAt = clock + 0.4
			end
		end
	end
	s.bolted = false
	if dt > 1e-4 then
		s.turn += (turned / dt - s.turn) * (1 - math.exp(-8 * dt))
	end
	face = Vector3.new(math.sin(s.head), 0, math.cos(s.head))

	local m = s.mass
	s.shakeVel += (-1150 * m * m * s.shake - 20 * m * s.shakeVel) * dt
	s.shake = math.clamp(s.shake + s.shakeVel * dt, -0.8, 0.8)
	s.nodVel += (-700 * m * m * s.nod - 22 * m * s.nodVel) * dt
	s.nod += s.nodVel * dt
	s.jerkVel += (-420 * s.jerk - 26 * s.jerkVel) * dt
	s.jerk = math.clamp(s.jerk + s.jerkVel * dt, -0.08, 0.55)
	s.flashVel += (-600 * m * m * s.flash - 18 * m * s.flashVel) * dt
	s.flash = math.clamp(s.flash + s.flashVel * dt, -0.5, 0.5)

	local effort = math.min(1, tired * math.max(strain, math.min(fast / 8, 1), if biting then 0.55 else 0.3) * s.fury ^ 0.4)
	local heavy = math.min(s.mass, 1)
	s.beat += dt * (7 + 11 * effort + (if s.jt >= 0 then 14 else 0)) * math.sqrt(heavy)
	local sway = math.sin(s.beat) * math.rad(5 + 11 * effort) * (0.4 + 0.6 * tired) * heavy
	local rig = s.rig
	if rig then
		sway = FishBody.swim(rig, dt, s.beat, FishBody.effort(rig, (0.3 + 0.7 * effort) * (0.3 + 0.7 * tired)), s.jt >= 0)
	end
	local lie = math.min(1, s.tall / math.max(s.wide, 0.01) * 1.5)
	local roll = math.clamp(-s.turn * 0.14, -0.6, 0.6) + s.flash + spent * 1.15 * s.side * lie
	if s.wide > s.tall then
		local spare = math.max(s.floor * 0.5 - s.tall * 0.5, 0) + 0.05 * s.wide
		local most = math.asin(math.clamp(spare / ((s.wide - s.tall) * 0.5 + 0.01), 0, 1))
		if s.wide > s.tall * RAY then
			most = math.min(most, math.rad(40) - math.rad(22) * s.rise)
		end
		roll = math.clamp(roll, -most, most)
	end

	local elev = if biting then math.rad(72) else math.rad(52) + math.rad(14) * strain - math.rad(34) * spent
	local down, flatDist = s.leash * math.sin(elev), s.leash * math.cos(elev)
	local half = s.tall * 0.5 * math.abs(math.cos(roll)) + s.wide * 0.5 * math.abs(math.sin(roll))
	down *= 1 - 0.4 * math.max(s.jerk, 0)
	down = math.max(down, half + 0.08)
	s.rise += ((if biting or age < 1 or show <= 0 or not s.clear then 0 else 1) - s.rise) * (1 - math.exp(-(if s.clear then RISE else 9) * dt))
	local dive = if biting then math.rad(24) else (math.rad(8) + math.rad(14) * strain) * tired * (1 - 0.4 * s.rise)
	if s.rise > 0.001 then
		local out = s.back * show * (0.8 + 0.2 * (1 - strain)) + 0.12 * math.max(s.jerk, 0) + 0.03 * math.sin(clock * 2.3 + s.born)
		local ride = math.min(half, s.tall * 0.5) * (1 - 2 * math.clamp(out, 0, 0.9)) + s.nose * math.sin(dive)
		down += (ride - down) * s.rise
	end
	down = math.min(down, math.max(s.floor - half, 0.25))
	local slack = 1 - s.jerk
	local to = Vector3.new(hook.X, surface, hook.Z) + face * (flatDist * slack) - Vector3.new(0, down, 0)
	if shipHorizCF then
		local lp = shipHorizCF:PointToObjectSpace(to)
		if ShipFrame.IsInsideHull2D(lp, 4.0) then
			lp = ShipFrame.ClampOutsideHull2D(lp, 4.0)
			local clampedWorld = shipHorizCF:PointToWorldSpace(lp)
			to = Vector3.new(clampedWorld.X, to.Y, clampedWorld.Z)
		end
	end
	if age < 1 then
		local k = age * age * (3 - 2 * age)
		s.mouth = s.from:Lerp(to, k)
	else
		s.mouth = to
	end

	local pitch = if age < 1 then math.rad(22) * (1 - age) - dive * age else -dive
	pitch += s.nod * 0.12
	local deep = surface - s.mouth.Y
	local up = math.clamp((deep - half - 0.1) / math.max(s.long, 0.1), 0, 1)
	local room = math.clamp((s.floor - deep - s.tall * 0.3) / math.max(s.long, 0.1), 0, 1)
	pitch = math.clamp(pitch, -math.max(math.asin(up), dive * s.rise), math.asin(room))

	local yaw = s.head + math.clamp(s.turn * 0.1, -0.5, 0.5) + sway + s.shake
	s.yaw = yaw
	local look = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
	local cf = CFrame.lookAt(s.mouth, s.mouth + look) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll) * CFrame.new(0, 0, s.nose)
	s.poseYaw, s.posePitch, s.poseRoll = yaw, pitch, roll
	if s.jt >= 0 then
		cf = fly(s, cf, yaw, pitch, roll, hook, surface, dt)
		s.mouth = cf * Vector3.new(0, 0, -s.nose)
	end
	body.CFrame = cf
	if rig then
		FishBody.pose(rig, dt, s.poseYaw, s.posePitch, s.poseRoll)
	end

	s.pull = face
	s.tension = math.clamp((0.35 + 0.65 * strain + 1.5 * math.max(s.jerk, 0)) * (0.3 + 0.7 * tired), 0, 1)

	hook = s.lift or hook
	local span = s.mouth - (hook :: Vector3)
	local len = span.Magnitude
	if age < 0.8 or len < 0.02 then
		leader.Transparency = 1
	else
		local cam = workspace.CurrentCamera
		local w = FishingConfig.Line.Width
		if cam then
			local view = cam.ViewportSize.Y
			local pixel = if view > 0 then 2 * math.tan(math.rad(cam.FieldOfView) / 2) / view else 0.002
			w = math.max(w, (hook :: Vector3 - cam.CFrame.Position).Magnitude * pixel * FishingConfig.Line.MinPixels)
		end
		leader.Transparency = 0
		leader.Size = Vector3.new(len, w, w)
		leader.CFrame = CFrame.lookAt(hook :: Vector3 + span * 0.5, s.mouth) * CFrame.Angles(0, math.pi / 2, 0)
	end
end

return Hooked
