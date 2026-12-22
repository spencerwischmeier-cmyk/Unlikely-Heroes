extends RefCounted
## gate518 (2026-12-22, `--no-gate518` = off): people who wait for their zone to be won cost nothing until then.
## life70 and life102 build pairs of chatting people that only show once their zone is done. life48's loop switched them
## visible every frame and stepped them (head turns, clips, animation), then life70 switched them off again in the same
## frame, so nobody ever saw it. And since anim505 stops and restarts a hidden person's animation at every switch, each one
## did that every frame. Now life48 leaves them hidden and goes on to the next one.
## `--gate518-log` prints how many are waiting, every 5 s.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-gate518")
static var LOG: bool = OS.get_cmdline_user_args().has("--gate518-log")
static var _n := 0
static var _f := 0

## only life70's gated people carry a zone
static func shut(it: Dictionary) -> bool:
	if not ON or not it.has("zone") or Game.is_complete(it.zone): return false
	if LOG:
		_n += 1
		if Engine.get_process_frames() - _f >= 300:
			print("[gate518] %.1f people a frame wait for their zone" % [float(_n) / (Engine.get_process_frames() - _f)])
			_f = Engine.get_process_frames(); _n = 0
	return true
