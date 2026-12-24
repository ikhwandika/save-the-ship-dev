--!strict
-- LobbyFishingClient (V2.4.2B): Lightweight Lobby-only (No-Cast Total) fishing showcase & economy UI.
-- Drives Merchant, SellToss, HeldTag, FishBody alive wiggle on VantaFishHeld, compact FISH BAG / RODS / SIMPAN
-- HUD buttons, and full Vanta FishingKit via BagUI (zero generic modals).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FishingShared = Shared:WaitForChild("Fishing")

local FishCatalog = require(Shared:WaitForChild("FishCatalog"))
local UIManager = require(Shared:WaitForChild("UIManager"))
local UITheme = require(Shared:WaitForChild("UITheme"))

local BagUI = require(FishingShared:WaitForChild("BagUI"))
local FishBody = require(FishingShared:WaitForChild("FishBody"))
local FishingSfx = require(FishingShared:WaitForChild("Sfx"))
local HeldTag = require(FishingShared:WaitForChild("HeldTag"))
local Merchant = require(FishingShared:WaitForChild("Merchant"))
local SellToss = require(FishingShared:WaitForChild("SellToss"))
local WaterFx = require(FishingShared:WaitForChild("WaterFx"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local fxRemote = remotes:WaitForChild("STS_FishingFX", 15) :: RemoteEvent?
local fishActRemote = remotes:WaitForChild("STS_LobbyFishAction", 15) :: RemoteEvent?
local shopEvent = remotes:WaitForChild("STS_LobbyShopEvent", 15) :: RemoteEvent?
local profSyncRemote = remotes:WaitForChild("STS_ProfileFishingSync", 15) :: RemoteEvent?

local fxFolder = Workspace:FindFirstChild("LobbyFishingFX")
if not fxFolder then
	local f = Instance.new("Folder")
	f.Name = "LobbyFishingFX"
	f.Parent = Workspace
	fxFolder = f
end

FishingSfx.start(fxFolder :: Instance)
WaterFx.start(fxFolder :: Instance)
HeldTag.start()
Merchant.start()
SellToss.start(fxFolder :: Instance)
BagUI.start({ IsLobby = true })

-- Dedicated lightweight ScreenGui for Lobby Fishing HUD buttons (667x375 safe)
local lobbyHud = Instance.new("ScreenGui")
lobbyHud.Name = "STS_LobbyFishingHUD"
lobbyHud.ResetOnSpawn = false
lobbyHud.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
lobbyHud.Parent = playerGui
UIManager.RegisterScreenGui(lobbyHud)
UIManager.OnModalStateChanged(function(isOpen: boolean)
	lobbyHud.Enabled = not isOpen
end)

local bagBtn = Instance.new("TextButton")
bagBtn.Name = "Btn_LobbyFishBag"
bagBtn.AnchorPoint = Vector2.new(0.5, 1)
bagBtn.Position = UDim2.new(0.5, -52, 1, -12)
bagBtn.Size = UDim2.fromOffset(118, 40)
bagBtn.BackgroundColor3 = UITheme.Colors.PanelBody
bagBtn.Font = UITheme.Fonts.Display
bagBtn.TextSize = 13
bagBtn.TextColor3 = UITheme.Colors.GoldTrim
bagBtn.Text = "FISH BAG (0)"
bagBtn.Parent = lobbyHud
Instance.new("UICorner", bagBtn).CornerRadius = UDim.new(0, 10)
local bStroke = Instance.new("UIStroke", bagBtn)
bStroke.Color = UITheme.Colors.GoldTrim
bStroke.Thickness = 2.5
bagBtn.MouseButton1Click:Connect(function()
	BagUI.openBag()
end)

local rodsBtn = Instance.new("TextButton")
rodsBtn.Name = "Btn_LobbyRods"
rodsBtn.AnchorPoint = Vector2.new(0.5, 1)
rodsBtn.Position = UDim2.new(0.5, 58, 1, -12)
rodsBtn.Size = UDim2.fromOffset(88, 40)
rodsBtn.BackgroundColor3 = UITheme.Colors.PanelBody
rodsBtn.Font = UITheme.Fonts.Display
rodsBtn.TextSize = 13
rodsBtn.TextColor3 = Color3.fromRGB(162, 224, 255)
rodsBtn.Text = "RODS"
rodsBtn.Parent = lobbyHud
Instance.new("UICorner", rodsBtn).CornerRadius = UDim.new(0, 10)
local rStroke = Instance.new("UIStroke", rodsBtn)
rStroke.Color = Color3.fromRGB(120, 198, 255)
rStroke.Thickness = 2.5
rodsBtn.MouseButton1Click:Connect(function()
	BagUI.openRods()
end)

local simpanBtn = Instance.new("TextButton")
simpanBtn.Name = "Btn_LobbySimpan"
simpanBtn.AnchorPoint = Vector2.new(0.5, 1)
simpanBtn.Position = UDim2.new(0.5, 0, 1, -58)
simpanBtn.Size = UDim2.fromOffset(110, 32)
simpanBtn.BackgroundColor3 = UITheme.Colors.GlossOrangeBot
simpanBtn.Font = UITheme.Fonts.Display
simpanBtn.TextSize = 13
simpanBtn.TextColor3 = Color3.new(1, 1, 1)
simpanBtn.Text = "SIMPAN"
simpanBtn.Visible = false
simpanBtn.Parent = lobbyHud
Instance.new("UICorner", simpanBtn).CornerRadius = UDim.new(0, 8)
simpanBtn.MouseButton1Click:Connect(function()
	if fishActRemote then
		fishActRemote:FireServer("StoreFish")
	end
end)

if shopEvent then
	shopEvent.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" then
			return
		end
		if payload.Action == "OpenMerchant" then
			BagUI.openMerchantTalk()
		elseif payload.Action == "OpenRodShop" then
			BagUI.openRods()
		end
	end)
end

if profSyncRemote then
	profSyncRemote.OnClientEvent:Connect(function(payload: any)
		if type(payload) == "table" and type(payload.FishInventory) == "table" then
			bagBtn.Text = string.format("FISH BAG (%d)", #payload.FishInventory)
		end
	end)
end

if fxRemote then
	fxRemote.OnClientEvent:Connect(function(payload: any)
		if type(payload) == "table" and payload.Action == "SellToss" and typeof(payload.Player) == "Instance" and payload.Player:IsA("Player") then
			SellToss.play(payload.Player, payload.Fish)
		end
	end)
end

-- Lightweight alive wiggle on held fish in Lobby
local heldRigs: { [Tool]: { handle: BasePart, rig: FishBody.Rig } } = {}
local function trackHeld(inst: Instance)
	if not inst:IsA("Tool") or heldRigs[inst] then
		return
	end
	local function tryBind()
		local h = inst:FindFirstChild("Handle")
		if heldRigs[inst] or not (h and h:IsA("BasePart")) then
			return
		end
		local rarity = tostring(inst:GetAttribute("Rarity") or "Common")
		local order = (FishCatalog.RarityOrder :: any)[rarity] or 1
		local rig = FishBody.new(h, order, 1)
		if rig then
			heldRigs[inst] = { handle = h, rig = rig }
		end
	end
	inst.ChildAdded:Connect(function(ch)
		if ch.Name == "Handle" then
			tryBind()
		end
	end)
	inst.Destroying:Connect(function()
		heldRigs[inst] = nil
	end)
	tryBind()
end
for _, inst in ipairs(CollectionService:GetTagged("VantaFishHeld")) do
	trackHeld(inst)
end
CollectionService:GetInstanceAddedSignal("VantaFishHeld"):Connect(trackHeld)

RunService.RenderStepped:Connect(function(dt: number)
	local char = localPlayer.Character
	local holdingMyFish = false
	if char then
		for _, ch in ipairs(char:GetChildren()) do
			if ch:IsA("Tool") and ch:HasTag("VantaFishHeld") then
				holdingMyFish = true
				break
			end
		end
	end
	simpanBtn.Visible = holdingMyFish
	for tool, entry in pairs(heldRigs) do
		if not tool.Parent or not entry.handle.Parent then
			heldRigs[tool] = nil
		elseif tool.Parent:FindFirstChildOfClass("Humanoid") then
			local pitch, yaw, roll = entry.handle.CFrame:ToEulerAnglesYXZ()
			FishBody.swim(entry.rig, dt, os.clock() * 4.2, 0.35, true)
			FishBody.pose(entry.rig, dt, yaw, pitch, roll)
		end
	end
end)
