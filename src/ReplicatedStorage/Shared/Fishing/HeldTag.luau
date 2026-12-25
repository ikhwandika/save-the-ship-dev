--!strict
-- HeldTag (V2.4.2A): Exact Vanta Client/HeldTag adapted to FishingConfig + FishCatalog + StarterGui.FishingHeld.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Shared = script.Parent.Parent
local FishCatalog = require(Shared:WaitForChild("Config"):WaitForChild("FishCatalog"))
local Config = require(script.Parent:WaitForChild("FishingConfig"))

local HeldTag = {}

local TAG = "VantaFishHeld"
local IN = 0.16

local plr = Players.LocalPlayer
local live: { [Instance]: BillboardGui } = {}

local function off(tool: Instance)
	local tag = live[tool]
	if tag then
		live[tool] = nil
		tag:Destroy()
	end
end

local function fadeIn(o: Instance)
	local info = TweenInfo.new(IN, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if o:IsA("TextLabel") then
		local rest = o.TextTransparency
		o.TextTransparency = 1
		TweenService:Create(o, info, { TextTransparency = rest }):Play()
	elseif o:IsA("UIStroke") then
		local rest = o.Transparency
		o.Transparency = 1
		TweenService:Create(o, info, { Transparency = rest }):Play()
	end
end

local function on(tool: Instance)
	local holder = tool.Parent
	local handle = tool:FindFirstChild("Handle")
	local pg = plr:FindFirstChildOfClass("PlayerGui")
	local template = pg and pg:FindFirstChild("FishingHeld")
	if live[tool] or not holder or not holder:FindFirstChildOfClass("Humanoid") or not handle or not handle:IsA("BasePart") then
		return
	end
	if not template or not template:IsA("BillboardGui") then
		return
	end
	local speciesId = tostring(tool:GetAttribute("SpeciesId") or tool.Name)
	local fish = FishCatalog.Get(speciesId)
	local displayName = if fish then fish.DisplayName else speciesId
	if tool:GetAttribute("IsGiant") == true then
		displayName = "GIANT " .. displayName
	end

	local tag = template:Clone()
	tag.Name = "FishingHeldLive"
	local nameLbl, rarityLbl = tag:FindFirstChild("FishName"), tag:FindFirstChild("Rarity")
	if nameLbl and nameLbl:IsA("TextLabel") then
		local format = nameLbl:GetAttribute("Format")
		nameLbl.Text = if typeof(format) == "string" then string.format(format, displayName) else displayName
	end
	if rarityLbl and rarityLbl:IsA("TextLabel") then
		rarityLbl.Visible = fish ~= nil
		if fish then
			rarityLbl.Text = fish.Rarity
			local meta = (FishCatalog.RarityMeta :: any)[fish.Rarity]
			rarityLbl.TextColor3 = if meta then meta.Color else Color3.new(1, 1, 1)
		end
	end
	for _, d in ipairs(tag:GetDescendants()) do
		fadeIn(d)
	end
	tag.Adornee = handle
	tag.Enabled = true
	tag.Parent = pg
	live[tool] = tag
end

local conns: { [Instance]: RBXScriptConnection } = {}

local function watch(tool: Instance)
	if conns[tool] then
		conns[tool]:Disconnect()
	end
	local function check()
		if tool.Parent and tool.Parent:FindFirstChildOfClass("Humanoid") then
			on(tool)
		else
			off(tool)
		end
	end
	conns[tool] = tool.AncestryChanged:Connect(check)
	task.spawn(function()
		tool:WaitForChild("Handle", 5)
		if not conns[tool] or not tool:HasTag(TAG) then
			return
		end
		check()
	end)
end

function HeldTag.start()
	if not Config.Bag.HeldTag then
		return
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(watch)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(tool: Instance)
		if conns[tool] then
			conns[tool]:Disconnect()
			conns[tool] = nil
		end
		off(tool)
	end)
	for _, tool in ipairs(CollectionService:GetTagged(TAG)) do
		watch(tool)
	end
end

return HeldTag
