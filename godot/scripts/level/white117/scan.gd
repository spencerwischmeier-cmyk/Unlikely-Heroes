extends Node
## Debug scan for white117 (--white117-scan[=x,z,r]): prints surfaces that look blown out, or with
## x,z,r every surface within r metres (xz) of the point.
var _f := 0
var _near := Vector3.INF
var _r := 0.0
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--white117-scan="):
			var p := a.substr(16).split(",")
			_near = Vector3(float(p[0]), 0, float(p[1])); _r = float(p[2])
func _process(_dt: float) -> void:
	_f += 1
	if _f != 150: return
	var seen := {}
	_walk(get_parent().get_parent(), seen)
	print("[white117] scan done, %d unique suspects" % seen.size())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--arena-shots=") or a.begins_with("--look52-shots="): return
	get_tree().quit()

func report(root: Node, at: Vector3, r: float) -> void:
	_near = at; _r = r
	var seen := {}
	_walk(root, seen)

func _desc(m: Material) -> String:
	if m == null: return "nomat"
	if m is StandardMaterial3D:
		var s: StandardMaterial3D = m
		return "STD alb=%s tex=%s vc=%s shade=%d tr=%d emis=%s*%.1f etex=%s" % [s.albedo_color, s.albedo_texture != null, s.vertex_color_use_as_albedo, s.shading_mode, s.transparency, s.emission_enabled, s.emission_energy_multiplier, s.emission_texture != null]
	if m is ShaderMaterial: return "SHADER %s" % [(m as ShaderMaterial).shader.resource_path if (m as ShaderMaterial).shader else "null"]
	return m.get_class()

func _walk(n: Node, seen: Dictionary) -> void:
	if n is MeshInstance3D and n.mesh:
		var mi: MeshInstance3D = n
		var gp := mi.global_position
		for s in mi.mesh.get_surface_count():
			var m: Material = mi.get_active_material(s)
			var why := _check(m)
			if _near != Vector3.INF:
				if gp.distance_to(_near) > _r: continue
				if why == "": continue
			if why != "":
				var key := "%s|%s" % [why, _desc(m)]
				if not seen.has(key + mi.mesh.resource_name + str(mi.mesh.get_class())):
					seen[key + mi.mesh.resource_name + str(mi.mesh.get_class())] = true
					print("[white117] %s  %s  mesh=%s  vis=%s pos=%s | %s" % [why, mi.get_path(), mi.mesh.get_class() + ":" + mi.mesh.resource_name, mi.is_visible_in_tree(), gp.snapped(Vector3(.1,.1,.1)), _desc(m)])
	for c in n.get_children(): _walk(c, seen)

func _check(m: Material) -> String:
	if m == null: return "nomat"
	if m is StandardMaterial3D:
		var s: StandardMaterial3D = m
		var c := s.albedo_color
		var lum := (c.r + c.g + c.b) / 3.0
		if s.vertex_color_use_as_albedo: return ""
		if s.albedo_texture == null and lum > 0.92 and not s.emission_enabled and s.transparency == 0 and s.shading_mode == 0: return "white-lit"
		if s.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and s.albedo_texture == null and lum > 0.85 and s.transparency == 0: return "unshaded-white"
		if s.albedo_texture == null and lum > 0.92 and s.transparency == 0 and not s.emission_enabled: return "albedo-white"
		if s.emission_enabled and s.emission_energy_multiplier > 6.0 and s.transparency == 0: return "emis%.1f" % s.emission_energy_multiplier
	return ""
