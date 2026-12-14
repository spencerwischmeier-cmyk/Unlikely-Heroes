extends Node
## foliage375 census: `--foliage375-probe[=file]` after `--foliage375-wait=s` (default 40), `--foliage375-no3d` while waiting.
## Run under xvfb + gl_compatibility + `--draw309-pc` (PC materials and real MultiMesh transforms; headless reads identity).
## One row per plant family (material x mesh) in level 1:
##   inst/tris     instances and triangles drawn (all instances)
##   card          the surface is drawn two-sided with a cut-out (alpha scissor / alpha-to-coverage / blend): cards
##   vert          share of card area that stands upright (|face n.y| < 0.35): those go edge-on at eye level
##   flatnrm       share of triangles whose vertex normals are within 12 deg of the face normal (flat-lit cards)
##   upnrm         share of vertex normals pointing straight up (n.y > 0.97)
##   alpha         scissor / a2c / blend / opaque;  wind = shader moves vertices with TIME (w225 = shared wind)
##   s_cv/yaw_r/c_cv  per-instance scale coefficient of variation, yaw resultant length (1 = all turned the same way,
##                 ~0 = random) and instance colour coefficient of variation (0 = all the same tint)
##   float/sunk    instances whose base is > 4 cm above / > 12 cm below the ground under it (down ray, layer 1)
##   vis           visibility range end (0 = none);  shadow
## Flags: SAME (s_cv < 0.05 and c_cv < 0.03 over >= 8 instances), ALIGNED (yaw_r > 0.6 over >= 8), FLAT (card with
## flatnrm > 0.5), EDGE (card with vert > 0.5), FLOAT/SUNK counts.
var args := OS.get_cmdline_user_args()
var out := "user://foliage375.tsv"
var gtime := 0.0
var fams := {}
const WORDS := ["leaf", "leaves", "grass", "tuft", "plant", "weed", "fern", "ivy", "vine", "shrub", "bush", "hedge", "tree", "flower", "bloom", "petal", "moss", "foliage", "palm", "crown", "garland", "frond", "canopy", "planter", "bonsai", "reed", "rosette"]
const SKIP := ["Player", "Vesk", "Dodger", "Enemy", "Bot", "Crowd", "Citizen", "Cutscene", "MovieSet", "Sign", "sign", "Hud", "Pickup", "Collect", "Kiosk"]

func _physics_process(dt: float) -> void: gtime += dt

func _arg(k: String, d := "") -> String:
	for a in args:
		if a == k: return d
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	out = _arg("--foliage375-probe", out)
	if out == "": out = "user://foliage375.tsv"
	if args.has("--foliage375-no3d"): get_viewport().disable_3d = true
	var wait := float(_arg("--foliage375-wait", "40"))
	while gtime < wait: await get_tree().physics_frame
	var n := 0
	for g in Game.level.find_children("*", "GeometryInstance3D", true, false):
		if not (g is MeshInstance3D or g is MultiMeshInstance3D): continue
		if not g.is_visible_in_tree() or _skip(g): continue
		_take(g); n += 1
	_write()
	print("[foliage375] census: %d geometry nodes, %d plant families -> %s" % [n, fams.size(), out])
	if not args.has("--foliage375-stay"): get_tree().quit()

func _skip(n: Node) -> bool:
	var o := n
	while o and o != Game.level:
		if o is CharacterBody3D or o is Label3D: return true
		var nm := String(o.name)
		for w in SKIP:
			if nm.contains(w): return true
		o = o.get_parent()
	return false

static func _words(s: String) -> bool:
	s = s.to_lower()
	for w in WORDS:
		if s.contains(w): return true
	return false

func _is_plant(n: Node, mesh: Mesh, m: Material) -> String:
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		var sh := (m as ShaderMaterial).shader
		var p := sh.resource_path.get_file()
		if p != "" and _words(p): return p
		if p == "" and (sh.code.contains("leaf") or sh.code.contains("blade") or sh.code.contains("foliage")): return "code-leaf"
		if p == "lawn_hd.gdshader": return p
	var o := n
	var path := ""
	while o and o != Game.level:
		path = String(o.name) + "/" + path
		o = o.get_parent()
	if _words(path): return "name:" + path.get_slice("/", maxi(0, path.count("/") - 2))
	if mesh and mesh.resource_path != "" and _words(mesh.resource_path): return "mesh:" + mesh.resource_path.get_file()
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		var c := b.albedo_color
		var cut := b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or b.cull_mode == BaseMaterial3D.CULL_DISABLED
		if cut and c.g > c.r * 1.15 and c.g > c.b * 1.15: return "green-cutout"
		if _words(b.resource_name) or (b.albedo_texture and _words(b.albedo_texture.resource_path)): return "mat:" + b.resource_name
	return ""

var gcache := {}
func _geom(mesh: Mesh, s: int) -> Dictionary:
	var key := [mesh, s]
	if gcache.has(key): return gcache[key]
	var r := {"tris": 0, "area": 0.0, "vert": 0.0, "flat": 0, "up": 0, "nv": 0, "miny": 0.0}
	var arr := mesh.surface_get_arrays(s)
	if arr.size() and arr[Mesh.ARRAY_VERTEX] != null:
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var tris := idx.size() / 3 if idx.size() else v.size() / 3
		r.tris = tris
		r.miny = mesh.get_aabb().position.y
		for t in tris:
			var ii := [idx[t * 3], idx[t * 3 + 1], idx[t * 3 + 2]] if idx.size() else [t * 3, t * 3 + 1, t * 3 + 2]
			var cr := (v[ii[1]] - v[ii[0]]).cross(v[ii[2]] - v[ii[0]])
			var ar := cr.length() * 0.5
			if ar <= 0.0: continue
			var fn := cr.normalized()
			r.area += ar
			if absf(fn.y) < 0.35: r.vert += ar
			if nr.size() == v.size():
				var flat := true
				for k in ii:
					if absf(nr[k].normalized().dot(fn)) < 0.978: flat = false
					if nr[k].normalized().y > 0.97: r.up += 1
					r.nv += 1
				if flat: r.flat += 1
	gcache[key] = r
	return r

func _alpha(m: Material) -> Array:     # [card?, mode, wind]
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		var mode: String = ["opaque", "blend", "scissor", "hash", "prepass"][b.transparency]
		if b.alpha_antialiasing_mode != BaseMaterial3D.ALPHA_ANTIALIASING_OFF: mode += "+a2c"
		return [b.cull_mode == BaseMaterial3D.CULL_DISABLED and b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED, mode, ""]
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		var c := (m as ShaderMaterial).shader.code
		var mode := "opaque"
		if c.contains("ALPHA_SCISSOR_THRESHOLD"): mode = "scissor"
		elif c.contains("ALPHA ="): mode = "blend"
		if c.contains("alpha_to_coverage"): mode += "+a2c"
		var wind := ""
		if c.contains("w225"): wind = "w225"
		elif c.contains("TIME") and c.contains("VERTEX"): wind = "own"
		return [c.contains("cull_disabled") and mode != "opaque", mode, wind]
	return [false, "?", ""]

func _take(n: GeometryInstance3D) -> void:
	var mesh: Mesh; var xfs: Array = []; var cols: Array = []
	if n is MeshInstance3D:
		mesh = (n as MeshInstance3D).mesh; xfs = [n.global_transform]
	else:
		var mm := (n as MultiMeshInstance3D).multimesh
		if mm == null or mm.mesh == null: return
		mesh = mm.mesh
		var cnt := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		for i in cnt:
			xfs.append(n.global_transform * mm.get_instance_transform(i))
			if mm.use_colors: cols.append(mm.get_instance_color(i))
	if mesh == null or xfs.is_empty(): return
	var space := (n as Node3D).get_world_3d().direct_space_state
	for s in mesh.get_surface_count():
		var m: Material = n.material_override
		if m == null and n is MeshInstance3D: m = (n as MeshInstance3D).get_active_material(s)
		if m == null: m = mesh.surface_get_material(s)
		if m == null: continue
		var why := _is_plant(n, mesh, m)
		if why == "": continue
		var g := _geom(mesh, s)
		var al := _alpha(m)
		var key := "%s|%s" % [why, mesh.resource_path.get_file() if mesh.resource_path != "" else mesh.get_class() + str(g.tris)]
		var f: Dictionary = fams.get(key, {})
		if f.is_empty():
			f = {"why": why, "mesh": key.get_slice("|", 1), "inst": 0, "tris": 0, "g": g, "al": al, "sc": [], "yaw": Vector2.ZERO, "ny": 0, "col": [],
				"float": 0, "sunk": 0, "probed": 0, "vis": n.visibility_range_end, "shadow": n.cast_shadow, "pos": xfs[0].origin, "path": str(n.get_path()).right(70)}
			fams[key] = f
		f.inst += xfs.size(); f.tris += g.tris * xfs.size()
		var step := maxi(1, xfs.size() / 60)      # ground rays: up to ~60 per node
		for i in xfs.size():
			var xf: Transform3D = xfs[i]
			var sv := xf.basis.get_scale()
			f.sc.append((sv.x + sv.y + sv.z) / 3.0)
			var fwd := xf.basis.x; var yv := Vector2(fwd.x, fwd.z)
			if yv.length() > 0.01: f.yaw += yv.normalized(); f.ny += 1
			if i < cols.size(): f.col.append(cols[i])
			if i % step == 0 and f.probed < 400:
				var base: Vector3 = xf * Vector3(0, g.miny, 0)
				var q := PhysicsRayQueryParameters3D.create(base + Vector3(0, 0.35, 0), base - Vector3(0, 1.0, 0), 1)
				var hit := space.intersect_ray(q)
				f.probed += 1
				if not hit.is_empty():
					var gap: float = base.y - hit.position.y
					if gap > 0.04: f.float += 1
				else:
					f.float += 1        # nothing within 1 m below (hanging plants count here: see path)
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(base + Vector3(0, 0.6, 0), base + Vector3(0, 0.12, 0), 1)).is_empty(): f.sunk += 1

static func _cv(a: Array) -> float:
	if a.size() < 2: return 0.0
	var m := 0.0
	for x in a: m += x
	m /= a.size()
	var v := 0.0
	for x in a: v += (x - m) * (x - m)
	return sqrt(v / a.size()) / maxf(absf(m), 1e-6)

func _write() -> void:
	var fo := FileAccess.open(out, FileAccess.WRITE)
	fo.store_line("family\tmesh\tinst\ttris\tcard\tvert\tflatnrm\tupnrm\talpha\twind\ts_cv\tyaw_r\tc_cv\tfloat\tsunk\tprobed\tvis\tshadow\tflags\tpos\tpath")
	var keys := fams.keys()
	keys.sort_custom(func(a, b): return fams[a].tris > fams[b].tris)
	for k in keys:
		var f: Dictionary = fams[k]
		var g: Dictionary = f.g
		var vert: float = g.vert / maxf(g.area, 1e-6)
		var flat: float = float(g.flat) / maxf(g.tris, 1)
		var up: float = float(g.up) / maxf(g.nv, 1)
		var lum := []
		for c in f.col: lum.append((c as Color).get_luminance())
		var scv := _cv(f.sc); var ccv := _cv(lum)
		var yr: float = f.yaw.length() / maxf(f.ny, 1)
		var flags := []
		if f.inst >= 8 and scv < 0.05 and (f.col.is_empty() or ccv < 0.03): flags.append("SAME")
		if f.inst >= 8 and yr > 0.6: flags.append("ALIGNED")
		if f.al[0] and flat > 0.5: flags.append("FLAT")
		if f.al[0] and vert > 0.5: flags.append("EDGE")
		if f.float > 0: flags.append("FLOAT%d" % f.float)
		if f.sunk > 0: flags.append("SUNK%d" % f.sunk)
		fo.store_line("\t".join([f.why, f.mesh, f.inst, f.tris, "y" if f.al[0] else "n", "%.2f" % vert, "%.2f" % flat, "%.2f" % up, f.al[1], f.al[2],
			"%.3f" % scv, "%.2f" % yr, "%.3f" % ccv if f.col.size() else "-", f.float, f.sunk, f.probed, "%.0f" % f.vis, f.shadow, ",".join(flags),
			"%.1f,%.1f,%.1f" % [f.pos.x, f.pos.y, f.pos.z], f.path]))
	fo.close()
