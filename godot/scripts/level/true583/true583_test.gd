extends Node
## `--true583-test`: in the built level every flag and pennant of the mast and market, every life_props piece, dark smoke column
## and ash drift has its colours read as written; with the flag off none has. Nothing else in the level may have been switched.
const T := preload("res://scripts/level/true583/true583.gd")
const G704 := preload("res://scripts/level/g704/g704.gd")
const G707 := preload("res://scripts/level/g707/g707.gd")
const L46 := preload("res://scripts/level/look46/look46.gd")
const TL := preload("res://scripts/level/terrace/terrace_look.gd")
const LP := preload("res://scripts/level/life/life_props.gd")
func _ready() -> void:
	for i in 300: await get_tree().process_frame
	var n := {"cloth": 0, "prop": 0, "smoke": 0, "light smoke": 0, "ash": 0, "dressing": 0, "stains": 0, "yard": 0, "yard stains": 0, "market": 0, "tiles": 0, "flowers": 0, "parasols": 0, "far towers": 0, "far domes": 0}; var fixed := n.duplicate()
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
			elif code.contains("uniform bool billboards"): kind = "far towers"; ok = code.contains("ALBEDO = g707;")
			elif code.contains("uniform vec3 paint") and code.contains("float tier = up"): kind = "far domes"; ok = code.contains("ALBEDO = g707;")
			elif code.contains("vec3 true583 = COLOR.rgb;"): kind = "cloth"; ok = code.contains("ALBEDO = true583;")
			elif code.contains(T.LINE) and (code.contains("BACKLIGHT = COLOR.rgb") or code.contains("uniform float gust")): kind = "cloth"
		elif m is StandardMaterial3D:
			if m == LP.mat(): kind = "prop"
			elif m == L46._mats.get("tint") or m == L46._mats.get("gloss"): kind = "market"
			elif m == TL._mats.get("glaze"): kind = "tiles"
			elif m == TL._mats.get("petals"): kind = "flowers"
			elif m == TL._mats.get("canopy"): kind = "parasols"
			elif m.vertex_color_use_as_albedo and not m.resource_name.begins_with("mat500_") and (str(g.name).begins_with("L64_") or str(g.get_parent().name).begins_with("lifering")):      # (other passes hand out copies of the material; mat500's leaves have their own fix)
				kind = "dressing" if m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED else "stains"
			elif m.vertex_color_use_as_albedo and not m.resource_name.begins_with("mat500_") and str(g.name).begins_with("L68_"):
				kind = "yard" if m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED else "yard stains"
			elif g is CPUParticles3D and str(g.name).begins_with("Drift_yard"): kind = "ash"
			ok = m.vertex_color_is_srgb
		if kind == "": continue
		n[kind] += 1; fixed[kind] += int(ok)
	var good: bool = n.cloth > 5 and n.prop > 5 and n.ash > 0 and fixed["light smoke"] == 0
	good = good and n.dressing > 20 and n.stains > 0 and fixed.stains == 0 and fixed.dressing == (n.dressing if T.DRESS else 0)      # true601
	good = good and n.yard > 5 and fixed["yard stains"] == 0 and fixed.yard == (n.yard if T.YARD else 0)      # true602
	for k in ["market", "tiles", "flowers", "parasols"]: good = good and n[k] > 0 and fixed[k] == (n[k] if G704.ON else 0)      # g704
	for k in ["far towers", "far domes"]: good = good and fixed[k] == (n[k] if G707.ON else 0) and (n[k] > 0 or not G707.ON)      # g707
	for k in ["cloth", "prop", "smoke", "ash"]: good = good and fixed[k] == (n[k] if T.ON else 0)
	print("[true583-test] %s: found %s, colours as written on %s (on=%s, dressing on=%s, yard on=%s, g704 on=%s, g707 on=%s)" % ["ALL PASS" if good else "FAILED", n, fixed, T.ON, T.DRESS, T.YARD, G704.ON, G707.ON])
	get_tree().quit(0 if good else 1)
