# AGENTS.md

This project's rules live in **`CLAUDE.md`** (the "Builder Law"). Read it before any change.
It applies to every coding agent, not just Claude. `docs/GDD.md` is the design source of truth.

## Non-negotiable before every commit
```bash
godot --headless --path . --script res://tests/run_gates.gd
godot --headless --path . --fixed-fps 60 --script res://tests/feel/feel_harness.gd   # must exit 0
godot --headless --path . --fixed-fps 60 --script res://tests/live_gates.gd   # must exit 0
```
- `run_gates.gd` can report green while a suite crashed: check its output for `SCRIPT ERROR`
  and make sure the pass count did not drop.
- The feel harness compares the player against the v0.5 browser prototype
  (`docs/prototypes/crescent-driver-v0.5.html`). If it fails, the change altered game feel.
  Fix the code. Do not loosen the tolerance or regenerate the goldens to make it pass.
  The goldens only change when the prototype itself changes (see `tools/feel/README.md`).

## Don't "clean up" these (they are deliberate, and the feel tests depend on them)
- One-way platforms use per-body collision exceptions (`_update_oneway_platforms`), not mask swaps.
- Stick input is read raw (`_read_pad`), not via `Input.get_axis` (Godot's deadzone rescale breaks feel).
- `GestureClassifier` has two analyzers on purpose: stick sweep vs. mouse/raw path geometry.
- Player collider is a 0.16 m box on Jolt physics; a capsule rolls off ledges.

Log meaningful decisions in `DECISIONS.md`.
