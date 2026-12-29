# PUPUPOMPPU — High-Revenue Roblox Lobby & Monetization Playbook (`M11`)

> **Source of Truth for Lobby Conversion Design, Sculta 3D Landmarks & Ethical High-ARPDAU Monetization (2025–2026 Roblox Meta)**  
> Based on top-grossing Roblox Simulator / Pet-Collector / *Steal a Brainrot* / *Pet Simulator 99* / *Throw an Egg* lobbies AND a direct visual audit of our live Lobby screenshot (`M10`).

---

## 1. Honest Audit of Our Current Lobby (Why It Isn't Converting Yet)

From our live Lobby screenshot, 4 major revenue & retention blockers jump out immediately:

1. **Too Much Empty Flat Green Space:** The `520 × 240` valley has huge dead-air lawn gaps between Spawn, Patrik, the 3 small market booths, and the distant plots. Players spend 8–12 seconds walking across empty green tiles with zero visual curiosity or purchase hooks.
2. **Noisy White Polka-Dot Stepping Stones:** Scattered glowing white oval circles across the grass compete visually with actual interactive golden shop rings and look unfinished compared to crisp paved stone plazas + bordered walkways.
3. **Zero Physical 3D Monetization Touchpoints in First Sightline:** Right now all Gamepasses and offers live inside a left-side HUD menu. Top-grossing Roblox games put **irresistible physical 3D stations right in front of Spawn** so players walk up, inspect animated 3D eggs/pets/totems, and click organically!
4. **Missing Social Flex, FOMO & Retention Anchors:**
   - No **3D Starter Pack / Exclusive Egg Pedestal** near Spawn.
   - No **Social Server Boost Totem** (gifting `2x Server Luck` / `2x Server Cash` to the whole server is one of Roblox's highest-converting impulse buys!).
   - No **Visible VIP Lounge** (players buy VIP when they *physically see* a glowing golden VIP zone & VIPs flexing inside!).
   - No **3D Giant Leaderboards with Top-3 Player Avatar Statues** (massive status & whale retention driver!).
   - No **Physical 3D Daily Spin Wheel, 12-Step Playtime Gifts, or Pet Golden/Rainbow Fuse Machine** in the central plaza.

---

## 2. The 7-Pillar High-ARPDAU Lobby Blueprint

### Pillar 1 — Tight 10-Second Sightline Central Plaza (Zero Dead Air)
- Frame a **vibrant, stone-paved Central Plaza** (`radius ~52 studs`, anchored around Spawn & Standing Patrik) with crisp decorative borders, warm wooden lamp posts, colorful hanging pennant flags, stylized Sculta planters/bushes, and clean continuous flagstone paths leading directly to:
  - **North (`Z = 0..24`):** *HEIST & RUN ZONE* border, **Social Server Boost Totem**, and **Global Mythic Timer Arch**.
  - **Center (`Z = 65..118`):** **Standing Patrik**, **Starter Pack / Exclusive Egg 3D Pedestal**, **Physical 3D Daily Spin Wheel**, and **Free Group/Playtime Rewards Chest**.
  - **East & West Plaza Ring:** Upgraded **Shops** (`LEGS SHOP`, `TRAILS & GEAR SHOP`, `EGG INDEX`) + **Pet Golden/Rainbow Fuse Machine** + **Visible VIP Golden Lounge**.
  - **South Showcase (`Z = 152..172`):** **3 Giant 3D Leaderboards** (`TOP RICHEST`, `TOP ALTITUDE`, `TOP ROBUX SUPPORTERS`) with **Live Top-3 Avatar Statues** on Gold/Silver/Bronze Sculta podiums!

### Pillar 2 — 3D Starter Pack & Exclusive Egg Pedestal (First-Time Buyer Converter)
- **Pricing Sweet Spot:** `49–199 R$` converts 5×–10× better than expensive `800+ R$` passes for first-time buyers.
- **One-Time Starter Pack (`99 R$` — "75% OFF!"):** Bundles `1× OP Exclusive Brainrot/Creator Pet` + `15m 2x Jump Power` + `$2,500 Cash`. Displayed physically on a rotating Sculta pedestal next to Spawn AND via a small non-intrusive pulsing sidebar gift icon **after 60 seconds of play** (NEVER spam a full-screen popup at second 0!).
- **Anchor Pricing:** Show a premium **Ultimate Multiverse Bundle (`1,499 R$`)** at the top of the Robux Shop so `99–299 R$` packs feel like an unbeatable bargain.

### Pillar 3 — Social Server Boost Totem (`Developer Products` + Peer Pressure)
- Giant glowing **Sculta Boost Totem** right at the plaza entrance to the Jump/Run border:
  - **`2x Server Luck (15 min)` — `99 R$`** (boosts everyone's Rare/Brainrot/Creator/Cosmic egg odds!)
  - **`2x Server Cash (15 min)` — `149 R$`** (doubles every player's plot & pet cash!)
- **Why It Prints Robux:** Buying a Server Boost fires **golden fireworks + a server-wide banner** (`"🔥 [PlayerName] ACTIVATED 2x SERVER LUCK FOR EVERYONE!"`) and adds the buyer to the **Top Supporters Leaderboard**! Players love feeling like the server hero — and when a timer hits `00:30`, another player frequently chains the next boost!

### Pillar 4 — Visible 3D VIP Golden Lounge (Desire Through Visibility)
- Place a gleaming **Sculta Golden VIP Archway** with red velvet ropes right on the edge of the Central Plaza so EVERY player sees it constantly.
- **Inside VIP Lounge:**
  - Free **VIP Golden Chest** (claimable every 15 min for Bonus Cash + Luck Boost).
  - Exclusive **3x VIP Golden Dance Pad** (faster Jump Power training!).
  - VIP Golden Pet Showcase pedestal + `VIP` golden chat/overhead crown tag.
- **Zero-Friction Upgrade:** If a non-VIP touches the golden barrier, smoothly prompt the **VIP Gamepass** (never harshly kill/ragdoll them).

### Pillar 5 — 3D Giant Leaderboards + Top-3 Avatar Statues (Whale Retention)
- 3 tall studded/Sculta boards right in the plaza (`OrderedDataStore` refreshed every 60s):
  1. **TOP RICHEST (`$Cash`)**
  2. **HIGHEST SPACE JUMP (`BestAltitude`)**
  3. **TOP SERVER SUPPORTERS (`Robux Spent / Boosts Gifted`)**
- Above/in front of the boards stand **real 3D R15/R6 Avatar Statues** (`Players:CreateHumanoidModelFromUserId`) of #1 (Gold Crown Podium), #2 (Silver Podium), and #3 (Bronze Podium)!

### Pillar 6 — 12-Step Playtime Gifts + Free Group/Like Chest + Physical Spin Wheel
- **Engagement Payouts + Habit Loop:** 12 timed free Playtime Gifts (`1m, 3m, 5m, 8m, 12m, 18m, 25m, 35m, 45m, 60m, 75m, 90m`) rewarding Cash, Jump Power, Free Spins, and a **Festive / Brainrot / Creator Egg** at minute 45/90!
- **Physical 3D Daily Spin Wheel Stand** (Sculta wheel): 1 free spin every 24h (or Playtime milestone) + impulse Dev Products (`1 Extra Spin — 29 R$`, `5x Spin Pack — 99 R$`).

### Pillar 7 — 3D Pet Golden & Rainbow Fuse Machine + Ethical Non-P2W Rules
- **Pet Sink (`PetFuseMachine`):** Combine `5× same-rarity pets` → **`Golden Pet (2.5× Cash/s)`**, or `5× Golden pets` → **`Rainbow Pet (5.0× Cash/s)`**! Keeps players hatching hundreds of eggs and fuels incubator/slot demand (`+4 Pet Slots`, `2x Fast Hatch`).
- **Golden Ethics Rule (Protects F2P Retention & Viral Growth):**
  - **NEVER** sell Escape Highway PvP run-speed or unfair PvP invincibility for Robux! Keep the chase 100% skill-based so F2P players love playing, populate servers, and create the multiplayer ecosystem that paying players thrive in.
  - Every `DeveloperProduct` MUST use idempotent `MarketplaceService.ProcessReceipt` with persistent `ProcessedReceipts` DataStore deduplication (zero lost purchases on server crash!).

---

## 3. Mandatory Sculta 3D Landmark Pipeline

Every Lobby centerpiece in `M11` MUST be authored in **Sculta** (`assets/sculta/*.sculta` → `--strict` `WT=ok NM=0 B=0` → 4-view PNG preview → validated `assets/models/*.glb`) rather than primitive boxes:
1. `assets/sculta/starter_egg_pedestal.sculta` — Ornate beveled circular plinth with 4 glowing corner pillars & floating crown ring.
2. `assets/sculta/server_boost_totem.sculta` — Tall stacked carved Patrik/Lightning crystal totem with glowing energy rings.
3. `assets/sculta/vip_golden_arch.sculta` — Monumental beveled golden VIP archway with crown crest & velvet-rope stanchions.
4. `assets/sculta/pet_fuse_machine.sculta` — Sci-fi cartoon pet-combiner chamber with glass cylinder, twin pipes & giant top dial.
5. `assets/sculta/leaderboard_trophy_podium.sculta` — 3-step Gold/Silver/Bronze champion avatar podium with giant crown trophy.
6. `assets/sculta/gift_chest_stand.sculta` — Chunky beveled treasure chest with brass straps & star lock on a stone pedestal.
