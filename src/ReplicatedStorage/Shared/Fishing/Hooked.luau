--!strict
-- Hooked (V2.2): 3D hooked fish under the bobber (active in Mode "Bar"), with deltaShipHorizCF advection
-- and client-only visual drag clamped outside 2D hull footprint.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = script.Parent.Parent
local FishCatalog = require(Shared:WaitForChild("FishCatalog"))
local ShipConfig = require(Shared:WaitForChild("ShipConfig"))
local FishingConfig = require(script.Parent:WaitForChild("FishingConfig"))
local ShipFrame = require(script.Parent:WaitForChild("ShipFrame"))

local Hooked = {}

export type State = {
	model: Model?,
	root: BasePart?,
	bones: { Bone },
	baseC0: { CFrame },
	pos: Vector3,
	yaw: number,
	phase: number,
	jerk: number,
	jerkVel: number,
	length: number,
	back: number,
	speciesId: string?,
	dragLocal: Vector3,
	showing: boolean,
}

local MAX_DRAG = 5.0

function Hooked.new(): State
	return {
		model = nil,
		root = nil,
		bones = {},
		baseC0 = {},
		pos = Vector3.zero,
		yaw = 0,
		phase = 0,
		jerk = 0,
		jerkVel = 0,
		length = 2.0,
		back = 0.3,
		speciesId = nil,
		dragLocal = Vector3.zero,
		showing = false,
	}
end

function Hooked.destroy(h: State)
	if h.model then
		h.model:Destroy()
		h.model = nil
	end
	h.root = nil
	table.clear(h.bones)
	table.clear(h.baseC0)
	h.showing = false
	h.speciesId = nil
end

function Hooked.showing(h: State): boolean
	return h.showing
end

function Hooked.advect(h: State, deltaHorizCF: CFrame)
	if h.showing then
		h.pos = deltaHorizCF:PointToWorldSpace(h.pos)
	end
end

function Hooked.click(h: State)
	h.jerkVel += 12.0
end

local function findFishTemplate(modelName: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local fishing = assets and assets:FindFirstChild("Fishing")
	local fishFolder = fishing and fishing:FindFirstChild("Fish")
	local m = if fishFolder then fishFolder:FindFirstChild(modelName) else nil
	return if m and m:IsA("Model") then m else nil
end

function Hooked.start(h: State, speciesId: string, spawnPos: Vector3, parent: Instance)
	Hooked.destroy(h)
	local def = FishCatalog.Get(speciesId)
	if not def then
		return
	end
	h.speciesId = def.Id
	h.length = def.Length
	h.back = def.Back
	h.pos = spawnPos
	h.phase = 0
	h.jerk = 0
	h.jerkVel = 0
	h.dragLocal = Vector3.zero
	h.showing = true

	local tpl = findFishTemplate(def.ModelName)
	local model: Model
	if tpl then
		model = tpl:Clone()
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
				d.CastShadow = false
			end
		end
	else
		model = Instance.new("Model")
		model.Name = def.Id
		local p = Instance.new("Part")
		p.Size = Vector3.new(0.6, 0.7, math.max(1.2, def.Length))
		p.Color = def.Color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.Parent = model
		model.PrimaryPart = p
	end

	model.Name = "HookedFish_" .. def.Id
	model.Parent = parent
	h.model = model
	h.root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")

	if h.root then
		for _, d in ipairs(h.root:GetDescendants()) do
			if d:IsA("Bone") then
				table.insert(h.bones, d)
				table.insert(h.baseC0, d.CFrame)
			end
		end
	end
end

function Hooked.step(
	h: State,
	fightPos: Vector3,
	bobPos: Vector3,
	shipHorizCF: CFrame,
	yawRateRadPerSec: number,
	dt: number,
	barInside: boolean?,
	barFishVel: number?
)
	if not (h.showing and h.model and h.root) then
		return
	end
	local clampedDt = math.clamp(dt, 1 / 240, 0.1)

	-- Client-only visual spring lag clamped outside 2D hull footprint
	local anchorLocal = shipHorizCF:PointToObjectSpace(fightPos)
	local r = Vector3.new(anchorLocal.X, 0, anchorLocal.Z)
	local targetDrag = Vector3.new(-yawRateRadPerSec * r.Z, 0, yawRateRadPerSec * r.X) * 0.25
	if targetDrag.Magnitude > MAX_DRAG then
		targetDrag = targetDrag.Unit * MAX_DRAG
	end
	h.dragLocal = h.dragLocal:Lerp(targetDrag, 1 - math.exp(-7.0 * clampedDt))
	local combinedLocal = Vector3.new(anchorLocal.X + h.dragLocal.X, 0, anchorLocal.Z + h.dragLocal.Z)
	if ShipFrame.IsInsideHull2D(combinedLocal, 4.0) then
		combinedLocal = ShipFrame.ClampOutsideHull2D(combinedLocal, 4.0)
	end
	local waterTarget = shipHorizCF:PointToWorldSpace(combinedLocal)

	-- Mode "Bar" integration: thrash faster when outside white bar or moving fast
	local velMag = math.abs(barFishVel or 0)
	local thrashMult = (if barInside == false then 1.8 else 1.0) + math.clamp(velMag * 0.8, 0, 1.5)
	h.phase += clampedDt * 8.5 * thrashMult

	-- Spring jerk
	h.jerkVel += (-h.jerk * 90 - h.jerkVel * 12) * clampedDt
	h.jerk += h.jerkVel * clampedDt

	local submergeY = ShipConfig.OceanY - math.max(0.25, h.length * 0.12 * (1 - h.back))
	local goalPos = Vector3.new(waterTarget.X, submergeY, waterTarget.Z)
	h.pos = h.pos:Lerp(goalPos, 1 - math.exp(-10 * clampedDt))

	local dir = Vector3.new(h.pos.X - bobPos.X, 0, h.pos.Z - bobPos.Z)
	if dir.Magnitude > 0.05 then
		local targetYaw = math.atan2(-dir.X, -dir.Z)
		local diff = (targetYaw - h.yaw + math.pi) % (math.pi * 2) - math.pi
		h.yaw += diff * (1 - math.exp(-10 * clampedDt))
	end

	local rollOsc = math.sin(h.phase * 1.3) * (0.12 + math.clamp(math.abs(h.jerk) * 0.15, 0, 0.35))
	local pitchOsc = math.cos(h.phase) * 0.06
	h.model:PivotTo(CFrame.new(h.pos) * CFrame.Angles(0, h.yaw, 0) * CFrame.Angles(pitchOsc, 0, rollOsc))

	-- Procedural spine swim on Bones
	local nBones = #h.bones
	if nBones > 0 then
		for i, b in ipairs(h.bones) do
			local frac = i / nBones
			local wag = math.sin(h.phase - frac * 2.4) * (0.14 * frac * thrashMult)
			b.Transform = CFrame.Angles(0, wag, 0)
		end
	end
end

return Hooked
