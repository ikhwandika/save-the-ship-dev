--!strict
-- the cast bar (StarterGui.FishingMeter): an upright bar, a white fill from the bottom, green at the top = Perfect.
-- The same bar shows the click-fast reel, with what to do over it and the clicks still to go under it (the
-- number rolls like the coins do).
-- While you hold, the screen edges darken (FishingVignette).
-- Timing numbers here and in CastCamera are from Skater Studios' free fishing system. The code is ours.

local Config = require(script.Parent:WaitForChild("FishingConfig"))
local Motion = require(script.Parent:WaitForChild("Motion"))

local CastBar = {}

local T = {
	PulseSpeed = 7,
	PulseDepth = 0.6,
	FadePeriod = 0.25,
	LabelDuration = 1.1,
	InShare = 0.18,
	OutShare = 0.25,
}
-- the board's resting values (Dev/BuildKit buildMeter)
local BAR_T = 0.38
local EDGE_T = 0.4
local EDGE = Color3.new(1, 1, 1)
local EDGE_GREEN = Color3.fromRGB(150, 255, 180)

local opacity, opacityVel = 0, 0
local leftWas: number? = nil -- the clicks to go the bar shows
local reeled = false -- a reel was on at the last frame
local words = false -- the reel's words are on show (when the reel ends they go out with the bar)
local dark = 0 -- the vignette's darkness, eased
local castAt, castPower = -math.huge, 0

local function perfectAt(): number
	return Config.Cast.Ratings[1].Min
end

local function gradeOf(v: number): (string, Color3)
	for _, rt in Config.Cast.Ratings do
		if v >= rt.Min then
			return rt.Name, rt.Color
		end
	end
	return "Ok", Color3.new(1, 1, 1)
end

local function faded(resting: number, o: number): number
	return 1 - (1 - resting) * o
end

local function easeOut(a: number): number
	return 1 - (1 - a) ^ 3
end

-- the word after a release: settles in over the first 18 %, holds, fades over the last 25 %
local function labelTransparency(now: number): number
	local p = (now - castAt) / T.LabelDuration
	if p < 0 or p > 1 then
		return 1
	elseif p < T.InShare then
		return 1 - easeOut(p / T.InShare)
	elseif p > 1 - T.OutShare then
		return easeOut((p - (1 - T.OutShare)) / T.OutShare)
	end
	return 0
end

local function meterAt(t: number): number
	local u = (math.max(t, 0) / Config.Cast.FillTime) % 2
	return if u <= 1 then u else 2 - u
end

-- you let go: freeze the fill where it stopped and start the word
function CastBar.release(power: number)
	castAt, castPower = os.clock(), power
end

local function child(parent: Instance?, name: string): any
	return parent and parent:FindFirstChild(name)
end

-- a word and its outline, faded as one (t = 1 clear)
local function inkWord(l: any, t: number)
	l.TextTransparency = t
	local edge = l:FindFirstChildOfClass("UIStroke")
	if edge then
		edge.Transparency = faded(0.35, 1 - t)
	end
end

-- the screen edges while you hold: dark near Perfect, clear when the fill is far from it. Eased so it never flickers
local function drawVignette(vg: ScreenGui?, dt: number, chargeAt: number?, v: number)
	if not vg then
		return
	end
	local want = 0
	if chargeAt then
		local near = math.clamp(v / perfectAt(), 0, 1)
		want = (Config.Cast :: any).Vignette or 0.6
		want *= near * near -- slow at first, strongest at the green top
	end
	dark += (want - dark) * (1 - math.exp(-(if want > dark then 14 else 9) * dt))
	vg.Enabled = dark > 0.003
	local e = vg:FindFirstChild("Edges") :: ImageLabel?
	if e then
		e.ImageTransparency = 1 - dark
	end
end

-- every frame. chargeAt: since when you hold (or nil); reel: the reel progress 0..1 (or nil), with the words over
-- the bar (hint) and the clicks still to go (left)
function CastBar.draw(m: BillboardGui, adornee: BasePart?, dt: number, chargeAt: number?, reel: number?, vg: ScreenGui?, hint: string?, left: number?)
	local now = os.clock()
	if chargeAt and not reel then
		drawVignette(vg, dt, chargeAt, meterAt(now - chargeAt))
	else
		drawVignette(vg, dt, nil, 0)
	end
	m.Adornee = adornee
	-- the bar's opacity: a critically damped spring to 1 while it is in use, to 0 after (period 0.25 s)
	local goal = if chargeAt or reel then 1 else 0
	local w = 2 * math.pi / T.FadePeriod
	local step = math.min(dt, 1 / 20) / 2
	for _ = 1, 2 do
		opacityVel += (w * w * (goal - opacity) - 2 * w * opacityVel) * step
		opacity += opacityVel * step
	end
	opacity = math.clamp(opacity, 0, 1)
	local o = opacity
	local labelT = if chargeAt or reel then 1 else labelTransparency(now)
	m.Enabled = o > 0.002 or labelT < 1
	if not m.Enabled then
		reeled = false
		return
	end

	local v: number
	if reel then
		v = reel
	elseif chargeAt then
		v = meterAt(now - chargeAt)
	else
		v = castPower -- frozen where it stopped
	end

	local bar = child(m, "Bar")
	local clip = child(bar, "Clip")
	local fill, zone = child(clip, "Fill"), child(clip, "Zone")
	if bar then
		bar.BackgroundTransparency = faded(BAR_T, o)
		local edge = child(bar, "Edge")
		if edge then
			-- in Perfect while you hold: the edge breathes green (let go now)
			local k = 0
			if chargeAt ~= nil and v >= perfectAt() then
				k = (1 - math.cos(now * T.PulseSpeed * 2)) / 2 * T.PulseDepth + (1 - T.PulseDepth)
			end
			edge.Color = EDGE:Lerp(EDGE_GREEN, k)
			edge.Transparency = faded(EDGE_T * (1 - k), o)
		end
	end
	if fill then
		fill.Size = UDim2.fromScale(1, v)
		fill.Position = UDim2.fromScale(0.5, 1 - v / 2)
		fill.BackgroundTransparency = faded(0, o)
	end
	if zone then
		zone.BackgroundTransparency = faded(0, o)
	end

	-- the reel's words: what to do over the bar, the clicks to go under it
	local say, count = child(m, "Hint"), child(m, "Count")
	if reel then
		words = true
	elseif chargeAt or o < 0.01 then
		words = false
	end
	local wt = if words then faded(0, o) else 1
	if say then
		if reel and hint then
			say.Text = hint
		end
		inkWord(say, wt)
	end
	if count then
		if reel and left then
			if not reeled then
				Motion.countOff(count) -- a new fish: its number is just there, it does not roll in from the last one
				leftWas = nil
			end
			if left ~= leftWas then
				leftWas = left
				Motion.count(count, left, tostring, 0, true)
			end
		end
		reeled = reel ~= nil
		-- while its reels turn the number itself is hidden, and the reels fade with the bar
		local turning = Motion.turn(count, dt)
		inkWord(count, if turning then 1 else wt)
		if turning then
			for _, cell in count:GetChildren() do
				if cell.Name == "ReelLive" then
					for _, face in cell:GetChildren() do
						if face:IsA("TextLabel") then
							inkWord(face, wt)
						end
					end
				end
			end
		end
	end

	-- the word: a live preview while you hold, the result after you let go, nothing while reeling
	local label = child(m, "Grade")
	if label then
		local word, color = gradeOf(v)
		label.Text = word
		label.TextColor3 = color
		inkWord(label, if reel then 1 elseif chargeAt then faded(0, o) else labelT)
	end
end

return CastBar
