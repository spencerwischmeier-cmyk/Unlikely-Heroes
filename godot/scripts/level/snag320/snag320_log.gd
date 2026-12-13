extends Node
## snag320 logger (`--snag320-log[=out]`, in any run: the traversal battery, the geo probe, the route runner
## `--snag320-run`, a play session). Watches Vesk every physics frame while the stick is held and he is on the
## ground running (not dashing, sliding, riding, swinging, vaulting, swinging the wrench, just landed, just hit,
## input locked), and prints each snag once per episode with where it was and what he touched:
##   drop     ground speed (how far he really moved each frame) fell by more than 40% within 0.1 s (from over 5 m/s) with the stick held the same way
##            (turned < 25 deg): a lip, a post or a prop's corner caught him
##   bounce   thrown back: moving with the stick (> 2 m/s along it) one frame, against it (< -1 m/s) the next, touching a wall
##   stuck    stick held, under 1.5 m/s for 0.4 s or more (a corner, a gap he should fit through)
##   wallslow pressed at a glancing angle (15-65 deg into a wall) and slid along it at under 55% of the speed the
##            stick asks along it, for 0.2 s or more
##   hitch    his visible height's rise changed by 0.05 m or more from one frame to the next while running on the ground (a snap or a step
##            his body doesn't ease over); `step` when step-up lifted him (eased, listed for counts)
## Each line: kind, the spot (x, y, z), speed before / after, what he touched (path in the level, shape and size,
## contact height above his feet, normal). At exit "[snag320] summary" counts per kind and the worst spots
## (by count, 1.5 m cells). `--snag320-tag=<name>` labels the lines (per route).

var out := ""
var tag := ""
var P: CharacterBody3D
var L: Node
var rows: PackedStringArray = []
var spots := {}           # cell key -> {kind -> n, what, pos}
var counts := {}
var frames := 0
var run_frames := 0
var _hs_hist: Array = []  # last 6 frames' ground speed
var _wish_hist: Array = []
var _vel_hist: Array = []
var _slow_t := 0.0
var _wall_t := 0.0
var _last_vis_y := INF
var _last_dy := INF
var _along_prev := 0.0
var _last_pos := Vector3.INF
var _episode := {}        # kind -> frames left before it may be logged again
var _ok_prev := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_physics_priority = 100     # after the player has moved this frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--snag320-log="): out = a.substr(14)
		if a.begins_with("--snag320-tag="): tag = a.substr(14)

func _physics_process(dt: float) -> void:
	P = Game.player; L = Game.level
	if P == null or L == null or not is_instance_valid(P) or not P.is_inside_tree() or not P.can_process(): _reset(); _last_pos = Vector3.INF; return
	frames += 1
	for k in _episode.keys():
		_episode[k] -= 1
		if _episode[k] <= 0: _episode.erase(k)
	var wish: Vector3 = P.wish_dir()
	var hv := Vector2(P.velocity.x, P.velocity.z)
	# ground speed as seen: how far he really moved this frame (velocity alone misses a frame the slide cut short)
	var pos := P.global_position
	var moved := Vector2(pos.x - _last_pos.x, pos.z - _last_pos.z).length() / dt if _last_pos != Vector3.INF else hv.length()
	_last_pos = pos
	var hs := moved if moved < 20.0 else hv.length()
	var running: bool = _running(wish)
	var vis_y: float = P.global_position.y + float(P.vis_off.y)
	if not running:
		_reset(); _last_vis_y = vis_y; return
	run_frames += 1
	var w2 := Vector2(wish.x, wish.z)
	# --- hitch: the visible body jumps up/down in one frame on flat running
	# (against the frame before's rise, so a steady ramp or stairs eased by vis_off read as smooth)
	var dy := vis_y - _last_vis_y if _last_vis_y != INF else 0.0
	if _ok_prev and _last_vis_y != INF and _last_dy != INF and absf(dy - _last_dy) >= 0.05 and P.land_age > 0.2:
		_log("hitch", hs, hs, "dy %+.2f (was %+.2f)" % [dy, _last_dy])
	_last_dy = dy if _last_vis_y != INF else INF
	_last_vis_y = vis_y
	_hs_hist.append(hs); _wish_hist.append(w2); _vel_hist.append(hv)
	if _hs_hist.size() > 6: _hs_hist.pop_front(); _wish_hist.pop_front(); _vel_hist.pop_front()
	# --- drop
	if _hs_hist.size() >= 6 and _ok_prev:
		var h0: float = _hs_hist[0]
		var w0: Vector2 = _wish_hist[0]
		var v0: Vector2 = _vel_hist[0]
		# (running along the stick before it: a turn-round skid, the stick swung behind him, is not a snag)
		if h0 > 5.0 and hs < h0 * 0.6 and w0.length() > 0.1 and absf(w0.angle_to(w2)) < deg_to_rad(25.0) and w2.length() > 0.8 * P.RUN * 0.8 and v0.length() > 1.0 and absf(v0.angle_to(w0)) < deg_to_rad(40.0):
			_log("drop", h0, hs, "(vel %.1f, floor n.y %.2f, %.2f s since dash, contacts %s)" % [hv.length(), P.get_floor_normal().y, P.since_dash, _contacts()])
	# --- bounce
	# (thrown back off a wall or prop this frame: moving with the stick a moment ago, against it now; the stick itself
	# turning round, as when the walker swaps sides, is not a bounce)
	var along := hv.dot(w2.normalized()) if w2.length() > 0.1 else 0.0
	if w2.length() > 2.0 and along < -1.0 and _along_prev > 2.0 and _wall_touch():
		_log("bounce", _along_prev, along, "")
	_along_prev = along
	# --- stuck
	if w2.length() > 4.0 and hs < 1.5: _slow_t += dt
	else: _slow_t = 0.0
	if _slow_t >= 0.4: _log("stuck", hs, hs, "%.1f s" % _slow_t)
	# --- wall slide too slow
	if P.is_on_wall() and w2.length() > 4.0:
		var n := P.get_wall_normal(); var n2 := Vector2(n.x, n.z)
		if n2.length() > 0.5:
			n2 = n2.normalized()
			var into := -w2.normalized().dot(n2)          # 1 = straight into the wall
			var ang := rad_to_deg(asin(clampf(into, -1.0, 1.0)))
			if ang > 15.0 and ang < 65.0:
				var tang := Vector2(-n2.y, n2.x)
				var want := absf(w2.dot(tang))
				var got := absf(hv.dot(tang))
				if got < want * 0.55: _wall_t += dt
				else: _wall_t = 0.0
				if _wall_t >= 0.2: _log("wallslow", want, got, "%.0f deg into it" % ang)
			else: _wall_t = 0.0
	else: _wall_t = 0.0
	_ok_prev = true

func _reset() -> void:
	_hs_hist.clear(); _wish_hist.clear(); _vel_hist.clear(); _slow_t = 0.0; _wall_t = 0.0; _ok_prev = false; _last_vis_y = INF; _last_dy = INF; _along_prev = 0.0

func _running(wish: Vector3) -> bool:
	if Game.input_locked or Vector2(wish.x, wish.z).length() < 4.0: return false
	if not P.grounded or not P.is_on_floor(): return false
	if P.riding or P.swing_hook != null or P.sliding or P.dash_t > 0.0 or P.since_dash < 0.35: return false
	if P.vault_dur > 0.0 or P.melee_t > 0.0 or P.slam != 0 or P.land_age < 0.15 or P.hurt_t > 0.0: return false
	if P.low: return false
	if P.get_platform_velocity().length() > 0.3: return false     # on a moving deck or lift (ride276's): the deck moves him
	return true

func _contacts() -> String:
	var o: PackedStringArray = []
	for i in P.get_slide_collision_count():
		var c := P.get_slide_collision(i)
		o.append("%s n%s at %.2f" % [(c.get_collider() as Node).name if c.get_collider() is Node else "?", c.get_normal().snapped(Vector3.ONE * 0.01), c.get_position().y - P.global_position.y])
	return ", ".join(o)

func _wall_touch() -> bool:
	for i in P.get_slide_collision_count():
		if P.get_slide_collision(i).get_normal().y < 0.7: return true
	return false

## what he is touching: the most horizontal contact (a wall, a lip, a post)
func _touch() -> String:
	var best := ""
	var best_ny := 2.0
	for i in P.get_slide_collision_count():
		var c := P.get_slide_collision(i)
		var n := c.get_normal()
		if n.y >= best_ny or n.y > 0.7: continue
		best_ny = n.y
		var o: Object = c.get_collider()
		var path := str(L.get_path_to(o)) if o is Node and L.is_ancestor_of(o) else str(o)
		var sh := ""
		if o is CollisionObject3D:
			var owners := (o as CollisionObject3D).get_shape_owners()
			if owners.size() > 0:
				var s: Shape3D = (o as CollisionObject3D).shape_owner_get_shape(owners[0], 0) if (o as CollisionObject3D).shape_owner_get_shape_count(owners[0]) > 0 else null
				if s is BoxShape3D: sh = "box %s" % str((s as BoxShape3D).size.snapped(Vector3.ONE * 0.01))
				elif s is CylinderShape3D: sh = "cyl r%.2f h%.2f" % [(s as CylinderShape3D).radius, (s as CylinderShape3D).height]
				elif s is CapsuleShape3D: sh = "capsule r%.2f" % (s as CapsuleShape3D).radius
				elif s: sh = s.get_class()
		var w: Vector3 = P.wish_dir(); w.y = 0.0
		var n2 := Vector3(n.x, 0, n.z)
		var ang := rad_to_deg(w.normalized().angle_to(-n2.normalized())) if w.length() > 0.1 and n2.length() > 0.1 else -1.0
		best = "%s %s contact %.2f m up n(%.2f,%.2f,%.2f) stick %.0f deg off head-on" % [path, sh, c.get_position().y - P.global_position.y, n.x, n.y, n.z, ang]
	return best if best != "" else "-"

## running straight (within 30 deg) into something knee-high or taller, or into an inside corner: stopping there is
## expected, not a snag
func _head_on_wall() -> bool:
	var w: Vector3 = P.wish_dir(); w.y = 0.0
	if w.length() < 0.1: return false
	if preload("res://scripts/level/snag320/snag320.gd").blocked(P, w): return true
	if not P.is_on_wall(): return false
	var n := P.get_wall_normal(); n.y = 0.0
	if n.length() < 0.5 or -w.normalized().dot(n.normalized()) < cos(deg_to_rad(30.0)): return false
	var from := P.global_position + Vector3(0, 0.7, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + w.normalized() * 0.9); q.exclude = [P.get_rid()]; q.collision_mask = P.collision_mask
	return not P.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _log(kind: String, a: float, b: float, extra: String) -> void:
	if _episode.has(kind): return
	if kind in ["drop", "stuck", "bounce"] and _head_on_wall(): _episode[kind] = 30; return
	# pressed into an inside corner (two walls, the stick into both): stopping is right, whatever the kind
	if preload("res://scripts/level/snag320/snag320.gd").blocked(P, P.wish_dir()) and kind != "hitch": _episode[kind] = 30; return
	_episode[kind] = 30
	counts[kind] = int(counts.get(kind, 0)) + 1
	var p := P.global_position
	var what := _touch()
	var key := "%d,%d,%d" % [roundi(p.x / 1.5), roundi(p.y / 1.5), roundi(p.z / 1.5)]
	var e: Dictionary = spots.get(key, { n = 0, kinds = {}, what = what, pos = p })
	e.n += 1; e.kinds[kind] = int(e.kinds.get(kind, 0)) + 1
	if e.what == "-" and what != "-": e.what = what
	spots[key] = e
	var s := "%s%-8s at (%.1f,%.1f,%.1f) %.1f -> %.1f m/s %s | %s" % [("[" + tag + "] ") if tag != "" else "", kind, p.x, p.y, p.z, a, b, extra, what]
	rows.append(s)
	print("[snag320] ", s)

func _exit_tree() -> void:
	var tot := 0
	for k in counts: tot += int(counts[k])
	var lines: PackedStringArray = []
	lines.append("summary %s: %d snags in %.0f s of running (%s)" % [tag, tot, run_frames / float(Engine.physics_ticks_per_second), str(counts)])
	var keys := spots.keys()
	keys.sort_custom(func(x, y): return int(spots[x].n) > int(spots[y].n))
	for i in mini(keys.size(), 25):
		var e: Dictionary = spots[keys[i]]
		lines.append("  spot x%d (%.1f,%.1f,%.1f) %s | %s" % [e.n, e.pos.x, e.pos.y, e.pos.z, str(e.kinds), e.what])
	for l in lines: print("[snag320] ", l)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(rows) + "\n" + "\n".join(lines) + "\n")
