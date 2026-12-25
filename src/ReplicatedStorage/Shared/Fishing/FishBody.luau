--!strict
-- FishBody (V2.2): Real Vanta procedural fish spine/wing/jaw animation (Burst, Twist, Heave, Shiver, Jaw).

local Shared = script.Parent.Parent
local FishCatalog = require(Shared:WaitForChild("Config"):WaitForChild("FishCatalog"))
local FishingConfig = require(script.Parent:WaitForChild("FishingConfig"))

local FishBody = {}

type Style = {
	waves: number,
	shape: number,
	swing: number,
	recoil: number,
	floor: number,
	most: number?,
	hump: number?,
	flap: number?,
	lag: number?,
}

local STYLES: { [string]: Style } = {
	fish = { waves = 0.55, shape = 2, swing = 1.3, recoil = 0.5, floor = 0.3 },
	stiff = { waves = 0.45, shape = 3, swing = 1, recoil = 0.3, floor = 0.3 },
	shark = { waves = 0.6, shape = 1.5, swing = 1.2, recoil = 0.5, floor = 0.3 },
	eel = { waves = 1, shape = 0.6, swing = 3.5, recoil = 0.45, floor = 0.65, most = 0.47 },
	serpent = { waves = 1.1, shape = 0.5, swing = 5, recoil = 0.45, floor = 0.65, most = 0.47, hump = 0.45 },
	flat = { waves = 1.1, shape = 1, swing = 1.3, recoil = 0, floor = 0.3 },
	ray = { waves = 0.8, shape = 1, swing = 0.7, recoil = 0.2, floor = 0.3, flap = 1, lag = 0.9 },
	puff = { waves = 0.4, shape = 2.8, swing = 0.85, recoil = 0.25, floor = 0.25 },
	body = { waves = 0.55, shape = 2, swing = 1.3, recoil = 0.5, floor = 0.3 },
}

local TRAIL = 0.16
local SHUT = -0.1
local ROAR = 0.42

export type Rig = {
	kind: string,
	style: Style,
	n: number,
	spine: { { Bone } },
	u: { number },
	env: { number },
	swing: number,
	seg: { number },
	right: { { Bone } },
	left: { { Bone } },
	jaw: { Bone },
	order: number,
	mass: number,
	seed: number,
	t: number,
	wave: { number },
	bend: number,
	phase: number,
	air: boolean,
	h: { number },
	p: { number },
	r: { number },
	primed: boolean,
	shiver: number,
	roar: number,
	open: number,
	openVel: number,
}

local function wrap(a: number): number
	return (a + math.pi) % (math.pi * 2) - math.pi
end

local function rarityOrder(name: string): number
	return FishCatalog.RarityOrder[name :: any] or 1
end

local function along(b: Bone): Vector3
	local p = b.Position
	local up = b.Parent
	while up and up:IsA("Bone") do
		p += up.Position
		up = up.Parent
	end
	return p
end

function FishBody.new(body: BasePart, order: number, mass: number): Rig?
	local c = FishingConfig.Hooked.Body
	local kind = body:GetAttribute("Swim")
	local style = if typeof(kind) == "string" then STYLES[kind] else nil
	if not c.Enabled or not style then
		return nil
	end
	local named: { [string]: { Bone } } = {}
	for _, d in ipairs(body:GetDescendants()) do
		if d:IsA("Bone") then
			local list = named[d.Name]
			if not list then
				list = {}
				named[d.Name] = list
			end
			table.insert(list, d)
		end
	end
	local function chain(letter: string): { { Bone } }
		local out = {}
		while named[letter .. (#out + 1)] do
			table.insert(out, named[letter .. (#out + 1)])
		end
		return out
	end
	local spine = chain("S")
	local n = #spine
	if n < 2 then
		return nil
	end
	local at = table.create(n, 0)
	for i, list in ipairs(spine) do
		local own = list[1]
		for _, b in ipairs(list) do
			if b:FindFirstAncestorWhichIsA("BasePart") == body then
				own = b
			end
		end
		at[i] = along(own).Z
	end
	local first, last = at[1], at[n]
	local tip = math.max(body.Size.Z / 2, last + (last - at[n - 1]))
	local u, env, seg = table.create(n, 0), table.create(n, 0), table.create(n, 0)
	local sum = 0
	for i = 1, n do
		u[i] = (at[i] - first) / math.max(last - first, 1e-4)
		env[i] = 0.15 + 0.85 * u[i] ^ style.shape
		sum += env[i]
		seg[i] = ((if i < n then at[i + 1] else tip) - at[i]) / math.max(tip - first, 1e-4)
	end
	for i = 1, n do
		env[i] /= sum
	end
	return {
		kind = kind :: string,
		style = style,
		n = n,
		spine = spine,
		u = u,
		env = env,
		swing = style.swing * math.min(1, n / 6),
		seg = seg,
		right = chain("R"),
		left = chain("L"),
		jaw = named.Jaw or {},
		order = order,
		mass = math.clamp(mass, 0.3, 1.3),
		seed = math.random() * 40,
		t = 0,
		wave = table.create(n, 0),
		bend = 0,
		phase = 0,
		air = false,
		h = table.create(n, 0),
		p = table.create(n, 0),
		r = table.create(n, 0),
		primed = false,
		shiver = 0,
		roar = 0,
		open = SHUT,
		openVel = 0,
	}
end

function FishBody.kick(rig: Rig, k: number)
	rig.shiver = math.min(rig.shiver + k, 1)
	rig.roar = math.min(rig.roar + k, 1)
end

function FishBody.effort(rig: Rig, power: number): number
	local f = rig.style.floor
	return f + (1 - f) * math.clamp(power, 0, 1)
end

function FishBody.swim(rig: Rig, dt: number, phase: number, power: number, air: boolean): number
	local c = FishingConfig.Hooked.Body
	local st = rig.style
	rig.t += dt
	local bend = c.Swim * power * (if air then 1.2 else 1)
	if rig.order >= rarityOrder(c.Burst) and not air then
		local a = rig.t * 0.9 + rig.seed
		bend *= 0.74 + 0.26 * math.sin(a) + 0.18 * math.sin(a * 2.3 + 1.7)
	end
	rig.bend, rig.phase, rig.air = bend, phase, air
	local turn, swung = 0, 0
	for i = 1, rig.n do
		local w = rig.swing * bend * rig.env[i] * math.sin(phase - math.pi * 2 * st.waves * rig.u[i])
		rig.wave[i] = w
		turn += w
		swung += turn * rig.seg[i]
	end
	return -st.recoil * swung
end

function FishBody.pose(rig: Rig, dt: number, yaw: number, pitch: number, roll: number)
	local c = FishingConfig.Hooked.Body
	local st = rig.style
	local n = rig.n
	local h, p, r = rig.h, rig.p, rig.r
	if not rig.primed then
		rig.primed = true
		for i = 1, n do
			h[i], p[i], r[i] = yaw, pitch, roll
		end
	end
	local k = 1 - math.exp(-dt * n * rig.mass / TRAIL)
	local twist = rig.order >= rarityOrder(c.Twist)
	local heave = rig.order >= rarityOrder(c.Heave)
	local quake = if rig.order >= rarityOrder(c.Shiver) then rig.shiver else 0
	rig.shiver *= math.exp(-dt * 4.5)
	local most = st.most or (0.25 + 1.6 / n)
	local flat = rig.kind == "flat"
	local hump = st.hump or 0
	local beforeH, beforeP, beforeR = yaw, pitch, roll
	for i = 1, n do
		h[i] += wrap(beforeH - h[i]) * k
		p[i] += (beforeP - p[i]) * k
		r[i] += wrap(beforeR - r[i]) * k
		local u = rig.u[i]
		local turn = wrap(h[i] - beforeH) * c.Follow
		local nod = if heave then (p[i] - beforeP) * c.Follow else 0
		local lean = if twist then wrap(r[i] - beforeR) * c.Follow * 0.35 else 0
		beforeH, beforeP, beforeR = h[i], p[i], r[i]
		local w = rig.wave[i]
		if quake > 0.01 then
			w += 0.5 * quake * rig.env[i] * math.sin(rig.t * 34 * math.sqrt(rig.mass) - 9 * u + rig.seed)
		end
		if flat then
			nod += w
		else
			turn += w
		end
		if hump > 0 then
			nod += hump * rig.swing * rig.bend * rig.env[i] * math.sin(rig.phase * 0.5 - math.pi * 2.2 * u + 1)
		end
		local cf = CFrame.Angles(math.clamp(nod, -most, most), math.clamp(turn, -most, most), math.clamp(lean, -most, most))
		for _, b in ipairs(rig.spine[i]) do
			b.Transform = cf
		end
	end
	local wings = #rig.right
	if wings > 0 then
		local flap, lag = st.flap or 1, st.lag or 0.9
		for i = 1, wings do
			local a = flap * rig.bend * (0.22 + 0.1 * (i - 1)) * math.sin(rig.phase * 0.6 - lag * (i - 1)) + 0.16 * rig.shiver
			local upCF, downCF = CFrame.Angles(0, 0, a), CFrame.Angles(0, 0, -a)
			for _, b in ipairs(rig.right[i]) do
				b.Transform = upCF
			end
			for _, b in ipairs(rig.left[i] or {}) do
				b.Transform = downCF
			end
		end
	end
	if #rig.jaw > 0 then
		rig.roar *= math.exp(-dt * 3.2)
		local want = if not c.Jaw then 0 elseif rig.air then 0.34 else SHUT + ROAR * rig.roar + 0.03 * math.sin(rig.t * 1.7 + rig.seed)
		rig.openVel += (-180 * (rig.open - want) - 16 * rig.openVel) * dt
		rig.open = math.clamp(rig.open + rig.openVel * dt, -0.12, 0.5)
		local cf = CFrame.Angles(-rig.open, 0, 0)
		for _, b in ipairs(rig.jaw) do
			b.Transform = cf
		end
	end
end

return FishBody
