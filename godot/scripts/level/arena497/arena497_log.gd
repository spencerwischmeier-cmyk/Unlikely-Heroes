extends Node
## arena497's check: `--arena497-log` prints a hash of each reactive prop set's kinds and spots per area, a second after
## the last one is placed, and lists props standing on or in a fight hazard. Same hashes = same layout; compare launches, and `--arena497-force=1` / `=99` (arena497.gd).
var _t := 0.0

func _physics_process(dt: float) -> void:
	for s in ["React44", "React71", "React73"]:
		var r := get_parent().get_node_or_null(s)
		if r != null and not r.stats.get("ready", false): return
	_t += dt
	if _t < 1.0: return
	set_physics_process(false)
	for s in ["React44", "React71", "React73"]:
		var r := get_parent().get_node_or_null(s)
		if r != null: _show(s, r.items); _on_hazard(s, r.items)
	print("[arena497] done")

func _show(who: String, items: Array) -> void:
	var by := {}
	for it in items:
		if not is_instance_valid(it.get("node")): continue
		var p: Vector3 = it.get("home", (it.node as Node3D).global_position)
		var z := "row" if p.z < -100.0 else ("docks" if p.x > 40.0 else ("west" if p.x < -40.0 else ("junk" if p.z > 90.0 else "plaza")))
		by[z] = String(by.get(z, "")) + "%s %.3f %.3f %.3f\n" % [it.get("kind", ""), p.x, p.y, p.z]
	for z in by: print("[arena497] %s %s %d props, hash %s" % [who, z, String(by[z]).count("\n"), String(by[z]).md5_text().left(8)])

func _on_hazard(who: String, items: Array) -> void:
	var ss := get_tree().root.get_world_3d().direct_space_state
	for it in items:
		if not is_instance_valid(it.get("node")): continue
		var p: Vector3 = it.get("home", (it.node as Node3D).global_position)
		var q := PhysicsShapeQueryParameters3D.new(); var b := BoxShape3D.new(); b.size = Vector3(0.3, 0.6, 0.3)
		q.shape = b; q.transform = Transform3D(Basis(), p + Vector3(0, 0.2, 0))
		for h in ss.intersect_shape(q, 8):
			if h.collider.has_meta("solid"): print("[arena497] on a hazard: %s %s at %.2f %.2f %.2f" % [who, it.get("kind", ""), p.x, p.y, p.z])
