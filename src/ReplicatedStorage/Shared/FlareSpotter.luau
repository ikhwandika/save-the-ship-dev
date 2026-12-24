--!strict
-- FlareSpotter (V2.3): Mobile-safe hazard & hotspot spotter for Bridge Flare (<=4 Highlights)
-- and FlarePistol Tier 2 (<=6 Highlights). Uses a strict shared Highlight pool (<=6) so total
-- active Highlights across SignpostingClient + MonsterEventService + FlareSpotter stay well under 31.

local Debris = game:GetService("Debris")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local RouteCourse = require(script.Parent:WaitForChild("RouteCourse"))
local ShipConfig = require(script.Parent:WaitForChild("ShipConfig"))

export type SpotterOpts = {
	Origin: Vector3,
	FwdX: number?,
	FwdZ: number?,
	ConeDeg: number,
	Range: number,
	Duration: number,
	MaxHighlights: number,
	RevealHotspots: boolean,
}

type SpotCandidate = {
	Id: string,
	X: number,
	Z: number,
	Radius: number,
	Dist: number,
	Kind: "Blockade" | "Mine" | "Obstacle" | "Hotspot",
	Color: Color3,
	Label: string,
}

local FlareSpotter = {}

local MAX_SHARED_HIGHLIGHTS = 6
local _activeHighlights: { Highlight } = {}
local _activeMarkers: { Instance } = {}
local _activeMarkersById: { [string]: Instance } = {}

local function cleanupExpired()
	for i = #_activeHighlights, 1, -1 do
		local hl = _activeHighlights[i]
		if not hl.Parent then
			table.remove(_activeHighlights, i)
		end
	end
	for i = #_activeMarkers, 1, -1 do
		local mk = _activeMarkers[i]
		if not mk.Parent then
			table.remove(_activeMarkers, i)
		end
	end
end

function FlareSpotter.GetActiveHighlightCount(): number
	cleanupExpired()
	return #_activeHighlights
end

local function findVisualAdornee(id: string, kind: string): Instance?
	local ocRef = Workspace:FindFirstChild(ShipConfig.OceanFolderName)
	if ocRef then
		if kind == "Blockade" then
			local f = ocRef:FindFirstChild("DestructibleBlockades")
			local m = if f then f:FindFirstChild(id) else nil
			if m then return m end
		elseif kind == "Mine" then
			local f = ocRef:FindFirstChild("SeaMines")
			local m = if f then f:FindFirstChild(id) else nil
			if m then return m end
		end
	end
	if kind == "Hotspot" then
		local hf = Workspace:FindFirstChild("FishingHotspots")
		local m = if hf then hf:FindFirstChild(id) else nil
		if m then return m end
	end
	local mw = Workspace:FindFirstChild("MaritimeWorld")
	if mw then
		local found = mw:FindFirstChild(id, true)
		if found and (found:IsA("BasePart") or found:IsA("Model")) then
			return found
		end
	end
	return nil
end

local function pushHighlight(adornee: Instance, color: Color3, duration: number)
	cleanupExpired()
	while #_activeHighlights >= MAX_SHARED_HIGHLIGHTS do
		local oldest = table.remove(_activeHighlights, 1)
		if oldest and oldest.Parent then
			oldest:Destroy()
		end
	end
	local hl = Instance.new("Highlight")
	hl.Name = "VS08_FlareHighlight"
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.FillColor = color
	hl.OutlineColor = Color3.new(1, 1, 1)
	hl.FillTransparency = 0.45
	hl.OutlineTransparency = 0.1
	hl.Adornee = adornee
	hl.Parent = adornee
	table.insert(_activeHighlights, hl)
	Debris:AddItem(hl, duration)
end

local function spawnDiegeticMarker(cand: SpotCandidate, duration: number)
	local prev = _activeMarkersById[cand.Id]
	if prev then
		if prev.Parent then
			prev:Destroy()
		end
		_activeMarkersById[cand.Id] = nil
	end

	local ring = Instance.new("Part")
	ring.Name = "VS08_FlareSonarRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.4, math.max(10, cand.Radius * 1.4), math.max(10, cand.Radius * 1.4))
	ring.CFrame = CFrame.new(cand.X, ShipConfig.OceanY + 0.5, cand.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = cand.Color
	ring.Transparency = 0.72
	ring.Parent = Workspace

	local sonarSpark = Instance.new("ParticleEmitter")
	sonarSpark.Name = "SonarSparkle"
	sonarSpark.Color = ColorSequence.new(cand.Color)
	sonarSpark.Rate = 10
	sonarSpark.Speed = NumberRange.new(6, 12)
	sonarSpark.Lifetime = NumberRange.new(0.6, 1.0)
	sonarSpark.SpreadAngle = Vector2.new(20, 20)
	sonarSpark.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0) })
	sonarSpark.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	sonarSpark.Parent = ring

	task.delay(math.max(0.4, duration - 1.0), function()
		if ring.Parent then
			TweenService:Create(ring, TweenInfo.new(0.95, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Transparency = 1,
				Size = ring.Size + Vector3.new(0, 4, 4),
			}):Play()
		end
	end)

	local bb = Instance.new("BillboardGui")
	bb.Name = "SonarDiamond"
	bb.Size = UDim2.fromOffset(110, 32)
	bb.StudsOffset = Vector3.new(0, 12, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 280
	bb.Adornee = ring
	bb.Parent = ring

	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = 13
	lbl.TextColor3 = cand.Color
	lbl.TextStrokeTransparency = 0.15
	lbl.Text = string.format("◆ %s (%dm)", cand.Label, math.floor(cand.Dist + 0.5))
	lbl.Parent = bb

	table.insert(_activeMarkers, ring)
	_activeMarkersById[cand.Id] = ring
	task.delay(duration, function()
		if _activeMarkersById[cand.Id] == ring then
			_activeMarkersById[cand.Id] = nil
		end
	end)
	Debris:AddItem(ring, duration)
end

local function spawnFlareSkyVisual(origin: Vector3, fwdX: number, fwdZ: number, duration: number)
	local orb = Instance.new("Part")
	orb.Name = "VS08_FlareOrb"
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.new(2.2, 2.2, 2.2)
	orb.Material = Enum.Material.Neon
	orb.Color = Color3.fromRGB(255, 165, 62)
	orb.Anchored = true
	orb.CanCollide = false
	orb.CanQuery = false
	orb.CanTouch = false
	orb.CastShadow = false
	orb.Position = origin
	orb.Parent = Workspace

	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 150, 58)
	pl.Range = 60
	pl.Brightness = 4.5
	pl.Parent = orb

	local flareTrail = Instance.new("ParticleEmitter")
	flareTrail.Name = "FlareEmbers"
	flareTrail.Rate = 24
	flareTrail.Speed = NumberRange.new(2, 6)
	flareTrail.Acceleration = Vector3.new(0, -14, 0)
	flareTrail.Lifetime = NumberRange.new(0.6, 1.1)
	flareTrail.SpreadAngle = Vector2.new(45, 45)
	flareTrail.Color = ColorSequence.new(Color3.fromRGB(255, 178, 66), Color3.fromRGB(165, 155, 150))
	flareTrail.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0.1) })
	flareTrail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	flareTrail.Parent = orb

	local skyTarget = origin + Vector3.new(fwdX * 36, 48, fwdZ * 36)
	TweenService:Create(orb, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = skyTarget,
	}):Play()
	task.delay(math.max(0.5, duration - 1.0), function()
		if pl.Parent then
			TweenService:Create(pl, TweenInfo.new(1.0), { Brightness = 0 }):Play()
		end
		if orb.Parent then
			TweenService:Create(orb, TweenInfo.new(1.0), { Transparency = 1 }):Play()
		end
	end)
	Debris:AddItem(orb, duration + 0.1)
end

function FlareSpotter.Trigger(opts: SpotterOpts)
	local origin = opts.Origin
	local fwdX = opts.FwdX or 0
	local fwdZ = opts.FwdZ or -1
	local coneDeg = opts.ConeDeg or 360
	local range = opts.Range or 160
	local duration = opts.Duration or 6
	local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local maxHl = math.clamp(opts.MaxHighlights or 4, 0, if isMobile then 2 else MAX_SHARED_HIGHLIGHTS)
	local isFull360 = coneDeg >= 359
	local minCos = math.cos(math.rad(coneDeg))

	spawnFlareSkyVisual(origin, fwdX, fwdZ, duration)

	local candidates: { SpotCandidate } = {}
	local function consider(id: string, x: number, z: number, radius: number, kind: "Blockade" | "Mine" | "Obstacle" | "Hotspot", color: Color3, label: string)
		local dx = x - origin.X
		local dz = z - origin.Z
		local dist = math.sqrt(dx * dx + dz * dz)
		if dist < 2 or dist > range then
			return
		end
		if not isFull360 then
			local dot = (dx / dist) * fwdX + (dz / dist) * fwdZ
			if dot < minCos then
				return
			end
		end
		table.insert(candidates, {
			Id = id,
			X = x,
			Z = z,
			Radius = radius,
			Dist = dist,
			Kind = kind,
			Color = color,
			Label = label,
		})
	end

	local worldCircles = RouteCourse.GetWorldObstacles()
	for _, obs in ipairs(worldCircles) do
		local isBlockade = (obs :: any).Kind == "Blockade" or string.sub(obs.Id, 1, 8) == "Blockade"
		if isBlockade then
			consider(obs.Id, obs.X, obs.Z, obs.Radius, "Blockade", Color3.fromRGB(255, 138, 42), "BLOCKADE")
		else
			consider(obs.Id, obs.X, obs.Z, obs.Radius, "Obstacle", Color3.fromRGB(255, 204, 72), "REEF")
		end
	end

	local ocRef = Workspace:FindFirstChild(ShipConfig.OceanFolderName)
	local minesFolder = if ocRef then ocRef:FindFirstChild("SeaMines") else nil
	for _, mine in ipairs(RouteCourse.GetActiveSeaMines()) do
		local mInst = if minesFolder then minesFolder:FindFirstChild(mine.Id) else nil
		if mInst and mInst:GetAttribute("VS08_Detonated") ~= true then
			consider(mine.Id, mine.X, mine.Z, mine.Radius, "Mine", Color3.fromRGB(255, 64, 76), "SEA MINE")
		end
	end

	if opts.RevealHotspots then
		local hsJson = ReplicatedStorage:GetAttribute("STS_ActiveHotspotsJson")
		if type(hsJson) == "string" and hsJson ~= "" then
			local ok, decoded = pcall(function()
				return HttpService:JSONDecode(hsJson)
			end)
			if ok and type(decoded) == "table" then
				for _, hs in ipairs(decoded) do
					if type(hs) == "table" and type(hs.X) == "number" and type(hs.Z) == "number" then
						consider(
							tostring(hs.Id or "Hotspot"),
							hs.X,
							hs.Z,
							tonumber(hs.Radius) or 28,
							"Hotspot",
							Color3.fromRGB(0, 240, 255),
							"HOTSPOT"
						)
					end
				end
			end
		end
	end

	table.sort(candidates, function(a, b)
		return a.Dist < b.Dist
	end)

	local hlUsed = 0
	local markerLimit = math.min(#candidates, 14)
	for i = 1, markerLimit do
		local cand = candidates[i]
		spawnDiegeticMarker(cand, duration)
		if hlUsed < maxHl then
			local adornee = findVisualAdornee(cand.Id, cand.Kind)
			if adornee then
				pushHighlight(adornee, cand.Color, duration)
				hlUsed += 1
			end
		end
	end
end

return FlareSpotter
