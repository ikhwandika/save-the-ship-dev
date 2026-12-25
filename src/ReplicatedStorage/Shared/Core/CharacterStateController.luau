--!strict
-- CharacterStateController: Single-writer priority stack arbiter for Humanoid WalkSpeed, JumpPower, & JumpHeight.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Core = Shared:WaitForChild("Core")
local StateSchema = require(Core:WaitForChild("StateSchema"))
local Trove = require(Shared:WaitForChild("Core"):WaitForChild("Trove"))

export type MovementModifier = {
	WalkSpeed: number?,
	JumpPower: number?,
	JumpHeight: number?,
}

export type ResolvedMovement = {
	WalkSpeed: number,
	JumpPower: number,
	JumpHeight: number,
}

type LayerEntry = {
	Priority: number,
	Order: number,
	WalkSpeed: number?,
	JumpPower: number?,
	JumpHeight: number?,
	Persistent: boolean,
}

local Priority = table.freeze({
	Base = 0,
	Sprint = 10,
	FloodMove = 20,
	ChestCarry = 30,
	MinigameJumpLock = 40,
	ShockStun = 80,
	HelmLock = 100,
})

local DEFAULT_WALK_SPEED = 16
local DEFAULT_JUMP_POWER = 50
local DEFAULT_JUMP_HEIGHT = 7.2
local EPSILON = 0.01

local LAYER_CHEST_CARRY = "ChestCarry"
local LAYER_HELM_LOCK = "HelmLock"

local CharacterStateController = {}
CharacterStateController.Priority = Priority

local _initialized = false
local _trove = Trove.new()
local _layers: { [string]: LayerEntry } = {}
local _nextOrder = 0
local _currentHumanoid: Humanoid? = nil
local _lastResolved: ResolvedMovement = {
	WalkSpeed = DEFAULT_WALK_SPEED,
	JumpPower = DEFAULT_JUMP_POWER,
	JumpHeight = DEFAULT_JUMP_HEIGHT,
}
local _lastAppliedJumpAllowed = true

local function computeResolved(): ResolvedMovement
	local ws = DEFAULT_WALK_SPEED
	local wsPrio = -math.huge
	local wsOrder = -1

	local jp = DEFAULT_JUMP_POWER
	local jpPrio = -math.huge
	local jpOrder = -1
	local jpSet = false

	local jh = DEFAULT_JUMP_HEIGHT
	local jhPrio = -math.huge
	local jhOrder = -1
	local jhSet = false

	for _, layer in pairs(_layers) do
		if layer.WalkSpeed ~= nil then
			if layer.Priority > wsPrio or (layer.Priority == wsPrio and layer.Order > wsOrder) then
				ws = layer.WalkSpeed
				wsPrio = layer.Priority
				wsOrder = layer.Order
			end
		end
		if layer.JumpPower ~= nil then
			if layer.Priority > jpPrio or (layer.Priority == jpPrio and layer.Order > jpOrder) then
				jp = layer.JumpPower
				jpPrio = layer.Priority
				jpOrder = layer.Order
				jpSet = true
			end
		end
		if layer.JumpHeight ~= nil then
			if layer.Priority > jhPrio or (layer.Priority == jhPrio and layer.Order > jhOrder) then
				jh = layer.JumpHeight
				jhPrio = layer.Priority
				jhOrder = layer.Order
				jhSet = true
			end
		end
	end

	if jpSet and (not jhSet or jpPrio > jhPrio or (jpPrio == jhPrio and jpOrder > jhOrder)) then
		jh = if jp <= 0 then 0 else (jp * jp) / (2 * math.max(1, workspace.Gravity))
	elseif jhSet and (not jpSet or jhPrio > jpPrio or (jhPrio == jpPrio and jhOrder > jpOrder)) then
		jp = if jh <= 0 then 0 else math.sqrt(2 * math.max(1, workspace.Gravity) * jh)
	end

	return {
		WalkSpeed = ws,
		JumpPower = jp,
		JumpHeight = jh,
	}
end

local function applyToHumanoid(hum: Humanoid?)
	local resolved = computeResolved()
	_lastResolved = resolved

	if not hum or not hum.Parent then
		return
	end

	if math.abs(hum.WalkSpeed - resolved.WalkSpeed) > EPSILON then
		hum.WalkSpeed = resolved.WalkSpeed
	end
	if math.abs(hum.JumpPower - resolved.JumpPower) > EPSILON then
		hum.JumpPower = resolved.JumpPower
	end
	if math.abs(hum.JumpHeight - resolved.JumpHeight) > EPSILON then
		hum.JumpHeight = resolved.JumpHeight
	end

	local jumpAllowed = if hum.UseJumpPower then resolved.JumpPower > 0 else resolved.JumpHeight > 0
	if jumpAllowed and not _lastAppliedJumpAllowed then
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	end
	_lastAppliedJumpAllowed = jumpAllowed
end

local function getActiveHumanoid(): Humanoid?
	if _currentHumanoid and _currentHumanoid.Parent then
		return _currentHumanoid
	end
	local localPlayer = Players.LocalPlayer
	local char = if localPlayer then localPlayer.Character else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum then
		_currentHumanoid = hum
	end
	return hum
end

local function setLayerInternal(id: string, priority: number, modifier: MovementModifier, persistent: boolean)
	local existing = _layers[id]
	if
		existing
		and existing.Priority == priority
		and existing.WalkSpeed == modifier.WalkSpeed
		and existing.JumpPower == modifier.JumpPower
		and existing.JumpHeight == modifier.JumpHeight
		and existing.Persistent == persistent
	then
		return
	end

	_nextOrder += 1
	_layers[id] = {
		Priority = priority,
		Order = _nextOrder,
		WalkSpeed = modifier.WalkSpeed,
		JumpPower = modifier.JumpPower,
		JumpHeight = modifier.JumpHeight,
		Persistent = persistent,
	}
	applyToHumanoid(getActiveHumanoid())
end

local function clearLayerInternal(id: string)
	if _layers[id] == nil then
		return
	end
	_layers[id] = nil
	applyToHumanoid(getActiveHumanoid())
end

local function syncServerAttributes(localPlayer: Player)
	if localPlayer:GetAttribute(StateSchema.PlayerAttr.CarryingChest) == true then
		setLayerInternal(LAYER_CHEST_CARRY, Priority.ChestCarry, {
			WalkSpeed = 12.8,
			JumpPower = 42,
			JumpHeight = 5.0,
		}, true)
	else
		clearLayerInternal(LAYER_CHEST_CARRY)
	end

	if localPlayer:GetAttribute(StateSchema.PlayerAttr.IsHelmsman) == true then
		setLayerInternal(LAYER_HELM_LOCK, Priority.HelmLock, {
			WalkSpeed = 0,
			JumpPower = 0,
			JumpHeight = 0,
		}, true)
	else
		clearLayerInternal(LAYER_HELM_LOCK)
	end
end

local function bindCharacter(character: Model)
	CharacterStateController.ClearTransientLayers()
	_currentHumanoid = nil
	_lastAppliedJumpAllowed = true

	local hum = character:WaitForChild("Humanoid", 10) :: Humanoid?
	local localPlayer = Players.LocalPlayer
	if not hum or not localPlayer or localPlayer.Character ~= character then
		return
	end
	_currentHumanoid = hum
	applyToHumanoid(hum)
end

function CharacterStateController.Init()
	if _initialized then
		return
	end
	_initialized = true

	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		return
	end

	_trove:Connect(localPlayer:GetAttributeChangedSignal(StateSchema.PlayerAttr.CarryingChest), function()
		syncServerAttributes(localPlayer)
	end)
	_trove:Connect(localPlayer:GetAttributeChangedSignal(StateSchema.PlayerAttr.IsHelmsman), function()
		syncServerAttributes(localPlayer)
	end)
	_trove:Connect(localPlayer.CharacterAdded, function(character: Model)
		task.spawn(bindCharacter, character)
	end)

	syncServerAttributes(localPlayer)
	if localPlayer.Character then
		task.spawn(bindCharacter, localPlayer.Character)
	end
end

function CharacterStateController.SetLayer(id: string, priority: number, modifier: MovementModifier)
	if not _initialized then
		CharacterStateController.Init()
	end
	local isPersistent = (id == LAYER_CHEST_CARRY or id == LAYER_HELM_LOCK)
	setLayerInternal(id, priority, modifier, isPersistent)
end

function CharacterStateController.ClearLayer(id: string)
	if not _initialized then
		CharacterStateController.Init()
	end
	clearLayerInternal(id)
end

function CharacterStateController.HasLayer(id: string): boolean
	if not _initialized then
		CharacterStateController.Init()
	end
	return _layers[id] ~= nil
end

function CharacterStateController.GetResolved(): ResolvedMovement
	if not _initialized then
		CharacterStateController.Init()
	end
	return {
		WalkSpeed = _lastResolved.WalkSpeed,
		JumpPower = _lastResolved.JumpPower,
		JumpHeight = _lastResolved.JumpHeight,
	}
end

function CharacterStateController.ClearTransientLayers()
	local changed = false
	for id, layer in pairs(_layers) do
		if not layer.Persistent then
			_layers[id] = nil
			changed = true
		end
	end
	if changed then
		applyToHumanoid(getActiveHumanoid())
	end
end

return CharacterStateController
