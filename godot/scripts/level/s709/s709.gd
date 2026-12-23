extends RefCounted
## s709 (2026-12-22): a jump press while Vesk is being pulled up onto a ledge. `--no-s709` = off, PC only.
##   The ledge pull (player.gd _ledge_assist) takes 0.16 s with the wall still at his chest, so a press in it was read as a wall
##   kick: it threw him back off the ledge he was already going over (pressed in the last 2 frames, all the way to the floor). Now the pull goes on and the press is
##   kept for the landing on top, as jump333 does with a press during a vault. No extra height or reach: the pull is unchanged,
##   and a press before the catch still kicks. If the pull fails and he is still at the wall when it ends, the press kicks then.
## Probe: --input292-probe=<out> --input292-only=climbt (with --fixed-fps 60).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-s709") and preload("res://scripts/device.gd").tier() == "pc"
const F853 := preload("res://scripts/level/f853/f853.gd")   # f853: kept all the way to the landing
const LAND := 0.30          # s from the end of the pull to his feet on top (measured 0.27)
static var _tick := -9      # last physics tick that kept a press

## player.gd, the jump step, out of jumps: true = keep this press for the landing, no wall kick
static func keep(p: CharacterBody3D) -> bool:
	if not ON: return false
	if F853.ON and F853.keep(p): return true
	var now := Engine.get_physics_frames()
	if p.ledge_used and p.ledge_t > 0.0:
		p.jump_buf = p.ledge_t + LAND
	elif now - _tick > 1 or p.is_on_wall(): return false
	_tick = now
	return true
