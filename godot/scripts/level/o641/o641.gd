extends "res://scripts/level/pop493/pop493.gd"
## o641 (`--no-o641` leaves it out; PC, Forward+ like pop222): the wide groups pop222 and pop493 leave without a fade. Their material can't take
## pop222's dither (a shader of its own, glow) or the group is wider than pop222 allows, so they vanished in one frame, 73 m away or more.
##   groups      get the engine's own fade as pop493 gives it: no material changes, over pop222's fade length to either side of the cut-off. One that
##               casts a shadow leaves that to a shadows-only twin. Flat marks on the floor are left alone.
##   arena gate  the arch, its pylons and lamp strips stopped at 256 m while the gear behind them has no limit. Now they have none either.
## Runs once, after zone585 (it splits only groups without a fade) and draw506. `--o641-log` prints what it changed.
const O641_HALF := 12.0          # m: half a group's box across (o632_probe's list starts there)
const FLAT := 0.045              # m: a piece no thicker, and wider than RAIL, is a mark on the floor or on a wall
const RAIL := 0.25               # m: narrow as well is a ladder, rail, slat or cable
const GATE := ["st_arch", "st_pylon", "st_haz", "st_cap", "arch_haz", "brace", "glow_amber"]
static var ON641 := not OS.get_cmdline_user_args().has("--no-o641")
var gate := 0
var done := false
var _log641 := OS.get_cmdline_user_args().has("--o641-log")

func _process(dt: float) -> void:
	_t += dt
	if _stack.is_empty():
		if _t < 20.0: return
		var z: Node = L.get_node_or_null("Zone585"); var d: Node = L.get_node_or_null("Draw506")
		if _t < 240.0 and ((z != null and not z.done) or (d != null and d._state != 3)): return
		var k: Node = L.get_node_or_null("Look52")
		if k: for key: String in GATE: _open(k.get_node_or_null("L52_" + key) as GeometryInstance3D)
		_stack.append(L.get_instance_id())
		return
	for i in 400:
		if _stack.is_empty(): break
		var n := instance_from_id(_stack.pop_back()) as Node
		if n == null or n.name == "SkyWorld" or n.name == "Traffic" or n is Label3D or String(n.name).begins_with("Sign"): continue
		for c in n.get_children(): _stack.append(c.get_instance_id())
		if n is MeshInstance3D or n is MultiMeshInstance3D: _fade641(n)
	if _stack.is_empty():
		if _log641: print("[o641] fade on %d groups (%d shadow twins), gate pieces %d" % [n_fade, n_twin, gate])
		done = true; set_process(false)

func _open(g: GeometryInstance3D) -> void:
	if g == null: return
	g.visibility_range_end = 0.0; gate += 1
	for c in g.get_children(): if c is GeometryInstance3D: c.visibility_range_end = 0.0      # its shadow twin

func _fade641(g: GeometryInstance3D) -> void:
	var end := g.visibility_range_end
	if end < MIN_END or g.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED or g.visibility_range_begin > 0.0 or not g.visibility_parent.is_empty(): return
	if g.has_meta(&"pop222") or g.has_meta(&"pop493") or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return
	if (g.global_transform * g.get_aabb()).size.length() * 0.5 < O641_HALF: return
	var m: Mesh = null
	if g is MeshInstance3D: m = (g as MeshInstance3D).mesh
	elif (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.visible_instance_count != 0: m = (g as MultiMeshInstance3D).multimesh.mesh
	if m == null or _flat(g, m): return
	if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and _casts(g): _twin(g)
	g.visibility_range_end_margin = maxf(g.visibility_range_end_margin, P222.fade_len(end))
	g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	g.set_meta(&"pop493", true); n_fade += 1
	if _log641: print("[o641] %s end %.0f" % [L.get_path_to(g), end])

## every copy thinner than FLAT in one direction (the strips and marks are unit boxes and quads, scaled)
func _flat(g: GeometryInstance3D, m: Mesh) -> bool:
	var s := m.get_aabb().size
	if g is MeshInstance3D: return _mark(s * g.global_transform.basis.get_scale())
	var mm := (g as MultiMeshInstance3D).multimesh; var n := mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count
	for i in n:
		var q := s * (mm.get_instance_transform(i).basis.get_scale() * g.global_transform.basis.get_scale())
		if not _mark(q): return false
	return true

func _mark(q: Vector3) -> bool:
	var a := [q.x, q.y, q.z]; a.sort()
	return a[0] < FLAT and a[1] > RAIL
