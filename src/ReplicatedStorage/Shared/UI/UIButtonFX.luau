--!strict
-- UIButtonFX (R1): Shared Stud Button Press, Hover/Pop Scale, & Timed Toast helper.
-- Consolidates duplicate button animation & toast logic across Gameplay & Lobby client scripts.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared:WaitForChild("Audio"):WaitForChild("Sfx"))

local UIButtonFX = {}

local _toastTokens: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any

export type StudPressOpts = {
	LipPx: number?,
	PlaySfx: boolean?,
	SfxVolume: number?,
}

export type StudMotionOpts = {
	LipPx: number?,
	PlaySfx: boolean?,
	SfxVolume: number?,
	HoverScale: number?,
	PressScale: number?,
	CheckActive: boolean?,
	UsePopScaleChild: boolean?,
}

function UIButtonFX.PopScale(gui: GuiObject, scale: number?, dur: number?, style: Enum.EasingStyle?)
	local sc = gui:FindFirstChild("PopScale") :: UIScale?
	if not sc then
		sc = gui:FindFirstChildOfClass("UIScale")
	end
	if not sc then
		sc = Instance.new("UIScale")
		sc.Name = "PopScale"
		sc.Parent = gui
	end
	if GuiService.ReducedMotionEnabled then
		(sc :: UIScale).Scale = 1
		return
	end
	TweenService:Create(
		sc :: UIScale,
		TweenInfo.new(dur or 0.14, style or Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = scale or 1 }
	):Play()
end

function UIButtonFX.BindStudPress(btn: TextButton, opts: StudPressOpts?)
	local face = btn:FindFirstChild("Face")
	if not (face and face:IsA("Frame")) then
		return
	end
	local lipPx = if opts and opts.LipPx then opts.LipPx else 5
	local playSfx = if opts and opts.PlaySfx ~= nil then opts.PlaySfx else false
	local sfxVol = if opts and opts.SfxVolume then opts.SfxVolume else 0.08

	btn.MouseButton1Down:Connect(function()
		if playSfx then
			Sfx.play("ui_click", nil, sfxVol)
		end
		TweenService:Create(face, TweenInfo.new(0.05, Enum.EasingStyle.Quad), { Position = UDim2.fromOffset(0, lipPx) }):Play()
	end)
	local function rel()
		TweenService:Create(face, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0) }):Play()
	end
	btn.MouseButton1Up:Connect(rel)
	btn.MouseLeave:Connect(rel)
end

function UIButtonFX.BindStudMotion(btn: TextButton, opts: StudMotionOpts?)
	local lipPx = if opts and opts.LipPx then opts.LipPx else 4
	local playSfx = if opts and opts.PlaySfx ~= nil then opts.PlaySfx else false
	local sfxVol = if opts and opts.SfxVolume then opts.SfxVolume else 0.06
	local hoverScale = if opts and opts.HoverScale then opts.HoverScale else 1.04
	local pressScale = if opts and opts.PressScale then opts.PressScale else 0.94
	local checkActive = if opts and opts.CheckActive ~= nil then opts.CheckActive else false

	local face = btn:FindFirstChild("Face")
	local pop: UIScale?
	if opts and opts.UsePopScaleChild then
		pop = btn:FindFirstChild("PopScale") :: UIScale?
	else
		pop = btn:FindFirstChildOfClass("UIScale")
		if not pop then
			local created = Instance.new("UIScale")
			created.Parent = btn
			pop = created
		end
	end

	local function setScale(s: number, dur: number, style: Enum.EasingStyle)
		if not pop then
			return
		end
		if GuiService.ReducedMotionEnabled then
			pop.Scale = 1
			return
		end
		TweenService:Create(pop, TweenInfo.new(dur, style, Enum.EasingDirection.Out), { Scale = s }):Play()
	end

	btn.MouseEnter:Connect(function()
		if checkActive and not btn.Active then
			return
		end
		setScale(hoverScale, 0.12, Enum.EasingStyle.Quad)
	end)

	btn.MouseButton1Down:Connect(function()
		if checkActive and not btn.Active then
			return
		end
		if playSfx then
			Sfx.play("ui_click", nil, sfxVol)
		end
		setScale(pressScale, 0.06, Enum.EasingStyle.Quad)
		if face and face:IsA("Frame") then
			TweenService:Create(face, TweenInfo.new(0.05, Enum.EasingStyle.Quad), { Position = UDim2.fromOffset(0, lipPx) }):Play()
		end
	end)

	local function release(hovering: boolean)
		setScale(if hovering then math.min(hoverScale, 1.03) else 1.0, 0.14, Enum.EasingStyle.Back)
		if face and face:IsA("Frame") then
			TweenService:Create(face, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0) }):Play()
		end
	end

	btn.MouseButton1Up:Connect(function()
		release(true)
	end)
	btn.MouseLeave:Connect(function()
		release(false)
	end)
end

function UIButtonFX.ShowToast(lbl: TextLabel, text: string, color: Color3?, duration: number?, container: GuiObject?)
	local tok = (_toastTokens[lbl] or 0) + 1
	_toastTokens[lbl] = tok
	lbl.Text = text
	if color then
		lbl.BackgroundColor3 = color
	end
	local target = (container or lbl) :: GuiObject
	target.Visible = true
	if duration and duration > 0 then
		task.delay(duration, function()
			if _toastTokens[lbl] == tok and target.Parent then
				target.Visible = false
			end
		end)
	end
end

return UIButtonFX
