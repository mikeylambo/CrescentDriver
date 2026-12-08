# District parallax art

Each district's component textures live in `assets/textures/parallax/<district>/`. The PNGs beside this README show the four-layer stack at a 2048 × 1024 viewport.

| Texture | Pixels | Alpha | Horizontal repeat |
| --- | --- | --- | --- |
| `sky.png` | 2048 × 1024 | Opaque | Off |
| `far.png` | 4096 × 1024 | Transparent above skyline | On |
| `mid.png` | 4096 × 1536 | Transparent around architecture | On |
| `near.png` | 4096 × 768 | Transparent above foreground | On |

The preview draws sky, far, mid, and near in that order. Sky fills the viewport. The transparent layers are shown at 50% scale, with mid and near bottom-aligned and far lifted about 100 viewport pixels (174 for Skylight Engine, to reveal its horizon rings). This branch supplies art and previews for scene integration.
