--!strict
-- NavigationService (VS-02): server-authoritative helm, reverse throttle, momentum coasting/anchor,
-- curved Safe/Risky route bounds, reef collisions, floating salvage pickup, and harbor arrival (GDI-L2-Q02).
-- Heading convention: yaw 0 = bow toward -Z, yaw > 0 turns toward -X (port). steer +1 = turn right (starboard).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local DifficultyConfig = require(Shared:WaitForChild("DifficultyConfig"))
local OnboardingFunnel = require(ServerShared:WaitForChild("OnboardingFunnel"))
local RouteCourse = require(Shared:WaitForChild("RouteCourse"))
local ShipConfig = require(Shared:WaitForChild("ShipConfig"))
local CrisisSystemsService = require(script.Parent:WaitForChild("CrisisSystemsService"))
local HullFloodingService = require(script.Parent:WaitForChild("HullFloodingService"))
local FishingService = require(script.Parent:WaitForChild("FishingService"))

local NavigationService = {}

export type NavState = {
	X: number,
	Z: number,
	Yaw: number,
	Speed: number,
	Throttle: number,
	Progress: number,
	ProgressPct: number,
	Lateral: number,
	CorridorHalf: number,
	Helmsman: string,
	LaneName: string,
	SalvageCount: number,
	SalvageScore: number,
	ReefHits: number,
	JustHitReef: boolean,
	ReefHitSide: number,
	SteerInput: number,
	Docked: boolean,
	Arrived: boolean,
}

local _x = 0
local _z = 0
local _yaw = 0
local _speed = 0
local _throttle: number = 0.75 -- Continuous throttle frac: -1.0 (REV) .. 0 (STOP) .. 1.0 (CRUISE) .. 1.3 (OVERDRIVE)
local _boilerHeat = 0 -- 0..100% Steam Pressure in OVERDRIVE
local _steer = 0
local _smoothSteer = 0
local _helmsman: Player? = nil
local _helmPart: BasePart? = nil
local _prompt: ProximityPrompt? = nil
local _mutinyPrompt: ProximityPrompt? = nil
local _hornRemote: RemoteEvent? = nil
local _mutinyRemote: RemoteEvent? = nil
local _bowCannonRemote: RemoteEvent? = nil
local _bridgeFlareRemote: RemoteEvent? = nil
local _lastHornAt: { [Player]: number } = {}
local _lastLeaveAt: { [Player]: number } = {}
local _lastBowCannonAt = -100
local _lastBridgeFlareAt = -100
local _activeBlockades: { [string]: { Def: RouteCourse.BlockadeDef, HP: number, Destroyed: boolean } } = {}
local _saved: { WalkSpeed: number, JumpHeight: number, JumpPower: number }? = nil
local _lastInputAt: { [Player]: number } = {}
local _lastMeaningfulInputAt = 0
local _lastSteerSent = 0
local _lastThrottleSent = 0
local _lastAnchorAt = -100
local _lastReverseAt = -100
local _lastMutinyAt = -100
local _mutinyVotes: { [Player]: boolean } = {}
local _helmLockoutUntil: { [Player]: number } = {}
local _castMutinyVoteFn: ((Player) -> ())? = nil
local _phaseCb: ((string) -> ())? = nil

local function setVoyagePhase(phase: string)
	if _phaseCb then
		_phaseCb(phase)
	else
		workspace:SetAttribute("VS08_VoyagePhase", phase)
		workspace:SetAttribute("VS01_Phase", phase)
	end
end

local _driftPhase = 0
local _reefHits = 0
local _lastReefHitAt = -100
local _reefCooldowns: { [string]: number } = {}
local _salvageCount = 0
local _salvageScore = 0
local _collectedSalvage: { [string]: boolean } = {}
local _detonatedMines: { [string]: boolean } = {}
local _collectedBarrels: { [string]: boolean } = {}
local _docked = true
local _dockElapsed = 0
local _anchorDropped = false
local _castOffCb: (() -> ())? = nil
local _lastVentAt = -100
local _arrived = false

local function maxThrottle(): number
	return #ShipConfig.ThrottleSpeeds - 1
end

local function updatePrompt()
	local prompt = _prompt
	if prompt then
		local helmsman = _helmsman
		prompt.Enabled = (helmsman == nil)
		prompt.ActionText = if helmsman then "Leave the Helm" else "Take the Helm"
		prompt.ObjectText = if helmsman then "Helm: " .. helmsman.DisplayName else "Ship's Wheel"
	end
	if _mutinyPrompt then
		_mutinyPrompt.Enabled = (_helmsman ~= nil) and (#Players:GetPlayers() >= 2)
		_mutinyPrompt.ObjectText = if _helmsman then ("Mutiny: " .. _helmsman.DisplayName) else "Eject Helmsman"
	end
end

local function releaseHelm()
	local player = _helmsman
	_helmsman = nil
	_steer = 0
	table.clear(_mutinyVotes)
	if not _docked and not _arrived then
		_throttle = 0
		if #Players:GetPlayers() <= 1 and Workspace:GetAttribute("VS07_PONRActive") ~= true then
			_anchorDropped = true
			workspace:SetAttribute("VS08_AnchorDropped", true)
		end
	end
	if player then
		player:SetAttribute("VS02_IsHelmsman", false)
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local saved = _saved
		if humanoid and saved then
			humanoid.WalkSpeed = saved.WalkSpeed
			humanoid.JumpHeight = saved.JumpHeight
			humanoid.JumpPower = saved.JumpPower
		end
	end
	_saved = nil
	updatePrompt()
end

local function canHoldHelm(player: Player): boolean
	if _arrived or Workspace:GetAttribute("VS07_PONRActive") == true then
		return false
	end
	if (_helmLockoutUntil[player] or 0) > os.clock() then
		return false
	end
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local helm = _helmPart
	if not (character and humanoid and hrp and helm and hrp:IsA("BasePart")) then
		return false
	end
	if humanoid.Health <= 0 or character:GetAttribute("VS01_Ragdolled") == true then
		return false
	end
	return (hrp.Position - helm.Position).Magnitude <= ShipConfig.HelmMaxDistance
end

local function acquireHelm(player: Player)
	if not canHoldHelm(player) then
		return
	end
	FishingService.ForceCancel(player)
	local character = player.Character :: Model
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	_saved = { WalkSpeed = humanoid.WalkSpeed, JumpHeight = humanoid.JumpHeight, JumpPower = humanoid.JumpPower }
	humanoid.WalkSpeed = 0
	humanoid.JumpHeight = 0
	humanoid.JumpPower = 0
	_helmsman = player
	_steer = 0
	_lastMeaningfulInputAt = os.clock()
	_lastSteerSent = 0
	_lastThrottleSent = _throttle
	OnboardingFunnel.LogStep(player, 4, "FirstCrisisOrHelmInteraction")
	table.clear(_mutinyVotes)
	player:SetAttribute("VS02_IsHelmsman", true)
	updatePrompt()
end

local function onPromptTriggered(player: Player)
	if _helmsman == player then
		releaseHelm()
	elseif _helmsman == nil then
		acquireHelm(player)
	end
end

local function hideSalvageVisual(crateId: string)
	local ocean = Workspace:FindFirstChild(ShipConfig.OceanFolderName)
	local crates = if ocean then ocean:FindFirstChild("SalvageCrates") else nil
	local part = if crates then crates:FindFirstChild(crateId) else nil
	if part and part:IsA("BasePart") then
		part.Transparency = 1
		for _, desc in ipairs(part:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.Transparency = 1
			elseif desc:IsA("BillboardGui") then
				desc.Enabled = false
			end
		end
	end
end

local function publishWorldObstacles()
	local wc, wb = RouteCourse.GetWorldObstacles(true)
	local combined = table.clone(wc)
	for id, entry in pairs(_activeBlockades) do
		if not entry.Destroyed then
			table.insert(combined, {
				Id = id,
				X = entry.Def.X,
				Z = entry.Def.Z,
				Radius = entry.Def.Radius,
				Kind = "Blockade",
			} :: any)
		end
	end
	ReplicatedStorage:SetAttribute("VS08_WorldObstaclesJson", HttpService:JSONEncode({ C = combined, B = wb }))
end

local function updateBlockadeVisual(blockadeId: string, hp: number, maxHp: number, destroyed: boolean)
	local ocean = Workspace:FindFirstChild(ShipConfig.OceanFolderName)
	local folder = if ocean then ocean:FindFirstChild("DestructibleBlockades") else nil
	local model = if folder then folder:FindFirstChild(blockadeId) else nil
	if not model then
		return
	end
	local beam = model:FindFirstChild("TimberBeam")
	local emitter = if beam then beam:FindFirstChild("SplinterBurst") else nil
	if not destroyed and hp < maxHp then
		if beam and beam:IsA("BasePart") then
			beam.CFrame = beam.CFrame * CFrame.Angles(0, 0, math.rad(6))
			beam.Color = Color3.fromRGB(70, 44, 24)
		end
		if emitter and emitter:IsA("ParticleEmitter") then
			emitter:Emit(18)
		end
	elseif destroyed and emitter and emitter:IsA("ParticleEmitter") then
		emitter:Emit(28)
	end
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			if destroyed then
				desc.Transparency = 1
				desc.CanQuery = false
			end
		elseif desc:IsA("BillboardGui") then
			desc.Enabled = not destroyed
			local lbl = desc:FindFirstChild("HPLabel")
			if lbl and lbl:IsA("TextLabel") then
				lbl.Text = string.format("BLOCKADE %d/%d", math.max(0, hp), maxHp)
			end
		end
	end
end

function NavigationService.ResetBlockades(sectorNumber: number?)
	table.clear(_activeBlockades)
	local ocean = Workspace:FindFirstChild(ShipConfig.OceanFolderName)
	if not ocean then
		ocean = Instance.new("Folder")
		ocean.Name = ShipConfig.OceanFolderName
		ocean.Parent = Workspace
	end
	local oldFolder = ocean:FindFirstChild("DestructibleBlockades")
	if oldFolder then
		oldFolder:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "DestructibleBlockades"
	folder.Parent = ocean

	local defs = RouteCourse.GetActiveBlockades(sectorNumber)
	for _, def in ipairs(defs) do
		_activeBlockades[def.Id] = { Def = def, HP = def.HP, Destroyed = false }

		local model = Instance.new("Model")
		model.Name = def.Id
		model:SetAttribute("VS08_BlockadeId", def.Id)

		local base = Instance.new("Part")
		base.Name = "TimberBeam"
		base.Size = Vector3.new(def.Radius * 1.85, 8.5, 5.5)
		base.Color = Color3.fromRGB(98, 62, 34)
		base.Material = Enum.Material.WoodPlanks
		base.Anchored = true
		base.CanCollide = false
		base.CanQuery = true
		base.CFrame = CFrame.new(def.X, ShipConfig.OceanY + 3.2, def.Z)
		base:SetAttribute("VS08_BlockadeId", def.Id)
		base.Parent = model

		local splinters = Instance.new("ParticleEmitter")
		splinters.Name = "SplinterBurst"
		splinters.Rate = 0
		splinters.Speed = NumberRange.new(10, 24)
		splinters.Lifetime = NumberRange.new(0.5, 1.0)
		splinters.SpreadAngle = Vector2.new(75, 75)
		splinters.Color = ColorSequence.new(Color3.fromRGB(168, 122, 74), Color3.fromRGB(90, 82, 78))
		splinters.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.0), NumberSequenceKeypoint.new(1, 0) })
		splinters.Parent = base

		for _, postSpec in ipairs({ { Name = "PostL", XOff = -def.Radius * 0.82 }, { Name = "PostR", XOff = def.Radius * 0.82 } }) do
			local post = Instance.new("Part")
			post.Name = postSpec.Name
			post.Size = Vector3.new(2.4, 12.5, 2.4)
			post.Color = Color3.fromRGB(68, 42, 22)
			post.Material = Enum.Material.WoodPlanks
			post.Anchored = true
			post.CanCollide = false
			post.CanQuery = true
			post.CFrame = CFrame.new(def.X + postSpec.XOff, ShipConfig.OceanY + 4.5, def.Z)
			post:SetAttribute("VS08_BlockadeId", def.Id)
			post.Parent = model
		end

		local stripe = Instance.new("Part")
		stripe.Name = "HazardStripe"
		stripe.Size = Vector3.new(def.Radius * 1.75, 1.8, 5.8)
		stripe.Color = Color3.fromRGB(224, 62, 42)
		stripe.Material = Enum.Material.Neon
		stripe.Anchored = true
		stripe.CanCollide = false
		stripe.CanQuery = true
		stripe.CFrame = CFrame.new(def.X, ShipConfig.OceanY + 6.4, def.Z)
		stripe:SetAttribute("VS08_BlockadeId", def.Id)
		stripe.Parent = model

		local bb = Instance.new("BillboardGui")
		bb.Name = "BlockadeTag"
		bb.Size = UDim2.fromOffset(130, 30)
		bb.StudsOffset = Vector3.new(0, 7, 0)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 240
		bb.Adornee = base
		bb.Parent = base

		local lbl = Instance.new("TextLabel")
		lbl.Name = "HPLabel"
		lbl.BackgroundColor3 = Color3.fromRGB(24, 18, 16)
		lbl.BackgroundTransparency = 0.25
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextSize = 13
		lbl.TextColor3 = Color3.fromRGB(255, 164, 62)
		lbl.Text = string.format("BLOCKADE %d/%d", def.HP, def.HP)
		lbl.Parent = bb
		Instance.new("UICorner", lbl).CornerRadius = UDim.new(0, 6)

		model.PrimaryPart = base
		model.Parent = folder
	end

	publishWorldObstacles()
end

function NavigationService.DamageBlockade(blockadeId: string, damage: number, shooter: Player?): boolean
	local entry = _activeBlockades[blockadeId]
	if not entry or entry.Destroyed then
		return false
	end
	entry.HP = math.max(0, entry.HP - math.max(1, damage))
	local pos = Vector3.new(entry.Def.X, ShipConfig.OceanY + 4, entry.Def.Z)
	local rem = ReplicatedStorage:FindFirstChild("Remotes")
	local alertEv = rem and rem:FindFirstChild("VS06_DisasterAlert")

	if entry.HP <= 0 then
		entry.Destroyed = true
		updateBlockadeVisual(blockadeId, 0, entry.Def.HP, true)
		_salvageScore += entry.Def.BonusPoints
		publishWorldObstacles()
		if alertEv and alertEv:IsA("RemoteEvent") then
			alertEv:FireAllClients({ Action = "SeaMineBlast", Pos = pos, Safe = true })
			alertEv:FireAllClients({
				Action = "Banner",
				Kind = "Clear",
				Text = string.format("%s SHATTERED BLOCKADE! (+%d GOLD)", if shooter then shooter.DisplayName else "CAPTAIN", entry.Def.BonusPoints),
				Duration = 2.6,
			})
		end
	else
		updateBlockadeVisual(blockadeId, entry.HP, entry.Def.HP, false)
		if alertEv and alertEv:IsA("RemoteEvent") then
			alertEv:FireAllClients({ Action = "SupplyBarrelBurst", Pos = pos })
		end
	end
	return true
end

function NavigationService.Init(remotesFolder: Folder)
	local function ensureRemote(name: string): RemoteEvent
		local existing = remotesFolder:FindFirstChild(name)
		if existing and existing:IsA("RemoteEvent") then
			return existing
		end
		local re = Instance.new("RemoteEvent")
		re.Name = name
		re.Parent = remotesFolder
		return re
	end

	publishWorldObstacles()

	local helmRemote = ensureRemote("VS02_HelmInput")
	local leaveRemote = ensureRemote("VS08_LeaveHelm")
	_hornRemote = ensureRemote("VS08_ShipHorn")
	_mutinyRemote = ensureRemote("VS10_VoteMutiny")
	_bowCannonRemote = ensureRemote("VS08_FireBowCannon")
	_bridgeFlareRemote = ensureRemote("VS08_FireBridgeFlare")

	local function fireAlertBanner(kind: string, text: string, duration: number)
		local rem = ReplicatedStorage:FindFirstChild("Remotes")
		local alertEv = rem and rem:FindFirstChild("VS06_DisasterAlert")
		if alertEv and alertEv:IsA("RemoteEvent") then
			alertEv:FireAllClients({
				Action = "Banner",
				Kind = kind,
				Text = text,
				Duration = duration,
			})
		end
	end

	local function castMutinyVote(voter: Player)
		if not _helmsman or voter == _helmsman or voter.Parent ~= Players then
			return
		end
		local totalCrew = #Players:GetPlayers()
		if totalCrew < 2 then
			return
		end
		local now = os.clock()
		if (now - _lastMutinyAt) < 20.0 then
			return
		end
		if _mutinyVotes[voter] then
			return
		end
		_mutinyVotes[voter] = true
		local voteCount = 0
		for p in pairs(_mutinyVotes) do
			if p.Parent == Players and p ~= _helmsman then
				voteCount += 1
			else
				_mutinyVotes[p] = nil
			end
		end
		local required = if totalCrew == 2 then 1 else (math.floor(totalCrew / 2) + 1)
		if voteCount >= required then
			local ejected = _helmsman :: Player
			_lastMutinyAt = now
			_helmLockoutUntil[ejected] = now + 15.0
			releaseHelm()
			fireAlertBanner("Warning", string.format("MUTINY! %s EJECTED FROM HELM!", string.upper(ejected.DisplayName)), 3.2)
		else
			fireAlertBanner("Warning", string.format("VOTE MUTINY (%d/%d) — PRESS [G] AT HELM!", voteCount, required), 2.5)
		end
	end

	(_mutinyRemote :: RemoteEvent).OnServerEvent:Connect(castMutinyVote)
	_castMutinyVoteFn = castMutinyVote

	helmRemote.OnServerEvent:Connect(function(player: Player, steer: any, throttle: any)
		if player ~= _helmsman or _arrived then
			return
		end
		if typeof(steer) ~= "number" or typeof(throttle) ~= "number" then
			return
		end
		if steer ~= steer or throttle ~= throttle then
			return
		end
		local now = os.clock()
		if now - (_lastInputAt[player] or 0) < ShipConfig.HelmInputMinInterval then
			return
		end
		_lastInputAt[player] = now
		local clampedSteer = math.clamp(steer, -1, 1)
		local clampedThrottle = math.clamp(throttle, -1.0, 1.3)
		if (_throttle >= -0.05) and (clampedThrottle < -0.05) then
			if (now - _lastReverseAt) < 2.0 then
				clampedThrottle = math.max(0, _throttle)
			else
				_lastReverseAt = now
			end
		end
		if math.abs(clampedSteer) > 0.08 or math.abs(clampedSteer - _lastSteerSent) > 0.05 or math.abs(clampedThrottle - _lastThrottleSent) > 0.05 then
			_lastMeaningfulInputAt = now
		end
		_lastSteerSent = clampedSteer
		_lastThrottleSent = clampedThrottle
		_steer = clampedSteer
		_throttle = clampedThrottle
		if _anchorDropped and math.abs(_throttle) > 0.06 then
			_anchorDropped = false
			workspace:SetAttribute("VS08_AnchorDropped", false)
		end
	end)

	local function dropAnchorAndRelease(notify: boolean)
		local now = os.clock()
		if not _arrived and not _docked and Workspace:GetAttribute("VS07_PONRActive") ~= true and (now - _lastAnchorAt) >= 3.0 then
			_lastAnchorAt = now
			_anchorDropped = true
			_throttle = 0
			workspace:SetAttribute("VS08_AnchorDropped", true)
			if notify then
				fireAlertBanner("Clear", "ANCHOR DROPPED! SHIP STOPPED — FIX CRISIS & RAISE THROTTLE!", 2.6)
			end
		end
		releaseHelm()
	end

	leaveRemote.OnServerEvent:Connect(function(player: Player)
		if player == _helmsman then
			local now = os.clock()
			if (now - (_lastLeaveAt[player] or 0)) < 0.5 then return end
			_lastLeaveAt[player] = now
			dropAnchorAndRelease(true)
		end
	end)

	if _hornRemote then
		_hornRemote.OnServerEvent:Connect(function(player: Player)
			if player ~= _helmsman then return end
			local now = os.clock()
			if now - (_lastHornAt[player] or 0) < 2.5 then return end
			_lastHornAt[player] = now
			_lastMeaningfulInputAt = now
			if _hornRemote then
				local role = if player:GetAttribute("STS_EquippedHorn") == "MemeFoghornPack" then "meme_foghorn" else "ship_horn"
				_hornRemote:FireAllClients({ Sender = player.DisplayName, HornRole = role })
			end
		end)
	end

	if _bowCannonRemote then
		_bowCannonRemote.OnServerEvent:Connect(function(player: Player)
			if player ~= _helmsman or _arrived or _docked or workspace:GetAttribute("VS08_VoyagePhase") == "PORT_PITSTOP" then
				return
			end
			local now = os.clock()
			if (now - _lastBowCannonAt) < 3.0 then
				return
			end
			_lastBowCannonAt = now
			_lastMeaningfulInputAt = now
			workspace:SetAttribute("VS08_BowCannonReadyAt", workspace:GetServerTimeNow() + 3.0)

			local fwdX = -math.sin(_yaw)
			local fwdZ = -math.cos(_yaw)
			local bowX = _x + fwdX * 48
			local bowZ = _z + fwdZ * 48
			local bowOrigin = Vector3.new(bowX, ShipConfig.OceanY + 18, bowZ)
			local maxRange = 200
			local minCos = math.cos(math.rad(15))

			local function pickClosestInCone(candidates: { { Id: string, X: number, Z: number } }): ({ Id: string, X: number, Z: number }?, number)
				local best: { Id: string, X: number, Z: number }? = nil
				local bestDist = maxRange + 1
				for _, c in ipairs(candidates) do
					local dx = c.X - bowX
					local dz = c.Z - bowZ
					local dist = math.sqrt(dx * dx + dz * dz)
					if dist >= 4 and dist <= maxRange then
						local dot = (dx / dist) * fwdX + (dz / dist) * fwdZ
						if dot >= minCos and dist < bestDist then
							bestDist = dist
							best = c
						end
					end
				end
				return best, bestDist
			end

			-- Strict Priority: Blockade > SeaMine > SupplyBarrel
			local blockadeCands = {}
			for id, entry in pairs(_activeBlockades) do
				if not entry.Destroyed then
					table.insert(blockadeCands, { Id = id, X = entry.Def.X, Z = entry.Def.Z })
				end
			end
			local targetPos = Vector3.new(bowX + fwdX * maxRange, ShipConfig.OceanY + 3, bowZ + fwdZ * maxRange)
			local hitKind = "Miss"
			local targetId: string? = nil

			local hitBlockade = pickClosestInCone(blockadeCands)
			if hitBlockade then
				hitKind = "Blockade"
				targetId = hitBlockade.Id
				targetPos = Vector3.new(hitBlockade.X, ShipConfig.OceanY + 4, hitBlockade.Z)
				NavigationService.DamageBlockade(hitBlockade.Id, 1, player)
			else
				local mineCands = {}
				for _, m in ipairs(RouteCourse.GetActiveSeaMines()) do
					if not _detonatedMines[m.Id] then
						table.insert(mineCands, { Id = m.Id, X = m.X, Z = m.Z })
					end
				end
				local hitMine = pickClosestInCone(mineCands)
				if hitMine then
					hitKind = "SeaMine"
					targetId = hitMine.Id
					targetPos = Vector3.new(hitMine.X, ShipConfig.OceanY + 2, hitMine.Z)
					NavigationService.DetonateSeaMine(hitMine.Id, true, player)
				else
					local barrelCands = {}
					for _, b in ipairs(RouteCourse.GetActiveSupplyBarrels()) do
						if not _collectedBarrels[b.Id] then
							table.insert(barrelCands, { Id = b.Id, X = b.X, Z = b.Z })
						end
					end
					local hitBarrel = pickClosestInCone(barrelCands)
					if hitBarrel then
						hitKind = "SupplyBarrel"
						targetId = hitBarrel.Id
						targetPos = Vector3.new(hitBarrel.X, ShipConfig.OceanY + 2, hitBarrel.Z)
						NavigationService.CollectSupplyBarrel(hitBarrel.Id, true, player)
					end
				end
			end

			local rc = _bowCannonRemote :: RemoteEvent
			rc:FireAllClients({
				Shooter = player,
				Origin = bowOrigin,
				TargetPos = targetPos,
				HitKind = hitKind,
				TargetId = targetId,
			})
		end)
	end

	if _bridgeFlareRemote then
		_bridgeFlareRemote.OnServerEvent:Connect(function(player: Player)
			if player ~= _helmsman or _arrived or _docked or workspace:GetAttribute("VS08_VoyagePhase") == "PORT_PITSTOP" then
				return
			end
			local now = os.clock()
			if (now - _lastBridgeFlareAt) < 45.0 then
				return
			end
			_lastBridgeFlareAt = now
			_lastMeaningfulInputAt = now
			workspace:SetAttribute("VS08_BridgeFlareReadyAt", workspace:GetServerTimeNow() + 45.0)

			local fwdX = -math.sin(_yaw)
			local fwdZ = -math.cos(_yaw)
			local bowOrigin = Vector3.new(_x + fwdX * 42, ShipConfig.OceanY + 22, _z + fwdZ * 42)
			local rf = _bridgeFlareRemote :: RemoteEvent
			rf:FireAllClients({
				Shooter = player,
				Origin = bowOrigin,
				FwdX = fwdX,
				FwdZ = fwdZ,
				ConeDeg = 20,
				Range = 160,
				Duration = 6,
				MaxHighlights = 4,
				RevealHotspots = false,
			})
		end)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		_lastInputAt[player] = nil
		_lastHornAt[player] = nil
		_lastLeaveAt[player] = nil
		_mutinyVotes[player] = nil
		_helmLockoutUntil[player] = nil
		if _helmsman == player then
			releaseHelm()
		else
			updatePrompt()
		end
	end)
end

function NavigationService.ForceReleaseHelm()
	if _helmsman then
		releaseHelm()
	end
end

-- Called every time the vessel is (re)built: wires the "Take the Helm" prompt onto the helm console collider.
function NavigationService.AttachVessel(vessel: Model)
	local colliders = vessel:FindFirstChild("Colliders")
	local helm = if colliders then colliders:FindFirstChild("Col_HelmConsole") else nil
	if not (helm and helm:IsA("BasePart")) then
		warn("[NavigationService] Col_HelmConsole missing; helm prompt not created.")
		return
	end
	_helmPart = helm
	for _, old in ipairs(helm:GetChildren()) do
		if old:IsA("ProximityPrompt") and (old.Name == "HelmPrompt" or old.Name == "MutinyPrompt") then
			old:Destroy()
		end
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HelmPrompt"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = helm
	prompt.Triggered:Connect(onPromptTriggered)
	_prompt = prompt

	local mutinyPrompt = Instance.new("ProximityPrompt")
	mutinyPrompt.Name = "MutinyPrompt"
	mutinyPrompt.KeyboardKeyCode = Enum.KeyCode.G
	mutinyPrompt.ActionText = "Vote Mutiny"
	mutinyPrompt.ObjectText = "Eject Helmsman"
	mutinyPrompt.HoldDuration = 0.4
	mutinyPrompt.MaxActivationDistance = 12
	mutinyPrompt.RequiresLineOfSight = false
	mutinyPrompt.Enabled = false
	mutinyPrompt.Parent = helm
	mutinyPrompt.Triggered:Connect(function(voter: Player)
		if _castMutinyVoteFn then
			_castMutinyVoteFn(voter)
		end
	end)
	_mutinyPrompt = mutinyPrompt
	updatePrompt()

	-- Mount Sculpted Blender BridgeShipWheel & EngineTelegraph directly on Bridge Console (welded to HullRoot!)
	local root = vessel.PrimaryPart
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local vs08 = assets and assets:FindFirstChild("VS08")
	if root and vs08 then
		local oldProps = vessel:FindFirstChild("VS08_BridgeProps")
		if oldProps then oldProps:Destroy() end
		local pFolder = Instance.new("Folder")
		pFolder.Name = "VS08_BridgeProps"
		pFolder.Parent = vessel

		local function mountProp(tplName: string, offsetCF: CFrame, motorPartName: string)
			local tpl = vs08:FindFirstChild(tplName)
			if not (tpl and tpl:IsA("Model")) then return end
			local clone = tpl:Clone()
			clone.Name = tplName
			clone.Parent = pFolder
			clone:PivotTo(helm.CFrame * offsetCF)
			local rp = clone.PrimaryPart or clone:FindFirstChildWhichIsA("BasePart")
			if not rp then return end
			for _, d in ipairs(clone:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored = false
					d.CanCollide = false
					d.Massless = true
				end
			end
			for _, d in ipairs(clone:GetDescendants()) do
				if d:IsA("BasePart") and d ~= rp then
					if d.Name == motorPartName then
						local m = Instance.new("Motor6D")
						m.Name = "RotorMotor"
						m.Part0 = rp
						m.Part1 = d
						m.C0 = rp.CFrame:ToObjectSpace(d.CFrame)
						m.Parent = d
					else
						local w = Instance.new("WeldConstraint")
						w.Part0 = rp
						w.Part1 = d
						w.Parent = d
					end
				end
			end
			local rootW = Instance.new("WeldConstraint")
			rootW.Part0 = root
			rootW.Part1 = rp
			rootW.Parent = rp
		end

		mountProp("BridgeShipWheel", CFrame.new(0, -1.6, 0.2) * CFrame.Angles(0, math.rad(180), 0), "Wheel_Rotor")
		mountProp("EngineTelegraph", CFrame.new(3.0, -1.6, 0.2) * CFrame.Angles(0, math.rad(180), 0), "Telegraph_Lever")
	end
end

function NavigationService.Reset(sectorNumber: number?)
	releaseHelm()
	_x = 0
	_z = 0
	_yaw = 0
	_throttle = 0.0
	_boilerHeat = 0
	_speed = 0
	_steer = 0
	_smoothSteer = 0
	_driftPhase = 0
	_reefHits = 0
	_lastReefHitAt = -100
	table.clear(_reefCooldowns)
	_salvageCount = 0
	_salvageScore = 0
	table.clear(_collectedSalvage)
	table.clear(_detonatedMines)
	table.clear(_collectedBarrels)
	_docked = true
	_dockElapsed = 0
	_anchorDropped = false
	_lastVentAt = -100
	_lastBowCannonAt = -100
	_lastBridgeFlareAt = -100
	_arrived = false
	_lastMeaningfulInputAt = 0
	_lastSteerSent = 0
	_lastThrottleSent = 0
	_lastAnchorAt = -100
	_lastReverseAt = -100
	_lastMutinyAt = -100
	table.clear(_mutinyVotes)
	table.clear(_helmLockoutUntil)
	setVoyagePhase("DOCKED")
	workspace:SetAttribute("VS08_AnchorDropped", false)
	workspace:SetAttribute("VS08_DockingGrade", "")
	workspace:SetAttribute("VS08_ThrottleFrac", _throttle)
	workspace:SetAttribute("VS08_BoilerHeat", 0)
	workspace:SetAttribute("VS08_SmoothSteer", 0)
	workspace:SetAttribute("VS08_ShipSpeed", _speed)
	workspace:SetAttribute("VS08_ReefWarnDir", 0)
	workspace:SetAttribute("VS08_BowCannonReadyAt", 0)
	workspace:SetAttribute("VS08_BridgeFlareReadyAt", 0)
	NavigationService.ResetBlockades(sectorNumber)
end

-- Server-only QA helper for testing Fork / Reef / Salvage / Arrival in Play Solo.
function NavigationService.DevSetPosition(x: number, z: number)
	_x = x
	_z = math.clamp(z, -RouteCourse.RouteLength, 0)
	_yaw = 0
end

function NavigationService.GetSpeed(): number
	return _speed
end

function NavigationService.SetCastOffCallback(cb: () -> ())
	_castOffCb = cb
end

function NavigationService.SetPhaseCallback(cb: (string) -> ())
	_phaseCb = cb
end

function NavigationService.IsDocked(): boolean
	return _docked
end

function NavigationService.TriggerCastOff()
	if not _docked then
		return
	end
	_docked = false
	_throttle = math.max(_throttle, 0.75)
	_speed = math.max(_speed, 4.5)
	setVoyagePhase("VOYAGE")
	if _hornRemote then
		_hornRemote:FireAllClients({
			Sender = if _helmsman then _helmsman.DisplayName else "PORT CONTROL",
			CastOff = true,
		})
	end
	if _castOffCb then
		_castOffCb()
	end
end

function NavigationService.VentBoilerHeat(player: Player?): boolean
	local now = os.clock()
	if _boilerHeat < 25 or (now - _lastVentAt) < 6.0 then
		return false
	end
	_lastVentAt = now
	_boilerHeat = math.max(0, _boilerHeat - 35)
	workspace:SetAttribute("VS08_BoilerHeat", _boilerHeat)
	local rem = ReplicatedStorage:FindFirstChild("Remotes")
	local alertEv = rem and rem:FindFirstChild("VS06_DisasterAlert")
	if alertEv and alertEv:IsA("RemoteEvent") then
		alertEv:FireAllClients({ Action = "BoilerVent" })
		alertEv:FireAllClients({
			Action = "Banner",
			Kind = "Clear",
			Text = string.format("%s VENTED BOILER STEAM! (-35%% HEAT)", if player then player.DisplayName else "CREW"),
			Duration = 2.4,
		})
	end
	return true
end

local function hideBarrelVisual(barrelId: string)
	local ocean = Workspace:FindFirstChild(ShipConfig.OceanFolderName)
	local barrels = if ocean then ocean:FindFirstChild("SupplyBarrels") else nil
	local model = if barrels then barrels:FindFirstChild(barrelId) else nil
	if model then
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.Transparency = 1
				desc.CanQuery = false
			elseif desc:IsA("BillboardGui") then
				desc.Enabled = false
			end
		end
	end
end

function NavigationService.CollectSupplyBarrel(barrelId: string, shotByPlayer: boolean, shooter: Player?): boolean
	if _collectedBarrels[barrelId] then
		return false
	end
	local def: RouteCourse.SeaMineDef? = nil
	for _, b in ipairs(RouteCourse.GetActiveSupplyBarrels()) do
		if b.Id == barrelId then
			def = b
			break
		end
	end
	if not def then
		return false
	end
	_collectedBarrels[barrelId] = true
	hideBarrelVisual(barrelId)
	_salvageScore += def.BonusPoints
	_boilerHeat = math.max(0, _boilerHeat - 20)
	HullFloodingService.DrainAmount(10)
	local rem = ReplicatedStorage:FindFirstChild("Remotes")
	local alertEv = rem and rem:FindFirstChild("VS06_DisasterAlert")
	if alertEv and alertEv:IsA("RemoteEvent") then
		alertEv:FireAllClients({
			Action = "SupplyBarrelBurst",
			Pos = Vector3.new(def.X, ShipConfig.OceanY + 3, def.Z),
		})
		alertEv:FireAllClients({
			Action = "Banner",
			Kind = "Clear",
			Text = string.format(
				"%s SUPPLY BARREL! +%d GOLD • -10%% WATER!",
				if shotByPlayer and shooter then shooter.DisplayName else "CREW",
				def.BonusPoints
			),
			Duration = 2.8,
		})
	end
	return true
end

local function hideMineVisual(mineId: string)
	local ocean = Workspace:FindFirstChild(ShipConfig.OceanFolderName)
	local mines = if ocean then ocean:FindFirstChild("SeaMines") else nil
	local model = if mines then mines:FindFirstChild(mineId) else nil
	if model then
		model:SetAttribute("VS08_Detonated", true)
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.Transparency = 1
				desc.CanQuery = false
			elseif desc:IsA("BillboardGui") then
				desc.Enabled = false
			end
		end
	end
end

function NavigationService.DetonateSeaMine(mineId: string, shotByPlayer: boolean, shooter: Player?): boolean
	if _detonatedMines[mineId] then
		return false
	end
	local mineDef: RouteCourse.SeaMineDef? = nil
	for _, m in ipairs(RouteCourse.GetActiveSeaMines()) do
		if m.Id == mineId then
			mineDef = m
			break
		end
	end
	if not mineDef then
		return false
	end
	_detonatedMines[mineId] = true
	hideMineVisual(mineId)
	local blastPos = Vector3.new(mineDef.X, ShipConfig.OceanY + 3, mineDef.Z)
	local rem = ReplicatedStorage:FindFirstChild("Remotes")
	local alertEv = rem and rem:FindFirstChild("VS06_DisasterAlert")
	if shotByPlayer then
		_salvageScore += mineDef.BonusPoints
		if alertEv and alertEv:IsA("RemoteEvent") then
			alertEv:FireAllClients({ Action = "SeaMineBlast", Pos = blastPos, Safe = true })
			alertEv:FireAllClients({
				Action = "Banner",
				Kind = "Clear",
				Text = string.format("%s CLEARED SEA MINE! (+%d GOLD)", if shooter then shooter.DisplayName else "CREW", mineDef.BonusPoints),
				Duration = 2.8,
			})
		end
	else
		if alertEv and alertEv:IsA("RemoteEvent") then
			alertEv:FireAllClients({ Action = "SeaMineBlast", Pos = blastPos, Safe = false })
			alertEv:FireAllClients({
				Action = "Banner",
				Kind = "Kraken",
				Text = "SEA MINE HIT THE HULL! PATCH THE BREACH!",
				Duration = 3.5,
			})
		end
	end
	return true
end

function NavigationService.Step(dt: number, waterLevel: number?, engineFactor: number?): NavState
	if RunService:IsStudio() then
		local devPos = Workspace:GetAttribute("VS02_DevShipPos")
		if typeof(devPos) == "Vector3" then
			Workspace:SetAttribute("VS02_DevShipPos", nil)
			if _docked then
				NavigationService.TriggerCastOff()
			end
			_x = devPos.X
			_z = math.clamp(devPos.Z, -RouteCourse.RouteLength, 0)
			_yaw = 0
		end
	end

	local helmsman = _helmsman
	if helmsman and (helmsman.Parent == nil or not canHoldHelm(helmsman)) then
		releaseHelm()
		helmsman = nil
	elseif helmsman and not _arrived and not _docked and (os.clock() - _lastMeaningfulInputAt) >= 18.0 then
		_helmLockoutUntil[helmsman] = os.clock() + 6.0
		releaseHelm()
		helmsman = nil
		local rem = ReplicatedStorage:FindFirstChild("Remotes")
		local alertEv = rem and rem:FindFirstChild("VS06_DisasterAlert")
		if alertEv and alertEv:IsA("RemoteEvent") then
			alertEv:FireAllClients({
				Action = "Banner",
				Kind = "Warning",
				Text = "HELM RELEASED (AFK 18s) — TAKE THE WHEEL [E]!",
				Duration = 2.8,
			})
		end
	end

	local centerX, minX, maxX, halfW, laneName = RouteCourse.GetBounds(_z, _x)
	local justHitReef = false
	local reefHitSide = 0

	if _docked and not _arrived then
		_dockElapsed += dt
		local coopFallback = (#Players:GetPlayers() > 1) and (_dockElapsed >= 25.0)
		if _throttle > 0.10 or coopFallback then
			NavigationService.TriggerCastOff()
		else
			workspace:SetAttribute("VS08_ThrottleFrac", _throttle)
			workspace:SetAttribute("VS08_BoilerHeat", _boilerHeat)
			workspace:SetAttribute("VS08_SmoothSteer", _smoothSteer)
			workspace:SetAttribute("VS08_ShipSpeed", 0)
			return {
				X = 0, Z = 0, Yaw = 0, Speed = 0, Throttle = _throttle,
				Progress = 0, ProgressPct = 0, Lateral = 0, CorridorHalf = halfW,
				Helmsman = if _helmsman then _helmsman.DisplayName else "",
				LaneName = "PORT",
				SalvageCount = _salvageCount, SalvageScore = _salvageScore, ReefHits = _reefHits,
				JustHitReef = false, ReefHitSide = 0, SteerInput = 0,
				Docked = true, Arrived = false,
			}
		end
	end

	if not _arrived then
		-- Weighty Steering Momentum (smooth inertia toward helm steer input!)
		_smoothSteer += (_steer - _smoothSteer) * math.clamp(dt * ShipConfig.SteerResponseRate, 0, 1)

		-- Boiler Heat / Steam Pressure in OVERDRIVE (driven by ShipConfig)
		local inOverdrive = (_throttle > ShipConfig.OverdriveThreshold) and ((engineFactor or 1) > 0.5)
		if inOverdrive then
			_boilerHeat = math.min(100, _boilerHeat + ShipConfig.BoilerHeatRatePerSec * dt)
			if _boilerHeat >= 100 then
				-- Overheated! Trigger Engine Fault (+25% Fire) & step throttle down
				_boilerHeat = ShipConfig.BoilerOverheatResetHeat
				_throttle = ShipConfig.BoilerOverheatThrottle
				CrisisSystemsService.TriggerCrisis("Engine")
				if math.random() < 0.25 then
					CrisisSystemsService.TriggerCrisis("Fire")
				end
			end
		else
			_boilerHeat = math.max(0, _boilerHeat - ShipConfig.BoilerCoolRatePerSec * dt)
		end

		-- Continuous Target Speed (driven by ShipConfig)
		local baseTarget: number
		if _throttle < -0.04 then
			baseTarget = _throttle * ShipConfig.ReverseMaxSpeed
		elseif _throttle <= 0.04 then
			baseTarget = 0
		elseif _throttle <= 1.0 then
			baseTarget = _throttle * ShipConfig.CruiseMaxSpeed
		else
			baseTarget = ShipConfig.CruiseMaxSpeed + (_throttle - 1.0) * ShipConfig.OverdriveExtraPerFrac
		end

		local waterDrag = 1 - math.clamp((waterLevel or 0) / 100, 0, 1) * ShipConfig.WaterDragMaxPenalty
		local krakenDrag = tonumber(workspace:GetAttribute("VS06_KrakenSpeedFactor")) or 1.0
		local targetSpeed = if _anchorDropped then 0 else (baseTarget * waterDrag * (engineFactor or 1) * krakenDrag)
		local isReverseBrake = (_throttle < -0.05 and _speed > 0.1)
		local isCoastingStop = (not _anchorDropped and math.abs(_throttle) <= 0.05 and _helmsman == nil)
		local accelRate = if _anchorDropped
			then ShipConfig.NavAccel * 4.5
			elseif isReverseBrake then ShipConfig.NavAccel * 1.9
			elseif isCoastingStop then ShipConfig.NavAccel * 0.35
			else ShipConfig.NavAccel
		local accel = accelRate * dt
		if _speed < targetSpeed then
			_speed = math.min(targetSpeed, _speed + accel)
		else
			_speed = math.max(targetSpeed, _speed - accel)
		end

		local yawRate = 0
		if _anchorDropped then
			yawRate = 0
		elseif helmsman then
			-- 1. Manual Helm: responsive maritime steering with bow-thruster low-speed authority
			local speedFactor = math.clamp(math.abs(_speed) / 10, 0.55, 1.30)
			yawRate = -_smoothSteer * math.rad(ShipConfig.MaxTurnRateDeg) * speedFactor * waterDrag
		else
			-- 2. Unattended Helm: weak course-keeping + wave drift (can hit reefs on curves)
			_driftPhase += dt * 0.85
			local desired = math.clamp((_x - centerX) * 0.008, -math.rad(22), math.rad(22))
			local driftRad = math.rad(ShipConfig.UnattendedDriftAmpDeg) * math.sin(_driftPhase)
			yawRate = math.clamp(desired - _yaw, -1, 1) * math.rad(ShipConfig.UnattendedGuideRateDeg) + driftRad
		end

		local maxHeading = math.rad(ShipConfig.MaxHeadingDeg)
		_yaw = math.clamp(_yaw + yawRate * dt, -maxHeading, maxHeading)

		_x += -math.sin(_yaw) * _speed * dt
		_z += -math.cos(_yaw) * _speed * dt

		-- Cannot reverse past start bay (Z = 0)
		if _z > 0 then
			_z = 0
			if _speed < 0 then
				_speed = 0
			end
		end

		-- Wider soft corridor bumper (+28 stud freedom beyond buoy line)
		local softMinX = minX - 28
		local softMaxX = maxX + 28
		if _x < softMinX then
			_x = softMinX
			if _yaw > 0 then
				_yaw *= 0.85
			end
		elseif _x > softMaxX then
			_x = softMaxX
			if _yaw < 0 then
				_yaw *= 0.85
			end
		end

		-- Reef, Fork Island & Large World Structure collisions (3-circle hull capsule: bow + midship + stern)
		local now = os.clock()
		local fwdX = -math.sin(_yaw)
		local fwdZ = -math.cos(_yaw)
		local hullCircles = {
			{ Offset = 46, Radius = 14 },
			{ Offset = 0, Radius = 20 },
			{ Offset = -46, Radius = 17 },
		}
		local function applyObstacleImpact(id: string, nx: number, nz: number, push: number)
			_x += nx * push
			_z = math.min(0, _z + nz * push)
			if nx >= 0 then
				_yaw = math.min(_yaw, -math.rad(18))
			else
				_yaw = math.max(_yaw, math.rad(18))
			end
			if now - _lastReefHitAt >= ShipConfig.ReefHitCooldownSec and now >= (_reefCooldowns[id] or 0) then
				_lastReefHitAt = now
				_reefCooldowns[id] = now + 6.0
				_speed = math.min(_speed, ShipConfig.ReefBounceSpeed)
				_reefHits += 1
				justHitReef = true
				reefHitSide = if nx >= 0 then 1 else -1
			end
		end

		local hasMW = RouteCourse.HasMaritimeWorld()
		local worldCircles, worldBoxes = RouteCourse.GetWorldObstacles()
		local hitAnyReef = false
		for _, reef in ipairs(RouteCourse.Reefs) do
			if hasMW and reef.Kind == "Island" then
				continue
			end
			if math.abs(reef.Z - _z) < 220 then
				for _, circle in ipairs(hullCircles) do
					local cx = _x + fwdX * circle.Offset
					local cz = _z + fwdZ * circle.Offset
					local dx = cx - reef.X
					local dz = cz - reef.Z
					local minDist = circle.Radius + reef.Radius * 0.92
					local distSq = dx * dx + dz * dz
					if distSq < minDist * minDist then
						local dist = math.sqrt(distSq)
						local nx, nz = if dist > 0.01 then dx / dist else 1, if dist > 0.01 then dz / dist else 0
						applyObstacleImpact(reef.Id, nx, nz, (minDist - dist) + 4)
						hitAnyReef = true
						break
					end
				end
				if hitAnyReef then break end
			end
		end
		if not hitAnyReef then
			for _, obs in ipairs(worldCircles) do
				if math.abs(obs.Z - _z) < 260 then
					for _, circle in ipairs(hullCircles) do
						local cx = _x + fwdX * circle.Offset
						local cz = _z + fwdZ * circle.Offset
						local dx = cx - obs.X
						local dz = cz - obs.Z
						local minDist = circle.Radius + obs.Radius
						local distSq = dx * dx + dz * dz
						if distSq < minDist * minDist then
							local dist = math.sqrt(distSq)
							local nx, nz = if dist > 0.01 then dx / dist else 1, if dist > 0.01 then dz / dist else 0
							applyObstacleImpact(obs.Id, nx, nz, (minDist - dist) + 3.5)
							hitAnyReef = true
							break
						end
					end
					if hitAnyReef then break end
				end
			end
		end
		if not hitAnyReef then
			for _, box in ipairs(worldBoxes) do
				if _z <= box.MaxZ + 120 and _z >= box.MinZ - 120 then
					for _, circle in ipairs(hullCircles) do
						local cx = _x + fwdX * circle.Offset
						local cz = _z + fwdZ * circle.Offset
						local dx, dz = 0, 0
						if box.CX and box.CZ and box.HalfX and box.HalfZ and box.RightX and box.RightZ then
							local rx, rz = box.RightX, box.RightZ
							local fx, fz = -rz, rx
							local relX, relZ = cx - box.CX, cz - box.CZ
							local lu = relX * rx + relZ * rz
							local lv = relX * fx + relZ * fz
							local clu = math.clamp(lu, -box.HalfX, box.HalfX)
							local clv = math.clamp(lv, -box.HalfZ, box.HalfZ)
							local du, dv = lu - clu, lv - clv
							dx = du * rx + dv * fx
							dz = du * rz + dv * fz
						else
							local clX = math.clamp(cx, box.MinX, box.MaxX)
							local clZ = math.clamp(cz, box.MinZ, box.MaxZ)
							dx = cx - clX
							dz = cz - clZ
						end
						local distSq = dx * dx + dz * dz
						if distSq < circle.Radius * circle.Radius then
							local dist = math.sqrt(distSq)
							local nx, nz = if dist > 0.01 then dx / dist else (if _x < 0 then 1 else -1), if dist > 0.01 then dz / dist else 0
							applyObstacleImpact(box.Id, nx, nz, (circle.Radius - dist) + 3.0)
							hitAnyReef = true
							break
						end
					end
					if hitAnyReef then break end
				end
			end
		end

		-- Destructible Blockades hull collision
		if not hitAnyReef then
			for id, entry in pairs(_activeBlockades) do
				if not entry.Destroyed and math.abs(entry.Def.Z - _z) < 120 then
					for _, circle in ipairs(hullCircles) do
						local cx = _x + fwdX * circle.Offset
						local cz = _z + fwdZ * circle.Offset
						local dx = cx - entry.Def.X
						local dz = cz - entry.Def.Z
						local minDist = circle.Radius + entry.Def.Radius
						local distSq = dx * dx + dz * dz
						if distSq < minDist * minDist then
							local dist = math.sqrt(distSq)
							local nx, nz = if dist > 0.01 then dx / dist else 1, if dist > 0.01 then dz / dist else 0
							applyObstacleImpact(id, nx, nz, (minDist - dist) + 3.5)
							hitAnyReef = true
							break
						end
					end
					if hitAnyReef then break end
				end
			end
		end

		-- Shootable Naval Sea Mines hull collision
		for _, mine in ipairs(RouteCourse.GetActiveSeaMines()) do
			if not _detonatedMines[mine.Id] then
				local dx = _x - mine.X
				local dz = _z - mine.Z
				local hitR = mine.Radius + 28
				if (dx * dx + dz * dz) <= hitR * hitR then
					NavigationService.DetonateSeaMine(mine.Id, false, nil)
					_speed = math.min(_speed, ShipConfig.ReefBounceSpeed)
					_reefHits += 1
					justHitReef = true
					reefHitSide = if dx >= 0 then 1 else -1
					break
				end
			end
		end

		-- Shootable Floating Supply Barrels hull graze / pickup
		for _, barrel in ipairs(RouteCourse.GetActiveSupplyBarrels()) do
			if not _collectedBarrels[barrel.Id] then
				local dx = _x - barrel.X
				local dz = _z - barrel.Z
				local hitR = barrel.Radius + 28
				if (dx * dx + dz * dz) <= hitR * hitR then
					NavigationService.CollectSupplyBarrel(barrel.Id, false, nil)
				end
			end
		end

		-- Floating Salvage pickup
		for _, crate in ipairs(RouteCourse.GetActiveSalvageCrates()) do
			if not _collectedSalvage[crate.Id] then
				local dx = _x - crate.X
				local dz = _z - crate.Z
				if (dx * dx + dz * dz) <= ShipConfig.SalvagePickupRadius * ShipConfig.SalvagePickupRadius then
					_collectedSalvage[crate.Id] = true
					_salvageCount += 1
					_salvageScore += crate.Points
					hideSalvageVisual(crate.Id)
				end
			end
		end

		-- Enhanced Forward Sonar Scanner (range from ShipConfig.SonarRangeStuds)
		local reefWarnDir = 0
		local closestAhead = ShipConfig.SonarRangeStuds
		local sFwdX, sFwdZ = -math.sin(_yaw), -math.cos(_yaw)
		local sRightX, sRightZ = -sFwdZ, sFwdX
		local function scanCircle(ox: number, oz: number, radius: number)
			local dx = ox - _x
			local dz = oz - _z
			local ahead = dx * sFwdX + dz * sFwdZ
			if ahead > 18 and ahead < closestAhead then
				local side = dx * sRightX + dz * sRightZ
				if math.abs(side) < (radius + 26) then
					closestAhead = ahead
					reefWarnDir = if side <= 0 then -1 else 1
				end
			end
		end
		for _, reef in ipairs(RouteCourse.Reefs) do
			if not (hasMW and reef.Kind == "Island") and math.abs(reef.Z - _z) < 260 then
				scanCircle(reef.X, reef.Z, reef.Radius)
			end
		end
		for _, obs in ipairs(worldCircles) do
			if math.abs(obs.Z - _z) < 260 then
				scanCircle(obs.X, obs.Z, obs.Radius)
			end
		end
		for _, mine in ipairs(RouteCourse.GetActiveSeaMines()) do
			if not _detonatedMines[mine.Id] then
				scanCircle(mine.X, mine.Z, mine.Radius + 4)
			end
		end
		for _, entry in pairs(_activeBlockades) do
			if not entry.Destroyed then
				scanCircle(entry.Def.X, entry.Def.Z, entry.Def.Radius + 4)
			end
		end
		workspace:SetAttribute("VS08_ReefWarnDir", reefWarnDir)

		-- Arrival Gate (Smooth Berth <= 9 st/s -> +200 | Slapstick Crash Dock > 9 st/s -> +50)
		if -_z >= RouteCourse.RouteLength then
			local arrivalSpeed = math.abs(_speed)
			local isSmooth = arrivalSpeed <= 9.0
			local dockBonus = if isSmooth then 200 else 50
			local dockGrade = if isSmooth then "SMOOTH" else "CRASH"
			_salvageScore += dockBonus
			workspace:SetAttribute("VS08_DockingGrade", dockGrade)
			setVoyagePhase("PORT_PITSTOP")

			_z = -RouteCourse.RouteLength
			_arrived = true
			_speed = 0
			_throttle = 0
			releaseHelm()

			local rem = ReplicatedStorage:FindFirstChild("Remotes")
			local alertEv = rem and rem:FindFirstChild("VS06_DisasterAlert")
			if alertEv and alertEv:IsA("RemoteEvent") then
				alertEv:FireAllClients({ Action = "DockingClimax", Grade = dockGrade, Bonus = dockBonus })
			end
		end
	end

	workspace:SetAttribute("VS08_ThrottleFrac", _throttle)
	workspace:SetAttribute("VS08_BoilerHeat", _boilerHeat)
	workspace:SetAttribute("VS08_SmoothSteer", _smoothSteer)
	workspace:SetAttribute("VS08_ShipSpeed", _speed)

	local progress = math.clamp(-_z, 0, RouteCourse.RouteLength)
	return {
		X = _x,
		Z = _z,
		Yaw = _yaw,
		Speed = _speed,
		Throttle = _throttle,
		Progress = progress,
		ProgressPct = math.floor((progress / RouteCourse.RouteLength) * 100 + 0.5),
		Lateral = _x - centerX,
		CorridorHalf = halfW,
		Helmsman = if _helmsman then _helmsman.DisplayName else "",
		LaneName = laneName,
		SalvageCount = _salvageCount,
		SalvageScore = _salvageScore,
		ReefHits = _reefHits,
		JustHitReef = justHitReef,
		ReefHitSide = reefHitSide,
		SteerInput = if _helmsman then _smoothSteer else 0,
		Docked = _docked,
		Arrived = _arrived,
	}
end

return NavigationService
