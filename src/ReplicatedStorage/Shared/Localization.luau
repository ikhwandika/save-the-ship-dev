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

	-- Tools & Weapons
	NO_TOOL = { en = "NO TOOL", id = "KOSONG" },
	TOOL_HAMMER = { en = "HAMMER", id = "PALU" },
	TOOL_WRENCH = { en = "WRENCH", id = "KUNCI INGGRIS" },
	TOOL_EXTINGUISHER = { en = "EXTINGUISHER", id = "PEMADAM" },
	TOOL_BUCKET = { en = "BUCKET", id = "EMBER" },
	BADGE_EQUIPPED = { en = "EQUIPPED", id = "DIPAKAI" },
	BADGE_NEEDED = { en = "NEEDED!", id = "BUTUH!" },
	BADGE_PATCH = { en = "PATCH", id = "TAMBAL" },
	BADGE_ENGINE = { en = "ENGINE", id = "MESIN" },
	BADGE_FIRE = { en = "FIRE", id = "API" },
	BADGE_BAIL = { en = "BAIL", id = "CIDUK" },
	BTN_SPRAY = { en = "SPRAY [F]", id = "SEMPROT [F]" },
	BTN_STOP = { en = "STOP", id = "BERHENTI" },
	BTN_BAIL = { en = "BAIL [F]", id = "CIDUK [F]" },
	BTN_LOW_WATER = { en = "WATER <10%", id = "AIR <10%" },
	MOB_TAP_SPRAY = { en = "TAP\nSPRAY", id = "TAP\nSEMPROT" },
	MOB_STOP_SPRAY = { en = "STOP\nSPRAY", id = "STOP\nSEMPROT" },
	MOB_TAP_BAIL = { en = "TAP\nBAIL", id = "TAP\nCIDUK" },
	MOB_NO_WATER = { en = "NO\nWATER", id = "AIR\nKURANG" },
	WEAPON_FLINTLOCKPISTOL = { en = "FLINTLOCK", id = "PISTOL" },
	RELOADING = { en = "RELOADING...", id = "ISI ULANG..." },
	BTN_FIRE = { en = "FIRE!", id = "TEMBAK!" },
	BTN_RELOAD = { en = "RELOAD", id = "ISI ULANG" },

	-- Objectives (SignpostingClient)
	OBJ_IN_LIFEBOAT = { en = "SECURED IN LIFEBOAT! HOLD ON FOR LAUNCH!", id = "AMAN DI SEKOCI! BERSIAP MELUNCUR!" },
	OBJ_ABANDON = { en = "ABANDON SHIP! BOARD THE STERN LIFEBOAT!", id = "TINGGALKAN KAPAL! NAIK SEKOCI DI BURITAN!" },
	OBJ_PUSH_THROTTLE = { en = "PUSH THROTTLE UP [W] TO CAST OFF!", id = "DORONG TUAS GAS [W] UNTUK BERLAYAR!" },
	OBJ_BOARD_BRIDGE = { en = "BOARD THE BRIDGE [E] & PUSH THROTTLE TO CAST OFF!", id = "NAIK ANJUNGAN [E] & DORONG GAS UNTUK BERLAYAR!" },
	OBJ_CRABS_PWR = { en = "CRABS CUT POWER! EQUIP FLINTLOCK [2] & CLEAR FIRST!", id = "KEPITING PUTUS LISTRIK! PAKAI PISTOL [2] DULU!" },
	OBJ_CRABS = { en = "CRABS ON DECK! EQUIP FLINTLOCK [2] & CLEAR THEM!", id = "KEPITING DI DEK! BASMI DENGAN PISTOL [2]!" },
	OBJ_FIRE_GRAB = { en = "FIRE BELOW! GRAB EXTINGUISHER AT TOOL RACK!", id = "KEBAKARAN! AMBIL PEMADAM DI RAK ALAT!" },
	OBJ_FIRE_DO = { en = "EXTINGUISH THE FIRE!", id = "PADAMKAN API SEKARANG!" },
	OBJ_ELEC_WATER_GRAB = { en = "WATER ELECTRIFIED! GRAB WRENCH AT TOOL RACK!", id = "AIR BERLISTRIK! AMBIL KUNCI DI RAK ALAT!" },
	OBJ_ELEC_WATER_DO = { en = "WATER ELECTRIFIED! RESTORE BREAKER PANEL!", id = "AIR BERLISTRIK! PERBAIKI PANEL LISTRIK!" },
	OBJ_BOILER_HELM = { en = "BOILER OVERHEATING! EASE THROTTLE OR VENT BELOW!", id = "BOILER TERLALU PANAS! TURUNKAN GAS ATAU BUKA KATUP!" },
	OBJ_BOILER_VENT = { en = "BOILER CRITICAL! PRESS [F] VENT STEAM AT ENGINE!", id = "BOILER KRITIS! TEKAN [F] BUANG UAP DI MESIN!" },
	OBJ_LEAK_HELM = { en = "LEAK BELOW DECK! PRESS [F] DROP ANCHOR & PATCH!", id = "KEBOCORAN DI BAWAH! TEKAN [F] JANGKAR & TAMBAL!" },
	OBJ_LEAK_GRAB = { en = "HULL LEAK! GRAB HAMMER AT TOOL RACK!", id = "LAMBUNG BOCOR! AMBIL PALU DI RAK ALAT!" },
	OBJ_LEAK_DO = { en = "GO BELOW DECK & PATCH THE HULL LEAK!", id = "TURUN KE DEK BAWAH & TAMBAL KEBOCORAN!" },
	OBJ_ENG_GRAB = { en = "ENGINE FAILED! GRAB WRENCH AT TOOL RACK!", id = "MESIN RUSAK! AMBIL KUNCI DI RAK ALAT!" },
	OBJ_ENG_DO = { en = "REPAIR ENGINE BOILER BELOW DECK!", id = "PERBAIKI BOILER MESIN DI DEK BAWAH!" },
	OBJ_PWR_GRAB = { en = "POWER OFF! GRAB WRENCH AT TOOL RACK!", id = "LISTRIK MATI! AMBIL KUNCI DI RAK ALAT!" },
	OBJ_PWR_DO = { en = "RESTORE ELECTRICAL BREAKER PANEL!", id = "PERBAIKI PANEL PEMUTUS LISTRIK!" },
	OBJ_KRAKEN = { en = "THE KRAKEN ATTACKS! SHOOT IT WITH FLINTLOCK [2]!", id = "KRAKEN MENYERANG! TEMBAK DENGAN PISTOL [2]!" },
	OBJ_PUMP_BUCKET = { en = "BAIL WATER [F] OR START BILGE PUMP BELOW!", id = "CIDUK AIR [F] ATAU NYALAKAN POMPA BILGE!" },
	OBJ_PUMP_ONLY = { en = "START THE BILGE PUMP BELOW DECK!", id = "NYALAKAN POMPA BILGE DI DEK BAWAH!" },
	OBJ_BAIL_ONLY = { en = "PRESS [F] TO BAIL FLOOD WATER WITH BUCKET!", id = "TEKAN [F] UNTUK MENCIDUK AIR DENGAN EMBER!" },
	OBJ_HARBOR_AHEAD = { en = "HARBOR AHEAD! SLOW DOWN [S] FOR SMOOTH BERTH (+200)!", id = "PELABUHAN DI DEPAN! PELANKAN [S] UNTUK SANDAR MULUS (+200)!" },
	OBJ_STEER_BAY = { en = "STEER THROUGH BAY EXIT • GRAB GOLDEN SALVAGE!", id = "KEMUDIKAN KELUAR TELUK • AMBIL PETI EMAS!" },

	-- Cutscenes & Newspaper
	CUT_PONR_T = { en = "ABANDON SHIP!", id = "TINGGALKAN KAPAL!" },
	CUT_PONR_S = { en = "HULL FLOODED 100% • REACH THE STERN LIFEBOAT!", id = "KAPAL BANJIR 100% • MENUJU SEKOCI DI BURITAN!" },
	CUT_LIFEBOAT_T = { en = "ESCAPE FROM S.S. MAYDAY", id = "SELAMAT DARI S.S. MAYDAY" },
	CUT_LIFEBOAT_S = { en = "LIFEBOAT LAUNCHED • CREW ROWING TO SAFETY", id = "SEKOCI MELUNCUR • KRU MENDAYUNG MENJAUH" },
	CUT_WIN_T = { en = "SAFE HARBOR REACHED!", id = "SAMPAI DI PELABUHAN!" },
	CUT_WIN_S = { en = "S.S. MAYDAY RETURNS IN TRIUMPH", id = "S.S. MAYDAY BERHASIL SANDAR DENGAN SELAMAT" },
	CUT_LOST_T = { en = "LOST TO THE ABYSS", id = "KAPAL TENGGELAM" },
	CUT_LOST_S = { en = "S.S. MAYDAY SINKS BENEATH THE WAVES", id = "S.S. MAYDAY KARAM DITELAN OMBAK" },
	NEWS_EDITION = { en = "EDITION #%d  •  5¢", id = "EDISI #%d  •  5¢" },
	NEWS_AWARDS_HDR = { en = "CREW HONORS & SLAPSTICK AWARDS", id = "PENGHARGAAN KRU & MOMEN KOCAK" },
	AWARD_KRAKEN = { en = "KRAKEN SLAYER", id = "PEMBASMI KRAKEN" },
	AWARD_PLUMBER = { en = "MASTER PLUMBER", id = "AHLI TAMBAL" },
	AWARD_RAGDOLL = { en = "HUMAN RAGDOLL", id = "RAJA TERPELESET" },
	AWARD_PIRATE = { en = "GREEDY PIRATE", id = "PEMBURU HARTA" },
	NEWS_STATS = { en = "CREW SAVED: %d / %d\nSALVAGE: +%d\nBOSS BOUNTY: +%d\nCHEST BONUS: +%d\nTOTAL SCORE: %d", id = "KRU SELAMAT: %d / %d\nJARAHAN: +%d\nHADIAH BOS: +%d\nBONUS PETI: +%d\nTOTAL SKOR: %d" },
	NEWS_SAIL_AGAIN = { en = "SAIL AGAIN!", id = "BERLAYAR LAGI!" },
	NEWS_SAIL_COOP = { en = "SAIL AGAIN! (0/N READY)", id = "BERLAYAR LAGI! (0/N SIAP)" },
	NEWS_READY = { en = "READY TO SAIL!", id = "SIAP BERLAYAR!" },
	NEWS_TO_LOBBY = { en = "HEADING TO DOCK...", id = "KEMBALI KE DERMAGA..." },
	NEWS_RETURN_LOBBY = { en = "RETURN TO LOBBY", id = "KEMBALI KE LOBI" },
	NEWS_SKIP = { en = "SKIP [SPACE] ▶", id = "LEWATI [SPASI] ▶" },
	NEWS_SHOUT = { en = "SHOUT [Q]", id = "TERIAK [Q]" },
	NEWS_READY_UPD = { en = "READY %d/%d  (AUTO %ds)", id = "SIAP %d/%d  (OTOMATIS %dd)" },

	-- Settings & Tool Rack & MiniGame
	HDR_SETTINGS = { en = "SETTINGS", id = "PENGATURAN" },
	BTN_OPTS = { en = "OPTS", id = "OPSI" },
	HDR_TOOL_RACK = { en = "TOOL RACK", id = "RAK ALAT" },
	MG_REPAIR_PCT = { en = "REPAIR  %d%%", id = "PERBAIKI  %d%%" },
	MG_HINT_SPACE = { en = "PRESS [SPACE] / JUMP", id = "TEKAN [SPASI] / LOMPAT" },
	MG_NEED_TOOL = { en = "Need %s! Grab at Tool Rack (Lower Bow)", id = "Butuh %s! Ambil di Rak Alat (Haluan Bawah)" },

	-- Helm Cockpit
	HELM_HORN = { en = "HORN [H]", id = "KLAKSON [H]" },
	HELM_ANCHOR = { en = "ANCHOR [F]", id = "JANGKAR [F]" },
	HELM_HINT_WHEEL = { en = "DRAG WHEEL • [A/D]", id = "PUTAR KEMUDI • [A/D]" },
	HELM_HINT_LEVER = { en = "DRAG LEVER • [W/S]", id = "GESER GAS • [W/S]" },
	HELM_HEAT = { en = "HEAT", id = "PANAS" },
	HELM_CAM_CHASE = { en = "CHASE [C]", id = "KEJAR [C]" },
	HELM_CAM_BOW = { en = "BOW [C]", id = "HALUAN [C]" },
	HELM_CAM_BRIDGE = { en = "BRIDGE [C]", id = "ANJUNGAN [C]" },
	THR_OVERDRIVE = { en = "OVERDRIVE!", id = "GAS POL!" },
	THR_CRUISE = { en = "CRUISE", id = "JELAJAH" },
	THR_SLOW = { en = "SLOW", id = "PELAN" },
	THR_STOP = { en = "STOP", id = "BERHENTI" },
	THR_REV = { en = "REVERSE", id = "MUNDUR" },
	RUD_CENTER = { en = "CENTER", id = "LURUS" },
	RUD_PORT = { en = "◀ PORT %d%%", id = "◀ KIRI %d%%" },
	RUD_STBD = { en = "STBD %d%% ▶", id = "KANAN %d%% ▶" },
	DIAG_FLOOD = { en = "FLOODING CRITICAL (%d%%)! PRESS [F] DROP ANCHOR & PATCH!", id = "BANJIR PARAH (%d%%)! TEKAN [F] JANGKAR & TAMBAL!" },
	DIAG_ENG = { en = "ENGINE BROKEN! SPEED -85% - REPAIR BOILER!", id = "MESIN RUSAK! KECEPATAN TURUN - PERBAIKI BOILER!" },
	DIAG_KRAKEN = { en = "KRAKEN GRIPPING HULL! SPEED REDUCED - SHOOT IT!", id = "KRAKEN MENAHAN KAPAL! TEMBAK SEKARANG!" },
	DIAG_REEF_L = { en = "REEF AHEAD (LEFT)! STEER RIGHT [D]", id = "KARANG DI KIRI! BELOK KANAN [D]" },
	DIAG_REEF_R = { en = "REEF AHEAD (RIGHT)! STEER LEFT [A]", id = "KARANG DI KANAN! BELOK KIRI [A]" },
	DIAG_HEAT = { en = "BOILER OVERHEATING (%d%%)! PULL LEVER DOWN [S]!", id = "BOILER TERLALU PANAS (%d%%)! TURUNKAN GAS [S]!" },
	DIAG_LEAK = { en = "HULL LEAK BELOW (%d%% WATER)! PRESS [F] DROP ANCHOR!", id = "BOCOR DI BAWAH (%d%% AIR)! TEKAN [F] JANGKAR!" },
	DIAG_STOP = { en = "THROTTLE AT STOP - DRAG LEVER UP [W] TO SAIL!", id = "GAS BERHENTI - DORONG TUAS [W] UNTUK BERLAYAR!" },

	-- Disaster HUD
	DIS_BRACE = { en = "HOLD BRACE [E]", id = "TAHAN PEGANGAN [E]" },
	DIS_WAVE_PILL = { en = "ROGUE WAVE! HOLD BRACE [E] • %.1fs", id = "OMBAK BESAR! TAHAN [E] • %.1fd" },
	DIS_WAVE_HIT = { en = "ROGUE WAVE IMPACT!", id = "OMBAK MENGHANTAM KAPAL!" },
	DIS_LIGHTNING = { en = "LIGHTNING SQUALL! DODGE THE RINGS!", id = "BADAI PETIR! HINDARI LINGKARAN!" },
	DIS_OVERBOARD = { en = "MAN OVERBOARD! PULLING ABOARD...", id = "TERJATUH KE LAUT! DITARIK NAIK..." },
}

local PHRASE_ID: { [string]: string } = {
	-- Route Zones
	["PORT"] = "PELABUHAN",
	["BAY"] = "TELUK",
	["S-CURVE"] = "SELAT KARANG",
	["SAFE"] = "JALUR AMAN",
	["RISKY"] = "JALUR BERISIKO",
	["HARBOR"] = "DERMAGA",
	["HARBOR APPROACH"] = "MENUJU DERMAGA",

	-- ProximityPrompts
	["Open Tool Rack"] = "Buka Rak Alat",
	["Take the Helm"] = "Pegang Kemudi",
	["Leave the Helm"] = "Lepas Kemudi",
	["Repair Engine"] = "Perbaiki Mesin",
	["Vent Steam (-35% Heat)"] = "Buang Uap (-35% Panas)",
	["Repair Electrical"] = "Perbaiki Listrik",
	["Extinguish Fire"] = "Padamkan Api",
	["Patch Hull"] = "Tambal Lambung",
	["Operate Bilge Pump"] = "Nyalakan Pompa",
	["Board Lifeboat"] = "Naik Sekoci",
	["Grab Golden Chest"] = "Ambil Peti Emas",
	["Hold [E] Repair"] = "Tahan [E] Perbaiki",
	["Hold [E] Pump"] = "Tahan [E] Pompa",
	["Hold [E] Patch"] = "Tahan [E] Tambal",
	["Hold [E] Board"] = "Tahan [E] Naik",

	-- MiniGame Tips & Popups
	["HIT [SPACE] IN RING"] = "TEKAN [SPASI] DI LINGKARAN",
	["HOLD [SPACE] IN GREEN"] = "TAHAN [SPASI] DI AREA HIJAU",
	["HIT [SPACE] IN GREEN"] = "TEKAN [SPASI] DI AREA HIJAU",
	["TAP [SPACE] IN GREEN"] = "TEKAN [SPASI] DI AREA HIJAU",
	["TAP SLAM IN RING"] = "KETUK SAAT DI LINGKARAN",
	["HOLD BUTTON IN GREEN"] = "TAHAN TOMBOL DI AREA HIJAU",
	["TAP FLIP IN GREEN"] = "KETUK SAAT DI AREA HIJAU",
	["TAP CRANK IN GREEN"] = "KETUK PUTAR DI AREA HIJAU",
	["HOLD BUTTON!"] = "TAHAN TOMBOL!",
	["PERFECT!"] = "SEMPURNA!",
	["GOOD!"] = "BAGUS!",
	["MISS!"] = "MELESET!",
	["JAMMED!"] = "MACET!",
	["FIXED!"] = "BERES!",

	-- Server Banners & Newspaper Summaries
	["FORECAST: SQUALL WATCH — EXPECT HEAVY LIGHTNING & WAVES!"] = "PRAKIRAAN: WASPADA BADAI, PETIR & OMBAK BESAR!",
	["FORECAST: CRAB MIGRATION — KEEP FLINTLOCK [2] READY!"] = "PRAKIRAAN: MIGRASI KEPITING, SIAPKAN PISTOL [2]!",
	["FORECAST: ABYSSAL HUNT — THE KRAKEN PROWLS EARLY!"] = "PRAKIRAAN: BURUAN KRAKEN, KRAKEN MUNCUL LEBIH AWAL!",
	["SUPERSTORM CLOSING IN — 3:00 LEFT TO REACH HARBOR!"] = "BADAI BESAR MENDEKAT, SISA 3:00 KE PELABUHAN!",
	["SUPERSTORM CLOSING IN — 1:00 LEFT! PUSH OVERDRIVE!"] = "BADAI BESAR MENDEKAT, SISA 1:00! GAS POL!",
	["SUPERSTORM IMMINENT — 0:30 LEFT TO HARBOR!"] = "BADAI BESAR SEGERA TIBA, SISA 0:30!",
	["SUPERSTORM HIT! REACH HARBOR BEFORE THE HULL BREAKS!"] = "BADAI BESAR TIBA! KE PELABUHAN SEBELUM KAPAL KARAM!",
	["HULL STRAIN! A PLANK SPRUNG A LEAK!"] = "LAMBUNG RETAK! ADA KEBOCORAN!",
	["ENGINE OVERWORKED! WRENCH NEEDED IN ENGINE ROOM!"] = "MESIN KELELAHAN! BUTUH KUNCI INGGRIS DI MESIN!",
	["ELECTRICAL SPARK IGNITED A FIRE!"] = "PERCIKAN LISTRIK MEMICU KEBAKARAN!",
	["ABYSSAL KRAKEN SLAIN! +250 BOUNTY!"] = "KRAKEN BERHASIL DIKALAHKAN! +250 HADIAH!",
	["TENTACLE SLAM INTERRUPTED! NICE SHOT!"] = "SERANGAN TENTAKEL DIGAGALKAN! TEMBAKAN JITU!",
	["PHASE 2: ABYSSAL ENRAGE! INK & CRABS!"] = "FASE 2: KRAKEN MENGAMUK! TINTA & KEPITING!",
	["CRAB CHEWING POWER PANEL (5s)!"] = "KEPITING MENGGIGIT PANEL LISTRIK (5d)!",
	["CRAB CUT POWER! KILL CRAB -> FIX PANEL!"] = "KEPITING MEMUTUS LISTRIK! BASMI LALU PERBAIKI!",
	["ANCHOR DROPPED! SHIP STOPPED — FIX CRISIS & RAISE THROTTLE!"] = "JANGKAR TURUN! KAPAL BERHENTI, BERESKAN MASALAH!",
	["S.S. MAYDAY TRIUMPHS! SAFE IN HARBOR!"] = "S.S. MAYDAY SELAMAT SAMPAI PELABUHAN!",
	["Crew battles sea monsters and limps into harbor with treasure intact!"] = "Kru bertarung melawan monster laut dan berhasil sandar dengan harta!",
	["PERFECT VOYAGE!"] = "PELAYARAN SEMPURNA!",
	["LOW DAMAGE!"] = "KERUSAKAN MINIM!",
	["SURVIVED!"] = "BERHASIL SELAMAT!",
	["LOST CONTACT"] = "HILANG KONTAK",
	["No record yet"] = "Belum ada catatan",
}

function Localization.TranslateText(raw: string): string
	if Localization.GetLang() ~= "id" or raw == "" then
		return raw
	end
	local direct = PHRASE_ID[raw]
	if direct then
		return direct
	end
	-- Pattern translations for dynamic server/UI strings
	local num1 = string.match(raw, "^SMOOTH BERTH! %+(%d+) GOLD!$")
	if num1 then
		return string.format("SANDAR MULUS! +%s EMAS!", num1)
	end
	local num2 = string.match(raw, "^CRASH DOCKED! %+(%d+) GOLD %(STILL WIN!%)$")
	if num2 then
		return string.format("TABRAK DERMAGA! +%s EMAS (TETAP MENANG!)", num2)
	end
	if string.find(raw, "MAN OVERBOARD", 1, true) then
		return "TERJATUH KE LAUT! SEDANG DITARIK NAIK..."
	end
	return raw
end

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
