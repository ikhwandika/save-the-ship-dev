# V2.5 Blender Asset Spec — 8 Rods + 25 Fish (Pilot 1+1 → Batch 33)

**Authority:** Locked V2.5 Roster (2026-12-25).  
**Rigging Contract (Verified Live from `VantaRod` & `Bass` in Roblox Studio):**
- **Axis Mapping (`export_yup=True`):** Blender `+Y` → Roblox `-Z` (Rod Tip / Fish Nose); Blender `-Y` → Roblox `+Z` (Rod Butt / Fish Tail); Blender `+Z` → Roblox `+Y` (Up / Dorsal); Blender `-Z` → Roblox `-Y` (Reel / Guides / Ventral); Blender `+X` → Roblox `+X`.
- **Bone Rest Pose:** Every bone `head = pos`, `tail = pos + (0, 0.1, 0)`, `roll = 0` (Identity local rotation). Max 4 vertex weights/vert, sum = `1.0`.
- **Rod Rig (`Assets.Fishing.Rods.<RodId>`):** `PrimaryPart = Rod` (`~7.3–8.5` stud), `Handle` at origin → `Grip`, `Spool`, `Crank`, `LineOut`, `Blank1..BlankN` (`^Blank(%d+)$`), `Guide1..5`, `TipRing`.
- **Fish Rig (`Assets.Fishing.Fish.<ModelName>`):** `PrimaryPart = Body`, `MODEL_LENGTH = 2.0` base studs (`Nose` at `+1.0 Y` → `Tail` at `-1.0 Y`), `Root` → `S1` → `S2` → `S3` → `S4` → `S5` → `S6` (plus `NOSE`/`MOUTH` for `Monster = true`).

---

## 1. Pilot V2.5 (1 Rod + 1 Fish — Must Pass Play Solo Before Batch)

| Type | Id / ModelName | Tier / Rarity | Spec Summary | Export Path |
| :--- | :--- | :--- | :--- | :--- |
| **Rod Pilot** | `DriftwoodRod` | Tier 1 (`0c`, S1) | Weathered driftwood blank (`7.34` stud), hemp rope grip, brass ferrules, wooden/brass spool & crank, 5 wire guides + `TipRing` (`VantaRod` `Blank1..20` rig) | `assets/blender/export/DriftwoodRod.glb` |
| **Fish Pilot** | `LanternSnapper` | Rare (`145c`, S1–2, `2.5–10 kg`) | `2.0` stud deep-sea snapper, `Swim = "fish"`, midnight-blue scales, cyan-gold bioluminescent spots & fin tips (`Bass` `Root→S1..S6` rig) | `assets/blender/export/LanternSnapper.glb` |

---

## 2. Full 8 New Rods (`RodCatalog.luau` Parity)

| Tier | Id | Price | MinSector | Rig Base | Visual Concept |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 1 ★ | `DriftwoodRod` | `0c` | 1 | `VantaRod` (`Blank1..20`) | Rustic driftwood blank, rope grip, brass reel |
| 2 | `BambooSkiffRod` | `350c` | 1 | `VantaRod` (`Blank1..20`) | Golden-tan bamboo segments, red maritime thread wraps |
| 4 | `MarinerBrassRod` | `1,600c` | 1 | `VantaRod` (`Blank1..20`) | Mahogany shaft, polished nautical brass rings, compass reel |
| 5 | `HarpoonCasterRod` | `3,200c` | 1 | `VantaRod` (`Blank1..20`) | Dark steel serrated harpoon shaft, heavy winch reel |
| 7 | `StormcallerRod` | `9,500c` | 1 | `SaturnRod` (`Blank1..11`) | Dark iron + copper coil wraps & glowing cyan lightning core |
| 8 | `CoralReefSovereign` | `14,500c` | 2 | `SaturnRod` (`Blank1..11`) | Red-teal coral shaft, golden pearl accents, shell rings |
| 9 | `AbyssalLanternRod` | `22,000c` | 2 | `SaturnRod` (`Blank1..11`) | Shipwreck iron frame + hanging bioluminescent angler lantern |
| 10 | `LeviathanBaneRod` | `35,000c` | 3 | `SaturnRod` (`Blank1..11`) | Sea-monster bone/fang + obsidian blade with cyan-void veins |

---

## 3. Full 25 New Fish (Completes 50-Species Roster with 25 Vanta Fish)

| # | DisplayName | Rarity | MinSector | `Swim` | Weight (kg) | BaseValue | Visual Concept |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 1 | Harbor Herring | Common | 1 | `fish` | `0.3–1.2` | `24c` | Sleek silver-blue schooling fish |
| 2 | Reef Bream | Common | 1 | `fish` | `0.5–2.0` | `30c` | Deep-bodied silver-gold bream, yellow fin trim |
| 3 | Saltwater Mullet | Common | 1 | `fish` | `0.8–3.2` | `34c` | Grey-green coastal mullet, forked tail |
| 4 | Red Snapper | Uncommon | 1 | `fish` | `1.5–7.5` | `58c` | Bright coral-red snapper, sharp yellow eyes |
| 5 | Barracuda | Uncommon | 1 | `stiff` | `3.0–14.0` | `68c` | Long torpedo-shaped predator, toothed jaw |
| 6 | Lionfish | Uncommon | 1 | `puff` | `0.6–2.4` | `76c` | Red-white banded spines, fanned pectoral fins |
| 7 | Moray Eel | Uncommon | 2 | `eel` | `4.0–16.0` | `84c` | Muscular dark-green eel, open jaw |
| 8 ★ | **Lantern Snapper** | Rare | 1 | `fish` | `2.5–10.0` | `145c` | Deep-blue snapper with cyan-gold bioluminescent spots |
| 9 | Goliath Grouper | Rare | 2 | `fish` | `12.0–45.0` | `165c` | Heavy spotted brown grouper, wide mouth |
| 10 | Electric Ray | Rare | 2 | `ray` | `6.0–22.0` | `175c` | Round dark-blue ray with glowing cyan bolt markings |
| 11 | Wreckage Triggerfish | Rare | 2 | `fish` | `2.0–8.5` | `155c` | Rust-and-gold striped reef triggerfish |
| 12 | Flying Gurnard | Rare | 1 | `ray` | `1.2–4.8` | `190c` | Wide wing-like pectoral fins with neon-blue edges |
| 13 | Coelacanth | Epic | 2 | `fish` | `25.0–85.0` | `310c` | Armored slate-blue ancient fish, lobed fins |
| 14 | Abyssal Oarfish | Epic | 2 | `serpent` | `40.0–160.0` | `360c` | Long silver ribbon body with crimson dorsal crest |
| 15 | Goblin Shark | Epic | 2 | `shark` | `60.0–210.0` | `410c` | Pale-pink deep-sea shark, elongated snout |
| 16 | Giant Reef Squid | Epic | 2 | `eel` | `35.0–140.0` | `430c` | Crimson-violet squid with glowing eyes & tentacles |
| 17 | Ocean Sunfish | Epic | 2 | `flat` | `120.0–450.0` | `445c` | Tall disc-shaped mola mola |
| 18 | Storm Marlin | Legendary | 2 | `stiff` | `90.0–320.0` | `720c` | Electric-blue marlin with sharp bill & storm stripes |
| 19 | Golden Sawfish | Legendary | 2 | `shark` | `110.0–380.0` | `840c` | Maritime bronze-gold sawfish |
| 20 | Abyssal Fangtooth | Legendary | 3 | `fish` | `45.0–160.0` | `960c` | Obsidian-black deep terror with glowing fangs |
| 21 | Phantom Sturgeon | Legendary | 3 | `stiff` | `140.0–480.0` | `1,080c` | Pale-blue spectral sturgeon with glowing scutes |
| 22 | Elder Megalodon | Mythic | 2 | `shark` | `1,200–4,500` | `2,100c` | Battle-scarred ancient shark with harpoon scars |
| 23 | Kraken Spawn | Mythic | 3 | `serpent` | `900–3,200` | `2,600c` | Glowing violet-crimson young Kraken |
| 24 | Crownless Mosasaurus | **Secret** | 2 | `shark` (`Monster`) | `35,000–70,000` | `5,200c` | Colossal spined marine reptile (`???` in Bestiary) |
| 25 | Abyssal Sovereign | **Secret** | 3 | `serpent` (`Monster`) | `55,000–95,000` | `6,500c` | Obsidian-cyan abyssal sea dragon (`???` in Bestiary) |
