--!strict
-- VS05ToolClient (CR-05): Replaces VS05CalloutClient (Quick-Callout Bar removed per CR-03).
-- Renders Bright Frosted/Ocean Light-Glass ToolRackModal + ActiveToolBar dock at Bottom-Center,
-- plus contextual Bucket bail action (keeping Bottom-Left & Bottom-Right clean).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IconRegistry = require(Shared:WaitForChild("IconRegistry"))
local UIManager = require(Shared:WaitForChild("UIManager"))
local UITheme = require(Shared:WaitForChild("UITheme"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local rackStateRemote = remotes:WaitForChild("VS05_ToolRackState") :: RemoteEvent
local selectToolRemote = remotes:WaitForChild("VS05_SelectTool") :: RemoteEvent
local stateRemote = remotes:WaitForChild("VS01_ShipStateChanged") :: RemoteEvent
local bailRemote = remotes:WaitForChild("VS03_RequestBucketBail") :: RemoteEvent

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "VS05_ToolHUD"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui
UIManager.RegisterScreenGui(screenGui)

-- 1. Bottom-Center ActiveToolBar Dock (Chunky Stud Style)
local dock = Instance.new("Frame")
dock.Name = "ActiveToolBar"
dock.Size = UDim2.fromOffset(304, 58)
dock.AnchorPoint = Vector2.new(0.5, 1)
dock.Position = UDim2.new(0.5, 0, 1, -14)
dock.BackgroundColor3 = UITheme.Colors.PanelLip
dock.BorderSizePixel = 0
dock.Parent = screenGui
Instance.new("UICorner", dock).CornerRadius = UDim.new(0, 16)
UITheme.AddStroke(dock, UITheme.Colors.OutlineBlack, 4)

local dockFace = Instance.new("Frame")
dockFace.Size = UDim2.new(1, 0, 1, -5)
dockFace.BackgroundColor3 = UITheme.Colors.PanelBody
dockFace.BackgroundTransparency = 0.04
dockFace.BorderSizePixel = 0
dockFace.ClipsDescendants = true
dockFace.Parent = dock
Instance.new("UICorner", dockFace).CornerRadius = UDim.new(0, 14)
UITheme.AddStudTile(dockFace, 24, 0.92)

local activeIco = Instance.new("ImageLabel")
activeIco.Name = "ICON_SLOT_Active"
activeIco.Size = UDim2.fromOffset(40, 40)
activeIco.Position = UDim2.fromOffset(8, 6)
activeIco.BackgroundColor3 = UITheme.Colors.TrackNavy
activeIco.ScaleType = Enum.ScaleType.Fit
activeIco.Image = ""
activeIco.ZIndex = 2
activeIco.Parent = dockFace
Instance.new("UICorner", activeIco).CornerRadius = UDim.new(0, 10)
UITheme.AddStroke(activeIco, UITheme.Colors.OutlineBlack, 2.5)

local activeName = UITheme.MakeOutlinedText(dockFace, "NO TOOL", 16, UITheme.Colors.White, 2.8)
activeName.Name = "NameLabel"
activeName.Size = UDim2.fromOffset(134, 40)
activeName.Position = UDim2.fromOffset(56, 6)
activeName.TextXAlignment = Enum.TextXAlignment.Left
activeName.ZIndex = 2

local actionBtn, actionLbl = UITheme.MakeGlossyButton("ActionBtn", "BAIL [F]", "Blue", UDim2.fromOffset(98, 40), 14)
actionBtn.Position = UDim2.new(1, -106, 0.5, -20)
actionBtn.Visible = false
actionBtn.ZIndex = 3
actionBtn.Parent = dockFace

-- 2. Bright Frosted / Ocean Light-Glass ToolRackModal
local rackModal = UITheme.CreateLightGlassModal("ToolRackModal", "TOOL RACK", 476, 148)
rackModal.Root.AnchorPoint = Vector2.new(0.5, 1)
rackModal.Root.Position = UDim2.new(0.5, 0, 1, -76)
rackModal.Root.Visible = false
rackModal.Root.Parent = screenGui

local TOOL_SPECS = {
	{ Name = "Hammer", Badge = "PATCH", Top = Color3.fromRGB(255, 247, 230), Bot = Color3.fromRGB(255, 228, 179), Ring = Color3.fromRGB(245, 158, 11) },
	{ Name = "Wrench", Badge = "ENGINE", Top = Color3.fromRGB(235, 245, 255), Bot = Color3.fromRGB(204, 228, 255), Ring = Color3.fromRGB(59, 164, 232) },
	{ Name = "Extinguisher", Badge = "FIRE", Top = Color3.fromRGB(255, 238, 238), Bot = Color3.fromRGB(255, 206, 206), Ring = Color3.fromRGB(239, 68, 68) },
	{ Name = "Bucket", Badge = "BAIL", Top = Color3.fromRGB(230, 252, 255), Bot = Color3.fromRGB(189, 242, 250), Ring = Color3.fromRGB(6, 182, 212) },
}

local cardStrokes: { [string]: UIStroke } = {}
local cardBadges: { [string]: TextLabel } = {}

local function setModalVisible(open: boolean)
	rackModal.Root.Visible = open
	if open then
		UIManager.NotifyModalOpened("ToolRack")
	else
		UIManager.NotifyModalClosed("ToolRack")
	end
end

UIManager.RegisterModal("ToolRack", function()
	rackModal.Root.Visible = false
end)

rackModal.CloseButton.Activated:Connect(function()
	setModalVisible(false)
end)

for idx, spec in ipairs(TOOL_SPECS) do
	local card = Instance.new("TextButton")
	card.Name = "Btn_" .. spec.Name
	card.Size = UDim2.fromOffset(104, 108)
	card.Position = UDim2.fromOffset(14 + (idx - 1) * 112, 22)
	card.BackgroundColor3 = UITheme.Colors.White
	card.Text = ""
	card.AutoButtonColor = false
	card.Parent = rackModal.Body
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 14)
	UITheme.AddGradient(card, spec.Top, spec.Bot, 90)
	local cs = UITheme.AddStroke(card, spec.Ring, 2)
	cardStrokes[spec.Name] = cs

	local halo = Instance.new("Frame")
	halo.Size = UDim2.fromOffset(60, 60)
	halo.Position = UDim2.fromOffset(22, 6)
	halo.BackgroundColor3 = UITheme.Colors.White
	halo.BackgroundTransparency = 0.25
	halo.BorderSizePixel = 0
	halo.Parent = card
	Instance.new("UICorner", halo).CornerRadius = UDim.new(0, 30)

	local ico = Instance.new("ImageLabel")
	ico.Name = "ICON_SLOT"
	ico.Size = UDim2.fromOffset(52, 52)
	ico.Position = UDim2.fromOffset(26, 10)
	ico.BackgroundTransparency = 1
	ico.ScaleType = Enum.ScaleType.Fit
	ico.Image = IconRegistry.GetToolIcon(spec.Name)
	ico.ZIndex = 2
	ico.Parent = card

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -6, 0, 16)
	title.Position = UDim2.fromOffset(3, 68)
	title.BackgroundTransparency = 1
	title.Font = UITheme.Fonts.Display
	title.TextSize = 11
	title.TextColor3 = UITheme.Colors.InkNavy
	title.Text = spec.Name
	title.Parent = card

	local pill = Instance.new("Frame")
	pill.Size = UDim2.fromOffset(78, 15)
	pill.Position = UDim2.fromOffset(13, 87)
	pill.BackgroundColor3 = spec.Ring
	pill.BorderSizePixel = 0
	pill.Parent = card
	Instance.new("UICorner", pill).CornerRadius = UDim.new(0, 7)

	local pillLbl = Instance.new("TextLabel")
	pillLbl.Size = UDim2.fromScale(1, 1)
	pillLbl.BackgroundTransparency = 1
	pillLbl.Font = UITheme.Fonts.Display
	pillLbl.TextSize = 9
	pillLbl.TextColor3 = UITheme.Colors.White
	pillLbl.Text = spec.Badge
	pillLbl.Parent = pill
	cardBadges[spec.Name] = pillLbl

	card.Activated:Connect(function()
		selectToolRemote:FireServer(spec.Name)
		setModalVisible(false)
	end)
end

local currentWater = 0
local canBail = false

local function refreshToolUI()
	local tool = localPlayer:GetAttribute("VS05_ActiveTool")
	local name = if type(tool) == "string" and tool ~= "" then tool else ""
	activeIco.Image = if name ~= "" then IconRegistry.GetToolIcon(name) else ""
	activeName.Text = if name ~= "" then string.upper(name) else "NO TOOL"

	for _, spec in ipairs(TOOL_SPECS) do
		local isEq = (spec.Name == name)
		local st = cardStrokes[spec.Name]
		local bdg = cardBadges[spec.Name]
		if st then
			st.Color = if isEq then UITheme.Colors.GlossGreenBot else spec.Ring
			st.Thickness = if isEq then 3.5 else 2
		end
		if bdg then
			bdg.Text = if isEq then "EQUIPPED" else spec.Badge
		end
	end

	canBail = (name == "Bucket" and currentWater >= 10)
	local isExtinguisher = (name == "Extinguisher")
	actionBtn.Visible = canBail or isExtinguisher
	if isExtinguisher then
		actionLbl.Text = "SPRAY"
	elseif canBail then
		actionLbl.Text = "BAIL [F]"
	end
end

localPlayer:GetAttributeChangedSignal("VS05_ActiveTool"):Connect(refreshToolUI)
stateRemote.OnClientEvent:Connect(function(snap)
	if type(snap) == "table" then
		local prevHasWater = currentWater >= 10
		currentWater = math.clamp(snap.WaterLevel or 0, 0, 100)
		if (currentWater >= 10) ~= prevHasWater then
			refreshToolUI()
		end
	end
end)
refreshToolUI()

actionBtn.MouseButton1Down:Connect(function()
	if localPlayer:GetAttribute("VS05_ActiveTool") == "Extinguisher" then
		localPlayer:SetAttribute("VS05_Spraying", true)
	end
end)
local function stopSprayBtn()
	if localPlayer:GetAttribute("VS05_Spraying") == true then
		localPlayer:SetAttribute("VS05_Spraying", false)
	end
end
actionBtn.MouseButton1Up:Connect(stopSprayBtn)
actionBtn.MouseLeave:Connect(stopSprayBtn)

actionBtn.Activated:Connect(function()
	if canBail then
		localPlayer:SetAttribute("VS05_ToolPulse", "Bucket|" .. tostring(os.clock()))
		bailRemote:FireServer()
	end
end)

rackStateRemote.OnClientEvent:Connect(function(isOpen: unknown)
	setModalVisible(isOpen == true)
end)

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if input.KeyCode == Enum.KeyCode.Escape and rackModal.Root.Visible then
		setModalVisible(false)
		return
	end
	if not processed and canBail and input.KeyCode == Enum.KeyCode.F then
		localPlayer:SetAttribute("VS05_ToolPulse", "Bucket|" .. tostring(os.clock()))
		bailRemote:FireServer()
	end
end)
