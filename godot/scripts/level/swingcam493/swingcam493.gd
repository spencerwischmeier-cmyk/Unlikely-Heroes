extends RefCounted
## swingcam493 (H297, health493 #4). With the tick-accurate swing probe (`--swing380-probe --swing380-tickcam
## --swing380-yaw-rate=6`), the only swing lens jumps left in level 1 are the docks chain's late press (3 of 108
## attempts, 0.7-1.1 m, k 0.11-0.18). health493's 295 used the plain probe metric, which reads pc127's drawn pose
## against tick positions and counts the probe's own one-tick camera turns (snap485 showed this). In those 3, the
## lens holds steady but Vesk's body pops up 0.8 m in one tick: swing380's ride lifts the arc point over the launch
## deck at full height on the first tick of a late swing (the lift starts at 0 for a new swing), and nothing eases
## that step on screen.
## Fix: a lift step bigger than STEP in one tick also goes into vis_off (player.gd eases it out in about 0.2 s, as
## it does for the rail catch and the swing carry). The drawn body and the rope's hand slide up instead of popping.
## His real position, the arc, the release and the start-height tuning (swing463 and the rest) are unchanged.
## `--no-swingcam493` turns it off.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-swingcam493")
const STEP := 0.15

## swing380.ride: the lift went from `was` to `lift` this tick
static func eased(p, was: float, lift: float) -> void:
	if not ON or lift - was <= STEP: return
	if p.get("_no_snap_smooth"): return
	p.vis_off = ((p.vis_off as Vector3) - Vector3(0, lift - was, 0)).limit_length(1.6)
