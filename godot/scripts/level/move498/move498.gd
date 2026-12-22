extends RefCounted
## move498 (H315, 2026-12-22): Vesk never hangs between a wall and a turned prop. Landing in a wedge-shaped gap narrower
## than he is (by the docks, at (65, 16.5)), his round bottom rode on the prop's top edge (too steep to be a floor) with the
## wall at his back, and he crept down a hair at a time: up to 0.5 s hanging in the landing pose while his fall speed kept
## building to 29 m/s, then he dropped the last 0.4 m with the dust, dip and boom of a long fall. Now he slides out along
## the gap's open side, and his fall speed is what he really falls at.
## Held on every side (Dock Plaza, a crate against a column and a kiosk at (-9.6, 44.4)) he can't slide out: he hung there
## flickering between standing and falling about four times a second. What holds him still for HOLD seconds now counts as
## ground under him until he moves.
## `--no-move498` = off. `--move498-log` prints each hang (how long, the speed that built up, where); with
## `--move498-drop=x,y,z` it drops him there (move498_probe.gd).
const PUSH := 3.0          # m/s out of the gap
const HOLD := 0.08

static var off := OS.get_cmdline_user_args().has("--no-move498")
static var logging := OS.get_cmdline_user_args().has("--move498-log")
static var _asked := false
static var _hang_t := 0.0
static var _hang_v := 0.0
static var _still_t := 0.0
static var _spot := Vector3.INF
static var _held := false

## Right after his move: `from` is where the tick began.
static func after_slide(p: CharacterBody3D, from: Vector3) -> void:
	if logging and not _asked:
		_asked = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--move499-kick="): p.get_tree().root.add_child(load("res://scripts/level/move498/move499_kick.gd").new())
			if a.begins_with("--move498-drop="): p.get_tree().root.add_child(load("res://scripts/level/move498/move498_probe.gd").new())
	if off and not logging: return
	if p.global_position.distance_squared_to(_spot) > 0.0001:
		_spot = p.global_position; _still_t = 0.0; _held = false
	else: _still_t += p.get_physics_process_delta_time()
	if p.grounded or p.velocity.y > (0.1 if _still_t >= HOLD else -1.5) or p.riding or p.swing_hook != null or p.ledge_t > 0.0 or p.vault_dur > 0.0:
		_end(p); return
	var dt := p.get_physics_process_delta_time()
	var fell := (from.y - p.global_position.y) / dt
	if fell > maxf(-p.velocity.y * 0.5, 0.1):
		_end(p); return
	var sides := _sides(p)
	if sides.size() < 2:
		_end(p); return
	_hang_t += dt; _hang_v = maxf(_hang_v, -p.velocity.y)
	if off: return
	var out := Vector3.ZERO
	if sides.size() == 2: out = sides[0] + sides[1]
	if out.length() > 0.1:
		p.velocity.y = -maxf(fell, 1.5)
		p.move_and_collide(out.normalized() * PUSH * dt)
	# nothing gives (closed in, or the way out is blocked too)
	if _still_t >= HOLD:
		if logging and not _held: print("[move498] held %.2v, stands" % p.global_position)
		_held = true; p.grounded = true; p.velocity.y = 0.0

## What touches him below the hips, one entry per side (level directions, away from the thing).
static func _sides(p: CharacterBody3D) -> Array[Vector3]:
	var sides: Array[Vector3] = []
	for i in p.get_slide_collision_count():
		var c := p.get_slide_collision(i)
		var cn := c.get_normal()
		if cn.y < -0.1 or cn.y > 0.7 or c.get_position().y - p.global_position.y > 0.6: continue
		var h := Vector3(cn.x, 0, cn.z).normalized()
		if not sides.any(func(s: Vector3) -> bool: return s.dot(h) > 0.95): sides.append(h)
	return sides

static func _end(p: CharacterBody3D) -> void:
	if logging and _hang_t >= 0.05: print("[move498] hang %.2f s, fall speed %.1f, at %.2v" % [_hang_t, _hang_v, p.global_position])
	_hang_t = 0.0; _hang_v = 0.0
