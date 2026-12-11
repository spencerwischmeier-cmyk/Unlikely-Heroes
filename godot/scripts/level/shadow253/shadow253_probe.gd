extends Node
## shadow253 probe (`--shadow253-probe`): shadow settings of every light, and the pieces most likely to make
## shadows look wrong on the PC (Forward+):
##   LEAK   thin opaque pieces (planes, quads, slabs under 3 cm) that cast with their material's culling: a face
##          turned away from the sun is skipped in the shadow pass, so roofs, awnings, canopies and wall panels
##          built from one-sided planes let the sun through from behind.
##   NOCAST opaque pieces bigger than BIG m that don't cast at all (prop without a shadow = floats), by owner.
## Groups are by the piece's parent name and owner script (numbers stripped). Run after the level settles.
## `--shadow253-quit` quits after the report.

const BIG := 0.8
var t := 0.0
var done := false
var _a := OS.get_cmdline_user_args()
var _each := OS.get_cmdline_user_args().has("--shadow253-each")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(dt: float) -> void:
	if done: return
	t += dt
	var b = Game.main.get_node_or_null("ZzzBatcher") if Game.main else null
	if t < 12.0 or (b != null and "done" in b and not b.done and t < 240.0): return
	done = true
	_lights()
	_pieces()
	if _a.has("--shadow253-quit"): get_tree().quit()

func _lights() -> void:
	var n_omni := 0; var n_spot := 0; var sh_local := 0
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		var li := l as Light3D
		if not li.is_visible_in_tree(): continue
		if li is DirectionalLight3D:
			var d := li as DirectionalLight3D
			print("[shadow253] sun-like %s: energy %.2f shadow %s bias %.3f normal %.2f blur %.2f mode %d max %.0f splits %.2f/%.2f/%.2f blend %s fade %.2f pancake %.0f rot %s" % [d.get_path(), d.light_energy, d.shadow_enabled, d.shadow_bias, d.shadow_normal_bias, d.shadow_blur, d.directional_shadow_mode, d.directional_shadow_max_distance, d.directional_shadow_split_1, d.directional_shadow_split_2, d.directional_shadow_split_3, d.directional_shadow_blend_splits, d.directional_shadow_fade_start, d.directional_shadow_pancake_size, d.global_rotation_degrees.snapped(Vector3.ONE)])
		elif li is OmniLight3D: n_omni += 1
		else: n_spot += 1
		if not (li is DirectionalLight3D) and li.shadow_enabled:
			sh_local += 1
			print("[shadow253] local shadow light %s at %s range %.1f bias %.3f normal %.2f blur %.2f omni_mode %s moving %s" % [li.get_path(), li.global_position.snapped(Vector3.ONE * 0.1), li.get("omni_range") if li is OmniLight3D else li.get("spot_range"), li.shadow_bias, li.shadow_normal_bias, li.shadow_blur, li.get("omni_shadow_mode"), li.get_parent().get_class()])
	print("[shadow253] local lights: %d omni, %d spot, %d with shadows; positional atlas %d, sun atlas %d" % [n_omni, n_spot, sh_local, get_viewport().positional_shadow_atlas_size, int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size", 0))])
	print("[shadow253] renderer %s, tier %s, lite %s, pop222 %s" % [RenderingServer.get_current_rendering_method(), preload("res://scripts/device.gd").tier(), preload("res://scripts/device.gd").lite(), get_parent().get_node_or_null("Pop222") != null])

static func _group(n: Node) -> String:
	var p := n.get_parent()
	var s := String(p.name).get_slice("@", 0) if p else ""
	if p and p.get_parent() and p.get_parent() != Game.level: s = String(p.get_parent().name).get_slice("@", 0) + "/" + s
	var sc := ""
	var q := n
	while q and q != Game.level and sc == "":
		if q.get_script(): sc = String(q.get_script().resource_path).get_file()
		q = q.get_parent()
	return RegEx.create_from_string("[0-9]+").sub("%s [%s] %s" % [s, sc, String(n.name).get_slice("@", 0)], "#", true)

func _pieces() -> void:
	var leak := {}    # group -> [count, area]
	var nocast := {}
	var st: Array = [Game.level]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is CollisionObject3D and not (n is StaticBody3D): continue
		if n is Node3D and String(n.scene_file_path).get_file().begins_with("cit_"): continue
		if n.is_in_group("bots"): continue
		for c in n.get_children(): st.append(c)
		if not (n is GeometryInstance3D) or not (n as GeometryInstance3D).is_visible_in_tree(): continue
		if n is GPUParticles3D or n is CPUParticles3D or n is Label3D or n is Sprite3D: continue
		var g := n as GeometryInstance3D
		var mesh: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
		if mesh == null: continue
		var count := 1 if g is MeshInstance3D else (g as MultiMeshInstance3D).multimesh.instance_count
		var mats := _mats(g, mesh)
		if mats.is_empty(): continue
		var opaque := true; var culled := false; var unshaded := false
		for m in mats:
			if m is BaseMaterial3D:
				var bm := m as BaseMaterial3D
				if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: opaque = false
				if bm.cull_mode == BaseMaterial3D.CULL_BACK: culled = true
				if bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: unshaded = true
			elif m is ShaderMaterial and (m as ShaderMaterial).shader:
				var code := (m as ShaderMaterial).shader.code
				if code.contains("ALPHA") and not code.contains("ALPHA_SCISSOR"): opaque = false
				if not code.contains("cull_disabled") and not code.contains("cull_front"): culled = true
				if code.contains("unshaded"): unshaded = true
		if not opaque or unshaded: continue
		var sz := g.get_aabb().size * g.global_transform.basis.get_scale()
		var thin := mesh is PlaneMesh or mesh is QuadMesh or minf(sz.x, minf(sz.y, sz.z)) < 0.03
		var big := maxf(sz.x, maxf(sz.y, sz.z)) >= BIG
		var area := sz.x * sz.z + sz.x * sz.y + sz.y * sz.z
		var grp := _group(g)
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and thin and culled and big:
			var e: Array = leak.get(grp, [0, 0.0, String(g.get_path()).replace("/root/Main/", "")]); e[0] += count; e[1] += area * count; leak[grp] = e
			if _each: print("[shadow253]   leak piece %s %s size %s cull %s" % [String(g.get_path()).replace("/root/Main/", ""), mesh.get_class(), sz.snapped(Vector3.ONE * 0.01), culled])
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and big and not thin and g.get_node_or_null("P222Shadow") == null:   # pop222 twins cast for it
			if _each and true: print("[shadow253]   nocast piece %s %s size %s range %.0f y %.1f" % [String(g.get_path()).replace("/root/Main/", ""), mesh.get_class(), sz.snapped(Vector3.ONE * 0.01), g.visibility_range_end, g.global_position.y])
			var e: Array = nocast.get(grp, [0, 0.0, String(g.get_path()).replace("/root/Main/", "")]); e[0] += count; e[1] += area * count; nocast[grp] = e
	for d in [["LEAK", leak], ["NOCAST", nocast]]:
		var dd: Dictionary = d[1]
		var ks := dd.keys(); ks.sort_custom(func(x, y): return dd[x][1] > dd[y][1])
		var tc := 0; for k in ks: tc += int(dd[k][0])
		print("[shadow253] %s: %d pieces in %d groups" % [d[0], tc, ks.size()])
		for k in ks.slice(0, 60): print("[shadow253]   %s %5d pieces %8.1f m2  %s   e.g. %s" % [d[0], dd[k][0], dd[k][1], k, dd[k][2] if dd[k].size() > 2 else ""])

func _mats(g: GeometryInstance3D, mesh: Mesh) -> Array:
	if g.material_override: return [g.material_override]
	var out: Array = []
	for i in mesh.get_surface_count():
		var m: Material = (g as MeshInstance3D).get_surface_override_material(i) if g is MeshInstance3D else null
		if m == null: m = mesh.surface_get_material(i)
		if m: out.append(m)
	return out
