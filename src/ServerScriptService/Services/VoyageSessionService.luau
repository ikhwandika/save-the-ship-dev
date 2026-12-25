--!strict
-- VoyageSessionService: Studio Dev Start, Round-Scoped Trove Cleanup, In-Place Reset, & Validated Remotes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local FeatureFlags = require(Shared:WaitForChild("FeatureFlags"))
local MonetizationService = require(ServerShared:WaitForChild("MonetizationService"))
local OnboardingFunnel = require(ServerShared:WaitForChild("OnboardingFunnel"))
local SectorConfig = require(Shared:WaitForChild("SectorConfig"))
local ShipConfig = require(Shared:WaitForChild("ShipConfig"))
local ShipFrame = require(Shared:WaitForChild("Fishing"):WaitForChild("ShipFrame"))
local Trove = require(Shared:WaitForChild("Trove"))

local ShipBuilderService = require(script.Parent:WaitForChild("ShipBuilderService"))
local ShipPhysicsRagdollService = require(script.Parent:WaitForChild("ShipPhysicsRagdollService"))
local NavigationService = require(script.Parent:WaitForChild("NavigationService"))
local HullFloodingService = require(script.Parent:WaitForChild("HullFloodingService"))
local CrisisSystemsService = require(script.Parent:WaitForChild("CrisisSystemsService"))
local ToolRoleService = require(script.Parent:WaitForChild("ToolRoleService"))
local MiniGameService = require(script.Parent:WaitForChild("MiniGameService"))
local QuickCalloutService = require(script.Parent:WaitForChild("QuickCalloutService"))
local WeaponCombatService = require(script.Parent:WaitForChild("WeaponCombatService"))
local MonsterEventService = require(script.Parent:WaitForChild("MonsterEventService"))
local DisasterEventService = require(script.Parent:WaitForChild("DisasterEventService"))
local PacingDirectorService = require(script.Parent:WaitForChild("PacingDirectorService"))
local PortPitstopService = require(script.Parent:WaitForChild("PortPitstopService"))
local LifeboatPONRService = require(script.Parent:WaitForChild("LifeboatPONRService"))
local TelemetryService = require(script.Parent:WaitForChild("TelemetryService"))
local MatchSessionService = require(script.Parent:WaitForChild("MatchSessionService"))
local FishingService = require(script.Parent:WaitForChild("FishingService"))

local VoyageSessionService = {}

local _roundTrove: any = nil
local _roundId = 0
local _currentSector = 1
local _phase = "WAITING"
local _lastRemoteAt: { [Player]: number } = {}
local _playerSlots: { [Player]: number } = {}
local _cashOutPending: { [Player]: boolean } = {}
local _nextSlot = 1

local _remotesFolder: Folder
local _ragdollRemote: RemoteEvent
local _ragdollStateRemote: RemoteEvent
local _resetRemote: RemoteEvent
local _stateRemote: RemoteEvent

local function ensureRemotes()
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing and existing:IsA("Folder") then
		_remotesFolder = existing
	else
		_remotesFolder = Instance.new("Folder")
		_remotesFolder.Name = "Remotes"
		_remotesFolder.Parent = ReplicatedStorage
	end

	local function getOrCreateRemote(name: string): RemoteEvent
		local found = _remotesFolder:FindFirstChild(name)
		if found and found:IsA("RemoteEvent") then
			return found
		end
		local re = Instance.new("RemoteEvent")
		re.Name = name
		re.Parent = _remotesFolder
		return re
	end

	_ragdollRemote = getOrCreateRemote("VS01_RequestTestRagdoll")
	_ragdollStateRemote = getOrCreateRemote("VS01_RagdollStateChanged")
	_resetRemote = getOrCreateRemote("VS01_RequestResetRound")
	_stateRemote = getOrCreateRemote("VS01_ShipStateChanged")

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
	FishingService.SetZoneTensionCallback(PacingDirectorService.AddZoneTension)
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
	NavigationService.SetCastOffCallback(function()
		if _phase == "DOCKED" then
			VoyageSessionService.SetPhase("VOYAGE")
		end
		PacingDirectorService.OnCastOff()
	end)
	CrisisSystemsService.SetBoilerVentCallback(function(player: Player)
		NavigationService.VentBoilerHeat(player)
	end)
	LifeboatPONRService.Init(_remotesFolder, function()
		VoyageSessionService.ResetRound()
	end, function()
		NavigationService.ForceReleaseHelm()
		MonsterEventService.Reset()
		DisasterEventService.Reset()
	end)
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
		-- If PONR / Sinking is active, never teleport respawning player onto sunken hull
		if LifeboatPONRService.IsActive() then
			hrp.Anchored = true
			character:PivotTo(CFrame.new(hrp.Position.X, ShipConfig.OceanY + 2.0, hrp.Position.Z))
			hrp.AssemblyLinearVelocity = Vector3.zero
			return
		end
		character:SetAttribute("VS08_SpawnGraceUntil", os.clock() + 4.0)
		pcall(function()
			player:RequestStreamAroundAsync(ShipConfig.StartCFrame.Position)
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
	TelemetryService.LogEvent(player, "RoundJoined", { RoundId = _roundId })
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

	_roundId += 1
	local sectorInfo = SectorConfig.Get(sectorNumber)
	_currentSector = sectorInfo.Id
	VoyageSessionService.SetPhase("DOCKED")
	workspace:SetAttribute("VS01_RoundId", _roundId)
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
	FishingService.ResetForVoyage(_currentSector)
	-- Anchor all live players BEFORE destroying the lifeboat/resetting ship so nobody drops into ocean void!
	for _, player in ipairs(Players:GetPlayers()) do
		if _cashOutPending[player] or DataStoreProfileService.IsSessionReleased(player) then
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
	LifeboatPONRService.Reset(_roundId)
	ShipPhysicsRagdollService.ResetShipTransform()
	if preserveBoosts then
		ShipPhysicsRagdollService.SyncWaterLevel(HullFloodingService.GetWaterLevel())
	end

	for _, player in ipairs(Players:GetPlayers()) do
		if _cashOutPending[player] or DataStoreProfileService.IsSessionReleased(player) then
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
			TelemetryService.LogCrewEvent(Players:GetPlayers(), "CastOff", { RoundId = _roundId })
		end
		local pctNow = snap.ProgressPct or 0
		Workspace:SetAttribute("VS02_ProgressPct", pctNow)
		if pctNow >= 25 and not actMilestones[2] then
			actMilestones[2] = true
			TelemetryService.LogCrewEvent(Players:GetPlayers(), "Act2", { RoundId = _roundId })
		elseif pctNow >= 55 and not actMilestones[3] then
			actMilestones[3] = true
			TelemetryService.LogCrewEvent(Players:GetPlayers(), "Act3", { RoundId = _roundId })
		elseif pctNow >= 85 and not actMilestones[4] then
			actMilestones[4] = true
			TelemetryService.LogCrewEvent(Players:GetPlayers(), "Act4", { RoundId = _roundId })
		end
		if snap.Arrived and not PortPitstopService.IsPitstopActive() then
			VoyageSessionService.SetPhase("PORT_PITSTOP")
			MonsterEventService.Reset()
			DisasterEventService.Reset()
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
		if _phase ~= "PORT_PITSTOP" then
			LifeboatPONRService.Step(dt, snap.WaterLevel or 0, snap.SalvageScore or 0, false)
		end
		if not LifeboatPONRService.IsActive() and _phase ~= "PORT_PITSTOP" then
			-- Always step Monsters & Disasters even while Docked so [DEV] / early spawns never freeze!
			MonsterEventService.Step(dt, PacingDirectorService.GetPreset())
			DisasterEventService.Step(dt)
		end
		if not LifeboatPONRService.IsActive() and not snap.Docked then
			if _phase == "VOYAGE" and not snap.Arrived then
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
		local payload = {
			RoundId = _roundId,
			Sector = _currentSector,
			Phase = _phase,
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
			_roundId, _phase, snap.DistanceZ or 0, snap.Speed or 0, snap.RollDeg or 0, snap.PitchDeg or 0,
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

function VoyageSessionService.StartRound()
	for _, p in ipairs(Players:GetPlayers()) do
		if not PortPitstopService.IsCashOutInFlight(p) then
			_cashOutPending[p] = nil
			p:SetAttribute("STS_CashOutPending", false)
		end
	end
	for p in pairs(_cashOutPending) do
		if not p.Parent or not PortPitstopService.IsCashOutInFlight(p) then
			_cashOutPending[p] = nil
		end
	end
	startVoyageLoop(1, false)
end

function VoyageSessionService.AdvanceSector(nextSector: number)
	startVoyageLoop(nextSector, true)
end

function VoyageSessionService.ResetRound()
	_phase = "RESETTING"
	VoyageSessionService.StartRound()
end

function VoyageSessionService.GetRoundId(): number
	return _roundId
end

function VoyageSessionService.GetCurrentSector(): number
	return _currentSector
end

function VoyageSessionService.MarkCashOutPending(player: Player, pending: boolean)
	if pending then
		_cashOutPending[player] = true
	else
		_cashOutPending[player] = nil
	end
end

function VoyageSessionService.GetActiveCrewCount(): number
	local count = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if not _cashOutPending[p] and not DataStoreProfileService.IsSessionReleased(p) then
			count += 1
		end
	end
	return count
end

function VoyageSessionService.SetPhase(phase: string)
	_phase = phase
	workspace:SetAttribute("VS08_VoyagePhase", phase)
	workspace:SetAttribute("VS01_Phase", phase)
end

function VoyageSessionService.GetPhase(): string
	return _phase
end

function VoyageSessionService.Init()
	ensureRemotes()
	PortPitstopService.Init(ReplicatedStorage:WaitForChild("Remotes") :: Folder)
	PortPitstopService.SetCrewCallbacks(VoyageSessionService.MarkCashOutPending, VoyageSessionService.GetActiveCrewCount)
	PortPitstopService.SetPhaseCallback(VoyageSessionService.SetPhase)
	NavigationService.SetPhaseCallback(VoyageSessionService.SetPhase)
	PortPitstopService.EnsureBuilt()

	local vessel = ShipBuilderService.EnsureBuilt()
	ShipPhysicsRagdollService.AttachVessel(vessel)
	NavigationService.AttachVessel(vessel)
	HullFloodingService.AttachVessel(vessel)
	CrisisSystemsService.AttachVessel(vessel)
	ToolRoleService.AttachVessel(vessel)

	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		_lastRemoteAt[player] = nil
		_playerSlots[player] = nil
		_cashOutPending[player] = nil
		ShipPhysicsRagdollService.ClearPlayerState(player)
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		bindPlayer(player)
	end

	_ragdollRemote.OnServerEvent:Connect(function(player: Player)
		if not FeatureFlags.IsDevAuthorized(player) or _phase ~= "VOYAGE" or isRateLimited(player) then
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
