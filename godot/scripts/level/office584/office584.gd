extends RefCounted
## office584 (`--no-office584` = off; PC only, nothing changes on phones or the web): the walls of the Signal Mast's station office
## (models/mastkit/ms_office.glb). Two storeys of blank teal and cream sheet; its sides, which have no windows, face the Crane Yard
## and the gallery. The ground floor is riveted plates and the upper floor lapped boards now, with run marks, chipped paint
## and grime, and each side has a service hatch below and a louvred vent above, all in the surface.
## Same shape, size, colours and draws; windows (front503), hopper (pad549), signs, plants and awning are untouched.
## Called from routes_look.gd kit() with the names the surfaces had in the model.
const Device := preload("res://scripts/device.gd")
const WALLS := ["k_paint_2f9e9b", "k_paint_f1e3c6"]
static var ON: bool = not OS.get_cmdline_user_args().has("--no-office584")

static func kit(path: String, am: ArrayMesh, names: Array) -> void:
	if not ON or path.get_file() != "ms_office.glb" or Device.tier() != "pc" or Device.lite(): return
	for w: String in WALLS:
		var at := names.find(w)
		if at < 0 or at >= am.get_surface_count(): continue
		var c: Color = preload("res://scripts/level/g638/g638.gd").wall(w, Color(w.get_slice("_", 2)))
		var m := ShaderMaterial.new(); m.shader = preload("res://scripts/level/office584/office584.gdshader")
		m.resource_name = w
		m.set_shader_parameter("base", Vector3(c.r, c.g, c.b))
		am.surface_set_material(at, m)
