extends Node
## g747 (dev): `--g747-probe`: which see-through things are drawn in the wrong order against the big smoke columns (g650's plumes) and the
## fires' smoke. The engine sorts a see-through piece by the distance to one point (its box's middle), a whole MultiMesh too, so a far group whose
## middle lies near is drawn OVER nearer smoke, and a near one whose middle lies far is covered by smoke behind it.
## Needs a real renderer (MultiMesh contents), nothing drawn: xvfb-run -a godot --path . -s <no3d.gd> --rendering-driver opengl3
##   --rendering-method gl_compatibility -- --no-title --no-bots --no-cutscenes --quality=pc --draw309-pc --g747-probe
const COLS := [[-44.5,0,141.5,1.3,30,.148],[43,0,140.5,1.1,24,.133],[-47.5,0,106.5,1.0,22,.309],[-69,6.4,21,.8,24,.266],[-54,-2,-66,.8,30,.332]]      # as built (chaos.gd column()): foot, size, height, lean
const EYES := [Vector3(0, 2.4, 20), Vector3(-14, 2.4, 38), Vector3(14, 2.4, 38), Vector3(-16, 2.4, 14), Vector3(16, 2.4, 14), Vector3(0, 2.4, 48), Vector3(0, 6, 30)]
var rows := {}

func _ready() -> void: _run.call_deferred()

static func glassy(m: Material) -> bool:
	if m is BaseMaterial3D: return m.blend_mode != 0 or m.transparency == 1 or m.transparency == 4
	if m is ShaderMaterial and m.shader:
		var s: String = m.shader.code
		return "blend_add" in s or "blend_mul" in s or "depth_test_disabled" in s or ("ALPHA" in s and not "ALPHA_SCISSOR" in s and not "ALPHA_HASH" in s)
	return false

func _run() -> void:
	var t := 0.0
	while t < 45.0: await get_tree().process_frame; t += get_process_delta_time()
	var L: Node3D = Game.level
	var smokes: Array = []      # name, foot, top, radius, sort point
	for c in COLS:
		var w := maxf(5.0, c[4] * 0.36) * maxf(0.8, c[3]); var p := Vector3(c[0], c[1], c[2])
		smokes.append(["column %d,%d" % [c[0], c[2]], p, p + Vector3(0, c[4] * 0.7, 0), w * 0.3, p + Vector3(0, c[4] * 0.5 - 0.5, 0), 0.0])
	var things: Array = []
	for g in L.find_children("*", "GeometryInstance3D", true, false):
		var m: Material = g.material_override; var pts: Array = []; var bb := AABB(); var mm: MultiMesh = null
		if g is MeshInstance3D and g.mesh:
			if m == null and g.mesh.get_surface_count() > 0: m = g.get_active_material(0)
			bb = g.global_transform * g.mesh.get_aabb(); pts.append([bb.get_center(), bb.size.length() * 0.5])
		elif g is MultiMeshInstance3D and g.multimesh and g.multimesh.mesh:
			mm = g.multimesh
			if m == null: m = mm.mesh.surface_get_material(0)
			if m and glassy(m):
				var one := mm.mesh.get_aabb()
				for i in (mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count):
					var b: AABB = g.global_transform * mm.get_instance_transform(i) * one
					pts.append([b.get_center(), b.size.length() * 0.5]); bb = b if i == 0 else bb.merge(b)
				if mm.custom_aabb.size != Vector3.ZERO: bb = g.global_transform * mm.custom_aabb
		elif g is GPUParticles3D and g.draw_pass_1:
			if m == null: m = g.draw_pass_1.surface_get_material(0)
			bb = g.global_transform * g.visibility_aabb; pts.append([g.global_position + Vector3.UP, 1.0])
			if m is ShaderMaterial and "smoke_particle" in m.shader.resource_path + m.shader.code.left(400) and g.global_position.distance_to(Vector3(0, 0, 30)) < 45.0:
				smokes.append(["smoke %d,%d" % [g.global_position.x, g.global_position.z], g.global_position, g.global_position + Vector3(0, 7, 0), 1.6, bb.get_center() if g.sorting_use_aabb_center else g.global_position, g.sorting_offset])
		if m == null or pts.is_empty() or not glassy(m): continue
		if g.custom_aabb.size != Vector3.ZERO: bb = g.global_transform * g.custom_aabb
		if not g.is_visible_in_tree() and not String(g.name).begins_with("Atmos510"): continue
		things.append([g, pts, bb.get_center() if g.sorting_use_aabb_center else g.global_position, m.render_priority, g.sorting_offset])
	for th in things: if th[1].size() > 100 or String(th[0].name).begins_with("Atmos510"): print("[g747] group ", L.get_path_to(th[0]), " middle ", (th[2] as Vector3).snapped(Vector3.ONE))
	for th in things: if th[3] > 0: print("[g747] over all: ", L.get_path_to(th[0]), " priority ", th[3], " at ", (th[2] as Vector3).snapped(Vector3.ONE))
	print("[g747] %d smokes, %d see-through things" % [smokes.size(), things.size()])
	for e: Vector3 in EYES:
		for s in smokes:
			var to: Vector3 = (s[1] + s[2]) * 0.5 - e; var ds := Vector2(to.x, to.z).length()
			if ds < 3.0 or (e.distance_to(s[4]) > 125.0): continue
			var fw := Vector3(to.x, 0, to.z).normalized(); var side := fw.cross(Vector3.UP)
			var key_s: float = e.distance_to(s[4]) - float(s[5])
			for th in things:
				var g: Node3D = th[0]
				var key: float = e.distance_to(th[2]) - float(th[4])
				if th[3] != 0: key = -INF if th[3] > 0 else INF      # (g1031: the priority goes before the distance)
				var over := 0; var under := 0; var big := 0.0
				for p in th[1]:
					var v: Vector3 = p[0] - e; var d := fw.dot(v)
					if d < 0.5 or absf(d - ds) < maxf(2.0, s[3] + p[1]): continue
					if g is GeometryInstance3D and g.visibility_range_end > 0.0 and d > g.visibility_range_end: continue
					if absf(side.dot(v) / d) > (s[3] / ds + p[1] / d): continue
					var y: float = v.y / d; var r: float = p[1] / d
					if y - r > (s[2].y - e.y) / ds or y + r < (s[1].y - e.y) / ds: continue
					if d > ds and key < key_s: over += 1; big = maxf(big, r)
					elif d < ds and key > key_s: under += 1; big = maxf(big, r)
				if over + under == 0: continue
				var par: Node = g; var who := ""
				while par and who == "": who = String(par.get_script().resource_path).get_file() if par.get_script() else ""; par = par.get_parent()
				var k := "%s  %s [%s] prio %d" % [s[0], L.get_path_to(g), who, th[3]]
				var o: Array = rows.get(k, [0, 0, 0.0, 0]); rows[k] = [o[0] + over, o[1] + under, maxf(o[2], big), o[3] + 1]
	var ks := rows.keys(); ks.sort_custom(func(a, b): return rows[a][2] * rows[a][3] > rows[b][2] * rows[b][3])
	for k in ks.slice(0, 70): print("[g747] drawn over nearer smoke %4d, covered by farther smoke %4d, up to %4.1f deg, from %d eyes  %s" % [rows[k][0], rows[k][1], rad_to_deg(atan(rows[k][2])) * 2.0, rows[k][3], k])
	_others(things)
	print("[g747] %d rows, done" % ks.size()); get_tree().quit()

## what else is see-through and changes places with a moved group: right or wrong now, seen from each eye in 8 directions
func _others(things: Array) -> void:
	var out := {}
	for a in things:
		if not a[0].has_meta(&"g747"): continue
		print("[g747] moved back: ", Game.level.get_path_to(a[0]), " offset ", a[4], " pieces ", a[1].size())
		for b in things:
			if b[0].has_meta(&"g747") or b[3] != a[3] or b[1].size() > 400: continue
			for e: Vector3 in EYES:
				for q in 8:
					var fw := Vector3(sin(q * TAU / 8), 0, cos(q * TAU / 8)); var side := fw.cross(Vector3.UP)
					var kb: float = e.distance_to(b[2]) - float(b[4]); var ka: float = e.distance_to(a[2]) - float(a[4]) - 300.0
					if not (ka < kb and ka - float(a[4]) > kb): continue      # (was drawn after b, is drawn before it now)
					for p in b[1]:
						var vb: Vector3 = p[0] - e; var db := fw.dot(vb)
						if db < 1.0 or absf(side.dot(vb)) > db: continue
						for r in a[1]:
							var va: Vector3 = r[0] - e; var da := fw.dot(va)
							if da < 1.0 or absf(da - db) < 5.0 or absf(side.dot(va) / da - side.dot(vb) / db) > r[1] / da + p[1] / db or absf(va.y / da - vb.y / db) > r[1] / da + p[1] / db: continue
							var k := String(Game.level.get_path_to(b[0])); var o: Array = out.get(k, [0, 0]); o[0 if da > db else 1] += 1; out[k] = o
	var ks := out.keys(); ks.sort_custom(func(x, y): return out[x][1] > out[y][1])
	for k in ks.slice(0, 25): print("[g747] against %s: %d now right, %d now wrong" % [k, out[k][0], out[k][1]])
