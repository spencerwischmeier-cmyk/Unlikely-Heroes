extends "res://scripts/level/o634/o634.gd"
## o635 (2026-12-22): cheaper sun shadows for leaf603's leaf balls (clipped bushes, the terrace trees' crowns). `--no-o635` = off,
## `--o635-log` prints what it did. PC only (with shadow498). Idle where leaf603 or leaf611 is off.
## A ball cast its shadow with everything it is drawn with: folded leaves, their insides and the shaded leaves under them, up to
## 3,200 triangles. Right next to a ball that stays, because the leaves shade each other there. From about 10 m only the outline
## counts: the core and one flat leaf with the same rim each cast it, then narrow leaves, then every third one, then the core alone.
## What is drawn doesn't change.
static var ON5 := not OS.get_cmdline_user_args().has("--no-o635")
const SLICE := 400               # nodes looked at a tick
var _walk: Array = []

func _list() -> void: _walk.append(get_parent().get_instance_id())

func _physics_process(dt: float) -> void:
	if _walk.is_empty(): super(dt); return
	_t += dt
	var t0 := Time.get_ticks_usec(); var k := 0
	while k < SLICE and not _walk.is_empty():
		k += 1
		var n := instance_from_id(_walk.pop_back()) as Node
		if n == null: continue
		for c in n.get_children(): _walk.append(c.get_instance_id())
		var g := n as MultiMeshInstance3D
		if g != null and g.multimesh != null and g.multimesh.mesh != null and g.multimesh.mesh.has_meta("leaf611"): _todo.append(g.get_instance_id())
	stats.worst_ms = maxf(stats.worst_ms, (Time.get_ticks_usec() - t0) / 1000.0)

## the ball for its shadow: the corners stay, only the lists of triangles change (g642.gd steps() has their order)
func _light(m: ArrayMesh) -> ArrayMesh:
	var own: Dictionary = m.get_meta("leaf611", {})
	if m.get_surface_count() != 1 or not own.has(0.05) or not own.has(0.1): return null
	var flat: PackedInt32Array = own[0.05]; var thin: PackedInt32Array = own[0.1]      # core + 4 and + 2 triangles a leaf
	var leaves := (flat.size() - thin.size()) / 6; var core := thin.size() - leaves * 6
	if leaves <= 0 or core <= 0: return null
	var third := thin.slice(0, core)
	for i in range(0, leaves, 3): third.append_array(thin.slice(core + i * 6, core + i * 6 + 6))
	var a := []; a.resize(Mesh.ARRAY_MAX)
	var was := m.surface_get_arrays(0)
	a[Mesh.ARRAY_VERTEX] = was[Mesh.ARRAY_VERTEX]; a[Mesh.ARRAY_INDEX] = was[Mesh.ARRAY_INDEX]
	var o := ArrayMesh.new()
	o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], { 0.005: flat, 0.015: thin, 0.04: third, 0.08: thin.slice(0, core) })
	o.custom_aabb = m.get_aabb()
	return o
