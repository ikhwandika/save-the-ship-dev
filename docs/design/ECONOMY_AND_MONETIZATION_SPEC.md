# SAVE THE SHIP! — Economy & Monetization Spec (Post-VS Track 2)

**Status:** `LOCKED DESIGN — IMPLEMENTATION GATED UNTIL VS-10 GO`  
**Activation Gate:** `MonetizationEnabled = false` during `VS-01`..`VS-10`. Activated only after **VS-10 Fun Gate PASS**, **DataStore Idempotency QA PASS**, and **Receipt Processing QA PASS**.  
**References:** [`GROWTH_AND_LIVEOPS_STRATEGY.md`](GROWTH_AND_LIVEOPS_STRATEGY.md), [`RoundAwardTracker.luau`](../../src/ServerScriptService/Services/RoundAwardTracker.luau)

---

## 1. Meta Currency (`Coins` / `Doubloons`) & Round Payout Formula

Players earn persistent **Coins** at the end of every voyage based on shared crew rating (`0★`–`3★`), `TotalScore` (Salvage + Kraken Bounty + Golden Chest), and Difficulty:

```text
CoinsEarned = math.floor(
    (StarBase + math.floor(TotalScore * 0.10)) * DifficultyMult * PlayerBoostMult
)
```

- **Star Base Payout:**
  - `0★` (`LOST CONTACT`): **25 Coins** *(pity reward so failed runs still progress)*
  - `1★` (`SURVIVED` / `PARTIAL_SAVE`): **100 Coins**
  - `2★` (`LOW DAMAGE`): **175 Coins**
  - `3★` (`PERFECT VOYAGE`): **250 Coins**
- **Score Bonus:** `+10%` of `TotalScore` (e.g., `300` score = `+30 Coins`).
- **Difficulty Multiplier:** `Normal = 1.0x` | `Hard = 1.25x` | `Sailor's Nightmare = 1.5x`.
- **Example (Normal, 2★, 200 Score):** `(175 + 20) * 1.0 = 195 Coins`.
- **Target Pacing:** First cosmetic purchase (`150–250 Coins`) achievable within **1–2 voyages**.

---

## 2. Coin Shop (F2P Progression)

- **Phase 1 Launch (Cosmetics-First):**
  - *Crew Hats & Outfits:* `150 – 800 Coins`
  - *3D Tool Skins (Hammer, Wrench, Extinguisher, Bucket):* `250 – 900 Coins`
  - *Slapstick Emotes:* `200 – 600 Coins`
  - *Ship Hull Skins & Custom Horns:* `500 – 2,000 Coins`
- **Future Tool Upgrades (Open / Deferred):**
  - Minor tiered tool perks (e.g., pump drain/bucket capacity/repair speed) remain **open** until tool/minigame progression is expanded in Track 2 so existing skill-based minigames are not disrupted prematurely.

---

## 3. Micro-Pricing Robux Suite (PvE Co-op)

> **Philosophy:** 100% PvE Co-op — paid perks should feel **satisfying and helpful** without needing strict e-sports balance, while preserving core gameplay tension (`1x` PONR rescue cap) and zero paid lootboxes/gacha.

### A. Gamepasses (`79 – 249 R$`)
| Gamepass | Price | Effect |
|---|---:|---|
| **Ship Skins & Custom Horn** | `79 R$` | Unlock exclusive ship cosmetics & custom horn audio |
| **2x Coins & Voyage XP** | `129 R$` | Permanent `2.0x` Coins & Voyage Pass XP multiplier |
| **Master Toolbelt** | `149 R$` | Carry `2` tools / faster repair & bilge efficiency + quicker brace recovery |
| **VIP Captain** | `249 R$` | Gold `[CAPTAIN]` tag, +25% Coins, extra emote/loadout slots, lobby VIP aura |
| **Private Chaos Modifiers** | `149 R$` | Custom chaos/difficulty toggles in Private / Party servers |

### B. Developer Products (`9 – 35 R$`, Repeatable)
| Product | Price | Effect & Guardrail |
|---|---:|---|
| **Chaos Trigger (Wave / Slippery Deck)** | `9 R$` | Fun slapstick trigger with `90s` server-side cooldown anti-spam |
| **Supply Drop Crate** | `15 R$` | Drops emergency patch/bucket/boost crate on deck for the whole crew |
| **Crew Revive / +15s PONR Rescue** | `19 R$` | Extends PONR countdown by `+15s` or revives downed crew (`max 1x per round`) |
| **Ship-Wide 2x Coin Party Boost** | `29 R$` | Grants `2x Coins` for everyone on the ship for the active voyage |
| **Voyage Pass Tier Skip (+1 Tier)** | `15 R$` | Advances 1 tier on the active Voyage Pass |
| **Starter Coin Pack (500 Coins)** | `35 R$` | Direct Coin bundle (zero lootboxes/RNG) |

### C. Seasonal Voyage Pass
- **Free Track:** Coins, basic hats, emotes, and ship decals earned via voyage completions + Daily/Weekly Crew Quests.
- **Premium Voyage Pass:** **`149 R$`** — unlocks exclusive seasonal ship skin, mythic tool skins, custom horn, and bonus Coins.

---

## 4. Security & Idempotency Rules (`RSK-11`)
- All `ProcessReceipt` handlers must store processed `PurchaseId` in DataStore (`UpdateAsync`) so duplicate Roblox retries never double-grant.
- All Coin payouts use `roundTxId` idempotency (`RoundAwardTracker`) to prevent replay exploits.
