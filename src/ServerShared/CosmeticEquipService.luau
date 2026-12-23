--!strict
-- CosmeticEquipService (Server-Only, Step 9.5):
--   * Equips lightweight 3D hats (SailorCap, PirateBandana, GrandAdmiralHat) from STS_EquippedHat.
--   * Attaches gold [CAPTAIN] overhead tag from GP_VIPCaptain in both Lobby & Gameplay.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CosmeticEquipService = {}

local _initialized = false

local function clearHat(char: Model)
	local old = char:FindFirstChild("STS_EquippedHatModel")
	if old then
		old:Destroy()
	end
end

local function attachHat(player: Player, char: Model)
	clearHat(char)
	local hatId = tostring(player:GetAttribute("STS_EquippedHat") or "")
	if hatId == "" then
		return
	end
	local head = char:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end

	local model = Instance.new("Model")
	model.Name = "STS_EquippedHatModel"

	local base = Instance.new("Part")
	base.Name = "HatBase"
	base.CanCollide = false
	base.CanQuery = false
	base.CanTouch = false
	base.Massless = true
	base.Material = Enum.Material.SmoothPlastic

	if hatId == "SailorCap" then
		base.Size = Vector3.new(1.5, 0.55, 1.5)
		base.Color = Color3.fromRGB(242, 244, 248)
		base.CFrame = head.CFrame * CFrame.new(0, 0.65, 0)
		local band = Instance.new("Part")
		band.Name = "Band"
		band.Size = Vector3.new(1.56, 0.16, 1.56)
		band.Color = Color3.fromRGB(24, 52, 108)
		band.CanCollide = false; band.CanQuery = false; band.CanTouch = false; band.Massless = true
		band.CFrame = head.CFrame * CFrame.new(0, 0.45, 0)
		band.Parent = model
		local w = Instance.new("WeldConstraint"); w.Part0 = base; w.Part1 = band; w.Parent = band
	elseif hatId == "PirateBandana" then
		base.Size = Vector3.new(1.52, 0.42, 1.52)
		base.Color = Color3.fromRGB(182, 34, 42)
		base.CFrame = head.CFrame * CFrame.new(0, 0.48, 0)
	elseif hatId == "GrandAdmiralHat" then
		base.Size = Vector3.new(2.2, 0.75, 1.25)
		base.Color = Color3.fromRGB(23, 28, 52)
		base.CFrame = head.CFrame * CFrame.new(0, 0.72, 0)
		local trim = Instance.new("Part")
		trim.Name = "GoldTrim"
		trim.Size = Vector3.new(2.26, 0.16, 1.3)
		trim.Color = Color3.fromRGB(240, 170, 20)
		trim.CanCollide = false; trim.CanQuery = false; trim.CanTouch = false; trim.Massless = true
		trim.CFrame = head.CFrame * CFrame.new(0, 0.44, 0)
		trim.Parent = model
		local w = Instance.new("WeldConstraint"); w.Part0 = base; w.Part1 = trim; w.Parent = trim
	else
		model:Destroy()
		return
	end

	base.Parent = model
	model.PrimaryPart = base
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = head
	weld.Part1 = base
	weld.Parent = base
	model.Parent = char
end

local function syncVIPTag(player: Player, char: Model)
	local head = char:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local old = head:FindFirstChild("STS_VIPCaptainTag")
	if player:GetAttribute("GP_VIPCaptain") ~= true then
		if old then old:Destroy() end
		return
	end
	if old then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "STS_VIPCaptainTag"
	bb.Size = UDim2.fromOffset(140, 28)
	bb.StudsOffset = Vector3.new(0, 2.3, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 75
	bb.Parent = head

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = 15
	lbl.TextColor3 = Color3.fromRGB(240, 170, 20)
	lbl.Text = "★ [CAPTAIN]"
	lbl.Parent = bb

	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(18, 18, 18)
	st.Thickness = 2.5
	st.Parent = lbl
end

local function refreshPlayer(player: Player)
	local char = player.Character
	if not char then return end
	attachHat(player, char)
	syncVIPTag(player, char)
end

function CosmeticEquipService.Init()
	if not RunService:IsServer() or _initialized then
		return
	end
	_initialized = true

	local function hookPlayer(p: Player)
		p:GetAttributeChangedSignal("STS_EquippedHat"):Connect(function()
			refreshPlayer(p)
		end)
		p:GetAttributeChangedSignal("GP_VIPCaptain"):Connect(function()
			refreshPlayer(p)
		end)
		p.CharacterAdded:Connect(function()
			task.defer(refreshPlayer, p)
		end)
		if p.Character then
			task.defer(refreshPlayer, p)
		end
	end

	Players.PlayerAdded:Connect(hookPlayer)
	for _, p in ipairs(Players:GetPlayers()) do
		hookPlayer(p)
	end
end

return CosmeticEquipService
