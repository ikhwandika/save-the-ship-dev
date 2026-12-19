--!strict
-- LobbyClient (VS-09): Binds to physical StarterGui.VS09_LobbyHUD for Party (1-6p),
-- In-Server Crew Invites + Roblox Friends, Difficulty Selector, Berth Queue Banner,
-- Rejoin Active Voyage, Group Verify & Promo Codes, and How-To-Play Crew Roles Modal.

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

local hud = playerGui:WaitForChild("VS09_LobbyHUD", 15) :: ScreenGui
local partyPanel = hud:WaitForChild("PartyPanel") :: Frame
local partyTitle = partyPanel:WaitForChild("PartyTitle") :: TextLabel
local membersLbl = partyPanel:WaitForChild("MembersList") :: TextLabel
local diffBtn = partyPanel:WaitForChild("Btn_Difficulty") :: TextButton
local createBtn = partyPanel:WaitForChild("Btn_CreateLeave") :: TextButton
local inviteBtn = partyPanel:WaitForChild("Btn_Invite") :: TextButton
local setSailBtn = partyPanel:WaitForChild("Btn_SetSail") :: TextButton

local queueBanner = hud:WaitForChild("QueueBanner") :: Frame
local queueScale = queueBanner:FindFirstChildOfClass("UIScale") :: UIScale?
local queueText = queueBanner:WaitForChild("QueueText") :: TextLabel
local departBtn = queueBanner:WaitForChild("Btn_DepartNow") :: TextButton
local leaveQueueBtn = queueBanner:WaitForChild("Btn_LeaveQueue") :: TextButton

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
local inParty = false
local isLeader = true
local pendingInvitePartyId: string? = nil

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

local function refreshDiffButton()
	diffBtn.Text = "MODE: " .. string.upper(PlaceConfig.Difficulties[currentDiffIdx])
end
refreshDiffButton()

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
	if inParty and not isLeader then return end
	currentDiffIdx = (currentDiffIdx % #PlaceConfig.Difficulties) + 1
	local diff = PlaceConfig.Difficulties[currentDiffIdx]
	refreshDiffButton()
	if inParty then
		partyRemote:FireServer({ Action = "SetDifficulty", Difficulty = diff })
	else
		queueRemote:FireServer({ Action = "SetDifficulty", Difficulty = diff })
	end
end)

createBtn.Activated:Connect(function()
	if inParty then
		partyRemote:FireServer({ Action = "Leave" })
	else
		partyRemote:FireServer({ Action = "Create", Difficulty = PlaceConfig.Difficulties[currentDiffIdx] })
	end
end)

inviteBtn.Activated:Connect(function()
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

setSailBtn.Activated:Connect(function()
	if inParty and isLeader then
		queueRemote:FireServer({ Action = "SetSailParty" })
	end
end)

invAccept.Activated:Connect(function()
	if pendingInvitePartyId then
		partyRemote:FireServer({ Action = "AcceptInvite", PartyId = pendingInvitePartyId })
	end
	pendingInvitePartyId = nil
	invToast.Visible = false
end)

invDecline.Activated:Connect(function()
	partyRemote:FireServer({ Action = "DeclineInvite" })
	pendingInvitePartyId = nil
	invToast.Visible = false
end)

departBtn.Activated:Connect(function()
	queueRemote:FireServer({ Action = "DepartNow" })
end)

leaveQueueBtn.Activated:Connect(function()
	queueRemote:FireServer({ Action = "Leave" })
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
	if payload.Action == "PartyState" then
		local p = payload.Party
		if not p then
			inParty = false
			isLeader = true
			setSailBtn.Visible = false
			partyTitle.Text = "CREW PARTY (SOLO)"
			membersLbl.Text = "• " .. localPlayer.DisplayName .. " (Ready)"
			createBtn.Text = "CREATE PARTY"
			createBtn.BackgroundColor3 = Color3.fromRGB(46, 174, 96)
		else
			inParty = true
			isLeader = (p.LeaderUserId == localPlayer.UserId)
			setSailBtn.Visible = isLeader
			partyTitle.Text = string.format("CREW PARTY (%d/%d)", #p.Members, PlaceConfig.MaxPartySize)
			local lines = {}
			for _, m in ipairs(p.Members) do
				table.insert(lines, string.format("%s %s", if m.IsLeader then "★" else "•", m.DisplayName))
			end
			membersLbl.Text = table.concat(lines, "\n")
			createBtn.Text = "LEAVE PARTY"
			createBtn.BackgroundColor3 = Color3.fromRGB(184, 62, 62)
			for i, d in ipairs(PlaceConfig.Difficulties) do
				if d == p.Difficulty then
					currentDiffIdx = i
					refreshDiffButton()
					break
				end
			end
		end
	elseif payload.Action == "InviteReceived" and type(payload.PartyId) == "string" then
		pendingInvitePartyId = payload.PartyId
		invText.Text = string.format("%s INVITED YOU TO CREW!", string.upper(tostring(payload.FromName or "CAPTAIN")))
		invToast.Visible = true
	end
end)

queueRemote.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end
	if payload.Action == "QueueState" then
		if not payload.Active then
			queueBanner.Visible = false
			return
		end
		popShow(queueBanner, queueScale)
		departBtn.Visible = (payload.Launching ~= true)
		leaveQueueBtn.Visible = (payload.Launching ~= true)
		queueText.Text = string.format(
			"%s BERTH (%d/%d) • %s • %ds",
			string.upper(tostring(payload.Berth or "DOCK")),
			tonumber(payload.Count) or 1,
			tonumber(payload.Max) or 6,
			string.upper(tostring(payload.Difficulty or "Normal")),
			tonumber(payload.Countdown) or 0
		)
	elseif payload.Action == "TeleportStatus" then
		popShow(queueBanner, queueScale)
		departBtn.Visible = false
		leaveQueueBtn.Visible = false
		queueText.Text = tostring(payload.Message or "BOARDING...")
		if payload.Done then
			task.delay(2.5, function()
				queueBanner.Visible = false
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
