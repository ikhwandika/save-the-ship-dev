# SAVE THE SHIP! — Growth, Retention & LiveOps Strategy

**Status:** `DESIGN APPROVED (GDI-L5-Q01 .. Q08 LOCKED) — IMPLEMENTATION POST-VS`  
**GAME IMPLEMENTATION:** `NOT AUTHORIZED`  
**Source Decisions:** [`DESIGN_DECISION_REGISTER.md`](../registers/DESIGN_DECISION_REGISTER.md) (`GDI-L5-Q01` .. `GDI-L5-Q08`)

---

## 1. Discovery & Organic Viral Loop (`GDI-L5-Q01`)

- **Dual Engine:** Menggabungkan sinyal algoritma Roblox (**Friend-Driven Co-op / Play Together**) dengan konten video pendek organik (**Clip-Worthy Slapstick**).
- **In-Game Hooks:**
  - Bonus koin kosmetik saat berlayar bersama teman (*Friend Bonus*).
  - Tombol **Invite Friend** cepat yang mudah diakses di Social Dock Lobby.
  - **End-Screen Photo & Fun Slapstick Awards** (pose kru + gelar lucu) yang dirancang khusus agar mudah di-screenshot dan direkam untuk TikTok / YouTube Shorts / Reels.

---

## 2. First-5-Minute Onboarding & D1 Hook (`GDI-L5-Q02`)

- **Zero-Text-Wall Action Onboarding:** Tidak ada ruang tutorial wajib terpisah dan tidak ada dinding teks.
- **Target Flow (< 30 Detik ke Aksi):**
  1. Pemain masuk Social Dock Lobby → langsung melihat kapal/dermaga keberangkatan dan tombol Quick Join / Party (< 30 detik berangkat).
  2. Menit pertama pelayaran memicu **1 insiden pemanasan ringan** dengan **3D Hazard Icon** yang sangat jelas agar pemain belajar mini-game perbaikan sambil langsung bermain.

---

## 3. Multi-Place Lobby, Party & Rematch Architecture (`GDI-L5-Q03`)

- **Social Dock Lobby Place (Terpisah):** Menampung banyak pemain untuk bersosialisasi, memamerkan kosmetik/skin kapal, membentuk party, membuka toko/Voyage Pass (pasca-VS), dan masuk ke pelayaran tanpa harus menunggu kapal lain menyelesaikan ronde 10–15 menit.
- **Gameplay Place (`TeleportService` / `ReserveServer`):** Menjalankan 1 kapal (1–6 pemain) secara terisolasi demi performa mobile dan kestabilan fisika ragdoll.
- **Persistent Party & 1-Tap Rematch:** Kru tetap tergabung dalam party setelah ronde berakhir dan dapat langsung menekan **1-Tap "Sail Again!"** di Gameplay Place tanpa kembali ke lobby jika tidak ingin ganti kru.

---

## 4. Mid-to-Long-Term Retention (`GDI-L5-Q04`) — *Post-VS*

- **Daily / Weekly Crew Quests:** Misi organik berbasis aktivitas kru (menambal bocor, memompa air, bertahan saat listrik mati, evakuasi sekoci, bermain bersama teman).
- **Cosmetic Collection Catalog:** Koleksi topi/kostum kru, skin alat slapstick, emote ekspresif, dan skin/klakson kapal.
- **Voyage Pass (Season Track):** Jalur progres musiman gratis & premium yang terisi dari penyelesaian ronde dan quest.

---

## 5. Monetization Architecture (`GDI-L5-Q05` — Overrides `L2-Q13`) — *Post-VS*

> **Gate Mutlak:** `MonetizationEnabled = false` selama Vertical Slice. Seluruh produk monetisasi baru diaktifkan setelah **VS Fun Gate PASS**, **DataStore Idempotency QA PASS**, dan **Receipt Processing QA PASS**.

- **Prinsip Co-op Balanced P2W + Maximized Suite:** Karena game 100% PvE Co-op (bukan PvP), pemain gratis tetap **100% bisa menang tanpa membayar**, sementara produk berbayar memaksimalkan nilai sosial, penyelamatan darurat, ekspresi slapstick, dan kenyamanan.
- **Portofolio Gamepasses (Pasca-VS):**
  - *VIP Captain* (tag/badge, slot loadout ekstra, bonus lobby/koin)
  - *2x Coins / XP*
  - *Master Toolbelt* (keunggulan kapasitas/efisiensi alat yang seimbang)
  - *Ship Skins & Custom Ship Horn*
  - *Private Server / Custom Chaos Modifiers* (untuk grup teman & kreator konten)
- **Portofolio Developer Products (Repeatable, Pasca-VS):**
  - *Crew Revive / +15s PONR Rescue* (dibatasi 1x per ronde agar tidak merusak ketegangan)
  - *Supply Drop Crate* (paket bantuan yang dapat dipakai seluruh kru)
  - *Ship-Wide 2x Coin Party Boost* (menguntungkan satu kapal sekaligus)
  - *Cooldown-Capped Chaos Event Triggers* (mis. pemicu Rogue Wave / Slippery Deck dengan cooldown ketat anti-grief)
  - *Premium Voyage Pass + Tier Skips*
  - *Direct Tool Skins, Emote Bundles & Coin Packs* (zero paid lootbox/gacha demi kepatuhan regulasi Roblox regional)

---

## 6. LiveOps Update Cadence (`GDI-L5-Q06`)

- **Bi-Weekly (Tiap 2 Minggu):** Modular content drop (1 variasi bencana/cuaca baru, skin alat/emote, atau tuning balance berbasis data).
- **Monthly (Tiap Bulan):** Limited-Time Event tematik (contoh: *Rogue Storm Week*, *Double Coin Weekend*) untuk mendorong lonjakan CCU.
- **Seasonal (Tiap 2–3 Bulan):** Major Update (rute pelayaran baru, kapal baru, Season Voyage Pass baru).

---

## 7. Community Strategy (`GDI-L5-Q07`)

- **Roblox Group & Code Redeem:** Hadiah gabung Roblox Group resmi + fitur **Redeem Code** di Lobby untuk kode update, milestone CCU, dan promo ringan tanpa beban operasional Discord/program kreator penuh.

---

## 8. Analytics & LiveOps Telemetry (`GDI-L5-Q08`)

Instrumentasi penuh via **Roblox `AnalyticsService`** ke Creator Hub:
1. **Onboarding Funnel:** Join Lobby → Board Dock → Teleport Gameplay → Selesai Mini-Game Pertama → Selesai 1 Ronde Penuh.
2. **Balance & Pacing Telemetry:** Rasio Win vs Evacuation vs Sunk, durasi aktual ronde (target 10–15 menit), *quit rate* per menit, win rate Solo vs 2–6 pemain, dan penyebab kegagalan dominan.
3. **Device & Performance Telemetry:** Crash/disconnect rate dan FPS tier (PC vs Mobile Low-Settings).
4. **Economy & Monetization Telemetry (Pasca-VS):** Sumber & pengeluaran koin, konversi Voyage Pass, dan performa produk.
