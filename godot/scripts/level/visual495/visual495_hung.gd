extends Node
## visual495 dev: `--visual495-hung` (headless, --no-bots): what every react73 wall piece (awning, chime, bunting) hangs on. A piece on a
## gate's force field is left in the air when the gate opens. Prints a line a piece, then quits.
func _ready() -> void: _go.call_deferred()
func _go() -> void:
	for i in 1100:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var R := Game.level.get_node_or_null("React73")
	if R == null: print("[hung] no React73"); get_tree().quit(); return
	var ss := (Game.level as Node3D).get_world_3d().direct_space_state
	for h in R.get_children():
		if not h is Node3D or (h as Node3D).get_child_count() == 0: continue
		var p: Vector3 = h.global_position; var n: Vector3 = h.global_basis.z.normalized()
		var out := ""
		for dy in [-1.5, -0.35, 0.65]:
			var a := p + n * 0.5 + Vector3(0, dy, 0)
			var q := PhysicsRayQueryParameters3D.create(a, a - n * 1.2)
			var r := ss.intersect_ray(q)
			out += " | " + ("NOTHING" if r.is_empty() else "%s l%d" % [str(r.collider.get_path()).trim_prefix("/root/Main/Level/"), r.collider.collision_layer])
		print("[hung] %s %s n %s kids %d%s" % [h.name, p.snapped(Vector3.ONE * 0.1), n.snapped(Vector3.ONE * 0.1), h.get_child_count(), out])
	get_tree().quit()
