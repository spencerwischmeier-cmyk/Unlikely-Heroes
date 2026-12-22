extends RefCounted
## g653 (`--no-g653` = as before; PC only): isle595's floating garden islets are rocks open at the top, under a turf lid that threw no
## shadow (it was a flat green disc once). Where the sun came in over the rim it fell straight through the rock, in bright bars across the
## rocks below, and the turf hung over the edge without darkening the rock under it. The lid now throws its shadow. Looks and shapes stay.
## Found by following the sun's rays through the whole level: g653_sun.gd, g653_sun.c; g653_bench.gd checks single shapes on Forward+.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g653") and preload("res://scripts/device.gd").tier() == "pc"

static func lid(cap: MeshInstance3D) -> void:
	if ON: cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
