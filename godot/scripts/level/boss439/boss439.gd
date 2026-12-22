extends Node
## boss439 (`--no-boss439`, PC only): the Crane Bot fight stays readable with everything added since boss198.
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-boss439")
static var PC := not Device.phone()

static func usable() -> bool:
	return ON and PC

## The crane's attack tells: while one is up the crane counts as "winding up" for the HUD's off-screen threat arrow.
## (The arrow came from the story's alive list and the "bots" group, and the crane is in neither, so a slam, rivet fan,
## sweep or quake begun while the camera looked at the adds gave no arrow at all.)
const TELLS := { "slam": true, "spray": true, "sweep_wind": true, "quake_wind": true }

static func winding(b: Node) -> bool:
	return ON and PC and b != null and b.is_in_group("boss") and not b.get("dead") and TELLS.has(String(b.get("state")))

## hud.gd's off-screen arrow list: the crane, while it tells
static func extra(tree: SceneTree) -> Array:
	if not ON or not PC: return []
	var b := tree.get_first_node_in_group("boss")
	return [b] if winding(b) else []

## The slam ring's ink: a dark ring under the red warn ring, a little wider on both sides, so the tell keeps an edge on
## the warm yard concrete and on the finale's glowing floor plate (stills showed red-on-orange losing it). Draw only:
## it follows the warn ring's spot, size and alpha, and adds nothing to timing, size or damage.
var ink: MeshInstance3D
var ink_mat := StandardMaterial3D.new()

func _process(_d: float) -> void:
	var b := get_tree().get_first_node_in_group("boss")
	var w: MeshInstance3D = b.get("warn") if b != null else null
	var on: bool = w != null and is_instance_valid(w) and w.is_visible_in_tree() and not b.get("dead")
	if not on:
		if ink: ink.visible = false
		return
	if ink == null or not is_instance_valid(ink):
		var rm := TorusMesh.new(); rm.inner_radius = 1.72; rm.outer_radius = 2.48; rm.rings = 48
		ink_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; ink_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ink_mat.render_priority = -1
		ink = MeshInstance3D.new(); ink.name = "Boss439Ink"; ink.mesh = rm; ink.material_override = ink_mat
		ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ink.top_level = true
		add_child(ink)
		preload("res://scripts/level/aim519/aim519.gd").ink(ink, ink_mat, 1.72, 2.48)
	var a := 0.7
	var wm := w.material_override as StandardMaterial3D
	if wm: a = wm.albedo_color.a
	ink_mat.albedo_color = Color(0.05, 0.03, 0.03, clampf(a * 0.75, 0.0, 0.7))
	ink.global_transform = w.global_transform
	ink.global_position.y -= 0.02
	ink.scale = Vector3(w.scale.x, w.scale.y * 0.6, w.scale.z)
	ink.visible = true
