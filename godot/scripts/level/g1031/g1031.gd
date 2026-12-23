extends Node
## g1031 (`--no-g1031` leaves it out; PC only): marks and far exhaust stay behind the smoke that stands in front of them.
## - zfight240 puts every painted mark below 0 in the drawing order, "so smoke, glass and other see-through things still draw over" it, but
##   it knows a mark by its quad. Marks joined into one mesh since (look46's rain streaks, g810's grime round the feet of props) kept their 2
##   and were painted over a fire's smoke in front of them, as if the smoke stood behind the wall. They go to -1, over the other marks.
## - The sky traffic's exhaust is one group round the whole level, so the engine takes its middle, on the plaza, for its distance. It counts
##   as PUFFS metres farther: behind the plaza's own fires, still in front of the big columns beyond the edge (125 m and less).
const Device := preload("res://scripts/device.gd")
const PUFFS := 30.0
static var ON := Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-g1031")
var L: Node
var _t := 0.0
var _left: Array = [3.0, 10.0, 25.0]      # s of game time: some marks come in late (g810 waits for the props to settle)
var _new := {}                            # the mark's material (its instance id) -> its copy at -1

func _process(dt: float) -> void:
	_t += dt
	if _t < _left[0]: return
	_left.pop_front()
	var n := 0
	for c in L.get_children():
		if String(c.name).begins_with("G810") and c is MeshInstance3D: n += _under(c)
		elif c.name in [&"Look46", &"Look52", &"Look64", &"Look68"]:
			for g in c.get_children(): if g is MeshInstance3D or g is MultiMeshInstance3D: n += _under(g)
	var tr := L.get_node_or_null("Panic/Traffic")
	if tr != null and tr.get("puffs") != null:
		for g in tr.get_children(): if g is MultiMeshInstance3D and g.multimesh == tr.puffs: g.sorting_offset = -PUFFS
	if OS.get_cmdline_user_args().has("--g1031-log"): print("[g1031] %d marks put under the smoke" % n)
	if _left.is_empty(): queue_free()

func _under(g: GeometryInstance3D) -> int:
	var me: Mesh = g.mesh if g is MeshInstance3D else (g.multimesh.mesh if g.multimesh != null else null)
	if me == null: return 0
	if g.material_override != null:
		if not _mark(g.material_override): return 0
		g.material_override = _low(g.material_override); return 1
	if g is MultiMeshInstance3D:
		if me.get_surface_count() != 1 or not _mark(me.surface_get_material(0)): return 0
		g.material_override = _low(me.surface_get_material(0)); return 1
	var n := 0
	for i in g.mesh.get_surface_count():
		var m: Material = (g as MeshInstance3D).get_active_material(i)
		if _mark(m): g.set_surface_override_material(i, _low(m)); n = 1
	return n

## painted on something: blended, no depth of its own, drawn after everything at 0
static func _mark(m: Material) -> bool:
	return m is StandardMaterial3D and m.render_priority > 0 and m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA \
		and m.blend_mode == BaseMaterial3D.BLEND_MODE_MIX and m.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED and not m.no_depth_test

func _low(m: Material) -> Material:
	var k := m.get_instance_id()
	if not _new.has(k): var c: Material = m.duplicate(); c.render_priority = -1; _new[k] = c
	return _new[k]
