extends RefCounted
## o898 (2026-12-23, `--no-o898` = off): cam187 hides the props that block the camera. Same answers, fewer questions:
##   per prop   it asked every prop in reach, every frame, for the launch options (twice), whether Vesk stands on it, whether it
##              moved and whether it is on the lines from the lens to him, a call each. What is the same for all of them is now
##              worked out once a frame and compared on the spot; the calls are left for the props that pass.
##   the pick   up to four times a second it goes through ~1,000 props, a slice a frame (spike500's Near), and measured the
##              box round all the pieces of each one within 30 m. One whose first piece is where it was keeps its box: the one
##              perf193's unit_box would give, which goes by the first piece as well.
## Where the rest of cam187's time goes: /mnt/project-files/manager/o898/report.md.
## `--o898-check` measures them all the same and prints how many kept boxes unit_box would have changed.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o898")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--o898-check")
const P193 := preload("res://scripts/level/perf193/perf193.gd")

## the box `u` was last measured with, if it still holds; an empty one: measure it
static func kept(u: Dictionary) -> AABB:
	var xf = u.get("_p193xf")
	if xf == null: return AABB()
	var m = u.ms[0]
	if not is_instance_valid(m) or not m.is_inside_tree() or m.global_transform != xf: return AABB()
	if CHECK: _check(u)
	return u._p193bx

## where cam495's covers() ends its line from the lens to Vesk at height `y`; the lens itself when he is too near to be covered
static func line(lens: Vector3, him: Vector3, y: float) -> Vector3:
	var to := him + Vector3(0, y, 0) - lens
	var d := to.length() - 0.35
	return lens if d < 0.3 else lens + to.normalized() * d

static var _n := 0
static var _bad := 0
static func _check(u: Dictionary) -> void:
	var was: AABB = u._p193bx
	_n += 1
	if P193.unit_box(u) != was:
		_bad += 1
		if _bad < 10: print("[o898-check] %s: kept %s, measured %s" % [u.get("name"), was, u._p193bx])
	if _n % 2000 == 0: print("[o898-check] %d kept boxes, %d not right" % [_n, _bad])
