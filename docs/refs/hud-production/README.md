# Crescent Driver HUD production art

The individual transparent PNGs are in `assets/textures/ui/hud-production/`. Place the frames and fill pieces in screen space. The matching concept sheets in `ui/` retain their original solid backgrounds for cropping.

| Piece | Asset pixels | At 50% scale |
| --- | ---: | ---: |
| Empty player panel and portrait frame | 960 × 220 | 480 × 110 |
| Integrity, energy, unlit, and low-health segments | 40 × 36 | 20 × 18 |
| Empty ten-segment tray | 466 × 48 | 233 × 24 |
| Blank label tag | 172 × 48 | 86 × 24 |
| Ready, spent, and refilling AIR rings | 64 × 64 | 32 × 32 |
| Empty boss frame and name plate | 1800 × 110 | 900 × 55 |
| Gold health and white damage fills | 64 × 36 | Stretch to fit |

Use a 44 px horizontal stride for ten segments at source scale. The top-left position of the first segment within the tray is (18, 6). Stretch the boss fill horizontally. Clip it to the slanted channel if you want the exact outline of the frame. The player portrait aperture is centered at (129, 110) with a radius of 66 px inside the rim.

The five 1024 × 1024 stage textures are in `assets/textures/stage-surfaces/`. The main PNGs retain the original orientation. The `edge-matched/` variants mirror the art on both axes to give matching opposite edges.
