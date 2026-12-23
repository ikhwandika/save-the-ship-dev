--!strict
-- DataStoreProfileService (Server-Only, Step 9.5 Hardened):
--   * Store: STS_PlayerProfile_v1 via UpdateAsync + Session Locking.
--   * Concurrent LoadProfile coalescing (_loading) + 3x retry backoff on fresh lock.
--   * Cross-Place Safe: ReleaseSession(player) before TeleportAsync, ReacquireSession(player) on failure.
--   * Bounded Ring Buffers: ProcessedReceipts (max 100), ProcessedRoundTxIds (max 30).

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FeatureFlags = require(Shared:WaitForChild("FeatureFlags"))
local ShopCatalog = require(Shared:WaitForChild("ShopCatalog"))

export type PlayerProfile = {
	Coins: number,
	XP: number,
	Level: number,
	OwnedItems: { [string]: boolean },
	EquippedHat: string?,
	EquippedWeapon: string,
	EquippedHorn: string?,
	RedeemedCodes: { [string]: boolean },
	UnlockedModes: { [string]: boolean },
	FirstClearModes: { [string]: boolean },
	Stats: { Wins: number, Sinks: number },
	ProcessedReceipts: { string },
	ProcessedRoundTxIds: { string },
	SessionLock: { JobId: string, LockedAt: number }?,
}

local DataStoreProfileService = {}

local STORE_NAME = "STS_PlayerProfile_v1"
local LOCK_STALE_SEC = 300
local MAX_RECEIPTS = 100
local MAX_ROUND_TX = 30
local RETRY_DELAYS = { 0.5, 1.0, 1.5 }

local _initialized = false
local _store: DataStore? = nil
local _profiles: { [number]: PlayerProfile } = {}
local _loading: { [number]: boolean } = {}
local _dirty: { [number]: boolean } = {}
local _released: { [number]: boolean } = {}
local _loadSucceeded: { [number]: boolean } = {}

local function defaultProfile(): PlayerProfile
	return {
		Coins = 0,
		XP = 0,
		Level = 1,
		OwnedItems = { FlintlockPistol = true },
		EquippedHat = nil,
		EquippedWeapon = "FlintlockPistol",
		EquippedHorn = nil,
		RedeemedCodes = {},
		UnlockedModes = { Normal = true },
		FirstClearModes = {},
		Stats = { Wins = 0, Sinks = 0 },
		ProcessedReceipts = {},
		ProcessedRoundTxIds = {},
		SessionLock = nil,
	}
end

local function sanitizeProfile(raw: any): PlayerProfile
	local d = defaultProfile()
	if type(raw) ~= "table" then
		return d
	end
	d.Coins = if typeof(raw.Coins) == "number" then math.max(0, math.floor(raw.Coins)) else 0
	d.XP = if typeof(raw.XP) == "number" then math.max(0, math.floor(raw.XP)) else 0
	d.Level = if typeof(raw.Level) == "number" then math.max(1, math.floor(raw.Level)) else 1
	if type(raw.OwnedItems) == "table" then
		for k, v in pairs(raw.OwnedItems) do
			if type(k) == "string" and v == true then
				d.OwnedItems[k] = true
			end
		end
	end
	d.EquippedHat = if type(raw.EquippedHat) == "string" then raw.EquippedHat else nil
	d.EquippedWeapon = if type(raw.EquippedWeapon) == "string" then raw.EquippedWeapon else "FlintlockPistol"
	d.EquippedHorn = if type(raw.EquippedHorn) == "string" then raw.EquippedHorn else nil
	if type(raw.RedeemedCodes) == "table" then
		for k, v in pairs(raw.RedeemedCodes) do
			if type(k) == "string" and v == true then
				d.RedeemedCodes[k] = true
			end
		end
	end
	if type(raw.UnlockedModes) == "table" then
		for k, v in pairs(raw.UnlockedModes) do
			if type(k) == "string" and v == true then
				d.UnlockedModes[k] = true
			end
		end
	end
	if type(raw.FirstClearModes) == "table" then
		for k, v in pairs(raw.FirstClearModes) do
			if type(k) == "string" and v == true then
				d.FirstClearModes[k] = true
			end
		end
	end
	if type(raw.Stats) == "table" then
		d.Stats.Wins = if typeof(raw.Stats.Wins) == "number" then math.max(0, math.floor(raw.Stats.Wins)) else 0
		d.Stats.Sinks = if typeof(raw.Stats.Sinks) == "number" then math.max(0, math.floor(raw.Stats.Sinks)) else 0
	end
	if type(raw.ProcessedReceipts) == "table" then
		for _, id in ipairs(raw.ProcessedReceipts) do
			if type(id) == "string" and #d.ProcessedReceipts < MAX_RECEIPTS then
				table.insert(d.ProcessedReceipts, id)
			end
		end
	end
	if type(raw.ProcessedRoundTxIds) == "table" then
		for _, id in ipairs(raw.ProcessedRoundTxIds) do
			if type(id) == "string" and #d.ProcessedRoundTxIds < MAX_ROUND_TX then
				table.insert(d.ProcessedRoundTxIds, id)
			end
		end
	end
	return d
end

local function pushRing(list: { string }, value: string, maxLen: number): boolean
	for _, existing in ipairs(list) do
		if existing == value then
			return false
		end
	end
	table.insert(list, value)
	while #list > maxLen do
		table.remove(list, 1)
	end
	return true
end

local function syncAttributes(player: Player, prof: PlayerProfile)
	if not player.Parent then return end
	player:SetAttribute("STS_Coins", prof.Coins)
	player:SetAttribute("STS_XP", prof.XP)
	player:SetAttribute("STS_Level", prof.Level)
	player:SetAttribute("STS_EquippedWeapon", prof.EquippedWeapon)
	player:SetAttribute("STS_EquippedHat", prof.EquippedHat or "")
	player:SetAttribute("STS_EquippedHorn", prof.EquippedHorn or "")
	local okJson, json = pcall(function()
		return HttpService:JSONEncode(prof.OwnedItems)
	end)
	if okJson and type(json) == "string" then
		player:SetAttribute("STS_OwnedItems", json)
	end
end

local function canUseDataStore(): boolean
	return _store ~= nil and FeatureFlags.DataStoreEnabled == true
end

local function saveProfile(userId: number, releaseLock: boolean): boolean
	local prof = _profiles[userId]
	if not prof then
		return false
	end
	if not _loadSucceeded[userId] then
		return false
	end
	if not releaseLock then
		_released[userId] = nil
	end
	if not canUseDataStore() then
		_dirty[userId] = nil
		return true
	end
	local store = _store :: DataStore
	local key = "u_" .. tostring(userId)
	local lockStolen = false
	local ok, err = pcall(function()
		store:UpdateAsync(key, function(old)
			if type(old) == "table" and type(old.SessionLock) == "table" then
				local lock = old.SessionLock
				if lock.JobId ~= nil and lock.JobId ~= game.JobId and (os.time() - (tonumber(lock.LockedAt) or 0)) < LOCK_STALE_SEC then
					lockStolen = true
					return nil
				end
			end
			local merged = sanitizeProfile(old)
			merged.Coins = prof.Coins
			merged.XP = prof.XP
			merged.Level = prof.Level
			merged.OwnedItems = table.clone(prof.OwnedItems)
			merged.EquippedHat = prof.EquippedHat
			merged.EquippedWeapon = prof.EquippedWeapon
			merged.EquippedHorn = prof.EquippedHorn
			merged.RedeemedCodes = table.clone(prof.RedeemedCodes)
			merged.UnlockedModes = table.clone(prof.UnlockedModes)
			merged.FirstClearModes = table.clone(prof.FirstClearModes)
			merged.Stats = { Wins = prof.Stats.Wins, Sinks = prof.Stats.Sinks }
			merged.ProcessedReceipts = table.clone(prof.ProcessedReceipts)
			merged.ProcessedRoundTxIds = table.clone(prof.ProcessedRoundTxIds)
			if releaseLock then
				merged.SessionLock = nil
			else
				merged.SessionLock = { JobId = game.JobId, LockedAt = os.time() }
			end
			return merged
		end)
	end)
	if not ok or lockStolen then
		warn(string.format("[DataStoreProfileService] Save aborted/failed for %d (stolen=%s): %s", userId, tostring(lockStolen), tostring(err)))
		return false
	else
		_dirty[userId] = nil
		return true
	end
end

function DataStoreProfileService.LoadProfile(player: Player): PlayerProfile
	local uid = player.UserId
	_released[uid] = nil
	if _profiles[uid] then
		syncAttributes(player, _profiles[uid])
		return _profiles[uid]
	end

	-- Coalesce concurrent LoadProfile calls for the same player
	if _loading[uid] then
		local waitStart = os.clock()
		while _loading[uid] and (os.clock() - waitStart) < 8.0 do
			task.wait(0.05)
		end
		if _profiles[uid] then
			syncAttributes(player, _profiles[uid])
			return _profiles[uid]
		end
	end

	_loading[uid] = true
	_loadSucceeded[uid] = false
	local loaded = defaultProfile()
	if canUseDataStore() then
		local store = _store :: DataStore
		local key = "u_" .. tostring(uid)
		local myJob = game.JobId

		for attempt = 1, #RETRY_DELAYS + 1 do
			if not player.Parent then
				break
			end
			local lockConflict = false
			local ok, res = pcall(function()
				return store:UpdateAsync(key, function(old)
					local p = sanitizeProfile(old)
					local now = os.time()
					if type(old) == "table" and type(old.SessionLock) == "table" then
						local lock = old.SessionLock
						if lock.JobId ~= myJob and (now - (tonumber(lock.LockedAt) or 0)) < LOCK_STALE_SEC then
							if attempt <= #RETRY_DELAYS then
								lockConflict = true
								return nil -- abort write so we can retry with backoff
							end
						end
					end
					p.SessionLock = { JobId = myJob, LockedAt = now }
					return p
				end)
			end)
			if lockConflict and attempt <= #RETRY_DELAYS then
				task.wait(RETRY_DELAYS[attempt])
				continue
			end
			if ok and type(res) == "table" then
				loaded = sanitizeProfile(res)
				_loadSucceeded[uid] = true
			elseif not ok then
				warn(string.format("[DataStoreProfileService] Load failed for %d (using memory fallback): %s", uid, tostring(res)))
			end
			break
		end
	else
		_loadSucceeded[uid] = true
	end

	if not player.Parent then
		if _loadSucceeded[uid] then
			_profiles[uid] = loaded
			saveProfile(uid, true)
			_profiles[uid] = nil
		end
		_loadSucceeded[uid] = nil
		_loading[uid] = nil
		return loaded
	end

	_profiles[uid] = loaded
	_loading[uid] = nil
	syncAttributes(player, loaded)
	return loaded
end

function DataStoreProfileService.GetProfile(player: Player): PlayerProfile
	return _profiles[player.UserId] or DataStoreProfileService.LoadProfile(player)
end

-- CRITICAL: Call BEFORE TeleportAsync so destination server acquires lock cleanly.
function DataStoreProfileService.ReleaseSession(player: Player)
	local uid = player.UserId
	if _released[uid] then return end
	_released[uid] = true
	saveProfile(uid, true)
end

-- Call when TeleportAsync FAILS so the player keeps an active session lock on this server.
function DataStoreProfileService.ReacquireSession(player: Player)
	local uid = player.UserId
	_released[uid] = nil
	saveProfile(uid, false)
end

function DataStoreProfileService.AwardRound(player: Player, roundTxId: string, coins: number, xp: number, isWin: boolean, modeName: string?): boolean
	local prof = DataStoreProfileService.GetProfile(player)
	if not pushRing(prof.ProcessedRoundTxIds, roundTxId, MAX_ROUND_TX) then
		return false
	end
	prof.Coins += math.max(0, math.floor(coins))
	prof.XP += math.max(0, math.floor(xp))
	prof.Level = math.max(1, 1 + math.floor(prof.XP / 250))
	if isWin then
		prof.Stats.Wins += 1
		local m = modeName or "Normal"
		if not prof.FirstClearModes[m] then
			prof.FirstClearModes[m] = true
		end
		if m == "Normal" then
			prof.UnlockedModes.Hard = true
		elseif m == "Hard" then
			prof.UnlockedModes["Sailor's Nightmare"] = true
		end
	else
		prof.Stats.Sinks += 1
	end
	_dirty[player.UserId] = true
	syncAttributes(player, prof)
	saveProfile(player.UserId, false)
	return true
end

function DataStoreProfileService.HasProcessedReceipt(player: Player, receiptId: string): boolean
	local prof = DataStoreProfileService.GetProfile(player)
	for _, existing in ipairs(prof.ProcessedReceipts) do
		if existing == receiptId then
			return true
		end
	end
	return false
end

function DataStoreProfileService.GrantCoins(player: Player, amount: number): number
	local prof = DataStoreProfileService.GetProfile(player)
	local add = math.max(0, math.floor(amount))
	prof.Coins += add
	_dirty[player.UserId] = true
	syncAttributes(player, prof)
	saveProfile(player.UserId, false)
	return prof.Coins
end

function DataStoreProfileService.IsSessionReleased(player: Player): boolean
	return _released[player.UserId] == true
end

function DataStoreProfileService.ProcessReceiptAtomic(player: Player, receiptId: string, coinGrant: number?): (boolean, boolean)
	local prof = DataStoreProfileService.GetProfile(player)
	local uid = player.UserId
	if not _loadSucceeded[uid] then
		return false, false
	end
	if table.find(prof.ProcessedReceipts, receiptId) ~= nil then
		return true, true
	end
	local addCoins = math.max(0, math.floor(tonumber(coinGrant) or 0))
	local prevCoins = prof.Coins
	local prevReceipts = table.clone(prof.ProcessedReceipts)
	pushRing(prof.ProcessedReceipts, receiptId, MAX_RECEIPTS)
	prof.Coins += addCoins
	_dirty[uid] = true
	local ok = saveProfile(uid, false)
	if not ok then
		prof.Coins = prevCoins
		prof.ProcessedReceipts = prevReceipts
		return false, false
	end
	syncAttributes(player, prof)
	return true, false
end

function DataStoreProfileService.RecordReceipt(player: Player, receiptId: string): boolean
	local ok = DataStoreProfileService.ProcessReceiptAtomic(player, receiptId, 0)
	return ok
end

function DataStoreProfileService.RedeemCode(player: Player, code: string, rewardCoins: number, rewardItemId: string?): (boolean, string)
	if _released[player.UserId] then
		return false, "TELEPORTING"
	end
	local prof = DataStoreProfileService.GetProfile(player)
	if prof.RedeemedCodes[code] then
		return false, "ALREADY_REDEEMED"
	end
	prof.RedeemedCodes[code] = true
	if rewardCoins > 0 then
		prof.Coins += rewardCoins
	end
	if type(rewardItemId) == "string" and rewardItemId ~= "" then
		prof.OwnedItems[rewardItemId] = true
	end
	_dirty[player.UserId] = true
	syncAttributes(player, prof)
	saveProfile(player.UserId, false)
	return true, "REDEEMED"
end

function DataStoreProfileService.BuyOrEquipItem(player: Player, itemId: string): (boolean, string)
	if _released[player.UserId] then
		return false, "TELEPORTING"
	end
	local item = ShopCatalog.Get(itemId)
	if not item then
		return false, "INVALID_ITEM"
	end
	local prof = DataStoreProfileService.GetProfile(player)
	local action = "EQUIPPED"
	if not prof.OwnedItems[itemId] then
		if prof.Coins < item.Price then
			return false, "NOT_ENOUGH_COINS"
		end
		prof.Coins -= item.Price
		prof.OwnedItems[itemId] = true
		action = "BOUGHT"
	end

	if item.Category == "Hat" then
		prof.EquippedHat = itemId
	elseif item.Category == "Weapon" then
		prof.EquippedWeapon = itemId
	elseif item.Category == "Horn" then
		prof.EquippedHorn = itemId
	end

	_dirty[player.UserId] = true
	syncAttributes(player, prof)
	saveProfile(player.UserId, false)
	return true, action
end

function DataStoreProfileService.Init()
	if not RunService:IsServer() or _initialized then
		return
	end
	_initialized = true

	if FeatureFlags.DataStoreEnabled then
		local ok, ds = pcall(function()
			return DataStoreService:GetDataStore(STORE_NAME)
		end)
		if ok and ds then
			_store = ds
		else
			warn("[DataStoreProfileService] DataStoreService unavailable; using in-memory profile fallback.")
		end
	end

	Players.PlayerAdded:Connect(function(p: Player)
		task.spawn(DataStoreProfileService.LoadProfile, p)
	end)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(DataStoreProfileService.LoadProfile, p)
	end

	Players.PlayerRemoving:Connect(function(p: Player)
		local uid = p.UserId
		DataStoreProfileService.ReleaseSession(p)
		_profiles[uid] = nil
		_dirty[uid] = nil
		_released[uid] = nil
		_loadSucceeded[uid] = nil
	end)

	game:BindToClose(function()
		for uid in pairs(_profiles) do
			if not _released[uid] then
				_released[uid] = true
				saveProfile(uid, true)
			end
		end
	end)
end

return DataStoreProfileService
