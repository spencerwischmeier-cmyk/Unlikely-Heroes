extends Node
## shadow498 probe (`--shadow498-probe=<tsv>`, a real renderer: headless reads MultiMeshes as identity; `--shadow498-dark` draws no 3D):
## every opaque, lit piece that throws no shadow, MultiMesh instances one by one, with the shadows-only twins of pop222 and img495 taken
## into account. One row a piece: owner script, node group, size, where, metres down to the floor (or -1), m to the nearest checkpoint.
var t := 0.0
var done := false
var out := ""
static func arg() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shadow498-probe="): return a.get_slice("=", 1)
	return ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	out = arg()
	if OS.get_cmdline_user_args().has("--shadow498-dark"): get_viewport().disable_3d = true

func _process(dt: float) -> void:
	if done: return
	t += dt
	var b = Game.main.get_node_or_null("ZzzBatcher") if Game.main else null
	if t < 16.0 or (b != null and "done" in b and not b.done and t < 240.0): return
	done = true
	_run()
	get_tree().quit()

static func _num(s: String) -> String: return RegEx.create_from_string("[0-9]+").sub(s, "#", true)

func _owner(n: Node) -> Array:
	var sc := ""; var q := n; var names: Array = []
	while q and q != Game.level:
		if q.get_script() and sc == "": sc = String(q.get_script().resource_path).get_file()
		var s := String(q.name)
		if not s.begins_with("@"): names.append(_num(s))
		q = q.get_parent()
	names.reverse()
	return [sc, "/".join(names)]

func _run() -> void:
	var probe := preload("res://scripts/level/shadow253/shadow253_probe.gd").new()
	var space: PhysicsDirectSpaceState3D = Game.level.get_world_3d().direct_space_state
	var rq := PhysicsRayQueryParameters3D.new(); rq.collision_mask = 1
	var twins := {}          # rounded place of every shadows-only piece
	var st: Array = [Game.main]; var all: Array = []
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		if n is MeshInstance3D or n is MultiMeshInstance3D: all.append(n)
	for g in all:
		if (g as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		for x in _xfs(g): twins[(x.origin as Vector3).snapped(Vector3.ONE * 0.05)] = true
	var rows: Array = ["script\tgroup\tkind\tsx\tsy\tsz\tx\ty\tz\tgap\tcp\tvis\tpath"]
	var n_on := 0
	for n in all:
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree(): continue
		var mesh: Mesh = g.mesh if g is MeshInstance3D else (g.multimesh.mesh if g.multimesh else null)
		if mesh == null: continue
		if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: n_on += 1; continue
		if g.get_node_or_null("P222Shadow") != null: continue
		var ok := true
		for m in probe._mats(g, mesh):
			if m is BaseMaterial3D: ok = ok and m.transparency in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR] and m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED
			elif m is ShaderMaterial and m.shader:
				var c: String = m.shader.code
				if c.contains("unshaded") or (c.contains("ALPHA") and not c.contains("ALPHA_SCISSOR")): ok = false
		if not ok: continue
		var ab := mesh.get_aabb()
		var o := _owner(g)
		for x in _xfs(g):
			var b: Basis = x.basis
			var len := [ab.size.x * b.x.length(), ab.size.y * b.y.length(), ab.size.z * b.z.length()]
			var s := len.duplicate(); s.sort()
			if not ((s[1] >= 0.25 and s[2] >= 0.5) or (s[1] >= 0.09 and s[2] >= 1.0)): continue
			if twins.has((x.origin as Vector3).snapped(Vector3.ONE * 0.05)): continue
			var wb: AABB = x * ab
			var c := wb.get_center()
			rq.from = Vector3(c.x, wb.position.y + 0.05, c.z); rq.to = rq.from - Vector3(0, 12, 0)
			var h := space.intersect_ray(rq)
			var gap := -1.0 if h.is_empty() else float(rq.from.y - 0.05 - h.position.y)
			var cp := INF
			for k in Game.level.checkpoints: cp = minf(cp, (k.pos as Vector3).distance_to(c))
			rows.append("%s\t%s\t%s\t%.2f\t%.2f\t%.2f\t%.1f\t%.1f\t%.1f\t%.2f\t%.0f\t%.0f\t%s" % [o[0], o[1], "mm" if g is MultiMeshInstance3D else mesh.get_class(), wb.size.x, wb.size.y, wb.size.z, c.x, c.y, c.z, gap, cp, g.visibility_range_end, g.get_path()])
	probe.free()
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string("\n".join(rows) + "\n"); f.close()
	print("[shadow498] %d pieces without a shadow, %d nodes cast, %d twins" % [rows.size() - 1, n_on, twins.size()])

func _xfs(g: GeometryInstance3D) -> Array:
	if g is MeshInstance3D: return [g.global_transform]
	var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh
	if mm == null or mm.transform_format != MultiMesh.TRANSFORM_3D: return []
	var a: Array = []
	var n := mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count
	for i in n: a.append(g.global_transform * mm.get_instance_transform(i))
	return a
