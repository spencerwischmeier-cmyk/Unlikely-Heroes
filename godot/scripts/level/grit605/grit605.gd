extends RefCounted
## grit605 (`--no-grit605` leaves it out; PC only): the broken concrete the panic left lying about (models/chaos/rubble, shaped
## by wreck515) gets a broken surface: gravel, pits, cracks, dust and grime instead of one smooth pale colour. The bars, the
## shapes, places and colliders stay. Called from chaos.gd mesh_of().
static var ON: bool = not OS.get_cmdline_user_args().has("--no-grit605") and preload("res://scripts/device.gd").tier() == "pc"

static func dress(name_: String, m: ArrayMesh) -> void:
	if not ON or name_ != "rubble": return
	for i in m.get_surface_count():
		var old := m.surface_get_material(i) as BaseMaterial3D
		if old == null or old.metallic > 0.3: continue      # the steel bars
		var s := ShaderMaterial.new(); s.shader = load("res://scripts/level/grit605/grit605.gdshader"); s.resource_name = old.resource_name
		s.set_shader_parameter("base", old.albedo_color); s.set_shader_parameter("form", 1.0 if preload("res://scripts/level/g1164/g1164.gd").RUBBLE else 0.0); m.surface_set_material(i, s)
