--!strict
-- CastBar (V2.2): Real Vanta StarterGui.FishingMeter + FishingVignette driver (spring-faded upright bar + Perfect! grade).

local FishingConfig = require(script.Parent:WaitForChild("FishingConfig"))

local CastBar = {}

local T = {
	PulseSpeed = 7,
	PulseDepth = 0.6,
	FadePeriod = 0.25,
	LabelDuration = 1.1,
	InShare = 0.18,
	OutShare = 0.25,
}
local BAR_T = 0.38
local EDGE_T = 0.4
local EDGE = Color3.new(1, 1, 1)
local EDGE_GREEN = Color3.fromRGB(150, 255, 180)

local _opacity, _opacityVel = 0, 0
local _dark = 0
local _castAt, _castPower = -math.huge, 0

local function perfectAt(): number
	return FishingConfig.Cast.Ratings[1].Min
end

local function gradeOf(v: number): (string, Color3)
	for _, rt in ipairs(FishingConfig.Cast.Ratings) do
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

local function labelTransparency(now: number): number
	local p = (now - _castAt) / T.LabelDuration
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
	local u = (math.max(t, 0) / FishingConfig.Cast.FillTime) % 2
	return if u <= 1 then u else 2 - u
end

function CastBar.release(power: number)
	_castAt, _castPower = os.clock(), power
end

local function child(parent: Instance?, name: string): any
	return parent and parent:FindFirstChild(name)
end

local function inkWord(l: any, t: number)
	l.TextTransparency = t
	local edge = l:FindFirstChildOfClass("UIStroke")
	if edge then
		edge.Transparency = faded(0.35, 1 - t)
	end
end

local function drawVignette(vg: ScreenGui?, dt: number, chargeAt: number?, v: number)
	if not vg then
		return
	end
	local want = 0
	if chargeAt then
		local near = math.clamp(v / perfectAt(), 0, 1)
		want = (FishingConfig.Cast :: any).Vignette or 0.6
		want *= near * near
	end
	_dark += (want - _dark) * (1 - math.exp(-(if want > _dark then 14 else 9) * dt))
	vg.Enabled = _dark > 0.003
	local e = vg:FindFirstChild("Edges") :: ImageLabel?
	if e then
		e.ImageTransparency = 1 - _dark
	end
end

function CastBar.draw(m: BillboardGui, adornee: BasePart?, dt: number, chargeAt: number?, vg: ScreenGui?)
	local now = os.clock()
	if chargeAt then
		drawVignette(vg, dt, chargeAt, meterAt(now - chargeAt))
	else
		drawVignette(vg, dt, nil, 0)
	end
	m.Adornee = adornee

	local goal = if chargeAt then 1 else 0
	local w = 2 * math.pi / T.FadePeriod
	local step = math.min(dt, 1 / 20) / 2
	for _ = 1, 2 do
		_opacityVel += (w * w * (goal - _opacity) - 2 * w * _opacityVel) * step
		_opacity += _opacityVel * step
	end
	_opacity = math.clamp(_opacity, 0, 1)
	local o = _opacity
	local labelT = if chargeAt then 1 else labelTransparency(now)
	m.Enabled = o > 0.002 or labelT < 1
	if not m.Enabled then
		return
	end

	local v = if chargeAt then meterAt(now - chargeAt) else _castPower
	local bar = child(m, "Bar")
	local clip = child(bar, "Clip")
	local fill, zone = child(clip, "Fill"), child(clip, "Zone")
	if bar then
		bar.BackgroundTransparency = faded(BAR_T, o)
		local edge = child(bar, "Edge")
		if edge then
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

	local say, count = child(m, "Hint"), child(m, "Count")
	if say then
		inkWord(say, 1)
	end
	if count then
		inkWord(count, 1)
	end

	local label = child(m, "Grade")
	if label then
		local word, color = gradeOf(v)
		label.Text = word
		label.TextColor3 = color
		inkWord(label, if chargeAt then faded(0, o) else labelT)
	end
end

return CastBar
