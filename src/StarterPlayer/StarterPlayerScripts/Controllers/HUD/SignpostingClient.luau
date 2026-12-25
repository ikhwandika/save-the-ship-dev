--!strict
-- SignpostingClient: Reactive Signposting & Action Cues controller.
-- Features:
-- 1) Persistent AlwaysOnTop Highlights on EVERY active broken/problematic technical object
--    (Engine, Electrical, Bilge Pump, Hull Breaches, Boiler Overheat, Fires) independent of wayfinding.
-- 2) Multi-stage staircase-aware Smart Beam + Wayfinding Highlight (Tool Rack, Helm, Lifeboat, Monsters).
-- 3) Fixed PONR Lifeboat path (Workspace.VS07_ActiveEvac.ActiveSharedLifeboat) + Golden Chest secondary cue.
-- 4) Diegetic Cockpit Status Panel (HULL/ENG/PWR/FIRE/HEAT/PUMP) + Emergency Siren ShipLights + Audio Alarm.
-- 5) Dynamic ProximityPrompts + Blocked Pump explanation billboards + Trove-managed lifecycle cleanup.

local Controller = {}
local _started = false

function Controller.Start()
	if _started then
		return
	end
	_started = true

	local Players = game:GetService("Players")
	local ProximityPromptService = game:GetService("ProximityPromptService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local SoundService = game:GetService("SoundService")
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")

	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local Core = Shared:WaitForChild("Core")
	local CameraInputController = require(Core:WaitForChild("CameraInputController"))
	local Localization = require(Shared:WaitForChild("UI"):WaitForChild("Localization"))
	local Sfx = require(Shared:WaitForChild("Audio"):WaitForChild("Sfx"))
	local SignpostingConfig = require(Shared:WaitForChild("Config"):WaitForChild("SignpostingConfig"))
	local SoundBank = require(Shared:WaitForChild("Audio"):WaitForChild("SoundBank"))
	local Trove = require(Shared:WaitForChild("Core"):WaitForChild("Trove"))
	local UITheme = require(Shared:WaitForChild("UI"):WaitForChild("UITheme"))

	local Colors = SignpostingConfig.Colors
	local Thresholds = SignpostingConfig.Thresholds
	local DeckLevels = SignpostingConfig.DeckLevels
	local StairWaypoints = SignpostingConfig.StairWaypoints
	local HighlightStyle = SignpostingConfig.HighlightStyle

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local cachedWorldTemplates: Instance? = playerGui:FindFirstChild("STS_WorldTemplates") or playerGui:WaitForChild("STS_WorldTemplates", 15)
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local stateRemote = remotes:WaitForChild("VS01_ShipStateChanged") :: RemoteEvent

	local routeHudInst = playerGui:WaitForChild("VS02_RouteHUD", 15)
	local routeHud = if routeHudInst and routeHudInst:IsA("ScreenGui") then routeHudInst else nil
	local objPill = if routeHud then routeHud:FindFirstChild("ObjectivePill") :: Frame? else nil
	local objAccent = if objPill then objPill:FindFirstChild("AccentBar") :: Frame? else nil
	local objLbl = if objPill then objPill:FindFirstChild("ObjectiveText") :: TextLabel? else nil

	local latestSnap: any = {
		RoundId = 0,
		Phase = "DOCKED",
		ProgressPct = 0,
		WaterLevel = 0,
		ActiveBreaches = 0,
		PumpActive = false,
		FloodCritical = false,
		EngineFailed = false,
		ElectricalFailed = false,
		ActiveFires = 0,
	}

	local needsRefresh = true
	local lastRoundId = -1

	stateRemote.OnClientEvent:Connect(function(snap)
		if type(snap) == "table" then
			latestSnap = snap
			needsRefresh = true
		end
	end)

	-- Reactive attribute listeners for instant signposting response
	local function markDirty()
		needsRefresh = true
	end

	localPlayer:GetAttributeChangedSignal("VS05_ActiveTool"):Connect(markDirty)
	localPlayer:GetAttributeChangedSignal("VS02_IsHelmsman"):Connect(markDirty)
	localPlayer:GetAttributeChangedSignal("VS07_InLifeboat"):Connect(markDirty)
	localPlayer:GetAttributeChangedSignal("VS05_RepairLoop"):Connect(markDirty)
	Localization.OnChanged(markDirty)
	for _, attrName in ipairs({
		"VS08_VoyagePhase",
		"VS07_PONRActive",
		"VS05_ElectrifiedWater",
		"VS04_PowerOutage",
		"VS08_BoilerHeat",
		"VS08_OnboardingPatchDone",
		"VS03_PumpBlocked",
		"VS03_PumpBlockReason",
		"STS_ShipInFishingZone",
	}) do
		Workspace:GetAttributeChangedSignal(attrName):Connect(markDirty)
	end

	-- Client-only visual container
	local visualsFolder = Workspace:FindFirstChild("VS08_SignpostVisuals") :: Folder?
	if visualsFolder then
		visualsFolder:Destroy()
	end
	local rootVisuals = Instance.new("Folder")
	rootVisuals.Name = "VS08_SignpostVisuals"
	rootVisuals.Parent = Workspace

	local vesselTrove = Trove.new()

	-- Vessel cache
	local cachedVessel: Model? = nil
	local cachedHullRoot: BasePart? = nil
	local cachedHelmPart: BasePart? = nil
	local cachedEnginePart: BasePart? = nil
	local cachedElecPart: BasePart? = nil
	local cachedPumpPart: BasePart? = nil
	local cachedRacks: { BasePart } = {}
	local cachedBreaches: { { Key: string, Part: BasePart, Prompt: ProximityPrompt?, Sign: BillboardGui?, Label: TextLabel? } } = {}
	local cachedWaterSparks: { ParticleEmitter } = {}
	local cachedDockParts: { BasePart } = {}
	local cachedBerthZone: BasePart? = nil
	local cachedShipLights: { { Light: PointLight, BaseColor: Color3, BaseBrightness: number } } = {}

	-- Visible highlight adornees (solves Roblox invisible Transparency=1 collider highlight issue)
	local adorneeEngine: Instance? = nil
	local adorneePump: Instance? = nil
	local adorneeHelm: Instance? = nil
	local adorneeElec: Instance? = nil
	local rackProxies: { [BasePart]: BasePart } = {}

	-- Reusable visual instances
	local beamPart: Part? = nil
	local beamObj: Beam? = nil
	local att0: Attachment? = nil
	local att1: Attachment? = nil

	local techHighlights: { [string]: Highlight } = {}
	local wayfindHighlight: Highlight? = nil
	local chestHighlight: Highlight? = nil

	local pumpSign: BillboardGui? = nil
	local rackSign: BillboardGui? = nil
	local heatSign: BillboardGui? = nil
	local cockpitPanel: SurfaceGui? = nil
	local cockpitLamps: { [string]: Frame } = {}

	-- Dirty-check caches
	local prevObjText: string? = nil
	local prevObjColor: Color3? = nil
	local prevBeamEnabled = false
	local prevBeamTargetPos: Vector3? = nil
	local prevBeamColor: Color3? = nil
	local prevDockedVis: boolean? = nil
	local prevElectrifiedOn: boolean? = nil
	local prevLampColors: { [string]: Color3 } = {}
	local prevPromptText: { [ProximityPrompt]: string } = {}
	local prevSirenMode = false

	local lastCrisisMask = 0
	local lastAlarmAt = 0
	local lastOverheatSoundAt = 0
	local alarmSound: Sound? = nil
	local logicAccum = 0

	local function playEmergencyAlarm(volumeScale: number?)
		local now = os.clock()
		if (now - lastAlarmAt) < Thresholds.AlarmCooldownSec then
			return
		end
		lastAlarmAt = now

		local entry = SoundBank["brace_siren"]
		if not entry then
			Sfx.play("ui_click", nil, 0.04)
			return
		end

		if not alarmSound or not alarmSound.Parent then
			local sfxGroup = SoundService:FindFirstChild("SFX")
			if not (sfxGroup and sfxGroup:IsA("SoundGroup")) then
				local sg = Instance.new("SoundGroup")
				sg.Name = "SFX"
				sg.Volume = 1.0
				sg.Parent = SoundService
				sfxGroup = sg
			end
			local s = Instance.new("Sound")
			s.Name = "VS08_EmergencyAlarm"
			s.SoundId = "rbxassetid://" .. tostring(entry.id)
			s.SoundGroup = sfxGroup :: SoundGroup
			s.Looped = false
			s.Parent = rootVisuals
			alarmSound = s
		end
		local s = alarmSound :: Sound
		s.Volume = entry.volume * (volumeScale or 0.45)
		s.TimePosition = 0
		s:Play()
		task.delay(1.6, function()
			if s.Parent and s.IsPlaying and (os.clock() - lastAlarmAt) >= 1.5 then
				s:Stop()
			end
		end)
	end

	local function createHighlightProxy(parentCollider: BasePart, name: string): Part
		local proxy = Instance.new("Part")
		proxy.Name = name
		proxy.Size = parentCollider.Size
		proxy.CFrame = parentCollider.CFrame
		proxy.Transparency = 0.96
		proxy.Material = Enum.Material.SmoothPlastic
		proxy.Color = Color3.fromRGB(255, 255, 255)
		proxy.Anchored = false
		proxy.CanCollide = false
		proxy.CanTouch = false
		proxy.CanQuery = false
		proxy.Massless = true
		proxy.CastShadow = false
		proxy.Parent = rootVisuals

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = parentCollider
		weld.Part1 = proxy
		weld.Parent = proxy

		vesselTrove:Add(proxy)
		return proxy
	end

	local function ensureWaypointPin(bp: BasePart, a1: Attachment)
		if bp:FindFirstChild("VS08_WaypointPin") then
			return
		end
		local worldTpl = cachedWorldTemplates or playerGui:FindFirstChild("STS_WorldTemplates")
		local wpTpl = if worldTpl then worldTpl:FindFirstChild("WaypointBillboard") else nil
		if wpTpl and wpTpl:IsA("BillboardGui") then
			local wpGui = wpTpl:Clone()
			wpGui.Name = "VS08_WaypointPin"
			wpGui.Adornee = a1
			wpGui.Enabled = false
			local wpPill = wpGui:FindFirstChild("Pill")
			local wLbl = if wpPill then wpPill:FindFirstChild("Label") :: TextLabel? else nil
			if wLbl then
				wLbl.Text = Localization.T("BB_HELM")
			end
			wpGui.Parent = bp
		end
	end

	local function ensureBeam(): (Beam, Attachment, Attachment)
		if beamObj and beamObj.Parent and att0 and att0.Parent and att1 and att1.Parent then
			if beamPart then
				ensureWaypointPin(beamPart, att1)
			end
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
		bp.Parent = rootVisuals
		beamPart = bp

		local a0 = Instance.new("Attachment")
		a0.Parent = bp
		att0 = a0
		local a1 = Instance.new("Attachment")
		a1.Parent = bp
		att1 = a1

		local b = Instance.new("Beam")
		b.Name = "VS08_SmartBeam"
		b.Attachment0 = a0
		b.Attachment1 = a1
		-- Self-contained glowing directional beam (no external rbxassetid that can fail on live servers!)
		b.Texture = ""
		b.Width0 = 0.65
		b.Width1 = 0.95
		b.FaceCamera = true
		b.LightEmission = 1.0
		b.LightInfluence = 0
		b.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.85),
			NumberSequenceKeypoint.new(0.10, 0.15),
			NumberSequenceKeypoint.new(0.85, 0.18),
			NumberSequenceKeypoint.new(1, 0.55),
		})
		b.Enabled = false
		b.Parent = bp
		beamObj = b

		-- Sleek Frameless World Waypoint Label (cloned from StarterGui.STS_WorldTemplates)
		ensureWaypointPin(bp, a1)

		return b, a0, a1
	end

	local function isMobileClient(): boolean
		return CameraInputController.IsTouchInput()
	end

	local function countActiveTechHighlights(excludeKey: string): number
		local n = 0
		for k, h in pairs(techHighlights) do
			if k ~= excludeKey and h.Enabled then
				n += 1
			end
		end
		if excludeKey ~= "__Wayfind" and wayfindHighlight and wayfindHighlight.Enabled then
			n += 1
		end
		if excludeKey ~= "__Chest" and chestHighlight and chestHighlight.Enabled then
			n += 1
		end
		return n
	end

	local function setTechnicalHighlight(key: string, adornee: Instance?, color: Color3?, pulseAlpha: number?)
		local hl = techHighlights[key]
		if adornee and color then
			if isMobileClient() and countActiveTechHighlights(key) >= 3 then
				if hl then
					hl.Enabled = false
					hl.Adornee = nil
				end
				return
			end
			if not hl or not hl.Parent then
				local newHl = Instance.new("Highlight")
				newHl.Name = "TechHL_" .. key
				newHl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				newHl.Parent = rootVisuals
				techHighlights[key] = newHl
				hl = newHl
			end
			local h = hl :: Highlight
			if h.Adornee ~= adornee then
				h.Adornee = adornee
			end
			if h.FillColor ~= color then
				h.FillColor = color
				h.OutlineColor = color
			end
			local p = pulseAlpha or 0
			h.FillTransparency = HighlightStyle.TechnicalFillTransparency + 0.14 * p
			h.OutlineTransparency = HighlightStyle.TechnicalOutlineTransparency + 0.15 * p
			if not h.Enabled then
				h.Enabled = true
			end
		elseif hl then
			if hl.Enabled then
				hl.Enabled = false
			end
			if hl.Adornee ~= nil then
				hl.Adornee = nil
			end
		end
	end

	local function clearAllTechnicalHighlights()
		for _, hl in pairs(techHighlights) do
			hl.Enabled = false
			hl.Adornee = nil
		end
	end

	local function setSingleHighlight(slot: "Wayfind" | "Chest", target: Instance?, color: Color3)
		if isMobileClient() and target ~= nil and slot == "Chest" and countActiveTechHighlights("__Chest") >= 3 then
			if chestHighlight then
				chestHighlight.Enabled = false
				chestHighlight.Adornee = nil
			end
			return
		end
		local current = if slot == "Wayfind" then wayfindHighlight else chestHighlight
		if not current or not current.Parent then
			local hl = Instance.new("Highlight")
			hl.Name = "VS08_" .. slot .. "Highlight"
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.FillTransparency = HighlightStyle.WayfindFillTransparency
			hl.OutlineTransparency = HighlightStyle.WayfindOutlineTransparency
			hl.Parent = rootVisuals
			if slot == "Wayfind" then
				wayfindHighlight = hl
			else
				chestHighlight = hl
			end
			current = hl
		end
		local h = current :: Highlight
		if target then
			if h.Adornee ~= target then
				h.Adornee = target
			end
			if h.FillColor ~= color then
				h.FillColor = color
				h.OutlineColor = color
			end
			if not h.Enabled then
				h.Enabled = true
			end
		else
			if h.Enabled then
				h.Enabled = false
			end
			if h.Adornee ~= nil then
				h.Adornee = nil
			end
		end
	end

	local function ensureTagBillboard(part: BasePart, name: string, color: Color3, yOffset: number?): BillboardGui?
		local existing = part:FindFirstChild(name)
		if existing and existing:IsA("BillboardGui") then
			return existing
		end
		local worldTpl = cachedWorldTemplates or playerGui:FindFirstChild("STS_WorldTemplates")
		local tpl = if worldTpl then worldTpl:FindFirstChild("TagBillboard") else nil
		if not (tpl and tpl:IsA("BillboardGui")) then
			return nil
		end
		local bb = tpl:Clone()
		bb.Name = name
		bb.StudsOffset = Vector3.new(0, yOffset or 6.2, 0)
		bb.Enabled = false
		local lbl = bb:FindFirstChild("Label") :: TextLabel?
		if lbl then
			lbl.TextColor3 = color
			lbl.Text = ""
		end
		bb.Parent = part
		return bb
	end

	local function ensureCockpitPanel(helmPart: BasePart)
		if cockpitPanel and cockpitPanel.Parent == helmPart then
			return
		end
		local old = helmPart:FindFirstChild("VS08_CockpitStatusPanel")
		if old then
			old:Destroy()
		end
		local worldTpl = cachedWorldTemplates or playerGui:FindFirstChild("STS_WorldTemplates")
		local tpl = if worldTpl then worldTpl:FindFirstChild("CockpitStatusPanel") else nil
		if not (tpl and tpl:IsA("SurfaceGui")) then
			return
		end
		local sg = tpl:Clone()
		sg.Name = "VS08_CockpitStatusPanel"
		sg.Parent = helmPart

		local bg = sg:WaitForChild("Bg") :: Frame
		local cellTpl = bg:WaitForChild("CellTemplate") :: Frame
		cellTpl.Visible = false

		table.clear(cockpitLamps)
		table.clear(prevLampColors)

		local keys = SignpostingConfig.CockpitKeys
		local cellWidth = math.clamp((1 - 0.02 * (#keys + 1)) / #keys, 0.12, 0.22)
		for _, key in ipairs(keys) do
			local cell = cellTpl:Clone()
			cell.Name = key
			cell.Size = UDim2.fromScale(cellWidth, 0.72)
			cell.BackgroundColor3 = Colors.StatusOk
			cell.Visible = true
			cell.Parent = bg
			local lbl = cell:WaitForChild("Label") :: TextLabel
			lbl.Text = key
			cockpitLamps[key] = cell
		end
		cockpitPanel = sg
	end

	local function rebuildVesselCache(vessel: Model)
		vesselTrove:Clean()
		clearAllTechnicalHighlights()
		cachedVessel = vessel
		cachedHullRoot = vessel.PrimaryPart
		table.clear(cachedRacks)
		table.clear(cachedBreaches)
		table.clear(cachedWaterSparks)
		table.clear(cachedDockParts)
		table.clear(cachedShipLights)
		table.clear(rackProxies)
		table.clear(prevPromptText)
		prevDockedVis = nil
		prevElectrifiedOn = nil
		prevSirenMode = false

		local cols = vessel:FindFirstChild("Colliders")
		cachedHelmPart = if cols then cols:FindFirstChild("Col_HelmConsole") :: BasePart? else nil
		cachedEnginePart = if cols then cols:FindFirstChild("Col_EngineBoiler") :: BasePart? else nil
		cachedElecPart = if cols then cols:FindFirstChild("Col_ElectricalPanel") :: BasePart? else nil
		cachedPumpPart = if cols then cols:FindFirstChild("Col_BilgePump") :: BasePart? else nil

		local visualShell = vessel:FindFirstChild("VisualShell")
		local engineMesh = if visualShell then visualShell:FindFirstChild("SM_Prop_EngineBoiler_Node") else nil
		local pumpMesh = if visualShell then visualShell:FindFirstChild("SM_Prop_BilgePump_Node") else nil
		local helmMesh = if visualShell then visualShell:FindFirstChild("SM_Prop_HelmConsole_Node") else nil

		adorneeEngine = engineMesh or (if cachedEnginePart then createHighlightProxy(cachedEnginePart, "Proxy_EngineBoiler") else nil)
		adorneePump = pumpMesh or (if cachedPumpPart then createHighlightProxy(cachedPumpPart, "Proxy_BilgePump") else nil)
		adorneeHelm = helmMesh or (if cachedHelmPart then createHighlightProxy(cachedHelmPart, "Proxy_HelmConsole") else nil)
		adorneeElec = if cachedElecPart then createHighlightProxy(cachedElecPart, "Proxy_ElectricalPanel") else nil

		if cols then
			local rackIdx = 0
			for _, c in ipairs(cols:GetChildren()) do
				if c.Name == "Col_ToolRack" and c:IsA("BasePart") then
					rackIdx += 1
					table.insert(cachedRacks, c)
					rackProxies[c] = createHighlightProxy(c, "Proxy_ToolRack_" .. tostring(rackIdx))
				end
			end
		end

		local lightsFolder = vessel:FindFirstChild("ShipLights")
		if lightsFolder then
			for _, child in ipairs(lightsFolder:GetDescendants()) do
				if child:IsA("PointLight") then
					table.insert(cachedShipLights, {
						Light = child,
						BaseColor = child.Color,
						BaseBrightness = child.Brightness,
					})
				end
			end
		end

		local bpFolder = vessel:FindFirstChild("BreachPoints")
		if bpFolder then
			for _, bp in ipairs(bpFolder:GetChildren()) do
				if bp:IsA("BasePart") then
					local sign = bp:FindFirstChild("LeakSign") :: BillboardGui?
					if sign then
						sign.AlwaysOnTop = true
					end
					table.insert(cachedBreaches, {
						Key = "Breach_" .. bp.Name,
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

		local gp = Workspace:FindFirstChild("Gameplay")
		if gp then
			local dockFolder = gp:FindFirstChild("DockParts")
			if dockFolder then
				for _, p in ipairs(dockFolder:GetChildren()) do
					if p:IsA("BasePart") then
						table.insert(cachedDockParts, p)
					end
				end
			end
			cachedBerthZone = gp:FindFirstChild("HarborBerthZone") :: BasePart?
		end
	end

	local function localizePrompt(pr: ProximityPrompt)
		local origAct = pr:GetAttribute("VS08_OrigAction")
		if type(origAct) ~= "string" then
			origAct = pr.ActionText
			pr:SetAttribute("VS08_OrigAction", origAct)
		end
		local origObj = pr:GetAttribute("VS08_OrigObject")
		if type(origObj) ~= "string" then
			origObj = pr.ObjectText
			pr:SetAttribute("VS08_OrigObject", origObj)
		end
		local locAct = Localization.TranslateText(origAct)
		local locObj = Localization.TranslateText(origObj)
		if pr.ActionText ~= locAct then
			pr.ActionText = locAct
		end
		if pr.ObjectText ~= locObj then
			pr.ObjectText = locObj
		end
		prevPromptText[pr] = locAct
	end

	ProximityPromptService.PromptShown:Connect(localizePrompt)

	Localization.OnChanged(function()
		for pr in pairs(prevPromptText) do
			if pr and pr.Parent then
				localizePrompt(pr)
			else
				prevPromptText[pr] = nil
			end
		end
	end)

	local function setPromptTextCached(pr: ProximityPrompt?, text: string)
		if not pr then return end
		if pr:GetAttribute("VS08_OrigAction") ~= text then
			pr:SetAttribute("VS08_OrigAction", text)
		end
		local origObj = pr:GetAttribute("VS08_OrigObject")
		if type(origObj) ~= "string" then
			origObj = pr.ObjectText
			pr:SetAttribute("VS08_OrigObject", origObj)
		end
		local loc = Localization.TranslateText(text)
		if prevPromptText[pr] ~= loc or pr.ActionText ~= loc then
			prevPromptText[pr] = loc
			pr.ActionText = loc
		end
		local locObj = Localization.TranslateText(origObj)
		if pr.ObjectText ~= locObj then
			pr.ObjectText = locObj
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

	local function setObjective(text: string?, accentColor: Color3?, showWhileHelm: boolean?)
		if not (objPill and objLbl) then
			return
		end
		local hasText = (text ~= nil and text ~= "")
		local disGui = playerGui:FindFirstChild("VS06_DisasterHUD")
		local topAlert = if disGui then disGui:FindFirstChild("TopAlertPill") :: GuiObject? else nil
		local blockedByAlert = topAlert ~= nil and topAlert.Visible
		local blockedByHelm = (localPlayer:GetAttribute("VS02_IsHelmsman") == true) and (showWhileHelm ~= true)
		local shouldShow = hasText and not blockedByAlert and not blockedByHelm
		if objPill.Visible ~= shouldShow then
			objPill.Visible = shouldShow
		end
		if prevObjText == text and prevObjColor == accentColor then
			return
		end
		prevObjText = text
		prevObjColor = accentColor
		if hasText then
			objLbl.Text = text :: string
			if objAccent and accentColor then
				objAccent.BackgroundColor3 = accentColor
			end
		end
	end

	local function getDeckLevel(worldPos: Vector3): number
		local root = cachedHullRoot
		if not root then
			return 1
		end
		local localPos = root.CFrame:PointToObjectSpace(worldPos)
		if localPos.Y < DeckLevels.LowerMaxY then
			return 0 -- Lower Deck
		elseif localPos.Y < DeckLevels.MainMaxY then
			return 1 -- Main Deck
		end
		return 2 -- Bridge Deck
	end

	local function resolveStaircaseWaypoint(myWorldPos: Vector3, targetWorldPos: Vector3): (Vector3, boolean)
		local root = cachedHullRoot
		if not root then
			return targetWorldPos, false
		end
		local myDeck = getDeckLevel(myWorldPos)
		local targetDeck = getDeckLevel(targetWorldPos)
		if myDeck == targetDeck then
			return targetWorldPos, false
		end

		local waypointLocal: Vector3? = nil
		if myDeck == 2 and targetDeck < 2 then
			local topWorld = root.CFrame:PointToWorldSpace(StairWaypoints.BridgeTop)
			if (myWorldPos - topWorld).Magnitude > Thresholds.StairProximityStuds then
				waypointLocal = StairWaypoints.BridgeTop
			else
				waypointLocal = StairWaypoints.BridgeBot
			end
		elseif myDeck == 1 and targetDeck == 0 then
			local topWorld = root.CFrame:PointToWorldSpace(StairWaypoints.MainTop)
			if (myWorldPos - topWorld).Magnitude > Thresholds.StairProximityStuds then
				waypointLocal = StairWaypoints.MainTop
			else
				return targetWorldPos, true
			end
		elseif myDeck == 0 and targetDeck > 0 then
			local botWorld = root.CFrame:PointToWorldSpace(StairWaypoints.MainBot)
			if (myWorldPos - botWorld).Magnitude > Thresholds.StairProximityStuds then
				waypointLocal = StairWaypoints.MainBot
			else
				waypointLocal = StairWaypoints.MainTop
			end
		elseif myDeck == 1 and targetDeck == 2 then
			local botWorld = root.CFrame:PointToWorldSpace(StairWaypoints.BridgeBot)
			if (myWorldPos - botWorld).Magnitude > Thresholds.StairProximityStuds then
				waypointLocal = StairWaypoints.BridgeBot
			else
				return targetWorldPos, true
			end
		end

		if waypointLocal then
			return root.CFrame:PointToWorldSpace(waypointLocal), true
		end
		return targetWorldPos, true
	end

	local function findActiveMonsters(myPos: Vector3): (Model?, BasePart?, boolean, boolean)
		local folder = Workspace:FindFirstChild("VS06_ActiveMonsters")
		if not folder then
			return nil, nil, false, false
		end
		local nearestCrabModel: Model? = nil
		local nearestCrabPart: BasePart? = nil
		local bestCrabDist = math.huge
		local krakenModel: Model? = nil
		local krakenPart: BasePart? = nil

		for _, child in ipairs(folder:GetChildren()) do
			if child:IsA("Model") then
				local rp = child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart")
				if rp then
					if string.find(child.Name, "Crab", 1, true) then
						local d = (rp.Position - myPos).Magnitude
						if d < bestCrabDist then
							bestCrabDist = d
							nearestCrabModel = child
							nearestCrabPart = rp
						end
					elseif string.find(child.Name, "Kraken", 1, true) and (string.find(child.Name, "Head", 1, true) or string.find(child.Name, "FullBody", 1, true)) then
						krakenModel = child
						local proxies = child:FindFirstChild("HitboxProxies")
						local proxyHead = if proxies then proxies:FindFirstChild("Hitbox_Head") else nil
						if proxyHead and proxyHead:IsA("BasePart") then
							krakenPart = proxyHead
						elseif proxies then
							local bestP: BasePart? = nil
							local bestY = -math.huge
							for _, ch in ipairs(proxies:GetChildren()) do
								if ch:IsA("BasePart") and ch.Position.Y > bestY then
									bestY = ch.Position.Y
									bestP = ch
								end
							end
							krakenPart = bestP or rp
						else
							krakenPart = rp
						end
					end
				end
			end
		end

		if nearestCrabModel and nearestCrabPart then
			return nearestCrabModel, nearestCrabPart, true, krakenModel ~= nil
		end
		return krakenModel, krakenPart, false, krakenModel ~= nil
	end

	local function updateShipSirens(sirenActive: boolean, now: number)
		if sirenActive then
			prevSirenMode = true
			local reduceFlash = localPlayer:GetAttribute("VS08_ReduceFlashing") == true
			local pulse = if reduceFlash then 0.5 else (0.5 + 0.5 * math.sin(now * 9.0))
			local sirenColor = Color3.fromRGB(255, 42, 36)
			for _, entry in ipairs(cachedShipLights) do
				if entry.Light.Parent then
					entry.Light.Color = sirenColor
					entry.Light.Brightness = 0.35 + 1.55 * pulse
				end
			end
		elseif prevSirenMode then
			prevSirenMode = false
			for _, entry in ipairs(cachedShipLights) do
				if entry.Light.Parent then
					entry.Light.Color = entry.BaseColor
					entry.Light.Brightness = entry.BaseBrightness
				end
			end
		end
	end

	local function updateSignposting(now: number)
		local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
		if not (vessel and vessel:IsA("Model")) then
			return
		end
		-- StreamingEnabled fix: retry cache rebuild until essential vessel colliders/racks have replicated!
		if cachedVessel ~= vessel or not cachedHelmPart or not cachedEnginePart or not cachedElecPart or not cachedPumpPart or #cachedRacks == 0 then
			rebuildVesselCache(vessel)
		end

		local roundId = tonumber(latestSnap.RoundId) or 0
		if roundId ~= lastRoundId then
			lastRoundId = roundId
			lastCrisisMask = 0
			clearAllTechnicalHighlights()
			setSingleHighlight("Wayfind", nil, Colors.Helm)
			setSingleHighlight("Chest", nil, Colors.Chest)
		end

		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local myPos = if hrp then hrp.Position else Vector3.zero
		local myTool = tostring(localPlayer:GetAttribute("VS05_ActiveTool") or "")
		local isHelmsman = localPlayer:GetAttribute("VS02_IsHelmsman") == true
		local inLifeboat = localPlayer:GetAttribute("VS07_InLifeboat") == true

		local phase = tostring(Workspace:GetAttribute("VS08_VoyagePhase") or latestSnap.Phase or "DOCKED")
		local ponr = Workspace:GetAttribute("VS07_PONRActive") == true
		local electrified = Workspace:GetAttribute("VS05_ElectrifiedWater") == true
		local boilerHeat = tonumber(Workspace:GetAttribute("VS08_BoilerHeat")) or 0
		local onboardingDone = Workspace:GetAttribute("VS08_OnboardingPatchDone") == true
		local pumpBlocked = Workspace:GetAttribute("VS03_PumpBlocked") == true
		local pumpBlockReason = tostring(Workspace:GetAttribute("VS03_PumpBlockReason") or "")

		local water = tonumber(latestSnap.WaterLevel) or 0
		local breaches = tonumber(latestSnap.ActiveBreaches) or 0
		local fires = tonumber(latestSnap.ActiveFires) or 0
		local engBad = latestSnap.EngineFailed == true
		local pwrBad = latestSnap.ElectricalFailed == true
		local pumpOn = latestSnap.PumpActive == true
		local floodCritical = latestSnap.FloodCritical == true or water >= 75
		local pct = tonumber(latestSnap.ProgressPct) or 0

		local pulseAlpha = 0.5 + 0.5 * math.sin(now * 8.0)
		local pulseBool = (math.sin(now * 7.0) > 0)

		-- Crisis edge detection -> proper emergency audio alarm
		local mask = (if breaches > 0 then 1 else 0)
			+ (if fires > 0 then 2 else 0)
			+ (if engBad then 4 else 0)
			+ (if pwrBad then 8 else 0)
			+ (if ponr then 16 else 0)
		if bit32.band(mask, bit32.bnot(lastCrisisMask)) ~= 0 and (phase == "VOYAGE" or ponr) then
			playEmergencyAlarm(if ponr then 0.65 else 0.42)
		end
		lastCrisisMask = mask

		-- Docked / Harbor visual cues
		local dockedVis = (phase == "DOCKED")
		if prevDockedVis ~= dockedVis then
			prevDockedVis = dockedVis
			for _, p in ipairs(cachedDockParts) do
				if p.Parent then
					p.Transparency = if dockedVis then 0 else 1
				end
			end
		end
		if cachedBerthZone and cachedBerthZone.Parent then
			if pct >= Thresholds.HarborApproachPct and phase == "VOYAGE" then
				cachedBerthZone.Transparency = 0.42 + 0.18 * math.sin(now * 4.5)
			elseif cachedBerthZone.Transparency ~= 1 then
				cachedBerthZone.Transparency = 1
			end
		end

		-- Emergency siren lighting on ShipLights
		updateShipSirens(ponr or floodCritical or pwrBad, now)

		-- Diegetic Cockpit Status Panel (HULL / ENG / PWR / FIRE / HEAT / PUMP)
		if cachedHelmPart then
			ensureCockpitPanel(cachedHelmPart)
			local warnCol = if pulseBool then Colors.StatusWarn else Colors.StatusWarnDim
			local amberCol = if pulseBool then Colors.StatusAmber else Colors.StatusWarnDim
			setLampColorCached("HULL", if breaches > 0 or water >= 50 then warnCol else Colors.StatusOk)
			setLampColorCached("ENG", if engBad then warnCol else Colors.StatusOk)
			setLampColorCached("PWR", if pwrBad then warnCol else Colors.StatusOk)
			setLampColorCached("FIRE", if fires > 0 then warnCol else Colors.StatusOk)
			setLampColorCached("HEAT", if boilerHeat >= Thresholds.BoilerHeatCritical then warnCol elseif boilerHeat >= Thresholds.BoilerHeatWarn then amberCol else Colors.StatusOk)
			setLampColorCached("PUMP", if pumpBlocked then warnCol elseif water >= Thresholds.PumpAlertWaterPct and not pumpOn then amberCol else Colors.StatusOk)
		end

		-- Electrified water sparks
		local elecOn = electrified and water >= Thresholds.BailMinWaterPct
		if prevElectrifiedOn ~= elecOn then
			prevElectrifiedOn = elecOn
			for _, sp in ipairs(cachedWaterSparks) do
				if sp.Parent then
					sp.Enabled = elecOn
				end
			end
		end
		if boilerHeat >= Thresholds.BoilerHeatCritical and (now - lastOverheatSoundAt) >= Thresholds.OverheatSoundCooldownSec then
			lastOverheatSoundAt = now
			Sfx.play("ui_click", nil, 0.03)
		end

		local bbCfg = UITheme.Layout.Billboards
		local inMiniGame = tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= ""
		local suppressBillboards = (bbCfg.HideInHelm and isHelmsman) or (bbCfg.HideInMiniGame and inMiniGame)

		-- === PERSISTENT TECHNICAL OBJECT HIGHLIGHTS (ALWAYS ON WHILE PROBLEM ACTIVE) ===
		-- 1) Active Hull Breaches (billboards/prompts here; highlights applied after Engine/Elec/Pump so Touch cap favors critical stations)
		local activeBreaches: { BasePart } = {}
		local activeBreachFlags: { [string]: BasePart } = {}
		for _, entry in ipairs(cachedBreaches) do
			local pr = entry.Prompt
			local isBreachActive = pr ~= nil and pr.Enabled
			if entry.Sign then
				entry.Sign.Enabled = isBreachActive and not suppressBillboards
			end
			if isBreachActive then
				table.insert(activeBreaches, entry.Part)
				activeBreachFlags[entry.Key] = entry.Part
				setPromptTextCached(pr, if myTool == "Hammer" then "Patch Breach" else "Need Hammer (Tool Rack)")
				if entry.Label and hrp and not suppressBillboards then
					entry.Label.Text = Localization.T("BB_LEAK", (entry.Part.Position - myPos).Magnitude)
				end
			end
		end

		-- 2) Active Fires across Engine / Electrical / Pump
		local activeFires: { BasePart } = {}
		local fireOnEngine = false
		local fireOnElec = false
		local fireOnPump = false
		for _, stPart in ipairs({ cachedEnginePart, cachedElecPart, cachedPumpPart }) do
			if stPart then
				local fp = stPart:FindFirstChild("ExtinguishPrompt") :: ProximityPrompt?
				if fp and fp.Enabled then
					table.insert(activeFires, stPart)
					setPromptTextCached(fp, if myTool == "Extinguisher" then "Extinguish Fire" else "Need Extinguisher (Tool Rack)")
					if stPart == cachedEnginePart then
						fireOnEngine = true
					elseif stPart == cachedElecPart then
						fireOnElec = true
					elseif stPart == cachedPumpPart then
						fireOnPump = true
					end
				end
			end
		end

		-- 3) Engine Boiler Highlight + Overheat Billboard
		if cachedEnginePart then
			setPromptTextCached(cachedEnginePart:FindFirstChild("EngineRepairPrompt") :: ProximityPrompt?, if myTool == "Wrench" then "Repair Engine" else "Need Wrench (Tool Rack)")
			local overheating = boilerHeat >= Thresholds.BoilerHeatWarn and not engBad and not fireOnEngine
			if fireOnEngine then
				setTechnicalHighlight("Engine", adorneeEngine, Colors.Fire, pulseAlpha)
			elseif engBad then
				setTechnicalHighlight("Engine", adorneeEngine, Colors.Engine, pulseAlpha)
			elseif overheating then
				setTechnicalHighlight("Engine", adorneeEngine, Colors.BoilerOverheat, pulseAlpha)
			else
				setTechnicalHighlight("Engine", nil, nil, nil)
			end

			heatSign = ensureTagBillboard(cachedEnginePart, "VS08_BoilerHeatSign", Colors.BoilerOverheat, 7.2)
			local hs = heatSign
			if hs then
				local showHeat = overheating and not ponr and not suppressBillboards
				if hs.Enabled ~= showHeat then
					hs.Enabled = showHeat
				end
				if showHeat then
					local l = hs:FindFirstChild("Label") :: TextLabel?
					if l then
						l.Text = Localization.T("BB_OVERHEAT", math.floor(boilerHeat + 0.5), (cachedEnginePart.Position - myPos).Magnitude)
					end
				end
			end
		end

		local activeCrabsAttr = tonumber(Workspace:GetAttribute("VS06_ActiveCrabs")) or 0
		local powerCutByCrab = Workspace:GetAttribute("VS04_PowerCutByCrab") == true
		local crabNearElec = false
		if cachedElecPart and activeCrabsAttr > 0 then
			local mFolder = Workspace:FindFirstChild("VS06_ActiveMonsters")
			if mFolder then
				for _, child in ipairs(mFolder:GetChildren()) do
					if child:IsA("Model") and string.find(child.Name, "Crab", 1, true) then
						local rp = child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart")
						if rp and (rp.Position - cachedElecPart.Position).Magnitude <= 20 then
							crabNearElec = true
							break
						end
					end
				end
			end
		end

		-- 4) Electrical Panel Highlight
		if cachedElecPart then
			local elecPromptTxt = if crabNearElec
				then "Kill Crabs First!"
				elseif myTool == "Wrench" then "Restore Power"
				else "Need Wrench (Tool Rack)"
			setPromptTextCached(cachedElecPart:FindFirstChild("ElectricalRepairPrompt") :: ProximityPrompt?, elecPromptTxt)
			if fireOnElec then
				setTechnicalHighlight("Electrical", adorneeElec, Colors.Fire, pulseAlpha)
			elseif electrified then
				setTechnicalHighlight("Electrical", adorneeElec, Colors.Electrified, pulseAlpha)
			elseif pwrBad then
				setTechnicalHighlight("Electrical", adorneeElec, Colors.Power, pulseAlpha)
			else
				setTechnicalHighlight("Electrical", nil, nil, nil)
			end
		end

		-- 5) Bilge Pump Highlight + Blocked Status Billboard
		if cachedPumpPart then
			local pumpNeedsAction = (water >= Thresholds.PumpAlertWaterPct and not pumpOn and not ponr)
			if fireOnPump then
				setTechnicalHighlight("Pump", adorneePump, Colors.Fire, pulseAlpha)
			elseif pumpBlocked and water >= 15 and not ponr then
				setTechnicalHighlight("Pump", adorneePump, Colors.PumpBlocked, pulseAlpha)
			elseif pumpNeedsAction then
				setTechnicalHighlight("Pump", adorneePump, Colors.Pump, pulseAlpha)
			else
				setTechnicalHighlight("Pump", nil, nil, nil)
			end

			pumpSign = ensureTagBillboard(cachedPumpPart, "VS08_PumpSign", Colors.Pump, 6.2)
			local ps = pumpSign
			if ps then
				local showPumpSign = (pumpNeedsAction or (pumpBlocked and water >= 15)) and not ponr and not fireOnPump and not suppressBillboards
				if ps.Enabled ~= showPumpSign then
					ps.Enabled = showPumpSign
				end
				if showPumpSign then
					local l = ps:FindFirstChild("Label") :: TextLabel?
					if l then
						local dist = (cachedPumpPart.Position - myPos).Magnitude
						if pumpBlocked then
							l.TextColor3 = Colors.PumpBlocked
							local reasonTag = Localization.TranslateText(if pumpBlockReason ~= "" then string.upper(pumpBlockReason) else "BLOCKED")
							l.Text = Localization.T("BB_PUMP_BLOCKED", reasonTag, dist)
						else
							l.TextColor3 = Colors.Pump
							l.Text = Localization.T("BB_BILGE_PUMP", dist)
						end
					end
				end
			end
		end

		-- 5b) Hull Breach Highlights (after Fire/Engine/Electrical/Pump so Touch highlight cap favors critical stations)
		for _, entry in ipairs(cachedBreaches) do
			local bp = activeBreachFlags[entry.Key]
			if bp then
				setTechnicalHighlight(entry.Key, bp, Colors.Breach, pulseAlpha)
			else
				setTechnicalHighlight(entry.Key, nil, nil, nil)
			end
		end

		-- === PRIORITY WAYFINDING & OBJECTIVE RESOLUTION ===
		local monsterModel, monsterPart, hasCrabs, hasKraken = findActiveMonsters(myPos)

		local priorityTarget: BasePart? = nil
		local priorityAdornee: Instance? = nil
		local priorityIsTechnical = false
		local priorityColor = Colors.Helm
		local requiredTool: string? = nil
		local forceBeam = false
		local objText: string? = nil

		if ponr then
			local evacFolder = Workspace:FindFirstChild("VS07_ActiveEvac")
			local lb = if evacFolder then evacFolder:FindFirstChild("ActiveSharedLifeboat") :: Model? else nil
			local lbPart = if lb then (lb.PrimaryPart or lb:FindFirstChildWhichIsA("BasePart")) else nil
			priorityTarget = lbPart
			priorityAdornee = lb
			priorityColor = Colors.PONR
			forceBeam = not inLifeboat
			objText = if inLifeboat then Localization.T("OBJ_IN_LIFEBOAT") else Localization.T("OBJ_ABANDON")

			-- Secondary highlight on Captain's Golden Chest if still unclaimed on deck
			local chest = if evacFolder then evacFolder:FindFirstChild("ActiveGoldenChest") :: Model? else nil
			local chestVisible = false
			if chest and not inLifeboat then
				local chPrompt = chest:FindFirstChild("GrabChestPrompt", true) :: ProximityPrompt?
				chestVisible = chPrompt ~= nil and chPrompt.Enabled
			end
			setSingleHighlight("Chest", if chestVisible then chest else nil, Colors.Chest)
		else
			setSingleHighlight("Chest", nil, Colors.Chest)
			if phase == "DOCKED" then
				priorityTarget = cachedHelmPart
				priorityAdornee = adorneeHelm
				priorityColor = Colors.Helm
				forceBeam = not isHelmsman
				objText = if isHelmsman then Localization.T("OBJ_PUSH_THROTTLE") else Localization.T("OBJ_BOARD_BRIDGE")
			elseif hasCrabs and monsterPart and (powerCutByCrab or (pwrBad and crabNearElec)) then
				priorityTarget = monsterPart
				priorityAdornee = monsterModel
				priorityColor = Colors.Monster
				forceBeam = not isHelmsman
				objText = if powerCutByCrab or (pwrBad and crabNearElec) then Localization.T("OBJ_CRABS_PWR") else Localization.T("OBJ_CRABS")
			elseif fires > 0 then
				priorityTarget = findNearestPart(activeFires, myPos)
				priorityIsTechnical = true
				priorityColor = Colors.Fire
				requiredTool = "Extinguisher"
				objText = if myTool ~= "Extinguisher" then Localization.T("OBJ_FIRE_GRAB") else Localization.T("OBJ_FIRE_DO")
			elseif electrified or (pwrBad and water >= 35) then
				priorityTarget = cachedElecPart
				priorityIsTechnical = true
				priorityColor = Colors.Electrified
				requiredTool = "Wrench"
				forceBeam = true
				objText = if myTool ~= "Wrench" then Localization.T("OBJ_ELEC_WATER_GRAB") else Localization.T("OBJ_ELEC_WATER_DO")
			elseif boilerHeat >= Thresholds.BoilerHeatCritical and not engBad and cachedEnginePart then
				priorityTarget = cachedEnginePart
				priorityIsTechnical = true
				priorityColor = Colors.BoilerOverheat
				forceBeam = true
				objText = if isHelmsman then Localization.T("OBJ_BOILER_HELM") else Localization.T("OBJ_BOILER_VENT")
			elseif breaches > 0 then
				priorityTarget = findNearestPart(activeBreaches, myPos)
				priorityIsTechnical = true
				priorityColor = Colors.Breach
				requiredTool = "Hammer"
				if isHelmsman then
					objText = Localization.T("OBJ_LEAK_HELM")
				elseif myTool ~= "Hammer" then
					objText = Localization.T("OBJ_LEAK_GRAB")
				else
					objText = Localization.T("OBJ_LEAK_DO")
				end
			elseif engBad then
				priorityTarget = cachedEnginePart
				priorityIsTechnical = true
				priorityColor = Colors.Engine
				requiredTool = "Wrench"
				objText = if myTool ~= "Wrench" then Localization.T("OBJ_ENG_GRAB") else Localization.T("OBJ_ENG_DO")
			elseif pwrBad then
				priorityTarget = cachedElecPart
				priorityIsTechnical = true
				priorityColor = Colors.Power
				requiredTool = "Wrench"
				objText = if myTool ~= "Wrench" then Localization.T("OBJ_PWR_GRAB") else Localization.T("OBJ_PWR_DO")
			elseif hasCrabs and monsterPart then
				priorityTarget = monsterPart
				priorityAdornee = monsterModel
				priorityColor = Colors.Monster
				objText = Localization.T("OBJ_CRABS")
			elseif hasKraken and monsterPart then
				priorityTarget = monsterPart
				priorityAdornee = monsterModel
				priorityColor = Colors.Monster
				objText = Localization.T("OBJ_KRAKEN")
			elseif water >= Thresholds.PumpAlertWaterPct and not pumpOn and not pumpBlocked and cachedPumpPart then
				priorityTarget = cachedPumpPart
				priorityIsTechnical = true
				priorityColor = Colors.Pump
				objText = if myTool == "Bucket" then Localization.T("OBJ_PUMP_BUCKET") else Localization.T("OBJ_PUMP_ONLY")
			elseif water >= Thresholds.BailMinWaterPct and myTool == "Bucket" and not isHelmsman then
				objText = Localization.T("OBJ_BAIL_ONLY")
			elseif pct >= Thresholds.HarborApproachPct and phase == "VOYAGE" then
				objText = Localization.T("OBJ_HARBOR_AHEAD")
			elseif phase == "VOYAGE" then
				if Workspace:GetAttribute("STS_ShipInFishingZone") == true then
					objText = Localization.T("OBJ_FISHING_ZONE")
					priorityColor = Color3.fromRGB(70, 220, 255)
				else
					objText = if isHelmsman
						then Localization.T("OBJ_SAIL_HELM")
						else Localization.T("OBJ_SAIL_CREW")
				end
			end
		end

		local hasActiveCrisis = ponr
			or hasCrabs
			or hasKraken
			or fires > 0
			or electrified
			or (boilerHeat >= Thresholds.BoilerHeatCritical and not engBad)
			or breaches > 0
			or engBad
			or pwrBad
			or (water >= Thresholds.PumpAlertWaterPct and not pumpOn and not pumpBlocked)

		-- Tool Rack detour when player lacks required tool
		local missingTool = (requiredTool ~= nil and myTool ~= requiredTool)
		local beamTarget = priorityTarget
		local wayfindAdornee: Instance? = if priorityIsTechnical then nil else priorityAdornee
		local wayfindColor = priorityColor
		local showBeam = forceBeam

		if missingTool and not isHelmsman and not ponr and #cachedRacks > 0 then
			local nearestRack = findNearestPart(cachedRacks, myPos)
			beamTarget = nearestRack
			wayfindAdornee = if nearestRack then rackProxies[nearestRack] else nil
			wayfindColor = Colors.ToolRack
			showBeam = true
		elseif priorityTarget ~= nil then
			-- ALWAYS keep wayfinding beam connected whenever any active objective/crisis exists!
			showBeam = true
		end

		-- Multi-stage staircase check: always resolve valid world target and only hide beam when right next to target on same deck
		local resolvedPos: Vector3? = nil
		if hrp and beamTarget then
			local targetWorld = beamTarget.Position + Vector3.new(0, 2.0, 0)
			local wp, diffDeck = resolveStaircaseWaypoint(myPos, targetWorld)
			resolvedPos = wp or targetWorld
			if not diffDeck and (targetWorld - myPos).Magnitude < 5.5 then
				showBeam = false
			end
		end

		-- Tool Rack billboard cue (disable stale billboards on non-nearest racks)
		local nearestRack = findNearestPart(cachedRacks, myPos)
		for _, rack in ipairs(cachedRacks) do
			if rack ~= nearestRack then
				local oldSign = rack:FindFirstChild("VS08_RackSign")
				if oldSign and oldSign:IsA("BillboardGui") and oldSign.Enabled then
					oldSign.Enabled = false
				end
			end
		end
		if nearestRack then
			rackSign = ensureTagBillboard(nearestRack, "VS08_RackSign", Colors.ToolRack, 6.2)
			local rs = rackSign
			if rs then
				local showRack = missingTool and not isHelmsman and not ponr and not suppressBillboards
				if rs.Enabled ~= showRack then
					rs.Enabled = showRack
				end
				if showRack then
					local l = rs:FindFirstChild("Label") :: TextLabel?
					if l and requiredTool then
						local tName = Localization.T("TOOL_" .. string.upper(requiredTool))
						local verb = if Localization.GetLang() == "id" then "AMBIL" else "GRAB"
						l.Text = string.format("%s %s • %.0fm", verb, tName, (nearestRack.Position - myPos).Magnitude)
					end
				end
			end
		end

		-- Keep top-center ObjectivePill visible for ALL active crises so new players always have a clear action cue!
		setObjective(objText, wayfindColor, hasActiveCrisis)
		setSingleHighlight("Wayfind", wayfindAdornee, wayfindColor)

		-- Beam update
		prevBeamTargetPos = resolvedPos
		local shouldBeam = showBeam and hrp ~= nil and resolvedPos ~= nil and not isHelmsman and not inLifeboat
		local b = ensureBeam()
		if prevBeamEnabled ~= shouldBeam then
			prevBeamEnabled = shouldBeam
			b.Enabled = shouldBeam
		end
		if shouldBeam and prevBeamColor ~= wayfindColor then
			prevBeamColor = wayfindColor
			b.Color = ColorSequence.new(wayfindColor)
		end
	end

	-- Watch dynamic folders for instant updates when monsters or lifeboat spawn/despawn
	Workspace.ChildAdded:Connect(function(child)
		if child.Name == "VS06_ActiveMonsters" or child.Name == "VS07_ActiveEvac" then
			markDirty()
			child.ChildAdded:Connect(markDirty)
			child.ChildRemoved:Connect(markDirty)
		end
	end)
	for _, name in ipairs({ "VS06_ActiveMonsters", "VS07_ActiveEvac" }) do
		local existing = Workspace:FindFirstChild(name)
		if existing then
			existing.ChildAdded:Connect(markDirty)
			existing.ChildRemoved:Connect(markDirty)
		end
	end

	local cachedWpGui: BillboardGui? = nil
	local cachedWpLbl: TextLabel? = nil
	local cachedWpDot: Frame? = nil

	RunService.RenderStepped:Connect(function(dt: number)
		logicAccum += dt
		if needsRefresh or logicAccum >= 0.1 then
			logicAccum = 0
			needsRefresh = false
			updateSignposting(os.clock())
		end
		if prevBeamEnabled and prevBeamTargetPos and att0 and att1 then
			local char = localPlayer.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if hrp then
				att0.WorldPosition = hrp.Position - Vector3.new(0, 0.7, 0)
				att1.WorldPosition = prevBeamTargetPos
				if (not cachedWpGui or cachedWpGui.Parent ~= beamPart) and beamPart then
					local found = beamPart:FindFirstChild("VS08_WaypointPin")
					cachedWpGui = if found and found:IsA("BillboardGui") then found else nil
					local pill = if cachedWpGui then cachedWpGui:FindFirstChild("Pill") else nil
					local lbl = if pill then pill:FindFirstChild("Label") else nil
					local dot = if pill then pill:FindFirstChild("Dot") else nil
					cachedWpLbl = if lbl and lbl:IsA("TextLabel") then lbl else nil
					cachedWpDot = if dot and dot:IsA("Frame") then dot else nil
				end
				local wpGui = cachedWpGui
				if wpGui then
					local dist = (prevBeamTargetPos - hrp.Position).Magnitude
					local inMG = tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= ""
					local showPin = dist > 7.5 and not (UITheme.Layout.Billboards.HideInMiniGame and inMG)
					wpGui.Enabled = showPin
					if showPin then
						local bob = math.sin(os.clock() * 4.2) * 0.45
						wpGui.StudsOffsetWorldSpace = Vector3.new(0, 3.4 + bob, 0)
						if cachedWpLbl then
							cachedWpLbl.Text = string.format("%.0fm", dist)
						end
						if prevBeamColor then
							if cachedWpDot then cachedWpDot.BackgroundColor3 = prevBeamColor end
							if cachedWpLbl then cachedWpLbl.TextColor3 = prevBeamColor:Lerp(Color3.fromRGB(255, 255, 255), 0.35) end
						end
					end
				end
			elseif cachedWpGui and cachedWpGui.Enabled then
				cachedWpGui.Enabled = false
			end
		elseif beamPart then
			local wpGui = beamPart:FindFirstChild("VS08_WaypointPin")
			if wpGui and wpGui:IsA("BillboardGui") and wpGui.Enabled then
				wpGui.Enabled = false
			end
		end
	end)


end

return Controller
