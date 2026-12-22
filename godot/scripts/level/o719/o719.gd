extends RefCounted
## o719 (2026-12-22, PC, `--no-o719` = off, `--o719-log` = what it did): the 37 tall towers on the far districts cast their sun shadow
## with a simpler shape. The model has 8,890 triangles and no far versions, and was drawn into the shadow map up to 25 times a view.
## Each tower now has a child that only casts (tower_shade.res, 4,442 triangles, made by o719_bake.gd) and stops casting itself.
## What is drawn on screen is untouched. Stills and counts: /mnt/project-files/manager/o719/report.md.
const Device := preload("res://scripts/device.gd")
const MODEL := "res://models/docks/sky_tower.glb"
static var ON: bool = Device.tier() == "pc" and not Device.lite() and not OS.get_cmdline_user_args().has("--no-o719")

static func build(sky: Node) -> void:
	if not ON or sky == null: return
	var shape: Mesh = load("res://scripts/level/o719/tower_shade.res")
	var mat := StandardMaterial3D.new(); mat.cull_mode = BaseMaterial3D.CULL_DISABLED      # two-sided, like the tower's own
	var n := 0
	for g: MeshInstance3D in sky.find_children("*", "MeshInstance3D", true, false):
		if g.mesh == null or not g.mesh.resource_path.begins_with(MODEL) or g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON: continue
		var k := MeshInstance3D.new(); k.name = "Shade719"; k.mesh = shape; k.material_override = mat
		k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		k.layers = g.layers
		k.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		g.add_child(k)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n += 1
	if OS.get_cmdline_user_args().has("--o719-log"): print("[o719] %d towers cast with the simpler shape" % n)
