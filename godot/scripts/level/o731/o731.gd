extends RefCounted
## o731 (2026-12-23): the three worst freezes a script still caused in play, found with a recorder that times every part of a
## frame over a full story run and stops on each slow one. PC only, `--no-o731` = as before. Same shapes, same answers.
##   HOIST  walking up to the docks drew hoist689's cargo hoist point by point in one frame, at every launch (0.12 s on the cloud
##          box). It is drawn with the level now, and load614 keeps it on disk, so from the second launch on it costs nothing.
##   ARENA  the Crane Bot's jacks, jib mount, cab frames and magnet posts: o624 makes them one step at a time on the way to
##          the yard, but the magnet head alone was still 27-34 ms, and with no walk there (a Continue) the whole set fell in the
##          frame he arrives in. The same makers are asked with the level now; o624 then only looks them up.
##          crane_finale also looked for its overhead crane through the whole level.
##   WAY    fix354's search for an open spot for Dodger asked the no-fly map seven cells for every point of every way (36,000 in
##          one frame). o696's version of that question asks each cell once.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o731") and preload("res://scripts/device.gd").tier() == "pc"
static var LOG: bool = OS.get_cmdline_user_args().has("--o731-log")

## first615.shapes(): the level is built, the title not drawn yet
static func shapes() -> void:
	if not ON: return
	var t0 := Time.get_ticks_usec()
	preload("res://scripts/level/hoist689/hoist689.gd").draw_all()
	var t1 := Time.get_ticks_usec()
	preload("res://scripts/level/o624/o624.gd").draw_all()
	if LOG: print("[o731] hoist %.1f ms, arena %.1f ms" % [(t1 - t0) / 1000.0, (Time.get_ticks_usec() - t1) / 1000.0])
