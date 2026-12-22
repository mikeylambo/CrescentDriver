# Playtest sheet

Play the web build, or run the project in Godot 4.7. The feel gate and the other gates pass on every commit.

**When you finish, use Pause → Copy Playtest Report and paste it back.** It covers the stage you are in, so copy it before leaving. It includes frame rate, so it also answers the 60 FPS question for that machine.

## Setup (Mac)
1. `git checkout main && git pull`
2. `git lfs pull`. Without this the character models are empty placeholders.
3. Open in Godot 4.7 and run (F5). The title screen is the main scene.
4. To see the first-time button prompts again: Pause → **Replay Button Prompts**.

## Play this route (about 30–40 min)
1. **Story:** Sunline Skyway → Pendulum Works → Canopy Terraces → Keystone Heights, each through its boss.
2. **Skylight Engine:** once all four are cleared.
3. **Boss Rush:** all four in a row (Mastery Modes).
4. **One Challenge Room.**
5. **Play once on keyboard and once on a controller.** The prompts and pause-menu controls should switch icons on their own.

## What to answer (a sentence each is plenty; screen-record anything odd)

**1. Clarity:** in the busiest moments, can you always see your drawn shape first, then enemies, then the stage?
- Try **Pause → Calm Backdrop** on vs off in each district. Which reads better now that the new layered art is in?

**2. Enemies:** do all eight read at speed (Chaser, Shieldbearer, Glider, Lancer, Swarmlet, Tether, Bumper, Drafter)?
- Do any blend into a background?

**3. Bosses:**
- Do the attack animations warn you early enough, or do they look like decoration?
- Is any fight unfair or too easy? **Hector and Tyra now actually shoot.** See "Fixed during the route check" below.
- Does the intro (drop-in + name card, then about 2 s before the fight starts) feel right?
- Does the defeat (slow-mo, kneel, reconciliation line, victory panel about 5 s later) feel right?

**4. Teaching:**
- Did each button prompt appear when you needed it?
- Was anything confusing or missing?

**5. Feel:**
- Anything sluggish or floaty in moving, boosting, drawing or parrying?
- On a 120/144 Hz monitor, does movement look choppy?
- Do hits feel crunchy or sticky? Hit-stop is currently on.

**6. New on 2026-12-22**
- **Spawn rings:** is 0.6 s enough warning, or does it slow the start of an arena?
- **Gliders** now fly at their intended height (a bug kept them near the floor). Are those arenas too hard?
- **Prism Shards:** did you notice a glint without being told? Did the coloured seals make sense?
- **Time Attack ghost:** helpful or distracting? (Pause → Time Attack Ghost)

## Fixed during the route check
- **Hector's and Tyra's attacks never fired.** Their volleys crashed on every shot, a bug in the original boss code. They now fire in both phases. A new gate makes sure every boss actually shoots.
- **Every boss was circling the arena centre at floor height** instead of its spawn point, so it could sink through the deck and would jump after the intro. Each boss now circles its own mark.
- **The victory panel always offered "Test Ricochet in Driver Lab."** It now names the rule you just unlocked.

## Known gaps (not bugs, so don't spend time on them)
- **Boss Rush:** rounds go straight in with no drop-in or name card.
- **Skylight Engine:** the finale's floor is a flat white slab.
- **Audio:** all sounds are generated, and one short music loop plays everywhere.

## Quick changes (tell me the number you want, or edit it yourself)
| Want to change | Where | Now |
|---|---|---|
| How much Calm Backdrop greys the art | `scripts/visual/Backdrop.gdshader` (`calm_desat`, `calm_contrast`, `calm_dim`) | 0.45 / 0.70 / 0.88 |
| Calm Backdrop on or off by default | `scripts/autoload/GameState.gd` (`calm_backdrop`) | on |
| Boss intro hold | `scripts/stages/BossStaging.gd` (`INTRO_HOLD`) | 2.2 s |
| Delay before the victory panel | `scripts/stages/BossStaging.gd` (`REVEAL_DELAY`) | 5.0 s |
| Boss attack, hit and phase animations | `scripts/boss/Boss*.gd` (the clip list passed to `SiblingRigScript.attach`) | see the file |
| Where bosses circle | `scripts/stages/DistrictStage.gd` / `SectorManager.gd` / `BossRushController.gd` | (1.6, 1.5) |
| Hit-stop strength | `scripts/autoload/JuiceManager.gd` (`trigger_hitstop`) | up to 0.16 s at 6% speed |
| Layer scroll speeds and heights | `data/backdrops/BackdropPresets.gd` (`follow`, `lift`) | see the file |
