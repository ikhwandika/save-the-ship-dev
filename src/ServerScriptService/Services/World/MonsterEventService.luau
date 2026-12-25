--!strict
-- MonsterEventService (VS-06 Overhaul): Dark Abyssal Multi-Phase Kraken Boss (Head + 2 Tentacles,
-- Shared Boss HP Bar, Telegraphed Tentacle Slams, Phase 2 Enrage + Ink Cloud + Crab Minions)
-- & Barnacle Crab Raiders staged accurately on open ship decks (0 cabin clipping, 0 under-deck spawn).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetRegistry = require(Shared:WaitForChild("Core"):WaitForChild("AssetRegistry"))
local Net = require(Shared:WaitForChild("Core"):WaitForChild("Net"))
local DifficultyConfig = require(Shared:WaitForChild("Config"):WaitForChild("DifficultyConfig"))
local ShipConfig = require(Shared:WaitForChild("Config"):WaitForChild("ShipConfig"))

local CrisisSystemsService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("CrisisSystemsService"))
local HullFloodingService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("HullFloodingService"))
local RoundAwardTracker = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("RoundAwardTracker"))
local ShipPhysicsRagdollService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("ShipPhysicsRagdollService"))

local MonsterEventService = {}
local _activeCrewCountProvider: (() -> number)? = nil

local function getActiveCrewCount(): number
	if _activeCrewCountProvider then
		return math.max(1, _activeCrewCountProvider())
	end
	return math.max(1, #Players:GetPlayers())
end

function MonsterEventService.SetActiveCrewCountProvider(provider: (() -> number)?)
	_activeCrewCountProvider = provider
end

-- Exact ship-local Y for the upper wooden deck surface (ShipBuilderService Tier 1 Main Deck top = +13.5 local)
local UPPER_DECK_LOCAL_Y = ShipConfig.DeckUpperY -- +13.5 studs above hullRoot

type TentacleState = {
	Model: Model,
	BaseLocal: CFrame,
	SlamTargetLocal: Vector3,
	SlamState: "Idle" | "Telegraph" | "Impact",
	SlamElapsed: number,
	SlamInterruptHits: number,
	ZAnchor: number,
}

type HitboxProxyEntry = {
	Part: BasePart,
	Bone: Bone?,
	BoneName: string,
	FallbackLocal: CFrame,
}

type KrakenBossState = {
	Id: string,
	Side: number, -- -1 port, +1 starboard
	IsFullBody: boolean?,
	HeadModel: Model,
	HeadBaseLocal: CFrame,
	Tentacles: { TentacleState },
	HitboxProxies: { HitboxProxyEntry }?,
	AnimTracks: { [string]: AnimationTrack }?,
	LastFlinchAt: number?,
	HP: number,
	MaxHP: number,
	Phase: number, -- 1 = Tentacle Siege, 2 = Abyssal Enrage
	RiseProgress: number,
	Sinking: boolean,
	SinkProgress: number,
	SlamCooldown: number,
	NextTentacleIdx: number,
	InkCooldown: number,
	InkEmitterPart: BasePart?,
	HitFlashUntil: number,
}

type CrabEntry = {
	Id: string,
	Model: Model,
	RootPart: BasePart,
	LocalPos: Vector3,
	Yaw: number,
	HP: number,
	MaxHP: number,
	Age: number,
	LastBumpAt: number,
	SabotageWarned: boolean?,
	StairMode: ("MainDown" | "MainUp" | "BridgeUp" | "BridgeDown")?,
}

local _vessel: Model? = nil
local _hullRoot: BasePart? = nil
local _cachedElecPanel: BasePart? = nil
local _cachedElecPanelVessel: Instance? = nil
local _warnedMissingElecPanel = false
local _alertRemote: RemoteEvent? = nil
local _boss: KrakenBossState? = nil
local _crabs: { CrabEntry } = {}
local _nextId = 0

local function getMonsterFolder(): Folder
	local f = Workspace:FindFirstChild("VS06_ActiveMonsters")
	if f and f:IsA("Folder") then
		return f
	end
	local nf = Instance.new("Folder")
	nf.Name = "VS06_ActiveMonsters"
	nf.Parent = Workspace
	return nf
end

local function getVS06Asset(name: string): Model?
	local m = AssetRegistry.GetAsset(name, "Monsters")
	if m and m:IsA("Model") then
		return m
	end
	return nil
end

local function playKrakenAnim(b: KrakenBossState, clipName: string, looped: boolean, fadeTime: number, speed: number?)
	if not b.IsFullBody or not b.HeadModel.Parent then
		return
	end
	b.AnimTracks = b.AnimTracks or {}
	local tracks = b.AnimTracks :: { [string]: AnimationTrack }
	local tr = tracks[clipName]
	if not tr then
		local animCtrl = b.HeadModel:FindFirstChildOfClass("AnimationController")
		local animator = animCtrl and animCtrl:FindFirstChildOfClass("Animator")
		if not animator then
			return
		end
		local animObj = b.HeadModel:FindFirstChild(clipName, true)
		if not (animObj and animObj:IsA("Animation")) then
			animObj = AssetRegistry.GetAnimation(clipName, "Monsters")
		end
		if not (animObj and animObj:IsA("Animation")) then
			return
		end
		local aid = animObj.AnimationId
		if aid == "" or aid == "rbxassetid://0" then
			return
		end
		local ok, loaded = pcall(function()
			return animator:LoadAnimation(animObj)
		end)
		if not (ok and loaded) then
			return
		end
		loaded.Looped = looped
		if clipName == "Kraken_Coil_Idle" then
			loaded.Priority = Enum.AnimationPriority.Idle
		elseif clipName == "Kraken_Hit_Flinch" then
			loaded.Priority = Enum.AnimationPriority.Action2
		else
			loaded.Priority = Enum.AnimationPriority.Action
		end
		tracks[clipName] = loaded
		tr = loaded
	end
	if tr then
		tr:Play(fadeTime, 1, speed or 1.0)
	end
end

local function tagModelMonsterId(model: Model, id: string)
	model:SetAttribute("VS06_MonsterId", id)
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc:SetAttribute("VS06_MonsterId", id)
			desc.CanQuery = true
		end
	end
end

local function makeCrabBillboard(parent: BasePart, title: string): TextLabel?
	local tpl = AssetRegistry.GetAsset("MonsterTag", "WorldUI")
	if not (tpl and tpl:IsA("BillboardGui")) then
		warn("[MonsterEventService] Missing template ReplicatedStorage.Assets.WorldUI.MonsterTag")
		return nil
	end
	local bb = tpl:Clone()
	bb.Name = "MonsterHP"
	bb.Parent = parent
	local lbl = bb:FindFirstChild("Label") :: TextLabel?
	if lbl then
		lbl.Text = title
	end
	return lbl
end

local function attachAbyssalHighlightAndLights(model: Model, isHead: boolean)
	local hl = Instance.new("Highlight")
	hl.Name = "AbyssalRim"
	hl.FillColor = if isHead then Color3.fromRGB(38, 18, 28) else Color3.fromRGB(22, 42, 56)
	hl.FillTransparency = 0.95
	hl.OutlineColor = if isHead then Color3.fromRGB(255, 88, 52) else Color3.fromRGB(110, 195, 225)
	hl.OutlineTransparency = 0.55
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = model

	local rp = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	if rp then
		local rim = Instance.new("PointLight")
		rim.Name = "AbyssalRimLight"
		rim.Color = if isHead then Color3.fromRGB(255, 110, 75) else Color3.fromRGB(95, 185, 215)
		rim.Brightness = if isHead then 3.2 else 2.2
		rim.Range = if isHead then 44 else 32
		rim.Parent = rp
	end
end

local function attachWaterSplash(parent: BasePart, rate: number)
	local p = Instance.new("ParticleEmitter")
	p.Name = "AbyssalWaterCollar"
	p.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(190, 215, 228)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 52, 68)),
	})
	p.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.8),
		NumberSequenceKeypoint.new(0.6, 5.2),
		NumberSequenceKeypoint.new(1, 7.5),
	})
	p.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	p.Lifetime = NumberRange.new(0.7, 1.3)
	p.Speed = NumberRange.new(6, 14)
	p.SpreadAngle = Vector2.new(55, 55)
	p.Rate = rate
	p.Parent = parent
end

local function broadcastBossState(b: KrakenBossState?)
	if not _alertRemote then
		return
	end
	if not b or b.Sinking then
		_alertRemote:FireAllClients({
			Action = "BossState",
			Active = false,
		})
	else
		_alertRemote:FireAllClients({
			Action = "BossState",
			Active = true,
			Name = "THE ABYSSAL KRAKEN",
			Phase = b.Phase,
			HP = math.max(0, math.ceil(b.HP)),
			MaxHP = b.MaxHP,
		})
	end
end

function MonsterEventService.Init(_remotesFolder: Folder?)
	_alertRemote = Net.GetEvent(Net.Events.VS06_DisasterAlert)
end

function MonsterEventService.AttachVessel(vessel: Model)
	_vessel = vessel
	_hullRoot = vessel.PrimaryPart
	_cachedElecPanel = nil
	_cachedElecPanelVessel = nil
	_warnedMissingElecPanel = false
end

function MonsterEventService.Reset()
	_cachedElecPanel = nil
	_cachedElecPanelVessel = nil
	_warnedMissingElecPanel = false
	if _boss then
		if _boss.HeadModel.Parent then
			_boss.HeadModel:Destroy()
		end
		for _, t in ipairs(_boss.Tentacles) do
			if t.Model.Parent then
				t.Model:Destroy()
			end
		end
		if _boss.InkEmitterPart and _boss.InkEmitterPart.Parent then
			_boss.InkEmitterPart:Destroy()
		end
		_boss = nil
	end
	for _, c in ipairs(_crabs) do
		if c.Model.Parent then
			c.Model:Destroy()
		end
	end
	table.clear(_crabs)
	local mFolder = Workspace:FindFirstChild("VS06_ActiveMonsters")
	if mFolder then
		mFolder:ClearAllChildren()
	end
	broadcastBossState(nil)
	if _alertRemote then
		_alertRemote:FireAllClients({ Action = "KrakenSlamCancel" })
		_alertRemote:FireAllClients({ Action = "Weather", Mode = "Clear" })
	end
	workspace:SetAttribute("VS06_ActiveMonsters", 0)
	workspace:SetAttribute("VS06_KrakenSpeedFactor", 1.0)
	workspace:SetAttribute("VS06_KrakenListBias", 0.0)
	workspace:SetAttribute("VS06_ActiveCrabs", 0)
	workspace:SetAttribute("VS06_CrabSabotageWarn", false)
	workspace:SetAttribute("VS04_PowerCutByCrab", false)
end

function MonsterEventService.GetActiveCounts(): (number, number)
	local kCount = if (_boss and not _boss.Sinking) then 1 else 0
	return kCount, #_crabs
end

function MonsterEventService.GetSpeedFactor(): number
	if _boss and not _boss.Sinking then
		return if _boss.Phase >= 2 then 0.45 else 0.62
	end
	return 1.0
end

function MonsterEventService.GetListBias(): number
	if _boss and not _boss.Sinking then
		return _boss.Side * (if _boss.Phase >= 2 then 5.2 else 3.5)
	end
	return 0.0
end

function MonsterEventService.SpawnKraken(preset: DifficultyConfig.DifficultyPreset): boolean
	local root = _hullRoot
	if not root then
		return false
	end
	if _boss and not _boss.Sinking then
		return false
	end
	if _boss and _boss.Sinking then
		-- Clean up previous sinking Kraken before spawning a new one (prevents orphaned models)
		if _boss.HeadModel and _boss.HeadModel.Parent then
			_boss.HeadModel:Destroy()
		end
		for _, t in ipairs(_boss.Tentacles) do
			if t.Model and t.Model.Parent then
				t.Model:Destroy()
			end
		end
		if _boss.InkEmitterPart and _boss.InkEmitterPart.Parent then
			_boss.InkEmitterPart:Destroy()
		end
		_boss = nil
	end

	local fullTpl = getVS06Asset("AbyssalKrakenFull")
	if fullTpl then
		local folder = getMonsterFolder()
		_nextId += 1
		local id = "AbyssalKraken_" .. tostring(_nextId)
		local side = if math.random() < 0.5 then -1 else 1
		-- FullBody rig is authored on Starboard (+X); mirror across Z/X for Port (-1)
		local sideRot = if side > 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0)
		local headBase = sideRot

		local fullModel = fullTpl:Clone()
		fullModel.Name = id .. "_FullBody"
		fullModel:SetAttribute("VS06_MonsterId", id)

		-- Configure visual MeshParts per Roblox Mobile Budget (CanCollide=false, Box, CanQuery=false)
		for _, desc in ipairs(fullModel:GetDescendants()) do
			if desc:IsA("MeshPart") then
				desc.CanCollide = false
				desc.CanQuery = false
				desc.CanTouch = false
				desc.Anchored = false
				pcall(function()
					desc.CollisionFidelity = Enum.CollisionFidelity.Box
				end)
				if desc.Name:find("Eye") and not desc:FindFirstChildOfClass("PointLight") then
					local pl = Instance.new("PointLight")
					pl.Name = "AbyssalEyeLight"
					pl.Color = Color3.fromRGB(255, 110, 45)
					pl.Brightness = 3.0
					pl.Range = 36
					pl.Parent = desc
				end
			elseif desc:IsA("BasePart") then
				desc.CanCollide = false
				desc.CanQuery = false
				desc.Anchored = (desc == fullModel.PrimaryPart or desc.Name == "PivotRoot")
			end
		end

		if not fullModel.PrimaryPart then
			local pr = fullModel:FindFirstChild("PivotRoot")
			if pr and pr:IsA("BasePart") then
				fullModel.PrimaryPart = pr
			else
				local anyPart = fullModel:FindFirstChildWhichIsA("BasePart")
				if anyPart then
					fullModel.PrimaryPart = anyPart
				end
			end
		end
		if fullModel.PrimaryPart then
			fullModel.PrimaryPart.Anchored = true
			attachWaterSplash(fullModel.PrimaryPart, 26)
		end

		local animCtrl = fullModel:FindFirstChildOfClass("AnimationController")
		if not animCtrl then
			animCtrl = Instance.new("AnimationController")
			animCtrl.Name = "AnimationController"
			animCtrl.Parent = fullModel
		end
		if not animCtrl:FindFirstChildOfClass("Animator") then
			local animator = Instance.new("Animator")
			animator.Parent = animCtrl
		end

		attachAbyssalHighlightAndLights(fullModel, true)
		fullModel.Parent = folder
		fullModel:PivotTo(root.CFrame * headBase * CFrame.new(0, -24, 0))

		-- Build 6 bone-tracked invisible Hitbox Proxy Parts
		local boneByName: { [string]: Bone } = {}
		for _, desc in ipairs(fullModel:GetDescendants()) do
			if desc:IsA("Bone") then
				boneByName[desc.Name] = desc
			end
		end

		local proxyFolder = Instance.new("Folder")
		proxyFolder.Name = "HitboxProxies"
		proxyFolder.Parent = fullModel

		local proxySpecs = {
			{ Name = "Hitbox_Head", Bone = "Head", Size = Vector3.new(20, 20, 22), Fallback = Vector3.new(40, 22, -26) },
			{ Name = "Hitbox_Mantle", Bone = "Mantle_Mid", Size = Vector3.new(22, 24, 22), Fallback = Vector3.new(46, 40, -24) },
			{ Name = "Hitbox_Tentacle_BowStbd", Bone = "Tentacle_BowStbd_4", Size = Vector3.new(10, 14, 14), Fallback = Vector3.new(21, 27, -48) },
			{ Name = "Hitbox_Tentacle_BowPort", Bone = "Tentacle_BowPort_4", Size = Vector3.new(10, 14, 14), Fallback = Vector3.new(-22, 8, -68) },
			{ Name = "Hitbox_Tentacle_MidStbd", Bone = "Tentacle_MidStbd_4", Size = Vector3.new(10, 14, 14), Fallback = Vector3.new(30, 20, 4) },
			{ Name = "Hitbox_Tentacle_SternStbd", Bone = "Tentacle_SternStbd_4", Size = Vector3.new(10, 14, 14), Fallback = Vector3.new(29, 25, 44) },
		}
		local proxies: { HitboxProxyEntry } = {}
		for _, spec in ipairs(proxySpecs) do
			local p = Instance.new("Part")
			p.Name = spec.Name
			p.Size = spec.Size
			p.Transparency = 1
			p.CanCollide = false
			p.CanQuery = true
			p.CanTouch = false
			p.Anchored = true
			p:SetAttribute("VS06_MonsterId", id)
			p.Parent = proxyFolder
			table.insert(proxies, {
				Part = p,
				Bone = boneByName[spec.Bone],
				BoneName = spec.Bone,
				FallbackLocal = CFrame.new(spec.Fallback),
			})
		end

		local tentacles: { TentacleState } = {}
		for _, zAnchor in ipairs({ -44, 28 }) do
			table.insert(tentacles, {
				Model = fullModel,
				BaseLocal = headBase,
				SlamTargetLocal = Vector3.new(side * 12, UPPER_DECK_LOCAL_Y, zAnchor),
				SlamState = "Idle",
				SlamElapsed = 0,
				SlamInterruptHits = 0,
				ZAnchor = zAnchor,
			})
		end

		local pCount = getActiveCrewCount()
		local totalHP = DifficultyConfig.GetKrakenTotalHP(preset, pCount)

		_boss = {
			Id = id,
			Side = side,
			IsFullBody = true,
			HeadModel = fullModel,
			HeadBaseLocal = headBase,
			Tentacles = tentacles,
			HitboxProxies = proxies,
			AnimTracks = {},
			LastFlinchAt = 0,
			HP = totalHP,
			MaxHP = totalHP,
			Phase = 1,
			RiseProgress = 0,
			Sinking = false,
			SinkProgress = 0,
			SlamCooldown = 3.8,
			NextTentacleIdx = 1,
			InkCooldown = 4.0,
			InkEmitterPart = nil,
			HitFlashUntil = 0,
		}

		playKrakenAnim(_boss, "Kraken_Coil_Idle", true, 0.25, 1.0)
		broadcastBossState(_boss)
		if _alertRemote then
			_alertRemote:FireAllClients({ Action = "Weather", Mode = "AbyssalBoss" })
			_alertRemote:FireAllClients({
				Action = "Banner",
				Kind = "Kraken",
				Text = "THE ABYSSAL KRAKEN RISES! FIRE [2]!",
				Duration = 4.2,
			})
		end
		return true
	end

	local headTpl = getVS06Asset("AbyssalKrakenHead")
	local tentTpl = getVS06Asset("AbyssalKrakenTentacle")
	if not (headTpl and tentTpl) then
		warn("[MonsterEventService] Missing ReplicatedStorage.Assets.VS06 Kraken meshes!")
		return false
	end

	local folder = getMonsterFolder()
	_nextId += 1
	local id = "AbyssalKraken_" .. tostring(_nextId)
	local side = if math.random() < 0.5 then -1 else 1
	-- Blender -Y becomes Roblox +Z front. To face inward toward the ship (X=0):
	-- From starboard (+X), face -X => rotY = -90 deg. From port (-X), face +X => rotY = +90 deg.
	local faceInwardYaw = if side > 0 then math.rad(-90) else math.rad(90)

	local head = headTpl:Clone()
	head.Name = id .. "_Head"
	tagModelMonsterId(head, id)
	attachAbyssalHighlightAndLights(head, true)
	head.Parent = folder
	if head.PrimaryPart then
		attachWaterSplash(head.PrimaryPart, 26)
	end

	-- Stage Head beside the OPEN BOW DECK (Z = -26, X = ±35, Y = +8.5) so it TOWERS over the +13.5 main deck
	-- with glowing crimson eyes at local Y ~ +18.5 (staring straight over the railing at the player!)
	local headBase = CFrame.new(side * 35, 8.5, -26) * CFrame.Angles(0, faceInwardYaw, 0)
	head:PivotTo(root.CFrame * headBase * CFrame.new(0, -24, 0))

	-- Stage 2 Tentacles flanking the open bow & stern railings (Z = -44 & Z = +28)
	local tentacles: { TentacleState } = {}
	for _, zAnchor in ipairs({ -44, 28 }) do
		local tent = tentTpl:Clone()
		tent.Name = id .. "_Tentacle_" .. tostring(zAnchor)
		tagModelMonsterId(tent, id)
		attachAbyssalHighlightAndLights(tent, false)
		tent.Parent = folder
		if tent.PrimaryPart then
			attachWaterSplash(tent.PrimaryPart, 16)
		end
		local baseLocal = CFrame.new(side * 28.5, 4.5, zAnchor) * CFrame.Angles(0, faceInwardYaw, 0)
		tent:PivotTo(root.CFrame * baseLocal * CFrame.new(0, -24, 0))
		table.insert(tentacles, {
			Model = tent,
			BaseLocal = baseLocal,
			SlamTargetLocal = Vector3.new(side * 12, UPPER_DECK_LOCAL_Y, zAnchor),
			SlamState = "Idle",
			SlamElapsed = 0,
			SlamInterruptHits = 0,
			ZAnchor = zAnchor,
		})
	end

	local pCount = getActiveCrewCount()
	local totalHP = DifficultyConfig.GetKrakenTotalHP(preset, pCount)

	_boss = {
		Id = id,
		Side = side,
		HeadModel = head,
		HeadBaseLocal = headBase,
		Tentacles = tentacles,
		HP = totalHP,
		MaxHP = totalHP,
		Phase = 1,
		RiseProgress = 0,
		Sinking = false,
		SinkProgress = 0,
		SlamCooldown = 3.8,
		NextTentacleIdx = 1,
		InkCooldown = 4.0,
		InkEmitterPart = nil,
		HitFlashUntil = 0,
	}

	broadcastBossState(_boss)
	if _alertRemote then
		_alertRemote:FireAllClients({ Action = "Weather", Mode = "AbyssalBoss" })
		_alertRemote:FireAllClients({
			Action = "Banner",
			Kind = "Kraken",
			Text = "THE ABYSSAL KRAKEN RISES! FIRE [2]!",
			Duration = 4.2,
		})
	end
	return true
end

function MonsterEventService.SpawnCrabs(preset: DifficultyConfig.DifficultyPreset, overrideCount: number?): boolean
	local root = _hullRoot
	if not root then
		return false
	end
	local pCount = getActiveCrewCount()
	local count = overrideCount or DifficultyConfig.GetCrabWaveSize(preset, pCount)
	if #_crabs >= count + 3 then
		return false
	end

	local template = getVS06Asset("AbyssalBarnacleCrab")
	if not template then
		warn("[MonsterEventService] Missing ReplicatedStorage.Assets.VS06.AbyssalBarnacleCrab!")
		return false
	end

	local folder = getMonsterFolder()
	for i = 1, count do
		local clone = template:Clone()
		_nextId += 1
		local id = "AbyssalCrab_" .. tostring(_nextId)
		clone.Name = id
		clone:SetAttribute("VS06_CrabId", id)
		tagModelMonsterId(clone, id)
		clone.Parent = folder

		local rp = clone.PrimaryPart or clone:FindFirstChildWhichIsA("BasePart")
		if rp then
			local hp = if preset.Name == "Sailor's Nightmare" then 3 else 2
			makeCrabBillboard(rp, string.format("CRAB %d/%d", hp, hp))
			-- Spawn cleanly ON TOP of open bow or stern wooden deck (never under deck, never inside midship cabin!)
			local useBow = (i % 2 == 1)
			local zPos = if useBow then math.random(-46, -28) else math.random(28, 46)
			local xPos = (if math.random() < 0.5 then -1 else 1) * math.random(10, 20)
			local localPos = Vector3.new(xPos, UPPER_DECK_LOCAL_Y, zPos)
			clone:PivotTo(root.CFrame * CFrame.new(localPos))
			table.insert(_crabs, {
				Id = id,
				Model = clone,
				RootPart = rp,
				LocalPos = localPos,
				Yaw = 0,
				HP = hp,
				MaxHP = hp,
				Age = 0,
				LastBumpAt = 0,
			})
		else
			clone:Destroy()
		end
	end

	if _alertRemote and not overrideCount then
		_alertRemote:FireAllClients({
			Action = "Banner",
			Kind = "Crabs",
			Text = "ABYSSAL CRABS ON DECK! SHOOT [2]!",
			Duration = 3.5,
		})
	end
	return true
end

local function triggerBossPhase2(b: KrakenBossState, preset: DifficultyConfig.DifficultyPreset)
	b.Phase = 2
	-- Flare Kraken eyes intense blood-crimson
	for _, desc in ipairs(b.HeadModel:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Name:find("Eye") then
			desc.Color = Color3.fromRGB(255, 22, 18)
			local pl = desc:FindFirstChildOfClass("PointLight")
			if pl then
				pl.Color = Color3.fromRGB(255, 20, 15)
				pl.Brightness = 5.5
				pl.Range = 40
			end
		end
	end
	broadcastBossState(b)
	if _alertRemote then
		_alertRemote:FireAllClients({ Action = "Weather", Mode = "AbyssalEnrage" })
		_alertRemote:FireAllClients({
			Action = "Banner",
			Kind = "Kraken",
			Text = "PHASE 2: ABYSSAL ENRAGE! INK & CRABS!",
			Duration = 4.0,
		})
		_alertRemote:FireAllClients({ Action = "InkCloud", Duration = 5.5 })
	end
	-- Fling Barnacle Crab Raiders onto the open deck (1 Solo Normal / 2 Co-op from DifficultyConfig)
	local pCount = getActiveCrewCount()
	MonsterEventService.SpawnCrabs(preset, DifficultyConfig.GetPhase2CrabCount(preset, pCount))
end

function MonsterEventService.ApplyShotDamage(shooter: Player, targetPart: Instance, _hitPos: Vector3, dmg: number, _knockback: number): boolean
	local mid = targetPart:GetAttribute("VS06_MonsterId")
	if type(mid) ~= "string" then
		local parentModel = targetPart:FindFirstAncestorOfClass("Model")
		mid = if parentModel then parentModel:GetAttribute("VS06_MonsterId") else nil
	end
	if type(mid) ~= "string" then
		return false
	end

	-- 1. Check Shared Boss Kraken HP
	if _boss and not _boss.Sinking and _boss.Id == mid then
		RoundAwardTracker.RecordMonsterHit(shooter)
		_boss.HP -= dmg
		_boss.HitFlashUntil = os.clock() + 0.14
		if _boss.HP <= 0 then
			_boss.HP = 0
			_boss.Sinking = true
			_boss.SinkProgress = 0
			if _boss.HitboxProxies then
				for _, px in ipairs(_boss.HitboxProxies) do
					if px.Part and px.Part.Parent then
						px.Part.CanQuery = false
					end
				end
			end
			if _boss.AnimTracks then
				for _, tr in pairs(_boss.AnimTracks) do
					if tr and tr.IsPlaying then
						tr:Stop(0.12)
					end
				end
			end
			playKrakenAnim(_boss, "Kraken_Death_Sink", false, 0.15, 1.0)
			RoundAwardTracker.RecordKrakenSlain()
			local prevBounty = tonumber(workspace:GetAttribute("VS06_BossBountyTotal")) or 0
			workspace:SetAttribute("VS06_BossBountyTotal", prevBounty + 250)
			broadcastBossState(nil)
			if _alertRemote then
				_alertRemote:FireAllClients({ Action = "KrakenSlamCancel" })
				_alertRemote:FireAllClients({ Action = "Weather", Mode = "Clear" })
				_alertRemote:FireAllClients({
					Action = "Banner",
					Kind = "Clear",
					Text = "ABYSSAL KRAKEN SLAIN! +250 BOUNTY!",
					Duration = 4.0,
				})
			end
		else
			local now = os.clock()
			if now - (_boss.LastFlinchAt or 0) >= 0.55 then
				_boss.LastFlinchAt = now
				playKrakenAnim(_boss, "Kraken_Hit_Flinch", false, 0.06, 1.1)
			end
			-- Skill Counterplay: 2 shots during a tentacle's 2.2s rear-up telegraph INTERRUPT the slam!
			for _, t in ipairs(_boss.Tentacles) do
				if t.SlamState == "Telegraph" then
					t.SlamInterruptHits += 1
					if t.SlamInterruptHits >= 2 then
						t.SlamState = "Idle"
						t.SlamElapsed = 0
						t.SlamInterruptHits = 0
						if _boss.AnimTracks and _boss.AnimTracks["Kraken_Slam_Telegraph"] then
							_boss.AnimTracks["Kraken_Slam_Telegraph"]:Stop(0.1)
						end
						_boss.HitFlashUntil = os.clock() + 0.35
						if _alertRemote then
							_alertRemote:FireAllClients({ Action = "KrakenSlamCancel" })
							_alertRemote:FireAllClients({
								Action = "Banner",
								Kind = "Clear",
								Text = "TENTACLE SLAM INTERRUPTED! NICE SHOT!",
								Duration = 2.6,
							})
						end
					end
					break
				end
			end
			if _boss.Phase == 1 and _boss.HP <= _boss.MaxHP * 0.5 then
				triggerBossPhase2(_boss, DifficultyConfig.GetActivePreset())
			else
				broadcastBossState(_boss)
			end
		end
		return true
	end

	-- 2. Check Barnacle Crab Raiders
	for idx, c in ipairs(_crabs) do
		if c.Id == mid then
			RoundAwardTracker.RecordMonsterHit(shooter)
			c.HP -= dmg
			local hrp = shooter.Character and shooter.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp and _hullRoot then
				local away = (c.RootPart.Position - hrp.Position)
				local flat = Vector3.new(away.X, 0, away.Z)
				if flat.Magnitude > 0.1 then
					local localPush = _hullRoot.CFrame:VectorToObjectSpace(flat.Unit * 5.0)
					local nx = math.clamp(c.LocalPos.X + localPush.X, -21, 21)
					local nz = math.clamp(c.LocalPos.Z + localPush.Z, -50, 50)
					c.LocalPos = Vector3.new(nx, c.LocalPos.Y, nz)
				end
			end
			local hpGui = c.RootPart:FindFirstChild("MonsterHP")
			local lbl = hpGui and hpGui:FindFirstChildOfClass("TextLabel")
			if lbl then
				lbl.Text = string.format("CRAB %d/%d", math.max(0, math.ceil(c.HP)), c.MaxHP)
			end
			if c.HP <= 0 then
				c.Model:Destroy()
				table.remove(_crabs, idx)
			end
			return true
		end
	end

	return false
end

function MonsterEventService.Step(dt: number, preset: DifficultyConfig.DifficultyPreset)
	local root = _hullRoot
	if not root then
		return
	end
	local now = os.clock()

	-- 1. Step The Abyssal Kraken Boss
	local b = _boss
	if b then
		if b.Sinking then
			b.SinkProgress += dt / 2.2
			local sinkY = -b.SinkProgress * 28
			local thrash = math.sin(now * 14) * 0.14
			if b.HeadModel.Parent then
				b.HeadModel:PivotTo(root.CFrame * b.HeadBaseLocal * CFrame.new(0, sinkY, 0) * CFrame.Angles(thrash, 0, thrash))
			end
			if not b.IsFullBody then
				for _, t in ipairs(b.Tentacles) do
					if t.Model.Parent then
						t.Model:PivotTo(root.CFrame * t.BaseLocal * CFrame.new(0, sinkY, 0) * CFrame.Angles(-thrash, 0, thrash))
					end
				end
			end
			if b.SinkProgress >= 1.0 then
				if b.HeadModel.Parent then b.HeadModel:Destroy() end
				if not b.IsFullBody then
					for _, t in ipairs(b.Tentacles) do
						if t.Model.Parent then t.Model:Destroy() end
					end
				end
				_boss = nil
			end
		else
			-- Smooth rise from abyssal ocean
			if b.RiseProgress < 1 then
				b.RiseProgress = math.min(1, b.RiseProgress + dt / 1.8)
			end
			local easeRise = 1 - (1 - b.RiseProgress) ^ 3
			local riseY = (1 - easeRise) * -24
			local phaseAmp = if b.Phase >= 2 then 1.45 else 1.0
			local hitRecoil = if now < b.HitFlashUntil then -1.2 else 0

			-- Animate Head bobbing & menacing tilt in ocean (or 1:1 ship-locked FullBody)
			local headBob = if b.IsFullBody then math.sin(now * 1.4 * phaseAmp) * 0.35 else math.sin(now * 1.8 * phaseAmp) * 1.4
			local headTilt = if b.IsFullBody then 0 else math.sin(now * 1.1) * 0.08
			if b.HeadModel.Parent then
				local bodyCFrame = if b.IsFullBody
					then (root.CFrame * b.HeadBaseLocal * CFrame.new(0, riseY + headBob, hitRecoil * 0.35))
					else (root.CFrame * b.HeadBaseLocal * CFrame.new(0, riseY + headBob, hitRecoil) * CFrame.Angles(headTilt, math.sin(now * 0.7) * 0.1, 0))
				b.HeadModel:PivotTo(bodyCFrame)
			end
			if b.IsFullBody and b.HitboxProxies then
				local pivotCf = if b.HeadModel.PrimaryPart then b.HeadModel.PrimaryPart.CFrame else b.HeadModel:GetPivot()
				for _, px in ipairs(b.HitboxProxies) do
					if px.Part.Parent then
						if px.Bone and px.Bone.Parent then
							px.Part.CFrame = px.Bone.TransformedWorldCFrame
						else
							px.Part.CFrame = pivotCf * px.FallbackLocal
						end
					end
				end
			end

			-- Alternate Telegraphed Tentacle Slams once risen
			if b.RiseProgress >= 1 then
				b.SlamCooldown -= dt
				if b.SlamCooldown <= 0 then
					local tIdx = b.NextTentacleIdx
					b.NextTentacleIdx = (b.NextTentacleIdx % #b.Tentacles) + 1
					local t = b.Tentacles[tIdx]
					if t and t.SlamState == "Idle" then
						t.SlamState = "Telegraph"
						t.SlamElapsed = 0
						t.SlamInterruptHits = 0
						playKrakenAnim(b, "Kraken_Slam_Telegraph", false, 0.12, 1.0)
						local targetWorld = root.CFrame:PointToWorldSpace(t.SlamTargetLocal)
						if _alertRemote then
							_alertRemote:FireAllClients({
								Action = "KrakenSlamTelegraph",
								Pos = targetWorld,
								LocalPos = t.SlamTargetLocal,
								Radius = 15,
								Duration = 2.2,
							})
						end
					end
					b.SlamCooldown = if b.Phase >= 2 then math.max(3.6, preset.KrakenSlamIntervalSec * 0.72) else preset.KrakenSlamIntervalSec
				end

				-- Periodic Ink Cloud in Phase 2
				if b.Phase >= 2 then
					b.InkCooldown -= dt
					if b.InkCooldown <= 0 then
						b.InkCooldown = 12.0
						if _alertRemote then
							_alertRemote:FireAllClients({ Action = "InkCloud", Duration = 5.0 })
						end
					end
				end
			end

			-- Animate Tentacles (Idle sway -> Telegraph rear-up -> Whip Slam Impact)
			for idx, t in ipairs(b.Tentacles) do
				if t.Model.Parent then
					local phaseOff = idx * 1.7
					local idlePitch = math.sin(now * 2.0 * phaseAmp + phaseOff) * 0.10
					local pitch = idlePitch
					local extraY = 0
					if t.SlamState == "Telegraph" then
						t.SlamElapsed += dt
						local k = math.clamp(t.SlamElapsed / 2.2, 0, 1)
						-- Lift into a readable held pose, then whip forward before contact.
						local lift = math.clamp(k / 0.68, 0, 1)
						lift = lift * lift * (3 - 2 * lift)
						local strike = math.clamp((k - 0.90) / 0.10, 0, 1) ^ 2
						extraY = lift * 7.5 - strike * 10
						pitch = idlePitch * (1 - lift) - 0.42 * lift + 1.07 * strike
						if t.SlamElapsed >= 2.2 then
							t.SlamState = "Impact"
							t.SlamElapsed = 0
							playKrakenAnim(b, "Kraken_Slam_Impact", false, 0.05, 1.0)
							local targetWorld = root.CFrame:PointToWorldSpace(t.SlamTargetLocal)
							if _alertRemote then
								_alertRemote:FireAllClients({ Action = "KrakenSlamImpact", Pos = targetWorld, LocalPos = t.SlamTargetLocal })
							end
							-- Ragdoll unbraced players caught in the open-deck Slam zone
							for _, p in ipairs(Players:GetPlayers()) do
								local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
								if hrp and p:GetAttribute("VS06_Bracing") ~= true then
									local lp = root.CFrame:PointToObjectSpace(hrp.Position)
									local dx = lp.X - t.SlamTargetLocal.X
									local dz = lp.Z - t.SlamTargetLocal.Z
									if math.abs(lp.Y - ShipConfig.DeckUpperY) <= 6.5 and (dx * dx + dz * dz) <= (17 * 17) then
										local lateralImpulse = root.CFrame:VectorToWorldSpace(Vector3.new(-b.Side * 38, 0, 0)) + Vector3.new(0, 22, 0)
										ShipPhysicsRagdollService.TriggerRagdoll(p, 1.8, lateralImpulse)
									end
								end
							end
							if math.random() < 0.55 and HullFloodingService.GetWaterLevel() < 82 then
								HullFloodingService.SpawnBreach()
							else
								CrisisSystemsService.TriggerCrisis("Engine")
							end
						end
					elseif t.SlamState == "Impact" then
						t.SlamElapsed += dt
						local k = math.clamp(t.SlamElapsed / 0.85, 0, 1)
						-- Settle from the contact pose back into the current idle sway.
						local recover = k * k * (3 - 2 * k)
						pitch = 0.65 * (1 - recover) + idlePitch * recover
						extraY = -2.5 * (1 - recover)
						if t.SlamElapsed >= 0.85 then
							t.SlamState = "Idle"
							t.SlamElapsed = 0
						end
					end

					if not b.IsFullBody then
						t.Model:PivotTo(
							root.CFrame
								* t.BaseLocal
								* CFrame.new(0, riseY + extraY, 0)
								* CFrame.Angles(pitch, 0, math.sin(now * 2.4 + phaseOff) * 0.08)
						)
					end
				end
			end
		end
	end

	-- 2. Step Abyssal Barnacle Crabs across ALL 3 DECKS (Lower Deck, Main Deck, Bridge Deck via Stairs!)
	local LOWER_Y = ShipConfig.DeckLowerY -- -2.5
	local BRIDGE_Y = ShipConfig.BridgeDeckY -- +25.5
	local MAIN_STAIR_TOP = Vector3.new(0, UPPER_DECK_LOCAL_Y, -14.8)
	local MAIN_STAIR_BOT = Vector3.new(0, LOWER_Y, 15.8)
	local BRIDGE_STAIR_BOT = Vector3.new(6.8, UPPER_DECK_LOCAL_Y, -33.4)
	local BRIDGE_STAIR_TOP = Vector3.new(6.8, BRIDGE_Y, -20.2)
	local vesselRef = _vessel or root.Parent
	if vesselRef and (_cachedElecPanelVessel ~= vesselRef or not (_cachedElecPanel and _cachedElecPanel.Parent)) then
		_cachedElecPanelVessel = vesselRef
		local found = vesselRef:FindFirstChild("Col_ElectricalPanel", true) or vesselRef:FindFirstChild("Station_Electrical", true)
		_cachedElecPanel = if found and found:IsA("BasePart") then found else nil
		_warnedMissingElecPanel = false
	end
	local elecPanel = if _cachedElecPanel and _cachedElecPanel.Parent then _cachedElecPanel else nil
	local ELEC_PANEL_LOCAL: Vector3
	if elecPanel then
		ELEC_PANEL_LOCAL = root.CFrame:PointToObjectSpace(elecPanel.Position)
	else
		if not _warnedMissingElecPanel then
			_warnedMissingElecPanel = true
			warn("[MonsterEventService] Missing Col_ElectricalPanel/Station_Electrical in vessel; using deck fallback.")
		end
		ELEC_PANEL_LOCAL = Vector3.new(0, LOWER_Y, 8.0)
	end

	local function getDeckIndex(y: number): number
		if y < 5.5 then
			return 1 -- Lower Deck
		elseif y > 20.0 then
			return 3 -- Bridge Deck
		end
		return 2 -- Main/Upper Deck
	end

	local function getDeckY(deck: number): number
		if deck == 1 then return LOWER_Y end
		if deck == 3 then return BRIDGE_Y end
		return UPPER_DECK_LOCAL_Y
	end

	for _, c in ipairs(_crabs) do
		if c.Model.Parent then
			c.Age += dt
			local crabDeck = getDeckIndex(c.LocalPos.Y)
			-- Default goal: march down to Electrical Panel on Lower Deck if sabotage is close, else hunt players on ANY deck!
			local goalPos = ELEC_PANEL_LOCAL
			local bestDist = 999
			local chasedPlayer = false
			for _, p in ipairs(Players:GetPlayers()) do
				local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp and p.Character and p.Character:GetAttribute("VS01_Ragdolled") ~= true then
					local lpLocal = root.CFrame:PointToObjectSpace(hrp.Position)
					local pDeck = getDeckIndex(lpLocal.Y)
					local d3d = (lpLocal - c.LocalPos).Magnitude
					if d3d < bestDist then
						bestDist = d3d
						goalPos = Vector3.new(
							math.clamp(lpLocal.X, -20, 20),
							getDeckY(pDeck),
							math.clamp(lpLocal.Z, -48, 50)
						)
						chasedPlayer = true
					end
					if d3d <= 5.8 and (now - c.LastBumpAt) >= 4.5 then
						c.LastBumpAt = now
						ShipPhysicsRagdollService.TriggerRagdoll(p, 1.5, Vector3.new(math.random(-22, 22), 18, math.random(-22, 22)))
					end
				end
			end
			-- If sabotage is imminent (last 6s), prioritize Electrical Panel on Lower Deck
			if c.Age >= math.max(2, preset.CrabSabotageSec - 6.0) then
				goalPos = ELEC_PANEL_LOCAL
			elseif not chasedPlayer then
				goalPos = ELEC_PANEL_LOCAL
			end

			local goalDeck = getDeckIndex(goalPos.Y)
			local waypoint = goalPos
			local onStairs = false

			-- Route across decks continuously via physical staircases (zero mid-stair vertical snaps!)
			if c.StairMode ~= nil then
				onStairs = true
				local destY = UPPER_DECK_LOCAL_Y
				if c.StairMode == "MainDown" then
					waypoint = MAIN_STAIR_BOT
					destY = LOWER_Y
				elseif c.StairMode == "MainUp" then
					waypoint = MAIN_STAIR_TOP
					destY = UPPER_DECK_LOCAL_Y
				elseif c.StairMode == "BridgeUp" then
					waypoint = BRIDGE_STAIR_TOP
					destY = BRIDGE_Y
				elseif c.StairMode == "BridgeDown" then
					waypoint = BRIDGE_STAIR_BOT
					destY = UPPER_DECK_LOCAL_Y
				end
				if (c.LocalPos - waypoint).Magnitude <= 1.8 then
					c.LocalPos = Vector3.new(waypoint.X, destY, waypoint.Z)
					c.StairMode = nil
					onStairs = false
				end
			elseif crabDeck ~= goalDeck then
				if crabDeck == 2 and goalDeck == 1 then
					local dTop = (Vector3.new(c.LocalPos.X, 0, c.LocalPos.Z) - Vector3.new(MAIN_STAIR_TOP.X, 0, MAIN_STAIR_TOP.Z)).Magnitude
					if dTop <= 4.5 then
						c.StairMode = "MainDown"
						waypoint = MAIN_STAIR_BOT
						onStairs = true
					else
						waypoint = MAIN_STAIR_TOP
					end
				elseif crabDeck == 1 and goalDeck >= 2 then
					local dBot = (Vector3.new(c.LocalPos.X, 0, c.LocalPos.Z) - Vector3.new(MAIN_STAIR_BOT.X, 0, MAIN_STAIR_BOT.Z)).Magnitude
					if dBot <= 4.5 then
						c.StairMode = "MainUp"
						waypoint = MAIN_STAIR_TOP
						onStairs = true
					else
						waypoint = MAIN_STAIR_BOT
					end
				elseif crabDeck == 2 and goalDeck == 3 then
					local dBot = (Vector3.new(c.LocalPos.X, 0, c.LocalPos.Z) - Vector3.new(BRIDGE_STAIR_BOT.X, 0, BRIDGE_STAIR_BOT.Z)).Magnitude
					if dBot <= 4.5 then
						c.StairMode = "BridgeUp"
						waypoint = BRIDGE_STAIR_TOP
						onStairs = true
					else
						waypoint = BRIDGE_STAIR_BOT
					end
				elseif crabDeck == 3 and goalDeck <= 2 then
					local dTop = (Vector3.new(c.LocalPos.X, 0, c.LocalPos.Z) - Vector3.new(BRIDGE_STAIR_TOP.X, 0, BRIDGE_STAIR_TOP.Z)).Magnitude
					if dTop <= 4.5 then
						c.StairMode = "BridgeDown"
						waypoint = BRIDGE_STAIR_BOT
						onStairs = true
					else
						waypoint = BRIDGE_STAIR_TOP
					end
				end
			end

			local delta3 = waypoint - c.LocalPos
			local flatDelta = Vector3.new(delta3.X, 0, delta3.Z)
			if delta3.Magnitude > 1.2 then
				local speed = if onStairs then 10.5 else 8.8
				local step3 = delta3.Unit * math.min(delta3.Magnitude, speed * dt)
				local nx = math.clamp(c.LocalPos.X + step3.X, -21, 21)
				local nz = math.clamp(c.LocalPos.Z + step3.Z, -50, 52)
				local ny = if onStairs then (c.LocalPos.Y + step3.Y) else getDeckY(crabDeck)
				c.LocalPos = Vector3.new(nx, ny, nz)
				if flatDelta.Magnitude > 0.05 then
					c.Yaw = math.atan2(flatDelta.X, flatDelta.Z)
				end
			end
			local skitterBob = math.abs(math.sin(now * 13)) * 0.25
			local skitterRoll = math.sin(now * 13) * 0.10
			c.Model:PivotTo(
				root.CFrame
					* CFrame.new(c.LocalPos + Vector3.new(0, skitterBob, 0))
					* CFrame.Angles(0, c.Yaw, skitterRoll)
			)

			local distToElec = (c.LocalPos - ELEC_PANEL_LOCAL).Magnitude
			if distToElec <= 10.0 and not c.SabotageWarned and c.Age >= math.max(1, preset.CrabSabotageSec - 5.0) then
				c.SabotageWarned = true
				workspace:SetAttribute("VS06_CrabSabotageWarn", true)
				if _alertRemote then
					_alertRemote:FireAllClients({
						Action = "Banner",
						Kind = "Warning",
						Text = "CRAB CHEWING POWER PANEL (5s)!",
						Duration = 2.6,
					})
				end
			end
			if distToElec <= 10.0 and c.Age >= preset.CrabSabotageSec then
				c.Age = 0
				c.SabotageWarned = false
				workspace:SetAttribute("VS06_CrabSabotageWarn", false)
				workspace:SetAttribute("VS04_PowerCutByCrab", true)
				CrisisSystemsService.TriggerCrisis("Electrical")
				if _alertRemote then
					_alertRemote:FireAllClients({
						Action = "Banner",
						Kind = "Warning",
						Text = "CRAB CUT POWER! KILL CRAB -> FIX PANEL!",
						Duration = 2.8,
					})
				end
			end
		end
	end

	local activeMonsters = (if _boss and not _boss.Sinking then 1 else 0) + #_crabs
	if workspace:GetAttribute("VS06_ActiveMonsters") ~= activeMonsters then
		workspace:SetAttribute("VS06_ActiveMonsters", activeMonsters)
	end
	if workspace:GetAttribute("VS06_ActiveCrabs") ~= #_crabs then
		workspace:SetAttribute("VS06_ActiveCrabs", #_crabs)
	end
	if #_crabs == 0 and workspace:GetAttribute("VS06_CrabSabotageWarn") ~= false then
		workspace:SetAttribute("VS06_CrabSabotageWarn", false)
	end
	local speedFactor = MonsterEventService.GetSpeedFactor()
	local prevSpeedFactor = tonumber(workspace:GetAttribute("VS06_KrakenSpeedFactor"))
	if prevSpeedFactor == nil or math.abs(prevSpeedFactor - speedFactor) > 0.01 then
		workspace:SetAttribute("VS06_KrakenSpeedFactor", speedFactor)
	end
	local listBias = MonsterEventService.GetListBias()
	local prevListBias = tonumber(workspace:GetAttribute("VS06_KrakenListBias"))
	if prevListBias == nil or math.abs(prevListBias - listBias) > 0.01 then
		workspace:SetAttribute("VS06_KrakenListBias", listBias)
	end
end

return MonsterEventService
