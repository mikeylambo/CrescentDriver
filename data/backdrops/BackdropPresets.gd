extends RefCounted

## Layered backdrop presets per district. Art: assets/textures/parallax/<district>/{sky,far,mid,near}.png
## (docs/refs/district-parallax). Layers are laid out from the live camera so each looks the same at any
## resolution: "fit": "fill" covers the view (sky); "fit": "tile" makes one texture repeat one view wide
## (width_frac) and bottom-aligns it to the view, lifted by `lift` (so the art starts near the play floor, not under it) (fraction of view height).
##
## Keys: texture, depth (z; play plane is 0), follow (0 = scrolls with the world like the play layer,
## 1 = pinned to the camera / infinitely far), drift (UV/s ambient motion), calm (Calm Backdrop strength).
## Older procedural keys (mode 1 sky gradient, mode 2 skyline) still work for rooms without art.

const DIRS := {
	"sunline": "sunline-skyway", "benchmark": "sunline-skyway", "bossrush": "sunline-skyway",
	"pendulum": "pendulum-works", "canopy": "canopy-terraces",
	"keystone": "keystone-heights", "challenge": "keystone-heights", "skylight": "skylight-engine",
}

static func get_preset(id: String) -> Array:
	if not DIRS.has(id):
		return []
	var d := "res://assets/textures/parallax/%s/" % DIRS[id]
	var far_lift := 0.27 if id == "skylight" else 0.20   # Skylight lifts far to reveal its horizon rings
	return [
		{"texture": d + "sky.png", "fit": "fill", "depth": -60.0, "follow": 0.97, "drift": Vector2(0.002, 0), "calm": 0.6},
		{"texture": d + "far.png", "fit": "tile", "width_frac": 1.0, "lift": far_lift, "depth": -42.0, "follow": 0.85, "calm": 0.8},
		{"texture": d + "mid.png", "fit": "tile", "width_frac": 1.0, "lift": 0.12, "depth": -26.0, "follow": 0.6, "calm": 1.0, "art": true},
		{"texture": d + "near.png", "fit": "tile", "width_frac": 1.0, "lift": 0.07, "depth": -12.0, "follow": 0.3, "calm": 0.7},
	]
