# Feel Nahkoda Blueprint (VS-08 Part 1 — LOCKED)

> **Status:** Locked via `/grill-me` (3/3 decisions) — Awaiting Owner `GO`
> **Scope:** Fokus penuh pada **Feel Nahkoda** (sisa `VS-08` Settings/Accessibility/Analytics di-pause sesuai arahan Owner).

---

## 1. Blender 3D Bridge Props (`ReplicatedStorage.Assets.VS08`)

1. **`BridgeShipWheel`:** Roda kemudi kayu mahoni klasik dengan 8 jeruji berujung kuningan (*brass spokes*), hub pusat kuningan, dan tiang binnacle — `WheelRotor` berputar mulus `±220°` dengan pegas inersia mengikuti input belokan `A/D`.
2. **`EngineTelegraph`:** Tiang *Brass Engine Order Telegraph* klasik dengan dial skala & tuas pegangan (`TelegraphLever`) yang bergeser fisik ke 5 posisi (`REV / STOP / SLOW / CRUISE / FULL`) disertai SFX klik logam setiap perubahan throttle.

---

## 2. Dual-View Captain Cam (`1 - exp(-6 * dt)`)

- **Default — `Wide Bow Chase`:** Saat `VS02_IsHelmsman == true`, kamera smooth-blend ke atas Bridge menghadap haluan sehingga rintangan karang, peti Salvage, dan percabangan *Safe vs Risky* terlihat sangat jelas. Dilengkapi **Speed FOV (`66 -> 74`)** saat throttle `FULL`.
- **Toggle `[C]` / Tombol `VIEW` — `Bridge Cockpit`:** Sudut pandang di belakang bahu kapten menatap langsung **roda kemudi 3D berputar**, **tuas telegraph bergerak**, dan pemandangan laut lewat jendela kaca Bridge.
- Saat lepas kemudi → kamera kembali mulus ke kamera avatar normal (`FOV 70`).

---

## 3. Tactile Feedback, Animasi Kapten & Klakson Kapal (`HORN [H]`)

- **Animasi Kapten:** Avatar memainkan pose pegangan kemudi (`Anim_Brace_Hold` grip) saat memegang stir.
- **Klakson Kapal (`HORN [H]`):** Remote server-validated (cooldown `2.5s`) memutar `ship_horn` SFX ke semua kru + menyemburkan **uap putih tebal dari cerobong (*smokestack*)**!

---

## 4. Physical Chunky Stud `StarterGui.VS02_HelmHUD` — Split Ergonomic Ship Cockpit

Saat `VS02_IsHelmsman == true`, `VS05_ToolHUD` disembunyikan otomatis agar layar tengah-bawah 100% bersih dan nyaman untuk PC maupun Mobile:

```
                   [ VS02_RouteHUD (Top Center) ]
             [ HDG +00° • 12 KN • CRUISE (Top Pill) ]
                                  
                     (100% OPEN OCEAN / BOW VIEW)
                                  
 ┌────────────────────┐                                 ┌──────────────────────┐
 │  RUDDER ◄───●───►  │                                 │ [FULL]   ▲ FAST [W]  │
 │ [◄ PORT]  [STBD ►] │  [AUTO F][VIEW C][HORN H][EXIT] │ [CRUISE]             │
 └────────────────────┘                                 │ [SLOW]   ▼ SLOW [S]  │
   (Kiri Bawah: Steer)     (Tengah Bawah: Action Strip) │ [STOP] / [REV]       │
                                                        └──────────────────────┘
                                                          (Kanan Bawah: Gas)
```

- **Palet & Gaya:** Dark Navy (`#171928`) + border hitam tebal `3.5px` + aksen **Nautical Brass/Gold (`#F2B830`)** + 3D bottom lip + stud overlay (`FredokaOne`).
- **Kiri Bawah (`SteerDeck`):** Live **Rudder Bar** (`-45° .. +45°` jarum bergerak real-time) + 2 tombol besar Chunky Stud **`◀ LEFT [A]`** & **`RIGHT [D] ▶`**.
- **Kanan Bawah (`TelegraphDeck`):** **Continuous Draggable Throttle Lever + Boiler Heat Gauge**:
  - Tuas geser vertikal halus (drag pakai jari/mouse atau tahan `W`/`S`) dari **`REV (-100%)`** → **`STOP (0%)`** → **`CRUISE (100%)`** → zona merah-emas **`OVERDRIVE (130%, 22 stud/s!)`**.
  - Di samping tuas ada **Boiler Heat / Steam Pressure Meter (`0–100%`)** yang memanas & bergetar saat di zona `OVERDRIVE` (pitch suara `engine_hum` naik + uap cerobong makin deras). Jika dibiarkan menyentuh `100%` → **Engine Overheat / Fire** (risk-reward aktif bagi Nahkoda!).
  - Menarik tuas ke **`REV`** saat melaju kencang memicu pengereman keras (*Full Astern*) dengan semburan air buritan.
- **Tengah Bawah (`CaptainStrip`):** 4 pill kompak **`AUTO [F]`** | **`VIEW [C]`** | **`HORN [H]`** | **`LEAVE [X]`**.
- **Atas (`HeadingPill`, `Y = 66px`) & Captain Ship-Status Diagnostic Pill (`Y = 104px`):**
  - `HeadingPill`: Menampilkan `HDG ±XX° • XX KN • MODE` (cyan saat Autopilot, kedip oranye + sonar ping & arah hindar `◀/▶` saat karang `< 90 stud` di depan haluan!).
  - **`CaptainDiagBanner` (Kejelasan Mutlak untuk Pemain Baru):** Langsung menjelaskan *kenapa* kapal lambat/berhenti: `⚠ ENGINE BROKEN! SPEED -85% — REPAIR BOILER!`, `🐙 KRAKEN GRIPPING HULL! SHOOT MONSTER!`, `🌊 HEAVY FLOODING! PUMP & PATCH!`, atau `⏸ THROTTLE AT STOP — PUSH LEVER [W] TO SAIL!`.
- **Dynamic V-Shaped Ocean Wake & Reverse Foam:** 2 jejak buih putih V-shaped di buritan kapal yang melebar saat `CRUISE/OVERDRIVE` + semburan buih balik deras saat `REV` (*Full Astern*).

---

## 5. Ship & Character Physics Upgrade (`/game-feel` + `/roblox-physics`)

### A. Weighty Maritime Ship Physics (`ShipPhysicsRagdollService.luau` + `NavigationService.luau`)
- **Steering Momentum & Banking Heel (`±7.5°`):** Input belokan memiliki inersia halus + kapal miring *banking* mengikuti kecepatan saat belok di `FULL` speed.
- **Throttle Bow-Pitch:** Haluan terangkat halus (`+2.5°`) saat `FULL` speed, dan menukik ringan (`-2.0°`) saat mendadak `STOP / REV`.
- **Dynamic Storm Swell:** Ombak kapal otomatis membesar (`1.55x`) saat cuaca `Storm` / `AbyssalBoss` aktif + wake buih haluan & buritan menyesuaikan kecepatan.

### B. Alive Maritime Character Physics (`VS01ClientController.client.luau`)
- **Slope Gravity Drift:** Saat kemiringan kapal `> 10°`, karakter merasakan tarikan gravitasi lembut ke arah miring (mendaki lebih berat, menuruni lebih cepat — aman & terkontrol, tidak menembus dinding, nonaktif saat sedang memperbaiki atau di sekoci).
- **Dynamic Sea-Legs Lean:** `LowerTorso / RootJoint` condong otomatis melawan arah belok & goyangan kapal agar karakter terasa hidup menjaga keseimbangan.
- **Emergency Sprint `[Shift]` + Landing Splash:** Lari cepat (`21 stud/s`, FOV halus `70 -> 74`, nonaktif saat bawa *Golden Chest* atau ragdoll) + percikan debu/air saat mendarat dari lompatan.
