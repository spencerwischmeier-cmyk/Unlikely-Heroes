extends Node
## g747 (`--no-g747` leaves it out; PC only): the far sky's see-through things stay behind the smoke that stands in front of them.
## The engine draws see-through pieces from far to near, but goes by one point for each: the middle of its box, for a whole MultiMesh too. The
## cloud banks and atmos510's searchlights ring the islands, so their middle lies among the islands and they were drawn OVER many
## nearer smoke columns: a far cloud bank cut a gap in the one it crossed. Every see-through thing of the sky world, and the city's far smoke below (Chaos_plumes),
## now counts as BACK metres farther than its middle: beyond any near smoke that is drawn (g650's plumes end at 126 m). They all move
## by the same amount, so their order among themselves stays as it was. Nothing moves in the world, no new draws.
const BACK := 300.0
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g747") and preload("res://scripts/device.gd").tier() == "pc"
var L: Node
var _t := 0.0
var _left: Array = [2.0, 6.0, 15.0]      # s of game time: the groups come in over the first seconds (atmos508, then atmos510)

func _process(dt: float) -> void:
	_t += dt
	if _t < _left[0]: return
	_left.pop_front()
	var t0 := Time.get_ticks_usec(); var n := 0
	for w in ["SkyWorld", "Chaos_plumes"]:
		var root := L.get_node_or_null(w)
		if root: for c in root.find_children("*", "GeometryInstance3D", true, false): if settle(c): n += 1
	if OS.get_cmdline_user_args().has("--g747-probe"): print("[g747] ", n, " moved back in ", (Time.get_ticks_usec() - t0) / 1000.0, " ms")
	if _left.is_empty(): queue_free()

static func settle(g: GeometryInstance3D) -> bool:
	if g.has_meta(&"g747") or not glassy(g): return false
	g.sorting_offset -= BACK; g.set_meta(&"g747", true)      # (on top of tower514's: its tufts still come after their cloud layer)
	return true

static func glassy(g: GeometryInstance3D) -> bool:
	var m: Material = g.material_override
	var me: Mesh = g.mesh if g is MeshInstance3D else ((g.multimesh.mesh if g.multimesh else null) if g is MultiMeshInstance3D else (g.draw_pass_1 if g is GPUParticles3D else null))
	if m == null and me and me.get_surface_count() > 0: m = me.surface_get_material(0)
	if m is BaseMaterial3D: return m.blend_mode != BaseMaterial3D.BLEND_MODE_MIX or m.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]
	if m is ShaderMaterial and m.shader: return "blend_add" in m.shader.code or ("ALPHA" in m.shader.code and not "ALPHA_SCISSOR" in m.shader.code)
	return false
