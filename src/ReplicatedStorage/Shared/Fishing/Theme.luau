--!strict
-- the three looks of the fishing UI. Every coloured piece in StarterGui.FishingKit carries an attribute "Tk"
-- (theme key); Theme.paint walks the UI and gives each piece its colour for the chosen look. Nothing is moved or
-- resized here: the frames are authored, this only colours them.
--   add a look = one more table below with the same keys.

local RunService = game:GetService("RunService")

local Theme = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local W = c(255, 255, 255)

-- a fill is { colour top, colour bottom, transparency top, transparency bottom }; an edge / word is { colour, transparency }.
-- What the looks share (one rule set): a dark panel, a black
-- outer edge with a thin light one inside it, white bold words with a dark outline, and words are never see-through.
-- Green (yes) and red (no) keys are the same in every look, so they are not in here.
Theme.Looks = {
	DeepSea = {
		panel = { c(11, 44, 72), c(5, 20, 38), 0.08, 0.03 },
		head = { c(2, 10, 20), c(2, 10, 20), 0.45, 0.45 },
		edgeOut = { c(0, 4, 10), 0 },
		edgeIn = { c(150, 225, 255), 0.5 },
		text = { W, 0 },
		textSoft = { c(176, 208, 228), 0 },
		textDim = { c(128, 164, 190), 0 },
		card = { c(0, 10, 22), c(0, 10, 22), 0.6, 0.35 },
		cardEdge = { c(170, 230, 255), 0.55 },
		well = { c(0, 8, 18), c(0, 8, 18), 0.55, 0.35 },
		ring = { W, 0 },
		key2 = { c(22, 70, 108), c(14, 50, 82), 0, 0 },
		key2Edge = { c(170, 230, 255), 0.35 },
		key2Text = { W, 0 },
		track = { c(0, 6, 14), 0.4 },
		fill = { W, 0 },
		rarityCards = false,
	},
	Rarity = {
		panel = { c(27, 26, 40), c(16, 15, 25), 0, 0 },
		head = { c(0, 0, 0), c(0, 0, 0), 0.6, 0.6 },
		edgeOut = { c(0, 0, 0), 0 },
		edgeIn = { W, 0.82 },
		text = { W, 0 },
		textSoft = { c(196, 198, 212), 0 },
		textDim = { c(140, 142, 160), 0 },
		card = { c(40, 39, 56), c(30, 29, 44), 0, 0 },
		cardEdge = { W, 0.8 },
		well = { c(12, 11, 19), c(12, 11, 19), 0, 0 },
		ring = { W, 0 },
		key2 = { c(58, 57, 78), c(44, 43, 62), 0, 0 },
		key2Edge = { W, 0.7 },
		key2Text = { W, 0 },
		track = { c(0, 0, 0), 0.45 },
		fill = { W, 0 },
		rarityCards = true, -- cards are washed and edged in the fish's rarity colour
	},
	Glass = {
		panel = { c(0, 0, 0), c(0, 0, 0), 0.36, 0.6 },
		head = { c(0, 0, 0), c(0, 0, 0), 0.36, 0.6 },
		edgeOut = { c(0, 0, 0), 0 },
		edgeIn = { W, 0.4 },
		text = { W, 0 },
		textSoft = { c(206, 210, 216), 0 },
		textDim = { c(150, 156, 166), 0 },
		card = { c(0, 0, 0), c(0, 0, 0), 0.36, 0.6 },
		cardEdge = { W, 0.25 },
		well = { c(0, 0, 0), c(0, 0, 0), 0.36, 0.6 },
		ring = { W, 0 },
		key2 = { c(0, 0, 0), c(0, 0, 0), 0.25, 0.45 },
		key2Edge = { W, 0.2 },
		key2Text = { W, 0 },
		track = { c(0, 0, 0), 0.45 },
		fill = { W, 0 },
		rarityCards = false,
	},
} :: { [string]: { [string]: any } }

Theme.Order = { "DeepSea", "Rarity", "Glass" }
Theme.Names = { DeepSea = "Deep Sea", Rarity = "Rarity", Glass = "Glass" }
Theme.current = "DeepSea"

type Step = (a: number) -> ()

-- one piece -> a function that sets it a share of the way (0..1) from how it looks now to the look's value
local function stepFor(inst: Instance, spec: any): Step?
	if typeof(spec) ~= "table" then
		return nil
	end
	if inst:IsA("UIStroke") then
		local c0, t0 = inst.Color, inst.Transparency
		return function(a)
			inst.Color = c0:Lerp(spec[1], a)
			inst.Transparency = t0 + (spec[2] - t0) * a
		end
	elseif inst:IsA("TextLabel") or inst:IsA("TextBox") then
		local c0, t0 = inst.TextColor3, inst.TextTransparency
		return function(a)
			inst.TextColor3 = c0:Lerp(spec[1], a)
			inst.TextTransparency = t0 + (spec[2] - t0) * a
		end
	elseif inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
		local c0, t0 = inst.ImageColor3, inst.ImageTransparency
		return function(a)
			inst.ImageColor3 = c0:Lerp(spec[1], a)
			inst.ImageTransparency = t0 + (spec[2] - t0) * a
		end
	elseif inst:IsA("GuiObject") then
		local g = inst:FindFirstChild("G")
		if #spec == 4 and g and g:IsA("UIGradient") then
			local k0, k1 = g.Color.Keypoints[1].Value, g.Color.Keypoints[#g.Color.Keypoints].Value
			local t0, t1 = g.Transparency.Keypoints[1].Value, g.Transparency.Keypoints[#g.Transparency.Keypoints].Value
			return function(a)
				g.Color = ColorSequence.new(k0:Lerp(spec[1], a), k1:Lerp(spec[2], a))
				g.Transparency = NumberSequence.new(t0 + (spec[3] - t0) * a, t1 + (spec[4] - t1) * a)
			end
		end
		local c0, t0 = inst.BackgroundColor3, inst.BackgroundTransparency
		local c1 = spec[1]
		local t1 = if #spec == 4 then spec[3] else spec[2]
		return function(a)
			inst.BackgroundColor3 = c0:Lerp(c1, a)
			inst.BackgroundTransparency = t0 + (t1 - t0) * a
		end
	end
	return nil
end

function Theme.look(): { [string]: any }
	return Theme.Looks[Theme.current]
end

local painted = false -- true once Theme.paint has run in this game

-- colour one piece (used on cards cloned from a template). Nothing to do while the kit still wears the
-- colours it was built with: the clone has its template's colours already
function Theme.one(inst: Instance)
	if not painted then
		return
	end
	local look = Theme.look()
	local function go(i: Instance)
		local key = i:GetAttribute("Tk")
		if typeof(key) == "string" then
			local s = stepFor(i, look[key])
			if s then
				s(1)
			end
		end
	end
	go(inst)
	for _, d in inst:GetDescendants() do
		go(d)
	end
end

local run = 0

-- colour everything under root. time > 0 = the colours glide there (the theme switch in Settings)
function Theme.paint(root: Instance, name: string, time: number?)
	local look = Theme.Looks[name]
	if not look then
		return
	end
	Theme.current = name
	painted = true
	run += 1
	local me = run
	local steps: { Step } = {}
	for _, d in root:GetDescendants() do
		local key = d:GetAttribute("Tk")
		if typeof(key) == "string" then
			local s = stepFor(d, look[key])
			if s then
				table.insert(steps, s)
			end
		end
	end
	local function set(a: number)
		for _, s in steps do
			s(a)
		end
	end
	if not time or time <= 0 or not RunService:IsRunning() then
		set(1)
		return
	end
	task.spawn(function()
		local t0 = os.clock()
		while run == me do
			local a = math.min((os.clock() - t0) / time, 1)
			set(1 - (1 - a) ^ 3)
			if a >= 1 then
				break
			end
			RunService.RenderStepped:Wait()
		end
	end)
end

return Theme
