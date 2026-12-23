extends RefCounted
## f973 (2026-12-23, `--no-f973` = off, PC only): waits f939 left on the clock that runs on under a pause.
##   - Dodger's low-hull warning (hurt298) shares its rest with Snd.bark, which f939 moved to the standing clock: after a long pause the
##     warning could come twice, and then stay away for as long as the pause had been
##   - a roller waiting for its turn started its 5 s over (ai212); one held behind a counter was let go at once (close431)
##   - the next area's banner came up over the "AREA CLEAR" one (story)
##   - "... BREATHING AGAIN" and a washer's late chime and card went off under the menu (liberation, collectibles)
const F939 := preload("res://scripts/level/f939/f939.gd")
static var ON: bool = F939.ON and not OS.get_cmdline_user_args().has("--no-f973")

static func sec() -> float: return F939.sec() if ON else Time.get_ticks_msec() / 1000.0

## a one-shot of the game world: waits under a pause
static func timer(tree: SceneTree, s: float) -> SceneTreeTimer: return tree.create_timer(s, not F939.ON)
