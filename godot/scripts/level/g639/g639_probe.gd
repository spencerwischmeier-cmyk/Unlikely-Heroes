extends Node
## g639 probe (`--g639-probe=<dir>`, a real renderer: headless reads MultiMeshes as identity; `--g639-dark` draws no 3D). Every piece,
## MultiMesh instances one by one, against the shadow that is drawn for it. One row a finding in <dir>/shadows.tsv:
##   none    opaque, lit, big enough to see (as shadow498_probe.gd) and throws no shadow, no shadows-only twin either
##   flat    a level slab under 3.5 cm lying on a floor that casts: slivers and acne along its own edges
##   shape   a shadows-only twin whose box is not the box of the piece it stands for: the shadow of an older shape
##   orphan  a shadows-only piece with nothing visible at its place: a shadow of nothing
##   sheet   a one-sided sheet (its open side culled) that casts: the sun comes through it from behind
const ON := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const ONLY := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
var t := 0.0
var done := false
var dir := ""
var rows: Array = ["what\tsx\tsy\tsz\tx\ty\tz\tgap\tcp\tmesh\tnote\tpath"]
var _open := {}

static func arg(_k := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g639-probe="): return a.get_slice("=", 1)
	return ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	dir = arg(); DirAccess.make_dir_recursive_absolute(dir)
	if OS.get_cmdline_user_args().has("--g639-dark"): get_viewport().disable_3d = true

func _process(dt: float) -> void:
	if done: return
	t += dt
	var b = Game.main.get_node_or_null("ZzzBatcher") if Game.main else null
	if t < 30.0 or (b != null and "done" in b and not b.done and t < 240.0): return
	done = true
	_run()
	get_tree().quit()

static func mesh_of(g: GeometryInstance3D) -> Mesh:
	if g is MeshInstance3D: return (g as MeshInstance3D).mesh
	return (g as MultiMeshInstance3D).multimesh.mesh if (g as MultiMeshInstance3D).multimesh else null

static func places(g: GeometryInstance3D) -> Array:
	if g is MeshInstance3D: return [g.global_transform]
	var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh
	if mm == null or mm.transform_format != MultiMesh.TRANSFORM_3D: return []
	var a: Array = []
	for i in (mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count): a.append(g.global_transform * mm.get_instance_transform(i))
	return a

## [opaque and lit, some surface is drawn from one side only]
func _look(g: GeometryInstance3D, mesh: Mesh) -> Array:
	var ok := true; var one := false
	for i in mesh.get_surface_count():
		var m: Material = g.material_override
		if m == null and g is MeshInstance3D: m = (g as MeshInstance3D).get_surface_override_material(i)
		if m == null: m = mesh.surface_get_material(i)
		if m is BaseMaterial3D:
			ok = ok and m.transparency in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR] and m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED
			one = one or m.cull_mode == BaseMaterial3D.CULL_BACK
		elif m is ShaderMaterial and m.shader:
			var c: String = m.shader.code
			if c.contains("unshaded") or (c.contains("ALPHA") and not c.contains("ALPHA_SCISSOR")): ok = false
			one = one or not (c.contains("cull_disabled") or c.contains("cull_front"))
	return [ok, one]

## the share of a mesh's edges that belong to one triangle only (a closed solid has none), 0..1; big meshes are taken as closed
func _loose(mesh: Mesh) -> float:
	var id := mesh.get_instance_id()
	if _open.has(id): return _open[id]
	var f := mesh.get_faces(); var e := {}
	if f.size() > 9000: _open[id] = 0.0; return 0.0
	for i in range(0, f.size(), 3):
		for k in 3:
			var a := f[i + k].snapped(Vector3.ONE * 0.001); var b := f[i + (k + 1) % 3].snapped(Vector3.ONE * 0.001)
			if a.is_equal_approx(b): continue
			var key := [a, b] if a < b else [b, a]
			e[key] = int(e.get(key, 0)) + 1
	var n := 0
	for k in e: if int(e[k]) == 1: n += 1
	_open[id] = float(n) / maxi(1, e.size()); return _open[id]

func _row(what: String, g: Node, b: AABB, gap: float, mesh: Mesh, note: String) -> void:
	var c := b.get_center(); var cp := INF
	for k in Game.level.checkpoints: cp = minf(cp, (k.pos as Vector3).distance_to(c))
	rows.append("%s\t%.2f\t%.3f\t%.2f\t%.1f\t%.2f\t%.1f\t%.2f\t%.0f\t%s\t%s\t%s" % [what, b.size.x, b.size.y, b.size.z, c.x, c.y, c.z, gap, cp, mesh.resource_name if mesh.resource_name != "" else mesh.get_class(), note, String(Game.level.get_path_to(g))])

func _run() -> void:
	var space: PhysicsDirectSpaceState3D = Game.level.get_world_3d().direct_space_state
	var rq := PhysicsRayQueryParameters3D.new(); rq.collision_mask = 1
	var st: Array = [Game.level]; var all: Array = []
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is CharacterBody3D or String(n.name) in ["SkyWorld", "Panic"]: continue
		for c in n.get_children(): st.append(c)
		if (n is MeshInstance3D or n is MultiMeshInstance3D) and mesh_of(n) != null and (n as Node3D).is_visible_in_tree(): all.append(n)
	var twin := {}; var seen := {}         # rounded place -> boxes of the shadows-only / the visible pieces there
	all = all.filter(func(g): return not String(g.get_path()).contains("/Draw498/"))      # (whole districts' shadows in one mesh)
	for g in all:
		var ab := mesh_of(g).get_aabb()
		var to: Dictionary = twin if g.cast_shadow == ONLY else seen
		for x: Transform3D in places(g):
			var k := (x.origin as Vector3).snapped(Vector3.ONE * 0.1)
			if not to.has(k): to[k] = []
			to[k].append(x * ab)
	for g: GeometryInstance3D in all:
		var mesh := mesh_of(g); var ab := mesh.get_aabb()
		if g.cast_shadow == ONLY:
			for x: Transform3D in places(g):
				var o := x.origin; var near: Array = []
				for dx in [-0.1, 0.0, 0.1]:
					for dz in [-0.1, 0.0, 0.1]: near.append_array(seen.get((o + Vector3(dx, 0, dz)).snapped(Vector3.ONE * 0.1), []))
				var w: AABB = x * ab
				if near.is_empty(): _row("orphan", g, w, -1, mesh, ""); continue
				var u: AABB = near[0]; var best := INF
				for q: AABB in near:
					u = u.merge(q); best = minf(best, (q.position - w.position).length() + (q.end - w.end).length())
				var out := maxf((u.position - w.position)[(u.position - w.position).max_axis_index()], (w.end - u.end)[(w.end - u.end).max_axis_index()])
				if best > 0.12 and out > 0.08: _row("shape", g, w, -1, mesh, "%.2f m outside the piece" % out)
			continue
		var l := _look(g, mesh)
		if not l[0]: continue
		var loose := -1.0
		var cast := g.has_meta(&"draw498")      # its shadow is drawn with its neighbours' (draw498), or by a twin of its own
		for k in g.get_children(): cast = cast or String(k.name).begins_with("P222Shadow") or k.has_meta(&"draw498") or k.has_meta(&"draw506")
		for x: Transform3D in places(g):
			var b := x.basis
			var len := [ab.size.x * b.x.length(), ab.size.y * b.y.length(), ab.size.z * b.z.length()]
			var s := len.duplicate(); s.sort()
			var w: AABB = x * ab; var c := w.get_center()
			if g.cast_shadow == OFF:
				if not ((s[1] >= 0.25 and s[2] >= 0.5) or (s[1] >= 0.09 and s[2] >= 1.0)): continue
				if twin.has((x.origin as Vector3).snapped(Vector3.ONE * 0.1)) or cast: continue
				rq.from = Vector3(c.x, w.position.y + 0.05, c.z); rq.to = rq.from - Vector3(0, 12, 0)
				var h := space.intersect_ray(rq)
				_row("none", g, w, -1.0 if h.is_empty() else float(rq.from.y - 0.05 - h.position.y), mesh, "%.0f" % g.visibility_range_end)
			else:
				if w.size.y <= 0.035 and minf(w.size.x, w.size.z) >= 0.1:
					rq.from = Vector3(c.x, w.position.y + 0.02, c.z); rq.to = rq.from - Vector3(0, 0.1, 0); rq.hit_from_inside = true
					if not space.intersect_ray(rq).is_empty(): _row("flat", g, w, 0, mesh, "")
					rq.hit_from_inside = false
				if l[1] and s[2] >= 0.5 and s[1] >= 0.3 and g.cast_shadow == ON:
					if loose < 0.0: loose = _loose(mesh)
					if loose > 0.35: _row("sheet", g, w, -1, mesh, "%.2f loose edges" % loose)
	var f := FileAccess.open(dir + "/shadows.tsv", FileAccess.WRITE); f.store_string("\n".join(rows) + "\n"); f.close()
	print("[g639] %d rows, %d nodes" % [rows.size() - 1, all.size()])
