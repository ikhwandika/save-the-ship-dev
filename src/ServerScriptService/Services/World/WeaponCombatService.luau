--!strict
-- WeaponCombatService (VS-06): Server-authoritative 2-Slot switching (Tool vs Weapon),
-- Flintlock Pistol (Tier 1) magazine + auto-reload + unlimited reserve, and raycast hit validation.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ServerShared = ServerScriptService:WaitForChild("SharedServices")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Core"):WaitForChild("Net"))
local DataStoreProfileService = require(ServerShared:WaitForChild("DataStoreProfileService"))
local PlayerLifecycle = require(ServerShared:WaitForChild("PlayerLifecycle"))
local WeaponRegistry = require(Shared:WaitForChild("Config"):WaitForChild("WeaponRegistry"))
local FishingService = require(script.Parent.Parent:WaitForChild("Economy"):WaitForChild("FishingService"))

local WeaponCombatService = {}

type PlayerWeaponState = {
	Slot: "Tool" | "Weapon" | "Rod" | "Empty",
	WeaponId: string,
	Ammo: number,
	Reloading: boolean,
	ReloadToken: number,
	LastFireAt: number,
}

local _states: { [Player]: PlayerWeaponState } = {}
local _fxRemote: RemoteEvent? = nil
local _hitCallback: ((Player, Instance, Vector3, number, number) -> boolean)? = nil

local function ensureState(player: Player): PlayerWeaponState
	local st = _states[player]
	if not st then
		local prof = DataStoreProfileService.GetProfile(player)
		if not player.Parent then
			return {
				Slot = "Tool",
				WeaponId = "FlintlockPistol",
				Ammo = 6,
				Reloading = false,
				ReloadToken = 0,
				LastFireAt = 0,
			}
		end
		if _states[player] then
			return _states[player]
		end
		local def = WeaponRegistry.Get(prof.EquippedWeapon)
		st = {
			Slot = "Tool",
			WeaponId = def.Id,
			Ammo = def.MagSize,
			Reloading = false,
			ReloadToken = 0,
			LastFireAt = 0,
		}
		_states[player] = st
		player:SetAttribute("VS06_ActiveSlot", st.Slot)
		player:SetAttribute("VS06_WeaponId", st.WeaponId)
		player:SetAttribute("VS06_Ammo", st.Ammo)
		player:SetAttribute("VS06_MagSize", def.MagSize)
		player:SetAttribute("VS06_Reloading", false)
	end
	return st
end

local function startReload(player: Player, st: PlayerWeaponState)
	local def = WeaponRegistry.Get(st.WeaponId)
	if st.Reloading or st.Ammo >= def.MagSize then
		return
	end
	st.Reloading = true
	st.ReloadToken += 1
	local myTok = st.ReloadToken
	player:SetAttribute("VS06_Reloading", true)
	if _fxRemote then
		_fxRemote:FireClient(player, { Action = "ReloadStart", Duration = def.ReloadSec, Sfx = def.ReloadSfx })
	end
	task.delay(def.ReloadSec, function()
		if _states[player] ~= st or st.ReloadToken ~= myTok then
			return
		end
		st.Reloading = false
		st.Ammo = def.MagSize
		player:SetAttribute("VS06_Reloading", false)
		player:SetAttribute("VS06_Ammo", st.Ammo)
		if _fxRemote then
			_fxRemote:FireClient(player, { Action = "ReloadDone" })
		end
	end)
end

function WeaponCombatService.SetHitHandler(cb: (Player, Instance, Vector3, number, number) -> boolean)
	_hitCallback = cb
end

local lastSlotAt: { [Player]: number } = {}

function WeaponCombatService.Init(_remotesFolder: Folder?)
	local slotRemote = Net.GetEvent(Net.Events.VS06_SetSlot)
	local fireRemote = Net.GetEvent(Net.Events.VS06_WeaponFire)
	local reloadRemote = Net.GetEvent(Net.Events.VS06_WeaponReload)
	_fxRemote = Net.GetEvent(Net.Events.VS06_WeaponFX)

	slotRemote.OnServerEvent:Connect(function(player: Player, slot: any)
		if slot ~= "Tool" and slot ~= "Weapon" and slot ~= "Rod" and slot ~= "Fish" and slot ~= "Empty" then
			return
		end
		local nowSlot = os.clock()
		if (nowSlot - (lastSlotAt[player] or 0)) < 0.12 then
			return
		end
		lastSlotAt[player] = nowSlot
		local st = ensureState(player)
		local prevSlot = (player:GetAttribute("VS06_ActiveSlot") :: string?) or st.Slot
		if slot == "Weapon" then
			local ph = workspace:GetAttribute("VS08_VoyagePhase")
			if ph == "PORT_PITSTOP" or ph == "DOCKED" or ph == "RESETTING" or workspace:GetAttribute("VS07_PONRActive") == true or workspace:GetAttribute("VS07_RoundEnding") == true then
				return
			end
			local char = player.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			if not (char and hum and hum.Health > 0 and char:GetAttribute("VS01_Ragdolled") ~= true) then
				return
			end
			if player:GetAttribute("VS02_IsHelmsman") == true
				or player:GetAttribute("VS07_InLifeboat") == true
				or tostring(player:GetAttribute("VS05_RepairLoop") or "") ~= "" then
				return
			end
		end
		if slot == "Rod" then
			if prevSlot == "Rod" then
				return
			end
			if not FishingService.CanEquipRod(player) then
				return
			end
		end
		st.Slot = slot
		player:SetAttribute("VS06_ActiveSlot", slot)
		if prevSlot == "Fish" and slot ~= "Fish" then
			FishingService.UnequipHeldFish(player)
		end
		if prevSlot == "Rod" and slot ~= "Rod" then
			FishingService.ForceCancel(player)
			FishingService.UnequipRodTool(player)
		elseif slot == "Rod" then
			FishingService.EquipRodTool(player)
		elseif slot == "Fish" then
			FishingService.ForceCancel(player)
			FishingService.UnequipRodTool(player)
		end
	end)

	reloadRemote.OnServerEvent:Connect(function(player: Player)
		local ph = workspace:GetAttribute("VS08_VoyagePhase")
		if ph == "PORT_PITSTOP" or ph == "DOCKED" or ph == "RESETTING" or workspace:GetAttribute("VS07_PONRActive") == true or workspace:GetAttribute("VS07_RoundEnding") == true then
			return
		end
		local char = player.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if not (char and hum and hum.Health > 0 and char:GetAttribute("VS01_Ragdolled") ~= true) then
			return
		end
		if player:GetAttribute("VS02_IsHelmsman") == true
			or player:GetAttribute("VS07_InLifeboat") == true
			or tostring(player:GetAttribute("VS05_RepairLoop") or "") ~= "" then
			return
		end
		local st = ensureState(player)
		local activeSlot = tostring(player:GetAttribute("VS06_ActiveSlot") or "")
		st.Slot = activeSlot
		if activeSlot ~= "Weapon" then
			return
		end
		startReload(player, st)
	end)

	fireRemote.OnServerEvent:Connect(function(player: Player, aimPos: unknown, targetInst: unknown)
		local ph = workspace:GetAttribute("VS08_VoyagePhase")
		if ph == "PORT_PITSTOP" or ph == "DOCKED" or ph == "RESETTING" or workspace:GetAttribute("VS07_PONRActive") == true or workspace:GetAttribute("VS07_RoundEnding") == true then
			return
		end
		if typeof(aimPos) ~= "Vector3" then
			return
		end
		-- Reject NaN / Inf payloads (SE-12)
		if
			aimPos.X ~= aimPos.X
			or aimPos.Y ~= aimPos.Y
			or aimPos.Z ~= aimPos.Z
			or math.abs(aimPos.X) > 1e6
			or math.abs(aimPos.Y) > 1e6
			or math.abs(aimPos.Z) > 1e6
		then
			return
		end
		local char = player.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not (char and hum and hrp and hum.Health > 0 and char:GetAttribute("VS01_Ragdolled") ~= true) then
			return
		end
		if player:GetAttribute("VS02_IsHelmsman") == true
			or player:GetAttribute("VS07_InLifeboat") == true
			or tostring(player:GetAttribute("VS05_RepairLoop") or "") ~= "" then
			return
		end

		local st = ensureState(player)
		local activeSlot = tostring(player:GetAttribute("VS06_ActiveSlot") or "")
		st.Slot = activeSlot
		if activeSlot ~= "Weapon" or st.Reloading then
			return
		end
		local def = WeaponRegistry.Get(st.WeaponId)
		local now = os.clock()
		if now - st.LastFireAt < def.FireCooldownSec * 0.85 then
			return
		end
		if st.Ammo <= 0 then
			startReload(player, st)
			return
		end

		st.LastFireAt = now
		st.Ammo -= 1
		player:SetAttribute("VS06_Ammo", st.Ammo)

		local origin = hrp.Position + Vector3.new(0, 1.4, 0)
		local rawDir = aimPos - origin
		local aimUnit = if rawDir.Magnitude > 0.1 then rawDir.Unit else hrp.CFrame.LookVector
		local maxRange = def.RangeStuds
		local endPos = origin + aimUnit * math.min(maxRange, if rawDir.Magnitude > 0.1 then rawDir.Magnitude else 30)

		local function isCombatTargetPart(inst: BasePart): boolean
			local monstersFolder = workspace:FindFirstChild("VS06_ActiveMonsters")
			if monstersFolder and inst:IsDescendantOf(monstersFolder) then
				return true
			end
			if type(inst:GetAttribute("VS08_SeaMineId")) == "string" or type(inst:GetAttribute("VS08_SupplyBarrelId")) == "string" then
				return true
			end
			local pm = inst:FindFirstAncestorOfClass("Model")
			if pm and (type(pm:GetAttribute("VS08_SeaMineId")) == "string" or type(pm:GetAttribute("VS08_SupplyBarrelId")) == "string") then
				return true
			end
			return false
		end

		local function raycastCombat(
			rayOrigin: Vector3,
			rayDir: Vector3,
			baseExclude: { Instance },
			stopAtTarget: BasePart?,
			stopAtModel: Model?
		): RaycastResult?
			local excludeList = table.clone(baseExclude)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			for _ = 1, 16 do
				params.FilterDescendantsInstances = excludeList
				local res = workspace:Raycast(rayOrigin, rayDir, params)
				if not res then
					return nil
				end
				local hitInst = res.Instance
				if not hitInst:IsA("BasePart") then
					return res
				end
				if
					hitInst == stopAtTarget
					or (stopAtModel ~= nil and hitInst:IsDescendantOf(stopAtModel))
					or isCombatTargetPart(hitInst)
				then
					return res
				end
				if not hitInst.CanCollide or hitInst.Transparency >= 0.95 then
					table.insert(excludeList, hitInst)
					continue
				end
				return res
			end
			return nil
		end

		local baseExclude: { Instance } = { char }

		local hitMonster = false
		if _hitCallback then
			local resolvedTarget: BasePart? = nil
			local resolvedPos = endPos

			-- 0. Direct Include-only raycast against Monsters, SeaMines & SupplyBarrels (never blocked by transparent colliders!)
			local combatInclude: { Instance } = {}
			local monstersFolder = workspace:FindFirstChild("VS06_ActiveMonsters")
			if monstersFolder then table.insert(combatInclude, monstersFolder) end
			local ocRef = workspace:FindFirstChild("OceanReference")
			local minesFolder = ocRef and ocRef:FindFirstChild("SeaMines")
			local barrelsFolder = ocRef and ocRef:FindFirstChild("SupplyBarrels")
			if minesFolder then table.insert(combatInclude, minesFolder) end
			if barrelsFolder then table.insert(combatInclude, barrelsFolder) end
			if #combatInclude > 0 then
				local incParams = RaycastParams.new()
				incParams.FilterType = Enum.RaycastFilterType.Include
				incParams.FilterDescendantsInstances = combatInclude
				local incRes = workspace:Raycast(origin, aimUnit * maxRange, incParams)
				if incRes and incRes.Instance:IsA("BasePart") then
					local losRes = raycastCombat(origin, incRes.Position - origin, baseExclude, nil, nil)
					if not losRes or losRes.Instance == incRes.Instance or isCombatTargetPart(losRes.Instance) or (losRes.Position - origin).Magnitude >= (incRes.Position - origin).Magnitude - 0.5 then
						resolvedTarget = incRes.Instance
						resolvedPos = incRes.Position
						endPos = incRes.Position
					end
				end
			end

			-- 1. Fallback Exclude raycast along aim vector
			if not resolvedTarget then
				local directRes = raycastCombat(origin, aimUnit * maxRange, baseExclude, nil, nil)
				if directRes then
					endPos = directRes.Position
					if directRes.Instance:IsA("BasePart") then
						resolvedTarget = directRes.Instance
						resolvedPos = directRes.Position
					end
				end
			end

			-- 2. Apply hit or soft aim-assist fallback for valid combat targets within cone
			if resolvedTarget then
				hitMonster = _hitCallback(player, resolvedTarget, resolvedPos, def.Damage, def.Knockback)
			end
			if not hitMonster and typeof(targetInst) == "Instance" and targetInst:IsA("BasePart") and targetInst.Parent then
				local toTarget = targetInst.Position - origin
				local distToTarget = toTarget.Magnitude
				local maxConeCos = math.cos(math.rad((def.AimAssistDeg or 8) + 8))
				if distToTarget > 0.1 and distToTarget <= (maxRange + 12) and aimUnit:Dot(toTarget.Unit) >= maxConeCos and isCombatTargetPart(targetInst) then
					local losRes = raycastCombat(origin, toTarget, baseExclude, nil, nil)
					local clearLos = (losRes == nil) or (losRes.Instance == targetInst) or isCombatTargetPart(losRes.Instance)
					if clearLos then
						hitMonster = _hitCallback(player, targetInst, targetInst.Position, def.Damage, def.Knockback)
						if hitMonster then
							endPos = targetInst.Position
						end
					end
				end
			end
		end

		if _fxRemote then
			local spotterPayload: { [string]: any }? = nil
			if st.WeaponId == "FlarePistol" then
				spotterPayload = {
					Origin = origin,
					ConeDeg = 360,
					Range = 220,
					Duration = 12,
					MaxHighlights = 6,
					RevealHotspots = true,
				}
			end
			_fxRemote:FireAllClients({
				Action = "Shot",
				Shooter = player,
				WeaponId = st.WeaponId,
				Origin = origin,
				EndPos = endPos,
				Color = def.TrailColor,
				Hit = hitMonster,
				FireSfx = def.FireSfx,
				HitSfx = def.HitSfx,
				Spotter = spotterPayload,
			})
		end

		if st.Ammo <= 0 then
			startReload(player, st)
		end
	end)

	PlayerLifecycle.OnPlayerAdded(function(p: Player)
		task.spawn(ensureState, p)
	end)
	PlayerLifecycle.OnPlayerRemoving(function(p: Player)
		_states[p] = nil
		lastSlotAt[p] = nil
	end)
end

function WeaponCombatService.Reset()
	for _, p in ipairs(Players:GetPlayers()) do
		local function applyReset(st: PlayerWeaponState)
			local def = WeaponRegistry.Get(st.WeaponId)
			st.Slot = "Tool"
			st.Ammo = def.MagSize
			st.Reloading = false
			st.ReloadToken += 1
			if p.Parent then
				p:SetAttribute("VS06_ActiveSlot", "Tool")
				p:SetAttribute("VS06_Ammo", st.Ammo)
				p:SetAttribute("VS06_Reloading", false)
			end
		end
		local existing = _states[p]
		if existing then
			applyReset(existing)
		else
			task.spawn(function()
				if p.Parent then
					applyReset(ensureState(p))
				end
			end)
		end
	end
end

return WeaponCombatService
