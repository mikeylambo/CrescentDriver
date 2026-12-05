# Crescent Driver — Vertical Slice (Phases 0–2) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the playable Godot 4 2.5D Vertical Slice of *Crescent Driver* (Phase 0 Feel Proof → Phase 1 Sunline Skyway Visual Benchmark Room → Phase 2 Full 4-Sector Sunline Skyway + Kanon Boss + Ricochet Upgrade) in `https://github.com/mikeylambo/CrescentDriver`.

**Architecture:** Strict 2D planar gameplay simulation (`Z = 0`, 60 Hz `_physics_process`) decoupled from 2.5D cel-shaded 3D visuals. Lifts Game OS, menus, checkpoints, room clamping, and `godot_mcp` from `GODOT_2D_Platformer_Metroidvania_Template.zip`, ports v0.5 movement and angular-sweep drawing constants into `TuningConfig.tres` + a single unified `GestureClassifier.gd`, and retargets the 250+ Mixamo clips in `exported-model.glb` (`_RM` root-motion stripped) onto a hot-swappable cel-shaded placeholder humanoid.

**Tech Stack:** Godot 4.x (`/usr/local/bin/godot`), GDScript (typed), GLTF/GLB (`exported-model.glb`), custom Spatial Toon Shader + Procedural `ImmediateMesh` 3D energy ribbons, Git + GitHub (`https://github.com/mikeylambo/CrescentDriver`).

**Spec:** `docs/GDD.md` (and builder law `CLAUDE.md`)

## Global Constraints
- **Movement freedom:** Standard 8-way boost costs `0` energy, grants `2` air charges refreshed on landing (`+1` on aerial Radial Burst hit or mid-air KO), travels equal distance (`1.425 m` in `0.19s`, cooldown `0.36s`, carry `0.15s`, i-frames `0.12s`), and preserves full velocity during Shield-Boost. Never slow the player while drawing.
- **Reward craft, never punish repeats:** Quick-Cast Repeat deals `100%` base damage; Fresh Ink deals `125%` (`1.25×`). Both Hybrid and Raw modes remain live via `Select`/`Tab`.
- **Defense priority:** Active Pulse Ring shield (`1.7s`) absorbs projectiles and melee contact for `0` energy ahead of `LT` Guard; Timed Parry (`0.22s`) reflects projectiles or knocks back melee contact and grants `+15` Energy; Sustained Guard blocks for `8` Energy.
- **Physical geometry only:** Directional shields check actual impact contact side relative to enemy facing normal (never projectile velocity). Zero arbitrary damage multipliers.
- **Naming & aesthetic:** Zero AI-generic buzzwords (*Null, Vector, Warden, Apex, Vanguard, Protocol, Fracture, Aether, Nexus*). Bright retro-optimism, bold color psychology (Crescent Crimson/White/Cyan; Kanon Electric Blue).
- **Gate command:** `/usr/local/bin/godot --headless --path . --script res://tests/run_gates.gd` must exit `0` before every commit.

## Review Focus
1. **Guard + Active Pulse Ring conflict:** Holding `LT` while a Pulse Ring shield is active must absorb incoming projectiles/contact for `0` energy and never trigger the `8`-energy Guard cost or Guard Break. (Pinned in Task 4)
2. **Directional shield hit-side edge cases:** A Reverse Crescent returning from behind a Shieldbearer—or a vertical/curved Raw stroke clipping its back—must deal full damage even if projectile horizontal velocity matches the shield's facing, while a front-side hit is blocked. (Pinned in Task 5)
3. **Raw Mode traversal & energy clamping:** Drawing an upward arc in Raw Mode must still spawn an Arc Bridge, and attempting to cast a stroke exceeding current energy must fail cleanly without spending energy or leaving stuck drawing state. (Pinned in Task 2 & Task 4)
4. **Root-motion drift on Mixamo `_RM` clips:** Playing `Shield_Dash_RM` during Shield-Boost must not offset the hero mesh away from the `CharacterBody3D` collider (`Z = 0` plane lock preserved). (Pinned in Task 6)
5. **Pit-fall & Boss-reset state cleanliness:** Falling into a Sector 3 pit must respawn on the last safe grounded ledge with `-15` Integrity (no infinite fall loop), and restarting Sector 4 (Kanon) must clear all active projectiles, bridges, and boss phase state cleanly. (Pinned in Task 8 & Task 9)

---

## File Structure

- `project.godot` — Godot 4 project config, input map (Gamepad + KBM), autoloads (`GameState`, `SaveManager`, `UIManager`), `godot_mcp` enabled.
- `res://data/TuningConfig.gd` & `res://data/TuningConfig.tres` — Single source of truth for all movement, energy, combat, and classifier numbers.
- `res://scripts/autoload/GameState.gd`, `SaveManager.gd` — Session unlocks (`ricochet_unlocked`), settings (deadzone, assist, Reduce-Flashes), `user://save.json` persistence.
- `res://scripts/combat/GestureClassifier.gd` — Unified Hybrid + Raw angular-sweep & geometry classifier (`classify(points, mode, assist, is_stick)`).
- `res://scripts/combat/CombatResolver.gd` — Pure-logic defense priority (Pulse Ring > Parry > Guard), Fresh Ink / Raw damage calc, contact-side shield check, aerial boost refresh rules.
- `res://scripts/player/PlayerController.gd` & `res://scenes/player/CrescentPlayer.tscn` — Planar `Z = 0` `CharacterBody3D`, v0.5+ movement/8-way boost, coyote/buffer, `RT+RS` drawing, Mixamo rig driver + procedural `ImmediateMesh` preview/ribbon spawner.
- `res://scripts/combat/EnergyConstruct.gd` & `res://scripts/combat/ArcBridge.gd` — Traveling Hybrid/Raw polyline projectiles (including Ricochet bounce when unlocked), Radial Burst shockwave, and 5s one-way Arc Bridge terrain.
- `res://scripts/visual/ToonShader.gdshader` & `res://scripts/visual/HeroRigSetup.gd` — 2-band cel-shader + rim light, `exported-model.glb` retargeting (`_RM` root-motion stripped) onto hot-swappable placeholder humanoid.
- `res://scripts/enemies/EnemyBase.gd`, `EnemyChaser.gd`, `EnemyShieldbearer.gd`, `EnemyGlider.gd`, `EnemyLancer.gd` — 4 physical-problem enemies with cel-shaded modular 3D meshes.
- `res://scripts/boss/BossKanon.gd` & `res://scenes/boss/KanonBoss.tscn` — 2-phase Electric Blue rival duel (volleys, angled mirror-shield sweeps, Phase 2 dives + adds) unlocking Ricochet.
- `res://scenes/stages/BenchmarkRoom.tscn` & `res://scenes/stages/SunlineSkyway.tscn` — Milestone 1 Visual Benchmark Room & Milestone 2 4-sector Sunline Skyway (checkpoints, pit recovery, parallax sky/city planes, low-FOV camera).
- `res://scenes/ui/GameHUD.tscn`, `TitleScreen.tscn`, `VictoryOverlay.tscn` — Minimal HUD (Integrity, Energy, 2 Air Boost pips, RS shape/mode indicator, Boss bar) + lifted template Game OS menus.
- `res://tests/run_gates.gd` — Headless Godot 4 test runner executing unit + invariant + smoke tests.

---

### Task 1: Repository Initialization, Template Import & Gate Runner

**Files:**
- Create: `project.godot`
- Create: `res://data/TuningConfig.gd`, `res://data/TuningConfig.tres`
- Create: `res://scripts/autoload/GameState.gd`, `res://scripts/autoload/SaveManager.gd`
- Create: `res://tests/run_gates.gd`
- Copy/Archive: `docs/prototypes/crescent-driver-v0.5.html`, `res://assets/animations/exported-model.glb`, lifted template `scenes/UI/`, `scripts/ui/`, `addons/godot_mcp/`

**Interfaces:**
- Produces: `TuningConfig` resource (`run_speed`, `jump_velocity`, `gravity`, `boost_speed`, `boost_time`, `boost_cooldown`, `carry_time`, `boost_iframes`, `air_boost_max`, `max_energy`, `regen_rate`, `guard_regen_rate`, `parry_window`, `parry_energy_gain`, `guard_block_cost`, `ring_shield_duration`, `fresh_ink_mult`, `repeat_mult`), `GameState` autoload (`ricochet_unlocked: bool`, `mode: String`, `deadzone: float`, `assist: String`), `SaveManager.save_data() / load_data()`.

- [ ] **Step 1: Initialize Git repo linked to `https://github.com/mikeylambo/CrescentDriver`, archive v0.5 HTML and `exported-model.glb`, and extract template UI + `godot_mcp` folders.**
- [ ] **Step 2: Write failing gate test in `res://tests/run_gates.gd` asserting `TuningConfig.tres` loads exact locked v0.5+ constants and `SaveManager` round-trips `ricochet_unlocked` cleanly.**
- [ ] **Step 3: Run `/usr/local/bin/godot --headless --path . --script res://tests/run_gates.gd` — verify FAIL (missing config/autoloads).**
- [ ] **Step 4: Implement `project.godot` (input map for DS4 + KBM), `TuningConfig.gd`/`.tres`, `GameState.gd`, and `SaveManager.gd`.**
- [ ] **Step 5: Run gate command — verify PASS (`EXIT 0`).**
- [ ] **Step 6: Commit (`chore: initialize Godot 4 project, template OS, tuning config, and gate runner`).**

---

### Task 2: Unified `GestureClassifier` (Hybrid + Raw)

**Files:**
- Create: `res://scripts/combat/GestureClassifier.gd`
- Test: `res://tests/test_gesture_classifier.gd` (registered in `res://tests/run_gates.gd`)

**Interfaces:**
- Consumes: `TuningConfig`
- Produces: `GestureClassifier.classify(points: PackedVector2Array, mode: String, assist: String, is_stick: bool) -> Dictionary` returning `{type, name, cost, pts, length, turn, dir, is_raw}`. Types: `"none"`, `"line"`, `"crescent"`, `"circle"`, `"arch"`, `"raw"`.

- [ ] **Step 1: Write failing unit tests in `res://tests/test_gesture_classifier.gd` covering:**
  - Straight flick → `"line"`, cost `12`
  - CW partial sweep → `"crescent"` (`turn > 0`), cost `16`
  - CCW partial sweep → `"crescent"` (`turn < 0`, returning), cost `16`
  - Full loop → `"circle"`, cost `25`
  - Upward horizontal arc → `"arch"`, cost `20`
  - Raw open long stroke → `"raw"`, cost scaled in `[9, 60]`
  - **Review Focus #3:** Upward horizontal arc in `"raw"` mode → `"arch"` (preserves Raw traversal), and closed loop in `"raw"` mode → `"circle"` (scaled cost)
- [ ] **Step 2: Run gate command — verify FAIL.**
- [ ] **Step 3: Implement `GestureClassifier.gd` unifying v0.5's angular-sweep coherence, Forgiving/Balanced/Precise assist blending, and Raw geometry scaling into one clean classifier.**
- [ ] **Step 4: Run gate command — verify PASS.**
- [ ] **Step 5: Commit (`feat: add unified Hybrid + Raw GestureClassifier with unit tests`).**

---

### Task 3: `CombatResolver` (Defense Priority, Fresh Ink, Contact-Side Shield, Aerial Reset)

**Files:**
- Create: `res://scripts/combat/CombatResolver.gd`
- Test: `res://tests/test_combat_resolver.gd` (registered in `res://tests/run_gates.gd`)

**Interfaces:**
- Consumes: `TuningConfig`
- Produces:
  - `CombatResolver.resolve_incoming_hit(hit_kind: String, shield_active: bool, guard_held: bool, guard_elapsed: float, iframes_active: bool, energy: float, cfg: TuningConfig) -> Dictionary` (`{outcome: "ring_absorb"|"parry"|"guard_block"|"guard_break"|"iframe"|"damage", energy_delta: float, reflect: bool, stagger_attacker: bool}`)
  - `CombatResolver.calc_attack_damage(base_damage: float, is_fresh: bool, cfg: TuningConfig) -> int`
  - `CombatResolver.is_blocked_by_directional_shield(impact_pos: Vector2, enemy_pos: Vector2, shield_dir_x: float) -> bool`
  - `CombatResolver.apply_air_boost_refresh(current_air_boosts: int, max_air_boosts: int) -> int`

- [ ] **Step 1: Write failing tests in `res://tests/test_combat_resolver.gd` covering:**
  - **Review Focus #1:** Active Pulse Ring + held `LT` Guard → `"ring_absorb"`, `energy_delta == 0`
  - Timed Parry (`guard_elapsed < 0.22`) on projectile AND melee contact → `"parry"`, `energy_delta == +15`, `reflect == true` (projectile) / `stagger_attacker == true` (melee)
  - Sustained Guard (`guard_elapsed >= 0.22`) without ring → `"guard_block"`, `energy_delta == -8`
  - Fresh Ink (`1.25×`) vs Quick-Cast Repeat (`1.00×`)
  - **Review Focus #2:** Shield facing left (`-1`): impact at `enemy_pos.x - 10` is blocked; impact at `enemy_pos.x + 10` (behind shield) is NOT blocked regardless of velocity
  - Aerial boost refresh caps at `2`
- [ ] **Step 2: Run gate command — verify FAIL.**
- [ ] **Step 3: Implement `CombatResolver.gd`.**
- [ ] **Step 4: Run gate command — verify PASS.**
- [ ] **Step 5: Commit (`feat: add CombatResolver for defense priority, Fresh Ink, and contact-side shields`).**

---

### Task 4: `PlayerController` & `EnergyConstruct` / `ArcBridge` (Phase 0 Feel Proof)

**Files:**
- Create: `res://scripts/player/PlayerController.gd`, `res://scenes/player/CrescentPlayer.tscn`
- Create: `res://scripts/combat/EnergyConstruct.gd`, `res://scripts/combat/ArcBridge.gd`
- Test: `res://tests/test_player_sim.gd` (registered in `res://tests/run_gates.gd`)

**Interfaces:**
- Consumes: `TuningConfig`, `GestureClassifier`, `CombatResolver`, `GameState`
- Produces: `CrescentPlayer` (`CharacterBody3D` locked to `Z = 0`) emitting `cast_executed(shape_data, is_fresh)`, `parry_landed(pos)`, `boost_started(dir)`, `integrity_changed(hp)`, `energy_changed(en)`, `air_boosts_changed(count)`; `EnergyConstruct` supporting Line (with `ricochet_unlocked` wall bounce), Clockwise/Reverse Crescent, Radial Burst, and Raw custom polyline; `ArcBridge` 5s one-way platform.

- [ ] **Step 1: Write failing simulation tests in `res://tests/test_player_sim.gd` verifying:**
  - 8-way boost travels equal distance (`~1.425 m`) in cardinal and diagonal directions at `0` energy cost
  - Shield-boost preserves identical boost speed to unshielded boost
  - 3rd air boost blocked until landing or aerial refresh
  - **Review Focus #3:** Casting when `energy < cost` rejects cleanly without mutating `energy` or locking drawing state
  - Ricochet bounce triggers once off solid wall when `GameState.ricochet_unlocked == true`
- [ ] **Step 2: Run gate command — verify FAIL.**
- [ ] **Step 3: Implement `PlayerController.gd`, `EnergyConstruct.gd` (with procedural `ImmediateMesh` 3D glowing ribbon + gold Fresh Ink edge), `ArcBridge.gd`, and `CrescentPlayer.tscn`.**
- [ ] **Step 4: Run gate command — verify PASS.**
- [ ] **Step 5: Commit (`feat: implement Phase 0 PlayerController, 8-way boost, RS drawing, and constructs`).**

---

### Task 5: 2.5D Cel-Shader, Mixamo Retargeting & Sunline Skyway Visual Benchmark Room (Phase 1)

**Files:**
- Create: `res://scripts/visual/ToonShader.gdshader`
- Create: `res://scripts/visual/HeroRigSetup.gd`
- Create: `res://scenes/stages/BenchmarkRoom.tscn`
- Create: `res://scenes/ui/GameHUD.tscn`
- Test: `res://tests/test_benchmark_room.gd` (registered in `res://tests/run_gates.gd`)

**Interfaces:**
- Consumes: `CrescentPlayer.tscn`, `res://assets/animations/exported-model.glb`
- Produces: `ToonShader.gdshader` (2-band cel ramp + sky rim-light + emissive cyan/gold support), `HeroRigSetup.gd` (loads `exported-model.glb`, strips `_RM` root-motion position tracks, maps clips `Idle_A`, `Run_Anime`, `Jump_Start/air/Land`, `Flying_Forward_Super`, `Shield_Dash_RM`, `Spell_Simple_Enter/Idle/Shoot`, `Power_Burst`, `Defend`, `Hit_Knockback`, `Death_A`, `Victory_Fist_Pump` onto hot-swappable cel-shaded placeholder humanoid), `BenchmarkRoom.tscn` (sunlit sky, 3 platform elevations, parallax layer slots ready for GPT art drop-in, low-FOV `25°` camera, minimal `GameHUD`).

- [ ] **Step 1: Write failing test in `res://tests/test_benchmark_room.gd` verifying `BenchmarkRoom.tscn` instantiates cleanly, `HeroRigSetup` maps all required Mixamo clips with **Review Focus #4** (`Shield_Dash_RM` root position track stripped so visual root stays at local `(0,0,0)`), and `GameHUD` binds all player signals.**
- [ ] **Step 2: Run gate command — verify FAIL.**
- [ ] **Step 3: Implement `ToonShader.gdshader`, `HeroRigSetup.gd`, `GameHUD.tscn`, and `BenchmarkRoom.tscn`.**
- [ ] **Step 4: Run gate command — verify PASS.**
- [ ] **Step 5: Commit (`feat: build Phase 1 Sunline Skyway Visual Benchmark Room, toon shader, and Mixamo retargeting`).**

---

### Task 6: The 4 Physical-Problem Enemies (Chaser, Shieldbearer, Glider, Lancer)

**Files:**
- Create: `res://scripts/enemies/EnemyBase.gd`
- Create: `res://scripts/enemies/EnemyChaser.gd`, `EnemyShieldbearer.gd`, `EnemyGlider.gd`, `EnemyLancer.gd`
- Create: `res://scenes/enemies/Chaser.tscn`, `Shieldbearer.tscn`, `Glider.tscn`, `Lancer.tscn`
- Test: `res://tests/test_enemies.gd` (registered in `res://tests/run_gates.gd`)

**Interfaces:**
- Consumes: `CombatResolver`, `ToonShader.gdshader`
- Produces: `EnemyBase` (`take_hit(damage, impact_pos, knockback, is_radial) -> bool`, `defeated` signal) and 4 cel-shaded modular 3D enemy scenes with telegraphed tells (`0.35s` Chaser lunge, continuous curved Electric Blue shield on Shieldbearer, aerial strafing on Glider, `0.45s` golden lock-on ring volley on Lancer).

- [ ] **Step 1: Write failing tests in `res://tests/test_enemies.gd` verifying Shieldbearer blocks front hits and takes back/radial hits, Lancer fires telegraphed parryable projectiles, and aerial enemy KO triggers `+1` Air Boost refresh.**
- [ ] **Step 2: Run gate command — verify FAIL.**
- [ ] **Step 3: Implement `EnemyBase.gd`, the 4 enemy scripts, and their cel-shaded modular 3D scenes; place 1 Shieldbearer + 1 Lancer in `BenchmarkRoom.tscn`.**
- [ ] **Step 4: Run gate command — verify PASS.**
- [ ] **Step 5: Commit (`feat: add 4 physical-problem cel-shaded enemies for Sunline Skyway`).**

---

### Task 7: Boss — Kanon (Electric Blue Eldest Brother, 2-Phase Duel + Ricochet Unlock)

**Files:**
- Create: `res://scripts/boss/BossKanon.gd`, `res://scenes/boss/KanonBoss.tscn`
- Test: `res://tests/test_boss_kanon.gd` (registered in `res://tests/run_gates.gd`)

**Interfaces:**
- Consumes: `EnemyBase`, `CombatResolver`, `GameState`
- Produces: `BossKanon` (Phase 1: telegraphed electric-blue ricochet volleys + front mirror-barrier sweep; Phase 2 at `≤50%` HP with `0.85s` aura telegraph: aerial dive-dashes + 2 Chaser spawns; `boss_defeated` signal sets `GameState.ricochet_unlocked = true` and saves).

- [ ] **Step 1: Write failing tests in `res://tests/test_boss_kanon.gd` verifying Phase 1 → Phase 2 transition at 50% HP, **Review Focus #5** (`reset_encounter()` clears all boss projectiles/adds and restores Phase 1), and defeat unlocks `GameState.ricochet_unlocked`.**
- [ ] **Step 2: Run gate command — verify FAIL.**
- [ ] **Step 3: Implement `BossKanon.gd` and cel-shaded `KanonBoss.tscn` (Electric Blue / Pearl White / Cobalt palette with unfolding mirror-cannon visual).**
- [ ] **Step 4: Run gate command — verify PASS.**
- [ ] **Step 5: Commit (`feat: implement 2-phase Kanon boss duel and Ricochet unlock`).**

---

### Task 8: Full 4-Sector Sunline Skyway, Checkpoints, Pit Recovery & Title/Victory Flow (Phase 2)

**Files:**
- Create: `res://scenes/stages/SunlineSkyway.tscn`
- Create: `res://scripts/stages/SectorManager.gd`
- Create: `res://scenes/ui/TitleScreen.tscn`, `res://scenes/ui/VictoryOverlay.tscn`
- Test: `res://tests/test_e2e_smoke.gd` (registered in `res://tests/run_gates.gd`)

**Interfaces:**
- Consumes: `CrescentPlayer`, all 4 enemies, `BossKanon`, `GameHUD`, template `PauseMenu`/`DebugOverlay`, `GameState`, `SaveManager`
- Produces: Complete playable flow `TitleScreen → SunlineSkyway (Sectors 1–4 + Driver Lab shortcut) → VictoryOverlay (Replay with Ricochet / Driver Lab)`.

- [ ] **Step 1: Write failing end-to-end smoke test in `res://tests/test_e2e_smoke.gd` covering:**
  - Title → Sunline Skyway load → Sector 1–4 progression
  - **Review Focus #5:** Sector 3 pit-fall deals `-15` Integrity and teleports Crescent to last safe grounded ledge; KO resets current sector cleanly
  - Kanon defeat displays VictoryOverlay with `ricochet_unlocked == true` and cleanly restarts on Replay
- [ ] **Step 2: Run gate command — verify FAIL.**
- [ ] **Step 3: Implement `SectorManager.gd`, 4-sector `SunlineSkyway.tscn` (angled reflector walls, checkpoints, pit-recovery volumes, room camera clamping), `TitleScreen.tscn`, and `VictoryOverlay.tscn`.**
- [ ] **Step 4: Run full gate command `/usr/local/bin/godot --headless --path . --script res://tests/run_gates.gd` — verify all tests PASS (`EXIT 0`).**
- [ ] **Step 5: Commit (`feat: complete Phase 2 Sunline Skyway vertical slice, checkpoints, and Title/Victory flow`).**

---

## Self-Review Check (Completed)
- **Spec coverage:** Covers `docs/GDD.md` Phases 0–2 (all v0.5+ physics, Hybrid + Raw + Fresh Ink, Defense priority, 4 enemies, Kanon 2-phase boss, Ricochet unlock, Mixamo retargeting, toon shader, Benchmark Room, 4-sector Sunline Skyway, Game OS integration, and headless gates). Phases 3–6 (Zippora, Hector, Tyra, Construct Overdrive, Adaptive Bosses, Skylight Engine Finale) remain cleanly queued for the next plan once the Vertical Slice proves out.
- **Review Focus:** All 5 high-risk failure modes are explicitly pinned to unit/smoke tests in Tasks 2, 3, 4, 5, 7, and 8.
- **Type consistency:** `TuningConfig`, `GestureClassifier.classify`, `CombatResolver`, `GameState.ricochet_unlocked`, and `EnemyBase.take_hit` signatures match across all tasks.
