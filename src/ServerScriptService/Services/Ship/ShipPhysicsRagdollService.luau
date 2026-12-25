--!strict
-- ShipPhysicsRagdollService: Server-authoritative moving ship (AlignPosition/AlignOrientation),
-- Client-Smooth Server-Authorized Full Ragdoll (1.5-2.5s cap), and 10 Hz OOB Watchdog (RSK-05).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FeatureFlags = require(Shared:WaitForChild("Config"):WaitForChild("FeatureFlags"))
local ShipConfig = require(Shared:WaitForChild("Config"):WaitForChild("ShipConfig"))
local NavigationService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("NavigationService"))
local HullFloodingService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("HullFloodingService"))
local CrisisSystemsService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("CrisisSystemsService"))
local RoundAwardTracker = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("RoundAwardTracker"))
local ToolRoleService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("ToolRoleService"))
local FishingService = require(script.Parent.Parent:WaitForChild("Economy"):WaitForChild("FishingService"))

local ShipPhysicsRagdollService = {}

export type ShipStateSnapshot = {
	DistanceZ: number,
	Speed: number,
	RollDeg: number,
	PitchDeg: number,
	OOBRecoveries: number,
}

local _vessel: Model? = nil
local _hullRoot: BasePart? = nil
local _alignPos: AlignPosition? = nil
local _alignOri: AlignOrientation? = nil
local _ragdollRemote: RemoteEvent? = nil
local _simTime = 0
local _distanceZ = 0
local _currentRollDeg = 0
local _currentPitchDeg = 0
local _currentListDeg = 0
local _currentHeelDeg = 0
local _joltPitchDeg = 0
local _joltRollDeg = 0
local _lastWaterLevel = 0
local _bowSpray: ParticleEmitter? = nil
local _sternWake: ParticleEmitter? = nil
local _wakePort: ParticleEmitter? = nil
local _wakeStbd: ParticleEmitter? = nil
local _revFoam: ParticleEmitter? = nil
local _oobRecoveries = 0
local _ragdollTokens: { [Player]: number } = {}
local _ragdollActive: { [Player]: boolean } = {}
local _overboardRescue: { [Player]: boolean } = {}
local _overboardRescueTokens: { [Player]: number } = {}

local function getHullRoot(): BasePart?
	if _hullRoot and _hullRoot.Parent then
		return _hullRoot
	end
	return nil
end

function ShipPhysicsRagdollService.SetRagdollRemote(remote: RemoteEvent)
	_ragdollRemote = remote
end

function ShipPhysicsRagdollService.ClearPlayerState(player: Player, isRemoving: boolean?)
	if isRemoving then
		_ragdollTokens[player] = nil
	else
		_ragdollTokens[player] = (_ragdollTokens[player] or 0) + 1
	end
	_ragdollActive[player] = nil
	_overboardRescue[player] = nil
	_overboardRescueTokens[player] = nil
end

function ShipPhysicsRagdollService.AttachVessel(vessel: Model)
	_vessel = vessel
	local root = vessel.PrimaryPart :: BasePart
	_hullRoot = root
	_alignPos = root:FindFirstChild("ShipAlignPosition") :: AlignPosition
	_alignOri = root:FindFirstChild("ShipAlignOrientation") :: AlignOrientation
	local bowPart = vessel:FindFirstChild("BowSprayPart")
	_bowSpray = if bowPart then bowPart:FindFirstChild("BowSpray") :: ParticleEmitter? else nil
	local sternPart = vessel:FindFirstChild("SternWakePart")
	_sternWake = if sternPart then sternPart:FindFirstChild("SternWake") :: ParticleEmitter? else nil

	-- Create or reuse V-Shaped Stern Wake & Reverse Foam ONCE per vessel (never inside 10 Hz loop!)
	local function ensureWake(name: string, attPos: Vector3, spread: Vector2): ParticleEmitter
		local attName = name .. "_Att"
		local att = root:FindFirstChild(attName)
		if not (att and att:IsA("Attachment")) then
			att = Instance.new("Attachment")
			att.Name = attName
			att.Position = attPos
			att.Parent = root
		end
		local pe = att:FindFirstChild(name)
		if pe and pe:IsA("ParticleEmitter") then
			return pe
		end
		local np = Instance.new("ParticleEmitter")
		np.Name = name
		np.Color = ColorSequence.new(Color3.fromRGB(225, 244, 255), Color3.fromRGB(145, 200, 230))
		np.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3.2), NumberSequenceKeypoint.new(1, 9.5) })
		np.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
		np.Lifetime = NumberRange.new(1.2, 2.0)
		np.Speed = NumberRange.new(4, 12)
		np.SpreadAngle = spread
		np.EmissionDirection = Enum.NormalId.Back
		np.Rate = 0
		np.Parent = att
		return np
	end
	_wakePort = ensureWake("VS08_WakePort", Vector3.new(-16, -4.5, 66), Vector2.new(18, 8))
	_wakeStbd = ensureWake("VS08_WakeStarboard", Vector3.new(16, -4.5, 66), Vector2.new(18, 8))
	_revFoam = ensureWake("VS08_ReverseFoam", Vector3.new(0, -4.2, 68), Vector2.new(55, 22))

	if FeatureFlags.MovingShipFallbackToAnchored then
		root.Anchored = true
	else
		root.Anchored = false
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end
end

function ShipPhysicsRagdollService.ResetShipTransform()
	_simTime = 0
	_distanceZ = 0
	_currentRollDeg = 0
	_currentPitchDeg = 0
	_currentListDeg = 0
	_currentHeelDeg = 0
	_joltPitchDeg = 0
	_joltRollDeg = 0
	_lastWaterLevel = 0
	local root = getHullRoot()
	if not root then
		return
	end
	local prevTick = (root:GetAttribute("VesselResetTick") :: number?) or 0
	root:SetAttribute("VesselResetTick", prevTick + 1)

	local startCF = ShipConfig.StartCFrame
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	if _vessel then
		_vessel:PivotTo(startCF)
	end
	if _alignPos then
		_alignPos.Position = startCF.Position
	end
	if _alignOri then
		_alignOri.CFrame = startCF
	end
end

function ShipPhysicsRagdollService.SyncWaterLevel(level: number)
	_lastWaterLevel = math.clamp(level, 0, 100)
end

local function uprightShipCFrame(root: BasePart, localOffset: Vector3): CFrame
	local worldPos = root.CFrame:PointToWorldSpace(localOffset)
	local fwd = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if fwd.Magnitude < 0.01 then
		return CFrame.new(worldPos)
	end
	return CFrame.lookAt(worldPos, worldPos + fwd.Unit)
end

function ShipPhysicsRagdollService.GetSafeRecoveryCFrame(): CFrame
	local root = getHullRoot()
	if not root then
		return ShipConfig.StartCFrame * CFrame.new(0, 17.8, 24)
	end
	local att = root:FindFirstChild("SafeRecoveryPoint")
	if att and att:IsA("Attachment") then
		return uprightShipCFrame(root, att.Position)
	end
	return uprightShipCFrame(root, Vector3.new(0, 17.8, 44))
end

function ShipPhysicsRagdollService.GetDeckSpawnCFrame(slotIndex: number): CFrame
	local root = getHullRoot()
	if not root then
		return ShipConfig.StartCFrame * CFrame.new(0, 17.8, 0)
	end
	local spawns = root:FindFirstChild("DeckSpawns")
	if spawns then
		local list = spawns:GetChildren()
		if #list > 0 then
			local picked = list[((slotIndex - 1) % #list) + 1]
			if picked:IsA("Attachment") then
				return uprightShipCFrame(root, picked.Position)
			end
		end
	end
	return ShipPhysicsRagdollService.GetSafeRecoveryCFrame()
end

function ShipPhysicsRagdollService.GetShipLinearVelocity(): Vector3
	local root = getHullRoot()
	return if root then root.AssemblyLinearVelocity else Vector3.zero
end

function ShipPhysicsRagdollService.RecoverRagdoll(player: Player)
	local character = player.Character
	if not character then
		_ragdollActive[player] = nil
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		hrp.CanCollide = true
	end

	local keepCollide = { Head = true, UpperTorso = true, Torso = true }
	for _, desc in ipairs(character:GetDescendants()) do
		if desc:IsA("BallSocketConstraint") and desc.Name == "VS01_RagdollSocket" then
			desc:Destroy()
		elseif desc:IsA("Attachment") and (desc.Name == "VS01_RagAtt0" or desc.Name == "VS01_RagAtt1") then
			desc:Destroy()
		elseif desc:IsA("Motor6D") then
			desc.Enabled = true
		elseif desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart" then
			desc.CanCollide = keepCollide[desc.Name] == true
		end
	end

	character:SetAttribute("VS01_Ragdolled", false)
	if humanoid then
		humanoid.AutoRotate = true
		humanoid.PlatformStand = false
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
	_ragdollActive[player] = false

	if _ragdollRemote then
		_ragdollRemote:FireClient(player, { Active = false })
	end
end

function ShipPhysicsRagdollService.TriggerRagdoll(player: Player, durationSec: number?, impulse: Vector3?): boolean
	FishingService.ForceCancel(player)
	local character = player.Character
	if not character then
		return false
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not hrp or humanoid.Health <= 0 then
		return false
	end

	local clampedDur = math.clamp(durationSec or ShipConfig.RagdollMinDuration, ShipConfig.RagdollMinDuration, ShipConfig.RagdollMaxDuration)
	if player:GetAttribute("GP_MasterToolbelt") == true then
		clampedDur *= 0.8
	end
	local nextToken = (_ragdollTokens[player] or 0) + 1
	_ragdollTokens[player] = nextToken
	_ragdollActive[player] = true
	local origChar = character

	if character:GetAttribute("VS01_Ragdolled") == true then
		if _ragdollRemote then
			_ragdollRemote:FireClient(player, {
				Active = true,
				Impulse = impulse or Vector3.zero,
			})
		elseif impulse then
			hrp:ApplyImpulse(impulse * hrp.AssemblyMass)
		end
		task.delay(clampedDur, function()
			if _ragdollTokens[player] == nextToken and player.Character == origChar then
				ShipPhysicsRagdollService.RecoverRagdoll(player)
			end
		end)
		return true
	end

	RoundAwardTracker.RecordRagdoll(player)
	character:SetAttribute("VS01_Ragdolled", true)

	local ragdollLimbs = {
		Head = true, UpperTorso = true, LowerTorso = true,
		LeftUpperArm = true, RightUpperArm = true,
		LeftUpperLeg = true, RightUpperLeg = true,
		Torso = true,
	}
	hrp.CanCollide = false
	for _, desc in ipairs(character:GetDescendants()) do
		if desc:IsA("BasePart") and ragdollLimbs[desc.Name] then
			desc.CanCollide = true
		elseif desc:IsA("Motor6D") and desc.Part0 and desc.Part1 and desc.Name ~= "RootJoint" and desc.Name ~= "Root" then
			local att0 = Instance.new("Attachment")
			att0.Name = "VS01_RagAtt0"
			att0.CFrame = desc.C0
			att0.Parent = desc.Part0

			local att1 = Instance.new("Attachment")
			att1.Name = "VS01_RagAtt1"
			att1.CFrame = desc.C1
			att1.Parent = desc.Part1

			local socket = Instance.new("BallSocketConstraint")
			socket.Name = "VS01_RagdollSocket"
			socket.Attachment0 = att0
			socket.Attachment1 = att1
			socket.LimitsEnabled = true
			socket.TwistLimitsEnabled = true
			socket.UpperAngle = 75
			socket.TwistLowerAngle = -45
			socket.TwistUpperAngle = 45
			socket.Parent = desc.Part0

			desc.Enabled = false
		end
	end

	humanoid.AutoRotate = false
	humanoid.PlatformStand = true
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)

	-- Client owns HumanoidRootPart network ownership when alive, so notify client to apply smooth local impulse
	if _ragdollRemote then
		_ragdollRemote:FireClient(player, {
			Active = true,
			Impulse = impulse or Vector3.zero,
		})
	elseif impulse then
		hrp:ApplyImpulse(impulse * hrp.AssemblyMass)
	end

	task.delay(clampedDur, function()
		if _ragdollTokens[player] == nextToken and player.Character == origChar then
			ShipPhysicsRagdollService.RecoverRagdoll(player)
		end
	end)

	return true
end

function ShipPhysicsRagdollService.IsRagdolled(player: Player): boolean
	return _ragdollActive[player] == true
end

function ShipPhysicsRagdollService.StartSimulation(roundTrove: any, onSnapshot: (any) -> ())
	local tickInterval = 1 / ShipConfig.SimTickHz
	local oceanFolder = workspace:FindFirstChild(ShipConfig.OceanFolderName)
	local oceanPlane = if oceanFolder then oceanFolder:FindFirstChild("OceanPlane") else nil

	roundTrove:AddThread(function()
		while true do
			local dt = task.wait(tickInterval)
			_simTime += dt

			local ponrActive = workspace:GetAttribute("VS07_PONRActive") == true or workspace:GetAttribute("VS07_RoundEnding") == true
			local crisis = if ponrActive
				then {
					EngineFailed = false,
					ElectricalFailed = false,
					ActiveFires = 0,
					FireAtPump = false,
					PowerOnline = true,
					EngineFactor = 0,
				}
				else CrisisSystemsService.Step(dt, _lastWaterLevel)
			if not ponrActive then
				local pumpBlocked = (not crisis.PowerOnline) or crisis.FireAtPump
				local blockReason = if crisis.FireAtPump
					then "Bilge Pump (On Fire!)"
					elseif not crisis.PowerOnline then "Bilge Pump (No Power)"
					else ""
				HullFloodingService.SetPumpBlocked(pumpBlocked, blockReason)
			end

			local nav = NavigationService.Step(dt, _lastWaterLevel, crisis.EngineFactor)
			_distanceZ = nav.Progress
			if oceanPlane and oceanPlane:IsA("BasePart") then
				oceanPlane.CFrame = CFrame.new(nav.X, ShipConfig.OceanY - 0.5, nav.Z)
			end

			if (not ponrActive) and nav.JustHitReef then
				HullFloodingService.SpawnBreach()
				_joltPitchDeg = 6.5
				_joltRollDeg = (if nav.ReefHitSide ~= 0 then nav.ReefHitSide else 1) * 8.5
				local rem = ReplicatedStorage:FindFirstChild("Remotes")
				local alertEv = rem and rem:FindFirstChild("VS06_DisasterAlert")
				if alertEv and alertEv:IsA("RemoteEvent") then
					alertEv:FireAllClients({
						Action = "Banner",
						Kind = "Kraken",
						Text = "REEF IMPACT! HULL BREACHED BELOW DECK!",
						Duration = 3.2,
					})
				end
				for _, player in ipairs(Players:GetPlayers()) do
					if not ShipPhysicsRagdollService.IsRagdolled(player) then
						ShipPhysicsRagdollService.TriggerRagdoll(player, ShipConfig.RagdollMinDuration, Vector3.new(6, 11, 7))
					end
				end
			end

			local flood = if ponrActive
				then {
					WaterLevel = _lastWaterLevel,
					ActiveBreaches = 0,
					PumpActive = false,
					PumpTimeLeft = 0,
					FloodCritical = _lastWaterLevel >= 75,
					ListBias = 0,
				}
				else HullFloodingService.Step(dt, getHullRoot(), function(player: Player)
					ShipPhysicsRagdollService.TriggerRagdoll(player, ShipConfig.RagdollMinDuration, Vector3.new(4, 9, 4))
				end)
			_lastWaterLevel = flood.WaterLevel

			-- 10x Dynamic Ship Physics: Compound Zone Waves + Storm Swell + Weighty Banking Heel + Throttle Bow-Pitch
			local zoneMult = if nav.LaneName == "RISKY"
				then 1.75
				elseif nav.LaneName == "SPRINT" then 1.55
				elseif nav.LaneName == "S-CURVE" then 1.35
				elseif nav.LaneName == "SAFE" then 1.25
				else 1.0
			local krakenActive = (tonumber(workspace:GetAttribute("VS06_KrakenSpeedFactor")) or 1.0) < 0.99
			local stormMult = if krakenActive then 1.55 else 1.0
			local waveMult = zoneMult * stormMult

			local rollWaveDeg = ShipConfig.MaxRollDeg * waveMult * (
				0.72 * math.sin((_simTime / ShipConfig.WaveRollPeriod) * math.pi * 2)
				+ 0.28 * math.sin((_simTime / (ShipConfig.WaveRollPeriod * 0.53)) * math.pi * 2 + 1.1)
			)
			local pitchWaveDeg = ShipConfig.MaxPitchDeg * waveMult * (
				0.75 * math.sin((_simTime / ShipConfig.WavePitchPeriod) * math.pi * 2)
				+ 0.25 * math.sin((_simTime / (ShipConfig.WavePitchPeriod * 0.61)) * math.pi * 2 + 0.7)
			)
			local heaveY = ShipConfig.WaveHeaveAmp * waveMult * (
				0.75 * math.sin((_simTime / 3.8) * math.pi * 2)
				+ 0.25 * math.sin((_simTime / 2.1) * math.pi * 2 + 0.5)
			)

			local alpha = math.clamp(dt * 3.0, 0, 1)
			_currentListDeg += (flood.ListBias * 7.5 - _currentListDeg) * alpha
			-- Weighty Banking Heel (±7.5 deg at FULL/OVERDRIVE speed!)
			local targetHeel = nav.SteerInput * 7.5 * math.clamp(math.abs(nav.Speed) / 15, 0, 1.25)
			_currentHeelDeg += (targetHeel - _currentHeelDeg) * alpha

			-- Throttle Bow-Pitch (+2.6 deg lift at OVERDRIVE/FULL, -2.2 deg dip on STOP/REV brake!)
			local thrFrac = tonumber(workspace:GetAttribute("VS08_ThrottleFrac")) or 0.75
			local targetThrottlePitch = if thrFrac > 0.8 then (thrFrac - 0.5) * 3.2 elseif thrFrac < 0.05 then -2.2 else 0.4
			local decay = math.exp(-dt * 2.8)
			_joltPitchDeg *= decay
			_joltRollDeg *= decay

			local krakenList = tonumber(workspace:GetAttribute("VS06_KrakenListBias")) or 0
			local waveRoll = tonumber(workspace:GetAttribute("VS06_WaveRollBias")) or 0
			local sinkRoll = tonumber(workspace:GetAttribute("VS07_SinkRollDeg")) or 0
			local sinkPitch = tonumber(workspace:GetAttribute("VS07_SinkPitchDeg")) or 0
			local sinkDepth = tonumber(workspace:GetAttribute("VS07_SinkDepthStuds")) or 0
			local totalRollDeg = rollWaveDeg + _currentListDeg + _currentHeelDeg + _joltRollDeg + krakenList + waveRoll + sinkRoll
			local totalPitchDeg = pitchWaveDeg + _joltPitchDeg + targetThrottlePitch + sinkPitch
			_currentRollDeg = totalRollDeg
			_currentPitchDeg = totalPitchDeg

			local draftDropY = -(flood.WaterLevel / 100) * 4.2 - sinkDepth
			local rollRad = math.rad(totalRollDeg)
			local pitchRad = math.rad(totalPitchDeg)

			if _bowSpray then
				_bowSpray.Enabled = nav.Speed > 2
				_bowSpray.Rate = math.min(25, math.max(0, nav.Speed) * 1.1)
			end
			-- Dynamic V-Shaped Stern Ocean Wake & Reverse Foam (capped for mobile particle budget)
			if _wakePort and _wakeStbd then
				local fwdRate = if nav.Speed > 2 then math.min(14, nav.Speed * 0.7) else 0
				_wakePort.Rate = fwdRate
				_wakeStbd.Rate = fwdRate
			end
			if _revFoam then
				_revFoam.Rate = if nav.Speed < -0.5 then math.min(24, math.abs(nav.Speed) * 3.0) else 0
			end
			if _sternWake then
				_sternWake.Enabled = math.abs(nav.Speed) > 1
				_sternWake.Rate = math.min(18, math.abs(nav.Speed) * 0.8)
			end

			if not FeatureFlags.MovingShipFallbackToAnchored then
				-- position, heading and speed come from NavigationService (VS-02/VS-03)
				local targetCF = ShipConfig.StartCFrame
					* CFrame.new(nav.X, heaveY + draftDropY, nav.Z) * CFrame.Angles(0, nav.Yaw, 0)
					* CFrame.Angles(pitchRad, 0, rollRad)

				if _alignPos and _alignOri then
					_alignPos.Position = targetCF.Position
					_alignOri.CFrame = targetCF
				end
			end

			onSnapshot({
				HeadingDeg = math.deg(nav.Yaw),
				Throttle = nav.Throttle,
				Lateral = nav.Lateral,
				Helmsman = nav.Helmsman,
				CorridorHalf = nav.CorridorHalf,
				RouteLength = ShipConfig.RouteLength,
				ProgressPct = nav.ProgressPct,
				LaneName = nav.LaneName,
				SalvageCount = nav.SalvageCount,
				SalvageScore = nav.SalvageScore,
				ReefHits = nav.ReefHits,
				Docked = nav.Docked,
				Arrived = nav.Arrived,
				WaterLevel = flood.WaterLevel,
				ActiveBreaches = flood.ActiveBreaches,
				PumpActive = flood.PumpActive,
				PumpTimeLeft = flood.PumpTimeLeft,
				FloodCritical = flood.FloodCritical,
				EngineFailed = crisis.EngineFailed,
				ElectricalFailed = crisis.ElectricalFailed,
				ActiveFires = crisis.ActiveFires,
				PowerOnline = crisis.PowerOnline,
				DistanceZ = _distanceZ,
				Speed = if FeatureFlags.MovingShipFallbackToAnchored then 0 else NavigationService.GetSpeed(),
				RollDeg = _currentRollDeg,
				PitchDeg = _currentPitchDeg,
				OOBRecoveries = _oobRecoveries,
			})
		end
	end)

	local oobInterval = 1 / ShipConfig.OOBCheckHz
	roundTrove:AddThread(function()
		while true do
			task.wait(oobInterval)
			local root = getHullRoot()
			if not root then
				continue
			end

			for _, player in ipairs(Players:GetPlayers()) do
				local character = player.Character
				local hrp = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if character and hrp and hrp:IsA("BasePart") then
					local graceAttr = character:GetAttribute("VS08_SpawnGraceUntil")
					if graceAttr == nil or os.clock() < (tonumber(graceAttr) or 0) then
						continue
					end
					local localPos = root.CFrame:PointToObjectSpace(hrp.Position)
					local outOfHullX = math.abs(localPos.X) > ShipConfig.ContainmentHalfX
					local outOfHullY = localPos.Y < ShipConfig.ContainmentMinY or localPos.Y > ShipConfig.ContainmentMaxY
					local outOfHullZ = math.abs(localPos.Z) > ShipConfig.ContainmentHalfZ
					local belowOcean = hrp.Position.Y < (ShipConfig.OceanY + ShipConfig.OOBKillOffsetY)

					if outOfHullX or outOfHullY or outOfHullZ or belowOcean then
						-- During PONR Evacuation or Port Pitstop, players are allowed outside the hull (ocean / dock)!
						local voyagePhase = workspace:GetAttribute("VS08_VoyagePhase")
						if workspace:GetAttribute("VS07_PONRActive") == true or workspace:GetAttribute("VS07_RoundEnding") == true or voyagePhase == "PORT_PITSTOP" then
							continue
						end
						local hum = character:FindFirstChildOfClass("Humanoid")
						if not hum or hum.Health <= 0 then
							continue
						end

						-- Case A: Hull Floor Tunneling (still inside ship X/Z footprint, clipped beneath floor!) -> Instant free snap-back!
						local tunneledBelowHull = (not outOfHullX) and (not outOfHullZ) and (localPos.Y < ShipConfig.ContainmentMinY)
						if tunneledBelowHull and not _overboardRescue[player] then
							_oobRecoveries += 1
							_ragdollTokens[player] = (_ragdollTokens[player] or 0) + 1
							hrp.Anchored = false
							character:PivotTo(ShipPhysicsRagdollService.GetSafeRecoveryCFrame())
							hrp.AssemblyLinearVelocity = root.AssemblyLinearVelocity
							hrp.AssemblyAngularVelocity = Vector3.zero
							ShipPhysicsRagdollService.RecoverRagdoll(player)
							continue
						end

						-- Case B: True Man Overboard (fell into ocean outside hull) -> Float safely on surface so void (-500) NEVER kills them!
						if _overboardRescue[player] then
							-- Keep buoyant at sea surface during countdown
							if hrp.Position.Y < (ShipConfig.OceanY - 1.5) then
								hrp.Anchored = true
								hrp.CFrame = CFrame.new(hrp.Position.X, ShipConfig.OceanY + 1.2, hrp.Position.Z)
								hrp.AssemblyLinearVelocity = Vector3.zero
							end
							continue
						end
						_overboardRescue[player] = true
						local rescueToken = (_overboardRescueTokens[player] or 0) + 1
						_overboardRescueTokens[player] = rescueToken
						local origChar = character
						_oobRecoveries += 1

						-- Hold player safely afloat at ocean surface during 2.5s pull-aboard (prevents FallenPartsDestroyHeight death!)
						hrp.Anchored = true
						hrp.CFrame = CFrame.new(hrp.Position.X, math.max(hrp.Position.Y, ShipConfig.OceanY + 1.2), hrp.Position.Z)
						hrp.AssemblyLinearVelocity = Vector3.zero
						hrp.AssemblyAngularVelocity = Vector3.zero

						local droppedTool = ToolRoleService.ClearPlayerTool(player)
						FishingService.ForceCancel(player)
						local rem = ReplicatedStorage:FindFirstChild("Remotes")
						local alertEv = rem and rem:FindFirstChild("VS06_DisasterAlert")
						if alertEv and alertEv:IsA("RemoteEvent") then
							alertEv:FireClient(player, {
								Action = "ManOverboard",
								Duration = 2.5,
								DroppedTool = droppedTool,
								Text = if droppedTool
									then "MAN OVERBOARD! TOOL DROPPED — PULLING ABOARD (2.5s)..."
									else "MAN OVERBOARD! PULLING ABOARD (2.5s)...",
							})
						end
						task.delay(2.5, function()
							if _overboardRescueTokens[player] ~= rescueToken then
								return
							end
							_overboardRescue[player] = nil
							if player.Parent == nil or player.Character ~= origChar or workspace:GetAttribute("VS07_PONRActive") == true then
								local cEnd = player.Character
								local hEnd = if cEnd then cEnd:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
								if hEnd and hEnd:IsA("BasePart") then hEnd.Anchored = false end
								return
							end
							local c2 = player.Character
							local hrp2 = if c2 then c2:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
							local hum2 = if c2 then c2:FindFirstChildOfClass("Humanoid") else nil
							if c2 and hrp2 and hrp2:IsA("BasePart") and hum2 and hum2.Health > 0 then
								_ragdollTokens[player] = (_ragdollTokens[player] or 0) + 1
								hrp2.Anchored = false
								c2:PivotTo(ShipPhysicsRagdollService.GetSafeRecoveryCFrame())
								hrp2.AssemblyLinearVelocity = ShipPhysicsRagdollService.GetShipLinearVelocity()
								hrp2.AssemblyAngularVelocity = Vector3.zero
								ShipPhysicsRagdollService.RecoverRagdoll(player)
								if alertEv and alertEv:IsA("RemoteEvent") then
									alertEv:FireClient(player, {
										Action = "Banner",
										Kind = "Clear",
										Text = if droppedTool
											then "PULLED ABOARD! GRAB TOOL FROM RACK!"
											else "MAN OVERBOARD PULLED BACK ABOARD!",
										Duration = 2.6,
									})
								end
							end
						end)
					end
				end
			end
		end
	end)
end

function ShipPhysicsRagdollService.GetSnapshot(): ShipStateSnapshot
	return {
		DistanceZ = _distanceZ,
		Speed = if FeatureFlags.MovingShipFallbackToAnchored then 0 else NavigationService.GetSpeed(),
		RollDeg = _currentRollDeg,
		PitchDeg = _currentPitchDeg,
		OOBRecoveries = _oobRecoveries,
	}
end

Players.PlayerRemoving:Connect(function(player: Player)
	ShipPhysicsRagdollService.ClearPlayerState(player, true)
end)

return ShipPhysicsRagdollService
