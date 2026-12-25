--!strict
--[[
	VANTA SYSTEMS
	Original system by Vanta Systems.

	Free for use and modification inside Roblox experiences.
	Redistribution, resale, re-uploading and repackaging are prohibited.

	See VANTA_LICENSE for full terms.
]]
-- the catch: the rod rips back, the fish is thrown out of the water on its own arc each time (random miss,
-- height, spin), the line comes tight mid-air and the free hand takes it. Then the sign over the head + the catch line.
-- Every fish, of every rarity, is caught the same way in the world: only water where it leaves it, no effects. The
-- show of a rare catch is on the screen (the picture that pops).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent:WaitForChild("FishingConfig"))
local Assets = require(script.Parent:WaitForChild("UiAssets"))
local FishCatalog = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("FishCatalog"))
local UIManager = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIManager"))
local Catalog = {
	color = function(r: string): Color3
		local m = (FishCatalog.RarityMeta :: any)[r]
		return if m then m.Color else Color3.new(1, 1, 1)
	end,
	order = function(r: string): number
		return (FishCatalog.RarityOrder :: any)[r] or 1
	end,
	fish = function(id: string)
		return FishCatalog.Get(id)
	end,
}
local FishLook = require(script.Parent:WaitForChild("FishLook"))
local FishBody = require(script.Parent:WaitForChild("FishBody"))
local CatchTag = require(script.Parent:WaitForChild("CatchTag"))
local Motion = require(script.Parent:WaitForChild("Motion"))
local WaterFx = require(script.Parent:WaitForChild("WaterFx"))

local plr = Players.LocalPlayer

local CatchShow = {}

-- your catch's picture went into the Fish tab: called with the fish's rarity colour and how strong its shine was
CatchShow.landed = nil :: ((Color3, number) -> ())?

type Show = {
	char: Model,
	body: BasePart,
	rig: FishBody.Rig?, -- its bones (Client/FishBody): it thrashes in the air and kicks on the hand
	t0: number,
	from: Vector3,
	length: number,
	burst: boolean, -- it has not landed in the hand yet
	order: number,
	at: Vector3, -- where the fish is now
	fly: number, -- seconds in the air, this catch
	height: number, -- studs it rises over the straight way, this catch
	give: number, -- radians the arm gives when it lands (a big fish more)
	seed: number,
	rng: Random,
	last: number, -- the clock at the last frame
	out: boolean, -- it has left the water
	tugAt: number, -- when the line comes tight
	tugged: boolean,
	g: number, -- its own gravity (from height and time: a high slow catch and a low fast one both look right)
	pos: Vector3,
	vel: Vector3,
	rot: CFrame,
	spin: Vector3, -- radians / s about its own axes
	shoulder: Vector3, -- the free arm's shoulder, in the root part
	upperLen: number, -- studs, shoulder to elbow
	foreLen: number, -- studs, elbow to where the fish sits on the hand
	look: Vector3, -- where the head looks, in the root part (eased: the fish tumbles past fast)
	lastPose: number, -- the clock at the last pose
	base: { [Instance]: CFrame }, -- what the animation had on the arm's joints
	wrote: { [Instance]: CFrame }, -- what we put there
}

local LAG = 0.07 -- seconds from the heave's start to the fish leaving the water
-- the catch: where the free arm points, in the root part's space (out to its side, up, a little forward). The root
-- part, not the chest: an avatar's own idle animation may lean the chest, the catch must not lean with it
local REACH = Vector3.new(-0.45, 0.85, -0.25).Unit
local DOWN = Vector3.new(0, -1, 0) -- a hanging arm, in the arm's own part (a rig with no elbow to measure)
local SNAP = 0.2 -- seconds the arm takes to get there
local EARLY = 0.03 -- seconds it is there before the fish
local ELBOW = 0.55 -- radians the elbow stays bent
local DOWN_TIME = 0.22 -- seconds the arm takes to come down again
local LOOK = 0.85 -- how much of the way the head turns to the fish
-- the forearm at the catch: the arm's line, bent toward the head and forward (a soft elbow, not a salute)
local BENT = CFrame.fromAxisAngle(REACH:Cross(Vector3.new(0.7, 0.35, -0.6).Unit).Unit, ELBOW) * REACH

local shows: { [Model]: Show } = {}
local fx: Folder
local CHAT = Catalog.order(Config.Catch.ChatFrom)

local function gui(name: string): Instance?
	local pg = plr:FindFirstChildOfClass("PlayerGui")
	return pg and pg:FindFirstChild(name)
end

-- R6 "Left Arm" / R15 "LeftHand": where the fish is held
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

-- a joint of either kind (Motor6D, or the new avatars' AnimationConstraint): where it sits in both parts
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

-- the free arm: shoulder, and on rigs that have them elbow and wrist
local function arm(char: Model): (Limb?, Limb?, Limb?)
	local sh = limb(char:FindFirstChild("LeftUpperArm"), "LeftShoulder")
	if sh then
		return sh, limb(char:FindFirstChild("LeftLowerArm"), "LeftElbow"), limb(char:FindFirstChild("LeftHand"), "LeftWrist")
	end
	return limb(char:FindFirstChild("Torso"), "Left Shoulder"), nil, nil
end

-- what the animation has on this joint now. If no animation writes it, our own last value is still there: then it
-- is the value from before (or the arm would never come down again)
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

-- the shortest turn that takes one direction onto another. part: how much of it (0..1). less: radians short of it
local function turn(from: Vector3, to: Vector3, part: number, less: number): CFrame
	local axis = from:Cross(to)
	if axis.Magnitude < 1e-4 then
		return CFrame.identity
	end
	local angle = math.acos(math.clamp(from:Dot(to), -1, 1)) * part - less
	return CFrame.fromAxisAngle(axis.Unit, math.max(angle, 0))
end

local function sign(who: Player, info: any)
	local head = who.Character and who.Character:FindFirstChild("Head") :: BasePart?
	local template = gui("FishingTag")
	if not head or not template or not template:IsA("BillboardGui") then
		return
	end
	CatchTag.show(template, head, info, Config.Catch.SignTime)
end

-- "a" or "an" for the word that comes next
local function article(word: string): string
	return if string.find(word, "^[AEIOUaeiou]") then "an" else "a"
end

local function chat(who: Player, info: any)
	if Catalog.order(info.Rarity) < CHAT then
		return
	end
	local channels = TextChatService:FindFirstChild("TextChannels")
	local general = channels and channels:FindFirstChild("RBXGeneral")
	if general and general:IsA("TextChannel") then
		local function esc(s: string): string
			return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
		end
		local hex = Catalog.color(info.Rarity):ToHex()
		general:DisplaySystemMessage(string.format('%s caught %s <font color="#%s">%s %s</font> (%.2f kg), 1 in %d!',
			esc(who.DisplayName), article(info.Rarity), hex, esc(tostring(info.Rarity)), esc(tostring(info.Name)), info.Weight, info.Odds))
	end
end

-- the catch on the screen (PlayerGui.FishingKit.Catch): the fish's picture pops out over a shine in its rarity's
-- colour with one line of words under it, stays a moment and goes off into the Fish tab
local cardRun = 0
local held: any = nil -- the best catch that came while a window was open: shown when it closes
local watching = false
local inks: { [Instance]: number } = {} -- every word and outline of the line, with how see-through it is at rest

local function covered(kit: Instance?): boolean
	if UIManager.IsAnyModalOpen() then
		return true
	end
	for _, n in { "Bag", "Settings", "Rods" } do
		local w = kit and kit:FindFirstChild(n)
		if w and w:IsA("GuiObject") and w.Visible then
			return true
		end
	end
	return false
end

-- a = 0 clear ... 1 fully there: the words and their outlines fade as one
local function ink(a: number)
	for o, rest in inks do
		local t = 1 - (1 - rest) * a
		if o:IsA("TextLabel") then
			o.TextTransparency = t
		elseif o:IsA("UIStroke") then
			o.Transparency = t
		end
	end
end

-- the shine is stronger the rarer the fish
local function power(rarity: string): number
	return 0.5 + 0.5 * math.clamp((Catalog.order(rarity) - 1) / 5, 0, 1)
end

-- the fish is in the air: its picture is put on the card now, unseen, so it is loaded when the card pops
local function ready(info: any)
	local kit = gui("FishingKit")
	local c = kit and kit:FindFirstChild("Catch")
	local pic = c and c:FindFirstChild("Fish")
	if not (c and c:IsA("GuiObject") and pic and pic:IsA("ImageLabel")) then
		return
	end
	if Motion.prizeReady(c) then
		pic.Visible = true
		pic.Image = Assets.fish(info.Name)
	else
		-- the last catch is still on the screen: the card's unseen dot loads the picture
		local dot = c:FindFirstChild("Next")
		if dot and dot:IsA("ImageLabel") then
			dot.Image = Assets.fish(info.Name)
		end
	end
end

local function card(info: any)
	local kit = gui("FishingKit")
	local c = kit and kit:FindFirstChild("Catch")
	if not c or not c:IsA("GuiObject") then
		return
	end
	if covered(kit) then -- not over an open window
		if not held or Catalog.order(info.Rarity) >= Catalog.order(held.Rarity) then
			held = info
		end
		if Config.Catch.Pop then
			-- it waits under the window, unseen, with its picture loaded
			Motion.prizeOff(c)
			ready(held)
		end
		if not watching and kit then
			watching = true
			for _, n in { "Bag", "Settings", "Rods" } do
				local w = kit:FindFirstChild(n)
				if w and w:IsA("GuiObject") then
					w:GetPropertyChangedSignal("Visible"):Connect(function()
						task.defer(function()
							if held and not covered(kit) then
								local late = held
								held = nil
								card(late)
							end
						end)
					end)
				end
			end
		end
		return
	end
	-- the line is a pattern (its Format attribute): rarity colour, name, weight, rarity colour, odds
	local line, new = c:FindFirstChild("Line"), c:FindFirstChild("New")
	local pattern = line and line:GetAttribute("Format")
	if line and line:IsA("TextLabel") and typeof(pattern) == "string" then
		local hex = Catalog.color(info.Rarity):ToHex()
		local name = string.gsub(string.gsub(info.Name, "&", "&amp;"), "<", "&lt;")
		local words: string = pattern
		if article(info.Name) == "an" then
			words = (string.gsub(words, "caught a ", "caught an ", 1))
		end
		local ok, text = pcall(string.format, words, hex, name, string.format("%gkg", info.Weight), hex, string.format("1 in %d", info.Odds))
		if ok then
			line.Text = text
		end
	end
	if new and new:IsA("GuiObject") then
		new.Visible = info.New == true
	end
	local pop = Config.Catch.Pop
	for _, n in { "Fish", "Rays", "Glow" } do
		local pic = c:FindFirstChild(n)
		if pic and pic:IsA("ImageLabel") then
			pic.Visible = pop
			if n == "Fish" then
				pic.Image = Assets.fish(info.Name)
			end
		end
	end
	if pop then
		local tint, shine = Catalog.color(info.Rarity), power(info.Rarity)
		cardRun += 1
		Motion.prize(c, tint, shine, Config.Catch.SignTime, nil, nil)
		return
	end
	if next(inks) == nil then
		for _, d in c:GetDescendants() do
			if d:IsA("TextLabel") then
				inks[d] = d.TextTransparency
			elseif d:IsA("UIStroke") then
				inks[d] = d.Transparency
			end
		end
	end
	local home = c:GetAttribute("Home") :: UDim2?
	if not home then
		home = c.Position
		c:SetAttribute("Home", home)
	end
	local h = home :: UDim2
	cardRun += 1
	local me = cardRun
	ink(0)
	c.Visible = true
	Motion.spring(c, 0, 1, function(a)
		c.Position = UDim2.fromScale(h.X.Scale, h.Y.Scale + 0.02 * (1 - a))
		ink(math.clamp(a * 1.5, 0, 1))
	end, 240, 2 * math.sqrt(240) * 0.8)
	task.delay(Config.Catch.SignTime, function()
		if me ~= cardRun then
			return -- a newer catch took the line over
		end
		Motion.spring(c, 1, 0, function(a)
			ink(math.clamp(a, 0, 1))
		end, 300, 2 * math.sqrt(300), function()
			if me == cardRun then
				c.Visible = false
			end
		end)
	end)
end

-- into the bag: a quick fade where it was held
local function finish(s: Show)
	shows[s.char] = nil
	if s.char.Parent and s.char:GetAttribute("STS_CatchShowActive") ~= nil then
		s.char:SetAttribute("STS_CatchShowActive", nil)
	end
	-- a joint no animation writes would keep the catch pose: give it back as we found it
	for j, base in s.base do
		local joint = j :: any
		if joint.Parent and s.wrote[j] == joint.Transform then
			joint.Transform = base
		end
	end
	local body = s.body
	local info = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, p in body:GetDescendants() do
		if p:IsA("BasePart") then
			TweenService:Create(p, info, { Transparency = 1 }):Play()
		end
	end
	TweenService:Create(body, info, { Transparency = 1 }):Play()
	task.delay(0.25, function()
		body:Destroy()
	end)
end

-- where this character's caught fish is while it is in the air (nil = none, or it has landed)
function CatchShow.flying(char: Model): Vector3?
	local s = shows[char]
	if s and os.clock() - s.t0 < s.fly then
		return s.at
	end
	return nil
end

-- from: where the fish leaves the water on this screen (the bobber). nil = the server's point.
-- dry: it was caught in the middle of a jump: `from` is in the air, it goes on from there and no water is thrown.
-- Returns the seconds this fish is in the air (0 = no show) and how heavy it lands (1 = a normal fish)
function CatchShow.play(who: Player, info: any, from: Vector3?, dry: boolean?): (number, number)
	local char = who.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hrp then
		return 0, 1
	end
	local old = shows[char]
	if old then
		old.body:Destroy()
		shows[char] = nil
	end
	local f = Catalog.fish(info.Name)
	local color = if f then f.Color else Color3.new(1, 1, 1)
	local body = FishLook.make(info.Name, color, info.Weight, FishLook.getAssetsFolder())
	-- the root only: a welded part that is anchored too (a glow part) stays behind when the body is moved
	body.Anchored = true
	body.Parent = fx
	if not from then
		from = if typeof(info.From) == "Vector3" then info.From else hrp.Position + hrp.CFrame.LookVector * 12 - Vector3.new(0, 3, 0)
	end
	local out = from :: Vector3
	body.CFrame = CFrame.new(if dry then out else out - Vector3.new(0, 1, 0))
	local rng = Random.new()
	local length = FishLook.length(info.Weight, info.Name)
	local order = Catalog.order(info.Rarity)
	if not dry then
		task.delay(LAG, function()
			WaterFx.leap(out)
			WaterFx.thrash(out) -- it is ripped out, it does not jump
			WaterFx.ripple(out)
		end)
	end
	local fly = Config.Catch.FlyTime * rng:NextNumber(0.88, 1.18)
	shows[char] = {
		char = char,
		body = body,
		rig = FishBody.new(body, order, math.clamp(math.sqrt(2 / math.max(length, 0.1)), 0.35, 1.2)),
		t0 = os.clock(),
		from = out,
		at = out,
		length = length,
		burst = true,
		order = order,
		fly = fly,
		height = Config.Catch.Height * rng:NextNumber(0.75, 1.3),
		give = math.clamp(0.24 + length * 0.08, 0.28, 0.62),
		look = Vector3.new(0, 0, -1),
		lastPose = os.clock(),
		seed = rng:NextNumber(0, 6),
		rng = rng,
		last = os.clock(),
		out = false,
		tugAt = 0,
		tugged = false,
		g = 0,
		pos = out,
		vel = Vector3.zero,
		rot = CFrame.identity,
		spin = Vector3.zero,
		shoulder = Vector3.new(-1.5, 0.6, 0) * (hrp.Size.Y / 2),
		upperLen = hrp.Size.Y * 0.4,
		foreLen = hrp.Size.Y * 0.5,
		base = {},
		wrote = {},
	}
	if Config.Catch.Sign then
		task.delay(fly, function()
			if char.Parent then
				sign(who, info)
			end
		end)
	end
	chat(who, info)
	if who == plr and Config.Catch.Card then
		-- the picture pops out when the fish lands in the hand; the bare line comes at once
		if Config.Catch.Pop then
			ready(info)
		end
		task.delay(if Config.Catch.Pop then fly else 0, card, info)
	end
	local heft = math.clamp(0.6 + length * 0.25, 0.8, 1.6)
	return fly, heft
end

-- a catch with a show of its own (a sea monster, Client/Monster): no fish flies into the hand. Returns what to
-- call when that show lands: the chat line, the sign and the picture on the screen come then
function CatchShow.later(who: Player, info: any): () -> ()
	if who == plr and Config.Catch.Card and Config.Catch.Pop then
		ready(info)
	end
	local shown = false
	return function()
		if shown then
			return
		end
		shown = true
		local char = who.Character
		if Config.Catch.Sign and char and char.Parent then
			sign(who, info)
		end
		chat(who, info)
		if who == plr and Config.Catch.Card then
			card(info)
		end
	end
end

-- 0 = arm down, 1 = fully up; ease up on landing, hold, ease down
local function lift(s: Show, t: number): number
	if not Config.Catch.HoldUp then
		return 0
	end
	local fly, hold = s.fly, Config.Catch.HoldTime
	-- late: the arm snaps up as the fish comes down and is there just before it (fast off the mark, soft at the top)
	local up = math.clamp((t - (fly - SNAP - EARLY)) / SNAP, 0, 1)
	local down = math.clamp((t - fly - hold) / DOWN_TIME, 0, 1)
	local e = 1 - (1 - up) ^ 3
	return e * (1 - down * down * (3 - 2 * down))
end

-- where the hand will take the fish, in the world (the body stands up straight for it)
local function catchPoint(s: Show, hrp: BasePart): Vector3
	return hrp.CFrame:PointToWorldSpace(s.shoulder + REACH * s.upperLen + BENT * s.foreLen)
end

-- it leaves the water, thrown at where the free hand will take it (and a little wrong, each time)
local function launch(s: Show, hrp: BasePart)
	local rng = s.rng
	local air = s.fly - LAG
	-- this body's arm: where the shoulder is, how long the two halves are
	local sh, el, wr = arm(s.char)
	local h = hand(s.char)
	if sh and sh.from then
		s.shoulder = hrp.CFrame:PointToObjectSpace(sh.from.CFrame:PointToWorldSpace(sh.c0.Position))
		if el and wr and h then
			s.upperLen = (el.c0.Position - sh.c1.Position).Magnitude
			s.foreLen = (wr.c0.Position - el.c1.Position).Magnitude + wr.c1.Position.Magnitude + h.Size.Y / 2 + 0.15
		elseif h then
			s.upperLen, s.foreLen = h.Size.Y / 2 + math.abs(sh.c1.Position.Y) + 0.15, 0 -- R6: one straight arm
		end
	end
	local target = catchPoint(s, hrp)
	local to = target - s.from
	local flat = Vector3.new(to.X, 0, to.Z)
	local fwd = if flat.Magnitude > 0.1 then flat.Unit else hrp.CFrame.LookVector
	local side = Vector3.new(-fwd.Z, 0, fwd.X)
	-- the yank is never clean: it goes for a spot beside you, too short or too far (less on a short pull)
	local sloppy = math.clamp(flat.Magnitude / 10, 0.3, 1)
	local miss = side * rng:NextNumber(2, 5.5) * (if rng:NextNumber() < 0.5 then -1 else 1) + fwd * rng:NextNumber(-2.5, 2)
	s.g = 8 * s.height / (air * air)
	s.vel = (to + miss * sloppy) / air + Vector3.new(0, s.g * air / 2, 0)
	s.pos = s.from
	s.tugAt = LAG + air * rng:NextNumber(0.3, 0.45)
	s.rot = CFrame.lookAt(Vector3.zero, fwd) * CFrame.Angles(1.4, 0, 0) -- nose up: the line has it by the mouth
	s.spin = Vector3.new(rng:NextNumber(9, 15), rng:NextNumber(-3, 3), rng:NextNumber(-5, 5))
	s.out = true
end

local function render()
	local clock = os.clock()
	for char, s in shows do
		local t = clock - s.t0
		local dt = math.clamp(clock - s.last, 1e-4, 0.1)
		s.last = clock
		local fly, hold = s.fly, Config.Catch.HoldTime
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
		-- held: lying across the raised hand, belly down, long axis sideways so it reads from any angle
		local held = CFrame.lookAt(hp + Vector3.new(0, s.length * 0.12, 0), hp + Vector3.new(0, s.length * 0.12, 0) + right)
		if t < LAG then
			continue -- the line comes tight on it, still under the water
		elseif t < fly then
			if not s.out then
				launch(s, hrp)
			end
			local left = fly - t
			local acc = Vector3.new(0, -s.g, 0) -- thrown: only gravity has it
			if t >= s.tugAt then
				if not s.tugged then
					-- the line comes tight: it jerks, and it spins another way
					s.tugged = true
					local r = s.rng
					s.spin = s.spin * -0.4 + Vector3.new(r:NextNumber(4, 9), r:NextNumber(-4, 4), r:NextNumber(-6, 6))
				end
				-- the line and the reaching hand: the one steady pull that puts it in the hand on time, wherever
				-- the hand is now
				-- (the hand is still down for most of the flight: the pull aims at where it WILL be, and at the
				-- hand itself as it comes up)
				local rem = math.max(left, 0.06)
				local aim = catchPoint(s, hrp):Lerp(hp, lift(s, t))
				acc = (aim - s.pos - s.vel * rem) * 2 / (rem * rem)
			end
			s.vel += acc * dt
			s.pos += s.vel * dt
			-- the hand closes the last of the way
			local grab = math.clamp(1 - (fly - t) / 0.12, 0, 1)
			local pos = s.pos:Lerp(hp, grab * grab)
			s.at = pos
			-- it tumbles on its own spin (the air slows it) and flaps; near the hand it comes round to lie on it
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
				-- its body thrashes, less as it comes to the hand (the whole fish then swings less)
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
			-- it lands with a slap: it kicks hard on the hand, then lies still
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

-- every frame in PreSimulation, on top of the animator (and of RodPose): the free arm goes from where the
-- animation has it to the catch, the short way (out and forward, never through the back). The catch is a fixed
-- pose in the root part's space, worked out from where the joints really are, so it is the same on every rig
local function pose()
	local clock = os.clock()
	for char, s in shows do
		local k = lift(s, clock - s.t0)
		local hrp = char:FindFirstChild("HumanoidRootPart")
		local sh, el, wr = arm(char)
		local chest = sh and sh.from
		if not (sh and chest and hrp and hrp:IsA("BasePart")) then
			continue
		end
		-- it lands: the arm gives under its weight and comes back up
		local landed = clock - s.t0 - s.fly
		local give = if landed > 0 then s.give * 1.87 * math.sin(landed * 13) * math.exp(-landed * 6) else 0
		-- the upper arm, in the chest
		local along = if el then el.c0.Position - sh.c1.Position else DOWN
		local now = (sh.c0 * animated(s, sh.j) * sh.c1:Inverse()).Rotation
		local want = chest.CFrame:VectorToObjectSpace(hrp.CFrame:VectorToWorldSpace(REACH))
		local upper = turn(now * along.Unit, want, k, give) * now
		if k > 0 then
			char:SetAttribute("STS_CatchShowActive", true)
			if char:GetAttribute("STS_SellTossActive") ~= true then
				write(s, sh.j, sh.c0:Inverse() * CFrame.new(sh.c0.Position) * upper * CFrame.new(-sh.c1.Position) * sh.c1)
			end
		elseif char:GetAttribute("STS_CatchShowActive") == true then
			char:SetAttribute("STS_CatchShowActive", nil)
		end
		-- the head: it watches the fish go up, come over and land (as far as a neck turns)
		local t = clock - s.t0
		local neck = limb(char:FindFirstChild("Head"), "Neck") or limb(char:FindFirstChild("Torso"), "Neck")
		local head = char:FindFirstChild("Head")
		if neck and neck.from and head and head:IsA("BasePart") then
			local to = hrp.CFrame:VectorToObjectSpace(s.at - head.Position)
			if to.Magnitude > 0.5 then
				local yaw = math.clamp(math.atan2(-to.X, -to.Z), -1.1, 1.1)
				local pitch = math.clamp(math.atan2(to.Y, math.sqrt(to.X * to.X + to.Z * to.Z)), -0.25, 0.95)
				local want = Vector3.new(-math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
				s.look = s.look:Lerp(want, 1 - math.exp(-14 * math.clamp(clock - s.lastPose, 0, 0.1)))
			end
			local on = math.clamp((t - LAG) / 0.15, 0, 1) * (1 - math.clamp((t - s.fly - Config.Catch.HoldTime) / DOWN_TIME, 0, 1))
			if on > 0 and s.look.Magnitude > 0.1 then
				local dir = neck.from.CFrame:VectorToObjectSpace(hrp.CFrame:VectorToWorldSpace(s.look.Unit))
				local turned = CFrame.lookAt(Vector3.zero, dir, Vector3.yAxis).Rotation
				local target = neck.c0:Inverse() * CFrame.new(neck.c0.Position) * turned * CFrame.new(-neck.c1.Position) * neck.c1
				write(s, neck.j, animated(s, neck.j).Rotation:Lerp(target, on * LOOK)) -- (on its neck: see Client/RodPose)
			end
		end
		s.lastPose = clock
		-- the forearm, in the upper arm
		if el and wr and k > 0 and char:GetAttribute("STS_SellTossActive") ~= true then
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

function CatchShow.start(folder: Folder)
	fx = folder
	RunService.RenderStepped:Connect(render)
	RunService.PreSimulation:Connect(pose)
end

function CatchShow.advect(deltaHorizCF: CFrame)
	for _, s in pairs(shows) do
		if s.from then
			s.from = deltaHorizCF:PointToWorldSpace(s.from)
		end
		if s.at then
			s.at = deltaHorizCF:PointToWorldSpace(s.at)
		end
		if s.pos then
			s.pos = deltaHorizCF:PointToWorldSpace(s.pos)
		end
		if s.vel then
			s.vel = deltaHorizCF:VectorToWorldSpace(s.vel)
		end
	end
end

return CatchShow
