--!strict
-- Water (V2.2): Analytical OceanY=0 sea level (0 raycasts to OceanTiles; immune to CanQuery=false & StreamingEnabled).

local ShipConfig = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("ShipConfig"))

local Water = {}

local ON_SEA = 0.25

function Water.seaLevel(): number
	return ShipConfig.OceanY
end

function Water.isWater(hit: RaycastResult): boolean
	return hit.Material == Enum.Material.Water or hit.Instance:HasTag("FishingWater")
end

function Water.ride(pos: Vector3): Vector3
	return Vector3.new(pos.X, ShipConfig.OceanY, pos.Z)
end

function Water.onSea(pos: Vector3): boolean
	return math.abs(pos.Y - ShipConfig.OceanY) < ON_SEA
end

function Water.height(_pos: Vector3): number
	return ShipConfig.OceanY
end

function Water.wave(_pos: Vector3): (number, Vector3)
	return ShipConfig.OceanY, Vector3.yAxis
end

-- Intersect a cast arc step against analytical sea plane Y = ShipConfig.OceanY
function Water.along(from: Vector3, step: Vector3, params: RaycastParams?): (Vector3?, boolean, number)
	local flat = ShipConfig.OceanY
	local hit = if params then workspace:Raycast(from, step, params) else nil
	if from.Y >= flat and from.Y + step.Y <= flat and step.Y < -1e-5 then
		local k = math.clamp((from.Y - flat) / -step.Y, 0, 1)
		local seaPos = Vector3.new(from.X + step.X * k, flat, from.Z + step.Z * k)
		if not hit or (hit.Position - from).Magnitude >= (seaPos - from).Magnitude then
			return seaPos, true, k
		end
	end
	if hit then
		local mag = math.max(step.Magnitude, 1e-6)
		return hit.Position, Water.isWater(hit), (hit.Position - from).Magnitude / mag
	end
	return nil, false, 1
end

function Water.below(from: Vector3, depth: number, params: RaycastParams?): (Vector3?, boolean)
	return Water.along(from, Vector3.new(0, -depth, 0), params)
end

return Water
