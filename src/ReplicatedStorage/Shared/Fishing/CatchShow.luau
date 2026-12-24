--!strict
-- CatchShow (V2.2): Real Vanta parabolic fly-to-hand + HoldUp + left-arm reach in PreSimulation
-- + FishingTag billboard over head, with deltaShipHorizCF advection.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = script.Parent.Parent
local FishCatalog = require(Shared:WaitForChild("FishCatalog"))
local FishBody = require(script.Parent:WaitForChild("FishBody"))
local FishLook = require(script.Parent:WaitForChild("FishLook"))
local FishingConfig = require(script.Parent:WaitForChild("FishingConfig"))
local WaterFx = require(script.Parent:WaitForChild("WaterFx"))

local CatchShow = {}

type Limb = { j: any, c0: CFrame, c1: CFrame, from: BasePart? }

type Show = {
	char: Model,
	body: BasePart,
	rig: FishBody.Rig?,
	t0: number,
	from: Vector3,
	length: number,
	burst: boolean,
	order: number,
	at: Vector3,
	fly: number,
	height: number,
	give: number,
	seed: number,
	rng: Random,
	last: number,
	out: boolean,
	tugAt: number,
	tugged: boolean,
	g: number,
	pos: Vector3,
	vel: Vector3,
	rot: CFrame,
	spin: Vector3,
	shoulder: Vector3,
	upperLen: number,
	foreLen: number,
	look: Vector3,
	lastPose: number,
	base: { [Instance]: CFrame },
	wrote: { [Instance]: CFrame },
}

local LAG = 0.07
local REACH = Vector3.new(-0.45, 0.85, -0.25).Unit
local DOWN = Vector3.new(0, -1, 0)
local SNAP = 0.2
local EARLY = 0.03
local ELBOW = 0.55
local DOWN_TIME = 0.22
local LOOK = 0.85
local BENT = CFrame.fromAxisAngle(REACH:Cross(Vector3.new(0.7, 0.35, -0.6).Unit).Unit, ELBOW) * REACH

local _shows: { [Model]: Show } = {}
local _started = false
local _fx: Instance? = nil

local function hand(char: Model): BasePart?
	local h = char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")
	return if h and h:IsA("BasePart") then h else nil
end

local function handPoint(char: Model): Vector3?
	local h = hand(char)
	if not h then
		return nil
	end
	return (h.CFrame * CFrame.new(0, -h.Size.Y / 2 - 0.15, 0)).Position
end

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

local function arm(char: Model): (Limb?, Limb?, Limb?)
	local sh = limb(char:FindFirstChild("LeftUpperArm"), "LeftShoulder")
	if sh then
		return sh, limb(char:FindFirstChild("LeftLowerArm"), "LeftElbow"), limb(char:FindFirstChild("LeftHand"), "LeftWrist")
	end
	return limb(char:FindFirstChild("Torso"), "Left Shoulder"), nil, nil
end

local function animated(s: Show, j: any): CFrame
	local now = j.Transform
	local base = if s.wrote[j] == now then s.base[j] or now else now
	s.base[j] = base
	return base
end

local function write(s: Show, j: any, value: CFrame)
	j.Transform = value
	s.wrote[j] = value
end

local function turn(from: Vector3, to: Vector3, part: number, less: number): CFrame
	local axis = from:Cross(to)
	if axis.Magnitude < 1e-4 then
		return CFrame.identity
	end
	local angle = math.acos(math.clamp(from:Dot(to), -1, 1)) * part - less
	return CFrame.fromAxisAngle(axis.Unit, math.max(angle, 0))
end

local function lift(s: Show, t: number): number
	if not FishingConfig.Catch.HoldUp then
		return 0
	end
	local fly, hold = s.fly, FishingConfig.Catch.HoldTime
	local up = math.clamp((t - (fly - SNAP - EARLY)) / SNAP, 0, 1)
	local down = math.clamp((t - fly - hold) / DOWN_TIME, 0, 1)
	local e = 1 - (1 - up) ^ 3
	return e * (1 - down * down * (3 - 2 * down))
end

local function catchPoint(s: Show, hrp: BasePart): Vector3
	return hrp.CFrame:PointToWorldSpace(s.shoulder + REACH * s.upperLen + BENT * s.foreLen)
end

local function launch(s: Show, hrp: BasePart)
	local rng = s.rng
	local air = s.fly - LAG
	local sh, el, wr = arm(s.char)
	local h = hand(s.char)
	if sh and sh.from then
		s.shoulder = hrp.CFrame:PointToObjectSpace(sh.from.CFrame:PointToWorldSpace(sh.c0.Position))
		if el and wr and h then
			s.upperLen = (el.c0.Position - sh.c1.Position).Magnitude
			s.foreLen = (wr.c0.Position - el.c1.Position).Magnitude + wr.c1.Position.Magnitude + h.Size.Y / 2 + 0.15
		elseif h then
			s.upperLen, s.foreLen = h.Size.Y / 2 + math.abs(sh.c1.Position.Y) + 0.15, 0
		end
	end
	local target = catchPoint(s, hrp)
	local to = target - s.from
	local flat = Vector3.new(to.X, 0, to.Z)
	local fwd = if flat.Magnitude > 0.1 then flat.Unit else hrp.CFrame.LookVector
	local side = Vector3.new(-fwd.Z, 0, fwd.X)
	local sloppy = math.clamp(flat.Magnitude / 10, 0.3, 1)
	local miss = side * rng:NextNumber(2, 5.5) * (if rng:NextNumber() < 0.5 then -1 else 1) + fwd * rng:NextNumber(-2.5, 2)
	s.g = 8 * s.height / (air * air)
	s.vel = (to + miss * sloppy) / air + Vector3.new(0, s.g * air / 2, 0)
	s.pos = s.from
	s.tugAt = LAG + air * rng:NextNumber(0.3, 0.45)
	s.rot = CFrame.lookAt(Vector3.zero, fwd) * CFrame.Angles(1.4, 0, 0)
	s.spin = Vector3.new(rng:NextNumber(9, 15), rng:NextNumber(-3, 3), rng:NextNumber(-5, 5))
	s.out = true
end

local function finish(s: Show)
	for j, base in pairs(s.base) do
		local joint = j :: any
		if joint.Parent and s.wrote[j] == joint.Transform then
			joint.Transform = base
		end
	end
	if s.body.Parent then
		s.body:Destroy()
	end
	if _shows[s.char] == s then
		_shows[s.char] = nil
	end
end

local function showFishingTag(char: Model, def: FishCatalog.FishDef, weightKg: number, valueCoins: number?)
	local head = char:FindFirstChild("Head")
	local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local tpl = pg and pg:FindFirstChild("FishingTag")
	if not (head and head:IsA("BasePart") and tpl and tpl:IsA("BillboardGui")) then
		return
	end
	local tag = tpl:Clone()
	tag.Adornee = head
	tag.Enabled = true
	local meta = FishCatalog.RarityMeta[def.Rarity]
	local rarityColor = if meta then meta.Color else Color3.new(1, 1, 1)
	for _, d in ipairs(tag:GetDescendants()) do
		if d:IsA("TextLabel") then
			if d.Name == "FishName" or d.Name == "Title" then
				d.Text = def.DisplayName
				d.TextColor3 = rarityColor
			elseif d.Name == "Weight" or d.Name == "Sub" then
				d.Text = string.format("%.2f kg (%s)", weightKg, def.Rarity)
			elseif d.Name == "Rarity" or d.Name == "Odds" then
				d.Text = if valueCoins then string.format("%s • %d C", def.Rarity, valueCoins) else def.Rarity
				d.TextColor3 = rarityColor
			end
		end
	end
	tag.Parent = pg
	task.delay(FishingConfig.Catch.SignTime or 2.8, function()
		if tag.Parent then
			tag:Destroy()
		end
	end)
end

function CatchShow.flying(char: Model): boolean
	return _shows[char] ~= nil
end

function CatchShow.advect(deltaHorizCF: CFrame)
	for _, s in pairs(_shows) do
		s.from = deltaHorizCF:PointToWorldSpace(s.from)
		s.pos = deltaHorizCF:PointToWorldSpace(s.pos)
		s.at = deltaHorizCF:PointToWorldSpace(s.at)
		s.vel = deltaHorizCF:VectorToWorldSpace(s.vel)
	end
end

function CatchShow.cancel(char: Model)
	local s = _shows[char]
	if s then
		finish(s)
	end
end

function CatchShow.spawn(char: Model, speciesId: string, fromWaterPos: Vector3, parent: Instance, weightKg: number?, valueCoins: number?)
	CatchShow.cancel(char)
	local def = FishCatalog.Get(speciesId)
	if not def then
		return
	end
	local w = weightKg or ((def.WeightMinKg + def.WeightMaxKg) * 0.5)
	local body = FishLook.make(def.Id, def.Color, w, FishLook.getAssetsFolder())
	body.Name = "CatchShow_" .. def.Id
	body.Anchored = true
	body.CastShadow = false
	for _, d in ipairs(body:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			d.CastShadow = false
		end
	end
	body.CFrame = CFrame.new(fromWaterPos)
	body.Parent = parent

	local length = FishLook.length(w, def.Id)
	local order = FishCatalog.RarityOrder[def.Rarity] or 1
	local mass = math.clamp(math.sqrt(2 / math.max(length, 0.1)), 0.35, 1.2)
	local rng = Random.new()
	local fly = FishingConfig.Catch.FlyTime * rng:NextNumber(0.88, 1.18)
	local height = FishingConfig.Catch.Height * rng:NextNumber(0.75, 1.3)

	_shows[char] = {
		char = char,
		body = body,
		rig = FishBody.new(body, order, mass),
		t0 = os.clock(),
		from = fromWaterPos,
		length = length,
		burst = true,
		order = order,
		at = fromWaterPos,
		fly = fly,
		height = height,
		give = math.clamp(length * 0.08, 0.06, 0.32),
		seed = rng:NextNumber(0, 40),
		rng = rng,
		last = os.clock(),
		out = false,
		tugAt = LAG + fly * 0.35,
		tugged = false,
		g = 40,
		pos = fromWaterPos,
		vel = Vector3.zero,
		rot = CFrame.identity,
		spin = Vector3.zero,
		shoulder = Vector3.new(-1.3, 0.5, 0),
		upperLen = 0.85,
		foreLen = 0.95,
		look = Vector3.new(0, 0, -1),
		lastPose = os.clock(),
		base = {},
		wrote = {},
	}
	WaterFx.leap(fromWaterPos)
	showFishingTag(char, def, w, valueCoins)
end

function CatchShow.step(_dt: number)
	local clock = os.clock()
	for char, s in pairs(_shows) do
		local t = clock - s.t0
		local dt = math.clamp(clock - s.last, 1e-4, 0.1)
		s.last = clock
		local fly, hold = s.fly, FishingConfig.Catch.HoldTime
		if not char.Parent or t > fly + hold + DOWN_TIME then
			finish(s)
			continue
		end
		local hp = handPoint(char)
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hp or not hrp then
			finish(s)
			continue
		end
		local right = hrp.CFrame.RightVector
		local held = CFrame.lookAt(hp + Vector3.new(0, s.length * 0.12, 0), hp + Vector3.new(0, s.length * 0.12, 0) + right)
		if t < LAG then
			continue
		elseif t < fly then
			if not s.out then
				launch(s, hrp)
			end
			local left = fly - t
			local acc = Vector3.new(0, -s.g, 0)
			if t >= s.tugAt then
				if not s.tugged then
					s.tugged = true
					local r = s.rng
					s.spin = s.spin * -0.4 + Vector3.new(r:NextNumber(4, 9), r:NextNumber(-4, 4), r:NextNumber(-6, 6))
				end
				local rem = math.max(left, 0.06)
				local aim = catchPoint(s, hrp):Lerp(hp, lift(s, t))
				acc = (aim - s.pos - s.vel * rem) * 2 / (rem * rem)
			end
			s.vel += acc * dt
			s.pos += s.vel * dt
			local grab = math.clamp(1 - (fly - t) / 0.12, 0, 1)
			local pos = s.pos:Lerp(hp, grab * grab)
			s.at = pos
			local w = s.spin.Magnitude
			if w > 1e-3 then
				s.rot *= CFrame.fromAxisAngle(s.spin.Unit, w * dt)
			end
			s.spin *= math.exp(-0.6 * dt)
			local u = (t - LAG) / (fly - LAG)
			local settle = math.clamp((u - 0.72) / 0.28, 0, 1)
			settle = settle * settle * (3 - 2 * settle)
			local rig = s.rig
			if rig then
				FishBody.swim(rig, dt, t * 30 * math.sqrt(rig.mass) + s.seed, 1 - 0.6 * settle, true)
				FishBody.pose(rig, dt, 0, 0, 0)
			end
			local flap = CFrame.Angles(0, math.sin(t * 24 + s.seed) * (if rig then 0.1 else 0.28), 0)
			s.body.CFrame = CFrame.new(pos + Vector3.new(0, s.length * 0.12 * settle, 0)) * (s.rot * flap):Lerp(held.Rotation, settle)
		else
			local since = t - fly
			local rig = s.rig
			if s.burst then
				s.burst = false
				if rig then
					FishBody.kick(rig, 1)
				end
			end
			local kick = math.exp(-since * 5)
			if rig then
				FishBody.swim(rig, dt, t * 30 * math.sqrt(rig.mass) + s.seed, FishBody.effort(rig, kick), false)
				FishBody.pose(rig, dt, 0, 0, 0)
			end
			local wiggle = CFrame.Angles(math.sin(since * 31) * 0.22 * kick, math.sin(t * 24) * (if rig then 0.15 else 0.42) * kick, 0)
			s.body.CFrame = held * wiggle
		end
	end
end

local function poseArms()
	local clock = os.clock()
	for char, s in pairs(_shows) do
		local k = lift(s, clock - s.t0)
		local hrp = char:FindFirstChild("HumanoidRootPart")
		local sh, el, wr = arm(char)
		local chest = sh and sh.from
		if not (sh and chest and hrp and hrp:IsA("BasePart")) then
			continue
		end
		local landed = clock - s.t0 - s.fly
		local give = if landed > 0 then s.give * 1.87 * math.sin(landed * 13) * math.exp(-landed * 6) else 0
		local along = if el then el.c0.Position - sh.c1.Position else DOWN
		local now = (sh.c0 * animated(s, sh.j) * sh.c1:Inverse()).Rotation
		local want = chest.CFrame:VectorToObjectSpace(hrp.CFrame:VectorToWorldSpace(REACH))
		local upper = turn(now * along.Unit, want, k, give) * now
		if k > 0 then
			write(s, sh.j, sh.c0:Inverse() * CFrame.new(sh.c0.Position) * upper * CFrame.new(-sh.c1.Position) * sh.c1)
		end
		local t = clock - s.t0
		local neck = limb(char:FindFirstChild("Head"), "Neck") or limb(char:FindFirstChild("Torso"), "Neck")
		local head = char:FindFirstChild("Head")
		if neck and neck.from and head and head:IsA("BasePart") then
			local to = hrp.CFrame:VectorToObjectSpace(s.at - head.Position)
			if to.Magnitude > 0.5 then
				local yaw = math.clamp(math.atan2(-to.X, -to.Z), -1.1, 1.1)
				local pitch = math.clamp(math.atan2(to.Y, math.sqrt(to.X * to.X + to.Z * to.Z)), -0.25, 0.95)
				local wantLook = Vector3.new(-math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
				s.look = s.look:Lerp(wantLook, 1 - math.exp(-14 * math.clamp(clock - s.lastPose, 0, 0.1)))
			end
			local on = math.clamp((t - LAG) / 0.15, 0, 1) * (1 - math.clamp((t - s.fly - FishingConfig.Catch.HoldTime) / DOWN_TIME, 0, 1))
			if on > 0 and s.look.Magnitude > 0.1 then
				local dir = neck.from.CFrame:VectorToObjectSpace(hrp.CFrame:VectorToWorldSpace(s.look.Unit))
				local turned = CFrame.lookAt(Vector3.zero, dir, Vector3.yAxis).Rotation
				local target = neck.c0:Inverse() * CFrame.new(neck.c0.Position) * turned * CFrame.new(-neck.c1.Position) * neck.c1
				write(s, neck.j, animated(s, neck.j):Lerp(target, on * LOOK))
			end
		end
		s.lastPose = clock
		if el and wr and k > 0 then
			local fore = wr.c0.Position - el.c1.Position
			if fore.Magnitude > 0.05 then
				local bend = (el.c0 * animated(s, el.j) * el.c1:Inverse()).Rotation
				local to = (chest.CFrame.Rotation * upper):Inverse() * hrp.CFrame:VectorToWorldSpace(BENT)
				local lower = turn(bend * fore.Unit, to, k, -give * 0.6) * bend
				write(s, el.j, el.c0:Inverse() * CFrame.new(el.c0.Position) * lower * CFrame.new(-el.c1.Position) * el.c1)
			end
		end
	end
end

function CatchShow.start(folder: Instance)
	_fx = folder
	if _started or not RunService:IsClient() then
		return
	end
	_started = true
	RunService.PreSimulation:Connect(poseArms)
end

return CatchShow
