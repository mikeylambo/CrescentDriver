# Crescent Driver — Vertical Slice Design Document

**Date:** 2026-12-04  
**Status:** Draft (pending user approval)  
**Target Engine:** Godot 4 (2.5D presentation on a strict 2D gameplay plane)  
**Animation Library:** Existing Mixamo `mixamorig` GLB (`exported-model.glb`, 250+ clips)

---

## 1. Intent & The Why

*Crescent Driver* is a fast-paced 2.5D kinetic action-platformer combining the clarity of *Classic Mega Man*, the aerial momentum of *Mega Man Zero*, and the stylized 2.5D presentation of *Mega Man 11*—built around one signature hook: **real-time right-stick energy drawing**.

Playtesting proved that **v0.5's generous, high-speed movement** is the heart of the game. Later experimental layers (v0.7's repeat nerfs, player-slowing slow-motion, arbitrary damage multipliers, and v0.8's Property Lab / Residual Energy) added friction and visual clutter before the core loop was even validated in-engine. This vertical slice strips the game back to **"less is more"**: crisp v0.5 feel, v0.6's clear Radial Burst/Shield split, kinetic momentum payoffs, and both **Hybrid** and **Raw** drawing modes—built directly in Godot 4 using a Mixamo-retargeted 2.5D pipeline so we can hit a high visual bar without hand-drawing sprite sheets.

---

## 2. Goals, Non-Goals, and Anti-Goals

### Goals
- **One polished Vertical Slice (Stage 1: Meridian Skyway):** 4–6 minutes of play, starting with a **1-screen Visual Benchmark Room** before expanding to 4 short sectors (combat intro, directional-shield overpass, vertical construct ascent, 2-phase boss).
- **Locked v0.5+ Feel:** Generous 8-way boosting, 2 air boosts, shield-boosting, responsive Hold-RT/Release-RT drawing, and zero-penalty quick-cast repeats.
- **Hybrid Primary + Raw Preserved:** Hybrid provides 5 unmistakable, readable shapes; Raw remains a live toggle for high-expression, energy-scaled custom strokes.
- **Hot-Swappable 2.5D Hero Pipeline:** Wire Godot 4 humanoid animation retargeting to `exported-model.glb` using a clean placeholder humanoid immediately, so the final Meshy hero `.glb` drops in later with zero gameplay/animation rework.
- **1-Day GPT Art Sprint Ready:** Define an exact 7-asset art shot list so the remaining ~1 day of GPT Plus produces durable production references and parallax layers.

### Non-Goals (Explicitly Deferred / Cut from Vertical Slice)
- **Energy Properties & Residual Energy** (Recursion, Division, Resonance, D-pad property switching).
- **v0.7 Penalties** (70% repeat damage nerf, player-slowing Focus Draw, arbitrary rock-paper-scissors damage multipliers).
- **Multi-stage campaign** (6 zones, 8 enemy archetypes, Boss Rush, Time Attack, Style Trials).
- **Personal Technique Library / Deckbuilding** (single last-drawn quick-cast slot is sufficient).
- **SFL Platform-Fighter Adaptation** (future bonus; must not distort this vertical slice's design).

### Anti-Goals
- Drawing feeling like a tedious tax or slowing down player movement.
- Enemies feeling like HP sponges solved by memorizing hidden damage multipliers instead of reading physical geometry.
- Dark, muddy, generic sci-fi corridor visuals that hide the character's dark charcoal bodysuit.

---

## 3. Constraints

- **Art Window:** ~1 day of GPT Plus remaining. Art generation must be tightly scoped to the vertical slice.
- **Meshy Credits:** Refresh timing is unknown. The Godot 4 project cannot block on Meshy; it must run end-to-end with a Mixamo-rigged placeholder humanoid and cel-shader immediately.
- **No Hand-Drawn Sprite Sheets:** The user prefers 3D/Mixamo animation over hand-authoring 2D sprites.
- **Primary Input:** DualShock 4 / standard dual-stick gamepad, with full mouse + keyboard fallback.

---

## 4. Approaches Considered

### Gameplay Direction
1. **Approach 1 — Kinetic Action-Platformer (*Momentum + Construct Mastery*):** Pure v0.5 feel + v0.6 radial burst, physical-problem enemies, zero-menu Driver Upgrades from bosses.
2. **Approach 2 — High-Speed Arena / Boss Gauntlet:** Compact combat rooms with parry-to-overcharge and aerial boost refreshes, minimal traversal.
3. **Approach 3 — Raw-First "Energy Sculptor" Platformer:** Arbitrary drawn shapes govern both combat physics and custom sloped terrain.

### Rendering Pipeline
- **Option A — 2.5D (Godot 4 + Mixamo GLB + Cel-Shading):** 3D models on a strict 2D gameplay plane (`Z = 0`), illustrated parallax backgrounds, zero hand-drawn sprites.
- **Option B — Pure HD 2D:** 2D sprite/cutout animation + layered 2D art, zero 3D rigging.

### Chosen Approach
**Approach 1 + Approach 2's Momentum Payoff + Approach 3's Raw Combat Expression, built with Option A (2.5D in Godot 4).**

- **Why:** It keeps Godot physics clean and fast to implement (no arbitrary player-drawn slope/ramp collision bugs), rewards aggressive play (Parry refuels energy; aerial Radial Burst / aerial KO refreshes +1 Air Boost), preserves Raw mode's energy-investment expression, and leverages the user's existing 250+ animation Mixamo GLB (`exported-model.glb`) to avoid hand-drawn sprites while approaching the *Mega Man 11* visual target.

---

## 5. Core Mechanics Specification (v0.5+ Locked Spec)

### Controls (Gamepad / Keyboard+Mouse)
| Action | Gamepad | Keyboard / Mouse |
|---|---|---|
| Move / Aim Boost | `LS` | `A / D` (+ `W / S` for boost) |
| Jump | `LB` (`L1`) | `Space` |
| Platform Drop | `LS Down + LB` | `S + Space` |
| 8-Way Boost (Free) | `RB` (`R1`) + `LS` | `Shift` + `WASD` |
| Draw Energy Shape | Hold `RT` (`R2`) + `RS` | Drag on pad / mouse |
| Cast Drawn Shape | Release `RT` (`R2`) | Release / `E` |
| Quick-Cast Repeat | Tap `RT` (`R2`) | Tap `E` |
| Guard / Timed Parry | `LT` (`L2`) | `Q` |
| Cancel Drawing | `B` (`Circle`) | `Esc` / Right-click |
| Toggle Hybrid / Raw | `Select` / HUD toggle | `Tab` |

### Movement & Momentum (v0.5 Baseline)
- **Free 8-Way Boost:** 0 energy cost, equal powered travel distance in all 8 directions, 0.19s duration, 0.36s cooldown, brief 0.15s horizontal momentum carry on exit.
- **Air Boosts:** 2 charges per airtime, refreshed on landing.
- **Shield-Boosting:** Preserved intentionally—boosting while a Pulse Ring shield is active maintains 100% boost velocity.
- **Boost I-Frames:** First 0.12s of boost grants invulnerability (generous enough to feel responsive without making guarding obsolete).
- **No Player-Slowing Focus Draw:** Player always moves at full speed while drawing.

### Defense & Momentum Payoff (v0.6 + Approach 2)
- **Pulse Ring Shield (1.7s):** Absorbs incoming projectiles and prevents melee contact damage **for free**. Takes priority over `LT` Guard (fixing v0.8's bug where holding `LT` drained energy while a Pulse Ring was active).
- **Timed Parry (`LT` tap within 0.22s of impact):**
  - Against **projectiles:** Reflects at high speed and restores **+15 Energy**.
  - Against **melee/contact hits** *(our call)*: Triggers knockback/brief stagger on Pursuers or clean deflection on Boss dive-dashes and restores **+15 Energy**.
- **Sustained Guard (holding `LT` past 0.22s):** Blocks projectiles and melee contact cleanly for 8 energy (if no Pulse Ring is active).
- **Aerial Momentum Refresh:** Landing an **aerial Radial Burst** on an enemy, or scoring a **mid-air enemy KO**, immediately restores **+1 Air Boost** (capped at 2).

### Energy Economy (v0.5 Baseline)
- **Pool & Regen:** Max energy `100`. Passive regeneration `18/sec` normally, `9/sec` while holding `LT` Guard (brief `0.5s` regen pause on guarded hits).
- **Hybrid Costs:** Piercing Line `12`, Clockwise/Reverse Crescent `16`, Arc Bridge `20`, Pulse Ring `25`.
- **Raw Costs:** Scales continuously with stroke length (`clamp(round(8 + length * 5), 9, 60)`).
- **Insufficient Energy:** Attempting to cast without enough energy cancels the cast cleanly with a brief HUD flash/audio cue (no partial casts).
- **Quick-Cast Repeat:** Works on both Hybrid and Raw strokes at the saved shape's normal energy cost and **100% base power** (no v0.7 nerf).

### Drawing & Combat (Hybrid + Raw)
- **Coordinate Space:** Drawing is **player-relative normalized pad space (`[-1, 1]`)** for both right-stick deflection and mouse dragging, so moving at full speed never distorts your stroke.
- **Fresh Ink Bonus:** Casting a freshly drawn stroke grants **+25% damage**, stronger knockback, and brighter cyan/gold impact VFX.
- **Single Unified Classifier (Godot):** Angular-sweep + geometry classifier (cleaning up the duplicated `analyze`/`analyzeStick` split from the v0.5 HTML prototype, while porting its exact thresholds, deadzone, and Forgiving/Balanced/Precise assist blending).
- **5 Hybrid Shapes:**
  1. **Piercing Line** (flick): Fast, aimed directional projectile (`650` u/s equivalent).
  2. **Clockwise Crescent** (partial CW sweep): Wide sweeping mid-range slash (`430` u/s equivalent).
  3. **Reverse Crescent** (partial CCW sweep): Boomerang arc that returns to the player, hitting shielded enemies from behind.
  4. **Pulse Ring** (full loop): Gold/white 360° **Radial Burst** with knockback + 1.7s cyan absorb shield.
  5. **Arc Bridge** (upward horizontal arc): Temporary 5s one-way platform spawned offset in front of and slightly above the hero (`+100` X facing, `-54` Y in 960×540 reference space).
- **Raw Mode (Live Toggle):**
  - Arbitrary open strokes fire forward along facing direction as custom-shaped projectiles (`430` u/s equivalent) whose energy cost, hitbox geometry, size, and damage scale directly with stroke length.
  - Closed loops trigger a scaled **Radial Burst + Shield**, and upward horizontal arcs still create **Arc Bridges** (fixing v0.8's omission so Raw players retain traversal).

---

## 6. Vertical Slice Content — Stage 1: Meridian Skyway

### Visual Direction
- **Theme:** Bright retro-futuristic optimism (*Meridian City*): sunlit azure sky, pearl-white curved elevated transitways, deep cobalt structural ribs, warm orange/cyan kinetic signage.
- **Readability Rule:** Bright, airy backgrounds + rim-lit cel-shader on the hero so his charcoal bodysuit, red accents, white armor, and cyan energy pop at gameplay scale.

### 4 Physical-Problem Enemies (No Arbitrary Multipliers)
1. **Pursuer Drone:** Fast ground/low-hover chaser in packs of 2–3. *Physical solution:* Pulse Ring radial burst + shield-boost through.
2. **Bulwark:** Armored unit with a **physical front energy shield** checked by **actual impact side** (not projectile velocity). *Physical solution:* Reverse Crescent hitting from behind, or 8-way boost past and strike its back.
3. **Skimmer:** High-altitude agile flyer that strafes above platforms. *Physical solution:* Aimed Piercing Line, or boost-chain up for an aerial strike + air-boost refresh.
4. **Marksman:** Elevated turret firing clearly telegraphed 3-shot volleys. *Physical solution:* `LT` Parry to reflect shots and bank +15 energy.

### Stage 1 Boss — *Vanguard Core* (2-Phase Kinetic Duel)
- **Phase 1 (100%–50% HP):** Alternates between telegraphed energy volleys (rewarding `LT` Parry for energy) and a directional front barrier sweep (rewarding Reverse Crescent flanking or boosting over).
- **Phase 2 (50%–0% HP):** Adds high-speed aerial dive-dashes and spawns Pursuer drones (rewarding aerial Radial Bursts + Air-Boost chaining to stay airborne).
- **Boss Reward (Driver Upgrade):** **Wall-Bounce Line** (Piercing Lines ricochet once off solid terrain/walls) — a permanent, zero-menu upgrade demonstrating post-boss progression without a weapon-switching menu.

### Stage Flow, Failure Rules & Post-Boss Loop
1. **Milestone 1 — Visual Benchmark Room:** One complete, playable screen of Meridian Skyway (hero at scale, 1 Bulwark + 1 Marksman, 3 platform elevations, cel-shaded lighting, parallax sky/city, energy construct VFX, HUD). **Does not block on the GPT art sprint** *(our call)*: ships first with cel-shaded procedural 3D stand-ins and a sunlit sky gradient, with clean slots ready to drop in the GPT parallax layers and reference-matched textures.
2. **Milestone 2 — 4-Sector Vertical Slice:**
   - *Sector 1:* Entry Skyway (Pursuers + movement warm-up)
   - *Sector 2:* Bulwark Overpass (Bulwarks + Skimmers + Marksmen)
   - *Sector 3:* Vertical Relay Ascent (platforming, 8-way boost chaining, Arc Bridge traversal)
   - *Sector 4:* Boss Deck (*Vanguard Core* 2-phase encounter)
3. **Failure & Respawn Rules** *(our call)*:
   - **Per-sector checkpoints:** Depleting Integrity restarts the current sector immediately with full Integrity and Energy (preserving fast retry flow).
   - **Pit-falls (Sector 3):** Instant respawn on the last safe grounded ledge with `-15` Integrity (no frustrating instant-KO).
4. **Post-Boss Upgrade Loop** *(our call)*:
   - Defeating *Vanguard Core* unlocks **Wall-Bounce Line** in session state and presents a clean Victory overlay with **"Replay Meridian with Upgrade"** and **"Test in Benchmark Room"** buttons so the player can immediately feel the upgrade in action.

---

## 7. Godot 4 Technical & Animation Architecture

- **Strict 2D Gameplay Plane:** Gameplay physics and hitboxes operate in `X/Y` at `Z = 0` (`CharacterBody3D` locked to Z-axis, or 2D physics synchronized to a 3D visual root — builder's choice, provided collision is strictly planar and deterministic).
- **3D Asset Pipeline (Zero Meshy Blocker):**
  - **Hero:** `exported-model.glb` (copied into `res://assets/animations/exported-model.glb`) is **skeleton-only (`mixamorig`, 0 meshes, 250+ clips)**. For Milestone 1, attach a clean cel-shaded Mixamo-rigged placeholder humanoid (e.g., procedural mannequin or Mixamo Y-Bot rigged to `mixamorig` + Godot `SkeletonProfileHumanoid` retargeting) so the final Meshy hero `.glb` hot-swaps in later with zero code changes.
  - **Root-Motion Stripping:** Clips ending in `_RM` (such as `Shield_Dash_RM`) must have root-motion position tracks stripped/ignored on import so `CharacterBody` remains the sole source of movement physics.
  - **Enemies, Boss & Platforms** *(our call)*: Built directly as **cel-shaded 3D modular/procedural meshes** in Godot/Blender using the GPT reference sheets (no Meshy credits spent on enemies or props).
  - **Backgrounds:** Layered 2D parallax planes in 3D space (`Sprite3D` / textured quads at staggered `-Z` depths) receiving the GPT Meridian Skyway parallax art.
- **v0.5 Reference Constants:** The verified v0.5 HTML prototype will be archived under `docs/prototypes/crescent-driver-v0.5.html` as the canonical constant reference (`BOOST_SPEED=750`, `BOOST_TIME=0.19`, `CARRY_TIME=0.15`, `AIR_MAX=2`, gravity `1450`, jump `-560`, run `290`, angular-sweep classifier thresholds).
- **Camera:** Low-FOV perspective (`20°–30°`) or orthographic 3D camera tuned for clear foreground/midground/background depth separation.
- **Mixamo Animation Mapping (`exported-model.glb`):**
  - Idle → `Idle_A`
  - Run → `Run_Anime`
  - Jump / Air / Land → `Jump_Start`, `Jump_air`, `Jump_Land`
  - 8-Way Boost → `Flying_Forward_Super` (rotated along boost vector)
  - Shield-Boost → `Shield_Dash_RM` (root motion stripped)
  - Drawing (Hold RT) → `Spell_Simple_Enter` / `Spell_Simple_Idle`
  - Cast / Quick-Cast → `Spell_Simple_Shoot`
  - Radial Burst → `Power_Burst`
  - Guard / Parry → `Defend`
  - Hurt / KO / Victory → `Hit_Knockback`, `Death_A`, `Victory_Fist_Pump`
- **Procedural Energy VFX:** Drawn strokes render as glowing 3D ribbons/meshes (`ImmediateMesh` / `MeshInstance3D` with additive unshaded cyan/gold shader + particle sparks) so both Hybrid and Raw shapes look crisp in 2.5D.

---

## 8. 1-Day GPT Plus Art Shot List (7 High-Leverage Assets)

Instead of 45 scattered sheets, focus the remaining GPT Plus day strictly on these **7 outputs**:
1. **Hero Production Sheet V1.1 (Meshy-Ready Fix):** Clean orthographic Front/Side/Back A-pose fixing the asymmetric right-forearm Pulse Ring and locking crescent-crest placement so Meshy/Blender gets an unambiguous reference.
2. **Meridian Skyway Target Screenshot (16:9):** One "Mega Man 11"-quality in-game visual target showing hero scale, cel-shaded lighting, HUD, foreground rails, mid-ground platforms, and bright sky cityscape.
3. **Parallax Background Layers (2–3 wide sheets):** Far sky/clouds + mid-distance Meridian curved transit towers (cleanly separable for Godot 2.5D depth planes).
4. **Modular Platform & Architecture Kit Sheet:** 4–6 reusable Meridian platform tiles, curved support ribs, railings, and orange/cyan energy accents (for quick Blender/Godot blockout).
5. **4-Enemy Lineup Sheet (Side-View + 3/4):** Pursuer, Bulwark (with clear physical front shield), Skimmer, and Marksman sharing Meridian's sleek white/cobalt/crimson mechanical language.
6. **Boss Sheet — *Vanguard Core*:** Distinct silhouette with visible directional barrier module and Phase 2 overdrive glow.
7. **Combat VFX & HUD Style Sheet:** Reference for cyan crescent slashes, gold/white Radial Burst shockwave, cyan Pulse Ring shield, Fresh Ink glow, and sleek minimal HUD bars (Integrity, Energy, 2 Air Boost pips, live RS shape indicator).

---

## 9. Left to the Builder

- Exact Godot world-unit scale (pixels-to-meters conversion) and camera FOV tuning.
- Specific cel-shader / outline shader implementation details (spatial toon shader + rim light).
- Exact enemy HP, projectile speed, and boss attack cadence curves (tuned during playtesting).
- Placeholder SFX generation / audio bus setup.
- Whether to also emit a quick standalone v0.5+ HTML reference patch or port directly to Godot 4 first (decided during implementation planning).
