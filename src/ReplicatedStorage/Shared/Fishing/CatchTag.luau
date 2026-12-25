--!strict
-- the sign over a catcher's head, for everyone: NEW!, the fish's name in its rarity's colours, a jewel line, the
-- weight and the odds. The pieces are authored (StarterGui.FishingTag, made once by Dev/BuildTag: edit them freely).
-- This module only fills the words, paints the rarity and moves it:
--   in   the name drops into place, the line opens from its jewel, the stats come up, the weight counts up, NEW! lands
--   hold a Legendary or Mythic name shimmers
--   out  it lifts off and is gone
-- Fast and one-way: no bounce, no shake, and no word is ever scaled (a word that grows is redrawn every frame).

local TweenService = game:GetService("TweenService")

local Config = require(script.Parent:WaitForChild("FishingConfig"))
local FishCatalog = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("FishCatalog"))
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

local CatchTag = {}

local OUT = 0.2 -- seconds the exit takes
local SHIMMER = 5 -- from this rarity order up the name shimmers (5 = Legendary)

-- value text: the light colour at the bottom, the full one at the top (UIGradient at Rotation -90)
local function blend(c: Color3): ColorSequence
	local h, s, v = c:ToHSV()
	return ColorSequence.new(Color3.fromHSV(h, s * 0.3, 1), Color3.fromHSV(h, math.min(1, s * 1.2), math.max(v * 0.96, 0.6)))
end

-- the edge of a coloured word: the same colour, nearly black
local function dark(c: Color3): ColorSequence
	local h, s = c:ToHSV()
	return ColorSequence.new(Color3.fromHSV(h, math.min(1, s * 1.1), 0.2), Color3.fromHSV(h, math.min(1, s * 1.1), 0.1))
end

local function fill(piece: Instance?, colors: ColorSequence)
	local g = piece and piece:FindFirstChild("Fill")
	if g and g:IsA("UIGradient") then
		g.Color = colors
	end
end

local function odds(n: number?): string
	if type(n) ~= "number" or n <= 0 then
		return ""
	end
	return "1 in " .. (if n >= 1000 then string.format("%.1fK", n / 1000) else tostring(n))
end

-- the words and the rarity's colours. holder: the tag, or any copy of its pieces
function CatchTag.fill(holder: Instance, info: any)
	local col = Catalog.color(info.Rarity)
	local name = holder:FindFirstChild("FishName")
	if name and name:IsA("TextLabel") then
		name.Text = info.Name
		fill(name, blend(col))
		fill(name:FindFirstChild("Edge"), dark(col))
	end
	local line, gem = holder:FindFirstChild("Line"), holder:FindFirstChild("Gem")
	fill(line, ColorSequence.new(col))
	fill(gem, blend(col))
	local rim = gem and gem:FindFirstChild("Edge")
	if rim and rim:IsA("UIStroke") then
		rim.Color = dark(col).Keypoints[1].Value
	end
	local weight, chance, new = holder:FindFirstChild("Weight"), holder:FindFirstChild("Odds"), holder:FindFirstChild("New")
	if weight and weight:IsA("TextLabel") then
		weight.Text = string.format("%gkg", info.Weight)
	end
	if chance and chance:IsA("TextLabel") then
		chance.Text = odds(info.Odds)
	end
	if new and new:IsA("GuiObject") then
		new.Visible = info.New == true
	end
end

local function tween(i: Instance, seconds: number, style: Enum.EasingStyle, dir: Enum.EasingDirection, wait: number, props: { [string]: any }): Tween
	local t = TweenService:Create(i, TweenInfo.new(seconds, style, dir, 0, false, wait), props)
	t:Play()
	return t
end

-- what makes a piece seen: its words, its box, their edges. Returns { instance, property, the authored value }
type Seen = { { any } }
local function seen(piece: GuiObject): Seen
	local list: Seen = {}
	if piece:IsA("TextLabel") then
		table.insert(list, { piece, "TextTransparency", piece.TextTransparency })
	elseif piece.BackgroundTransparency < 1 then
		table.insert(list, { piece, "BackgroundTransparency", piece.BackgroundTransparency })
	end
	for _, c in piece:GetChildren() do
		if c:IsA("UIStroke") then
			table.insert(list, { c, "Transparency", c.Transparency })
		end
	end
	return list
end

-- a piece comes in: seen over `fade` seconds, and from `from` (its place, shifted) to its place over `move`
local function enter(piece: Instance?, wait: number, fade: number, move: number, shift: UDim2?)
	if not piece or not piece:IsA("GuiObject") then
		return
	end
	for _, s in seen(piece) do
		s[1][s[2]] = 1
		tween(s[1], fade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, wait, { [s[2]] = s[3] })
	end
	if shift then
		local home = piece.Position
		piece.Position = home + shift
		tween(piece, move, Enum.EasingStyle.Quart, Enum.EasingDirection.Out, wait, { Position = home })
	end
end

-- template: the authored sign. head: whose catch. seconds: how long it is there
function CatchTag.show(template: BillboardGui, head: BasePart, info: any, seconds: number)
	local tag = template:Clone()
	tag.Name = "FishingTagLive"
	tag.Adornee = head
	CatchTag.fill(tag, info)

	local name, line, gem = tag:FindFirstChild("FishName"), tag:FindFirstChild("Line"), tag:FindFirstChild("Gem")
	local weight, chance, dot, new = tag:FindFirstChild("Weight"), tag:FindFirstChild("Odds"), tag:FindFirstChild("Dot"), tag:FindFirstChild("New")
	if Config.Catch.SignMotion then
		enter(name, 0, 0.07, 0.12, UDim2.fromScale(0, -0.2))
		if line and line:IsA("GuiObject") then
			-- the line opens from the jewel
			local wide = line.Size
			enter(line, 0.07, 0.05, 0, nil)
			line.Size = UDim2.fromScale(0, wide.Y.Scale)
			tween(line, 0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out, 0.07, { Size = wide })
		end
		if gem and gem:IsA("GuiObject") then
			local turn = gem.Rotation
			enter(gem, 0.05, 0.06, 0, nil)
			gem.Rotation = turn - 135
			tween(gem, 0.26, Enum.EasingStyle.Quart, Enum.EasingDirection.Out, 0.05, { Rotation = turn })
		end
		enter(weight, 0.13, 0.08, 0.14, UDim2.fromScale(0, 0.1))
		enter(dot, 0.16, 0.08, 0, nil)
		enter(chance, 0.17, 0.08, 0.14, UDim2.fromScale(0, 0.1))
		enter(new, 0.26, 0.06, 0.1, UDim2.fromScale(0, -0.12))
		if weight and weight:IsA("TextLabel") then
			-- the weight runs up to its number
			local label, final = weight, weight.Text
			local n = Instance.new("NumberValue")
			n.Parent = tag
			n.Changed:Connect(function(v)
				label.Text = string.format("%.2fkg", v)
			end)
			label.Text = "0.00kg"
			tween(n, 0.4, Enum.EasingStyle.Quart, Enum.EasingDirection.Out, 0.13, { Value = info.Weight }).Completed:Connect(function()
				label.Text = final
			end)
		end
		local grad = name and name:FindFirstChild("Fill")
		if grad and grad:IsA("UIGradient") and Catalog.order(info.Rarity) >= SHIMMER then
			-- the light runs up and down the letters
			grad.Offset = Vector2.new(0, -0.3)
			TweenService:Create(grad, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, 0.3), { Offset = Vector2.new(0, 0.3) }):Play()
		end
	end
	tag.Enabled = true
	tag.Parent = template.Parent

	task.delay(math.max(seconds - OUT, 0), function()
		if not tag.Parent then
			return
		end
		if Config.Catch.SignMotion then
			for _, piece in tag:GetChildren() do
				if piece:IsA("GuiObject") then
					for _, s in seen(piece) do
						tween(s[1], OUT * 0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, { [s[2]] = 1 })
					end
				end
			end
			tween(tag, OUT, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, { StudsOffset = tag.StudsOffset + Vector3.new(0, 0.7, 0) })
		end
		task.wait(OUT)
		tag:Destroy()
	end)
end

return CatchTag
