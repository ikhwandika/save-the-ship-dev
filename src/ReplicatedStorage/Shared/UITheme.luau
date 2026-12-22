--!strict
-- UITheme (CR-07): Chunky Stud Style (/roblox-ui-genre-studs) — FredokaOne,
-- thick #121212 outlines, 3D darker same-hue bottom lips, embossed stud tiles,
-- saturated vertical gradients, and opaque dark-navy (23,25,40) panel bodies.

local TweenService = game:GetService("TweenService")

local Sfx = require(script.Parent:WaitForChild("Sfx"))

local UITheme = {}

UITheme.Colors = {
	-- Chunky Stud Panel & Ink Tokens
	PanelBody = Color3.fromRGB(23, 25, 40),
	PanelBodyBot = Color3.fromRGB(16, 18, 30),
	PanelLip = Color3.fromRGB(10, 12, 20),
	OutlineBlack = Color3.fromRGB(18, 18, 18),

	-- Legacy token aliases mapped to Chunky Stud palette (100% compatible)
	GlassTop = Color3.fromRGB(32, 36, 56),
	GlassBottom = Color3.fromRGB(23, 25, 40),
	GlassBevel = Color3.fromRGB(14, 16, 26),
	CardWhite = Color3.fromRGB(255, 255, 255),
	OceanBlue = Color3.fromRGB(20, 125, 240),
	HeaderTop = Color3.fromRGB(120, 215, 255),
	HeaderBot = Color3.fromRGB(20, 125, 240),
	SkyFill = Color3.fromRGB(120, 215, 255),
	SkyFillBot = Color3.fromRGB(20, 125, 240),
	TrackNavy = Color3.fromRGB(14, 17, 29),
	GoldTrim = Color3.fromRGB(255, 240, 130),
	GoldDark = Color3.fromRGB(150, 95, 0),
	InkNavy = Color3.fromRGB(18, 18, 18),
	MutedSlate = Color3.fromRGB(162, 176, 204),
	White = Color3.fromRGB(255, 255, 255),

	-- Saturated Stud Color Ramps (Top / Bottom / Lip)
	GlossGreen = Color3.fromRGB(190, 255, 90),
	GlossGreenBot = Color3.fromRGB(40, 215, 30),
	GlossGreenDark = Color3.fromRGB(10, 140, 20),

	GlossOrange = Color3.fromRGB(255, 216, 92),
	GlossOrangeBot = Color3.fromRGB(242, 128, 18),
	GlossOrangeDark = Color3.fromRGB(150, 68, 0),

	GlossRed = Color3.fromRGB(255, 120, 120),
	GlossRedBot = Color3.fromRGB(225, 20, 30),
	GlossRedDark = Color3.fromRGB(130, 0, 10),

	GlossBlue = Color3.fromRGB(120, 215, 255),
	GlossBlueBot = Color3.fromRGB(20, 125, 240),
	GlossBlueDark = Color3.fromRGB(10, 65, 160),

	GlossPurple = Color3.fromRGB(215, 125, 250),
	GlossPurpleBot = Color3.fromRGB(150, 20, 230),
	GlossPurpleDark = Color3.fromRGB(95, 5, 160),

	GlossGold = Color3.fromRGB(255, 240, 130),
	GlossGoldBot = Color3.fromRGB(240, 170, 20),
	GlossGoldDark = Color3.fromRGB(150, 95, 0),

	SlateTop = Color3.fromRGB(92, 114, 146),
	SlateBot = Color3.fromRGB(52, 68, 96),
	SlateDark = Color3.fromRGB(28, 38, 56),

	WoodTop = Color3.fromRGB(168, 112, 62),
	WoodBot = Color3.fromRGB(118, 72, 36),
	WoodDark = Color3.fromRGB(68, 40, 18),
	WoodGrain = Color3.fromRGB(86, 52, 24),

	AlertDanger = Color3.fromRGB(255, 86, 86),
	AlertWarn = Color3.fromRGB(255, 206, 72),
	AlertInfo = Color3.fromRGB(110, 218, 255),
	AlertGood = Color3.fromRGB(82, 234, 128),
}

UITheme.Fonts = {
	Display = Enum.Font.FredokaOne,
	Data = Enum.Font.FredokaOne,
	Body = Enum.Font.BuilderSansBold,
}

-- Centralized UI Layout & Visual Tokens (edit here to customize HUD sizing/colors across all scripts!)
-- Tip: Set attribute `CustomLayout = true` on any StarterGui Frame/Button in Studio to keep manual Studio edits.
UITheme.Layout = {
	MobileAction = {
		ToolBtnSize = UDim2.fromOffset(118, 118),
		ToolBtnPos = UDim2.new(1, -175, 1, -24),
		WeaponZoneFallbackPos = UDim2.new(1, -155, 1, -24),
		JumpButtonGapPx = 14,
		SprayIdleColor = Color3.fromRGB(235, 88, 52),
		SprayActiveColor = Color3.fromRGB(56, 206, 128),
		BailReadyColor = Color3.fromRGB(48, 158, 240),
		BailEmptyColor = Color3.fromRGB(92, 108, 128),
		StrokeThickness = 4,
	},
	Compass = {
		WidthScale = 0.36,
		MinWidthPx = 220,
		MaxWidthPx = 420,
		HeightPx = 30,
		Position = UDim2.new(0.5, 0, 0, 4),
		PxPerDeg = 2.6,
		MaxVisibleDeg = 68,
		HarborClampDeg = 62,
		CardColor = Color3.fromRGB(255, 226, 110),
		TickColor = Color3.fromRGB(186, 204, 228),
		TickLabelColor = Color3.fromRGB(214, 226, 242),
		HarborPinColor = Color3.fromRGB(92, 244, 158),
	},
	TopBanner = {
		ObjectivePos = UDim2.new(0.5, 0, 0, 40),
		AlertPos = UDim2.new(0.5, 0, 0, 40),
		ArrivalPos = UDim2.new(0.5, 0, 0, 44),
		AnchorBadgePos = UDim2.new(1, -14, 0, 230),
		WidthScale = 0.44,
		MinWidthPx = 220,
		MaxWidthPx = 380,
		ObjectiveHeight = 28,
		AlertHeight = 32,
	},
	LeftStatus = {
		WidthPx = 190,
		CompactLabels = true,
	},
	TopRight = {
		StormPillPos = UDim2.new(1, -14, 0, 180),
		StormPillSize = UDim2.fromOffset(158, 38),
		StormTextSize = 15,
		ForecastTextSize = 12,
		SettingsBtnSize = UDim2.fromOffset(44, 44),
		SettingsIconText = "⚙",
	},
	Hotbar = {
		ToolBaseSize = UDim2.fromOffset(196, 54),
		ToolExpandedSize = UDim2.fromOffset(312, 54),
		ToolBasePos = UDim2.new(0.5, -82, 1, -12),
		ToolExpandedPos = UDim2.new(0.5, -140, 1, -12),
		WeaponSize = UDim2.fromOffset(152, 54),
		WeaponPos = UDim2.new(0.5, 102, 1, -12),
		NameWidthCompact = 132,
		NameWidthWithAction = 114,
		ActionBtnSize = UDim2.fromOffset(104, 38),
		ActionBtnPos = UDim2.new(1, -110, 0.5, -19),
		ShowInlineActionOnTouch = false,
		SelectedStrokeThickness = 4.5,
		IdleStrokeThickness = 4,
	},
	WeaponZone = {
		ZoneSize = UDim2.fromOffset(220, 174),
		ReloadSize = UDim2.fromOffset(132, 42),
		ReloadPos = UDim2.new(1, 0, 0, 0),
		FireSize = UDim2.fromOffset(116, 116),
		FirePos = UDim2.new(1, 0, 1, 0),
	},
	Helm = {
		BaseRefW = 860,
		BaseRefH = 500,
		MinScale = 0.56,
		MaxScale = 1.0,
		StripPos = UDim2.new(0.5, 0, 1, -10),
		HeadingPos = UDim2.new(0.5, 0, 1, -64),
		DiagPos = UDim2.new(0.5, 0, 1, -96),
		BossHPPosInHelm = UDim2.new(0.5, 0, 0, 44),
		BossHPPosNormal = UDim2.new(0.5, 0, 1, -78),
	},
	Toast = {
		NeedToolPos = UDim2.new(0.5, 0, 1, -76),
		NeedToolMaxW = 360,
	},
	MiniGame = {
		PatchPlankSize = UDim2.fromOffset(364, 154),
		PatchLipPx = 7,
		PopTextYScale = 0.25,
		MobileActionPos = UDim2.new(1, -26, 1, -26),
		MobileActionSize = UDim2.fromOffset(124, 124),
	},
	Billboards = {
		HideInHelm = true,
		HideInMiniGame = true,
	},
	Minimap = {
		OceanColor = Color3.fromRGB(22, 82, 136),
		RouteDotColor = Color3.fromRGB(92, 248, 178),
		AltForkDotColor = Color3.fromRGB(255, 196, 68),
		HazardDotColor = Color3.fromRGB(255, 52, 68),
		LootDotColor = Color3.fromRGB(255, 224, 72),
	},
}

export type GlossyColor = "Green" | "Orange" | "Red" | "Blue" | "Purple" | "Gold" | "Slate"

local BUTTON_PALETTES: { [string]: { Top: Color3, Bot: Color3, Bevel: Color3 } } = {
	Green = { Top = UITheme.Colors.GlossGreen, Bot = UITheme.Colors.GlossGreenBot, Bevel = UITheme.Colors.GlossGreenDark },
	Orange = { Top = UITheme.Colors.GlossOrange, Bot = UITheme.Colors.GlossOrangeBot, Bevel = UITheme.Colors.GlossOrangeDark },
	Red = { Top = UITheme.Colors.GlossRed, Bot = UITheme.Colors.GlossRedBot, Bevel = UITheme.Colors.GlossRedDark },
	Blue = { Top = UITheme.Colors.GlossBlue, Bot = UITheme.Colors.GlossBlueBot, Bevel = UITheme.Colors.GlossBlueDark },
	Purple = { Top = UITheme.Colors.GlossPurple, Bot = UITheme.Colors.GlossPurpleBot, Bevel = UITheme.Colors.GlossPurpleDark },
	Gold = { Top = UITheme.Colors.GlossGold, Bot = UITheme.Colors.GlossGoldBot, Bevel = UITheme.Colors.GlossGoldDark },
	Slate = { Top = UITheme.Colors.SlateTop, Bot = UITheme.Colors.SlateBot, Bevel = UITheme.Colors.SlateDark },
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

-- Low-contrast embossed Roblox stud tile inside saturated faces (never loud)
function UITheme.AddStudTile(parent: GuiObject, tilePx: number?, transparency: number?): ImageLabel
	local stud = Instance.new("ImageLabel")
	stud.Name = "StudPattern"
	stud.Size = UDim2.fromScale(1, 1)
	stud.BackgroundTransparency = 1
	stud.Image = "rbxasset://textures/Studs.png"
	stud.ImageColor3 = Color3.new(1, 1, 1)
	stud.ImageTransparency = transparency or 0.84
	stud.ScaleType = Enum.ScaleType.Tile
	local px = tilePx or 24
	stud.TileSize = UDim2.fromOffset(px, px)
	stud.ZIndex = 1
	stud.Parent = parent
	return stud
end

function UITheme.MakeOutlinedText(parent: Instance, text: string, size: number, color: Color3?, strokeThickness: number?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.Fonts.Display
	lbl.TextSize = size
	lbl.TextColor3 = color or UITheme.Colors.White
	lbl.Text = text
	lbl.Parent = parent
	local ts = Instance.new("UIStroke")
	ts.Color = UITheme.Colors.OutlineBlack
	ts.Thickness = strokeThickness or 2.8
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
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0.22, 0)
	UITheme.AddStroke(btn, UITheme.Colors.OutlineBlack, 3)

	-- Chunky 3D bottom lip (~12% height, min 5px)
	local lipPx = 6
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.new(1, 0, 1, -lipPx)
	face.Position = UDim2.fromOffset(0, 0)
	face.BackgroundColor3 = UITheme.Colors.White
	face.BorderSizePixel = 0
	face.ClipsDescendants = true
	face.Parent = btn
	Instance.new("UICorner", face).CornerRadius = UDim.new(0.22, 0)
	UITheme.AddGradient(face, pal.Top, pal.Bot, 90)
	UITheme.AddStudTile(face, 20, 0.85)

	local gloss = Instance.new("Frame")
	gloss.Name = "Gloss"
	gloss.Size = UDim2.new(1, -14, 0.30, 0)
	gloss.Position = UDim2.fromOffset(7, 3)
	gloss.BackgroundColor3 = UITheme.Colors.White
	gloss.BackgroundTransparency = 0.62
	gloss.BorderSizePixel = 0
	gloss.ZIndex = 2
	gloss.Parent = face
	Instance.new("UICorner", gloss).CornerRadius = UDim.new(0.5, 0)

	local lbl = UITheme.MakeOutlinedText(face, text, textSize or 16, UITheme.Colors.White, 3)
	lbl.Name = "Label"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.ZIndex = 3

	btn.MouseButton1Down:Connect(function()
		Sfx.play("ui_click", nil, 0.08)
		TweenService:Create(face, TweenInfo.new(0.05, Enum.EasingStyle.Quad), { Position = UDim2.fromOffset(0, lipPx - 1) }):Play()
	end)
	local function release()
		TweenService:Create(face, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0) }):Play()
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
	root.Size = UDim2.fromOffset(width, height + 20)
	root.BackgroundTransparency = 1

	-- Chunky Stud Dark Navy Panel Shell (5px black outline + bottom lip)
	local shell = Instance.new("Frame")
	shell.Name = "StudShell"
	shell.Size = UDim2.fromOffset(width, height)
	shell.Position = UDim2.fromOffset(0, 20)
	shell.BackgroundColor3 = UITheme.Colors.PanelLip
	shell.BorderSizePixel = 0
	shell.Parent = root
	Instance.new("UICorner", shell).CornerRadius = UDim.new(0, 20)
	UITheme.AddStroke(shell, UITheme.Colors.OutlineBlack, 5)

	local body = Instance.new("Frame")
	body.Name = "InnerBody"
	body.Size = UDim2.new(1, 0, 1, -7)
	body.Position = UDim2.fromOffset(0, 0)
	body.BackgroundColor3 = UITheme.Colors.PanelBody
	body.BackgroundTransparency = 0.04
	body.BorderSizePixel = 0
	body.ClipsDescendants = true
	body.Parent = shell
	Instance.new("UICorner", body).CornerRadius = UDim.new(0, 18)
	UITheme.AddStroke(body, UITheme.Colors.White, 2, 0.84)
	UITheme.AddStudTile(body, 32, 0.93)

	-- Colored Header Band with 3D lip & thick black outline
	local hdrW = math.clamp(width - 88, 176, 270)
	local hdrShell = Instance.new("Frame")
	hdrShell.Name = "HeaderRibbon"
	hdrShell.Size = UDim2.fromOffset(hdrW, 38)
	hdrShell.AnchorPoint = Vector2.new(0.5, 0)
	hdrShell.Position = UDim2.new(0.5, 0, 0, 0)
	hdrShell.BackgroundColor3 = UITheme.Colors.GlossOrangeDark
	hdrShell.BorderSizePixel = 0
	hdrShell.ZIndex = 4
	hdrShell.Parent = root
	Instance.new("UICorner", hdrShell).CornerRadius = UDim.new(0, 12)
	UITheme.AddStroke(hdrShell, UITheme.Colors.OutlineBlack, 3.5)

	local hdrFace = Instance.new("Frame")
	hdrFace.Size = UDim2.new(1, 0, 1, -4)
	hdrFace.BackgroundColor3 = UITheme.Colors.White
	hdrFace.BorderSizePixel = 0
	hdrFace.ClipsDescendants = true
	hdrFace.ZIndex = 4
	hdrFace.Parent = hdrShell
	Instance.new("UICorner", hdrFace).CornerRadius = UDim.new(0, 10)
	UITheme.AddGradient(hdrFace, headerTop or UITheme.Colors.GlossOrange, headerBot or UITheme.Colors.GlossOrangeBot, 90)
	UITheme.AddStudTile(hdrFace, 18, 0.86)

	local hdrTitle = UITheme.MakeOutlinedText(hdrFace, title, 18, UITheme.Colors.White, 3.2)
	hdrTitle.Name = "HeaderTitle"
	hdrTitle.Size = UDim2.fromScale(1, 1)
	hdrTitle.ZIndex = 5

	-- Red Square Close Button with Heavy White X
	local closeBtn = UITheme.MakeGlossyButton("Btn_Close", "X", "Red", UDim2.fromOffset(38, 38), 18)
	closeBtn.Position = UDim2.new(1, -30, 0, 2)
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
	row.Size = UDim2.fromOffset(180, sizePx + 4)
	row.BackgroundTransparency = 1

	-- Chunky Stud Tile Medallion (3px black outline + 4px darker bottom lip + stud tile)
	local medBase = Instance.new("Frame")
	medBase.Name = "Medallion"
	medBase.Size = UDim2.fromOffset(sizePx, sizePx)
	medBase.BackgroundColor3 = UITheme.Colors.OutlineBlack
	medBase.BorderSizePixel = 0
	medBase.Parent = row
	Instance.new("UICorner", medBase).CornerRadius = UDim.new(0.24, 0)
	UITheme.AddStroke(medBase, UITheme.Colors.OutlineBlack, 3.2)

	local medFace = Instance.new("Frame")
	medFace.Size = UDim2.new(1, 0, 1, -4)
	medFace.BackgroundColor3 = UITheme.Colors.White
	medFace.BorderSizePixel = 0
	medFace.ClipsDescendants = true
	medFace.Parent = medBase
	Instance.new("UICorner", medFace).CornerRadius = UDim.new(0.22, 0)
	UITheme.AddGradient(medFace, colorTop, colorBot, 90)
	UITheme.AddStudTile(medFace, 16, 0.84)

	local ico = Instance.new("ImageLabel")
	ico.Name = "Icon"
	ico.Size = UDim2.new(0.82, 0, 0.82, 0)
	ico.AnchorPoint = Vector2.new(0.5, 0.5)
	ico.Position = UDim2.fromScale(0.5, 0.5)
	ico.BackgroundTransparency = 1
	ico.ScaleType = Enum.ScaleType.Fit
	ico.Image = iconAsset
	ico.ZIndex = 2
	ico.Parent = medFace

	local val = UITheme.MakeOutlinedText(row, "0", 19, valueColor, 3)
	val.Name = "ValueLabel"
	val.Size = UDim2.new(1, -(sizePx + 10), 1, 0)
	val.Position = UDim2.fromOffset(sizePx + 10, -2)
	val.TextXAlignment = Enum.TextXAlignment.Left

	return row, val
end

function UITheme.ApplyLayout(gui: GuiObject?, spec: { Size: UDim2?, Position: UDim2?, AnchorPoint: Vector2? })
	if not gui or gui:GetAttribute("CustomLayout") == true then
		return
	end
	if spec.AnchorPoint then
		gui.AnchorPoint = spec.AnchorPoint
	end
	if spec.Size then
		gui.Size = spec.Size
	end
	if spec.Position then
		gui.Position = spec.Position
	end
end

function UITheme.EnsureSizeConstraint(gui: GuiObject?, minW: number, maxW: number, minH: number?, maxH: number?): UISizeConstraint?
	if not gui or gui:GetAttribute("CustomLayout") == true then
		return nil
	end
	local sc = gui:FindFirstChildOfClass("UISizeConstraint")
	if not sc then
		sc = Instance.new("UISizeConstraint")
		sc.Parent = gui
	end
	sc.MinSize = Vector2.new(minW, minH or 0)
	sc.MaxSize = Vector2.new(maxW, maxH or math.huge)
	return sc
end

function UITheme.ApplyStudSurface(gui: GuiObject?, style: "DarkCard" | "Pill" | "WoodPlank", strokeColor: Color3?)
	if not gui or gui:GetAttribute("CustomLayout") == true then
		return
	end
	local corner = gui:FindFirstChildOfClass("UICorner")
	if not corner then
		corner = Instance.new("UICorner")
		corner.Parent = gui
	end
	local stroke = gui:FindFirstChildOfClass("UIStroke")
	if not stroke then
		stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = gui
	end
	local grad = gui:FindFirstChildOfClass("UIGradient")
	if not grad then
		grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Parent = gui
	end
	local stud = gui:FindFirstChild("StudPattern") :: ImageLabel?

	if style == "WoodPlank" then
		gui.BackgroundColor3 = UITheme.Colors.White
		gui.BackgroundTransparency = 0
		corner.CornerRadius = UDim.new(0, 14)
		stroke.Color = strokeColor or UITheme.Colors.OutlineBlack
		stroke.Thickness = 3.5
		grad.Color = ColorSequence.new(UITheme.Colors.WoodTop, UITheme.Colors.WoodBot)
	elseif style == "Pill" then
		gui.BackgroundColor3 = UITheme.Colors.PanelBody
		gui.BackgroundTransparency = 0.06
		corner.CornerRadius = UDim.new(0, 12)
		stroke.Color = strokeColor or UITheme.Colors.OutlineBlack
		stroke.Thickness = 3
		grad.Color = ColorSequence.new(UITheme.Colors.GlassTop, UITheme.Colors.PanelBodyBot)
		if not stud then
			UITheme.AddStudTile(gui, 24, 0.93)
		end
	else
		gui.BackgroundColor3 = UITheme.Colors.PanelBody
		gui.BackgroundTransparency = 0.04
		corner.CornerRadius = UDim.new(0, 14)
		stroke.Color = strokeColor or UITheme.Colors.OutlineBlack
		stroke.Thickness = 3.5
		grad.Color = ColorSequence.new(UITheme.Colors.GlassTop, UITheme.Colors.PanelBodyBot)
		if not stud then
			UITheme.AddStudTile(gui, 24, 0.92)
		end
	end
end

function UITheme.ApplyButtonPalette(btn: TextButton?, paletteKey: GlossyColor)
	if not btn or btn:GetAttribute("CustomLayout") == true then
		return
	end
	local pal = BUTTON_PALETTES[paletteKey] or BUTTON_PALETTES.Slate
	btn.BackgroundColor3 = pal.Bevel
	local face = btn:FindFirstChild("Face")
	if face and face:IsA("GuiObject") then
		local grad = face:FindFirstChildOfClass("UIGradient")
		if grad then
			grad.Color = ColorSequence.new(pal.Top, pal.Bot)
		else
			UITheme.AddGradient(face, pal.Top, pal.Bot, 90)
		end
	end
end

function UITheme.MakeStudCircleButton(name: string, text: string, paletteKey: GlossyColor, size: UDim2, textSize: number?): (TextButton, TextLabel, Frame)
	local pal = BUTTON_PALETTES[paletteKey] or BUTTON_PALETTES.Orange

	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = size
	btn.BackgroundColor3 = pal.Bevel
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.BorderSizePixel = 0
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0.5, 0)
	UITheme.AddStroke(btn, UITheme.Colors.OutlineBlack, 4)

	local lipPx = 7
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.new(1, 0, 1, -lipPx)
	face.Position = UDim2.fromOffset(0, 0)
	face.BackgroundColor3 = UITheme.Colors.White
	face.BorderSizePixel = 0
	face.ClipsDescendants = true
	face.Parent = btn
	Instance.new("UICorner", face).CornerRadius = UDim.new(0.5, 0)
	UITheme.AddGradient(face, pal.Top, pal.Bot, 90)
	UITheme.AddStudTile(face, 20, 0.86)

	local gloss = Instance.new("Frame")
	gloss.Name = "Gloss"
	gloss.Size = UDim2.new(0.72, 0, 0.26, 0)
	gloss.AnchorPoint = Vector2.new(0.5, 0)
	gloss.Position = UDim2.new(0.5, 0, 0.08, 0)
	gloss.BackgroundColor3 = UITheme.Colors.White
	gloss.BackgroundTransparency = 0.65
	gloss.BorderSizePixel = 0
	gloss.ZIndex = 2
	gloss.Parent = face
	Instance.new("UICorner", gloss).CornerRadius = UDim.new(0.5, 0)

	local lbl = UITheme.MakeOutlinedText(face, text, textSize or 18, UITheme.Colors.White, 3)
	lbl.Name = "Label"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.TextWrapped = true
	lbl.ZIndex = 3

	btn.MouseButton1Down:Connect(function()
		Sfx.play("ui_click", nil, 0.08)
		TweenService:Create(face, TweenInfo.new(0.05, Enum.EasingStyle.Quad), { Position = UDim2.fromOffset(0, lipPx - 1) }):Play()
	end)
	local function release()
		TweenService:Create(face, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0) }):Play()
	end
	btn.MouseButton1Up:Connect(release)
	btn.MouseLeave:Connect(release)

	return btn, lbl, face
end

return UITheme
