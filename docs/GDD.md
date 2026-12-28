# BETWEEN BITES — Game Design Document (v1.0 — Locked)

> Single source of truth for design, layout, balance, and milestone scope. Every implementation task MUST read this file before changing scenes or gameplay code. Prototype assets currently in `brightsobright/diner-demo` (KayKit Restaurant / Space Base) are placeholders pending art reskin.

## 1. Pitch, Tone & Story
- **Genre:** Goofy, high-pressure, "friendship-ending" co-op cooking + portal monster-hunting + roguelike (mobile-first Android + PC, LAN co-op + solo).
- **Aesthetic (Target):** Occult-cozy ramshackle hearth (Howl's Moving Castle / Spirited Away / Adventure Time kitchen chaos). Lopsided patched-together diner, weathered wood, brass patches, crooked checkered rift tiles, duct-taped copper pipes, warm amber lanterns, wobbling floating stools, teal/magenta portal glow, comic ink outlines.
  - Seasonal skins swap visual presets only (`skin_palette.tres`, decals, ambient particles, music variant) without altering collisions or station coordinates.
- **Manager — Papa Guo:** Huge, softly unhinged, patched-together oddball wearing crooked reading glasses, a ruffled apron, and a tiny broom. (Surname echoes "pot".) He kidnaps misfits from across realms, genuinely mistakes them for his kids, and puts them to work in the family business like a loving, demanding Chinese dad. Comedy comes strictly from his parenting, priorities, and strange business logic — NEVER from exaggerated accents or broken grammar.
- **Opening Welcome Sequence (~35–40s, tap-to-skip):**
  1. Giant ladle scoops your cook out of their home realm mid-nap.
  2. Papa Guo peers over crooked glasses: *"Aiyo. So thin. Who's feeding you? Nobody. I can tell."*
  3. Places a steaming bowl in your hands: *"Eat first. Cry after."*
  4. On the family photo wall, your face is already taped in: *"See? Always been there."*
  5. *"Your cousin learned the knife in ONE day."* Lobs **ChefBBT** at the player with a live **CATCH** prompt (keep this interactive catch even on skip so players learn throwing immediately) and flips the sign to **OPEN**.
  6. *"You work hard, you eat well. You make mistake, we learn. You burn my kitchen... we learn outside."*
  7. *"Call me Ba."* ... *"Boss?"* *"BA."*
  - After Act 1 Stage 1, Papa Guo silently slides cut fruit across the bar.
- **Event Barks (Papa Guo):**
  - Burnt dish: *"It's fine. I'll eat it. Watch me eat it."*
  - Walk-out: *"They left hungry. From OUR house."*
  - Dazed cook: *"Sleeping at work? Five more minutes. No. Up."*
  - Great serve: *"Not bad. Your cousin did it faster. Have a dumpling."*
  - Dial yank: *"Stop playing with the door!"*

## 2. Run Structure & Modes
- **Demo Scope:** **2 Acts / 8 Stages total** (3 regular stages + 1 boss stage = **4 stages per act**; ~42–46 min total run, ~21 min per Act with Shop auto-saves).
- **Full Game Vision:** 3 Acts (+ Act 3 Brass Bakery & Molten Sugar-Quarry + Demon of Gluttony final boss pool), **Express Mode** (~15–20 min condensed 1-Act), and **Overtime / Endless**.
- **Reputation Stars (Lives):** Start with **5 Stars**.
  - Clean / Passable dish -> Stars unchanged.
  - Unacceptable dish or guest walk-out -> **-1 Star** (Boss failure: **-2 Stars**; cap max **1 Star lost per 20s** to prevent unfair walk-out cascades).
  - **0 Stars** -> *"Grounded in the Pantry"* (run ends; bank meta-currency for unlocks/skins).
- **Saves & Disconnects:** Auto-save at every Shop checkpoint (`run_state.json`). Solo pauses freely. On LAN disconnect, dropped guest temporarily becomes basic AI helper and carried items remain recoverable (placed on counter/floor, never deleted); rejoin restores control.

## 3. Spatial Diner Layout (Landscape Sketch + Handoff Triangle)
Landscape camera looking straight across an open bar (based on creator sketch rotated 90° counter-clockwise, fused with the Handoff Triangle). ZERO walls or tall dish racks blocking customers or order bubbles.

    [ TOP / BACK EDGE — THE HANDOFF TRIANGLE ]
    +------------------------------------------------------+
    |  [Mini-Fridge]  ( Drop Hatch )  (( PORTAL ))  [Dial] |
    +------------------------------------------------------+
         +--------------------------------------------+
         |   COOKING FLANK            COOKING FLANK   |
         |  [Board / Sink /           [Skillet / Pot /|
         |   Tenderizer]               Warm Prep]     |
         |     [Claw-D]   (Chef floor)   [ChefBBT]    |
         |                                  [J Mini]  |
         |   ========= PREPARING & PLATING BAR =======|  (2-plate Pass cap)
         +--------------------------------------------+
            [Guest 1]      [Guest 2]      [Guest 3]      [Empty Demon Stool]
                   BOTTOM EDGE — CUSTOMERS FACE UP

- **Bottom Edge:** Open customer zone facing UP into the bar, plus the **one permanently empty Demon Bar Stool** (gains a napkin, fork, or bib per accepted Demon deal).
- **Center (Horizontal):** Wide preparing and plating bar visible to customers; **2-plate Pass cap** prevents pre-cooking the entire shift.
- **Left & Right Flanks:** Curved cooking station counters framing chefs in a U-shape.
- **Top / Back Edge:** Circular freight **Portal** behind chefs with **Mini-Fridge**, **Drop Hatch**, and **Portal Dial** clustered within ~2 seconds of the door.
- **Pet Guide Pedestals:** Inside the chef floor loop for instant grab/throw access.

## 4. Core Gameplay Loop (Model C Hybrid)
- **Pre-Shift (~30s, doors closed):** Chalkboard manifest displays probable planets/creatures (not exact orders; warns ahead of Boss stages). Chop pantry staples, preheat pots, cook Field Meals, optional early scout raid, plus early-open bell.
- **Live Service (~4:00–4:45):**
  - *Opening Trickle (0:00–0:50):* 1–2 easier orders pulling largely from pre-shift/Fridge stock.
  - *Steady Ramp (0:50–2:15):* Overlap forces punchy 25–45s hunt expeditions.
  - *Dinner Peak (2:15–3:45):* Peak crowd + 1 random mid-shift twist (Planet Drift Storm, Escaped Crate, Walk-In Rush, Fridge Glitch; active from A1-S2+).
  - *"Last Orders!" Bell (~45s left):* Door shuts; clear remaining pinned tickets for Clean Sweep bonus -> Shop.
- **Boss Crash-In (~1:45 mark on A1-S4 & A2-S4):** Regular spawning pauses ~25s while seated guests stay. Lights flicker and a central **Banquet Ticket** drops.
- **Hospitality Tools:** Free Bread/Bar Tea (~25–35% patience refill once per guest, diminishing returns), table clearing/lamps, Manager's *"Distraction Talk"* bell on cooldown, **Dinner Bell Ping** (alerts hunter's screen to rush back without voice chat).

## 5. Portal Dial, Satchel, Drop Hatch & Freshness
- **Single Open Portal Rule:** Only **1 active planet** loaded at a time (placed off-camera inside the same scene during prototype/demo to avoid scene-sync bugs and minimize mobile RAM).
- **Portal Dial States & Anti-Trolling:** `NORMAL` -> `WARNING` (**4s airlock siren**; 7s with Lantern-Moth in kitchen) -> `LOCKED` (ejects remaining hunters dazed to return point, drops unsecured items).
  - Requires **2s hold** to turn; hunter sees *who* touched it; slap interrupts; **20s cooldown** after switch; locked during Boss-locked phases (unless Boss alters it); Orbital Drift never removes a planet needed for an open ticket or Boss.
- **Hunter Satchel:** **3 starter slots** (expandable via upgrades; small herbs stack ~3/slot; heavy carcasses take 2 slots and slow movement). **1 hunt yields ~2 portions**.
- **Drop Hatch Gamble:** Mid-hunt chute sends loot to kitchen receiving bin (and reverse-sends Field Meals). Chance-based loss risk tunable by item sturdiness and upgrades. **Fairness:** no two losses in a row; essential quest/boss ingredients bruise rather than vanish.
- **Freshness Split & Mini-Fridge:**
  - *Plated finished food* = **Arcade safe** (no cooling/decay timer).
  - *Raw hunted ingredients* = **Perishable during live shifts only** (paused between shifts): `Fresh -> Aging/Wilted -> Spoiled` (funk-loving/scavenger guests treat Spoiled as Clean!).
  - Starter **4-slot Mini-Fridge** slows decay; upgrades add shelves, Crisper Drawers, Deep Freeze (pauses decay; requires thawing), and Lockable Jars (post-demo neighbor-stink mechanic).

## 6. Combat = Butchery, Biomes & Field Meals
- **Controls:** Move + 3 buttons (`Primary Swing/Tool`, `Secondary/Throw`, `Dash/Dodge Roll`). Starting playtest baselines: Heavy Charger dies in **4 Blade hits**, player drops in **3 hits**, dash cooldown **1.5s**, mobile **soft auto-aim cone ~60°**.
- **4 Enemy Archetypes:** Heavy Charger, Skittish/Fleeing Gatherer, Hazard Spitter, Swarm/Opportunist (+ Alpha/Mini-Boss variants).
- **Tool Synergy:** Blade (clean unbruised fillets), Blunt (cracks armor / pre-tenderizes / bruises delicate cuts), Heat (sears / risks detonating volatile items), Frost/Damp (slows / slows spoilage), **Claw-D throw snip** (hitstop rare bonus organ).
- **0 HP Rule:** Never wipes the run. Blasts hunter back onto kitchen floor **dazed ~8s** (~2s if slapped awake; **3s immunity** on waking), dropping unsecured floor items or bruising 1 fragile satchel item.
- **Demo Biomes:** Act 1 = **Root-Cellar Swamp**; Act 2 adds **Sky-Salt Cliffs**. (Act 3 **Brass Bakery & Molten Sugar-Quarry** held for full game.)
- **Field Meals (1 buff slot default, expandable to 2):** Demo focuses on **Pungent Herb Biscuit** (Swamp toxin/spore resist) and **Dense Sticky Ration** (Sky-Salt gust/weight resist). Full pool adds Warm Spiced Broth, Chilled Citrus/Mint Tonic, Sugar-Glazed Trail Bite, and Smelly Scrap Bait (disgusts kitchen diners if dropped inside).

## 7. Culinary Engine, Active Mini-Verbs & Pet-Like Guides
- **7 Ingredient Properties** (demo simulates **Moisture** + **Funk** physically; other 5 serve as ticket tags): Moisture, Structure, Fat/Oil, Sugar/Starch, Stability, Funk/Hazard, Taste Profile.
- **5 Real Transformations:** Surface Browning (Maillard — blocked if wet), Sugar Caramelizing, Setting/Softening/Curing, Thickening/Emulsifying, Infusion/Extraction/Purging.
- **Living Quirky Ingredients:** Squirming jellies, giggling/rattling bulbs, spark-sneezing spice pods, drifting cloud-eggs, crackling star-sugar.
- **4 Cooking Mama-Style Active Mini-Verbs** (compact translucent **2–5s** radial/strip overlays near thumb/station — NEVER fullscreen blinders so players still see teammates, fires, and portal sirens):
  1. **Rhythm Chop / Crush** (tap on beat; Board, Mortar, Bell-Ring Tenderizer).
  2. **Directional Flick / Toss** (quick swipe up/across; Skillet, Wok, Lens-Beam Blister).
  3. **Hold & Release Sweet-Spot** (hold -> release in amber/green band; Fryer, Oven, Braiser, Cryo-Brine Dip).
  4. **Circular Stir / Grind** (swirl thumb; Stock Pot, Emulsifier, Drop Hatch crank).
  - *Demo rollout:* Start with **Rhythm Chop + Hold & Release** first, adding Flick & Stir progressively. Forgiving floor: missed timing = slower/Passable, never instant ash unless ignored/burnt.
- **Invented Methods:** Demo features **1** (**Bell-Ring Tenderizer**: seals tough/armored cuts under a brass bell; rhythm tap softens tissue). Full pool: Spin-Drum Clarifier, Cryo-Brine Dip, Vapor-Dome Infusion, Lens-Beam Blister, Fast-Starter Crock.
- **3 Expressive Pet-Like Guides** (physical creatures you pick up, carry, consult, and throw — matching-only cures + tactical sacrifice throws):
  - **Claw-D** *(Copper — Harvest/Planets/Butchery):* Chubby snip-crab / mantis cub with oversized brass shears. Cures trap/parasite/goo curses. **Throw:** snips rare bonus organ off weakened monster (gets pinched, sulks on cushion).
  - **J Mini** *(Cyan — Elements/Storage/Forecasts):* Squishy floating glowing lantern-puff / eyeball tadpole with tiny ears. Cures **probabilistic Warped Direction** & hallucination curses. **Throw:** extinguishes burning stoves (singed, dimmed, coughs smoke) or stabilizes Boss 2's Portal Dial.
  - **ChefBBT** *(Teal & Cream — Steps/Timing/Heat):* Round grumpy dumpling-bear / egg-sprite in a lopsided oversized chef toque tapping a tiny rolling pin. Cures jumbled orders / brainfreeze / frozen stations. **Throw:** belly-flop lid-slams a pan about to burn (~5s burn pause; returns soot-covered and muttering).
  - *Guide rules:* Throwing disables consultation until return; **5s** auto-respawn onto pedestal if unheld/out-of-bounds; slap knocks held guide loose; clear mood faces (sparkly ready vs. dizzy/sulking/singed/sooty). Normal mode requires physical stamping; optional **Casual Assist** toggle pre-pencils Tier-1 steps.

## 8. Anti-Memorization Dish Pools, Ticket Rail & Grading
- **Overlapping Customer Dish Pools:** Faces never guarantee a dish (even Shift 1 uses overlapping pairs: dishes A/B/C -> Moss Auntie A/B, Knight A/C, Wizard B/C). First 2 Shift 1 tickets are cookable from starting stock.
  - A1-S1: 3 total dishes, 2 per guest, 3 guest types, 0 traits, 1 stamp (**ChefBBT**).
  - A1-S2 to S3: 6 total dishes, 3–4 per guest, 4 guest types, 1-in-4 traits, 1 stamp.
  - Act 2: 10–12 total dishes, 5–6 per guest, 6 guest types, 1-in-2 traits, 2 stamps (3 reserved for Boss finales).
  - Modular look: ~19 layered sprites generate up to ~72 dish looks.
- **Shared Icon Language:** ~14 core ticket icons (5 transformations, 4 finishes, 5 traits) + ingredient silhouettes, reused identically across tickets, guides, stations, inventory, Boss requests, and reviews.
- **Sticky-Note Ticket Rail:** Guest portrait, patience rim, dish silhouette, blank guide stamp boxes (Claw-D copper, J Mini cyan, ChefBBT teal/cream). Tap -> translucent receipt strip with auto-ticking checkboxes; double-tap/pin -> 1-tap world focus highlight.
- **3-Tier Worst-Row-Wins Grading Table:**
  - **Clean:** Sweet-spot heat, tidy trim, fresh (or spoiled for funk-lovers), stamped -> Full pay + tips + streak advances (`1.0x -> 1.15x -> 1.3x -> 1.5x`).
  - **Passable:** Slightly off/undercooked (*"lukewarm"* redefined as undercooked since plated food never cools), sloppy trim, aging, missing stamp -> Reduced pay, streak **frozen** (not reset), Star kept.
  - **Unacceptable:** Raw hazard or burnt black, gland left in, spoiled (normal guest), wrong core dish -> Rejected, **-1 Star**, streak **reset**.

## 9. Demo Bosses & Demon of Gluttony
- **Act 1 Boss (A1-S4) — Loud Horned Critic ("Send It Back"):** Bull-horned flame-browed beast. Crashes in at ~1:45 (pauses regular spawns ~25s). 3 courses: Course 1 (~30s slaw, trim check), Course 2 (~60s seared boar, clean Blade hunt + Claw-D bonus), Course 3 (~45s hash, bellows flare burners answered by **ChefBBT** lid-slam). Rejects below Clean; 2 send-backs on a course = **-2 Stars**; 3 Clean courses = Critic Meter 100%, unlocks him as playable cook.
- **Act 2 Boss (A2-S4) — Riddle Beast (with Brass Banquet logistics):** Icon-only mystery ticket (decode via **J Mini**; any matching dish passes). Requires 1 preserved Fridge cut + 1 fresh Sky-Salt cut + Sticky Ration in a storm.
  - **Probabilistic Warped Direction Debuff:** ~35–50% flip chance per movement shift/glitch pulse for 2–3s windows (clearly telegraphed via spinning magenta/cyan eyes, inverted joystick ring flicker, *boop-glitch* chime). Teammate slaps/throws **J Mini** for instant cure + brief immunity; auto-expires in 10s.
  - Reaches for Portal Dial after a **3s warning** (**throw J Mini** onto Dial to stabilize).
- **Demon of Gluttony (Shadowed in Demo):** Stall appears after **A1-S2** and **A2-S2** + tempting boss shortcuts. Permanent curses for the run + hidden Hunger Meter visually signaled via the **empty bar stool** (adds napkin, fork, or bib per deal), missing pantry crumbs, mystery bite marks on review photos, and Rift Peddler remarks. (Act 3 candidate bosses: **Demon of Gluttony**, **Root-Cellar Bailiff**.)

## 10. Playable Species Kits (4 Demo Picks — No Hard Locks)
All essential mechanics remain playable by any species; kits give strategic flavor, never mandatory keys.
1. **Four-Armed Beetle (Drop Hatch / Logistics):** Passive: +1 light ingredient carry slot, operates station while holding. Active: *Rapid Transfer* (12s CD fast Hatch deposit/pickup). Comedy: overfull catches bounce off head.
2. **Marsh-Frog Scavenger (Fridge / Freshness / Guides):** Passive: slower carried spoilage, safe pungent handling, tongue-catches thrown guides. Active: *Belly Reserve* (eat aging/spoiled item for buff + knockback burp).
3. **Porcelain Teapot Construct (Field Meals / Support):** Passive: +1 extra Field Meal slot, heat resist, pours stored meal on teammate (wakes dazed). Active: *Emergency Pour* (steam blast pushes monsters, snuffs small fires, stabilizes hot stove). Whistles when hit.
4. **Lantern-Moth (Portal Dial / Scouting):** Passive: stretches airlock siren **4s -> 7s** while in kitchen, detects rare drops & hazards. Active: *Lantern Mark* (marks rare target through obstacles for bonus yield/tip). Drifts toward lit burners.
- *Post-demo backlog:* Cap-Folk, One Confused Human, Unlockable Loud Horned Critic.

## 11. Economy, Time-Budget Patience Formula & 8-Stage Scaling
- **Formula:** `P = (T_guides + T_hunt_weighted + T_prep + T_cook + T_walk) * M_buffer * M_archetype * M_mode`
  - `T_hunt_weighted`: ~14s stocked/amortized over 2 portions, ~28s fresh hunt, ~38s (+20s cross-planet tag) when forcing a live Dial switch.
  - `M_buffer`: ~1.75x (Act 1) -> ~1.55x (Act 2).
  - `M_mode`: 2p Normal = `1.00x`, Chaos = `0.92x`, **Solo + AI Bot = `1.25x` patience AND ~0.70–0.75x guest count**.
- **2-Player Baseline Table (10g base tip; upgrades ~50–70g, stations/Fridge ~80–120g, Star recovery 60g/120g/180g):**
  - A1-S1: 4:00 live | 5 guests (4 Solo) | max 2 tickets | 1 stamp (ChefBBT) | ~100s patience | ~60g | Board, Skillet, Fridge, Pass; Rift Peddler
  - A1-S2: 4:00 live | 6 guests (4–5 Solo) | max 3 | 1 stamp | ~95s | ~85g | Claw-D + Drop Hatch; Demon Stall #1
  - A1-S3: 4:00 live | 7 guests (5 Solo) | max 3 | 1 stamp | ~90s | ~115g | J Mini + Sink drying + Mid-shift twist
  - A1-S4: 4:30 live | 4 + Critic | max 3 + Boss | 3 courses (30/60/45s) | Boss timed | ~140g | Boss 1: Loud Horned Critic
  - A2-S1: 4:15 live | 7 guests (5 Solo) | max 3–4 | 2 stamps | ~90s (+20s) | ~135g | Sky-Salt Cliffs + Dial + Field Meals
  - A2-S2: 4:30 live | 8 guests (6 Solo) | max 4 | 2 stamps | ~88s (+20s) | ~170g | Bell-Ring Tenderizer + Twist; Demon Stall #2
  - A2-S3: 4:30 live | 9 guests (7 Solo) | max 4 | 2 stamps | ~85s (+20s) | ~215g | Full 2-planet mix + Drift Storm
  - A2-S4: 4:45 live | 5 + Riddle | max 4 + Boss | Boss mystery | Boss timed | End Demo | Boss 2: Riddle Beast + Scrapbook/Unlock
- **Shops:** Rift Peddler opens after Stages 1–7. RNG **broken builds** are intentionally enabled (countered by mechanical checks, not pure timer inflation).

## 12. Soft-Lock Safety Rules & Solo AI Bot
- Infinite free base pantry staples + **Ba's Congee** (pantry-only emergency comp, 2/shift, 0 tip, no Star loss).
- Every status effect expires in **10s**; waking from daze grants **3s immunity**.
- Simultaneous player clicks resolved host-authoritatively (zero item duplication/loss).
- **Solo AI Sous-Chef Bot** (4 commands): `Tend Kitchen`, `Prep Staples`, `Follow & Bonk` (auto-cures player curse after ~3s), `Quick-Fetch`. Bot NEVER dials, throws, composts, or uses the Drop Hatch unasked.

## 13. Grumble / BiteRank Review Screen
- Styled as a greasy parchment ticket pinned to a corkboard: bold star stamp, auto-snapped Shift Polaroid, zero-AI-cost deterministic `ShiftTelemetry` mad-lib templates, **3 personality tags in demo** (8 full game: Overly Dramatic, Passive-Aggressive Polite, Blunt/Tired, Weirdly Wholesome, Conspiracy/Paranoid, Gossip/Drama-Seeker, Nitpicky Hobbyist, Suspiciously Unfazed), **6-layer `SubViewport` Dish Snapshot (~256x256)**, pinnable Run Scrapbook.

## 14. Technical Foundation, Licensing & Android Safety (`brightsobright/diner-demo`)
- Godot 4.8 `gl_compatibility`, `display/window/handheld/orientation=4` (sensor landscape), `import/use_multiple_threads=false`.
- `Net` autoload (ENet port 7777 / `OfflineMultiplayerPeer` for Solo).
- `class_name DinerJoystick` in `scripts/virtual_joystick.gd` (NEVER `VirtualJoystick` — collides with Godot 4.8 native class).
- `assets/ui/kenney/.gdignore` preserved; `.godot/` and `.nomedia` ignored in `.gitignore`; `*.import` tracked.
- Verified CC0: KayKit Restaurant Bits, KayKit Space Base Bits, Kenney UI Pack (unused/ignored), PVFX Foundry 1.4.0, SpriteCanvas Fantasy Monsters (note: AI-generated per local license — disclose or replace before itch.io launch). Fonts (SIL OFL 1.1): Fredoka, Lilita One. Engine (MIT): Godot Engine. Unverified `[TODO]`: `assets/sprites/icons/` (32 PNGs), `assets/audio/` (77 SFX + 5 ambience).
- Android APK testing: build via GitHub Actions (`export_presets.cfg` with `INTERNET` permission enabled) for 2-phone LAN co-op.

## 15. Next Milestone — Proof-of-Fun 2-Phone Test Build (DO FIRST)
Validate that hunt + cook + mini-verb + throwable pet feels hilarious on **2 real Android phones** BEFORE building all 8 stages, Bosses, or art reskins.
- **KEEP:** Greybox/clean sketch layout (customers bottom, central horizontal bar, flanking cooking, top portal) + 1 planet off-camera in same scene + 1 Heavy Charger (~2 portions) + Board, Skillet, 2-plate Pass, 2 dishes + 1–2 compact *Cooking Mama* mini-verbs (Rhythm Chop + Hold-Release/Flick) + Portal Dial & Drop Hatch + pet-like **ChefBBT** (stamp, tweened-arc throw, catch, lid slam) + optional debug/test button for probabilistic Warped Direction + **J Mini** slap-cure + 5 Papa Guo barks + 2-phone LAN APK via GitHub Actions.
- **HOLD UNTIL FUN:** 8 stages, Bosses, Dual Shops, Demon, Fridge decay, Field Meals, Species kits, AI Bot, Review Screen, Act 2, seasonal skins, Voice SDK, final art reskin.
- **Pass Criteria:** 2 of 3 test pairs ask for another round AND someone throws a pet guide unprompted.
