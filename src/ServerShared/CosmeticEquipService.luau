--!strict
-- CosmeticEquipService (Server-Only, Step 9.5):
--   * Equips lightweight 3D hats (SailorCap, PirateBandana, GrandAdmiralHat) from STS_EquippedHat.
--   * Attaches gold [CAPTAIN] overhead tag from GP_VIPCaptain in both Lobby & Gameplay.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CosmeticEquipService = {}

local _initialized = false

local function getCosmeticsFolder(): Folder?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local cosm = if assets then assets:FindFirstChild("Cosmetics") else nil
	return if cosm and cosm:IsA("Folder") then cosm else nil
end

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

	local cosm = getCosmeticsFolder()
	local hats = if cosm then cosm:FindFirstChild("Hats") else nil
	local tpl = if hats then hats:FindFirstChild(hatId) else nil
	if not (tpl and tpl:IsA("Model")) then
		warn(string.format("[CosmeticEquipService] Missing hat template ReplicatedStorage.Assets.Cosmetics.Hats.%s", hatId))
		return
	end

	local model = tpl:Clone()
	model.Name = "STS_EquippedHatModel"
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
		end
	end

	local base = model.PrimaryPart or model:FindFirstChild("HatBase") :: BasePart? or model:FindFirstChildWhichIsA("BasePart")
	if not (base and base:IsA("BasePart")) then
		model:Destroy()
		warn(string.format("[CosmeticEquipService] Hat template '%s' has no BasePart.", hatId))
		return
	end

	local rawOffset = model:GetAttribute("HeadOffset")
	local offsetCF = if typeof(rawOffset) == "CFrame"
		then rawOffset
		elseif typeof(rawOffset) == "Vector3" then CFrame.new(rawOffset)
		else CFrame.new(0, 0.6, 0)

	model:PivotTo(head.CFrame * offsetCF)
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

	local cosm = getCosmeticsFolder()
	local tpl = if cosm then cosm:FindFirstChild("VIPCaptainTag") else nil
	if not (tpl and tpl:IsA("BillboardGui")) then
		warn("[CosmeticEquipService] Missing template ReplicatedStorage.Assets.Cosmetics.VIPCaptainTag")
		return
	end
	local bb = tpl:Clone()
	bb.Name = "STS_VIPCaptainTag"
	bb.Parent = head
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
