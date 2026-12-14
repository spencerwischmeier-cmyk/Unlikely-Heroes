extends Node
## refl378 census: `--refl378-probe[=file]` after `--refl378-wait=s` (default 40), `--refl378-no3d` while waiting.
## Run under xvfb + gl_compatibility + `--draw309-pc` (PC materials, real MultiMesh transforms), about 9 min.
## Writes <file> (one row per metal/glass material) and <file>.cells.tsv (6 m cells of covered shiny metal/glass:
## candidate probe spots), plus the ReflectionProbes the level has. Per sampled instance (up to 40 per node):
##   open   share of 16 rays into the upper hemisphere (15-90 deg up, 40 m, layer 1) that reach the sky
##   roof   something straight above within 12 m
## A surface is COVERED when open < 0.35. Shiny = metallic >= 0.5 and roughness <= 0.6, or glass.
var args := OS.get_cmdline_user_args()
var out := "user://refl378.tsv"
var gtime := 0.0
var rows := {}
var cells := {}
const SKIP := ["Player", "Vesk", "Dodger", "Enemy", "Bot", "Crowd", "Citizen", "Cutscene", "MovieSet", "Sign", "sign", "Hud", "Pickup", "Collect"]
const CELL := 6.0
var dirs: Array[Vector3] = []

func _physics_process(dt: float) -> void: gtime += dt

func _arg(k: String, d := "") -> String:
	for a in args:
		if a == k: return d
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	out = _arg("--refl378-probe", out)
	if out == "": out = "user://refl378.tsv"
	if args.has("--refl378-no3d"): get_viewport().disable_3d = true
	for el in [15.0, 35.0, 60.0]:
		for k in 5: dirs.append(Vector3.FORWARD.rotated(Vector3.RIGHT, deg_to_rad(el)).rotated(Vector3.UP, TAU * (k + el / 90.0) / 5.0))
	dirs.append(Vector3.UP)
	var wait := float(_arg("--refl378-wait", "40"))
	while gtime < wait: await get_tree().physics_frame
	if args.has("--refl378-cover"):
		_cover()
		if not args.has("--refl378-stay"): get_tree().quit()
		return
	var probes := []
	for p in Game.level.find_children("*", "ReflectionProbe", true, false): probes.append(p)
	var n := 0
	for g in Game.level.find_children("*", "GeometryInstance3D", true, false):
		if not (g is MeshInstance3D or g is MultiMeshInstance3D): continue
		if not g.is_visible_in_tree() or _skip(g): continue
		_take(g); n += 1
	_write(probes)
	print("[refl378] census: %d nodes, %d metal/glass materials, %d probes -> %s" % [n, rows.size(), probes.size(), out])
	if not args.has("--refl378-stay"): get_tree().quit()

func _skip(n: Node) -> bool:
	var o := n
	while o and o != Game.level:
		if o is CharacterBody3D or o is Label3D: return true
		for w in SKIP:
			if String(o.name).contains(w): return true
		o = o.get_parent()
	return false

## [kind, metallic, roughness] or [] when neither metal nor glass
func _kind(m: Material) -> Array:
	var met := 0.0; var rough := 0.5; var glass := false; var nm := m.resource_name.to_lower()
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		met = b.metallic; rough = b.roughness
		glass = b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and (rough < 0.2 or nm.contains("glass") or nm.contains("window"))
	elif m is ShaderMaterial and (m as ShaderMaterial).shader:
		var sm := m as ShaderMaterial
		for k in ["metallic", "metallic_v", "metal", "metalness"]:
			var v = sm.get_shader_parameter(k)
			if v is float: met = v; break
		for k in ["roughness", "rough", "roughness_v"]:
			var v = sm.get_shader_parameter(k)
			if v is float: rough = v; break
		var p := sm.shader.resource_path.get_file()
		glass = p.contains("glass") or p.contains("window") or nm.contains("glass")
		if met == 0.0 and (p.contains("steel") or p.contains("scrap") or p.contains("kitbash")): met = -1.0     # metal in the shader code
	if glass: return ["glass", met, rough]
	if met >= 0.5 or met < 0.0: return ["metal", met, rough]
	return []

var gcache := {}
func _area(mesh: Mesh, s: int) -> float:
	var key := [mesh, s]
	if gcache.has(key): return gcache[key]
	var a := 0.0
	var arr := mesh.surface_get_arrays(s)
	if arr.size() and arr[Mesh.ARRAY_VERTEX] != null:
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var tris := idx.size() / 3 if idx.size() else v.size() / 3
		for t in tris:
			var ii := [idx[t * 3], idx[t * 3 + 1], idx[t * 3 + 2]] if idx.size() else [t * 3, t * 3 + 1, t * 3 + 2]
			a += (v[ii[1]] - v[ii[0]]).cross(v[ii[2]] - v[ii[0]]).length() * 0.5
	gcache[key] = a
	return a

func _openness(space: PhysicsDirectSpaceState3D, p: Vector3) -> Array:
	var open := 0
	for d in dirs:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + d * 40.0, 1)).is_empty(): open += 1
	var roof := not space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.UP * 12.0, 1)).is_empty()
	return [float(open) / dirs.size(), roof]

func _take(n: GeometryInstance3D) -> void:
	var mesh: Mesh; var xfs: Array = []
	if n is MeshInstance3D:
		mesh = (n as MeshInstance3D).mesh; xfs = [n.global_transform]
	else:
		var mm := (n as MultiMeshInstance3D).multimesh
		if mm == null or mm.mesh == null: return
		mesh = mm.mesh
		var cnt := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		for i in cnt: xfs.append(n.global_transform * mm.get_instance_transform(i))
	if mesh == null or xfs.is_empty(): return
	var space := (n as Node3D).get_world_3d().direct_space_state
	for s in mesh.get_surface_count():
		var m: Material = n.material_override
		if m == null and n is MeshInstance3D: m = (n as MeshInstance3D).get_active_material(s)
		if m == null: m = mesh.surface_get_material(s)
		if m == null: continue
		var k := _kind(m)
		if k.is_empty(): continue
		var key := m
		var r: Dictionary = rows.get(key, {})
		if r.is_empty():
			r = {"kind": k[0], "met": k[1], "rough": k[2], "name": (m as ShaderMaterial).shader.resource_path.get_file() if m is ShaderMaterial else m.resource_name,
				"area": 0.0, "cov": 0.0, "roofed": 0.0, "inst": 0, "sampled": 0, "worst": 0.0, "wpos": Vector3.ZERO, "path": str(n.get_path()).right(70)}
			rows[key] = r
		var a1 := _area(mesh, s)
		var step := maxi(1, xfs.size() / 40)
		var shiny: bool = k[0] == "glass" or (k[2] <= 0.6)
		for i in xfs.size():
			var xf: Transform3D = xfs[i]
			var a := a1 * absf(xf.basis.determinant()) ** (2.0 / 3.0)
			r.area += a; r.inst += 1
			if i % step != 0: continue
			var p: Vector3 = xf * mesh.get_aabb().get_center()
			p.y = (xf * mesh.get_aabb().end).y + 0.05 if mesh.get_aabb().size.y < 0.3 else p.y
			var o := _openness(space, p + Vector3(0, 0.05, 0))
			r.sampled += 1
			var w := a * step
			if o[0] < 0.35:
				r.cov += w
				if shiny:
					var ck := Vector3i(floori(p.x / CELL), floori(p.y / 3.0), floori(p.z / CELL))
					var c: Dictionary = cells.get(ck, {"area": 0.0, "n": 0, "sum": Vector3.ZERO, "open": 0.0, "mats": {}})
					c.area += w; c.n += 1; c.sum += p; c.open += o[0]; c.mats[r.name] = true
					cells[ck] = c
				if w > r.worst: r.worst = w; r.wpos = p
			if o[1]: r.roofed += w

func _write(probes: Array) -> void:
	var fo := FileAccess.open(out, FileAccess.WRITE)
	fo.store_line("kind\tname\tmetallic\trough\tinst\tarea_m2\tcovered_m2\tcovered%\troofed%\tworst_pos\tpath")
	var keys := rows.keys()
	keys.sort_custom(func(a, b): return rows[a].cov > rows[b].cov)
	for k in keys:
		var r: Dictionary = rows[k]
		fo.store_line("%s\t%s\t%.2f\t%.2f\t%d\t%.1f\t%.1f\t%.0f\t%.0f\t%.1f,%.1f,%.1f\t%s" % [r.kind, r.name, r.met, r.rough, r.inst, r.area, r.cov,
			100.0 * r.cov / maxf(r.area, 1e-6), 100.0 * r.roofed / maxf(r.area, 1e-6), r.wpos.x, r.wpos.y, r.wpos.z, r.path])
	for p in probes:
		fo.store_line("probe\t%s\t-\t-\t1\t-\t-\t-\t-\t%s\tsize %s box %s interior %s" % [p.name, p.global_position, p.size, p.box_projection, p.interior])
	fo.close()
	var fc := FileAccess.open(out + ".cells.tsv", FileAccess.WRITE)
	fc.store_line("cell\tcentre\tshiny_covered_m2\tsamples\tmean_open\tmaterials")
	var ck := cells.keys()
	ck.sort_custom(func(a, b): return cells[a].area > cells[b].area)
	for k in ck:
		var c: Dictionary = cells[k]
		var ctr: Vector3 = c.sum / c.n
		fc.store_line("%s\t%.1f,%.1f,%.1f\t%.1f\t%d\t%.2f\t%s" % [k, ctr.x, ctr.y, ctr.z, c.area, c.n, c.open / c.n, ",".join(c.mats.keys())])
	fc.close()


## `--refl378-cover`: find covered floor (a roof within 8 m above, open < 0.35) on a 3 m grid over the whole level,
## join touching cells on the same floor into patches and print each patch >= 27 m2 as a probe box line
## ([centre, size]) for refl378.gd's BOXES. Down rays go through every floor in a column (sheds under decks too).
const G := 3.0
func _cover() -> void:
	var space := get_viewport().world_3d.direct_space_state
	var ab := AABB(Vector3(-200, -20, -220), Vector3(400, 120, 440))
	var cov := {}          # Vector3i(ix, iz, floor bucket) -> [floor y, roof y]
	var t0 := Time.get_ticks_msec()
	var ix := 0
	var x := ab.position.x
	while x < ab.end.x:
		var z := ab.position.z
		while z < ab.end.z:
			var top := ab.end.y
			var prev_hit := INF
			for k in 6:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, ab.position.y, z), 1))
				if hit.is_empty(): break
				var hp: Vector3 = hit.position
				if (hit.normal as Vector3).y > 0.7 and prev_hit - hp.y < 8.0 and prev_hit - hp.y > 2.0:
					var o := _openness(space, hp + Vector3(0, 1.2, 0))
					if o[0] < 0.35:
						cov[Vector3i(roundi(x / G), roundi(z / G), roundi(hp.y / 1.5))] = [hp.y, prev_hit]
				prev_hit = hp.y
				top = hp.y - 0.15
			z += G
		x += G
	# patches: 4-neighbours on the same floor bucket (or one apart)
	var seen := {}
	var lines := []
	for k in cov:
		if seen.has(k): continue
		var stack := [k]; seen[k] = true
		var cells := []
		while not stack.is_empty():
			var c: Vector3i = stack.pop_back(); cells.append(c)
			for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0)]:
				for dy in [-1, 0, 1]:
					var nk: Vector3i = c + d + Vector3i(0, 0, dy)
					if cov.has(nk) and not seen.has(nk): seen[nk] = true; stack.append(nk)
		if cells.size() * G * G < 27.0: continue
		var lo := Vector3(INF, INF, INF); var hi := -lo
		for c in cells:
			var fy: float = cov[c][0]; var ry: float = cov[c][1]
			lo = lo.min(Vector3(c.x * G - G * 0.5, fy - 0.2, c.y * G - G * 0.5))
			hi = hi.max(Vector3(c.x * G + G * 0.5, ry + 0.3, c.y * G + G * 0.5))
		lines.append([cells.size() * G * G, (lo + hi) * 0.5, hi - lo])
	lines.sort_custom(func(a, b): return a[0] > b[0])
	var fo := FileAccess.open(out + ".cover.txt", FileAccess.WRITE)
	for l in lines:
		fo.store_line("\t[Vector3(%.1f, %.1f, %.1f), Vector3(%.1f, %.1f, %.1f)],   # %.0f m2" % [l[1].x, l[1].y, l[1].z, l[2].x, l[2].y, l[2].z, l[0]])
	fo.close()
	print("[refl378] cover: %d covered cells, %d patches >= 27 m2, %d ms -> %s.cover.txt" % [cov.size(), lines.size(), Time.get_ticks_msec() - t0, out])
