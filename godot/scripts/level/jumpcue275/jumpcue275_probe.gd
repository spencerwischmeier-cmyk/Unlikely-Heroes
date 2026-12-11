extends Node
## jumpcue275 probe (`--jumpcue275-probe` with `--no-bots --no-capture --traverse=all`). Rides along with the traversal
## test and, on every physics tick while Vesk is coming down in a case (airborne, falling, still above where the case
## lands), checks from the game camera:
##   target: the landing spot (the case's rect centre at its height) is inside the frame (8 % margin) and not hidden
##   shadow: where Vesk's sun shadow falls (a ray from his middle along the sun) lands on the target (the case's rect
##           grown 0.3 m, at its height), is in frame and seen from the lens, and lies inside each tier's sun-shadow
##           range (PC: the sun's live max distance; web 90 m; phone 32 m; counted at 80 %, before the fade)
##   dot: the point straight under Vesk on the target (what a contact dot shows) in frame and seen
## Prints a line per case and a summary. Readable = target in frame on >= 50 % of the descent and a landing cue
## (shadow, or with jumpcue275 the contact dot) on the target and visible on >= 30 % of it.
var tt: Node
var cur_name := ""
var rec := {}
var started := false
const TIERS := {"pc": -1.0, "web": 90.0, "phone": 32.0}

func _ready() -> void:
	process_physics_priority = 1000

func _find() -> void:
	for n in get_parent().get_children():
		if n.get_script() and String(n.get_script().resource_path).ends_with("traversal_test.gd"): tt = n; return

func _seen(cam: Camera3D, p: Vector3, ex: Array) -> bool:
	if cam.is_position_behind(p): return false
	var s := cam.unproject_position(p)
	var vs := cam.get_viewport().get_visible_rect().size
	if s.x < vs.x * 0.08 or s.x > vs.x * 0.92 or s.y < vs.y * 0.08 or s.y > vs.y * 0.92: return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p + (cam.global_position - p).normalized() * 0.15)
	q.exclude = ex; q.collision_mask = 1
	return cam.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## Why a point is not seen: behind the lens, below/above/beside the frame, or hidden by something.
func _why(cam: Camera3D, p: Vector3, ex: Array) -> String:
	if cam.is_position_behind(p): return "behind"
	var s := cam.unproject_position(p)
	var vs := cam.get_viewport().get_visible_rect().size
	if s.y > vs.y * 0.92: return "below"
	if s.y < vs.y * 0.08: return "above"
	if s.x < vs.x * 0.08 or s.x > vs.x * 0.92: return "side"
	return "hidden"

func _on_target(h: Vector3, c: Array) -> bool:
	var r: Rect2 = c[4]
	return r.grow(0.3).has_point(Vector2(h.x, h.z)) and absf(h.y - float(c[3])) < 0.45

func _flush() -> void:
	if cur_name == "" or not rec.has(cur_name): return
	var d: Dictionary = rec[cur_name]
	if d.n == 0: d.line = "[jumpcue275] %-26s no descent sampled" % cur_name; print(d.line); return
	var f := func(k): return float(d[k]) / d.n
	var parts := []
	for tier in TIERS: parts.append("%s %.0f%%" % [tier, 100.0 * f.call("sh_" + tier)])
	d.line = "[jumpcue275] %-26s descent %2d ticks  target in frame %3.0f%% (near lip %3.0f%%)  shadow on target+seen: %s  shadow offset %.1f m  dot on target+seen %3.0f%% (live dot %3.0f%%)  drop %.1f m" % [cur_name, d.n, 100.0 * f.call("tgt"), 100.0 * f.call("edge"), ", ".join(parts), d.off / d.n, 100.0 * f.call("dot"), 100.0 * f.call("live"), d.drop]
	var w := []
	for k in ["behind", "below", "above", "side", "hidden"]: if d[k] > 0: w.append("%s %d" % [k, d[k]])
	if not w.is_empty(): d.line += "  target missed: " + ", ".join(w)
	print(d.line)

func _physics_process(_dt: float) -> void:
	if tt == null: _find(); return
	var i: int = tt.cur
	if i < 0 or i >= tt.order.size(): return
	var name: String = tt.order[i]
	if name != cur_name:
		_flush(); cur_name = name
		rec[name] = {n = 0, tgt = 0, sh_pc = 0, sh_web = 0, sh_phone = 0, dot = 0, live = 0, edge = 0, behind = 0, below = 0, above = 0, side = 0, hidden = 0, off = 0.0, drop = 0.0, top = -1e9}
	if tt.t < 0.0: return
	var p: CharacterBody3D = Game.player
	var c: Array = tt.cases[name]
	var d: Dictionary = rec[name]
	d.top = maxf(d.top, p.global_position.y)
	if p.is_on_floor() or p.velocity.y >= 0.0 or p.get("riding") or p.get("swing_hook") != null: return
	var y_land: float = c[3]
	if p.global_position.y < y_land + 0.3: return
	d.drop = maxf(d.drop, d.top - y_land)
	var cam: Camera3D = Game.cam.camera
	var ex := [p.get_rid()]
	var r: Rect2 = c[4]
	var land := Vector3(r.get_center().x, y_land + 0.1, r.get_center().y)
	d.n += 1
	if _seen(cam, land, ex): d.tgt += 1
	else: d[_why(cam, land, ex)] += 1
	# the near lip: the rect point closest to Vesk (on a climb up, the top is hidden by the ledge itself until he's over it)
	var nx := clampf(p.global_position.x, r.position.x, r.end.x); var nz := clampf(p.global_position.z, r.position.y, r.end.y)
	if _seen(cam, Vector3(nx, y_land + 0.05, nz), ex) or _seen(cam, Vector3(nx, y_land - 0.25, nz), ex): d.edge += 1
	var space := p.get_world_3d().direct_space_state
	var sun: DirectionalLight3D = Game.main.get("sun")
	var mid := p.global_position + Vector3(0, 0.9, 0)
	if sun and sun.shadow_enabled:
		var ld := -sun.global_basis.z
		var q := PhysicsRayQueryParameters3D.create(mid, mid + ld * 60.0); q.exclude = ex; q.collision_mask = 1
		var h := space.intersect_ray(q)
		if h:
			var hp: Vector3 = h.position
			d.off += Vector2(hp.x - p.global_position.x, hp.z - p.global_position.z).length()
			if _on_target(hp, c) and _seen(cam, hp + Vector3(0, 0.05, 0), ex):
				var depth: float = -(cam.global_transform.affine_inverse() * hp).z
				for tier in TIERS:
					var mx: float = TIERS[tier] if TIERS[tier] > 0.0 else sun.directional_shadow_max_distance
					if depth < mx * 0.8: d["sh_" + tier] += 1
	var q2 := PhysicsRayQueryParameters3D.create(mid, mid + Vector3(0, -40, 0)); q2.exclude = ex; q2.collision_mask = 1
	var h2 := space.intersect_ray(q2)
	if h2 and _on_target(h2.position, c) and _seen(cam, h2.position + Vector3(0, 0.05, 0), ex): d.dot += 1
	# the live contact dot (jumpcue275 on): drawn, on the target and seen
	var dn := get_parent().get_node_or_null("Jumpcue275Dot")
	if dn and dn.visible and float(dn.alpha) > 0.15:
		var dp: Vector3 = dn.global_position
		if _on_target(dp, c) and _seen(cam, dp + Vector3(0, 0.05, 0), ex): d.live += 1

func _exit_tree() -> void:
	_flush()
	var rd := {"pc": 0, "web": 0, "phone": 0}
	var dot_ok := 0; var live_ok := 0; var tot := 0
	for k in rec:
		var d: Dictionary = rec[k]
		if d.n == 0: continue
		tot += 1
		# target readable: the landing spot or its near lip in frame for half the descent
		var tg: bool = maxf(float(d.tgt), float(d.edge)) / d.n >= 0.5
		for tier in rd: if tg and float(d["sh_" + tier]) / d.n >= 0.3: rd[tier] += 1
		if tg and float(d.dot) / d.n >= 0.3: dot_ok += 1
		if tg and (float(d.live) / d.n >= 0.3 or float(d.sh_phone) / d.n >= 0.3): live_ok += 1
	print("[jumpcue275] summary: %d cases with a descent; readable by shadow pc %d, web %d, phone %d; by a contact dot %d; by shadow or the live dot (all tiers) %d" % [tot, rd.pc, rd.web, rd.phone, dot_ok, live_ok])
