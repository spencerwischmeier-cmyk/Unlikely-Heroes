extends RefCounted
## dash387: the dash and air control give the same result for the same input (`--no-dash387`).
## The dash itself already ran on the fixed 120 Hz tick (same 19-tick burst, same 7.98 m on flat ground at 60/144/240 fps);
## what changed the result was the ground under it. See /mnt/project-files/manager/dash387/report.md.
##  - keep(): the "speed above a run carries a moment after landing" bleed (2.6 instead of 7) is for speed that came
##    THROUGH the landing (a long jump, a big drop). A dash made after the landing no longer counts, so a dash 60 ms after
##    touching down goes the same 7.98 m as any other (was 8.17 m, ending 0.9 m/s faster).
##  - step(): a step-up (kerb, stair) placed him 0.3 m past the riser every time, so a dash up stairs went 12.3 m against
##    7.98 m on flat ground (and a run up stairs was ~1.6x faster than up a ramp). He is now set onto the tread just past
##    the riser (his own motion for the tick, at least 6 cm); the 0.3 m placement stays the fallback when that misses.
##  - step_down(): coming off a step edge the rounded capsule rested on the corner (normal past 50 deg), so the floor snap
##    let go and he flew over 3-4 stairs (a run down 24 stairs was 2/3 airborne, a dash down kept 16 m/s in the air and
##    went 10.5 m). When he was on the floor last tick, didn't jump, and floor is at most a step (0.42 m) under the middle
##    of his feet, he counts as on the ground while he rolls over the edge and is set down on the tread once he clears it.
const STEP_MAX := 0.42
const MIN_FWD := 0.06
static var ON := not OS.get_cmdline_user_args().has("--no-dash387")

## true when the after-landing carry may apply (the speed came through the landing, not from a dash after it)
static func keep(p) -> bool:
	return not ON or p.since_dash > p.land_age

## the transform to step up to: just past the riser instead of 0.3 m past it (t2 = the old 0.3 m one)
static func step(p: CharacterBody3D, t1: Transform3D, dir: Vector3, t2: Transform3D) -> Transform3D:
	if not ON: return t2
	var f := clampf(Vector2(p.velocity.x, p.velocity.z).length() * p.get_physics_process_delta_time(), MIN_FWD, 0.3)
	var fwd := dir * f
	if p.test_move(t1, fwd): return t2
	var t := t1.translated(fwd)
	var col := KinematicCollision3D.new()
	if not p.test_move(t, -Vector3(0, STEP_MAX + 0.05, 0), col): return t2
	if col.get_normal().y < 0.5: return t2
	if STEP_MAX - col.get_travel().length() < 0.04: return t2
	return t

## after move_and_slide: he is rolling off a step edge (on the floor last tick, not now, no jump) and there is floor at
## most a step under the middle of his feet. While the rounded capsule still rests on the edge it can't go straight down
## (the edge holds it), so he stays on the ground for the rules (run control, no air jump count, no landing on the next
## tread) and gravity rolls him over it; once nothing is in the way he is set down onto the tread, the body eased down.
## Returns `grounded`.
static func step_down(p, grounded: bool, was_grounded: bool, vy_before: float) -> bool:
	if not ON or grounded or not was_grounded or vy_before > 0.01 or p.velocity.y > 0.01: return grounded
	if p.riding or p.ledge_t > 0.0 or p.vault_dur > 0.0 or p.swing_hook != null or p.jump_age < 0.1: return grounded
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 0.05, 0), p.global_position - Vector3(0, STEP_MAX + 0.05, 0), p.collision_mask, [p.get_rid()])
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty() or (hit.normal as Vector3).y < cos(p.floor_max_angle): return grounded
	if p.global_position.y - (hit.position as Vector3).y < 0.01: return grounded
	var col := KinematicCollision3D.new()
	if p.test_move(p.global_transform, Vector3(0, -(STEP_MAX + 0.05), 0), col) and col.get_normal().y >= cos(p.floor_max_angle):
		var t: Vector3 = col.get_travel()
		p.global_position += t
		p.velocity.y = 0.0
		if not p._no_snap_smooth: p.vis_off = (p.vis_off + Vector3(0, t.length(), 0)).limit_length(1.6)
		p.apply_floor_snap()
	return true
