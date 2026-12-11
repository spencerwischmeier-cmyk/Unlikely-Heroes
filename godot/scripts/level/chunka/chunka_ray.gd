extends Node
## chunka dev tool: `--chunka-ray=cx,cy,cz,tx,ty,tz,u,v[;...]` casts the view ray of a 65-degree camera at c looking at t
## through screen point (u, v) (0..1, top-left origin) and prints every visible mesh (and multimesh instance) whose box the
## ray passes through, nearest first, then quits. Finds what draws a thing in a still when bisecting is too slow.

var spec := ""

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	while Game.level == null or Game.player == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 10.0): return
	for one in spec.split(";", false):
		var f := one.split_floats(",")
		var vs := get_viewport().get_visible_rect().size
		var b := Basis.looking_at(Vector3(f[3], f[4], f[5]) - Vector3(f[0], f[1], f[2]), Vector3.UP)
		var th := tan(deg_to_rad(65.0) * 0.5)
		var o := Vector3(f[0], f[1], f[2])
		var d := (-b.z + b.x * (f[6] * 2.0 - 1.0) * th * vs.x / vs.y - b.y * (f[7] * 2.0 - 1.0) * th).normalized()
		var hits: Array = []
		for node in Game.main.find_children("*", "GeometryInstance3D", true, false):
			var g := node as GeometryInstance3D
			if not g.is_visible_in_tree(): continue
			if g is MultiMeshInstance3D:
				var mm := (g as MultiMeshInstance3D).multimesh
				if mm == null or mm.mesh == null: continue
				for i in mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count:
					var bx: AABB = (g.global_transform * mm.get_instance_transform(i)) * mm.mesh.get_aabb()
					var t := _hit(bx, o, d)
					if t >= 0.0: hits.append([t, "%s #%d" % [Game.main.get_path_to(g), i], bx, _mat(g, mm.mesh)])
				continue
			var bx2: AABB = g.global_transform * g.get_aabb()
			if bx2.size.length() > 1500.0: continue
			var t2 := _hit(bx2, o, d)
			if t2 >= 0.0: hits.append([t2, str(Game.main.get_path_to(g)), bx2, _mat(g, (g as MeshInstance3D).mesh if g is MeshInstance3D else null)])
		hits.sort_custom(func(a, b): return a[0] < b[0])
		print("[chunka-ray] ---- ", one, " dir ", d.snapped(Vector3(.01, .01, .01)))
		for h in hits.slice(0, 40):
			print("[chunka-ray] %.1f m  %s  pos %s size %s  %s" % [h[0], h[1], (h[2] as AABB).position.snapped(Vector3(.1, .1, .1)), (h[2] as AABB).size.snapped(Vector3(.1, .1, .1)), h[3]])
	get_tree().quit()

func _mat(g: GeometryInstance3D, mesh: Mesh) -> String:
	var m: Material = g.material_override
	if m == null and g is MeshInstance3D and mesh: m = (g as MeshInstance3D).get_active_material(0)
	if m == null and mesh and mesh.get_surface_count() > 0: m = mesh.surface_get_material(0)
	var cls := mesh.get_class() if mesh else g.get_class()
	if m is StandardMaterial3D: return "%s %s tex=%s" % [cls, (m as StandardMaterial3D).albedo_color, (m as StandardMaterial3D).albedo_texture != null]
	if m is ShaderMaterial: return "%s shader %s" % [cls, (m as ShaderMaterial).shader.resource_path if (m as ShaderMaterial).shader else ""]
	return cls

## slab test: distance along the ray to the box, or -1
func _hit(b: AABB, o: Vector3, d: Vector3) -> float:
	var t0 := 0.0; var t1 := 400.0
	for k in 3:
		if absf(d[k]) < 1e-6:
			if o[k] < b.position[k] or o[k] > b.end[k]: return -1.0
			continue
		var a := (b.position[k] - o[k]) / d[k]; var c := (b.end[k] - o[k]) / d[k]
		if a > c: var s := a; a = c; c = s
		t0 = maxf(t0, a); t1 = minf(t1, c)
		if t0 > t1: return -1.0
	return t0
