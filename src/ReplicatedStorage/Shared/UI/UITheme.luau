--!strict
-- UITheme (AR-5 / Option A — Modern Maritime Glass, Vanta-Led):
-- DeepSea dark-navy translucent maritime panels + warm brass/gold accents for ship/port,
-- preserving 100% backward-compatible token names across all scripts.

local UITheme = {}

UITheme.Colors = {
	-- Modern Maritime Glass (DeepSea) Panel & Ink Tokens
	PanelBody = Color3.fromRGB(11, 44, 72),
	PanelBodyBot = Color3.fromRGB(5, 20, 38),
	PanelLip = Color3.fromRGB(0, 4, 10),
	OutlineBlack = Color3.fromRGB(0, 4, 10),

	-- Translucent Glass & Brass Accent Tokens (100% compatible aliases)
	GlassTop = Color3.fromRGB(16, 56, 88),
	GlassBottom = Color3.fromRGB(7, 26, 48),
	GlassBevel = Color3.fromRGB(0, 8, 18),
	CardWhite = Color3.fromRGB(255, 255, 255),
	OceanBlue = Color3.fromRGB(20, 125, 240),
	HeaderTop = Color3.fromRGB(120, 215, 255),
	HeaderBot = Color3.fromRGB(20, 125, 240),
	SkyFill = Color3.fromRGB(120, 215, 255),
	SkyFillBot = Color3.fromRGB(20, 125, 240),
	TrackNavy = Color3.fromRGB(0, 6, 14),
	GoldTrim = Color3.fromRGB(238, 198, 98),
	GoldDark = Color3.fromRGB(142, 98, 24),
	InkNavy = Color3.fromRGB(18, 18, 18),
	MutedSlate = Color3.fromRGB(176, 208, 228),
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

-- Option A (Modern Maritime Glass — Vanta-Led) surface tokens for V2.6 StarterGui rebuild
UITheme.Glass = table.freeze({
	PanelTransparencyTop = 0.08,
	PanelTransparencyBot = 0.03,
	EdgeInColor = Color3.fromRGB(150, 225, 255),
	EdgeInTransparency = 0.50,
	CardColor = Color3.fromRGB(0, 10, 22),
	CardTransparency = 0.45,
	BrassAccent = Color3.fromRGB(238, 198, 98),
})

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
		-- Single Source of Truth for 4-slot hotbar (Tool | Weapon | Rod | FishBag)
		Slots = {
			Regular = {
				Tool = { Size = UDim2.fromOffset(192, 54), Pos = UDim2.new(0.5, -206, 1, -12) },
				Weapon = { Size = UDim2.fromOffset(132, 54), Pos = UDim2.new(0.5, -36, 1, -12) },
				Rod = { Size = UDim2.fromOffset(118, 54), Pos = UDim2.new(0.5, 96, 1, -12) },
				FishBag = { Size = UDim2.fromOffset(108, 54), Pos = UDim2.new(0.5, 216, 1, -12) },
			},
			Compact = {
				Tool = { Size = UDim2.fromOffset(144, 48), Pos = UDim2.new(0.5, -158, 1, -10) },
				Weapon = { Size = UDim2.fromOffset(104, 48), Pos = UDim2.new(0.5, -28, 1, -10) },
				Rod = { Size = UDim2.fromOffset(96, 48), Pos = UDim2.new(0.5, 78, 1, -10) },
				FishBag = { Size = UDim2.fromOffset(88, 48), Pos = UDim2.new(0.5, 176, 1, -10) },
			},
		},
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

return UITheme
