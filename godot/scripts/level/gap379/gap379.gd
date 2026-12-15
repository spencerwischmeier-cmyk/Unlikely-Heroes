extends Node
## gap379: no cracks or gaps between level 1's block pieces. `--no-gap379` leaves it out; `--gap379-log` prints each
## closed seam; `--gap379-seams[=file]` (test tool) lists every seam found, fixes nothing, and quits.
## Level 1 is mostly built from axis-aligned boxes (L.box: a MeshInstance3D with its own BoxMesh and, when solid, a
## StaticBody3D child). Where two of them were placed a few millimetres to a few centimetres apart instead of
## touching, the sky, the void under the city or a bright wall behind shows through the join as a thin line that
## sparkles as the camera moves (a "crack"), and a wall whose bottom stops a little above its floor leaves a lit slit
## under it ("under"). Right after the level is built (before the static batcher merges the plain pieces) this pass finds
## every pair of visible box pieces whose facing faces are 2 mm to 6 cm apart (3 mm to 10 cm for a piece standing
## over a floor) with at least 20 cm of overlap both ways, and grows the piece with the smaller facing face across the gap by
## gap + 4 mm (a beam up into its roof, a wall up to its ceiling, a trim back to its wall).
## Only the drawn box changes: the piece's collider child is moved back so collision stays exactly where it was.
## Skipped: thin boards (< 20 cm) standing off a wall (mounted boards, signs), glowing pieces (the hazard edging's
## cyan line sits 6 cm under its band by design), rotated pieces, thin trim/glow lips (< 3 cm), signs, Label3D,
## anything under a moving body or named like a mover (doors, gates, lifts...), pieces with other children and shared
## meshes. One pass during the load, then the node frees itself.
const CRACK_MIN := 0.002
const CRACK_MAX := 0.06
const UNDER_MIN := 0.003
const UNDER_MAX := 0.10
const MIN_OV := 0.2
const BITE := 0.004
const MOVER_WORDS := ["door", "gate", "lift", "hinge", "crane", "shutter", "lid", "vault", "boom", "jib", "hook", "fan",
	"crank", "swing", "elevator", "platform", "slider", "piston", "belt", "Hazard_", "SignBoard", "Label3D", "GardenLife"]
var scan_file := ""
var scan_only := false
var dbg := false

static func wanted() -> bool:
	return not OS.get_cmdline_user_args().has("--no-gap379")

static func install(L: Node) -> void:
	var a := OS.get_cmdline_user_args()
	var scan := ""
	for x in a:
		if x == "--gap379-seams": scan = "user://gap379_seams.tsv"
		elif x.begins_with("--gap379-seams="): scan = x.substr(15)
	if scan == "" and not wanted(): return
	var n := Node.new(); n.set_script(load("res://scripts/level/gap379/gap379.gd")); n.name = "Gap379"
	n.set("scan_only", scan != ""); n.set("scan_file", scan); n.set("dbg", a.has("--gap379-log"))
	L.add_child(n)

## runs once at the end of the frame the level was built in: after every area file (all in final coordinates)
## and before the static batcher (systems/zzz_batcher.gd) folds the plain pieces into merged meshes
func _ready() -> void:
	_go.call_deferred()

func _go() -> void:
	var t0 := Time.get_ticks_msec()
	_run()
	print("[gap379] pass took %d ms" % (Time.get_ticks_msec() - t0))
	if scan_only:
		await get_tree().create_timer(1.0).timeout
		get_tree().quit()
	else: queue_free()

const L454 := preload("res://scripts/level/load454/load454.gd")
static var _words_lc: PackedStringArray = []
## load454: _mover's test for one node (its walk up is load454's Up, each ancestor tested once)
static func _mover_one(p: Node) -> bool:
	if _words_lc.is_empty():
		for w in MOVER_WORDS: _words_lc.append(w.to_lower())
	if p is AnimatableBody3D or p is RigidBody3D or p is CharacterBody3D or p is PathFollow3D: return true
	var nm := String(p.name).to_lower()
	for w in _words_lc:
		if nm.contains(w): return true
	return false

static func _mover(n: Node) -> bool:
	var p := n
	while p != null:
		if p is AnimatableBody3D or p is RigidBody3D or p is CharacterBody3D or p is PathFollow3D: return true
		var nm := String(p.name).to_lower()
		for w in MOVER_WORDS:
			if nm.contains(w.to_lower()): return true
		p = p.get_parent()
	return false

## a box piece: {mi, lo, hi, sb (collider child or null)}; {} when unsuitable
static func _item(mi: MeshInstance3D) -> Dictionary:
	if not (mi.mesh is BoxMesh) or not mi.is_visible_in_tree(): return {}
	if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return {}
	var gt := mi.global_transform
	for c in 3:
		var col := gt.basis[c]
		var l := col.length()
		if l < 1e-6: return {}
		var n := col / l
		if maxf(maxf(absf(n.x), absf(n.y)), absf(n.z)) < 0.9995: return {}
	var wa: AABB = gt * mi.mesh.get_aabb()
	if wa.size.x < 0.03 or wa.size.y < 0.03 or wa.size.z < 0.03: return {}
	var sb: Node3D = null
	for ch in mi.get_children():
		if ch is StaticBody3D and sb == null: sb = ch
		else: return {}
	return {"mi": mi, "lo": wa.position, "hi": wa.end, "sb": sb}

static func _glow(mi: MeshInstance3D) -> bool:
	var m := mi.get_active_material(0)
	return m is StandardMaterial3D and ((m as StandardMaterial3D).emission_enabled or (m as StandardMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED)

func _run() -> void:
	var nbox := 0
	var items: Array = []
	var stack: Array = [get_parent()]
	var meshes := {}
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children(): stack.append(c)
		if not (n is MeshInstance3D): continue
		var mi := n as MeshInstance3D
		if mi.mesh is BoxMesh: meshes[mi.mesh] = meshes.get(mi.mesh, 0) + 1
		var it := _item(mi)
		if it.is_empty(): continue
		items.append(it)
	nbox = items.size()
	if L454.ON:      # load454: each ancestor's mover test once for the whole pass (57 ms walking every chain)
		var up := L454.Up.new(_mover_one)
		var kept: Array = []
		for it in items:
			if meshes[it.mi.mesh] != 1: continue
			var mv := up.hit(it.mi)
			if L454.CHECK: L454.check("gap379 mover", mv == _mover(it.mi), str(it.mi.get_path()))
			if not mv: kept.append(it)
		items = kept
	else: items = items.filter(func(it): return meshes[it.mi.mesh] == 1 and not _mover(it.mi))
	items.sort_custom(func(a, b): return a.lo.x < b.lo.x)
	var found: Array = _pairs454(items) if L454.ON else _pairs(items)
	if L454.CHECK: L454.check("gap379 seams", found == _pairs(items), "%d seams" % found.size())
	_apply(found, nbox, items.size())

## load454: _pairs with a first test that two pieces come within 0.1 m of each other on every axis (a seam needs a
## gap of at most 0.1 m on its axis and 0.2 m of overlap on the other two), so most pairs are passed over with six
## comparisons; the pairs that pass go through _pairs' own tests, in the same order
func _pairs454(items: Array) -> Array:
	var found: Array = []
	var n := items.size()
	var lo := PackedVector3Array(); var hi := PackedVector3Array()
	lo.resize(n); hi.resize(n)
	for k in n: lo[k] = items[k].lo; hi[k] = items[k].hi
	var near := maxf(CRACK_MAX, UNDER_MAX) + 0.001
	for i in n:
		var alo := lo[i]; var ahi := hi[i]
		for j in range(i + 1, n):
			var blo := lo[j]; var bhi := hi[j]
			if blo.x > ahi.x + CRACK_MAX: break
			if blo.y > ahi.y + near or alo.y > bhi.y + near or blo.z > ahi.z + near or alo.z > bhi.z + near or alo.x > bhi.x + near: continue
			_pair(items[i], items[j], found)
	return found

func _pairs(items: Array) -> Array:
	var found: Array = []
	for i in items.size():
		var A: Dictionary = items[i]
		for j in range(i + 1, items.size()):
			var B: Dictionary = items[j]
			if B.lo.x > A.hi.x + CRACK_MAX: break
			_pair(A, B, found)
	return found

func _pair(A: Dictionary, B: Dictionary, found: Array) -> void:
	for ax in 3:
		# who is on the low side along this axis, and how far apart the facing faces are
		var lo_it: Dictionary = A if A.hi[ax] <= B.lo[ax] + 1e-4 else (B if B.hi[ax] <= A.lo[ax] + 1e-4 else {})
		if lo_it.is_empty(): continue
		var hi_it: Dictionary = B if lo_it == A else A
		var gap: float = hi_it.lo[ax] - lo_it.hi[ax]
		var kind := "under" if ax == 1 else "crack"
		if ax == 1:
			if gap < UNDER_MIN or gap > UNDER_MAX: continue
		elif gap < CRACK_MIN or gap > CRACK_MAX: continue
		var o1 := (ax + 1) % 3; var o2 := (ax + 2) % 3
		var ov1: float = minf(A.hi[o1], B.hi[o1]) - maxf(A.lo[o1], B.lo[o1])
		var ov2: float = minf(A.hi[o2], B.hi[o2]) - maxf(A.lo[o2], B.lo[o2])
		if ov1 < MIN_OV or ov2 < MIN_OV: continue
		if _glow(A.mi) or _glow(B.mi): continue     # glow strips sit apart on purpose (hazard edging's cyan line)
		# the piece with the smaller facing face grows across (a beam up into its roof, a trim into its wall)
		var fa: float = (lo_it.hi[o1] - lo_it.lo[o1]) * (lo_it.hi[o2] - lo_it.lo[o2])
		var fb: float = (hi_it.hi[o1] - hi_it.lo[o1]) * (hi_it.hi[o2] - hi_it.lo[o2])
		var mv: Dictionary = lo_it if fa < fb else hi_it
		# a thin board standing a few cm off a wall is a mounted board/sign on standoffs (the Foreman's Box
		# G board, the yard panel): left as built
		if ax != 1 and mv.hi[ax] - mv.lo[ax] < 0.2: continue
		var at := Vector3.ZERO
		at[ax] = (lo_it.hi[ax] + hi_it.lo[ax]) * 0.5
		at[o1] = (maxf(A.lo[o1], B.lo[o1]) + minf(A.hi[o1], B.hi[o1])) * 0.5
		at[o2] = (maxf(A.lo[o2], B.lo[o2]) + minf(A.hi[o2], B.hi[o2])) * 0.5
		found.append({"kind": kind, "ax": ax, "gap": gap, "mv": mv, "other": lo_it if mv == hi_it else hi_it,
			"dir": -1 if mv == hi_it else 1, "at": at})

func _apply(found: Array, nbox: int, nkept: int) -> void:
	var grown := {}
	var fo: FileAccess = null
	if scan_file != "":
		fo = FileAccess.open(scan_file, FileAccess.WRITE)
		fo.store_line("kind\taxis\tgap_mm\tat\tgrows\tgrows_size\tother\tother_size")
	var want := {}     # piece side -> the nearest surface across it (a beam under a roof and a slab grows to the first)
	for s in found:
		var mi: MeshInstance3D = s.mv.mi
		var key := "%d_%d_%d" % [mi.get_instance_id(), s.ax, s.dir]
		var line := "%s\t%s\t%.1f\t%.2f,%.2f,%.2f\t%s\t%s\t%s\t%s" % [s.kind, "xyz"[s.ax], s.gap * 1000.0, s.at.x, s.at.y, s.at.z,
			str(mi.get_path()).right(70), str(s.mv.hi - s.mv.lo), str(s.other.mi.get_path()).right(70), str(s.other.hi - s.other.lo)]
		if fo: fo.store_line(line)
		if dbg: print("[gap379] ", line)
		if not want.has(key) or s.gap < want[key].gap: want[key] = s
	if not scan_only:
		for key in want:
			var s: Dictionary = want[key]
			_grow(s.mv.mi, s.mv.sb, s.ax, s.dir, s.gap + BITE)
			grown[key] = true
	if fo: fo.close()
	var nc := found.filter(func(s): return s.kind == "crack").size()
	print("[gap379] box pieces %d (kept %d)" % [nbox, nkept])
	print("[gap379] seams %d (cracks %d, under %d), pieces grown %d%s" % [found.size(), nc, found.size() - nc, grown.size(), " (scan only)" if scan_only else ""])

## grow a box piece by d along world axis ax on its dir side; the collider child is moved back so it stays put
static func _grow(mi: MeshInstance3D, sb: Node3D, ax: int, dir: int, d: float) -> void:
	var bm := mi.mesh as BoxMesh
	var gt := mi.global_transform
	# which local axis lines up with the world axis, and the node's scale along it
	var la := 0
	for c in 3:
		if absf(gt.basis[c].normalized()[ax]) > 0.999: la = c
	var sc := gt.basis[la].length()
	var sz := bm.size
	sz[la] += d / sc
	bm.size = sz
	var shift := Vector3.ZERO
	shift[ax] = float(dir) * d * 0.5
	var sb_g := sb.global_transform if sb else Transform3D()
	mi.global_position += shift
	mi.reset_physics_interpolation()
	if sb: sb.global_transform = sb_g
