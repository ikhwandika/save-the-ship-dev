--!strict
-- Bobber (V2.2): Moving-ship bobber with ShipHorizCF Hybrid anchoring + client-only visual spring drag
-- (max +-5 studs during sharp turns, clamped 2D outside HullHalfWidth(localZ) + 4).

local FishingConfig = require(script.Parent:WaitForChild("FishingConfig"))
local ShipFrame = require(script.Parent:WaitForChild("ShipFrame"))

local Bobber = {}

export type State = {
	model: Model,
	parts: { BasePart },
	offs: { CFrame },
	cfs: { CFrame },
	top: number,
	float: number,
	foot: number,
	spin: number,
	up: Vector3,
	yaw: number,
	shown: boolean,
	dragLocal: Vector3,
	dragVel: Vector3,
}

local MAX_VISUAL_DRAG = 5.0

local function plain(): Model
	local m = Instance.new("Model")
	m.Name = "Bobber"
	local function ball(size: number, color: Color3, y: number): Part
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.one * size
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.CFrame = CFrame.new(0, y, 0)
		p.Parent = m
		return p
	end
	local body = ball(0.42, FishingConfig.Colors.Bobber, 0)
	ball(0.24, FishingConfig.Colors.BobberTop, 0.17)
	m.PrimaryPart = body
	m:SetAttribute("Top", 0.29)
	return m
end

function Bobber.new(assets: Instance?, bobberName: string?, bobberSpin: number?): State
	local folder = assets and assets:FindFirstChild("Bobbers")
	local src = if folder and bobberName then folder:FindFirstChild(bobberName) else nil
	local model: Model = if src and src:IsA("Model") and src.PrimaryPart then src:Clone() else plain()
	local pivot = model:GetPivot()
	local parts: { BasePart }, offs: { CFrame } = {}, {}
	local foot = 0
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			d.CastShadow = false
			table.insert(parts, d)
			local off = pivot:ToObjectSpace(d.CFrame)
			table.insert(offs, off)
			local reach = (math.abs(off.XVector.Y) * d.Size.X + math.abs(off.YVector.Y) * d.Size.Y + math.abs(off.ZVector.Y) * d.Size.Z) / 2
			foot = math.min(foot, off.Position.Y - reach)
		elseif d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	return {
		model = model,
		parts = parts,
		offs = offs,
		cfs = table.create(#parts, CFrame.identity),
		top = (model:GetAttribute("Top") :: number?) or 0.3,
		float = (model:GetAttribute("Float") :: number?) or 0,
		foot = foot,
		spin = bobberSpin or 0,
		up = Vector3.yAxis,
		yaw = 0,
		shown = false,
		dragLocal = Vector3.zero,
		dragVel = Vector3.zero,
	}
end

function Bobber.destroy(b: State)
	b.model:Destroy()
end

function Bobber.show(b: State, parent: Instance?)
	local on = parent ~= nil
	if on ~= b.shown then
		b.shown = on
		b.model.Parent = parent
		if not on then
			b.dragLocal = Vector3.zero
			b.dragVel = Vector3.zero
		end
	end
end

function Bobber.aim(b: State, want: Vector3, rate: number, dt: number)
	local to = b.up:Lerp(want, 1 - math.exp(-rate * dt))
	if to.Magnitude > 1e-3 then
		b.up = to.Unit
	end
end

function Bobber.tie(b: State, water: Vector3): Vector3
	return water + b.up * (b.top - b.float)
end

function Bobber.foot(b: State, water: Vector3): Vector3
	return water + b.up * (b.foot * 0.9 - b.float)
end

-- Client-only visual spring lag when the ship turns fast, clamped outside 2D hull footprint
function Bobber.resolveShipWaterPos(b: State, shipHorizCF: CFrame, anchorLocal: Vector3, yawRateRadPerSec: number, dt: number): Vector3
	local clampedDt = math.clamp(dt, 1 / 240, 0.1)
	-- Tangential lag opposite to rotational sweep: v_tangential = omega x r
	local r = Vector3.new(anchorLocal.X, 0, anchorLocal.Z)
	local targetDrag = Vector3.new(-yawRateRadPerSec * r.Z, 0, yawRateRadPerSec * r.X) * 0.28
	if targetDrag.Magnitude > MAX_VISUAL_DRAG then
		targetDrag = targetDrag.Unit * MAX_VISUAL_DRAG
	end
	local k = 1 - math.exp(-7.5 * clampedDt)
	b.dragLocal = b.dragLocal:Lerp(targetDrag, k)

	local combinedLocal = Vector3.new(anchorLocal.X + b.dragLocal.X, 0, anchorLocal.Z + b.dragLocal.Z)
	if ShipFrame.IsInsideHull2D(combinedLocal, 4.0) then
		combinedLocal = ShipFrame.ClampOutsideHull2D(combinedLocal, 4.0)
	end
	return shipHorizCF:PointToWorldSpace(combinedLocal)
end

function Bobber.place(b: State, tie: Vector3?, water: Vector3?, turn: number, dt: number): Vector3
	local up = b.up
	local origin = if tie then tie - up * b.top else (water :: Vector3) - up * b.float
	b.yaw = (b.yaw + b.spin * turn * dt) % (math.pi * 2)
	local side = if math.abs(up.Z) > 0.95 then Vector3.xAxis else Vector3.zAxis
	local x = up:Cross(side).Unit
	local cf = CFrame.fromMatrix(origin, x, up) * CFrame.Angles(0, b.yaw, 0)
	for i, off in ipairs(b.offs) do
		b.cfs[i] = cf * off
	end
	if #b.parts > 0 then
		workspace:BulkMoveTo(b.parts, b.cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	return origin
end

return Bobber
