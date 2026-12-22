extends Node
## o634 (2026-12-22): cheaper sun shadows for the garden's shrubs and tree crowns. `--no-o634` = off, `--o634-log` prints what it did.
## PC only (with shadow498). Their leaf clumps stand in 24 m squares already, but every clump cast all its leaf cards in every shadow
## step however far off. Here the shadow is cast by a mesh with far versions: half the cards, then a quarter, then an eighth, each
## card larger so the clump covers as much ground. Close up every card still casts, and what is drawn doesn't change at all.
## The cards sway and are cut out by the same material as before.
const CARD := 6                                  # corners of a leaf card in the clump meshes (gardens_look.gd clump_mesh)
## [every n-th card, first one, card size, edge length the engine compares with its detail setting (on the PC's 0.5 px at 1080p these start about 16, 32 and 64 m off)]
const STEPS := [[2, 1, 1.4, 0.007], [4, 1, 1.85, 0.015], [8, 1, 2.4, 0.03]]
static var ON := not OS.get_cmdline_user_args().has("--no-o634")
var log_on := OS.get_cmdline_user_args().has("--o634-log") or OS.get_cmdline_user_args().has("--o635-log")
var rows: Array = []             # [batch, its own shadow caster, that one's cast flag, the light caster]
var done := false
var stats := { batches = 0, pieces = 0, tris = 0, worst_ms = 0.0 }
var _t := 0.0
var _todo: Array = []
var _listed := false
var _mesh := {}                  # clump mesh id -> its shadow mesh, null: not made of cards

func _physics_process(dt: float) -> void:
	_t += dt
	if _t < 24.0: return
	if not _listed:
		for k in ["Pop222", "Pop493", "Draw506"]:           # they make the shadow twins this takes over
			var n := get_parent().get_node_or_null(k)
			if n != null and _t < 240.0 and (n._state != 3 if k == "Draw506" else n.is_processing()): return
		_listed = true
		_list()
		return
	var t0 := Time.get_ticks_usec()
	if not _todo.is_empty(): _take(instance_from_id(_todo.pop_back()) as MultiMeshInstance3D)
	else:
		done = true; set_physics_process(false)
		if log_on: print("[%s] %s" % [String(name).to_lower(), stats])
	stats.worst_ms = maxf(stats.worst_ms, (Time.get_ticks_usec() - t0) / 1000.0)

func _list() -> void:
	var h := get_parent().get_node_or_null("Spread_west/RoofGardens/LeafClumps")
	if h != null: for g in h.get_children(): if g is MultiMeshInstance3D: _todo.append(g.get_instance_id())

func _light(m: ArrayMesh) -> ArrayMesh: return light(m)

func _take(g: MultiMeshInstance3D) -> void:
	if g == null or not g.is_inside_tree() or g.multimesh == null: return
	var src: MultiMeshInstance3D = null
	for k in ["P222Shadow", "P493Shadow"]: if src == null: src = g.get_node_or_null(k) as MultiMeshInstance3D
	if src == null and g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON: src = g
	if src == null or src.multimesh == null: return
	var mm := src.multimesh; var m := g.multimesh.mesh as ArrayMesh      # (draw506's own copy may hold a joined mesh)
	if m == null or mm.visible_instance_count >= 0 or mm.buffer.is_empty() or mm.instance_count != g.multimesh.instance_count: return                   # (headless keeps no buffer)
	if not _mesh.has(m.get_instance_id()): _mesh[m.get_instance_id()] = _light(m)
	var far: ArrayMesh = _mesh[m.get_instance_id()]
	if far == null: return
	var m2 := MultiMesh.new(); m2.transform_format = mm.transform_format; m2.use_colors = mm.use_colors; m2.use_custom_data = mm.use_custom_data
	m2.mesh = far; m2.instance_count = mm.instance_count; m2.buffer = mm.buffer
	var n := MultiMeshInstance3D.new(); n.name = String(name) + "Shadow"; n.multimesh = m2; n.material_override = src.material_override
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	n.layers = src.layers; n.extra_cull_margin = src.extra_cull_margin                               # set before it enters the tree (pc-crash rule)
	n.visibility_range_end = src.visibility_range_end; n.visibility_range_end_margin = src.visibility_range_end_margin
	if src != g: n.transform = src.transform
	g.add_child(n)
	rows.append([g, src, src.cast_shadow, n])
	_cast(rows.back(), true)
	stats.batches += 1; stats.pieces += mm.instance_count; stats.tris += mm.instance_count * (m.surface_get_array_index_len(0) if m.surface_get_array_index_len(0) > 0 else m.surface_get_array_len(0)) / 3
	if log_on: print("[%s] %s x%d, %d corners" % [String(name).to_lower(), g.name, mm.instance_count, m.surface_get_array_len(0)])

## the clump mesh with far versions for its shadow, or null if it isn't one of the card clumps
static func light(m: ArrayMesh) -> ArrayMesh:
	if m.get_surface_count() != 1 or m.surface_get_array_index_len(0) > 0 or m.surface_get_array_len(0) % CARD != 0: return null
	var a := m.surface_get_arrays(0)
	for c in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_BONES]: if a[c] != null: return null
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var base := v.size(); var cards := base / CARD
	if cards < 24: return null
	var pick := PackedInt32Array()               # which corner each added one is a copy of
	var lods := {}
	for s: Array in STEPS:
		var ix := PackedInt32Array()
		for i in range(s[1], cards, s[0]):
			var mid := (v[i * CARD] + v[i * CARD + 2]) * 0.5       # corners 0 and 2 lie across from each other
			for k in CARD:
				ix.append(v.size()); pick.append(i * CARD + k)
				v.append(mid + (v[i * CARD + k] - mid) * float(s[2]))
		lods[s[3]] = ix
	a[Mesh.ARRAY_VERTEX] = v
	for c in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
		if a[c] == null: continue
		var x = a[c]
		for k in pick: x.append(x[k])
		a[c] = x
	if a[Mesh.ARRAY_TANGENT] != null:
		var t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
		for k in pick: t.append_array(t.slice(k * 4, k * 4 + 4))
		a[Mesh.ARRAY_TANGENT] = t
	a[Mesh.ARRAY_INDEX] = PackedInt32Array(range(base))
	var o := ArrayMesh.new(); o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods)
	o.custom_aabb = m.get_aabb()                 # the larger cards reach a little further; the batch mustn't touch more shadow steps for it
	return o

static func _cast(r: Array, light_on: bool) -> void:
	(r[3] as Node3D).visible = light_on
	if r[1] == r[0]: r[1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if light_on else r[2]
	else: r[1].visible = not light_on

## for the stills and the counts
func use(light_on: bool) -> void:
	for r in rows: _cast(r, light_on)
