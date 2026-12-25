--!strict
-- VoyageSessionService: Studio Dev Start, Round-Scoped Trove Cleanup, In-Place Reset, & Validated Remotes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Core"):WaitForChild("Net"))
local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local PlayerLifecycle = require(ServerShared:WaitForChild("PlayerLifecycle"))
local FeatureFlags = require(Shared:WaitForChild("Config"):WaitForChild("FeatureFlags"))
local MonetizationService = require(ServerShared:WaitForChild("MonetizationService"))
local OnboardingFunnel = require(ServerShared:WaitForChild("OnboardingFunnel"))
local SectorConfig = require(Shared:WaitForChild("Config"):WaitForChild("SectorConfig"))
local ShipConfig = require(Shared:WaitForChild("Config"):WaitForChild("ShipConfig"))
local ShipFrame = require(Shared:WaitForChild("Fishing"):WaitForChild("ShipFrame"))
local Trove = require(Shared:WaitForChild("Core"):WaitForChild("Trove"))

local ShipBuilderService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("ShipBuilderService"))
local ShipPhysicsRagdollService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("ShipPhysicsRagdollService"))
local NavigationService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("NavigationService"))
local HullFloodingService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("HullFloodingService"))
local CrisisSystemsService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("CrisisSystemsService"))
local ToolRoleService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("ToolRoleService"))
local MiniGameService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("MiniGameService"))
local QuickCalloutService = require(script.Parent.Parent:WaitForChild("Social"):WaitForChild("QuickCalloutService"))
local WeaponCombatService = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("WeaponCombatService"))
local MonsterEventService = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("MonsterEventService"))
local DisasterEventService = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("DisasterEventService"))
local PacingDirectorService = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("PacingDirectorService"))
local PortPitstopService = require(script.Parent.Parent:WaitForChild("Economy"):WaitForChild("PortPitstopService"))
local LifeboatPONRService = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("LifeboatPONRService"))
local TelemetryService = require(script.Parent.Parent:WaitForChild("Social"):WaitForChild("TelemetryService"))
local MatchSessionService = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("MatchSessionService"))
local VoyageStateMachine = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("VoyageStateMachine"))
local FishingService = require(script.Parent.Parent:WaitForChild("Economy"):WaitForChild("FishingService"))

local VoyageSessionService = {}

local _roundTrove: any = nil
local _currentSector = 1
local _lastRemoteAt: { [Player]: number } = {}
local _playerSlots: { [Player]: number } = {}
local _nextSlot = 1

local _remotesFolder: Folder
local _ragdollRemote: RemoteEvent
local _ragdollStateRemote: RemoteEvent
local _resetRemote: RemoteEvent
local _stateRemote: RemoteEvent

local function ensureRemotes()
	_remotesFolder = Net.GetRemotesFolder()

	_ragdollRemote = Net.GetEvent(Net.Events.VS01_RequestTestRagdoll)
	_ragdollStateRemote = Net.GetEvent(Net.Events.VS01_RagdollStateChanged)
	_resetRemote = Net.GetEvent(Net.Events.VS01_RequestResetRound)
	_stateRemote = Net.GetEvent(Net.Events.VS01_ShipStateChanged)

	ShipPhysicsRagdollService.SetRagdollRemote(_ragdollStateRemote)
	HullFloodingService.SetActiveCrewCountProvider(VoyageSessionService.GetActiveCrewCount)
	MonsterEventService.SetActiveCrewCountProvider(VoyageSessionService.GetActiveCrewCount)
	PacingDirectorService.SetActiveCrewCountProvider(VoyageSessionService.GetActiveCrewCount)
	NavigationService.Init(_remotesFolder)
	HullFloodingService.Init(_remotesFolder)
	CrisisSystemsService.Init(_remotesFolder)
	ToolRoleService.Init(_remotesFolder)
	MiniGameService.Init(_remotesFolder)
	QuickCalloutService.Init(_remotesFolder)
	WeaponCombatService.Init(_remotesFolder)
	MonsterEventService.Init(_remotesFolder)
	DisasterEventService.Init(_remotesFolder)
	MatchSessionService.Init(_remotesFolder)
	FishingService.Init(_remotesFolder)
	PacingDirectorService.Init(_remotesFolder, function()
		LifeboatPONRService.TriggerPONR()
	end)
	WeaponCombatService.SetHitHandler(function(shooter: Player, targetPart: Instance, hitPos: Vector3, dmg: number, knockback: number): boolean
		local mineId = targetPart:GetAttribute("VS08_SeaMineId")
		if type(mineId) ~= "string" then
			local pm = targetPart:FindFirstAncestorOfClass("Model")
			mineId = if pm then pm:GetAttribute("VS08_SeaMineId") else nil
		end
		if type(mineId) == "string" then
			return NavigationService.DetonateSeaMine(mineId, true, shooter)
		end

		local barrelId = targetPart:GetAttribute("VS08_SupplyBarrelId")
		if type(barrelId) ~= "string" then
			local pm = targetPart:FindFirstAncestorOfClass("Model")
			barrelId = if pm then pm:GetAttribute("VS08_SupplyBarrelId") else nil
		end
		if type(barrelId) == "string" then
			return NavigationService.CollectSupplyBarrel(barrelId, true, shooter)
		end

		return MonsterEventService.ApplyShotDamage(shooter, targetPart, hitPos, dmg, knockback)
	end)
	VoyageStateMachine.CastOffRequested:Connect(function()
		if VoyageStateMachine.GetPhase() == "DOCKED" then
			VoyageStateMachine.SetPhase("VOYAGE")
		end
		PacingDirectorService.OnCastOff()
	end)
	VoyageStateMachine.BoilerVented:Connect(function(player: Player)
		NavigationService.VentBoilerHeat(player)
	end)
	VoyageStateMachine.RoundResetRequested:Connect(function()
		VoyageSessionService.ResetRound()
	end)
	VoyageStateMachine.StopThreatsRequested:Connect(function()
		NavigationService.FreezeForPONR()
		MonsterEventService.Reset()
		DisasterEventService.Reset()
		CrisisSystemsService.Reset()
		HullFloodingService.ClearBreachesForPONR()
		MiniGameService.Reset()
	end)
	LifeboatPONRService.Init(_remotesFolder)
end

local function isRateLimited(player: Player): boolean
	local now = os.clock()
	local prev = _lastRemoteAt[player] or 0
	if (now - prev) < ShipConfig.RemoteCooldownSec then
		return true
	end
	_lastRemoteAt[player] = now
	return false
end

local function placeCharacterOnDeck(player: Player, character: Model)
	-- Clear stale overboard / ragdoll state on fresh respawn & grant generous grace during streaming/placement
	ShipPhysicsRagdollService.ClearPlayerState(player)
	character:SetAttribute("VS08_SpawnGraceUntil", os.clock() + 4.0)
	local hrp = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not hrp or player.Character ~= character then
		return
	end
	local slot = _playerSlots[player] or 1

	local function snapToDeck()
		if not hrp.Parent or player.Character ~= character then
			return
		end
		-- If PONR / Sinking is active, spawn unanchored near the lifeboat/surface so player can still swim & board!
		if Workspace:GetAttribute("VS07_PONRActive") == true then
			local lbPos = LifeboatPONRService.GetLifeboatPosition()
			local spawnPos = if lbPos
				then Vector3.new(lbPos.X, math.max(ShipConfig.OceanY + 2.0, lbPos.Y), lbPos.Z)
				else Vector3.new(hrp.Position.X, ShipConfig.OceanY + 2.0, hrp.Position.Z)
			hrp.Anchored = false
			character:PivotTo(CFrame.new(spawnPos))
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			return
		end
		character:SetAttribute("VS08_SpawnGraceUntil", os.clock() + 4.0)
		local targetCF = ShipPhysicsRagdollService.GetDeckSpawnCFrame(slot)
		pcall(function()
			player:RequestStreamAroundAsync(targetCF.Position)
		end)
		if not hrp.Parent or player.Character ~= character then
			return
		end
		hrp.Anchored = false
		character:PivotTo(ShipPhysicsRagdollService.GetDeckSpawnCFrame(slot))
		hrp.AssemblyLinearVelocity = ShipPhysicsRagdollService.GetShipLinearVelocity()
		hrp.AssemblyAngularVelocity = Vector3.zero
		character:SetAttribute("VS08_SpawnGraceUntil", os.clock() + 1.5)
	end

	task.wait(0.08)
	snapToDeck()
	-- Verify after client replication handshake (prevents SpawnLocation origin override on moving ship!)
	task.delay(0.28, function()
		if not hrp.Parent or player.Character ~= character then
			return
		end
		local vessel = workspace:FindFirstChild("SaveTheShip_Vessel")
		local root = if vessel and vessel:IsA("Model") then vessel.PrimaryPart else nil
		if root then
			local lp = root.CFrame:PointToObjectSpace(hrp.Position)
			if math.abs(lp.X) > 28 or math.abs(lp.Z) > 70 or lp.Y < 8 then
				snapToDeck()
			end
		end
	end)
end

local function bindPlayer(player: Player)
	if not _playerSlots[player] then
		_playerSlots[player] = _nextSlot
		_nextSlot += 1
	end
	TelemetryService.LogEvent(player, "RoundJoined", { RoundId = VoyageStateMachine.GetRoundId() })
	player.CharacterAdded:Connect(function(char)
		placeCharacterOnDeck(player, char)
	end)
	if player.Character then
		task.defer(placeCharacterOnDeck, player, player.Character)
	end
end

local function startVoyageLoop(sectorNumber: number, preserveBoosts: boolean)
	if _roundTrove then
		_roundTrove:Clean()
		_roundTrove = nil
	end

	local roundId = VoyageStateMachine.IncrementRoundId()
	local sectorInfo = SectorConfig.Get(sectorNumber)
	_currentSector = sectorInfo.Id
	VoyageStateMachine.SetPhase("DOCKED")
	workspace:SetAttribute("STS_CurrentSector", _currentSector)
	workspace:SetAttribute("STS_SectorThemeKey", sectorInfo.ThemeKey)
	if not preserveBoosts then
		MonetizationService.ResetRoundBoost()
	end
	local trove = Trove.new()
	_roundTrove = trove

	local vessel = ShipBuilderService.EnsureBuilt()
	ShipBuilderService.ResetSeaMines()
	ShipBuilderService.ResetSupplyBarrels()
	ShipPhysicsRagdollService.AttachVessel(vessel)
	NavigationService.AttachVessel(vessel)
	NavigationService.Reset(_currentSector)
	HullFloodingService.AttachVessel(vessel)
	if not preserveBoosts then
		HullFloodingService.Reset()
		PortPitstopService.ResetRunUpgrades()
	else
		HullFloodingService.PrepareNextSector()
	end
	PortPitstopService.SetGangplankVisible(false)
	PortPitstopService.ApplySectorBiome(_currentSector)
	CrisisSystemsService.AttachVessel(vessel)
	CrisisSystemsService.Reset()
	ToolRoleService.AttachVessel(vessel)
	ToolRoleService.Reset()
	MiniGameService.Reset()
	WeaponCombatService.Reset()
	MonsterEventService.AttachVessel(vessel)
	MonsterEventService.Reset()
	DisasterEventService.AttachVessel(vessel)
	DisasterEventService.Reset()
	PacingDirectorService.Reset()
	FishingService.ResetForVoyage(_currentSector, function(p: Player): boolean
		return PortPitstopService.ShouldPreserveVoyageBag(p) or LifeboatPONRService.ShouldPreserveVoyageBag(p)
	end)
	-- Anchor all live players BEFORE destroying the lifeboat/resetting ship so nobody drops into ocean void!
	for _, player in ipairs(Players:GetPlayers()) do
		if VoyageStateMachine.IsCashOutPending(player) or DataStoreProfileService.IsSessionReleased(player) then
			continue
		end
		OnboardingFunnel.LogStep(player, 3, "GameplayLoadedAndStarted")
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			hrp.Anchored = true
			hrp.AssemblyLinearVelocity = Vector3.zero
		end
	end

	LifeboatPONRService.AttachVessel(vessel)
	LifeboatPONRService.Reset(roundId)
	-- Re-anchor non-cashout players after LifeboatPONRService.Reset unanchors them so nobody drops during ResetShipTransform / streaming
	for _, player in ipairs(Players:GetPlayers()) do
		if VoyageStateMachine.IsCashOutPending(player) or DataStoreProfileService.IsSessionReleased(player) then
			continue
		end
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			hrp.Anchored = true
			hrp.AssemblyLinearVelocity = Vector3.zero
		end
	end
	ShipPhysicsRagdollService.ResetShipTransform()
	if preserveBoosts then
		ShipPhysicsRagdollService.SyncWaterLevel(HullFloodingService.GetWaterLevel())
	end

	for _, player in ipairs(Players:GetPlayers()) do
		if VoyageStateMachine.IsCashOutPending(player) or DataStoreProfileService.IsSessionReleased(player) then
			continue
		end
		ShipPhysicsRagdollService.RecoverRagdoll(player)
		task.spawn(function()
			local char = player.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if not char or not hrp or not hum or hum.Health <= 0 then
				-- Player died in void while waiting on Newspaper -> force clean respawn on deck!
				pcall(function()
					player:LoadCharacterAsync()
				end)
			else
				placeCharacterOnDeck(player, char)
			end
		end)
	end

	local castOffLogged = false
	local actMilestones: { [number]: boolean } = {}
	local outcomeLogged = false
	local lastBroadcastSig = ""
	local lastBroadcastAt = 0

	ShipPhysicsRagdollService.StartSimulation(trove, function(snap)
		if #Players:GetPlayers() == 0 then
			return
		end
		local dt = 1 / ShipConfig.SimTickHz
		local now = os.clock()
		if not snap.Docked and not castOffLogged then
			castOffLogged = true
			TelemetryService.LogCrewEvent(Players:GetPlayers(), "CastOff", { RoundId = roundId })
		end
		local pctNow = snap.ProgressPct or 0
		Workspace:SetAttribute("VS02_ProgressPct", pctNow)
		if pctNow >= 25 and not actMilestones[2] then
			actMilestones[2] = true
			TelemetryService.LogCrewEvent(Players:GetPlayers(), "Act2", { RoundId = roundId })
		elseif pctNow >= 55 and not actMilestones[3] then
			actMilestones[3] = true
			TelemetryService.LogCrewEvent(Players:GetPlayers(), "Act3", { RoundId = roundId })
		elseif pctNow >= 85 and not actMilestones[4] then
			actMilestones[4] = true
			TelemetryService.LogCrewEvent(Players:GetPlayers(), "Act4", { RoundId = roundId })
		end
		if snap.Arrived and not PortPitstopService.IsPitstopActive() and not LifeboatPONRService.IsActive() then
			VoyageStateMachine.SetPhase("PORT_PITSTOP")
			MonsterEventService.Reset()
			DisasterEventService.Reset()
			CrisisSystemsService.Reset()
			MiniGameService.Reset()
			HullFloodingService.PrepareNextSector()
			PortPitstopService.EnterPortPitstop(
				_currentSector,
				snap.SalvageScore or 0,
				VoyageSessionService.AdvanceSector,
				VoyageSessionService.StartRound
			)
		end
		if snap.Arrived and not outcomeLogged then
			outcomeLogged = true
			TelemetryService.LogCrewEvent(Players:GetPlayers(), "RoundOutcome", { Outcome = "Arrived", WaterLevel = snap.WaterLevel or 0 })
		elseif LifeboatPONRService.IsActive() and not outcomeLogged then
			outcomeLogged = true
			TelemetryService.LogCrewEvent(Players:GetPlayers(), "RoundOutcome", { Outcome = "PONR", WaterLevel = snap.WaterLevel or 0 })
		end
		local phaseNow = VoyageStateMachine.GetPhase()
		if phaseNow ~= "PORT_PITSTOP" then
			LifeboatPONRService.Step(dt, snap.WaterLevel or 0, snap.SalvageScore or 0, false)
		end
		if not LifeboatPONRService.IsActive() and phaseNow ~= "PORT_PITSTOP" then
			-- Always step Monsters & Disasters even while Docked so [DEV] / early spawns never freeze!
			MonsterEventService.Step(dt, PacingDirectorService.GetPreset())
			DisasterEventService.Step(dt)
		end
		if not LifeboatPONRService.IsActive() and not snap.Docked then
			if phaseNow == "VOYAGE" and not snap.Arrived then
				local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
				local shipRoot = if vessel and vessel:IsA("Model") then vessel.PrimaryPart else nil
				FishingService.StepShipZone(shipRoot)
			else
				FishingService.StepShipZone(nil)
			end
			PacingDirectorService.Step(
				dt,
				snap.ProgressPct or 0,
				snap.Arrived == true,
				{
					WaterLevel = snap.WaterLevel or 0,
					ActiveBreaches = snap.ActiveBreaches or 0,
					PumpActive = snap.PumpActive == true,
					PumpTimeLeft = 0,
					FloodCritical = snap.FloodCritical == true,
					ListBias = 0,
				},
				{
					EngineFailed = snap.EngineFailed == true,
					ElectricalFailed = snap.ElectricalFailed == true,
					ActiveFires = snap.ActiveFires or 0,
					FireAtPump = false,
					PowerOnline = not (snap.ElectricalFailed == true),
					EngineFactor = if snap.EngineFailed then 0.15 else 1.0,
				}
			)
		end
		local phaseForPayload = VoyageStateMachine.GetPhase()
		local payload = {
			RoundId = roundId,
			Sector = _currentSector,
			Phase = phaseForPayload,
			DistanceZ = snap.DistanceZ,
			Speed = snap.Speed,
			RollDeg = snap.RollDeg,
			PitchDeg = snap.PitchDeg,
			OOBRecoveries = snap.OOBRecoveries,
			HeadingDeg = snap.HeadingDeg,
			Throttle = snap.Throttle,
			Lateral = snap.Lateral,
			Helmsman = snap.Helmsman,
			CorridorHalf = snap.CorridorHalf,
			RouteLength = snap.RouteLength,
			ProgressPct = snap.ProgressPct,
			LaneName = snap.LaneName,
			SalvageCount = snap.SalvageCount,
			SalvageScore = snap.SalvageScore,
			ReefHits = snap.ReefHits,
			Arrived = snap.Arrived,
			WaterLevel = snap.WaterLevel,
			ActiveBreaches = snap.ActiveBreaches,
			PumpActive = snap.PumpActive,
			PumpTimeLeft = snap.PumpTimeLeft,
			FloodCritical = snap.FloodCritical,
			EngineFailed = snap.EngineFailed,
			ElectricalFailed = snap.ElectricalFailed,
			ActiveFires = snap.ActiveFires,
			PowerOnline = snap.PowerOnline,
		}
		-- Dirty-check + 0.5s keepalive to avoid redundant full-table FireAllClients churn when idle
		local sig = string.format(
			"%d|%s|%.1f|%.1f|%.1f|%.1f|%d|%.1f|%.2f|%s|%d|%d|%d|%s|%.1f|%d|%s|%s|%s|%s|%d|%s",
			roundId, phaseForPayload, snap.DistanceZ or 0, snap.Speed or 0, snap.RollDeg or 0, snap.PitchDeg or 0,
			snap.OOBRecoveries or 0, snap.HeadingDeg or 0, snap.Throttle or 0, tostring(snap.Helmsman or ""),
			snap.ProgressPct or 0, snap.SalvageCount or 0, snap.ReefHits or 0, tostring(snap.Arrived == true),
			snap.WaterLevel or 0, snap.ActiveBreaches or 0, tostring(snap.PumpActive == true),
			tostring(snap.FloodCritical == true), tostring(snap.EngineFailed == true),
			tostring(snap.ElectricalFailed == true), snap.ActiveFires or 0, tostring(snap.PowerOnline == true)
		)
		if (sig ~= lastBroadcastSig or (now - lastBroadcastAt) >= 0.5) and _stateRemote then
			lastBroadcastSig = sig
			lastBroadcastAt = now
			_stateRemote:FireAllClients(payload)
		end
	end)
end

local _resetInFlight = false
function VoyageSessionService.StartRound()
	if _resetInFlight then
		return
	end
	_resetInFlight = true
	local ok, err = pcall(function()
		LifeboatPONRService.DrainBanking(6.0)
		VoyageStateMachine.ClearCashOutPending(PortPitstopService.IsCashOutInFlight)
		startVoyageLoop(1, false)
	end)
	_resetInFlight = false
	if not ok then
		warn("[VoyageSessionService] StartRound error: " .. tostring(err))
	end
end

function VoyageSessionService.AdvanceSector(nextSector: number)
	if _resetInFlight then
		return
	end
	_resetInFlight = true
	local ok, err = pcall(startVoyageLoop, nextSector, true)
	_resetInFlight = false
	if not ok then
		warn("[VoyageSessionService] AdvanceSector error: " .. tostring(err))
	end
end

function VoyageSessionService.ResetRound()
	VoyageStateMachine.SetPhase("RESETTING")
	VoyageSessionService.StartRound()
end

function VoyageSessionService.GetRoundId(): number
	return VoyageStateMachine.GetRoundId()
end

function VoyageSessionService.GetCurrentSector(): number
	return _currentSector
end

function VoyageSessionService.MarkCashOutPending(player: Player, pending: boolean)
	VoyageStateMachine.SetCashOutPending(player, pending)
end

function VoyageSessionService.GetActiveCrewCount(): number
	return VoyageStateMachine.GetActiveCrewCount()
end

function VoyageSessionService.SetPhase(phase: string)
	VoyageStateMachine.SetPhase(phase :: any)
end

function VoyageSessionService.GetPhase(): string
	return VoyageStateMachine.GetPhase()
end

function VoyageSessionService.Init()
	ensureRemotes()
	PortPitstopService.Init(Net.GetRemotesFolder())
	PortPitstopService.EnsureBuilt()

	local vessel = ShipBuilderService.EnsureBuilt()
	ShipPhysicsRagdollService.AttachVessel(vessel)
	NavigationService.AttachVessel(vessel)
	HullFloodingService.AttachVessel(vessel)
	CrisisSystemsService.AttachVessel(vessel)
	ToolRoleService.AttachVessel(vessel)

	PlayerLifecycle.OnPlayerAdded(bindPlayer)
	PlayerLifecycle.OnPlayerRemoving(function(player: Player)
		_lastRemoteAt[player] = nil
		_playerSlots[player] = nil
		ShipPhysicsRagdollService.ClearPlayerState(player)
	end)

	_ragdollRemote.OnServerEvent:Connect(function(player: Player)
		if not FeatureFlags.IsDevAuthorized(player) or VoyageStateMachine.GetPhase() ~= "VOYAGE" or isRateLimited(player) then
			return
		end
		ShipPhysicsRagdollService.TriggerRagdoll(player, 1.8, Vector3.new(10, 14, -6))
	end)

	_resetRemote.OnServerEvent:Connect(function(player: Player)
		if not FeatureFlags.IsDevAuthorized(player) or isRateLimited(player) then
			return
		end
		VoyageSessionService.ResetRound()
	end)
end

return VoyageSessionService
