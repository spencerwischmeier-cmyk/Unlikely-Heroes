extends Node
## clean140 dev still tour. spec = "<prefix>[@<file>]": spec file lines "name px py pz tx ty tz [fov]" (# comments).
## With no file it prints the area spots. Saves <prefix>_<name>.png at 1280x720 then quits.
var spec := ""
var cam: Camera3D
var _run := false
var _thin := false

func _process(_dt: float) -> void:
	if _run: return
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null or Engine.get_physics_frames() < 200: return
	_run = true
	_go(game)

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _go(game: Node) -> void:
	var parts := spec.split("@")
	var prefix := parts[0]
	var spots := []
	if parts.size() > 1:
		for line in FileAccess.get_file_as_string(parts[1]).split("\n"):
			line = line.strip_edges()
			if line == "" or line.begins_with("#"): continue
			var w := line.split(" ", false)
			if w[0] == "kids":
				var nm := {}
				for k in get_tree().root.get_node("Main").get_children(): nm["Main/" + String(k.name).rstrip("0123456789@")] = nm.get("Main/" + String(k.name).rstrip("0123456789@"), 0) + 1
				for k in get_parent().get_children(): nm[String(k.name).rstrip("0123456789@")] = nm.get(String(k.name).rstrip("0123456789@"), 0) + 1
				print("[kids] ", nm)
				continue
			if w[0] == "mm":
				for k in get_tree().root.find_children("Scrap_*", "MultiMeshInstance3D", true, false):
					var mmm: MultiMesh = (k as MultiMeshInstance3D).multimesh
					var stacked := {}
					for i in mmm.instance_count:
						var o := (k as MultiMeshInstance3D).global_transform * mmm.get_instance_transform(i).origin
						var key := str(o.snapped(Vector3.ONE * 0.05))
						stacked[key] = stacked.get(key, 0) + 1
					var worst := 0; var wk := ""
					for kk in stacked: if stacked[kk] > worst: worst = stacked[kk]; wk = kk
					print("[mm] ", k.get_path(), " count ", mmm.instance_count, " visible ", mmm.visible_instance_count, " vis ", k.is_visible_in_tree(), " most-stacked ", worst, " at ", wk, " parent ", k.get_parent().name)
				continue
			if w[0] == "classes":
				var cnt := {}
				for k in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
					cnt[k.get_class()] = cnt.get(k.get_class(), 0) + 1
				print("[classes] ", cnt)
				var vis := {}
				for k in get_tree().root.find_children("*", "VisualInstance3D", true, false):
					vis[k.get_class()] = vis.get(k.get_class(), 0) + 1
				print("[classes] visual ", vis)
				continue
			if (w[0] == "probe" or w[0] == "thin") and w.size() >= 5:
				_thin = w[0] == "thin"
				_probe(Vector3(float(w[1]), float(w[2]), float(w[3])), float(w[4])); continue
			if w.size() >= 2 and w[1].begins_with("spot:"):
				# "name spot:<key> [dist] [height] [yaw offset deg] [fov]": a chase view like the player camera
				var sd: Array = get_parent().debug_spots.get(w[1].substr(5), [])
				if sd.is_empty(): continue
				var dist := float(w[2]) if w.size() > 2 else 6.0
				var hh := float(w[3]) if w.size() > 3 else 2.5
				var yo := deg_to_rad(float(w[4])) if w.size() > 4 else 0.0
				var tgt: Vector3 = sd[0] + Vector3(0, 1.2, 0)
				var a: float = sd[1] + yo + PI
				spots.append([w[0], tgt + Vector3(sin(a) * dist, hh, cos(a) * dist), tgt, float(w[5]) if w.size() > 5 else 65.0])
				continue
			if w.size() < 7: continue
			var hid := ""
			if w[w.size() - 1].begins_with("hide="): hid = w[w.size() - 1].substr(5)
			if w[w.size() - 1] == "hidemm" or w[w.size() - 1] == "hideparts" or w[w.size() - 1] == "hidecsg": hid = w[w.size() - 1]
			if w[w.size() - 1].begins_with("hidecls="): hid = w[w.size() - 1]
			if w[w.size() - 1].begins_with("pick="): hid = "pick:" + w[w.size() - 1].substr(5)
			spots.append([w[0], Vector3(float(w[1]), float(w[2]), float(w[3])), Vector3(float(w[4]), float(w[5]), float(w[6])), float(w[7]) if w.size() > 7 and not (w[7].contains("=") or w[7].begins_with("hide")) else 65.0, hid])
	if parts.size() == 1:
		var L := get_parent()
		for k in L.debug_spots: print("[clean140] spot ", k, " ", L.debug_spots[k])
		for z in L.zones: print("[clean140] zone ", z.get("id"), " ", z.get("rect"), " y=", z.get("y", 0))
		get_tree().quit(); return
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	cam = Camera3D.new(); get_parent().add_child(cam)
	var pl: Node3D = game.player
	pl.set_physics_process(false)
	for sp in spots:
		pl.global_position = sp[1] + Vector3(0, -1.5, 0); pl.velocity = Vector3.ZERO
		await _frames(6)
		cam.fov = sp[3]; cam.current = true; cam.global_position = sp[1]; cam.look_at(sp[2])
		var hidden := []
		if sp.size() > 4 and String(sp[4]).begins_with("pick:"):
			await _frames(3)
			for pk in String(sp[4]).substr(5).split(";"):
				var xy := pk.split(",")
				_pick(Vector2(float(xy[0]), float(xy[1])))
		elif sp.size() > 4 and sp[4] == "hidemm":
			for k in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
				if k.visible: k.visible = false; hidden.append(k)
		elif sp.size() > 4 and String(sp[4]).begins_with("hidecls="):
			for k in get_tree().root.find_children("*", String(sp[4]).substr(8), true, false):
				if k is Node3D and k.visible: k.visible = false; hidden.append(k)
		elif sp.size() > 4 and sp[4] == "hidecsg":
			for k in get_tree().root.find_children("*", "CSGPolygon3D", true, false):
				if k.visible: k.visible = false; hidden.append(k)
		elif sp.size() > 4 and sp[4] == "hideparts":
			for k in get_tree().root.find_children("*", "GPUParticles3D", true, false):
				if k.visible: k.visible = false; hidden.append(k)
			for k in get_tree().root.find_children("*", "CPUParticles3D", true, false):
				if k.visible: k.visible = false; hidden.append(k)
		elif sp.size() > 4 and sp[4] != "":
			for k in get_parent().get_children():
				for sub in String(sp[4]).split("|"):
					if k is Node3D and String(k.name).contains(sub) and k.visible: k.visible = false; hidden.append(k)
		await _frames(3)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, sp[0]])
		print("[clean140] shot ", sp[0], " hid ", hidden.size())
		for k in hidden: k.visible = true
	get_tree().quit()

## prints every mesh whose world box touches the sphere (c, r): path, box, material colour
func _probe(c: Vector3, r: float) -> void:
	var st := [get_tree().root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for k in n.get_children(): st.append(k)
		var cs := n as CollisionShape3D
		if cs != null and cs.shape is BoxShape3D:
			var bx := cs.global_transform * AABB(-(cs.shape as BoxShape3D).size * 0.5, (cs.shape as BoxShape3D).size)
			if bx.grow(r).has_point(c): print("[probe] COLBOX ", cs.get_path(), " box ", bx.position.snapped(Vector3.ONE * 0.01), " ", bx.size.snapped(Vector3.ONE * 0.01))
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree(): continue
		var wa: AABB = mi.global_transform * mi.mesh.get_aabb()
		if not wa.grow(r).has_point(c): continue
		var m := mi.get_active_material(0)
		var col := ""
		if m is StandardMaterial3D: col = str((m as StandardMaterial3D).albedo_color)
		elif m is ShaderMaterial: col = "shader " + str((m as ShaderMaterial).shader.resource_path.get_file())
		var la := mi.mesh.get_aabb().size
		if _thin:
			var srt := [la.x, la.y, la.z]; srt.sort()
			if srt[2] < 2.0 or srt[1] > 0.45: continue
		print("[probe] ", mi.get_path(), " box ", wa.position.snapped(Vector3.ONE * 0.01), " ", wa.size.snapped(Vector3.ONE * 0.01), " local ", la.snapped(Vector3.ONE * 0.01), " rotY ", snappedf(rad_to_deg(mi.global_rotation.y), 0.1), " rotZ ", snappedf(rad_to_deg(mi.global_rotation.z), 0.1), " ", col, " ", mi.mesh.get_class())

## prints the meshes under a pixel (nearest first): path, distance, local size, colour
func _pick(px: Vector2) -> void:
	var o := cam.project_ray_origin(px); var d := cam.project_ray_normal(px)
	var hits := []
	var st := [get_tree().root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for k in n.get_children(): st.append(k)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree(): continue
		var inv: Transform3D = mi.global_transform.affine_inverse()
		var wa: AABB = mi.global_transform * mi.mesh.get_aabb()
		if wa.size.x > 900.0: continue
		if not wa.intersects_ray(o, d): continue
		var tm: TriangleMesh = mi.mesh.generate_triangle_mesh()
		if tm == null: continue
		var r := tm.intersect_ray(inv * o, (inv.basis * d).normalized())
		if r.is_empty(): continue
		var wp: Vector3 = mi.global_transform * r.position
		var m := mi.get_active_material(0)
		var col := ""
		if m is StandardMaterial3D: col = str((m as StandardMaterial3D).albedo_color)
		elif m is ShaderMaterial: col = "shader " + str((m as ShaderMaterial).shader.resource_path.get_file())
		hits.append([o.distance_to(wp), "[pick] %s px(%d,%d) dist %.1f at %s local %s %s" % [mi.get_path(), px.x, px.y, o.distance_to(wp), wp.snapped(Vector3.ONE * 0.1), mi.mesh.get_aabb().size.snapped(Vector3.ONE * 0.01), col]])
	hits.sort_custom(func(a, b): return a[0] < b[0])
	for h in hits.slice(0, 5): print(h[1])
