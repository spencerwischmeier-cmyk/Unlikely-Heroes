extends RefCounted
## arrive384: enemies arrive in a way the player can see and believe.
## What the arrival logger (arrive384_log.gd, `--arrive384-log[=file]`) found across the level 1 fights:
##   - no bot pops into view (spawn250 lifts in-view drops above the picture) and none starts inside the level;
##   - every walker already has a visible source: rollers, Plated Rollers, Work Crews and the Crew Chief come down on
##     the crane-cable hook (enemy.gd _cable_attach), hornets swoop in from the sky;
##   - but a mark could be (or, with Vesk on the move, end up) only 3-5 m from him, so a bot came down right
##     beside him, and a bot that came down out of view could fuse on him / fire its first bolt before he had ever
##     seen it (the "blind" hits: plaza, mast, yard gate).
## Fixes (existing spawn code only, no new models, animations or effects):
##   spot()  story._spawn_in (fight waves only: bots that tests and scripts place go where they are put; beta pass 51
##           found the weapon test's punch bot moved off): a mark closer than MIN_D to Vesk moves straight out to MIN_D+ on open floor in the zone
##           (the ring, spawn sound and cable drop follow it). Same kind, same wave, same moment.
##   hold()  a bot's FIRST attack (roller fuse, hornet bolt) waits until it has been on screen with a clear line for
##           SEEN_T, or until CAP seconds after it spawned: it no longer hits from an arrival he never saw. After
##           that first attack (or the cap) it never holds again.
## `--no-arrive384` = off.
const Probe := preload("res://scripts/level/spawn250/spawn250_probe.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-arrive384")
const MIN_D := 7.0          # no landing closer than this to Vesk (horizontal)
const SEEN_T := 0.25        # on screen this long before the first attack
const CAP_WALK := 2.5       # rollers: the hold ends this long after the spawn anyway (drop ~0.7 s + wake 0.45 s; the
                            # fuse that follows still has its own 1 s ring and hiss), so first contact moves < 1 s
const CAP_FLY := 3.5        # hornets (their first bolt comes ~3-4 s after the spawn anyway)
static var moved := 0
static var holds := 0

## A drop mark at least MIN_D from Vesk: moved straight out (then fanned either side) onto open floor at the same
## level, inside the zone; the mark as it was if none is found.
static func spot(pos: Vector3, zone: Rect2) -> Vector3:
	if not ON or Game.player == null or not Game.player.is_inside_tree(): return pos
	var pp: Vector3 = Game.player.global_position
	var d := Vector2(pos.x - pp.x, pos.z - pp.z)
	if d.length() >= MIN_D: return pos
	var space := Game.player.get_world_3d().direct_space_state
	var fy := _floor(space, pos, pos.y)
	if is_nan(fy): fy = pos.y
	var a0 := d.angle() if d.length() > 0.3 else randf() * TAU
	var inner := zone.grow(-1.5) if zone.has_area() else Rect2()
	for k in 14:
		var a := a0 + (0.0 if k == 0 else (0.35 * ceilf(k / 2.0)) * (1.0 if k % 2 == 1 else -1.0))
		for r in [MIN_D + 0.6, MIN_D + 2.0]:
			var q: Vector2 = Vector2(pp.x, pp.z) + Vector2.from_angle(a) * float(r)
			if inner.has_area() and not inner.has_point(q): continue
			var y := _floor(space, Vector3(q.x, fy, q.y), fy)
			if is_nan(y) or absf(y - fy) > 1.2: continue
			# room for the cable drop / swoop above the new mark
			var up := PhysicsRayQueryParameters3D.create(Vector3(q.x, y + 0.5, q.y), Vector3(q.x, y + 6.0, q.y), 1)
			if not space.intersect_ray(up).is_empty(): continue
			moved += 1
			return Vector3(q.x, y, q.y)
	return pos

## the floor under p (within 3 m up / 4 m down), NAN when none or too steep
static func _floor(space: PhysicsDirectSpaceState3D, p: Vector3, y0: float) -> float:
	var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, y0 + 3.0, p.z), Vector3(p.x, y0 - 4.0, p.z), 1))
	if h.is_empty() or (h.normal as Vector3).y < 0.7: return NAN
	return (h.position as Vector3).y

## true while bot b must keep its first attack back (call where the attack would start; it stops holding for good
## once the bot has been seen for SEEN_T, after its cap, or after `spent(b)`).
static func hold(b: Node3D, fly := false) -> bool:
	if not ON or b.has_meta("a384_free"): return false
	var t: float = b.get("t")
	var cap := CAP_FLY if fly else CAP_WALK
	if t >= cap: b.set_meta("a384_free", true); return false
	var cam: Camera3D = Game.cam.camera if Game.cam and "camera" in Game.cam else b.get_viewport().get_camera_3d()
	if cam == null: b.set_meta("a384_free", true); return false
	var c: Vector3 = b.center() if b.has_method("center") else b.global_position
	if _seen(cam, b, c):
		if not b.has_meta("a384_seen"): b.set_meta("a384_seen", t)
		if t - float(b.get_meta("a384_seen")) >= SEEN_T: b.set_meta("a384_free", true); return false
	else:
		b.remove_meta("a384_seen")
	holds += 1
	return true

static func _seen(cam: Camera3D, b: Node3D, p: Vector3) -> bool:
	if not Probe.in_view(cam, p): return false
	var skip: Array = [b.get_rid()] if b is CollisionObject3D else []
	if Game.player is CollisionObject3D: skip.append(Game.player.get_rid())
	return b.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, p, 1, skip)).is_empty()

## Work Crew members land in a line behind the crew's mark (enemy_crew._spawn_members); the line wasn't floor-checked,
## so a member could come down on a container top 8 m up (yard gate). A member whose spot has no floor at the mark's
## level steps back along the line toward the mark until it has.
static func member(p: Vector3, mark: Vector3, n: Node3D) -> Vector3:
	if not ON or n == null or not n.is_inside_tree(): return p
	var space := n.get_world_3d().direct_space_state
	var fy := _floor(space, mark, mark.y)
	if is_nan(fy): return p
	for k in 9:
		var q := p.lerp(mark, k / 8.0)
		# what it would come down on: the first thing under its drop start (6 m + over the mark)
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, fy + 9.0, q.z), Vector3(q.x, fy - 3.0, q.z), 1))
		var y: float = (h.position as Vector3).y if not h.is_empty() else NAN
		if not is_nan(y) and absf(y - fy) < 0.6:
			if k > 0: moved += 1
			return Vector3(q.x, y, q.z)
	return p
