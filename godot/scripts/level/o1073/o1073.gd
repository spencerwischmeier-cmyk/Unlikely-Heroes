extends RefCounted
## o1073 (PC only, `--no-o1073` = off): Continue shows the level sooner.
## o772 lets the first physics ticks after the press come one or two a frame. The engine then hands out only that much time a frame as
## well, so title416's dip to black (0.22 s) and its reveal (0.45 s) took as many times longer as the frames were slow (4 s on the
## cloud box), and the ticks the builders wait for came just as slowly behind a black screen.
##  - the dip and the reveal go by the wall clock;
##  - once the cover is black, more ticks a frame: nobody sees a long frame there;
##  - the search for the freed areas (g780) has a turn every frame until then, and a bigger one behind the black cover;
##  - the cover lifts when the level's builders (boot299's list, g780's freed areas) are done. Before, the slow dip hid them by luck:
##    boot299 gives up after 2 s.
static var ON := not OS.get_cmdline_user_args().has("--no-o1073") and preload("res://scripts/device.gd").tier() == "pc"
const STEPS := 4              # ticks a frame under the black cover
const BLACK_US := 50000       # a frame's share of g780's search for the freed areas under the black cover (12 ms before)
const STEP_MAX := 0.1         # s a single frame counts at most: a fade never jumps
const WAIT_MAX := 4.0         # s after the press: then the cover lifts anyway

var _last := Time.get_ticks_usec()
var _t0 := Time.get_ticks_msec()

## seconds since the last call, by the wall clock (never less than the engine's own step)
func step(tree: SceneTree) -> float:
	var now := Time.get_ticks_usec(); var real := (now - _last) / 1000000.0; _last = now
	var dt := tree.root.get_process_delta_time()
	return maxf(dt, minf(real, STEP_MAX)) if ON else dt

func building() -> bool:
	if not ON or Time.get_ticks_msec() - _t0 > int(WAIT_MAX * 1000.0): return false
	return preload("res://scripts/level/g780/g780.gd").waiting() or not preload("res://scripts/level/boot299/boot299.gd")._builders_done(Game.level).is_empty()

static func black() -> void:
	if ON: preload("res://scripts/level/o772/o772.gd").black(STEPS)
