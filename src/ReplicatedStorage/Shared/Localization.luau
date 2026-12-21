--!strict
-- Localization: Lightweight EN / ID UI localization module for SAVE THE SHIP!
-- Auto-detects Roblox locale (Indonesian -> "id", otherwise "en") and syncs live via
-- LocalPlayer attribute "VS08_Lang" so Settings toggle updates all HUDs instantly.

local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")

export type LangCode = "en" | "id"

local Localization = {}

local STRINGS: { [string]: { en: string, id: string } } = {
	-- HUD / Voyage
	DOCKED_READY = { en = "DOCKED • READY TO CAST OFF", id = "BERSANDAR • SIAP BERLAYAR" },
	ANCHOR_DROPPED = { en = "ANCHOR DROPPED", id = "JANGKAR TURUN" },
	STORM_TIMER = { en = "STORM %02d:%02d", id = "BADAI %02d:%02d" },
	HARBOR_REACHED = { en = "HARBOR REACHED!", id = "PELABUHAN TERCAPAI!" },
	SMOOTH_BERTH = { en = "SMOOTH BERTH! (+200)", id = "SANDAR MULUS! (+200)" },
	CRASH_DOCKED = { en = "CRASH DOCKED! (+50)", id = "TABRAK DERMAGA! (+50)" },
	SALVAGE_SUMMARY = { en = "%s  •  Loot: %d (%d)", id = "%s  •  Jarahan: %d (%d)" },

	-- Ship Status Badges (clear plain-language labels for new players)
	WATER_OK = { en = "WATER %d%%", id = "AIR %d%%" },
	WATER_PUMP = { en = "WATER %d%% • START PUMP", id = "AIR %d%% • NYALAKAN POMPA" },
	WATER_CRIT = { en = "WATER %d%%! • BAIL / PUMP!", id = "AIR %d%%! • CIDUK / POMPA!" },
	LOOT_COUNT = { en = "LOOT %d", id = "JARAHAN %d" },
	FIRE_HAVE = { en = "%d FIRE! • SPRAY [LMB/F]", id = "%d API! • SEMPROT [LMB/F]" },
	FIRE_GRAB = { en = "%d FIRE! • GRAB EXTINGUISHER", id = "%d API! • AMBIL PEMADAM" },
	LEAK_HAVE = { en = "%d LEAK • PATCH BELOW", id = "%d BOCOR • TAMBAL DI BAWAH" },
	LEAK_GRAB = { en = "%d LEAK • GRAB HAMMER", id = "%d BOCOR • AMBIL PALU" },
	ENG_PWR_HAVE = { en = "ENG+PWR • FIX BELOW", id = "MESIN+LISTRIK • PERBAIKI" },
	ENG_PWR_GRAB = { en = "ENG+PWR • GRAB WRENCH", id = "MESIN+LISTRIK • AMBIL KUNCI" },
	PWR_HAVE = { en = "POWER OFF • FIX PANEL", id = "LISTRIK MATI • PERBAIKI PANEL" },
	PWR_GRAB = { en = "POWER OFF • GRAB WRENCH", id = "LISTRIK MATI • AMBIL KUNCI" },
	ENG_HAVE = { en = "ENGINE FAIL • FIX BOILER", id = "MESIN RUSAK • PERBAIKI BOILER" },
	ENG_GRAB = { en = "ENGINE FAIL • GRAB WRENCH", id = "MESIN RUSAK • AMBIL KUNCI" },

	-- Settings Modal
	SET_SHAKE_PCT = { en = "CAMERA SHAKE: %d%%", id = "GETAR KAMERA: %d%%" },
	SET_SHAKE_OFF = { en = "CAMERA SHAKE: OFF", id = "GETAR KAMERA: MATI" },
	SET_FLASH_ON = { en = "REDUCE FLASHING: ON", id = "KURANGI KILAT: AKTIF" },
	SET_FLASH_OFF = { en = "REDUCE FLASHING: OFF", id = "KURANGI KILAT: MATI" },
	SET_GFX_ON = { en = "LOW GRAPHICS: ON", id = "GRAFIS RENDAH: AKTIF" },
	SET_GFX_OFF = { en = "LOW GRAPHICS: OFF", id = "GRAFIS RENDAH: MATI" },
	SET_SFX_PCT = { en = "SFX VOLUME: %d%%", id = "VOLUME SFX: %d%%" },
	SET_SFX_MUTE = { en = "SFX VOLUME: MUTED", id = "VOLUME SFX: BISU" },
	SET_LANG = { en = "LANGUAGE: ENGLISH", id = "BAHASA: INDONESIA" },

	-- Forecasts
	["SQUALL WATCH"] = { en = "SQUALL WATCH", id = "WASPADA BADAI" },
	["CRAB MIGRATION"] = { en = "CRAB MIGRATION", id = "MIGRASI KEPITING" },
	["ABYSSAL HUNT"] = { en = "ABYSSAL HUNT", id = "BURUAN KRAKEN" },
}

local function detectInitialLang(): LangCode
	local lp = Players.LocalPlayer
	if lp then
		local attr = lp:GetAttribute("VS08_Lang")
		if attr == "en" or attr == "id" then
			return attr
		end
	end
	local locale = string.lower(LocalizationService.RobloxLocaleId or "")
	if string.sub(locale, 1, 2) == "id" then
		return "id"
	end
	return "en"
end

local _lang: LangCode = detectInitialLang()

function Localization.GetLang(): LangCode
	local lp = Players.LocalPlayer
	if lp then
		local attr = lp:GetAttribute("VS08_Lang")
		if attr == "en" or attr == "id" then
			_lang = attr
		end
	end
	return _lang
end

function Localization.SetLang(lang: LangCode)
	_lang = lang
	local lp = Players.LocalPlayer
	if lp then
		lp:SetAttribute("VS08_Lang", lang)
	end
end

function Localization.ToggleLang(): LangCode
	local nextLang: LangCode = if Localization.GetLang() == "en" then "id" else "en"
	Localization.SetLang(nextLang)
	return nextLang
end

function Localization.T(key: string, ...: any): string
	local entry = STRINGS[key]
	if not entry then
		return key
	end
	local lang = Localization.GetLang()
	local raw = entry[lang] or entry.en
	if select("#", ...) > 0 then
		local ok, formatted = pcall(string.format, raw, ...)
		if ok then
			return formatted
		end
	end
	return raw
end

function Localization.OnChanged(callback: (LangCode) -> ()): RBXScriptConnection?
	local lp = Players.LocalPlayer
	if not lp then
		return nil
	end
	return lp:GetAttributeChangedSignal("VS08_Lang"):Connect(function()
		callback(Localization.GetLang())
	end)
end

return Localization
