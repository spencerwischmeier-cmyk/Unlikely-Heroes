extends Node
## sort335 census (`--sort335-census[=file]`, test-only; headless is fine): 8 s after the level is up, every drawn see-through
## surface in the scene (meshes, multimeshes, particles, sprites, Label3D) is listed once per material: how it blends, its
## render priority, depth draw, cull, sorting offset / AABB-centre flag, how many instances, the biggest size and a sample path.
## Then the rule checks print what is likely to sort wrong:
##   PRIO   a blended material with render_priority != 0 (it draws before/after every other see-through surface whatever the
##          distance: a priority > 0 pane hides smoke in front of it, a priority < 0 one draws under smoke behind it)
##   BIG    a blended surface over 6 m (one sort point for the whole thing: what is in front of half of it sorts behind)
##   DEPTH  a blended material that writes depth (depth_draw ALWAYS): see-through things behind it vanish
##   CUT    a texture with alpha drawn blended where it is a cut-out (foliage, cloth, fences): halos and order pops
## Output: one line per material `[sort335] MAT ...`, then `[sort335] RULE ...`; with =file also a TSV.

var out_file := ""
var rows: Dictionary = {}     # material id -> row

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sort335-census="): out_file = a.substr(17)
	_run.call_deferred()

func _run() -> void:
	await get_tree().create_timer(8.0).timeout
	var scene := get_tree().current_scene
	for n in scene.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if not gi.is_visible_in_tree() or gi.layers == 0: continue
		for m in _mats(gi): _add(gi, m)
	var lines: Array = []
	for k in rows:
		var r: Dictionary = rows[k]
		lines.append("%s\t%s\tprio %d\tdepth %s\tcull %s\tsoff %.1f\taabbc %s\tn %d\tmax %.1f\tcut %s\t%s" % [r.kind, r.blend, r.prio, r.depth, r.cull, r.soff, r.aabbc, r.n, r.max, r.cut, r.path])
	lines.sort()
	for l in lines: print("[sort335] MAT ", l)
	for k in rows:
		var r: Dictionary = rows[k]
		if r.blend == "scissor" or r.blend == "hash": continue
		if r.prio != 0: print("[sort335] RULE PRIO %d %s n %d max %.1f up %.2f at %s %s" % [r.prio, r.blend, r.n, r.max, r.up, r.at, r.path])
		if r.max > 6.0: print("[sort335] RULE BIG %.1f m %s n %d at %s %s" % [r.max, r.blend, r.n, r.at, r.path])
		if r.depth == "always": print("[sort335] RULE DEPTH %s n %d max %.1f %s" % [r.blend, r.n, r.max, r.path])
		if r.cut: print("[sort335] RULE CUT %s n %d %s" % [r.blend, r.n, r.path])
	if out_file != "":
		var f := FileAccess.open(out_file, FileAccess.WRITE)
		for l in lines: f.store_line(l)
	print("[sort335] DONE %d see-through materials, fixes %s" % [rows.size(), preload("res://scripts/level/sort335/sort335.gd").stats])
	get_tree().quit()

func _mats(gi: GeometryInstance3D) -> Array:
	var out: Array = []
	if gi.material_override: out.append(gi.material_override)
	var mesh: Mesh = null
	if gi is MeshInstance3D:
		mesh = (gi as MeshInstance3D).mesh
		if mesh and gi.material_override == null:
			for s in mesh.get_surface_count():
				var m: Material = (gi as MeshInstance3D).get_active_material(s)
				if m: out.append(m)
	elif gi is MultiMeshInstance3D:
		var mm := (gi as MultiMeshInstance3D).multimesh
		if mm and mm.mesh and gi.material_override == null:
			for s in mm.mesh.get_surface_count():
				var m: Material = mm.mesh.surface_get_material(s)
				if m: out.append(m)
	elif gi is GPUParticles3D:
		var pm := (gi as GPUParticles3D).draw_pass_1
		if pm and gi.material_override == null:
			for s in pm.get_surface_count():
				var m: Material = pm.surface_get_material(s)
				if m: out.append(m)
	elif gi is CPUParticles3D:
		var cm := (gi as CPUParticles3D).mesh
		if cm and gi.material_override == null:
			for s in cm.get_surface_count():
				var m: Material = cm.surface_get_material(s)
				if m: out.append(m)
	if gi.material_overlay: out.append(gi.material_overlay)
	return out

## how much a flat piece faces up (|normal.y|: 1 = a floor decal, 0 = an upright board); -1 for other meshes
static func up(gi: GeometryInstance3D) -> float:
	var mesh: Mesh = (gi as MeshInstance3D).mesh if gi is MeshInstance3D else ((gi as MultiMeshInstance3D).multimesh.mesh if gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh else null)
	var n := Vector3.ZERO
	if mesh is PlaneMesh:
		match (mesh as PlaneMesh).orientation:
			PlaneMesh.FACE_X: n = gi.global_basis.x
			PlaneMesh.FACE_Y: n = gi.global_basis.y
			PlaneMesh.FACE_Z: n = gi.global_basis.z
	elif mesh is QuadMesh:
		match (mesh as QuadMesh).orientation:
			PlaneMesh.FACE_X: n = gi.global_basis.x
			PlaneMesh.FACE_Y: n = gi.global_basis.y
			PlaneMesh.FACE_Z: n = gi.global_basis.z
	else: return -1.0
	return absf(n.normalized().y)

func _blend(m: Material) -> String:
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		if b.blend_mode == BaseMaterial3D.BLEND_MODE_ADD: return "add"
		match b.transparency:
			BaseMaterial3D.TRANSPARENCY_DISABLED: return ""
			BaseMaterial3D.TRANSPARENCY_ALPHA: return "alpha"
			BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR: return "scissor"
			BaseMaterial3D.TRANSPARENCY_ALPHA_HASH: return "hash"
			BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS: return "prepass"
		return ""
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		var code := (m as ShaderMaterial).shader.code
		if code.contains("blend_add"): return "sh-add"
		if code.contains("ALPHA_SCISSOR"): return "scissor"
		if code.contains("ALPHA_HASH"): return "hash"
		if code.contains("depth_prepass_alpha"): return "sh-prepass"
		if code.contains("ALPHA =") or code.contains("ALPHA=") or code.contains("ALPHA *="): return "sh-alpha"
	return ""

func _add(gi: GeometryInstance3D, m: Material) -> void:
	var bl := _blend(m)
	if bl == "": return
	var id := m.get_instance_id()
	var sz := 0.0
	var n := 1
	if gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
		var mm := (gi as MultiMeshInstance3D).multimesh
		n = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		if mm.mesh: var a := mm.mesh.get_aabb(); sz = maxf(a.size.x, maxf(a.size.y, a.size.z))
	else:
		var a: AABB = gi.global_transform * gi.get_aabb()
		sz = maxf(a.size.x, maxf(a.size.y, a.size.z))
	if not rows.has(id):
		var depth := ""; var cull := ""; var cut := false
		if m is BaseMaterial3D:
			var b := m as BaseMaterial3D
			depth = ["opaque", "always", "never"][b.depth_draw_mode]
			cull = ["back", "front", "off"][b.cull_mode]
			cut = bl == "alpha" and b.albedo_texture != null and b.albedo_texture.get_image() != null and b.albedo_texture.get_image().detect_alpha() == Image.ALPHA_BIT
		elif m is ShaderMaterial:
			var code := (m as ShaderMaterial).shader.code
			depth = "always" if code.contains("depth_draw_always") else ("never" if code.contains("depth_draw_never") else "opaque")
			cull = "off" if code.contains("cull_disabled") else "back"
		rows[id] = { kind = gi.get_class().replace("Instance3D", "").replace("3D", ""), blend = bl, prio = m.render_priority, depth = depth, cull = cull,
			soff = gi.sorting_offset, aabbc = gi.sorting_use_aabb_center, n = 0, max = 0.0, cut = cut, up = up(gi), at = (gi.global_transform * gi.get_aabb()).get_center().snapped(Vector3.ONE * 0.1), path = str(get_tree().current_scene.get_path_to(gi)).left(90) }
	rows[id].n += n
	if sz > rows[id].max: rows[id].max = sz; rows[id].path = str(get_tree().current_scene.get_path_to(gi)).left(90)
