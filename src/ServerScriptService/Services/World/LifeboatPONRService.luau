--!strict
-- LifeboatPONRService (VS-07): Atomic PONR (25s 3-Stage Blockbuster Sinking),
-- Blender SharedLifeboat (6 seats, Anti-Grief Auto-Launch, Swim-to-Lifeboat 4s window,
-- Seated Whistle/Flare [Q]), Physical Golden Captain's Chest (Heavy Carry + Drop-on-Ragdoll Relay),
-- Harbor Arrival Win settlement, & Co-op Ready-Vote (12s auto-start).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ServerScriptService = game:GetService("ServerScriptService")
local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetRegistry = require(Shared:WaitForChild("Core"):WaitForChild("AssetRegistry"))
local Net = require(Shared:WaitForChild("Core"):WaitForChild("Net"))
local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local PlayerLifecycle = require(ServerShared:WaitForChild("PlayerLifecycle"))
local FeatureFlags = require(Shared:WaitForChild("Config"):WaitForChild("FeatureFlags"))
local MonetizationService = require(ServerShared:WaitForChild("MonetizationService"))
local OnboardingFunnel = require(ServerShared:WaitForChild("OnboardingFunnel"))
local ShipConfig = require(Shared:WaitForChild("Config"):WaitForChild("ShipConfig"))

local MatchSessionService = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("MatchSessionService"))
local VoyageStateMachine = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("VoyageStateMachine"))
local RoundAwardTracker = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("RoundAwardTracker"))
local ShipPhysicsRagdollService = require(script.Parent.Parent:WaitForChild("Ship"):WaitForChild("ShipPhysicsRagdollService"))
local FishingService = require(script.Parent.Parent:WaitForChild("Economy"):WaitForChild("FishingService"))

local LifeboatPONRService = {}

local PONR_DURATION_SEC = 25.0
local LIFEBOAT_LOCAL_CF = CFrame.new(18, ShipConfig.DeckUpperY, 44) * CFrame.Angles(0, math.rad(-90), 0)
local CHEST_SPAWN_LOCAL = Vector3.new(0, ShipConfig.DeckUpperY, -18)
local SEAT_OFFSETS = {
	Vector3.new(-1.4, 2.3, -3.2),
	Vector3.new( 1.4, 2.3, -3.2),
	Vector3.new(-1.4, 2.3,  0.0),
	Vector3.new( 1.4, 2.3,  0.0),
	Vector3.new(-1.4, 2.3,  3.2),
	Vector3.new( 1.4, 2.3,  3.2),
}

local _vessel: Model? = nil
local _hullRoot: BasePart? = nil
local _evacRemote: RemoteEvent? = nil
local _shoutRemote: RemoteEvent? = nil
local _readyRemote: RemoteEvent? = nil

local _state: "IDLE" | "PONR_EVAC" | "LAUNCHING" | "SETTLED" = "IDLE"
local _roundId = 0
local _roundTxId = ""
local _ponrTimer = 0
local _ponrIntroHold = 0
local _ponrGraceElapsed = 0
local _lastBroadcastCountdown = -1
local _launchTargetDuration = 8.2
local _pendingWinOutcome = false
local _peakWaterPct = 0
local _lastSalvageScore = 0

local _lifeboat: Model? = nil
local _lifeboatDockWeld: WeldConstraint? = nil
local _lifeboatHeartbeat: RBXScriptConnection? = nil
local _seatWelds: { [Player]: WeldConstraint } = {}
local _chestSeatWeld: WeldConstraint? = nil
local _lifeboatPrompt: ProximityPrompt? = nil
local _lifeboatCounterLbl: TextLabel? = nil
local _boarded: { [Player]: number } = {} -- player -> seat index 1..6
local _launchElapsed = 0
local _launchStartCF = CFrame.identity
local _launchSide = 1

local _chestModel: Model? = nil
local _chestPrompt: ProximityPrompt? = nil
local _chestCarrier: Player? = nil
local _chestVisualCarry: Model? = nil
local _chestLocalPos = CHEST_SPAWN_LOCAL
local _lastValidChestLocalPos: Vector3? = nil
local _chestVelocityLocal = Vector3.zero
local _chestSecured = false
local _chestLost = false

local _blastsFired = { false, false, false }
local _readyPlayers: { [Player]: boolean } = {}
local _bankingInFlight: { [Player]: boolean } = {}
local _bankFailed: { [Player]: boolean } = {}
local _autoRestartAt = 0
local _lastShoutAt: { [Player]: number } = {}
local _lastSkipAt: { [Player]: number } = {}
local _lastReadyAt: { [Player]: number } = {}

local function getAnchorLocalCFrame(vessel: Model, root: BasePart, anchorName: string, fallback: CFrame): CFrame
	local anchors = vessel:FindFirstChild("Anchors")
	local anchor = if anchors then anchors:FindFirstChild(anchorName) else vessel:FindFirstChild(anchorName, true)
	if anchor then
		if anchor:IsA("Attachment") then
			return root.CFrame:ToObjectSpace(anchor.WorldCFrame)
		elseif anchor:IsA("BasePart") then
			return root.CFrame:ToObjectSpace(anchor.CFrame)
		end
	end
	warn(string.format("[LifeboatPONRService] Missing vessel anchor '%s'; using fallback.", anchorName))
	return fallback
end

local function cloneEvacTag(parent: BasePart, name: string, size: UDim2, offset: Vector3, maxDist: number, text: string, textSize: number, color: Color3): TextLabel?
	local tpl = AssetRegistry.GetAsset("EvacTag", "WorldUI")
	if not (tpl and tpl:IsA("BillboardGui")) then
		warn("[LifeboatPONRService] Missing template ReplicatedStorage.Assets.WorldUI.EvacTag")
		return nil
	end
	local bb = tpl:Clone()
	bb.Name = name
	bb.Size = size
	bb.StudsOffset = offset
	bb.MaxDistance = maxDist
	bb.Parent = parent
	local lbl = bb:FindFirstChild("Label") :: TextLabel?
	if lbl then
		lbl.Text = text
		lbl.TextSize = textSize
		lbl.TextColor3 = color
	end
	return lbl
end

local function getVS07Asset(name: string): Model?
	local m = AssetRegistry.GetAsset(name)
	if m and m:IsA("Model") then return m end
	return nil
end

local function getActiveFolder(): Folder
	local f = Workspace:FindFirstChild("VS07_ActiveEvac")
	if f and f:IsA("Folder") then return f end
	local nf = Instance.new("Folder")
	nf.Name = "VS07_ActiveEvac"
	nf.Parent = Workspace
	return nf
end

local function countBoarded(): number
	local n = 0
	for p, _ in pairs(_boarded) do
		if p.Parent == Players then n += 1 end
	end
	return n
end

local function getActiveCrewPlayers(): { Player }
	local out: { Player } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Parent and p:GetAttribute("STS_CashOutPending") ~= true and not DataStoreProfileService.IsSessionReleased(p) then
			table.insert(out, p)
		end
	end
	return out
end

local function updateLifeboatCounter()
	if _lifeboatCounterLbl then
		local total = math.max(1, #getActiveCrewPlayers())
		_lifeboatCounterLbl.Text = string.format("LIFEBOAT • %d / %d ABOARD", countBoarded(), total)
	end
end

local function clearCarryVisual()
	if _chestVisualCarry and _chestVisualCarry.Parent then
		_chestVisualCarry:Destroy()
	end
	_chestVisualCarry = nil
end

local function restorePlayerSpeed(player: Player)
	player:SetAttribute("VS07_CarryingChest", false)
end

local function dropChestFromCarrier(player: Player, impulseLocal: Vector3?, lostOverboard: boolean?)
	if _chestCarrier ~= player then return end
	_chestCarrier = nil
	clearCarryVisual()
	restorePlayerSpeed(player)
	RoundAwardTracker.RecordChestDropped(player)

	local root = _hullRoot
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and hrp then
		local lp = root.CFrame:PointToObjectSpace(hrp.Position)
		_chestLocalPos = Vector3.new(math.clamp(lp.X, -22, 22), ShipConfig.DeckUpperY, math.clamp(lp.Z, -48, 48))
		_chestVelocityLocal = impulseLocal or Vector3.new(10, 0, 4)
	elseif _lastValidChestLocalPos then
		_chestLocalPos = _lastValidChestLocalPos
		_chestVelocityLocal = impulseLocal or Vector3.zero
	end
	if lostOverboard then
		_chestLost = true
		if _chestPrompt then _chestPrompt.Enabled = false end
		if _chestModel then
			_chestModel:Destroy()
			_chestModel = nil
		end
	else
		if _chestModel then
			for _, d in ipairs(_chestModel:GetDescendants()) do
				if d:IsA("BasePart") and d.Name ~= "PivotRoot" then d.Transparency = 0 end
			end
		end
		if _chestPrompt then _chestPrompt.Enabled = true end
	end
	if _evacRemote then
		_evacRemote:FireAllClients({
			Action = "ChestEvent",
			Text = player.DisplayName .. (if lostOverboard then " LOST THE GOLDEN CHEST OVERBOARD!" else " DROPPED THE GOLDEN CHEST!"),
		})
	end
end

local function attachChestToCarrier(player: Player)
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local torso = if char then (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart? else nil
	if not (char and hum and hum.Health > 0 and torso) then return end

	_chestCarrier = player
	FishingService.ForceCancel(player)
	player:SetAttribute("VS07_CarryingChest", true)

	-- Hide deck chest while carried
	if _chestModel then
		for _, d in ipairs(_chestModel:GetDescendants()) do
			if d:IsA("BasePart") then d.Transparency = 1 end
		end
	end
	if _chestPrompt then _chestPrompt.Enabled = false end

	-- Attach physical scaled chest in front of player's hands
	clearCarryVisual()
	local tpl = getVS07Asset("CaptainsGoldenChest")
	if tpl then
		local carry = tpl:Clone()
		carry.Name = "VS07_CarriedChest"
		local rp = carry.PrimaryPart or carry:FindFirstChildWhichIsA("BasePart")
		if rp then
			for _, d in ipairs(carry:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored = false
					d.CanCollide = false
					d.CanQuery = false
					d.Massless = true
				end
			end
			carry:PivotTo(torso.CFrame * CFrame.new(0, -0.35, -1.75))
			for _, d in ipairs(carry:GetDescendants()) do
				if d:IsA("BasePart") and d ~= rp then
					local w = Instance.new("WeldConstraint")
					w.Part0 = rp
					w.Part1 = d
					w.Parent = d
				end
			end
			local handWeld = Instance.new("WeldConstraint")
			handWeld.Part0 = torso
			handWeld.Part1 = rp
			handWeld.Parent = rp
			carry.Parent = char
			_chestVisualCarry = carry
		else
			carry:Destroy()
		end
	end

	if _evacRemote then
		_evacRemote:FireAllClients({
			Action = "ChestEvent",
			Text = player.DisplayName .. " GRABBED THE CAPTAIN'S GOLDEN CHEST (+150)!",
		})
	end
end

local function boardPlayer(player: Player)
	if _boarded[player] then return end
	if _state ~= "PONR_EVAC" and _state ~= "LAUNCHING" then return end
	local used: { [number]: boolean } = {}
	for _, idx in pairs(_boarded) do used[idx] = true end
	local seatIdx = 1
	for i = 1, 6 do
		if not used[i] then seatIdx = i; break end
	end
	_boarded[player] = seatIdx
	player:SetAttribute("VS07_InLifeboat", true)
	FishingService.ForceCancel(player)
	FishingService.RescueTopFishForLifeboat(player)
	ShipPhysicsRagdollService.RecoverRagdoll(player)

	-- Secure Captain's Golden Chest inside the lifeboat (welded to PivotRoot so 0 jitter!)
	if _chestCarrier == player then
		_chestCarrier = nil
		_chestSecured = true
		clearCarryVisual()
		restorePlayerSpeed(player)
		RoundAwardTracker.RecordChestSaved(player)
		local lbRoot = _lifeboat and _lifeboat.PrimaryPart
		if _chestModel and lbRoot then
			local chRoot = _chestModel.PrimaryPart or _chestModel:FindFirstChildWhichIsA("BasePart")
			if chRoot then
				for _, d in ipairs(_chestModel:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Anchored = false
						d.CanCollide = false
						d.Massless = true
						if d.Name ~= "PivotRoot" then d.Transparency = 0 end
					end
				end
				_chestModel:PivotTo(lbRoot.CFrame * CFrame.new(0, 1.0, 0))
				for _, d in ipairs(_chestModel:GetDescendants()) do
					if d:IsA("BasePart") and d ~= chRoot then
						local w = Instance.new("WeldConstraint")
						w.Part0 = chRoot
						w.Part1 = d
						w.Parent = d
					end
				end
				local cw = Instance.new("WeldConstraint")
				cw.Name = "VS07_ChestSeatWeld"
				cw.Part0 = lbRoot
				cw.Part1 = chRoot
				cw.Parent = chRoot
				_chestSeatWeld = cw
			end
		end
		if _evacRemote then
			_evacRemote:FireAllClients({
				Action = "ChestEvent",
				Text = "GOLDEN CHEST SECURED IN LIFEBOAT! +150 SALVAGE!",
			})
		end
	end

	-- Weld seated player cleanly to Lifeboat PivotRoot (0 jitter at 60+ FPS!)
	local lbRoot = _lifeboat and _lifeboat.PrimaryPart
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if lbRoot and hrp and hum then
		if _seatWelds[player] then _seatWelds[player]:Destroy() end
		hum.Sit = true
		hrp.AssemblyLinearVelocity = Vector3.zero
		local seatAtt = lbRoot:FindFirstChild("Seat_" .. tostring(seatIdx))
		local seatOff = if seatAtt and seatAtt:IsA("Attachment") then seatAtt.Position else SEAT_OFFSETS[seatIdx]
		hrp.CFrame = lbRoot.CFrame * CFrame.new(seatOff)
		local sw = Instance.new("WeldConstraint")
		sw.Name = "VS07_SeatWeld"
		sw.Part0 = lbRoot
		sw.Part1 = hrp
		sw.Parent = hrp
		_seatWelds[player] = sw
	end

	updateLifeboatCounter()
	if _evacRemote then
		_evacRemote:FireClient(player, { Action = "BoardedLifeboat", Seat = seatIdx })
	end

	-- Anti-Grief Auto-Launch: if 100% of active crew are aboard, launch after 1.0s dramatic beat!
	local totalPlayers = math.max(1, #getActiveCrewPlayers())
	if _state == "PONR_EVAC" and countBoarded() >= totalPlayers then
		_ponrTimer = math.min(_ponrTimer, 1.0)
	end
end

local function spawnLifeboatAndChest()
	local vessel = _vessel
	local root = _hullRoot
	if not (vessel and root) then return end
	local folder = getActiveFolder()
	folder:ClearAllChildren()

	-- 1. SharedLifeboat on open stern deck (welded natively to HullRoot for 60 FPS zero-jitter!)
	local lbTpl = getVS07Asset("SharedLifeboat")
	if lbTpl then
		local lb = lbTpl:Clone()
		lb.Name = "ActiveSharedLifeboat"
		lb.Parent = folder
		local lbLocalCF = getAnchorLocalCFrame(vessel, root, "Anchor_Lifeboat", LIFEBOAT_LOCAL_CF)
		lb:PivotTo(root.CFrame * lbLocalCF)
		_lifeboat = lb

		local rp = lb.PrimaryPart or lb:FindFirstChildWhichIsA("BasePart")
		if rp then
			for _, d in ipairs(lb:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored = false
					d.CanCollide = false
					d.Massless = true
				end
			end
			for _, d in ipairs(lb:GetDescendants()) do
				if d:IsA("BasePart") and d ~= rp then
					local w = Instance.new("WeldConstraint")
					w.Part0 = rp
					w.Part1 = d
					w.Parent = d
				end
			end
			local dockWeld = Instance.new("WeldConstraint")
			dockWeld.Name = "VS07_LifeboatDockWeld"
			dockWeld.Part0 = root
			dockWeld.Part1 = rp
			dockWeld.Parent = rp
			_lifeboatDockWeld = dockWeld
			local pr = Instance.new("ProximityPrompt")
			pr.Name = "BoardLifeboatPrompt"
			pr.ActionText = "BOARD LIFEBOAT"
			pr.ObjectText = "Board Lifeboat — Saves your #1 most valuable fish!"
			pr.KeyboardKeyCode = Enum.KeyCode.E
			pr.HoldDuration = 0
			pr.MaxActivationDistance = 16
			pr.RequiresLineOfSight = false
			pr.Parent = rp
			pr.Triggered:Connect(function(p: Player)
				boardPlayer(p)
			end)
			_lifeboatPrompt = pr

			_lifeboatCounterLbl = cloneEvacTag(
				rp,
				"LifeboatBeacon",
				UDim2.fromOffset(220, 44),
				Vector3.new(0, 7.5, 0),
				260,
				"LIFEBOAT • 0 / 1 ABOARD",
				20,
				Color3.fromRGB(255, 206, 56)
			)
			updateLifeboatCounter()
		end
	end

	-- 2. Captain's Golden Chest near Bridge (Risk-Reward!)
	local chTpl = getVS07Asset("CaptainsGoldenChest")
	if chTpl then
		local ch = chTpl:Clone()
		ch.Name = "ActiveGoldenChest"
		ch.Parent = folder
		_chestLocalPos = getAnchorLocalCFrame(vessel, root, "Anchor_GoldenChest", CFrame.new(CHEST_SPAWN_LOCAL)).Position
		_chestVelocityLocal = Vector3.zero
		ch:PivotTo(root.CFrame * CFrame.new(_chestLocalPos))
		_chestModel = ch

		local rp = ch.PrimaryPart or ch:FindFirstChildWhichIsA("BasePart")
		if rp then
			local pr = Instance.new("ProximityPrompt")
			pr.Name = "GrabChestPrompt"
			pr.ActionText = "GRAB GOLDEN CHEST (+150)"
			pr.ObjectText = "Captain's Treasure"
			pr.KeyboardKeyCode = Enum.KeyCode.E
			pr.HoldDuration = 0
			pr.MaxActivationDistance = 12
			pr.RequiresLineOfSight = false
			pr.Parent = rp
			pr.Triggered:Connect(function(p: Player)
				if _state == "PONR_EVAC" and not _chestCarrier and not _chestSecured and not _chestLost and not _boarded[p] then
					local ch = p.Character
					local hm = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
					if ch and hm and hm.Health > 0 and ch:GetAttribute("VS01_Ragdolled") ~= true then
						attachChestToCarrier(p)
					end
				end
			end)
			_chestPrompt = pr

			cloneEvacTag(
				rp,
				"ChestBeacon",
				UDim2.fromOffset(190, 34),
				Vector3.new(0, 4.2, 0),
				140,
				"CAPTAIN'S CHEST (+150)",
				16,
				Color3.fromRGB(255, 224, 72)
			)
		end
	end
end

local function broadcastReadyState()
	if not _evacRemote then return end
	local readyCount = 0
	for p, isR in pairs(_readyPlayers) do
		if isR and p.Parent == Players then readyCount += 1 end
	end
	local total = math.max(1, #getActiveCrewPlayers())
	local timeLeft = math.max(0, math.ceil(_autoRestartAt - os.clock()))
	_evacRemote:FireAllClients({
		Action = "ReadyUpdate",
		ReadyCount = readyCount,
		TotalCrew = total,
		AutoStartLeft = timeLeft,
	})
end

local function settleRound(outcome: "HARBOR_ARRIVAL" | "PARTIAL_SAVE" | "SHIP_LOST")
	if _state == "SETTLED" then return end
	_state = "SETTLED"
	table.clear(_readyPlayers)

	local survived: { Player } = {}
	if outcome == "HARBOR_ARRIVAL" then
		survived = getActiveCrewPlayers()
	else
		for p, _ in pairs(_boarded) do
			if p.Parent == Players then table.insert(survived, p) end
		end
	end

	local bossBounty = tonumber(workspace:GetAttribute("VS06_BossBountyTotal")) or 0
	local chestBonus = if _chestSecured then 150 else 0
	local summary = RoundAwardTracker.BuildSummary(
		_roundTxId,
		_roundId,
		outcome,
		survived,
		_lastSalvageScore,
		bossBounty,
		chestBonus,
		_peakWaterPct
	)

	-- Award Coins & XP idempotently via ProcessedRoundTxIds + additive boost stacking + Funnel Step 5
	local isWin = (outcome == "HARBOR_ARRIVAL")
	local txRoundId = _roundId
	local activeCrew = getActiveCrewPlayers()
	for _, p in ipairs(activeCrew) do
		_bankingInFlight[p] = true
		task.spawn(function()
			local coinMult = MonetizationService.GetPlayerCoinMultiplier(p)
			local xpMult = MonetizationService.GetPlayerXPMultiplier(p)
			local finalCoins = math.floor(summary.CoinsEarned * coinMult + 0.5)
			local finalXP = math.floor(summary.XPEarned * xpMult + 0.5)
			local activeDiff = tostring(Workspace:GetAttribute("VS06_Difficulty") or "Normal")
			local currentSector = math.max(1, math.floor(tonumber(Workspace:GetAttribute("STS_CurrentSector")) or 1))
			local voyageFish = FishingService.GetVoyageFishForSettlement(p, outcome)
			local callOk, ok = pcall(function()
				return DataStoreProfileService.BankSectorAndAward(p, summary.RoundTxId, {
					Coins = finalCoins,
					XP = finalXP,
					IsWin = isWin,
					ModeName = activeDiff,
					VoyageFish = voyageFish,
					SectorReached = currentSector,
				})
			end)
			_bankingInFlight[p] = nil
			if callOk and ok and _roundId == txRoundId then
				_bankFailed[p] = nil
				FishingService.ClearVoyageBag(p)
			elseif not (callOk and ok) then
				_bankFailed[p] = true
				warn(string.format("[LifeboatPONRService] BankSectorAndAward failed for %s; preserving VoyageBag.", p.Name))
			end
			OnboardingFunnel.LogStep(p, 5, "Round1Completed")
		end)
	end

	-- Clear active reconnect grace entries so completed rounds do not leave 20-min ghost sessions
	task.spawn(MatchSessionService.ClearAllSessions)

	-- Co-op auto-start in 12s (Solo waits cleanly for Sail Again click or auto-start)
	_autoRestartAt = if #activeCrew > 1 then (os.clock() + 12.0) else 0

	if _evacRemote then
		_evacRemote:FireAllClients({
			Action = "ShowNewspaper",
			Summary = summary,
			IsCoop = #activeCrew > 1,
		})
	end
end

function LifeboatPONRService.IsBankingInFlight(player: Player): boolean
	return _bankingInFlight[player] == true
end

function LifeboatPONRService.ShouldPreserveVoyageBag(player: Player): boolean
	return _bankingInFlight[player] == true or _bankFailed[player] == true
end

function LifeboatPONRService.GetLifeboatPosition(): Vector3?
	return if _lifeboat and _lifeboat.PrimaryPart then _lifeboat.PrimaryPart.Position else nil
end

function LifeboatPONRService.DrainBanking(maxWaitSec: number?)
	local deadline = os.clock() + (maxWaitSec or 6.0)
	while next(_bankingInFlight) ~= nil and os.clock() < deadline do
		task.wait(0.05)
	end
end

function LifeboatPONRService.Init(_remotesFolder: Folder?)
	MatchSessionService.SetBankingCheckCallback(LifeboatPONRService.IsBankingInFlight)

	_evacRemote = Net.GetEvent(Net.Events.VS07_EvacNewspaper)
	_shoutRemote = Net.GetEvent(Net.Events.VS07_LifeboatShout)
	_readyRemote = Net.GetEvent(Net.Events.VS07_SailAgainReady)
	local devRemote = Net.GetEvent(Net.Events.VS07_RequestTestOutcome)
	local skipRemote = Net.GetEvent(Net.Events.VS07_SkipCutscene)

	skipRemote.OnServerEvent:Connect(function(player: Player)
		if _state ~= "LAUNCHING" then return end
		if _launchElapsed < 1.8 then return end
		local now = os.clock()
		if (now - (_lastSkipAt[player] or 0)) < 0.5 then return end
		_lastSkipAt[player] = now
		if #Players:GetPlayers() <= 1 then
			if _lifeboatHeartbeat then _lifeboatHeartbeat:Disconnect(); _lifeboatHeartbeat = nil end
			if _lifeboatPrompt then _lifeboatPrompt.Enabled = false end
			if _pendingWinOutcome then
				settleRound("HARBOR_ARRIVAL")
			else
				settleRound(if countBoarded() > 0 then "PARTIAL_SAVE" else "SHIP_LOST")
			end
		end
	end)

	-- Seated player [Q] "SHOUT HURRY!" whistle + flare beacon
	_shoutRemote.OnServerEvent:Connect(function(player: Player)
		if not _boarded[player] or (_state ~= "PONR_EVAC" and _state ~= "LAUNCHING") then return end
		local now = os.clock()
		if (now - (_lastShoutAt[player] or 0)) < 2.2 then return end
		_lastShoutAt[player] = now
		if _evacRemote and _lifeboat and _lifeboat.PrimaryPart then
			_evacRemote:FireAllClients({
				Action = "LifeboatShout",
				Sender = player.DisplayName,
				Pos = _lifeboat.PrimaryPart.Position,
			})
		end
	end)

	-- SAIL AGAIN! (Instant in Solo, Ready-Vote + 12s auto-start in Co-op)
	_readyRemote.OnServerEvent:Connect(function(player: Player)
		if _state ~= "SETTLED" then return end
		local now = os.clock()
		if (now - (_lastReadyAt[player] or 0)) < 0.5 then return end
		_lastReadyAt[player] = now
		local total = math.max(1, #getActiveCrewPlayers())
		if total <= 1 then
			_autoRestartAt = 0
			_lastBroadcastCountdown = -1
			VoyageStateMachine.RoundResetRequested:Fire()
			return
		end
		_readyPlayers[player] = true
		local readyCount = 0
		for p, r in pairs(_readyPlayers) do
			if r and p.Parent == Players then readyCount += 1 end
		end
		broadcastReadyState()
		if readyCount >= total then
			_autoRestartAt = 0
			_lastBroadcastCountdown = -1
			VoyageStateMachine.RoundResetRequested:Fire()
		end
	end)

	-- DEV QA buttons: ForcePONR & ForceWin (Studio + Owner only)
	devRemote.OnServerEvent:Connect(function(player: Player, kind: any)
		if not FeatureFlags.IsDevAuthorized(player) then
			return
		end
		if kind == "ForcePONR" then
			LifeboatPONRService.TriggerPONR()
		elseif kind == "ForceWin" then
			LifeboatPONRService.TriggerHarborArrival()
		end
	end)

	PlayerLifecycle.OnCharacterRemoving(function(player: Player)
		if _chestCarrier == player then
			dropChestFromCarrier(player, Vector3.zero, _state == "LAUNCHING")
		end
		if _state == "PONR_EVAC" or _state == "LAUNCHING" then
			if _seatWelds[player] then
				_seatWelds[player]:Destroy()
				_seatWelds[player] = nil
			end
			if _boarded[player] then
				_boarded[player] = nil
				player:SetAttribute("VS07_InLifeboat", false)
				updateLifeboatCounter()
			end
		end
	end)

	-- Clean up carrier/seated/ready state on disconnect (zero leaks!)
	PlayerLifecycle.OnPlayerRemoving(function(player: Player)
		if _chestCarrier == player then
			dropChestFromCarrier(player, Vector3.zero)
		end
		if _seatWelds[player] then
			_seatWelds[player]:Destroy()
			_seatWelds[player] = nil
		end
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") and hrp.Anchored then
			hrp.Anchored = false
		end
		_boarded[player] = nil
		_readyPlayers[player] = nil
		_bankFailed[player] = nil
		_lastShoutAt[player] = nil
		_lastSkipAt[player] = nil
		_lastReadyAt[player] = nil
		updateLifeboatCounter()
	end)
end

function LifeboatPONRService.AttachVessel(vessel: Model)
	_vessel = vessel
	_hullRoot = vessel.PrimaryPart
end

function LifeboatPONRService.Reset(roundId: number)
	_state = "IDLE"
	_roundId = roundId
	_roundTxId = "RND_" .. HttpService:GenerateGUID(false)
	_ponrTimer = 0
	_ponrIntroHold = 0
	_pendingWinOutcome = false
	_peakWaterPct = 0
	_lastSalvageScore = 0
	_launchElapsed = 0
	_chestCarrier = nil
	_chestSecured = false
	_chestLost = false
	_blastsFired = { false, false, false }
	_autoRestartAt = 0
	if _lifeboatHeartbeat then _lifeboatHeartbeat:Disconnect(); _lifeboatHeartbeat = nil end
	if _lifeboatDockWeld then _lifeboatDockWeld:Destroy(); _lifeboatDockWeld = nil end
	if _chestSeatWeld then _chestSeatWeld:Destroy(); _chestSeatWeld = nil end
	for _, w in pairs(_seatWelds) do
		if w and w.Parent then w:Destroy() end
	end
	table.clear(_seatWelds)
	table.clear(_boarded)
	table.clear(_readyPlayers)
	table.clear(_lastShoutAt)
	table.clear(_lastSkipAt)
	table.clear(_lastReadyAt)
	clearCarryVisual()

	local folder = Workspace:FindFirstChild("VS07_ActiveEvac")
	if folder then folder:ClearAllChildren() end
	_lifeboat = nil
	_lifeboatPrompt = nil
	_lifeboatCounterLbl = nil
	_chestModel = nil
	_chestPrompt = nil

	_ponrGraceElapsed = 0
	_lastBroadcastCountdown = -1
	workspace:SetAttribute("VS07_SinkRollDeg", 0)
	workspace:SetAttribute("VS07_SinkPitchDeg", 0)
	workspace:SetAttribute("VS07_SinkDepthStuds", 0)
	workspace:SetAttribute("VS07_PONRActive", false)
	workspace:SetAttribute("VS07_RoundEnding", false)
	workspace:SetAttribute("VS06_BossBountyTotal", 0)

	for _, p in ipairs(Players:GetPlayers()) do
		p:SetAttribute("VS07_InLifeboat", false)
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum.Sit = false end
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") and hrp.Anchored then
			hrp.Anchored = false
		end
		restorePlayerSpeed(p)
	end

	RoundAwardTracker.Reset()
	if _evacRemote then
		_evacRemote:FireAllClients({ Action = "Reset" })
	end
end

function LifeboatPONRService.IsActive(): boolean
	return _state ~= "IDLE"
end

function LifeboatPONRService.TriggerPONR(): boolean
	if _state ~= "IDLE" then return false end
	_state = "PONR_EVAC"
	_ponrTimer = PONR_DURATION_SEC
	_ponrIntroHold = 2.2 -- Hold 25s escape countdown during 2.2s PONR Alert Shot so crew loses 0s!
	_blastsFired = { false, false, false }
	workspace:SetAttribute("VS07_PONRActive", true)
	for _, p in ipairs(Players:GetPlayers()) do
		FishingService.ForceCancel(p)
	end
	VoyageStateMachine.StopThreatsRequested:Fire()

	spawnLifeboatAndChest()
	if _evacRemote then
		_evacRemote:FireAllClients({
			Action = "PONRStart",
			Duration = PONR_DURATION_SEC,
			IntroDuration = 2.2,
			Lifeboat = _lifeboat,
			RoundTxId = _roundTxId,
		})
	end
	return true
end

function LifeboatPONRService.TriggerHarborArrival(): boolean
	if _state ~= "IDLE" then return false end
	_state = "LAUNCHING"
	_pendingWinOutcome = true
	_launchElapsed = 0
	_launchTargetDuration = 7.0
	workspace:SetAttribute("VS07_RoundEnding", true)
	VoyageStateMachine.StopThreatsRequested:Fire()
	if _evacRemote then
		_evacRemote:FireAllClients({
			Action = "HarborWinCinematic",
			Duration = 7.0,
		})
	end
	return true
end

function LifeboatPONRService.Step(dt: number, waterLevel: number, salvageScore: number, arrived: boolean)
	_peakWaterPct = math.max(_peakWaterPct, waterLevel)
	_lastSalvageScore = math.max(_lastSalvageScore, salvageScore)

	if _state == "IDLE" then
		if arrived then
			_ponrGraceElapsed = 0
			LifeboatPONRService.TriggerHarborArrival()
		elseif waterLevel >= 99.5 then
			-- 3.5s critical grace buffer so players have a fair last-second bail/pump window before irreversible PONR
			_ponrGraceElapsed += dt
			if _ponrGraceElapsed >= 3.5 then
				_ponrGraceElapsed = 0
				LifeboatPONRService.TriggerPONR()
			end
		else
			_ponrGraceElapsed = 0
		end
		return
	end

	local root = _hullRoot
	if _state == "PONR_EVAC" and root then
		if _ponrIntroHold > 0 then
			_ponrIntroHold = math.max(0, _ponrIntroHold - dt)
			workspace:SetAttribute("VS07_SinkRollDeg", 8.0 * (1 - _ponrIntroHold / 2.2))
			return
		end
		_ponrTimer = math.max(0, _ponrTimer - dt)
		local prog = math.clamp(1 - (_ponrTimer / PONR_DURATION_SEC), 0, 1)

		-- 3-Stage Escalating Ship Death Physics
		local sinkRoll = 28.0 * (prog ^ 1.35)
		local sinkPitch = -14.0 * (prog ^ 1.5)
		local sinkDepth = 20.0 * (prog ^ 1.8)
		local prevRoll = tonumber(workspace:GetAttribute("VS07_SinkRollDeg"))
		if prevRoll == nil or math.abs(prevRoll - sinkRoll) > 0.05 then
			workspace:SetAttribute("VS07_SinkRollDeg", sinkRoll)
		end
		local prevPitch = tonumber(workspace:GetAttribute("VS07_SinkPitchDeg"))
		if prevPitch == nil or math.abs(prevPitch - sinkPitch) > 0.05 then
			workspace:SetAttribute("VS07_SinkPitchDeg", sinkPitch)
		end
		local prevDepth = tonumber(workspace:GetAttribute("VS07_SinkDepthStuds"))
		if prevDepth == nil or math.abs(prevDepth - sinkDepth) > 0.05 then
			workspace:SetAttribute("VS07_SinkDepthStuds", sinkDepth)
		end

		-- Stage 2 Staggered Boiler Blasts (at 15.5s, 11.5s, 7.5s left)
		local blastTimes = { 15.5, 11.5, 7.5 }
		for i, bt in ipairs(blastTimes) do
			if not _blastsFired[i] and _ponrTimer <= bt then
				_blastsFired[i] = true
				local blastWorld = root.CFrame:PointToWorldSpace(Vector3.new(math.random(-10, 10), ShipConfig.DeckUpperY + 2, 10 + i * 8))
				if _evacRemote then
					_evacRemote:FireAllClients({ Action = "BoilerBlast", Pos = blastWorld, Stage = i })
				end
				-- Small radial knockback on unboarded players near blast
				for _, p in ipairs(Players:GetPlayers()) do
					if not _boarded[p] then
						local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						if hrp and (hrp.Position - blastWorld).Magnitude <= 22 then
							ShipPhysicsRagdollService.TriggerRagdoll(p, 1.5, Vector3.new(18, 16, -10))
						end
					end
				end
			end
		end

		-- Smart Emergency Escape Assist: gentle buoyancy boost for anyone in Lower Deck!
		for _, p in ipairs(Players:GetPlayers()) do
			if not _boarded[p] then
				local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp then
					local lp = root.CFrame:PointToObjectSpace(hrp.Position)
					if lp.Y < 9.0 then
						-- Help swimmer rise smoothly up toward open stairs
						hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, math.max(hrp.AssemblyLinearVelocity.Y, 14), hrp.AssemblyLinearVelocity.Z)
					end
				end
			end
		end

		-- Drop Captain's Golden Chest if carrier ragdolls or falls overboard!
		if _chestCarrier then
			local c = _chestCarrier
			local hrp = c.Character and c.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local lp = root.CFrame:PointToObjectSpace(hrp.Position)
				_lastValidChestLocalPos = Vector3.new(math.clamp(lp.X, -22, 22), ShipConfig.DeckUpperY, math.clamp(lp.Z, -48, 48))
			end
			if ShipPhysicsRagdollService.IsRagdolled(c) then
				dropChestFromCarrier(c, Vector3.new(12, 0, 5))
			elseif hrp and hrp.Position.Y < ShipConfig.OceanY - 1.5 then
				dropChestFromCarrier(c, Vector3.new(25, 0, 0), true)
			elseif not hrp then
				dropChestFromCarrier(c, Vector3.zero)
			end
		elseif _chestModel and not _chestSecured and not _chestLost then
			-- Slide loose chest downhill along the 28-degree tilted deck!
			local tiltAccelX = math.sin(math.rad(sinkRoll)) * 18.0
			_chestVelocityLocal = Vector3.new(
				(_chestVelocityLocal.X + tiltAccelX * dt) * math.max(0, 1 - dt * 1.4),
				0,
				_chestVelocityLocal.Z * math.max(0, 1 - dt * 1.8)
			)
			_chestLocalPos += _chestVelocityLocal * dt
			if math.abs(_chestLocalPos.X) > 28 then
				-- Chest slid overboard!
				_chestLost = true
				if _chestPrompt then _chestPrompt.Enabled = false end
				if _chestModel then _chestModel:Destroy(); _chestModel = nil end
				if _evacRemote then
					_evacRemote:FireAllClients({ Action = "ChestEvent", Text = "THE GOLDEN CHEST SLID OVERBOARD!" })
				end
			else
				_chestModel:PivotTo(root.CFrame * CFrame.new(_chestLocalPos))
			end
		end

		-- SharedLifeboat & seated players ride natively on WeldConstraint (0 jitter at 60+ FPS!)
		if _ponrTimer <= 0 then
			-- LAUNCH SHARED LIFEBOAT (Detach ship weld & drive silky 60 Hz Heartbeat trajectory!)
			if _chestCarrier and not _boarded[_chestCarrier] then
				dropChestFromCarrier(_chestCarrier, Vector3.zero, true)
			end
			_state = "LAUNCHING"
			_launchElapsed = 0
			_launchStartCF = if (_lifeboat and _lifeboat.PrimaryPart) then _lifeboat.PrimaryPart.CFrame else (root.CFrame * LIFEBOAT_LOCAL_CF)
			_launchSide = 1
			if _lifeboatDockWeld then
				_lifeboatDockWeld:Destroy()
				_lifeboatDockWeld = nil
			end
			local hasSurvivors = countBoarded() > 0
			_pendingWinOutcome = false
			_launchTargetDuration = if hasSurvivors then 8.2 else 7.0
			local lbRoot = if _lifeboat then (_lifeboat.PrimaryPart or _lifeboat:FindFirstChildWhichIsA("BasePart")) else nil
			if lbRoot then
				lbRoot.Anchored = true
				local rawAway = root.CFrame.RightVector * _launchSide
				local flatAway = Vector3.new(rawAway.X, 0, rawAway.Z)
				local awayDir = if flatAway.Magnitude > 1e-3 then flatAway.Unit else Vector3.new(_launchSide, 0, 0)
				local startPos = _launchStartCF.Position
				if _lifeboatHeartbeat then _lifeboatHeartbeat:Disconnect() end
				_lifeboatHeartbeat = RunService.Heartbeat:Connect(function(hdt: number)
					if _state ~= "LAUNCHING" or not lbRoot.Parent then
						if _lifeboatHeartbeat then _lifeboatHeartbeat:Disconnect(); _lifeboatHeartbeat = nil end
						return
					end
					_launchElapsed += hdt
					local dropT = math.clamp(_launchElapsed / 0.72, 0, 1)
					local rowT = math.clamp((_launchElapsed - 0.65) / (_launchTargetDuration - 0.65), 0, 1)
					local curY = startPos.Y * (1 - dropT ^ 2) + (ShipConfig.OceanY + 0.55) * (dropT ^ 2) + math.sin(_launchElapsed * 3.4) * 0.25 * dropT
					local curPos = Vector3.new(startPos.X, curY, startPos.Z) + awayDir * (rowT * 96)
					local rollBob = math.sin(_launchElapsed * 2.8) * math.rad(3.0) * dropT
					lbRoot.CFrame = CFrame.lookAt(curPos, curPos + awayDir) * CFrame.Angles(0, 0, rollBob)
				end)
			end
			if _lifeboatPrompt then
				_lifeboatPrompt.ActionText = "CLIMB ABOARD (SWIM RESCUE!)"
				_lifeboatPrompt.MaxActivationDistance = 20
			end
			if _evacRemote then
				_evacRemote:FireAllClients({
					Action = "LifeboatLaunch",
					HasSurvivors = hasSurvivors,
					Lifeboat = _lifeboat,
					Duration = _launchTargetDuration,
				})
			end
		end

	elseif _state == "LAUNCHING" and root then
		if _pendingWinOutcome then
			_launchElapsed += dt
			if _launchElapsed >= _launchTargetDuration then
				settleRound("HARBOR_ARRIVAL")
			end
		else
			-- Fallback timer progression if lifeboat heartbeat was disconnected/nil
			if not _lifeboatHeartbeat then
				_launchElapsed += dt
			end
			-- Ship continues dramatic plunge (capped <= 55 studs) while 60 Hz Heartbeat glides lifeboat away smoothly
			local nextDepth = math.min(55, 20.0 + _launchElapsed * 3.6)
			local nextRoll = math.min(44, 28.0 + _launchElapsed * 2.2)
			local prevDepth = tonumber(workspace:GetAttribute("VS07_SinkDepthStuds"))
			if prevDepth == nil or math.abs(prevDepth - nextDepth) > 0.05 then
				workspace:SetAttribute("VS07_SinkDepthStuds", nextDepth)
			end
			local prevRoll = tonumber(workspace:GetAttribute("VS07_SinkRollDeg"))
			if prevRoll == nil or math.abs(prevRoll - nextRoll) > 0.05 then
				workspace:SetAttribute("VS07_SinkRollDeg", nextRoll)
			end
			if _launchElapsed >= _launchTargetDuration then
				if _lifeboatHeartbeat then _lifeboatHeartbeat:Disconnect(); _lifeboatHeartbeat = nil end
				if _lifeboatPrompt then _lifeboatPrompt.Enabled = false end
				local outcome: "PARTIAL_SAVE" | "SHIP_LOST" = if countBoarded() > 0 then "PARTIAL_SAVE" else "SHIP_LOST"
				settleRound(outcome)
			end
		end

	elseif _state == "SETTLED" then
		-- Keep unboarded players buoyant at ocean surface while reading the Newspaper so they never fall to -500 void!
		for _, p in ipairs(Players:GetPlayers()) do
			if not _boarded[p] then
				local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp and hrp.Position.Y < (ShipConfig.OceanY - 1.5) then
					hrp.Anchored = true
					hrp.CFrame = CFrame.new(hrp.Position.X, ShipConfig.OceanY + 1.2, hrp.Position.Z)
					hrp.AssemblyLinearVelocity = Vector3.zero
				end
			end
		end
		-- Co-op 12s auto-start countdown (broadcast only when integer second changes)
		if _autoRestartAt > 0 then
			local secLeft = math.max(0, math.ceil(_autoRestartAt - os.clock()))
			if secLeft ~= _lastBroadcastCountdown then
				_lastBroadcastCountdown = secLeft
				broadcastReadyState()
			end
			if os.clock() >= _autoRestartAt then
				_autoRestartAt = 0
				_lastBroadcastCountdown = -1
				task.defer(function()
					VoyageStateMachine.RoundResetRequested:Fire()
				end)
			end
		end
	end
end

return LifeboatPONRService
