--!strict
-- Merchant (V2.4B): Drives Vanta's FishMerchant R6 rig (head tracking nearest player, idle sway/cheer,
-- and Bucket rocking when sold fish land via SellToss). Zero dependency on Bag.luau or StarterGui.FishingTalk.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(script.Parent:WaitForChild("FishingConfig"))

export type State = {
	model: Model,
	root: BasePart,
	neck: Motor6D?,
	neckRest: CFrame,
	rightSh: Motor6D?,
	rightRest: CFrame,
	wood: BasePart?,
	woodAt: CFrame,
	mouth: BasePart?,
	rock: Vector3,
	rockVel: Vector3,
	cheerUntil: number,
	yaw: number,
	pitch: number,
	seed: number,
}

local Merchant = {}
local _merchants: { [BasePart]: State } = {}

local function findJoint(model: Model, name: string): Motor6D?
	local j = model:FindFirstChild(name, true)
	return if j and j:IsA("Motor6D") then j else nil
end

local function addMerchant(inst: Instance)
	local root: BasePart? = if inst:IsA("BasePart")
		then inst
		elseif inst:IsA("Model") then (inst.PrimaryPart or inst:FindFirstChild("HumanoidRootPart") or inst:FindFirstChildWhichIsA("BasePart")) :: BasePart?
		else nil
	if not root or _merchants[root] then
		return
	end
	local model = if inst:IsA("Model") then inst else root:FindFirstAncestorOfClass("Model")
	if not model then
		return
	end
	local bucket = model:FindFirstChild("Bucket", true)
	local wood = if bucket then bucket:FindFirstChild("Wood") :: BasePart? else nil
	local mouth = if bucket then bucket:FindFirstChild("Mouth") :: BasePart? else nil
	local neck = findJoint(model, "Neck")
	local rightSh = findJoint(model, "Right Shoulder")

	_merchants[root] = {
		model = model,
		root = root,
		neck = neck,
		neckRest = if neck then neck.C0 else CFrame.identity,
		rightSh = rightSh,
		rightRest = if rightSh then rightSh.C0 else CFrame.identity,
		wood = wood,
		woodAt = if wood then wood.CFrame else CFrame.identity,
		mouth = mouth,
		rock = Vector3.zero,
		rockVel = Vector3.zero,
		cheerUntil = 0,
		yaw = 0,
		pitch = 0,
		seed = math.random() * 10,
	}
end

local function removeMerchant(inst: Instance)
	for root, st in pairs(_merchants) do
		if root == inst or st.model == inst then
			_merchants[root] = nil
		end
	end
end

function Merchant.target(pos: Vector3, maxRange: number): State?
	local best: State? = nil
	local bestDist = maxRange
	for _, st in pairs(_merchants) do
		if st.root:IsDescendantOf(Workspace) and st.mouth then
			local d = (st.root.Position - pos).Magnitude
			if d <= bestDist then
				bestDist = d
				best = st
			end
		end
	end
	return best
end

function Merchant.incoming(m: State, _count: number, _airSec: number, _bestOrder: number)
	m.cheerUntil = math.max(m.cheerUntil, os.clock() + 1.2)
end

function Merchant.landed(m: State, vel: Vector3, heft: number)
	local push = Vector3.new(vel.Z, 0, -vel.X)
	if push.Magnitude > 0.01 then
		m.rockVel += push.Unit * (1.8 * heft)
	end
end

function Merchant.sale(m: State)
	m.cheerUntil = os.clock() + 1.4
end

local function step(dt: number)
	local cam = Workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else nil
	local now = os.clock()
	dt = math.min(dt, 1 / 20)

	for root, st in pairs(_merchants) do
		if not root:IsDescendantOf(Workspace) then
			continue
		end
		if eye and (root.Position - eye).Magnitude > Config.Merchant.Range then
			continue
		end

		-- Nearest player head tracking
		local nearestHead: BasePart? = nil
		local bestD = Config.Merchant.LookRange
		for _, p in ipairs(Players:GetPlayers()) do
			local head = p.Character and p.Character:FindFirstChild("Head") :: BasePart?
			if head then
				local d = (head.Position - root.Position).Magnitude
				if d < bestD then
					bestD = d
					nearestHead = head
				end
			end
		end

		local goalYaw, goalPitch = 0, 0
		if nearestHead then
			local rel = root.CFrame:PointToObjectSpace(nearestHead.Position)
			goalYaw = math.clamp(math.atan2(-rel.X, -rel.Z), -math.rad(60), math.rad(60))
			goalPitch = math.clamp(math.atan2(rel.Y - 1.5, math.sqrt(rel.X * rel.X + rel.Z * rel.Z)), -math.rad(25), math.rad(35))
		end
		local k = 1 - math.exp(-8 * dt)
		st.yaw += (goalYaw - st.yaw) * k
		st.pitch += (goalPitch - st.pitch) * k

		if st.neck and st.neck.Parent then
			st.neck.C0 = st.neckRest * CFrame.Angles(0, st.yaw, 0) * CFrame.Angles(st.pitch, 0, 0)
		end
		if st.rightSh and st.rightSh.Parent then
			local wave = if now < st.cheerUntil
				then math.rad(95) + math.sin(now * 14) * math.rad(18)
				else math.sin(now * 1.8 + st.seed) * math.rad(6)
			st.rightSh.C0 = st.rightRest * CFrame.Angles(0, 0, wave)
		end
		if st.wood and st.wood.Parent then
			st.rockVel += (-120 * st.rock - 12 * st.rockVel) * dt
			st.rock += st.rockVel * dt
			st.wood.CFrame = st.woodAt * CFrame.Angles(st.rock.X, 0, st.rock.Z)
		end
	end
end

function Merchant.start()
	if not Config.Merchant.Enabled then
		return
	end
	for _, inst in ipairs(CollectionService:GetTagged(Config.Sell.Tag)) do
		addMerchant(inst)
	end
	CollectionService:GetInstanceAddedSignal(Config.Sell.Tag):Connect(addMerchant)
	CollectionService:GetInstanceRemovedSignal(Config.Sell.Tag):Connect(removeMerchant)
	RunService.RenderStepped:Connect(step)
end

return Merchant
