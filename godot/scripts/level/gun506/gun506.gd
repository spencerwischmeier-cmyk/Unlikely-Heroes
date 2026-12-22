extends RefCounted
## gun506 (`--no-gun506` leaves it out; PC only): the four guns Vesk carries were smooth, flat-coloured plastic next to
## his worn, textured suit. The models have no textures or texture coordinates at all, so their paint is drawn by one
## small shader in the gun's own space (shaders/gun506.gdshader): edges rubbed to bare metal, fine scratches, dull and
## grimy patches, thin panel seams on the shells. Same shapes, sizes and base colours. Glowing parts, the petals, the
## level colours and the gold of a level 5 gun (player._weapon_look) are not touched.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-gun506") and preload("res://scripts/device.gd").tier() == "pc"
const SH := preload("res://shaders/gun506.gdshader")
## material name in the models -> [edge wear, seams, scratches]; anything else that isn't glowing gets DEF
const LOOK := { w_grip = [0.0, 0.0, 0.2], w_scatter_petal = [], w_white = [0.8, 1.0, 1.0], w_brass = [0.35, 0.0, 1.0], w_dark = [0.9, 0.0, 1.0],
	w_lobber_band = [0.55, 0.0, 1.0] }
const DEF := [1.0, 1.0, 1.0]
static var _mats := {}      # material name -> ShaderMaterial, shared by every copy of the guns

static func finish(gun: Node3D) -> void:
	if not ON: return
	for mi: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m == null or m.emission_enabled: continue
			var look: Array = LOOK.get(m.resource_name, DEF)
			if not look.is_empty(): mi.set_surface_override_material(i, _mat(m, look))

static func _mat(m: StandardMaterial3D, look: Array) -> ShaderMaterial:
	if _mats.has(m.resource_name): return _mats[m.resource_name]
	var s := ShaderMaterial.new(); s.shader = SH; s.resource_name = m.resource_name
	s.set_shader_parameter("tint", m.albedo_color); s.set_shader_parameter("metal", m.metallic); s.set_shader_parameter("rough", m.roughness)
	s.set_shader_parameter("wear", look[0]); s.set_shader_parameter("seams", look[1]); s.set_shader_parameter("grain", look[2])
	s.set_shader_parameter("scratch_tex", load("res://textures/paint_albedo.png"))
	_mats[m.resource_name] = s
	return s
