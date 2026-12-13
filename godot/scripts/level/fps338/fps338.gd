extends RefCounted
## fps338: the game plays the same at any frame rate. Helpers for per-frame constants in render-frame (_process) code,
## so they give at any frame rate what they always gave at 60 fps (`--no-fps338`: the old per-frame maths).
##   decay(k, dt)  a value multiplied by k once a frame at 60 fps  ->  k ^ (frames of 60 fps this frame lasted)
##   w(k, dt)      a lerp weight k used once a frame at 60 fps      ->  1 - (1 - k) ^ (frames of 60 fps)
## A frame of exactly 1/60 s gives k itself, bit for bit (60 fps results do not change).
static var ON := not OS.get_cmdline_user_args().has("--no-fps338")

static func _n(dt: float) -> float:
	var n := dt * 60.0
	return 1.0 if absf(n - 1.0) < 0.002 else n

static func decay(k: float, dt: float) -> float:
	if not ON: return k
	var n := _n(dt)
	return k if n == 1.0 else pow(k, n)

static func w(k: float, dt: float) -> float:
	if not ON: return k
	var n := _n(dt)
	return k if n == 1.0 else 1.0 - pow(1.0 - k, n)
