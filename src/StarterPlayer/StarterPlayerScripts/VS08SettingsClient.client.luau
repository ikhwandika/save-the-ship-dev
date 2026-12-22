--!strict
-- VS08SettingsClient: Binds to physical StarterGui.VS08_SettingsHUD (Chunky Stud UITheme)
-- and VS02_RouteHUD.Btn_Settings. Supports Shake Scale (0/50/100%), Reduce Flashing (WCAG),
-- Mobile Low-Settings (drops shadows/rain while preserving 3D highlights & icons), and SFX Volume.

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Localization = require(Shared:WaitForChild("Localization"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local UIManager = require(Shared:WaitForChild("UIManager"))
local UITheme = require(Shared:WaitForChild("UITheme"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local settingsGuiInst = playerGui:WaitForChild("VS08_SettingsHUD", 15)
local routeGuiInst = playerGui:WaitForChild("VS02_RouteHUD", 15)
if not (settingsGuiInst and settingsGuiInst:IsA("ScreenGui") and routeGuiInst and routeGuiInst:IsA("ScreenGui")) then
	warn("[VS08SettingsClient] Missing VS08_SettingsHUD or VS02_RouteHUD; aborting UI bind.")
	return
end
local settingsGui = settingsGuiInst
local routeGui = routeGuiInst
UIManager.RegisterScreenGui(settingsGui)

local dimBackdrop = settingsGui:WaitForChild("DimBackdrop") :: TextButton
local modal = settingsGui:WaitForChild("SettingsModal") :: Frame
local modalScale = modal:WaitForChild("ModalScale") :: UIScale
local closeBtn = modal:WaitForChild("Btn_Close") :: TextButton
local rawButtonList = modal:FindFirstChild("ButtonList", true) :: GuiObject

-- Upgrade ButtonList into a clean ScrollingFrame so 5+ settings buttons never overflow on PC or Mobile
local buttonList: GuiObject = rawButtonList
if rawButtonList:IsA("Frame") and rawButtonList.Parent then
	local sf = Instance.new("ScrollingFrame")
	sf.Name = "ButtonList"
	sf.Position = rawButtonList.Position
	sf.Size = rawButtonList.Size
	sf.AnchorPoint = rawButtonList.AnchorPoint
	sf.BackgroundTransparency = 1
	sf.BorderSizePixel = 0
	sf.ClipsDescendants = true
	sf.ScrollingDirection = Enum.ScrollingDirection.Y
	sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sf.CanvasSize = UDim2.new(0, 0, 0, 0)
	sf.ScrollBarThickness = 6
	sf.ScrollBarImageColor3 = Color3.fromRGB(220, 232, 250)
	sf.ScrollBarImageTransparency = 0.25
	sf.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
	sf.ZIndex = rawButtonList.ZIndex
	sf.Parent = rawButtonList.Parent

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = sf

	for _, child in ipairs(rawButtonList:GetChildren()) do
		child.Parent = sf
	end
	rawButtonList:Destroy()
	buttonList = sf
end

local shakeBtn = buttonList:WaitForChild("Btn_Shake") :: TextButton
local flashBtn = buttonList:WaitForChild("Btn_Flash") :: TextButton
local gfxBtn = buttonList:WaitForChild("Btn_LowGfx") :: TextButton
local sfxBtn = buttonList:WaitForChild("Btn_SfxVol") :: TextButton
local openBtn = routeGui:WaitForChild("Btn_Settings") :: TextButton

-- Create Language Toggle (EN / ID) cleanly inside ButtonList using the same Stud style
local langBtn = buttonList:FindFirstChild("Btn_Language") :: TextButton?
if not langBtn then
	local cloned = sfxBtn:Clone()
	cloned.Name = "Btn_Language"
	cloned.LayoutOrder = (sfxBtn.LayoutOrder or 4) + 1
	cloned.Parent = buttonList
	langBtn = cloned
end

-- Wire explicit Gamepad focus chain inside modal
shakeBtn.NextSelectionDown = flashBtn
flashBtn.NextSelectionUp = shakeBtn
flashBtn.NextSelectionDown = gfxBtn
gfxBtn.NextSelectionUp = flashBtn
gfxBtn.NextSelectionDown = sfxBtn
sfxBtn.NextSelectionUp = gfxBtn
if langBtn then
	sfxBtn.NextSelectionDown = langBtn
	langBtn.NextSelectionUp = sfxBtn
	langBtn.NextSelectionDown = closeBtn
	closeBtn.NextSelectionUp = langBtn
else
	sfxBtn.NextSelectionDown = closeBtn
	closeBtn.NextSelectionUp = sfxBtn
end

local function bindStudMotion(btn: TextButton, lipPx: number)
	local face = btn:FindFirstChild("Face")
	local pop = btn:FindFirstChild("PopScale") :: UIScale?
	local function setScale(s: number, dur: number, style: Enum.EasingStyle)
		if not pop then return end
		if GuiService.ReducedMotionEnabled then
			pop.Scale = 1
			return
		end
		TweenService:Create(pop, TweenInfo.new(dur, style, Enum.EasingDirection.Out), { Scale = s }):Play()
	end
	btn.MouseEnter:Connect(function()
		setScale(1.04, 0.12, Enum.EasingStyle.Quad)
	end)
	btn.MouseButton1Down:Connect(function()
		Sfx.play("ui_click", nil, 0.06)
		setScale(0.94, 0.06, Enum.EasingStyle.Quad)
		if face and face:IsA("Frame") then
			TweenService:Create(face, TweenInfo.new(0.05, Enum.EasingStyle.Quad), { Position = UDim2.fromOffset(0, lipPx) }):Play()
		end
	end)
	local function release(hovering: boolean)
		setScale(if hovering then 1.03 else 1.0, 0.14, Enum.EasingStyle.Back)
		if face and face:IsA("Frame") then
			TweenService:Create(face, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0) }):Play()
		end
	end
	btn.MouseButton1Up:Connect(function() release(true) end)
	btn.MouseLeave:Connect(function() release(false) end)
end

bindStudMotion(openBtn, 5)
bindStudMotion(closeBtn, 4)
bindStudMotion(shakeBtn, 5)
bindStudMotion(flashBtn, 5)
bindStudMotion(gfxBtn, 5)
bindStudMotion(sfxBtn, 5)
if langBtn then
	bindStudMotion(langBtn, 5)
end

local shakeLevels = { 1.0, 0.5, 0.0 }
local shakeIdx = 1
local reduceFlashing = false
local lowSettings = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local sfxLevels = { 1.0, 0.5, 0.0 }
local sfxIdx = 1

local SLATE_TOP = Color3.fromRGB(162, 176, 204)
local SLATE_BOT = Color3.fromRGB(96, 106, 130)
local SLATE_LIP = Color3.fromRGB(54, 62, 82)

local function styleStudButton(btn: TextButton, txt: string, topCol: Color3, botCol: Color3, lipCol: Color3)
	btn.BackgroundColor3 = lipCol
	local face = btn:FindFirstChild("Face")
	if face then
		local grad = face:FindFirstChild("FaceGradient")
		if grad and grad:IsA("UIGradient") then
			grad.Color = ColorSequence.new(topCol, botCol)
		end
		local lbl = face:FindFirstChild("Label")
		if lbl and lbl:IsA("TextLabel") then
			lbl.Text = txt
		end
	end
end

local function applySettings()
	local shakeVal = shakeLevels[shakeIdx]
	localPlayer:SetAttribute("VS08_ShakeScale", shakeVal)
	localPlayer:SetAttribute("VS08_ReduceFlashing", reduceFlashing)
	localPlayer:SetAttribute("VS08_LowSettings", lowSettings)

	Lighting.GlobalShadows = not lowSettings
	Lighting.ShadowSoftness = if lowSettings then 0 else 0.35
	Lighting.EnvironmentSpecularScale = if lowSettings then 0 else 0.90
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then bloom.Enabled = not lowSettings end
	local sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if sunRays then sunRays.Enabled = not lowSettings end
	local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if dof then dof.Enabled = not lowSettings end
	local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then clouds.Enabled = not lowSettings end

	local sfxVol = sfxLevels[sfxIdx]
	localPlayer:SetAttribute("VS08_SfxVolume", sfxVol)
	local grp = SoundService:FindFirstChild("SfxGroup")
	if grp and grp:IsA("SoundGroup") then
		grp.Volume = sfxVol
	end

	if shakeVal > 0 then
		styleStudButton(shakeBtn, Localization.T("SET_SHAKE_PCT", math.floor(shakeVal * 100)),
			UITheme.Colors.GlossBlue, UITheme.Colors.GlossBlueBot, UITheme.Colors.GlossBlueDark)
	else
		styleStudButton(shakeBtn, Localization.T("SET_SHAKE_OFF"), SLATE_TOP, SLATE_BOT, SLATE_LIP)
	end

	if reduceFlashing then
		styleStudButton(flashBtn, Localization.T("SET_FLASH_ON"),
			UITheme.Colors.GlossGreen, UITheme.Colors.GlossGreenBot, UITheme.Colors.GlossGreenDark)
	else
		styleStudButton(flashBtn, Localization.T("SET_FLASH_OFF"), SLATE_TOP, SLATE_BOT, SLATE_LIP)
	end

	if lowSettings then
		styleStudButton(gfxBtn, Localization.T("SET_GFX_ON"),
			UITheme.Colors.GlossGreen, UITheme.Colors.GlossGreenBot, UITheme.Colors.GlossGreenDark)
	else
		styleStudButton(gfxBtn, Localization.T("SET_GFX_OFF"), SLATE_TOP, SLATE_BOT, SLATE_LIP)
	end

	if sfxVol > 0 then
		styleStudButton(sfxBtn, Localization.T("SET_SFX_PCT", math.floor(sfxVol * 100)),
			UITheme.Colors.GlossOrange, UITheme.Colors.GlossOrangeBot, UITheme.Colors.GlossOrangeDark)
	else
		styleStudButton(sfxBtn, Localization.T("SET_SFX_MUTE"), SLATE_TOP, SLATE_BOT, SLATE_LIP)
	end

	if langBtn then
		styleStudButton(langBtn, Localization.T("SET_LANG"),
			UITheme.Colors.GlossBlue, UITheme.Colors.GlossBlueBot, UITheme.Colors.GlossBlueDark)
	end
	local hdr = modal:FindFirstChild("HeaderTitle", true)
	if hdr and hdr:IsA("TextLabel") then
		hdr.Text = Localization.T("HDR_SETTINGS")
	end
	UITheme.ApplyLayout(openBtn, { Size = UITheme.Layout.TopRight.SettingsBtnSize })
	for _, desc in ipairs(openBtn:GetDescendants()) do
		if desc:IsA("ImageLabel") and desc.Name ~= "StudPattern" then
			desc.Visible = false
		end
	end
	local openLbl = openBtn:FindFirstChild("Label", true)
	if openLbl and openLbl:IsA("TextLabel") then
		openLbl.Text = UITheme.Layout.TopRight.SettingsIconText
		openLbl.TextSize = 22
		openLbl.Position = UDim2.fromOffset(0, -1)
		openLbl.Size = UDim2.fromScale(1, 1)
	end
end

if langBtn then
	langBtn.Activated:Connect(function()
		Localization.ToggleLang()
		applySettings()
	end)
end

local function setOpen(open: boolean)
	if open then
		dimBackdrop.Visible = true
		modal.Visible = true
		UIManager.NotifyModalOpened("Settings")
		if GuiService.ReducedMotionEnabled then
			modalScale.Scale = 1.0
		else
			modalScale.Scale = 0.85
			TweenService:Create(modalScale, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
		end
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = shakeBtn
		end
	else
		dimBackdrop.Visible = false
		UIManager.NotifyModalClosed("Settings")
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(modal) then
			GuiService.SelectedObject = nil
		end
		if GuiService.ReducedMotionEnabled then
			modal.Visible = false
		else
			TweenService:Create(modalScale, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.88 }):Play()
			task.delay(0.16, function()
				if not dimBackdrop.Visible then
					modal.Visible = false
				end
			end)
		end
	end
end

UIManager.RegisterModal("Settings", function()
	dimBackdrop.Visible = false
	modal.Visible = false
end)

openBtn.Activated:Connect(function()
	setOpen(not modal.Visible)
end)
closeBtn.Activated:Connect(function()
	setOpen(false)
end)
dimBackdrop.Activated:Connect(function()
	setOpen(false)
end)

shakeBtn.Activated:Connect(function()
	shakeIdx = (shakeIdx % #shakeLevels) + 1
	applySettings()
end)
flashBtn.Activated:Connect(function()
	reduceFlashing = not reduceFlashing
	applySettings()
end)
gfxBtn.Activated:Connect(function()
	lowSettings = not lowSettings
	applySettings()
end)
sfxBtn.Activated:Connect(function()
	sfxIdx = (sfxIdx % #sfxLevels) + 1
	applySettings()
end)

UserInputService.InputBegan:Connect(function(input: InputObject)
	if (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) and modal.Visible then
		setOpen(false)
	end
end)

applySettings()
