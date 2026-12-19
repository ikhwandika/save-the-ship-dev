--!strict
-- LobbyClient (VS-09): Binds to physical StarterGui.VS09_LobbyHUD for Party (1-6p),
-- Difficulty Selector, Invite Friends, Berth Queue Banner, Rejoin Voyage & Code Redeem modal.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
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

local queueBanner = hud:WaitForChild("QueueBanner") :: Frame
local queueText = queueBanner:WaitForChild("QueueText") :: TextLabel
local departBtn = queueBanner:WaitForChild("Btn_DepartNow") :: TextButton
local leaveQueueBtn = queueBanner:WaitForChild("Btn_LeaveQueue") :: TextButton

local rejoinBanner = hud:WaitForChild("RejoinBanner") :: Frame
local rejoinBtn = rejoinBanner:WaitForChild("Btn_Rejoin") :: TextButton

local codeModal = hud:WaitForChild("CodeModal") :: Frame
local codeInput = codeModal:WaitForChild("CodeInput") :: TextBox
local codeSubmit = codeModal:WaitForChild("Btn_Submit") :: TextButton
local codeClose = codeModal:WaitForChild("Btn_Close") :: TextButton
local codeStatus = codeModal:WaitForChild("StatusText") :: TextLabel

local currentDiffIdx = 1
local inParty = false
local isLeader = true

local function refreshDiffButton()
	diffBtn.Text = "MODE: " .. string.upper(PlaceConfig.Difficulties[currentDiffIdx])
end
refreshDiffButton()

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
	pcall(function()
		SocialService:PromptGameInvite(localPlayer)
	end)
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

codeSubmit.Activated:Connect(function()
	codeRemote:FireServer(codeInput.Text)
end)

codeClose.Activated:Connect(function()
	codeModal.Visible = false
end)

-- Optional How-To-Play prompt feedback
task.spawn(function()
	local stands = Workspace:WaitForChild("LobbyStands", 10)
	local htp = if stands then stands:FindFirstChild("Stand_HowToPlay") else nil
	local pr = if htp then htp:FindFirstChildOfClass("ProximityPrompt") or htp:FindFirstChild("StandPrompt", true) :: ProximityPrompt? else nil
	if pr and pr:IsA("ProximityPrompt") then
		pr.Triggered:Connect(function()
			queueBanner.Visible = true
			queueText.Text = "ROLES: CAPTAIN (Helm) • ENGINEER (Boiler/Power) • REPAIR (Hull/Fire) • DEFENDER (Flintlock)"
			departBtn.Visible = false
			leaveQueueBtn.Visible = false
			task.delay(5.0, function()
				if not departBtn.Visible then
					queueBanner.Visible = false
				end
			end)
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
			partyTitle.Text = "CREW PARTY (SOLO)"
			membersLbl.Text = "• " .. localPlayer.DisplayName .. " (Ready)"
			createBtn.Text = "CREATE PARTY"
		else
			inParty = true
			isLeader = (p.LeaderUserId == localPlayer.UserId)
			partyTitle.Text = string.format("CREW PARTY (%d/%d)", #p.Members, PlaceConfig.MaxPartySize)
			local lines = {}
			for _, m in ipairs(p.Members) do
				table.insert(lines, string.format("%s %s", if m.IsLeader then "★" else "•", m.DisplayName))
			end
			membersLbl.Text = table.concat(lines, "\n")
			createBtn.Text = "LEAVE PARTY"
			for i, d in ipairs(PlaceConfig.Difficulties) do
				if d == p.Difficulty then
					currentDiffIdx = i
					refreshDiffButton()
					break
				end
			end
		end
	end
end)

queueRemote.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end
	if payload.Action == "QueueState" then
		if not payload.Active then
			queueBanner.Visible = false
			return
		end
		queueBanner.Visible = true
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
		queueBanner.Visible = true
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
		codeStatus.Text = "Try: MAYDAY2026, SAILOR, KRAKEN"
		codeModal.Visible = true
	elseif payload.Action == "Result" then
		codeStatus.Text = tostring(payload.Message or "")
		codeStatus.TextColor3 = if payload.Ok then Color3.fromRGB(92, 236, 134) else Color3.fromRGB(255, 110, 110)
	end
end)
