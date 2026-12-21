--!strict
-- QuickCalloutService (VS-05): 1-tap quick-callout emotes with 3D comic ping above crewmates
-- for instant coordination without voice chat (GDI-L1-Q10).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")

local QuickCalloutService = {}

local CALLOUT_LABELS: { [string]: { Text: string, Color: Color3 } } = {
	LEAK = { Text = "BOCOR!", Color = Color3.fromRGB(72, 186, 255) },
	FIRE = { Text = "API!", Color = Color3.fromRGB(255, 108, 62) },
	HELP = { Text = "BANTU!", Color = Color3.fromRGB(255, 214, 72) },
	BRACE = { Text = "BRACE!", Color = Color3.fromRGB(168, 240, 112) },
}

local _lastCalloutAt: { [Player]: number } = {}
local _broadcastRemote: RemoteEvent? = nil

local function spawnComicPing(player: Player, text: string, color: Color3)
	local char = player.Character
	local anchor = if char then (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")) else nil
	if not (anchor and anchor:IsA("BasePart")) then
		return
	end
	for _, old in ipairs(anchor:GetChildren()) do
		if old.Name == "VS05_CalloutBB" then
			old:Destroy()
		end
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "VS05_CalloutBB"
	bb.Size = UDim2.fromOffset(124, 38)
	bb.StudsOffset = Vector3.new(0, 3.6, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 180
	bb.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(18, 26, 40)
	lbl.BackgroundTransparency = 0.15
	lbl.TextColor3 = color
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.Text = text
	lbl.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = lbl
	local st = Instance.new("UIStroke")
	st.Color = color
	st.Thickness = 1.6
	st.Parent = lbl

	Debris:AddItem(bb, 4.0)
end

function QuickCalloutService.Init(remotesFolder: Folder)
	local function ensureRemote(name: string): RemoteEvent
		local existing = remotesFolder:FindFirstChild(name)
		if existing and existing:IsA("RemoteEvent") then
			return existing
		end
		local re = Instance.new("RemoteEvent")
		re.Name = name
		re.Parent = remotesFolder
		return re
	end

	local reqRemote = ensureRemote("VS05_RequestCallout")
	_broadcastRemote = ensureRemote("VS05_CalloutBroadcast")

	reqRemote.OnServerEvent:Connect(function(player: Player, code: any)
		if typeof(code) ~= "string" then
			return
		end
		local def = CALLOUT_LABELS[code]
		if not def then
			return
		end
		local now = os.clock()
		if now - (_lastCalloutAt[player] or 0) < 2.0 then
			return
		end
		_lastCalloutAt[player] = now
		spawnComicPing(player, def.Text, def.Color)
		if _broadcastRemote then
			_broadcastRemote:FireAllClients({
				Sender = player.DisplayName,
				Code = code,
				Text = def.Text,
			})
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		_lastCalloutAt[player] = nil
	end)
end

return QuickCalloutService
