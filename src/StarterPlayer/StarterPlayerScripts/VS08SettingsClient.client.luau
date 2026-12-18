--!strict
-- VS08SettingsClient: Binds to physical StarterGui.VS08_SettingsHUD and VS02_RouteHUD.Btn_Settings
-- Provides accessibility & performance toggles: Shake Scale (0/50/100%), Reduce Flashing (WCAG),
-- Mobile Low-Settings (drops shadows/rain while preserving 3D highlights & icons), and SFX Volume.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared:WaitForChild("Sfx"))
local UIManager = require(Shared:WaitForChild("UIManager"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local settingsGui = playerGui:WaitForChild("VS08_SettingsHUD", 15) :: ScreenGui
local routeGui = playerGui:WaitForChild("VS02_RouteHUD", 15) :: ScreenGui
UIManager.RegisterScreenGui(settingsGui)

local modal = settingsGui:WaitForChild("SettingsModal") :: Frame
local closeBtn = modal:WaitForChild("Btn_Close") :: TextButton
local body = modal:WaitForChild("InnerBody") :: Frame

local shakeBtn = body:WaitForChild("Btn_Shake") :: TextButton
local flashBtn = body:WaitForChild("Btn_Flash") :: TextButton
local gfxBtn = body:WaitForChild("Btn_LowGfx") :: TextButton
local sfxBtn = body:WaitForChild("Btn_SfxVol") :: TextButton
local openBtn = routeGui:WaitForChild("Btn_Settings") :: TextButton

local shakeLevels = { 1.0, 0.5, 0.0 }
local shakeIdx = 1
local reduceFlashing = false
local lowSettings = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local sfxLevels = { 1.0, 0.5, 0.0 }
local sfxIdx = 1

local function applySettings()
	local shakeVal = shakeLevels[shakeIdx]
	localPlayer:SetAttribute("VS08_ShakeScale", shakeVal)
	localPlayer:SetAttribute("VS08_ReduceFlashing", reduceFlashing)
	localPlayer:SetAttribute("VS08_LowSettings", lowSettings)

	Lighting.GlobalShadows = not lowSettings

	local sfxVol = sfxLevels[sfxIdx]
	localPlayer:SetAttribute("VS08_SfxVolume", sfxVol)
	local grp = SoundService:FindFirstChild("SfxGroup")
	if grp and grp:IsA("SoundGroup") then
		grp.Volume = sfxVol
	end

	local function setBtnLabel(btn: TextButton, txt: string, activeCol: Color3)
		local lbl = btn:FindFirstChild("Label")
		if lbl and lbl:IsA("TextLabel") then
			lbl.Text = txt
		end
		btn.BackgroundColor3 = activeCol
	end

	setBtnLabel(shakeBtn, string.format("CAMERA SHAKE: %d%%", math.floor(shakeVal * 100)),
		if shakeVal > 0 then Color3.fromRGB(48, 162, 232) else Color3.fromRGB(96, 102, 118))
	setBtnLabel(flashBtn, if reduceFlashing then "REDUCE FLASHING: ON" else "REDUCE FLASHING: OFF",
		if reduceFlashing then Color3.fromRGB(58, 198, 112) else Color3.fromRGB(96, 102, 118))
	setBtnLabel(gfxBtn, if lowSettings then "LOW GRAPHICS: ON" else "LOW GRAPHICS: OFF",
		if lowSettings then Color3.fromRGB(58, 198, 112) else Color3.fromRGB(96, 102, 118))
	setBtnLabel(sfxBtn, string.format("SFX VOLUME: %d%%", math.floor(sfxVol * 100)),
		if sfxVol > 0 then Color3.fromRGB(246, 168, 42) else Color3.fromRGB(96, 102, 118))
end

local function setOpen(open: boolean)
	modal.Visible = open
	if open then
		UIManager.NotifyModalOpened("Settings")
	else
		UIManager.NotifyModalClosed("Settings")
	end
end

UIManager.RegisterModal("Settings", function()
	modal.Visible = false
end)

openBtn.Activated:Connect(function()
	Sfx.play("ui_click", nil, 0.05)
	setOpen(not modal.Visible)
end)

closeBtn.Activated:Connect(function()
	Sfx.play("ui_click", nil, 0.05)
	setOpen(false)
end)

shakeBtn.Activated:Connect(function()
	Sfx.play("ui_click", nil, 0.05)
	shakeIdx = (shakeIdx % #shakeLevels) + 1
	applySettings()
end)

flashBtn.Activated:Connect(function()
	Sfx.play("ui_click", nil, 0.05)
	reduceFlashing = not reduceFlashing
	applySettings()
end)

gfxBtn.Activated:Connect(function()
	Sfx.play("ui_click", nil, 0.05)
	lowSettings = not lowSettings
	applySettings()
end)

sfxBtn.Activated:Connect(function()
	Sfx.play("ui_click", nil, 0.05)
	sfxIdx = (sfxIdx % #sfxLevels) + 1
	applySettings()
end)

UserInputService.InputBegan:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.Escape and modal.Visible then
		setOpen(false)
	end
end)

applySettings()
