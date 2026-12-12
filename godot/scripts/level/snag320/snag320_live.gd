extends Node
## snag320 runtime (added by the late file unless --no-snag320): once the fight hazards are placed (their 4th physics
## frame), fills the narrow slots between small boxes (snag320.gd fill) in one pass, then frees itself. The wall glide
## runs from player.gd (snag320.gd after_slide).
const S := preload("res://scripts/level/snag320/snag320.gd")
var _f := 0

func _physics_process(_dt: float) -> void:
	_f += 1
	if _f < 8 or Game.main == null: return
	var t0 := Time.get_ticks_usec()
	var n := S.fill(get_parent(), Game.main)
	if " --snag320-" in " " + " ".join(OS.get_cmdline_user_args()):
		print("[snag320] filled %d narrow slots in %.1f ms" % [n, (Time.get_ticks_usec() - t0) / 1000.0])
	queue_free()
