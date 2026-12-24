--!strict
-- Monster (V2.2): Secret Leviathan breach/tail-slap visual beside S.S. Mayday with deltaShipHorizCF advection.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShipConfig = require(script.Parent.Parent:WaitForChild("ShipConfig"))
local ShipFrame = require(script.Parent:WaitForChild("ShipFrame"))

local Monster = {}

export type State = {
	model: Model?,
	center: Vector3,
	yaw: number,
	elapsed: number,
	active: boolean,
}

function Monster.new(): State
	return {
		model = nil,
		center = Vector3.zero,
		yaw = 0,
		elapsed = 0,
		active = false,
	}
end

function Monster.advect(m: State, deltaHorizCF: CFrame)
	if m.active then
		m.center = deltaHorizCF:PointToWorldSpace(m.center)
	end
end

function Monster.destroy(m: State)
	if m.model then
		m.model:Destroy()
		m.model = nil
	end
	m.active = false
end

function Monster.start(m: State, waterPos: Vector3, shipHorizCF: CFrame, parent: Instance)
	Monster.destroy(m)
	local lp = shipHorizCF:PointToObjectSpace(waterPos)
	if ShipFrame.IsInsideHull2D(lp, 10.0) then
		lp = ShipFrame.ClampOutsideHull2D(lp, 10.0)
	end
	m.center = shipHorizCF:PointToWorldSpace(lp)
	m.yaw = ShipFrame.ExtractYaw(shipHorizCF)
	m.elapsed = 0
	m.active = true

	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local fishing = assets and assets:FindFirstChild("Fishing")
	local fishFolder = fishing and fishing:FindFirstChild("Fish")
	local tpl = if fishFolder then fishFolder:FindFirstChild("Leviathan") else nil
	if tpl and tpl:IsA("Model") then
		local clone = tpl:Clone()
		clone.Name = "FishingMonster_Leviathan"
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
				d.CastShadow = false
			end
		end
		clone.Parent = parent
		m.model = clone
	end
end

function Monster.step(m: State, dt: number)
	if not (m.active and m.model) then
		return
	end
	m.elapsed += dt
	local breachY = ShipConfig.OceanY - 2.0 + math.sin(m.elapsed * 2.1) * 5.5
	local pitch = math.cos(m.elapsed * 2.1) * 0.35
	m.model:PivotTo(CFrame.new(m.center.X, breachY, m.center.Z) * CFrame.Angles(pitch, m.yaw + m.elapsed * 0.35, 0))
end

return Monster
