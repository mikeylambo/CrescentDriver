extends RefCounted

## Layered backdrop presets, one per district. PLACEHOLDER DATA: the art layer reuses the current
## single district painting; sky colours and skyline silhouettes are procedural stand-ins.
## When final per-layer art lands, set a layer's "texture" (mode 0) and it drops straight in.
##
## Layer keys:
##   mode     0 art texture · 1 sky gradient · 2 procedural skyline silhouette
##   texture  res:// path (mode 0)
##   depth    z (play plane is 0; more negative = farther)
##   size     quad size in metres (farther layers need bigger quads to fill the view)
##   y        quad centre height
##   follow   0..1 how much the layer tracks the camera (1 = pinned to camera, i.e. infinitely far)
##   drift    UV scroll per second (ambient motion: clouds, trains)
##   calm     how strongly the Calm Backdrop grade applies to this layer (0..1+)
##   tint     multiply colour; sky_top / sky_bottom (mode 1); silhouette / seed / height / lights (mode 2)
##
## Progression: sky goes from cool morning (Sunline) toward warm dawn (Skylight finale) — a
## stand-in arc until the story map decides the real one.

const SKY_LAYER := {"mode": 1, "depth": -40.0, "size": Vector2(130, 62), "y": 6.0, "follow": 0.95, "drift": Vector2(0.004, 0), "calm": 0.6}

static func get_preset(id: String) -> Array:
	match id:
		"sunline", "benchmark":
			return _district("res://assets/textures/parallax/sunline_backdrop.png", Color(0.28, 0.36, 0.56),
				Color(0.34, 0.55, 0.88), Color(0.82, 0.90, 0.99), Color(0.32, 0.42, 0.62, 0.55), 1.0)
		"pendulum":
			return _district("res://assets/textures/parallax/pendulum_backdrop.jpg", Color(0.36, 0.30, 0.22),
				Color(0.42, 0.56, 0.80), Color(0.95, 0.88, 0.76), Color(0.42, 0.36, 0.30, 0.55), 2.0)
		"canopy":
			return _district("res://assets/textures/parallax/canopy_backdrop.jpg", Color(0.22, 0.38, 0.34),
				Color(0.40, 0.60, 0.78), Color(0.86, 0.95, 0.88), Color(0.24, 0.40, 0.36, 0.55), 3.0)
		"keystone":
			return _district("res://assets/textures/parallax/keystone_backdrop.jpg", Color(0.30, 0.24, 0.44),
				Color(0.40, 0.42, 0.76), Color(0.96, 0.84, 0.86), Color(0.34, 0.28, 0.48, 0.55), 4.0)
		"skylight":
			return _district("res://assets/textures/parallax/skylight_backdrop.jpg", Color(0.24, 0.30, 0.48),
				Color(0.50, 0.46, 0.78), Color(1.0, 0.80, 0.58), Color(0.36, 0.30, 0.42, 0.55), 5.0)
		"challenge":
			return _district("res://assets/textures/parallax/keystone_backdrop.jpg", Color(0.24, 0.24, 0.42),
				Color(0.36, 0.40, 0.74), Color(0.86, 0.86, 0.96), Color(0.30, 0.30, 0.48, 0.55), 6.0)
		"bossrush":
			return _district("res://assets/textures/parallax/sunline_backdrop.png", Color(0.24, 0.28, 0.44),
				Color(0.30, 0.40, 0.74), Color(0.86, 0.84, 0.94), Color(0.28, 0.32, 0.50, 0.55), 7.0)
	return []

static func _district(art: String, mood: Color, top: Color, bottom: Color, sil: Color, seed: float) -> Array:
	var sky := SKY_LAYER.duplicate()
	sky["sky_top"] = top
	sky["sky_bottom"] = bottom
	return [
		sky,
		{"mode": 2, "depth": -26.0, "size": Vector2(90, 40), "y": 9.0, "follow": 0.7, "drift": Vector2.ZERO, "calm": 0.8,
			"silhouette": sil, "seed": seed, "height": 0.5, "lights": 0.5},
		{"mode": 0, "texture": art, "mood": mood, "depth": -13.0, "size": Vector2(36, 18), "y": 2.8, "follow": 0.35, "calm": 1.0, "art": true},
		{"mode": 2, "depth": -7.0, "size": Vector2(30, 10), "y": 0.4, "follow": 0.12, "drift": Vector2.ZERO, "calm": 0.5,
			"silhouette": Color(sil.r * 0.55, sil.g * 0.55, sil.b * 0.6, 0.7), "seed": seed + 40.0, "height": 0.45, "lights": 0.25},
	]
