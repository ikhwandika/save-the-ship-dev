--!strict
-- Bar (V2.2): Mode "Bar" minigame physics & shared server/client fastest-time math.

local FishingConfig = require(script.Parent:WaitForChild("FishingConfig"))

local Bar = {}

export type State = {
	x: number,
	v: number,
	fish: number,
	target: number,
	retarget: number,
	progress: number,
	done: boolean,
	inside: boolean,
	fishVel: number,
	holds: number,
	holdSec: number,
	wasHolding: boolean,
}

local _rng = Random.new()

function Bar.new(): State
	return {
		x = 0.5 - FishingConfig.Bar.BoxSize / 2,
		v = 0,
		fish = 0.72,
		target = 0.72,
		retarget = 0.6,
		progress = FishingConfig.Bar.Start,
		done = false,
		inside = false,
		fishVel = 0,
		holds = 0,
		holdSec = 0,
		wasHolding = false,
	}
end

function Bar.reset(b: State)
	b.x = 0.5 - FishingConfig.Bar.BoxSize / 2
	b.v = 0
	b.fish = 0.72
	b.target = 0.72
	b.retarget = 0.6
	b.progress = FishingConfig.Bar.Start
	b.done = false
	b.inside = true
	b.fishVel = 0
	b.holds = 0
	b.holdSec = 0
	b.wasHolding = false
end

-- Effective fill rate scaled by Rod.ReelSpeed and Fish.Speed
function Bar.effectiveFill(rodReelSpeed: number?, fishSpeed: number?): number
	local rSpeed = if type(rodReelSpeed) == "number" and rodReelSpeed > 0 then rodReelSpeed else 1.0
	local fSpeed = if type(fishSpeed) == "number" and fishSpeed > 0 then fishSpeed else 1.0
	return FishingConfig.Bar.Fill * rSpeed / (0.65 + 0.35 * fSpeed)
end

-- Shared dynamic minimum reel duration for server anti-exploit validation
function Bar.minServerReelSec(rodReelSpeed: number?, fishSpeed: number?): number
	local effFill = math.max(0.05, Bar.effectiveFill(rodReelSpeed, fishSpeed))
	local fastestSec = (1 - FishingConfig.Bar.Start) / effFill
	return math.max(1.5, fastestSec * 0.85)
end

function Bar.step(b: State, holding: boolean, dt: number, fishSpeed: number, rodReelSpeed: number?)
	local c = FishingConfig.Bar
	local effFill = Bar.effectiveFill(rodReelSpeed, fishSpeed)
	if holding and not b.wasHolding then
		b.holds += 1
	end
	b.wasHolding = holding

	local left = math.clamp(dt, 0, 0.1)
	if holding then
		b.holdSec += left
	end
	while left > 0 do
		local h = math.min(left, 1 / 120)
		left -= h
		b.v += (if holding then c.Lift else -c.Gravity) * h
		b.x += b.v * h
		local maxX = 1 - c.BoxSize
		if b.x < 0 then
			b.x, b.v = 0, -b.v * c.Bounce
		elseif b.x > maxX then
			b.x, b.v = maxX, -b.v * c.Bounce
		end
		b.retarget -= h
		if b.retarget <= 0 then
			b.target = _rng:NextNumber(0.06, 0.94)
			b.retarget = _rng:NextNumber(0.45, 1.5) / math.max(0.4, fishSpeed)
		end
		local before = b.fish
		local k = 1 - math.exp(-(1.6 + fishSpeed * 1.6) * h)
		b.fish += (b.target - b.fish) * k
		b.fishVel = (b.fish - before) / h
		b.inside = b.fish >= b.x and b.fish <= b.x + c.BoxSize
		b.progress = math.clamp(b.progress + (if b.inside then effFill else -c.Drain) * h, 0, 1)
		if b.progress >= 1 then
			b.done = true
		end
	end
end

return Bar
