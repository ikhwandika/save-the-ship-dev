--!strict
-- VS01ClientController: Hybrid Ship-Relative Carry (PreSimulation), Client-Smooth Ragdoll,
-- Replaceable Character Scope, and mobile-friendly VS-01 Debug HUD.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ShipConfig = require(Shared:WaitForChild("ShipConfig"))
local IconRegistry = require(Shared:WaitForChild("IconRegistry"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local UIManager = require(Shared:WaitForChild("UIManager"))
local UITheme = require(Shared:WaitForChild("UITheme"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local stateRemote = remotes:WaitForChild("VS01_ShipStateChanged") :: RemoteEvent
local ragdollRemote = remotes:WaitForChild("VS01_RequestTestRagdoll") :: RemoteEvent
local ragdollStateRemote = remotes:WaitForChild("VS01_RagdollStateChanged") :: RemoteEvent
local resetRemote = remotes:WaitForChild("VS01_RequestResetRound") :: RemoteEvent
local leakRemote = remotes:WaitForChild("VS03_RequestTestLeak") :: RemoteEvent
local crisisRemote = remotes:WaitForChild("VS04_RequestTestCrisis") :: RemoteEvent

-- Replaceable Character Scope (roblox-characters pattern)
local generation = 0
local charConnections: { RBXScriptConnection } = {}
local currentCharacter: Model? = nil
local currentHumanoid: Humanoid? = nil
local currentRoot: BasePart? = nil

-- Ship-Relative Carry & Flood Swim state
local lastShipCF: CFrame? = nil
local lastResetTick: number = -1
local carryActive = false
local currentWaterLevel = 0
local floodMoveMode = "DRY" -- "DRY" | "WADE" | "SWIM"
local swimVelocity: LinearVelocity? = nil
local ragdollRecoverUntil = 0
local carryParams = RaycastParams.new()
carryParams.FilterType = Enum.RaycastFilterType.Include
carryParams.IgnoreWater = true

local underwaterTint = Lighting:FindFirstChild("VS03_UnderwaterTint") :: ColorCorrectionEffect?
if not underwaterTint then
	underwaterTint = Instance.new("ColorCorrectionEffect")
	underwaterTint.Name = "VS03_UnderwaterTint"
	underwaterTint.TintColor = Color3.fromRGB(145, 222, 255)
	underwaterTint.Brightness = -0.06
	underwaterTint.Saturation = 0.12
	underwaterTint.Enabled = false
	underwaterTint.Parent = Lighting
end

local SWIM_DISABLED_STATES = {
	Enum.HumanoidStateType.Freefall,
	Enum.HumanoidStateType.Jumping,
	Enum.HumanoidStateType.Running,
	Enum.HumanoidStateType.Landed,
	Enum.HumanoidStateType.GettingUp,
}

local function exitSwim(humanoid: Humanoid?, skipStateChange: boolean?)
	if swimVelocity then
		swimVelocity:Destroy()
		swimVelocity = nil
	end
	if humanoid and humanoid.Parent then
		for _, st in ipairs(SWIM_DISABLED_STATES) do
			humanoid:SetStateEnabled(st, true)
		end
		if not skipStateChange and floodMoveMode == "SWIM" then
			humanoid:ChangeState(Enum.HumanoidStateType.Running)
		end
	end
end

local function enterSwim(humanoid: Humanoid, hrp: BasePart)
	if not swimVelocity then
		local rootAtt = hrp:FindFirstChild("RootAttachment")
		if not (rootAtt and rootAtt:IsA("Attachment")) then
			rootAtt = Instance.new("Attachment")
			rootAtt.Name = "VS03_SwimAtt"
			rootAtt.Parent = hrp
		end
		local lv = Instance.new("LinearVelocity")
		lv.Name = "VS03_SwimVel"
		lv.Attachment0 = rootAtt :: Attachment
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.MaxForce = 6e4
		lv.Parent = hrp
		swimVelocity = lv
	end
	for _, st in ipairs(SWIM_DISABLED_STATES) do
		humanoid:SetStateEnabled(st, false)
	end
	if humanoid:GetState() ~= Enum.HumanoidStateType.Swimming then
		humanoid:ChangeState(Enum.HumanoidStateType.Swimming)
	end
end

local function clearCharacter()
	exitSwim(currentHumanoid)
	floodMoveMode = "DRY"
	generation += 1
	for _, conn in ipairs(charConnections) do
		conn:Disconnect()
	end
	table.clear(charConnections)
	currentCharacter = nil
	currentHumanoid = nil
	currentRoot = nil
	lastShipCF = nil
	carryActive = false
end

local function bindCharacter(character: Model)
	if localPlayer.Character ~= character or currentCharacter == character then
		return
	end
	clearCharacter()
	currentCharacter = character
	local thisGen = generation

	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not humanoid or not root or generation ~= thisGen then
		return
	end

	currentHumanoid = humanoid
	currentRoot = root
	lastShipCF = nil
	floodMoveMode = "DRY"
end

localPlayer.CharacterRemoving:Connect(function(character: Model)
	if currentCharacter == character then
		clearCharacter()
	end
end)
localPlayer.CharacterAdded:Connect(bindCharacter)
if localPlayer.Character then
	task.defer(bindCharacter, localPlayer.Character)
end

-- Client-Smooth Ragdoll impulse & state sync
ragdollStateRemote.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	local humanoid = currentHumanoid
	local hrp = currentRoot
	if not humanoid or not hrp or not hrp.Parent then
		return
	end
	if payload.Active then
		Sfx.play("ragdoll_bonk", nil, 0.08)
		exitSwim(humanoid, true)
		floodMoveMode = "DRY"
		lastShipCF = nil
		humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
		humanoid.AutoRotate = false
		humanoid.PlatformStand = true
		humanoid:ChangeState(Enum.HumanoidStateType.Physics)
		if typeof(payload.Impulse) == "Vector3" and payload.Impulse.Magnitude > 0 then
			hrp:ApplyImpulse(payload.Impulse * hrp.AssemblyMass)
		end
		local dir = if math.random() < 0.5 then 1 else -1
		hrp.AssemblyAngularVelocity = Vector3.new(5.5 * dir, 2.5 * dir, -5.5 * dir)
	else
		lastShipCF = nil
		local _, yaw, _ = hrp.CFrame:ToEulerAnglesYXZ()
		hrp.CFrame = CFrame.new(hrp.Position + Vector3.new(0, 1.0, 0)) * CFrame.Angles(0, yaw, 0)
		hrp.AssemblyAngularVelocity = Vector3.zero
		ragdollRecoverUntil = os.clock() + 0.35
		humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
		humanoid.AutoRotate = true
		humanoid.PlatformStand = false
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end)

-- Ship-Relative Carry loop (PreSimulation)
RunService.PreSimulation:Connect(function()
	local character = currentCharacter
	local humanoid = currentHumanoid
	local hrp = currentRoot
	if not character or not humanoid or not hrp or humanoid.Health <= 0 then
		carryActive = false
		lastShipCF = nil
		return
	end

	if character:GetAttribute("VS01_Ragdolled") == true or humanoid.PlatformStand then
		carryActive = false
		lastShipCF = nil
		return
	end

	local vessel = Workspace:FindFirstChild(ShipConfig.VesselName)
	local hullRoot = if vessel and vessel:IsA("Model") then vessel.PrimaryPart else nil
	local colliders = if vessel then vessel:FindFirstChild("Colliders") else nil
	if not hullRoot or not colliders then
		carryActive = false
		lastShipCF = nil
		if underwaterTint then
			underwaterTint.Enabled = false
		end
		return
	end

	-- Underwater camera tint when camera is submerged inside lower hull
	if underwaterTint then
		local cam = Workspace.CurrentCamera
		local waterSurfaceY = -2.45 + (currentWaterLevel / 100) * 13.0
		if cam and currentWaterLevel > 2 then
			local camLP = hullRoot.CFrame:PointToObjectSpace(cam.CFrame.Position)
			underwaterTint.Enabled = math.abs(camLP.X) < 25 and camLP.Z > -52 and camLP.Z < 69 and camLP.Y > -3.5 and camLP.Y < waterSurfaceY
		else
			underwaterTint.Enabled = false
		end
	end

	-- Flood Wading & Swimming on Lower Deck (smooth LinearVelocity + hysteresis, zero Terrain jitter)
	if localPlayer:GetAttribute("VS02_IsHelmsman") ~= true then
		local lp = hullRoot.CFrame:PointToObjectSpace(hrp.Position)
		local inLowerHull = math.abs(lp.X) < 25 and lp.Z > -52 and lp.Z < 68 and lp.Y < 13.0
		local waterSurfaceY = -2.5 + (currentWaterLevel / 100) * 13.1
		local submergeDepth = waterSurfaceY - (lp.Y - 3.0)

		local canSwimNow = os.clock() >= ragdollRecoverUntil
		local shouldSwim = if floodMoveMode == "SWIM"
			then (canSwimNow and inLowerHull and currentWaterLevel >= 24 and submergeDepth >= 2.6)
			else (canSwimNow and inLowerHull and currentWaterLevel >= 30 and submergeDepth >= 3.6)

		if shouldSwim then
			floodMoveMode = "SWIM"
			humanoid.WalkSpeed = 11
			enterSwim(humanoid, hrp)
			local lv = swimVelocity
			if lv then
				local mgGui = playerGui:FindFirstChild("VS05_MiniGameHUD")
				if mgGui and mgGui:IsA("ScreenGui") and mgGui.Enabled then
					lv.VectorVelocity = hullRoot.AssemblyLinearVelocity
				else
					local moveVec = humanoid.MoveDirection * 11
				local vertVel = 0
				if humanoid.Jump then
					vertVel = 10
				elseif humanoid.MoveDirection.Magnitude > 0.05 then
					local cam = Workspace.CurrentCamera
					if cam then
						local look = cam.CFrame.LookVector
						local flatLook = Vector3.new(look.X, 0, look.Z)
						local forwardDot = if flatLook.Magnitude > 0.01 then humanoid.MoveDirection:Dot(flatLook.Unit) else 0
						vertVel = look.Y * forwardDot * 11
					end
				else
					vertVel = math.clamp((waterSurfaceY - 0.8 - lp.Y) * 0.6, -1.2, 1.2)
				end
				if not humanoid.Jump and lp.Y >= waterSurfaceY - 0.5 then
					vertVel = math.min(vertVel, 0)
				end
				if lp.Y <= -0.5 then
					vertVel = math.max(vertVel, 0)
				end
				local shipVel = hullRoot.AssemblyLinearVelocity
				lv.VectorVelocity = Vector3.new(shipVel.X + moveVec.X, shipVel.Y + vertVel, shipVel.Z + moveVec.Z)
				end
			end
			lastShipCF = hullRoot.CFrame
			carryActive = false
			return
		elseif inLowerHull and currentWaterLevel >= 12 and submergeDepth >= 1.2 then
			exitSwim(humanoid)
			floodMoveMode = "WADE"
			humanoid.WalkSpeed = 12
		elseif floodMoveMode ~= "DRY" then
			exitSwim(humanoid)
			floodMoveMode = "DRY"
			humanoid.WalkSpeed = 16
		end
	end

	local currentCF = hullRoot.CFrame
	local resetTick = (hullRoot:GetAttribute("VesselResetTick") :: number?) or 0
	if resetTick ~= lastResetTick then
		lastResetTick = resetTick
		lastShipCF = currentCF
		carryActive = false
		return
	end

	carryParams.FilterDescendantsInstances = { colliders }
	local rayResult = Workspace:Raycast(hrp.Position, Vector3.new(0, -ShipConfig.CarryRayLength, 0), carryParams)
	if not rayResult then
		carryActive = false
		lastShipCF = currentCF
		return
	end

	carryActive = true
	if hullRoot.Anchored and lastShipCF then
		local deltaCF = currentCF * lastShipCF:Inverse()
		if deltaCF.Position.Magnitude <= ShipConfig.CarryMaxStepStuds then
			local newPos = deltaCF:PointToWorldSpace(hrp.Position)
			local _, yawDelta, _ = deltaCF:ToEulerAnglesYXZ()
			local _, charYaw, _ = hrp.CFrame:ToEulerAnglesYXZ()
			hrp.CFrame = CFrame.new(newPos) * CFrame.Angles(0, charYaw + yawDelta, 0)
		end
	end
	lastShipCF = currentCF
end)

-- Minimal Mobile-Friendly VS-01 Debug HUD
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "VS01_DebugHUD"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui
UIManager.RegisterScreenGui(screenGui)

-- Compact Top-Right [DEV] Pill (collapsed by default)
local devPill = Instance.new("TextButton")
devPill.Name = "HUD_DevDrawer"
devPill.Size = UDim2.fromOffset(88, 36)
devPill.Position = UDim2.new(1, -16, 0, 14)
devPill.AnchorPoint = Vector2.new(1, 0)
devPill.BackgroundColor3 = UITheme.Colors.White
devPill.Text = ""
devPill.AutoButtonColor = false
devPill.BorderSizePixel = 0
devPill.Parent = screenGui
Instance.new("UICorner", devPill).CornerRadius = UDim.new(0, 18)
UITheme.AddGradient(devPill, UITheme.Colors.White, UITheme.Colors.GlassBevel, 90)
UITheme.AddStroke(devPill, UITheme.Colors.InkNavy, 2)

local devIco = Instance.new("ImageLabel")
devIco.Size = UDim2.fromOffset(22, 22)
devIco.Position = UDim2.fromOffset(10, 7)
devIco.BackgroundTransparency = 1
devIco.ScaleType = Enum.ScaleType.Fit
devIco.Image = IconRegistry.ico_hud_dev
devIco.Parent = devPill

local devLbl = Instance.new("TextLabel")
devLbl.Size = UDim2.fromOffset(44, 36)
devLbl.Position = UDim2.fromOffset(36, 0)
devLbl.BackgroundTransparency = 1
devLbl.Font = UITheme.Fonts.Display
devLbl.TextSize = 13
devLbl.TextColor3 = UITheme.Colors.InkNavy
devLbl.Text = "DEV"
devLbl.Parent = devPill

local drawerModal = UITheme.CreateLightGlassModal("DrawerPanel", "DEV TOOLS", 252, 246)
local panel = drawerModal.Root
panel.Position = UDim2.new(1, -16, 0, 56)
panel.AnchorPoint = Vector2.new(1, 0)
panel.Visible = false
panel.Parent = screenGui

devPill.Activated:Connect(function()
	panel.Visible = not panel.Visible
end)
drawerModal.CloseButton.Activated:Connect(function()
	panel.Visible = false
end)

local statusLabel = Instance.new("TextLabel")
statusLabel.Name = "StatusLabel"
statusLabel.Size = UDim2.new(1, -16, 0, 80)
statusLabel.Position = UDim2.fromOffset(8, 22)
statusLabel.BackgroundTransparency = 1
statusLabel.TextColor3 = UITheme.Colors.InkNavy
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.TextYAlignment = Enum.TextYAlignment.Top
statusLabel.Font = UITheme.Fonts.Data
statusLabel.TextSize = 12
statusLabel.Text = "VS-01 S.S. MAYDAY\nConnecting..."
statusLabel.Parent = drawerModal.Body

local ragdollBtn = UITheme.MakeGlossyButton("RagdollBtn", "Ragdoll", "Orange", UDim2.fromOffset(108, 38), 12)
ragdollBtn.Position = UDim2.fromOffset(8, 106)
ragdollBtn.Parent = drawerModal.Body

local resetBtn = UITheme.MakeGlossyButton("ResetBtn", "Reset", "Blue", UDim2.fromOffset(108, 38), 12)
resetBtn.Position = UDim2.fromOffset(124, 106)
resetBtn.Parent = drawerModal.Body

local leakBtn = UITheme.MakeGlossyButton("LeakBtn", "Spawn Leak", "Red", UDim2.fromOffset(224, 36), 12)
leakBtn.Position = UDim2.fromOffset(8, 150)
leakBtn.Parent = drawerModal.Body

ragdollBtn.Activated:Connect(function()
	ragdollRemote:FireServer()
end)

resetBtn.Activated:Connect(function()
	resetRemote:FireServer()
end)

leakBtn.Activated:Connect(function()
	leakRemote:FireServer()
end)

local function makeCrisisBtn(text: string, x: number, kind: string, pal: UITheme.GlossyColor)
	local b = UITheme.MakeGlossyButton("Crisis_" .. kind, text, pal, UDim2.fromOffset(70, 34), 11)
	b.Position = UDim2.fromOffset(x, 194)
	b.Parent = drawerModal.Body
	b.Activated:Connect(function()
		crisisRemote:FireServer(kind)
	end)
end
makeCrisisBtn("Engine", 8, "Engine", "Orange")
makeCrisisBtn("Power", 85, "Electrical", "Blue")
makeCrisisBtn("Fire", 162, "Fire", "Red")

stateRemote.OnClientEvent:Connect(function(snap)
	if type(snap) ~= "table" then
		return
	end
	currentWaterLevel = snap.WaterLevel or 0
	statusLabel.Text = string.format(
		"VS-01 | Round #%d (%s)\nDist: %.1f st | Spd: %.0f | Carry: %s\nRoll: %.1f° | Pitch: %.1f°\nOOB Recoveries: %d",
		snap.RoundId or 0,
		tostring(snap.Phase or "?"),
		snap.DistanceZ or 0,
		snap.Speed or 0,
		if carryActive then "ON" else "OFF",
		snap.RollDeg or 0,
		snap.PitchDeg or 0,
		snap.OOBRecoveries or 0
	)
end)
