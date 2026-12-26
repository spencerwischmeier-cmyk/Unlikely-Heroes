extends Node
## draw498: the sun shadows of the PC tier's small still pieces drawn in groups. `--no-draw498` turns it off,
## `--draw498-log` prints what it did. Forward+ before/after test scene: manager/draw498/scene/.
##
## The shadow pass drew more than the picture itself in most areas (4,300-8,100 draws a view), most of it little
## boxes and cylinders one by one: pop222's shadows-only stand-ins (a piece that dithers away with distance has
## a child with its old material that casts for it), and pieces that cast for themselves. A shadow has no colour,
## so their materials don't matter (all are opaque, unfaded StandardMaterial3Ds; only the cull mode counts): the primitive
## meshes among them cast from one mesh per cell, cull mode and layers instead, positions only.
##
## Nothing has to promise that a piece stays still. Each piece has a stand-in child (pop222's own, or an empty Node3D
## under a piece that cast for itself) that reports (draw498_twin.gd):
##   - moved: its triangles are folded away in the batch and the piece casts as before, for good;
##   - hidden or removed: its triangles are folded away until it shows again.
## The batch's vertex shader keeps two per-piece rules exact, from the player's camera (also in the shadow pass):
##   - a piece's shadow ends at the piece's own draw distance, measured to its own centre;
##   - aa280 holds thin lines at least a pixel wide by scaling them with distance; their shadows widen with them.
## pop222's stand-ins keep their `mesh`: only the renderer's instance is emptied, because other scripts read the meshes they
## find under a piece (cam187 traces rays through them). They carry the meta `draw498`.
## draw504 (`--no-draw504`): pieces with the level's own surface shaders too (painted steel, floor slabs, garden surfaces),
## if the shader neither moves the surface nor cuts holes in it (read from its code). pop222's dithering copies of them dither
## their shadow away as well; those go in batches of their own that do the same, dot for dot.
## draw505 (`--no-draw505`): the batcher's merged level pieces (StaticBatches, about 540, one per material and cell) too. Their
## positions are kept back when they are made (keep()), corners shared, and dropped once read.
## Left alone: other meshes that live only on the renderer's side (reading them back would stall it mid-play), and any batch
## of more than KEEP_VERTS points (49 of them hold two thirds of all points: little to win, a lot of memory).
## o628 (`--no-o628`): small meshes made in code too (the close-up shape layers): read a few a frame once the rest is sorted (level/o628/o628.gd).
const T := preload("res://scripts/level/draw498/draw498_twin.gd")
const O628 := preload("res://scripts/level/o628/o628.gd")
const O894 := preload("res://scripts/level/o894/shade894.gd")      # o894: lighter versions for further off
static var ON := not OS.get_cmdline_user_args().has("--no-draw498")
static var ON504 := not OS.get_cmdline_user_args().has("--no-draw504")
const BIG := 40.0                # draw504: a floor slab longer than this stays on its own (its batch would reach into every cascade)
static var ON505 := ON and not OS.get_cmdline_user_args().has("--no-draw505")
const KEEP_VERTS := 8000
const BIG_BATCH := 80.0
static var kept := {}            # Mesh -> [points, indices], from the batcher until they are read here
static var _live := 0            # the instance they are for (none on phones and the web)
const SLICE_US := 1500
const MIN_GROUP := 3
const WATCH := 3.0               # seconds between listing the pieces and merging them: one that moved meanwhile is a mover, left alone
const MAX_VERTS := 60000
const CELL := 32.0
const FAR := 1.0e6               # "no draw distance"
const SHADER := """shader_type spatial;
render_mode cull_back;
#define DITHER 0
#if DITHER
varying float cam_d;
varying flat vec2 fade;
#endif
uniform float px_k = 0.0;        // aa280: metres per pixel per metre of distance
void vertex() {
	// CUSTOM0: the piece's middle, a thin line's thickness (0: not a line). CUSTOM1: a line's half length along its axis, the draw distance
	vec3 o = (MODEL_MATRIX * vec4(CUSTOM0.xyz, 1.0)).xyz;      // (the batch itself is never turned or scaled)
	vec3 cam = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	if (distance(cam, o) > CUSTOM1.w) {
		VERTEX = CUSTOM0.xyz;                                  // past its draw distance: folded to a point
	} else if (CUSTOM0.w > 0.0) {
		vec3 h = CUSTOM1.xyz;
		vec3 q = o + h * clamp(dot(cam - o, h) / dot(h, h), -1.0, 1.0);
		float f = clamp(px_k * distance(cam, q) / CUSTOM0.w, 1.0, 8.0);
		vec3 v = VERTEX - CUSTOM0.xyz;
		vec3 along = h * (dot(v, h) / dot(h, h));
		VERTEX = CUSTOM0.xyz + along + (v - along) * f;
	}
#if DITHER
	fade = UV;                                                 // where it dithers away, as in pop222's copy of its shader
	cam_d = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, cam);
#endif
}
void fragment() {
#if DITHER
	if (fade.y > 0.0 && cam_d > fade.x) {
		float k = clamp((fade.y - cam_d) / max(0.01, fade.y - fade.x), 0.0, 1.0);
		if (fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) > k) discard;
	}
#endif
}
"""

var twins: Array[int] = []       # instance ids, filled by pop222 as it makes them
var casters: Array[int] = []     # pieces pop222 left casting for themselves
var _log := OS.get_cmdline_user_args().has("--draw498-log")
var _t := 0.0
var _state := 0                  # 0 wait for pop222 and aa280, 1 sort into cells, 2 build, 3 on duty
var _i := 0
var _lines := {}                 # aa280's pieces: instance id -> its entry [node, base scale, thin axes, thickness, half length, long axis]
var _mats := {}                  # cull mode -> ShaderMaterial
var _aa: Node
var _k := -1.0
var _cells := {}                 # key -> Array of pieces (or their stand-ins)
var _jobs: Array = []
var rows: Array = []             # see R_*
enum { R_TWIN, R_BATCH, R_FIRST, R_POS, R_XF, R_SHOWN, R_FREE, R_LINE, R_SELF }
var _dirty: Array[int] = []
var skipped := {}
var n_batches := 0
var n_moved := 0
var n_kept := 0                  # draw505: batcher pieces taken in, and their points
var v_kept := 0
var _worst := 0                  # longest building frame, us

func _ready() -> void:
	_live = get_instance_id()
	process_priority = 1000      # after everything that hides or moves pieces this frame

func _process(dt: float) -> void:
	match _state:
		0:
			_t += dt
			if _t < 5.0: return
			var p := get_parent().get_node_or_null("Pop222")
			if p == null: set_process(false); return
			var a := get_parent().get_node_or_null("Aa280")
			if p.is_processing() or (a != null and not a._stack.is_empty()): return
			if a != null:
				for e in a._lines:
					if is_instance_valid(e[0]): _lines[(e[0] as Node).get_instance_id()] = e
			_aa = a
			twins.append_array(casters); casters.clear()
			_state = 1
			_weld_jobs = kept.values()
			if not _weld_jobs.is_empty(): _weld_id = WorkerThreadPool.add_group_task(preload("res://scripts/level/f1148/f1148.gd").first(&"draw498", _weld), _weld_jobs.size(), -1, false, "draw498")
		1:
			if _weld_id >= 0:
				if not WorkerThreadPool.is_group_task_completed(_weld_id): return
				WorkerThreadPool.wait_for_group_task_completion(_weld_id); _weld_id = -1; _weld_jobs.clear()
			_sort()
		4: _fetch()
		2:
			_t += dt
			if _t < WATCH: return
			var t0 := Time.get_ticks_usec()
			while _state == 2 and Time.get_ticks_usec() - t0 < SLICE_US and (_shade_id < 0 or WorkerThreadPool.is_task_completed(_shade_id)): _build()
			_worst = maxi(_worst, Time.get_ticks_usec() - t0)
			_follow(); _flush()
		3: _follow(); _flush()

## o628: pieces with a small mesh made in code: which, and how often each mesh is used; then the meshes left to read
var _later: Array[int] = []
var _uses := {}                  # Mesh -> pieces
var _own := {}                   # Mesh -> true: read here (it may serve several pieces)
var _reads: Array = []
var n_own := 0
var _raw: Array = []
func _fetch() -> void:
	var t0 := Time.get_ticks_usec()
	for k in O628.A_FRAME:
		if _reads.is_empty() or (k > 0 and Time.get_ticks_usec() - t0 > 700): break
		var m: ArrayMesh = _reads.pop_back()
		var e := O628.read(m)
		if not e.is_empty(): kept[m] = e; _own[m] = true; _weld_jobs.append(e)
	_worst_read = maxi(_worst_read, Time.get_ticks_usec() - t0)
	if not _reads.is_empty(): return
	if not _weld_jobs.is_empty(): _weld_id = WorkerThreadPool.add_group_task(preload("res://scripts/level/f1148/f1148.gd").first(&"draw498", _weld), _weld_jobs.size(), -1, false, "draw498")
	twins = _later; _later = []; _i = 0
	_state = 1
var _worst_read := 0

func _skip(why: String, n := 1) -> void:
	skipped[why] = int(skipped.get(why, 0)) + n

func _sort() -> void:
	var t0 := Time.get_ticks_usec()
	while _i < twins.size():
		if Time.get_ticks_usec() - t0 > SLICE_US: return
		var t := instance_from_id(twins[_i]) as MeshInstance3D
		_i += 1
		if t == null or not t.is_inside_tree(): _skip("gone"); continue
		if not (t.mesh is PrimitiveMesh) and not kept.has(t.mesh):
			if _own.is_empty() and O628.takes(t): _later.append(twins[_i - 1]); _uses[t.mesh] = int(_uses.get(t.mesh, 0)) + 1
			else: _skip("array mesh")
			continue
		if t.get_script() != null or t.skin != null: _skip("scripted"); continue
		if t.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and (t.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
			or t.visibility_range_begin > 0.0 or not t.visibility_parent.is_empty() or t.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED):
			_skip("casts another way"); continue
		var m := t.get_active_material(0)
		var cull := int(BaseMaterial3D.CULL_BACK)
		if m is ShaderMaterial and ON504:
			var how := _plain(m as ShaderMaterial)
			if how < 0 or t.material_overlay != null: _skip("material"); continue
			if (t.global_transform.basis.get_scale() * t.mesh.get_aabb().size).length() > (BIG if t.mesh is PrimitiveMesh else BIG_BATCH): _skip("big slab"); continue
			cull = how
		elif m != null:
			if not (m is StandardMaterial3D): _skip("material"); continue
			var s := m as StandardMaterial3D
			if s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or s.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED \
				or s.grow or s.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or s.no_depth_test: _skip("material"); continue
			cull = s.cull_mode
		if t.mesh.get_surface_count() > 1 and not _alike(t, cull): _skip("material"); continue
		var c := (t.global_transform * t.mesh.get_aabb().get_center() / CELL).floor()
		var k := [c, cull, t.layers]
		if not _cells.has(k): _cells[k] = []
		_cells[k].append([t, t.global_transform])
	if not _later.is_empty() and _own.is_empty():             # o628: a second round with these, once their meshes are read
		for m: ArrayMesh in _uses:
			if int(_uses[m]) * O628.points(m) <= O628.MAX_ALL: _reads.append(m)
		_own[null] = true
		_state = 4
		return
	for k in _cells:
		if _cells[k].size() >= MIN_GROUP: _jobs.append(k)
		else: _skip("few in cell", _cells[k].size())
	_t = 0.0
	_state = 2

## o628: every surface's shadow is just the mesh's own shape, with the first one's cull mode
func _alike(t: MeshInstance3D, cull: int) -> bool:
	for i in t.mesh.get_surface_count():
		var m := t.get_active_material(i)
		if m == null:
			if cull != 0: return false
		elif D506._cull(m) != cull: return false
	return true
const D506 := preload("res://scripts/level/draw506/draw506.gd")

## draw504: a surface shader whose shadow is just the mesh's own shape: its cull mode (+ DITHERS if it is one of pop222's
## dithering copies), else -1. Read once per shader.
const DITHERS := 10
var _shaders := {}               # Shader -> as above
func _plain(m: ShaderMaterial) -> int:
	if m.shader == null or m.next_pass != null: return -1
	if not _shaders.has(m.shader): _shaders[m.shader] = plain_code(m.shader.code)
	return _shaders[m.shader]

static func plain_code(code: String) -> int:
	var c := RegEx.create_from_string("//[^\n]*|/\\*[\\s\\S]*?\\*/").sub(code, "", true)
	# (ALPHA, holes, moved vertices, pictures of its own depth, other passes, code from elsewhere)
	if RegEx.create_from_string("\\b(ALPHA\\w*|DEPTH|POSITION|PROJECTION_MATRIX|skip_vertex_transform|world_vertex_coords|shadows_disabled|shadow_to_opacity|depth_test_disabled|depth_draw_never|blend_add|blend_sub|blend_mul|IN_SHADOW_PASS)\\b|#include").search(c) != null: return -1
	if RegEx.create_from_string("\\bVERTEX(\\.\\w+)?\\s*[-+*/]?=[^=]|\\bMODEL(VIEW)?_MATRIX\\s*[-+*/]?=[^=]").search(c) != null: return -1
	var cull := 1 if c.contains("cull_front") else (2 if c.contains("cull_disabled") else 0)
	match c.count("discard"):
		0: return cull
		1: return cull + DITHERS if c.contains("p222_k) discard;") else -1
	return -1

## one small step: a piece read into the batch being made, that batch put up, or one of its pieces told to stop casting
## (until then it casts twice, which looks the same)
func _build() -> void:
	if not _made.is_empty():
		_hand_over(_made.pop_back())
		return
	if _todo.is_empty() and _verts.is_empty():
		if _jobs.is_empty():
			_state = 3
			_cells.clear(); _lines.clear(); twins.clear(); kept.clear(); _uses.clear()
			if _log: print("[draw498] %d pieces cast from %d batches, longest building frame %.1f ms; %d of them merged level pieces, %d small meshes made in code (%d read, longest frame %.1f ms), together %d points; left alone %s" % [rows.size(), n_batches, _worst / 1000.0, n_kept, n_own, _own.size() - 1, _worst_read / 1000.0, v_kept, skipped])
			return
		_key = _jobs.pop_back()
		_todo = _cells[_key]
		_org = (_key[0] as Vector3 + Vector3.ONE * 0.5) * CELL
		_mesh = ArrayMesh.new()
		_end = 0.0
	if _todo.is_empty() or _verts.size() > MAX_VERTS:
		_todo = []
		if _shade_id >= 0: WorkerThreadPool.wait_for_task_completion(_shade_id); _shade_id = -1
		elif O894.ON and not _shade.is_empty(): _shade_id = WorkerThreadPool.add_task(O894.build.bind(_shade, _far), false, "o894"); return
		_put_up()
	else:
		_read(_todo.pop_back())

var _shade: Array = []           # o894: the pieces as they came, their lighter versions, and the task that makes them
var _far := {}
var _shade_id := -1
var _made: Array[int] = []       # rows of the batch just put up, not handed over yet
var _new: Array[int] = []        # rows of the batch being made
var _todo: Array = []
var _key: Array = []
var _org := Vector3.ZERO
var _mesh: ArrayMesh
var _end := 0.0
var _verts := PackedVector3Array()
var _ix := PackedInt32Array()
var _c0 := PackedFloat32Array()
var _c1 := PackedFloat32Array()
var _uv := PackedVector2Array()  # dithering pieces: from, to (metres)

func _read(c: Array) -> void:
	var t = c[0]
	if not is_instance_valid(t) or not (t as Node).is_inside_tree(): return
	var own_shadow: bool = t.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var piece: Node3D = t if own_shadow else t.get_parent()
	var line: bool = _lines.has(piece.get_instance_id())
	if not still(t.global_transform, c[1], line): _skip("moves"); return
	var src: PackedVector3Array
	var si := PackedInt32Array()
	if t.mesh is PrimitiveMesh:
		var arr := (t.mesh as PrimitiveMesh).get_mesh_arrays()
		src = arr[Mesh.ARRAY_VERTEX]
		if arr[Mesh.ARRAY_INDEX] != null: si = arr[Mesh.ARRAY_INDEX]
	else:
		if not kept.has(t.mesh): _skip("mesh changed"); return
		src = kept[t.mesh][0]; si = kept[t.mesh][1]
		if _own.has(t.mesh): n_own += 1; si = si.duplicate()  # (may serve another piece; the indices are changed below)
		else: kept.erase(t.mesh); n_kept += 1
		v_kept += src.size()
	if si.is_empty(): _skip("no index"); return
	var xf: Transform3D = t.global_transform
	var d: float = t.visibility_range_end if t.visibility_range_end > 0.0 else FAR
	_end = maxf(_end, d)
	var mid: Vector3 = xf * t.mesh.get_aabb().get_center() - _org
	var thin := 0.0
	var h := Vector3.UP
	if line:                                                  # as aa280 found it, before any widening
		var e: Array = _lines[piece.get_instance_id()]
		xf.basis = xf.basis * Basis.from_scale((e[1] as Vector3) / piece.scale)
		h = (xf.basis * (e[5] as Vector3)).normalized() * float(e[4])
		thin = e[3]
		mid = xf.origin - _org
	var pos := Transform3D(xf.basis, xf.origin - _org) * src
	_c0.append_array(_times([mid.x, mid.y, mid.z, thin], src.size()))
	_c1.append_array(_times([h.x, h.y, h.z, d], src.size()))
	if int(_key[1]) >= DITHERS:
		var f = (t.get_active_material(0) as ShaderMaterial).get_shader_parameter("p222_fade")
		var uv := PackedVector2Array(); uv.resize(src.size()); uv.fill(f if f is Vector2 else Vector2(0.0, -1.0))
		_uv.append_array(uv)
	var base := _verts.size()
	if O894.ON: _shade.append([t.mesh.get_instance_id(), src, si.duplicate(), base, maxf(maxf(xf.basis.x.length(), xf.basis.y.length()), xf.basis.z.length()), xf.basis.determinant() < 0.0, line])
	if xf.basis.determinant() < 0.0: si.reverse()             # mirrored: keep the same side facing out
	for j in si.size(): si[j] += base
	_ix.append_array(si)
	_verts.append_array(pos)
	_new.append(rows.size())
	rows.append([t, _mesh, base, pos, xf, true, false, line, own_shadow])

## the four values, n times over
static func _times(v: Array, n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array(v)
	while out.size() < n * 4: out.append_array(out.duplicate())
	out.resize(n * 4)
	return out

func _put_up() -> void:
	_shade = []
	if _new.is_empty(): return
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = _verts
	out[Mesh.ARRAY_INDEX] = _ix
	out[Mesh.ARRAY_CUSTOM0] = _c0
	out[Mesh.ARRAY_CUSTOM1] = _c1
	if not _uv.is_empty(): out[Mesh.ARRAY_TEX_UV] = _uv
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], _far,
		(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	_mesh.surface_set_material(0, _material(_key[1]))
	var mi := MeshInstance3D.new()
	mi.name = "Shadow498_%d" % n_batches
	mi.mesh = _mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.layers = _key[2]                                       # set before it enters the tree (pc-crash rule)
	mi.extra_cull_margin = 0.5                                # widened lines
	if _end < FAR: mi.visibility_range_end = _end + CELL * 1.75   # past every piece's own distance, wherever the batch's middle is
	mi.position = _org
	add_child(mi)
	n_batches += 1
	_far = {}
	_made = _new
	_new = []
	_verts = PackedVector3Array(); _ix = PackedInt32Array(); _c0 = PackedFloat32Array(); _c1 = PackedFloat32Array(); _uv = PackedVector2Array()

func _hand_over(r: int) -> void:
	_dirty.append(r)                                          # one look at it, in case it changed state unseen
	if not is_instance_valid(rows[r][R_TWIN]): return
	var t: Node3D = rows[r][R_TWIN]
	if rows[r][R_SELF]:                                       # a piece that cast for itself: gets a stand-in of its own
		var g: MeshInstance3D = t
		t = Node3D.new()
		t.name = "P222Shadow"                                 # (shadow253 leaves pieces with one alone)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(t)
		rows[r][R_TWIN] = t
	else:
		RenderingServer.instance_set_base((t as MeshInstance3D).get_instance(), RID())
		t.set_meta(&"draw498", true)
	t.set_script(T)
	t.set("own", self); t.set("idx", r)
	t.set_notify_transform(true)

static func text(cull: int) -> String:
	var c := SHADER.replace("cull_back", ["cull_back", "cull_front", "cull_disabled"][cull % DITHERS])
	return c.replace("#define DITHER 0", "#define DITHER 1") if cull >= DITHERS else c

func _material(cull: int) -> ShaderMaterial:
	if not _mats.has(cull):
		var sh: Shader = preload("res://scripts/level/o618/once618.gd").of(text(cull))      # (o631 has drawn it behind the title)
		var m := ShaderMaterial.new(); m.shader = sh
		m.set_shader_parameter("px_k", maxf(_k, 0.0))
		_mats[cull] = m
	return _mats[cull]

## a mesh made from arrays the maker has at hand: its points and indices, corners shared (a shadow has no normals or UVs)
static func keep(m: ArrayMesh, arrays: Array) -> void:
	if _live == 0 or not ON505 or arrays[Mesh.ARRAY_INDEX] == null or (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > KEEP_VERTS or m.get_surface_count() != 1: return
	kept[m] = [arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_INDEX]]

## on a worker thread: points at the same place become one (a box: 24 -> 8)
var _weld_id := -1
var _weld_jobs: Array = []
func _weld(i: int) -> void:
	var e: Array = _weld_jobs[i]
	var o := weld(e[0], e[1])
	e[0] = o[Mesh.ARRAY_VERTEX]; e[1] = o[Mesh.ARRAY_INDEX]

## mesh arrays with these points and indices only, points at the same place made one
static func weld(v: PackedVector3Array, ix: PackedInt32Array) -> Array:
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_INDEX] = ix
	var st := SurfaceTool.new()
	st.create_from_arrays(a); st.deindex(); st.index()
	var o := st.commit_to_arrays()
	return o if o[Mesh.ARRAY_INDEX] != null else a

func _exit_tree() -> void:
	if _weld_id >= 0: WorkerThreadPool.wait_for_group_task_completion(_weld_id); _weld_id = -1
	if _shade_id >= 0: WorkerThreadPool.wait_for_task_completion(_shade_id); _shade_id = -1
	if _live == get_instance_id(): _live = 0; kept.clear()

## the widening follows the lens and the window like aa280's
func _follow() -> void:
	if not is_instance_valid(_aa) or is_equal_approx(_k, _aa.px_k): return
	_k = _aa.px_k
	for m: ShaderMaterial in _mats.values(): m.set_shader_parameter("px_k", _k)

## same place and facing (a line's thickness is aa280's business)
static func still(a: Transform3D, b: Transform3D, line: bool) -> bool:
	if not line: return a.is_equal_approx(b)
	return a.origin.is_equal_approx(b.origin) and a.basis.orthonormalized().is_equal_approx(b.basis.orthonormalized())

## a stand-in's piece moved, was hidden, shown or removed
func stir(r: int) -> void:
	_dirty.append(r)

func _flush() -> void:
	if _dirty.is_empty(): return
	var d := _dirty
	_dirty = []
	for r in d:
		var e: Array = rows[r]
		if e[R_FREE]: continue
		var gone: bool = not is_instance_valid(e[R_TWIN]) or not (e[R_TWIN] as Node).is_inside_tree()
		if not gone and not still((e[R_TWIN] as Node3D).global_transform, e[R_XF], e[R_LINE]):
			var t: Node3D = e[R_TWIN]
			t.set_notify_transform(false)
			t.set("idx", -1)
			if e[R_SELF]: (t.get_parent() as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			else: _draw_again(t as MeshInstance3D)
			_fold(e, false)
			e[R_FREE] = true; e[R_POS] = PackedVector3Array()
			n_moved += 1
			if _log: print("[draw498] moved, casts for itself again: %s" % get_parent().get_path_to(t))
			continue
		_fold(e, not gone and (e[R_TWIN] as Node3D).is_visible_in_tree())

## the renderer's instance gets its mesh back, with the materials set on it
static func _draw_again(t: MeshInstance3D) -> void:
	t.remove_meta(&"draw498")
	var m := t.mesh
	var over: Array = []
	for i in t.get_surface_override_material_count(): over.append(t.get_surface_override_material(i))
	t.mesh = null; t.mesh = m
	for i in over.size(): t.set_surface_override_material(i, over[i])

## show = its real triangles, else all its corners on one point (nothing to draw)
func _fold(e: Array, show: bool) -> void:
	if e[R_SHOWN] == show: return
	e[R_SHOWN] = show
	var p: PackedVector3Array = e[R_POS]
	if not show:
		p = p.duplicate(); p.fill((e[R_POS] as PackedVector3Array)[0])
	(e[R_BATCH] as ArrayMesh).surface_update_vertex_region(0, int(e[R_FIRST]) * 12, p.to_byte_array())
