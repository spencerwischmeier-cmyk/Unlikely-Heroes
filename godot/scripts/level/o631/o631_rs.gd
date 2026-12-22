extends RefCounted
## o694 (2026-12-22): looks of the passes that set a material on the RenderingServer only (img495, img496, img497, wet502). warm500's log
## reads the materials scripts see, so it missed them. Each pass tells() what it sets; `--warm500-log` then lists it as the log does.
static var _on := OS.get_cmdline_user_args().has("--warm500-log")
static var _told := {}
static var _t0 := 0

## `s`: the surface it is set on, -1 = all of them
static func tell(g: GeometryInstance3D, m: Material, s := -1) -> void:
	if not _on or m == null: return
	var W := load("res://scripts/level/warm500/warm500.gd")
	var me: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
	if me == null: return
	for i in me.get_surface_count():
		if s >= 0 and i != s: continue
		var k := "%s @%s" % [W.LOG.key(m), W.layout(me, i)]
		if _told.has(k): continue
		_told[k] = true
		print("[warm500] LATE %.1f s  %s  | server %s | %s" % [Time.get_ticks_msec() / 1000.0, k, g.name, g.get_parent().name])

# ------------------------------------------------------------------ behind the title
## The same looks worked out from the level as it stands after the build, by the passes' own functions, so that the warm-up draws the
## very shader objects they will use. For each piece: as it is, with pop222's fade, and merged by the batcher.
const I495 := preload("res://scripts/level/img495/img495.gd")
const I496 := preload("res://scripts/level/img496/img496.gd")
const I497 := preload("res://scripts/level/img497/img497.gd")
var _i495: Node
var _i496: Node
var _i497: Node
var _pop := false
var _ready := false
var _seen := {}
var _fades := {}
var _worlds := {}
var _line := ShaderMaterial.new()

func _find(w) -> void:
	_ready = true
	_line.shader = I495.LINE
	if I495.wanted("lines"): _i495 = w.L.get_node_or_null("Img495")
	if I496.wanted(): _i496 = w.L.get_node_or_null("Img496")
	if I497.wanted(): _i497 = w.L.get_node_or_null("Img497")
	_pop = w.L.get_node_or_null("Pop222") != null

func piece(w, g: GeometryInstance3D, me: Mesh) -> void:
	if not _ready: _find(w)
	if _i496 == null and _i495 == null or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return
	var fades: bool = _pop and g.visibility_range_end * w.WIDEN >= w.POP.MIN_END and g.visibility_range_begin <= 0.0
	var thin := g is MultiMeshInstance3D and (me is BoxMesh or me is CylinderMesh or me is CapsuleMesh) and I495._thin(g, me.get_aabb()) > 0
	if _i495 != null and g is MeshInstance3D and I495.CABLES.has(String(g.name)): _cable(w, g, me, fades)
	var path := ""
	for s in me.get_surface_count():
		var m: Material = g.material_override
		if m == null: m = (g as MeshInstance3D).get_active_material(s) if g is MeshInstance3D else me.surface_get_material(s)
		if m == null: continue
		var lay: String = w.layout(me, s)
		if thin and s == 0: for v: Material in _versions(m, fades): _thin(w, v, me, lay)
		var b := m as StandardMaterial3D
		if b == null or _i496 == null or b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or b.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL: continue
		var k := [m.get_instance_id(), lay, g.get_parent().get_instance_id(), fades, thin]
		if _seen.has(k): continue
		_seen[k] = true
		if path == "": path = _where("/" + str(w.L.get_path_to(g)))
		if _picked(b, path): _crisp(w, b, fades, lay, thin)
		if g is MeshInstance3D:                    # the batcher's version: other mapping, other node
			if _picked(b, "/StaticBatches"): _crisp(w, _world(b) if _odd(b) == "object triplanar" else b, fades, w.PRIM if not b.vertex_color_use_as_albedo else w.O631.TINTED, false)

## of a node's path only the parts img496 asks about, so that one answer serves many pieces
var _names := []
func _where(path: String) -> String:
	if _names.is_empty(): for e: Dictionary in I496.SETS.values(): for u: String in String(e.get("under", "")).split("|", false): if not _names.has("/" + u): _names.append("/" + u)
	var out := ""
	for u: String in _names: if path.contains(u): out += u
	return out

var _picks := {}
func _picked(b: StandardMaterial3D, path: String) -> bool:
	var k := [b.get_instance_id(), path]
	if not _picks.has(k): _picks[k] = I496.pick(b, path) != ""
	return _picks[k]

func _crisp(w, b: StandardMaterial3D, fades: bool, lay: String, thin: bool) -> void:
	if _odd(b) != "": return
	var k := [lay, thin, fades, b.vertex_color_use_as_albedo, b.uv1_triplanar, b.cull_mode, b.distance_fade_mode, b.next_pass != null]      # what plain() goes by
	if _seen.has(k): return
	_seen[k] = true
	for v: StandardMaterial3D in _versions(b, fades):
		w._want(_i496.plain(v, null), null, lay)
		if thin: w._want(_i496.plain(v, _line), null, lay)

var _odds := {}
func _odd(b: StandardMaterial3D) -> String:
	var id := b.get_instance_id()
	if not _odds.has(id): _odds[id] = I496.odd(b)
	return _odds[id]

## img495's line shader, and what img497 holds when that one can't
func _thin(w, v: Material, me: Mesh, lay: String) -> void:
	if _i495 == null: return
	var k := "thin %d@%s" % [v.get_instance_id(), lay]
	if _seen.has(k): return
	_seen[k] = true
	var m: ShaderMaterial = I495.thin_copy(v, me.get_aabb()) if v is StandardMaterial3D else null
	if m == null and _i497 != null: m = _i497._held_copy(v, me.get_aabb())
	if m != null: w._want(m, null, lay)

func _cable(w, g: MeshInstance3D, me: Mesh, fades: bool) -> void:
	if me.get_surface_count() != 1: return
	var tube := I495._tube_r(me)
	var src: Material = g.material_override if g.material_override != null else me.surface_get_material(0)
	if tube <= 0.0 or src == null: return
	for v: Material in _versions(src, fades):
		var m: ShaderMaterial = _i495._cable_copy(v, tube) if v is ShaderMaterial else I495.thin_copy(v as StandardMaterial3D, me.get_aabb(), tube)
		if m != null: w._want(m, null, w.layout(me, 0))

## as it is, and as pop222 fades it
func _versions(m: Material, fades: bool) -> Array:
	var b := m as StandardMaterial3D
	if not fades or b == null or b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or b.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED or b.emission_enabled or b.next_pass != null: return [m]
	var id := b.get_instance_id()
	if not _fades.has(id):
		var d := b.duplicate() as StandardMaterial3D
		d.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		d.distance_fade_min_distance = 200.0; d.distance_fade_max_distance = 100.0
		_fades[id] = d
	return [m, _fades[id]]

func _world(b: StandardMaterial3D) -> StandardMaterial3D:
	if not b.uv1_triplanar or b.uv1_world_triplanar: return b
	var id := b.get_instance_id()
	if not _worlds.has(id):
		_worlds[id] = b.duplicate(); _worlds[id].uv1_world_triplanar = true
	return _worlds[id]

## the walk leaves the sky out: img497's lines and gulls there
func last(w) -> void:
	var wet := load("res://scripts/level/wet502/wet502.gd")      # its puddles, near a minute in
	if wet.ON and w.L.get_node_or_null("Wet502") != null:
		var c := ShaderMaterial.new(); c.shader = wet.SHADER; w._want(c, null, w.PRIM)
	if _i497 == null or _i495 == null: return
	for n: String in I497.FAR:
		var f: Node = w.L.get_node_or_null(n)
		if f == null: continue
		for g: MultiMeshInstance3D in f.find_children("*", "MultiMeshInstance3D", true, false):
			var me: Mesh = g.multimesh.mesh if g.multimesh else null
			if me == null: continue
			var src: Material = g.material_override if g.material_override else me.surface_get_material(0)
			if src is ShaderMaterial and src.shader and src.shader.code.contains(I497.BIRD_SIG): w._want(_i497._bird(src), null, w.layout(me, 0))
			elif src is StandardMaterial3D and (me is BoxMesh or me is CylinderMesh or me is CapsuleMesh) and I495._thin(g, me.get_aabb()) > 0: _thin(w, src, me, w.layout(me, 0))
