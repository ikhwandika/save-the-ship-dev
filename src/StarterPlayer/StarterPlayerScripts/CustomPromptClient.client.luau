--!strict
-- CustomPromptClient: Sleek animated Custom ProximityPrompt UI (replaces bulky default Roblox prompt).
-- Automatically hides all prompts while a repair mini-game is active (VS05_RepairLoop ~= "").
-- Supports PC key badge [E]/[F] + Mobile Tap, Hold fill progress bar, and live EN/ID Localization.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Localization = require(Shared:WaitForChild("Localization"))
local UITheme = require(Shared:WaitForChild("UITheme"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local activePrompts: { [ProximityPrompt]: { Gui: BillboardGui, Scale: UIScale, HoldFill: Frame, Holding: boolean, HoldStart: number, ConnAct: RBXScriptConnection?, ConnObj: RBXScriptConnection? } } = {}

local function isInMiniGame(): boolean
	return tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= ""
end

local function isTouchInput(): boolean
	return UserInputService.TouchEnabled or UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function enforceCustomStyle(pr: ProximityPrompt)
	if pr.Style ~= Enum.ProximityPromptStyle.Custom then
		pr.Style = Enum.ProximityPromptStyle.Custom
	end
end

-- Convert existing & newly streamed ProximityPrompts to Custom style
for _, desc in ipairs(workspace:GetDescendants()) do
	if desc:IsA("ProximityPrompt") then
		enforceCustomStyle(desc)
	end
end
workspace.DescendantAdded:Connect(function(desc)
	if desc:IsA("ProximityPrompt") then
		enforceCustomStyle(desc)
	end
end)

local function removePromptUI(pr: ProximityPrompt)
	local entry = activePrompts[pr]
	if not entry then return end
	activePrompts[pr] = nil
	if entry.ConnAct then entry.ConnAct:Disconnect() end
	if entry.ConnObj then entry.ConnObj:Disconnect() end
	local gui = entry.Gui
	TweenService:Create(entry.Scale, TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.01 }):Play()
	task.delay(0.11, function()
		if gui.Parent then gui:Destroy() end
	end)
end

local function createPromptUI(pr: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	removePromptUI(pr)
	if isInMiniGame() then return end

	local adornee = pr.Parent
	if not (adornee and (adornee:IsA("BasePart") or adornee:IsA("Attachment") or adornee:IsA("Model"))) then
		return
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "VS08_CustomPrompt"
	bb.Adornee = adornee
	bb.Size = UDim2.fromOffset(210, 52)
	bb.StudsOffset = Vector3.new(0, 2.2, 0)
	bb.AlwaysOnTop = true
	bb.Active = true
	bb.ResetOnSpawn = false
	bb.Parent = playerGui

	local card = Instance.new("TextButton")
	card.Name = "Card"
	card.Size = UDim2.fromScale(1, 1)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.BorderSizePixel = 0
	card.Text = ""
	card.AutoButtonColor = false
	card.Parent = bb
	card.BackgroundColor3 = UITheme.Colors.PanelBody
	card.BackgroundTransparency = 0.06
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 12)
	UITheme.AddStroke(card, UITheme.Colors.GlossGold, 2.5)
	UITheme.AddStudTile(card, 24, 0.92)

	local scale = Instance.new("UIScale")
	scale.Scale = 0.65
	scale.Parent = card
	TweenService:Create(scale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()

	-- Animated Hold Fill Bar along bottom edge
	local holdTrack = Instance.new("Frame")
	holdTrack.Size = UDim2.new(1, -12, 0, 4)
	holdTrack.AnchorPoint = Vector2.new(0.5, 1)
	holdTrack.Position = UDim2.new(0.5, 0, 1, -4)
	holdTrack.BackgroundColor3 = Color3.fromRGB(36, 44, 62)
	holdTrack.BorderSizePixel = 0
	holdTrack.Parent = card
	Instance.new("UICorner", holdTrack).CornerRadius = UDim.new(1, 0)
	local holdFill = Instance.new("Frame")
	holdFill.Size = UDim2.fromScale(0, 1)
	holdFill.BackgroundColor3 = UITheme.Colors.GlossGold
	holdFill.BorderSizePixel = 0
	holdFill.Parent = holdTrack
	Instance.new("UICorner", holdFill).CornerRadius = UDim.new(1, 0)

	-- Key Badge (Left)
	local keyBox = Instance.new("Frame")
	keyBox.Size = UDim2.fromOffset(34, 34)
	keyBox.AnchorPoint = Vector2.new(0, 0.5)
	keyBox.Position = UDim2.new(0, 8, 0.5, -2)
	keyBox.BackgroundColor3 = UITheme.Colors.GlossGoldBot
	keyBox.BorderSizePixel = 0
	keyBox.Parent = card
	Instance.new("UICorner", keyBox).CornerRadius = UDim.new(0, 8)
	UITheme.AddStroke(keyBox, UITheme.Colors.OutlineBlack, 2)

	local keyText = if inputType == Enum.ProximityPromptInputType.Touch or isTouchInput()
		then "TAP"
		else (pr.KeyboardKeyCode.Name ~= "Unknown" and pr.KeyboardKeyCode.Name or "E")
	local keyLbl = UITheme.MakeOutlinedText(keyBox, keyText, if #keyText > 1 then 11 else 18, UITheme.Colors.White, 2)
	keyLbl.Size = UDim2.fromScale(1, 1)

	-- Action + Object Labels
	local actLbl = UITheme.MakeOutlinedText(card, "", 15, UITheme.Colors.White, 2)
	actLbl.Size = UDim2.new(1, -56, 0, 20)
	actLbl.Position = UDim2.fromOffset(48, 6)
	actLbl.TextXAlignment = Enum.TextXAlignment.Left
	actLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local objLbl = Instance.new("TextLabel")
	objLbl.Size = UDim2.new(1, -56, 0, 14)
	objLbl.Position = UDim2.fromOffset(48, 26)
	objLbl.BackgroundTransparency = 1
	objLbl.Font = UITheme.Fonts.Body
	objLbl.TextSize = 11
	objLbl.TextColor3 = UITheme.Colors.MutedSlate
	objLbl.TextXAlignment = Enum.TextXAlignment.Left
	objLbl.TextTruncate = Enum.TextTruncate.AtEnd
	objLbl.Parent = card

	local function refreshText()
		local origAct = pr:GetAttribute("VS08_OrigAction")
		local origObj = pr:GetAttribute("VS08_OrigObject")
		local actStr = if type(origAct) == "string" then origAct else pr.ActionText
		local objStr = if type(origObj) == "string" then origObj else pr.ObjectText
		actLbl.Text = Localization.TranslateText(actStr)
		objLbl.Text = Localization.TranslateText(objStr)
	end
	refreshText()

	-- Click/Tap support on the custom prompt card!
	card.InputBegan:Connect(function(inp: InputObject)
		if inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1 then
			TweenService:Create(scale, TweenInfo.new(0.06, Enum.EasingStyle.Quad), { Scale = 0.92 }):Play()
			pr:InputHoldBegin()
		end
	end)
	card.InputEnded:Connect(function(inp: InputObject)
		if inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1 then
			TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
			pr:InputHoldEnd()
		end
	end)

	local cAct = pr:GetPropertyChangedSignal("ActionText"):Connect(refreshText)
	local cObj = pr:GetPropertyChangedSignal("ObjectText"):Connect(refreshText)

	activePrompts[pr] = {
		Gui = bb,
		Scale = scale,
		HoldFill = holdFill,
		Holding = false,
		HoldStart = 0,
		ConnAct = cAct,
		ConnObj = cObj,
	}
end

ProximityPromptService.PromptShown:Connect(function(pr, inputType)
	enforceCustomStyle(pr)
	createPromptUI(pr, inputType)
end)
ProximityPromptService.PromptHidden:Connect(function(pr)
	removePromptUI(pr)
end)
ProximityPromptService.PromptButtonHoldBegan:Connect(function(pr)
	local entry = activePrompts[pr]
	if entry then
		entry.Holding = true
		entry.HoldStart = os.clock()
		TweenService:Create(entry.Scale, TweenInfo.new(0.08, Enum.EasingStyle.Quad), { Scale = 0.94 }):Play()
	end
end)
ProximityPromptService.PromptButtonHoldEnded:Connect(function(pr)
	local entry = activePrompts[pr]
	if entry then
		entry.Holding = false
		entry.HoldFill.Size = UDim2.fromScale(0, 1)
		TweenService:Create(entry.Scale, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	end
end)

-- Hide all prompts immediately while inside a mini-game!
localPlayer:GetAttributeChangedSignal("VS05_RepairLoop"):Connect(function()
	local active = isInMiniGame()
	ProximityPromptService.Enabled = not active
	if active then
		for pr in pairs(activePrompts) do
			removePromptUI(pr)
		end
	end
end)

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	for pr, entry in pairs(activePrompts) do
		if entry.Holding and pr.HoldDuration > 0 then
			local pct = math.clamp((now - entry.HoldStart) / pr.HoldDuration, 0, 1)
			entry.HoldFill.Size = UDim2.fromScale(pct, 1)
		end
	end
end)
