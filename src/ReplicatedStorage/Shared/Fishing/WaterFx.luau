--!strict
-- WaterFx (V2.2): Pooled fishing splashes, ripples, and breach sprays at ShipConfig.OceanY.

local ContentProvider = game:GetService("ContentProvider")

local FishingConfig = require(script.Parent:WaitForChild("FishingConfig"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local WaterFx = {}

local SPLASH = "rbxassetid://76619383222799"
local DROPS = "rbxassetid://14198059051"
local RING = "rbxassetid://95039190584185"
local RIPPLE = "rbxassetid://125635154866742"
local BLOB = "rbxassetid://14431663347"
local TORN = "rbxassetid://15011478368"

local BREACHES = 3
local LOOK = (FishingConfig :: any).WaterFx or {}
local TINT = ColorSequence.new(LOOK.Color or Color3.new(1, 1, 1))
local CLEAR = math.clamp(tonumber(LOOK.Clear) or 0.3, 0, 0.9)
local BRIGHT = 1
local DECKS: { [string]: number } = { nibble = 4, thrash = 4 }

type Emitters = { [string]: ParticleEmitter }
type Deck = { part: Part, e: Emitters }
type Pool = { part: Part, e: Emitters, decks: { Deck }, turn: number }

local _folder: Instance? = nil
local _jump = 0
local _pools: { [string]: Pool } = {}

local function seq(points: { { number } }): NumberSequence
	local k = {}
	for _, p in ipairs(points) do
		table.insert(k, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(k)
end

local function see(points: { { number } }): NumberSequence
	local k = {}
	for _, p in ipairs(points) do
		table.insert(k, { p[1], CLEAR + (1 - CLEAR) * p[2] })
	end
	return seq(k)
end

local function emitter(part: Part, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.LightInfluence = 0
	e.Brightness = BRIGHT
	e.Color = TINT
	e.Transparency = see({ { 0, 0 }, { 1, 1 } })
	e.Speed = NumberRange.new(0)
	local any_: any = e
	for k, v in pairs(props) do
		any_[k] = v
	end
	e.Parent = part
	return e
end

local function flat(part: Part, size: { { number } }, transp: { { number } }, life: number, texture: string?): ParticleEmitter
	return emitter(part, {
		Texture = texture or RING,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		EmissionDirection = Enum.NormalId.Top,
		Speed = NumberRange.new(0.01),
		SpreadAngle = Vector2.zero,
		Size = seq(size),
		Transparency = see(transp),
		Lifetime = NumberRange.new(life),
		ZOffset = 0.05,
	})
end

local function holder(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	return p
end

local function flatsOf(kind: string, d: Part): Emitters
	local f: Emitters = {}
	if kind == "land" then
		f.ring = flat(d, { { 0, 0.5 }, { 1, 3.4 } }, { { 0, 0.2 }, { 1, 1 } }, 0.75)
	elseif kind == "nibble" then
		f.ring = flat(d, { { 0, 0.35 }, { 1, 2 } }, { { 0, 0.45 }, { 1, 1 } }, 0.55, RIPPLE)
	elseif kind == "bite" then
		f.ring = flat(d, { { 0, 0.6 }, { 1, 4.4 } }, { { 0, 0.15 }, { 1, 1 } }, 0.85)
	elseif kind == "thrash" then
		f.ring = flat(d, { { 0, 0.4 }, { 1, 2.2 } }, { { 0, 0.35 }, { 1, 1 } }, 0.5, RIPPLE)
	elseif kind == "leap" then
		f.ring = flat(d, { { 0, 0.8 }, { 1, 6 } }, { { 0, 0.1 }, { 1, 1 } }, 1)
	elseif kind == "breach" then
		f.torn = flat(d, { { 0, 1 }, { 1, 2 } }, { { 0, 0 }, { 0.7, 0.2 }, { 1, 1 } }, 0.6, TORN)
		local any_: any = f.torn
		any_.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		any_.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		f.crater = flat(d, { { 0, 1 }, { 1, 2 } }, { { 0, 0.05 }, { 0.5, 0.35 }, { 1, 1 } }, 1, RING)
		f.ring = flat(d, { { 0, 1 }, { 1, 6 } }, { { 0, 0.15 }, { 0.6, 0.5 }, { 1, 1 } }, 1.15, RIPPLE)
		f.torn.ZOffset, f.crater.ZOffset, f.ring.ZOffset = 0.07, 0.06, 0.05
	end
	for _, em in pairs(f) do
		em.LockedToPart = true
	end
	return f
end

local function pool(name: string): Pool
	local have = _pools[name]
	if have and have.part.Parent then
		return have
	end
	local kind = string.match(name, "^%a+") or name
	local p = holder("Fx_" .. name)
	local e: Emitters = {}
	local splashProps = function(size: { { number } }, life: number, speed: number): { [string]: any }
		return {
			Texture = SPLASH,
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
			FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			ZOffset = 0.4,
			Size = seq(size),
			Lifetime = NumberRange.new(life),
			Speed = NumberRange.new(speed * 0.6, speed),
			SpreadAngle = Vector2.new(12, 12),
			Rotation = NumberRange.new(-12, 12),
			EmissionDirection = Enum.NormalId.Top,
			Drag = 4,
		}
	end
	local dropProps = function(size: number, speed: number, life: number): { [string]: any }
		return {
			Texture = DROPS,
			ZOffset = 0.3,
			Size = seq({ { 0, size }, { 1, size * 0.4 } }),
			Transparency = see({ { 0, 0 }, { 0.7, 0.15 }, { 1, 1 } }),
			Lifetime = NumberRange.new(life * 0.7, life),
			Speed = NumberRange.new(speed * 0.55, speed),
			SpreadAngle = Vector2.new(38, 38),
			EmissionDirection = Enum.NormalId.Top,
			Acceleration = Vector3.new(0, -62, 0),
			Rotation = NumberRange.new(0, 360),
			Drag = 1.2,
		}
	end
	local book = function(texture: string, props: { [string]: any }): { [string]: any }
		props.Texture = texture
		props.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		props.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		return props
	end
	if kind == "land" then
		e.splash = emitter(p, splashProps({ { 0, 0.8 }, { 1, 2.3 } }, 0.38, 2))
		e.drops = emitter(p, dropProps(0.32, 11, 0.55))
	elseif kind == "bite" then
		e.splash = emitter(p, splashProps({ { 0, 1.2 }, { 1, 3.3 } }, 0.45, 3))
		e.drops = emitter(p, dropProps(0.38, 14, 0.6))
	elseif kind == "thrash" then
		e.splash = emitter(p, splashProps({ { 0, 0.6 }, { 1, 1.7 } }, 0.3, 1.5))
		e.drops = emitter(p, dropProps(0.26, 9, 0.45))
	elseif kind == "leap" then
		e.splash = emitter(p, splashProps({ { 0, 1.8 }, { 1, 4.8 } }, 0.5, 4))
		e.drops = emitter(p, dropProps(0.45, 22, 0.75))
	elseif kind == "breach" then
		local up = function(texture: string, props: { [string]: any }): { [string]: any }
			props.Texture = texture
			props.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
			props.EmissionDirection = Enum.NormalId.Top
			props.SpreadAngle = Vector2.zero
			return props
		end
		e.crown = emitter(p, up(BLOB, book(BLOB, { Lifetime = NumberRange.new(0.5, 0.6), Drag = 5 })))
		local column = function(): ParticleEmitter
			return emitter(p, up(BLOB, book(BLOB, { Lifetime = NumberRange.new(0.55, 0.7), Drag = 5 })))
		end
		e.column, e.column2, e.jet = column(), column(), column()
		e.blob = emitter(p, book(BLOB, {
			Lifetime = NumberRange.new(0.5, 0.75),
			EmissionDirection = Enum.NormalId.Top,
			Acceleration = Vector3.new(0, -55, 0),
			Rotation = NumberRange.new(-25, 25),
			Drag = 2.2,
		}))
		e.drops = emitter(p, dropProps(0.42, 24, 0.95))
	end
	local decks: { Deck } = {}
	for i = 1, DECKS[kind] or 1 do
		local d = holder("Fx_" .. name .. "_deck" .. i)
		local f = flatsOf(kind, d)
		d.Parent = _folder or workspace
		table.insert(decks, { part = d, e = f })
	end
	p.Parent = _folder or workspace
	local made: Pool = { part = p, e = e, decks = decks, turn = 0 }
	_pools[name] = made
	return made
end

local function at(name: string, pos: Vector3): Emitters
	local p = pool(name)
	p.part.CFrame = CFrame.new(pos)
	return p.e
end

local function deck(name: string, pos: Vector3): Emitters
	local p = pool(name)
	p.turn = p.turn % #p.decks + 1
	local d = p.decks[p.turn]
	d.part.CFrame = CFrame.new(pos)
	return d.e
end

function WaterFx.start(fxFolder: Instance)
	_folder = fxFolder
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync({ SPLASH, DROPS, RING, RIPPLE, BLOB, TORN })
		end)
	end)
end

function WaterFx.land(pos: Vector3)
	Sfx.play("Plop", pos)
	local e = at("land", pos)
	e.splash:Emit(1)
	e.drops:Emit(7)
	deck("land", pos).ring:Emit(1)
end

function WaterFx.ripple(pos: Vector3)
	deck("nibble", pos).ring:Emit(1)
end

function WaterFx.bite(pos: Vector3)
	local e = at("bite", pos)
	e.splash:Emit(1)
	e.drops:Emit(10)
	local f = deck("bite", pos)
	f.ring:Emit(1)
	task.delay(0.16, function()
		f.ring:Emit(1)
	end)
end

function WaterFx.thrash(pos: Vector3)
	Sfx.play("Splash", pos)
	local e = at("thrash", pos)
	e.splash:Emit(1)
	e.drops:Emit(4)
	deck("thrash", pos).ring:Emit(1)
end

function WaterFx.leap(pos: Vector3)
	Sfx.play("FishOut", pos)
	Sfx.hold("Splash", 0.5)
	local e = at("leap", pos)
	e.splash:Emit(2)
	e.drops:Emit(16)
	deck("leap", pos).ring:Emit(1)
end

function WaterFx.breach(pos: Vector3, heft: number, out: boolean)
	if out then
		Sfx.play(if heft >= 3.9 then "Breach" else "FishOut", pos)
		if heft >= 3.9 then
			Sfx.play("Roar", pos)
		end
	else
		Sfx.play(if heft >= 3 then "BigSplash" else "Splash", pos, math.clamp(heft / 2, 0.6, 1.4))
	end
	Sfx.hold("Splash", 0.5)
	_jump = _jump % BREACHES + 1
	local name = "breach" .. _jump
	local b = pool(name)
	local f = deck(name, pos + Vector3.new(0, 0.05, 0))
	local e, part = b.e, b.part
	local long = 3 * math.clamp(heft, 0.5, 4)
	local root = math.sqrt(math.clamp(heft, 0.5, 4))
	local near = 0.14 * long
	local cam = workspace.CurrentCamera
	local across = if cam then cam.CFrame.RightVector else Vector3.xAxis
	across = Vector3.new(across.X, 0, across.Z)
	across = if across.Magnitude > 1e-3 then across.Unit else Vector3.xAxis
	local function place(offset: Vector3)
		part.CFrame = CFrame.new(pos + offset)
	end
	local function stand(em: ParticleEmitter, size: number, grow: number, base: number, atOff: Vector3, rise: number)
		em.Size = seq({ { 0, size * grow }, { 0.3, size }, { 1, size * 1.06 } })
		em.Speed = NumberRange.new(rise * 0.8, rise)
		em.ZOffset = near
		place(atOff + Vector3.new(0, size * (base - 0.5) - 0.08 * size, 0))
		em:Emit(1)
	end
	local cn, cr, cs, crise, clean
	if out then
		cn, cr, cs, crise, clean = 4, 0.14 * long, 0.32 * long, 0.4 * long, 12
	else
		cn, cr, cs, crise, clean = if heft >= 2.5 then 9 else 7, 0.32 * long, 0.5 * long, 0.62 * long, 26
	end
	e.crown.Size = seq({ { 0, cs * 0.6 }, { 0.3, cs }, { 1, cs * 1.04 } })
	e.crown.ZOffset = near
	e.crown.Transparency = see({ { 0, 0 }, { 0.6, 0.06 }, { 1, 1 } })
	local turn = math.random() * math.pi * 2
	local function blob(i: number)
		local a = turn + (i + (math.random() - 0.5) * 0.5) * (2 * math.pi / cn)
		local flatVec = Vector3.new(math.cos(a), 0, math.sin(a)) * (cr * (0.85 + 0.3 * math.random()))
		local side = math.clamp(flatVec:Dot(across) / math.max(cr, 0.01), -1, 1)
		local tilt = NumberRange.new(side * clean + (math.random() - 0.5) * 10)
		local speed = NumberRange.new(crise * (0.75 + 0.25 * math.random()))
		place(flatVec + Vector3.new(0, cs * 0.35, 0))
		e.crown.Rotation, e.crown.Speed = tilt, speed
		e.crown:Emit(1)
	end
	for wave = 0, 2 do
		task.delay(wave * 0.04, function()
			for i = wave + 1, cn, 3 do
				blob(i)
			end
		end)
	end
	local torn = see({ { 0, 0 }, { 0.8, 0.15 }, { 1, 1 } })
	e.column.Transparency, e.column2.Transparency, e.jet.Transparency = torn, torn, torn
	if out then
		stand(e.column, 0.6 * long, 0.8, 0.95, across * (-0.09 * long), 0.9 * long)
		stand(e.column2, 0.5 * long, 0.8, 0.95, across * (0.1 * long), 0.75 * long)
	end
	f.torn.Size = seq({ { 0, 0.55 * long }, { 0.25, (if out then 1 else 1.3) * long }, { 1, (if out then 1.3 else 1.7) * long } })
	f.torn:Emit(1)
	task.delay(0.03, function()
		place(Vector3.new(0, 0.2, 0))
		e.blob.Size = seq({ { 0, 0.16 * long }, { 0.4, 0.24 * long }, { 1, 0.2 * long } })
		e.blob.Speed = NumberRange.new(9 * root, (if out then 19 else 16) * root)
		e.blob.SpreadAngle = if out then Vector2.new(28, 28) else Vector2.new(62, 62)
		e.blob.Transparency = see({ { 0, 0 }, { 0.8, 0.1 }, { 1, 1 } })
		e.blob:Emit(math.round((if out then 4 else 7) * root))
		e.drops.Size = seq({ { 0, 0.42 * root }, { 1, 0.17 * root } })
		e.drops.Speed = NumberRange.new(13 * root, (if out then 28 else 24) * root)
		e.drops.SpreadAngle = if out then Vector2.new(24, 24) else Vector2.new(55, 55)
		e.drops:Emit(math.round((if out then 12 else 20) * root))
	end)
	task.delay(0.06, function()
		if not out then
			f.crater.Size = seq({ { 0, 0.7 * long }, { 0.3, 1.5 * long }, { 1, 2.1 * long } })
			f.crater:Emit(1)
		end
	end)
	task.delay(if out then 0.08 else 0.2, function()
		f.ring.Size = seq({ { 0, 0.5 * long }, { 1, (if out then 1.8 else 2.6) * long } })
		f.ring:Emit(1)
	end)
	if not out then
		task.delay(0.3, function()
			stand(e.jet, 0.45 * long, 0.7, 0.95, Vector3.zero, 0.6 * long)
			place(Vector3.new(0, 0.2, 0))
			e.drops:Emit(math.round(5 * root))
		end)
	end
end

function WaterFx.plop(pos: Vector3)
	Sfx.play("Plop", pos)
	if WaterFx.nibble then
		WaterFx.nibble(pos, 0.8)
	end
end

return WaterFx
