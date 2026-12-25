--!strict
-- VS06WeaponClient (VS-06): Permanent 2-Slot Custom Equipment ([1] Tool | [2] Flintlock Pistol),
-- StarterGui.VS05_ToolHUD binding, Raycast Aim + Soft Aim-Assist, 6-round Mag + Auto-Reload UI,
-- Flintlock 3D weld + PowderSmoke/MuzzleFlash + Shot Trail + HitMarker.

local Controller = {}
local _started = false

function Controller.Start()
	if _started then
		return
	end
	_started = true

	local Players = game:GetService("Players")
	local Debris = game:GetService("Debris")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local TweenService = game:GetService("TweenService")
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")

	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local Core = Shared:WaitForChild("Core")
	local AssetRegistry = require(Core:WaitForChild("AssetRegistry"))
	local CameraInputController = require(Core:WaitForChild("CameraInputController"))
	local FlareSpotter = require(Shared:WaitForChild("World"):WaitForChild("FlareSpotter"))
	local Localization = require(Shared:WaitForChild("UI"):WaitForChild("Localization"))
	local Sfx = require(Shared:WaitForChild("Audio"):WaitForChild("Sfx"))
	local UIButtonFX = require(Shared:WaitForChild("UI"):WaitForChild("UIButtonFX"))
	local UIManager = require(Shared:WaitForChild("UI"):WaitForChild("UIManager"))
	local UITheme = require(Shared:WaitForChild("UI"):WaitForChild("UITheme"))
	local WeaponRegistry = require(Shared:WaitForChild("Config"):WaitForChild("WeaponRegistry"))

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local slotRemote = remotes:WaitForChild("VS06_SetSlot") :: RemoteEvent
	local fireRemote = remotes:WaitForChild("VS06_WeaponFire") :: RemoteEvent
	local reloadRemote = remotes:WaitForChild("VS06_WeaponReload") :: RemoteEvent
	local fxRemote = remotes:WaitForChild("VS06_WeaponFX") :: RemoteEvent
	local weaponsFolder = AssetRegistry.GetFolder("Assets", "Weapons") or ReplicatedStorage:FindFirstChild("Tools")

	local cachedAnimator: Animator? = nil
	local cachedTracks: { [string]: AnimationTrack } = {}

	local function getWeaponTrack(animName: string, priority: Enum.AnimationPriority): AnimationTrack?
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local anim = if hum then hum:FindFirstChildOfClass("Animator") else nil
		if not anim then return nil end
		if cachedAnimator ~= anim then
			cachedAnimator = anim
			table.clear(cachedTracks)
		end
		if cachedTracks[animName] then
			return cachedTracks[animName]
		end
		local obj = AssetRegistry.GetAnimation(animName, "Tools")
		if not (obj and obj:IsA("Animation")) then return nil end
		local ok, tr = pcall(function() return anim:LoadAnimation(obj) end)
		if ok and tr then
			tr.Priority = priority
			cachedTracks[animName] = tr
			return tr
		end
		return nil
	end

	-- Bind directly to StarterGui instances
	local toolGuiInst = playerGui:WaitForChild("VS05_ToolHUD", 15)
	local disGuiInst = playerGui:WaitForChild("VS06_DisasterHUD", 15)
	if not (toolGuiInst and toolGuiInst:IsA("ScreenGui") and disGuiInst and disGuiInst:IsA("ScreenGui")) then
		warn("[VS06WeaponClient] Missing VS05_ToolHUD or VS06_DisasterHUD; aborting UI bind.")
		return
	end
	local toolGui = toolGuiInst
	local dock1 = toolGui:WaitForChild("ActiveToolBar", 10) :: Frame?
	local slot1Click = if dock1 then dock1:WaitForChild("SlotClickBtn", 10) :: TextButton? else nil
	local dock1Stroke = if dock1 then dock1:FindFirstChildOfClass("UIStroke") else nil

	local slot2 = toolGui:WaitForChild("WeaponSlotCard", 10) :: TextButton?
	local slot2Stroke = if slot2 then slot2:FindFirstChildOfClass("UIStroke") else nil
	local slot2Face = if slot2 then slot2:WaitForChild("Face", 10) :: Frame? else nil
	local weaponNameLbl = if slot2Face then slot2Face:WaitForChild("WeaponName", 10) :: TextLabel? else nil
	local ammoLbl = if slot2Face then slot2Face:WaitForChild("AmmoLabel", 10) :: TextLabel? else nil
	local reloadBarBg = if slot2Face then slot2Face:WaitForChild("ReloadBarBg", 10) :: Frame? else nil
	local reloadFill = if reloadBarBg then reloadBarBg:WaitForChild("Fill", 10) :: Frame? else nil

	local weaponZone = toolGui:WaitForChild("WeaponActionZone", 10) :: Frame?
	local fireBtn = if weaponZone then weaponZone:WaitForChild("Btn_Fire", 10) :: TextButton? else nil
	local reloadBtn = if weaponZone then weaponZone:WaitForChild("Btn_Reload", 10) :: TextButton? else nil

	local disGui = disGuiInst
	local hitMarker = disGui:WaitForChild("HitMarker", 10) :: TextLabel?
	local aimCrosshair = disGui:WaitForChild("AimCrosshair", 10) :: Frame?
	local aimDot = if aimCrosshair then aimCrosshair:WaitForChild("Dot", 10) :: Frame? else nil
	local aimRing = if aimCrosshair then aimCrosshair:WaitForChild("Ring", 10) :: Frame? else nil
	local aimRingStroke = if aimRing then aimRing:WaitForChild("RingStroke", 10) :: UIStroke? else nil

	if not (
		dock1 and slot1Click and slot2 and slot2Face and weaponNameLbl and ammoLbl
		and reloadBarBg and reloadFill and weaponZone and fireBtn and reloadBtn
		and hitMarker and aimCrosshair and aimDot and aimRing and aimRingStroke
	) then
		warn("[VS06WeaponClient] Incomplete VS05_ToolHUD or VS06_DisasterHUD hierarchy; aborting UI bind.")
		return
	end

	local fireCorner = fireBtn:FindFirstChildOfClass("UICorner")
	if not fireCorner then
		fireCorner = Instance.new("UICorner")
		fireCorner.Parent = fireBtn
	end
	fireCorner.CornerRadius = UDim.new(0.5, 0)
	local fireFace = fireBtn:FindFirstChild("Face")
	if fireFace and fireFace:IsA("Frame") then
		local fc = fireFace:FindFirstChildOfClass("UICorner")
		if not fc then
			fc = Instance.new("UICorner")
			fc.Parent = fireFace
		end
		fc.CornerRadius = UDim.new(0.5, 0)
	end

	local equippedWeaponModels: { [Player]: Model } = {}
	local reloadStartAt = 0
	local reloadDur = 1.5
	local isReloading = false
	local isAdsHeld = false
	local hitMarkerToken = 0
	local mouseLockedByWeapon = false

	local function bindStudPress(btn: TextButton)
		UIButtonFX.BindStudPress(btn, { LipPx = 5, PlaySfx = false })
	end
	bindStudPress(fireBtn)
	bindStudPress(reloadBtn)

	local function clearWeaponModel(p: Player)
		local old = equippedWeaponModels[p]
		if old then
			old:Destroy()
			equippedWeaponModels[p] = nil
		end
	end

	local function syncWeaponModel(p: Player)
		clearWeaponModel(p)
		local slot = p:GetAttribute("VS06_ActiveSlot")
		local char = p.Character
		if not char then return end

		-- Toggle visibility of Slot [1] 3D tool so hands never hold two items at once (hide for Weapon AND Rod)
		for _, child in ipairs(char:GetChildren()) do
			if child:IsA("Model") and string.sub(child.Name, 1, 15) == "Equipped3DTool_" then
				for _, bp in ipairs(child:GetDescendants()) do
					if bp:IsA("BasePart") then
						bp.LocalTransparencyModifier = if slot == "Tool" or slot == nil then 0 else 1
					end
				end
			end
		end

		if slot ~= "Weapon" then
			if p == localPlayer then
				local aimTr = cachedTracks["Anim_Pistol_Aim"]
				if aimTr and aimTr.IsPlaying then aimTr:Stop(0.12) end
			end
			return
		end
		if p == localPlayer then
			local aimTr = getWeaponTrack("Anim_Pistol_Aim", Enum.AnimationPriority.Action)
			if aimTr and not aimTr.IsPlaying then
				aimTr.Looped = true
				aimTr:Play(0.10)
			end
		end
		local gripPart = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) :: BasePart?
		local wId = tostring(p:GetAttribute("VS06_WeaponId") or WeaponRegistry.DefaultWeaponId)
		if not weaponsFolder then return end
		local template = weaponsFolder:FindFirstChild(wId) or weaponsFolder:FindFirstChild("FlintlockPistol")
		if not (gripPart and template and template:IsA("Model") and template.PrimaryPart) then return end

		local clone = template:Clone()
		clone.Name = "Equipped3DWeapon_" .. wId
		local handle = clone.PrimaryPart :: BasePart
		-- RightHand local -Y points forward when Anim_Pistol_Aim raises arm -84 deg;
		-- -90 deg X maps Flintlock barrel (-Z) -> hand forward (-Y) and barrel top (+Y) -> world UP!
		clone:PivotTo(gripPart.CFrame * CFrame.new(0, -0.14, -0.04) * CFrame.Angles(math.rad(-90), 0, 0))
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = gripPart
		weld.Part1 = handle
		weld.Parent = handle
		clone.Parent = char
		equippedWeaponModels[p] = clone
	end

	local playerConns: { [Player]: { RBXScriptConnection } } = {}
	local function disconnectPlayer(p: Player)
		local list = playerConns[p]
		if list then
			for _, c in ipairs(list) do
				c:Disconnect()
			end
			playerConns[p] = nil
		end
	end
	local function hookPlayer(p: Player)
		disconnectPlayer(p)
		playerConns[p] = {
			p:GetAttributeChangedSignal("VS06_ActiveSlot"):Connect(function() syncWeaponModel(p) end),
			p:GetAttributeChangedSignal("VS06_WeaponId"):Connect(function() syncWeaponModel(p) end),
			p.CharacterAdded:Connect(function()
				task.defer(syncWeaponModel, p)
			end),
		}
		if p.Character then syncWeaponModel(p) end
	end
	for _, p in ipairs(Players:GetPlayers()) do hookPlayer(p) end
	Players.PlayerAdded:Connect(hookPlayer)
	Players.PlayerRemoving:Connect(function(p: Player)
		disconnectPlayer(p)
		clearWeaponModel(p)
	end)

	local function refreshWeaponUI()
		local slot = localPlayer:GetAttribute("VS06_ActiveSlot") or "Tool"
		local wDef = WeaponRegistry.Get(localPlayer:GetAttribute("VS06_WeaponId") :: string?)
		local ammo = tonumber(localPlayer:GetAttribute("VS06_Ammo")) or wDef.MagSize
		local reloading = localPlayer:GetAttribute("VS06_Reloading") == true

		weaponNameLbl.Text = Localization.T("WEAPON_" .. string.upper(wDef.Id or "FlintlockPistol"))
		ammoLbl.Text = if reloading then Localization.T("RELOADING") else string.format("%d / %d", ammo, wDef.MagSize)
		local fireLbl = fireBtn:FindFirstChild("Label", true)
		if fireLbl and fireLbl:IsA("TextLabel") then fireLbl.Text = Localization.T("BTN_FIRE") end
		local reloadLbl = reloadBtn:FindFirstChild("Label", true)
		if reloadLbl and reloadLbl:IsA("TextLabel") then reloadLbl.Text = Localization.T("BTN_RELOAD") end
		ammoLbl.TextColor3 = if reloading then UITheme.Colors.GlossGold elseif ammo == 0 then UITheme.Colors.GlossRed else UITheme.Colors.White

		local isWeapon = (slot == "Weapon")
		local isTouch = CameraInputController.IsTouchInput()
		local inMiniGame = tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= ""
		weaponZone.Visible = isWeapon and isTouch and not inMiniGame
		if isWeapon and isTouch and not inMiniGame and weaponZone:GetAttribute("CustomLayout") ~= true then
			-- Anchor cleanly in UIScale-safe right-thumb zone (configurable via UITheme.Layout.MobileAction!)
			local mobCfg = UITheme.Layout.MobileAction
			weaponZone.AnchorPoint = Vector2.new(1, 1)
			local uiScale = toolGui:FindFirstChildOfClass("UIScale")
			local scaleVal = if uiScale and uiScale.Scale > 0.05 then uiScale.Scale else 1.0
			local tg = playerGui:FindFirstChild("TouchGui")
			local jb = if tg then tg:FindFirstChild("JumpButton", true) else nil
			local cam = Workspace.CurrentCamera
			local vpX = if cam then cam.ViewportSize.X else 1280
			if jb and jb:IsA("GuiObject") and jb.Visible and jb.AbsoluteSize.X > 10 and jb.AbsolutePosition.X > vpX * 0.55 then
				local guiOrigin = toolGui.AbsolutePosition
				local relRight = ((jb.AbsolutePosition.X - guiOrigin.X) - mobCfg.JumpButtonGapPx) / scaleVal
				local relBottom = ((jb.AbsolutePosition.Y + jb.AbsoluteSize.Y) - guiOrigin.Y) / scaleVal
				weaponZone.Position = UDim2.fromOffset(relRight, relBottom)
			else
				weaponZone.Position = mobCfg.WeaponZoneFallbackPos
			end
		end
		aimCrosshair.Visible = isWeapon and not inMiniGame
		if not isWeapon then
			isAdsHeld = false
		end
		local hbCfg = UITheme.Layout.Hotbar
		if dock1Stroke then
			local isTool = (slot == "Tool")
			dock1Stroke.Color = if isTool then UITheme.Colors.GlossGreen else UITheme.Colors.OutlineBlack
			dock1Stroke.Thickness = if isTool then hbCfg.SelectedStrokeThickness else hbCfg.IdleStrokeThickness
		end
		if slot2Stroke then
			slot2Stroke.Color = if isWeapon then UITheme.Colors.GlossGreen else UITheme.Colors.OutlineBlack
			slot2Stroke.Thickness = if isWeapon then hbCfg.SelectedStrokeThickness else hbCfg.IdleStrokeThickness
		end
	end

	localPlayer:GetAttributeChangedSignal("VS06_ActiveSlot"):Connect(refreshWeaponUI)
	localPlayer:GetAttributeChangedSignal("VS06_Ammo"):Connect(refreshWeaponUI)
	localPlayer:GetAttributeChangedSignal("VS06_Reloading"):Connect(function()
		if localPlayer:GetAttribute("VS06_Reloading") ~= true then
			isReloading = false
			reloadBarBg.Visible = false
		end
		refreshWeaponUI()
	end)
	localPlayer:GetAttributeChangedSignal("VS05_RepairLoop"):Connect(refreshWeaponUI)
	CameraInputController.OnInputModeChanged:Connect(refreshWeaponUI)
	Localization.OnChanged(refreshWeaponUI)
	refreshWeaponUI()

	-- Resolve primary shootable BasePart on any Dark Abyssal Blender monster model
	local function getMonsterAimPart(m: Instance, camPos: Vector3, camDir: Vector3): BasePart?
		local named = m:FindFirstChild("Kraken_Mantle")
			or m:FindFirstChild("Tentacle_Body")
			or m:FindFirstChild("Crab_Carapace")
			or m:FindFirstChild("Weakpoint")
			or m:FindFirstChild("Shell")
		if named and named:IsA("BasePart") then
			return named
		end
		local proxies = m:FindFirstChild("HitboxProxies")
		if proxies then
			local bestProxy: BasePart? = nil
			local bestDot = -math.huge
			for _, ch in ipairs(proxies:GetChildren()) do
				if ch:IsA("BasePart") then
					local toCh = ch.Position - camPos
					local dot = if toCh.Magnitude > 0.01 then camDir:Dot(toCh.Unit) else 1
					if dot > bestDot then
						bestDot = dot
						bestProxy = ch
					end
				end
			end
			if bestProxy then
				return bestProxy
			end
		end
		if m:IsA("Model") and m.PrimaryPart then
			return m.PrimaryPart
		end
		return m:FindFirstChildWhichIsA("BasePart")
	end

	-- Raycast Aim + Soft Aim-Assist toward Abyssal Kraken (Head/Tentacles) & Barnacle Crabs
	local function fireActiveWeapon()
		if localPlayer:GetAttribute("VS07_CutsceneActive") == true then return end
		if tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= "" then return end
		if localPlayer:GetAttribute("VS06_ActiveSlot") ~= "Weapon" then return end
		if localPlayer:GetAttribute("VS02_IsHelmsman") == true or localPlayer:GetAttribute("VS07_InLifeboat") == true then return end
		local cam = Workspace.CurrentCamera
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not (cam and char and hrp) then return end

		local wDef = WeaponRegistry.Get(localPlayer:GetAttribute("VS06_WeaponId") :: string?)
		local camPos = cam.CFrame.Position
		local camDir = cam.CFrame.LookVector

		-- Direct center-screen raycast against active monsters, sea mines, and supply barrels
		local bestTarget: BasePart? = nil
		local mFolder = Workspace:FindFirstChild("VS06_ActiveMonsters")
		local ocRef = Workspace:FindFirstChild("OceanReference")
		local minesFolder = ocRef and ocRef:FindFirstChild("SeaMines")
		local barrelsFolder = ocRef and ocRef:FindFirstChild("SupplyBarrels")
		local includeList: { Instance } = {}
		if mFolder then table.insert(includeList, mFolder) end
		if minesFolder then table.insert(includeList, minesFolder) end
		if barrelsFolder then table.insert(includeList, barrelsFolder) end
		if #includeList > 0 then
			local rParams = RaycastParams.new()
			rParams.FilterType = Enum.RaycastFilterType.Include
			rParams.FilterDescendantsInstances = includeList
			local hit = Workspace:Raycast(camPos, camDir * wDef.RangeStuds, rParams)
			if hit and hit.Instance:IsA("BasePart") then
				bestTarget = hit.Instance
			end
		end

		-- Fallback Soft Aim-Assist cone (Monsters + Sea Mines + Supply Barrels)
		if not bestTarget then
			local bestCos = math.cos(math.rad(wDef.AimAssistDeg))
			local function checkCandidate(tp: BasePart?)
				if not tp then return end
				local toT = tp.Position - camPos
				local dist = toT.Magnitude
				if dist <= wDef.RangeStuds and dist > 0.5 then
					local cosAng = camDir:Dot(toT.Unit)
					if cosAng > bestCos then
						bestCos = cosAng
						bestTarget = tp
					end
				end
			end
			if mFolder then
				for _, m in ipairs(mFolder:GetChildren()) do
					checkCandidate(getMonsterAimPart(m, camPos, camDir))
				end
			end
			if minesFolder then
				for _, m in ipairs(minesFolder:GetChildren()) do
					local p = if m:IsA("BasePart") then m elseif m:IsA("Model") then (m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart")) else nil
					if p and p.Transparency < 0.9 then checkCandidate(p) end
				end
			end
			if barrelsFolder then
				for _, b in ipairs(barrelsFolder:GetChildren()) do
					local p = if b:IsA("BasePart") then b elseif b:IsA("Model") then (b.PrimaryPart or b:FindFirstChildWhichIsA("BasePart")) else nil
					if p and p.Transparency < 0.9 then checkCandidate(p) end
				end
			end
		end

		local aimPos = if bestTarget then bestTarget.Position else (camPos + camDir * wDef.RangeStuds)
		fireRemote:FireServer(aimPos, bestTarget)
	end

	local function toggleSlot(target: "Tool" | "Weapon")
		if target == "Weapon" then
			local ph = Workspace:GetAttribute("VS08_VoyagePhase")
			if ph == "PORT_PITSTOP" or ph == "DOCKED" or ph == "RESETTING"
				or Workspace:GetAttribute("VS07_PONRActive") == true
				or Workspace:GetAttribute("VS07_RoundEnding") == true
				or UIManager.IsAnyModalOpen()
				or localPlayer:GetAttribute("VS02_IsHelmsman") == true
				or localPlayer:GetAttribute("VS07_InLifeboat") == true
				or localPlayer:GetAttribute("VS07_CutsceneActive") == true
				or tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= "" then
				return
			end
		end
		Sfx.play("ui_click", nil, 0.08)
		local cur = localPlayer:GetAttribute("VS06_ActiveSlot") or "Tool"
		local nextSlot = if cur == target then "Empty" else target
		slotRemote:FireServer(nextSlot)
	end

	slot1Click.Activated:Connect(function()
		toggleSlot("Tool")
	end)
	slot2.Activated:Connect(function()
		toggleSlot("Weapon")
	end)
	fireBtn.Activated:Connect(fireActiveWeapon)
	reloadBtn.Activated:Connect(function() reloadRemote:FireServer() end)

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or UserInputService:GetFocusedTextBox() ~= nil or UIManager.IsAnyModalOpen() then return end
		if localPlayer:GetAttribute("VS02_IsHelmsman") == true
			or localPlayer:GetAttribute("VS07_InLifeboat") == true
			or localPlayer:GetAttribute("VS07_CutsceneActive") == true
			or tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= "" then
			return
		end
		if input.KeyCode == Enum.KeyCode.One or input.KeyCode == Enum.KeyCode.ButtonL1 then
			toggleSlot("Tool")
		elseif input.KeyCode == Enum.KeyCode.Two or input.KeyCode == Enum.KeyCode.ButtonR1 then
			toggleSlot("Weapon")
		elseif (input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.ButtonX) and localPlayer:GetAttribute("VS06_ActiveSlot") == "Weapon" then
			reloadRemote:FireServer()
		elseif (input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2) and localPlayer:GetAttribute("VS06_ActiveSlot") == "Weapon" then
			fireActiveWeapon()
		elseif (input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonL2) and localPlayer:GetAttribute("VS06_ActiveSlot") == "Weapon" then
			isAdsHeld = true
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonL2 then
			isAdsHeld = false
		end
	end)

	-- Shot FX (Muzzle Smoke + Flash + Iron Shot Trail + HitMarker)
	local function spawnShotBeam(origin: Vector3, endPos: Vector3, color: Color3)
		local dist = (endPos - origin).Magnitude
		if dist < 0.2 then return end
		local beam = Instance.new("Part")
		beam.Name = "FlintlockTrail"
		beam.Anchored = true
		beam.CanCollide = false
		beam.CanQuery = false
		beam.Material = Enum.Material.Neon
		beam.Color = color
		beam.Size = Vector3.new(0.22, 0.22, dist)
		beam.CFrame = CFrame.lookAt(origin:Lerp(endPos, 0.5), endPos)
		beam.Parent = Workspace
		TweenService:Create(beam, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 1,
			Size = Vector3.new(0.04, 0.04, dist),
		}):Play()
		task.delay(0.18, function() if beam.Parent then beam:Destroy() end end)
	end

	fxRemote.OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then return end
		if payload.Action == "ReloadStart" then
			isReloading = true
			reloadStartAt = os.clock()
			reloadDur = tonumber(payload.Duration) or 1.5
			reloadBarBg.Visible = true
			Sfx.play(tostring(payload.Sfx or "pistol_reload"), nil, 0.05)
		elseif payload.Action == "ReloadDone" then
			isReloading = false
			reloadBarBg.Visible = false
		elseif payload.Action == "Shot" then
			local shooter = payload.Shooter
			local model = if shooter then equippedWeaponModels[shooter] else nil
			local origin = if typeof(payload.Origin) == "Vector3" then payload.Origin else Vector3.zero
			if model then
				local mAtt = model:FindFirstChild("MuzzleAttachment", true)
				if mAtt and mAtt:IsA("Attachment") then
					origin = mAtt.WorldPosition
					local sm = mAtt:FindFirstChild("PowderSmoke")
					if sm and sm:IsA("ParticleEmitter") then sm:Emit(14) end
					local fl = mAtt:FindFirstChild("MuzzleFlash")
					if fl and fl:IsA("ParticleEmitter") then fl:Emit(10) end
				end
			end
			if typeof(payload.EndPos) == "Vector3" then
				spawnShotBeam(origin, payload.EndPos, if typeof(payload.Color) == "Color3" then payload.Color else UITheme.Colors.GlossGold)
				if payload.WeaponId == "FlarePistol" then
					if type(payload.Spotter) == "table" then
						FlareSpotter.Trigger(payload.Spotter)
					end
					local flarePt = Instance.new("Part")
					flarePt.Name = "VS10_FlareLight"
					flarePt.Size = Vector3.new(1, 1, 1)
					flarePt.Transparency = 1
					flarePt.Anchored = true
					flarePt.CanCollide = false
					flarePt.CanQuery = false
					flarePt.Position = payload.EndPos
					flarePt.Parent = Workspace
					local pl = Instance.new("PointLight")
					pl.Color = Color3.fromRGB(255, 138, 52)
					pl.Brightness = 5
					pl.Range = 60
					pl.Parent = flarePt
					TweenService:Create(pl, TweenInfo.new(3.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
					Debris:AddItem(flarePt, 3.6)
				end
			end
			if shooter == localPlayer then
				local fireTr = getWeaponTrack("Anim_Pistol_Fire", Enum.AnimationPriority.Action2)
				if fireTr then
					if fireTr.IsPlaying then fireTr:Stop(0.02) end
					fireTr:Play(0.03, 1, 1.15)
				end
			end
			local fireOriginPart = if shooter and shooter.Character then (shooter.Character:FindFirstChild("HumanoidRootPart") :: BasePart?) else nil
			Sfx.play(tostring(payload.FireSfx or "pistol_fire"), fireOriginPart, 0.08)
			if payload.Hit and shooter == localPlayer then
				Sfx.play(tostring(payload.HitSfx or "pistol_hit"), nil, 0.06)
				hitMarkerToken += 1
				local tok = hitMarkerToken
				hitMarker.Visible = true
				task.delay(0.28, function()
					if hitMarkerToken == tok then hitMarker.Visible = false end
				end)
			end
		end
	end)

	local cachedMonsterFolder: Instance? = nil
	local cachedWeaponOcRef: Instance? = nil
	local cachedWeaponMinesFolder: Instance? = nil
	local cachedWeaponBarrelsFolder: Instance? = nil
	local lastAimScanAt = 0
	local lastWeaponZoom: boolean? = nil

	RunService.RenderStepped:Connect(function(dt: number)
		if isReloading then
			local frac = math.clamp((os.clock() - reloadStartAt) / math.max(0.1, reloadDur), 0, 1)
			reloadFill.Size = UDim2.fromScale(frac, 1)
		end

		local isBlocked = (localPlayer:GetAttribute("VS02_IsHelmsman") == true)
			or (localPlayer:GetAttribute("VS07_InLifeboat") == true)
			or (localPlayer:GetAttribute("VS07_CutsceneActive") == true)
			or (tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") ~= "")
		local ph = Workspace:GetAttribute("VS08_VoyagePhase")
		local isWeapon = (localPlayer:GetAttribute("VS06_ActiveSlot") == "Weapon") and not isBlocked
		aimCrosshair.Visible = isWeapon and not UIManager.IsAnyModalOpen() and ph ~= "PORT_PITSTOP" and ph ~= "DOCKED" and ph ~= "RESETTING"
		local isTouch = CameraInputController.IsTouchInput()
		local shouldLockMouse = isWeapon and not isTouch and UserInputService.MouseEnabled and not UIManager.IsAnyModalOpen() and UserInputService:GetFocusedTextBox() == nil
		if shouldLockMouse then
			CameraInputController.SetMouseBehaviorLayer("WeaponAim", CameraInputController.Priority.WeaponAim, Enum.MouseBehavior.LockCenter)
			UserInputService.MouseIconEnabled = false
			mouseLockedByWeapon = true
		elseif mouseLockedByWeapon then
			CameraInputController.ClearMouseBehaviorLayer("WeaponAim")
			UserInputService.MouseIconEnabled = true
			mouseLockedByWeapon = false
		end
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local cam = Workspace.CurrentCamera

		-- Smooth Over-the-Shoulder Aim Camera (Humanoid.CameraOffset + steady FOV without RMB orbit conflict)
		if isWeapon ~= lastWeaponZoom and tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") == "" then
			lastWeaponZoom = isWeapon
			local targetMaxZoom = if isWeapon then 12 else 20
			if math.abs(localPlayer.CameraMaxZoomDistance - targetMaxZoom) > 0.1 then
				localPlayer.CameraMaxZoomDistance = targetMaxZoom
			end
		end
		if hum then
			local targetOff = if isWeapon and isAdsHeld
				then Vector3.new(1.95, 0.55, -0.45)
				elseif isWeapon then Vector3.new(1.65, 0.45, 0)
				else Vector3.zero
			if (hum.CameraOffset - targetOff).Magnitude > 0.01 then
				hum.CameraOffset = hum.CameraOffset:Lerp(targetOff, math.min(1, dt * 10))
			end
			-- Disable AutoRotate while aiming weapon so Humanoid doesn't fight hrp yaw alignment (fixes spin/jitter!)
			local shouldFaceCam = isWeapon and char ~= nil and char:GetAttribute("VS01_Ragdolled") ~= true
			if shouldFaceCam and hum.AutoRotate then
				hum.AutoRotate = false
			elseif (not shouldFaceCam) and (not hum.AutoRotate) and tostring(localPlayer:GetAttribute("VS05_RepairLoop") or "") == "" then
				hum.AutoRotate = true
			end
		end
		if isWeapon then
			local targetFov = if isAdsHeld then 52 else 62
			CameraInputController.SetFOVLayer("Weapon", 40, targetFov)
		else
			CameraInputController.ClearFOVLayer("Weapon")
		end

		-- Face avatar smoothly toward camera aim & tint crosshair GOLD when Soft Aim-Assist locks a monster/mine/barrel
		if isWeapon and cam and hrp and char and char:GetAttribute("VS01_Ragdolled") ~= true then
			local look = cam.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude > 0.1 then
				local goalRoot = CFrame.lookAt(hrp.Position, hrp.Position + flat.Unit)
				hrp.CFrame = hrp.CFrame:Lerp(goalRoot, math.min(1, dt * 14))
			end

			local now = os.clock()
			if now - lastAimScanAt >= 0.066 then
				lastAimScanAt = now
				local wDef = WeaponRegistry.Get(localPlayer:GetAttribute("VS06_WeaponId") :: string?)
				local bestCos = math.cos(math.rad(wDef.AimAssistDeg))
				local locked = false
				if not cachedMonsterFolder or not cachedMonsterFolder.Parent then
					cachedMonsterFolder = Workspace:FindFirstChild("VS06_ActiveMonsters")
				end
				local function checkLock(tp: BasePart?): boolean
					if not tp then return false end
					local toT = tp.Position - cam.CFrame.Position
					return toT.Magnitude <= wDef.RangeStuds and toT.Magnitude > 0.5 and look:Dot(toT.Unit) > bestCos
				end
				local mFolder = cachedMonsterFolder
				if mFolder then
					for _, m in ipairs(mFolder:GetChildren()) do
						if checkLock(getMonsterAimPart(m, cam.CFrame.Position, look)) then locked = true; break end
					end
				end
				if not locked then
					if not cachedWeaponOcRef or not cachedWeaponOcRef.Parent then
						cachedWeaponOcRef = Workspace:FindFirstChild("OceanReference")
					end
					if cachedWeaponOcRef then
						if not cachedWeaponMinesFolder or not cachedWeaponMinesFolder.Parent then
							cachedWeaponMinesFolder = cachedWeaponOcRef:FindFirstChild("SeaMines")
						end
						if not cachedWeaponBarrelsFolder or not cachedWeaponBarrelsFolder.Parent then
							cachedWeaponBarrelsFolder = cachedWeaponOcRef:FindFirstChild("SupplyBarrels")
						end
					end
					for _, sub in ipairs({ cachedWeaponMinesFolder, cachedWeaponBarrelsFolder }) do
						if sub then
							for _, item in ipairs(sub:GetChildren()) do
								local p = if item:IsA("BasePart") then item elseif item:IsA("Model") then (item.PrimaryPart or item:FindFirstChildWhichIsA("BasePart")) else nil
								if p and p.Transparency < 0.9 and checkLock(p) then locked = true; break end
							end
						end
						if locked then break end
					end
				end
				local c = if locked then UITheme.Colors.GlossGold else UITheme.Colors.White
				aimDot.BackgroundColor3 = c
				aimRingStroke.Color = c
			end
		end
	end)

end

return Controller
