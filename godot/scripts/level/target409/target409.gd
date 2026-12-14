extends RefCounted
## target409 (`--no-target409`, PC only): aiming at the right thing in busy fights.
## Measured with target409_log.gd (`--target409-log=<f> --target409-pad`, et-bot fights in 8 story zones):
##  - pad aim assist picked the bot nearest the crosshair that the LENS could see, but the bolt leaves from the gun
##    (aim297's clear point): 26-297 ticks a fight it pulled onto a bot behind low cover from the gun's side, and
##    1-71 ticks a fight it gave no assist at all because the nearest-angle bot was behind a wall although another bot
##    inside the same cone was in clear sight (the old pick tested only its first choice);
##  - the reticle never told you a shot would hit cover: crosshair on a bot, bolt stopped by a crate / barrier first
##    (up to 9 shots a fight). aim297 already dims the reticle for a wall point blank; now also for this.
## Not found (no change): far-over-near and threats skipped (the angle score already favours near bots; 0 cases),
## dying bots (die() leaves the "bots" group at once, so never picked), thin dressing stopping shots (bunting, flags
## and cables have no colliders; every thin collider that stopped a bolt is an awning, board, post or barrier you see
## as solid), and assist onto breakables / hazard barrels (assist only ever picks "bots").
## pick(): same cone, same angle score, same range, same pull (camera_rig is untouched there); it walks the cone's
## candidates in score order and takes the first one both the lens and the gun can reach (up to MAX_TRY); a kept
## (sticky) bot the gun can no longer reach is let go. covered(): crosshair ray on a bot but the bolt's line from where
## it really leaves meets scenery first; the HUD dims the reticle like aim297's point-blank wall.
const Device := preload("res://scripts/device.gd")
const A297 := preload("res://scripts/level/aim297/aim297.gd")
const MAX_TRY := 4
static var _off := OS.get_cmdline_user_args().has("--no-target409")
static var picks := 0           # picks that skipped a blocked better-scored bot (logger)
static var lets_go := 0         # sticky bots let go (logger)
static var _cov_f := -1
static var _cov := false

static func on() -> bool:
	return not _off and not Device.phone()

static func _gun_clear(sp: PhysicsDirectSpaceState3D, from: Vector3, c: Vector3) -> bool:
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return true
	var o: Vector3 = pl._muzzle()
	if A297.ON: o = A297.resolve(sp, pl.get_rid(), from, (c - from).normalized(), o).origin
	var q := PhysicsRayQueryParameters3D.create(o, c); q.collision_mask = 1
	return sp.intersect_ray(q).is_empty()

## camera_rig._assist_target (same arguments)
static func pick(rig: Node3D, cone: float, rng: float) -> Node3D:
	var from: Vector3 = rig.camera.global_position
	var fwd: Vector3 = rig.aim_dir()
	var cand := []
	for b in rig.get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.get("dead") or not b.has_method("center"): continue
		var to: Vector3 = b.center() - from
		var dist := to.length()
		if dist > rng or dist < 1.5: continue
		var a := fwd.angle_to(to) * clampf(dist / 12.0, 0.6, 1.0)   # (the rig's own score)
		if a < cone: cand.append([a, b])
	var sp := rig.get_world_3d().direct_space_state
	var prev = rig.get("_assist_prev")
	if prev != null and is_instance_valid(prev) and not prev.get("dead") and prev.has_method("center"):
		var pc: Vector3 = prev.center()
		var lq := PhysicsRayQueryParameters3D.create(from, pc); lq.collision_mask = 1
		if not sp.intersect_ray(lq).is_empty() or not _gun_clear(sp, from, pc):
			rig.set("_assist_prev", null); lets_go += 1
	if cand.is_empty(): return null
	cand.sort_custom(func(x, y): return x[0] < y[0])
	for i in mini(cand.size(), MAX_TRY):
		var b: Node3D = cand[i][1]
		var c: Vector3 = b.center()
		var q := PhysicsRayQueryParameters3D.create(from, c); q.collision_mask = 1
		if not sp.intersect_ray(q).is_empty(): continue
		if not _gun_clear(sp, from, c): continue
		if i > 0: picks += 1
		return b
	return null

## hud.gd: the reticle dims while the crosshair is on a bot but the shot would hit cover first (once per physics tick)
static func covered() -> bool:
	if not on(): return false
	var fr := Engine.get_physics_frames()
	if fr == _cov_f: return _cov
	_cov_f = fr; _cov = false
	var pl = Game.player
	var rig = Game.cam
	if pl == null or rig == null or not is_instance_valid(pl) or not is_instance_valid(rig) or Game.combat == null: return false
	var sp: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var from: Vector3 = rig.camera.global_position
	var dir: Vector3 = rig.aim_dir()
	var q := PhysicsRayQueryParameters3D.create(from + dir, from + dir * 150.0); q.collision_mask = 1 | 4; q.exclude = [pl.get_rid()]
	var h := sp.intersect_ray(q)
	if h.is_empty(): return false
	var tg = Game.combat._target_of(h.collider)
	if tg == null or not (tg.is_in_group("bots") or tg.is_in_group("boss")): return false
	# the bolt's own line: from where it really leaves to the point it flies at (aim297), a little past it
	var o: Vector3 = pl._muzzle()
	var p: Vector3 = h.position
	if A297.ON:
		var r: Dictionary = A297.resolve(sp, pl.get_rid(), from, dir, o)
		o = r.origin; p = r.point
	var bd := (p - o).normalized()
	var b := PhysicsRayQueryParameters3D.create(o, p + bd * 0.3); b.collision_mask = 1 | 4; b.exclude = [pl.get_rid()]
	var bh := sp.intersect_ray(b)   # scenery, a crate or a barrel in the way (a bot in front is a fine hit, not cover)
	if not bh.is_empty():
		var bt = Game.combat._target_of(bh.collider)
		_cov = bt == null or not (bt.is_in_group("bots") or bt.is_in_group("boss"))
	return _cov
