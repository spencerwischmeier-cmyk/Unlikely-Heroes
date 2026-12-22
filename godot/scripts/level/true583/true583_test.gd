extends Node
## `--true583-test`: in the built level every flag and pennant of the mast and market, every life_props piece, dark smoke column
## and ash drift has its colours read as written; with the flag off none has. Nothing else in the level may have been switched.
const T := preload("res://scripts/level/true583/true583.gd")
const LP := preload("res://scripts/level/life/life_props.gd")
func _ready() -> void:
	for i in 300: await get_tree().process_frame
	var n := {"cloth": 0, "prop": 0, "smoke": 0, "light smoke": 0, "ash": 0}; var fixed := n.duplicate()
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var m: Material = g.material_override
		var mesh: Mesh = null
		if g is MultiMeshInstance3D: mesh = g.multimesh.mesh if g.multimesh else null
		elif g is MeshInstance3D or g is CPUParticles3D: mesh = g.mesh
		elif g is GPUParticles3D: mesh = g.draw_pass_1
		if m == null and mesh and mesh.get_surface_count() > 0: m = mesh.surface_get_material(0)
		var kind := ""; var ok := false
		if m is ShaderMaterial and m.shader:
			var code: String = m.shader.code
			if m.shader.resource_path.ends_with("smoke_particle.gdshader"):
				kind = "smoke" if float(m.get_shader_parameter("ember")) > 0.0 else "light smoke"
				ok = m.get_shader_parameter("true583") == true
			elif code.contains("vec3 true583 = COLOR.rgb;"): kind = "cloth"; ok = code.contains("ALBEDO = true583;")
			elif code.contains(T.LINE) and (code.contains("BACKLIGHT = COLOR.rgb") or code.contains("uniform float gust")): kind = "cloth"
		elif m is StandardMaterial3D:
			if m == LP.mat(): kind = "prop"
			elif g is CPUParticles3D and str(g.name).begins_with("Drift_yard"): kind = "ash"
			ok = m.vertex_color_is_srgb
		if kind == "": continue
		n[kind] += 1; fixed[kind] += int(ok)
	var good: bool = n.cloth > 5 and n.prop > 5 and n.ash > 0 and fixed["light smoke"] == 0
	for k in ["cloth", "prop", "smoke", "ash"]: good = good and fixed[k] == (n[k] if T.ON else 0)
	print("[true583-test] %s: found %s, colours as written on %s (on=%s)" % ["ALL PASS" if good else "FAILED", n, fixed, T.ON])
	get_tree().quit(0 if good else 1)
