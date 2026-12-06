extends RefCounted
## Per-level "skyline" config: everything about the world BEYOND the playable area in one table, so a later
## level swaps one entry instead of editing code. Used by scripts/level/sky/world_beyond.gd (built by
## areas/x_sky49.gd). Level 1 = "skyharbor"; the level node may set `skyline_id` to pick another entry.
##   sky      overrides for the shader params of shaders/sky_skyharbor.gdshader (colours, planet, ...)
##   env      Environment overrides (fog depth/curve/colour, tonemap ...), applied once at build
##   layers   far silhouette rings (shaders/skyline_far.gdshader): distance, tone, haze, density, heights
##   phone    layers kept on the phone tier (cheaper: no window lights / airships)

const LEVELS := {
	"skyharbor": {
		"sky": {},
		"env": {},
		"layers": [
			# far to near. r = ring radius (m), tone = silhouette colour, haze = 0..1 mix toward the live fog colour
			{ "r": 2050.0, "tone": Color(0.66, 0.62, 0.78), "haze": 0.66, "seed": 3.0, "cols": 140.0, "isl": 11.0, "city_h": 0.26, "top": 0.30, "lights": 0.0, "ships": 0.0 },
			{ "r": 1500.0, "tone": Color(0.6, 0.57, 0.74), "haze": 0.5, "seed": 11.0, "cols": 110.0, "isl": 9.0, "city_h": 0.34, "top": 0.30, "lights": 0.0, "ships": 2.0 },
			{ "r": 1050.0, "tone": Color(0.5, 0.5, 0.68), "haze": 0.34, "seed": 23.0, "cols": 80.0, "isl": 7.0, "city_h": 0.4, "top": 0.30, "lights": 0.5, "ships": 3.0 },
		],
		"phone_layers": [0, 2],
	},
}

static func get_cfg(id: String) -> Dictionary:
	return LEVELS.get(id, LEVELS["skyharbor"])
