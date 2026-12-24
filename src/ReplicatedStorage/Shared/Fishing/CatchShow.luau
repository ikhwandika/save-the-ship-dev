--!strict
-- CatchShow (V2.2): Flies caught fish in an arc from water to player's hand with deltaShipHorizCF advection.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = script.Parent.Parent
local FishCatalog = require(Shared:WaitForChild("FishCatalog"))
local FishingConfig = require(script.Parent:WaitForChild("FishingConfig"))

local CatchShow = {}

type ActiveFly = {
	model: Model,
	from: Vector3,
	char: Model,
	elapsed: number,
	dur: number,
	height: number,
}

local _active: { [Model]: ActiveFly } = {}

function CatchShow.flying(char: Model): boolean
	return _active[char] ~= nil
end

function CatchShow.advect(deltaHorizCF: CFrame)
	for _, fly in pairs(_active) do
		fly.from = deltaHorizCF:PointToWorldSpace(fly.from)
	end
end

function CatchShow.cancel(char: Model)
	local fly = _active[char]
	if fly then
		_active[char] = nil
		if fly.model.Parent then
			fly.model:Destroy()
		end
	end
end

function CatchShow.spawn(char: Model, speciesId: string, fromWaterPos: Vector3, parent: Instance)
	CatchShow.cancel(char)
	local def = FishCatalog.Get(speciesId)
	if not def then
		return
	end

	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local fishing = assets and assets:FindFirstChild("Fishing")
	local fishFolder = fishing and fishing:FindFirstChild("Fish")
	local tpl = if fishFolder then fishFolder:FindFirstChild(def.ModelName) else nil

	local model: Model
	if tpl and tpl:IsA("Model") then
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
		local p = Instance.new("Part")
		p.Size = Vector3.new(0.5, 0.6, math.clamp(def.Length, 1, 4))
		p.Color = def.Color
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.Parent = model
		model.PrimaryPart = p
	end

	model.Name = "CatchShow_" .. def.Id
	model.Parent = parent
	model:PivotTo(CFrame.new(fromWaterPos))

	_active[char] = {
		model = model,
		from = fromWaterPos,
		char = char,
		elapsed = 0,
		dur = FishingConfig.Catch.FlyTime,
		height = FishingConfig.Catch.Height,
	}
end

function CatchShow.step(dt: number)
	for char, fly in pairs(_active) do
		fly.elapsed += dt
		local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:FindFirstChild("HumanoidRootPart")
		if not (char.Parent and hand and hand:IsA("BasePart")) or fly.elapsed >= fly.dur then
			if fly.model.Parent then
				fly.model:Destroy()
			end
			_active[char] = nil
			continue
		end
		local u = math.clamp(fly.elapsed / fly.dur, 0, 1)
		local target = hand.Position + Vector3.new(0, 0.6, 0)
		local pos = fly.from:Lerp(target, u) + Vector3.new(0, math.sin(u * math.pi) * fly.height, 0)
		local spin = u * math.pi * 2
		fly.model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, spin, u * 0.5))
	end
end

return CatchShow
