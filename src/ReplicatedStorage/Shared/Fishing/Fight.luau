--!strict
-- Fight (V2.2): Tug-of-war fish swim state active in Mode "Bar", with deltaShipHorizCF advection
-- and Secret rarity fury scaling (Leviathan = 2.8x).

local FishingConfig = require(script.Parent:WaitForChild("FishingConfig"))
local ShipFrame = require(script.Parent:WaitForChild("ShipFrame"))

local Fight = {}

export type State = {
	strength: number,
	fury: number,
	rage: number,
	p: number,
	p1: number,
	tired: number,
	pos: Vector3?,
	shore: Vector3?,
	head: number,
	speed: number,
	goal: number,
	wander: number,
	turnIn: number,
	cool: number,
	look: number,
	fresh: boolean,
	give: number,
	giveShown: number,
	strain: number,
	vel: Vector3,
	ran: boolean,
	runDir: Vector3,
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
		fresh = true,
		give = 0,
		giveShown = 0,
		strain = 0,
		vel = Vector3.zero,
		ran = false,
		runDir = Vector3.zAxis,
		rng = Random.new(),
	}
end

function Fight.start(f: State, strength: number, fury: number?)
	f.strength = math.clamp(strength, 0.4, 2.5)
	f.fury = math.clamp(fury or 1, 0.4, 3.5)
	f.rage, f.p, f.p1, f.tired = 0.2, 0, 0, 1
	f.pos, f.shore = nil, nil
	f.wander = (if f.rng:NextNumber() < 0.5 then 1 else -1) * 1.3
	f.head = f.wander
	f.speed, f.goal = 0, 0
	f.turnIn, f.cool, f.look = 0.05, 0.5, 0
	f.fresh = true
	f.vel = Vector3.zero
	f.give, f.giveShown, f.strain = 0, 0, 0
end

function Fight.advect(f: State, deltaHorizCF: CFrame)
	if f.pos then
		f.pos = deltaHorizCF:PointToWorldSpace(f.pos)
	end
	if f.shore then
		f.shore = deltaHorizCF:PointToWorldSpace(f.shore)
	end
	f.vel = deltaHorizCF:VectorToWorldSpace(f.vel)
	f.runDir = deltaHorizCF:VectorToWorldSpace(f.runDir)
end

local function surge(f: State, tired: number): number
	local c = FishingConfig.Fight
	return c.Speed * f.strength ^ 0.5 * f.fury ^ 0.35 * (0.7 + 0.8 * f.rage) * (0.35 + 0.65 * tired)
end

function Fight.click(f: State)
	local c = FishingConfig.Fight
	f.rage = math.min(1, f.rage + c.RagePerClick)
	f.give *= 0.35
	if f.cool <= 0 then
		f.turnIn = -1
		f.cool = 1.1 - 0.6 * f.rage
	else
		f.goal = math.max(f.goal, surge(f, f.tired) * 0.6)
	end
end

local function decide(f: State, theta: number, swing: number, tired: number, clicked: boolean, most: number)
	local c = FishingConfig.Fight
	local sign = if f.wander >= 0 then 1 else -1
	if theta > swing * 0.6 then
		sign = -1
	elseif theta < -swing * 0.6 then
		sign = 1
	elseif f.rng:NextNumber() < (if clicked then 0.35 else 0.7) then
		sign = -sign
	end
	local roll = f.rng:NextNumber()
	local deg = if roll < 0.1 then f.rng:NextNumber(115, 150) elseif roll < 0.3 then f.rng:NextNumber(70, 100) else f.rng:NextNumber(20, 65)
	f.wander = sign * math.rad(deg)
	f.give = math.min(math.max(most, f.give), f.give + most * 0.6 * math.max(0, math.cos(f.wander)))
	f.turnIn = (c.Rest[2] + (c.Rest[1] - c.Rest[2]) * f.rage) * f.rng:NextNumber(0.75, 1.3) / f.strength ^ 0.5 * f.fury ^ 0.25
	f.goal = surge(f, tired) * f.rng:NextNumber(0.85, 1.1)
	f.ran = true
end

local function wrap(a: number): number
	return (a + math.pi) % (math.pi * 2) - math.pi
end

function Fight.step(f: State, land: Vector3, shore: Vector3, p: number, dt: number, shipHorizCF: CFrame?): Vector3
	local c = FishingConfig.Fight
	local k = f.strength
	f.ran = false
	local grudge = math.clamp((f.fury - 1) * 0.3, 0, 0.5) * f.tired
	f.rage = math.max(grudge, f.rage - c.Calm / f.fury * dt)
	local ease = 1 - math.exp(-13 * dt)
	f.p1 += (p - f.p1) * ease
	f.p += (f.p1 - f.p) * ease
	local sh = (f.shore or shore):Lerp(shore, 1 - math.exp(-4 * dt))
	f.shore = sh

	local across = Vector3.new(land.X - sh.X, 0, land.Z - sh.Z)
	local dist = across.Magnitude
	local away = if dist > 0.01 then across.Unit else -Vector3.zAxis
	local side = Vector3.new(-away.Z, 0, away.X)

	f.giveShown += (f.give - f.giveShown) * (1 - math.exp(-(if f.give > f.giveShown then 10 else 6) * dt))
	local line = math.max(dist * (1 - 0.8 * math.clamp(f.p, 0, 1)) + f.giveShown, 1)
	local rel = (f.pos or land) - sh
	local x, y = rel:Dot(side), rel:Dot(away)
	local r = math.sqrt(x * x + y * y)
	local theta = math.atan2(x, y)

	local t = math.clamp((f.p - 0.75) / 0.25, 0, 1)
	local tired = 1 - t * t * (3 - 2 * t)
	f.tired = tired
	local reach = c.Reach * k * f.fury ^ 0.5 * (0.65 + 0.95 * f.rage) * tired
	local swing = reach / math.max(r, 2)
	local most = math.min(c.Pull * k ^ 0.5 * f.fury ^ 0.8 * (0.5 + 0.5 * f.rage) * tired, dist * math.min(0.18 + 0.07 * f.fury, 0.4))

	f.cool = math.max(0, f.cool - dt)
	f.turnIn -= dt
	if f.turnIn <= 0 then
		decide(f, theta, swing, tired, f.turnIn == -1, most)
	end

	local diff = wrap(f.wander - f.head)
	local maxTurn = c.Turn * (0.8 + 1.2 * f.rage) * dt
	f.head = wrap(f.head + math.clamp(diff, -maxTurn, maxTurn))
	f.speed += (f.goal - f.speed) * (1 - math.exp(-7 * dt))
	local moveDir = side * math.sin(f.head) + away * math.cos(f.head)
	f.vel = moveDir * f.speed

	local nextPos = (f.pos or land) + f.vel * dt
	local relNext = nextPos - sh
	if relNext.Magnitude > line then
		relNext = relNext.Unit * line
		nextPos = sh + relNext
		f.strain = math.clamp(f.speed / math.max(c.Speed, 1), 0.2, 1)
	else
		f.strain *= math.exp(-5 * dt)
	end

	-- Clamp outside own ship 2D hull footprint
	if shipHorizCF then
		local lp = shipHorizCF:PointToObjectSpace(nextPos)
		if ShipFrame.IsInsideHull2D(lp, 4.0) then
			lp = ShipFrame.ClampOutsideHull2D(lp, 4.0)
			nextPos = shipHorizCF:PointToWorldSpace(lp)
		end
	end

	f.pos = Vector3.new(nextPos.X, land.Y, nextPos.Z)
	return f.pos :: Vector3
end

return Fight
