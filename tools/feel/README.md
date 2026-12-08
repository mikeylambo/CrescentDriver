# v0.5 feel parity tooling

The browser prototype (`docs/prototypes/crescent-driver-v0.5.html`) is the feel reference.
These scripts replay scripted gamepad input through it headless and record golden traces
that `tests/feel/feel_harness.gd` replays through the real Godot player.

```bash
node tools/feel/scenarios.js     # writes tests/feel/scenarios.json
node tools/feel/proto_trace.js   # writes tests/feel/proto_out.json (prototype goldens)
godot --headless --path . --fixed-fps 60 --script res://tests/feel/feel_harness.gd
```

Add a scenario to `scenarios.js` whenever something "feels off": describe it as frames of
`{lx, ly, lb, rb, lt, rt, rx, ry, b}` (screen space, y down — same as the prototype's gamepad),
regenerate, and the harness will show exactly which frame the Godot player diverges on.
