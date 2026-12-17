--!strict
-- SignpostingClient (Tahap 2): Centralized Reactive Signposting, Adaptive Smart Redirect Beam,
-- Diegetic Bridge Status Panel (SurfaceGui), Dynamic ProximityPrompt Tool-Hints,
-- Electrified Bilge Sparks, Boiler Overheat Cues, Dock Mooring/Berth Visuals & ObjectivePill.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared:WaitForChild("Sfx"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local stateRemote = remotes:WaitForChild("VS01_ShipStateChanged") :: RemoteEvent

local routeHud = playerGui:WaitForChild("VS02_RouteHUD", 15) :: ScreenGui
local objPill = routeHud:FindFirstChild("ObjectivePill") :: Frame?
local objAccent = if objPill then objPill:FindFirstChild("AccentBar") :: Frame? else nil
local objLbl = if objPill then objPill:FindFirstChild("ObjectiveText") :: TextLabel? else nil

local latestSnap: any = {
	Phase = "DOCKED",
	ProgressPct = 0,
	WaterLevel = 0,
	ActiveBreaches = 0,
	PumpActive = false,
	EngineFailed = false,
	ElectricalFailed = false,
	ActiveFires = 0,
}

stateRemote.OnClientEvent:Connect(function(snap)
	if type(snap) == "table" then
		latestSnap = snap
	end
end)

-- Reusable Smart Priority Beam + Highlight
local beamPart: Part? = nil
local beamObj: Beam? = nil
local att0: Attachment? = nil
local att1: Attachment? = nil
local activeHighlight: Highlight? = nil
local pumpSign: BillboardGui? = nil
local rackSign: BillboardGui? = nil
local cockpitPanel: SurfaceGui? = nil
local cockpitLamps: { [string]: Frame } = {}

local lastCrisisMask = 0
local lastOverheatSoundAt = 0

local function ensureBeam(): (Beam, Attachment, Attachment)
	if beamObj and beamObj.Parent and att0 and att0.Parent and att1 and att1.Parent then
		return beamObj, att0, att1
	end
	local bp = Instance.new("Part")
	bp.Name = "VS08_SignpostBeamAnchor"
	bp.Size = Vector3.new(0.2, 0.2, 0.2)
	bp.Transparency = 1
	bp.Anchored = true
	bp.CanCollide = false
	bp.CanTouch = false
	bp.CanQuery = false
	bp.Parent = Workspace
	beamPart = bp

	local a0 = Instance.new("Attachment"); a0.Parent = bp; att0 = a0
	local a1 = Instance.new("Attachment"); a1.Parent = bp; att1 = a1

	local b = Instance.new("Beam")
	b.Name = "VS08_SmartBeam"
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Width0 = 0.55
	b.Width1 = 0.95
	b.FaceCamera = true
	b.LightEmission = 0.8
	b.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.5, 0.08),
		NumberSequenceKeypoint.new(1, 0.25),
	})
	b.Enabled = false
	b.Parent = bp
	beamObj = b
	return b, a0, a1
end

local function setHighlightTarget(target: Instance?, fillColor: Color3)
	if not activeHighlight or not activeHighlight.Parent then
		local hl = Instance.new("Highlight")
		hl.Name = "VS08_SignpostHighlight"
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.FillTransparency = 0.72
		hl.OutlineTransparency = 0.12
		hl.Parent = Workspace
		activeHighlight = hl
	end
	local hl = activeHighlight :: Highlight
	if target then
		hl.Adornee = target
		hl.FillColor = fillColor
		hl.OutlineColor = fillColor
		hl.Enabled = true
	else
		hl.Enabled = false
		hl.Adornee = nil
	end
end

local function ensureTagBillboard(part: BasePart, name: string, color: Color3): BillboardGui
	local existing = part:FindFirstChild(name)
	if existing and existing:IsA("BillboardGui") then
		return existing
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = name
	bb.Size = UDim2.fromOffset(145, 32)
	bb.StudsOffset = Vector3.new(0, 6.2, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 240
	bb.Enabled = false
	bb.Parent = part
	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextScaled = true
	lbl.TextColor3 = color
	lbl.TextStrokeTransparency = 0.15
	lbl.Text = ""
	lbl.Parent = bb
	return bb
end

local function ensureCockpitPanel(helmPart: BasePart)
	if cockpitPanel and cockpitPanel.Parent == helmPart then
		return
	end
	local old = helmPart:FindFirstChild("VS08_CockpitStatusPanel")
	if old then old:Destroy() end

	local sg = Instance.new("SurfaceGui")
	sg.Name = "VS08_CockpitStatusPanel"
	sg.Face = Enum.NormalId.Back
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 36
	sg.LightInfluence = 0.2
	sg.Parent = helmPart

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
	bg.BorderSizePixel = 0
	bg.Parent = sg

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0.04, 0)
	layout.Parent = bg

	table.clear(cockpitLamps)
	for _, key in ipairs({ "HULL", "ENG", "PWR", "FIRE" }) do
		local cell = Instance.new("Frame")
		cell.Name = key
		cell.Size = UDim2.fromScale(0.21, 0.72)
		cell.BackgroundColor3 = Color3.fromRGB(52, 212, 118)
		cell.BorderSizePixel = 0
		cell.Parent = bg
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0.25, 0); c.Parent = cell
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextScaled = true
		lbl.TextColor3 = Color3.fromRGB(12, 16, 24)
		lbl.Text = key
		lbl.Parent = cell
		cockpitLamps[key] = cell
	end
	cockpitPanel = sg
end

local function findNearestPart(parts: { BasePart }, fromPos: Vector3): BasePart?
	local best: BasePart? = nil
	local bestD = math.huge
	for _, p in ipairs(parts) do
		local d = (p.Position - fromPos).Magnitude
		if d < bestD then
			bestD = d
			best = p
		end
	end
	return best
end

local function setObjective(text: string?, accentColor: Color3?)
	if not (objPill and objLbl) then return end
	if text and text ~= "" then
		objPill.Visible = true
		objLbl.Text = text
		if objAccent and accentColor then
			objAccent.BackgroundColor3 = accentColor
		end
	else
		objPill.Visible = false
	end
end

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
	if not (vessel and vessel:IsA("Model")) then return end
	local cols = vessel:FindFirstChild("Colliders")
	if not cols then return end

	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local myPos = if hrp then hrp.Position else Vector3.zero
	local myTool = tostring(localPlayer:GetAttribute("VS05_ActiveTool") or "")
	local isHelmsman = localPlayer:GetAttribute("VS02_IsHelmsman") == true

	local phase = tostring(Workspace:GetAttribute("VS08_VoyagePhase") or latestSnap.Phase or "DOCKED")
	local ponr = Workspace:GetAttribute("VS07_PONRActive") == true
	local electrified = Workspace:GetAttribute("VS05_ElectrifiedWater") == true
	local boilerHeat = tonumber(Workspace:GetAttribute("VS08_BoilerHeat")) or 0
	local onboardingDone = Workspace:GetAttribute("VS08_OnboardingPatchDone") == true

	local water = tonumber(latestSnap.WaterLevel) or 0
	local breaches = tonumber(latestSnap.ActiveBreaches) or 0
	local fires = tonumber(latestSnap.ActiveFires) or 0
	local engBad = latestSnap.EngineFailed == true
	local pwrBad = latestSnap.ElectricalFailed == true
	local pumpOn = latestSnap.PumpActive == true
	local pct = tonumber(latestSnap.ProgressPct) or 0

	-- 1. Tiered Non-Fatiguing Audio Chime (fires ONCE when a new crisis starts)
	local mask = (if breaches > 0 then 1 else 0) + (if fires > 0 then 2 else 0) + (if engBad then 4 else 0) + (if pwrBad then 8 else 0)
	if bit32.band(mask, bit32.bnot(lastCrisisMask)) ~= 0 and phase == "VOYAGE" then
		Sfx.play("ui_click", nil, 0.04)
	end
	lastCrisisMask = mask

	-- 2. Dock Mooring Lines & Gangplank visibility (only while DOCKED) + Act 4 Berth Zone (visible >= 92%)
	local mw = Workspace:FindFirstChild("MaritimeWorld")
	if mw then
		local act1 = mw:FindFirstChild("Act1_DeparturePort")
		local gp1 = act1 and act1:FindFirstChild("Gameplay")
		if gp1 then
			local dockedVis = (phase == "DOCKED")
			for _, p in ipairs(gp1:GetChildren()) do
				if p:IsA("BasePart") then
					p.Transparency = if dockedVis then 0 else 1
				end
			end
		end
		local act4 = mw:FindFirstChild("Act4_LighthouseHarbor")
		local gp4 = act4 and act4:FindFirstChild("Gameplay")
		local bz = gp4 and gp4:FindFirstChild("HarborBerthZone")
		if bz and bz:IsA("BasePart") then
			if pct >= 92 and phase == "VOYAGE" then
				bz.Transparency = 0.42 + 0.18 * math.sin(now * 4.5)
			else
				bz.Transparency = 1
			end
		end
	end

	-- 3. Diegetic Cockpit Status Panel on Helm Console
	local helmPart = cols:FindFirstChild("Col_HelmConsole") :: BasePart?
	if helmPart then
		ensureCockpitPanel(helmPart)
		local pulse = (math.sin(now * 7) > 0)
		local okCol = Color3.fromRGB(52, 212, 118)
		local warnCol = Color3.fromRGB(245, 72, 62)
		local dimCol = Color3.fromRGB(165, 42, 42)
		if cockpitLamps.HULL then
			cockpitLamps.HULL.BackgroundColor3 = if breaches > 0 or water >= 50 then (if pulse then warnCol else dimCol) else okCol
		end
		if cockpitLamps.ENG then
			cockpitLamps.ENG.BackgroundColor3 = if engBad then (if pulse then warnCol else dimCol) else okCol
		end
		if cockpitLamps.PWR then
			cockpitLamps.PWR.BackgroundColor3 = if pwrBad then (if pulse then warnCol else dimCol) else okCol
		end
		if cockpitLamps.FIRE then
			cockpitLamps.FIRE.BackgroundColor3 = if fires > 0 then (if pulse then warnCol else dimCol) else okCol
		end
	end

	-- 4. Electrified Bilge Water Spark Emitter + Boiler Overheat Smoke Cue
	local waterFolder = vessel:FindFirstChild("FloodWaterVolumes")
	if waterFolder then
		for _, wPart in ipairs(waterFolder:GetChildren()) do
			if wPart:IsA("BasePart") then
				local sp = wPart:FindFirstChild("VS08_ElecSparks") :: ParticleEmitter?
				if electrified and not sp then
					sp = Instance.new("ParticleEmitter")
					sp.Name = "VS08_ElecSparks"
					sp.Color = ColorSequence.new(Color3.fromRGB(110, 232, 255), Color3.fromRGB(255, 245, 130))
					sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0.15) })
					sp.Lifetime = NumberRange.new(0.2, 0.45)
					sp.Rate = 10
					sp.Speed = NumberRange.new(4, 9)
					sp.Parent = wPart
				end
				if sp then
					sp.Enabled = electrified and water >= 10
				end
			end
		end
	end
	if boilerHeat >= 85 and (now - lastOverheatSoundAt) >= 3.2 and isHelmsman then
		lastOverheatSoundAt = now
		Sfx.play("ui_click", nil, 0.03)
	end

	-- 5. Collect active station targets & update AlwaysOnTop distance labels + dynamic prompt tool hints
	local activeBreaches: { BasePart } = {}
	local bpFolder = vessel:FindFirstChild("BreachPoints")
	if bpFolder then
		for _, bp in ipairs(bpFolder:GetChildren()) do
			if bp:IsA("BasePart") then
				local pr = bp:FindFirstChild("PatchPrompt") :: ProximityPrompt?
				local sign = bp:FindFirstChild("LeakSign") :: BillboardGui?
				if pr and pr.Enabled then
					table.insert(activeBreaches, bp)
					pr.ActionText = if myTool == "Hammer" then "Patch Breach" else "Need Hammer (Tool Rack)"
					if sign then
						sign.AlwaysOnTop = true
						local lbl = sign:FindFirstChildOfClass("TextLabel")
						if lbl and hrp then
							lbl.Text = string.format("! LEAK • %.0fm", (bp.Position - myPos).Magnitude)
						end
					end
				end
			end
		end
	end

	local enginePart = cols:FindFirstChild("Col_EngineBoiler") :: BasePart?
	local elecPart = cols:FindFirstChild("Col_ElectricalPanel") :: BasePart?
	local pumpPart = cols:FindFirstChild("Col_BilgePump") :: BasePart?

	local activeFires: { BasePart } = {}
	for _, stPart in ipairs({ enginePart, elecPart, pumpPart }) do
		if stPart then
			local fp = stPart:FindFirstChild("ExtinguishPrompt") :: ProximityPrompt?
			if fp and fp.Enabled then
				table.insert(activeFires, stPart)
				fp.ActionText = if myTool == "Extinguisher" then "Extinguish Fire" else "Need Extinguisher (Tool Rack)"
			end
		end
	end
	if enginePart then
		local ep = enginePart:FindFirstChild("EngineRepairPrompt") :: ProximityPrompt?
		if ep and ep.Enabled then
			ep.ActionText = if myTool == "Wrench" then "Repair Engine" else "Need Wrench (Tool Rack)"
		end
	end
	if elecPart then
		local elp = elecPart:FindFirstChild("ElectricalRepairPrompt") :: ProximityPrompt?
		if elp and elp.Enabled then
			elp.ActionText = if myTool == "Wrench" then "Restore Power" else "Need Wrench (Tool Rack)"
		end
	end

	local racks: { BasePart } = {}
	for _, c in ipairs(cols:GetChildren()) do
		if c.Name == "Col_ToolRack" and c:IsA("BasePart") then
			table.insert(racks, c)
		end
	end

	-- 6. Priority Target Resolution & Adaptive Smart Redirect Beam
	local priorityTarget: BasePart? = nil
	local priorityColor = Color3.fromRGB(255, 206, 62)
	local requiredTool: string? = nil
	local showBeam = false
	local objText: string? = nil

	if ponr then
		local lb = Workspace:FindFirstChild("VS07_SharedLifeboat") :: Model?
		priorityTarget = if lb then (lb.PrimaryPart or lb:FindFirstChildWhichIsA("BasePart")) else nil
		priorityColor = Color3.fromRGB(255, 68, 68)
		showBeam = true
		objText = "ABANDON SHIP! BOARD THE STERN LIFEBOAT!"
	elseif phase == "DOCKED" then
		priorityTarget = helmPart
		priorityColor = Color3.fromRGB(255, 214, 72)
		showBeam = not isHelmsman
		objText = if isHelmsman
			then "PUSH THROTTLE UP [W] TO CAST OFF!"
			else "BOARD THE BRIDGE [E] & PUSH THROTTLE TO CAST OFF!"
	elseif fires > 0 then
		priorityTarget = findNearestPart(activeFires, myPos)
		priorityColor = Color3.fromRGB(255, 112, 48)
		requiredTool = "Extinguisher"
		objText = if myTool ~= "Extinguisher" then "GRAB EXTINGUISHER AT TOOL RACK!" else "EXTINGUISH FIRE BELOW DECK!"
	elseif electrified or (pwrBad and water >= 35) then
		priorityTarget = elecPart
		priorityColor = Color3.fromRGB(72, 204, 255)
		requiredTool = "Wrench"
		showBeam = true
		objText = if myTool ~= "Wrench"
			then "WATER ELECTRIFIED! GRAB WRENCH AT TOOL RACK!"
			else "WATER ELECTRIFIED! RESTORE BREAKER PANEL!"
	elseif breaches > 0 then
		priorityTarget = findNearestPart(activeBreaches, myPos)
		priorityColor = Color3.fromRGB(255, 96, 72)
		requiredTool = "Hammer"
		if isHelmsman and (pct < 18 and not onboardingDone) then
			objText = "LEAK BELOW DECK! PRESS [F] AUTO TRIM!"
		elseif myTool ~= "Hammer" then
			objText = "GRAB HAMMER AT TOOL RACK TO PATCH LEAK!"
		else
			objText = "GO DOWN STAIRS & PATCH THE HULL LEAK!"
		end
	elseif engBad then
		priorityTarget = enginePart
		priorityColor = Color3.fromRGB(255, 174, 52)
		requiredTool = "Wrench"
		objText = if myTool ~= "Wrench" then "ENGINE FAILED! GRAB WRENCH AT TOOL RACK!" else "REPAIR ENGINE BOILER BELOW DECK!"
	elseif pwrBad then
		priorityTarget = elecPart
		priorityColor = Color3.fromRGB(255, 224, 72)
		requiredTool = "Wrench"
		objText = if myTool ~= "Wrench" then "POWER OFF! GRAB WRENCH AT TOOL RACK!" else "RESTORE ELECTRICAL BREAKER PANEL!"
	elseif water >= 20 and not pumpOn and pumpPart then
		priorityTarget = pumpPart
		priorityColor = Color3.fromRGB(64, 198, 255)
		objText = "START THE BILGE PUMP BELOW DECK!"
	elseif pct >= 92 and phase == "VOYAGE" then
		objText = "HARBOR AHEAD! SLOW DOWN [S] FOR SMOOTH BERTH (+200)!"
	elseif pct > 0 and pct < 12 and phase == "VOYAGE" and not onboardingDone then
		objText = "STEER THROUGH BAY EXIT • GRAB GOLDEN SALVAGE!"
	end

	-- Smart Redirect: if crisis needs a tool we aren't holding, redirect Beam + Highlight to nearest Tool Rack!
	local missingTool = (requiredTool ~= nil and myTool ~= requiredTool)
	local beamTarget = priorityTarget
	if missingTool and not isHelmsman and #racks > 0 then
		beamTarget = findNearestPart(racks, myPos)
		priorityColor = Color3.fromRGB(68, 232, 138)
		showBeam = true
	elseif (pct < 18 and not onboardingDone) or water >= 60 then
		if priorityTarget then showBeam = true end
	end

	-- Update Pump & ToolRack AlwaysOnTop Billboards
	if pumpPart then
		pumpSign = ensureTagBillboard(pumpPart, "VS08_PumpSign", Color3.fromRGB(72, 206, 255))
		local ps = pumpSign :: BillboardGui
		local showPump = (water >= 20 and not pumpOn and not pwrBad and not ponr)
		ps.Enabled = showPump
		if showPump then
			local l = ps:FindFirstChild("Label") :: TextLabel?
			if l then l.Text = string.format("! BILGE PUMP • %.0fm", (pumpPart.Position - myPos).Magnitude) end
		end
	end
	local nearestRack = findNearestPart(racks, myPos)
	if nearestRack then
		rackSign = ensureTagBillboard(nearestRack, "VS08_RackSign", Color3.fromRGB(82, 238, 148))
		local rs = rackSign :: BillboardGui
		rs.Enabled = missingTool and not isHelmsman and not ponr
		if rs.Enabled then
			local l = rs:FindFirstChild("Label") :: TextLabel?
			if l and requiredTool then
				l.Text = string.format("GRAB %s • %.0fm", string.upper(requiredTool), (nearestRack.Position - myPos).Magnitude)
			end
		end
	end

	-- Apply ObjectivePill, Highlight & Smart Beam
	setObjective(objText, priorityColor)
	setHighlightTarget(if beamTarget then beamTarget else nil, priorityColor)

	local b, a0, a1 = ensureBeam()
	if showBeam and hrp and beamTarget and not isHelmsman then
		a0.WorldPosition = hrp.Position + Vector3.new(0, 1.5, 0)
		a1.WorldPosition = beamTarget.Position + Vector3.new(0, 2.5, 0)
		b.Color = ColorSequence.new(priorityColor)
		b.Enabled = true
	else
		b.Enabled = false
	end
end)
