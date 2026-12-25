--!strict
-- LobbyFishingClient (AR-8): Thin Lobby Tutorial Pond (2A) HUD adapter over Shared/Fishing/FishingClientCore.

local Controller = {}
local _started = false

function Controller.Start()
	if _started then
		return
	end
	_started = true

	local CollectionService = game:GetService("CollectionService")
	local ContextActionService = game:GetService("ContextActionService")
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")

	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local Core = Shared:WaitForChild("Core")
	local UI = Shared:WaitForChild("UI")
	local FishingShared = Shared:WaitForChild("Fishing")

	local Net = require(Core:WaitForChild("Net"))
	local UIManager = require(UI:WaitForChild("UIManager"))
	local BagUI = require(FishingShared:WaitForChild("BagUI"))
	local Device = require(FishingShared:WaitForChild("Device"))
	local FishingClientCore = require(FishingShared:WaitForChild("FishingClientCore"))
	local FishingConfig = require(FishingShared:WaitForChild("FishingConfig"))

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local fishActRemote = Net.TryGetEvent(Net.Events.STS_LobbyFishAction, 15)
	local shopEvent = Net.TryGetEvent(Net.Events.STS_LobbyShopEvent, 15)
	local profSyncRemote = Net.TryGetEvent(Net.Events.STS_ProfileFishingSync, 15)

	local lobbyHudInst = playerGui:WaitForChild("STS_LobbyFishingHUD", 15)
	if not (lobbyHudInst and lobbyHudInst:IsA("ScreenGui")) then
		warn("[LobbyFishingClient] Missing STS_LobbyFishingHUD in StarterGui; aborting.")
		return
	end
	local lobbyHud = lobbyHudInst
	UIManager.RegisterScreenGui(lobbyHud)

	local rodBtn = lobbyHud:WaitForChild("Btn_LobbyRod") :: TextButton
	local bagBtn = lobbyHud:WaitForChild("Btn_LobbyFishBag") :: TextButton
	local rodsBtn = lobbyHud:WaitForChild("Btn_LobbyRods") :: TextButton
	local simpanBtn = lobbyHud:WaitForChild("Btn_LobbySimpan") :: TextButton
	local castBtn = lobbyHud:WaitForChild("Btn_LobbyCast") :: TextButton
	simpanBtn.Visible = false
	castBtn.Visible = false

	local function overPondWater(pos: Vector3): boolean
		for _, inst in ipairs(CollectionService:GetTagged("FishingWater")) do
			if inst:IsA("BasePart") and inst:IsDescendantOf(Workspace) then
				local lp = inst.CFrame:PointToObjectSpace(pos)
				if math.abs(lp.X) <= (inst.Size.X * 0.5 + 3.0) and math.abs(lp.Z) <= (inst.Size.Z * 0.5 + 3.0) then
					return true
				end
			end
		end
		return false
	end

	local function findPondAimWaterPos(power: number?): Vector3?
		local char = localPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then
			return nil
		end

		local pondParts = {}
		for _, inst in ipairs(CollectionService:GetTagged("FishingWater")) do
			if inst:IsA("BasePart") and inst:IsDescendantOf(Workspace) then
				table.insert(pondParts, inst)
			end
		end
		if #pondParts == 0 then
			return nil
		end

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = pondParts

		local cam = Workspace.CurrentCamera
		if cam and Device.now() ~= "Touch" then
			local mouseLoc = UserInputService:GetMouseLocation()
			local unit = cam:ViewportPointToRay(mouseLoc.X, mouseLoc.Y)
			local hit = Workspace:Raycast(unit.Origin, unit.Direction * 120, params)
			if hit and (hit.Position - hrp.Position).Magnitude <= FishingConfig.Cast.MaxDistance + 12 then
				return hit.Position
			end
		end

		local pwr = math.clamp(power or 0.5, 0, 1)
		local targetDist = FishingConfig.Cast.MinDistance + (FishingConfig.Cast.MaxDistance - FishingConfig.Cast.MinDistance) * pwr
		local fwd = hrp.CFrame.LookVector
		local flatFwd = Vector3.new(fwd.X, 0, fwd.Z)
		flatFwd = if flatFwd.Magnitude > 1e-3 then flatFwd.Unit else -Vector3.zAxis
		for _, distTry in ipairs({ targetDist, targetDist * 0.65, 16 }) do
			local probe = hrp.Position + flatFwd * distTry + Vector3.new(0, 8, 0)
			local hit = Workspace:Raycast(probe, Vector3.new(0, -20, 0), params)
			if hit then
				return hit.Position
			end
		end

		local pond = pondParts[1]
		if (pond.Position - hrp.Position).Magnitude <= FishingConfig.Cast.MaxDistance + 18 then
			return pond.Position
		end
		return nil
	end

	-- Event-driven held fish tracking (avoids per-frame char:GetChildren() scan)
	local holdingMyFish = false
	local heldCharConns: { RBXScriptConnection } = {}

	local function recomputeHeldFish(char: Model?)
		holdingMyFish = false
		if not char then
			return
		end
		for _, ch in ipairs(char:GetChildren()) do
			if ch:IsA("Tool") and ch:HasTag("VantaFishHeld") then
				holdingMyFish = true
				break
			end
		end
	end

	local function bindHeldFishChar(char: Model)
		for _, c in ipairs(heldCharConns) do
			c:Disconnect()
		end
		table.clear(heldCharConns)
		recomputeHeldFish(char)
		table.insert(heldCharConns, char.ChildAdded:Connect(function(ch)
			if ch:IsA("Tool") and ch:HasTag("VantaFishHeld") then
				holdingMyFish = true
			end
		end))
		table.insert(heldCharConns, char.ChildRemoved:Connect(function(ch)
			if ch:IsA("Tool") and ch:HasTag("VantaFishHeld") then
				recomputeHeldFish(char)
			end
		end))
	end

	if localPlayer.Character then
		bindHeldFishChar(localPlayer.Character)
	end
	localPlayer.CharacterAdded:Connect(bindHeldFishChar)

	local core = FishingClientCore.Start({
		IsLobby = true,
		ActionRemoteName = Net.Events.STS_LobbyFishAction,
		FXFolderName = "LobbyFishingFX",
		UseShipSpace = false,
		EnableTouchDragCast = false,
		OverWater = overPondWater,
		FindAimWaterPos = findPondAimWaterPos,
		CanAcceptInput = function(): boolean
			return localPlayer:GetAttribute("STS_InBerth") ~= true
				and localPlayer:GetAttribute("STS_Launching") ~= true
				and not UIManager.IsAnyModalOpen()
		end,
		OnRenderFrame = function(myRod: any?, isCharging: boolean)
			simpanBtn.Visible = holdingMyFish
			rodBtn.BackgroundColor3 = if myRod then Color3.fromRGB(38, 168, 118) else Color3.fromRGB(28, 86, 128)
			if Device.now() == "Touch" and myRod and not UIManager.IsAnyModalOpen() then
				castBtn.Visible = true
				castBtn.Text = if myRod.phase == "Reel" then "TAP!" elseif isCharging then "RELEASE" else "CAST"
			else
				castBtn.Visible = false
			end
		end,
	})

	core.BindCastButton(castBtn)

	rodBtn.Activated:Connect(function()
		if fishActRemote then
			fishActRemote:FireServer("ToggleRod")
		end
	end)
	bagBtn.Activated:Connect(function()
		BagUI.openBag()
	end)
	rodsBtn.Activated:Connect(function()
		BagUI.openRods()
	end)
	simpanBtn.Activated:Connect(function()
		if fishActRemote then
			fishActRemote:FireServer("StoreFish")
		end
	end)

	ContextActionService:BindAction("LobbyToggleRod", function(_, state)
		if state == Enum.UserInputState.Begin and not UIManager.IsAnyModalOpen() and not UserInputService:GetFocusedTextBox() then
			if fishActRemote then
				fishActRemote:FireServer("ToggleRod")
			end
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.Three)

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

	local function refreshBagCountFromAttr()
		local cnt = tonumber(localPlayer:GetAttribute("STS_FishCount"))
		if cnt ~= nil then
			bagBtn.Text = string.format("BAG (%d)", math.max(0, math.floor(cnt)))
		end
	end
	refreshBagCountFromAttr()
	localPlayer:GetAttributeChangedSignal("STS_FishCount"):Connect(refreshBagCountFromAttr)

	if profSyncRemote then
		profSyncRemote.OnClientEvent:Connect(function(payload: any)
			if type(payload) == "table" and type(payload.FishInventory) == "table" then
				bagBtn.Text = string.format("BAG (%d)", #payload.FishInventory)
			end
		end)
	end
end

return Controller
