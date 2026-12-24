# Crescent Driver
## Game Design & Build Handoff Document

**Version:** 1.0  
**Status:** Production-Ready (Pending Final Sign-Off)  
**Last Updated:** 2026-12-04  
**Primary Platform:** PC / Mac (Gamepad-First; KBM Supported)  
**Engine / Stack:** Godot 4.x (GDScript, 2.5D presentation on a strict 2D gameplay plane)  
**Base Repo:** `https://github.com/mikeylambo/CrescentDriver` (lifting Game OS, menus, checkpoints, room transitions, and ability flags from `GODOT_2D_Platformer_Metroidvania_Template.zip`, plus Mixamo animation library `exported-model.glb`)  
**Universe:** Standalone (future SFL crossover compatible, never SFL-constrained)

**Purpose:** This document is the source of truth for *Crescent Driver*'s intended player experience, systems, content, presentation, and completion criteria.

If implementation details conflict with the intended player experience, preserve the player experience unless a documented technical constraint prevents it.

---

## 0. Executive Summary

### One-Sentence Pitch
> A fast-paced 2.5D kinetic action-platformer where players draw their own energy attacks and physical constructs in real time with the right analog stick, mastering 8-way boost momentum to challenge and reconcile four rival siblings who have locked a bright retro-futuristic city into rigid geometric rules.

**Tagline:** *DRAW THE ATTACK. MASTER THE MOMENTUM.*

### Player Fantasy
The player should feel like an agile, improvisational prodigy gliding through sunlit skylines—sketching glowing crescents, ricochet beams, and mid-air bridges on the fly, parrying hostile volleys with calm precision, and turning sheer momentum into creative mastery.

### Core Experience
The game is fundamentally about:
1. **Authored Geometry in Real Time:** Drawing energy shapes with `RS` (Hybrid shapes for crisp muscle memory; Raw mode for high-energy freeform expression).
2. **Liberating 8-Way Kinetic Momentum:** Free 8-way boosting, 2 air boosts, shield-boosting through fire, and aerial boost refreshes on bold plays.
3. **Growth Through Discipline & Restraint:** Meeting rigid, prideful sibling rivals not with blind spam, but with calm timing (`LT` Parry), intentional creation (Fresh Ink), and building paths as well as breaking barriers.

The player should spend most of their time flowing seamlessly between running, 8-way boosting, sketching attacks/constructs mid-air, and parrying incoming threats to fuel bigger creations.

### The Bet
> *Does real-time right-stick shape drawing combined with free 8-way boosting feel effortless, expressive, and exhilarating during high-speed 2D action-platforming?*

Phase 0 of the Build Order (§40) exists to answer this question in Godot 4 before expanding content.

### Competitive Position
| | Closest existing game | How we differ |
|---|---|---|
| Verb | *The Wonderful 101* / *Ōkami* (shape drawing) | Continuous, unpaused, player-relative `RS` drawing fused with high-speed 8-way air boosting |
| Payoff | *Mega Man Zero* / *Mega Man 11* (boss weapons) | No weapon-swapping menus—defeating rival siblings unlocks geometric behaviors & Construct Overdrive for your own drawings |
| Space / structure | *Classic Mega Man* (elemental robot masters) | Bright retro-futuristic city districts governed by 4 rival siblings, color psychology, and kinetic geometry leading to the Skylight Engine finale |

### Target Experience
- **Session length:** 15–30 minutes (full campaign ~90–120 minutes; high replayability via Time Attack, Style Trials, Boss Rush, Challenge Rooms)
- **Players:** 1 (Single-player)
- **Perspective:** 2.5D side-scrolling (strict 2D gameplay plane `Z = 0`, 3D cel-shaded models & layered parallax depth)
- **Genre:** Kinetic Action-Platformer
- **Audience:** Fans of *Classic Mega Man*, *Mega Man Zero*, *Viewtiful Joe*, *Celeste*, and stylish skill-expression action games
- **Complexity:** Midcore (easy to pick up with Hybrid + Forgiving assist; extremely high skill ceiling with Raw mode, Parrying, and Construct chaining)
- **Primary input:** DualShock 4 / Standard Dual-Stick Gamepad (full Keyboard + Mouse supported)

---

## 1. Design Pillars

### Pillar 1 — Expression
- **Meaning:** Players author, modify, and reuse their own energy attacks and constructs on the fly.
- **Player consequence:** Two skilled players look visibly different in combat—one favors crisp Hybrid bank-shots and quick-casts; another invests big energy into sweeping Raw geometry.
- **Reject features that:** Force menu-pausing to swap weapons, punish quick-cast repeats with damage nerfs, or lock combat into one "correct" shape per enemy.

### Pillar 2 — Momentum
- **Meaning:** Movement is generous, fast, and liberating—never a resource tax.
- **Player consequence:** Players chain jumps, 8-way boosts, shield-boosts, and Arc Bridges into fluid aerial routes.
- **Reject features that:** Drain energy on standard boosts, slow player movement while drawing, or trap players in long animation locks.

### Pillar 3 — Geometry
- **Meaning:** Drawn shapes interact physically with enemies and environments—both as weapons and as temporary terrain.
- **Player consequence:** Players read physical problems (directional shields, high perches, angled reflectors) and invent geometric solutions.
- **Reject features that:** Use arbitrary hidden damage multipliers instead of physical/behavioral enemy traits.

### Pillar 4 — Mastery & Growth
- **Meaning:** Mechanical skill, calm defensive timing, and intentional craft outweigh stat grinding—mirroring Crescent's personal growth from impulsive talent to disciplined mastery.
- **Player consequence:** Parrying restores energy; Fresh Ink rewards deliberate drawing; bosses adapt to habits between phases by changing the *problem*, never the damage formula.
- **Reject features that:** Add RPG stat trees, procedural grind, or unavoidable/untelegraphed attacks.

### Design Laws
1. **Movement is freedom; energy is expression.** Standard 8-way boosts are always free; energy fuels shapes and constructs.
2. **Reward craft, never punish convenience.** Quick-cast repeats deal 100% base damage; fresh draws earn a +25% Fresh Ink bonus.
3. **Physical geometry over hidden math.** An enemy's front shield physically blocks impacts on its front side; no arbitrary rock-paper-scissors multipliers.
4. **Every threat is telegraphed in shape and motion first.** Color supports readability; silhouette and windup carry it.
5. **No AI-generic naming or muddy palettes.** Bright retro-optimism, bold color psychology, and grounded civic/human names.
6. **Verified, not reported.** A milestone exists only when proven in a running Godot 4 build.

---

## 2. Anti-Pillars
The game should not become:
- **A drawing minigame that interrupts combat** (no paused canvas, no player-slowing Focus Draw).
- **A weapon-menu collector** (no 8-slot weapon wheel or deckbuilding UI).
- **A punitive timing-only slog** (Parry is a rewarding high-skill fuel source, not the only way to survive).
- **Dark, grimdark, or generic sci-fi** (no dark lab corridors, no words like *Null, Vector, Warden, Protocol, Apex, Vanguard*).
- **Over-scoped before the slice sings** (4 tight siblings + 1 Skylight Engine finale; zero filler properties).

---

## 3. Reference DNA

| Reference | Take | Do Not Take |
|---|---|---|
| *Classic Mega Man* | Iconic readability, bold silhouette, memorable stage identities, boss-to-power loop | Stiff movement, rigid weapon-menu rock-paper-scissors |
| *Mega Man Zero* | Fluid dash-jump momentum, snappy aerial combat, mechanical mastery | Punishing rank-anxiety or cryptic story tone |
| *Mega Man 11* | 2.5D visual polish, crisp depth separation, expressive cel-shaded 3D on a strict 2D plane | Slow turret-stop pacing |
| *Viewtiful Joe* / *Hi-Fi Rush* | Stylish high-energy color, kinetic feedback, upbeat personality | QTEs or mandatory rhythm-lock |
| *The Wonderful 101* | Right-stick shape drawing as weapon authorship | Clunky camera or unassisted stick frustration |

### Reference Weighting
- *Classic Mega Man* & *Mega Man 11* (clarity & 2.5D presentation): 35%
- *Mega Man Zero* (kinetic feel & skill ceiling): 30%
- Original direction (real-time RS drawing, Construct utility, color-psychology sibling rivalry): 35%

### Calibration Data
Canonical v0.5 mechanical constants are archived in `docs/prototypes/crescent-driver-v0.5.html` (`RUN=290`, `JUMP=-560`, `GRAVITY=1450`, `BOOST_SPEED=750`, `BOOST_TIME=0.19s`, `BOOST_COOLDOWN=0.36s`, `CARRY_TIME=0.15s`, `AIR_BOOSTS=2`, `ENERGY_MAX=100`, `ENERGY_REGEN=18/s`). Target the **exact snappy feel** of v0.5 in Godot world units (e.g., `100px = 1m` or `64px = 1m`), preserving the ratios while tuning for 2.5D camera framing.

---

## 4. Core Loop

### Moment-to-Moment Loop
`Move / 8-Way Boost` → `Read Physical Threat` → `Draw Shape (RT + RS) or Quick-Cast (Tap RT)` → `Parry / Shield-Boost to Sustain Momentum & Energy` → `Aerial KO / Construct Reset` → `REPEAT`

### Mission / Stage Loop
1. Enter a Sibling's district with its distinct **color palette** and **geometric world rule**.
2. Traverse 3 handcrafted sectors mixing combat encounters and boost/construct platforming.
3. Confront the Sibling Rival in a 2-phase adaptive duel that demonstrates their geometric rule.
4. Reconcile the Sibling and unlock their **Kinetic Rule** (or **Construct Overdrive**), expanding Crescent's creative vocabulary for remaining districts and the Skylight Engine finale.

### Session Loop
Enter District → Master Movement & Shapes → Defeat Sibling → Unlock New Geometric Capability → Experiment in Driver Lab / Next District → Chase Faster Times or Higher Style Ranks.

### Long-Term Loop
Story Mode (4 Siblings → Skylight Engine Finale) → Mastery Modes (Time Attack, Style Trials, Challenge Rooms, Boss Rush, Driver Lab).

### Fiction ↔ Mechanics Map
| Mechanic / Mode | Fiction & Thematic Meaning |
|---|---|
| **Crescent Driver (Pulse Ring)** | Unshackled experimental wrist-ring; Crescent literally *draws his own rules* instead of using prefabricated family blueprints |
| **Hollow-Ring Boots (8-Way Boost)** | Kinetic freedom—moving across the city's skylines without being locked to rigid transit rails |
| **`LT` Timed Parry (+15 Energy)** | *Meekness (strength under control)*—calmly receiving hostility and turning it into creative fuel |
| **Fresh Ink (+25% Power) & Raw Mode** | *Intentional Stewardship*—deliberate craft bears richer fruit than thoughtless repetition |
| **Arc Bridge / Construct Overdrive** | *Building up, not just tearing down*—the same energy that fights also creates paths forward |
| **4 Sibling Rivals (Color Psychology)** | *Luke 15 / Elder Brother parallel*—each sibling twisted a real virtue (Discipline, Diligence, Stewardship, Responsibility) into control; beating them reconciles the family rather than destroying them |
| **The Skylight Engine (Finale)** | The sunlit civic heart the family built together, overloaded by their four rigid systems clashing—requiring both Hybrid precision and freeform Raw drawing to steady |

---

## 5. Player Goals

### Immediate Goals
- Keep moving with 8-way boosts and aerial resets.
- Choose the right shape (or custom Raw stroke) for each physical obstacle.
- Time `LT` Parries on telegraphed attacks to stay flooded with energy.

### Mission Goal
Clear all sectors of a Sibling's district, defeat the Sibling Rival in their 2-phase duel, and unlock their geometric upgrade—ultimately steadying the Skylight Engine in the Finale.

### Secondary Goals
- Style Trials (S-Rank via Fresh Ink variety, parries, aerial chains, low damage).
- Time Attack par times per district.
- Optional high-altitude Challenge Routes reachable via Arc Bridge / Construct chaining.

### Long-Term Goals
Complete Story Mode, master Raw Mode, clear Boss Rush and Challenge Rooms.

---

## 6. Game Rules

- **Win:** Clear a district's Boss Deck (Story Mode), stabilize the Skylight Engine (Campaign Win), or beat par time/score (Time Attack / Style Trials).
- **Loss / Failure:** Integrity reaches `0` → immediate respawn at the start of the current sector with full Integrity (`100`) and Energy (`100`).
- **Pit-Falls:** Falling below kill plane → instant respawn on last safe grounded ledge with `-15` Integrity (no cheap instant-death unless Integrity hits `0`).
- **Rule Budget:** 5 core Hybrid shapes, 1 free 8-way boost (2 air charges), 1 energy pool (`100`), 1 defensive trigger (`LT` tap = Parry, hold = Guard).

---

## 7. Player Verbs

| Verb | Input (Gamepad) | Function | Commitment | Major Interaction |
|---|---|---|---|---|
| Move | `LS` | Ground/air horizontal control | Low | Platform drop (`LS Down + LB`) |
| Jump | `LB` (`L1`) | Fixed-height jump (v0.5) + coyote/buffer | Low | Refreshes air boosts on landing |
| 8-Way Boost | `RB` (`R1`) + `LS` | Free high-speed directional burst | Low (0.19s) | Preserves velocity during Shield-Boost; 2 air charges |
| Draw Shape | Hold `RT` (`R2`) + `RS` | Sketch Hybrid or Raw geometry | Medium | Full-speed movement preserved; `B` cancels |
| Cast / Quick-Cast | Release `RT` / Tap `RT` | Fire fresh shape (+25% Fresh Ink) or repeat last (100%) | Low | Consumes Energy (`12–25` Hybrid; `9–60` Raw) |
| Guard / Parry | Hold `LT` / Tap `LT` | Block (8 energy) or Timed Parry (0.22s, +15 energy) | Low | Pulse Ring shield absorbs for free ahead of `LT`; no boosting behind `LT` Guard unless the Pulse Ring is active |
| Construct Modifier | Hold `X` / `L3` (unlocked Act 4; Arc Bridge always available) | Turn any drawn shape into physical terrain | Medium | Line = platform, Crescent = boost ramp, Circle = bounce pad |
| Mode Toggle | `Select` / `Tab` | Switch Hybrid ↔ Raw live | Instant | Preserved in all modes |

---

## 8. Controls

### Gamepad (Primary — DualShock 4 / Xbox)
| Input | Context | Action |
|---|---|---|
| `LS` | Gameplay | Move / Aim 8-way boost |
| `LB` (`L1`) | Gameplay | Jump (`LS Down + LB` = Platform Drop) |
| `RB` (`R1`) | Gameplay | 8-Way Boost (Free) |
| Hold `RT` (`R2`) + `RS` | Gameplay | Draw Energy Shape (player-relative pad space) |
| Release `RT` | Drawing | Cast Fresh Ink Shape (+25% bonus) |
| Tap `RT` | Idle | Quick-Cast Last Shape (100% power) |
| `LT` (`L2`) | Gameplay | Tap = Timed Parry (0.22s); Hold = Guard |
| `B` (`Circle`) | Drawing | Cancel current stroke |
| `D-Pad Left / Right` | Phase 3+ | Cycle unlocked Sibling Property (Standard / Ricochet / Afterimage / Split) |
| `Y` (`Triangle`) | Phase 3+ (Construct Overdrive) | Hold while releasing `RT` to materialize shape as physical terrain |
| `Select` / `Share` | Gameplay | Toggle Hybrid ↔ Raw Mode |
| `Start` / `Options` | Gameplay | Pause Menu |

### Keyboard & Mouse (Full Fallback)
| Input | Context | Action |
|---|---|---|
| `A / D` (+ `W / S`) | Gameplay | Move / Aim 8-way boost |
| `Space` (`S + Space`) | Gameplay | Jump (Platform Drop) |
| `Shift` | Gameplay | 8-Way Boost |
| Left-Click Drag (or Hold Right-Click + Mouse) | Gameplay | Draw Energy Shape (player-relative pad space) |
| Release Mouse / `E` | Drawing / Idle | Cast Fresh Ink / Tap `E` Quick-Cast |
| `Q` | Gameplay | Tap = Parry; Hold = Guard |
| `Esc` / Right-Click | Drawing | Cancel stroke |
| `1–4` | Phase 3+ | Select Sibling Property |
| `F` | Phase 3+ | Construct Modifier |
| `Tab` | Gameplay | Toggle Hybrid ↔ Raw Mode |

### Input Philosophy
- **Buffering:** 7 frames (`0.12s`) for Jump and Boost; 7 frames (`0.12s`) Coyote Time (lifted from template).
- **Simultaneous Inputs:** Shoulder-button Jump (`LB`) + Boost (`RB`) + Draw (`RT`) keeps both thumbs on `LS` and `RS` at all times.
- **Analog Thresholds:** Configurable RS deadzone (`15%–55%`, default `30%`) and 3 stick-assist tiers (`Forgiving` default, `Balanced`, `Precise`).
- **Menu-Open Guard:** 10 frames of input suppression on menu transitions so gameplay taps never accidentally confirm UI buttons.
- **Controller Disconnect:** Auto-pauses gameplay with clean reconnect banner.

---

## 9. Movement Specification

All physics run on a **60 Hz fixed timestep** (`_physics_process`), calibrated directly from v0.5 (`100 reference px = 1.0 Godot meter`, exact scale tunable in `TuningConfig.tres`):
- **Top Run Speed:** `2.90 m/s` (290 px/s ref); Guard walk speed: `1.20 m/s`.
- **Acceleration / Deceleration:** Snappy near-instant ground start/stop (`≤ 0.04s` ramp) for *Mega Man Zero* crispness.
- **Jump Impulse:** `5.60 m/s` upward; fixed height like v0.5 (`jump_cut_mult = 1.0`; set `< 1.0` in `TuningConfig.tres` to re-enable a variable jump).
- **Gravity:** `14.50 m/s²` (no terminal velocity, like v0.5; `max_fall_speed = 60`).
- **One-way platforms (Layer 2):** solid only when the feet were at/above the top at the start of the step and the player is not rising; never block from the side or below (v0.5 rule).
- **Feel parity gate:** `tests/feel/feel_harness.gd` replays scripted gamepad input through the player and must match the v0.5 prototype traces within 1 cm.
- **8-Way Boost:** `7.50 m/s` locked along quantized 45° vector for `0.19s` (`1.425 m` equal distance in all 8 directions), `0.36s` cooldown, `0.15s` horizontal momentum carry on exit, `0.12s` startup i-frames.
- **Air Boosts:** Max `2` per airtime; refilled to `2` on landing, and `+1` refunded immediately on aerial Radial Burst hit or mid-air enemy KO.
- **Shield-Boosting:** Active Pulse Ring shield never dampens boost speed or carry.

---

## 10. Game Feel Bible

### 8-Way Boost
- **Fantasy:** Explosive, weightless propulsion bursts out of hollow-ring boots.
- **Startup:** Instant cyan ring flare at heels + crisp directional tilt (`Flying_Forward_Super`).
- **Active moment:** Crisp cyan/crimson speed ribbon, zero gravity drag, brief i-frame shimmer.
- **Recovery:** Smooth `0.15s` momentum carry—never a dead wall-stop.
- **Must never feel:** Sluggish, taxed by energy, or slowed by an active shield.

### Real-Time RS Drawing & Fresh Ink Release
- **Fantasy:** Sketching living light in mid-air without breaking stride.
- **Startup:** Holding `RT` lights up the forearm Pulse Ring in warm gold and projects a crisp live preview beside Crescent.
- **Active moment:** Smoothly assisted stroke follows `RS` at 100% responsiveness while Crescent runs/boosts at full speed.
- **Impact:** Fresh Ink casts erupt with brighter cyan-white core + gold edge sparks + stronger hitstop/knockback than repeats.
- **Must never feel:** Like a slow-motion drag on your movement or a finicky handwriting test.

### Timed Parry (`LT`)
- **Fantasy:** Calm, stylish *meekness under pressure*—catching a fast volley or charging drone with a crisp wrist-ring snap.
- **Active moment:** `0.22s` bright white-gold ring flash (`Defend`).
- **Impact:** 5-frame crisp hitstop, resonant chime, reflected shot rockets back at `2.2×` speed, `+15` Energy burst flows into the HUD bar.
- **Must never feel:** Punishing if you mistime slightly (holding `LT` still blocks cleanly for 8 energy, and an active Pulse Ring always absorbs for free first).

### Impact Scale
| Event Tier | Hitstop | Camera Shake | Visual Flash | Audio | Haptic |
|---|---|---|---|---|---|
| Light (Quick-Cast / Line) | 2f | None | Brief white rim | Crisp snap | Light 0.2 (40ms) |
| Heavy (Fresh Ink / Radial Burst / Big Raw) | 5f | 3px (0.10s) | Cyan-gold burst | Layered kinetic thump | Medium 0.55 (90ms) |
| Climax (Timed Parry / Boss Phase Break / KO) | 8f | 6px (0.18s) | White-gold ring flash (Reduce-Flashes: soft glow) | Harmonic bell + bass drop | Strong 0.85 (160ms) |

---

## 11. Combat / Interaction Model

### Core Relationship
`Mobility & Positioning` → `Physical Geometry Read` → `Shape/Construct Authorship` → `Parry Fueling Big Fresh/Raw Casts`

### Counter Matrix
| Option | Beats | Loses to |
|---|---|---|
| Piercing Line | Distant / elevated Skimmers & Marksmen | Physical front shields (Bulwark) |
| Clockwise / Reverse Crescent | Flanking shields from behind, sweeping packs | Fast high-altitude dodgers |
| Pulse Ring (Radial Burst + Shield) | Surrounding Swarmers / Pursuers, dense bullet waves | High energy cost (`25`) if spammed |
| Timed Parry (`LT`) | Telegraphed volleys & melee dives (+15 energy) | Multi-hit delayed traps / feints |
| 8-Way Boost | Repositioning behind shields, escaping corners | Running out of air boosts without aerial resets |

### Tell Table
| Threat / Ability | Windup (min) | Visual Tell (Shape / Motion) | Audio Tell | Counterplay |
|---|---|---|---|---|
| Marksman Volley | `0.45s` | Expanding golden lock-on ring + barrel recoil | Rising synth ping | `LT` Parry (+15 Energy) or Shield-Boost |
| Bulwark Shield | Continuous | Thick curved solid-light front arc | Low hum on block | Reverse Crescent behind, or Boost past |
| Chaser Lunge | `0.35s` | Crouches back + crimson nose flare | Short servo whine | Pulse Ring Radial Burst or `LT` Parry |
| Bumper Wave | `0.50s` | Contracting inward ring before expanding pulse | Low bass charge | Jump/Boost over or Arc Bridge above |
| Sibling Phase Shift / Adaptation | `0.85s` | Distinct color-coded aura flare + stance callout | Musical motif stinger | Read new arena geometry; never instant-hit |

### Hit Resolution
- Polylines test segment-to-circle / segment-to-AABB sweeps on `Z = 0`.
- Directional shields test **actual impact contact position relative to the enemy's facing normal** (never projectile velocity).
- Pulse Ring Radial Burst hits each target once per expanding wave and applies strong knockback to light enemies.

---

## 12. Resources

### Kinetic Energy
- **Range:** `0–100`
- **Generated by:** Passive regen (`18/s` normal; `9/s` while holding Guard; `0.5s` pause on guarded hit), Timed Parry (`+15` instant).
- **Spent on:**
  - Hybrid: Line (`12`), Crescent / Reverse Crescent (`16`), Arc Bridge (`20`), Pulse Ring (`25`).
  - Raw: `clamp(round(8 + stroke_length * 5), 9, 60)`.
  - Sustained Guard block: `8` (only if no Pulse Ring shield is active).
  - Base damage: Line `38`, Crescent `52`, Reverse Crescent `34` per pass (out and back), Pulse Ring `72`, Arc Bridge `38` to whatever it rises through (and it stops enemy shots while it stands), Raw `18 + 1.6 × energy` (Raw rings scale the `72` with their size).
  - Being hit costs him the hit animation (`0.45s`): no boosting, casting or guarding until it ends. A stroke in progress is kept, and one let go meanwhile fires as he recovers.
  - Raw shapes fly toward the part of the pad they were drawn on, shown by an arrow while drawing; shapes balanced around the centre fly the way he faces; Hybrid Lines follow the final stick direction.
  - Incoming damage comes in whole Integrity pips on Standard: `10` per hit, `20` for Kanon's and Tyra's body attacks. Difficulty scales it, and the bar shows partly spent pips.
  - Standard 8-Way Boost: `0` (always free).
- **Purpose:** Forces intentional pacing between economical quick-casts, defensive Pulse Rings, and massive high-energy Raw strokes—rewarding `LT` Parries with immediate creative fuel.

### Air Boost Charges
- **Range:** `0–2`
- **Refreshed by:** Grounding (`→ 2`), landing on an Arc Bridge (`→ 2`), aerial Radial Burst hit (`+1`), mid-air enemy KO (`+1`).
- **Purpose:** Prevents infinite passive flight while rewarding bold aerial combat.

---

## 13. Characters, Sibling Rivals & Enemy Ecosystem

### Protagonist — **Crescent**
- **Canonical Look:** Sleek charcoal bodysuit, pearl-white armor, crimson accents, crescent crest helm, right-forearm Pulse Ring, hollow-ring propulsion boots, cyan emissive energy (`V1.0 / Final Design` sheet).
- **Symbolism & Arc:** A crescent is an incomplete arc—not yet a full circle—and the moon reflects the Sun rather than claiming to be the light. Youngest of five gifted city-builders; impulsive, improvisational, and learning that true freedom pairs creative courage with calm self-mastery and care for his family.

### The 4 Sibling Rivals (Content Unit: 1 Bold Color + 1 Twisted Virtue + 1 World Rule + 1 Unlocked Capability)

| # | Sibling | Name Symbolism | Color Psychology | Twisted Virtue | District | World Rule | Unlocked Reward |
|---|---|---|---|---|---|---|---|
| 1 | **Kanon** (Eldest Brother — *Electric Blue*, arm-cannon traditionalist) | Greek *kanōn* (measuring rod / straightedge / standard + arm cannon) | **Electric Blue** — duty, precision, cold pride | *Discipline → Legalism* | **Sunline Skyway** *(Vertical Slice)* | Curved transit rails & angled mirror barriers | **Ricochet** (Lines & Crescents bounce off walls/barriers) |
| 2 | **Zippora** *(alt: Indya)* (Speedster Sister — *Amber Gold / Solar Orange*, cropped-jacket speedster) | Hebrew *Tzipporah* ("swift bird" — soaring, restless, forgetting to land/rest) | **Amber Gold** — urgency, relentless drive | *Diligence → Anxious Perfectionism* | **Pendulum Works** | Synchronized brass turbines & timed phase-platforms | **Afterimage** (Fresh Ink casts echo 0.8s later from cast point) |
| 3 | **Hector** (Strategist Brother — *Vivid Emerald*) | Greek *hektōr* ("holding fast / gripping tightly") | **Vivid Emerald** — calculation, control, envy | *Stewardship → Fearful Control / Division* | **Canopy Terraces** | Suspended sunlit glasshouse terraces that split & rejoin | **Split** (Fresh Ink casts divide into multi-angle spreads) |
| 4 | **Tyra** (Visionary Sister — *Royal Violet / Magenta*) | *Tyrian Purple* + fortified *Tyre* (proud walls & self-sufficiency) | **Royal Violet** — sovereignty, heavy isolation | *Responsibility → Building Walls Instead of Bridges* | **Keystone Heights** | Live shifting drafting towers & rising barriers | **Construct Overdrive** (Full Construct Modifier: Line→platform, Crescent→boost ramp, Circle→bounce pad) |

### Finale — **The Skylight Engine**
- **Location:** The sunlit rooftop workshop & central skylight heart of Meridian where all five siblings first learned to build.
- **Mechanic Payoff:** All four rigid geometric rules overload simultaneously. Features dedicated **Raw Drawing Climax Moments** where Crescent sketches massive freeform energy arcs to bridge collapsing rings and steady the engine, reconciling all four siblings.

### The 8 Reusable Enemy Archetypes (Physical/Behavioral Counterplay Only)
**Every enemy hurts on touch.** Bodies are solid: contact costs one Integrity pip (10) and shoves Crescent back. Guard, Parry and the Pulse Ring answer it, and boosting passes through.

1. **Chaser** *(Vertical Slice)* — Aggressive ground/low-hover pursuer. *Beats:* passive standing. *Solved by:* Pulse Ring burst, Parry knockback.
2. **Shieldbearer** *(Vertical Slice)* — Carries a physical directional front shield (contact-side checked). *Solved by:* Reverse Crescent behind, Boost-flank, or Ricochet bank-shot.
3. **Glider** *(Vertical Slice)* — High-altitude agile flyer strafing across elevations. *Solved by:* Aimed Line or aerial boost-chain.
4. **Lancer** *(Vertical Slice)* — Elevated marksman firing telegraphed volleys. *Solved by:* `LT` Parry (+15 Energy) or Shield-Boost.
5. **Swarmlet** *(Full Game)* — Small encircling packs. *Solved by:* Pulse Ring AoE or Split.
6. **Tether** *(Full Game)* — Projects energy lines that restrict movement lanes. *Solved by:* Slicing tether anchor or boosting perpendicular.
7. **Bumper** *(Full Game)* — Emits periodic radial knockback waves. *Solved by:* Ranged Lines, Arc Bridge elevation, or timed Parry.
8. **Drafter** *(Full Game)* — Builds temporary barriers and platforms mid-fight, mirroring Crescent's own Construct ability. *Solved by:* Flanking, Ricochet, or high-energy Raw cleave.

---

## 14. AI & Adaptive Boss Design

- **AI Principle:** Deterministic, telegraphed, readable at gameplay camera distance; never cheats input reading.
- **Adaptive Bosses (Pattern Recognition — Phase 3+):**
  - Bosses track player habits (e.g., >60% straight Lines, heavy aerial boosting, excessive shielding, or massive Raw casts) and **adapt between phases** with a clear `0.85s` visual/audio telegraph.
  - **Law:** *The boss changes the spatial problem, never the damage formula.*
    - Heavy straight-Line spam → deploys angled movable reflector barriers.
    - Heavy aerial boosting → adds sweeping high-altitude arcs.
    - Heavy sustained guarding → mixes in delayed-timing feints.
    - Heavy huge Raw draws → shortens punish windows between volleys.

---

## 15. Camera

- **Perspective:** Low-FOV 3D perspective (`25°` FOV) locked facing `-Z` onto the `Z = 0` gameplay plane (giving *Mega Man 11* depth parallax without distorting 2D jump readability).
- **Room Clamping:** Smoothly interpolates room boundaries per sector (lifted from `RoomCamera2D` logic in the Godot template).
- **Priorities:** 1. Crescent + immediate landing space → 2. Active threats & incoming projectiles → 3. Drawn construct preview.

---

## 16. Levels & World Architecture

- **Philosophy:** Every district is a **bright, sunlit, hopeful retro-futuristic civic landmark** whose physical architecture teaches its Sibling's geometric rule before the boss fight.
- **Vertical Slice — District 1: Sunline Skyway (4 Sectors, 4–6 min):**
  - **Milestone 1 (Visual Benchmark Room):** 1 playable showcase screen (Crescent at scale, 1 Shieldbearer + 1 Lancer, 3 platform elevations, cel-shaded lighting, parallax sky/towers, HUD).
  - **Sector 1 — Entry Skyway:** Chasers + sunlit open rails (warm-up movement & Radial Burst).
  - **Sector 2 — Mirror Overpass:** Shieldbearers + Gliders + Lancers + angled reflector panels.
  - **Sector 3 — Sunrail Ascent:** Vertical platforming, 8-way boost chaining, Arc Bridge gaps, pit ledge-recovery.
  - **Sector 4 — Kanon's Deck:** 2-phase duel vs. **Kanon (Electric Blue)** → unlocks **Ricochet** + immediate "Replay with Ricochet / Test in Driver Lab" loop.

---

## 17. Progression
- **Within-Campaign:** Zero XP or stat grinding. Beating each Sibling unlocks 1 permanent geometric capability (*Ricochet, Afterimage, Split, Construct Overdrive*).
- **Zero-Menu Integration:** Construct Overdrive uses a dedicated hold modifier; the 3 combat properties (once unlocked in Phase 3+) switch cleanly via `D-Pad Left/Right` or `1–4` with an immediate wrist-ring color shift.

---

## 18. Modes
- **Vertical Slice (v1 Slice):** Story Stage 1 (*Sunline Skyway*), **Driver Lab** (sandbox/benchmark room with live Hybrid/Raw toggle and telemetry).
- **Full Game (v1.0):** Story Mode (4 Districts + Skylight Engine Finale), Driver Lab, **Time Attack**, **Style Trials**, **Challenge Rooms**, **Boss Rush**.

---

## 19. Difficulty & Pacing Curve (Sunline Skyway Vertical Slice)

| Sector | Active-Enemy Cap | Threats Introduced | Player Should Be Learning |
|---|---|---|---|
| Sector 1 (0:00–1:00) | 3 | Chasers | 8-way boost feel, Hybrid drawing, Radial Burst |
| Sector 2 (1:00–2:30) | 4 | Shieldbearers, Gliders, Lancers | Reverse Crescent flanking, `LT` Parry for energy, aimed Lines |
| Sector 3 (2:30–3:45) | 2 | Vertical gaps, high Gliders | Air-boost chaining, Arc Bridge placement, aerial boost resets |
| Sector 4 (3:45–5:30) | 1 Boss (+2 adds P2) | Kanon (Electric Blue, 2 phases) | Combining parries, flanking, boosts, and Fresh Ink / Raw punishes |

- **Spawn Rules:** Enemies never materialize on top of the player; all wave/phase spawns telegraph for `0.6s` with a ring-portal marker.

---

## 20. UX Flow
`BOOT` → `TITLE` → `MAIN MENU (Story / Driver Lab / Options)` → `DISTRICT SELECT` → `GAMEPLAY (Pause / Retry Sector / Controls)` → `VICTORY OVERLAY (Unlock Callout → Next District / Replay with Upgrade / Driver Lab)`.
*(Reuses `PauseMenu`, `LoadingScreen`, `DebugOverlay`, `DevConsole`, `CreditsScene` from `GODOT_2D_Platformer_Metroidvania_Template`.)*

---

## 21. UI / HUD

### HUD Budget (Minimal, Top-Left & Top-Right — Nothing Else)
1. **Integrity Bar** (Crimson/White, top-left)
2. **Energy Bar** (Cyan, top-left, pulses gold on Parry gain)
3. **2 Air Boost Pips** (Amber/Gold rings, top-left)
4. **Live RS Shape / Mode Indicator** (Compact glyph showing Hybrid/Raw + last saved shape, bottom-left)
5. **Boss Integrity Bar** (Bottom-center, visible only on Boss Deck, color-matched to Sibling)

### Glossary
- **Pulse Ring:** Crescent's forearm hardware and his circular Radial Burst + Shield shape.
- **Fresh Ink:** Any newly drawn stroke (+25% power/impact).
- **Quick-Cast:** Tapping `RT` to repeat the last drawn shape (100% base power).
- **Parry:** Pressing `LT` within `0.22s` of an incoming hit (+15 Energy).
- **Air Boost:** One of 2 free mid-air 8-way dashes.

### Callouts
`PARRY! +15` · `FRESH INK!` · `BOOST RESET!` · `BLOCKED` · `PHASE 2` · `DISTRICT CLEAR`

---

## 22. Tutorial / Onboarding
- **Teaching Order:** Movement/Boost (0:00–0:20) → Hold `RT` + `RS` Draw & Tap `RT` Quick-Cast (0:20–0:45) → Radial Burst on Chasers (0:45–1:15) → `LT` Parry on Lancer (1:15–1:45) → Reverse Crescent on Shieldbearer (1:45–2:15) → Arc Bridge in Sector 3.
- **Rule:** Diegetic world-space prompts that fade automatically the moment the player performs the verb once.

---

## 23. Visual Direction

### Visual Thesis
Crisp, high-contrast **twilight retro-futurism**: deep slate-indigo and twilight architectural backdrops that stay clean, low-noise, and atmospheric so **luminous foreground kinetic energy** (cyan/gold drawn constructs, Radial Bursts, Parries) and **pearl-white / bold color-psychology character silhouettes** dominate every frame—culminating in dawn breaking at **The Skylight Engine**.

### Value Contrast Law
Background skies and distant cityscapes sit **deep-to-mid cool slate/twilight** (`#0D172B → #1C304F`) with soft low-frequency silhouettes; gameplay platforms have crisp lit top edges; Crescent's pearl-white armor, crimson crest, rim-lit bodysuit, and glowing cyan/gold energy constructs are always the brightest, highest-contrast elements on screen.

### Rendering Recipe (Godot 4)
- **Toon Shader:** 2-band stepped cel-shading (`StandardMaterial3D` or custom `Spatial` toon shader) with subtle view-dependent rim light (tinted to district sky light).
- **Outlines:** Clean thin inverted-hull silhouette outline on hero, enemies, and bosses.
- **Bloom / Glow:** `WorldEnvironment` subtle glow restricted strictly to emissives (`> 1.0` luminance: cyan energy, gold Radial Bursts, Sibling accent cores).
- **Asset Pipeline:**
  - *Hero:* Mixamo skeleton (`exported-model.glb`, 250+ clips, `_RM` root-motion stripped) retargeted via `SkeletonProfileHumanoid` onto a clean cel-shaded placeholder humanoid immediately; hot-swappable to final Meshy `.glb` with zero code changes.
  - *Enemies, Bosses & Platforms:* Cel-shaded 3D modular/procedural meshes in Godot/Blender built from GPT reference sheets (no Meshy credits spent on enemies/props).
  - *Backgrounds:* Layered illustrated 2D parallax quads (`Sprite3D` / unshaded quads at staggered `-Z` depths).

### Visual Anti-Targets
No photorealistic PBR grime, no muddy dark-grey corridors, no excessive full-screen bloom, no raw unshaded graybox in the Benchmark Room.

---

## 24. Animation Direction
- **Priority:** 1. Gameplay readability → 2. Instant responsiveness → 3. Personality → 4. Realism.
- **Mixamo Mapping (`exported-model.glb`):**
  - `Fighting_Idle` (grounded stance, boots planted), `Run_Anime`, `Jump_Start`, `Jump_air`, `Jump_Land`, `Flying_Forward_Super` (rotated along boost vector), `Shield_Dash_RM` (root-motion stripped), `Spell_Simple_Enter`, `Spell_Simple_Idle`, `Spell_Simple_Shoot`, `Power_Burst`, `Defend`, `Hit_Knockback`, `Death_A`, `Victory_Fist_Pump`.
- **Cancel Behavior:** Drawing and Boosting cancel run/land/recovery animations cleanly on frame 1.

---

## 25. VFX Direction
- **Signature Effect:** **Drawn Energy Ribbons** (`ImmediateMesh` / 3D procedural ribbon with bright white core + colored outer glow + trailing sparks) and the **Gold/White 360° Radial Burst** shockwave.
- **Fresh Ink Visual:** Adds a crisp gold highlight edge + larger spark burst on impact so players immediately *see* why fresh draws hit harder.
- **Reduce-Flashes Option:** Replaces full white impact flashes with smooth alpha-faded ring pulses.

---

## 26. Audio Direction
- **Music:** Upbeat, high-energy futuristic synth-rock / electro-funk (*Mega Man Zero* × *Jet Set Radio* × *Hi-Fi Rush* optimism). Each Sibling district has its own musical motif; Boss Phase 2 adds a driving percussion/lead layer.
- **SFX (Distinct Timbre Rule):** Boost (airy turbine whoosh), Draw loop (rising crystalline hum pitched to stroke length), Fresh Ink cast (resonant glass-blade snap), Quick-Cast (lighter snap), Parry (bright harmonic bell chime), Shield block (dull force thud), Radial Burst (deep sub-pulse + chime).
- **Mix:** Separate `Music` and `SFX` buses; Music ducks `-4 dB` for `350ms` on Parry and Boss Phase Break.

---

## 27. Haptics
| Event | Intensity | Duration | Pattern |
|---|---|---|---|
| 8-Way Boost | 0.25 | 60ms | Crisp pulse |
| Fresh Ink Cast | 0.35 | 70ms | Sharp tap |
| Radial Burst | 0.60 | 120ms | Expanding rumble |
| Timed Parry | 0.80 | 140ms | Double-snap chime feel |
| Player Hurt | 0.70 | 150ms | Heavy thud |

---

## 28. Content Matrix (Vertical Slice vs. Full Game)

### Vertical Slice (Milestones 1–2)
| Category | Required Assets |
|---|---|
| Hero | Placeholder Mixamo humanoid (hot-swap ready for Meshy Crescent `.glb`) + `exported-model.glb` animations |
| Stage | **Sunline Skyway** (Benchmark Room + 4 Sectors) + Parallax layers + Modular platform kit |
| Enemies | 4 cel-shaded 3D modular enemies (*Chaser, Shieldbearer, Glider, Lancer*) |
| Boss | **Kanon** (Electric Blue Eldest Brother, 2 phases + Ricochet reward) |
| UI / Audio | Title, Pause, HUD, Victory Overlay, Driver Lab selector, placeholder synthesized SFX + 1 district loop |

### Full Game Expansion (Phases 3–6)
- Remaining 3 Siblings (*Zippora, Hector, Tyra*) + 3 Districts (*Pendulum Works, Canopy Terraces, Keystone Heights*) + **The Skylight Engine** Finale.
- Remaining 4 Enemies (*Swarmlet, Tether, Bumper, Drafter*).
- Construct Overdrive, Adaptive Boss Pattern Recognition, and 4 Replay Modes (*Time Attack, Style Trials, Challenge Rooms, Boss Rush*).

---

## 29. Technical Design

### 29.1 Technology
- **Engine:** Godot 4.x (Forward+ / Compatibility renderer, 60 FPS target)
- **Language:** GDScript (typed, modular)
- **Physics:** Strict 2D planar simulation (`Z = 0`, 60 Hz fixed step)
- **Persistence:** JSON / `ConfigFile` in `user://save.json`

### 29.2 Foundation & Reuse
**Base Repo:** `https://github.com/mikeylambo/CrescentDriver`

| System | Donor Source | Keep | Change |
|---|---|---|---|
| Game OS & UI | `GODOT_2D_Platformer_Metroidvania_Template.zip` → `scenes/UI/`, `scripts/ui/`, `addons/godot_mcp/` | PauseMenu, LoadingScreen, DebugOverlay, DevConsole, CreditsScene, `godot_mcp` | Re-theme to Crescent Driver palette |
| Movement Feel & Rooms | Template → `PlatformerPlayer2D.gd`, `RoomCamera2D.gd`, `Checkpoint2D.gd`, `TraversalAbilities.gd` | Coyote time, jump buffer, room clamping, checkpoint respawn, ability flags | Port to planar 2.5D (`Z = 0`), replace melee pogo with v0.5 8-way Boost + RS Drawing |
| Gesture Classifier & v0.5 Feel | `docs/prototypes/crescent-driver-v0.5.html` | Angular-sweep coherence, thresholds, assist blending, exact movement constants | Unify `analyze` + `analyzeStick` into one clean `GestureClassifier.gd` |
| Character Animations | `exported-model.glb` (250+ `mixamorig` clips) | Full locomotion, air boost, casting, guard, burst clips | Retarget via `SkeletonProfileHumanoid`; strip `_RM` root-motion tracks |

### 29.3 Architecture Principles
1. **Gameplay sim decoupled from 3D visuals:** Movement, hitboxes, and polyline sweeps run purely on `X/Y`; the 3D Mixamo rig, cel-shader, and procedural energy ribbons observe state/signals.
2. **Single Source of Truth:** All tunable numbers live in `res://data/TuningConfig.tres`.
3. **One file per system:** `PlayerController.gd`, `GestureClassifier.gd`, `ConstructSpawner.gd`, `CombatResolver.gd`, `EnemyBase.gd`, `BossKanon.gd`.
4. **Headless-testable logic:** `GestureClassifier.gd` and combat/energy math run unit tests via Godot CLI without requiring rendering.

---

## 30. Source-of-Truth Rules
| Data | Owner |
|---|---|
| Physics, energy, damage, classifier thresholds | `res://data/TuningConfig.tres` |
| Unlocked Sibling rewards & settings | `GameState.gd` (Autoload) |
| Active combat entities & hit resolution | `ArenaSim` / Sector scene |
| Save persistence | `SaveManager.gd` (Autoload) |
| UI & screen transitions | `UIManager.gd` (Autoload) |

---

## 31. Tuning Table (Provisional until Godot Playtest)

| Group | Name | Value | Status | Why / Reference |
|---|---|---|---|---|
| Movement | `run_speed` | `2.90 m/s` | LOCKED baseline | Matches v0.5 (`290 px/s`) |
| Movement | `jump_velocity` | `5.60 m/s` | LOCKED baseline | Matches v0.5 (`-560 px/s`) |
| Movement | `gravity` | `14.50 m/s²` | LOCKED baseline | Matches v0.5 (`1450 px/s²`) |
| Movement | `coyote_time` / `jump_buffer` | `0.12s` | LOCKED baseline | From Godot template |
| Boost | `boost_speed` / `duration` / `cooldown` | `7.50 m/s` / `0.19s` / `0.36s` | LOCKED baseline | Equal distance in all 8 directions (v0.5) |
| Boost | `boost_iframes` | `0.12s` | provisional | Generous evasion without invalidating Guard |
| Boost | `air_boost_max` | `2` | LOCKED baseline | v0.5 + `+1` aerial Radial Burst / KO refresh |
| Defense | `parry_window` / `parry_energy_gain` | `0.22s` / `+15` | provisional | Rewards calm timing with fuel |
| Defense | `guard_block_cost` / `ring_shield_duration` | `8` / `1.7s` | provisional | Ring shield always takes free priority over Guard |
| Energy | `max_energy` / `regen_rate` | `100` / `18/s` (`9/s` guard) | LOCKED baseline | v0.5 cadence |
| Drawing | `fresh_ink_multiplier` / `repeat_multiplier` | `1.25×` / `1.00×` | LOCKED baseline | Reward fresh craft, never punish quick-cast |
| Drawing | `hybrid_costs` (Line/Cresc/Bridge/Ring) | `12 / 16 / 20 / 25` | provisional | v0.5 baseline |
| Drawing | `raw_cost_range` | `9–60` | provisional | Scales with stroke length/expression |

---

## 32. Debug / Development Tools
- Built-in `DebugOverlay` + `DevConsole` (from template): FPS, active state, Energy/Air Boost readout, live RS stroke visualizer, hitbox/shield-normal overlay, Hybrid/Raw toggle, instant Sector/Boss warp, Infinite Energy toggle, and telemetry counter (Fresh vs. Repeat casts, Parry rate, Shape distribution).

---

## 33. Telemetry / Playtest Metrics
| Metric | Target (Sunline Skyway) |
|---|---|
| Fresh Ink share of casts | `≥ 35%` (proves drawing feels rewarding, not tedious) |
| Distinct shapes used per sector | `≥ 3` of 5 Hybrid shapes (or varied Raw strokes) |
| Parry success rate on Lancers/Kanon | `≥ 40%` after 2 attempts |
| Sector 1–4 completion time | `4–6 minutes` |
| Frame time (1080p) | `≤ 16.6ms` (locked 60 FPS) |

---

## 34. Playtest Questions
1. Does v0.5's movement + drawing feel **at least as snappy** in Godot 4 2.5D as it did in the browser?
2. Do players naturally use Reverse Crescent / Boost-flanking on Shieldbearers and `LT` Parry on Lancers without reading a wall of text?
3. Does the **Visual Benchmark Room** hit the *Mega Man 11* readability and visual bar in motion?
4. Does unlocking **Ricochet** after Kanon immediately make players want to replay Sunline Skyway?

---

## 35. Accessibility
- Full controller/KBM remapping, adjustable RS deadzone (`15%–55%`) and 3 Stick Assist levels (`Forgiving / Balanced / Precise`), Reduce-Flashes toggle, Reduce-Screen-Shake toggle, High-Contrast enemy outline toggle, and colorblind-safe shape+motion tells.

---

## 36. Performance Targets
- **Target Hardware:** Apple Silicon Mac / mid-range PC (2019+ MacBook Pro minimum).
- **FPS:** Locked `60 FPS` at `1080p` (clean scaling to `4K`).
- **Frame Time:** `≤ 16.6ms` (`≤ 2ms` gameplay sim step).

---

## 37. Save / Persistence
- Saves unlocked Sibling rewards, district clears, best Time Attack / Style scores, and input/accessibility settings to `user://save.json` with schema version + safe fallback on corruption.

---

## 38. Multiplayer / Networking
- Not applicable (Single-player game).

---

## 39. Production Scope

### Must Ship (Vertical Slice — Milestones 1–2)
- Godot 4 project in `mikeylambo/CrescentDriver` with template Game OS + `exported-model.glb` retargeted hero.
- Locked v0.5+ movement, unified `GestureClassifier`, Hybrid + Raw modes, Fresh Ink, Radial Burst + Shield priority fix, `LT` Parry + Aerial Boost Refresh.
- **Visual Benchmark Room** + 4-sector **Sunline Skyway** + 4 enemies (*Chaser, Shieldbearer, Glider, Lancer*) + **Kanon** (2-phase Boss) + **Ricochet** unlock + Driver Lab.

### Should Ship (Full Game — Phases 3–6)
- Remaining 3 Siblings (*Zippora, Hector, Tyra*), 3 Districts, 4 Enemies, Construct Overdrive, Adaptive Boss Pattern Recognition, **The Skylight Engine** Finale (with Raw drawing climax), and 4 Replay Modes.

### Explicitly Out of Scope
- Energy Property Lab / Residual Energy (v0.8 Resonance), procedural roguelite levels, online multiplayer, SFL platform-fighter moveset, Meshy generation for non-hero assets.

---

## 40. Build Order

### Phase 0 — Thesis & Feel Proof (Godot 4 Port of v0.5+)
- Repo setup (`mikeylambo/CrescentDriver`), template Game OS integrated, `PlayerController.gd`, unified `GestureClassifier.gd`, Hybrid + Raw + Radial Burst + Parry + Aerial Boost Refresh in Driver Lab.
- **Exit condition:** DualShock 4 playtest confirms movement and drawing feel as snappy or better than HTML v0.5.

### Phase 1 — Visual Benchmark Room (Sunline Skyway Showcase)
- Mixamo retargeting (`exported-model.glb` on cel-shaded placeholder humanoid, `_RM` stripped), toon shader + rim light, 1 playable Sunline Skyway screen (3 elevations, parallax sky/city, 1 Shieldbearer + 1 Lancer, HUD, procedural 3D energy ribbons).
- **Exit condition:** One moving screen looks clean, bright, cel-shaded, and readable at 60 FPS (ready for Meshy hero hot-swap and GPT parallax drop-in).

### Phase 2 — Vertical Slice Complete (Sunline Skyway + Kanon)
- Full 4-sector Sunline Skyway, all 4 enemies, Kanon 2-phase duel, Ricochet unlock, checkpoints/pit recovery, Victory & Replay loop.
- **Exit condition:** Complete 4–6 minute playthrough from Title → Kanon defeat → Ricochet replay with zero errors.

### Phase 3 — Depth (Construct Overdrive + Adaptive Bosses + 3 Combat Rules)
- Implement Construct Modifier (Line→platform, Crescent→boost ramp, Circle→bounce pad), Afterimage & Split rules, and deterministic between-phase Boss Pattern Recognition.

### Phase 4 — Full Campaign Content
- Build Districts 2–4 (*Pendulum Works, Canopy Terraces, Keystone Heights*), remaining 4 enemies, Siblings *Zippora, Hector, Tyra*, and **The Skylight Engine** Finale.

### Phase 5 — Presentation & Final Assets
- Hot-swap final Meshy Crescent hero `.glb` (and sibling models), final parallax art, full music + SFX mix, haptics, and cutscenes/dialogue beats.

### Phase 6 — Polish & Replay Modes
- Time Attack, Style Trials, Challenge Rooms, Boss Rush, accessibility options, soak testing, and release builds.

---

## 41. Verification

### Gate Command
Run before every commit once Godot CLI is configured:
```bash
godot --headless --path . --script res://tests/run_gates.gd
```
*(Verifies project parse/load, `GestureClassifier` unit tests for all 5 Hybrid shapes + Raw scaling, energy/shield priority invariants, directional shield contact-side math, and scene instantiation with zero errors.)*

### End-to-End Smoke Test
Automated scene smoke test verifies: Boot → Title → Driver Lab / Sunline Skyway → Draw & Cast → Parry → Boss defeat → Victory overlay → Replay.

---

## 42. Definition of Done
- [ ] Phase 0–2 Vertical Slice playable end-to-end with DualShock 4 and KBM.
- [ ] All v0.5+ movement, drawing, shield-priority, and parry invariants pass automated gates.
- [ ] Zero runtime errors, locked 60 FPS at 1080p.
- [ ] Settings and unlocks persist cleanly across restarts.
- [ ] Final assets integrated with no unintended graybox placeholders (for Release Candidate).

---

## 43. Definition of Great
1. **Five-Second Clip Test:** A silent 5-second clip of Crescent 8-way boosting through sunlit skyways while sketching a glowing cyan crescent mid-air identifies *Crescent Driver* and no other game.
2. **Immediate Intuition:** A new player executes a boost, draws a crescent, and lands a Radial Burst within 60 seconds without opening a manual.
3. **Zero Friction:** Players never feel slowed down or punished for drawing mid-air or using Quick-Cast.
4. **Emotional & Visual Identity:** Entering Kanon's Sunline Skyway feels bright, kinetic, personal, and unmistakably crafted—not a dark AI sci-fi corridor.
5. **Replay Pull:** Unlocking Ricochet immediately makes the player want to run Sunline Skyway again to experiment with bank-shots.

---

## 44. Autonomous Decision Rules
1. Preserve the Four Pillars and Six Design Laws above all.
2. Preserve v0.5's generous movement feel—never trade responsiveness for visual flourish.
3. Prefer lifting proven systems from `GODOT_2D_Platformer_Metroidvania_Template` over rewriting boilerplate.
4. Keep placeholders cleanly hot-swappable (especially the hero `.glb` and parallax textures).
5. Record every meaningful tuning or architectural assumption in `DECISIONS.md`.

---

## 45. Builder Instructions
- Build phase-by-phase per §40, keeping the project runnable at every commit.
- Never silently drop Raw Mode or alter v0.5 boost freedom.
- Verify every phase exit condition in a running Godot build before reporting it done.
- Use working defaults in §46 and log calls in `DECISIONS.md`.

---

## 46. Open Questions (With Working Defaults)

| Question | Importance | Working Default | Blocks Build? |
|---|---|---|---|
| Finalize Sibling 2 name (`Zippora` vs. `Indya`) | Low | `Zippora` (Hebrew *swift bird*; easy string swap) | No |
| Exact Godot world-unit scale | Low | `100 ref px = 1.0 m` in `TuningConfig.tres` | No |
| Construct Modifier gamepad binding (Phase 3) | Medium | Hold `Y` (`Triangle`) while releasing `RT` | No |
| Meshy credit refresh timing for final Hero `.glb` | High (Visual) | Build Phase 0–2 with cel-shaded Mixamo placeholder; hot-swap `.glb` when ready | No |

---

## 47. Decisions Log

| Date | Decision | Reason | Affected Systems |
|---|---|---|---|
| 2026-12-04 | Canonical Hero = Sleek Bodysuit (`V1.0 / Final Design`) | Strongest silhouette; cleanest to rig & cel-shade | Character art, 3D pipeline |
| 2026-12-04 | Pipeline = 2.5D Godot 4 + Mixamo (`exported-model.glb`) | User dislikes hand-drawn sprites and owns 250+ Mixamo animation library | Rendering, Animation |
| 2026-12-04 | Drop v0.7 penalties & v0.8 Property Lab/Residual Energy from Slice | v0.5 felt best; "less is more"; Resonance felt flat in playtest | Combat, HUD, Progression |
| 2026-12-04 | Tighten campaign to 4 Sibling Rivals + Skylight Engine Finale | Eliminates filler properties (*Acceleration*); centers personal sibling/virtue arc | Story, Bosses, Stages |
| 2026-12-04 | Ban AI-generic buzzwords (*Null, Vector, Warden, etc.*) | Ensures original, grounded, human world identity | Naming, Copy, Lore |

---

## 48. Reference Library
Store in `docs/refs/` with a short README per image:
- `docs/refs/crescent-v1.0-bodysuit.jpg` — Canonical Crescent model sheet (use for proportions, palette, hollow boots, Pulse Ring).
- `docs/refs/sibling-electric-blue-seed.jpg` — Visual seed for Kanon (evolve baby blue → bold electric blue).
- `docs/refs/sibling-jacket-seed-1.jpg` & `sibling-jacket-seed-2.jpg` — Visual seeds for Zippora / Sibling cast & action pose references.
- `docs/prototypes/crescent-driver-v0.5.html` — Canonical movement & classifier reference.

---

## 49. Handoff Checklist
- [x] One-sentence pitch, tagline, player fantasy, and The Bet stated (§0).
- [x] Pillars, Design Laws, and Anti-Pillars locked (§1–2).
- [x] Core loop, Fiction↔Mechanics map, verbs, controls, movement, feel, impact scale, counter matrix, tells, and energy economy specified with numbers (§4–12).
- [x] Full 4-Sibling cast, 8 enemy archetypes, color psychology, virtue arc, and Skylight Engine finale defined (§13–16).
- [x] Godot 4 reuse map (`GODOT_2D_Platformer_Metroidvania_Template` + `exported-model.glb`), tuning table, build order, gates, and working defaults complete (§29–47).

---

## 50. Final Handoff Directive
Build the game described by this document, not merely the feature list.

The intended result is a sunlit, razor-sharp 2.5D kinetic action-platformer where sketching glowing geometry mid-boost feels effortless, parrying fuels creative expression, and every sibling confrontation pushes both Crescent and the player toward disciplined mastery.

When forced to choose between technically satisfying a feature and preserving its intended experience, preserve the intended experience.

The project is finished only when it satisfies both **Definition of Done (§42)** and **Definition of Great (§43)**.
