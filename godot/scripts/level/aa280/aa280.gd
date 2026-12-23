extends Node
## aa280: crisper thin things and cut-out leaves under TAA + 2x MSAA on PC Forward+ (phone and the compat path untouched).
## `--no-aa280` turns it all off. See /mnt/project-files/manager/aa280/report.md.
##   - cut-out cards drawn by custom shaders (Roof Gardens leaf clumps, grass tufts, lawn edges: ~8,800 instances) were hard
##     alpha cuts, so leaf and blade edges stair-stepped and sparkled as the camera moved. crisp139 gives standard materials
##     alpha-to-coverage; these shaders get the same here (render_mode alpha_to_coverage + ALPHA_ANTIALIASING_EDGE), and the
##     grass blade mask, a hard step, gets a one-pixel soft edge so the coverage has something to work with.
##   - thin straight pieces (poles, rails, bars, rope posts, sign strips: primitive cylinders/boxes under 15 cm) shrink below
##     a pixel far off and crawl. Each is held at least MIN_PX wide on screen: its thin axes scale up with distance (no change
##     up close, where it's already wider than that). Collision is untouched (only the mesh node scales).
const Device := preload("res://scripts/device.gd")
const MIN_PX := 1.0
const P498 := preload("res://scripts/level/phys498/phys498.gd")
const G1034 := preload("res://scripts/level/g1034/g1034.gd")
const PER_TICK := 64
const CUT := 6.0             # (img497) the camera moved this far in one tick: a cut, a respawn or a load
const CUT_TICK := 1024       # then every piece is sized again within a few ticks, not over half a second
static var CUTS := not OS.get_cmdline_user_args().has("--no-img497")

static func on() -> bool:
	if OS.get_cmdline_user_args().has("--no-aa280") or Device.phone(): return false
	# --aa280-force: also on the compat renderer, for before/after stills on a box without Forward+
	return RenderingServer.get_current_rendering_method() == "forward_plus" or OS.get_cmdline_user_args().has("--aa280-force")

static func install(L: Node3D) -> void:
	if not on(): return
	var n := new(); n.name = "Aa280"
	L.add_child(n)

var _stack: Array = []
var _lines: Array = []     # [node, base scale, thin-axis mask (Vector3 of 0/1), thickness m, half length m, long axis]
var _i := 0
var px_k := 0.0        # metres per pixel per metre of distance, last tick (draw498's shadows widen by the same rule)
var patched := 0
var _was := Vector3.INF
var _due := 0                # pieces still sized for where the camera was before a cut

func _ready() -> void:
	patched = patch_cutouts()
	_stack.append(get_parent().get_instance_id())

## Alpha-to-coverage on the custom cut-out shaders (patched in place: every material using them picks it up).
static func patch_cutouts() -> int:
	var n := 0
	for path in ["res://shaders/leaf_clump.gdshader", "res://shaders/grass_tuft.gdshader", "res://shaders/lawn_hd.gdshader"]:
		var sh: Shader = load(path)
		var c := sh.code
		if c.contains("alpha_to_coverage") or not c.contains("ALPHA_SCISSOR_THRESHOLD"): continue
		var rm := c.find("render_mode ")
		if rm < 0: continue
		var semi := c.find(";", rm)
		c = c.substr(0, semi) + ", alpha_to_coverage" + c.substr(semi)
		c = c.replace("float m = step(abs(fract(x) - cx), w) * step(t, 1.0);",
			"float aa_d = abs(fract(x) - cx) - w; float m = clamp(0.5 - aa_d / max(fwidth(aa_d), 1e-4), 0.0, 1.0) * step(t, 1.0);")
		c = c.replace("ALPHA_SCISSOR_THRESHOLD = 0.5;", "ALPHA_SCISSOR_THRESHOLD = 0.5; ALPHA_ANTIALIASING_EDGE = 0.3; ALPHA_TEXTURE_COORDINATE = UV * 256.0;")
		sh.code = c
		n += 1
	return n

func _physics_process(_dt: float) -> void:
	# first: sweep the level for thin primitive pieces, a few hundred nodes a tick
	var budget := 300
	while budget > 0 and not _stack.is_empty():
		var n := instance_from_id(_stack.pop_back()) as Node
		budget -= 1
		if n == null: continue
		for c in n.get_children(): _stack.append(c.get_instance_id())
		if n is MeshInstance3D: _take(n)
	if _lines.is_empty(): return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var vp := get_viewport()
	var h := vp.get_visible_rect().size.y * (vp.scaling_3d_scale if vp.scaling_3d_mode != Viewport.SCALING_3D_MODE_BILINEAR or vp.scaling_3d_scale < 1.0 else 1.0)
	h *= G1034.small_window(vp)
	var k := 2.0 * tan(deg_to_rad(cam.fov) * 0.5) / maxf(h, 1.0)   # metres per pixel per metre of distance
	px_k = k
	var cp := cam.global_position
	if CUTS and cp.distance_squared_to(_was) > CUT * CUT: _due = _lines.size()
	_was = cp
	var many := CUT_TICK if _due > 0 else PER_TICK
	_due = maxi(_due - many, 0)
	var odo := P498.lens(cp, k)
	var now := Engine.get_physics_frames()
	for j in mini(many, _lines.size()):
		_i = (_i + 1) % _lines.size()
		var e: Array = _lines[_i]
		if e.size() > 8 and odo < e[7] and now < e[8] and P498.ON:     # phys498: the lens has not moved enough to matter
			if P498.CHECK: P498.line_check(e, cp, k, MIN_PX)
			continue
		var mi = e[0]
		if not is_instance_valid(mi) or not mi.is_inside_tree():
			# merged into a batch or freed: drop it (swap with the last one)
			_lines[_i] = _lines[_lines.size() - 1]; _lines.pop_back()
			if _lines.is_empty(): return
			_i = _i % _lines.size()
			continue
		var xf: Transform3D = mi.global_transform
		# distance to the closest point of the piece's long axis
		var ax: Vector3 = (xf.basis * e[5]).normalized()
		var o := xf.origin
		var q := o + ax * clampf((cp - o).dot(ax), -float(e[4]), float(e[4]))
		var dq := cp.distance_to(q)
		var need := MIN_PX * k * dq
		var f := clampf(need / float(e[3]), 1.0, 8.0)
		var bs: Vector3 = e[1]; var m: Vector3 = e[2]
		var want := Vector3(bs.x * (f if m.x > 0.5 else 1.0), bs.y * (f if m.y > 0.5 else 1.0), bs.z * (f if m.z > 0.5 else 1.0))
		var wr: bool = not mi.scale.is_equal_approx(want) and not P498.line_ok(e, xf, f)
		if wr: mi.scale = want
		P498.line_done(e, xf, dq, need, f, wr)

func _take(mi: MeshInstance3D) -> void:
	if not mi.is_inside_tree(): return   # (spike294: left the tree since the sweep listed it, e.g. merged by the batcher; read as an engine ERROR)
	var mesh := mi.mesh
	if not (mesh is CylinderMesh or mesh is BoxMesh or mesh is CapsuleMesh): return
	if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or not mi.is_visible_in_tree(): return
	if mi.get_child_count() > 0 or mi.top_level or mi.get_parent() is Skeleton3D or mi.get_parent() is BoneAttachment3D: return
	var ab := mesh.get_aabb()
	var gs := mi.global_transform.basis.get_scale()
	var ext := Vector3(absf(ab.size.x * gs.x), absf(ab.size.y * gs.y), absf(ab.size.z * gs.z))
	var ax := ext.max_axis_index()
	var e := [ext.x, ext.y, ext.z]
	var thin := 0.0
	for a in 3: if a != ax: thin = maxf(thin, e[a])
	if thin <= 0.0 or thin > 0.15 or e[ax] < thin * 8.0: return
	var mask := Vector3.ONE; mask[ax] = 0.0
	var la := Vector3.ZERO; la[ax] = 1.0
	_lines.append([mi, mi.scale, mask, thin, e[ax] * 0.5, la])

## Estimated tube radius of a small ArrayMesh (cables, ropes, strings built as rings of 4-8 sides), or 0 if it isn't one.
## A tube's triangles are long slivers whose short edge is the ring chord (about the radius for 5-6 sides), so: median of
## each triangle's shortest edge, and most triangles much longer than wide.
static var _tube := {}
static func tube_r(mesh: ArrayMesh) -> float:
	var id := mesh.get_rid().get_id()
	if _tube.has(id): return _tube[id]
	var r := 0.0
	var shorts: Array[float] = []
	var slivers := 0
	var tris := 0
	for si in mesh.get_surface_count():
		if mesh.surface_get_array_len(si) > 12000: shorts.clear(); tris = 0; break
		var a := mesh.surface_get_arrays(si)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var n := ix.size() if ix.size() > 0 else v.size()
		var k := 0
		while k + 2 < n:
			var p0 := v[ix[k] if ix.size() > 0 else k]; var p1 := v[ix[k + 1] if ix.size() > 0 else k + 1]; var p2 := v[ix[k + 2] if ix.size() > 0 else k + 2]
			k += 3
			var e := [p0.distance_to(p1), p1.distance_to(p2), p2.distance_to(p0)]
			e.sort()
			if e[0] < 1e-5: continue
			tris += 1
			shorts.append(e[0])
			if e[2] > e[0] * 4.0: slivers += 1
	if tris >= 8 and float(slivers) / tris > 0.6:
		shorts.sort()
		var med: float = shorts[shorts.size() / 2]
		if med < 0.08: r = med / 1.1
	_tube[id] = r
	return r

## distance at which a line `th` metres thick draws 1 px tall on a 1080-line screen
static func one_px_at(th: float, fov: float) -> float:
	return th * 1080.0 / (2.0 * tan(deg_to_rad(fov) * 0.5))
