# CLAUDE.md — Crescent Driver Builder Law

Source of truth: `docs/GDD.md`. Read this every session. (`AGENTS.md` / `GEMINI.md` point other coding agents here; keep them in sync if the gate commands change.)

## Pillars & Design Laws
1. **Expression · Momentum · Geometry · Mastery.**
2. **Movement is freedom; energy is expression.** Standard 8-way boosts are ALWAYS free (`0` energy, 2 air charges, equal distance in all 8 directions, shield-boosting preserves full velocity). Never slow the player while drawing.
3. **Reward craft, never punish convenience.** Quick-cast repeats deal `100%` base damage; Fresh Ink draws earn `+25%` damage and stronger impact VFX. Keep both Hybrid and Raw modes live.
4. **Physical geometry over hidden math.** Directional shields check **actual contact side**, never projectile velocity. No arbitrary rock-paper-scissors damage multipliers.
5. **Pulse Ring shield takes priority over `LT` Guard.** Active Pulse Ring absorbs for free; `LT` tap (`0.22s`) = Timed Parry (`+15` Energy, works on projectiles and melee contact); holding `LT` blocks for `8` Energy only if no Pulse Ring is active.
6. **No AI-generic buzzwords.** Never use *Null, Vector, Warden, Apex, Vanguard, Protocol, Fracture, Aether, Nexus* in code copy, UI, or lore.
7. **Verified, not reported.** Every phase exit condition must be proven in a running Godot 4 build.

## Technical Foundation
- **Engine:** Godot 4.x (GDScript, 60 Hz fixed step, strict 2D gameplay plane `Z = 0`, 2.5D cel-shaded visuals).
- **Reuse:** Lift Game OS, UI menus, checkpoints, room camera, ability flags, and `godot_mcp` from `GODOT_2D_Platformer_Metroidvania_Template.zip`. Port v0.5 constants (`docs/prototypes/crescent-driver-v0.5.html`) into `res://data/TuningConfig.tres`.
- **Animations:** Retarget `exported-model.glb` (`mixamorig`, skeleton-only, 250+ clips) via `SkeletonProfileHumanoid` onto a hot-swappable cel-shaded placeholder humanoid. Strip root-motion from `_RM` clips.
- **No Meshy Blocker:** Enemies, bosses, and modular platforms are cel-shaded 3D procedural/modular meshes.

## Gate Command
Run before every commit:
```bash
godot --headless --path . --script res://tests/run_gates.gd
godot --headless --path . --fixed-fps 60 --script res://tests/feel/feel_harness.gd   # v0.5 feel parity, must exit 0
godot --headless --path . --fixed-fps 60 --script res://tests/live_gates.gd   # spawns, shards, ghosts in real frames; must exit 0
```
Note: `run_gates.gd` does not fail on GDScript runtime/parse errors inside a suite (the suite just stops early and the pass count drops). Check for `SCRIPT ERROR` in its output.

## Autonomous Rules
- Build phase-by-phase per `docs/GDD.md §40`, keeping the game playable at every commit.
- Use working defaults from `§46` and append meaningful calls to `DECISIONS.md`.
