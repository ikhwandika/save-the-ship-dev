--!strict
-- VoyageStateMachine (AR-7): Single authoritative Gameplay VoyagePhase state machine & domain event bus.
-- Replaces all manual _*Cb callback wiring across VoyageSessionService, NavigationService,
-- CrisisSystemsService, PortPitstopService, and LifeboatPONRService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Core = Shared:WaitForChild("Core")

local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local PlayerLifecycle = require(ServerShared:WaitForChild("PlayerLifecycle"))
local Signal = require(Core:WaitForChild("Signal"))
local StateSchema = require(Core:WaitForChild("StateSchema"))

export type VoyagePhase = StateSchema.VoyagePhase

local VoyageStateMachine = {}

VoyageStateMachine.PhaseChanged = Signal.new() :: Signal.Signal<VoyagePhase, VoyagePhase>
VoyageStateMachine.RoundResetRequested = Signal.new() :: Signal.Signal<>
VoyageStateMachine.StopThreatsRequested = Signal.new() :: Signal.Signal<>
VoyageStateMachine.CastOffRequested = Signal.new() :: Signal.Signal<>
VoyageStateMachine.BoilerVented = Signal.new() :: Signal.Signal<Player>

local _phase: VoyagePhase = StateSchema.VoyagePhase.WAITING
local _roundId = 0
local _cashOutPending: { [Player]: boolean } = {}
local _lifecycleBound = false

local function ensureLifecycleBound()
	if _lifecycleBound then
		return
	end
	_lifecycleBound = true
	PlayerLifecycle.OnPlayerRemoving(function(player: Player)
		_cashOutPending[player] = nil
	end)
end

function VoyageStateMachine.GetPhase(): VoyagePhase
	return _phase
end

function VoyageStateMachine.SetPhase(nextPhase: VoyagePhase)
	if not StateSchema.IsValidVoyagePhase(nextPhase) then
		warn("[VoyageStateMachine] Rejected invalid VoyagePhase:", tostring(nextPhase))
		return
	end
	local prev = _phase
	_phase = nextPhase
	Workspace:SetAttribute(StateSchema.WorkspaceAttr.VoyagePhase, nextPhase)
	if prev ~= nextPhase then
		VoyageStateMachine.PhaseChanged:Fire(nextPhase, prev)
	end
end

function VoyageStateMachine.GetRoundId(): number
	return _roundId
end

function VoyageStateMachine.IncrementRoundId(): number
	_roundId += 1
	Workspace:SetAttribute(StateSchema.WorkspaceAttr.RoundId, _roundId)
	return _roundId
end

function VoyageStateMachine.SetCashOutPending(player: Player, pending: boolean)
	ensureLifecycleBound()
	if pending then
		_cashOutPending[player] = true
	else
		_cashOutPending[player] = nil
	end
end

function VoyageStateMachine.IsCashOutPending(player: Player): boolean
	return _cashOutPending[player] == true
end

function VoyageStateMachine.ClearCashOutPending(exceptInFlightFn: ((Player) -> boolean)?)
	for _, p in ipairs(Players:GetPlayers()) do
		if not (exceptInFlightFn and exceptInFlightFn(p)) then
			_cashOutPending[p] = nil
			p:SetAttribute(StateSchema.PlayerAttr.CashOutPending, false)
		end
	end
	for p in pairs(_cashOutPending) do
		if not p.Parent or not (exceptInFlightFn and exceptInFlightFn(p)) then
			_cashOutPending[p] = nil
		end
	end
end

function VoyageStateMachine.GetActiveCrewCount(): number
	local count = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if not _cashOutPending[p] and not DataStoreProfileService.IsSessionReleased(p) then
			count += 1
		end
	end
	return count
end

return VoyageStateMachine
