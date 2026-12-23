extends RefCounted
## g993 (`--no-g993` = off, PC only): puddles, the pond and glass keep the sky in them.
## The engine lights see-through surfaces by another route than solid ones. With bounced light (SDFGI, on by default on a PC) that
## route swaps the sky's reflection for the bounced light's own, which is next to black: every puddle in the level was a black blot.
## A piece that is left out of the bounced light mirrors the sky and the reflection probes again. (g875 does it for painted marks.)
const SMOOTH := 0.21           # rougher see-through things show no sky anyway
const SHADERS := ["pool505.gdshader", "greenhouse.gdshader"]
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g993") and preload("res://scripts/device.gd").tier() == "pc"

## one puddle: the piece itself
static func puddle(g: GeometryInstance3D) -> void:
	if ON: g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

## ... and g646's twin of it, which only the renderer knows
static func twin(r: RID) -> void:
	if not ON: return
	RenderingServer.instance_geometry_set_flag(r, RenderingServer.INSTANCE_FLAG_USE_BAKED_LIGHT, false)
	RenderingServer.instance_geometry_set_flag(r, RenderingServer.INSTANCE_FLAG_USE_DYNAMIC_GI, false)

## glass and the pond: called for every piece of the level by img495, in its pass once the level has settled. Characters keep theirs
static func take(g: GeometryInstance3D) -> void:
	if not ON or g.gi_mode == GeometryInstance3D.GI_MODE_DISABLED or not _shows_sky(g): return
	var o: Node = g
	while o != null:
		if o is CharacterBody3D: return
		o = o.get_parent()
	g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

static func _shows_sky(g: GeometryInstance3D) -> bool:
	if g.material_override != null: return _glassy(g.material_override)
	var mi := g as MeshInstance3D
	var mesh: Mesh = mi.mesh if mi != null else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null else null)
	if mesh == null: return false
	for i in mesh.get_surface_count():
		if _glassy(mi.get_active_material(i) if mi != null else mesh.surface_get_material(i)): return true
	return false

static func _glassy(m: Material) -> bool:
	if m is BaseMaterial3D:
		return m.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS] \
			and m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and m.roughness <= SMOOTH
	return m is ShaderMaterial and m.shader != null and m.shader.resource_path.get_file() in SHADERS
