extends Node
## cam462 lens logger (`--cam462-log=<tsv>`): one row per drawn frame, sampled after the camera rig and its post passes.
## Columns: frame t cam_x cam_y cam_z vesk_d floor_dn ceil_up near_bot near_bot_d near_mesh near_mesh_d hit_cover
##   vesk_d     lens to Vesk's chest (m)
##   floor_dn   first collider straight under the lens (m, -1 none), ceil_up the first one over it (m, -1 none in 6 m)
##   near_bot   the nearest node in group "bots" (class/name) and its distance to the lens
##   near_mesh  the nearest visible MeshInstance3D whose world AABB holds a point 0.3 m in front of the lens (what fills it)
##   hit_cover  share of a 8x5 ray grid (all layers) that hits something within 1.2 m of the lens
var _f: FileAccess
var _ex: Array[RID] = []

func _ready() -> void:
	process_priority = 2000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam462-log="): _f = FileAccess.open(a.substr(13), FileAccess.WRITE)
	if _f: _f.store_line("frame\tt\tcam_x\tcam_y\tcam_z\tvesk_d\tfloor_dn\tceil_up\tnear_bot\tnear_bot_d\tnear_mesh\tnear_mesh_d\thit_cover")

func _process(_dt: float) -> void:
	if _f == null or Game.player == null: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var ss := cam.get_world_3d().direct_space_state
	if _ex.is_empty(): _ex = [Game.player.get_rid()]
	var c := cam.global_position
	var pl := (Game.player as Node3D).global_position + Vector3(0, 1.2, 0)
	var dn := _ray(ss, c, c + Vector3(0, -8, 0))
	var up := _ray(ss, c, c + Vector3(0, 6, 0))
	var nb := ""; var nbd := 99.0
	for b in get_tree().get_nodes_in_group("bots"):
		if b is Node3D and is_instance_valid(b):
			var d := (b as Node3D).global_position.distance_to(c)
			if d < nbd: nbd = d; nb = "%s/%s" % [(b as Node).get_script().resource_path.get_file().get_basename() if b.get_script() else b.get_class(), b.name]
	var fwd := -cam.global_basis.z
	var probe := c + fwd * 0.3
	var nm := ""; var nmd := 99.0
	var vp := get_viewport().get_visible_rect().size
	var cover := 0
	for iy in 5:
		for ix in 8:
			var sp := Vector2((ix + 0.5) / 8.0 * vp.x, (iy + 0.5) / 5.0 * vp.y)
			var o := cam.project_ray_origin(sp); var dir := cam.project_ray_normal(sp)
			var q := PhysicsRayQueryParameters3D.create(o, o + dir * 1.2); q.exclude = _ex; q.collision_mask = 0xFFFFFFFF
			var h := ss.intersect_ray(q)
			if not h.is_empty():
				cover += 1
				var col: Object = h.collider
				var dd := o.distance_to(h.position)
				if dd < nmd: nmd = dd; nm = _path(col)
	_f.store_line("%d\t%.3f\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f\t%s\t%.2f\t%s\t%.2f\t%.2f" % [Engine.get_frames_drawn(), Time.get_ticks_msec() / 1000.0, c.x, c.y, c.z, c.distance_to(pl), dn, up, nb, nbd, nm, nmd, cover / 40.0])
	_f.flush()

func _path(o: Object) -> String:
	if not (o is Node): return "?"
	var n := o as Node
	var s := String(n.name)
	var p := n.get_parent()
	for i in 3:
		if p == null: break
		s = String(p.name) + "/" + s; p = p.get_parent()
	return s

func _ray(ss: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.exclude = _ex
	var h := ss.intersect_ray(q)
	return a.distance_to(h.position) if not h.is_empty() else -1.0
