extends Node
## hitch241 prewarm: work that a layer would otherwise do in one go the first time it needs it mid-play, done while the
## level is still being built (part of the load, before the first frame is shown).
##  - plat173's platform textures: a kind on no platform at load (the story's cargo lift, which appears a few seconds
##    later) was drawn pixel by pixel in the frame the lift showed up (~220 ms on the cloud box). It is made here, into
##    plat173_tex's cache, so the lift finds it ready. Same texture, made earlier.
const T := preload("res://scripts/level/plat173/plat173_tex.gd")

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	var n := 0
	if not OS.get_cmdline_user_args().has("--no-plat173"):
		for kind in T.TILE:
			if not T._cache.has(kind): T.tex(kind); n += 1
	if OS.get_cmdline_user_args().has("--hitch241-log"): print("[hitch241] prewarmed %d plat173 textures during the load in %d ms" % [n, Time.get_ticks_msec() - t0])
	queue_free()
