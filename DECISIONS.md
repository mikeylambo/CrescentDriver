# DECISIONS.md — Crescent Driver

| Date | Decision | Reason | Affected Systems |
|---|---|---|---|
| 2026-12-04 | Canonical Hero = Sleek Bodysuit (`V1.0 / Final Design`) | Strongest silhouette; cleanest to rig & cel-shade | Character art, 3D pipeline |
| 2026-12-04 | Pipeline = 2.5D Godot 4 + Mixamo (`exported-model.glb`) | Avoids hand-drawn sprites; leverages existing 250+ Mixamo animation library | Rendering, Animation |
| 2026-12-04 | Drop v0.7 penalties & v0.8 Property Lab/Residual Energy from Slice | v0.5 felt best; "less is more"; Resonance felt flat in playtest | Combat, HUD, Progression |
| 2026-12-04 | Full campaign = 4 Sibling Rivals + Skylight Engine Finale | Zero filler properties; centers sibling rivalry, color psychology, and Christian virtue/growth arc | Story, Bosses, Stages |
| 2026-12-04 | Ban AI-generic buzzwords (*Null, Vector, Warden, etc.*) | Grounded, human, memorable world identity | Naming, Copy, Lore |
| 2026-12-04 | Timed Parry works on both projectiles and melee contact (+15 Energy) | Makes Chasers and Boss dive-dashes feel reactive and rewarding | Combat, Boss AI |
| 2026-12-04 | Locked Kanon [B] V1.0 (~5-head unified family sheet) | Matches Crescent/Hector/Zippora/Tyra proportions & ring-boot motif | Boss art, 3D pipeline |
| 2026-12-04 | Shift stage backdrops to clean deep twilight-slate (`#0D172B → #1C304F`) | Maximizes foreground readability of cyan/gold kinetic energy constructs & pearl-white armor; dawn breaks at Skylight Engine finale | Visual direction, Stages, VFX |
| 2026-12-07 | Godot movement & drawing match v0.5 1:1, enforced by `tests/feel` (27 scripted scenarios vs. prototype traces, ≤1 cm) | Port had drifted: one-way platforms blocked from the side/below, analog stick deadzone-rescaled (slow half-tilt, lost diagonals), RT tripped at 20%, single-sample flicks dropped/turned into quick-casts, merged classifier misread mouse loops | Player, GestureClassifier, Tuning, Tests |
| 2026-12-07 | Fixed-height jump, no terminal velocity (`jump_cut_mult 1.0`, `max_fall_speed 60`) | v0.5 has neither; variable jump made LB taps into short hops. Knobs kept in `TuningConfig` | Player movement |
| 2026-12-07 | 3D physics → Jolt; player collider → 0.16 m box | Capsule rolled slowly off ledges (v0.5 drops after 8 cm grace); a box needs Jolt's internal-edge removal to avoid snagging on floor seams under GodotPhysics | Physics, Player |

## 2026-12-08 — Crescent Meshy rig retargeted via SkeletonProfileHumanoid
- `exported-model.glb` imports with `nodes/import_as_skeleton_bones=true` (its Mixamo rig is a node hierarchy, no Skin), so it gets a Skeleton3D that Godot's retargeter can map.
- Bone maps live in `data/retarget/` (`mixamo_bone_map.tres`, `meshy_bone_map.tres`). Both skeletons are renamed to profile bones under unique `%GeneralSkeleton` with rest fixer + silhouette fix, so every Mixamo clip drives any Meshy humanoid with no runtime remap.
- Meshy spine order is Hips→Spine02→Spine01→Spine, mapped to Spine/Chest/UpperChest. Meshy rig has no finger bones; finger tracks are ignored.
- `*.glb.import` files are now tracked (un-ignored) because they carry the retarget settings.
- `HeroRigSetup` loads `Crescent_rigged.glb`, scaled 1.70 m → 1.0 m to match the placeholder footprint, rotated to face +X.
