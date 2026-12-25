--!strict
--[[
	VANTA SYSTEMS
	Original system by Vanta Systems.

	Free for use and modification inside Roblox experiences.
	Redistribution, resale, re-uploading and repackaging are prohibited.

	See VANTA_LICENSE for full terms.
]]
-- the Fish Merchant's life, on this screen only. He is a Roblox avatar that stands still (Assets.FishMerchant:
-- an R6 rig, its root anchored, no scripts, no animation clips). Everything he does is worked out here, each
-- frame, from springs that overshoot, so no two moments are the same and he answers what happens at once:
--   throws   the fish in his fist goes UP: a wind-up with his whole body, a throw over his head (now and then
--            a full turn of the arm first), his head goes back to follow it, he takes it with a dip. He passes it
--            from hand to hand, flips it, bounces it in his fist, swings it, and now and then nearly drops it
--   body     calm, but alive: now and then a small hop (mostly one, Config.Merchant.Hops at most, then he
--            stands and sways for Config.Merchant.Rest; never twice the same height, and each hop lands a little
--            to one side), his legs do something else in the air each time, he rocks from foot to foot, he
--            twists, and the arms and the head come a beat after the body. It turns after his head, leans back when you stand in his face. The legs stand a little
--            apart and hang from the corners of his hips. A foot on the ground stays where it is: the legs
--            only move in the air, or because his body moves over them
--   eyes     his head follows the nearest player (a little ahead of where they run), the fish he throws, a fish
--            that lands in his bucket, a catch near him
--   words    a line over his head for everything that happens (Client/Talk draws it, Config.Merchant.Lines holds
--            the lines: several for each thing, dealt like cards so the same one never comes twice in a row)
--   a sale   he watches your fish fly in, the bucket rocks at each one, then a nod, a fist up, a hop at a big one
-- Found by name in the model: the joints "RootJoint", "Neck", "Right Shoulder", "Left Shoulder", "Right Hip",
-- "Left Hip", the model "Trophy" (welded to the part on his right shoulder joint), and Bucket (Wood = it rocks,
-- Mouth = where sold fish land). What is missing is just not moved. The pose made in Studio is where he rests.
-- A merchant that is only a tagged part has none of these and still sells: the fish are then just gone.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = script.Parent.Parent
local FishCatalog = require(Shared:WaitForChild("Config"):WaitForChild("FishCatalog"))
local Config = require(script.Parent:WaitForChild("FishingConfig"))
local Talk = require(script.Parent:WaitForChild("Talk"))
local Catalog = {
	fish = function(id: string) return FishCatalog.Get(id) end,
	order = function(r: string): number return (FishCatalog.RarityOrder :: any)[r] or 1 end,
}

local Merchant = {}

local HEAD_YAW, HEAD_UP, HEAD_DOWN = math.rad(66), math.rad(62), math.rad(34) -- how far his neck turns
local BODY_YAW = math.rad(34) -- how far his body turns after his head
local THINK = 0.1 -- seconds between two looks for the nearest player
local FIND = 1 -- seconds between two looks for his joints, while they have not come in yet
local FIND_TRIES = 15
local CLOSE = 3.6 -- studs: nearer than this, you are in his face
local GREET_AGAIN = 25 -- seconds before the same walk-up gets a second wave
local CROWD_AGAIN = 14 -- seconds before he tells you again to step back
local LEAVE = 6 -- studs past Config.Merchant.GreetRange: there you have left him
local LEAD = 0.08 -- seconds: he looks this far ahead of a moving player
local GRAVITY = 55 -- studs / s^2 for the fish he throws
local AHEAD = 0.4 -- studs: the fish comes down this far in front of his fist, the hand closes the gap
local SNATCH = 0.16 -- the last share of the flight, where the hand takes it
local PASS = 2.6 -- studs: how high a pass from hand to hand goes
local LEG_FAR = 0.55 -- the farthest a foot stands from under its hip, as a share of the leg (33 degrees)
local PRESS = 0.12 -- studs of a dip at which his body is most of the way down
local SINK = 0.05 -- studs his body really comes down on a landing: no more, block legs do not bend
local BOW = 0.22 -- how far he bows into a landing, radians for each stud of dip
local HOP_G = 32 -- studs / s^2 for his own hops: slower than a real fall, so a small hop has time to be seen
local LAND = 0.5 -- how much of his landing speed goes into the press that follows
local IN = 2 -- degrees his legs come in while he is in the air
local HEAD_W = 14 -- how fast his head goes to what he looks at (20 was a snap: 900 degrees a second)
local HEAD_W_FISH = 17 -- and after a fish he threw high
local JUGGLE_LOOK = Vector3.new(0, 1.6, -2.5) -- from his eyes: where he looks while he juggles
local JUGGLE_FOLLOW = 0.3 -- how much of the fish's way his look goes with it
local TOES = math.rad(5) -- how far each foot points outward
local STEP_ROLL = 0.12 -- radians his hips tip when he rocks onto one foot: that is what takes the other off the ground
local STEP_OUT = 0.1 -- studs that foot goes out
local ROCK = 0.16 -- studs his body goes over the foot he stands on
local TAU = math.pi * 2

-- how he says a line: only into quiet, only when no line is up, or whatever he is saying
local QUIET, FREE, NOW = 0, 1, 2

type Spring = { x: number, v: number }

-- a joint of his rig. rest: its C0 in the model. at: its point, in the part it hangs on. pre / post: what is
-- left and right of a move given in the root's axes. c1: the far side, inverted. home: where its part rests,
-- in the root
type Joint = { j: Motor6D, rest: CFrame, at: Vector3, pre: CFrame, post: CFrame, c1: CFrame, home: CFrame }

-- a leg. hip: the point it hangs from, in the torso: the middle of its top OUTER edge, so a leg that leans
-- outward opens a gap under the torso and never goes into it. grip: the same point, in the leg. reach: from
-- that point to the middle of its sole, in the leg. foot: where the sole rests, in the root. side: 1 = his
-- right, -1 = his left. wide / len: its size. tops: the two ends of the line across its top that the hip turns
-- about, in the leg. (A leg that swings forward or back turns about that line, like every blocky rig)
type Leg = { k: Joint, hip: Vector3, grip: Vector3, reach: Vector3, foot: Vector3, side: number, wide: number, len: number, tops: { Vector3 } }

-- one part of the fish in his fist. off: in the main part. inHolder: where it rests, in the hand that holds it
type Piece = { p: BasePart, weld: WeldConstraint, off: CFrame, inHolder: CFrame }

-- the fish in the air. hand: who takes it (1 = his right, -1 = his left). side: it turns like a wheel
type Flight = { from: Vector3, vel: Vector3, t0: number, time: number, turns: number, side: boolean, swing: Vector3, wobble: number, give: number, hand: number }

-- a move of his. stage: what it has fired already. The rest is what one kind or another needs
type Act = {
	kind: string,
	t0: number,
	time: number,
	stage: number,
	small: boolean, -- a fidget: it fills the time between two real moves
	next: number, -- when its next throw may leave
	n: number, -- throws it still has
	to: number, -- the hand the next throw goes to
	p: number, -- an arm direction worked out at its start: forward
	r: number, -- and out
	height: number, -- studs the fish goes up
	turns: number,
	side: boolean,
	lift: number, -- where the catching arm waits: forward
	out: number, -- and out
	give: number, -- how hard the catch pushes the arm down
	low: number, -- studs under the hand the fish comes down (a near miss)
	wind: number, -- seconds of wind-up
	flick: number, -- seconds of throw
	back: number, -- the arm in the wind-up
	up: number, -- the arm at the end of the throw
	crouch: number, -- studs his body drops in the wind-up
	jump: number, -- studs / s: he leaves the ground with the throw
	mill: boolean, -- the wind-up is a full turn of the arm
	miss: boolean,
	big: boolean,
	shake: boolean, -- he shakes his head
}

export type State = {
	model: Model,
	root: BasePart,
	waist: Joint?,
	neck: Joint?,
	right: Joint?,
	left: Joint?,
	legR: Leg?,
	legL: Leg?,
	tries: number,
	nextFind: number,
	wood: BasePart?,
	woodAt: CFrame,
	mouth: BasePart?,
	-- his head, in the root's axes
	yaw: Spring,
	pitch: Spring,
	tilt: Spring,
	nod: number,
	nodVel: number,
	eyeAt: Vector3,
	gazeYaw: number,
	gazePitch: number,
	nextGaze: number,
	-- his body
	turn: Spring,
	lean: Spring, -- back is +
	roll: Spring,
	shift: Spring, -- studs to his right
	dip: Spring, -- studs down
	-- his hops while he waits. bob: 0 = he stands, 1 = he presses down for one, 2 = he is in the air.
	-- bobAt / bobTime: when that press started and how long it is. bobDown / bobUp: studs down, then up.
	-- chain: hops left in this run. side: the side this one lands on. centre: where his body goes (it leads,
	-- the feet come after). Then where each foot is, was and lands (from its place, in the root's axes)
	bob: number,
	bobAt: number,
	bobTime: number,
	bobDown: number,
	bobUp: number,
	nextHop: number,
	chain: number,
	side: number,
	centre: number,
	footR: Vector3,
	footL: Vector3,
	fromR: Vector3,
	fromL: Vector3,
	toR: Vector3,
	toL: Vector3,
	hop: number,
	hopVel: number,
	tap: Spring, -- he rocks from foot to foot: 0 = both feet down, 1 = his right foot is up, -1 = his left
	free: Spring, -- 1 = his feet are off the ground and his legs may swing, 0 = they stand
	-- any time he is in the air: when he left the ground, for how long, and what his legs do up there
	-- (degrees forward for each, degrees outward for both). A new one each time
	airAt: number,
	airTime: number,
	airR: number,
	airL: number,
	airOut: number,
	-- his arms: forward (ra, la) and out to the side (ro, lo), on top of the pose
	ra: Spring,
	ro: Spring,
	la: Spring,
	lo: Spring,
	-- the fish in his fist
	fish: { Piece }?,
	hand: number, -- which fist it is in: 1 = his right, -1 = his left
	fistAt: Vector3, -- in the hand
	grip: Vector3, -- the fist, in the fish
	hang: CFrame, -- how it hangs, in the root's axes
	swing: Vector3, -- radians about the root's X and Z
	swingVel: Vector3,
	fist: Vector3?,
	fistVel: Vector3,
	fishAt: Vector3,
	fly: Flight?,
	throw: Act?,
	caught: number, -- when he last took it out of the air
	-- the bucket's lean: radians about its X and Z
	rock: Vector3,
	rockVel: Vector3,
	-- what he knows
	who: BasePart?, -- the head of the nearest player
	dist: number,
	nextThink: number,
	act: Act?,
	nextAct: number,
	nextFidget: number,
	greeted: number,
	crowded: number, -- when he last told somebody to step back
	dealt: number, -- when somebody last did business with him
	watch: number, -- he watches his bucket until then
	sold: number, -- fish of the sale that is flying in
	best: number, -- the rarest of them, as a rarity order
	glance: Vector3?,
	glanceUntil: number,
	again: string, -- the throw he does next, right after the last catch ("" = none)
	seed: number,
	-- his words
	voice: Talk.Voice?,
	quiet: number, -- he says nothing on his own before this
	nextMutter: number,
	refused: number,
	decks: { [string]: { number } },
	last: { [string]: number },
}

local merchants: { [BasePart]: State } = {}

local function part(parent: Instance?, name: string): BasePart?
	local p = parent and parent:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

local function spring(): Spring
	return { x = 0, v = 0 }
end

-- a spring that holds at any frame time. w: how fast (1 / s). z: 1 = it stops dead on its goal, less = it goes
-- past it and comes back (what makes a move look alive)
local function drive(s: Spring, to: number, w: number, z: number, dt: number)
	local d = s.x - to
	if z >= 1 then
		local e = math.exp(-w * dt)
		local n = (s.v + w * d) * dt
		s.v = (s.v - w * n) * e
		s.x = to + (d + n) * e
		return
	end
	local wd = w * math.sqrt(1 - z * z)
	local e = math.exp(-z * w * dt)
	local c, sn = math.cos(wd * dt), math.sin(wd * dt)
	local b = (s.v + z * w * d) / wd
	s.x = to + e * (d * c + b * sn)
	s.v = e * ((b * wd - z * w * d) * c - (d * wd + z * w * b) * sn)
end

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function between(range: { number }): number
	return range[1] + math.random() * (range[2] - range[1])
end

-- the higher of two, without the corner where they cross (a corner in his height is a tick in his body)
local function higher(a: number, b: number): number
	if a == -math.huge or b == -math.huge then
		return math.max(a, b)
	end
	local d = a - b
	return 0.5 * (a + b + math.sqrt(d * d + 0.0004))
end

-- 0 at both ends, 1 a little before the middle, and no speed at either end: what his legs do in the air
local function arc(u: number): number
	local k = math.sin(math.pi * math.clamp(u, 0, 1) ^ 0.75)
	return k * k
end

-- seconds a fish thrown `height` studs up is in the air, when it comes down `low` studs under where it left
local function air(height: number, low: number): number
	return math.sqrt(2 * height / GRAVITY) + math.sqrt(2 * (height + low) / GRAVITY)
end

-- where a part of his rests in the world, whatever the joints do now
local function resting(waist: Joint?, p: BasePart): CFrame
	local hrp = waist and waist.j.Part0
	if waist and hrp and waist.j.Part1 == p then
		return hrp.CFrame * waist.rest * waist.c1
	end
	return p.CFrame
end

local function joint(found: { [string]: Motor6D }, waist: Joint?, base: CFrame, r6: string, r15: string): Joint?
	local j = found[r6] or found[r15]
	local on = j and j.Part0
	if not (j and on) then
		return nil
	end
	local onAt = resting(waist, on)
	local at = j.C0.Position
	local toRoot = onAt.Rotation:Inverse() * base.Rotation
	local c1 = j.C1:Inverse()
	return {
		j = j,
		rest = j.C0,
		at = at,
		pre = CFrame.new(at) * toRoot,
		post = toRoot:Inverse() * CFrame.new(-at) * j.C0,
		c1 = c1,
		home = base:Inverse() * onAt * j.C0 * c1,
	}
end

-- a leg of the blocky rig (one part from the hip to the sole). Other rigs keep their legs on their joints
local function leg(found: { [string]: Motor6D }, waist: Joint?, base: CFrame, name: string): Leg?
	local k = joint(found, waist, base, name, name)
	local chest, limb = k and k.j.Part0, k and k.j.Part1
	if not (k and chest and limb) then
		return nil
	end
	local stood = base * k.home
	local len, wide = limb.Size.Y, limb.Size.X
	local foot = base:PointToObjectSpace(stood * Vector3.new(0, -len / 2, 0))
	local side = if foot.X >= 0 then 1 else -1
	-- which of the leg's own sides is the outer one
	local out = if base:VectorToObjectSpace(stood.RightVector).X >= 0 then side else -side
	local grip = Vector3.new(out * wide / 2, len / 2, 0)
	return {
		k = k,
		hip = resting(waist, chest):PointToObjectSpace(stood * grip),
		grip = grip,
		reach = Vector3.new(0, -len / 2, 0) - grip,
		foot = foot,
		side = side,
		wide = wide,
		len = len,
		tops = { Vector3.new(wide / 2, len / 2, 0), Vector3.new(-wide / 2, len / 2, 0) },
	}
end

-- moves a joint away from its rest, about its own point. xf: in the root's axes. Gives the new C0
local function place(k: Joint, xf: CFrame): CFrame
	local c0 = k.pre * xf * k.post
	k.j.C0 = c0
	return c0
end

-- how far a foot stands out from its rest, for a leg that leans `tilt` outward on its hip corner
local function apart(l: Leg, tilt: number): number
	return l.wide / 2 * (1 - math.cos(tilt)) + l.len * math.sin(tilt)
end

-- a leg hangs from its hip corner and points at its spot on the ground. It is one stiff block: it cannot get
-- shorter, so the BODY is what moves up or down until the sole is on the ground.
-- spot: where the middle of the sole is to stand, in the root. floor: how high the ground is for this foot, over
-- its rest (in the air: how high he is). Gives how far the body has to come up for that. set: write the joint.
-- Of two legs the one that needs the higher body wins; the other foot is then a hair over the ground. (Bringing
-- it down would swing that leg by degrees for a hundredth of a stud: a leg near straight hardly gets shorter)
local function stand(l: Leg?, torso: CFrame, base: CFrame, face: CFrame, spot: Vector3, floor: number, set: boolean): number
	if not (l and l.k.j.Parent) then
		return -math.huge
	end
	local reach = l.reach.Magnitude
	local need = 0
	local at = CFrame.identity
	-- a leg that leans inward, or hips that tip, would put a side of the leg's top inside the torso. So the
	-- leg is taken down by that much (drop) and solved again: the body comes up instead
	local drop = 0
	for _ = 1, 3 do
		local hipAt = torso * (l.hip - Vector3.new(0, drop, 0))
		local hip = base:PointToObjectSpace(hipAt)
		local u = Vector3.new(spot.X - hip.X, 0, spot.Z - hip.Z)
		local far = math.min(u.Magnitude, reach * LEG_FAR)
		local down = math.sqrt(reach * reach - far * far)
		need = l.foot.Y + floor + down - hip.Y
		local flat = if u.Magnitude > 1e-4 then u.Unit * far else Vector3.zero
		local want = base:VectorToWorldSpace(Vector3.new(flat.X, -down, flat.Z)).Unit
		local turn = face.Rotation
		local now = turn:VectorToWorldSpace(l.reach.Unit)
		local axis = now:Cross(want)
		if axis.Magnitude > 1e-5 then
			turn = CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(now:Dot(want), -1, 1))) * turn
		end
		at = CFrame.new(hipAt - turn:VectorToWorldSpace(l.grip)) * turn
		local over = 0
		for _, corner in l.tops do
			over = math.max(over, torso:PointToObjectSpace(at * corner).Y - l.hip.Y)
		end
		if over < 0.003 then
			break
		end
		drop += over
	end
	if set then
		l.k.j.C0 = torso:Inverse() * at * l.k.j.C1
	end
	return need
end

-- the fish in his fist becomes ours to move: it hangs, swings and flies. Its welds sleep meanwhile
local function takeFish(s: State)
	local right = s.right
	local trophy = s.model:FindFirstChild("Trophy")
	local holder = right and right.j.Part1
	local chest = right and right.j.Part0
	if s.fish or not (right and holder and chest and trophy) then
		return
	end
	local pieces: { Piece } = {}
	local main: BasePart? = nil
	for _, d in trophy:GetDescendants() do
		if d:IsA("WeldConstraint") and d.Part0 and d.Part1 then
			local p = if d.Part0 == holder then d.Part1 elseif d.Part1 == holder then d.Part0 else nil
			if p and p:IsDescendantOf(trophy) then
				table.insert(pieces, { p = p, weld = d, off = CFrame.identity, inHolder = holder.CFrame:ToObjectSpace(p.CFrame) })
				if not main or p.Size.Magnitude > main.Size.Magnitude then
					main = p
				end
			end
		end
	end
	if not main then
		return
	end
	local rest = resting(s.waist, chest) * right.rest * right.c1
	local fishRest = rest * holder.CFrame:ToObjectSpace(main.CFrame)
	s.fistAt = Vector3.new(0, -holder.Size.Y / 2 + 0.05, 0)
	s.grip = fishRest:PointToObjectSpace(rest * s.fistAt)
	s.hang = s.root.CFrame.Rotation:Inverse() * fishRest.Rotation
	s.fishAt = fishRest.Position
	for _, piece in pieces do
		piece.off = main.CFrame:ToObjectSpace(piece.p.CFrame)
		piece.weld.Enabled = false
		piece.p.Anchored = true
	end
	s.fish = pieces
end

-- his joints can come in after the tagged part does: look again until they are all here
local function find(s: State)
	local M = Config.Merchant
	local found: { [string]: Motor6D } = {}
	for _, d in s.model:GetDescendants() do
		if d:IsA("Motor6D") then
			found[d.Name] = d
		end
	end
	local base = s.root.CFrame
	s.waist = s.waist or joint(found, nil, base, "RootJoint", "Root")
	s.neck = s.neck or joint(found, s.waist, base, "Neck", "Neck")
	s.right = s.right or joint(found, s.waist, base, "Right Shoulder", "RightShoulder")
	s.left = s.left or joint(found, s.waist, base, "Left Shoulder", "LeftShoulder")
	s.legR = s.legR or leg(found, s.waist, base, "Right Hip")
	s.legL = s.legL or leg(found, s.waist, base, "Left Hip")
	if M.Enabled then
		takeFish(s)
		if M.Talk and not s.voice then
			s.voice = Talk.new(s.root, M.Name)
		end
	end
	s.tries += 1
	if (s.waist and s.neck and s.right and s.left and s.legR and s.legL and s.fish and (s.voice or not M.Talk)) or s.tries >= FIND_TRIES then
		s.nextFind = math.huge
	else
		s.nextFind = os.clock() + FIND
	end
end

local function add(tagged: Instance)
	local model = tagged.Parent
	if not tagged:IsA("BasePart") or merchants[tagged] or not (model and model:IsA("Model")) or not tagged:IsDescendantOf(workspace) then
		return
	end
	local bucket = model:FindFirstChild("Bucket")
	local wood = part(bucket, "Wood")
	local inv = tagged.CFrame:Inverse()
	local clock = os.clock()
	local s: State = {
		model = model,
		root = tagged,
		waist = nil,
		neck = nil,
		right = nil,
		left = nil,
		legR = nil,
		legL = nil,
		tries = 0,
		nextFind = 0,
		wood = wood,
		woodAt = if wood then inv * wood.CFrame else CFrame.identity,
		mouth = part(bucket, "Mouth"),
		yaw = spring(),
		pitch = spring(),
		tilt = spring(),
		nod = 0,
		nodVel = 0,
		eyeAt = tagged.Position + Vector3.new(0, 1.9, 0),
		gazeYaw = 0,
		gazePitch = 0,
		nextGaze = 0,
		turn = spring(),
		lean = spring(),
		roll = spring(),
		shift = spring(),
		dip = spring(),
		bob = 0,
		bobAt = clock,
		bobTime = 0.2,
		bobDown = 0,
		bobUp = 0,
		nextHop = clock + between(Config.Merchant.Rest) * 0.5,
		chain = 0,
		side = if math.random() < 0.5 then 1 else -1,
		centre = 0,
		footR = Vector3.zero,
		footL = Vector3.zero,
		fromR = Vector3.zero,
		fromL = Vector3.zero,
		toR = Vector3.zero,
		toL = Vector3.zero,
		hop = 0,
		hopVel = 0,
		tap = spring(),
		free = spring(),
		airAt = clock,
		airTime = 0.3,
		airR = 0,
		airL = 0,
		airOut = 0,
		ra = spring(),
		ro = spring(),
		la = spring(),
		lo = spring(),
		fish = nil,
		hand = 1,
		fistAt = Vector3.zero,
		grip = Vector3.zero,
		hang = CFrame.identity,
		swing = Vector3.zero,
		swingVel = Vector3.zero,
		fist = nil,
		fistVel = Vector3.zero,
		fishAt = tagged.Position,
		fly = nil,
		throw = nil,
		caught = 0,
		rock = Vector3.zero,
		rockVel = Vector3.zero,
		who = nil,
		dist = math.huge,
		nextThink = 0,
		act = nil,
		nextAct = clock + 1 + math.random() * 1.5,
		nextFidget = clock + between(Config.Merchant.Fidget),
		greeted = -math.huge,
		crowded = -math.huge,
		dealt = -math.huge,
		watch = 0,
		sold = 0,
		best = 0,
		glance = nil,
		glanceUntil = 0,
		again = "",
		seed = math.random() * 100,
		voice = nil,
		quiet = clock + 3,
		nextMutter = clock + 6 + math.random() * 6,
		refused = -math.huge,
		decks = {},
		last = {},
	}
	find(s)
	merchants[tagged] = s
end

-- back to the pose of the model
local function rest(k: Joint?)
	if k and k.j.Parent then
		k.j.C0 = k.rest
	end
end

local function remove(tagged: Instance)
	if not tagged:IsA("BasePart") then
		return
	end
	local s = merchants[tagged]
	if not s then
		return
	end
	rest(s.waist)
	rest(s.neck)
	rest(s.right)
	rest(s.left)
	rest(s.legR and s.legR.k)
	rest(s.legL and s.legL.k)
	-- the fish goes back on its welds
	local right = s.right
	local holder = right and right.j.Part1
	if s.fish and holder then
		for _, piece in s.fish do
			if piece.p.Parent then
				piece.p.CFrame = holder.CFrame * piece.inHolder
				piece.p.Anchored = false
				piece.weld.Enabled = true
			end
		end
	end
	if s.voice then
		Talk.remove(s.voice)
	end
	merchants[tagged] = nil
end

-- ---------- his words ----------

-- the next line of a kind: the lines are dealt like cards, and a new deal never starts with the last card
local function line(s: State, kind: string): string?
	local list: { string }? = (Config.Merchant.Lines :: any)[kind]
	if not list or #list == 0 then
		return nil
	end
	local deck = s.decks[kind]
	if not deck or #deck == 0 then
		deck = table.create(#list)
		for i = 1, #list do
			deck[i] = i
		end
		for i = #deck, 2, -1 do
			local j = math.random(i)
			deck[i], deck[j] = deck[j], deck[i]
		end
		if #deck > 1 and deck[#deck] == s.last[kind] then
			deck[1], deck[#deck] = deck[#deck], deck[1]
		end
		s.decks[kind] = deck
	end
	local i = table.remove(deck) :: number
	s.last[kind] = i
	return list[i]
end

-- he says a line of that kind. how: QUIET = only when he has been silent a while, FREE = only when no line
-- is up, NOW = at once, over what he is saying
local function say(s: State, kind: string, how: number): boolean
	local M = Config.Merchant
	local voice = s.voice
	local clock = os.clock()
	if not (M.Enabled and M.Talk and voice) then
		return false
	end
	if how < NOW and (Talk.busy(voice, clock) or (how == QUIET and clock < s.quiet)) then
		return false
	end
	local text = line(s, kind)
	if not text then
		return false
	end
	s.quiet = clock + Talk.say(voice, text, clock) + between(M.TalkGap)
	return true
end

-- ---------- his moves ----------

-- a fish of his is in the air, or about to be: he does not start anything else
local function busy(s: State): boolean
	local act = s.act
	return s.fly ~= nil or s.throw ~= nil or (act ~= nil and act.kind == "toss" and act.stage == 0)
end

local function start(s: State, kind: string, clock: number, time: number): Act
	local act: Act = {
		kind = kind,
		t0 = clock,
		time = time,
		stage = 0,
		small = false,
		next = 0,
		n = 0,
		to = 1,
		p = 0,
		r = 0,
		height = 3,
		turns = 1,
		side = false,
		lift = 0.3,
		out = 0,
		give = 2.6,
		low = 0,
		wind = 0.2,
		flick = 0.1,
		back = -0.5,
		up = 1,
		crouch = 0.1,
		jump = 0,
		mill = false,
		miss = false,
		big = false,
		shake = false,
	}
	s.act = act
	return act
end

-- his free arm toward a point: how far forward (p) and out (r) the left shoulder turns
local function reach(s: State, act: Act, to: Vector3)
	local left = s.left
	local chest = left and left.j.Part0
	if left and chest then
		local d = chest.CFrame:VectorToObjectSpace(to - chest.CFrame * left.at)
		if d.Magnitude > 0.1 then
			d = d.Unit
			act.r = math.asin(math.clamp(d.X, -1, 1))
			act.p = math.atan2(-d.Z, -d.Y)
		end
	end
end

-- he leaves the ground at `speed` studs a second. His legs do something else up there each time
local function leave(s: State, speed: number, clock: number)
	s.hopVel = speed
	s.airAt, s.airTime = clock, 2 * speed / HOP_G
	local a = (8 + math.random() * 5) * math.clamp(speed / 5, 0.5, 1.1)
	local pick = math.random()
	if pick < 0.4 then
		-- a skip: one leg ahead, the other back
		local way = if math.random() < 0.5 then 1 else -1
		s.airR, s.airL, s.airOut = way * a, -0.8 * way * a, 0
	elseif pick < 0.62 then
		-- both heels back
		s.airR, s.airL, s.airOut = -a, -a * (0.7 + 0.3 * math.random()), 0
	elseif pick < 0.8 then
		-- a small star
		s.airR, s.airL, s.airOut = 0, 0, 0.3 * a
	else
		-- straight down, a little closer together
		s.airR, s.airL, s.airOut = 0, 0, -IN
	end
end

-- a throw of his fish, up and back into the same fist:
--   "flip"  a quick one, a little over his head
--   "high"  the real one: he winds up with his whole body and sends it far over his head
--   "mill"  the same, but the wind-up is a full turn of his arm
--   "miss"  it comes down lower than his hand, he dives for it
local function toss(s: State, clock: number, style: string)
	local act = start(s, "toss", clock, 2)
	if style == "flip" then
		act.height = 2.8 + math.random() * 0.8
		act.wind, act.flick, act.back, act.up, act.crouch = 0.19, 0.1, -0.7, 1.1, 0.22
	elseif style == "miss" then
		act.height, act.turns, act.low, act.miss = 4.6, 2, 1.7, true
		act.wind, act.flick, act.back, act.up, act.crouch = 0.24, 0.12, -1.1, 1.5, 0.22
		act.give = 5
	else
		act.big = true
		act.height = 6.2 + math.random() * 2.2
		act.turns = if act.height > 7.4 then 3 else 2
		act.lift, act.give, act.jump = 0.5, 6, 5 * math.min(Config.Merchant.Bounce, 1)
		act.back, act.up, act.crouch = -1.5, 1.95, 0.45
		if style == "mill" then
			act.mill = true
			act.wind, act.flick = 0.62, 0.12
		else
			act.wind, act.flick = 0.38, 0.13
		end
	end
	act.time = act.wind + act.flick + air(act.height, act.low) + (if act.big or act.miss then 0.85 else 0.4)
end

-- the fish goes from hand to hand and back
local function juggle(s: State, clock: number)
	local act = start(s, "juggle", clock, 6)
	act.n = if math.random() < 0.45 then 4 else 2
	act.height, act.side, act.give = PASS, true, 3
	act.next = clock + 0.3
end

-- what he does next, by who is there
local function choose(s: State, clock: number)
	local canToss = Config.Merchant.Toss and s.fish ~= nil
	local mouth = s.mouth
	local atBucket = mouth ~= nil and s.dist <= Config.Sell.Range + 6
	local pick = math.random()
	if canToss and s.again ~= "" then
		-- he is showing off: a harder one, straight after the last catch
		local style = s.again
		s.again = ""
		if style == "juggle" then
			juggle(s, clock)
		else
			toss(s, clock, style)
		end
	elseif not canToss then
		if s.who and mouth and atBucket and pick < 0.3 then
			reach(s, start(s, "point", clock, 1.7), mouth.Position)
		else
			start(s, if s.who then "show" else "inspect", clock, 2.2)
		end
	elseif s.who then
		-- a calm man who can show off: a big throw is one move in five, showing you the fish is the most
		if pick < 0.14 then
			toss(s, clock, "high")
		elseif pick < 0.2 then
			toss(s, clock, "mill")
		elseif pick < 0.34 then
			juggle(s, clock)
		elseif pick < 0.54 then
			toss(s, clock, "flip")
		elseif pick < 0.58 then
			toss(s, clock, "miss")
		elseif pick < 0.84 or not (mouth and atBucket) then
			start(s, "show", clock, 1.9)
		else
			reach(s, start(s, "point", clock, 1.7), mouth.Position)
		end
	elseif pick < 0.3 then
		toss(s, clock, "flip")
	elseif pick < 0.45 then
		toss(s, clock, "high")
	elseif pick < 0.6 then
		juggle(s, clock)
	else
		start(s, "inspect", clock, 2.6)
	end
end

-- between two moves he is not still either: a small thing, each time another one
local function fidget(s: State, clock: number)
	local canToss = Config.Merchant.Toss and s.fish ~= nil
	local pick = math.random()
	local act: Act
	if canToss and pick < 0.36 then
		-- the fish hops in his fist, the last hop is a small flip
		act = start(s, "weigh", clock, 3)
		act.n = math.random(2, 3)
		act.lift, act.give = 0.2, 2
		act.next = clock + 0.12
	elseif pick < 0.56 then
		-- he swings it by its tail
		act = start(s, "swing", clock, 1.4 + math.random() * 0.6)
	elseif Config.Merchant.Waddle and pick < 0.78 then
		-- he rocks from foot to foot, two or three times
		act = start(s, "tap", clock, 1)
		act.n = math.random(2, 3)
		act.time = act.n * (0.78 + math.random() * 0.16)
		act.to = if math.random() < 0.5 then 1 else -1
	elseif pick < 0.9 then
		-- he turns his body one way, then the other: the arms swing after it
		act = start(s, "twist", clock, 0.9 + math.random() * 0.3)
		act.to = if math.random() < 0.5 then -1 else 1
	else
		-- he rolls his shoulders
		act = start(s, "shrug", clock, 0.8)
	end
	act.small = true
end

local function think(s: State, clock: number)
	local M = Config.Merchant
	s.nextThink = clock + THINK
	local from = s.root.Position
	local best, head: BasePart? = M.LookRange, nil
	if M.Look then
		for _, plr in Players:GetPlayers() do
			local char = plr.Character
			local h = char and char:FindFirstChild("Head")
			if h and h:IsA("BasePart") then
				local d = (h.Position - from).Magnitude
				if d < best then
					best, head = d, h
				end
			end
		end
	end
	local was = s.dist
	local now = if head then best else math.huge
	s.who, s.dist = head, now
	if head and M.Greet and now < M.GreetRange and was >= M.GreetRange and clock - s.greeted > GREET_AGAIN then
		-- somebody walks up: a wave and a word
		s.greeted = clock
		s.nodVel += 1.6
		if not busy(s) then
			start(s, "wave", clock, 1.7)
		end
		say(s, "Greet", FREE)
	end
	if head and now < CLOSE and was >= CLOSE then
		-- in his face: his head and his body go back, his arms come off his sides
		s.nodVel -= 2.2
		s.ro.v += 1.6
		s.lo.v -= 1.6
		s.lean.v += 0.9
	end
	if head and now < CLOSE and clock - s.crowded > CROWD_AGAIN and say(s, "Close", FREE) then
		-- he says so as soon as he has no other line up, and again if you stay there
		s.crowded = clock
	end
	if was < M.GreetRange + LEAVE and now >= M.GreetRange + LEAVE and clock - s.dealt < 120 then
		-- somebody he did business with walks off
		s.dealt = -math.huge
		say(s, "Bye", FREE)
		if not busy(s) then
			start(s, "wave", clock, 1.5)
		end
	end
	if head and clock >= s.nextMutter then
		s.nextMutter = clock + 9 + math.random() * 9
		say(s, "Idle", QUIET)
	end
	if s.act then
		return
	end
	if s.hand < 0 and s.fish and not s.fly then
		-- the fish was left in his other hand: it goes back first
		local act = start(s, "back", clock, 0.3 + air(PASS, 0) + 0.3)
		act.height, act.side, act.give, act.small = PASS, true, 3, true
	elseif clock >= s.nextAct and s.hop <= 0 and s.hopVel <= 0 then
		-- a move starts with both feet down: he lands first
		choose(s, clock)
	elseif clock >= s.nextFidget then
		fidget(s, clock)
	end
end

-- the turn of the head (left is +) and how far up, in the root's axes, that look from one point to another
local function aim(rot: CFrame, from: Vector3, to: Vector3): (number, number)
	local d = rot:VectorToObjectSpace(to - from)
	return math.atan2(-d.X, -d.Z), math.atan2(d.Y, math.sqrt(d.X * d.X + d.Z * d.Z))
end

-- one frame of him
local function pose(s: State, base: CFrame, clock: number, dt: number)
	local M = Config.Merchant
	local rot = base.Rotation
	local t = clock + s.seed
	local breath = math.sin(t * 1.9)
	local mouth = s.mouth
	local fly = s.fly
	local who = s.who

	-- his words: the head nods and the free hand moves with each one
	local talking = false
	local voice = s.voice
	if voice then
		local word, typing = Talk.step(voice, clock)
		talking = typing
		if word then
			s.nodVel += 0.9 + math.random() * 0.9
			s.la.v += 0.7 + math.random() * 0.9
			s.lo.v -= 0.5 * math.random()
		end
	end

	-- who he faces: his bucket during a sale, a catch near him, else the nearest player
	local face: Vector3? = nil
	if clock < s.watch and mouth then
		face = mouth.Position
	elseif clock < s.glanceUntil and s.glance then
		face = s.glance
	elseif who and who.Parent then
		face = who.Position + who.AssemblyLinearVelocity * LEAD
	end

	-- at rest: he breathes, the fish weighs on his arm, his weight is on one leg. A player near: the fish is
	-- held a little higher. While he talks his free hand is up
	local raT = 0.06 * math.sin(t * 1.15) + 0.03 * math.sin(t * 2.7) + (if who and s.dist < M.GreetRange then 0.1 else 0)
	local roT = 0.03 * math.sin(t * 0.8) + 0.03 * breath
	local laT = 0.07 * math.sin(t * 0.9 + 1.3) + (if talking then 0.4 else 0)
	local loT = -0.02 - 0.03 * breath - (if talking then 0.14 else 0)
	local raW, raZ, laW, laZ, loW = 12, 0.5, 12, 0.5, 12
	local leanT = 0.012 * breath
	local twistT, rollT = 0, 0
	local sideT = 0.07 * math.sin(t * 0.85) + 0.03 * math.sin(t * 0.37)
	local sideW = 5.5
	local tiltT, shake, tapT = 0, 0, 0
	local look: Vector3? = nil
	local lookW = HEAD_W -- how fast his head goes to it

	-- while he waits he hops: he presses into the ground (his legs give outward, he bows), leaves it, comes down
	-- under gravity, lands. One to three in a run, then he stands a moment. Never twice the same: each has its
	-- own height, lands a little to one side (his body goes there first, his feet come after), and his legs
	-- do something else in the air
	local act = s.act
	local bounce = 0
	-- not while his fish is in the air, and not while he rocks: those need his feet down
	local busyFeet = act ~= nil and (act.kind == "toss" or act.kind == "juggle" or act.kind == "back" or act.kind == "tap")
	local idle = M.Body and M.Bounce > 0 and not busyFeet
	if s.bob == 1 then
		local k = (clock - s.bobAt) / s.bobTime
		if not idle then
			-- a move of his own came first: no hop
			s.bob, s.chain = 0, 0
			s.centre = (s.footR.X + s.footL.X) / 2
		elseif k < 1 then
			bounce = s.bobDown * smooth(k)
		else
			s.bob = 2
			s.fromR, s.fromL = s.footR, s.footL
			leave(s, math.sqrt(2 * HOP_G * s.bobUp), clock)
		end
	elseif s.bob == 2 then
		if s.hop <= 0 and s.hopVel <= 0 then
			-- he is down again: the next one of the run follows at once, else he stands a moment
			s.bob = 0
			s.footR, s.footL = s.toR, s.toL
			s.nextHop = clock + (if s.chain > 0 then 0.03 + math.random() * 0.08 else between(M.Rest))
		else
			-- his feet go to where they land once they are off the ground, and are there before he is
			local k = smooth(((clock - s.airAt) / s.airTime - 0.22) / 0.6)
			s.footR, s.footL = s.fromR:Lerp(s.toR, k), s.fromL:Lerp(s.toL, k)
		end
	elseif idle and s.hop <= 0 and s.hopVel <= 0 and clock >= s.nextHop then
		if s.chain <= 0 then
			-- most runs are one hop
			s.chain = if M.Hops <= 1 or math.random() < 0.7 then 1 else math.random(2, M.Hops)
		end
		s.chain -= 1
		s.bob, s.bobAt = 1, clock
		s.bobTime = 0.15 + math.random() * 0.08
		s.bobDown = (0.14 + math.random() * 0.12) * M.Bounce
		s.bobUp = (0.28 + math.random() * 0.3) * M.Bounce
		if math.random() < 0.8 then
			s.side = -s.side
		end
		local cx = s.side * (0.04 + math.random() * 0.1)
		local cz = (math.random() - 0.5) * 0.1
		-- each landing has its own width: his feet do not slide once they are down
		local wide = (if s.legR then s.legR.len else 2) * math.sin(math.rad(M.Give))
		s.toR = Vector3.new(cx + math.random() * wide, 0, cz + (math.random() - 0.5) * 0.08)
		s.toL = Vector3.new(cx - math.random() * wide, 0, cz + (math.random() - 0.5) * 0.08)
		s.centre = cx
	elseif not idle then
		s.nextHop = math.max(s.nextHop, clock + 0.15)
	end
	-- his head goes to the side he hops to
	if M.Body and M.Bounce > 0 then
		tiltT = 0.06 * s.side
	end
	local dipT = 0.01 * breath + bounce

	if act then
		local a = clock - act.t0
		if a >= act.time then
			s.act = nil
			s.nextFidget = clock + between(M.Fidget)
			if act.small then
				s.nextAct = math.max(s.nextAct, clock + 0.3)
			else
				s.nextAct = clock + between(M.Moves) * (if who then 1 else 2)
				if act.kind == "toss" and not act.miss and who then
					-- he got it: now and then he goes straight into a harder one
					local pick = math.random()
					if not act.big and pick < M.ShowOff then
						s.again = if pick < M.ShowOff * 0.3 then "mill" else "high"
					elseif act.big and pick < M.ShowOff * 0.5 then
						s.again = "juggle"
					end
					if s.again ~= "" then
						s.nextAct = clock + 0.15
					end
				end
			end
		elseif act.kind == "toss" then
			local wind = act.wind
			if a < wind then
				-- before a big throw he looks at the fish in his fist. Not before a small flip: a look down
				-- and back up inside a quarter of a second reads as a twitch
				if wind >= 0.3 then
					look = s.fishAt
				end
				if act.mill then
					-- a full turn of the arm, faster and faster: over his head, down behind him, up in front
					local k = a / wind
					raT, raW, raZ = TAU * k ^ 1.8, 44, 1
					dipT = 0.08 + act.crouch * smooth(k)
					leanT = 0.14 * math.sin(math.pi * k) - 0.16 * k
					twistT = -0.3 * k
					laT = 0.5
				else
					-- the arm goes down and back, his body drops and turns with it, the other arm comes forward
					raT, raW, raZ = act.back, 15, 0.8
					dipT += act.crouch
					leanT -= 0.42 * act.crouch
					twistT = -0.95 * act.crouch
					laT, loT = 0.2 + 1.6 * act.crouch, -0.2
				end
			elseif act.stage == 0 then
				-- the throw: the arm whips up, his body comes up after it. The fish leaves on the way
				raT, raW, raZ = (if act.mill then TAU else 0) + act.up, 36, 0.6
				dipT = -0.06
				leanT += 0.5 * act.crouch
				twistT = 0.5 * act.crouch
				laT = -0.5
				if a >= wind + act.flick * (if act.mill then 0.5 else 0.7) then
					act.stage = 1
					s.throw = act
					if act.mill then
						-- the same arm, a full turn less: the spring comes back the short way
						s.ra.x -= TAU
					end
					if act.jump > 0 and s.hop <= 0 and M.Body then
						leave(s, act.jump, clock)
					end
				end
			elseif fly then
				local u = (clock - fly.t0) / fly.time
				if u < 0.3 then
					-- his hand follows it up
					raT, raW = act.up, 20
					leanT += 0.14
				elseif act.miss and u > 0.6 then
					-- it comes down lower than he thought: he dives after it
					raT, raW, raZ = -1.1, 22, 0.7
					dipT, leanT = 0.5, -0.3
				else
					-- the hand waits where it comes down, his free arm is out for balance
					raT, raW = act.lift, 11
					leanT += 0.14
					loT, laT = -0.45, 0.2
				end
			elseif act.miss then
				-- that was close: he comes up slowly and shakes his head
				tiltT = 0.1
				shake = 0.3 * math.sin((clock - s.caught) * 13) * math.exp(-(clock - s.caught) * 2.2)
			elseif act.big then
				-- he got the big one: arms wide, a cocky head
				roT, loT, laT = 0.45, -0.75, 0.25
				tiltT = -0.12
			end
		elseif act.kind == "juggle" or act.kind == "back" then
			-- both hands are up, the fish goes over from one to the other, his body rocks under it
			local ends = a >= act.time - 0.3
			if not ends then
				raT, roT, raW = 0.3, 0.3, 16
				laT, loT, laW = 1.15, -0.3, 16
				-- a juggler looks at the top of the arc, over and in front of him, and his head only goes a
				-- little way after the fish. (Following each pass from hand to hand threw his head 120 degrees
				-- from side to side, twice a second; going back to the player in between made it snap too)
				if act.kind == "juggle" then
					local over = s.eyeAt + rot:VectorToWorldSpace(JUGGLE_LOOK)
					look, lookW = over:Lerp(s.fishAt, JUGGLE_FOLLOW), 9
				end
			end
			if fly then
				sideT = fly.hand * 0.26
				rollT = -fly.hand * 0.07
			elseif not ends and a > 0.26 and clock >= act.next and (act.n > 0 or (act.kind == "back" and act.stage == 0)) then
				act.n -= 1
				act.stage = 1
				act.to = if act.kind == "back" then 1 else -s.hand
				if act.to > 0 then
					act.lift, act.out = 0.3, 0.3
				else
					act.lift, act.out = 1.15, -0.3
				end
				s.throw = act
				if s.hand > 0 then
					s.ra.v += 4
				else
					s.la.v += 4
				end
				s.dip.v -= 0.8
			elseif act.kind == "juggle" and act.n <= 0 and act.stage == 1 and s.caught > act.t0 then
				-- the last one is in his fist: the hands come down
				act.stage = 2
				act.time = a + 0.5
			end
		elseif act.kind == "weigh" then
			raT = 0.2
			if not fly and act.n > 0 and clock >= act.next then
				act.n -= 1
				act.to, act.out = s.hand, 0
				act.height, act.turns = if act.n == 0 then 1.9 else 0.8 + math.random() * 0.4, if act.n == 0 then 1 else 0
				s.throw = act
				s.ra.v += 3.2
				s.dip.v -= 0.5
			elseif not fly and act.n <= 0 and act.stage == 0 and s.caught > act.t0 then
				act.stage = 1
				act.time = a + 0.3
			end
		elseif act.kind == "swing" then
			-- his arm pumps in time with the fish, so it swings wide
			if a < act.time - 0.4 then
				raT, raW = 0.2 + 0.5 * math.sin(a * 6.5), 20
			end
		elseif act.kind == "twist" then
			twistT = act.to * 0.5 * math.sin(a / act.time * TAU)
		elseif act.kind == "tap" then
			-- he rocks from foot to foot: his weight goes over one leg, his hips tip, the other foot comes off
			-- the ground, then the same to the other side. (A block leg cannot lift its foot by itself: the hip
			-- over it has to come up.) It grows out of standing and dies back into it
			local k = a / act.time
			local rock = act.to * smooth(k / 0.22) * smooth((1 - k) / 0.22) * math.sin(TAU * act.n * k)
			tapT = rock
			sideT, sideW = -ROCK * rock, 12
			tiltT = 0.08 * rock
			roT += 0.12 * rock
			loT += 0.12 * rock
		elseif act.kind == "shrug" then
			if a < act.time - 0.3 then
				roT, loT, laT = 0.6, -0.7, 0.35
				dipT -= 0.08
				tiltT = 0.13
				if act.shake then
					shake = 0.42 * math.sin(a * 15) * math.exp(-a * 1.6)
					raT += 0.25
				end
			end
		elseif act.kind == "ask" then
			-- "what have you got?": he leans in, his free hand opens to you
			if a < act.time - 0.35 then
				laT, loT, laW = 1.0, -0.4, 14
				raT += 0.25
				leanT -= 0.09
				tiltT = -0.11
			end
		elseif act.kind == "wave" then
			if a < act.time - 0.4 then
				laT, laW, loW = 2.7, 16, 32
				loT = -0.2 + (if a > 0.28 then 0.42 * math.sin((a - 0.28) * 19) else 0)
				tiltT = 0.1
				raT += 0.12
				dipT -= 0.04
				rollT += 0.05
			end
		elseif act.kind == "show" then
			-- look at this one: the fish goes up to you and he gives it a shake, his head goes to one side
			if a < act.time - 0.55 then
				raT, raW = 0.75, 12
				leanT -= 0.06
				tiltT = -0.13
				if act.stage == 0 and a > 0.45 then
					act.stage = 1
					s.swingVel += Vector3.new(0, 0, 4)
				elseif act.stage == 1 and a > 0.85 then
					act.stage = 2
					s.swingVel += Vector3.new(0, 0, -4)
				end
			end
		elseif act.kind == "point" then
			-- his free hand to the bucket, a look at it, then back at you with a nod
			if a < act.time - 0.45 then
				laT, loT, laW = act.p, act.r, 13
				if a > 0.25 and a < act.time - 0.75 and mouth then
					look = mouth.Position
				end
			elseif act.stage == 0 then
				act.stage = 1
				s.nodVel += 2.2
			end
		elseif act.kind == "inspect" then
			-- alone: he lifts his fish and looks it over
			if a < act.time - 0.7 then
				raT, raW = 0.72, 9
				look = s.fishAt
				tiltT = 0.09 * math.sin(a * 3)
				if a > 0.9 and act.stage == 0 then
					act.stage = 1
					s.swingVel += Vector3.new(0, 0, 2.6)
				end
			end
		elseif act.kind == "pump" then
			if a < 0.4 then
				laT, loT, laW = 2.95, -0.12, 30
				dipT -= 0.06
			end
		end
	end

	-- the body: it turns after his head, leans back from somebody in his face, rocks, dips and comes up
	local turnT = twistT
	if M.Body then
		if face then
			turnT += math.clamp(aim(rot, s.eyeAt, face) * 0.5, -BODY_YAW, BODY_YAW)
		end
		if s.dist < CLOSE then
			leanT += 0.11
		end
	else
		turnT, leanT, rollT, sideT, dipT, tapT = 0, 0, 0, 0, 0, 0
	end
	drive(s.turn, turnT, 6.5, 0.62, dt)
	-- in the air he leans back a little on the way up, forward on the way down
	drive(s.lean, leanT + 0.012 * s.hopVel, 9, 0.5, dt)
	drive(s.roll, rollT, 6, 0.55, dt)
	drive(s.shift, math.clamp((if M.Body then s.centre else 0) + sideT, -0.3, 0.3), sideW, 0.7, dt)
	drive(s.dip, dipT, 13, 0.48, dt)
	drive(s.tap, tapT, 16, 0.8, dt)
	local up = 0 -- how far through the air he is, 0..1
	if s.hop > 0 or s.hopVel > 0 then
		s.hopVel -= HOP_G * dt
		s.hop += s.hopVel * dt
		up = (clock - s.airAt) / s.airTime
		if s.hop <= 0 then
			-- he lands: the body presses into it, the head and the arms come down after it
			local hit = math.max(-s.hopVel, 0)
			s.hop, s.hopVel = 0, 0
			s.dip.v += LAND * hit
			s.nodVel += 0.4 * hit
			up = 0
		end
	end
	local bodyRot = CFrame.Angles(0, s.turn.x, 0) * CFrame.Angles(s.lean.x, 0, s.roll.x)
	local torso: CFrame
	local stood = base -- his torso at rest
	local waist = s.waist
	local hrp = waist and waist.j.Part0
	if waist and hrp and waist.j.Parent then
		-- it turns and leans on the hips, a stud under the middle of the torso. high: where it wants to be, over
		-- its rest. Over 0 he is in the air. Under 0 he presses into the ground: block legs cannot bend, so they
		-- give outward and he bows a little, and the body itself hardly comes down
		local high = s.hop - s.dip.x
		local legs = M.Body and s.legR ~= nil and s.legL ~= nil
		local lift = high
		if legs then
			local press = 1 - math.exp(-math.max(-high, 0) / PRESS)
			-- in the air the legs do what this hop picked, and are back under him when he lands. On the
			-- ground they stay where they stand (also when a crouch of his holds him down at the start of a
			-- hop: then they come in late and softly, they do not jump to where they would have been)
			drive(s.free, if high > 0.03 then 1 else 0, 22, 1, dt)
			local swing = arc(up) * s.free.x
			local tilt = math.rad(math.max(M.Stance + s.airOut * swing, 1))
			local floor = math.max(high, 0) - SINK * press
			local step = s.tap.x
			bodyRot *= CFrame.Angles(-BOW * math.max(-high, 0), 0, STEP_ROLL * step)
			local half = s.turn.x * 0.5
			local feet = CFrame.Angles(0, half, 0)
			-- the toes point a little outward
			local wayR = rot * CFrame.Angles(0, half - TOES, 0)
			local wayL = rot * CFrame.Angles(0, half + TOES, 0)
			local legR, legL = s.legR :: Leg, s.legL :: Leg
			local outR = apart(legR, tilt) + STEP_OUT * math.max(step, 0)
			local outL = apart(legL, tilt) + STEP_OUT * math.max(-step, 0)
			-- in the air each leg swings out from under him and is back before he lands
			local aheadR = legR.len * math.sin(math.rad(s.airR) * swing)
			local aheadL = legL.len * math.sin(math.rad(s.airL) * swing)
			local spotR = feet * (legR.foot + s.footR + Vector3.new(outR, 0, -aheadR))
			local spotL = feet * (legL.foot + s.footL + Vector3.new(-outL, 0, -aheadL))
			-- first where the body would be, then how far it has to come up for the feet, then the legs
			local try = hrp.CFrame * (waist.pre * CFrame.new(s.shift.x, -1, 0) * bodyRot * CFrame.new(0, 1, 0) * waist.post) * waist.c1
			lift = higher(stand(legR, try, base, wayR, spotR, floor, false), stand(legL, try, base, wayL, spotL, floor, false))
			local c0 = place(waist, CFrame.new(s.shift.x, lift - 1, 0) * bodyRot * CFrame.new(0, 1, 0))
			torso = hrp.CFrame * c0 * waist.c1
			stand(legR, torso, base, wayR, spotR, floor, true)
			stand(legL, torso, base, wayL, spotL, floor, true)
		else
			local c0 = place(waist, CFrame.new(s.shift.x, lift - 1, 0) * bodyRot * CFrame.new(0, 1, 0))
			torso = hrp.CFrame * c0 * waist.c1
		end
		stood = hrp.CFrame * waist.rest * waist.c1
	else
		bodyRot = CFrame.identity
		local shoulder = s.right
		local chest = shoulder and shoulder.j.Part0
		torso = if chest then chest.CFrame else base
		stood = torso
	end

	-- the arms: a beat behind the body. They stay back when it leans, fly out when it turns or drops
	local drag = -0.09 * s.lean.v + math.clamp(0.05 * s.dip.v, -0.15, 0.25)
	-- and in the air: in at his sides on the way up, out and up on the way down
	local fling = math.clamp(0.07 * math.abs(s.turn.v) + 0.09 * s.dip.v - 0.05 * s.hopVel, -0.1, 0.6)
	drive(s.ra, raT + drag, raW, raZ, dt)
	drive(s.ro, roT + fling, 12, 0.5, dt)
	drive(s.la, laT + drag, laW, laZ, dt)
	drive(s.lo, loT - fling, loW, 0.5, dt)
	local right, left = s.right, s.left
	local holderR: CFrame? = nil
	local holderL: CFrame? = nil
	if right and right.j.Parent then
		holderR = torso * place(right, CFrame.Angles(s.ra.x, 0, s.ro.x)) * right.c1
	end
	if left and left.j.Parent then
		holderL = torso * place(left, CFrame.Angles(s.la.x, 0, s.lo.x)) * left.c1
	end

	-- the fish: it hangs from the fist that has it and swings behind what that fist does, or it is in the air
	local fish = s.fish
	local holder = if s.hand > 0 then holderR else holderL
	if fish and holder then
		local fist = holder * s.fistAt
		local last = s.fist
		local pull = Vector3.zero
		if last then
			local vel = (fist - last) / dt
			pull = rot:VectorToObjectSpace((vel - s.fistVel) / dt)
			if pull.Magnitude > 250 then
				pull = pull.Unit * 250
			end
			s.fistVel = vel
		end
		s.fist = fist
		local sw, sv = s.swing, s.swingVel
		sv += Vector3.new(-42 * sw.X - 3.2 * sv.X + pull.Z / 1.3, 0, -42 * sw.Z - 3.2 * sv.Z - pull.X / 1.3) * dt
		sw += sv * dt
		sw = Vector3.new(math.clamp(sw.X, -1.3, 1.3), 0, math.clamp(sw.Z, -1.3, 1.3))
		s.swing, s.swingVel = sw, sv
		local held = CFrame.new(fist) * rot * CFrame.Angles(sw.X, 0, sw.Z) * s.hang * CFrame.new(-s.grip)

		local throw = s.throw
		if throw then
			-- it leaves the fist: up, and to where the hand that takes it will be when it comes down
			s.throw = nil
			local taker = if throw.to > 0 then right else left
			if taker then
				local time = air(throw.height, throw.low)
				local catch = stood * (taker.pre * CFrame.Angles(throw.lift, 0, throw.out) * taker.post) * taker.c1
				local to = (CFrame.new(catch * s.fistAt) * rot * s.hang * CFrame.new(-s.grip)).Position
				if throw.to == s.hand then
					to += base.LookVector * (AHEAD + 0.35 * throw.low) - Vector3.new(0, throw.low, 0)
				end
				local from = held.Position
				fly = {
					from = from,
					vel = (to - from) / time + Vector3.new(0, GRAVITY * time / 2, 0),
					t0 = clock,
					time = time,
					turns = throw.turns,
					side = throw.side,
					swing = sw,
					wobble = (math.random() - 0.5) * 0.7,
					give = throw.give,
					hand = throw.to,
				}
				s.fly = fly
			end
		end

		local at = held
		if fly then
			local ft = clock - fly.t0
			local u = ft / fly.time
			-- the fist that takes it (the other one, on a pass)
			local taker = if fly.hand > 0 then holderR else holderL
			local into = held
			if taker and fly.hand ~= s.hand then
				into = CFrame.new(taker * s.fistAt) * rot * s.hang * CFrame.new(-s.grip)
			end
			if u >= 1 then
				-- caught: the arm gives, his body dips, the fish swings through, his head takes it
				s.fly = nil
				s.caught = clock
				if fly.hand ~= s.hand then
					s.hand = fly.hand
					s.fist = nil
					s.fistVel = Vector3.zero
				end
				if fly.hand > 0 then
					s.ra.v -= fly.give
				else
					s.la.v -= fly.give
				end
				s.dip.v += 0.7 * fly.give
				s.swingVel += Vector3.new(-3, 0, (math.random() - 0.5) * 1.8) * math.min(1, fly.give / 3)
				s.nodVel += 0.6 + fly.give * 0.3
				at = into
				local doing = s.act
				if doing then
					doing.next = clock + 0.08 + math.random() * 0.08
					if doing.kind == "toss" then
						doing.stage = 2
						if doing.miss then
							say(s, "Miss", FREE)
						elseif doing.big then
							say(s, "Flip", QUIET)
						end
					end
				end
			else
				local pos = fly.from + fly.vel * ft - Vector3.new(0, GRAVITY * ft * ft / 2, 0)
				-- end over end, the tail first (a pass turns like a wheel), with a wobble that is gone when it lands
				local spin = if fly.side then CFrame.Angles(0, 0, -fly.hand * TAU * fly.turns * u) else CFrame.Angles(-TAU * fly.turns * u, fly.wobble * math.sin(math.pi * u), 0)
				local free = CFrame.new(pos) * rot * CFrame.Angles(fly.swing.X * (1 - u), 0, fly.swing.Z * (1 - u)) * spin * s.hang
				local k = smooth((u - (1 - SNATCH)) / SNATCH)
				at = if k > 0 then free:Lerp(into, k) else free
			end
		end
		for _, piece in fish do
			piece.p.CFrame = at * piece.off
		end
		s.fishAt = at.Position
	end

	-- the head: to the fish in the air, to what the move looks at, to who he faces; else from spot to spot
	local neck = s.neck
	if neck and neck.j.Parent then
		local eyeAt = torso * (neck.at + Vector3.new(0, 0.5, 0))
		s.eyeAt = eyeAt
		local flying = s.fly
		-- a look that a move asks for with its own speed (the juggle) comes before the fish in the air
		local target = if look and lookW < HEAD_W then look elseif flying and flying.time > 0.5 then s.fishAt else look or face
		local wantYaw, wantPitch, w = 0, 0, HEAD_W
		if target then
			wantYaw, wantPitch = aim(rot, eyeAt, target)
			-- something right over his head has no left or right: a hair to one side would throw his head
			-- from one shoulder to the other. So the steeper he looks, the less his head turns
			wantYaw *= math.clamp(math.cos(wantPitch) * 1.5, 0, 1)
			w = if flying and flying.time > 0.5 and lookW >= HEAD_W then HEAD_W_FISH else lookW
		else
			if clock >= s.nextGaze then
				s.gazeYaw = (math.random() - 0.5) * 1.5
				s.gazePitch = (math.random() - 0.6) * 0.3
				s.nextGaze = clock + 1.2 + math.random() * 2.4
			end
			wantYaw, wantPitch, w = s.gazeYaw, s.gazePitch, 7
		end
		wantYaw = math.clamp(wantYaw, s.turn.x - HEAD_YAW, s.turn.x + HEAD_YAW)
		wantPitch = math.clamp(wantPitch, -HEAD_DOWN, HEAD_UP)
		-- the head comes after the body: up a little when it drops, down when it comes up
		local late = math.clamp(0.05 * s.dip.v - 0.018 * s.hopVel, -0.16, 0.2)
		drive(s.yaw, wantYaw + shake, w, 0.8, dt)
		drive(s.pitch, wantPitch + late - 0.012 * breath, w, 0.8, dt)
		drive(s.tilt, tiltT, 9, 0.6, dt)
		s.nodVel += (-150 * s.nod - 15 * s.nodVel) * dt
		s.nod += s.nodVel * dt
		local headRot = CFrame.Angles(0, s.yaw.x, 0) * CFrame.Angles(s.pitch.x - s.nod, 0, s.tilt.x)
		place(neck, bodyRot:Inverse() * headRot)
	end
end

local function step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	dt = math.clamp(dt, 1 / 240, 0.1)
	local clock = os.clock()
	for tagged, s in merchants do
		if not tagged.Parent then
			remove(tagged)
			continue
		end
		local base = s.root.CFrame
		if (cam.CFrame.Position - base.Position).Magnitude > Config.Merchant.Range then
			continue
		end
		if clock >= s.nextFind then
			find(s)
		end
		if clock >= s.nextThink then
			think(s, clock)
		end
		pose(s, base, clock, dt)
		local wood, mouth = s.wood, s.mouth
		if wood and (s.rock.Magnitude > 1e-4 or s.rockVel.Magnitude > 1e-3) then
			s.rockVel += (s.rock * -170 - s.rockVel * 8) * dt
			s.rock += s.rockVel * dt
			local at = base * s.woodAt
			-- it rocks on its foot, not about its middle
			local foot = if mouth then Vector3.new(mouth.Position.X, at.Position.Y - wood.Size.Y / 2, mouth.Position.Z) else at.Position
			wood.CFrame = CFrame.new(foot) * CFrame.Angles(s.rock.X, 0, s.rock.Z) * CFrame.new(-foot) * at
		end
	end
end

-- the merchant nearest to this player's character, within `range` studs
local function nearest(range: number): State?
	local char = Players.LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not (hrp and hrp:IsA("BasePart")) then
		return nil
	end
	local best, found: State? = range, nil
	for _, s in merchants do
		if s.root.Parent then
			local d = (s.root.Position - hrp.Position).Magnitude
			if d < best then
				best, found = d, s
			end
		end
	end
	return found
end

-- ---------- what the rest of the client calls ----------

-- the merchant with a bucket that is nearest to pos, and where a fish thrown at it lands
function Merchant.target(pos: Vector3, range: number): (State?, Vector3?)
	local best, found: State? = range, nil
	for _, s in merchants do
		if s.mouth and s.root.Parent then
			local d = (s.root.Position - pos).Magnitude
			if d < best then
				best, found = d, s
			end
		end
	end
	return found, if found and found.mouth then found.mouth.Position else nil
end

-- this player opened his counter (the "Sell Fish" prompt). hasFish: there is something in the bag
function Merchant.asked(hasFish: boolean)
	local s = nearest(Config.Sell.Range + 14)
	if not (s and Config.Merchant.Enabled) then
		return
	end
	local clock = os.clock()
	s.dealt = clock
	say(s, if hasFish then "Open" else "OpenEmpty", NOW)
	if not busy(s) then
		start(s, if hasFish then "ask" else "shrug", clock, 1.5)
	end
end

-- this player pressed "sell" and nothing was sold. kept: the bag is not empty, only favourites are left
function Merchant.refused(kept: boolean)
	local s = nearest(Config.Sell.Range + 14)
	local clock = os.clock()
	if not (s and Config.Merchant.Enabled) or clock - s.refused < 0.5 then
		return
	end
	s.refused = clock
	s.dealt = clock
	say(s, if kept then "Kept" else "NoSale", NOW)
	if not busy(s) then
		-- arms wide, and he shakes his head
		start(s, "shrug", clock, 1.3).shake = true
	end
end

-- something happened to this player near him: "Lost" (the fish got away) or "Full" (the bag is full)
function Merchant.heard(kind: string)
	local s = nearest(Config.Merchant.LookRange * 2)
	if s and Config.Merchant.Enabled and Config.Merchant.Cheer then
		say(s, kind, if kind == "Full" then FREE else QUIET)
	end
end

-- this player sold `count` fish and no fish flew (Config.Sell.Toss is off): he still says thanks
function Merchant.thanks(count: number)
	local s = nearest(Config.Sell.Range + 14)
	if s and Config.Merchant.Enabled then
		s.dealt = os.clock()
		s.nodVel += 3
		say(s, if count >= Config.Merchant.HopAt then "BigSale" else "Sale", NOW)
	end
end

-- a sale starts: count fish are on their way to his bucket, the last one lands in about `time` seconds.
-- best: the rarest of them, as a rarity order. He turns to the bucket and holds his free hand out to it
function Merchant.incoming(s: State, count: number, time: number, best: number)
	local M = Config.Merchant
	local mouth = s.mouth
	if not (M.Enabled and M.Cheer and mouth) then
		return
	end
	local clock = os.clock()
	s.sold += count
	s.best = math.max(s.best, best)
	s.watch = math.max(s.watch, clock + time)
	if not busy(s) then
		reach(s, start(s, "point", clock, s.watch - clock + 0.45), mouth.Position)
	end
end

-- a fish drops into the bucket. dir: the way it flew (flat). heft: 1 = a normal fish
function Merchant.landed(s: State, dir: Vector3, heft: number)
	if not Config.Merchant.Enabled then
		return
	end
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude > 0.01 then
		-- pushed over the way the fish was going: a turn about the axis across it
		local axis = Vector3.yAxis:Cross(flat.Unit)
		s.rockVel += Vector3.new(axis.X, 0, axis.Z) * (0.75 * heft)
	end
	if Config.Merchant.Cheer then
		-- his head dips at each one
		s.nodVel += 0.9 * heft
	end
end

-- the sale is done: he looks back at you and nods, says his thanks, a fist goes up, the fish in his other
-- fist too. A big sale: he hops
function Merchant.sale(s: State)
	local M = Config.Merchant
	if not M.Enabled then
		return
	end
	local clock = os.clock()
	local count, best = s.sold, s.best
	s.sold, s.best = 0, 0
	s.watch = 0
	s.dealt = clock
	s.nodVel += 3.4
	s.ra.v += 1.8
	say(s, if best >= M.RareAt then "RareSale" elseif count >= M.HopAt then "BigSale" else "Sale", NOW)
	if M.Cheer and not busy(s) then
		start(s, "pump", clock, 0.95)
		s.dip.v -= 1.2
		if count >= M.HopAt and s.hop <= 0 and M.Body then
			leave(s, 6, clock)
		end
	end
end

-- somebody caught a fish: a merchant near them looks over, nods and has a word. A rare one gets a fist,
-- a great one a hop
function Merchant.cheer(who: Player, rarity: unknown)
	local M = Config.Merchant
	local char = who.Character
	local head = char and char:FindFirstChild("Head")
	if not (M.Enabled and M.Cheer and head and head:IsA("BasePart")) then
		return
	end
	local rank = if typeof(rarity) == "string" then Catalog.order(rarity) else 1
	local clock = os.clock()
	for _, s in merchants do
		if (s.root.Position - head.Position).Magnitude < M.LookRange * 2 then
			s.glance = head.Position
			s.glanceUntil = clock + 1.6
			s.nodVel += 1.4 + 0.5 * rank
			if rank >= M.RareAt then
				say(s, "RareCatch", FREE)
			elseif math.random() < 0.6 then
				say(s, "Catch", QUIET)
			end
			if rank >= M.RareAt and not busy(s) then
				start(s, "pump", clock, 0.95)
				s.dip.v -= 1.2
				if rank >= M.RareAt + 2 and s.hop <= 0 and M.Body then
					leave(s, 6, clock)
				end
			end
		end
	end
end

function Merchant.start()
	for _, t in CollectionService:GetTagged(Config.Sell.Tag) do
		add(t)
	end
	CollectionService:GetInstanceAddedSignal(Config.Sell.Tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Config.Sell.Tag):Connect(remove)
	if Config.Merchant.Enabled then
		RunService.RenderStepped:Connect(step)
	end
end

return Merchant

