--!strict
-- FishLook (V2.2): Real Vanta fish model scaling (MODEL_LENGTH = 2) wired to FishCatalog + ReplicatedStorage.Assets.Fishing.Fish.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = script.Parent.Parent
local AssetRegistry = require(Shared:WaitForChild("Core"):WaitForChild("AssetRegistry"))
local FishCatalog = require(Shared:WaitForChild("Config"):WaitForChild("FishCatalog"))

local FishLook = {}

local MODEL_LENGTH = 2

local function fix(root: BasePart, p: BasePart)
	local w = Instance.new("Weld")
	w.C0 = root.CFrame:ToObjectSpace(p.CFrame)
	w.Part0, w.Part1 = root, p
	w.Parent = p
	p.Parent = root
end

function FishLook.getAssetsFolder(): Instance?
	return AssetRegistry.GetFolder("Assets", "Fishing")
end

function FishLook.length(weight: number, idOrName: string?): number
	local f = FishCatalog.Get(idOrName)
	if f and f.Length then
		local mid = math.sqrt(math.max(f.WeightMinKg * f.WeightMaxKg, 0.0001))
		return f.Length * math.clamp((math.max(weight, 0.0001) / mid) ^ (1 / 3), 0.6, 1.6)
	end
	return 0.9 + weight ^ 0.4 * 0.55
end

function FishLook.make(idOrName: string, color: Color3?, weight: number, assets: Instance?, lengthOverride: number?): BasePart
	local f = FishCatalog.Get(idOrName)
	local modelName = if f then f.ModelName else idOrName
	local col = color or (if f then f.Color else Color3.fromRGB(160, 180, 200))
	local rootAssets = assets or FishLook.getAssetsFolder()
	local folder = rootAssets and rootAssets:FindFirstChild("Fish")
	local custom = folder and folder:FindFirstChild(modelName)

	if custom and custom:IsA("Model") and custom.PrimaryPart then
		local m = custom:Clone()
		local targetLen = lengthOverride or FishLook.length(weight, idOrName)
		m:ScaleTo(m:GetScale() * targetLen / MODEL_LENGTH)
		local root = m.PrimaryPart :: BasePart
		if root:GetAttribute("Swim") == nil and root:FindFirstChild("S1", true) then
			root:SetAttribute("Swim", if f and (f :: any).Swim then (f :: any).Swim else "body")
		end
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") and p ~= root then
				fix(root, p)
			end
		end
		root.Parent = nil
		m:Destroy()
		return root
	end

	local len = lengthOverride or FishLook.length(weight, idOrName)
	local body = Instance.new("Part")
	body.Size = Vector3.new(len * 0.3, len * 0.42, len)
	body.Color = col
	body.Material = Enum.Material.SmoothPlastic
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.Massless = true
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = body
	local tail = Instance.new("WedgePart")
	tail.Name = "Tail"
	tail.Size = Vector3.new(0.08, len * 0.4, len * 0.32)
	tail.Color = col
	tail.CanCollide = false
	tail.CanQuery = false
	tail.CanTouch = false
	tail.Massless = true
	tail.CFrame = body.CFrame * CFrame.new(0, 0, len * 0.6) * CFrame.Angles(0, math.pi, 0)
	fix(body, tail)
	return body
end

return FishLook
