--!strict
-- LobbyClient (VS-09): Clean RoomHUD (only visible inside transparent ZoneBox),
-- Captain controls (Difficulty, MaxPlayers 1-6, Invite, Depart Now), StatusToast,
-- InviteToast, RejoinBanner, Group/Code modal, and Roles modal.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlaceConfig = require(Shared:WaitForChild("PlaceConfig"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local partyRemote = remotes:WaitForChild("VS09_PartyAction") :: RemoteEvent
local queueRemote = remotes:WaitForChild("VS09_BerthQueue") :: RemoteEvent
local rejoinRemote = remotes:WaitForChild("VS09_RejoinVoyage") :: RemoteEvent
local codeRemote = remotes:WaitForChild("VS09_RedeemCode") :: RemoteEvent

local hudInst = playerGui:WaitForChild("VS09_LobbyHUD", 15)
if not (hudInst and hudInst:IsA("ScreenGui")) then
	warn("[LobbyClient] Missing VS09_LobbyHUD; aborting UI bind.")
	return
end
local hud = hudInst
local roomPanel = hud:WaitForChild("RoomPanel") :: Frame
local roomScale = roomPanel:FindFirstChildOfClass("UIScale") :: UIScale?
local roomTitle = roomPanel:WaitForChild("RoomTitle") :: TextLabel
local membersLbl = roomPanel:WaitForChild("MembersList") :: TextLabel
local diffBtn = roomPanel:WaitForChild("Btn_Difficulty") :: TextButton
local maxBtn = roomPanel:WaitForChild("Btn_MaxPlayers") :: TextButton
local inviteBtn = roomPanel:WaitForChild("Btn_Invite") :: TextButton
local departBtn = roomPanel:WaitForChild("Btn_DepartNow") :: TextButton
local leaveBtn = roomPanel:WaitForChild("Btn_Leave") :: TextButton

local statusToast = hud:WaitForChild("StatusToast") :: Frame
local statusText = statusToast:WaitForChild("StatusText") :: TextLabel

local invToast = hud:WaitForChild("InviteToast") :: Frame
local invText = invToast:WaitForChild("InviteText") :: TextLabel
local invAccept = invToast:WaitForChild("Btn_Accept") :: TextButton
local invDecline = invToast:WaitForChild("Btn_Decline") :: TextButton

local rejoinBanner = hud:WaitForChild("RejoinBanner") :: Frame
local rejoinBtn = rejoinBanner:WaitForChild("Btn_Rejoin") :: TextButton

local codeModal = hud:WaitForChild("CodeModal") :: Frame
local codeInput = codeModal:WaitForChild("CodeInput") :: TextBox
local codeVerify = codeModal:WaitForChild("Btn_VerifyGroup") :: TextButton
local codeSubmit = codeModal:WaitForChild("Btn_Submit") :: TextButton
local codeClose = codeModal:WaitForChild("Btn_Close") :: TextButton
local codeStatus = codeModal:WaitForChild("StatusText") :: TextLabel

local invModal = hud:WaitForChild("CrewInviteModal") :: Frame
local invScroll = invModal:WaitForChild("PlayerList") :: ScrollingFrame
local invFriendsBtn = invModal:WaitForChild("Btn_RobloxFriends") :: TextButton
local invCloseBtn = invModal:WaitForChild("Btn_CloseInvite") :: TextButton

local rolesModal = hud:WaitForChild("RolesModal") :: Frame
local rolesCloseBtn = rolesModal:WaitForChild("Btn_CloseRoles") :: TextButton

local currentDiffIdx = 1
local currentMaxPlayers = PlaceConfig.MaxPartySize
local currentKind = "Solo"
local isCaptain = true
local pendingInvite = false

local function popShow(frame: Frame, sc: UIScale?)
	local wasVisible = frame.Visible
	frame.Visible = true
	if not wasVisible and sc and not GuiService.ReducedMotionEnabled then
		sc.Scale = 0.84
		TweenService:Create(sc, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	elseif sc then
		sc.Scale = 1
	end
end

local function rebuildInviteList()
	for _, c in ipairs(invScroll:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	local others = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= localPlayer then
			others += 1
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 34)
			row.BackgroundColor3 = Color3.fromRGB(28, 40, 58)
			row.BorderSizePixel = 0
			local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0, 7); rc.Parent = row
			row.Parent = invScroll

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -86, 1, 0); lbl.Position = UDim2.fromOffset(8, 0)
			lbl.BackgroundTransparency = 1; lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 13
			lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.TextColor3 = Color3.new(1, 1, 1)
			lbl.Text = p.DisplayName; lbl.Parent = row

			local btn = Instance.new("TextButton")
			btn.Size = UDim2.fromOffset(72, 26); btn.Position = UDim2.new(1, -78, 0, 4)
			btn.BackgroundColor3 = Color3.fromRGB(46, 174, 96); btn.BorderSizePixel = 0
			btn.Font = Enum.Font.FredokaOne; btn.TextSize = 12; btn.TextColor3 = Color3.new(1, 1, 1)
			btn.Text = "INVITE"
			local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 6); bc.Parent = btn
			btn.Parent = row

			btn.Activated:Connect(function()
				btn.Text = "SENT!"
				btn.BackgroundColor3 = Color3.fromRGB(80, 102, 132)
				partyRemote:FireServer({ Action = "InvitePlayer", TargetUserId = p.UserId })
			end)
		end
	end
	if others == 0 then
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 42); row.BackgroundTransparency = 1; row.Parent = invScroll
		local empty = Instance.new("TextLabel")
		empty.Size = UDim2.fromScale(1, 1); empty.BackgroundTransparency = 1
		empty.Font = Enum.Font.GothamBold; empty.TextSize = 12; empty.TextWrapped = true
		empty.TextColor3 = Color3.fromRGB(168, 190, 218)
		empty.Text = "No other players in this Lobby server yet.\nUse Invite Roblox Friends below!"
		empty.Parent = row
	end
end

diffBtn.Activated:Connect(function()
	if not isCaptain then return end
	currentDiffIdx = (currentDiffIdx % #PlaceConfig.Difficulties) + 1
	local diff = PlaceConfig.Difficulties[currentDiffIdx]
	queueRemote:FireServer({ Action = "SetDifficulty", Difficulty = diff })
end)

maxBtn.Activated:Connect(function()
	if not isCaptain or currentKind ~= "Party" then return end
	local nextMax = (currentMaxPlayers % PlaceConfig.MaxPartySize) + 1
	queueRemote:FireServer({ Action = "SetMaxPlayers", MaxPlayers = nextMax })
end)

inviteBtn.Activated:Connect(function()
	if not isCaptain or currentKind ~= "Party" then return end
	rebuildInviteList()
	invModal.Visible = not invModal.Visible
end)

invFriendsBtn.Activated:Connect(function()
	pcall(function()
		SocialService:PromptGameInvite(localPlayer)
	end)
end)

invCloseBtn.Activated:Connect(function()
	invModal.Visible = false
end)

departBtn.Activated:Connect(function()
	if isCaptain then
		queueRemote:FireServer({ Action = "DepartNow" })
	end
end)

leaveBtn.Activated:Connect(function()
	queueRemote:FireServer({ Action = "Leave" })
end)

invAccept.Activated:Connect(function()
	if pendingInvite then
		partyRemote:FireServer({ Action = "AcceptInvite" })
	end
	pendingInvite = false
	invToast.Visible = false
end)

invDecline.Activated:Connect(function()
	partyRemote:FireServer({ Action = "DeclineInvite" })
	pendingInvite = false
	invToast.Visible = false
end)

rejoinBtn.Activated:Connect(function()
	rejoinRemote:FireServer()
end)

codeVerify.Activated:Connect(function()
	codeRemote:FireServer({ Action = "VerifyGroup" })
end)

codeSubmit.Activated:Connect(function()
	codeRemote:FireServer({ Action = "Redeem", Code = codeInput.Text })
end)

codeClose.Activated:Connect(function()
	codeModal.Visible = false
end)

rolesCloseBtn.Activated:Connect(function()
	rolesModal.Visible = false
end)

task.spawn(function()
	local stands = Workspace:WaitForChild("LobbyStands", 10)
	local htp = if stands then stands:FindFirstChild("Stand_HowToPlay") else nil
	local pr = if htp then htp:FindFirstChildOfClass("ProximityPrompt") or htp:FindFirstChild("StandPrompt", true) :: ProximityPrompt? else nil
	if pr and pr:IsA("ProximityPrompt") then
		pr.Triggered:Connect(function()
			rolesModal.Visible = true
		end)
	end
end)

partyRemote.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end
	if payload.Action == "InviteReceived" then
		pendingInvite = true
		invText.Text = string.format("CAPTAIN %s INVITED YOU TO PARTY!", string.upper(tostring(payload.FromName or "CREW")))
		invToast.Visible = true
	end
end)

queueRemote.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end
	if payload.Action == "RoomState" then
		if not payload.Active then
			roomPanel.Visible = false
			invModal.Visible = false
			return
		end
		popShow(roomPanel, roomScale)
		currentKind = tostring(payload.Kind or "Solo")
		isCaptain = (payload.IsCaptain == true)
		currentMaxPlayers = tonumber(payload.MaxPlayers) or 6

		local diff = tostring(payload.Difficulty or "Normal")
		for i, d in ipairs(PlaceConfig.Difficulties) do
			if d == diff then
				currentDiffIdx = i
				break
			end
		end

		local title = tostring(payload.Title or "DEPART")
		local count = tonumber(payload.Count) or 1
		local cd = tonumber(payload.Countdown) or 0
		if payload.Launching then
			roomTitle.Text = string.format("%s • DEPARTING...", title)
		elseif currentKind == "Solo" then
			roomTitle.Text = string.format("SOLO 1/1 • DEPARTING IN %ds", cd)
		else
			roomTitle.Text = string.format("%s (%d/%d) • DEPARTING IN %ds", title, count, currentMaxPlayers, cd)
		end

		local lines = {}
		if type(payload.Members) == "table" then
			for _, m in ipairs(payload.Members) do
				table.insert(lines, string.format("%s %s", if m.IsCaptain then "★ [CAPTAIN]" else "•", tostring(m.DisplayName)))
			end
		end
		membersLbl.Text = table.concat(lines, "   ")

		diffBtn.Text = "MODE: " .. string.upper(diff)
		diffBtn.Active = isCaptain
		maxBtn.Visible = (currentKind == "Party")
		maxBtn.Text = string.format("MAX: %dP", currentMaxPlayers)
		maxBtn.Active = isCaptain
		inviteBtn.Visible = (currentKind == "Party" and isCaptain)
		departBtn.Visible = (isCaptain and payload.Launching ~= true)
		leaveBtn.Visible = (payload.Launching ~= true)

	elseif payload.Action == "TeleportStatus" then
		statusToast.Visible = true
		statusText.Text = tostring(payload.Message or "BOARDING...")
		if payload.Done then
			task.delay(2.5, function()
				statusToast.Visible = false
			end)
		end
	end
end)

rejoinRemote.OnClientEvent:Connect(function(payload)
	if type(payload) == "table" and payload.Action == "OfferRejoin" then
		rejoinBanner.Visible = true
	end
end)

codeRemote.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end
	if payload.Action == "OpenModal" then
		codeStatus.TextColor3 = Color3.fromRGB(205, 224, 245)
		codeStatus.Text = "Try: MAYDAY2026, SAILOR, KRAKEN"
		codeModal.Visible = true
	elseif payload.Action == "Result" then
		codeStatus.Text = tostring(payload.Message or "")
		codeStatus.TextColor3 = if payload.Ok then Color3.fromRGB(92, 236, 134) else Color3.fromRGB(255, 110, 110)
	end
end)
