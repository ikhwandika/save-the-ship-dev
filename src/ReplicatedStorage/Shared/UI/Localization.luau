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
	DOCKED_READY = { en = "DOCKED • READY TO CAST OFF", id = "DI DERMAGA • SIAP BERLAYAR" },
	ANCHOR_DROPPED = { en = "ANCHOR DROPPED", id = "JANGKAR TURUN" },
	HARBOR_REACHED = { en = "HARBOR REACHED!", id = "SAMPAI PELABUHAN!" },
	SMOOTH_BERTH = { en = "SMOOTH BERTH! (+200)", id = "SANDAR RAPI! (+200)" },
	CRASH_DOCKED = { en = "CRASH DOCKED! (+50)", id = "NABRAK DERMAGA! (+50)" },
	SALVAGE_SUMMARY = { en = "%s  •  Loot: %d (%d)", id = "%s  •  Harta: %d (%d)" },

	-- Ship Status Badges (compact scannable icon + metric)
	WATER_OK = { en = "WATER %d%%", id = "AIR %d%%" },
	WATER_PUMP = { en = "WATER %d%%!", id = "AIR %d%%!" },
	WATER_CRIT = { en = "FLOOD %d%%!", id = "BANJIR %d%%!" },
	LOOT_COUNT = { en = "LOOT %d", id = "HARTA %d" },
	FIRE_HAVE = { en = "%d FIRE!", id = "%d API!" },
	FIRE_GRAB = { en = "%d FIRE!", id = "%d API!" },
	LEAK_HAVE = { en = "%d LEAK!", id = "%d BOCOR!" },
	LEAK_GRAB = { en = "%d LEAK!", id = "%d BOCOR!" },
	ENG_PWR_HAVE = { en = "ENG + PWR!", id = "MESIN+LISTRIK!" },
	ENG_PWR_GRAB = { en = "ENG + PWR!", id = "MESIN+LISTRIK!" },
	PWR_HAVE = { en = "POWER OFF", id = "LISTRIK MATI" },
	PWR_GRAB = { en = "POWER OFF", id = "LISTRIK MATI" },
	ENG_HAVE = { en = "ENGINE OFF", id = "MESIN MATI" },
	ENG_GRAB = { en = "ENGINE OFF", id = "MESIN MATI" },

	-- Settings Modal
	SET_SHAKE_PCT = { en = "CAMERA SHAKE: %d%%", id = "GETAR LAYAR: %d%%" },
	SET_SHAKE_OFF = { en = "CAMERA SHAKE: OFF", id = "GETAR LAYAR: MATI" },
	SET_FLASH_ON = { en = "REDUCE FLASHING: ON", id = "KURANGI KILAT: AKTIF" },
	SET_FLASH_OFF = { en = "REDUCE FLASHING: OFF", id = "KURANGI KILAT: MATI" },
	SET_GFX_ON = { en = "LOW GRAPHICS: ON", id = "GRAFIS RINGAN: AKTIF" },
	SET_GFX_OFF = { en = "LOW GRAPHICS: OFF", id = "GRAFIS RINGAN: MATI" },
	SET_SFX_PCT = { en = "SFX VOLUME: %d%%", id = "SUARA SFX: %d%%" },
	SET_SFX_MUTE = { en = "SFX VOLUME: MUTED", id = "SUARA SFX: MATI" },
	SET_LANG = { en = "LANGUAGE: ENGLISH", id = "BAHASA: INDONESIA" },

	-- Forecasts
	["SQUALL WATCH"] = { en = "SQUALL WATCH", id = "WASPADA BADAI" },
	["CRAB MIGRATION"] = { en = "CRAB MIGRATION", id = "SERBUAN KEPITING" },
	["ABYSSAL HUNT"] = { en = "ABYSSAL HUNT", id = "KRAKEN BERBURU" },
	["CLEAR SEAS"] = { en = "CLEAR SEAS", id = "LAUT CERAH" },
	["VOYAGE"] = { en = "VOYAGE", id = "PELAYARAN" },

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
	BADGE_BAIL = { en = "BAIL", id = "KURAS" },
	BTN_SPRAY = { en = "SPRAY [F]", id = "SEMPROT [F]" },
	BTN_STOP = { en = "STOP", id = "STOP" },
	BTN_BAIL = { en = "BAIL [F]", id = "KURAS [F]" },
	BTN_LOW_WATER = { en = "WATER <10%", id = "AIR <10%" },
	MOB_TAP_SPRAY = { en = "TAP\nSPRAY", id = "TAP\nSEMPROT" },
	MOB_STOP_SPRAY = { en = "STOP\nSPRAY", id = "STOP\nSEMPROT" },
	MOB_TAP_BAIL = { en = "TAP\nBAIL", id = "TAP\nKURAS" },
	MOB_NO_WATER = { en = "NO\nWATER", id = "AIR\nDIKIT" },
	WEAPON_FLINTLOCKPISTOL = { en = "FLINTLOCK", id = "PISTOL" },
	WEAPON_FLAREPISTOL = { en = "FLARE PISTOL", id = "PISTOL SUAR" },
	WEAPON_HARPOONLAUNCHER = { en = "HARPOON", id = "HARPUN" },
	WEAPON_TESLAHARPOON = { en = "TESLA HARPOON", id = "HARPUN TESLA" },
	TOOL_FLINTLOCK_CRAB = { en = "FLINTLOCK (CLEAR CRAB AT PANEL!)", id = "PISTOL (BASMI KEPITING DI PANEL!)" },
	LOBBY_CODE_WAIT = { en = "Too many attempts. Please wait a moment.", id = "Terlalu banyak percobaan. Tunggu sebentar." },
	PORT_UPG_HULL_DRY = { en = "Hull is already dry (0% water)!", id = "Lambung kapal sudah kering (air 0%)!" },
	PORT_BANKING_WAIT = { en = "Banking sector haul... try again in a moment.", id = "Menyimpan hasil sektor... coba lagi sebentar." },
	STORM_ABYSSAL = { en = "ABYSSAL STORM", id = "BADAI ABYSSAL" },
	STORM_SECRET_ODDS = { en = "2x SECRET ODDS!", id = "2x PELUANG SECRET!" },
	STORM_SQUALL = { en = "SQUALL RISING", id = "ANGIN KENCANG" },
	STORM_FISHING_LUCK = { en = "+25% FISHING LUCK", id = "+25% HOKI MANCING" },
	STORM_CALM = { en = "CALM SEAS", id = "LAUT TENANG" },
	RELOADING = { en = "RELOADING...", id = "ISI PELURU..." },
	BTN_FIRE = { en = "FIRE!", id = "TEMBAK!" },
	BTN_RELOAD = { en = "RELOAD", id = "ISI ULANG" },
	FOAM_PCT = { en = "FOAM %d%%", id = "BUSA %d%%" },

	-- Objectives (SignpostingClient)
	OBJ_IN_LIFEBOAT = { en = "SECURED IN LIFEBOAT! HOLD ON FOR LAUNCH!", id = "AMAN DI SEKOCI! SIAP MELUNCUR!" },
	OBJ_ABANDON = { en = "ABANDON SHIP! Run to Stern Lifeboat!", id = "TINGGALKAN KAPAL! Lari ke Sekoci Belakang!" },
	OBJ_PUSH_THROTTLE = { en = "PUSH THROTTLE UP [W] TO CAST OFF!", id = "DORONG TUAS GAS [W] BIAR JALAN!" },
	OBJ_BOARD_BRIDGE = { en = "BOARD THE BRIDGE [E] & PUSH THROTTLE TO CAST OFF!", id = "PEGANG KEMUDI [E] & DORONG GAS BIAR BERLAYAR!" },
	OBJ_CRABS_PWR = { en = "CRABS CUT POWER! Press [2] Weapon -> Shoot Crabs!", id = "KEPITING PUTUS LISTRIK! Tekan [2] Senjata -> Tembak Kepiting!" },
	OBJ_CRABS = { en = "CRABS ON DECK! Press [2] Weapon -> Clear Crabs!", id = "KEPITING DI DEK! Tekan [2] Senjata -> Bersihkan Kepiting!" },
	OBJ_FIRE_GRAB = { en = "FIRE BELOW! Grab Extinguisher -> [1] Tool!", id = "KEBAKARAN! Ambil Pemadam -> Pakai [1] Alat!" },
	OBJ_FIRE_DO = { en = "EXTINGUISH FIRE! Use [1] Extinguisher at Fire!", id = "PADAMKAN API! Pakai [1] Pemadam di Titik Api!" },
	OBJ_ELEC_WATER_GRAB = { en = "WATER ELECTRIFIED! Grab Wrench -> [1] Tool!", id = "AIR NYETRUM! Ambil Kunci Inggris -> Pakai [1] Alat!" },
	OBJ_ELEC_WATER_DO = { en = "WATER ELECTRIFIED! Repair Breaker Panel with [1] Wrench!", id = "AIR NYETRUM! Perbaiki Panel Listrik pakai [1] Kunci Inggris!" },
	OBJ_BOILER_HELM = { en = "BOILER OVERHEATING! Ease Throttle [S] or Vent Below!", id = "MESIN OVERHEAT! Turunkan Gas [S] atau Buang Uap!" },
	OBJ_BOILER_VENT = { en = "BOILER CRITICAL! Press [E] at Engine to Vent Steam!", id = "MESIN OVERHEAT! Tekan [E] di Mesin untuk Buang Uap!" },
	OBJ_LEAK_HELM = { en = "LEAK BELOW! Leave Helm [F] -> Grab Hammer [1] & Patch!", id = "KAPAL BOCOR! Lepas Kemudi [F] -> Ambil Palu [1] & Tambal!" },
	OBJ_LEAK_GRAB = { en = "HULL LEAK! Grab Hammer at Tool Rack -> [1] Tool!", id = "KAPAL BOCOR! Ambil Palu di Rak Alat -> [1] Alat!" },
	OBJ_LEAK_DO = { en = "GO BELOW DECK! Patch Leak using [1] Hammer!", id = "TURUN KE DEK BAWAH! Tambal Bocor pakai [1] Palu!" },
	OBJ_ENG_GRAB = { en = "ENGINE FAILED! Grab Wrench at Tool Rack -> [1] Tool!", id = "MESIN MATI! Ambil Kunci Inggris di Rak -> [1] Alat!" },
	OBJ_ENG_DO = { en = "REPAIR ENGINE! Use [1] Wrench at Engine Boiler!", id = "PERBAIKI MESIN! Pakai [1] Kunci Inggris di Mesin!" },
	OBJ_PWR_GRAB = { en = "POWER OFF! Grab Wrench at Tool Rack -> [1] Tool!", id = "LISTRIK MATI! Ambil Kunci Inggris di Rak -> [1] Alat!" },
	OBJ_PWR_DO = { en = "RESTORE POWER! Use [1] Wrench at Breaker Panel!", id = "PERBAIKI LISTRIK! Pakai [1] Kunci Inggris di Panel!" },
	OBJ_KRAKEN = { en = "KRAKEN ATTACKS! Press [2] Weapon -> Shoot Tentacles!", id = "KRAKEN MENYERANG! Tekan [2] Senjata -> Tembak Tentakel!" },
	OBJ_PUMP_BUCKET = { en = "FLOODING! Press [F] Bail Bucket or Start Bilge Pump [E]!", id = "BANJIR! Tekan [F] Kuras Ember atau Nyalakan Pompa [E]!" },
	OBJ_PUMP_ONLY = { en = "FLOODING! Start Bilge Pump [E] Below Deck!", id = "BANJIR! Nyalakan Pompa Air [E] di Dek Bawah!" },
	OBJ_BAIL_ONLY = { en = "FLOODING! Press [F] to Bail Water with Bucket!", id = "BANJIR! Tekan [F] Kuras Air pakai Ember!" },
	OBJ_HARBOR_AHEAD = { en = "PORT PITSTOP AHEAD! Slow Down [S] to Dock Safely!", id = "DERMAGA DI DEPAN! Pelankan [S] untuk Sandar Aman!" },
	OBJ_STEER_BAY = { en = "STEER OUT OF BAY • HEAD TO FISHING ZONES!", id = "KELUAR TELUK • MENUJU ZONA MANCING!" },
	OBJ_FISHING_ZONE = { en = "FISHING ZONE! Press [3] Rod to Cast & Catch!", id = "ZONA MANCING! Tekan [3] Joran untuk Mancing!" },
	OBJ_SAIL_HELM = { en = "Steer Ship [W/A/D] • Reach Fishing Zones & Port Pitstop", id = "Kemudikan Kapal [W/A/D] • Menuju Zona Mancing & Dermaga" },
	PORT_CHECKPOINT_TIMER = { en = "CHECKPOINT BANKED! %ds — SAIL DEEPER risks next sector only (AFK = CASH OUT)", id = "CHECKPOINT AMAN! %ds — LANJUT taruhkan sektor berikutnya saja (AFK = CASH OUT)" },
	PORT_CHECKPOINT_READY = { en = "READY TO SAIL DEEPER! (This sector's catch is banked)", id = "SIAP BERLAYAR LANJUT! (Tangkapan sektor ini sudah aman)" },
	PORT_UPG_PURCHASED = { en = "Purchased %s!", id = "Berhasil membeli %s!" },
	PORT_UPG_NEED_COINS = { en = "Need %d more coins", id = "Kurang %d koin" },
	PORT_UPG_ALREADY_OWNED = { en = "Already active for this voyage", id = "Sudah aktif untuk pelayaran ini" },
	PORT_UPG_MAX_LEVEL = { en = "Already at maximum level", id = "Sudah mencapai level maksimum" },
	PORT_UPG_INVALID_PHASE = { en = "Available only at Port Pitstop", id = "Hanya tersedia saat di Dermaga" },
	PORT_UPG_IN_FLIGHT = { en = "Cash out in progress — shop locked", id = "Sedang Cash Out — toko terkunci" },
	PORT_UPG_FAILED = { en = "Could not buy upgrade.", id = "Gagal membeli upgrade." },
	PORT_OVERFLOW_SELL_FIRST = { en = "STORAGE FULL! SELL FISH AT MERCHANT FIRST!", id = "PENYIMPANAN PENUH! JUAL IKAN KE PEDAGANG DULU!" },
	PORT_CASHING_OUT = { en = "CASHING OUT TO LOBBY...", id = "KEMBALI KE LOBI (CASH OUT)..." },
	PORT_CASHOUT_CONFIRMED = { en = "SESSION SAVED — RETURNING TO LOBBY!", id = "SESI TERSIMPAN — KEMBALI KE LOBI!" },
	LOBBY_CAPTAIN_ONLY = { en = "Only the Captain can change berth settings", id = "Hanya Kapten yang bisa mengubah pengaturan dermaga" },
	OBJ_SAIL_CREW = { en = "Press [3] to Fish • Watch for Leaks [1] & Threats [2]", id = "Tekan [3] Mancing • Siaga Bocor [1] & Ancaman [2]" },

	-- World Billboards (SignpostingClient / MonsterEvent)
	BB_HELM = { en = "HELM", id = "KEMUDI" },
	BB_LEAK = { en = "! LEAK • %.0fm", id = "! BOCOR • %.0fm" },
	BB_OVERHEAT = { en = "! OVERHEAT %d%% • [E] VENT • %.0fm", id = "! PANAS %d%% • [E] BUANG UAP • %.0fm" },
	BB_PUMP_BLOCKED = { en = "! PUMP %s • %.0fm", id = "! POMPA %s • %.0fm" },
	BB_BILGE_PUMP = { en = "! BILGE PUMP • %.0fm", id = "! POMPA AIR • %.0fm" },
	BB_KRAKEN_HP = { en = "KRAKEN • PHASE %d  (%d/%d)", id = "KRAKEN • FASE %d  (%d/%d)" },

	-- Cutscenes & Newspaper
	CUT_PONR_T = { en = "ABANDON SHIP!", id = "TINGGALKAN KAPAL!" },
	CUT_PONR_S = { en = "Board Lifeboat — Saves your #1 most valuable fish!", id = "Naik Sekoci — Selamatkan 1 ikan termahalmu!" },
	CUT_LIFEBOAT_T = { en = "ESCAPE FROM S.S. MAYDAY", id = "LOLOS DARI S.S. MAYDAY" },
	CUT_LIFEBOAT_S = { en = "LIFEBOAT LAUNCHED • CREW ROWING TO SAFETY", id = "SEKOCI MELUNCUR • KRU SELAMAT MENJAUH" },
	CUT_WIN_T = { en = "SAFE HARBOR REACHED!", id = "SAMPAI PELABUHAN!" },
	CUT_WIN_S = { en = "S.S. MAYDAY RETURNS IN TRIUMPH", id = "S.S. MAYDAY SELAMAT SAMPAI DERMAGA" },
	CUT_LOST_T = { en = "LOST TO THE ABYSS", id = "KAPAL TENGGELAM" },
	CUT_LOST_S = { en = "S.S. MAYDAY SINKS BENEATH THE WAVES", id = "S.S. MAYDAY TENGGELAM DI LAUTAN" },
	PONR_COUNTDOWN = { en = "ABANDON SHIP! BOARD LIFEBOAT • %.1fs", id = "TINGGALKAN KAPAL! NAIK SEKOCI • %.1fd" },
	NEWS_EDITION = { en = "EDITION #%d  •  5¢", id = "EDISI #%d  •  5¢" },
	NEWS_AWARDS_HDR = { en = "CREW HONORS & SLAPSTICK AWARDS", id = "GELAR KRU & MOMEN SERU" },
	AWARD_KRAKEN = { en = "KRAKEN SLAYER", id = "PEMBURU KRAKEN" },
	AWARD_PLUMBER = { en = "MASTER PLUMBER", id = "TUKANG TAMBAL" },
	AWARD_RAGDOLL = { en = "HUMAN RAGDOLL", id = "RAJA TERPENTAL" },
	AWARD_PIRATE = { en = "GREEDY PIRATE", id = "BAJAK LAUT RAKUS" },
	NEWS_STATS = { en = "CREW SAVED: %d / %d\nSALVAGE: +%d\nBOSS BOUNTY: +%d\nCHEST BONUS: +%d\nTOTAL SCORE: %d", id = "KRU SELAMAT: %d / %d\nHARTA: +%d\nBONUS BOS: +%d\nBONUS PETI: +%d\nTOTAL SKOR: %d" },
	NEWS_SAIL_AGAIN = { en = "SAIL AGAIN!", id = "BERLAYAR LAGI!" },
	NEWS_SAIL_COOP = { en = "SAIL AGAIN! (0/N READY)", id = "BERLAYAR LAGI! (0/N SIAP)" },
	NEWS_READY = { en = "READY TO SAIL!", id = "SIAP BERLAYAR!" },
	NEWS_TO_LOBBY = { en = "HEADING TO DOCK...", id = "OTW DERMAGA..." },
	NEWS_RETURN_LOBBY = { en = "RETURN TO LOBBY", id = "KEMBALI KE LOBI" },
	NEWS_STUDIO_LOBBY = { en = "STUDIO: LOBBY OK", id = "STUDIO: LOBI OK" },
	NEWS_SKIP = { en = "SKIP [SPACE] ▶", id = "LEWATI [SPASI] ▶" },
	NEWS_SHOUT = { en = "SHOUT [Q]", id = "TERIAK [Q]" },
	NEWS_READY_UPD = { en = "READY %d/%d  (AUTO %ds)", id = "SIAP %d/%d  (OTOMATIS %dd)" },

	-- Settings & Tool Rack & MiniGame
	HDR_SETTINGS = { en = "SETTINGS", id = "PENGATURAN" },
	BTN_OPTS = { en = "OPTS", id = "OPSI" },
	HDR_TOOL_RACK = { en = "TOOL RACK", id = "RAK ALAT" },
	HDR_WORLD_MAP = { en = "SEA CHART", id = "PETA LAUT" },
	MAP_HINT = { en = "DRAG TO PAN • SCROLL / +- TO ZOOM • [M] CLOSE", id = "GESER PETA • SCROLL / +- ZOOM • [M] TUTUP" },
	MAP_LEGEND_SHIP = { en = "SHIP", id = "KAPAL" },
	MAP_LEGEND_ROUTE = { en = "ROUTE", id = "RUTE" },
	MAP_LEGEND_FORK = { en = "FORK", id = "CABANG" },
	MAP_LEGEND_LOOT = { en = "LOOT", id = "HARTA" },
	MAP_LEGEND_MINE = { en = "HAZARD", id = "BAHAYA" },
	MAP_LEGEND_HARBOR = { en = "HARBOR", id = "DERMAGA" },
	ZONE_BAY = { en = "BAY", id = "TELUK" },
	ZONE_SCURVE = { en = "S-CURVE", id = "TIKUNGAN S" },
	ZONE_FORK = { en = "FORK", id = "SIMPANG" },
	ZONE_ABYSSAL = { en = "ABYSSAL", id = "LAUT DALAM" },
	ZONE_HARBOR = { en = "HARBOR", id = "PELABUHAN" },
	MG_REPAIR_PCT = { en = "REPAIR  %d%%", id = "PERBAIKI  %d%%" },
	MG_HINT_SPACE = { en = "PRESS [SPACE / CLICK]", id = "TEKAN [SPASI / KLIK]" },
	MG_NEED_TOOL = { en = "Need %s! Grab at Tool Rack (Lower Bow)", id = "Butuh %s! Ambil di Rak Alat (Dek Bawah)" },
	MG_HOLD_BTN = { en = "HOLD!", id = "TAHAN!" },
	MG_NAILS = { en = "NAILS\n%d / 6", id = "PAKU\n%d / 6" },
	MG_SW_ON = { en = "ON", id = "NYALA" },
	MG_ENG_COOL = { en = "STEAM COOLING...", id = "MENDINGINKAN UAP..." },
	MG_ENG_DANGER = { en = "OVERHEAT DANGER!", id = "AWAS OVERHEAT!" },
	MG_ENG_TURBO = { en = "TURBO LOCKED!", id = "PAS! TURBO!" },
	MG_ENG_GREEN = { en = "IN GREEN BAND!", id = "PAS DI HIJAU!" },
	MG_ENG_KEEP = { en = "KEEP NEEDLE IN GREEN!", id = "TAHAN DI AREA HIJAU!" },
	MG_ENG_WAIT = { en = "REPAIRING... WATCH FOR SKILL CHECK!", id = "MEMPERBAIKI... SIAP SKILL CHECK!" },
	MG_ENG_DING = { en = "SKILL CHECK! HIT [SPACE / CLICK]!", id = "SKILL CHECK! TEKAN [SPASI / KLIK]!" },
	MG_ENG_DING_TOUCH = { en = "SKILL CHECK! TAP NOW!", id = "SKILL CHECK! KETUK SEKARANG!" },
	MG_ENG_STUN = { en = "STUNNED! RE-ENTER PROMPT!", id = "TERPENTAL! MASUK PROMPT LAGI!" },
	MG_ENG_TIP_PC = { en = "HOLD [SPACE / CLICK] = Up  |  RELEASE = Down", id = "TAHAN [SPASI / KLIK] = Naik  |  LEPAS = Turun" },
	MG_ENG_TIP_TOUCH = { en = "HOLD = Up  |  RELEASE = Down", id = "TAHAN = Naik  |  LEPAS = Turun" },
	MG_PATCH_TIP = { en = "CLICK EACH NAIL 2X!", id = "PALU TIAP PAKU 2X!" },
	MG_ELEC_TIP_PC = { en = "FOLLOW MONITOR • PRESS [1-4] OR CLICK!", id = "IKUTI MONITOR • TEKAN [1-4] ATAU KLIK!" },
	MG_ELEC_TIP_TOUCH = { en = "FOLLOW MONITOR • TAP [1-4]!", id = "IKUTI MONITOR • KETUK [1-4]!" },
	MG_ELEC_MON = { en = "CODE", id = "KODE" },
	MG_PUMP_TIP_PC = { en = "SPIN WHEEL OR SCROLL", id = "PUTAR RODA ATAU SCROLL" },
	MG_PUMP_TIP_TOUCH = { en = "SPIN WHEEL CLOCKWISE!", id = "PUTAR RODA SEARAH JAM!" },
	MG_PUMP_RIDE = { en = "KEEP RPM IN GREEN!", id = "JAGA RPM DI HIJAU!" },
	MG_PUMP_JAM = { en = "VALVE JAMMED!", id = "KATUP MACET!" },
	MG_PUMP_TURBO = { en = "TURBO PUMP!", id = "POMPA NGEBUT!" },
	MG_PUMP_OK = { en = "PUMPING!", id = "MEMOMPA!" },
	MG_PUMP_KEEP = { en = "SPIN INTO GREEN ZONE!", id = "PUTAR KE AREA HIJAU!" },
	MG_POP_GREAT = { en = "GREAT! +%d%%", id = "SEMPURNA! +%d%%" },
	MG_POP_FAST = { en = "FAST! +%d%%", id = "CEPAT! +%d%%" },
	MG_POP_HALF = { en = "SET! 1 MORE!", id = "SETENGAH! 1X LAGI!" },
	MG_POP_NAILED = { en = "NAILED! +%d%%", id = "RAPAT! +%d%%" },
	MG_POP_BENT = { en = "BENT NAIL! SLIP!", id = "PAKU BENGKOK! MELESET!" },
	MG_POP_PUSHED = { en = "WATER PUSHED IT OUT!", id = "TERDORONG AIR!" },
	MG_WALK_CANCEL = { en = "WALK TO CANCEL", id = "JALAN UNTUK BATAL" },
	MG_POP_BULLSEYE = { en = "BULLSEYE x%d! +%d%%", id = "TEPAT x%d! +%d%%" },
	MG_POP_GOOD = { en = "GOOD! +%d%%", id = "BAGUS! +%d%%" },
	MG_POP_TURBO = { en = "TURBO x%d! +%d%%", id = "TURBO x%d! +%d%%" },
	MG_POP_LOCKED = { en = "LOCKED +%d%%", id = "PAS! +%d%%" },

	-- Helm Cockpit
	HELM_HORN = { en = "HORN [H]", id = "KLAKSON [H]" },
	HELM_ANCHOR = { en = "ANCHOR [F]", id = "JANGKAR [F]" },
	HELM_HINT_WHEEL = { en = "DRAG WHEEL • [A/D]", id = "PUTAR KEMUDI • [A/D]" },
	HELM_HINT_LEVER = { en = "DRAG LEVER • [W/S]", id = "GESER GAS • [W/S]" },
	HELM_HEAT = { en = "HEAT", id = "PANAS" },
	DIR_N = { en = "NORTH", id = "UTARA" },
	DIR_NE = { en = "NE", id = "TIMUR LAUT" },
	DIR_E = { en = "EAST", id = "TIMUR" },
	DIR_SE = { en = "SE", id = "TENGGARA" },
	DIR_S = { en = "SOUTH", id = "SELATAN" },
	DIR_SW = { en = "SW", id = "BARAT DAYA" },
	DIR_W = { en = "WEST", id = "BARAT" },
	DIR_NW = { en = "NW", id = "BARAT LAUT" },
	HELM_HDG = { en = "%s  •  %s (%d KN)", id = "%s  •  %s (%d KN)" },
	HELM_CAM_CHASE = { en = "CHASE [C]", id = "BELAKANG [C]" },
	HELM_CAM_BOW = { en = "BOW [C]", id = "DEPAN [C]" },
	HELM_CAM_BRIDGE = { en = "BRIDGE [C]", id = "KOKPIT [C]" },
	HELM_TAG_OD = { en = "OVER", id = "POL" },
	HELM_TAG_CRUISE = { en = "CRUISE", id = "NORMAL" },
	HELM_TAG_STOP = { en = "STOP", id = "STOP" },
	HELM_TAG_REV = { en = "REV", id = "MUNDUR" },
	THR_OVERDRIVE = { en = "OVERDRIVE!", id = "GAS POL!" },
	THR_CRUISE = { en = "CRUISE", id = "NORMAL" },
	THR_SLOW = { en = "SLOW", id = "PELAN" },
	THR_STOP = { en = "STOP", id = "STOP" },
	THR_REV = { en = "REVERSE", id = "MUNDUR" },
	RUD_CENTER = { en = "CENTER", id = "LURUS" },
	RUD_PORT = { en = "◀ PORT %d%%", id = "◀ KIRI %d%%" },
	RUD_STBD = { en = "STBD %d%% ▶", id = "KANAN %d%% ▶" },
	DIAG_FLOOD = { en = "FLOODING CRITICAL (%d%%)! PRESS [F] DROP ANCHOR & PATCH!", id = "BANJIR PARAH (%d%%)! TEKAN [F] JANGKAR & TAMBAL!" },
	DIAG_ENG = { en = "ENGINE BROKEN! SPEED -85% - REPAIR BOILER!", id = "MESIN RUSAK! KAPAL LAMBAT, PERBAIKI MESIN!" },
	DIAG_KRAKEN = { en = "KRAKEN GRIPPING HULL! SPEED REDUCED - SHOOT IT!", id = "KRAKEN MENAHAN KAPAL! TEMBAK SEKARANG!" },
	DIAG_REEF_L = { en = "REEF AHEAD (LEFT)! STEER RIGHT [D]", id = "KARANG DI KIRI! BELOK KANAN [D]" },
	DIAG_REEF_R = { en = "REEF AHEAD (RIGHT)! STEER LEFT [A]", id = "KARANG DI KANAN! BELOK KIRI [A]" },
	DIAG_HEAT = { en = "BOILER OVERHEATING (%d%%)! PULL LEVER DOWN [S]!", id = "MESIN OVERHEAT (%d%%)! TURUNKAN GAS [S]!" },
	DIAG_LEAK = { en = "HULL LEAK BELOW (%d%% WATER)! PRESS [F] DROP ANCHOR!", id = "KAPAL BOCOR (%d%% AIR)! TEKAN [F] JANGKAR!" },
	DIAG_STOP = { en = "THROTTLE AT STOP - DRAG LEVER UP [W] TO SAIL!", id = "GAS MATI, DORONG TUAS [W] BIAR JALAN!" },

	-- Disaster HUD
	DIS_BRACE = { en = "HOLD BRACE [E]", id = "PEGANGAN [E]" },
	DIS_BRACE_SAFE = { en = "BRACING! SAFE!", id = "AMAN! TERUS TAHAN!" },
	DIS_WAVE_PILL = { en = "ROGUE WAVE! HOLD BRACE [E] • %.1fs", id = "OMBAK GEDE! TAHAN [E] • %.1fd" },
	DIS_WAVE_HIT = { en = "ROGUE WAVE IMPACT!", id = "OMBAK MENGHANTAM!" },
	DIS_LIGHTNING = { en = "LIGHTNING SQUALL! DODGE THE RINGS!", id = "BADAI PETIR! HINDARI LINGKARAN!" },
	DIS_OVERBOARD = { en = "MAN OVERBOARD! PULLING ABOARD...", id = "JATUH KE LAUT! DITARIK NAIK..." },

	-- Lobby & 6-Item Shop (Soft Launch v1.0)
	LOBBY_QUICK_PLAY = { en = "QUICK CREW", id = "KRU CEPAT" },
	LOBBY_SOLO_CHALLENGE = { en = "SAIL SOLO", id = "BERLAYAR SOLO" },
	LOBBY_SHOP = { en = "HARBOR SHOP", id = "TOKO PELABUHAN" },
	LOBBY_LOCK_PARTY = { en = "LOCK PARTY", id = "KUNCI GRUP" },
	LOBBY_LOCKED = { en = "LOCKED", id = "TERKUNCI" },
	LOBBY_DEPART = { en = "DEPART NOW", id = "BERANGKAT!" },
	LOBBY_LEAVE = { en = "LEAVE", id = "KELUAR" },
	LOBBY_BUY = { en = "BUY %d", id = "BELI %d" },
	LOBBY_EQUIP = { en = "EQUIP", id = "PAKAI" },
	LOBBY_EQUIPPED = { en = "EQUIPPED", id = "DIPAKAI" },
	LOBBY_COINS_BADGE = { en = "%d COINS", id = "%d KOIN" },
	LOBBY_SOLO_TITLE = { en = "SAIL SOLO", id = "BERLAYAR SOLO" },
	LOBBY_SOLO_DESC = { en = "Sail solo — anchor in Fishing Zones to cast and keep your ship afloat. Ready to depart?", id = "Berlayar sendiri — turunkan jangkar di Zona Mancing untuk memancing dan jaga kapal tetap mengapung. Siap berlayar?" },
	LOBBY_SET_SAIL_SOLO = { en = "SET SAIL SOLO", id = "BERLAYAR SOLO" },
	LOBBY_CANCEL = { en = "CANCEL", id = "BATAL" },
	LOBBY_CODE_PROMPT = { en = "Enter a valid harbor code below.", id = "Masukkan kode pelabuhan yang valid di bawah." },
	LOBBY_CODE_INVALID = { en = "Invalid or expired code.", id = "Kode tidak valid atau kedaluwarsa." },
	LOBBY_CODE_ALREADY = { en = "Code already redeemed!", id = "Kode sudah pernah diklaim!" },
	LOBBY_VERIFY_GROUP = { en = "VERIFY GROUP", id = "CEK GRUP" },
	LOBBY_REDEEM = { en = "REDEEM", id = "KLAIM" },
	LOBBY_CLOSE = { en = "CLOSE", id = "TUTUP" },
	LOBBY_SHOP_NEED_COINS = { en = "Not enough Coins!", id = "Koin belum cukup!" },
	NEWS_NEAR_MISS = { en = "+%d COINS  •  Only %d Coins away from %s!", id = "+%d KOIN  •  Kurang %d Koin lagi untuk %s!" },
	NEWS_ALL_UNLOCKED = { en = "+%d COINS  •  All Harbor Shop items unlocked!", id = "+%d KOIN  •  Semua item Toko Pelabuhan sudah terbuka!" },
}

local PHRASE_ID: { [string]: string } = {
	-- Route Zones
	["PORT"] = "PELABUHAN",
	["BAY"] = "TELUK",
	["S-CURVE"] = "SELAT KARANG",
	["SAFE"] = "JALUR AMAN",
	["RISKY"] = "JALUR BERISIKO",
	["ABYSSAL"] = "LAUTAN DALAM",
	["SPRINT"] = "MENUJU DERMAGA",
	["HARBOR"] = "DERMAGA",
	["HARBOR APPROACH"] = "MENUJU DERMAGA",

	-- ProximityPrompt ActionText
	["Open Tool Rack"] = "Buka Rak Alat",
	["Take the Helm"] = "Pegang Kemudi",
	["Leave the Helm"] = "Lepas Kemudi",
	["Repair Engine"] = "Perbaiki Mesin",
	["Vent Steam (-35% Heat)"] = "Buang Uap (-35% Panas)",
	["Repair Electrical"] = "Perbaiki Listrik",
	["Restore Power"] = "Nyalakan Listrik",
	["Extinguish Fire"] = "Padamkan Api",
	["Patch Hull"] = "Tambal Kapal",
	["Patch Breach"] = "Tambal Bocor",
	["Operate Bilge Pump"] = "Nyalakan Pompa",
	["Start Bilge Pump"] = "Nyalakan Pompa Air",
	["Bilge Pump Running"] = "Pompa Air Menyala",
	["Pump Blocked"] = "Pompa Terhambat",
	["Need Hammer (Tool Rack)"] = "Butuh Palu (Rak Alat)",
	["Need Wrench (Tool Rack)"] = "Butuh Kunci Inggris (Rak Alat)",
	["Need Extinguisher (Tool Rack)"] = "Butuh Pemadam (Rak Alat)",
	["Kill Crabs First!"] = "Tembak Kepiting Dulu!",
	["BOARD LIFEBOAT"] = "NAIK SEKOCI",
	["Board Lifeboat"] = "Naik Sekoci",
	["CLIMB ABOARD (SWIM RESCUE!)"] = "NAIK SEKOCI!",
	["GRAB GOLDEN CHEST (+150)"] = "AMBIL PETI EMAS (+150)",
	["Grab Golden Chest"] = "Ambil Peti Emas",
	["Hold [E] Repair"] = "Tahan [E] Perbaiki",
	["Hold [E] Pump"] = "Tahan [E] Pompa",
	["Hold [E] Patch"] = "Tahan [E] Tambal",
	["Hold [E] Board"] = "Tahan [E] Naik",

	-- ProximityPrompt ObjectText & Pump Block Reasons
	["Tool Rack"] = "Rak Alat",
	["Ship's Wheel"] = "Kemudi Kapal",
	["Engine Boiler"] = "Mesin Kapal",
	["Boiler Vent Valve"] = "Katup Uap Mesin",
	["Electrical Panel"] = "Panel Listrik",
	["Hull Leak"] = "Lambung Bocor",
	["Bilge Pump"] = "Pompa Air",
	["Bilge Pump (Blocked)"] = "Pompa Air (Macet)",
	["Shared Rescue Boat"] = "Sekoci Penyelamat",
	["Captain's Treasure"] = "Peti Emas Kapten",
	["Engine Fire"] = "Api di Mesin",
	["Electrical Fire"] = "Api di Panel Listrik",
	["Pump Fire"] = "Api di Pompa Air",
	["NO POWER"] = "LISTRIK MATI",
	["ON FIRE"] = "TERBAKAR",
	["BLOCKED"] = "MACET",

	-- MiniGame Buttons, Tips, Popups & Toasts
	["SLAM! [SPACE / CLICK]"] = "PUKUL! [SPASI / KLIK]",
	["HOLD [SPACE / CLICK]!"] = "TAHAN [SPASI / KLIK]!",
	["FLIP! [SPACE / CLICK]"] = "CEKLEK! [SPASI / KLIK]",
	["CRANK! [SPACE / CLICK]"] = "PUTAR! [SPASI / KLIK]",
	["SLAM! [SPACE]"] = "PUKUL! [SPASI]",
	["HOLD [SPACE]!"] = "TAHAN [SPASI]!",
	["FLIP! [SPACE]"] = "CEKLEK! [SPASI]",
	["CRANK! [SPACE]"] = "PUTAR! [SPASI]",
	["HIT [SPACE / CLICK] IN RING"] = "TEKAN [SPASI / KLIK] PAS DI LINGKARAN",
	["HOLD [SPACE / CLICK] IN GREEN"] = "TAHAN [SPASI / KLIK] DI AREA HIJAU",
	["HIT [SPACE / CLICK] IN GREEN"] = "TEKAN [SPASI / KLIK] DI AREA HIJAU",
	["TAP [SPACE / CLICK] IN GREEN"] = "KETUK [SPASI / KLIK] DI AREA HIJAU",
	["WATCH FOR SKILL CHECK!"] = "SIAP SKILL CHECK!",
	["HAMMER EACH NAIL 2X"] = "PALU TIAP PAKU 2X",
	["FOLLOW MONITOR [1-4]"] = "IKUTI MONITOR [1-4]",
	["SPIN WHEEL / SCROLL"] = "PUTAR RODA / SCROLL",
	["BENT NAIL! SLIP!"] = "PAKU BENGKOK! MELESET!",
	["WATER PUSHED IT OUT!"] = "TERDORONG AIR!",
	["STEAM BLAST! STUNNED!"] = "UAP MELEDAK! KAGET!",
	["SHORT CIRCUIT! STUNNED!"] = "KORSLET! KESETRUM!",
	["TAP GLOWING NAIL"] = "KETUK PAKU MENYALA",
	["PRESS [1-4] OR CLICK"] = "TEKAN [1-4] ATAU KLIK",
	["HOLD & RELEASE BEFORE RED"] = "TAHAN & LEPAS SEBELUM MERAH",
	["STEAM BLAST!"] = "UAP MELEDAK!",
	["TOO SLOW! ZAP!"] = "TELAT! KESETRUM!",
	["WRONG BREAKER!"] = "SALAH SAKLAR!",
	["HIT! [SPACE / CLICK]"] = "TEKAN! [SPASI / KLIK]",
	["HIT!"] = "TEKAN!",
	["CRANK!"] = "PUTAR!",
	["HIT [SPACE] IN RING"] = "TEKAN [SPASI] PAS DI LINGKARAN",
	["HOLD [SPACE] IN GREEN"] = "TAHAN [SPASI] DI AREA HIJAU",
	["HIT [SPACE] IN GREEN"] = "TEKAN [SPASI] DI AREA HIJAU",
	["TAP [SPACE] IN GREEN"] = "KETUK [SPASI] DI AREA HIJAU",
	["TAP SLAM IN RING"] = "KETUK PAS DI LINGKARAN",
	["HOLD BUTTON IN GREEN"] = "TAHAN TOMBOL DI AREA HIJAU",
	["TAP FLIP IN GREEN"] = "KETUK PAS DI AREA HIJAU",
	["TAP CRANK IN GREEN"] = "KETUK PUTAR DI AREA HIJAU",
	["HOLD BUTTON!"] = "TAHAN TOMBOL!",
	["SPLASH! MISS!"] = "MELESET!",
	["STEAM OVERHEAT!"] = "UAP TERLALU PANAS!",
	["ZAP! RELOCATING!"] = "KESETRUM! PINDAH!",
	["VALVE JAMMED!"] = "KATUP MACET!",
	["PERFECT!"] = "SEMPURNA!",
	["GOOD!"] = "BAGUS!",
	["MISS!"] = "MELESET!",
	["JAMMED!"] = "MACET!",
	["FIXED!"] = "BERES!",
	["SPRAYING FOAM! AIM AT THE FIRE!"] = "NYEMPROT BUSA! ARAHKAN KE API!",
	["AIM & HOLD [LMB / F / SPRAY] ON FIRE!"] = "ARAHKAN & TAHAN [KLIK / F / SEMPROT] KE API!",

	-- Server Banners & Events
	["FORECAST: SQUALL WATCH — EXPECT HEAVY LIGHTNING & WAVES!"] = "CUACA: WASPADA BADAI! HATI-HATI PETIR & OMBAK GEDE!",
	["FORECAST: CRAB MIGRATION — KEEP FLINTLOCK [2] READY!"] = "CUACA: SERBUAN KEPITING! SIAPKAN PISTOL [2]!",
	["FORECAST: ABYSSAL HUNT — THE KRAKEN PROWLS EARLY!"] = "CUACA: KRAKEN BERBURU! SIAP-SIAP DISERANG LEBIH CEPAT!",
	["SQUALL RISING! +25% FISHING LUCK — WATCH THE HULL!"] = "BADAI SQUALL DATANG! +25% LUCK MANCING — JAGA LAMBUNG!",
	["ABYSSAL STORM! 2x MYTHIC & SECRET ODDS — SURVIVE THE WAVES!"] = "BADAI ABYSSAL! 2x PELUANG MYTHIC & SECRET — BERTAHAN!",
	["ANCHORED IN FISHING ZONE — PRESS [3] TO FISH!"] = "JANGKAR TURUN DI ZONA IKAN — TEKAN [3] UNTUK MANCING!",
	["HULL STRAIN! A PLANK SPRUNG A LEAK!"] = "LAMBUNG RETAK! KAPAL MULAI BOCOR!",
	["ENGINE OVERWORKED! WRENCH NEEDED IN ENGINE ROOM!"] = "MESIN JEBOL! AMBIL KUNCI INGGRIS & PERBAIKI!",
	["ELECTRICAL SPARK IGNITED A FIRE!"] = "KORSLET! ADA API DI KAPAL!",
	["THE ABYSSAL KRAKEN RISES! FIRE [2]!"] = "KRAKEN MUNCUL! TEMBAK PAKAI PISTOL [2]!",
	["ABYSSAL CRABS ON DECK! SHOOT [2]!"] = "KEPITING NAIK DEK! TEMBAK PAKAI PISTOL [2]!",
	["ABYSSAL KRAKEN SLAIN! +250 BOUNTY!"] = "KRAKEN KALAH! +250 BONUS!",
	["TENTACLE SLAM INTERRUPTED! NICE SHOT!"] = "TENTAKEL KENA TEMBAK! MANTAP!",
	["PHASE 2: ABYSSAL ENRAGE! INK & CRABS!"] = "FASE 2: KRAKEN NGAMUK! AWAS TINTA & KEPITING!",
	["CRAB CHEWING POWER PANEL (5s)!"] = "KEPITING MERUSAK PANEL LISTRIK (5d)!",
	["CRAB CUT POWER! KILL CRAB -> FIX PANEL!"] = "LISTRIK PUTUS GARA-GARA KEPITING! TEMBAK DULU!",
	["ANCHOR DROPPED! SHIP STOPPED — FIX CRISIS & RAISE THROTTLE!"] = "JANGKAR TURUN! KAPAL BERHENTI, BERESKAN DULU!",
	["SEA MINE HIT THE HULL! PATCH THE BREACH!"] = "KENA RANJAU LAUT! CEPAT TAMBAL YANG BOCOR!",
	["REEF IMPACT! HULL BREACHED BELOW DECK!"] = "NABRAK KARANG! KAPAL BOCOR DI DEK BAWAH!",
	["GOLDEN CHEST SECURED IN LIFEBOAT! +150 SALVAGE!"] = "PETI EMAS AMAN DI SEKOCI! +150 HARTA!",
	["THE GOLDEN CHEST SLID OVERBOARD!"] = "PETI EMAS JATUH KE LAUT!",
	["GOLDEN CHEST!"] = "PETI EMAS!",

	-- Newspaper Headlines, SubHeadlines & Awards
	["S.S. MAYDAY TRIUMPHS! SAFE IN HARBOR!"] = "S.S. MAYDAY SELAMAT SAMPAI PELABUHAN!",
	["CREW ESCAPES ON LIFEBOAT AS SHIP SINKS!"] = "KRU LOLOS NAIK SEKOCI SAAT KAPAL KARAM!",
	["TRAGEDY AT SEA! S.S. MAYDAY LOST TO THE ABYSS!"] = "TRAGEDI DI LAUT! S.S. MAYDAY TENGGELAM!",
	["VOYAGE COMPLETE!"] = "PELAYARAN SELESAI!",
	["Crew battles sea monsters and limps into harbor with treasure intact!"] = "Kru melawan monster laut dan berhasil sandar sambil bawa harta!",
	["Zero sailors made it to the lifeboat in time. Harbor search boats dispatched!"] = "Tidak ada kru yang sempat naik sekoci. Tim penyelamat langsung dikerahkan!",
	["PERFECT VOYAGE!"] = "PELAYARAN SEMPURNA!",
	["LOW DAMAGE!"] = "KERUSAKAN MINIM!",
	["SURVIVED!"] = "SELAMAT!",
	["LOST CONTACT"] = "HILANG KONTAK",
	["No record yet"] = "Belum ada catatan",
	["No monsters shot"] = "Belum menembak monster",
	["Kept hands dry"] = "Tangan tetap bersih",
	["Unshakeable sea legs"] = "Kaki kokoh di dek",
	["Escaped with Captain's Chest (+150)!"] = "Kabur bawa Peti Emas Kapten (+150)!",
	["Left the gold behind"] = "Meninggalkan peti emas",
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
		return string.format("SANDAR RAPI! +%s EMAS!", num1)
	end
	local num2 = string.match(raw, "^CRASH DOCKED! %+(%d+) GOLD %(STILL WIN!%)$")
	if num2 then
		return string.format("NABRAK DERMAGA! +%s EMAS (TETAP MENANG!)", num2)
	end
	local helmOwner = string.match(raw, "^Helm: (.+)$")
	if helmOwner then
		return "Kemudi: " .. helmOwner
	end
	if string.find(raw, "MAN OVERBOARD", 1, true) then
		return "JATUH KE LAUT! DITARIK NAIK..."
	end

	-- Dynamic Newspaper SubHeadlines & Award Details
	local w1, s1 = string.match(raw, "^Crew reaches harbor with (%d+)%% hull flooding and (%d+) total score!$")
	if w1 and s1 then
		return string.format("Kru sampai pelabuhan dengan air %s%% dan total skor %s!", w1, s1)
	end
	local w2 = string.match(raw, "^Crew slays The Abyssal Kraken and docks safely with (%d+)%% flooded hull!$")
	if w2 then
		return string.format("Kru mengalahkan Kraken dan sandar selamat dengan air %s%%!", w2)
	end
	local w3 = string.match(raw, "^Miracle docking! Vessel limps into port at (%d+)%% water!$")
	if w3 then
		return string.format("Hampir karam! Kapal nekat sandar saat air sudah %s%%!", w3)
	end
	local p1, d1 = string.match(raw, "^(.+) fumbled the Golden Chest (%d+)x before diving into the lifeboat!$")
	if p1 and d1 then
		return string.format("%s sempat menjatuhkan Peti Emas %sx sebelum lompat ke sekoci!", p1, d1)
	end
	local p2 = string.match(raw, "^(.+) shamelessly looted the Captain's Golden Chest %(%+150%) while abandoning ship!$")
	if p2 then
		return string.format("%s masih sempat bawa kabur Peti Emas Kapten (+150) saat kapal karam!", p2)
	end
	local sv, tc = string.match(raw, "^(%d+) of (%d+) sailors survived the Titanic plunge aboard the rescue lifeboat!$")
	if sv and tc then
		return string.format("%s dari %s kru berhasil selamat naik sekoci!", sv, tc)
	end
	local mHits = string.match(raw, "^(%d+) direct monster hits$")
	if mHits then
		return string.format("%s tembakan tepat ke monster", mHits)
	end
	local cRep = string.match(raw, "^(%d+) crises repaired$")
	if cRep then
		return string.format("%s kerusakan dibereskan", cRep)
	end
	local flg = string.match(raw, "^Flung (%d+) times on deck!$")
	if flg then
		return string.format("Terpental %s kali di dek!", flg)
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
