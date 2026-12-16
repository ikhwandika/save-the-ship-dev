--!strict
-- MonsterEventService (VS-06): Server-authoritative Kraken Tentacle Grapple & Giant Crab Boarders.
-- High-stakes ship interaction (Kraken slows/lists ship & slams hull/engine; Crabs chase & sabotage
-- electrical/pump if ignored) with DifficultyConfig 1-6p auto-scaling.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DifficultyConfig = require(Shared:WaitForChild("DifficultyConfig"))
local ShipConfig = require(Shared:WaitForChild("ShipConfig"))

local CrisisSystemsService = require(script.Parent:WaitForChild("CrisisSystemsService"))
local HullFloodingService = require(script.Parent:WaitForChild("HullFloodingService"))
local ShipPhysicsRagdollService = require(script.Parent:WaitForChild("ShipPhysicsRagdollService"))

local MonsterEventService = {}

type KrakenEntry = {
	Id: string,
	Model: Model,
	Weakpoint: BasePart,
	Side: number, -- -1 port, +1 starboard
	LocalOffset: CFrame,
	HP: number,
	MaxHP: number,
	SlamTimer: number,
	SlamTelegraphing: boolean,
}

type CrabEntry = {
	Id: string,
	Model: Model,
	Shell: BasePart,
	LocalPos: Vector3,
	Yaw: number,
	HP: number,
	MaxHP: number,
	Age: number,
	LastBumpAt: number,
}

local _vessel: Model? = nil
local _hullRoot: BasePart? = nil
local _alertRemote: RemoteEvent? = nil
local _krakens: { KrakenEntry } = {}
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

local function makeHPBillboard(parent: BasePart, title: string, color: Color3, yOff: number): TextLabel
	local bb = Instance.new("BillboardGui")
	bb.Name = "MonsterHP"
	bb.Size = UDim2.fromOffset(132, 34)
	bb.StudsOffset = Vector3.new(0, yOff, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 140
	bb.Parent = parent
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = 18
	lbl.TextColor3 = color
	lbl.Text = title
	lbl.Parent = bb
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(18, 18, 18)
	st.Thickness = 3
	st.Parent = lbl
	return lbl
end

function MonsterEventService.Init(remotesFolder: Folder)
	local existing = remotesFolder:FindFirstChild("VS06_DisasterAlert")
	if existing and existing:IsA("RemoteEvent") then
		_alertRemote = existing
	else
		local r = Instance.new("RemoteEvent")
		r.Name = "VS06_DisasterAlert"
		r.Parent = remotesFolder
		_alertRemote = r
	end
end

function MonsterEventService.AttachVessel(vessel: Model)
	_vessel = vessel
	_hullRoot = vessel.PrimaryPart
end

function MonsterEventService.Reset()
	for _, k in ipairs(_krakens) do
		if k.Model.Parent then
			k.Model:Destroy()
		end
	end
	table.clear(_krakens)
	for _, c in ipairs(_crabs) do
		if c.Model.Parent then
			c.Model:Destroy()
		end
	end
	table.clear(_crabs)
end

function MonsterEventService.GetActiveCounts(): (number, number)
	return #_krakens, #_crabs
end

function MonsterEventService.GetSpeedFactor(): number
	if #_krakens >= 2 then
		return 0.22
	elseif #_krakens == 1 then
		return 0.38
	end
	return 1.0
end

function MonsterEventService.GetListBias(): number
	local bias = 0
	for _, k in ipairs(_krakens) do
		bias += k.Side * 5.5
	end
	return bias
end

function MonsterEventService.SpawnKraken(preset: DifficultyConfig.DifficultyPreset): boolean
	local root = _hullRoot
	if not root then
		return false
	end
	local pCount = math.max(1, #Players:GetPlayers())
	local maxK = if pCount <= 1 then preset.MaxKrakenTentaclesSolo else preset.MaxKrakenTentaclesCoop
	if #_krakens >= maxK then
		return false
	end

	local template = ReplicatedStorage:FindFirstChild("Monsters") and ReplicatedStorage.Monsters:FindFirstChild("Kraken_Tentacle")
	if not (template and template:IsA("Model")) then
		return false
	end

	local side = if #_krakens == 0 then (if math.random() < 0.5 then -1 else 1) else -_krakens[1].Side
	local clone = template:Clone()
	_nextId += 1
	local id = "Kraken_" .. tostring(_nextId)
	clone.Name = id
	clone:SetAttribute("VS06_MonsterId", id)
	clone.Parent = getMonsterFolder()

	local weak = clone:FindFirstChild("Weakpoint") :: BasePart?
	if not weak then
		clone:Destroy()
		return false
	end
	weak:SetAttribute("VS06_MonsterId", id)
	local hp = DifficultyConfig.GetKrakenHP(preset, pCount)
	makeHPBillboard(weak, string.format("KRAKEN %d/%d", hp, hp), Color3.fromRGB(255, 224, 58), 4.2)

	local localOff = CFrame.new(side * 28, 4, math.random(-18, 18)) * CFrame.Angles(0, if side > 0 then math.rad(90) else math.rad(-90), 0)
	clone:PivotTo(root.CFrame * localOff)

	table.insert(_krakens, {
		Id = id,
		Model = clone,
		Weakpoint = weak,
		Side = side,
		LocalOffset = localOff,
		HP = hp,
		MaxHP = hp,
		SlamTimer = preset.KrakenSlamIntervalSec,
		SlamTelegraphing = false,
	})

	if _alertRemote then
		_alertRemote:FireAllClients({ Action = "Banner", Kind = "Kraken", Text = "KRAKEN ATTACK! SHOOT WEAKPOINT [2]!", Duration = 3.5 })
	end
	return true
end

function MonsterEventService.SpawnCrabs(preset: DifficultyConfig.DifficultyPreset): boolean
	local root = _hullRoot
	if not root then
		return false
	end
	local pCount = math.max(1, #Players:GetPlayers())
	local count = DifficultyConfig.GetCrabWaveSize(preset, pCount)
	if #_crabs >= count + 2 then
		return false
	end

	local template = ReplicatedStorage:FindFirstChild("Monsters") and ReplicatedStorage.Monsters:FindFirstChild("Crab_Boarder")
	if not (template and template:IsA("Model")) then
		return false
	end

	for i = 1, count do
		local clone = template:Clone()
		_nextId += 1
		local id = "Crab_" .. tostring(_nextId)
		clone.Name = id
		clone:SetAttribute("VS06_MonsterId", id)
		clone.Parent = getMonsterFolder()

		local shell = clone:FindFirstChild("Shell") :: BasePart?
		if shell then
			shell:SetAttribute("VS06_MonsterId", id)
			local hp = if preset.Name == "Storm" then 3 else 2
			makeHPBillboard(shell, string.format("CRAB %d/%d", hp, hp), Color3.fromRGB(255, 118, 72), 3.0)
			local localPos = Vector3.new(math.random(-18, 18), ShipConfig.DeckUpperY - 6.0, math.random(-26, 26))
			clone:PivotTo(root.CFrame * CFrame.new(localPos))
			table.insert(_crabs, {
				Id = id,
				Model = clone,
				Shell = shell,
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

	if _alertRemote then
		_alertRemote:FireAllClients({ Action = "Banner", Kind = "Crabs", Text = "GIANT CRABS ON DECK! EQUIP PISTOL [2]!", Duration = 3.2 })
	end
	return true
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

	for idx, k in ipairs(_krakens) do
		if k.Id == mid then
			k.HP -= dmg
			local hpGui = k.Weakpoint:FindFirstChild("MonsterHP")
			local lbl = hpGui and hpGui:FindFirstChildOfClass("TextLabel")
			if lbl then
				lbl.Text = string.format("KRAKEN %d/%d", math.max(0, math.ceil(k.HP)), k.MaxHP)
			end
			if k.HP <= 0 then
				k.Model:Destroy()
				table.remove(_krakens, idx)
				if _alertRemote then
					_alertRemote:FireAllClients({ Action = "Banner", Kind = "Clear", Text = "KRAKEN REPELLED! +75 BONUS", Duration = 2.4 })
				end
			end
			return true
		end
	end

	for idx, c in ipairs(_crabs) do
		if c.Id == mid then
			c.HP -= dmg
			-- Knockback crab away from shooter
			local hrp = shooter.Character and shooter.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp and _hullRoot then
				local away = (c.Shell.Position - hrp.Position)
				local flat = Vector3.new(away.X, 0, away.Z)
				if flat.Magnitude > 0.1 then
					local localPush = _hullRoot.CFrame:VectorToObjectSpace(flat.Unit * 5.5)
					c.LocalPos += Vector3.new(localPush.X, 0, localPush.Z)
				end
			end
			local hpGui = c.Shell:FindFirstChild("MonsterHP")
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

	-- 1. Update Kraken Tentacles (sway ship-relative + telegraphed slam -> breach/engine + ragdoll)
	for _, k in ipairs(_krakens) do
		if k.Model.Parent then
			local sway = math.sin(now * 2.2) * 0.12
			local raise = if k.SlamTelegraphing then 5.5 else 0
			k.Model:PivotTo(root.CFrame * k.LocalOffset * CFrame.new(0, raise, 0) * CFrame.Angles(sway, 0, sway * 0.7))
			k.SlamTimer -= dt
			if k.SlamTimer <= 1.5 and not k.SlamTelegraphing then
				k.SlamTelegraphing = true
				if _alertRemote then
					_alertRemote:FireAllClients({ Action = "KrakenSlamTelegraph", Pos = k.Weakpoint.Position })
				end
			elseif k.SlamTimer <= 0 then
				k.SlamTelegraphing = false
				k.SlamTimer = preset.KrakenSlamIntervalSec
				-- Slam deck: ragdoll nearby unbraced players + high-stakes Hull Breach or Engine Fault
				for _, p in ipairs(Players:GetPlayers()) do
					local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if hrp and p:GetAttribute("VS06_Bracing") ~= true then
						if (hrp.Position - k.Weakpoint.Position).Magnitude <= 26 then
							ShipPhysicsRagdollService.TriggerRagdoll(p, 1.8, Vector3.new(-k.Side * 38, 22, 0))
						end
					end
				end
				if math.random() < 0.65 then
					HullFloodingService.SpawnBreach()
				else
					CrisisSystemsService.TriggerCrisis("Engine")
				end
			end
		end
	end

	-- 2. Update Giant Crabs (scuttle on upper deck, bump players, sabotage electrical if ignored)
	for _, c in ipairs(_crabs) do
		if c.Model.Parent then
			c.Age += dt
			local targetLocal = Vector3.new(0, c.LocalPos.Y, 0)
			local bestDist = 999
			for _, p in ipairs(Players:GetPlayers()) do
				local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp and p.Character and p.Character:GetAttribute("VS01_Ragdolled") ~= true then
					local lpLocal = root.CFrame:PointToObjectSpace(hrp.Position)
					if math.abs(lpLocal.Y - c.LocalPos.Y) < 9 then
						local d = (Vector3.new(lpLocal.X, 0, lpLocal.Z) - Vector3.new(c.LocalPos.X, 0, c.LocalPos.Z)).Magnitude
						if d < bestDist then
							bestDist = d
							targetLocal = Vector3.new(lpLocal.X, c.LocalPos.Y, lpLocal.Z)
						end
						if d <= 5.2 and (now - c.LastBumpAt) >= 4.5 then
							c.LastBumpAt = now
							ShipPhysicsRagdollService.TriggerRagdoll(p, 1.5, Vector3.new(math.random(-22, 22), 18, math.random(-22, 22)))
						end
					end
				end
			end

			local delta = Vector3.new(targetLocal.X - c.LocalPos.X, 0, targetLocal.Z - c.LocalPos.Z)
			if delta.Magnitude > 1.5 then
				local step = delta.Unit * math.min(delta.Magnitude, 7.5 * dt)
				c.LocalPos = Vector3.new(
					math.clamp(c.LocalPos.X + step.X, -22, 22),
					c.LocalPos.Y,
					math.clamp(c.LocalPos.Z + step.Z, -48, 48)
				)
				c.Yaw = math.atan2(-delta.X, -delta.Z)
			end
			local bob = math.abs(math.sin(now * 9)) * 0.45
			c.Model:PivotTo(root.CFrame * CFrame.new(c.LocalPos + Vector3.new(0, bob, 0)) * CFrame.Angles(0, c.Yaw, 0))

			if c.Age >= preset.CrabSabotageSec then
				c.Age = 0
				CrisisSystemsService.TriggerCrisis("Electrical")
			end
		end
	end
	workspace:SetAttribute("VS06_KrakenSpeedFactor", MonsterEventService.GetSpeedFactor())
	workspace:SetAttribute("VS06_KrakenListBias", MonsterEventService.GetListBias())
end

return MonsterEventService
