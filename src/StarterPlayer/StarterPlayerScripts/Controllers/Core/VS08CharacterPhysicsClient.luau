--!strict
-- VS08CharacterPhysicsClient (VS-08): Alive Maritime Character Physics on a rolling/pitching ship:
-- 1) Controlled Slope Gravity Drift when ship tilt > 10 deg (never clips walls, safe during repairs/lifeboat)
-- 2) Dynamic Sea-Legs Balance Lean (LowerTorso RootJoint tilt counter to ship roll + movement strafe)
-- 3) Emergency Sprint [LeftShift] (21 st/s + subtle FOV 70->74, blocked while carrying Golden Chest or helmsman)
-- 4) Crisp Landing Deck Splash/Dust burst on jump landing.

local Controller = {}
local _started = false

function Controller.Start()
	if _started then
		return
	end
	_started = true

	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")

	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local Core = Shared:WaitForChild("Core")
	local CameraInputController = require(Core:WaitForChild("CameraInputController"))
	local CharacterStateController = require(Core:WaitForChild("CharacterStateController"))
	local ClientState = require(Core:WaitForChild("ClientState"))
	local UITheme = require(Shared:WaitForChild("UI"):WaitForChild("UITheme"))

	CharacterStateController.Init()

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local pcShiftHeld = false
	local mobileSprintOn = false
	local currentWater = 0
	local cachedRootJoint: Motor6D? = nil
	local cachedShipRoot: BasePart? = nil
	local currentLeanRad = 0
	local shouldApplyLean = false
	local lastSprintVisualState = ""

	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local stateRemote = remotes:WaitForChild("VS01_ShipStateChanged") :: RemoteEvent
	stateRemote.OnClientEvent:Connect(function(snap)
		if type(snap) == "table" and type(snap.WaterLevel) == "number" then
			currentWater = math.clamp(snap.WaterLevel, 0, 100)
		end
	end)

	local sprintBtn: TextButton? = nil
	local sprintLbl: TextLabel? = nil
	task.spawn(function()
		local toolGui = playerGui:WaitForChild("VS05_ToolHUD", 15)
		local btn = if toolGui then toolGui:WaitForChild("Btn_MobileSprint", 10) else nil
		if btn and btn:IsA("TextButton") then
			sprintBtn = btn
			sprintLbl = btn:FindFirstChild("Label", true) :: TextLabel?
			btn.Activated:Connect(function()
				mobileSprintOn = not mobileSprintOn
			end)
		end
	end)

	local slopeRayParams = RaycastParams.new()
	slopeRayParams.FilterType = Enum.RaycastFilterType.Exclude

	local function getShipRoot(): BasePart?
		if cachedShipRoot and cachedShipRoot.Parent then
			return cachedShipRoot
		end
		local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
		cachedShipRoot = if vessel and vessel:IsA("Model") then vessel.PrimaryPart else nil
		return cachedShipRoot
	end

	local function spawnLandingPuff(pos: Vector3)
		local p = Instance.new("Part")
		p.Name = "VS08_LandingPuff"
		p.Size = Vector3.new(2, 0.2, 2)
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CFrame = CFrame.new(pos - Vector3.new(0, 2.6, 0))
		p.Parent = Workspace
		local pe = Instance.new("ParticleEmitter")
		pe.Color = ColorSequence.new(Color3.fromRGB(220, 236, 245))
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1.3) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
		pe.Lifetime = NumberRange.new(0.25, 0.45)
		pe.Speed = NumberRange.new(3, 7)
		pe.SpreadAngle = Vector2.new(75, 75)
		pe.Parent = p
		pe:Emit(10)
		task.delay(0.55, function() if p.Parent then p:Destroy() end end)
	end

	local boundChar: Model? = nil
	local boundHum: Humanoid? = nil
	local boundHrp: BasePart? = nil
	local stateConn: RBXScriptConnection? = nil

	local function bindCharacter(char: Model)
		if boundChar == char then return end
		boundChar = char
		boundHum = nil
		boundHrp = nil
		if stateConn then
			stateConn:Disconnect()
			stateConn = nil
		end
		if tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") == "" and localPlayer:GetAttribute("VS06_ActiveSlot") ~= "Weapon" then
			localPlayer.CameraMaxZoomDistance = 20
		end
		cachedRootJoint = nil
		slopeRayParams.FilterDescendantsInstances = { char }
		local hum = char:WaitForChild("Humanoid", 5) :: Humanoid?
		if not hum or localPlayer.Character ~= char then return end
		boundHum = hum
		local hrpInst = char:WaitForChild("HumanoidRootPart", 5)
		if localPlayer.Character ~= char then return end
		boundHrp = if hrpInst and hrpInst:IsA("BasePart") then hrpInst else nil
		stateConn = hum.StateChanged:Connect(function(_old, newState)
			if newState == Enum.HumanoidStateType.Landed then
				local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp then spawnLandingPuff(hrp.Position) end
			end
		end)

		local lowerTorso = char:FindFirstChild("LowerTorso")
		if lowerTorso then
			cachedRootJoint = lowerTorso:FindFirstChildOfClass("Motor6D")
		else
			local hrp = char:FindFirstChild("HumanoidRootPart")
			local r6Joint = if hrp then hrp:FindFirstChild("RootJoint") else nil
			if r6Joint and r6Joint:IsA("Motor6D") then
				cachedRootJoint = r6Joint
			else
				task.spawn(function()
					local lt = char:WaitForChild("LowerTorso", 5)
					if lt and char.Parent and localPlayer.Character == char then
						cachedRootJoint = lt:FindFirstChildOfClass("Motor6D")
					end
				end)
			end
		end
	end

	if tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") == "" and localPlayer:GetAttribute("VS06_ActiveSlot") ~= "Weapon" then
		localPlayer.CameraMaxZoomDistance = 20
	end
	if localPlayer.Character then task.spawn(bindCharacter, localPlayer.Character) end
	localPlayer.CharacterAdded:Connect(bindCharacter)

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == Enum.KeyCode.LeftShift then
			pcShiftHeld = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.LeftShift then
			pcShiftHeld = false
		end
	end)

	-- Physics impulse runs on Heartbeat (post-physics step) instead of RenderStepped
	RunService.Heartbeat:Connect(function(dt: number)
		local char = boundChar
		local hum = boundHum
		local hrp = boundHrp
		if not (char and char.Parent and hum and hum.Parent == char and hrp and hrp.Parent == char and hum.Health > 0) then return end

		local isHelm = localPlayer:GetAttribute("VS02_IsHelmsman") == true
		local isBoat = localPlayer:GetAttribute("VS07_InLifeboat") == true
		local isRag = char:GetAttribute("VS01_Ragdolled") == true
		local isRepair = tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= ""

		local shipRoot = getShipRoot()
		if shipRoot and not isHelm and not isBoat and not isRag and not isRepair then
			local rightY = shipRoot.CFrame.RightVector.Y
			local rollDeg = math.deg(math.asin(math.clamp(rightY, -1, 1)))
			if math.abs(rollDeg) > 10 and hum.FloorMaterial ~= Enum.Material.Air then
				local slopeDir = Vector3.new(shipRoot.CFrame.RightVector.X, 0, shipRoot.CFrame.RightVector.Z)
				if slopeDir.Magnitude > 0.1 then
					local strength = math.clamp((math.abs(rollDeg) - 10) * 0.24, 0, 4.0)
					local driftDir = slopeDir.Unit * (if rollDeg > 0 then -1 else 1)
					if not Workspace:Raycast(hrp.Position, driftDir * 2.5, slopeRayParams) then
						hrp:ApplyImpulse(driftDir * strength * hrp.AssemblyMass * dt * 8)
					end
				end
			end
		end
	end)

	RunService.RenderStepped:Connect(function(dt: number)
		local char = boundChar
		local hum = boundHum
		local hrp = boundHrp
		if not (char and char.Parent and hum and hum.Parent == char and hrp and hrp.Parent == char and hum.Health > 0) then return end

		local isHelm = localPlayer:GetAttribute("VS02_IsHelmsman") == true
		local isBoat = localPlayer:GetAttribute("VS07_InLifeboat") == true
		local isChest = localPlayer:GetAttribute("VS07_CarryingChest") == true
		local isRag = char:GetAttribute("VS01_Ragdolled") == true
		local isRepair = tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= ""
		local isStunned = os.clock() < (tonumber(ClientState.Get("StunnedUntil")) or 0)
		local isWeapon = localPlayer:GetAttribute("VS06_ActiveSlot") == "Weapon"

		-- 1. Emergency Sprint [LeftShift / Mobile Toggle] (21 st/s + subtle FOV 70->74)
		local blockedSprint = isHelm or isBoat or isChest or isRag or isRepair or isStunned
		if blockedSprint and mobileSprintOn then
			mobileSprintOn = false
		end
		local shipRoot = getShipRoot()
		if sprintBtn then
			local isTouch = CameraInputController.IsTouchInput()
			local showBtn = isTouch and not blockedSprint
			sprintBtn.Visible = showBtn
			if showBtn then
				local onLowerFloor = false
				if shipRoot then
					local localPos = shipRoot.CFrame:PointToObjectSpace(hrp.Position)
					onLowerFloor = localPos.Y < 2.8
				end
				local isSlippery = onLowerFloor and currentWater >= 25 and currentWater < 50
				local nextState = if isSlippery then "SLIPPERY" elseif mobileSprintOn then "ON" else "OFF"
				if nextState ~= lastSprintVisualState then
					lastSprintVisualState = nextState
					if isSlippery then
						UITheme.ApplyButtonPalette(sprintBtn, "Gold")
						if sprintLbl then sprintLbl.Text = "SLIPPERY!" end
					elseif mobileSprintOn then
						UITheme.ApplyButtonPalette(sprintBtn, "Green")
						if sprintLbl then sprintLbl.Text = "SPRINT ON" end
					else
						UITheme.ApplyButtonPalette(sprintBtn, "Slate")
						if sprintLbl then sprintLbl.Text = "SPRINT" end
					end
				end
			end
		end
		if not blockedSprint then
			local floodMode = ClientState.Get("FloodMoveMode")
			local inWaterMove = (floodMode == "SWIM" or floodMode == "WADE")
			local wantSprint = (pcShiftHeld or mobileSprintOn) and hum.MoveDirection.Magnitude > 0.1
			if not inWaterMove and wantSprint then
				CharacterStateController.SetLayer("Sprint", CharacterStateController.Priority.Sprint, {
					WalkSpeed = 21.0,
				})
			else
				CharacterStateController.ClearLayer("Sprint")
			end
			if wantSprint then
				CameraInputController.SetFOVLayer("Sprint", 10, 74)
			else
				CameraInputController.ClearFOVLayer("Sprint")
			end
		else
			CharacterStateController.ClearLayer("Sprint")
			CameraInputController.ClearFOVLayer("Sprint")
		end

		-- 2. Dynamic Sea-Legs Balance Lean (strictly Motor6D.Transform using cachedRootJoint; gated off when Slot == "Rod")
		local isRodSlot = localPlayer:GetAttribute("VS06_ActiveSlot") == "Rod"
		shouldApplyLean = false
		if shipRoot and not isHelm and not isBoat and not isRag and not isRepair and not isRodSlot then
			local rightY = shipRoot.CFrame.RightVector.Y
			local rollDeg = math.deg(math.asin(math.clamp(rightY, -1, 1)))
			local rootJoint = cachedRootJoint
			if rootJoint and rootJoint.Parent then
				local targetLean = math.rad(math.clamp(-rollDeg * 0.35, -8, 8))
				currentLeanRad += (targetLean - currentLeanRad) * math.min(1, dt * 7)
				shouldApplyLean = true
			end
		end
	end)

	RunService.PreSimulation:Connect(function()
		if not shouldApplyLean then
			return
		end
		local rootJoint = cachedRootJoint
		if rootJoint and rootJoint.Parent then
			pcall(function()
				rootJoint.Transform = rootJoint.Transform * CFrame.Angles(0, 0, currentLeanRad)
			end)
		end
	end)

end

return Controller
