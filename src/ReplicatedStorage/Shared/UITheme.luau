--!strict
-- UITheme (CR-05): Clean Floating-Icon Arcade design tokens & 3-layer Light-Glass / 3D Glossy builders.

local TweenService = game:GetService("TweenService")

local Sfx = require(script.Parent:WaitForChild("Sfx"))

local UITheme = {}

UITheme.Colors = {
	GlassTop = Color3.fromRGB(248, 252, 255),
	GlassBottom = Color3.fromRGB(213, 236, 255),
	GlassBevel = Color3.fromRGB(187, 224, 255),
	CardWhite = Color3.fromRGB(255, 255, 255),
	OceanBlue = Color3.fromRGB(59, 164, 232),
	HeaderTop = Color3.fromRGB(40, 168, 245),
	HeaderBot = Color3.fromRGB(15, 108, 189),
	SkyFill = Color3.fromRGB(40, 194, 255),
	SkyFillBot = Color3.fromRGB(14, 159, 230),
	TrackNavy = Color3.fromRGB(19, 47, 79),
	GoldTrim = Color3.fromRGB(255, 210, 76),
	GoldDark = Color3.fromRGB(224, 139, 18),
	InkNavy = Color3.fromRGB(16, 42, 71),
	MutedSlate = Color3.fromRGB(88, 116, 148),
	White = Color3.fromRGB(255, 255, 255),

	GlossGreen = Color3.fromRGB(94, 242, 82),
	GlossGreenBot = Color3.fromRGB(34, 186, 59),
	GlossGreenDark = Color3.fromRGB(21, 128, 39),

	GlossOrange = Color3.fromRGB(255, 169, 58),
	GlossOrangeBot = Color3.fromRGB(232, 99, 10),
	GlossOrangeDark = Color3.fromRGB(168, 66, 4),

	GlossRed = Color3.fromRGB(255, 102, 102),
	GlossRedBot = Color3.fromRGB(217, 38, 38),
	GlossRedDark = Color3.fromRGB(153, 21, 21),

	GlossBlue = Color3.fromRGB(76, 235, 255),
	GlossBlueBot = Color3.fromRGB(19, 156, 230),
	GlossBlueDark = Color3.fromRGB(10, 107, 168),
}

UITheme.Fonts = {
	Display = Enum.Font.GothamBlack,
	Data = Enum.Font.GothamBold,
	Body = Enum.Font.GothamMedium,
}

export type GlossyColor = "Green" | "Orange" | "Red" | "Blue"

local BUTTON_PALETTES: { [string]: { Top: Color3, Bot: Color3, Bevel: Color3 } } = {
	Green = { Top = UITheme.Colors.GlossGreen, Bot = UITheme.Colors.GlossGreenBot, Bevel = UITheme.Colors.GlossGreenDark },
	Orange = { Top = UITheme.Colors.GlossOrange, Bot = UITheme.Colors.GlossOrangeBot, Bevel = UITheme.Colors.GlossOrangeDark },
	Red = { Top = UITheme.Colors.GlossRed, Bot = UITheme.Colors.GlossRedBot, Bevel = UITheme.Colors.GlossRedDark },
	Blue = { Top = UITheme.Colors.GlossBlue, Bot = UITheme.Colors.GlossBlueBot, Bevel = UITheme.Colors.GlossBlueDark },
}

function UITheme.AddGradient(gui: GuiObject, topColor: Color3, botColor: Color3, rotation: number?): UIGradient
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(topColor, botColor)
	g.Rotation = rotation or 90
	g.Parent = gui
	return g
end

function UITheme.AddStroke(gui: GuiObject, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = gui
	return s
end

function UITheme.MakeOutlinedText(parent: Instance, text: string, size: number, color: Color3?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.Fonts.Display
	lbl.TextSize = size
	lbl.TextColor3 = color or UITheme.Colors.White
	lbl.Text = text
	lbl.Parent = parent
	local ts = Instance.new("UIStroke")
	ts.Color = UITheme.Colors.InkNavy
	ts.Thickness = 2.2
	ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	ts.Parent = lbl
	return lbl
end

function UITheme.MakeGlossyButton(name: string, text: string, paletteKey: GlossyColor, size: UDim2, textSize: number?): (TextButton, TextLabel)
	local pal = BUTTON_PALETTES[paletteKey] or BUTTON_PALETTES.Green

	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = size
	btn.BackgroundColor3 = pal.Bevel
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.BorderSizePixel = 0
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 12)
	UITheme.AddStroke(btn, UITheme.Colors.InkNavy, 2)

	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.new(1, 0, 1, -5)
	face.Position = UDim2.fromOffset(0, 0)
	face.BackgroundColor3 = UITheme.Colors.White
	face.BorderSizePixel = 0
	face.ClipsDescendants = true
	face.Parent = btn
	Instance.new("UICorner", face).CornerRadius = UDim.new(0, 10)
	UITheme.AddGradient(face, pal.Top, pal.Bot, 90)

	local gloss = Instance.new("Frame")
	gloss.Name = "Gloss"
	gloss.Size = UDim2.new(1, -12, 0.34, 0)
	gloss.Position = UDim2.fromOffset(6, 3)
	gloss.BackgroundColor3 = UITheme.Colors.White
	gloss.BackgroundTransparency = 0.58
	gloss.BorderSizePixel = 0
	gloss.Parent = face
	Instance.new("UICorner", gloss).CornerRadius = UDim.new(0, 6)

	local lbl = UITheme.MakeOutlinedText(face, text, textSize or 13, UITheme.Colors.White)
	lbl.Name = "Label"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.ZIndex = 2

	btn.MouseButton1Down:Connect(function()
		Sfx.play("ui_click", nil, 0.08)
		TweenService:Create(face, TweenInfo.new(0.06, Enum.EasingStyle.Quad), { Position = UDim2.fromOffset(0, 3) }):Play()
	end)
	local function release()
		TweenService:Create(face, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0) }):Play()
	end
	btn.MouseButton1Up:Connect(release)
	btn.MouseLeave:Connect(release)

	return btn, lbl
end

export type LightGlassModal = {
	Root: Frame,
	Body: Frame,
	HeaderTitle: TextLabel,
	CloseButton: TextButton,
}

function UITheme.CreateLightGlassModal(name: string, title: string, width: number, height: number, headerTop: Color3?, headerBot: Color3?): LightGlassModal
	local root = Instance.new("Frame")
	root.Name = name
	root.Size = UDim2.fromOffset(width, height + 18)
	root.BackgroundTransparency = 1

	local shell = Instance.new("Frame")
	shell.Name = "GlassShell"
	shell.Size = UDim2.fromOffset(width, height)
	shell.Position = UDim2.fromOffset(0, 18)
	shell.BackgroundColor3 = UITheme.Colors.White
	shell.BorderSizePixel = 0
	shell.Parent = root
	Instance.new("UICorner", shell).CornerRadius = UDim.new(0, 20)
	UITheme.AddGradient(shell, UITheme.Colors.White, UITheme.Colors.GlassBevel, 90)
	UITheme.AddStroke(shell, UITheme.Colors.InkNavy, 2.5)

	local body = Instance.new("Frame")
	body.Name = "InnerBody"
	body.Size = UDim2.new(1, -12, 1, -12)
	body.Position = UDim2.fromOffset(6, 6)
	body.BackgroundColor3 = UITheme.Colors.White
	body.BorderSizePixel = 0
	body.ClipsDescendants = true
	body.Parent = shell
	Instance.new("UICorner", body).CornerRadius = UDim.new(0, 15)
	UITheme.AddGradient(body, UITheme.Colors.GlassTop, UITheme.Colors.GlassBottom, 90)
	UITheme.AddStroke(body, UITheme.Colors.OceanBlue, 1.5, 0.35)

	-- Protruding Ribbon Header
	local hdrW = math.clamp(width - 96, 170, 250)
	local hdr = Instance.new("Frame")
	hdr.Name = "HeaderRibbon"
	hdr.Size = UDim2.fromOffset(hdrW, 34)
	hdr.AnchorPoint = Vector2.new(0.5, 0)
	hdr.Position = UDim2.new(0.5, 0, 0, 0)
	hdr.BackgroundColor3 = UITheme.Colors.White
	hdr.BorderSizePixel = 0
	hdr.ZIndex = 4
	hdr.Parent = root
	Instance.new("UICorner", hdr).CornerRadius = UDim.new(0, 12)
	UITheme.AddGradient(hdr, headerTop or UITheme.Colors.HeaderTop, headerBot or UITheme.Colors.HeaderBot, 90)
	UITheme.AddStroke(hdr, UITheme.Colors.GoldTrim, 2.2)

	local hGloss = Instance.new("Frame")
	hGloss.Size = UDim2.new(1, -12, 0, 8)
	hGloss.Position = UDim2.fromOffset(6, 3)
	hGloss.BackgroundColor3 = UITheme.Colors.White
	hGloss.BackgroundTransparency = 0.65
	hGloss.BorderSizePixel = 0
	hGloss.ZIndex = 4
	hGloss.Parent = hdr
	Instance.new("UICorner", hGloss).CornerRadius = UDim.new(0, 4)

	local hdrTitle = UITheme.MakeOutlinedText(hdr, title, 14, UITheme.Colors.White)
	hdrTitle.Name = "HeaderTitle"
	hdrTitle.Size = UDim2.fromScale(1, 1)
	hdrTitle.ZIndex = 5

	local closeBtn = UITheme.MakeGlossyButton("Btn_Close", "X", "Red", UDim2.fromOffset(34, 34), 13)
	closeBtn.Position = UDim2.new(1, -28, 0, 4)
	closeBtn.ZIndex = 6
	closeBtn.Parent = root

	return {
		Root = root,
		Body = body,
		HeaderTitle = hdrTitle,
		CloseButton = closeBtn,
	}
end

function UITheme.MakeFloatingMedallion(name: string, iconAsset: string, colorTop: Color3, colorBot: Color3, valueColor: Color3, sizePx: number): (Frame, TextLabel)
	local row = Instance.new("Frame")
	row.Name = name
	row.Size = UDim2.fromOffset(170, sizePx)
	row.BackgroundTransparency = 1

	local med = Instance.new("Frame")
	med.Name = "Medallion"
	med.Size = UDim2.fromOffset(sizePx, sizePx)
	med.BackgroundColor3 = UITheme.Colors.White
	med.BorderSizePixel = 0
	med.Parent = row
	Instance.new("UICorner", med).CornerRadius = UDim.new(0, math.round(sizePx * 0.34))
	UITheme.AddGradient(med, colorTop, colorBot, 90)
	UITheme.AddStroke(med, UITheme.Colors.White, 2.2)

	local shine = Instance.new("Frame")
	shine.Size = UDim2.new(1, -10, 0.32, 0)
	shine.Position = UDim2.fromOffset(5, 3)
	shine.BackgroundColor3 = UITheme.Colors.White
	shine.BackgroundTransparency = 0.58
	shine.BorderSizePixel = 0
	shine.Parent = med
	Instance.new("UICorner", shine).CornerRadius = UDim.new(0, 6)

	local ico = Instance.new("ImageLabel")
	ico.Name = "Icon"
	ico.Size = UDim2.new(1, -8, 1, -8)
	ico.Position = UDim2.fromOffset(4, 4)
	ico.BackgroundTransparency = 1
	ico.ScaleType = Enum.ScaleType.Fit
	ico.Image = iconAsset
	ico.ZIndex = 2
	ico.Parent = med

	local val = UITheme.MakeOutlinedText(row, "0", 17, valueColor)
	val.Name = "ValueLabel"
	val.Size = UDim2.new(1, -(sizePx + 10), 1, 0)
	val.Position = UDim2.fromOffset(sizePx + 10, 0)
	val.TextXAlignment = Enum.TextXAlignment.Left

	return row, val
end

return UITheme
