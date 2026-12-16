extends Node
## cam467 boss-camera logger (`--cam467-log=<tsv>`, dev; headless is fine): one row per drawn frame after the rig.
## Columns: frame (own count)  st (boss state)  camnode  pitch (view pitch, rad; negative = looking down)  boom (rig's raw boom)  arm (drawn boom)
##   lens_dy (lens height over Vesk's feet)  in (his chest inside the picture)  occ (what is between lens and chest, "-" none; "*" hidden by cam146)
##   near (the collider nearest the lens within 1 m, "-" none)  near_d  vesk (x,z)  lens (x,y,z)  fwd (view dir)
##   off_deg (angle from the view axis to his chest)  boss_in (boss centre inside the picture)  dt (the frame's time, cam473)  fold (what the boom's hard cast stopped on when
##   under 1 m, then "|" and cam473's / post474's own stop: base / upper / post; cam473)  in_post (the lens inside a yard
##   magnet post's box; post474)  fold_old (the stop as named before cam475, to compare). Prints "[cam467-log] <id> path ..." once per
##   collider seen in occ / near (shape boxes, meshes). Headless frustum tests use the headless viewport size: compare runs, not values.
var _f: FileAccess = null
var _q := PhysicsShapeQueryParameters3D.new()
var _n := 0
var _seen := {}            # collider instance id -> true (printed once)

func _ready() -> void:
	process_priority = 2001
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam467-log="): _f = FileAccess.open(a.substr(13), FileAccess.WRITE)
	if _f: _f.store_line("frame\tst\tcamnode\tpitch\tboom\tarm\tlens_dy\tin\tocc\tnear\tnear_d\tvesk\tlens\tfwd\toff_deg\tboss_in\tdt\tfold\tin_post\tfold_old")
	var s := SphereShape3D.new(); s.radius = 1.0; _q.shape = s; _q.collision_mask = 1

var _near_o: Object = null

func _describe(co: CollisionObject3D) -> void:
	var boxes := []
	for ab in (preload("res://scripts/level/cam444/cam444.gd")._shape_boxes(co) if co is StaticBody3D else []):
		boxes.append("%s..%s" % [(ab as AABB).position.snapped(Vector3.ONE * 0.1), (ab as AABB).end.snapped(Vector3.ONE * 0.1)])
	var p := co.get_parent()
	var meshes := []
	if p: for m in p.find_children("*", "GeometryInstance3D", true, false): meshes.append("%s(%s)" % [m.name, m.get_class()])
	print("[cam467-log] %s path %s script %s parent %s boxes %s meshes %s" % [co.get_instance_id(), co.get_path(), co.get_script().resource_path if co.get_script() else "-",
		p.get_script().resource_path if p and p.get_script() else "-", boxes, meshes.slice(0, 8)])

func _nm(o: Object) -> String:
	if o == null: return "-"
	var n := o as Node
	return "%s/%s" % [n.get_parent().name, n.name] if n.get_parent() else String(n.name)

## occ: the collider's name, with "*" when cam146 has it hidden right now (post474)
func _occ(h: Dictionary) -> String:
	if h.is_empty(): return "-"
	var L = Game.level
	var c146: Node = L.get_node_or_null("Cam146") if L != null else null
	var hid = c146.get("hid") if c146 != null else null
	return _nm(h.collider) + ("*" if hid is Dictionary and (hid as Dictionary).has(h.rid) else "")

func _process(dt: float) -> void:
	if _f == null or Game.player == null or Game.cam == null: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var pl := Game.player as Node3D
	var ss := cam.get_world_3d().direct_space_state
	var c := cam.global_position
	var chest := pl.global_position + Vector3(0, 1.0, 0)
	var rq := PhysicsRayQueryParameters3D.create(c, chest); rq.collision_mask = 1; rq.exclude = [pl.get_rid()]
	var h := ss.intersect_ray(rq)
	_q.transform = Transform3D(Basis(), c); _q.exclude = [pl.get_rid()]
	var near := "-"; var nd := 9.0; _near_o = null
	for r in ss.intersect_shape(_q, 8):
		var co := r.collider as CollisionObject3D
		if co == null: continue
		var d := (co as Node3D).global_position.distance_to(c)
		if d < nd: nd = d; near = _nm(co); _near_o = co
	var c473 := preload("res://scripts/level/cam473/cam473.gd")
	var p474 := preload("res://scripts/level/post474/post474.gd")
	var fold: String = c473.hit + "|" + c473.why + p474.why
	var sid: int = preload("res://scripts/level/cam475/cam475.gd").stop_id
	if sid != 0 and c473.hit != "" and not _seen.has(sid):
		var so := instance_from_id(sid) as CollisionObject3D
		if so != null: _seen[sid] = true; _describe(so)
	var in_post := 0
	for e in p474._posts:
		if is_instance_valid(e[1]) and (e[2] as AABB).has_point((e[1] as Node3D).global_transform.affine_inverse() * c): in_post = 1
	_n += 1
	var b := get_tree().get_first_node_in_group("boss")
	var st := String(b.get("state")) if b else "-"
	for co in [h.get("collider"), _near_o]:
		if co is CollisionObject3D and not _seen.has((co as Object).get_instance_id()):
			_seen[(co as Object).get_instance_id()] = true
			_describe(co)
	var fwd := -cam.global_basis.z
	var to := (chest - c).normalized()
	var bin := int(b != null and b.has_method("center") and cam.is_position_in_frustum(b.call("center")))
	_f.store_line("%d\t%s\t%s\t%.3f\t%.2f\t%.2f\t%.2f\t%d\t%s\t%s\t%.2f\t%.1f,%.1f\t%.2f,%.2f,%.2f\t%.2f,%.2f,%.2f\t%.0f\t%d\t%.4f\t%s\t%d\t%s" % [_n, st, cam.name, asin(clampf(-cam.global_basis.z.y, -1.0, 1.0)),
		float(Game.cam.get("_boom_len")), float(Game.cam.arm.spring_length), c.y - pl.global_position.y,
		int(cam.is_position_in_frustum(chest)), _occ(h), near, nd,
		pl.global_position.x, pl.global_position.z, c.x, c.y, c.z, fwd.x, fwd.y, fwd.z, rad_to_deg(fwd.angle_to(to)), bin, dt, fold, in_post, c473.hit_old])
	_f.flush()
