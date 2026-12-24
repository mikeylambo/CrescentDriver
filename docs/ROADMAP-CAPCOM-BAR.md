# Crescent Driver — Capcom-Bar Gold Master Roadmap

**Baseline:** Phases 0–6 complete (`323/323` passing headless Godot 4.7 gates), Impact Juice live, WebGL 2 build deployed at `https://crescent-driver.vercel.app`, 21 Meshy Multi-View 4-angle T-pose PNGs archived in `docs/refs/meshy-multiview/`.

This document tracks every remaining pillar required to elevate **Crescent Driver** from a complete full-systems prototype to a commercial flagship 2.5D action-platformer (*Mega Man 11* × *Devil May Cry* × *Hi-Fi Rush* bar).

---

## Pillar Status Overview

| # | Pillar | Status | Owner / Notes |
|---|---|---|---|
| 1 | Real 3D Characters, Skinned Animation & Secondary Motion | Planned | Meshy `.glb` generation + Mixamo `SkeletonProfileHumanoid` retargeting (Claude / Blender pass) |
| 2 | True Level Design & Signature District Gimmicks | Planned | 6–10 room scrolling stages + per-sibling mechanical gimmicks + modular 3D kit |
| 3 | **Bespoke UI, HUD Craft & Screen Transitions** | **In Progress** | `KineticTheme`, `SceneTransition`, lagging Boss HP bar, Portrait/Segmented HUD, Dynamic Glyphs, Animated Results |
| 4 | **Gesture Drawing Polish & Signature Energy VFX** | **In Progress** | Tapered glowing ink ribbon, live shape-lock reticle, Fresh Ink gold pulse, dual-layer construct visuals, WebGL shader pre-warm |
| 5 | Boss Presentation, Enemy Synergy & Live Style Meter | Planned | Boss intro title cards, Phase-2 arena transforms, parry/dodge telegraph language, enemy physics reactions |
| 6 | Original Music, Layered Foley & Voice Barks | Planned | 7–8 original tracks, layered foley, anime voice barks, Godot `AudioBusLayout` |
| 7 | Storytelling, Cutscenes & True Finale Set-Piece | Planned | Playable tutorial prologue, portrait dialogue system, 4-sibling co-op Skylight Engine set-piece, wired Credits |
| 8 | Replay Loop, Secrets & Meta-Progression | In Progress | Done: Prism Shards, suits, gallery, Time Attack ghosts. Left: Sound Test (needs music), training dummy |
| 9 | **Accessibility, Settings & Save Management** | **In Progress** | 3 Save Slots, Difficulty Presets (`Story / Standard / Driven / Raw Master`), Deadzone/Assist/Colorblind Shapes, Key Remapping |
| 10 | Release Engineering & Distribution | Planned | Automated GitHub Actions Web/macOS/Windows/Linux builds, custom HTML5 loader, multi-browser WebGL profiling |

---

## Detailed Pillar Specifications

### 1. Real 3D Characters, Skinned Animation & Secondary Motion
- Export Meshy Multi-View `.glb` models (~15k–25k quads, Symmetry OFF for Crescent & Kanon) from `docs/refs/meshy-multiview/`.
- Retarget `assets/animations/exported-model.glb` onto skinned rigs via `SkeletonProfileHumanoid`.
- Add hit-flash shader overlay, grounded blob/drop shadows beneath every airborne actor, and secondary motion (coat tails, hair, Tyra's separate `drafting-halo-accessory`).

### 2. True Level Design & Signature District Gimmicks
#### Sibling Geometry Review (gate: before new sibling stages, enemies or boss patterns)
Status: Planned, after the Focus playtest. Mike approves the result.

Working draft, not final:
- Kanon: lines and angles
- Zippora: circles and rotation
- Hector: division and branching
- Tyra: enclosure

For each sibling, check the language against:
- Virtue, and how it became twisted
- Name meaning
- Color scheme and silhouette
- Theme, and the reason behind their "No"
- District, enemies and boss attacks
- The power Crescent gains (powers are open to change)

Pass when:
- Each language expresses the virtue, not just the look
- All four are easy to tell apart without color
- Each works as a map layout, an enemy formation and an attack pattern
- Crescent's freehand drawing contrasts with all four

Existing story and dialogue are placeholder. The sibling names,
virtues and themes are what hold weight.

#### Level design and gimmicks
- Expand each district from 4 arena boxes into 6–10 connected scrolling rooms with camera locks, vertical shafts, mid-bosses, checkpoints, and secrets.
- **Sunline Skyway:** High-speed sky-rail cars, angled Ricochet mirror banks, boost rails.
- **Pendulum Works:** Swinging clockwork pendulums (rideable/parryable), conveyor gears, collapsing decks.
- **Canopy Terraces:** Wind updrafts, shatterable glass domes, growing light-bridges, vertical canopy shafts.
- **Keystone Heights:** Shifting hardlight grids, laser gates, Construct Overdrive blueprint sockets.

### 3. Bespoke UI, HUD Craft & Screen Transitions *(Building Now)*
- Custom `KineticTheme` (`#0D172B` deep twilight panels, `#2EE8FF` / `#0077FF` beveled frames, `#FFB020` focus highlights).
- Upgraded `GameHUD`: Crescent portrait badge, segmented Integrity & Energy bars, thruster Air Boost pips, color-coded Sibling Rule pill, Boss HP bar with delayed crimson/gold chip-drain lag, live Style Rank badge (`C/B/A/S/CRESCENT`), and auto-switching Controller/KB glyph prompts.
- `SceneTransition` autoload: smooth diagonal kinetic wipe curtain across all scene transitions.
- Upgraded `VictoryOverlay` with full Results breakdown (Clear Time vs Par, Style Score, Rank stamp, New Best badge).

### 4. Gesture Drawing Polish & Signature Energy VFX *(Building Now)*
- Live tapered glowing ink ribbon in `PlayerController` that pulses **gold** when crossing Fresh Ink length and displays a live **Shape-Lock preview label** (`LINE / CRESCENT / CIRCLE / ARCH / RAW`) before release.
- Distinct visual treatments per construct & sibling rule (Fresh Ink gold rim, Afterimage translucent amber echo, Split emerald prism, dual-ring Pulse Ring shockwave, hardlight grid frame on `KineticConstruct`).
- Startup shader pre-warming to prevent WebGL 2 first-cast compile stutter.

### 5. Boss Presentation, Enemy Synergy & Live Style Meter
- 1.5s skippable Boss Intro poses + kinetic name banners (*KANON · SUNLINE COMMAND*).
- Phase-2 arena transformations per sibling.
- Clear parryable (gold glint + chime) vs. unparryable (crimson warning) telegraph language + enemy launch/juggle/wall-splat reactions.

### 6. Original Music, Layered Foley & Voice Barks
- 7–8 original tracks (Title, Hub, 4 Districts, Boss + Phase-2 layer, Skylight Twilight → Dawn finale, Victory).
- Surface footsteps, pitch-reactive crystalline draw loop, armor shatter foley, and short voice barks.
- Proper Godot `AudioBusLayout` (`Master / Music / SFX / Voice / UI`).

### 7. Storytelling, Cutscenes & True Finale Set-Piece
- 2–3 min playable Prologue Tutorial teaching movement, drawing, Fresh Ink, and Timed Parry through level layout.
- Animated portrait dialogue system with expressive busts and pre/post-boss banter.
- Multi-stage Skylight Engine Finale where all 4 reconciled siblings appear on-deck with co-op assists, flowing into Ending Cutscene + wired `CreditsScene.gd`.

### 8. Replay Loop, Secrets & Meta-Progression
- Hidden *Prism Shards* per district encouraging backtracking with later sibling rules.
- Unlockable Crescent suits, Concept Art Gallery (18+ locked art sheets), Sound Test, DPS/Frame-Data Training Dummy in `BenchmarkRoom`, and Time Attack Ghost Replays.

### 9. Accessibility, Settings & Save Management *(Building Now)*
- **3 Save Slots** (`save_slot_1..3.json`) with New Game / Continue / Delete + legacy `save.json` migration.
- **Difficulty Presets:** `Story` (0.65× dmg, +25% regen), `Standard` (1.0×), `Driven` (1.35× dmg), `Raw Master` (1.5× dmg, Raw Mode locked, 1.35× Fresh Ink bonus).
- **Live Controls & Accessibility:** Deadzone stepper (`0.15–0.50`), Hybrid Assist (`HIGH / MID / LOW`), Colorblind Telegraph Shapes toggle (`◆ / ▲ / ●`), and live Keyboard Remapping (`Jump`, `Boost`, `Guard`, `Draw`, `Construct` + Reset Defaults) persisted in `SaveManager`.

### 10. Release Engineering & Distribution
- Disconnect Vercel GitHub auto-deploy or automate Web + desktop builds via GitHub Actions.
- Custom branded HTML5 WebGL loader/favicon and cross-browser 60 FPS profiling.
