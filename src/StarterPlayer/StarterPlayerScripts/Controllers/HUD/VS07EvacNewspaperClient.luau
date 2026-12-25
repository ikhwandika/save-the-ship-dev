--!strict
-- VS07EvacNewspaperClient (VS-07 Cutscene Director): Pure-function-of-t Shot-List Cutscene Engine
-- (/roblox-cutscene film grammar: 180-deg continuity, Wide 110-165st & Medium 46-64st shots,
-- clean film cuts without wall-clipping, 2.2s PONR Alert Reveal, 8.2s 3-Shot Lifeboat Escape,
-- 7.0s 2-Shot Harbor Win & Ship Lost, Davit Drop splash + wake foam + Shot 2 explosion + SKIP [SPACE])
-- + Spinning Maritime Front-Page Newspaper ("THE HARBOR CHRONICLE").

local Controller = {}
local _started = false

function Controller.Start()
	if _started then
		return
	end
	_started = true

	local GuiService = game:GetService("GuiService")
	local HttpService = game:GetService("HttpService")
	local Players = game:GetService("Players")
	local ProximityPromptService = game:GetService("ProximityPromptService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local TweenService = game:GetService("TweenService")
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")

	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local Core = Shared:WaitForChild("Core")
	local AssetRegistry = require(Core:WaitForChild("AssetRegistry"))
	local CameraInputController = require(Core:WaitForChild("CameraInputController"))
	local FeatureFlags = require(Shared:WaitForChild("Config"):WaitForChild("FeatureFlags"))
	local Localization = require(Shared:WaitForChild("UI"):WaitForChild("Localization"))
	local Sfx = require(Shared:WaitForChild("Audio"):WaitForChild("Sfx"))
	local ShopCatalog = require(Shared:WaitForChild("Config"):WaitForChild("ShopCatalog"))
	local UIManager = require(Shared:WaitForChild("UI"):WaitForChild("UIManager"))

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local evacRemote = remotes:WaitForChild("VS07_EvacNewspaper") :: RemoteEvent
	local shoutRemote = remotes:WaitForChild("VS07_LifeboatShout") :: RemoteEvent
	local readyRemote = remotes:WaitForChild("VS07_SailAgainReady") :: RemoteEvent
	local returnLobbyRemote = remotes:WaitForChild("VS09_ReturnToLobby") :: RemoteEvent
	local devOutcomeRemote = remotes:WaitForChild("VS07_RequestTestOutcome") :: RemoteEvent
	local skipRemote = remotes:WaitForChild("VS07_SkipCutscene") :: RemoteEvent

	local newsGuiInst = playerGui:WaitForChild("VS07_NewspaperHUD", 15)
	if not (newsGuiInst and newsGuiInst:IsA("ScreenGui")) then
		warn("[VS07EvacNewspaperClient] Missing VS07_NewspaperHUD; aborting UI bind.")
		return
	end
	local newsGui = newsGuiInst
	UIManager.RegisterScreenGui(newsGui)
	local shoutBtn = newsGui:WaitForChild("Btn_ShoutHurry") :: TextButton
	local backdrop = newsGui:WaitForChild("NewspaperBackdrop") :: Frame
	UIManager.RegisterModal("Newspaper", function()
		backdrop.Visible = false
	end, false, false)
	local paper = backdrop:WaitForChild("PaperSheet") :: Frame
	local paperScale = paper:WaitForChild("PaperScale") :: UIScale
	local mastMeta = paper:WaitForChild("Masthead"):WaitForChild("MastMeta") :: TextLabel
	local headlineLbl = paper:WaitForChild("Headline") :: TextLabel
	local subHeadLbl = paper:WaitForChild("SubHeadline") :: TextLabel
	local stampFrame = paper:WaitForChild("GradeStamp") :: Frame
	local stampScale = stampFrame:WaitForChild("StampScale") :: UIScale
	local stampLbl = stampFrame:WaitForChild("GradeText") :: TextLabel
	local crewAvatar = paper:WaitForChild("CrewPhotoBox"):WaitForChild("CrewAvatar") :: ImageLabel
	local photoCaption = paper:WaitForChild("CrewPhotoBox"):WaitForChild("PhotoCaption") :: TextLabel
	local statsText = paper:WaitForChild("StatsBox"):WaitForChild("StatsText") :: TextLabel
	local awardsGrid = paper:WaitForChild("AwardsGrid") :: Frame
	local sailBtn = paper:WaitForChild("Btn_SailAgain") :: TextButton
	local sailLbl = sailBtn:WaitForChild("Label") :: TextLabel
	local lobbyBtn = paper:FindFirstChild("Btn_ReturnLobby") :: TextButton?
	local lobbyLbl = if lobbyBtn then lobbyBtn:FindFirstChild("Label") :: TextLabel? else nil
	local nearMissFooter = paper:FindFirstChild("NearMissFooter") :: Frame?
	local nearMissFill = if nearMissFooter then nearMissFooter:FindFirstChild("Fill") :: Frame? else nil
	local nearMissLbl = if nearMissFooter then nearMissFooter:FindFirstChild("Label") :: TextLabel? else nil

	local letterboxTop = newsGui:FindFirstChild("LetterboxTop") :: Frame?
	local letterboxBot = newsGui:FindFirstChild("LetterboxBottom") :: Frame?
	local cinTitleWrap = newsGui:FindFirstChild("CinematicTitle") :: Frame?
	local cinMainText = if cinTitleWrap then cinTitleWrap:FindFirstChild("MainText") :: TextLabel? else nil
	local cinSubText = if cinTitleWrap then cinTitleWrap:FindFirstChild("SubText") :: TextLabel? else nil
	local skipBtn = newsGui:FindFirstChild("Btn_SkipCutscene") :: TextButton?
	local impactFlash = newsGui:FindFirstChild("ImpactFlash") :: Frame?

	local disGui = playerGui:FindFirstChild("VS06_DisasterHUD")
	local topPill = if disGui then disGui:FindFirstChild("TopAlertPill") :: Frame? else nil
	local pillText = if topPill then topPill:FindFirstChild("AlertText") :: TextLabel? else nil
	local pillAccent = if topPill then topPill:FindFirstChild("AccentBar") :: Frame? else nil

	-- Bind DEV QA buttons in VS01_DebugHUD (Studio + Owner only!)
	if FeatureFlags.IsDevAuthorized(localPlayer) then
		task.spawn(function()
			local dbg = playerGui:WaitForChild("VS01_DebugHUD", 10)
			local drawer = dbg and dbg:FindFirstChild("DrawerPanel")
			if drawer then
				local bPonr = drawer:FindFirstChild("Btn_ForcePONR")
				if bPonr and bPonr:IsA("TextButton") then
					bPonr.Activated:Connect(function() Sfx.play("ui_click", nil, 0.08); devOutcomeRemote:FireServer("ForcePONR") end)
				end
				local bWin = drawer:FindFirstChild("Btn_ForceWin")
				if bWin and bWin:IsA("TextButton") then
					bWin.Activated:Connect(function() Sfx.play("ui_click", nil, 0.08); devOutcomeRemote:FireServer("ForceWin") end)
				end
			end
		end)
	end

	local ponrActive = false
	local ponrEndAt = 0
	local inLifeboat = false
	local sirenSound: Sound? = nil
	local trauma = 0

	type CutsceneMode = "None" | "PONRIntro" | "LifeboatEscape" | "HarborWin" | "ShipLost"
	local camMode: CutsceneMode = "None"
	local camStartAt = 0
	local camDuration = 0
	local camLifeboat: Model? = nil
	local cutsceneEventsFired: { [string]: boolean } = {}

	local animsFolder = ReplicatedStorage:WaitForChild("Animations", 10)
	local seatedTrack: AnimationTrack? = nil

	local function addTrauma(amount: number)
		local mult = tonumber(localPlayer:GetAttribute("VS08_ShakeScale"))
		local scale = if mult ~= nil then mult else 1.0
		trauma = math.clamp(trauma + amount * scale, 0, 1)
	end

	local function triggerImpactFlash(alpha: number, dur: number)
		if not impactFlash then return end
		if localPlayer:GetAttribute("VS08_ReduceFlashing") == true then return end
		impactFlash.BackgroundTransparency = math.clamp(1 - alpha, 0.15, 1)
		TweenService:Create(impactFlash, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = 1,
		}):Play()
	end

	local function stopSiren()
		if sirenSound then pcall(function() sirenSound:Stop(); sirenSound:Destroy() end); sirenSound = nil end
	end

	local invalidatePonrCacheFn: (() -> ())? = nil

	local function clearSinkingVFX()
		local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
		if vessel then
			local lights = vessel:FindFirstChild("EmergencyLights")
			if lights then
				for _, p in ipairs(lights:GetChildren()) do
					if p:IsA("BasePart") then
						p.Transparency = 1
						local pl = p:FindFirstChildOfClass("PointLight")
						if pl then pl.Enabled = false end
					end
				end
			end
			local chevs = vessel:FindFirstChild("EscapeChevrons")
			if chevs then
				for _, p in ipairs(chevs:GetChildren()) do
					if p:IsA("BasePart") then
						p.Transparency = 1
					end
				end
			end
			local smk = vessel:FindFirstChild("VS07_SinkSmoke")
			if smk then smk:Destroy() end
		end
		if invalidatePonrCacheFn then
			invalidatePonrCacheFn()
		end
	end

	local function spawnSinkingVFX()
		clearSinkingVFX()
		local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
		local root = if vessel and vessel:IsA("Model") then vessel.PrimaryPart else nil
		if not (vessel and root) then return end

		local lights = vessel:FindFirstChild("EmergencyLights")
		if lights then
			for _, p in ipairs(lights:GetChildren()) do
				if p:IsA("BasePart") then
					p.Transparency = 0
					local pl = p:FindFirstChildOfClass("PointLight")
					if pl then pl.Enabled = true end
				end
			end
		end
		local chevs = vessel:FindFirstChild("EscapeChevrons")
		if chevs then
			for _, p in ipairs(chevs:GetChildren()) do
				if p:IsA("BasePart") then
					p.Transparency = 0.15
				end
			end
		end

		local smokeAnchor = Instance.new("Part"); smokeAnchor.Name = "VS07_SinkSmoke"; smokeAnchor.Size = Vector3.new(4, 1, 4); smokeAnchor.Transparency = 1
		smokeAnchor.Anchored = true; smokeAnchor.CanCollide = false; smokeAnchor.CanQuery = false
		smokeAnchor.CFrame = root.CFrame * CFrame.new(0, 32, 4); smokeAnchor:SetAttribute("LocalOffset", Vector3.new(0, 32, 4)); smokeAnchor.Parent = vessel
		local sm = Instance.new("ParticleEmitter")
		sm.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(26, 24, 28)), ColorSequenceKeypoint.new(1, Color3.fromRGB(65, 62, 68)) })
		sm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 14) })
		sm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
		sm.Lifetime = NumberRange.new(2.2, 3.6); sm.Speed = NumberRange.new(14, 24); sm.SpreadAngle = Vector2.new(28, 28); sm.Rate = 34; sm.Parent = smokeAnchor
	end

	local function spawnExplosionFX(pos: Vector3, scaleMult: number?)
		local sc = scaleMult or 1.0
		local p = Instance.new("Part"); p.Name = "VS07_BoilerBlastFX"; p.Shape = Enum.PartType.Ball; p.Size = Vector3.new(4 * sc, 4 * sc, 4 * sc)
		p.CFrame = CFrame.new(pos); p.Color = Color3.fromRGB(255, 142, 36); p.Material = Enum.Material.Neon; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.Parent = Workspace
		TweenService:Create(p, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(22 * sc, 22 * sc, 22 * sc), Transparency = 1 }):Play()
		local embers = Instance.new("ParticleEmitter")
		embers.Color = ColorSequence.new(Color3.fromRGB(255, 195, 55), Color3.fromRGB(220, 42, 18))
		embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5 * sc), NumberSequenceKeypoint.new(1, 0) })
		embers.Lifetime = NumberRange.new(0.8, 1.6); embers.Speed = NumberRange.new(20 * sc, 42 * sc); embers.SpreadAngle = Vector2.new(80, 80); embers.Parent = p; embers:Emit(math.floor(55 * sc))
		task.delay(1.8, function() if p.Parent then p:Destroy() end end)
	end

	local function spawnWaterSplashBurst(pos: Vector3)
		local p = Instance.new("Part"); p.Name = "VS07_DavitSplash"; p.Size = Vector3.new(14, 1, 14); p.Transparency = 1
		p.CFrame = CFrame.new(pos.X, 0.5, pos.Z); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.Parent = Workspace
		local sp = Instance.new("ParticleEmitter")
		sp.Color = ColorSequence.new(Color3.fromRGB(225, 244, 255), Color3.fromRGB(115, 178, 215))
		sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4.5), NumberSequenceKeypoint.new(0.5, 8.5), NumberSequenceKeypoint.new(1, 11) })
		sp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
		sp.Lifetime = NumberRange.new(0.8, 1.5); sp.Speed = NumberRange.new(22, 42); sp.SpreadAngle = Vector2.new(42, 42)
		sp.Acceleration = Vector3.new(0, -35, 0); sp.Parent = p; sp:Emit(85)
		task.delay(1.8, function() if p.Parent then p:Destroy() end end)
	end

	local function attachLifeboatWake(lb: Model)
		local rp = lb.PrimaryPart
		if not rp or rp:FindFirstChild("VS07_LifeboatWake") then return end
		local w = Instance.new("ParticleEmitter")
		w.Name = "VS07_LifeboatWake"
		w.Color = ColorSequence.new(Color3.fromRGB(228, 245, 255))
		w.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 6.5) })
		w.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
		w.Lifetime = NumberRange.new(0.9, 1.6); w.Speed = NumberRange.new(4, 10); w.SpreadAngle = Vector2.new(35, 35)
		w.Rate = 48; w.Parent = rp
	end

	local function spawnRescueFlare(pos: Vector3, isVictory: boolean)
		local f = Instance.new("Part"); f.Name = "VS07_RescueFlare"; f.Shape = Enum.PartType.Ball; f.Size = Vector3.new(1.5, 1.5, 1.5)
		f.CFrame = CFrame.new(pos + Vector3.new(0, 4, 0)); f.Color = if isVictory then Color3.fromRGB(255, 224, 64) else Color3.fromRGB(255, 92, 24)
		f.Material = Enum.Material.Neon; f.Anchored = true; f.CanCollide = false; f.CanQuery = false; f.Parent = Workspace
		local pl = Instance.new("PointLight"); pl.Color = f.Color; pl.Range = 48; pl.Brightness = 4.5; pl.Parent = f
		local tr = Instance.new("ParticleEmitter")
		tr.Color = ColorSequence.new(f.Color, Color3.fromRGB(255, 255, 255))
		tr.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.8), NumberSequenceKeypoint.new(1, 0) })
		tr.Lifetime = NumberRange.new(0.6, 1.2); tr.Speed = NumberRange.new(2, 8); tr.Rate = 60; tr.Parent = f
		TweenService:Create(f, TweenInfo.new(2.0, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(pos + Vector3.new(math.random(-8, 8), 64, math.random(-8, 8))) }):Play()
		task.delay(2.0, function()
			if tr.Parent then if isVictory then tr:Emit(70) end; tr.Rate = 0 end
			if f.Parent then TweenService:Create(f, TweenInfo.new(0.5), { Transparency = 1 }):Play(); task.delay(1.2, function() if f.Parent then f:Destroy() end end) end
		end)
	end

	local function setLetterbox(active: boolean, title: string?, subtitle: string?)
		local ti = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		if letterboxTop then TweenService:Create(letterboxTop, ti, { Position = UDim2.new(0, 0, 0, if active then 0 else -90) }):Play() end
		if letterboxBot then TweenService:Create(letterboxBot, ti, { Position = UDim2.new(0, 0, 1, if active then 0 else 90) }):Play() end
		if cinTitleWrap then
			cinTitleWrap.Visible = active and (title ~= nil)
			if cinMainText and title then cinMainText.Text = title end
			if cinSubText and subtitle then cinSubText.Text = subtitle end
		end
	end

	local function startCutscene(mode: CutsceneMode, duration: number, lb: Model?)
		local cam = Workspace.CurrentCamera
		if not cam then return end
		camMode = mode
		camStartAt = os.clock()
		camDuration = duration
		camLifeboat = lb
		table.clear(cutsceneEventsFired)
		localPlayer:SetAttribute("VS07_CutsceneActive", true)
		CameraInputController.SetCameraTypeLayer("Cutscene", CameraInputController.Priority.Cutscene, Enum.CameraType.Scriptable)
		if skipBtn then skipBtn.Visible = false end
		if topPill then topPill.Visible = false end
		ProximityPromptService.Enabled = false

		if mode == "PONRIntro" then
			setLetterbox(true, Localization.T("CUT_PONR_T"), Localization.T("CUT_PONR_S"))
		elseif mode == "LifeboatEscape" then
			setLetterbox(true, Localization.T("CUT_LIFEBOAT_T"), Localization.T("CUT_LIFEBOAT_S"))
			if lb then attachLifeboatWake(lb) end
		elseif mode == "HarborWin" then
			setLetterbox(true, Localization.T("CUT_WIN_T"), Localization.T("CUT_WIN_S"))
		elseif mode == "ShipLost" then
			setLetterbox(true, Localization.T("CUT_LOST_T"), Localization.T("CUT_LOST_S"))
		end
	end

	local function stopCutscene()
		setLetterbox(false, nil, nil)
		if skipBtn then skipBtn.Visible = false end
		if seatedTrack and seatedTrack.IsPlaying then seatedTrack:Stop(0.15) end
		if not inLifeboat and not UIManager.IsAnyModalOpen() then ProximityPromptService.Enabled = true end
		if ponrActive and topPill then topPill.Visible = true end
		localPlayer:SetAttribute("VS07_CutsceneActive", false)
		if camMode == "None" then return end
		camMode = "None"
		camLifeboat = nil
		local cam = Workspace.CurrentCamera
		CameraInputController.ClearFOVLayer("Cutscene")
		CameraInputController.ClearCameraTypeLayer("Cutscene")
		if cam and localPlayer:GetAttribute("VS02_IsHelmsman") ~= true then
			local char = localPlayer.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			if hum then
				cam.CameraSubject = hum
			end
		end
	end

	-- Skip button / [SPACE] (available after 2.0s on ending cutscenes)
	local function trySkipCutscene()
		if camMode == "None" or camMode == "PONRIntro" then return end
		if (os.clock() - camStartAt) < 2.0 then return end
		Sfx.play("ui_click", nil, 0.08)
		skipRemote:FireServer()
	end
	if skipBtn then skipBtn.Activated:Connect(trySkipCutscene) end
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == Enum.KeyCode.Space and camMode ~= "None" and camMode ~= "PONRIntro" then
			trySkipCutscene()
		elseif not processed and inLifeboat and input.KeyCode == Enum.KeyCode.Q then
			shoutRemote:FireServer()
		end
	end)

	local function setAwardCard(cardName: string, winner: string, detail: string)
		local card = awardsGrid:FindFirstChild(cardName)
		if not card then return end
		local w = card:FindFirstChild("Winner"); local d = card:FindFirstChild("Detail")
		if w and w:IsA("TextLabel") then w.Text = winner end
		if d and d:IsA("TextLabel") then d.Text = Localization.TranslateText(detail) end
	end

	local lastEarnedCoins = 0
	local lobbyReturnPending = false

	local function refreshNearMissFooter()
		if not (nearMissFooter and nearMissFill and nearMissLbl) then return end
		local currentCoins = tonumber(localPlayer:GetAttribute("STS_Coins")) or 0
		local owned: { [string]: boolean } = {}
		local rawOwned = localPlayer:GetAttribute("STS_OwnedItems")
		if type(rawOwned) == "string" and rawOwned ~= "" then
			local okJ, parsed = pcall(function() return HttpService:JSONDecode(rawOwned) end)
			if okJ and type(parsed) == "table" then owned = parsed end
		end
		local nextTarget = ShopCatalog.GetNextUnownedTarget(currentCoins, owned)
		if nextTarget then
			nearMissFill.Size = UDim2.fromScale(math.clamp(nextTarget.Progress, 0.04, 1), 1)
			nearMissLbl.Text = Localization.T("NEWS_NEAR_MISS", lastEarnedCoins, nextTarget.Remaining, nextTarget.Item.DisplayName)
		else
			nearMissFill.Size = UDim2.fromScale(1, 1)
			nearMissLbl.Text = Localization.T("NEWS_ALL_UNLOCKED", lastEarnedCoins)
		end
	end

	localPlayer:GetAttributeChangedSignal("STS_Coins"):Connect(function()
		if backdrop.Visible then refreshNearMissFooter() end
	end)
	localPlayer:GetAttributeChangedSignal("STS_OwnedItems"):Connect(function()
		if backdrop.Visible then refreshNearMissFooter() end
	end)

	local function showSpinningNewspaper(summary: any, isCoop: boolean)
		UIManager.NotifyModalOpened("Newspaper")
		stopCutscene()
		ProximityPromptService.Enabled = false
		setLetterbox(false, nil, nil)
		if skipBtn then skipBtn.Visible = false end
		lobbyReturnPending = false
		if lobbyBtn then lobbyBtn.Interactable = true end

		mastMeta.Text = Localization.T("NEWS_EDITION", tonumber(summary.RoundId) or 1)
		headlineLbl.Text = Localization.TranslateText(tostring(summary.Headline or "VOYAGE COMPLETE!"))
		subHeadLbl.Text = Localization.TranslateText(tostring(summary.SubHeadline or ""))
		photoCaption.Text = Localization.TranslateText(tostring(summary.PhotoCaption or ""))
		statsText.Text = Localization.T(
			"NEWS_STATS",
			tonumber(summary.SurvivedCount) or 0, tonumber(summary.TotalCrew) or 1,
			tonumber(summary.SalvageScore) or 0, tonumber(summary.BossBounty) or 0,
			tonumber(summary.ChestBonus) or 0, tonumber(summary.TotalScore) or 0
		) .. string.format("\nFISH CAUGHT: %d", tonumber(summary.TotalFishCaught) or 0)
		local aw = summary.Awards or {}
		local extraAwards = {}
		if aw.MasterAngler and aw.MasterAngler.Winner ~= "—" then
			table.insert(extraAwards, string.format("ANGLER: %s (%s)", aw.MasterAngler.Winner, aw.MasterAngler.Detail))
		end
		if aw.IronHelmsman and aw.IronHelmsman.Winner ~= "—" then
			table.insert(extraAwards, string.format("HELMSMAN: %s", aw.IronHelmsman.Winner))
		end
		if #extraAwards > 0 then
			statsText.Text = statsText.Text .. "\n" .. table.concat(extraAwards, " • ")
		end
		local awTitle = paper:FindFirstChild("TextLabel")
		if awTitle and awTitle:IsA("TextLabel") then awTitle.Text = Localization.T("NEWS_AWARDS_HDR") end
		local awMap = {
			Award_KrakenSlayer = "AWARD_KRAKEN",
			Award_MasterPlumber = "AWARD_PLUMBER",
			Award_HumanRagdoll = "AWARD_RAGDOLL",
			Award_GreedyPirate = "AWARD_PIRATE",
		}
		for cName, key in pairs(awMap) do
			local c = awardsGrid:FindFirstChild(cName)
			local t = if c then c:FindFirstChild("Title", true) else nil
			if t and t:IsA("TextLabel") then t.Text = Localization.T(key) end
		end
		if lobbyLbl then lobbyLbl.Text = Localization.T("NEWS_RETURN_LOBBY") end
		if skipBtn then skipBtn.Text = Localization.T("NEWS_SKIP") end
		local shLbl = shoutBtn:FindFirstChild("Label")
		if shLbl and shLbl:IsA("TextLabel") then shLbl.Text = Localization.T("NEWS_SHOUT") end
		local aw = summary.Awards or {}
		if aw.KrakenSlayer then setAwardCard("Award_KrakenSlayer", aw.KrakenSlayer.Winner, aw.KrakenSlayer.Detail) end
		if aw.MasterPlumber then setAwardCard("Award_MasterPlumber", aw.MasterPlumber.Winner, aw.MasterPlumber.Detail) end
		if aw.HumanRagdoll then setAwardCard("Award_HumanRagdoll", aw.HumanRagdoll.Winner, aw.HumanRagdoll.Detail) end
		if aw.GreedyPirate then setAwardCard("Award_GreedyPirate", aw.GreedyPirate.Winner, aw.GreedyPirate.Detail) end

		local uid = tonumber(summary.PhotoUserId) or localPlayer.UserId
		task.spawn(function()
			local ok, img = pcall(function() return Players:GetUserThumbnailAsync(uid, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size180x180) end)
			if ok and type(img) == "string" then crewAvatar.Image = img end
		end)

		local stars = math.clamp(math.floor(tonumber(summary.Stars) or 0), 0, 3)
		local starIcons = string.rep("★", stars) .. string.rep("☆", 3 - stars)
		local starSub = Localization.TranslateText(tostring(summary.StarLabel or (if stars == 3 then "PERFECT VOYAGE!" elseif stars == 2 then "LOW DAMAGE!" elseif stars == 1 then "SURVIVED!" else "LOST CONTACT")))
		stampLbl.Text = string.format("%s\n%s", starIcons, starSub)
		local sColors = {
			[3] = Color3.fromRGB(238, 178, 28),
			[2] = Color3.fromRGB(48, 192, 92),
			[1] = Color3.fromRGB(52, 146, 232),
			[0] = Color3.fromRGB(214, 42, 42),
		}
		stampFrame.BackgroundColor3 = sColors[stars] or Color3.fromRGB(214, 42, 42)
		stampFrame.Visible = false
		sailLbl.Text = if isCoop then Localization.T("NEWS_SAIL_COOP") else Localization.T("NEWS_SAIL_AGAIN")
		sailBtn.BackgroundColor3 = Color3.fromRGB(54, 198, 92)

		lastEarnedCoins = tonumber(summary.CoinsEarned) or 0
		refreshNearMissFooter()

		local targetScale = 1.0
		local okRM, reducedMotion = pcall(function()
			return (GuiService :: any).ReducedMotionEnabled == true
		end)
		local useReducedMotion = okRM and reducedMotion == true

		if useReducedMotion then
			paper.Rotation = -1.8
			paperScale.Scale = 0.92
			backdrop.Visible = true
			Sfx.play("wave_crash", nil, 0.05)
			TweenService:Create(paperScale, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = targetScale }):Play()
			stampScale.Scale = 1.0
			stampFrame.Visible = true
			Sfx.play("newspaper_stamp", nil, 0.06)
		else
			paper.Rotation = -360; paperScale.Scale = 0.14; backdrop.Visible = true
			Sfx.play("wave_crash", nil, 0.05)
			TweenService:Create(paper, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Rotation = -1.8 }):Play()
			TweenService:Create(paperScale, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = targetScale }):Play()
			task.delay(0.60, function()
				if not backdrop.Visible then return end
				stampScale.Scale = 2.6; stampFrame.Visible = true; Sfx.play("newspaper_stamp", nil, 0.06)
				TweenService:Create(stampScale, TweenInfo.new(0.24, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
			end)
		end
		UIManager.FocusModal(sailBtn)
	end

	shoutBtn.Activated:Connect(function() if inLifeboat then shoutRemote:FireServer() end end)
	sailBtn.Activated:Connect(function()
		Sfx.play("ui_click", nil, 0.08); sailBtn.BackgroundColor3 = Color3.fromRGB(38, 148, 72)
		sailLbl.Text = Localization.T("NEWS_READY"); readyRemote:FireServer()
	end)
	if lobbyBtn then
		lobbyBtn.Activated:Connect(function()
			if lobbyReturnPending then return end
			lobbyReturnPending = true
			Sfx.play("ui_click", nil, 0.08)
			lobbyBtn.Interactable = false
			if lobbyLbl then lobbyLbl.Text = Localization.T("NEWS_TO_LOBBY") end
			returnLobbyRemote:FireServer()
		end)
	end
	returnLobbyRemote.OnClientEvent:Connect(function(info)
		if type(info) == "table" and info.Status == "StudioBypass" and lobbyBtn then
			lobbyReturnPending = false
			lobbyBtn.Interactable = true
			if lobbyLbl then lobbyLbl.Text = Localization.T("NEWS_STUDIO_LOBBY") end
		end
	end)

	local function refreshStaticNewspaperLabels()
		if lobbyLbl then lobbyLbl.Text = Localization.T("NEWS_RETURN_LOBBY") end
		if skipBtn then skipBtn.Text = Localization.T("NEWS_SKIP") end
		local shLbl = shoutBtn:FindFirstChild("Label")
		if shLbl and shLbl:IsA("TextLabel") then shLbl.Text = Localization.T("NEWS_SHOUT") end
	end
	refreshStaticNewspaperLabels()
	Localization.OnChanged(refreshStaticNewspaperLabels)

	evacRemote.OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then return end
		local act = payload.Action
		if act == "Reset" then
			ponrActive = false; inLifeboat = false; shoutBtn.Visible = false; backdrop.Visible = false
			lobbyReturnPending = false
			if lobbyBtn then lobbyBtn.Interactable = true end
			UIManager.NotifyModalClosed("Newspaper")
			UIManager.ClearModalFocus()
			if not UIManager.IsAnyModalOpen() then ProximityPromptService.Enabled = true end
			stopSiren(); clearSinkingVFX(); stopCutscene()
			if topPill then topPill.Visible = false end
		elseif act == "PONRStart" then
			local introDur = tonumber(payload.IntroDuration) or 2.2
			ponrActive = true; ponrEndAt = os.clock() + (tonumber(payload.Duration) or 25) + introDur
			spawnSinkingVFX(); addTrauma(0.55); stopSiren()
			sirenSound = Sfx.play("brace_siren", Workspace, 0.02)
			local lb = if typeof(payload.Lifeboat) == "Instance" and payload.Lifeboat:IsA("Model") then payload.Lifeboat else nil
			startCutscene("PONRIntro", introDur, lb)
			if topPill and pillText and pillAccent then pillAccent.BackgroundColor3 = Color3.fromRGB(238, 42, 42); topPill.Visible = true end
		elseif act == "BoilerBlast" and typeof(payload.Pos) == "Vector3" then
			Sfx.play("engine_explode", nil, 0.04); spawnExplosionFX(payload.Pos, 1.0); addTrauma(0.65)
		elseif act == "BoardedLifeboat" then
			inLifeboat = true; shoutBtn.Visible = true; Sfx.play("coin_pickup", nil, 0.06)
			ProximityPromptService.Enabled = false
			-- Play R15 Brace/Hold animation while seated in lifeboat!
			local char = localPlayer.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			local anim = if hum then hum:FindFirstChildOfClass("Animator") else nil
			local obj = AssetRegistry.GetAnimation("Anim_Brace_Hold", "Character")
			if anim and obj and obj:IsA("Animation") then
				local ok, tr = pcall(function() return anim:LoadAnimation(obj) end)
				if ok and tr then tr.Looped = true; tr.Priority = Enum.AnimationPriority.Action2; tr:Play(0.15); seatedTrack = tr end
			end
		elseif act == "LifeboatShout" and typeof(payload.Pos) == "Vector3" then
			Sfx.play("ship_horn", nil, 0.08); spawnRescueFlare(payload.Pos, false)
		elseif act == "ChestEvent" then
			Sfx.play("coin_pickup", nil, 0.06)
			if topPill and pillText then pillText.Text = Localization.TranslateText(tostring(payload.Text or "GOLDEN CHEST!")); topPill.Visible = true end
		elseif act == "LifeboatLaunch" then
			ponrActive = false; shoutBtn.Visible = false; stopSiren()
			if topPill then topPill.Visible = false end
			local lb = if typeof(payload.Lifeboat) == "Instance" and payload.Lifeboat:IsA("Model") then payload.Lifeboat else nil
			local dur = tonumber(payload.Duration) or 8.2
			startCutscene(if (payload.HasSurvivors == true and lb) then "LifeboatEscape" else "ShipLost", dur, lb)
		elseif act == "HarborWinCinematic" then
			Sfx.play("ship_horn", nil, 0.04)
			local vessel = Workspace:FindFirstChild("SaveTheShip_Vessel")
			local root = if vessel and vessel:IsA("Model") then vessel.PrimaryPart else nil
			if root then
				spawnRescueFlare(root.CFrame:PointToWorldSpace(Vector3.new(-14, 16, -52)), true)
				spawnRescueFlare(root.CFrame:PointToWorldSpace(Vector3.new(14, 16, -52)), true)
			end
			startCutscene("HarborWin", tonumber(payload.Duration) or 7.0, nil)
		elseif act == "ShowNewspaper" and type(payload.Summary) == "table" then
			showSpinningNewspaper(payload.Summary, payload.IsCoop == true)
		elseif act == "ReadyUpdate" then
			sailLbl.Text = Localization.T("NEWS_READY_UPD", tonumber(payload.ReadyCount) or 0, tonumber(payload.TotalCrew) or 1, tonumber(payload.AutoStartLeft) or 0)
		end
	end)

	-- Helper: smooth ease in-out for slow deliberate dolly inside each film shot
	local function smoothStep(u: number): number
		local c = math.clamp(u, 0, 1)
		return c * c * (3 - 2 * c)
	end

	local cachedVessel: Model? = nil
	local cachedEmergLights: { PointLight } = {}
	local cachedChevrons: { BasePart } = {}
	local cachedSinkSmoke: BasePart? = nil
	local vesselCacheConn: RBXScriptConnection? = nil

	local function invalidatePonrCache()
		cachedVessel = nil
		table.clear(cachedEmergLights)
		table.clear(cachedChevrons)
		cachedSinkSmoke = nil
		if vesselCacheConn then
			vesselCacheConn:Disconnect()
			vesselCacheConn = nil
		end
	end
	invalidatePonrCacheFn = invalidatePonrCache

	local function refreshPonrCache(vessel: Model)
		if cachedVessel == vessel and vessel.Parent ~= nil and (#cachedEmergLights > 0 or #cachedChevrons > 0 or cachedSinkSmoke ~= nil) then
			return
		end
		invalidatePonrCache()
		cachedVessel = vessel
		vesselCacheConn = vessel.AncestryChanged:Connect(function(_, parent)
			if not parent then
				invalidatePonrCache()
			end
		end)
		local lights = vessel:FindFirstChild("EmergencyLights")
		if lights then
			for _, p in ipairs(lights:GetChildren()) do
				if p:IsA("BasePart") then
					local pl = p:FindFirstChildOfClass("PointLight")
					if pl then
						table.insert(cachedEmergLights, pl)
					end
				end
			end
		end
		local chevs = vessel:FindFirstChild("EscapeChevrons")
		if chevs then
			for _, p in ipairs(chevs:GetChildren()) do
				if p:IsA("BasePart") then
					table.insert(cachedChevrons, p)
				end
			end
		end
		local smk = vessel:FindFirstChild("VS07_SinkSmoke")
		if smk and smk:IsA("BasePart") then
			cachedSinkSmoke = smk
		end
	end

	-- Render Loop: Pure-Function-of-t Shot-List Cutscene Director (Clean 180-deg Film Cuts, Wide Distances!)
	RunService.RenderStepped:Connect(function(dt: number)
		if camMode == "None" and not ponrActive and trauma <= 0.001 then
			return
		end
		local now = os.clock()
		local cam = Workspace.CurrentCamera
		local vessel = if cachedVessel and cachedVessel.Parent ~= nil then cachedVessel else Workspace:FindFirstChild("SaveTheShip_Vessel")
		local root = if vessel and vessel:IsA("Model") then vessel.PrimaryPart else nil

		-- 1. Update PONR Countdown & Sinking Ship VFX
		if ponrActive and vessel and vessel:IsA("Model") and root then
			refreshPonrCache(vessel)
			local left = math.max(0, ponrEndAt - now)
			if topPill and pillText then pillText.Text = Localization.T("PONR_COUNTDOWN", left) end
			local pulse = 0.5 + 0.5 * math.sin(now * 9.0)
			for _, pl in ipairs(cachedEmergLights) do
				if pl.Parent then
					pl.Brightness = 1.2 + pulse * 4.0
				end
			end
			for i, p in ipairs(cachedChevrons) do
				if p.Parent then
					p.Transparency = 0.1 + 0.45 * (0.5 + 0.5 * math.sin(now * 7 - i * 0.8))
				end
			end
			if cachedSinkSmoke and cachedSinkSmoke.Parent then
				local off = cachedSinkSmoke:GetAttribute("LocalOffset")
				if typeof(off) == "Vector3" then
					cachedSinkSmoke.CFrame = root.CFrame * CFrame.new(off)
				end
			end
		end

		-- 2. Trauma^2 Shake
		trauma = math.max(0, trauma - dt * 1.15)
		local shakeMag = (trauma * trauma) * 1.45
		local shakeCF = if shakeMag > 0.01 then CFrame.new((math.random() * 2 - 1) * shakeMag, (math.random() * 2 - 1) * shakeMag, 0) else CFrame.identity

		-- 3. Shot-List Cutscene Director (Evaluated purely from t = elapsed!)
		if cam and camMode ~= "None" and root then
			local t = now - camStartAt
			if skipBtn and camMode ~= "PONRIntro" and t >= 2.0 and not backdrop.Visible and #Players:GetPlayers() <= 1 then
				skipBtn.Visible = true
			end

			if camMode == "PONRIntro" then
				-- 2.2s Wide Stern Reveal (78 -> 64 studs off starboard-stern, clean view of glowing Lifeboat!)
				if t >= camDuration then
					stopCutscene()
					return
				end
				local u = smoothStep(t / camDuration)
				local camPos = root.CFrame:PointToWorldSpace(Vector3.new(66 - u * 10, 32 - u * 4, 82 - u * 10))
				local lookAt = root.CFrame:PointToWorldSpace(Vector3.new(12, 16, 40))
				CameraInputController.SetFOVLayer("Cutscene", 60, 52)
				cam.CFrame = CFrame.lookAt(camPos, lookAt) * shakeCF

			elseif camMode == "LifeboatEscape" and camLifeboat and camLifeboat.Parent then
				local lbRoot = camLifeboat.PrimaryPart
				local lbPos = if lbRoot then lbRoot.Position else camLifeboat:GetPivot().Position
				local shipPos = root.Position + Vector3.new(0, 14, 0)
				local right = root.CFrame.RightVector
				local fwd = root.CFrame.LookVector

				-- Timed scripted impact beats!
				if t >= 0.65 and not cutsceneEventsFired["DavitSplash"] then
					cutsceneEventsFired["DavitSplash"] = true
					Sfx.play("wave_crash", nil, 0.04)
					spawnWaterSplashBurst(lbPos)
					triggerImpactFlash(0.45, 0.25)
					addTrauma(0.85)
				end
				if t >= 3.2 and not cutsceneEventsFired["Shot2Blast"] then
					cutsceneEventsFired["Shot2Blast"] = true
					Sfx.play("engine_explode", nil, 0.04)
					spawnExplosionFX(root.CFrame:PointToWorldSpace(Vector3.new(0, 26, 8)), 1.65)
					triggerImpactFlash(0.35, 0.22)
					addTrauma(0.75)
				end

				if t < 2.4 then
					-- SHOT 1 (0.0-2.4s): Medium-Wide Davit Drop Splash (46 studs, FOV 52)
					local u = smoothStep(t / 2.4)
					local camPos = lbPos + right * (30 + u * 8) - fwd * (34 - u * 4) + Vector3.new(0, 14 - u * 4, 0)
					CameraInputController.SetFOVLayer("Cutscene", 60, 52)
					cam.CFrame = CFrame.lookAt(camPos, lbPos + Vector3.new(0, 2, 0)) * shakeCF
				elseif t < 5.2 then
					-- SHOT 2 (2.4-5.2s): Wide Hero Rowing + Burning Ship Background (62 studs, FOV 50, same 180-deg side!)
					local u = smoothStep((t - 2.4) / 2.8)
					local camPos = lbPos + right * (44 + u * 10) - fwd * (40 + u * 6) + Vector3.new(0, 14 + u * 4, 0)
					local lookAt = lbPos:Lerp(shipPos, 0.42)
					CameraInputController.SetFOVLayer("Cutscene", 60, 50)
					cam.CFrame = CFrame.lookAt(camPos, lookAt) * shakeCF
				else
					-- SHOT 3 (5.2-8.2s): Epic Wide Aftermath Crane (135->155 studs, FOV 48, FULL 148-stud ship + tiny lifeboat!)
					local u = smoothStep((t - 5.2) / 3.0)
					local camPos = shipPos + right * (105 + u * 22) - fwd * (82 + u * 14) + Vector3.new(0, 46 + u * 16, 0)
					local lookAt = shipPos:Lerp(lbPos, 0.30)
					CameraInputController.SetFOVLayer("Cutscene", 60, 48)
					cam.CFrame = CFrame.lookAt(camPos, lookAt) * shakeCF
				end

			elseif camMode == "HarborWin" then
				-- 7.0s 2-Shot Triumphant Harbor Arrival (Wide 135st -> Hero Bow 64st)
				if t >= 1.2 and not cutsceneEventsFired["WinFlare2"] then
					cutsceneEventsFired["WinFlare2"] = true
					spawnRescueFlare(root.CFrame:PointToWorldSpace(Vector3.new(0, 22, -40)), true)
				end
				if t < 3.5 then
					-- SHOT 1 (0.0-3.5s): Wide Port-Bow Establishing Glide (135->118 studs, full 148-stud ship!)
					local u = smoothStep(t / 3.5)
					local camPos = root.CFrame:PointToWorldSpace(Vector3.new(-88 + u * 16, 40 - u * 4, -98 + u * 12))
					local lookAt = root.CFrame:PointToWorldSpace(Vector3.new(0, 16, -6))
					CameraInputController.SetFOVLayer("Cutscene", 60, 50)
					cam.CFrame = CFrame.lookAt(camPos, lookAt) * shakeCF
				else
					-- SHOT 2 (3.5-7.0s): Slow Hero Bow Pull-Back (60->76 studs, FOV 48)
					local u = smoothStep((t - 3.5) / 3.5)
					local camPos = root.CFrame:PointToWorldSpace(Vector3.new(-28 - u * 14, 24 + u * 6, -78 - u * 16))
					local lookAt = root.CFrame:PointToWorldSpace(Vector3.new(0, 18, -16))
					CameraInputController.SetFOVLayer("Cutscene", 60, 48)
					cam.CFrame = CFrame.lookAt(camPos, lookAt) * shakeCF
				end

			elseif camMode == "ShipLost" then
				-- 7.0s 2-Shot Ship Lost Tragedy (105st Plunge -> 160st High Crane Vortex)
				if t >= 1.1 and not cutsceneEventsFired["LostBlast"] then
					cutsceneEventsFired["LostBlast"] = true
					Sfx.play("engine_explode", nil, 0.04)
					spawnExplosionFX(root.CFrame:PointToWorldSpace(Vector3.new(0, 24, 6)), 1.8)
					triggerImpactFlash(0.4, 0.25)
					addTrauma(0.85)
				end
				local shipPos = root.Position + Vector3.new(0, 10, 0)
				if t < 3.4 then
					local u = smoothStep(t / 3.4)
					local camPos = shipPos + root.CFrame.RightVector * (78 + u * 12) + root.CFrame.LookVector * (68 - u * 8) + Vector3.new(0, 28 + u * 8, 0)
					CameraInputController.SetFOVLayer("Cutscene", 60, 52)
					cam.CFrame = CFrame.lookAt(camPos, shipPos) * shakeCF
				else
					local u = smoothStep((t - 3.4) / 3.6)
					local camPos = shipPos + root.CFrame.RightVector * (118 + u * 24) - root.CFrame.LookVector * (90 + u * 14) + Vector3.new(0, 56 + u * 20, 0)
					CameraInputController.SetFOVLayer("Cutscene", 60, 48)
					cam.CFrame = CFrame.lookAt(camPos, shipPos - Vector3.new(0, 6, 0)) * shakeCF
				end
			end

		elseif cam and cam.CameraType == Enum.CameraType.Custom and shakeMag > 0.01 then
			-- Translation-only shake avoids rotational drift/spinning in Roblox's default camera!
			cam.CFrame = cam.CFrame * CFrame.new(shakeCF.Position)
		end
	end)

end

return Controller
