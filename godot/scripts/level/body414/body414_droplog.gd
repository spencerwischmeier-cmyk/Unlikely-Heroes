extends Node
## body414 drop logger (`--body414-droplog`, beta 57 fix-back): every physics tick where the boom is pulled in under 2 m while
## Vesk is in the air, prints Vesk, the lens, the boom, his fall speed and what a ray from the pivot out along the boom hits first.
var _t := 0.0
var _last := -9.0
var _cases_on := OS.get_cmdline_user_args().has("--body414-dropcases")
func _physics_process(dt: float) -> void:
	_t += dt
	if _cases_on:
		if ci < 0 and _t > 6.0 and Game.player: _start_cases()
		elif ci >= 0 and ci < cases.size(): _cases_tick(dt)
		return
	var pl := Game.player as CharacterBody3D
	var rig = Game.cam
	if pl == null or rig == null: return
	var arm: SpringArm3D = rig.get("arm")
	if arm == null: return
	if arm.spring_length >= 2.0 or pl.get("grounded") == true: return
	if _t - _last < 0.05: return
	_last = _t
	var piv := arm.global_position
	var far: Vector3 = arm.global_transform * Vector3(0, 0, 4.3)
	var q := PhysicsRayQueryParameters3D.create(piv, far); q.exclude = [pl.get_rid()]
	var h := pl.get_world_3d().direct_space_state.intersect_ray(q)
	var who := "-"
	if not h.is_empty():
		var c: Node = h.collider
		who = "%s<%s> at %.1fm" % [c.name, c.get_parent().name if c.get_parent() else "", piv.distance_to(h.position)]
	var cam := get_viewport().get_camera_3d()
	print("[droplog] t %.2f vesk %s vy %.1f boom %.2f pitch %.0f lens %s hit %s" % [_t, pl.global_position.snapped(Vector3.ONE * 0.1), pl.velocity.y, arm.spring_length, rad_to_deg(float(rig.get("pitch"))), cam.global_position.snapped(Vector3.ONE * 0.1) if cam else Vector3.ZERO, who])

# ---------------------------------------------------------------- `--body414-dropcases` (boss fight, --et-god): scripted drops
## Every raised surface in the boss arena (1.2 m+ over the arena floor, Vesk fits): Vesk is put 0.6 m in from its edge on the
## side with the biggest drop, facing out, the camera behind him; he runs off for 1.2 s. Per case: the shortest boom while he
## is in the air, how long it is under 1.6 m, and the lens height over his feet at that moment. Then quits.
var cases: Array = []
var _short := OS.get_cmdline_user_args().has("--body414-dropcases-short")   # a step off: he stops just past the edge
var ci := -1
var ct := 0.0
var cur := {}
func _start_cases() -> void:
	var r := Rect2()
	for z in Game.level.zones: if String(z.id) == "yard": r = z.rect
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--body414-dropcases-rect="):
			var v := a.get_slice("=", 1).split_floats(",")
			r = Rect2(v[0], v[1], v[2] - v[0], v[3] - v[1])
	print("[dropcase] rect ", r)
	var ss := Game.player.get_world_3d().direct_space_state
	var ex: Array[RID] = [Game.player.get_rid()]
	var base := 1e9
	var tops := []
	var x := r.position.x + 1.0
	while x < r.end.x:
		var z := r.position.y + 1.0
		while z < r.end.y:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 12, z), Vector3(x, -3, z)); q.exclude = ex
			var h := ss.intersect_ray(q)
			if not h.is_empty() and (h.normal as Vector3).y > 0.8:
				base = minf(base, (h.position as Vector3).y)
				tops.append(h.position)
			z += 1.0
		x += 1.0
	# raised spots with an edge: a neighbour 1 m away at least 1.2 m lower
	var seen := {}
	for t in tops:
		var p: Vector3 = t
		if p.y < base + 1.2: continue
		var key := Vector2i(int(p.x / 3.0), int(p.z / 3.0))
		if seen.has(key): continue
		for k in 8:
			var a := TAU * k / 8.0
			var d := Vector3(sin(a), 0, cos(a))
			var o := p + d * 1.0
			var q := PhysicsRayQueryParameters3D.create(o + Vector3(0, 0.5, 0), o - Vector3(0, 12, 0)); q.exclude = ex
			var h := ss.intersect_ray(q)
			if h.is_empty() or p.y - (h.position as Vector3).y < 1.2: continue
			var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.6
			var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = cap; sq.transform = Transform3D(Basis(), p - d * 0.6 + Vector3(0, 1.0, 0)); sq.exclude = ex
			if not ss.intersect_shape(sq, 1).is_empty(): continue
			seen[key] = true
			cases.append({ at = p - d * 0.6 + Vector3(0, 0.1, 0), dir = d, drop = p.y - (h.position as Vector3).y })
			break
	print("[dropcase] %d raised edges (arena floor %.1f)" % [cases.size(), base])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--body414-dropcases-only="):
			var keep := []
			for k in a.get_slice("=", 1).split(","): keep.append(cases[int(k)])
			cases = keep
	ci = 0; _case()

func _case() -> void:
	if ci >= cases.size(): print("[dropcase] done"); get_tree().quit(); return
	cur = cases[ci]
	var pl := Game.player as CharacterBody3D
	pl.global_position = cur.at; pl.velocity = Vector3.ZERO
	var yaw := atan2((cur.dir as Vector3).x, (cur.dir as Vector3).z)
	pl.set("face_yaw", yaw); Game.cam.set("yaw", yaw)
	cur.min = 99.0; cur.low_t = 0.0; cur.lens_y = 0.0; cur.air = false; cur.by = ""; cur.lmax = 0.0
	ct = 0.0

func _cases_tick(dt: float) -> void:
	ct += dt
	var pl := Game.player as CharacterBody3D
	var arm: SpringArm3D = Game.cam.get("arm")
	if ct > 0.6 and ct < (1.05 if _short else 1.8): Input.action_press("move_forward")
	else: Input.action_release("move_forward")
	if ct > 0.6 and pl.get("grounded") != true: cur.air = true
	if cur.air and ct < 3.0:
		if preload("res://scripts/level/body414/body414.gd").released > 0.0: cur.lmax = float(cur.get("lmax", 0.0)) + dt
		if arm.spring_length < 1.6: cur.low_t += dt
		if arm.spring_length < cur.min:
			cur.min = arm.spring_length
			var cam := get_viewport().get_camera_3d()
			cur.lens_y = cam.global_position.y - pl.global_position.y if cam else 0.0
			cur.by = _blocker(arm) + "; " + _diag(Game.cam)
	if ct > 3.0:
		print("[dropcase] %d at %s drop %.1f m: boom min %.2f, %.2f s under 1.6 m, lens %.1f m over his feet, eased %.2f s, by %s%s" % [ci, (cur.at as Vector3).snapped(Vector3.ONE * 0.1), cur.drop, cur.min, cur.low_t, cur.lens_y, float(cur.get("lmax", 0.0)), cur.by, "" if cur.air else " (never left)"])
		ci += 1; _case()

## What the boom ran into: a ray from the pivot out along the arm's full want length.
func _blocker(arm: SpringArm3D) -> String:
	var from := arm.global_position
	var to := from + arm.global_basis.z * 4.3
	var q := PhysicsRayQueryParameters3D.create(from, to); q.collision_mask = 1
	q.exclude = [Game.player.get_rid()]
	var h := arm.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty(): return "nothing (want short)"
	var c: Node = h.collider
	return "%s/%s at %.1f m" % [c.get_parent().name if c.get_parent() else "", c.name, from.distance_to(h.position)]

## Which camera_rig term holds the boom in: the hard probe (and what it touches), or the two sight lines (and what they meet).
func _diag(rig: Node) -> String:
	var pn: Node3D = rig.get("pitch_node")
	var from := pn.global_position
	var dir := pn.global_basis.z
	var ss: PhysicsDirectSpaceState3D = (rig as Node3D).get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = rig.get("_probe"); q.collision_mask = 1; q.exclude = rig.get("_ex")
	q.transform = Transform3D(Basis(), from); q.motion = dir * 4.3
	var r: PackedFloat32Array = ss.cast_motion(q)
	var out := "hard %.2f" % (4.3 * r[0] if r.size() > 0 else 4.3)
	if r.size() > 0 and r[0] < 1.0:
		q.transform = Transform3D(Basis(), from + dir * 4.3 * r[1]); q.motion = Vector3.ZERO
		var ri: Dictionary = ss.get_rest_info(q)
		if ri.has("rid"):
			var o = instance_from_id(ri.collider_id)
			out += " on %s at y %.1f" % [_nm(o), (ri.point as Vector3).y]
	var at := from + dir * 4.3 * (r[0] if r.size() > 0 else 1.0)
	for hy in [1.0, 1.6]:
		var eye: Vector3 = Game.player.global_position + Vector3(0, hy, 0)
		var rq := PhysicsRayQueryParameters3D.create(eye, at); rq.collision_mask = 1; rq.exclude = rig.get("_ex")
		var h: Dictionary = ss.intersect_ray(rq)
		if not h.is_empty(): out += "; sight%.0f hits %s at %.1f m (y %.1f)" % [hy * 10, _nm(h.collider), eye.distance_to(h.position), (h.position as Vector3).y]
	out += "; pitch %.0f" % rad_to_deg(pn.rotation.x)
	return out

func _nm(o) -> String:
	if not (o is Node): return "?"
	var n := o as Node
	var p := n.get_parent()
	var pp := p.get_parent() if p else null
	return "%s/%s/%s@%s" % [pp.name if pp else "", p.name if p else "", n.name, (n as Node3D).global_position.snapped(Vector3.ONE * 0.1) if n is Node3D else ""]
