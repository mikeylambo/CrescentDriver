# Crescent Driver — Phases 3 & 4 (Depth + Full Campaign) Implementation Plan

> **For agentic workers:** Executing inline via `superpowers:executing-plans` with strict RED→GREEN TDD per task and a final whole-branch Pro review.

**Goal:** Build Phase 3 Depth (Afterimage, Split, Construct Overdrive, Adaptive Boss Pattern Recognition) and Phase 4 Full Campaign (4 remaining enemies, Siblings Zippora / Hector / Tyra, Districts 2–4, District Select UI, and The Skylight Engine Finale with twilight→dawn transition).

**Architecture:** Extends the verified `Z = 0` planar Godot 4 vertical slice (`146/146` gates passing) without altering v0.5+ movement feel. All new projectiles, echoes, temporary walls, and overdrive constructs tag `"transient_entities"` for leak-free sector resets.

**Spec:** `docs/GDD.md` & `CLAUDE.md`

## Review Focus
1. **No Split double-hit or Echo carryover:** Division/Split sets parent inactive immediately before hit loop; Afterimage echoes clear cleanly on `clear_transient_entities()` / sector reset.
2. **Construct Overdrive safety:** Overdrive ramps/bounce pads tag `"temporary_platforms"` so they never corrupt `safe_ledge_pos`.
3. **Adaptive Boss fairness:** `PatternTracker` adapts *between phases only* and changes spatial behavior, never damage multipliers.
4. **Skylight Engine Raw Climax:** Both Hybrid big loops and Raw freeform arcs work cleanly to stabilize the 4 rings, and dawn transition completes cleanly without breaking Victory UI focus.
5. **Backward compatibility:** All 146 existing Vertical Slice tests continue to pass untouched.

## Tasks
- Task 1: Progression, Afterimage, Split & Construct Overdrive (`GameState`, `SaveManager`, `KineticConstruct`, `PlayerController`, `EnergyConstruct`)
- Task 2: 4 Remaining Enemies (`Swarmlet`, `Tether`, `Bumper`, `Drafter`)
- Task 3: `PatternTracker` + Sibling Bosses (`Zippora`, `Hector`, `Tyra`)
- Task 4: Districts 2–4 (`PendulumWorks`, `CanopyTerraces`, `KeystoneHeights`) + `DistrictSelect` UI
- Task 5: Finale — `The Skylight Engine` (`SkylightEngine.tscn` + `SkylightEngineController.gd` + dawn sky shift)
- Task 6: Final Whole-Branch Review (`pro` model) + TDD fix pass
