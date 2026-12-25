--!strict
-- CustomPromptClient: Sleek animated Custom ProximityPrompt UI (replaces bulky default Roblox prompt).
-- Automatically hides all prompts while a repair mini-game is active (VS05_RepairLoop ~= "").
-- Supports PC key badge [E]/[F] + Mobile Tap, Hold fill progress bar, and live EN/ID Localization.

local Controller = {}
local _started = false

function Controller.Start()
	if _started then
		return
	end
	_started = true

	local Players = game:GetService("Players")
	local ProximityPromptService = game:GetService("ProximityPromptService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local TweenService = game:GetService("TweenService")
	local UserInputService = game:GetService("UserInputService")

	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local Core = Shared:WaitForChild("Core")
	local CameraInputController = require(Core:WaitForChild("CameraInputController"))
	local Localization = require(Shared:WaitForChild("UI"):WaitForChild("Localization"))
	local UIManager = require(Shared:WaitForChild("UI"):WaitForChild("UIManager"))
	local UITheme = require(Shared:WaitForChild("UI"):WaitForChild("UITheme"))

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	local activePrompts: { [ProximityPrompt]: { Gui: BillboardGui, Scale: UIScale, HoldFill: Frame, Holding: boolean, HoldStart: number, ConnAct: RBXScriptConnection?, ConnObj: RBXScriptConnection? } } = {}

	local function isInMiniGame(): boolean
		return tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= ""
	end

	local function isTouchInput(): boolean
		return CameraInputController.IsTouchInput()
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

		local promptTemplate = playerGui:FindFirstChild("VS08_CustomPromptTemplate")
		if not (promptTemplate and promptTemplate:IsA("BillboardGui")) then
			return
		end

		local bb = promptTemplate:Clone()
		bb.Name = "VS08_CustomPrompt"
		bb.Adornee = adornee
		bb.Enabled = true

		local card = bb:FindFirstChild("Card")
		local scale = if card then card:FindFirstChild("CardScale") else nil
		local holdTrack = if card then card:FindFirstChild("HoldTrack") else nil
		local holdFill = if holdTrack then holdTrack:FindFirstChild("HoldFill") else nil
		local keyBox = if card then card:FindFirstChild("KeyBox") else nil
		local keyLbl = if keyBox then keyBox:FindFirstChild("KeyLabel") else nil
		local actLbl = if card then card:FindFirstChild("ActionLabel") else nil
		local objLbl = if card then card:FindFirstChild("ObjectLabel") else nil
		if not (
			card and card:IsA("TextButton")
			and scale and scale:IsA("UIScale")
			and holdFill and holdFill:IsA("Frame")
			and keyLbl and keyLbl:IsA("TextLabel")
			and actLbl and actLbl:IsA("TextLabel")
			and objLbl and objLbl:IsA("TextLabel")
		) then
			bb:Destroy()
			return
		end

		bb.Parent = playerGui
		scale.Scale = 0.65
		TweenService:Create(scale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
		holdFill.Size = UDim2.fromScale(0, 1)

		local keyText = if inputType == Enum.ProximityPromptInputType.Touch or isTouchInput()
			then "TAP"
			elseif inputType == Enum.ProximityPromptInputType.Gamepad or CameraInputController.IsGamepadInput() then (
				if pr.GamepadKeyCode == Enum.KeyCode.ButtonX then "X"
				elseif pr.GamepadKeyCode == Enum.KeyCode.ButtonA then "A"
				elseif pr.GamepadKeyCode == Enum.KeyCode.ButtonY then "Y"
				elseif pr.GamepadKeyCode == Enum.KeyCode.ButtonB then "B"
				elseif pr.GamepadKeyCode.Name ~= "Unknown" then pr.GamepadKeyCode.Name
				else "X"
			)
			else (pr.KeyboardKeyCode.Name ~= "Unknown" and pr.KeyboardKeyCode.Name or "E")
		keyLbl.Text = keyText
		keyLbl.TextSize = if #keyText > 1 then 11 else 18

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

	-- Hide all prompts immediately while inside a mini-game (never blindly re-enable during cutscene/helm/lifeboat/modal)
	local function syncPromptEnabled()
		if isInMiniGame() then
			ProximityPromptService.Enabled = false
			for pr in pairs(activePrompts) do
				removePromptUI(pr)
			end
			return
		end
		local inCutscene = localPlayer:GetAttribute("VS07_CutsceneActive") == true
		local isHelm = localPlayer:GetAttribute("VS02_IsHelmsman") == true
		local inLifeboat = localPlayer:GetAttribute("VS07_InLifeboat") == true
		if not inCutscene and not isHelm and not inLifeboat and not UIManager.IsAnyModalOpen() then
			ProximityPromptService.Enabled = true
		end
	end

	localPlayer:GetAttributeChangedSignal("VS05_RepairLoop"):Connect(syncPromptEnabled)
	localPlayer:GetAttributeChangedSignal("VS07_CutsceneActive"):Connect(syncPromptEnabled)
	localPlayer:GetAttributeChangedSignal("VS02_IsHelmsman"):Connect(syncPromptEnabled)
	localPlayer:GetAttributeChangedSignal("VS07_InLifeboat"):Connect(syncPromptEnabled)
	UIManager.OnModalStateChanged(function(isOpen: boolean)
		if not isOpen then
			syncPromptEnabled()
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

end

return Controller
