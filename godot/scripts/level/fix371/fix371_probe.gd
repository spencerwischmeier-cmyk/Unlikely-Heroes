extends Node
## fix371 probe (dev): `--fix371-log --fix371-from=N --fix371-to=M [--fix371-near=3.0]`
## For drawn frames N..M: the camera, and every visible GeometryInstance3D whose world box comes within `near` m of the lens and
## lies (partly) in front of it: path, class, mesh, material colour/transparency, distance.
## Other modes (all with --fix371-log):
##   --fix371-p2                 boss fight: force the phase 2 rip once the boss idles in phase 1, then log the next 360 frames
##   --fix371-ray=sx,sy;..       instead of the near list, every drawn piece a picture ray (0..1 screen) crosses within 40 m (box test)
##   --fix371-scan [--fix371-big] whole run, transparent pieces near the lens, each once
##   --fix371-stallcov [--fix371-orbit] plaza: frames where 4+ of 15 picture rays end in a market stall (EXPOSED) and the stall is
##                               still drawn (SHOWN); --fix371-orbit stands Vesk at 10 spots by the street stalls x 48 fixed views
##   --fix371-lipcov             boss fight (xvfb): frames where cam187 has a bale stack hidden and the cover block lip on it is drawn
##   --fix371-at=x,y,z,fx,fy,fz [--fix371-atshot --fix371-shot=png --fix371-vesk=x,y,z]  still from a fixed camera (xvfb)
##   --fix371-units [--fix371-each]  list cam325's awning / stall units
var args := OS.get_cmdline_user_args()
var f0 := 0
var f1 := 1 << 30
var near := 3.0
var n := 0
var seen := {}
var _p2 := false
var _p2_wait := 0
func _arg(k: String, d: String) -> String:
	for a in args:
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d
func _ready() -> void:
	f0 = int(_arg("--fix371-from", "0")); f1 = int(_arg("--fix371-to", str(1 << 30))); near = float(_arg("--fix371-near", "3.0"))
	process_priority = 1000
	if _arg("--fix371-at", "") != "":
		await get_tree().create_timer(12.0).timeout
		await _at(_arg("--fix371-at", "").split_floats(","))
		get_tree().quit(); return
	if args.has("--fix371-units"):
		await get_tree().create_timer(12.0).timeout
		var C325 := preload("res://scripts/level/cam325/cam325.gd")
		for u in C325._awning_units():
			var bx := AABB(); var first := true
			for m in u.ms:
				var b: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
				bx = b if first else bx.merge(b); first = false
			print("[f371] unit %s meshes %d box %s" % [u.name, u.ms.size(), bx])
			if args.has("--fix371-each"):
				for m in u.ms: print("     %s %s" % [(m as Node).get_path(), (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()])
		get_tree().quit()
func _process(_dt: float) -> void:
	n = Engine.get_process_frames()
	if args.has("--fix371-lipcov"):
		_lipcov()
		if not args.has("--fix371-p2"): return
	if args.has("--fix371-stallcov"):
		if args.has("--fix371-orbit"): _orbit()
		_stallcov(); return
	if args.has("--fix371-p2") and not _p2:
		for b in get_tree().get_nodes_in_group("boss"):
			if b.get("fan_lines") != null and String(b.get("state")) == "idle" and int(b.get("phase")) == 1:
				_p2_wait += 1
				if _p2_wait > 30:
					_p2 = true; b._hurt(float(b.get("hp")) - float(b.get("BOSS_HP")) * 0.5 + 0.1)
					f0 = n; f1 = n + 360
					print("[f371] P2 forced at frame %d" % n)
		return
	if args.has("--fix371-lipcov"): return
	var scan := args.has("--fix371-scan")
	if not scan and (n < f0 or n > f1): return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	if scan and n % 2 == 1: return
	var cp := cam.global_position
	var fwd := -cam.global_basis.z
	var line := "[f371] f=%d cam=%s fwd=%s" % [n, cp.snapped(Vector3.ONE * 0.01), fwd.snapped(Vector3.ONE * 0.01)]
	var pl = Game.player
	if pl: line += " vesk=%s" % (pl.global_position as Vector3).snapped(Vector3.ONE * 0.01)
	if not scan: print(line)
	var rays := _arg("--fix371-ray", "")
	if rays != "":
		_rays(cam, rays); return
	var st: Array = [get_tree().root]
	while not st.is_empty():
		var nd: Node = st.pop_back()
		st.append_array(nd.get_children())
		if not (nd is GeometryInstance3D) or not (nd as Node3D).is_visible_in_tree(): continue
		var gi := nd as GeometryInstance3D
		if gi.layers & cam.cull_mask == 0: continue
		var bb := gi.global_transform * gi.get_aabb()
		if bb.size.length() > 200.0 or bb.size.length() < 0.001: continue
		var c := bb.get_center()
		var cl := Vector3(clampf(cp.x, bb.position.x, bb.end.x), clampf(cp.y, bb.position.y, bb.end.y), clampf(cp.z, bb.position.z, bb.end.z))
		var d := cl.distance_to(cp)
		if d > near: continue
		if (c - cp).dot(fwd) < -bb.size.length() * 0.5: continue
		if args.has("--fix371-big") and bb.size.length() < 0.6: continue
		var info := ""
		var m: Material = gi.material_override
		if m == null and gi is MeshInstance3D and (gi as MeshInstance3D).mesh and (gi as MeshInstance3D).mesh.get_surface_count() > 0:
			m = (gi as MeshInstance3D).get_active_material(0)
		if m is StandardMaterial3D:
			var sm := m as StandardMaterial3D
			info = "col=%s tr=%d unsh=%d" % [sm.albedo_color, sm.transparency, sm.shading_mode]
		elif m: info = m.get_class()
		var mesh: Variant = (gi as MeshInstance3D).mesh if gi is MeshInstance3D else null
		if scan:
			if not (m is BaseMaterial3D and (m as BaseMaterial3D).transparency != 0): continue
			var k := str(gi.get_path())
			if not seen.has(k): print("[f371] NEW f=%d %s %s mesh=%s d=%.2f box=%s %s | %s" % [n, k, gi.get_class(), mesh.get_class() if mesh else "-", d, bb, info, line])
			seen[k] = int(seen.get(k, 0)) + 1
			continue
		print("   %s %s mesh=%s d=%.2f box=%s %s" % [gi.get_path(), gi.get_class(), mesh.get_class() if mesh else "-", d, bb, info])

## `--fix371-ray=sx,sy;sx,sy` (0..1 screen): every visible GeometryInstance3D whose box a picture ray crosses within 40 m
func _rays(cam: Camera3D, spec: String) -> void:
	var vs := get_viewport().get_visible_rect().size
	for sp in spec.split(";"):
		var v := sp.split_floats(",")
		var px := Vector2(v[0] * vs.x, v[1] * vs.y)
		var o := cam.project_ray_origin(px); var dir := cam.project_ray_normal(px)
		var hits: Array = []
		var st: Array = [get_tree().root]
		while not st.is_empty():
			var nd: Node = st.pop_back()
			st.append_array(nd.get_children())
			if not (nd is GeometryInstance3D) or not (nd as Node3D).is_visible_in_tree(): continue
			var gi := nd as GeometryInstance3D
			if gi.layers & cam.cull_mask == 0: continue
			var ab := gi.get_aabb()
			if ab.size.length() < 0.0001 or (gi.global_transform * ab).size.length() > 60.0: continue
			var inv := gi.global_transform.affine_inverse()
			var lo := inv * o; var ld := (inv.basis * dir)
			var h = ab.intersects_ray(lo, ld)
			if h == null: continue
			var d := (gi.global_transform * (h as Vector3)).distance_to(o)
			if ab.has_point(lo): d = 0.0
			if d > 40.0: continue
			var m: Material = gi.material_override
			if m == null and gi is MeshInstance3D and (gi as MeshInstance3D).mesh and (gi as MeshInstance3D).mesh.get_surface_count() > 0:
				m = (gi as MeshInstance3D).get_active_material(0)
			var info := m.get_class() if m else "-"
			if m is StandardMaterial3D: info = "col=%s tr=%d unsh=%d" % [(m as StandardMaterial3D).albedo_color, (m as StandardMaterial3D).transparency, (m as StandardMaterial3D).shading_mode]
			var mesh: Variant = (gi as MeshInstance3D).mesh if gi is MeshInstance3D else null
			hits.append([d, "%s %s mesh=%s box=%s %s" % [gi.get_path(), gi.get_class(), mesh.get_class() if mesh else "-", gi.global_transform * ab, info]])
		hits.sort_custom(func(a, b): return a[0] < b[0])
		print("  ray %s:" % sp)
		for i in mini(8, hits.size()): print("    d=%.2f %s" % [hits[i][0], hits[i][1]])

## `--fix371-stallcov`: every frame of a plaza fight, the 15 picture rays (4.6 m, physics, nearer than Vesk) that end inside a market
## stall's box; a frame where 4+ end in one stall is EXPOSED, and SHOWN if that stall's meshes are still drawn (fix off: always).
var _cov := {frames = 0, exposed = 0, shown = 0, lens_in = 0, lens_in_shown = 0}
var _stb := {}
const SAMPLES := [Vector2(0.5, 0.5), Vector2(0.1, 0.1), Vector2(0.5, 0.1), Vector2(0.9, 0.1), Vector2(0.1, 0.5), Vector2(0.9, 0.5), Vector2(0.1, 0.9), Vector2(0.5, 0.9), Vector2(0.9, 0.9),
	Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.3, 0.7), Vector2(0.7, 0.7), Vector2(0.3, 0.5), Vector2(0.7, 0.5)]
func _stall_boxes() -> Dictionary:
	if not _stb.is_empty(): return _stb
	# the three stalls by plaza.gd's spots (frame at pos, yaw 0 or PI): counter + wall + roof, 3.4 x 2.8 x 2.6 m
	for e in [["SKY-FRUIT", Vector3(4.5, 0, 16.2), 1.0], ["PROP-POPS", Vector3(10.0, 0, 16.2), 1.0], ["HATS FOR HEADS", Vector3(15.5, 0, 35.2), -1.0]]:
		var c: Vector3 = e[1] + Vector3(0, 0, 0.15 * e[2])
		_stb[e[0]] = AABB(c - Vector3(1.75, 0.0, 1.45), Vector3(3.5, 2.75, 2.9))
	return _stb
func _stall_drawn(title: String, cam: Camera3D) -> bool:
	var C325 := preload("res://scripts/level/cam325/cam325.gd")
	var k := "stall371:" + title
	if not C325._aw.has(k): return true
	for m in C325._aw[k].meshes:
		if is_instance_valid(m) and (m as MeshInstance3D).is_visible_in_tree() and ((m as MeshInstance3D).layers & cam.cull_mask) != 0: return true
	return false
func _stallcov() -> void:
	var cam := get_viewport().get_camera_3d()
	var pl = Game.player
	if cam == null or pl == null: return
	var boxes := _stall_boxes()
	var cp := cam.global_position
	var vd: float = cp.distance_to((pl as Node3D).global_position + Vector3(0, 1.0, 0))
	var near := false
	for t in boxes: if (boxes[t] as AABB).grow(5.0).has_point(cp): near = true
	if not near: return
	if args.has("--fix371-orbit") and (n - _ob_t0) % 8 < 5: return   # (count the settled frames of a pose)
	_cov.frames += 1
	var vs := get_viewport().get_visible_rect().size
	var ss := cam.get_world_3d().direct_space_state
	var cnt := {}
	for sp in SAMPLES:
		var px: Vector2 = sp * vs
		var o := cam.project_ray_origin(px); var dir := cam.project_ray_normal(px)
		var q := PhysicsRayQueryParameters3D.create(o, o + dir * minf(4.6, vd)); q.exclude = [(pl as CollisionObject3D).get_rid()]
		var h := ss.intersect_ray(q)
		if h.is_empty(): continue
		for t in boxes:
			if (boxes[t] as AABB).grow(0.05).has_point(h.position): cnt[t] = int(cnt.get(t, 0)) + 1
	for t in boxes:
		var inside := _in_solid(cp) and (boxes[t] as AABB).has_point(cp)
		var ex := int(cnt.get(t, 0)) >= 4
		if not (inside or ex): continue
		var drawn := _stall_drawn(t, cam)
		if ex:
			_cov.exposed += 1
			if drawn: _cov.shown += 1
		if inside:
			_cov.lens_in += 1
			if drawn: _cov.lens_in_shown += 1
		if drawn: print("[f371] STALL f=%d %s rays=%d inside=%s cam=%s pose=%d" % [n, t, int(cnt.get(t, 0)), inside, cp.snapped(Vector3.ONE * 0.01), (n - _ob_t0) / 8])
	if n % 300 == 0: print("[f371] cov ", _cov)
func _exit_tree() -> void:
	if args.has("--fix371-stallcov"): print("[f371] cov final ", _cov)
	if args.has("--fix371-lipcov"): print("[f371] lipcov final ", _lc)

## `--fix371-orbit` (with --fix371-stallcov): Vesk stands at spots round the two street stalls and the view turns through 24 yaws x 2
## pitches, 8 frames each, so the same poses are measured with the fix on and off.
const ORBIT_SPOTS := [Vector3(2.4, 0, 16.9), Vector3(6.6, 0, 16.9), Vector3(4.5, 0, 18.3), Vector3(4.5, 0, 14.6), Vector3(2.6, 0, 15.0),
	Vector3(7.9, 0, 16.9), Vector3(12.1, 0, 16.9), Vector3(10.0, 0, 18.3), Vector3(10.0, 0, 14.6), Vector3(12.0, 0, 15.0)]
var _ob_t0 := -1
func _orbit() -> void:
	if _ob_t0 < 0:
		if Time.get_ticks_msec() < 14000 or Game.player == null: return
		_ob_t0 = n
	var k := n - _ob_t0
	var pose := k / 8
	var only := int(_arg("--fix371-only", "-1"))
	if only >= 0:
		pose = only
		if k == 40:
			var img := get_viewport().get_texture().get_image()
			img.save_png(_arg("--fix371-shot", "/tmp/f371_pose.png")); print("[f371] shot pose %d" % only); get_tree().quit(); return
	var spot := pose / 48
	if spot >= ORBIT_SPOTS.size():
		print("[f371] cov final ", _cov); get_tree().quit(); return
	var rig: Node = null
	var c := get_viewport().get_camera_3d()
	var p: Node = c
	while p != null:
		if p.get("yaw") != null and p.get("pitch") != null: rig = p; break
		p = p.get_parent()
	var pl := Game.player as CharacterBody3D
	pl.global_position = ORBIT_SPOTS[spot]; pl.velocity = Vector3.ZERO
	if rig and k % 8 == 0:
		var i := pose % 48
		rig.set("yaw", TAU * float(i / 2) / 24.0); rig.set("pitch", -0.08 if i % 2 == 0 else -0.35)

func _in_solid(p: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new(); q.position = p
	return not get_viewport().get_camera_3d().get_world_3d().direct_space_state.intersect_point(q, 1).is_empty()

## `--fix371-at=x,y,z,fx,fy,fz`: a camera at that pose (game fov); a grid of picture rays tested against every mesh's real triangles
## (MeshInstance3D only, within 40 m): the first hit of each ray. For still scenery (moving things are not where they were).
var _tm := {}
func _at(v: PackedFloat64Array) -> void:
	var gc := get_viewport().get_camera_3d()
	var cam := Camera3D.new(); add_child(cam); cam.fov = gc.fov if gc else 70.0; cam.near = gc.near if gc else 0.05
	cam.global_position = Vector3(v[0], v[1], v[2]); cam.look_at(cam.global_position + Vector3(v[3], v[4], v[5]), Vector3.UP); cam.current = true
	var o := cam.global_position
	var meshes: Array = []
	for nd in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var m := nd as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree() or (m.layers & cam.cull_mask) == 0: continue
		var bb := m.global_transform * m.get_aabb()
		if bb.size.length() > 300.0: continue
		var cl := Vector3(clampf(o.x, bb.position.x, bb.end.x), clampf(o.y, bb.position.y, bb.end.y), clampf(o.z, bb.position.z, bb.end.z))
		if cl.distance_to(o) < 40.0: meshes.append(m)
	print("[f371] at %s: %d meshes" % [o, meshes.size()])
	if args.has("--fix371-atshot"):
		var pl := Game.player as CharacterBody3D
		var vp := _arg("--fix371-vesk", "")
		if pl and vp != "":
			var w := vp.split_floats(",")
			for i in 20:
				pl.global_position = Vector3(w[0], w[1], w[2]); pl.velocity = Vector3.ZERO
				cam.global_position = Vector3(v[0], v[1], v[2]); cam.look_at(cam.global_position + Vector3(v[3], v[4], v[5]), Vector3.UP); cam.current = true
				await get_tree().process_frame
		get_tree().paused = true; process_mode = Node.PROCESS_MODE_ALWAYS
		for i in 6: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_arg("--fix371-shot", "/tmp/f371_at.png")); print("[f371] at shot"); return
	var vs := get_viewport().get_visible_rect().size
	for yy in range(1, 10):
		var row := ""
		for xx in range(1, 10):
			var px := Vector2(xx / 10.0 * vs.x, yy / 10.0 * vs.y)
			var ro := cam.project_ray_origin(px); var rd := cam.project_ray_normal(px)
			var best := 1e9; var who := "-"
			for m: MeshInstance3D in meshes:
				var inv := m.global_transform.affine_inverse()
				var lo := inv * ro; var ld := inv.basis * rd
				if m.get_aabb().grow(0.01).intersects_ray(lo, ld) == null and not m.get_aabb().has_point(lo): continue
				if not _tm.has(m.mesh): _tm[m.mesh] = m.mesh.generate_triangle_mesh()
				var tm: TriangleMesh = _tm[m.mesh]
				if tm == null: continue
				var h := tm.intersect_ray(lo, ld)
				if h.is_empty(): continue
				var d := (m.global_transform * (h.position as Vector3)).distance_to(ro)
				if d < best: best = d; who = "%s" % m.get_path()
			print("[f371]  px(%.1f,%.1f) d=%.2f %s" % [xx / 10.0, yy / 10.0, best, who])

## `--fix371-lipcov` (xvfb, boss fight): frames where cam187 has a bale stack hidden and the glowing lip on it is still drawn
var _lc := {frames = 0, stack_hidden = 0, lip_left = 0}
var _c187: Node = null
func _lipcov() -> void:
	var F := preload("res://scripts/level/fix371/fix371_lip.gd")
	var was: int = F._lvl
	if not F.ensure(): return
	if F._lvl != was or n % 300 == 0: print("[f371] lips found: %d" % F._lips.size())
	if _c187 != null and not is_instance_valid(_c187): _c187 = null
	if _c187 == null:
		for nd in get_tree().root.find_children("*", "Node", true, false):
			if nd.get("hid") is Dictionary and nd.get("awnings") != null: _c187 = nd; break
		if _c187 != null and not is_instance_valid(_c187): _c187 = null
	if _c187 == null: return
	var cam := get_viewport().get_camera_3d()
	_lc.frames += 1
	var hid: Dictionary = _c187.get("hid")
	for e in F._lips:
		if not is_instance_valid(e[0]): continue
		var lip: MeshInstance3D = e[0]
		var c: Vector3 = (e[1] as AABB).get_center()
		var under := false
		for k in hid:
			var u: Dictionary = hid[k].u
			if not u.has("mm"): continue
			var b: AABB = u.box
			if b.grow(0.3).has_point(Vector3(c.x, b.get_center().y, c.z)) and absf(c.y - b.end.y) < 0.35: under = true; break
		if not under: continue
		_lc.stack_hidden += 1
		if lip.is_visible_in_tree() and (lip.layers & cam.cull_mask) != 0:
			_lc.lip_left += 1
	if n % 600 == 0: print("[f371] lipcov ", _lc)
