extends Node
## o892 (`--no-o892` = off, `--o892-log`; PC only): the 37 sky towers of the districts round the islands (docks/sky.gd, 8,890 triangles each) were
## always drawn whole: their texture lies in many small islands and the engine's simplifier can do nothing with that. From AWAY times its own
## height on, a tower now shows a light model with textures of its own (o892_bake.gd, 2,664 triangles). The near version, its place, its flag
## (w691) and its shadow stay. The light one hangs below the full one, so whatever hides or moves that takes it along.
const F := preload("res://scripts/level/flake265/flake265.gd")
const Device := preload("res://scripts/device.gd")
const LIGHT := "res://scripts/level/o892/o892_tower.res"
const AWAY := 2.2      # x its height: some 320 pixels tall on a 1080 picture
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o892")
var done := false
var pairs: Array = []      # [full, light], for the checks

static func wanted() -> bool: return ON and Device.tier() == "pc" and not Device.lite() and ResourceLoader.exists(LIGHT)

func _ready() -> void:
	for i in 60: if not await F.frame(self, true): return      # after w691, which measures the towers
	var sw := get_parent().find_child("SkyWorld", false, false) as Node3D
	var light: Mesh = load(LIGHT)
	if sw == null or light == null: done = true; return
	var paint: ShaderMaterial = null
	for h in sw.get_children():
		if not h is Node3D or h is GeometryInstance3D: continue
		for n: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false):
			if n.mesh == null or not n.mesh.resource_path.contains("sky_tower.glb") or n.material_override or n.visibility_range_end > 0.0: continue
			var far := AWAY * n.global_basis.get_scale().y * n.mesh.get_aabb().size.y
			var l := MeshInstance3D.new(); l.name = "O892Light"; l.mesh = light; l.layers = n.layers; l.cast_shadow = n.cast_shadow
			l.custom_aabb = n.mesh.get_aabb()      # the same box, so both change over at the same distance
			l.visibility_range_begin = far; n.visibility_range_end = far
			if paint == null: paint = _paint(n.mesh.surface_get_material(0), light.surface_get_material(0))
			if paint: l.set_surface_override_material(0, paint)
			n.add_child(l); pairs.append([n, l])
	done = true
	if OS.get_cmdline_user_args().has("--o892-log"): print("[o892] %d towers have a light model" % pairs.size())

## w651 draws the towers with a shader of its own, for the shadows of the clouds that pass over them: the same one with the light model's textures
static func _paint(full: Material, light: StandardMaterial3D) -> ShaderMaterial:
	if not full is ShaderMaterial or full.get_shader_parameter("colour") == null: return null
	var p := full.duplicate() as ShaderMaterial
	p.set_shader_parameter("colour", light.albedo_texture); p.set_shader_parameter("surface", light.metallic_texture); p.set_shader_parameter("bumps", light.normal_texture)
	return p
