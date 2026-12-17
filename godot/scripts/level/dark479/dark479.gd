extends Node
## dark479 (2026-12-17): views into the Pier D / Depot 7 container canyon rendered almost black (sky included) whenever
## the camera sat inside env396's docks haze layer. Found with stills from several views and toggles one at a time:
## shadows (all lights), cam146's block hide, post476, the grade/glow/fog/exposure and the scene itself (level hidden)
## made no difference; `--no-env396-air` did, and hiding Haze_docks alone brought the frame back (showing it again took
## it dark again). The haze is a dozen 8 x 3 m soft sprites (x0.8-1.5) kept around Vesk at knee to head height; with
## no near-camera fade on gl_compatibility / the web tier (vfx255's 0.3-1.2 m fade is Forward+ only), a sprite that drifts across the lens fills the view and the frame comes out black (exposure x4
## doesn't lift it: the HDR frame itself is black; the grade's lift turns it navy). Stills park the camera 1 m over
## Vesk, right in that layer, so nearly every canyon view caught it; in play the camera pulled in close in the narrow
## canyon can catch it too.
## Fix (gl_compatibility / web / phone only: where vfx255's own near fade isn't active; Forward+ PC is untouched): the
## haze material fades out near the camera (pixel alpha, gone inside 1.5 m, full from 5 m), like the near-lens fade
## cam269 / vfx255 give puffs. Nothing else changes: same sprites, colour, alpha, count; no new shader,
## light or node; grade / tonemap / glow / Vesk's rim untouched. `--no-dark479` leaves the haze as it was;
## `--dark479-log` prints the patch.
const NEAR_MIN := 1.5
const NEAR_MAX := 5.0
var L: Node
var _tries := 0

func _ready() -> void:
	_patch.call_deferred()

func _patch() -> void:
	var h := L.get_node_or_null("Env396/Env396Air/Haze_docks") as GeometryInstance3D if L else null   # (env396.gd builds it a few frames in)
	if h == null:
		_tries += 1
		if _tries < 240: get_tree().process_frame.connect(_patch, CONNECT_ONE_SHOT)
		elif OS.get_cmdline_user_args().has("--dark479-log"): print("[dark479] no Haze_docks (env396 air off?), nothing to do")
		return
	var m := h.material_override as BaseMaterial3D
	if m == null:
		if OS.get_cmdline_user_args().has("--dark479-log"): print("[dark479] Haze_docks has no BaseMaterial3D: left alone")
		return
	var was := "fade %d %.1f-%.1f" % [m.distance_fade_mode, m.distance_fade_min_distance, m.distance_fade_max_distance]
	# Forward+ PC is left exactly as it is: vfx255 gives the haze its own 0.3-1.2 m near fade there. Only where vfx255
	# is not active (gl_compatibility, web, phone) and the material has no fade of its own does the haze get one.
	if preload("res://scripts/level/vfx255/vfx255.gd").wanted() or m.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED:
		if OS.get_cmdline_user_args().has("--dark479-log"): print("[dark479] Haze_docks left as it is (%s, vfx255 %s, %s)" % [was, "on" if preload("res://scripts/level/vfx255/vfx255.gd").wanted() else "off", RenderingServer.get_current_rendering_method()])
		return
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = NEAR_MIN
	m.distance_fade_max_distance = NEAR_MAX
	if OS.get_cmdline_user_args().has("--dark479-log"): print("[dark479] Haze_docks: near-camera fade %.1f-%.1f m (was %s; %s; after %d frames)" % [NEAR_MIN, NEAR_MAX, was, RenderingServer.get_current_rendering_method(), _tries])
