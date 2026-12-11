extends Node
## cam187 dev probe (`--cam187-probe=<prefix>`, with --enemy-test=zone --story-from=<zone> --et-bot --no-cutscenes --save=<name>; for the
## pictures run it under xvfb with gl_compatibility, headless gives the geometry numbers only). Counts the "blocked" frames the beta
## tester found by eye, 4 times a second while the camera runs: a frame is BLOCKED when the lens is inside a drawn mesh, when 5+ of 15
## rays through the picture (5x3 grid, 5 m) hit a drawn piece nearer than Vesk (walls and floors excepted), or when the picture is
## nearly black. It also counts LOW frames (camera pitched up so the lens sits under Vesk's chest). Flagged frames are saved small
## (`<prefix>_<n>.png`) when there is a renderer. Prints one line per flagged sample and a summary. Dev only, off unless asked.
const LH := preload("res://scripts/level/cam146/lens_hide.gd")
var prefix := ""
var _meshes: Array = []
var _tris: Dictionary = {}
var _t := 0.0
var _rt := 0.0
var n := 0; var blocked := 0; var dark := 0; var low := 0; var shown := 0; var inside := 0
var _seen_names := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cam187-probe="): prefix = a.substr(15)
	process_priority = 200

func _refresh() -> void:
	_meshes.clear()
	var L = Game.level
	if L == null: return
	for m in L.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or mi.skin != null or mi.layers == 0 or not mi.is_visible_in_tree(): continue
		var p: Node = mi
		var skip := false
		for i in 8:
			if p == null or p == L: break
			if p is Skeleton3D or p is CharacterBody3D or p is Label3D: skip = true; break
			for g in [&"targets", &"bots", &"boss", &"npc", &"crowd", &"player"]: if p.is_in_group(g): skip = true
			var lw := String(p.name).to_lower()
			if lw.contains("crowd") or lw.contains("folk") or lw.contains("npc") or lw.contains("vesk") or lw.contains("dodger"): skip = true
			if skip: break
			p = p.get_parent()
		if not skip: _meshes.append(mi)

func _tri(mesh: Mesh) -> TriangleMesh:
	if _tris.has(mesh): return _tris[mesh]
	var tm: TriangleMesh = mesh.generate_triangle_mesh()
	_tris[mesh] = tm
	return tm

func _process(dt: float) -> void:
	var pl = Game.player; var cam = Game.cam
	if pl == null or cam == null or Game.level == null or not cam.camera.current: return
	if Engine.get_process_frames() < 200 or (get_tree().get_nodes_in_group("targets").is_empty() and not OS.get_cmdline_user_args().has("--no-bots")): return
	_rt -= dt
	if _rt <= 0.0: _rt = 3.0; _refresh()
	_t -= dt
	if _t > 0.0: return
	_t = 0.25
	n += 1
	if n == 1 and OS.get_cmdline_user_args().has("--cam187-first"): _first()
	if n == 1 and OS.get_cmdline_user_args().has("--cam187-top"):
		for ch in Game.level.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null and String(ch.name).begins_with("@MeshInstance3D@"):
				var mi := ch as MeshInstance3D
				var bx: AABB = mi.global_transform * mi.get_aabb()
				var mat = mi.get_active_material(0)
				var d := ""
				if mat is BaseMaterial3D: d = ((mat as BaseMaterial3D).albedo_texture.resource_path.get_file() if (mat as BaseMaterial3D).albedo_texture else "-")
				elif mat is ShaderMaterial: d = "shader " + ((mat as ShaderMaterial).shader.resource_path.get_file() if (mat as ShaderMaterial).shader else "?")
				if bx.position.x > -40 and bx.end.x < 40 and bx.position.z > 10 and bx.end.z < 60:
					print("[cam187-top] ", ch.name, " ", bx.get_center().snapped(Vector3(.1,.1,.1)), " ", bx.size.snapped(Vector3(.1,.1,.1)), " ", d, " cam187=", mi.has_meta(&"cam187"), " surfs ", mi.mesh.get_surface_count())
	if n == 1:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--cam187-sweep="): _sweep(a.substr(15))
			if a.begins_with("--cam187-near="):
				var q := a.substr(14).split_floats(",")
				for m in Game.level.find_children("*", "MeshInstance3D", true, false):
					var mi := m as MeshInstance3D
					if mi.mesh == null: continue
					var bx: AABB = mi.global_transform * mi.get_aabb()
					if bx.grow(float(q[3])).has_point(Vector3(q[0], q[1], q[2])) and bx.size.length() < 30.0:
						var mat = mi.get_active_material(0)
						var d := "none"
						if mat is BaseMaterial3D: d = "%s tex=%s emis=%s unshaded=%s" % [(mat as BaseMaterial3D).albedo_color, (mat as BaseMaterial3D).albedo_texture.resource_path if (mat as BaseMaterial3D).albedo_texture else "-", (mat as BaseMaterial3D).emission_enabled, (mat as BaseMaterial3D).shading_mode == 0]
						elif mat is ShaderMaterial: d = "shader " + ((mat as ShaderMaterial).shader.resource_path.get_file() if (mat as ShaderMaterial).shader else "?")
						print("[cam187-near] ", Game.level.get_path_to(mi), " ", mi.mesh.get_class(), " ", bx.get_center().snapped(Vector3(.1, .1, .1)), " size ", bx.size.snapped(Vector3(.1, .1, .1)), " ", d)
			if a.begins_with("--cam187-spot="): _spot(a.substr(14).split_floats(","))
			if a.begins_with("--cam187-stills="): _stills(a.substr(16))
	if n == 1 and OS.get_cmdline_user_args().has("--cam187-boards"):
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--cam187-region="):
				var v := a.substr(16).split_floats(",")
				_region_flat(Rect2(v[0], v[1], v[2] - v[0], v[3] - v[1]))
	var lens: Vector3 = cam.camera.global_position
	var vc: Vector3 = pl.global_position + Vector3(0, 1.0, 0)
	var dv := lens.distance_to(vc)
	var vs := get_viewport().get_visible_rect().size
	var why := ""
	var hits := 0
	var names := {}
	for sp in [Vector2(0.5, 0.5), Vector2(0.1, 0.12), Vector2(0.9, 0.12), Vector2(0.1, 0.88), Vector2(0.9, 0.88), Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.3, 0.7), Vector2(0.7, 0.7), Vector2(0.5, 0.15), Vector2(0.5, 0.85), Vector2(0.15, 0.5), Vector2(0.85, 0.5), Vector2(0.3, 0.5), Vector2(0.7, 0.5)]:
		var d: Vector3 = cam.camera.project_ray_normal(sp * vs)
		var best := 5.0; var bn := ""
		for mi in _meshes:
			if not is_instance_valid(mi) or mi.layers == 0: continue
			var bx: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			if not bx.grow(0.2).intersects_segment(lens, lens + d * 5.0) and not bx.grow(0.2).has_point(lens): continue
			var tm := _tri((mi as MeshInstance3D).mesh)
			if tm == null: continue
			var inv := (mi as MeshInstance3D).global_transform.affine_inverse()
			var h := tm.intersect_ray(inv * lens, inv.basis * d)
			if h.is_empty(): continue
			var wp: Vector3 = (mi as MeshInstance3D).global_transform * (h.position as Vector3)
			var nm: Vector3 = ((mi as MeshInstance3D).global_transform.basis * (h.normal as Vector3)).normalized()
			var dist := wp.distance_to(lens)
			if dist < best and dist < dv - 0.3 and not (absf(nm.y) > 0.85 and wp.y < pl.global_position.y + 0.5):
				best = dist; bn = str(Game.level.get_path_to(mi))
		if bn != "": hits += 1; names[bn] = int(names.get(bn, 0)) + 1
	# the lens inside a drawn piece
	var inb := ""
	for mi in _meshes:
		if not is_instance_valid(mi) or mi.layers == 0: continue
		var bx: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		if bx.size.length() < 40.0 and bx.has_point(lens):
			var tm := _tri((mi as MeshInstance3D).mesh)
			if tm == null: continue
			var inv := (mi as MeshInstance3D).global_transform.affine_inverse()
			var cnt := 0
			for ax in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				if not tm.intersect_ray(inv * lens, inv.basis * ax).is_empty(): cnt += 1
			if cnt >= 5: inb = str(Game.level.get_path_to(mi)); break
	var img: Image = null
	var luma := 1.0
	if DisplayServer.get_name() != "headless":
		img = get_viewport().get_texture().get_image()
		if img != null:
			var sm := img.duplicate() as Image
			sm.resize(32, 18, Image.INTERPOLATE_BILINEAR)
			var s := 0.0
			for y in range(4, 14): for x in range(8, 24): s += sm.get_pixel(x, y).get_luminance()
			luma = s / 160.0
	var lowf: bool = cam.pitch_node.rotation.x > 0.2 and lens.y < pl.global_position.y + 0.7
	if lowf: low += 1
	if hits >= 5: why += "cover %d/15 %s " % [hits, names]
	if inb != "": why += "inside " + inb + " "; inside += 1
	if luma < 0.12: why += "dark luma %.2f " % luma; dark += 1
	if lowf: why += "low pitch %.2f " % cam.pitch
	if why != "":
		if hits >= 5 or inb != "" or luma < 0.12: blocked += 1
		var tag := "[cam187-probe] #%d t=%.1f " % [n, Time.get_ticks_msec() / 1000.0]
		print(tag, why, " lens ", lens.snapped(Vector3(.1, .1, .1)), " vesk ", pl.global_position.snapped(Vector3(.1, .1, .1)))
		if img != null and prefix != "" and shown < 40:
			shown += 1
			img.resize(640, 360, Image.INTERPOLATE_BILINEAR)
			img.save_png("%s_%03d.png" % [prefix, n])

func _exit_tree() -> void:
	print("[cam187-probe] RESULT samples %d blocked %d (inside %d, dark %d) low-camera %d" % [n, blocked, inside, dark, low])

## the pieces in the first picture: for a 9x5 grid of rays, the nearest drawn piece (any size, 40 m), with its colour; dark ones are listed
func _first() -> void:
	var cam = Game.cam
	var lens: Vector3 = cam.camera.global_position
	var vs := get_viewport().get_visible_rect().size
	var seen := {}
	for gx in 9:
		for gy in 5:
			var d: Vector3 = cam.camera.project_ray_normal(Vector2(vs.x * (0.06 + gx * 0.11), vs.y * (0.1 + gy * 0.2)))
			var best := 40.0; var bm: MeshInstance3D = null; var bn := Vector3.ZERO
			for mi in _meshes:
				if not is_instance_valid(mi): continue
				var bx: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
				if not bx.grow(0.2).intersects_segment(lens, lens + d * 40.0): continue
				var tm := _tri((mi as MeshInstance3D).mesh)
				if tm == null: continue
				var inv := (mi as MeshInstance3D).global_transform.affine_inverse()
				var h := tm.intersect_ray(inv * lens, inv.basis * d)
				if h.is_empty(): continue
				var wp: Vector3 = (mi as MeshInstance3D).global_transform * (h.position as Vector3)
				var dist := wp.distance_to(lens)
				if dist < best: best = dist; bm = mi; bn = wp
			if bm != null and not seen.has(bm):
				seen[bm] = true
				var mat = bm.get_active_material(0)
				var col := "?"
				if mat is BaseMaterial3D: col = str((mat as BaseMaterial3D).albedo_color) + (" tex" if (mat as BaseMaterial3D).albedo_texture != null else "")
				elif mat is ShaderMaterial: col = "shader " + str((mat as ShaderMaterial).shader.resource_path.get_file())
				print("[cam187-first] ray %d,%d dist %.1f at %s %s mesh %s box %s mat %s" % [gx, gy, best, bn.snapped(Vector3(.1,.1,.1)), Game.level.get_path_to(bm), bm.mesh.get_class(), (bm.global_transform * bm.get_aabb()).size.snapped(Vector3(.1,.1,.1)), col])

## `--cam187-boards`: every flat, dark, plain piece of 1.2 m or more (a blank black board), anywhere in the level
func _boards() -> void:
	for m in Game.level.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or mi.layers == 0: continue
		var bx: AABB = mi.global_transform * mi.get_aabb()
		var s := bx.size
		var mn := minf(s.x, minf(s.y, s.z))
		var mx := maxf(s.x, maxf(s.y, s.z))
		var mid := s.x + s.y + s.z - mn - mx
		if mn > 0.4 or mid < 1.0 or mx > 14.0: continue
		var mat = mi.get_active_material(0)
		if not (mat is BaseMaterial3D): continue
		var bm := mat as BaseMaterial3D
		if bm.albedo_texture != null or bm.albedo_color.get_luminance() > 0.1: continue
		print("[cam187-boards] ", Game.level.get_path_to(mi), " ", bx.get_center().snapped(Vector3(.1, .1, .1)), " size ", s.snapped(Vector3(.1, .1, .1)), " col ", bm.albedo_color, " emis ", bm.emission_enabled)

## `--cam187-region=x0,z0,x1,z1` with --cam187-boards: every flat piece of 1 m or more in a region, whatever its colour
func _region_flat(r: Rect2) -> void:
	for m in Game.level.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null: continue
		var bx: AABB = mi.global_transform * mi.get_aabb()
		if not r.has_point(Vector2(bx.get_center().x, bx.get_center().z)): continue
		var s := bx.size
		var mn := minf(s.x, minf(s.y, s.z)); var mx := maxf(s.x, maxf(s.y, s.z)); var mid := s.x + s.y + s.z - mn - mx
		if mn > 0.45 or mid < 1.0 or mx > 14.0 or (s.y < 0.5 and mn < 0.2 and bx.position.y < 0.3): continue
		var mat = mi.get_active_material(0)
		var d := "none"
		if mat is BaseMaterial3D: d = "%s tex=%s emis=%s" % [(mat as BaseMaterial3D).albedo_color, (mat as BaseMaterial3D).albedo_texture.resource_path if (mat as BaseMaterial3D).albedo_texture else "-", (mat as BaseMaterial3D).emission_enabled]
		elif mat is ShaderMaterial: d = "shader " + ((mat as ShaderMaterial).shader.resource_path.get_file() if (mat as ShaderMaterial).shader else "?")
		print("[cam187-flat] ", Game.level.get_path_to(mi), " layers ", mi.layers, " ", bx.get_center().snapped(Vector3(.1, .1, .1)), " size ", s.snapped(Vector3(.1, .1, .1)), " ", d)

## `--cam187-spot=x,y,z,yaw`: Vesk is put there (physics off), the rig settles, and the first-picture list is printed
func _spot(v: PackedFloat64Array) -> void:
	var pl = Game.player; var cam = Game.cam
	pl.set_physics_process(false); Game.input_locked = true
	pl.global_position = Vector3(v[0], v[1], v[2]); pl.velocity = Vector3.ZERO
	cam.yaw = v[3]; cam.pitch = -0.08; cam.look_idle = 9.0
	cam.snap(pl)
	for i in 30: cam.update(1.0 / 60.0, pl); await get_tree().process_frame
	print("[cam187-first] spot lens ", cam.camera.global_position.snapped(Vector3(.1, .1, .1)), " fwd ", (-cam.camera.global_basis.z).snapped(Vector3(.01, .01, .01)))
	_refresh()
	_first()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_spot_%d_%d_%d.png" % [prefix, int(v[0]), int(v[1]), int(v[2])])

## `--cam187-sweep=docks|canyon|plaza`: Vesk (physics off, input locked) is stood on a 2.5 m grid of free floor spots of the area, the rig is
## settled at 12 view directions x 2 pitches (level and aiming up at a flyer), and every settled frame is judged like a live sample.
## Prints the blocked / low counts and the pieces that blocked most. Run with and without `--no-cam187` for before / after.
func _floor(space: PhysicsDirectSpaceState3D, x: float, y: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y + 4.0, z), Vector3(x, y - 3.0, z)); q.collision_mask = 1
	var h := space.intersect_ray(q)
	return h.position.y if (h and h.normal.y > 0.9) else NAN

func _measure(cam, pl) -> Dictionary:
	var lens: Vector3 = cam.camera.global_position
	var vc: Vector3 = pl.global_position + Vector3(0, 1.0, 0)
	var dv := lens.distance_to(vc)
	var vs := get_viewport().get_visible_rect().size
	var hits := 0
	var names := {}
	for sp in SAMPLES:
		var d: Vector3 = cam.camera.project_ray_normal(sp * vs)
		var best := 5.0; var bn := ""
		for mi in _meshes:
			if not is_instance_valid(mi) or mi.layers == 0: continue
			var bx: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			if not bx.grow(0.2).intersects_segment(lens, lens + d * 5.0) and not bx.grow(0.2).has_point(lens): continue
			var tm := _tri((mi as MeshInstance3D).mesh)
			if tm == null: continue
			var inv := (mi as MeshInstance3D).global_transform.affine_inverse()
			var h := tm.intersect_ray(inv * lens, inv.basis * d)
			if h.is_empty(): continue
			var wp: Vector3 = (mi as MeshInstance3D).global_transform * (h.position as Vector3)
			var nm: Vector3 = ((mi as MeshInstance3D).global_transform.basis * (h.normal as Vector3)).normalized()
			var dist := wp.distance_to(lens)
			if dist < best and dist < dv - 0.3 and not (absf(nm.y) > 0.85 and wp.y < pl.global_position.y + 0.5):
				best = dist; bn = str(Game.level.get_path_to(mi))
		if bn != "": hits += 1; names[bn] = int(names.get(bn, 0)) + 1
	var inb := ""
	for mi in _meshes:
		if not is_instance_valid(mi) or mi.layers == 0: continue
		var bx: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		if bx.size.length() < 40.0 and bx.has_point(lens):
			var tm := _tri((mi as MeshInstance3D).mesh)
			if tm == null: continue
			var inv := (mi as MeshInstance3D).global_transform.affine_inverse()
			var cnt := 0
			for ax in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				if not tm.intersect_ray(inv * lens, inv.basis * ax).is_empty(): cnt += 1
			if cnt >= 5: inb = str(Game.level.get_path_to(mi)); break
	return {hits = hits, names = names, inside = inb, lens = lens}

const SAMPLES: Array[Vector2] = [Vector2(0.5, 0.5), Vector2(0.1, 0.12), Vector2(0.9, 0.12), Vector2(0.1, 0.88), Vector2(0.9, 0.88), Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.3, 0.7), Vector2(0.7, 0.7), Vector2(0.5, 0.15), Vector2(0.5, 0.85), Vector2(0.15, 0.5), Vector2(0.85, 0.5), Vector2(0.3, 0.5), Vector2(0.7, 0.5)]

func _sweep(which: String) -> void:
	var pl = Game.player; var cam = Game.cam; var L = Game.level
	pl.set_physics_process(false); Game.input_locked = true
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var space: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var rect: Rect2
	match which:
		"docks": rect = L.islands.pier_a
		"canyon": rect = Rect2(L.islands.pier_a.end.x + 4.0, 10.0, 36.0, 40.0)
		_: rect = L.islands.plaza
	var step := 2.5
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cam187-step="): step = float(a.substr(14))
	var spots: Array = []
	var x := rect.position.x + 2.0
	while x < rect.end.x - 2.0:
		var z := rect.position.y + 2.0
		while z < rect.end.y - 2.0:
			var fy := _floor(space, x, 0.1, z)
			if not is_nan(fy): spots.append(Vector3(x, fy + 0.05, z))
			z += step
		x += step
	_refresh()
	var cloth := 0
	var total := 0; var bl := 0; var in_n := 0; var lowc := 0
	var tops := {}
	var dt := 1.0 / 60.0
	for pos in spots:
		for k in 12:
			for pk in 2:
				var yaw := k * TAU / 12.0
				cam.yaw = yaw; cam.pitch = -0.08 if pk == 0 else 0.5; cam.look_idle = 0.0
				cam._boom_len = 4.3; cam._boom_v = 0.0; cam._occl_t = 0.0; cam._clear_t = 0.0; cam._ex_n = -1
				pl.global_position = pos; pl.velocity = Vector3.ZERO; pl.grounded = true
				cam.snap(pl)
				for i in 30: cam.update(dt, pl)
				cam.camera.global_position = cam.pitch_node.global_transform * Vector3(0, 0, cam.arm.spring_length)
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
				var r := _measure(cam, pl)
				total += 1
				if pk == 1 and total < 120 and total % 8 == 2: print("[cam187-sweep] pitch.5 lens y rel %.2f pivot rel %.2f rotx %.2f pitch %.2f boom %.2f lift %.2f" % [r.lens.y - pos.y, cam.pitch_node.global_position.y - pos.y, cam.pitch_node.rotation.x, cam.pitch, cam.arm.spring_length, cam._lift187])
				var lowf: bool = r.lens.y < pos.y + 0.55 and cam.arm.spring_length > 1.5
				if lowf:
					lowc += 1
					if lowc <= 6: print("[cam187-sweep] low at %s yaw %.2f pitch %.2f boom %.2f lens %s lift %.2f" % [pos.snapped(Vector3(.1,.1,.1)), yaw, cam.pitch, cam.arm.spring_length, r.lens.snapped(Vector3(.1,.1,.1)), cam._lift187])
				if r.hits >= 5 or r.inside != "":
					bl += 1
					for nmk in (r.names as Dictionary):
						var mo := Game.level.get_node_or_null(NodePath(nmk)) as MeshInstance3D
						if mo != null and mo.get_active_material(0) is BaseMaterial3D and (mo.get_active_material(0) as BaseMaterial3D).albedo_texture != null and String((mo.get_active_material(0) as BaseMaterial3D).albedo_texture.resource_path).ends_with("cloth_albedo.png"):
							cloth += 1; break
					if r.inside != "": in_n += 1
					var key: String = ("inside " + r.inside) if r.inside != "" else str((r.names as Dictionary).keys()[0] if not (r.names as Dictionary).is_empty() else "?")
					tops[key] = int(tops.get(key, 0)) + 1
					if bl <= 12: print("[cam187-sweep] blocked %s at %s yaw %.2f pitch %.2f hits %d %s" % [which, pos.snapped(Vector3(.1, .1, .1)), yaw, cam.pitch, r.hits, r.names if r.inside == "" else "inside " + r.inside])
	var ks := tops.keys(); ks.sort_custom(func(a, b): return tops[a] > tops[b])
	print("[cam187-sweep] RESULT %s: %d placements, blocked %d (inside %d), low camera %d, blocked by cloth (awnings, banners) %d" % [which, total, bl, in_n, lowc, cloth])
	for kk in ks.slice(0, 8): print("[cam187-sweep]   ", tops[kk], "  ", kk)
	get_tree().quit()

## `--cam187-stills=<prefix>` (xvfb, gl_compatibility, with --no-bots --story-from=<plaza|docks> --save=<name>): stands Vesk at the spots of
## the beta stills that belong to this area and saves 1280x720 pictures (`<prefix>_<name>.png`); run with and without `--no-cam187`.
const STILLS := {
	plaza = [["stall_front", Vector3(12, 0.05, 16), 4.49, -0.08], ["stall_close", Vector3(8.2, 0.05, 18.4), 3.9, -0.08], ["stall_low", Vector3(10, 0.05, 19.5), 3.14159, 0.2]],
	docks = [["container_left", Vector3(86, 0.1, 32), 3.14, -0.08], ["container_hug", Vector3(86, 1.1, 24.5), 2.62, -0.08], ["flyer_low", Vector3(72, 0.1, 30), 3.14, 0.55]],
}
func _stills(prefix: String) -> void:
	var pl = Game.player; var cam = Game.cam
	pl.set_physics_process(false); Game.input_locked = true
	var which := "docks" if OS.get_cmdline_user_args().has("--story-from=docks") else "plaza"
	for st in STILLS[which]:
		var v: Vector3 = st[1]
		pl.global_position = v; pl.velocity = Vector3.ZERO; pl.grounded = true
		cam.yaw = st[2]; cam.pitch = st[3]; cam.look_idle = 0.0
		cam._boom_len = 4.3; cam._boom_v = 0.0; cam._occl_t = 0.0; cam._clear_t = 0.0; cam._ex_n = -1
		cam.snap(pl)
		for i in 40:
			cam.update(1.0 / 60.0, pl)
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		for i in 10:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
		img.save_png("%s_%s.png" % [prefix, st[0]])
		print("[cam187-stills] ", st[0], " lens ", cam.camera.global_position.snapped(Vector3(.1, .1, .1)), " rotx %.2f" % cam.pitch_node.rotation.x)
	get_tree().quit()
