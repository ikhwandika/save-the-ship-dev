--!strict
-- VS01ClientController: Hybrid Ship-Relative Carry (PreSimulation), Client-Smooth Ragdoll,
-- Replaceable Character Scope, and mobile-friendly VS-01 Debug HUD.

local Controller = {}
local _started = false

function Controller.Start()
	if _started then
		return
	end
	_started = true

	local Lighting = game:GetService("Lighting")
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local Workspace = game:GetService("Workspace")

	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local Core = Shared:WaitForChild("Core")
	local CharacterStateController = require(Core:WaitForChild("CharacterStateController"))
	local ClientState = require(Core:WaitForChild("ClientState"))
	local FeatureFlags = require(Shared:WaitForChild("Config"):WaitForChild("FeatureFlags"))
	local ShipConfig = require(Shared:WaitForChild("Config"):WaitForChild("ShipConfig"))
	local IconRegistry = require(Shared:WaitForChild("UI"):WaitForChild("IconRegistry"))
	local Sfx = require(Shared:WaitForChild("Audio"):WaitForChild("Sfx"))
	local UIManager = require(Shared:WaitForChild("UI"):WaitForChild("UIManager"))
	local UITheme = require(Shared:WaitForChild("UI"):WaitForChild("UITheme"))

	CharacterStateController.Init()

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local stateRemote = remotes:WaitForChild("VS01_ShipStateChanged") :: RemoteEvent
	local ragdollRemote = remotes:WaitForChild("VS01_RequestTestRagdoll") :: RemoteEvent
	local ragdollStateRemote = remotes:WaitForChild("VS01_RagdollStateChanged") :: RemoteEvent
	local resetRemote = remotes:WaitForChild("VS01_RequestResetRound") :: RemoteEvent
	local leakRemote = remotes:WaitForChild("VS03_RequestTestLeak") :: RemoteEvent
	local crisisRemote = remotes:WaitForChild("VS04_RequestTestCrisis") :: RemoteEvent
	local eventRemote = remotes:WaitForChild("VS06_RequestTestEvent") :: RemoteEvent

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
		ClientState.Set("FloodMoveMode", "DRY")
		CharacterStateController.ClearLayer("FloodMove")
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
			ClientState.Set("FloodMoveMode", "DRY")
			CharacterStateController.ClearLayer("FloodMove")
			lastShipCF = nil
			humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
			humanoid.AutoRotate = false
			humanoid.PlatformStand = true
			humanoid:ChangeState(Enum.HumanoidStateType.Physics)
			if typeof(payload.Impulse) == "Vector3" and payload.Impulse.Magnitude > 0 then
				hrp:ApplyImpulse((payload.Impulse + Vector3.new(0, 7.5, 0)) * hrp.AssemblyMass)
			else
				hrp:ApplyImpulse(Vector3.new(math.random(-8, 8), 11, math.random(-8, 8)) * hrp.AssemblyMass)
			end
			local dir = if math.random() < 0.5 then 1 else -1
			hrp.AssemblyAngularVelocity = Vector3.new(9.5 * dir, 4.5 * dir, -9.5 * dir)
		else
			lastShipCF = nil
			if localPlayer:GetAttribute("VS07_InLifeboat") == true then
				ragdollRecoverUntil = os.clock() + 0.35
				humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
				humanoid.AutoRotate = true
				humanoid.PlatformStand = false
			else
				local _, yaw, _ = hrp.CFrame:ToEulerAnglesYXZ()
				hrp.CFrame = CFrame.new(hrp.Position + Vector3.new(0, 1.0, 0)) * CFrame.Angles(0, yaw, 0)
				hrp.AssemblyAngularVelocity = Vector3.zero
				ragdollRecoverUntil = os.clock() + 0.35
				humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
				humanoid.AutoRotate = true
				humanoid.PlatformStand = false
				humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			end
		end
	end)

	local cachedVessel: Model? = nil
	local cachedColliders: Instance? = nil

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

		if not cachedVessel or cachedVessel.Parent == nil then
			local v = Workspace:FindFirstChild(ShipConfig.VesselName)
			cachedVessel = if v and v:IsA("Model") then v else nil
			cachedColliders = if cachedVessel then cachedVessel:FindFirstChild("Colliders") else nil
		elseif not cachedColliders or cachedColliders.Parent ~= cachedVessel then
			cachedColliders = cachedVessel:FindFirstChild("Colliders")
		end
		local vessel = cachedVessel
		local hullRoot = if vessel then vessel.PrimaryPart else nil
		local colliders = cachedColliders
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
		local ponrBlockSwim = (Workspace:GetAttribute("VS07_PONRActive") == true) or (localPlayer:GetAttribute("VS07_InLifeboat") == true)
		if ponrBlockSwim then
			if floodMoveMode ~= "DRY" then
				exitSwim(humanoid)
				floodMoveMode = "DRY"
				ClientState.Set("FloodMoveMode", "DRY")
				CharacterStateController.ClearLayer("FloodMove")
			end
		elseif localPlayer:GetAttribute("VS02_IsHelmsman") ~= true then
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
				ClientState.Set("FloodMoveMode", "SWIM")
				CharacterStateController.SetLayer("FloodMove", CharacterStateController.Priority.FloodMove, {
					WalkSpeed = 14,
				})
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
						local elecZapUntil = tonumber(localPlayer:GetAttribute("VS05_ElecZapUntil")) or 0
						local isZapping = os.clock() < elecZapUntil
						if isZapping then
							vertVel = math.max(vertVel, 18)
						elseif not humanoid.Jump and lp.Y >= waterSurfaceY - 0.5 then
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
				ClientState.Set("FloodMoveMode", "WADE")
				CharacterStateController.SetLayer("FloodMove", CharacterStateController.Priority.FloodMove, {
					WalkSpeed = 14,
				})
			elseif floodMoveMode ~= "DRY" then
				exitSwim(humanoid)
				floodMoveMode = "DRY"
				ClientState.Set("FloodMoveMode", "DRY")
				CharacterStateController.ClearLayer("FloodMove")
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

	local statusLabel: TextLabel? = nil

	stateRemote.OnClientEvent:Connect(function(snap)
		if type(snap) ~= "table" then
			return
		end
		currentWaterLevel = snap.WaterLevel or 0
		if statusLabel then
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
		end
	end)

	-- Bind directly to physical StarterGui.VS01_DebugHUD (Studio + Owner only!)
	local isDevUser = FeatureFlags.IsDevAuthorized(localPlayer)
	local screenGuiInst = playerGui:WaitForChild("VS01_DebugHUD", 15)
	if not (screenGuiInst and screenGuiInst:IsA("ScreenGui")) then
		warn("[VS01ClientController] Missing VS01_DebugHUD; skipping debug HUD bind.")
		return
	end
	local screenGui = screenGuiInst

	if not isDevUser then
		screenGui.Enabled = false
	else
		UIManager.RegisterScreenGui(screenGui)
		local devPill = screenGui:WaitForChild("HUD_DevDrawer", 10) :: TextButton?
		local panel = screenGui:WaitForChild("DrawerPanel", 10) :: Frame?
		local closeDrawerBtn = if panel then panel:WaitForChild("Btn_Close", 10) :: TextButton? else nil
		local drawerBody = if panel then panel:FindFirstChild("InnerBody", true) :: Frame? else nil
		statusLabel = if drawerBody then drawerBody:WaitForChild("StatusLabel", 10) :: TextLabel? else nil
		local ragdollBtn = if drawerBody then drawerBody:WaitForChild("RagdollBtn", 10) :: TextButton? else nil
		local resetBtn = if drawerBody then drawerBody:WaitForChild("ResetBtn", 10) :: TextButton? else nil
		local leakBtn = if drawerBody then drawerBody:WaitForChild("LeakBtn", 10) :: TextButton? else nil
		local engBtn = if drawerBody then drawerBody:WaitForChild("Crisis_Engine", 10) :: TextButton? else nil
		local pwrBtn = if drawerBody then drawerBody:WaitForChild("Crisis_Electrical", 10) :: TextButton? else nil
		local fireBtn = if drawerBody then drawerBody:WaitForChild("Crisis_Fire", 10) :: TextButton? else nil
		local krakenBtn = if drawerBody then drawerBody:FindFirstChild("Event_Kraken") :: TextButton? else nil
		local crabsBtn = if drawerBody then drawerBody:FindFirstChild("Event_Crabs") :: TextButton? else nil
		local lightBtn = if drawerBody then drawerBody:FindFirstChild("Event_Lightning") :: TextButton? else nil
		local waveBtn = if drawerBody then drawerBody:FindFirstChild("Event_RogueWave") :: TextButton? else nil

		if not (devPill and panel and closeDrawerBtn and ragdollBtn and resetBtn and leakBtn and engBtn and pwrBtn and fireBtn) then
			warn("[VS01ClientController] Incomplete VS01_DebugHUD hierarchy; skipping debug HUD bind.")
			return
		end

		devPill.Activated:Connect(function()
			Sfx.play("ui_click", nil, 0.08)
			panel.Visible = not panel.Visible
		end)
		closeDrawerBtn.Activated:Connect(function()
			Sfx.play("ui_click", nil, 0.08)
			panel.Visible = false
		end)
		ragdollBtn.Activated:Connect(function() ragdollRemote:FireServer() end)
		resetBtn.Activated:Connect(function() resetRemote:FireServer() end)
		leakBtn.Activated:Connect(function() leakRemote:FireServer() end)
		engBtn.Activated:Connect(function() crisisRemote:FireServer("Engine") end)
		pwrBtn.Activated:Connect(function() crisisRemote:FireServer("Electrical") end)
		fireBtn.Activated:Connect(function() crisisRemote:FireServer("Fire") end)
		if krakenBtn then krakenBtn.Activated:Connect(function() eventRemote:FireServer("Kraken") end) end
		if crabsBtn then crabsBtn.Activated:Connect(function() eventRemote:FireServer("Crabs") end) end
		if lightBtn then lightBtn.Activated:Connect(function() eventRemote:FireServer("Lightning") end) end
		if waveBtn then waveBtn.Activated:Connect(function() eventRemote:FireServer("RogueWave") end) end
	end

end

return Controller
