extends Node
## What is still drawn in full at any distance (dev only, headless): `--o834-census`. For every mesh surface without a far version: the triangles
## a view it costs from 15 m on (34 checkpoints, four directions), and what it would cost with lod511's versions. Under xvfb it also sees copies' places.
const L511 := preload("res://scripts/level/lod511/lod511.gd")
const LK := preload("res://scripts/level/o834/o834_look.gd")
var _t := 0.0
var late: Node:
	get: return Game.level.get_node_or_null("O834Late") if Game.level else null
func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS
func _process(dt: float) -> void:
	_t += dt; get_viewport().disable_3d = true
	if _t < 45.0 or (late != null and not late.done): return
	set_process(false); get_tree().paused = true
	var cam := Camera3D.new(); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); cam.fov = 75.0; cam.far = 4000.0
	var know := {}; var rows := []
	for n: GeometryInstance3D in Game.level.find_children("*", "GeometryInstance3D", true, false):
		var m: Mesh = null; var c := 1
		if n is MeshInstance3D: m = n.mesh
		elif n is MultiMeshInstance3D and n.multimesh: m = n.multimesh.mesh; c = n.multimesh.visible_instance_count if n.multimesh.visible_instance_count >= 0 else n.multimesh.instance_count
		if m == null or c == 0 or not n.is_visible_in_tree() or n.cast_shadow == 3: continue
		if not know.has(m):
			var tr := 0
			for i in m.get_surface_count():
				var d := RenderingServer.mesh_get_surface(m.get_rid(), i)
				if (d.get("lods", []) as Array).is_empty(): tr += int(LK.pick(d, 0.0, 1.0, 1.0).x)
			know[m] = tr
		if know[m] * c < 300: continue
		var bb := n.global_transform * n.get_aabb()
		if n is MultiMeshInstance3D and n.has_meta("xforms"):
			bb = AABB(); var first := true
			for x: Transform3D in n.get_meta("xforms"):
				var b := n.global_transform * x * m.get_aabb(); bb = b if first else bb.merge(b); first = false
		rows.append([n, know[m], c, bb, "MM " if n is MultiMeshInstance3D else ""])
	# what the engine's simplifier would make of them (lod511's rules)
	var jobs := []; var of := {}
	for r in rows:
		var m: Mesh = (r[0] as Node).get("mesh") if r[0] is MeshInstance3D else r[0].multimesh.mesh
		if of.has(m) or not m is ArrayMesh: continue
		var arrs := []; var fine: bool = m.get_blend_shape_count() == 0
		for i in m.get_surface_count(): arrs.append(m.surface_get_arrays(i)); fine = fine and m.surface_get_primitive_type(i) == Mesh.PRIMITIVE_TRIANGLES
		if fine: of[m] = { arrs = arrs, lods = [], any = false, old = [], mesh = m }; jobs.append(of[m])
	var t0 := Time.get_ticks_msec(); var g := WorkerThreadPool.add_group_task(func(i: int) -> void: L511._simplify(jobs[i]), jobs.size())
	WorkerThreadPool.wait_for_group_task_completion(g); print("[census] %d meshes simplified in %d ms" % [jobs.size(), Time.get_ticks_msec() - t0])
	var sum := {}; var views := 0; var all := 0.0; var now := 0.0
	for r in rows:
		var n: GeometryInstance3D = r[0]; var big := 1.0
		if n is MultiMeshInstance3D and DisplayServer.get_name() != "headless":
			var b: PackedFloat32Array = n.multimesh.buffer; var st := b.size() / maxi(n.multimesh.instance_count, 1)
			if n.multimesh.transform_format == MultiMesh.TRANSFORM_3D: big = 0.0; for i in range(0, b.size() - 11, st): for c in 3: big = maxf(big, Vector3(b[i + c], b[i + 4 + c], b[i + 8 + c]).length())
		var gb := n.global_basis; r.append(maxf(gb.x.length(), maxf(gb.y.length(), gb.z.length())) * big)
	for cp in Game.level.checkpoints:
		for y in 4:
			views += 1; cam.global_transform = Transform3D(Basis.from_euler(Vector3(-0.08, y * PI / 2, 0)), cp.pos + Vector3(0, 2.6, 0)); var fr := cam.get_frustum(); var o := cam.global_position
			for r in rows:
				var n: GeometryInstance3D = r[0]; var bb: AABB = r[3]; var near := o.clamp(bb.position, bb.end).distance_to(o)
				if near < 15.0 or LK._out(fr, bb.get_center(), bb.size.length() * 0.5): continue
				if n.visibility_range_end > 0.0 and o.distance_to(bb.get_center()) > n.visibility_range_end: continue
				var m: Mesh = n.mesh if n is MeshInstance3D else n.multimesh.mesh; var after: int = r[1]
				if of.has(m) and of[m].any:
					after = 0
					for i in of[m].lods.size():
						if not (RenderingServer.mesh_get_surface(m.get_rid(), i).get("lods", []) as Array).is_empty(): continue
						var a: Array = of[m].arrs[i]; var t: int = (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size()) / 3
						for e: float in of[m].lods[i]:
							if e * r[5] / (near * LK.MULT) > 1.0 / 1920.0: break
							t = of[m].lods[i][e].size() / 3
						after += t
				if not sum.has(m): sum[m] = [0.0, 0.0, 0, 0, r]
				sum[m][0] += r[1] * r[2]; sum[m][1] += after * r[2]; all += r[1] * r[2]; now += after * r[2]
	for r in rows: var m: Mesh = r[0].mesh if r[0] is MeshInstance3D else r[0].multimesh.mesh; if sum.has(m): sum[m][2] += 1; sum[m][3] += r[2]
	print("[census] all: %.0f k a view, would be %.0f k; %d meshes" % [all / 1000.0 / views, now / 1000.0 / views, sum.size()])
	var ks := sum.keys(); ks.sort_custom(func(a, b): return sum[a][0] - sum[a][1] > sum[b][0] - sum[b][1])      # most to gain first
	for m: Mesh in ks.slice(0, 400):
		var r: Array = sum[m][4]; var n: GeometryInstance3D = r[0]; var mt: Material = n.material_override if n.material_override else m.surface_get_material(0)
		print("[census] %.1f k -> %.1f k  %d nodes, %d copies of %d, size %s x%.2f  %s%s  %s %s" % [sum[m][0] / 1000.0 / views, sum[m][1] / 1000.0 / views, sum[m][2], sum[m][3], r[1], m.get_aabb().size.snapped(Vector3.ONE * 0.01), r[5], r[4], Game.level.get_path_to(n), m.resource_path.get_file(), (mt.resource_name + " " + (mt.albedo_color.to_html(false) if mt is BaseMaterial3D else str(mt.shader.resource_path.get_file() if mt is ShaderMaterial and mt.shader else ""))) if mt else ""])
	get_tree().quit()
