--!strict
-- HUDModeController: Cross-place single-owner HUDMode router & ScreenGui.Enabled suppression arbiter.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Core = Shared:WaitForChild("Core")
local ClientState = require(Core:WaitForChild("ClientState"))
local PlaceConfig = require(Shared:WaitForChild("Config"):WaitForChild("PlaceConfig"))
local Signal = require(Core:WaitForChild("Signal"))
local StateSchema = require(Core:WaitForChild("StateSchema"))
local Trove = require(Shared:WaitForChild("Core"):WaitForChild("Trove"))

export type HUDMode = StateSchema.HUDMode

local WSAttr = StateSchema.WorkspaceAttr
local PlAttr = StateSchema.PlayerAttr
local Modes = StateSchema.HUDMode

local HUDModeController = {}
HUDModeController.OnModeChanged = Signal.new() :: Signal.Signal<HUDMode, HUDMode>
HUDModeController.OnCrisisChanged = Signal.new() :: Signal.Signal<boolean, boolean>

local _initialized = false
local _isLobby = false
local _trove = Trove.new()
local _currentMode: HUDMode = Modes.DOCKED
local _hasActiveCrisis = false

local _registeredGuis: { [string]: ScreenGui } = {}
local _suppressions: { [string]: { [string]: boolean } } = {}

local function computeCrisis(): boolean
	if _isLobby then
		return false
	end
	local breaches = tonumber(Workspace:GetAttribute(WSAttr.ActiveBreachCount)) or 0
	if breaches > 0 then
		return true
	end
	if (tonumber(Workspace:GetAttribute(WSAttr.ActiveFires)) or 0) > 0 then
		return true
	end
	if Workspace:GetAttribute(WSAttr.EngineFailed) == true then
		return true
	end
	if (tonumber(Workspace:GetAttribute(WSAttr.WaterLevel)) or 0) >= 70 then
		return true
	end
	if Workspace:GetAttribute(WSAttr.DisasterActive) == true then
		return true
	end
	if Workspace:GetAttribute(WSAttr.PowerOutage) == true then
		return true
	end
	if Workspace:GetAttribute(WSAttr.ElectrifiedWater) == true then
		return true
	end
	local monsters = tonumber(Workspace:GetAttribute(WSAttr.ActiveMonsters)) or 0
	if monsters > 0 then
		return true
	end
	local crabs = tonumber(Workspace:GetAttribute(WSAttr.ActiveCrabs)) or 0
	if crabs > 0 then
		return true
	end
	return false
end

local function computeMode(crisisActive: boolean): HUDMode
	if _isLobby then
		return Modes.LOBBY
	end

	local localPlayer = Players.LocalPlayer
	local inLifeboat = if localPlayer then localPlayer:GetAttribute(PlAttr.InLifeboat) == true else false
	if Workspace:GetAttribute(WSAttr.PONRActive) == true or inLifeboat then
		return Modes.PONR
	end

	local phase = tostring(Workspace:GetAttribute(WSAttr.VoyagePhase) or "")
	if phase == StateSchema.VoyagePhase.PORT_PITSTOP then
		return Modes.PORT
	end

	local isHelmsman = if localPlayer then localPlayer:GetAttribute(PlAttr.IsHelmsman) == true else false
	if isHelmsman then
		return Modes.HELM
	end

	local activeSlot = if localPlayer then tostring(localPlayer:GetAttribute(PlAttr.ActiveSlot) or "") else ""
	if activeSlot == "Rod" then
		return Modes.FISHING
	end

	if crisisActive then
		return Modes.CRISIS
	end

	return Modes.DOCKED
end

local function recompute()
	local nextCrisis = computeCrisis()
	if nextCrisis ~= _hasActiveCrisis then
		local prevCrisis = _hasActiveCrisis
		_hasActiveCrisis = nextCrisis
		ClientState.Set("HasActiveCrisis", nextCrisis)
		HUDModeController.OnCrisisChanged:Fire(nextCrisis, prevCrisis)
	end

	local nextMode = computeMode(nextCrisis)
	if nextMode ~= _currentMode then
		local prevMode = _currentMode
		_currentMode = nextMode
		ClientState.Set("HUDMode", nextMode)
		HUDModeController.OnModeChanged:Fire(nextMode, prevMode)
	end
end

local function isGuiSuppressedInternal(guiName: string): boolean
	local sources = _suppressions[guiName]
	if not sources then
		return false
	end
	return next(sources) ~= nil
end

local function applyGuiSuppression(guiName: string)
	local gui = _registeredGuis[guiName]
	if not gui or not gui.Parent then
		local localPlayer = Players.LocalPlayer
		local pg = if localPlayer then localPlayer:FindFirstChildOfClass("PlayerGui") else nil
		local found = if pg then pg:FindFirstChild(guiName) else nil
		if found and found:IsA("ScreenGui") then
			gui = found
			_registeredGuis[guiName] = found
		else
			return
		end
	end
	local wantEnabled = not isGuiSuppressedInternal(guiName)
	if gui.Enabled ~= wantEnabled then
		gui.Enabled = wantEnabled
	end
end

function HUDModeController.Init(isLobby: boolean?)
	if _initialized then
		return
	end
	_initialized = true

	if isLobby ~= nil then
		_isLobby = isLobby
	else
		_isLobby = (game.PlaceId == PlaceConfig.LobbyPlaceId)
	end

	if _isLobby then
		_currentMode = Modes.LOBBY
		_hasActiveCrisis = false
		ClientState.Set("HUDMode", _currentMode)
		ClientState.Set("HasActiveCrisis", false)
		return
	end

	local wsAttrs = {
		WSAttr.PONRActive,
		WSAttr.VoyagePhase,
		WSAttr.ActiveBreachCount,
		WSAttr.ActiveFires,
		WSAttr.EngineFailed,
		WSAttr.WaterLevel,
		WSAttr.DisasterActive,
		WSAttr.PowerOutage,
		WSAttr.ElectrifiedWater,
		WSAttr.ActiveMonsters,
		WSAttr.ActiveCrabs,
	}
	for _, attrName in ipairs(wsAttrs) do
		_trove:Connect(Workspace:GetAttributeChangedSignal(attrName), recompute)
	end

	local localPlayer = Players.LocalPlayer
	if localPlayer then
		local plAttrs = {
			PlAttr.IsHelmsman,
			PlAttr.ActiveSlot,
			PlAttr.InLifeboat,
		}
		for _, attrName in ipairs(plAttrs) do
			_trove:Connect(localPlayer:GetAttributeChangedSignal(attrName), recompute)
		end
	end

	_hasActiveCrisis = computeCrisis()
	_currentMode = computeMode(_hasActiveCrisis)
	ClientState.Set("HasActiveCrisis", _hasActiveCrisis)
	ClientState.Set("HUDMode", _currentMode)
end

function HUDModeController.GetMode(): HUDMode
	if not _initialized then
		HUDModeController.Init()
	end
	return _currentMode
end

function HUDModeController.HasActiveCrisis(): boolean
	if not _initialized then
		HUDModeController.Init()
	end
	return _hasActiveCrisis
end

function HUDModeController.RegisterScreenGui(name: string, gui: ScreenGui)
	if not _initialized then
		HUDModeController.Init()
	end
	_registeredGuis[name] = gui
	if isGuiSuppressedInternal(name) then
		applyGuiSuppression(name)
	end
end

function HUDModeController.SetGuiSuppressed(guiName: string, sourceId: string, suppressed: boolean)
	if not _initialized then
		HUDModeController.Init()
	end
	local sources = _suppressions[guiName]
	if suppressed then
		if not sources then
			sources = {}
			_suppressions[guiName] = sources
		end
		if sources[sourceId] then
			return
		end
		sources[sourceId] = true
	else
		if not sources or not sources[sourceId] then
			return
		end
		sources[sourceId] = nil
		if next(sources) == nil then
			_suppressions[guiName] = nil
		end
	end
	applyGuiSuppression(guiName)
end

function HUDModeController.IsGuiSuppressed(guiName: string): boolean
	return isGuiSuppressedInternal(guiName)
end

return HUDModeController
