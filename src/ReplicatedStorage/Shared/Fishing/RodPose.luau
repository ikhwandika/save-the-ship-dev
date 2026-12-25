--!strict
-- RodPose (V2.2): Full Vanta procedural 2-hand R15/R6 IK (two-bone solver, wind-up charge,
-- cast whip, reel cranking, fight lean/tug, catch heave, calm head turn), gated on VS06_ActiveSlot == "Rod".

local FishingConfig = require(script.Parent:WaitForChild("FishingConfig"))

local RodPose = {}

type Spring = { x: number, v: number }
type Joint = { j: any, c0: CFrame, c1: CFrame }
type Arm = { sh: Joint, el: Joint, wr: Joint, upper: number, lower: number, upperDir: Vector3, lowerDir: Vector3, pole: Vector3, most: number? }
type Rig = {
	char: Model,
	r15: boolean,
	torso: BasePart,
	scale: number,
	shoulderR: Vector3,
	shoulderL: Vector3,
	gripR: CFrame,
	gripL: CFrame,
	armR: Arm?,
	armL: Arm?,
	waist: Joint?,
	neck: Joint?,
	root: Joint?,
	floor: number?,
}
export type State = {
	tool: Tool,
	rig: Rig?,
	s: { [string]: Spring },
	seed: number,
	vary: { number },
	castAt: number,
	heaveAt: number,
	heaveFor: number,
	heavePow: number,
	ready: boolean,
	p: Vector3,
	dir: Vector3,
	spin: number,
	butt: Vector3,
	spool: Vector3,
	knob: Vector3,
	base: { [Instance]: CFrame },
	wrote: { [Instance]: CFrame },
}
export type Info = { phase: string, fill: number, spin: number, side: number, pull: number? }

type Pose = { p: Vector3, pitch: number, yaw: number, back: number, twist: number, left: number, spot: number, f: number, z: number, haul: number? }

local POSES: { [string]: Pose } = {
	Idle = { p = Vector3.new(0.05, -1.05, -0.65), pitch = 50, yaw = -14, back = 0, twist = 0, left = 0, spot = 1, f = 2.2, z = 0.9 },
	Wind0 = { p = Vector3.new(-0.05, -0.5, -0.65), pitch = 82, yaw = -14, back = 4, twist = -8, left = 1, spot = 0, f = 5, z = 0.9 },
	Wind1 = { p = Vector3.new(0, 0.2, -0.4), pitch = 148, yaw = 30, back = 11, twist = -16, left = 1, spot = 0, f = 5, z = 0.9 },
	Throw = { p = Vector3.new(0, -0.35, -1.2), pitch = 20, yaw = -18, back = -14, twist = 8, left = 1, spot = 0, f = 4.5, z = 0.5 },
	Wait = { p = Vector3.new(-0.25, -0.95, -0.6), pitch = 38, yaw = -16, back = 2, twist = 5, left = 1, spot = 1, f = 2.4, z = 0.7 },
	Bite = { p = Vector3.new(-0.25, -0.9, -0.7), pitch = 26, yaw = -16, back = -4, twist = 5, left = 1, spot = 1, f = 6, z = 0.5 },
	Shake = { p = Vector3.new(-0.2, -0.5, -0.7), pitch = 64, yaw = -14, back = 9, twist = 0, left = 1, spot = 1, f = 5, z = 0.5 },
	Reel = { p = Vector3.new(-0.2, -0.7, -0.65), pitch = 56, yaw = -16, back = 7, twist = 2, left = 1, spot = 1, f = 3.5, z = 0.6 },
	Heave = { p = Vector3.new(-0.15, -0.25, -0.45), pitch = 72, yaw = -22, back = 12, twist = -15, left = 1, spot = 1, f = 6, z = 0.4, haul = 24 },
	Stand = { p = Vector3.new(0.05, -1.05, -0.65), pitch = 46, yaw = -14, back = -2, twist = 0, left = 0, spot = 1, f = 3, z = 0.6, haul = 0 },
}
local THROW_TIME = 0.3
local HEAVE_TIME = 0.3
local STAND_TIME = 0.7
local BUTT = 0.8
local SPOOL = Vector3.new(0, -0.66, -1.1)
local KNOB = Vector3.new(-0.78, -0.15, -0.32)
local R6_GRIP = CFrame.new(0, -1, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
local ELBOW = Vector3.new(0.25, -0.95, 0.4)

local function on(): boolean
	return (FishingConfig.Rod :: any).Hands ~= false
end

local function part(char: Instance, name: string): BasePart?
	local p = char:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

local function attachmentCF(p: Instance?, name: string, fallback: CFrame): CFrame
	local a = p and p:FindFirstChild(name)
	return if a and a:IsA("Attachment") then a.CFrame else fallback
end

local function jointOf(p: Instance?, name: string): Joint?
	local j = p and p:FindFirstChild(name)
	if j and j:IsA("Motor6D") then
		return { j = j, c0 = j.C0, c1 = j.C1 }
	elseif j and j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then
		return { j = j, c0 = j.Attachment0.CFrame, c1 = j.Attachment1.CFrame }
	end
	return nil
end

local function armOf(char: Model, side: string): Arm?
	local sh = jointOf(char:FindFirstChild(side .. "UpperArm"), side .. "Shoulder")
	local el = jointOf(char:FindFirstChild(side .. "LowerArm"), side .. "Elbow")
	local wr = jointOf(char:FindFirstChild(side .. "Hand"), side .. "Wrist")
	if not (sh and el and wr) then
		return nil
	end
	local up = el.c0.Position - sh.c1.Position
	local low = wr.c0.Position - el.c1.Position
	if up.Magnitude < 0.05 or low.Magnitude < 0.05 then
		return nil
	end
	return { sh = sh, el = el, wr = wr, upper = up.Magnitude, lower = low.Magnitude, upperDir = up.Unit, lowerDir = low.Unit, pole = Vector3.zero }
end

local function build(char: Model): Rig?
	if not char:FindFirstChildOfClass("Humanoid") then
		return nil
	end
	local upper = part(char, "UpperTorso")
	if upper then
		local rHand, lHand = part(char, "RightHand"), part(char, "LeftHand")
		local armR, armL = armOf(char, "Right"), armOf(char, "Left")
		if not (rHand and lHand and armR and armL) then
			return nil
		end
		local weld = rHand:FindFirstChild("RightGrip")
		local seat = CFrame.new(0, -0.16, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
		local scale = (armR.upper + armR.lower) / 1.64
		local sR, sL = armR.sh.c0.Position, armL.sh.c0.Position
		local e = (FishingConfig.Rod :: any).Elbows or { Out = 1.8, Down = 1.1, Back = 0.7, Reach = 0.9 }
		armR.pole = sR + Vector3.new(e.Out, -e.Down, e.Back) * scale
		armL.pole = sL + Vector3.new(-e.Out, -e.Down, e.Back) * scale
		armL.most = (armL.upper + armL.lower) * math.clamp(e.Reach or 1, 0.7, 0.995)
		return {
			char = char,
			r15 = true,
			torso = upper,
			scale = scale,
			shoulderR = sR,
			shoulderL = sL,
			gripR = if weld and weld:IsA("Weld") then weld.C0 else attachmentCF(rHand, "RightGripAttachment", seat),
			gripL = attachmentCF(lHand, "LeftGripAttachment", seat),
			armR = armR,
			armL = armL,
		}
	end
	local torso = part(char, "Torso")
	if torso and part(char, "Right Arm") and part(char, "Left Arm") then
		return {
			char = char,
			r15 = false,
			torso = torso,
			scale = 1,
			shoulderR = Vector3.new(1.5, 0.5, 0),
			shoulderL = Vector3.new(-1.5, 0.5, 0),
			gripR = R6_GRIP,
			gripL = R6_GRIP,
		}
	end
	return nil
end

function RodPose.new(tool: Tool, entry: any): State
	entry = entry or {}
	local spool = SPOOL
	local handle = tool:FindFirstChild("Handle")
	local bone = handle and handle:FindFirstChild("Spool", true)
	if bone and bone:IsA("Bone") then
		local cf = bone.CFrame
		local p = bone.Parent
		while p and p:IsA("Bone") do
			cf = p.CFrame * cf
			p = p.Parent
		end
		spool = cf.Position - tool.Grip.Position
	end
	local s: { [string]: Spring } = {}
	local idle = POSES.Idle
	local start: { [string]: number } = { px = idle.p.X, py = idle.p.Y, pz = idle.p.Z, pitch = idle.pitch, yaw = idle.yaw, back = 0, twist = 0, left = 0, spot = 1, tug = 0, haul = 0 }
	for k, v in pairs(start) do
		s[k] = { x = v, v = 0 }
	end
	return {
		tool = tool,
		rig = nil,
		s = s,
		seed = math.random() * 100,
		vary = { 0, 0, 0 },
		castAt = -math.huge,
		heaveAt = -math.huge,
		heaveFor = HEAVE_TIME,
		heavePow = 1,
		ready = false,
		p = Vector3.zero,
		dir = Vector3.new(0, 0, -1),
		spin = 0,
		butt = Vector3.new(0, 0, entry.Butt or BUTT),
		spool = spool,
		knob = entry.Knob or KNOB,
		base = {},
		wrote = {},
	}
end

function RodPose.release(st: State)
	for j, base in pairs(st.base) do
		local joint = j :: any
		if joint.Parent and st.wrote[j] == joint.Transform then
			joint.Transform = base
		end
	end
	st.rig, st.ready = nil, false
	table.clear(st.base)
	table.clear(st.wrote)
end

function RodPose.cast(st: State)
	local now = os.clock()
	if now - st.castAt < 0.6 then
		return
	end
	st.castAt = now
	local rng = Random.new()
	st.vary = { rng:NextNumber(-5, 5), rng:NextNumber(-4, 4), rng:NextNumber(-0.08, 0.08) }
end

function RodPose.heave(st: State, hold: number?, power: number?)
	st.heaveAt = os.clock()
	st.heaveFor = hold or HEAVE_TIME
	st.heavePow = power or 1
	local rng = Random.new()
	st.vary = { rng:NextNumber(-7, 7), rng:NextNumber(-6, 6), rng:NextNumber(-0.06, 0.06) }
end

function RodPose.jolt(st: State, amount: number)
	local s = st.s
	s.back.v -= 130 * amount
	s.twist.v += 190 * amount
	s.haul.v -= 70 * amount
	s.py.v -= 4 * amount
	s.pitch.v -= 120 * amount
end

function RodPose.tug(st: State, amount: number)
	st.s.tug.v += amount
	st.s.haul.v += math.abs(amount) * 1.4
end

local function spring(sp: Spring, goal: number, f: number, z: number, dt: number)
	local w = 2 * math.pi * f
	local n = math.clamp(math.ceil(dt * 240), 1, 24)
	local h = dt / n
	for _ = 1, n do
		sp.v += ((goal - sp.x) * w * w - sp.v * 2 * z * w) * h
		sp.x += sp.v * h
	end
end

local function frame(pos: Vector3, dir: Vector3, toward: Vector3): CFrame
	local y = toward - dir * toward:Dot(dir)
	if y.Magnitude < 0.05 then
		y = Vector3.yAxis - dir * dir.Y
		if y.Magnitude < 0.05 then
			y = Vector3.zAxis
		end
	end
	y = y.Unit
	local z = -dir
	return CFrame.fromMatrix(pos, y:Cross(z), y, z)
end

local function mix(a: Pose, b: Pose, t: number): Pose
	local function l(x: number, y: number): number
		return x + (y - x) * t
	end
	return { p = a.p:Lerp(b.p, t), pitch = l(a.pitch, b.pitch), yaw = l(a.yaw, b.yaw), back = l(a.back, b.back), twist = l(a.twist, b.twist), left = l(a.left, b.left), spot = l(a.spot, b.spot), f = l(a.f, b.f), z = l(a.z, b.z) }
end

function RodPose.update(st: State, char: Model, info: Info, dt: number)
	if not on() then
		if st.rig then
			RodPose.release(st)
		end
		return
	end
	local rig = st.rig
	if not rig or rig.char ~= char or not rig.torso.Parent then
		rig = build(char)
		st.rig = rig
		if not rig then
			return
		end
		rig.waist = jointOf(char:FindFirstChild("UpperTorso"), "Waist") or jointOf(char:FindFirstChild("HumanoidRootPart"), "RootJoint")
		rig.neck = jointOf(char:FindFirstChild("Head"), "Neck") or jointOf(char:FindFirstChild("Torso"), "Neck")
		local hrp, hum = part(char, "HumanoidRootPart"), char:FindFirstChildOfClass("Humanoid")
		local leg = part(char, "Left Leg")
		rig.root = jointOf(char:FindFirstChild("LowerTorso"), "Root") or jointOf(hrp, "RootJoint")
		rig.floor = (if hrp then hrp.Size.Y / 2 else 1) + (if hum then hum.HipHeight else 2) + (if leg and not rig.r15 then leg.Size.Y else 0)
	end
	dt = math.clamp(dt, 1e-4, 0.1)
	local now = os.clock()
	local pose: Pose
	if now - st.castAt < THROW_TIME then
		pose = table.clone(POSES.Throw)
		pose.pitch += st.vary[1]
		pose.yaw += st.vary[2]
		pose.p += Vector3.new(st.vary[3], 0, st.vary[3])
	elseif info.phase == "Charge" or info.phase == "Charging" then
		local e = info.fill * info.fill * (3 - 2 * info.fill)
		pose = mix(POSES.Wind0, POSES.Wind1, e)
		pose.pitch += st.vary[1]
		local strain = math.clamp((info.fill - 0.8) / 0.2, 0, 1)
		pose.pitch += math.sin(now * 61 + st.seed) * 0.9 * strain
	elseif info.phase == "Idle" and now - st.heaveAt < st.heaveFor then
		pose = table.clone(POSES.Heave)
		if st.heavePow ~= 1 then
			pose.back *= st.heavePow
			pose.haul = (pose.haul or 0) * st.heavePow
			pose.pitch += math.sin(now * 61 + st.seed) * 0.9
		end
		pose.pitch += st.vary[1]
		pose.yaw += st.vary[2]
		pose.p += Vector3.new(st.vary[3], st.vary[3], 0)
	elseif info.phase == "Idle" and now - st.heaveAt < st.heaveFor + STAND_TIME then
		pose = POSES.Stand
	elseif info.phase == "Reel" then
		pose = table.clone(POSES.Reel)
		pose.yaw += info.side * 14
		pose.twist += info.side * 6
		local pull = info.pull or 0
		pose.pitch -= pull * 13
		pose.back += pull * 7
		pose.haul = 4 + pull * 12
	elseif info.phase == "Cast" or info.phase == "Dry" then
		pose = POSES.Wait
	else
		pose = POSES[info.phase] or POSES.Idle
	end

	local breath = math.sin(now * 1.1 + st.seed) + 0.6 * math.sin(now * 0.43 + st.seed * 2)
	local s = st.s
	spring(s.px, pose.p.X, pose.f, pose.z, dt)
	spring(s.py, pose.p.Y + breath * 0.02, pose.f, pose.z, dt)
	spring(s.pz, pose.p.Z, pose.f, pose.z, dt)
	spring(s.pitch, pose.pitch + breath * 1.2, pose.f, pose.z, dt)
	spring(s.yaw, pose.yaw + math.sin(now * 0.7 + st.seed * 3) * 1.5, pose.f, pose.z, dt)
	spring(s.back, pose.back, pose.f * 0.8, math.max(pose.z, 0.6), dt)
	spring(s.twist, pose.twist, pose.f * 0.8, math.max(pose.z, 0.6), dt)
	spring(s.left, pose.left, 4, 1, dt)
	spring(s.spot, pose.spot, 3.2, 1, dt)
	spring(s.tug, 0, 3, 0.45, dt)
	spring(s.haul, pose.haul or 0, pose.f * 0.8, math.max(pose.z, 0.5), dt)

	local pitch, yaw = math.rad(s.pitch.x + s.tug.x), math.rad(s.yaw.x)
	st.p = rig.shoulderR + Vector3.new(s.px.x, s.py.x, s.pz.x) * rig.scale
	st.dir = (CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)):VectorToWorldSpace(Vector3.new(0, 0, -1))
	st.spin = info.spin
	st.ready = true
end

local function animated(st: State, j: any): CFrame
	local now = j.Transform
	local base = if st.wrote[j] == now then st.base[j] or now else now
	st.base[j] = base
	return base
end

local function write(st: State, j: any, value: CFrame)
	j.Transform = value
	st.wrote[j] = value
end

local function calm(own: CFrame): CFrame
	local most = math.rad((FishingConfig.Rod :: any).HeadTurn or 180)
	if most >= math.pi then
		return own
	end
	local axis, angle = own:ToAxisAngle()
	if angle < 1e-4 then
		return own
	end
	local kept = most * math.tanh(angle / most)
	if angle > math.pi / 2 then
		kept *= 0.5 * (1 + math.cos((angle - math.pi / 2) * 2))
	end
	return CFrame.fromAxisAngle(axis, kept)
end

local function turn(st: State, jt: Joint?, by: CFrame)
	if jt then
		local rot = jt.c0.Rotation
		write(st, jt.j, rot:Inverse() * by * rot * animated(st, jt.j))
	end
end

local function basis(dir: Vector3, hinge: Vector3): CFrame
	local x = hinge - dir * hinge:Dot(dir)
	if x.Magnitude > 1e-3 then
		x = x.Unit
	else
		x = (if math.abs(dir.X) < 0.9 then Vector3.xAxis else Vector3.zAxis):Cross(dir).Unit
	end
	return CFrame.fromMatrix(Vector3.zero, x, -dir, x:Cross(-dir))
end

local function reach(arm: Arm, hand: CFrame): (Vector3, Vector3)
	local s = arm.sh.c0.Position
	local a, b = arm.upper, arm.lower
	local to = hand:PointToWorldSpace(arm.wr.c1.Position) - s
	local d = math.clamp(to.Magnitude, math.abs(a - b) + 0.02, arm.most or (a + b - 0.005))
	local n = if to.Magnitude > 1e-3 then to.Unit else Vector3.new(0, -1, 0)
	local along = (a * a + d * d - b * b) / (2 * d)
	local out = math.sqrt(math.max(a * a - along * along, 0))
	local side = arm.pole - s
	side -= n * side:Dot(n)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.zAxis
	return s + n * along + side * out, s + n * d
end

local function solve(st: State, arm: Arm, hand: CFrame, elbow: Vector3, wrist: Vector3, weight: number): CFrame
	local s = arm.sh.c0.Position
	local up, low = elbow - s, wrist - elbow
	local hinge = up:Cross(low)
	if hinge.Magnitude < 1e-4 then
		hinge = up:Cross(arm.pole - s)
	end
	hinge = if hinge.Magnitude > 1e-4 then hinge.Unit else Vector3.xAxis
	local upperRot = basis(up.Unit, hinge) * basis(arm.upperDir, Vector3.xAxis):Inverse()
	local lowerRot = basis(low.Unit, hinge) * basis(arm.lowerDir, Vector3.xAxis):Inverse()
	local upperCF = CFrame.new(s) * upperRot * CFrame.new(-arm.sh.c1.Position)
	local lowerCF = CFrame.new(elbow) * lowerRot * CFrame.new(-arm.el.c1.Position)
	local handCF = CFrame.new(wrist) * hand.Rotation * CFrame.new(-arm.wr.c1.Position)
	local ts = {
		arm.sh.c0:Inverse() * upperCF * arm.sh.c1,
		arm.el.c0:Inverse() * upperCF:Inverse() * lowerCF * arm.el.c1,
		arm.wr.c0:Inverse() * lowerCF:Inverse() * handCF * arm.wr.c1,
	}
	for i, jt in ipairs({ arm.sh, arm.el, arm.wr }) do
		local base = animated(st, jt.j)
		write(st, jt.j, if weight >= 0.999 then ts[i] else base:Lerp(ts[i], weight))
	end
	return handCF
end

local function grasp(arm: Arm, pos: Vector3, dir: Vector3, toward: Vector3, seat: CFrame, grip: CFrame, free: boolean): (CFrame, Vector3, Vector3)
	local hand, elbow, wrist = CFrame.identity, Vector3.zero, Vector3.zero
	for _ = 1, 3 do
		if free and toward.Magnitude > 1e-3 then
			local a = math.acos(math.clamp(toward.Unit:Dot(-dir), -1, 1))
			seat = CFrame.Angles(-math.clamp(a, math.rad(25), math.rad(155)), 0, 0)
		end
		hand = frame(pos, dir, toward) * seat * grip:Inverse()
		elbow, wrist = reach(arm, hand)
		toward = elbow - wrist
	end
	return hand, elbow, wrist
end

function RodPose.lean(st: State, char: Model)
	local rig = st.rig
	if not rig or rig.char ~= char or not st.ready or not on() then
		return
	end
	local back, twist, haul = math.rad(st.s.back.x), math.rad(st.s.twist.x), math.rad(st.s.haul.x)
	local chest = CFrame.Angles(back, twist, 0)
	local root, waist = rig.root, rig.waist
	if root then
		local floor = rig.floor or 3
		local tilt = CFrame.new(0, -floor, 0) * CFrame.Angles(haul, 0, 0) * CFrame.new(0, floor, 0)
		if waist and waist.j == root.j then
			local at = CFrame.new(root.c0.Position)
			write(st, root.j, root.c0:Inverse() * tilt * at * chest * at:Inverse() * root.c0 * animated(st, root.j))
		else
			write(st, root.j, root.c0:Inverse() * tilt * root.c0 * animated(st, root.j))
			turn(st, waist, chest)
		end
	else
		turn(st, waist, chest)
	end

	local neck = rig.neck
	if neck then
		local rot = neck.c0.Rotation
		write(st, neck.j, rot:Inverse() * CFrame.Angles(-back * 0.5 - haul * 0.6, -twist * 0.7, 0) * rot * calm(animated(st, neck.j).Rotation))
	end

	local seat = st.tool.Grip.Rotation
	local w = math.clamp(st.s.left.x, 0, 1)
	local spotT = math.clamp(st.s.spot.x, 0, 1)
	local leftBlocked = char:GetAttribute("STS_SellTossActive") == true or char:GetAttribute("STS_CatchShowActive") == true
	local armR, armL = rig.armR, rig.armL
	if rig.r15 and armR and armL then
		local hand, elbow, wrist = grasp(armR, st.p, st.dir, rig.shoulderR + ELBOW * rig.scale - st.p, seat, rig.gripR, false)
		local real = solve(st, armR, hand, elbow, wrist, 1) * rig.gripR * seat:Inverse()
		if w > 0.01 and not leftBlocked then
			local knob = st.spool + CFrame.Angles(st.spin, 0, 0):VectorToWorldSpace(st.knob)
			local spot = real:PointToWorldSpace(st.butt:Lerp(knob, spotT))
			local guess = rig.shoulderL + ELBOW * Vector3.new(-1, 1, 1) * rig.scale - spot
			hand, elbow, wrist = grasp(armL, spot, -real.ZVector, guess, seat, rig.gripL, true)
			solve(st, armL, hand, elbow, wrist, w)
		end
		return
	end
	local torso = rig.torso
	local rs, ls = torso:FindFirstChild("Right Shoulder"), torso:FindFirstChild("Left Shoulder")
	if not (rs and rs:IsA("Motor6D") and ls and ls:IsA("Motor6D")) then
		return
	end
	local rod = frame(st.p, st.dir, rig.shoulderR - st.p)
	local t = rs.C0.Rotation:Inverse() * (rod * seat * R6_GRIP:Inverse()).Rotation * rs.C1.Rotation
	write(st, rs, t)
	local base = animated(st, ls)
	if w > 0.01 and not leftBlocked then
		local real = rs.C0 * t * rs.C1:Inverse() * R6_GRIP * seat:Inverse()
		local spot = real:PointToWorldSpace(st.butt:Lerp(st.spool + st.knob, spotT))
		local d = spot - ls.C0.Position
		if d.Magnitude > 0.05 then
			local y = -d.Unit
			local x = y:Cross(Vector3.zAxis)
			x = if x.Magnitude > 0.05 then x.Unit else Vector3.xAxis
			local aim = CFrame.fromMatrix(Vector3.zero, x, y, x:Cross(y))
			write(st, ls, base:Lerp(ls.C0.Rotation:Inverse() * aim * ls.C1.Rotation, w))
		end
	end
end

return RodPose
