--!strict
-- Arc (V2.2): Ballistic cast arc & cast-power meter math.

local Arc = {}

function Arc.launch(power: number, look: Vector3, cast: any): Vector3
	local dist = cast.MinDistance + (cast.MaxDistance - cast.MinDistance) * math.clamp(power, 0, 1)
	local a = math.rad(cast.Angle)
	local speed = math.sqrt(dist * cast.Gravity / math.sin(2 * a))
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	return flat * speed * math.cos(a) + Vector3.yAxis * speed * math.sin(a)
end

function Arc.launchAt(origin: Vector3, target: Vector3, cast: any): Vector3
	local flat = Vector3.new(target.X - origin.X, 0, target.Z - origin.Z)
	local dx = flat.Magnitude
	if dx < 1e-3 then
		return Arc.launch(0, Vector3.new(0, 0, -1), cast)
	end
	local a = math.rad(cast.Angle)
	local dy = target.Y - origin.Y
	local denom = 2 * math.cos(a) ^ 2 * (dx * math.tan(a) - dy)
	if denom <= 1e-3 then
		return Arc.launch(1, flat, cast)
	end
	local speed = math.sqrt(cast.Gravity * dx * dx / denom)
	return flat.Unit * speed * math.cos(a) + Vector3.yAxis * speed * math.sin(a)
end

function Arc.at(origin: Vector3, vel: Vector3, gravity: number, t: number): Vector3
	return origin + vel * t - Vector3.new(0, 0.5 * gravity * t * t, 0)
end

function Arc.meter(t: number, fill: number): number
	local u = (math.max(t, 0) / math.max(fill, 0.01)) % 2
	return if u <= 1 then u else 2 - u
end

function Arc.meterRange(t0: number, t1: number, fill: number): (number, number)
	local lo, hi = math.huge, -math.huge
	local n = math.max(2, math.ceil((t1 - t0) / (fill / 20)))
	for i = 0, n do
		local v = Arc.meter(t0 + (t1 - t0) * i / n, fill)
		lo, hi = math.min(lo, v), math.max(hi, v)
	end
	return lo, hi
end

return Arc
