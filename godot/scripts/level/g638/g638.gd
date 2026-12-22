extends RefCounted
## g638 (`--no-g638` = off; PC only): the pieces added since 2026-12-20 that didn't sit with their neighbours.
## A census of every material in the level (g638_probe.gd: roughness, metal, brightness and texture of each surface, next to
## what stands within 6 m of it) named them:
##   petals()  the reshaped flowers kept the model's car paint, so petals shone like metal; the garden beds' are matte
##   wall()    office584's cream wall is a shader, so mat362's cap on pale paint missed it: a fifth brighter than the rest
##   SETS      new bare steel, wrecks and container doors without any texture: img496's close-up layer, like their neighbours
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g638") and preload("res://scripts/device.gd").tier() == "pc"
const PETALS := {"rt_garden_lamp": [8, 10, 11, 12, 13], "rt_flowers_a": [5, 6, 7], "rt_flowers_b": [5, 6, 7], "kit/planter": [6, 7]}
const SETS := {
	"ride_steel": {"under": "Rail507|Pick505Post|Ride503_", "flat": true, "look": ["paint", 0.13, 0.28, 0.45, 0.6, 0.0, 0.21]},
	"stall_wreck": {"under": "Chaos_stall_wreck", "flat": true, "look": ["grit", 0.15, 0.3, 0.25, 0.6, 0.0, 0.25]},
	"row_dressing": {"under": "L52_leaf_|L52_cargo_", "flat": true, "look": ["paint", 0.13, 0.28, 0.35, 0.6, 0.0, 0.21]},
}
const CREAM := 0.926       # 0.64 -> 0.54 in linear light, mat362's cap

static var _matte := {}      # material name -> its matte copy

static func petals(key: String, mesh: Mesh) -> void:
	if not ON or not PETALS.has(key): return
	for s: int in PETALS[key]:
		var m := mesh.surface_get_material(s) as StandardMaterial3D
		if m == null or m.metallic < 0.1: continue
		var id := "%s|%s" % [m.resource_name, m.albedo_color.to_html()]
		if not _matte.has(id):
			var c := m.duplicate() as StandardMaterial3D
			c.resource_name = m.resource_name       # life144 looks for the name
			c.metallic = 0.0; c.metallic_texture = null; c.roughness = 0.72; c.metallic_specular = 0.35; c.clearcoat_enabled = false
			_matte[id] = c
		mesh.surface_set_material(s, _matte[id])

static func wall(name_: String, c: Color) -> Color:
	return Color(c.r * CREAM, c.g * CREAM, c.b * CREAM) if ON and name_ == "k_paint_f1e3c6" else c

## img496's list with the new pieces added at the end
static func sets(old: Dictionary) -> Dictionary: return old.merged(SETS) if ON else old
