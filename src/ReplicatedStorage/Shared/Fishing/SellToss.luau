--!strict
-- SellToss (V2.4B): Adapted from VantaFishing Client/SellToss. Throws sold fish from the player's
-- hand into FishMerchant's Bucket with WaterFx.plop & bucket rock.

local RunService = game:GetService("RunService")

local Shared = script.Parent.Parent
local FishCatalog = require(Shared:WaitForChild("Config"):WaitForChild("FishCatalog"))
local Config = require(script.Parent:WaitForChild("FishingConfig"))
local FishLook = require(script.Parent:WaitForChild("FishLook"))
local Merchant = require(script.Parent:WaitForChild("Merchant"))
local WaterFx = require(script.Parent:WaitForChild("WaterFx"))

local SellToss = {}

local GRAVITY = 70
local WIND_UP = 0.12
local ARM_DOWN = 0.24
local FAR = 14
local AIR = 0.75
local DOWN = Vector3.new(0, -1, 0)

type Fish = { n: string, w: number }
type Flight = { body: BasePart, from: Vector3, vel: Vector3, t0: number, time: number, turn: CFrame, spin: Vector3, heft: number, last: boolean, m: Merchant.State }
type Throw = {
	char: Model,
	m: Merchant.State,
	list: { Fish },
	next: number,
	t0: number,
	last: number,
	base: { [any]: CFrame },
	wrote: { [any]: CFrame },
}

local fx: Instance? = nil
local flights: { Flight } = {}
local throws: { [Model]: Throw } = {}

local function hand(char: Model): Vector3?
	local h = char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")
	if h and h:IsA("BasePart") then
		return (h.CFrame * CFrame.new(0, -h.Size.Y / 2 - 0.1, 0)).Position
	end
	return nil
end

type Limb = { j: any, c0: CFrame, c1: CFrame, from: BasePart? }

local function limb(p: Instance?, name: string): Limb?
	local j = p and p:FindFirstChild(name)
	if j and j:IsA("Motor6D") then
		return { j = j, c0 = j.C0, c1 = j.C1, from = j.Part0 }
	elseif j and j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then
		local parent = j.Attachment0.Parent
		return { j = j, c0 = j.Attachment0.CFrame, c1 = j.Attachment1.CFrame, from = if parent and parent:IsA("BasePart") then parent else nil }
	end
	return nil
end

local function shoulder(char: Model): (Limb?, Limb?)
	local sh = limb(char:FindFirstChild("LeftUpperArm"), "LeftShoulder")
	if sh then
		return sh, limb(char:FindFirstChild("LeftLowerArm"), "LeftElbow")
	end
	return limb(char:FindFirstChild("Torso"), "Left Shoulder"), nil
end

local function animated(t: Throw, j: any): CFrame
	local now = j.Transform
	local base = if t.wrote[j] == now then t.base[j] or now else now
	t.base[j] = base
	return base
end

local function release(t: Throw, f: Fish, last: boolean)
	local from = hand(t.char)
	local mouth = t.m.mouth
	if not from or not mouth then
		return
	end
	local row = FishCatalog.Get(f.n)
	local assets = FishLook.getAssetsFolder()
	local length = math.min(FishLook.length(f.w, f.n), Config.Sell.TossSize)
	local body = FishLook.make(f.n, if row then row.Color else Color3.new(1, 1, 1), f.w, assets, length)
	body.Name = "SoldFish"
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	local a, r = math.random() * math.pi * 2, math.random() * 0.4
	local to = mouth.Position + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local time = math.clamp(flat.Magnitude / 24, 0.42, 0.75) + math.random() * 0.08
	local vel = (to - from) / time + Vector3.new(0, GRAVITY * time / 2, 0)
	body.CFrame = CFrame.lookAt(from, from + vel)
	body.Parent = fx
	table.insert(flights, {
		body = body,
		from = from,
		vel = vel,
		t0 = os.clock(),
		time = time,
		turn = CFrame.Angles(0, 0, math.random() * math.pi * 2),
		spin = Vector3.new((math.random() - 0.3) * 9, 0, (math.random() - 0.5) * 7),
		heft = math.clamp(length / Config.Sell.TossSize, 0.5, 1),
		last = last,
		m = t.m,
	})
end

local function render()
	local clock = os.clock()
	for _, t in pairs(throws) do
		while t.next <= #t.list and clock >= t.t0 + WIND_UP + (t.next - 1) * Config.Sell.TossGap do
			release(t, t.list[t.next], t.next == #t.list)
			t.next += 1
		end
	end
	for i = #flights, 1, -1 do
		local f = flights[i]
		local t = clock - f.t0
		if t >= f.time or not f.body.Parent then
			local at = f.from + f.vel * f.time + DOWN * (GRAVITY * f.time * f.time / 2)
			f.body:Destroy()
			table.remove(flights, i)
			WaterFx.plop(at)
			Merchant.landed(f.m, f.vel, f.heft)
			if f.last then
				Merchant.sale(f.m)
			end
		else
			local pos = f.from + f.vel * t + DOWN * (GRAVITY * t * t / 2)
			local way = f.vel + DOWN * (GRAVITY * t)
			f.body.CFrame = CFrame.lookAt(pos, pos + way) * f.turn * CFrame.Angles(f.spin.X * t, 0, f.spin.Z * t)
		end
	end
end

local function turn(from: Vector3, to: Vector3, part: number, more: number): CFrame
	local axis = from:Cross(to)
	if axis.Magnitude < 1e-4 then
		return CFrame.identity
	end
	local angle = math.acos(math.clamp(from:Dot(to), -1, 1)) * part + more
	return CFrame.fromAxisAngle(axis.Unit, math.max(angle, 0))
end

local function pose()
	local clock = os.clock()
	for char, t in pairs(throws) do
		local age = clock - t.t0
		local done = age > t.last + ARM_DOWN or not char.Parent
		local sh, el = shoulder(char)
		local chest = sh and sh.from
		local mouth = t.m.mouth
		if done or not (sh and chest and mouth) then
			if char.Parent then
				char:SetAttribute("STS_SellTossActive", nil)
			end
			throws[char] = nil
			continue
		end
		char:SetAttribute("STS_SellTossActive", true)
		local k = math.clamp(age / WIND_UP, 0, 1) * (1 - math.clamp((age - t.last) / ARM_DOWN, 0, 1))
		k = k * k * (3 - 2 * k)
		local flick = 0
		for i = 1, t.next - 1 do
			local since = age - WIND_UP - (i - 1) * Config.Sell.TossGap
			if since > 0 and since < 0.5 then
				flick += 0.42 * math.sin(since * 20) * math.exp(-since * 11)
			end
		end
		local along = if el then el.c0.Position - sh.c1.Position else DOWN
		local now = (sh.c0 * animated(t, sh.j) * sh.c1:Inverse()).Rotation
		local out = mouth.Position + Vector3.new(0, 1.4, 0) - (chest.CFrame * sh.c0.Position)
		local want = chest.CFrame:VectorToObjectSpace(out.Unit)
		local upper = turn(now * along.Unit, want, k * 0.85, flick * k) * now
		local value = sh.c0:Inverse() * CFrame.new(sh.c0.Position) * upper * CFrame.new(-sh.c1.Position) * sh.c1
		sh.j.Transform = value
		t.wrote[sh.j] = value
	end
end

function SellToss.play(who: Player, list: unknown)
	local char = who.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not Config.Sell.Toss or typeof(list) ~= "table" or not (char and hrp and hrp:IsA("BasePart")) then
		return
	end
	local m = Merchant.target(hrp.Position, Config.Sell.Range + FAR)
	if not m then
		return
	end
	local fish: { Fish } = {}
	local best = 0
	for _, f in ipairs(list :: { any }) do
		if typeof(f) == "table" and typeof(f.SpeciesId) == "string" and typeof(f.WeightKg) == "number" and #fish < Config.Sell.TossMax then
			table.insert(fish, { n = f.SpeciesId, w = f.WeightKg })
			local row = FishCatalog.Get(f.SpeciesId)
			if row then
				best = math.max(best, (FishCatalog.RarityOrder :: any)[row.Rarity] or 1)
			end
		end
	end
	if #fish == 0 then
		return
	end
	local running = throws[char]
	if running then
		for _, f in ipairs(fish) do
			table.insert(running.list, f)
		end
		running.last = WIND_UP + (#running.list - 1) * Config.Sell.TossGap + 0.1
		Merchant.incoming(m, #fish, running.t0 + running.last + AIR - os.clock(), best)
		return
	end
	Merchant.incoming(m, #fish, WIND_UP + (#fish - 1) * Config.Sell.TossGap + AIR, best)
	throws[char] = { char = char, m = m, list = fish, next = 1, t0 = os.clock(), last = WIND_UP + (#fish - 1) * Config.Sell.TossGap + 0.1, base = {}, wrote = {} }
end

function SellToss.start(folder: Instance)
	fx = folder
	RunService.RenderStepped:Connect(render)
	RunService.PreSimulation:Connect(pose)
end

return SellToss
