extends Node
const Guard := preload("res://scripts/level/cam188/lens_guard.gd")
## cam188 dev probe (off unless asked; xvfb + gl_compatibility for the picture; add --no-bots --no-title --no-cutscenes --story-from=plaza --save=<name>):
##  `--cam188-spot=x,y,z,yaw,pitch,<out.png>[,u,v;u,v...]`  stands Vesk there (physics off), settles the rig, saves a 1280x720 still, prints for every
##  listed picture point (u,v in 0..1; default a 7x4 grid) the nearest drawn thing under it: a MeshInstance3D, a MultiMesh instance or a Label3D,
##  with its path, material, box and the nearest script-built owner. Then quits.
var _meshes: Array = []
var FLUSH_DIRS: Array = []
var _tris: Dictionary = {}

var _wt := 0.0
var _wn := 0
var _wz := 0
var _wfm: MeshInstance3D = null

## `--cam188-watch` (with --enemy-test=zone --story-from=plaza --et-bot): while the lens is within 6 m of the fountain axis, 5 times a second:
## lens, Vesk, pitch, boom, how many of 26 directions hit the fountain mesh within 0.35 m, and how many of 15 picture rays hit any collider (0 = sky only)
func _process(dt: float) -> void:
	var cam = Game.cam; var pl = Game.player
	if cam == null or pl == null or Game.level == null or not OS.get_cmdline_user_args().has("--cam188-watch"): return
	var lens: Vector3 = cam.arm.global_transform * Vector3(0, 0, cam.arm.spring_length)
	if Vector2(lens.x, lens.z - 28.0).length() > 7.0: return
	if Guard.ready == false: Guard.setup(Game.level)
	_wn += 1
	var zin := Guard.inside(lens)
	if zin: _wz += 1
	_wt -= dt
	if _wt > 0.0: return
	_wt = 0.2
	if _wfm == null:
		for m in Game.level.find_children("Mesh_0", "MeshInstance3D", true, false):
			if String(Game.level.get_path_to(m)).contains("fountain"): _wfm = m
		if _wfm == null: return
	var fin: Transform3D = _wfm.global_transform.affine_inverse()
	var fh := 0
	for fd in FLUSH_DIRS:
		var hh := _tri(_wfm.mesh).intersect_ray(fin * lens, fin.basis * fd)
		if not hh.is_empty() and ((_wfm.global_transform * (hh.position as Vector3)).distance_to(lens) < 0.35): fh += 1
	var space: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var vs := get_viewport().get_visible_rect().size
	var hits := 0
	for gy in 3: for gx in 5:
		var d: Vector3 = cam.camera.project_ray_normal(Vector2(0.1 + gx * 0.2, 0.15 + gy * 0.35) * vs)
		var q := PhysicsRayQueryParameters3D.create(lens, lens + d * 80.0); q.collision_mask = 1
		if not space.intersect_ray(q).is_empty(): hits += 1
	print("[cam188-watch] ZONE %s t %.1f lens %s vesk %s pitch %.2f boom %.2f flush %d rays %d/15" % [str(zin), Time.get_ticks_msec() / 1000.0, lens.snapped(Vector3(.1, .1, .1)), pl.global_position.snapped(Vector3(.1, .1, .1)), cam.pitch, cam.arm.spring_length, fh, hits])

func _ready() -> void:
	for sx in [-1, 0, 1]: for sy in [-1, 0, 1]: for sz in [-1, 0, 1]:
		if sx != 0 or sy != 0 or sz != 0: FLUSH_DIRS.append(Vector3(sx, sy, sz).normalized())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam188-spot="): _spot.call_deferred(a.substr(14))
		if a == "--cam188-water": _water.call_deferred()
		if a == "--cam188-watch": set_process(true)
		if a == "--cam188-fountain": _fountain.call_deferred()
		if a.begins_with("--cam188-ring="): _ring.call_deferred(a.substr(14))

func _tri(mesh: Mesh) -> TriangleMesh:
	if not _tris.has(mesh): _tris[mesh] = mesh.generate_triangle_mesh()
	return _tris[mesh]

func _owner_script(n: Node) -> String:
	var p := n
	while p != null:
		var s = p.get_script()
		if s != null and String(s.resource_path) != "": return "%s@%s" % [p.name, String(s.resource_path).get_file()]
		if p == Game.level: break
		p = p.get_parent()
	return ""

func _mat(m: Material) -> String:
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		return "col %s tex %s emis %s unshaded %s" % [b.albedo_color, b.albedo_texture.resource_path.get_file() if b.albedo_texture else "-", b.emission_enabled, b.shading_mode == 0]
	if m is ShaderMaterial: return "shader " + ((m as ShaderMaterial).shader.resource_path.get_file() if (m as ShaderMaterial).shader else "?")
	return "none"

func _pick(lens: Vector3, d: Vector3, far: float) -> String:
	var best := far
	var res := ""
	for m in Game.level.find_children("*", "VisualInstance3D", true, false):
		if not (m as VisualInstance3D).is_visible_in_tree() or (m as VisualInstance3D).layers == 0: continue
		if m is MeshInstance3D:
			var mi := m as MeshInstance3D
			if mi.mesh == null or mi.skin != null: continue
			var bx: AABB = mi.global_transform * mi.get_aabb()
			if not bx.grow(0.1).intersects_segment(lens, lens + d * far): continue
			var inv := mi.global_transform.affine_inverse()
			var h := _tri(mi.mesh).intersect_ray(inv * lens, inv.basis * d)
			if h.is_empty(): continue
			var dist := (mi.global_transform * (h.position as Vector3)).distance_to(lens)
			if dist < best:
				best = dist
				res = "%.1f m MESH %s box %s at %s | %s | owner %s" % [dist, Game.level.get_path_to(mi), bx.size.snapped(Vector3(.1, .1, .1)), bx.get_center().snapped(Vector3(.1, .1, .1)), _mat(mi.get_active_material(0)), _owner_script(mi)]
		elif m is MultiMeshInstance3D:
			var mm := (m as MultiMeshInstance3D).multimesh
			if mm == null or mm.mesh == null: continue
			if OS.get_cmdline_user_args().has("--cam188-surf") and not String(m.name).contains("tram"): continue
			if mm.instance_count > 3000: continue
			var mab := mm.mesh.get_aabb()
			for i in mm.instance_count:
				var xf: Transform3D = (m as Node3D).global_transform * mm.get_instance_transform(i)
				if not (xf * mab).grow(0.05).intersects_segment(lens, lens + d * far): continue
				var inv := xf.affine_inverse()
				var h := _tri(mm.mesh).intersect_ray(inv * lens, inv.basis * d)
				if h.is_empty(): continue
				var dist := (xf * (h.position as Vector3)).distance_to(lens)
				if dist < best:
					best = dist
					var sf := ""
					if OS.get_cmdline_user_args().has("--cam188-surf") and mm.mesh is ArrayMesh:
						var bd := 1e9
						for si in mm.mesh.get_surface_count():
							var arr := mm.mesh.surface_get_arrays(si)
							var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
							var ix = arr[Mesh.ARRAY_INDEX]
							var o2: Vector3 = inv * lens
							var d2: Vector3 = inv.basis * d
							var n: int = (ix.size() if ix != null and ix.size() > 0 else vs.size())
							for t in range(0, n, 3):
								var a_: Vector3 = vs[ix[t]] if ix != null and ix.size() > 0 else vs[t]
								var b_: Vector3 = vs[ix[t + 1]] if ix != null and ix.size() > 0 else vs[t + 1]
								var c_: Vector3 = vs[ix[t + 2]] if ix != null and ix.size() > 0 else vs[t + 2]
								var hp = Geometry3D.ray_intersects_triangle(o2, d2, a_, b_, c_)
								if hp != null and (hp as Vector3).distance_to(o2) < bd:
									bd = (hp as Vector3).distance_to(o2); sf = " SURFACE %d %s tri %s" % [si, _mat(mm.mesh.surface_get_material(si)), [a_, b_, c_]]
					res = "%.1f m MULTI %s #%d at %s | %s | owner %s%s" % [dist, Game.level.get_path_to(m), i, xf.origin.snapped(Vector3(.1, .1, .1)), _mat(mm.mesh.surface_get_material(0) if mm.mesh.get_surface_count() > 0 else null), _owner_script(m), sf]
		elif m is Label3D:
			var l := m as Label3D
			var fwd := -l.global_transform.basis.z
			var dn := d.dot(fwd)
			if absf(dn) < 0.01: continue
			var t := (l.global_position - lens).dot(fwd) / dn
			if t <= 0.0 or t >= best: continue
			var p := lens + d * t
			if (p - l.global_position).length() < 2.5:
				best = t
				res = "%.1f m LABEL3D '%s' at %s" % [t, l.text.replace("\n", " "), l.global_position.snapped(Vector3(.1, .1, .1))]
	return res

func _spot(s: String) -> void:
	for i in 70:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var parts := s.split(",")
	var pl = Game.player; var cam = Game.cam
	pl.set_physics_process(false); Game.input_locked = true
	pl.global_position = Vector3(float(parts[0]), float(parts[1]), float(parts[2])); pl.velocity = Vector3.ZERO
	cam.yaw = float(parts[3]); cam.pitch = float(parts[4]); cam.look_idle = 9.0
	cam.snap(pl)
	for i in 40:
		cam.update(1.0 / 60.0, pl)
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 10:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var lens: Vector3 = cam.camera.global_position
	print("[cam188-spot] lens ", lens.snapped(Vector3(.1, .1, .1)), " fwd ", (-cam.camera.global_basis.z).snapped(Vector3(.01, .01, .01)))
	var pts: Array = []
	if parts.size() > 6:
		for pr in String(parts[6]).split(";"):
			var uv := pr.split("/")
			pts.append(Vector2(float(uv[0]), float(uv[1])))
	else:
		for gy in 4: for gx in 7: pts.append(Vector2(0.08 + gx * 0.14, 0.12 + gy * 0.25))
	var vs := get_viewport().get_visible_rect().size
	for uv in pts:
		print("[cam188-spot] ", uv, " ", _pick(lens, cam.camera.project_ray_normal(uv * vs), 60.0))
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
	img.save_png(String(parts[5]))
	get_tree().quit()

## `--cam188-water`: every drawn piece in the plaza that looks like water or a blue translucent volume (name, shader or material, box)
func _water() -> void:
	for i in 120:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var r: Rect2 = Game.level.islands.plaza.grow(4.0)
	for m in Game.level.find_children("*", "VisualInstance3D", true, false):
		var path := String(Game.level.get_path_to(m)).to_lower()
		var hit := path.contains("pool") or path.contains("basin") or path.contains("water") or path.contains("pond") or path.contains("fount") or path.contains("trough") or path.contains("puddle")
		var mat: Material = null
		if m is MeshInstance3D: mat = (m as MeshInstance3D).get_active_material(0)
		if m is GeometryInstance3D and (m as GeometryInstance3D).material_override != null: mat = (m as GeometryInstance3D).material_override
		if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null and String((mat as ShaderMaterial).shader.resource_path).to_lower().contains("water"): hit = true
		if not hit: continue
		var p3 := (m as Node3D).global_position
		print("[cam188-water] ", Game.level.get_path_to(m), " ", m.get_class(), " ", p3.snapped(Vector3(.1, .1, .1)), " ", _mat(mat), " owner ", _owner_script(m))
	get_tree().quit()

## `--cam188-ring=x,z,r0,r1,step`: Vesk (physics off) is stood on rings round (x, z), 24 spots a ring, floor found by a ray; at 12 yaws x 3 pitches the rig is
## settled and the lens judged: inside any drawn closed piece (5+ of 6 rays hit it), or its colour under the lens. Prints the worst lines and counts.
func _ring(s: String) -> void:
	for i in 200:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var v := s.split_floats(",")
	var pl = Game.player; var cam = Game.cam; var L = Game.level
	pl.set_physics_process(false); Game.input_locked = true
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var space: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var meshes: Array = []
	for m in L.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or mi.skin != null or mi.layers == 0: continue
		var bx: AABB = mi.global_transform * mi.get_aabb()
		if bx.size.length() > 40.0 or Vector2(bx.get_center().x - v[0], bx.get_center().z - v[1]).length() > v[3] + 12.0: continue
		meshes.append(mi)
	var total := 0; var bad := 0; var flush := 0; var zin := 0
	if not Guard.ready: Guard.setup(L)
	var fm: MeshInstance3D = null
	for m in L.find_children("Mesh_0", "MeshInstance3D", true, false):
		if String(L.get_path_to(m)).contains("fountain"): fm = m
	var r := v[2]
	while r <= v[3] + 0.01:
		for k in 24:
			var a := k * TAU / 24.0
			var x := v[0] + cos(a) * r; var z := v[1] + sin(a) * r
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 6.0, z), Vector3(x, -2.0, z)); q.collision_mask = 1
			var h := space.intersect_ray(q)
			if h.is_empty() or h.normal.y < 0.9: continue
			var pos: Vector3 = h.position + Vector3(0, 0.05, 0)
			for yi in 12:
				for pk in [-0.08, 0.5, 0.9]:
					cam.yaw = yi * TAU / 12.0; cam.pitch = pk; cam.look_idle = 0.0
					cam._boom_len = 4.3; cam._boom_v = 0.0; cam._occl_t = 0.0; cam._clear_t = 0.0; cam._ex_n = -1
					pl.global_position = pos; pl.velocity = Vector3.ZERO; pl.grounded = true
					cam.snap(pl)
					for i in 30: cam.update(1.0 / 60.0, pl)
					cam.camera.global_position = cam.pitch_node.global_transform * Vector3(0, 0, cam.arm.spring_length)
					if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
					if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
					total += 1
					var lens: Vector3 = cam.camera.global_position
					if Guard.ready and Guard.inside(lens):
						zin += 1
						if zin <= 5: print("[cam188-ring] LENS IN FOUNTAIN ZONE lens %s vesk %s yaw %.2f pitch %.2f boom %.3f limit %.3f piv %s pivin %s armlens %s" % [lens.snapped(Vector3(.01, .01, .01)), pos.snapped(Vector3(.1, .1, .1)), cam.yaw, pk, cam.arm.spring_length, Guard.limit(cam.arm, cam.arm.spring_length), cam.arm.global_position.snapped(Vector3(.01, .01, .01)), Guard.inside(cam.arm.global_position), (cam.arm.global_transform * Vector3(0, 0, cam.arm.spring_length)).snapped(Vector3(.01, .01, .01))])
					if fm != null:
						var fin: Transform3D = fm.global_transform.affine_inverse()
						var fh := 0
						var ftm := _tri(fm.mesh)
						for fd in FLUSH_DIRS:
							var hh := ftm.intersect_ray(fin * lens, fin.basis * fd)
							if not hh.is_empty() and ((fm.global_transform * (hh.position as Vector3)).distance_to(lens) < 0.35): fh += 1
						if fh >= 6:
							flush += 1
							if flush <= 25: print("[cam188-ring] FLUSH fountain %d/26 lens %s vesk %s yaw %.2f pitch %.2f boom %.2f" % [fh, lens.snapped(Vector3(.01, .01, .01)), pos.snapped(Vector3(.1, .1, .1)), cam.yaw, pk, cam.arm.spring_length])
					for mi in meshes:
						if not is_instance_valid(mi) or (mi as MeshInstance3D).layers == 0: continue
						var bx: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
						if not bx.grow(0.05).has_point(lens): continue
						var tm := _tri((mi as MeshInstance3D).mesh)
						var inv := (mi as MeshInstance3D).global_transform.affine_inverse()
						var cnt := 0
						for ax in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
							if not tm.intersect_ray(inv * lens, inv.basis * ax).is_empty(): cnt += 1
						if cnt >= 4:
							bad += 1
							if bad <= 25: print("[cam188-ring] INSIDE ", L.get_path_to(mi), " cnt %d lens %s vesk %s yaw %.2f pitch %.2f boom %.2f | %s" % [cnt, lens.snapped(Vector3(.01, .01, .01)), pos.snapped(Vector3(.1, .1, .1)), cam.yaw, pk, cam.arm.spring_length, _mat((mi as MeshInstance3D).get_active_material(0))])
		r += v[4]
	print("[cam188-ring] RESULT placements %d inside %d flush-to-fountain %d, lens in fountain zone %d" % [total, bad, flush, zin])
	get_tree().quit()

## `--cam188-fountain`: the fountain mesh's surfaces seen from straight above at several radii (water level, rim) and the colliders there
func _fountain() -> void:
	for i in 100:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var fm: MeshInstance3D = null
	for m in Game.level.find_children("Mesh_0", "MeshInstance3D", true, false):
		if String(Game.level.get_path_to(m)).contains("fountain"): fm = m
	if fm == null: print("[cam188-fountain] none"); get_tree().quit(); return
	var tm := _tri(fm.mesh)
	var inv := fm.global_transform.affine_inverse()
	print("[cam188-fountain] mesh box ", fm.global_transform * fm.get_aabb(), " surfaces ", fm.mesh.get_surface_count())
	for y in [0.5, 0.8, 1.0, 1.2, 1.4, 1.6, 1.8, 1.95, 2.1, 2.3]:
		var rs := []
		for k in 4:
			var a := k * TAU / 4.0 + 0.3
			var o := Vector3(cos(a) * 6.0, y, 28.0 + sin(a) * 6.0)
			var dd := (Vector3(0, y, 28.0) - o).normalized()
			var h := tm.intersect_ray(inv * (o), inv.basis * dd)
			rs.append(snappedf(6.0 - (fm.global_transform * (h.position as Vector3)).distance_to(o) if false else (Vector2((fm.global_transform * (h.position as Vector3)).x, (fm.global_transform * (h.position as Vector3)).z - 28.0).length() if not h.is_empty() else -1.0), 0.01))
		print("[cam188-fountain] y %.2f first-hit radius from outside %s" % [y, rs])
	var space: PhysicsDirectSpaceState3D = Game.player.get_world_3d().direct_space_state
	for r in [0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.4, 3.7]:
		var o := Vector3(r, 12.0, 28.0)
		var ys := []
		var from := o
		for k in 4:
			var h := tm.intersect_ray(inv * from, inv.basis * Vector3.DOWN)
			if h.is_empty(): break
			var wp: Vector3 = fm.global_transform * (h.position as Vector3)
			ys.append(snappedf(wp.y, 0.01))
			from = wp + Vector3(0, -0.02, 0)
		var q := PhysicsRayQueryParameters3D.create(o, Vector3(r, -2.0, 28.0)); q.collision_mask = 1
		var ph := space.intersect_ray(q)
		print("[cam188-fountain] r %.1f mesh hits (down) %s collider top %s" % [r, ys, snappedf(ph.position.y, 0.01) if not ph.is_empty() else "none"])
	get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _wn > 0: print("[cam188-watch] RESULT frames near the fountain %d, lens in the fountain zone %d" % [_wn, _wz])
