--!strict
-- ShipFrame (V2.2): Ship-relative horizontal coordinate frame & 2D hull/deck validation
-- for Moving-Ship Fishing (ShipHorizCF Hybrid).

local Workspace = game:GetService("Workspace")

local ShipConfig = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("ShipConfig"))

local ShipFrame = {}

function ShipFrame.IsFiniteNum(n: any): boolean
	return type(n) == "number" and n == n and math.abs(n) < 1e9
end

function ShipFrame.IsFiniteVec3(v: any): boolean
	return typeof(v) == "Vector3"
		and v.X == v.X
		and v.Y == v.Y
		and v.Z == v.Z
		and math.abs(v.X) < 1e6
		and math.abs(v.Y) < 1e6
		and math.abs(v.Z) < 1e6
end

function ShipFrame.GetVessel(): Model?
	local v = Workspace:FindFirstChild(ShipConfig.VesselName)
	return if v and v:IsA("Model") then v else nil
end

function ShipFrame.GetShipRoot(): BasePart?
	local v = ShipFrame.GetVessel()
	return if v then v.PrimaryPart else nil
end

function ShipFrame.ExtractYaw(cf: CFrame): number
	local look = cf.LookVector
	return math.atan2(-look.X, -look.Z)
end

-- Canonical horizontal frame anchored at ShipConfig.OceanY (0) with only ship yaw (no roll/pitch)
function ShipFrame.GetShipHorizCF(shipRoot: BasePart?): CFrame
	local root = shipRoot or ShipFrame.GetShipRoot()
	if not root then
		return CFrame.new(0, ShipConfig.OceanY, 0)
	end
	local pos = root.Position
	local yaw = ShipFrame.ExtractYaw(root.CFrame)
	return CFrame.new(pos.X, ShipConfig.OceanY, pos.Z) * CFrame.Angles(0, yaw, 0)
end

-- Approximate 2D hull half-width at localZ (tapers at bow -Z and stern +Z)
function ShipFrame.HullHalfWidth(localZ: number): number
	local maxHalf = ShipConfig.ShipBeam * 0.5 -- 30 studs on S.S. Mayday
	local az = math.abs(localZ)
	if az <= 38 then
		return maxHalf
	elseif az <= 74 then
		local t = (az - 38) / 36
		return maxHalf * (1 - 0.58 * t)
	end
	return maxHalf * 0.42
end

function ShipFrame.IsInsideHull2D(localPos: Vector3, margin: number?): boolean
	local m = margin or 4.0
	if math.abs(localPos.Z) > 76 then
		return false
	end
	return math.abs(localPos.X) <= (ShipFrame.HullHalfWidth(localPos.Z) + m)
end

-- Push a 2D local point outside the ship's hull footprint + margin
function ShipFrame.ClampOutsideHull2D(localPos: Vector3, margin: number?): Vector3
	local m = margin or 4.0
	if math.abs(localPos.Z) > 76 then
		return Vector3.new(localPos.X, ShipConfig.OceanY, localPos.Z)
	end
	local minX = ShipFrame.HullHalfWidth(localPos.Z) + m
	if math.abs(localPos.X) < minX then
		local signX = if localPos.X >= 0 then 1 else -1
		if math.abs(localPos.X) < 0.5 and math.abs(localPos.Z) < 60 then
			return Vector3.new(signX * minX, ShipConfig.OceanY, localPos.Z)
		end
		return Vector3.new(signX * minX, ShipConfig.OceanY, localPos.Z)
	end
	return Vector3.new(localPos.X, ShipConfig.OceanY, localPos.Z)
end

function ShipFrame.IsOnUpperDeck(localPos: Vector3): boolean
	return localPos.Y >= (ShipConfig.DeckUpperY - 1.5)
end

return ShipFrame
