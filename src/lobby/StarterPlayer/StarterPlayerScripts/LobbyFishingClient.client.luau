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

-- Bind Studio-authored STS_LobbyFishingHUD (zero procedural UI)
local lobbyHudInst = playerGui:WaitForChild("STS_LobbyFishingHUD", 15)
if not (lobbyHudInst and lobbyHudInst:IsA("ScreenGui")) then
	warn("[LobbyFishingClient] Missing STS_LobbyFishingHUD in StarterGui; aborting.")
	return
end
local lobbyHud = lobbyHudInst
UIManager.RegisterScreenGui(lobbyHud)
UIManager.OnModalStateChanged(function(isOpen: boolean)
	lobbyHud.Enabled = not isOpen
end)

local bagBtn = lobbyHud:WaitForChild("Btn_LobbyFishBag") :: TextButton
bagBtn.MouseButton1Click:Connect(function()
	BagUI.openBag()
end)

local rodsBtn = lobbyHud:WaitForChild("Btn_LobbyRods") :: TextButton
rodsBtn.MouseButton1Click:Connect(function()
	BagUI.openRods()
end)

local simpanBtn = lobbyHud:WaitForChild("Btn_LobbySimpan") :: TextButton
simpanBtn.Visible = false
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
