--!strict
-- Talk (V2.4.2A): Exact Vanta Client/Talk adapted to FishingConfig.

local Players = game:GetService("Players")

local Config = require(script.Parent:WaitForChild("FishingConfig"))

local Talk = {}

local IN = 0.1
local OUT = 0.3
local RISE = 0.1
local STOP = 0.14
local PER_LETTER = 0.04

export type Voice = {
	gui: BillboardGui,
	line: TextLabel,
	edge: UIStroke?,
	home: UDim2,
	ink: number,
	edgeInk: number,
	text: string,
	count: number,
	shown: number,
	next: number,
	t0: number,
	gone: number,
	live: boolean,
}

function Talk.new(over: BasePart, name: string): Voice?
	local gui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local template = gui and gui:FindFirstChild("FishingTalk")
	if not (gui and template and template:IsA("BillboardGui")) then
		return nil
	end
	local sign = template:Clone()
	local line = sign:FindFirstChild("Line")
	if not (line and line:IsA("TextLabel")) then
		sign:Destroy()
		return nil
	end
	local title = sign:FindFirstChild("Title")
	if title and title:IsA("TextLabel") then
		title.Text = name
		title.Visible = name ~= ""
	end
	local edge = line:FindFirstChildOfClass("UIStroke")
	line.Visible = false
	sign.Name = "FishingTalkLive"
	sign.Adornee = over
	sign.Enabled = true
	sign.Parent = gui
	return {
		gui = sign,
		line = line,
		edge = edge,
		home = line.Position,
		ink = line.TextTransparency,
		edgeInk = if edge then edge.Transparency else 0,
		text = "",
		count = 0,
		shown = 0,
		next = 0,
		t0 = 0,
		gone = 0,
		live = false,
	}
end

function Talk.say(v: Voice, text: string, clock: number): number
	local count = utf8.len(text) or #text
	v.text, v.count, v.shown = text, count, 0
	v.t0, v.next, v.gone = clock, clock + IN * 0.5, 0
	v.live = true
	v.line.Text = text
	v.line.MaxVisibleGraphemes = 0
	v.line.Visible = true
	return count / math.max(Config.Merchant.TalkSpeed, 1) + STOP * 2 + Config.Merchant.TalkHold + PER_LETTER * count + OUT
end

function Talk.busy(v: Voice, clock: number): boolean
	return v.live and (v.gone == 0 or clock < v.gone)
end

function Talk.step(v: Voice, clock: number): (boolean, boolean)
	if not v.live then
		return false, false
	end
	local word = false
	while v.shown < v.count and clock >= v.next do
		v.shown += 1
		local at = utf8.offset(v.text, v.shown)
		local c = if at then string.sub(v.text, at, at) else ""
		local wait = 1 / math.max(Config.Merchant.TalkSpeed, 1)
		if c == "." or c == "!" or c == "?" or c == "," then
			wait += STOP
		elseif c == " " or v.shown == 1 then
			word = true
		end
		v.next += wait
	end
	local typing = v.shown < v.count
	if not typing and v.gone == 0 then
		v.gone = clock + Config.Merchant.TalkHold + PER_LETTER * v.count
	end
	local line = v.line
	line.MaxVisibleGraphemes = v.shown
	local k = math.clamp((clock - v.t0) / IN, 0, 1)
	local fade = if v.gone > 0 then math.clamp((clock - v.gone) / OUT, 0, 1) else 0
	local hidden = math.max(1 - k, fade)
	line.TextTransparency = v.ink + (1 - v.ink) * hidden
	if v.edge then
		v.edge.Transparency = v.edgeInk + (1 - v.edgeInk) * hidden
	end
	line.Position = v.home + UDim2.fromScale(0, RISE * (1 - k) * (1 - k))
	if fade >= 1 then
		v.live = false
		line.Visible = false
	end
	return word, typing
end

function Talk.remove(v: Voice)
	v.live = false
	v.gui:Destroy()
end

return Talk
