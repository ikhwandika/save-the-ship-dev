--!strict
-- how the fishing UI moves. One small runner drives the springs and the timed moves; the windows, keys and
-- tiles ask it for named moves.
--   a window unfolds from its own middle line and closes on itself
--   the merchant's answers come in one after the other
--   a catch pops out and goes into its tab, numbers roll like a slot machine
-- Rules: a window never changes size (every word in it would be drawn again each frame: a pane of glass grows
-- behind it and its pieces come up as the glass reaches them). A key may grow a few percent under the pointer.
-- Nothing runs while nothing moves (the runner stops itself).

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent:WaitForChild("FishingConfig"))

local MOVE = Config.UI.Motion

local function isReducedMotion(): boolean
	local ok, val = pcall(function()
		return (GuiService :: any).ReducedMotionEnabled == true
	end)
	return ok and val == true
end

local Motion = {}

local function weak(): any
	return setmetatable({}, { __mode = "k" })
end

-- ---------- the runner ----------
type Spring = { x: number, v: number, goal: number, k: number, d: number, set: (number) -> (), done: (() -> ())? }
local springs: { [any]: Spring } = {}
local conn: RBXScriptConnection? = nil

local function idle(_dt: number): boolean
	return false
end
local foldStep, talkStep, rippleStep, prizeStep, rollStep, flyStep, sprayStep = idle, idle, idle, idle, idle, idle, idle -- the timed moves, set further down

local function step(dt: number)
	dt = math.min(dt, 1 / 30)
	local any = false
	for key, s in springs do
		local a = -s.k * (s.x - s.goal) - s.d * s.v
		s.v += a * dt
		s.x += s.v * dt
		if math.abs(s.x - s.goal) < 0.0005 and math.abs(s.v) < 0.005 then
			s.x = s.goal
			s.set(s.x)
			springs[key] = nil
			if s.done then
				s.done()
			end
		else
			s.set(s.x)
			any = true
		end
	end
	local timed = dt * math.max(MOVE.Speed, 0.01)
	if foldStep(timed) then
		any = true
	end
	if talkStep(timed) then
		any = true
	end
	if rippleStep(timed) then
		any = true
	end
	if prizeStep(timed) then
		any = true
	end
	if rollStep(timed) then
		any = true
	end
	if flyStep(timed) then
		any = true
	end
	if sprayStep(timed) then
		any = true
	end
	if not any and next(springs) == nil and conn then
		conn:Disconnect()
		conn = nil
	end
end

local function run()
	if not conn then
		conn = RunService.RenderStepped:Connect(step)
	end
end

-- drive one number toward goal with a spring. key = who owns it (a new call for the same key takes over, keeping speed)
-- k = stiffness, d = damping (2 * sqrt(k) = no bounce; less = a little bounce)
function Motion.spring(key: any, from: number, goal: number, set: (number) -> (), k: number?, d: number?, done: (() -> ())?)
	local old = springs[key]
	local kk = k or 260
	local dd = d or 2 * math.sqrt(kk) * 0.72
	if isReducedMotion() then
		-- Critical damping eliminates spring bounce/overshoot for ReducedMotionEnabled users
		dd = math.max(dd, 2 * math.sqrt(kk))
	end
	springs[key] = { x = if old then old.x else from, v = if old then old.v else 0, goal = goal, k = kk, d = dd, set = set, done = done }
	run()
end

function Motion.kick(key: any, v: number)
	local s = springs[key]
	if s then
		s.v += if isReducedMotion() then v * 0.25 else v
	end
end

local function part(x: number, a: number, b: number): number
	return math.clamp((x - a) / (b - a), 0, 1)
end

local function ease(x: number, power: number): number
	return 1 - (1 - x) ^ power
end

-- lands a little past its place, then settles
local BACK = 0.9
local LANDS = 1 - BACK / (BACK + 1) -- where it first reaches its place
local function back(x: number): number
	if isReducedMotion() then
		return ease(x, 3)
	end
	return 1 + (BACK + 1) * (x - 1) ^ 3 + BACK * (x - 1) ^ 2
end

-- ---------- ink: a piece and everything in it, faded as one ----------
-- each see-through value is kept as it was authored and scaled from there, so a restyled piece comes back as its
-- maker left it
type Ink = { o: any, p: string, rest: number }

local claimed: { [Instance]: boolean } = weak() -- a picture another move is fading right now

local function inkOf(o: Instance, into: { Ink })
	if o.Name == "Shade" then
		return -- a key's light: its own tweens run it
	end
	local g: any = o
	if o:IsA("GuiObject") then
		if g.BackgroundTransparency < 1 then
			table.insert(into, { o = o, p = "BackgroundTransparency", rest = g.BackgroundTransparency })
		end
		if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
			if g.TextTransparency < 1 then
				table.insert(into, { o = o, p = "TextTransparency", rest = g.TextTransparency })
			end
		elseif o:IsA("ImageLabel") or o:IsA("ImageButton") then
			if g.ImageTransparency < 1 then
				table.insert(into, { o = o, p = "ImageTransparency", rest = g.ImageTransparency })
			end
		end
	elseif o:IsA("UIStroke") and g.Transparency < 1 then
		table.insert(into, { o = o, p = "Transparency", rest = g.Transparency })
	end
end

-- deep = with everything inside; not deep = the piece and its own outlines only
local function inksOf(root: Instance, deep: boolean): { Ink }
	local inks: { Ink } = {}
	inkOf(root, inks)
	for _, d in if deep then root:GetDescendants() else root:GetChildren() do
		if deep or d:IsA("UIStroke") then
			inkOf(d, inks)
		end
	end
	return inks
end

-- a = 0 clear ... 1 as authored
local function wash(inks: { Ink }, a: number)
	for _, ink in inks do
		if not claimed[ink.o] then
			ink.o[ink.p] = 1 - (1 - ink.rest) * a
		end
	end
end

-- ---------- the backdrop ----------
local blur: BlurEffect? = nil

-- the game goes dark and soft behind an open window (Config.UI). The blur is made here, on this client only
local function backdrop(dim: GuiObject, on: boolean)
	local info = TweenInfo.new(if on then 0.25 else 0.14)
	if on then
		dim.Visible = true
	end
	local fade = TweenService:Create(dim, info, { BackgroundTransparency = if on then 1 - Config.UI.Dim else 1 })
	fade:Play()
	if not on then
		fade.Completed:Once(function(playbackState)
			if playbackState == Enum.PlaybackState.Completed and dim.BackgroundTransparency >= 0.99 then
				dim.Visible = false
			end
		end)
	end
	if Config.UI.Blur <= 0 then
		return
	end
	local b = blur
	if not b then
		b = Instance.new("BlurEffect")
		b.Name = "FishingBlur"
		b.Size = 0
		b.Parent = Lighting
		blur = b
	end
	b.Enabled = true
	local soft = TweenService:Create(b, info, { Size = if on then Config.UI.Blur else 0 })
	soft:Play()
	if not on then
		soft.Completed:Once(function(playbackState)
			if playbackState == Enum.PlaybackState.Completed and b.Size <= 0.01 then
				b.Enabled = false -- a blur of nothing still costs a pass
			end
		end)
	end
end

-- a key blinks once
function Motion.flash(key: Instance?)
	local shade = key and key:FindFirstChild("Shade")
	if shade and shade:IsA("Frame") then
		shade.BackgroundColor3 = Color3.new(1, 1, 1)
		shade.BackgroundTransparency = 0.7
		TweenService:Create(shade, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
	end
end

-- ---------- what grows under the pointer ----------
type Grown = { home: UDim2, at: number }
type Lift = { home: UDim2, size: UDim2, at: number, goal: number }
local grown: { [GuiObject]: Grown } = weak()
local lifts: { [GuiObject]: Lift } = weak()

-- a piece grows a little under the pointer and gives under the finger. to = 1 at rest
local function grow(o: GuiObject, to: number)
	local g = grown[o]
	if not g then
		g = { home = o.Size, at = 1 }
		grown[o] = g
	end
	Motion.spring(g, g.at, to, function(k)
		g.at = k
		o.Size = UDim2.fromScale(g.home.X.Scale * k, g.home.Y.Scale * k)
	end, 520, 2 * math.sqrt(520) * 0.55)
end

-- a window went away under the pointer: nothing in it stays grown, lit or lifted for the next time
local function unhover(root: Instance)
	for o, g in grown do
		if o:IsDescendantOf(root) then
			springs[g] = nil
			g.at = 1
			o.Size = g.home
			local shade = o:FindFirstChild("Shade")
			if shade and shade:IsA("Frame") then
				shade.BackgroundTransparency = 1
			end
		end
	end
	for pic, l in lifts do
		if pic:IsDescendantOf(root) then
			springs[pic] = nil
			l.at, l.goal = 0, 0
			pic.Position, pic.Size = l.home, l.size
		end
	end
end

-- ---------- a window opens and shuts ----------
-- u runs 0 (shut: nothing on the window's middle line) to 1 (open). The glass grows out of the middle line, a
-- little past the window's height, and comes back; each piece comes up once the glass covers it (the middle
-- first, then outward), so no piece ever shows outside the glass. Shutting is the same move read backwards: the
-- window closes on itself. A window shut half way through its opening turns round where it is.
type Group = { root: GuiObject, reach: number, a: number, inks: { Ink }, moves: boolean }
type Fold = {
	win: GuiObject,
	pane: GuiObject,
	cross: GuiObject?,
	u: number,
	dir: number,
	groups: { Group },
	lists: { ScrollingFrame },
	seen: { [Instance]: boolean },
	glass: { Ink },
	edges: { Ink },
	measured: boolean,
}

local BAND = 0.16 -- how long a piece takes to come up once the glass covers it, in half windows of glass
local SIDE = 0.08 -- how much later a piece at the window's side comes than one in the middle

local folding: Fold? = nil

-- how far the glass must have grown before this piece is all on it: 0 = at the window's middle line, 1 = its edge
local function reachOf(g: GuiObject, win: GuiObject): number
	local wp, ws = win.AbsolutePosition, win.AbsoluteSize
	local p, s = g.AbsolutePosition, g.AbsoluteSize
	local cy, half = wp.Y + ws.Y / 2, math.max(ws.Y / 2, 1)
	local far = math.max(math.abs(p.Y - cy), math.abs(p.Y + s.Y - cy)) / half
	local side = math.abs(p.X + s.X / 2 - (wp.X + ws.X / 2)) / math.max(ws.X / 2, 1)
	return math.min(far, 1) + SIDE * math.min(side, 1)
end

local function group(st: Fold, root: GuiObject, deep: boolean, moves: boolean)
	st.seen[root] = true
	local inks = inksOf(root, deep)
	if #inks > 0 then
		table.insert(st.groups, { root = root, reach = reachOf(root, st.win), a = -1, inks = inks, moves = moves })
	end
end

-- a piece is one group, unless it is tall: then it and each thing in it come up by themselves, or a tall rod card
-- would stand outside the glass. A list's tiles are found as they come on show (they are made over a few frames).
-- moves = its place can change while the window opens (a tile the grid has not placed yet, the ring)
local function split(st: Fold, piece: GuiObject, moves: boolean)
	if string.sub(piece.Name, -8) == "Template" then
		return -- the hidden pieces tiles are cloned from stay as authored
	end
	if piece:IsA("ScrollingFrame") then
		table.insert(st.lists, piece)
		group(st, piece, false, false)
		return
	end
	local inside = false
	if piece.AbsoluteSize.Y > 0.3 * st.win.AbsoluteSize.Y then
		for _, c in piece:GetChildren() do
			if c:IsA("GuiObject") then
				inside = true
				break
			end
		end
	end
	if not inside then
		group(st, piece, true, moves)
		return
	end
	group(st, piece, false, moves)
	for _, c in piece:GetChildren() do
		if c:IsA("GuiObject") then
			split(st, c, moves or piece.ClipsDescendants)
		end
	end
end

local function pose(st: Fold)
	local win, stage = st.win, st.pane.Parent
	if not stage or not stage:IsA("GuiObject") then
		return
	end
	local sp, ss = stage.AbsolutePosition, stage.AbsoluteSize
	local wp, ws = win.AbsolutePosition, win.AbsoluteSize
	if ss.X < 1 or ss.Y < 1 then
		return
	end
	-- tiles that came on show since the last frame
	for _, list in st.lists do
		local lp, ls = list.AbsolutePosition, list.AbsoluteSize
		for _, c in list:GetChildren() do
			if c:IsA("GuiObject") and c.Visible and not st.seen[c] then
				local p, s = c.AbsolutePosition, c.AbsoluteSize
				if p.Y < lp.Y + ls.Y and p.Y + s.Y > lp.Y and p.X < lp.X + ls.X and p.X + s.X > lp.X then
					split(st, c, true)
				end
			end
		end
	end

	local u = st.u
	local tall = back(u) -- the glass goes a little past the window's height, then comes back
	st.pane.Position = UDim2.fromScale((wp.X + ws.X / 2 - sp.X) / ss.X, (wp.Y + ws.Y / 2 - sp.Y) / ss.Y)
	st.pane.Size = UDim2.fromScale(ws.X / ss.X, ws.Y * tall / ss.Y)
	wash(st.edges, part(u, LANDS, 1)) -- the window's own edge comes up once the glass has its height

	-- how much the glass covers; once it is whole, the pieces at its edges get their time to come up too
	local covered = math.min(tall, 1) + (BAND + SIDE) * part(u, LANDS, LANDS + 0.3)
	for _, g in st.groups do
		if g.moves or not st.measured then
			g.reach = reachOf(g.root, win)
		end
		local a = math.clamp((covered - g.reach) / BAND, 0, 1)
		if a ~= g.a then
			g.a = a
			wash(g.inks, a)
		end
	end
	st.measured = true
end

local function foldOf(win: GuiObject): Fold?
	local stage = win.Parent and win.Parent:FindFirstChild("Fold")
	local pane = stage and stage:FindFirstChild("Glass")
	if not (pane and pane:IsA("GuiObject")) then
		return nil
	end
	local close = win:FindFirstChild("Close")
	local cross = close and close:FindFirstChild("Label")
	local st: Fold = {
		win = win,
		pane = pane,
		cross = if cross and cross:IsA("GuiObject") then cross else nil,
		u = 0,
		dir = 1,
		groups = {},
		lists = {},
		seen = {},
		glass = {},
		edges = {},
		measured = false,
	}
	for _, ink in inksOf(win, false) do
		table.insert(if ink.o == win then st.glass else st.edges, ink)
	end
	for _, c in win:GetChildren() do
		if c:IsA("GuiObject") then
			split(st, c, false)
		end
	end
	-- the pane stands in for the window's own glass while it moves
	pane.BackgroundColor3, pane.BackgroundTransparency = win.BackgroundColor3, win.BackgroundTransparency
	wash(st.glass, 0)
	wash(st.edges, 0)
	pane.Visible = true
	return st
end

-- the move is over (or cut short): everything is as authored again
local function settle(st: Fold)
	folding = nil
	for _, g in st.groups do
		wash(g.inks, 1)
	end
	wash(st.glass, 1)
	wash(st.edges, 1)
	st.pane.Visible = false
	if st.dir < 0 then
		st.win.Visible = false
		unhover(st.win)
		if st.cross then
			springs[st.cross] = nil
			st.cross.Rotation = 0
		end
	end
end

foldStep = function(dt: number): boolean
	local st = folding
	if not st then
		return false
	end
	st.u = math.clamp(st.u + st.dir * dt / (if st.dir > 0 then MOVE.Open else MOVE.Close), 0, 1)
	if (st.dir > 0 and st.u >= 1) or (st.dir < 0 and st.u <= 0) then
		settle(st)
		return false
	end
	pose(st)
	return true
end

local home: { [GuiObject]: UDim2 } = weak()

function Motion.open(win: GuiObject, dim: GuiObject?)
	if dim then
		backdrop(dim, true)
	end
	local st = folding
	if st and st.win ~= win then
		settle(st)
		st = nil
	end
	win.Visible = true
	if not st then
		st = if MOVE.Fold then foldOf(win) else nil
		if not st then
			-- the fold is off (or the kit has no Fold piece): the window comes up from a little below its place
			home[win] = home[win] or win.Position
			local p = home[win]
			Motion.spring(win, 1, 0, function(a)
				win.Position = UDim2.new(p.X.Scale, 0, p.Y.Scale + 0.045 * a, 0)
			end, 300, 2 * math.sqrt(300) * 0.62)
			return
		end
		folding = st
	end
	st.dir = 1
	pose(st)
	run()
end

function Motion.close(win: GuiObject, dim: GuiObject?)
	if dim then
		backdrop(dim, false)
	end
	local st = folding
	if st and st.win ~= win then
		settle(st)
		st = nil
	end
	if not st then
		st = if MOVE.Fold and win.Visible then foldOf(win) else nil
		if not st then
			local p = home[win] or win.Position
			Motion.spring(win, 0, 1, function(a)
				win.Position = UDim2.new(p.X.Scale, 0, p.Y.Scale + 0.03 * a, 0)
			end, 900, 2 * math.sqrt(900), function()
				win.Visible = false
				win.Position = p
				unhover(win)
			end)
			return
		end
		st.u = 1
		folding = st
	end
	st.dir = -1
	pose(st)
	run()
end

-- gone at once: another window takes its place
function Motion.shut(win: GuiObject)
	local st = folding
	if st and st.win == win then
		st.dir = -1
		settle(st)
	end
	win.Visible = false
	unhover(win)
end

-- ---------- the merchant's answers ----------
-- his name, then each answer: in from the left one after the other. Going away, the answer you gave stays a
-- moment longer than the rest
type Piece = { o: GuiObject, inks: { Ink }, home: UDim2, a: number, from: number, popped: boolean? }
type Talk = { bar: GuiObject, pieces: { Piece }, t: number, dir: number, picked: string }

local STAGGER, COME, GO, STAY = 0.05, 0.22, 0.1, 0.14 -- seconds

local talks: { [GuiObject]: Talk } = weak()
Motion.popped = nil :: ((GuiObject) -> ())? -- an answer to the merchant pops in
local talking: Talk? = nil

local function calm(row: Instance)
	local edge = row:FindFirstChild("Edge")
	local color = edge and edge:GetAttribute("Off")
	if edge and edge:IsA("UIStroke") and typeof(color) == "Color3" then
		edge.Color = color
	end
end

local function talkPose(tk: Talk)
	for i, p in tk.pieces do
		local a, slide = 0, 0
		if tk.dir > 0 then
			local x = part(tk.t, (i - 1) * STAGGER, (i - 1) * STAGGER + COME)
			a, slide = ease(x, 3), 1 - back(x)
			-- each answer button clicks as it pops in (Motion.popped, set by BagUI)
			if x > 0 and not p.popped then
				p.popped = true
				if p.o:IsA("GuiButton") and Motion.popped then
					Motion.popped(p.o)
				end
			end
		else
			local late = if p.o.Name == tk.picked then STAY else 0
			a = p.from * (1 - part(tk.t, late, late + GO))
		end
		if a ~= p.a or slide ~= 0 then
			p.a = a
			wash(p.inks, a)
			p.o.Position = UDim2.fromScale(p.home.X.Scale - 0.05 * slide, p.home.Y.Scale)
		end
	end
end

talkStep = function(dt: number): boolean
	local tk = talking
	if not tk then
		return false
	end
	tk.t += dt
	talkPose(tk)
	local over = if tk.dir > 0 then (#tk.pieces - 1) * STAGGER + COME else STAY + GO
	if tk.t < over then
		return true
	end
	talking = nil
	if tk.dir < 0 then
		tk.bar.Visible = false
		for _, p in tk.pieces do -- as authored again, for the next time
			wash(p.inks, 1)
			p.o.Position = p.home
			p.a = 0
			calm(p.o)
		end
	end
	return false
end

-- picked = the answer given (1, 2, 3), when the answers go away because of one
function Motion.talk(bar: GuiObject, on: boolean, picked: number?)
	local tk = talks[bar]
	if not tk then
		if not on then
			bar.Visible = false
			return
		end
		tk = { bar = bar, pieces = {}, t = 0, dir = 1, picked = "" }
		for _, c in bar:GetChildren() do
			if c:IsA("GuiObject") then
				table.insert(tk.pieces, { o = c, inks = inksOf(c, true), home = c.Position, a = 0, from = 0 })
			end
		end
		table.sort(tk.pieces, function(a, b)
			return a.home.Y.Scale < b.home.Y.Scale
		end)
		talks[bar] = tk
	end
	if on then
		tk.dir, tk.t = 1, 0
		for _, p in tk.pieces do
			p.a = -1
			p.popped = false
			calm(p.o)
		end
		bar.Visible = true
	elseif not bar.Visible then
		return
	else
		tk.dir, tk.t, tk.picked = -1, 0, if picked then "Answer" .. picked else ""
		for _, p in tk.pieces do
			p.from = math.max(p.a, 0)
		end
		Motion.flash(bar:FindFirstChild(tk.picked))
	end
	talking = tk
	talkPose(tk)
	run()
end

-- an answer wears its own colour on its edge while the pointer (or a controller) is on it
function Motion.row(b: GuiButton)
	local edge = b:FindFirstChild("Edge")
	local color = edge and edge:GetAttribute("On")
	if not edge or not edge:IsA("UIStroke") or typeof(color) ~= "Color3" then
		return
	end
	local function lit()
		edge.Color = color
	end
	local function off()
		calm(b)
	end
	b.MouseEnter:Connect(lit)
	b.MouseLeave:Connect(off)
	b.SelectionGained:Connect(lit)
	b.SelectionLost:Connect(off)
end

-- ---------- keys ----------
local thick: { [UIStroke]: number } = weak()

-- [Equip] <-> [ Equip ]: a key's brackets step apart under the pointer
local function brackets(l: Instance?, apart: boolean)
	if not MOVE.Brackets or not l or not l:IsA("TextLabel") or l.RichText then
		return
	end
	local inside = string.match(l.Text, if apart then "^%[([^ ].*[^ ])%]$" else "^%[ (.+) %]$")
	if inside then
		l.Text = if apart then "[ " .. inside .. " ]" else "[" .. inside .. "]"
	end
end

local wired: { [GuiButton]: boolean } = weak()

local function jump(edge: Instance?)
	if edge and edge:IsA("UIStroke") then
		local t = thick[edge] or edge.Thickness
		thick[edge] = t
		edge.Thickness = t * 2.4
		TweenService:Create(edge, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Thickness = t }):Play()
	end
end

-- a key lights up and grows a little under the pointer, darkens and gives under the finger; a press makes its
-- edge jump
function Motion.key(b: GuiButton)
	local shade = b:FindFirstChild("Shade")
	if wired[b] or not shade or not shade:IsA("Frame") then
		return
	end
	wired[b] = true
	local words, edge = b:FindFirstChild("Label"), b:FindFirstChild("Edge")
	local over = false
	local function to(t: number, time: number)
		TweenService:Create(shade, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = t }):Play()
	end
	b.MouseEnter:Connect(function()
		over = true
		shade.BackgroundColor3 = Color3.new(1, 1, 1)
		to(0.9, 0.12)
		brackets(words, true)
		grow(b, MOVE.Grow)
	end)
	b.MouseLeave:Connect(function()
		over = false
		to(1, 0.18)
		brackets(words, false)
		grow(b, 1)
	end)
	b.MouseButton1Down:Connect(function()
		shade.BackgroundColor3 = Color3.new(0, 0, 0)
		to(0.78, 0.05)
		grow(b, 2 - MOVE.Grow)
	end)
	b.MouseButton1Up:Connect(function()
		to(1, 0.2)
		grow(b, if over then MOVE.Grow else 1)
	end)
	b.Activated:Connect(function()
		jump(edge)
	end)
end

-- a tab at the top of the screen: it grows more than a key and pushes its neighbours aside, and its edge and
-- its light take the colour of its word
local edgeColor: { [UIStroke]: Color3 } = weak()
local hot: { [GuiObject]: boolean } = weak() -- the tabs under the pointer
function Motion.tab(b: GuiButton)
	local shade, words, edge = b:FindFirstChild("Shade"), b:FindFirstChild("Label"), b:FindFirstChildOfClass("UIStroke")
	if wired[b] or not shade or not shade:IsA("Frame") or not words or not words:IsA("TextLabel") then
		return
	end
	wired[b] = true
	local over = false
	local function light(t: number, time: number)
		TweenService:Create(shade, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = t }):Play()
	end
	local function rim(on: boolean)
		if edge then
			local rest = edgeColor[edge] or edge.Color
			edgeColor[edge] = rest
			TweenService:Create(edge, TweenInfo.new(if on then 0.1 else 0.2), { Color = if on then words.TextColor3 else rest }):Play()
		end
	end
	b.MouseEnter:Connect(function()
		over = true
		hot[b] = true
		shade.BackgroundColor3 = words.TextColor3
		light(0.8, 0.12)
		rim(true)
		grow(b, MOVE.TabGrow)
	end)
	b.MouseLeave:Connect(function()
		over = false
		hot[b] = nil
		light(1, 0.2)
		rim(false)
		grow(b, 1)
	end)
	b.MouseButton1Down:Connect(function()
		light(0.62, 0.05)
		grow(b, 1 - (MOVE.TabGrow - 1) * 0.5)
	end)
	b.MouseButton1Up:Connect(function()
		light(if over then 0.8 else 1, 0.2)
		grow(b, if over then MOVE.TabGrow else 1)
	end)
	b.Activated:Connect(function()
		jump(edge)
	end)
end

function Motion.keys(root: Instance)
	for _, d in root:GetDescendants() do
		if d:IsA("GuiButton") and d:FindFirstChild("Shade") then
			Motion.key(d)
		end
	end
end

-- a window's X tilts a little to the right under the pointer
local TILT = 5 -- degrees
function Motion.cross(b: GuiButton)
	local x = b:FindFirstChild("Label")
	if not x or not x:IsA("GuiObject") then
		return
	end
	local function turn(to: number)
		Motion.spring(x, x.Rotation, to, function(r)
			x.Rotation = r
		end, 380, 2 * math.sqrt(380) * 0.5)
	end
	b.MouseEnter:Connect(function()
		turn(TILT)
	end)
	b.MouseLeave:Connect(function()
		turn(0)
	end)
end

-- ---------- tiles ----------
-- 1 = up and a little bigger under the pointer, 0 = at rest, under 0 = pushed down by the finger
local function lift(pic: GuiObject, goal: number, kick: number?)
	local l = lifts[pic]
	if not l then
		return
	end
	l.goal = goal
	Motion.spring(pic, l.at, goal, function(a)
		l.at = a
		local k = 1 + 0.07 * a
		pic.Position = UDim2.fromScale(l.home.X.Scale, l.home.Y.Scale - 0.04 * a)
		pic.Size = UDim2.fromScale(l.size.X.Scale * k, l.size.Y.Scale * k)
	end, 420, 2 * math.sqrt(420) * 0.5)
	if kick then
		Motion.kick(pic, kick)
	end
end

-- a fish tile: its fish comes up and grows a little under the pointer and goes down under the finger
function Motion.tile(card: GuiObject)
	local hit, pic, shade = card:FindFirstChild("Hit"), card:FindFirstChild("Fish"), card:FindFirstChild("Shade")
	if not MOVE.Lift or not hit or not hit:IsA("GuiButton") or not pic or not pic:IsA("GuiObject") then
		return
	end
	lifts[pic] = { home = pic.Position, size = pic.Size, at = 0, goal = 0 }
	local function light(t: number)
		if shade and shade:IsA("Frame") then
			TweenService:Create(shade, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = t }):Play()
		end
	end
	hit.MouseEnter:Connect(function()
		lift(pic, 1)
		light(0.93)
	end)
	hit.MouseLeave:Connect(function()
		lift(pic, 0)
		light(1)
	end)
	hit.MouseButton1Down:Connect(function()
		lift(pic, -0.6)
	end)
	hit.MouseButton1Up:Connect(function()
		lift(pic, 1)
	end)
end

-- the picked tile's fish gives a small jump
function Motion.hop(card: Instance?)
	local pic = card and card:FindFirstChild("Fish")
	if pic and pic:IsA("GuiObject") and lifts[pic] then
		lift(pic, lifts[pic].goal, 24)
	end
end

-- a small picture lands big and settles (the star of a new favourite)
local sizes: { [GuiObject]: UDim2 } = weak()
function Motion.pop(o: GuiObject)
	local s = sizes[o] or o.Size
	sizes[o] = s
	springs[o] = nil
	Motion.spring(o, 1.9, 1, function(a)
		o.Size = UDim2.fromScale(s.X.Scale * a, s.Y.Scale * a)
		o.Rotation = (a - 1) * -70
	end, 420, 2 * math.sqrt(420) * 0.45)
end

-- after a sort or a filter the tiles on show come back in a wave from the top left. count = how many tiles are
-- on show at most (the list is at its top)
type Ripple = { groups: { Group }, t: number }
local RIPPLE = 0.3 -- seconds
local rippling: Ripple? = nil

local function still(r: Ripple)
	rippling = nil
	for _, g in r.groups do
		wash(g.inks, 1)
	end
end

rippleStep = function(dt: number): boolean
	local r = rippling
	if not r then
		return false
	end
	r.t += dt
	if r.t >= RIPPLE or folding then
		still(r)
		return false
	end
	local grown = r.t / RIPPLE * 1.6
	for _, g in r.groups do
		local a = 0.12 + 0.88 * math.clamp((grown - g.reach) / 0.6, 0, 1)
		if a ~= g.a then
			g.a = a
			wash(g.inks, a)
		end
	end
	return true
end

function Motion.ripple(list: Instance?, count: number)
	if not MOVE.Ripple or folding or not list then
		return
	end
	if rippling then
		still(rippling)
	end
	local grid = list:FindFirstChildOfClass("UIGridLayout")
	local cols = math.max(if grid then grid.AbsoluteCellCount.X else 1, 1)
	local tiles: { GuiObject } = {}
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") and c.Visible then
			table.insert(tiles, c)
		end
	end
	table.sort(tiles, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	local n = math.min(#tiles, count)
	local span = math.max(math.ceil(n / cols) + cols - 2, 1)
	local r: Ripple = { groups = {}, t = 0 }
	for i = 1, n do
		local row, col = (i - 1) // cols, (i - 1) % cols
		local inks = inksOf(tiles[i], true)
		wash(inks, 0.12)
		table.insert(r.groups, { root = tiles[i], reach = (row + col) / span, a = 0.12, inks = inks, moves = false })
	end
	rippling = r
	run()
end

-- ---------- the gliding ring ----------
-- one outline that slides (with a small overshoot) to whatever is picked, instead of each tile switching on and off.
-- ring and target need not share a parent: the target's place on screen is turned into the ring parent's Scale
function Motion.glide(ring: GuiObject, target: GuiObject, snap: boolean?)
	local parent = ring.Parent
	if not parent or not parent:IsA("GuiObject") then
		return
	end
	local ps, pp = parent.AbsoluteSize, parent.AbsolutePosition
	if ps.X < 1 or ps.Y < 1 then
		return
	end
	local ts, tp = target.AbsoluteSize, target.AbsolutePosition
	local gx, gy = (tp.X + ts.X / 2 - pp.X) / ps.X, (tp.Y + ts.Y / 2 - pp.Y) / ps.Y
	local gw, gh = ts.X / ps.X, ts.Y / ps.Y
	local was = ring.Visible
	ring.Visible = true
	if snap or not was then
		springs[ring] = nil
		ring.Position, ring.Size = UDim2.fromScale(gx, gy), UDim2.fromScale(gw, gh)
		return
	end
	local x0, y0 = ring.Position.X.Scale, ring.Position.Y.Scale
	local w0, h0 = ring.Size.X.Scale, ring.Size.Y.Scale
	springs[ring] = nil
	Motion.spring(ring, 0, 1, function(a)
		ring.Position = UDim2.fromScale(x0 + (gx - x0) * a, y0 + (gy - y0) * a)
		ring.Size = UDim2.fromScale(w0 + (gw - w0) * a, h0 + (gh - h0) * a)
	end, 420, 2 * math.sqrt(420) * 0.68)
end

-- ---------- pictures ----------
-- the picked fish slides in from the side and settles, each time the pick changes. In a window that is still
-- opening it waits for the glass to reach it
local swims: { [GuiObject]: number } = weak()
function Motion.swimIn(pic: GuiObject)
	home[pic] = home[pic] or pic.Position
	local p = home[pic]
	local mine = (swims[pic] or 0) + 1
	swims[pic] = mine
	local wait = 0
	local st = folding
	if st and st.dir > 0 and pic:IsDescendantOf(st.win) then
		wait = math.max(0.6 - st.u, 0) * MOVE.Open / math.max(MOVE.Speed, 0.01)
	end
	claimed[pic] = true
	if pic:IsA("ImageLabel") then
		pic.ImageTransparency = 1
	end
	local function go()
		if swims[pic] ~= mine then
			return
		end
		springs[pic] = nil
		Motion.spring(pic, 1, 0, function(a)
			pic.Position = UDim2.fromScale(p.X.Scale + 0.08 * a, p.Y.Scale)
			if pic:IsA("ImageLabel") then
				pic.ImageTransparency = math.clamp(a * 1.4, 0, 1)
			end
		end, 260, 2 * math.sqrt(260) * 0.8, function()
			claimed[pic] = nil
		end)
	end
	if wait > 0 then
		task.delay(wait, go)
	else
		go()
	end
end

-- where something that flies into a piece lands: on the words of a label (they may sit at one end of its box), or the middle of a piece
local function landing(into: GuiObject): Vector2
	local p, s = into.AbsolutePosition, into.AbsoluteSize
	if into:IsA("TextLabel") then
		local w = math.min(into.TextBounds.X, s.X)
		if into.TextXAlignment == Enum.TextXAlignment.Right then
			return Vector2.new(p.X + s.X - w / 2, p.Y + s.Y / 2)
		elseif into.TextXAlignment == Enum.TextXAlignment.Left then
			return Vector2.new(p.X + w / 2, p.Y + s.Y / 2)
		end
	end
	return p + s / 2
end

-- ---------- a catch pops out ----------
-- the fish's picture jumps out over a turning shine, the words come up under it, it stays, then the picture
-- draws back and shoots into a piece (the Fish tab) and the rest goes out. Only pictures change size here: the
-- words move and fade
type Prize = {
	card: GuiObject,
	fish: GuiObject?,
	rays: GuiObject?,
	glow: GuiObject?,
	flare: GuiObject?,
	size: { [GuiObject]: UDim2 },
	place: { [GuiObject]: UDim2 },
	pics: { Ink },
	words: { GuiObject },
	inks: { Ink },
	t: number,
	stay: number,
	power: number,
	into: GuiObject?,
	landed: (() -> ())?,
}

local POP_IN, POP_OUT = 0.42, 0.42 -- seconds
local LEAP = 2.2 -- how far past its size the fish jumps (0 = not at all)

local prizes: { [GuiObject]: Prize } = weak()
local prize: Prize? = nil

local function leap(x: number): number
	return 1 + (LEAP + 1) * (x - 1) ^ 3 + LEAP * (x - 1) ^ 2
end

local function sized(p: Prize, o: GuiObject?, k: number)
	if o then
		local s = p.size[o]
		o.Size = UDim2.fromScale(s.X.Scale * k, s.Y.Scale * k)
	end
end

local function clear(p: Prize, o: GuiObject?, a: number)
	for _, ink in p.pics do
		if ink.o == o then
			ink.o[ink.p] = 1 - (1 - ink.rest) * math.clamp(a, 0, 1)
		end
	end
end

local function prizePose(p: Prize)
	local t = p.t
	local come = part(t, 0, POP_IN)
	local go = part(t - p.stay, 0, POP_OUT)
	local leaving = t > p.stay

	-- the shine: grows a little past its size, turns all the time, goes out first
	local grown = back(part(come, 0, 0.7))
	local shine = part(come, 0, 0.45) * (1 - part(go, 0, 0.55))
	sized(p, p.rays, (0.4 + 0.6 * grown) * (1 + 0.025 * math.sin(t * 2.2)) * (1 - 0.3 * go * go))
	sized(p, p.glow, 0.55 + 0.45 * grown)
	clear(p, p.rays, shine * p.power)
	clear(p, p.glow, shine)
	if p.rays then
		p.rays.Rotation = t * 24 + 80 * go * go
	end

	-- the flash at the moment it pops
	local flare = p.flare
	if flare then
		local f = part(come, 0.1, 0.95)
		flare.Visible = f > 0 and f < 1
		sized(p, flare, 0.3 + 0.7 * ease(f, 2))
		clear(p, flare, math.min(f * 8, 1) * (1 - f) * p.power)
		flare.Rotation = 24 * f
	end

	-- the fish
	local fish = p.fish
	if fish then
		local home = p.place[fish]
		local jump = part(come, 0.12, 1)
		local k, x, y = leap(jump), home.X.Scale, home.Y.Scale
		local turn, a = -14 * (1 - ease(jump, 3)), part(come, 0.12, 0.3)
		y += 0.012 * math.sin((t - POP_IN) * 2.6) * part(t, POP_IN, POP_IN + 0.5) * (1 - go)
		if leaving then
			local swell = math.sin(math.pi * part(go, 0, 0.3)) -- it swells before it leaves
			local fly = part(go, 0.2, 1) ^ 2
			k = (1 + 0.1 * swell) * (1 - 0.82 * fly)
			local into = p.into
			local cp, cs = p.card.AbsolutePosition, p.card.AbsoluteSize
			if into and cs.X > 1 and cs.Y > 1 then
				-- a curve: it draws back and down from where it stands, then shoots into the piece
				local from = Vector2.new(cp.X + x * cs.X, cp.Y + y * cs.Y)
				local way = landing(into) - from
				local side = Vector2.new(-way.Y, way.X)
				if side.Y < 0 then
					side = -side
				end
				local bend = from - way * 0.22 + side * 0.18
				local at = from * (1 - fly) ^ 2 + bend * (2 * fly * (1 - fly)) + (from + way) * fly ^ 2
				x, y = (at.X - cp.X) / cs.X, (at.Y - cp.Y) / cs.Y
				turn = 26 * fly
			end
			a = 1 - part(go, 0.94, 1)
		end
		sized(p, fish, math.max(k, 0))
		fish.Position = UDim2.fromScale(x, y)
		fish.Rotation = turn
		clear(p, fish, a)
	end

	-- the words rise into place after the fish and go out as it leaves
	local w = part(come, 0.4, 1)
	wash(p.inks, w * (1 - part(go, 0, 0.45)))
	for _, o in p.words do
		local home = p.place[o]
		o.Position = UDim2.fromScale(home.X.Scale, home.Y.Scale + 0.035 * (1 - ease(w, 3)))
	end
end

-- everything as authored, the card off
local function prizeRest(p: Prize)
	if prize == p then
		prize = nil
	end
	for o, s in p.size do
		o.Size = s
		o.Rotation = 0
	end
	for o, at in p.place do
		o.Position = at
	end
	for _, ink in p.pics do
		ink.o[ink.p] = ink.rest
	end
	wash(p.inks, 1)
	if p.flare then
		p.flare.Visible = false
	end
	p.card.Visible = false
end

prizeStep = function(dt: number): boolean
	local p = prize
	if not p then
		return false
	end
	p.t += dt
	if p.t >= p.stay + POP_OUT then
		prizeRest(p)
		if p.landed then
			p.landed()
		end
		return false
	end
	prizePose(p)
	return true
end

local function prizeOf(card: GuiObject): Prize
	local p = prizes[card]
	if p then
		return p
	end
	local np: Prize = { card = card, size = {}, place = {}, pics = {}, words = {}, inks = {}, t = 0, stay = 1, power = 1 }
	local function pic(name: string): GuiObject?
		local o = card:FindFirstChild(name)
		if o and o:IsA("GuiObject") then
			np.size[o] = o.Size
			inkOf(o, np.pics)
			return o
		end
		return nil
	end
	np.fish, np.rays, np.glow, np.flare = pic("Fish"), pic("Rays"), pic("Glow"), pic("Flare")
	if np.fish then
		np.place[np.fish] = np.fish.Position
	end
	for _, c in card:GetChildren() do
		if c:IsA("TextLabel") then
			table.insert(np.words, c)
			np.place[c] = c.Position
			for _, ink in inksOf(c, true) do
				table.insert(np.inks, ink)
			end
		end
	end
	prizes[card] = np
	return np
end

-- the card goes on with next to nothing to see, so its pictures are loaded when it pops (a picture is only
-- loaded once it is drawn, and a fully clear one is not drawn). false = it is on show right now, leave it
function Motion.prizeReady(card: GuiObject): boolean
	local p = prizeOf(card)
	if prize == p then
		return false
	end
	for _, ink in p.pics do
		ink.o[ink.p] = 0.99
	end
	if p.flare then
		p.flare.Visible = true
	end
	wash(p.inks, 0)
	card.Visible = true
	return true
end

-- card = the catch piece (Fish, Rays, Glow, Flare pictures + its words). tint = the shine's colour, power = how
-- strong the shine is (0 .. 1), stay = seconds on screen, into = the piece the picture flies into at the end (nil =
-- it only shrinks away), landed = called when it is in
function Motion.prize(card: GuiObject, tint: Color3, power: number, stay: number, into: GuiObject?, landed: (() -> ())?)
	local p = prizeOf(card)
	prizeRest(p) -- a newer catch takes the card over
	p.t, p.stay, p.power, p.into, p.landed = 0, math.max(stay, POP_IN + 0.2), math.clamp(power, 0, 1), into, landed
	local function dye(o: GuiObject?, c: Color3)
		if o and o:IsA("ImageLabel") then
			o.ImageColor3 = c
		end
	end
	dye(p.rays, tint)
	dye(p.glow, tint)
	dye(p.flare, tint:Lerp(Color3.new(1, 1, 1), 0.6))
	prize = p
	prizePose(p)
	card.Visible = true
	run()
end

-- off at once (a window opened over it)
function Motion.prizeOff(card: GuiObject)
	local p = prizes[card]
	if p then
		prizeRest(p)
	end
end

-- ---------- a line of words that comes and goes ----------
-- (the fish got away, the bag is full): it rises into place as it fades in, stays, and fades out.
-- rise = how far below its place it starts, in heights of its parent
local noteRun: { [GuiObject]: number } = weak()
local noteInk: { [GuiObject]: { Ink } } = weak()
function Motion.note(o: GuiObject, stay: number, rise: number)
	home[o] = home[o] or o.Position
	local p = home[o]
	local inks = noteInk[o] or inksOf(o, true)
	noteInk[o] = inks
	local mine = (noteRun[o] or 0) + 1
	noteRun[o] = mine
	o.Visible = true
	Motion.spring(o, 0, 1, function(a)
		wash(inks, math.clamp(a, 0, 1))
		o.Position = UDim2.fromScale(p.X.Scale, p.Y.Scale + rise * (1 - a))
	end, 300, 2 * math.sqrt(300) * 0.7)
	task.delay(stay / math.max(MOVE.Speed, 0.01), function()
		if noteRun[o] ~= mine then
			return
		end
		Motion.spring(o, 1, 0, function(a)
			wash(inks, math.clamp(a, 0, 1))
		end, 400, 2 * math.sqrt(400), function()
			if noteRun[o] == mine then
				o.Visible = false
				o.Position = p
				wash(inks, 1)
			end
		end)
	end)
end

-- gone at once
function Motion.noteOff(o: GuiObject)
	noteRun[o] = (noteRun[o] or 0) + 1
	springs[o] = nil
	o.Visible = false
	if home[o] then
		o.Position = home[o]
	end
	if noteInk[o] then
		wash(noteInk[o], 1)
	end
end

-- ---------- glints ----------
-- small lights burst out of a point and fly on arcs into a piece (a sale: into the coin count). They are copies of
-- the layer's authored piece "Glint"
type Glint = { o: GuiObject, size: UDim2, mid: Vector2, bend: Vector2, wait: number, spin: number }
type Flight = { layer: GuiObject, into: GuiObject, from: Vector2, glints: { Glint }, t: number }

local BURST, FLIGHT, FLY_GAP = 0.16, 0.42, 0.035 -- seconds: out of the point, into the piece, between two lights
local flights: { Flight } = {}
local dice = Random.new()

flyStep = function(dt: number): boolean
	for i = #flights, 1, -1 do
		local f = flights[i]
		f.t += dt
		local lp, ls = f.layer.AbsolutePosition, f.layer.AbsoluteSize
		local goal = landing(f.into)
		local live = false
		if ls.X > 1 and ls.Y > 1 then
			for _, g in f.glints do
				local t = f.t - g.wait
				if g.o.Parent and t < BURST + FLIGHT then
					live = true
					local at, k = f.from, 0
					if t > 0 then
						local out = ease(part(t, 0, BURST), 3)
						local s = part(t, BURST, BURST + FLIGHT) ^ 2 -- it starts slow and falls into the count
						local a, b = g.mid + g.bend * s, g.mid + g.bend + (goal - g.mid - g.bend) * s
						at = f.from + (g.mid - f.from) * out
						if s > 0 then
							at = a + (b - a) * s
						end
						k = (0.3 + 0.7 * out) * (1 - 0.5 * s)
					end
					g.o.Visible = t > 0
					g.o.Position = UDim2.fromScale((at.X - lp.X) / ls.X, (at.Y - lp.Y) / ls.Y)
					g.o.Size = UDim2.fromScale(g.size.X.Scale * k, g.size.Y.Scale * k)
					g.o.Rotation = g.spin * math.max(t, 0)
				elseif g.o.Parent then
					g.o:Destroy()
				end
			end
		end
		if not live then
			for _, g in f.glints do
				g.o:Destroy()
			end
			table.remove(flights, i)
		end
	end
	return #flights > 0
end

-- seconds until the first light lands
function Motion.flyTime(): number
	return (BURST + FLIGHT) / math.max(MOVE.Speed, 0.01)
end

-- from = a point on the screen, in the layer's own pixels. count = how many lights
function Motion.fly(layer: GuiObject, from: Vector2, into: GuiObject, count: number)
	local proto = layer:FindFirstChild("Glint")
	if not proto or not proto:IsA("GuiObject") then
		return
	end
	local reach = layer.AbsoluteSize.Y * 0.09
	local f: Flight = { layer = layer, into = into, from = from, glints = {}, t = 0 }
	for i = 1, count do
		local o = proto:Clone()
		o.Name = "GlintLive"
		o.Visible = false
		o.Parent = layer
		local turn = dice:NextNumber(0, 2 * math.pi)
		local far = reach * dice:NextNumber(0.45, 1)
		table.insert(f.glints, {
			o = o,
			size = proto.Size,
			mid = from + Vector2.new(math.cos(turn), math.sin(turn)) * far,
			bend = Vector2.new(dice:NextNumber(-0.5, 0.5), -dice:NextNumber(0.6, 1.4)) * reach, -- the arc goes over the top
			wait = (i - 1) * FLY_GAP,
			spin = dice:NextNumber(-140, 140),
		})
	end
	table.insert(flights, f)
	run()
end

-- ---------- something lands in a piece ----------
-- (a caught fish in the Fish tab): the piece jumps and settles, its edge and its light wear the colour for a
-- moment, and small lights spray out of it and fall. The lights are copies of the layer's piece "Glint"
type Spark = { o: GuiObject, size: UDim2, at: Vector2, v: Vector2, scale: number, spin: number }
type Spray = { layer: GuiObject, sparks: { Spark }, t: number }

local SPARK = 0.5 -- seconds a light lives
local sprays: { Spray } = {}

sprayStep = function(dt: number): boolean
	for i = #sprays, 1, -1 do
		local sp = sprays[i]
		sp.t += dt
		local lp, ls = sp.layer.AbsolutePosition, sp.layer.AbsoluteSize
		if sp.t >= SPARK or ls.X < 1 or ls.Y < 1 then
			for _, k in sp.sparks do
				k.o:Destroy()
			end
			table.remove(sprays, i)
			continue
		end
		local left = 1 - sp.t / SPARK
		for _, k in sp.sparks do
			k.v = k.v * (1 - math.min(3 * dt, 1)) + Vector2.new(0, ls.Y * 0.9 * dt) -- the air slows it, it falls
			k.at += k.v * dt
			k.o.Position = UDim2.fromScale((k.at.X - lp.X) / ls.X, (k.at.Y - lp.Y) / ls.Y)
			k.o.Size = UDim2.fromScale(k.size.X.Scale * k.scale * left, k.size.Y.Scale * k.scale * left)
			k.o.Rotation = k.spin * sp.t
		end
	end
	return #sprays > 0
end

-- power = 0 .. 1 (a rarer fish: a bigger jump, more lights). layer = where the lights are drawn (nil = none)
function Motion.land(b: GuiObject, tint: Color3, power: number, layer: GuiObject?)
	local g = grown[b]
	local live = g and springs[g]
	grow(b, if live then live.goal elseif g then g.at else 1)
	Motion.kick(grown[b], 5.5 + 3 * power)

	local shade, edge, words = b:FindFirstChild("Shade"), b:FindFirstChildOfClass("UIStroke"), b:FindFirstChild("Label")
	local over = hot[b] == true
	local own = if words and words:IsA("TextLabel") then words.TextColor3 else tint
	local fade = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if shade and shade:IsA("Frame") then
		shade.BackgroundColor3 = tint
		shade.BackgroundTransparency = 0.45
		TweenService:Create(shade, fade, { BackgroundTransparency = if over then 0.8 else 1, BackgroundColor3 = if over then own else tint }):Play()
	end
	if edge then
		local rest = edgeColor[edge] or edge.Color
		edgeColor[edge] = rest
		edge.Color = tint
		TweenService:Create(edge, fade, { Color = if over then own else rest }):Play()
		jump(edge)
	end

	local proto = layer and layer:FindFirstChild("Glint")
	if not (layer and proto and proto:IsA("GuiObject")) then
		return
	end
	local lp, ls = layer.AbsolutePosition, layer.AbsoluteSize
	if ls.X < 1 or ls.Y < 1 then
		return
	end
	local half = b.AbsoluteSize / 2
	local mid = b.AbsolutePosition + half
	local sp: Spray = { layer = layer, sparks = {}, t = 0 }
	for _ = 1, math.floor(5 + 5 * power) do
		local turn = dice:NextNumber(0, 2 * math.pi)
		local out = Vector2.new(math.cos(turn), math.sin(turn))
		local at = mid + out * half -- it starts on the piece's rim
		local o = proto:Clone()
		o.Name = "SparkLive"
		if o:IsA("ImageLabel") then
			o.ImageColor3 = tint:Lerp(Color3.new(1, 1, 1), 0.35)
		end
		o.Position = UDim2.fromScale((at.X - lp.X) / ls.X, (at.Y - lp.Y) / ls.Y)
		o.Size = UDim2.fromScale(0, 0)
		o.Visible = true
		o.Parent = layer
		table.insert(sp.sparks, {
			o = o,
			size = proto.Size,
			at = at,
			v = out * ls.Y * dice:NextNumber(0.25, 0.55) - Vector2.new(0, ls.Y * 0.12),
			scale = dice:NextNumber(0.3, 0.6),
			spin = dice:NextNumber(-200, 200),
		})
	end
	table.insert(sprays, sp)
	run()
end

-- ---------- numbers ----------
-- a number that changes rolls like a slot machine: from the first figure that changes on, every figure of that
-- number is a reel. The reels start together, turn through the figures, and stop one after the other with a small
-- bounce. A number that changes again while it rolls goes on from where its reels are. The label only hides
-- while its reels turn. The reels are copies of the label's authored piece "Reel" (two words in a clipped box),
-- set where the label draws each figure; its piece "Measure" (the same words, never seen) tells where that is. A
-- label without the two, or with its words squeezed to fit, just counts up.
type Reel = {
	cell: GuiObject,
	a: TextLabel,
	b: TextLabel,
	key: string, -- which figure it is: the number it belongs to, and its place from that number's right end
	from: number, -- where it started, in figures (not whole: it took over a reel that was still turning)
	steps: number,
	dir: number,
	time: number,
	over: number,
	at: number, -- where it is now, in figures
	shown: number,
	x: number, -- its place in the label
	slide: number, -- how far from that place it started (the number got a figure more or less)
}
type Roll = { label: TextLabel, inks: { Ink }, reels: { Reel }, cells: { Instance }, t: number, text: string, hand: boolean }
type Carry = { [string]: { at: number, x: number } }

local ROLL, ROLL_NEXT = 0.55, 0.11 -- seconds the first reel turns; each next one turns this much longer
local QUICK = 0.3 -- seconds a reel turns in a count that follows your clicks
local SLIDE = 0.12 -- seconds a reel takes to its new place
local BOUNCE = 0.22 -- how far past its figure a reel goes before it settles, in figures

-- not weak tables: an Instance nobody else holds in Luau drops out of one, and the number would be forgotten
-- between two sales
local counts: { [TextLabel]: number } = {}
local rolling: { [TextLabel]: Roll } = {}
local waits: { [TextLabel]: number } = {} -- a roll that starts later (the lights of a sale are still in the air)

-- the overshoot that takes a reel of this many steps BOUNCE figures past its place
local function overFor(steps: number): number
	local want = BOUNCE / steps
	local lo, hi = 0, 3
	for _ = 1, 14 do
		local c = (lo + hi) / 2
		if 4 * c ^ 3 / (27 * (c + 1) ^ 2) < want then
			lo = c
		else
			hi = c
		end
	end
	return (lo + hi) / 2
end

-- p = how many figures the reel has turned (not whole: two figures are on show between two stops)
local function reelPose(r: Reel, p: number)
	local at = r.from + r.dir * p
	local idx = math.floor(at)
	local frac = at - idx
	r.at = at
	if idx ~= r.shown then
		r.shown = idx
		r.a.Text = tostring(idx % 10)
		r.b.Text = tostring((idx + 1) % 10)
	end
	r.a.Position = UDim2.fromScale(0.5, 0.5 - frac)
	r.b.Position = UDim2.fromScale(0.5, 1.5 - frac)
end

local function rollRest(ro: Roll)
	rolling[ro.label] = nil
	ro.label.Text = ro.text
	wash(ro.inks, 1)
	for _, c in ro.cells do
		c:Destroy()
	end
end

-- false = every reel has stopped (the label shows its number again)
local function turn(ro: Roll, dt: number): boolean
	ro.t += dt
	local live = false
	for _, r in ro.reels do
		local x = math.min(ro.t / r.time, 1)
		reelPose(r, r.steps * (1 + (r.over + 1) * (x - 1) ^ 3 + r.over * (x - 1) ^ 2))
		if r.slide ~= 0 then
			r.cell.Position = UDim2.fromScale(r.x + r.slide * (1 - ease(part(ro.t, 0, SLIDE), 2)), 0.5)
		end
		if x < 1 then
			live = true
		end
	end
	if not live then
		rollRest(ro)
	end
	return live
end

rollStep = function(dt: number): boolean
	local any = false
	for _, ro in rolling do
		if not ro.hand and turn(ro, dt) then
			any = true
		end
	end
	return any
end

-- the figures of each number in a text ("1,204/300" = 1 2 0 4 and 3 0 0): a comma is part of its number
local function numbers(text: string): { { number } }
	local out: { { number } } = {}
	local now: { number }? = nil
	for i = 1, #text do
		local c = string.sub(text, i, i)
		local figure = tonumber(c)
		if figure then
			if not now then
				now = {}
				table.insert(out, now)
			end
			table.insert(now :: { number }, figure)
		elseif c ~= "," then
			now = nil
		end
	end
	return out
end

-- hand = a count that follows your clicks: a figure turns the short way and no further, and whoever owns the
-- label fades it and turns the reels (Motion.turn). carry = where the reels of the roll before this one are
local function rollOf(label: TextLabel, old: string, new: string, up: boolean, hand: boolean, carry: Carry?): Roll?
	local proto, measure = label:FindFirstChild("Reel"), label:FindFirstChild("Measure")
	if not (MOVE.Roll and proto and proto:IsA("GuiObject") and measure and measure:IsA("TextLabel")) then
		return nil
	end
	local size = label.AbsoluteSize
	measure.Text = "0"
	local line = measure.TextBounds.Y
	measure.Text = new
	local full = measure.TextBounds
	if size.X < 1 or line < 1 or full.Y ~= line or full.X > size.X - 2 then
		return nil
	end
	local left = 0
	if label.TextXAlignment == Enum.TextXAlignment.Right then
		left = size.X - full.X
	elseif label.TextXAlignment == Enum.TextXAlignment.Center then
		left = (size.X - full.X) / 2
	end
	local was, now = numbers(old), numbers(new)
	local known = #was == #now -- the same numbers as before: each one's figures can be told from the old ones
	local ro: Roll = { label = label, inks = if hand then {} else inksOf(label, false), reels = {}, cells = {}, t = 0, text = new, hand = hand }
	local pad = line * 0.3
	local i, number, seen, turning, inside = 1, 0, 0, false, false
	while i <= #new do
		-- one figure, or a run of everything else (a comma, the word after the number)
		local j = i
		local figure = tonumber(string.sub(new, i, i))
		if not figure then
			while j < #new and not tonumber(string.sub(new, j + 1, j + 1)) do
				j += 1
			end
			if string.find(string.sub(new, i, j), "[^,]") then
				inside = false -- the number is over
			end
		end
		measure.Text = string.sub(new, i)
		local x0, x1 = full.X - measure.TextBounds.X, full.X
		if j < #new then
			measure.Text = string.sub(new, j + 1)
			x1 = full.X - measure.TextBounds.X
		end
		local at = (left + (x0 + x1) / 2) / size.X
		local cell = proto:Clone()
		cell.Name = "ReelLive"
		cell.Position = UDim2.fromScale(at, 0.5)
		cell.Size = UDim2.fromScale((x1 - x0 + 2 * pad) / size.X, 1)
		cell.Visible = true
		local a, b = cell:FindFirstChild("A"), cell:FindFirstChild("B")
		if a and a:IsA("TextLabel") and b and b:IsA("TextLabel") then
			a.Text, b.Text = string.sub(new, i, j), ""
			b.Visible = false -- only a figure that turns has a second face
			if figure then
				if not inside then
					inside = true
					number += 1
					seen = 0
					turning = not known or #was[number] ~= #now[number]
				end
				seen += 1
				local fromRight = #now[number] - seen
				local before: number? = nil
				if known then
					before = was[number][#was[number] - fromRight]
				end
				local key = number .. ":" .. fromRight
				local c = carry and carry[key]
				local start = if c then c.at else before or 0
				local near = (figure - start + 5) % 10 - 5 -- the short way to the figure
				if before ~= figure or math.abs(near) > 0.004 then
					turning = true
				end
				local dir = if up then 1 else -1
				local steps = (figure - start) * dir % 10
				if c and before == figure and math.abs(near) < 0.5 and (hand or math.abs(near) > 0.004) then
					dir, steps = if near < 0 then -1 else 1, math.abs(near) -- it was on its way here: it only settles
				elseif hand then
					if not before and not c then
						steps = 0 -- a new first figure is just there
					end
				elseif #ro.reels > 0 then
					steps += 10
				elseif steps < 0.004 then
					steps = 10
				end
				if turning and steps > 0.004 then
					local r: Reel = {
						cell = cell,
						a = a,
						b = b,
						key = key,
						from = start,
						steps = steps,
						dir = dir,
						time = if hand then QUICK else ROLL + ROLL_NEXT * #ro.reels,
						over = overFor(steps),
						at = start,
						shown = math.huge,
						x = at,
						slide = if c and math.abs(c.x - at) > 0.001 then c.x - at else 0,
					}
					b.Visible = true
					reelPose(r, 0)
					if r.slide ~= 0 then
						cell.Position = UDim2.fromScale(at + r.slide, 0.5)
					end
					table.insert(ro.reels, r)
				end
			end
		end
		cell.Parent = label
		table.insert(ro.cells, cell)
		i = j + 1
	end
	if #ro.reels == 0 then
		for _, c in ro.cells do
			c:Destroy()
		end
		return nil
	end
	wash(ro.inks, 0)
	return ro
end

-- wait = seconds before it starts to turn (the lights of a sale are still in the air). hand = a count that
-- follows your clicks: its owner fades it every frame and turns its reels with Motion.turn
function Motion.count(label: TextLabel, to: number, format: (number) -> string, wait: number?, hand: boolean?)
	local from = counts[label] or to
	counts[label] = to
	local live = rolling[label]
	if from == to then
		if not live and not waits[label] then
			label.Text = format(to)
		end
		return
	end
	local later = wait ~= nil and wait > 0
	local carry: Carry? = nil
	if live then
		if not later then
			local c: Carry = {}
			for _, r in live.reels do
				c[r.key] = { at = r.at, x = r.cell.Position.X.Scale }
			end
			carry = c
		end
		rollRest(live)
	end
	springs[label] = nil
	local mine = (waits[label] or 0) + 1
	waits[label] = if later then mine else nil
	local function start()
		if later and waits[label] == mine then
			waits[label] = nil
		end
		if counts[label] ~= to then
			return -- a newer number came in the meantime
		end
		local ro = rollOf(label, format(from), format(to), to > from, hand == true, carry)
		if ro then
			rolling[label] = ro
			if not ro.hand then
				run()
			end
			return
		end
		Motion.spring(label, from, to, function(x)
			label.Text = format(math.floor(x + 0.5))
		end, 120, 2 * math.sqrt(120))
	end
	if later then
		task.delay(wait :: number, start)
	else
		start()
	end
end

-- for a count made with hand = true: turns its reels by one frame. true = they still turn (the label itself is
-- to stay hidden; its live reels are its children "ReelLive")
function Motion.turn(label: TextLabel, dt: number): boolean
	local ro = rolling[label]
	return ro ~= nil and ro.hand and turn(ro, dt * math.max(MOVE.Speed, 0.01))
end

-- the number is forgotten: the next one is just there, it does not roll in from this one
function Motion.countOff(label: TextLabel)
	local live = rolling[label]
	if live then
		rollRest(live)
	end
	springs[label] = nil
	counts[label] = nil
	waits[label] = nil
end

return Motion
