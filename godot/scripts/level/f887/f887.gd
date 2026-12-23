extends RefCounted
## f887 (`--no-f887`, PC only): the game on a slow PC, at 25 and 15 frames a second.
##   cap   the townsfolk, birds and small life limited each frame to 1/20 s, so at 15 frames a second they lived in slow
##         motion (a quarter slower) beside Vesk and the enemies, who keep the right time. They now follow down to 10.
##         One limit for all of them: several read a person's speed as distance / time, and must share the crowd's time.
##   first the gun's flash lasts 0.06 s and was aged by a whole frame before it was first drawn: at 16 frames a second or less it
##         was never seen, and its light was at an eighth. The first frame now counts as 1/60 s, so there is always one full flash.
##   late  a press on a slow PC arrives up to a frame late, and what he pressed at was drawn a frame late: a jump just off an edge
##         became a double jump. Vesk's time to jump after leaving the ground is longer by what a frame lasts over 1/60 s, 0.05 s
##         at the most. At 60 frames a second and up nothing changes.
static var ON := not OS.get_cmdline_user_args().has("--no-f887") and not preload("res://scripts/device.gd").phone()
static var _max := 0.1 if ON else 0.05

static func cap(dt: float) -> float:
	return minf(dt, _max)

## how far to age an effect this frame, `t` being its age so far
static func first(t: float, dt: float) -> float:
	return minf(dt, 1.0 / 60.0) if ON and t <= 0.0 else dt

static func late(p: Node) -> float:
	return clampf(p.get_process_delta_time() - 1.0 / 60.0, 0.0, 0.05) if ON else 0.0
