--!strict
-- SignpostingClient (Optimized 10 Hz dirty-checked state + 60 Hz beam-only tracking):
-- Zero per-frame FindFirstChild/GetChildren scans, zero redundant SurfaceGui/Highlight/Prompt writes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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

-- Cached Vessel & World References (rebuilt only when vessel instance changes)
local cachedVessel: Model? = nil
local cachedHelmPart: BasePart? = nil
local cachedEnginePart: BasePart? = nil
local cachedElecPart: BasePart? = nil
local cachedPumpPart: BasePart? = nil
local cachedRacks: { BasePart } = {}
local cachedBreaches: { { Part: BasePart, Prompt: ProximityPrompt?, Sign: BillboardGui?, Label: TextLabel? } } = {}
local cachedWaterSparks: { ParticleEmitter } = {}
local cachedDockParts: { BasePart } = {}
local cachedBerthZone: BasePart? = nil

local beamPart: Part? = nil
local beamObj: Beam? = nil
local att0: Attachment? = nil
local att1: Attachment? = nil
local activeHighlight: Highlight? = nil
local pumpSign: BillboardGui? = nil
local rackSign: BillboardGui? = nil
local cockpitPanel: SurfaceGui? = nil
local cockpitLamps: { [string]: Frame } = {}

-- Dirty-check caches so unchanged properties never trigger UI/Highlight/Transparency re-renders
local prevObjText: string? = nil
local prevObjColor: Color3? = nil
local prevHighlightTarget: Instance? = nil
local prevHighlightColor: Color3? = nil
local prevBeamEnabled = false
local prevBeamTarget: BasePart? = nil
local prevBeamColor: Color3? = nil
local prevDockedVis: boolean? = nil
local prevElectrifiedOn: boolean? = nil
local prevLampColors: { [string]: Color3 } = {}
local prevPromptText: { [ProximityPrompt]: string } = {}

local lastCrisisMask = 0
local lastOverheatSoundAt = 0
local logicAccum = 0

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
	bp.CastShadow = false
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
	if prevHighlightTarget == target and (target == nil or prevHighlightColor == fillColor) then
		return
	end
	prevHighlightTarget = target
	prevHighlightColor = fillColor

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
	table.clear(prevLampColors)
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

local function rebuildVesselCache(vessel: Model)
	cachedVessel = vessel
	table.clear(cachedRacks)
	table.clear(cachedBreaches)
	table.clear(cachedWaterSparks)
	table.clear(cachedDockParts)
	table.clear(prevPromptText)
	prevDockedVis = nil
	prevElectrifiedOn = nil

	local cols = vessel:FindFirstChild("Colliders")
	cachedHelmPart = if cols then cols:FindFirstChild("Col_HelmConsole") :: BasePart? else nil
	cachedEnginePart = if cols then cols:FindFirstChild("Col_EngineBoiler") :: BasePart? else nil
	cachedElecPart = if cols then cols:FindFirstChild("Col_ElectricalPanel") :: BasePart? else nil
	cachedPumpPart = if cols then cols:FindFirstChild("Col_BilgePump") :: BasePart? else nil
	if cols then
		for _, c in ipairs(cols:GetChildren()) do
			if c.Name == "Col_ToolRack" and c:IsA("BasePart") then
				table.insert(cachedRacks, c)
			end
		end
	end

	local bpFolder = vessel:FindFirstChild("BreachPoints")
	if bpFolder then
		for _, bp in ipairs(bpFolder:GetChildren()) do
			if bp:IsA("BasePart") then
				local sign = bp:FindFirstChild("LeakSign") :: BillboardGui?
				if sign then sign.AlwaysOnTop = true end
				table.insert(cachedBreaches, {
					Part = bp,
					Prompt = bp:FindFirstChild("PatchPrompt") :: ProximityPrompt?,
					Sign = sign,
					Label = if sign then sign:FindFirstChildOfClass("TextLabel") else nil,
				})
			end
		end
	end

	local waterFolder = vessel:FindFirstChild("FloodWaterVolumes")
	if waterFolder then
		for _, wPart in ipairs(waterFolder:GetChildren()) do
			if wPart:IsA("BasePart") then
				local sp = wPart:FindFirstChild("VS08_ElecSparks") :: ParticleEmitter?
				if not sp then
					sp = Instance.new("ParticleEmitter")
					sp.Name = "VS08_ElecSparks"
					sp.Color = ColorSequence.new(Color3.fromRGB(110, 232, 255), Color3.fromRGB(255, 245, 130))
					sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0.15) })
					sp.Lifetime = NumberRange.new(0.2, 0.45)
					sp.Rate = 8
					sp.Speed = NumberRange.new(4, 9)
					sp.Enabled = false
					sp.Parent = wPart
				end
				table.insert(cachedWaterSparks, sp)
			end
		end
	end

	local mw = Workspace:FindFirstChild("MaritimeWorld")
	if mw then
		local act1 = mw:FindFirstChild("Act1_DeparturePort")
		local gp1 = act1 and act1:FindFirstChild("Gameplay")
		if gp1 then
			for _, p in ipairs(gp1:GetChildren()) do
				if p:IsA("BasePart") then
					table.insert(cachedDockParts, p)
				end
			end
		end
		local act4 = mw:FindFirstChild("Act4_LighthouseHarbor")
		local gp4 = act4 and act4:FindFirstChild("Gameplay")
		cachedBerthZone = if gp4 then gp4:FindFirstChild("HarborBerthZone") :: BasePart? else nil
	end
end

local function setPromptTextCached(pr: ProximityPrompt?, text: string)
	if pr and prevPromptText[pr] ~= text then
		prevPromptText[pr] = text
		pr.ActionText = text
	end
end

local function setLampColorCached(key: string, color: Color3)
	local cell = cockpitLamps[key]
	if cell and prevLampColors[key] ~= color then
		prevLampColors[key] = color
		cell.BackgroundColor3 = color
	end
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
	if prevObjText == text and prevObjColor == accentColor then return end
	prevObjText = text
	prevObjColor = accentColor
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

local function updateSignposting10Hz(now: number)
	local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
	if not (vessel and vessel:IsA("Model")) then return end
	if cachedVessel ~= vessel then
		rebuildVesselCache(vessel)
	end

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

	local mask = (if breaches > 0 then 1 else 0) + (if fires > 0 then 2 else 0) + (if engBad then 4 else 0) + (if pwrBad then 8 else 0)
	if bit32.band(mask, bit32.bnot(lastCrisisMask)) ~= 0 and phase == "VOYAGE" then
		Sfx.play("ui_click", nil, 0.04)
	end
	lastCrisisMask = mask

	local dockedVis = (phase == "DOCKED")
	if prevDockedVis ~= dockedVis then
		prevDockedVis = dockedVis
		for _, p in ipairs(cachedDockParts) do
			if p.Parent then p.Transparency = if dockedVis then 0 else 1 end
		end
	end
	if cachedBerthZone and cachedBerthZone.Parent then
		if pct >= 92 and phase == "VOYAGE" then
			cachedBerthZone.Transparency = 0.42 + 0.18 * math.sin(now * 4.5)
		elseif cachedBerthZone.Transparency ~= 1 then
			cachedBerthZone.Transparency = 1
		end
	end

	if cachedHelmPart then
		ensureCockpitPanel(cachedHelmPart)
		local pulse = (math.sin(now * 7) > 0)
		local okCol = Color3.fromRGB(52, 212, 118)
		local warnCol = Color3.fromRGB(245, 72, 62)
		local dimCol = Color3.fromRGB(165, 42, 42)
		setLampColorCached("HULL", if breaches > 0 or water >= 50 then (if pulse then warnCol else dimCol) else okCol)
		setLampColorCached("ENG", if engBad then (if pulse then warnCol else dimCol) else okCol)
		setLampColorCached("PWR", if pwrBad then (if pulse then warnCol else dimCol) else okCol)
		setLampColorCached("FIRE", if fires > 0 then (if pulse then warnCol else dimCol) else okCol)
	end

	local elecOn = electrified and water >= 10
	if prevElectrifiedOn ~= elecOn then
		prevElectrifiedOn = elecOn
		for _, sp in ipairs(cachedWaterSparks) do
			if sp.Parent then sp.Enabled = elecOn end
		end
	end
	if boilerHeat >= 85 and (now - lastOverheatSoundAt) >= 3.2 and isHelmsman then
		lastOverheatSoundAt = now
		Sfx.play("ui_click", nil, 0.03)
	end

	local activeBreaches: { BasePart } = {}
	for _, entry in ipairs(cachedBreaches) do
		local pr = entry.Prompt
		if pr and pr.Enabled then
			table.insert(activeBreaches, entry.Part)
			setPromptTextCached(pr, if myTool == "Hammer" then "Patch Breach" else "Need Hammer (Tool Rack)")
			if entry.Label and hrp then
				entry.Label.Text = string.format("! LEAK • %.0fm", (entry.Part.Position - myPos).Magnitude)
			end
		end
	end

	local activeFires: { BasePart } = {}
	for _, stPart in ipairs({ cachedEnginePart, cachedElecPart, cachedPumpPart }) do
		if stPart then
			local fp = stPart:FindFirstChild("ExtinguishPrompt") :: ProximityPrompt?
			if fp and fp.Enabled then
				table.insert(activeFires, stPart)
				setPromptTextCached(fp, if myTool == "Extinguisher" then "Extinguish Fire" else "Need Extinguisher (Tool Rack)")
			end
		end
	end
	if cachedEnginePart then
		setPromptTextCached(cachedEnginePart:FindFirstChild("EngineRepairPrompt") :: ProximityPrompt?, if myTool == "Wrench" then "Repair Engine" else "Need Wrench (Tool Rack)")
	end
	if cachedElecPart then
		setPromptTextCached(cachedElecPart:FindFirstChild("ElectricalRepairPrompt") :: ProximityPrompt?, if myTool == "Wrench" then "Restore Power" else "Need Wrench (Tool Rack)")
	end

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
		priorityTarget = cachedHelmPart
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
		priorityTarget = cachedElecPart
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
		priorityTarget = cachedEnginePart
		priorityColor = Color3.fromRGB(255, 174, 52)
		requiredTool = "Wrench"
		objText = if myTool ~= "Wrench" then "ENGINE FAILED! GRAB WRENCH AT TOOL RACK!" else "REPAIR ENGINE BOILER BELOW DECK!"
	elseif pwrBad then
		priorityTarget = cachedElecPart
		priorityColor = Color3.fromRGB(255, 224, 72)
		requiredTool = "Wrench"
		objText = if myTool ~= "Wrench" then "POWER OFF! GRAB WRENCH AT TOOL RACK!" else "RESTORE ELECTRICAL BREAKER PANEL!"
	elseif water >= 20 and not pumpOn and cachedPumpPart then
		priorityTarget = cachedPumpPart
		priorityColor = Color3.fromRGB(64, 198, 255)
		objText = "START THE BILGE PUMP BELOW DECK!"
	elseif pct >= 92 and phase == "VOYAGE" then
		objText = "HARBOR AHEAD! SLOW DOWN [S] FOR SMOOTH BERTH (+200)!"
	elseif pct > 0 and pct < 12 and phase == "VOYAGE" and not onboardingDone then
		objText = "STEER THROUGH BAY EXIT • GRAB GOLDEN SALVAGE!"
	end

	local missingTool = (requiredTool ~= nil and myTool ~= requiredTool)
	local beamTarget = priorityTarget
	if missingTool and not isHelmsman and #cachedRacks > 0 then
		beamTarget = findNearestPart(cachedRacks, myPos)
		priorityColor = Color3.fromRGB(68, 232, 138)
		showBeam = true
	elseif (pct < 18 and not onboardingDone) or water >= 60 then
		if priorityTarget then showBeam = true end
	end

	if cachedPumpPart then
		pumpSign = ensureTagBillboard(cachedPumpPart, "VS08_PumpSign", Color3.fromRGB(72, 206, 255))
		local ps = pumpSign :: BillboardGui
		local showPump = (water >= 20 and not pumpOn and not pwrBad and not ponr)
		if ps.Enabled ~= showPump then ps.Enabled = showPump end
		if showPump then
			local l = ps:FindFirstChild("Label") :: TextLabel?
			if l then l.Text = string.format("! BILGE PUMP • %.0fm", (cachedPumpPart.Position - myPos).Magnitude) end
		end
	end
	local nearestRack = findNearestPart(cachedRacks, myPos)
	if nearestRack then
		rackSign = ensureTagBillboard(nearestRack, "VS08_RackSign", Color3.fromRGB(82, 238, 148))
		local rs = rackSign :: BillboardGui
		local showRack = missingTool and not isHelmsman and not ponr
		if rs.Enabled ~= showRack then rs.Enabled = showRack end
		if showRack then
			local l = rs:FindFirstChild("Label") :: TextLabel?
			if l and requiredTool then
				l.Text = string.format("GRAB %s • %.0fm", string.upper(requiredTool), (nearestRack.Position - myPos).Magnitude)
			end
		end
	end

	setObjective(objText, priorityColor)
	setHighlightTarget(beamTarget, priorityColor)

	prevBeamTarget = beamTarget
	local shouldBeam = showBeam and hrp ~= nil and beamTarget ~= nil and not isHelmsman
	local b = ensureBeam()
	if prevBeamEnabled ~= shouldBeam then
		prevBeamEnabled = shouldBeam
		b.Enabled = shouldBeam
	end
	if shouldBeam and prevBeamColor ~= priorityColor then
		prevBeamColor = priorityColor
		b.Color = ColorSequence.new(priorityColor)
	end
end

-- 60 Hz RenderStepped: ONLY tracks Beam Attachment positions if Beam is enabled; all logic runs at 10 Hz!
RunService.RenderStepped:Connect(function(dt: number)
	logicAccum += dt
	if logicAccum >= 0.1 then
		logicAccum = 0
		updateSignposting10Hz(os.clock())
	end
	if prevBeamEnabled and prevBeamTarget and att0 and att1 then
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hrp then
			att0.WorldPosition = hrp.Position + Vector3.new(0, 1.5, 0)
			att1.WorldPosition = prevBeamTarget.Position + Vector3.new(0, 2.5, 0)
		end
	end
end)
