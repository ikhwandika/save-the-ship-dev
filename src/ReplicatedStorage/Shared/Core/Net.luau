--!strict
-- Net: Cross-place single source of truth for ReplicatedStorage.Remotes creation, lookup, and caching.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Events = table.freeze({
	-- Voyage & Session (VS01)
	VS01_RequestTestRagdoll = "VS01_RequestTestRagdoll",
	VS01_RagdollStateChanged = "VS01_RagdollStateChanged",
	VS01_RequestResetRound = "VS01_RequestResetRound",
	VS01_ShipStateChanged = "VS01_ShipStateChanged",

	-- Navigation & Helm (VS02 / VS08 / VS10)
	VS02_HelmInput = "VS02_HelmInput",
	VS08_LeaveHelm = "VS08_LeaveHelm",
	VS08_ShipHorn = "VS08_ShipHorn",
	VS10_VoteMutiny = "VS10_VoteMutiny",

	-- Hull & Flooding (VS03)
	VS03_RequestBucketBail = "VS03_RequestBucketBail",
	VS03_RequestTestLeak = "VS03_RequestTestLeak",

	-- Crisis & Direct Extinguish (VS04 / VS05)
	VS04_RequestTestCrisis = "VS04_RequestTestCrisis",
	VS05_DirectExtinguish = "VS05_DirectExtinguish",

	-- Tools, Callouts & Mini-Games (VS05)
	VS05_ToolRackState = "VS05_ToolRackState",
	VS05_SelectTool = "VS05_SelectTool",
	VS05_RequestCallout = "VS05_RequestCallout",
	VS05_CalloutBroadcast = "VS05_CalloutBroadcast",
	VS05_MiniGameState = "VS05_MiniGameState",
	VS05_MiniGameStep = "VS05_MiniGameStep",

	-- Combat, Monsters & Disasters (VS06)
	VS06_SetSlot = "VS06_SetSlot",
	VS06_WeaponFire = "VS06_WeaponFire",
	VS06_WeaponReload = "VS06_WeaponReload",
	VS06_WeaponFX = "VS06_WeaponFX",
	VS06_DisasterAlert = "VS06_DisasterAlert",
	VS06_SetBracing = "VS06_SetBracing",
	VS06_RequestTestEvent = "VS06_RequestTestEvent",

	-- PONR, Lifeboat & Newspaper (VS07)
	VS07_EvacNewspaper = "VS07_EvacNewspaper",
	VS07_LifeboatShout = "VS07_LifeboatShout",
	VS07_SailAgainReady = "VS07_SailAgainReady",
	VS07_RequestTestOutcome = "VS07_RequestTestOutcome",
	VS07_SkipCutscene = "VS07_SkipCutscene",

	-- Lobby, Multi-Place & Monetization (VS09 / VS10)
	VS09_BerthQueue = "VS09_BerthQueue",
	VS09_RejoinVoyage = "VS09_RejoinVoyage",
	VS09_PartyAction = "VS09_PartyAction",
	VS09_RedeemCode = "VS09_RedeemCode",
	VS09_ReturnToLobby = "VS09_ReturnToLobby",
	VS10_ShopAction = "VS10_ShopAction",
	VS10_MonetizationAction = "VS10_MonetizationAction",

	-- Fishing, Profile & Port Pitstop (STS)
	STS_FishingAction = "STS_FishingAction",
	STS_FishingFX = "STS_FishingFX",
	STS_VoyageBagSync = "STS_VoyageBagSync",
	STS_PortPitstopEvent = "STS_PortPitstopEvent",
	STS_LobbyShopEvent = "STS_LobbyShopEvent",
	STS_LobbyFishAction = "STS_LobbyFishAction",
	STS_ProfileFishingSync = "STS_ProfileFishingSync",
})

local Functions = table.freeze({
	STS_PortPitstopAction = "STS_PortPitstopAction",
	STS_PortEconomyAction = "STS_PortEconomyAction",
})

local Net = {}
Net.Events = Events
Net.Functions = Functions

local CLIENT_WAIT_TIMEOUT = 15

local _remotesFolder: Folder? = nil
local _eventCache: { [string]: RemoteEvent } = {}
local _funcCache: { [string]: RemoteFunction } = {}

function Net.GetRemotesFolder(): Folder
	if _remotesFolder and _remotesFolder.Parent == ReplicatedStorage then
		return _remotesFolder
	end

	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing and existing:IsA("Folder") then
		_remotesFolder = existing
		return existing
	end

	if RunService:IsServer() then
		local folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
		_remotesFolder = folder
		return folder
	end

	local waited = ReplicatedStorage:WaitForChild("Remotes", CLIENT_WAIT_TIMEOUT)
	if not waited or not waited:IsA("Folder") then
		error(string.format("[Net] Timed out after %ds waiting for ReplicatedStorage.Remotes", CLIENT_WAIT_TIMEOUT))
	end
	_remotesFolder = waited
	return waited
end

function Net.GetEvent(name: string): RemoteEvent
	local cached = _eventCache[name]
	if cached and cached.Parent ~= nil then
		return cached
	end

	local folder = Net.GetRemotesFolder()
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		_eventCache[name] = existing
		return existing
	end

	if RunService:IsServer() then
		local re = Instance.new("RemoteEvent")
		re.Name = name
		re.Parent = folder
		_eventCache[name] = re
		return re
	end

	local waited = folder:WaitForChild(name, CLIENT_WAIT_TIMEOUT)
	if not waited or not waited:IsA("RemoteEvent") then
		error(string.format("[Net] Timed out after %ds waiting for RemoteEvent '%s'", CLIENT_WAIT_TIMEOUT, name))
	end
	_eventCache[name] = waited
	return waited
end

function Net.GetFunction(name: string): RemoteFunction
	local cached = _funcCache[name]
	if cached and cached.Parent ~= nil then
		return cached
	end

	local folder = Net.GetRemotesFolder()
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA("RemoteFunction") then
		_funcCache[name] = existing
		return existing
	end

	if RunService:IsServer() then
		local rf = Instance.new("RemoteFunction")
		rf.Name = name
		rf.Parent = folder
		_funcCache[name] = rf
		return rf
	end

	local waited = folder:WaitForChild(name, CLIENT_WAIT_TIMEOUT)
	if not waited or not waited:IsA("RemoteFunction") then
		error(string.format("[Net] Timed out after %ds waiting for RemoteFunction '%s'", CLIENT_WAIT_TIMEOUT, name))
	end
	_funcCache[name] = waited
	return waited
end

function Net.TryGetEvent(name: string, timeout: number?): RemoteEvent?
	local cached = _eventCache[name]
	if cached and cached.Parent ~= nil then
		return cached
	end

	local folder = Net.GetRemotesFolder()
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		_eventCache[name] = existing
		return existing
	end

	local found = if timeout ~= nil then folder:WaitForChild(name, timeout) else folder:FindFirstChild(name)
	if found and found:IsA("RemoteEvent") then
		_eventCache[name] = found
		return found
	end
	return nil
end

function Net.TryGetFunction(name: string, timeout: number?): RemoteFunction?
	local cached = _funcCache[name]
	if cached and cached.Parent ~= nil then
		return cached
	end

	local folder = Net.GetRemotesFolder()
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA("RemoteFunction") then
		_funcCache[name] = existing
		return existing
	end

	local found = if timeout ~= nil then folder:WaitForChild(name, timeout) else folder:FindFirstChild(name)
	if found and found:IsA("RemoteFunction") then
		_funcCache[name] = found
		return found
	end
	return nil
end

return Net
