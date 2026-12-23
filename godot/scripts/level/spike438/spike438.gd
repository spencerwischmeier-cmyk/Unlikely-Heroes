extends RefCounted
## spike438 (H238, 2026-12-15): one-off hitches in the fights spike427/spike435 had not measured (terrace, the Crew Chief
## on the Relay Pylon, the yard gate, the Container Row's late waves, the Crane Bot from its drop to its death, free
## roam after it) and clean106's z-fight pass. `--no-spike438` turns every fix off. Same method: perf193
## `--p193-spike=8`, a step timer inside each culprit, a fix only where the step came back at the same place.
## Steps that came back at the same place, and what was done (`--spike438-check` compares each with the old way):
##   clean106_z  the walk's last frame (its last 1,500 nodes, the filter and a script-comparator sort of 1,700-2,000
##               pieces: 13-22 ms in every fight) and pairing slices of 10-15 ms (hitch241's shared 4 ms clock starts
##               with the frame's first caller; one long piece's pass over its neighbours ran whole). Now the walk also
##               stops after 2.5 ms, the same sort runs on a worker thread (nothing touches the list till it is done),
##               a pairing slice stops after its own 2.5 ms, and a piece's neighbour pass resumes next frame (the same
##               pairs in the same order: _pairs_of's body is _pair_ij, unchanged).
##   clip231     after a fight (spike294 holds it till then) the crowd grid. The search for the crowd node (18 ms,
##               once) is a slice-a-frame walk. The scene walk read every mesh's triangles only to learn whether it
##               has three points (phonemem344 keeps just that): now read off the array lengths; and a multimesh's
##               instances (up to 4,000: 8-11 ms) go a slice at a time. phonemem344's per-layer build read a mesh's
##               faces whole (4-10 ms) and put 16 shapes in a body at once, and Jolt builds each new concave shape's
##               tree when its body enters the space (3-130 ms a body, dozens of frames over 10 ms); a layer's bodies
##               and shapes were freed at once (24 ms for layer 0). Now the faces are read a slice at a time, a mesh's
##               triangles go in shapes of at most 512 (made as they are needed), a body goes in once it holds 768
##               new ones, and the freeing goes a slice at a time. The box query asks only whether anything is hit,
##               so the cells blocked are the same (`--spike438-check` builds each layer the old way as well, in a
##               space of its own, and asks every cell of both).
##   fly339      marking a big piece checked the clock every 8 triangles (a triangle is up to 820 samples: 3-14 ms
##               ops); now every one. A scaled-up small mesh (a box marked whole, up to ~80,000 cells one by one:
##               10-27 ms) is now one OR of its y bits per column (the same bits, the same columns in the same order).
## Not fixed, and why: single 40-600 ms callbacks in random scripts (crowd, lines61, prog288, audio_space, hazards,
## panic). Read against the thread's schedstat they were mostly neither CPU nor run-queue wait (e.g. crowd 331 ms:
## 2.1 ms CPU, 0.1 ms waiting): the thread was blocked, while the box showed 20-28% I/O pressure from other godots.
## Free roam: dodger.gd 40-54 ms once per run in both modes, when roam245's probe drops Vesk in the yard: fix354.goal's
## _search tries up to 3 x 480 spots round his head (each with physics queries) when his goal is inside the map. Left
## as it is: a sliced search would answer frames later, not the same answer (a next piece).
## Nothing is kept by Node or Object: lists hold instance ids.
static var ON := not OS.get_cmdline_user_args().has("--no-spike438")
const SLICE_US := 2500

## `--spike438-check`: each fixed step is also done the old way, and the two compared; one line per difference,
## and at the quit "[spike438-check] N checks, M differences {kind: count}"
static var CHECK := OS.get_cmdline_user_args().has("--spike438-check")
static var checks := 0
static var diffs := 0
static var _kinds := {}
static var _hooked := false
static func check(what: String, same: bool, detail := "") -> void:
	checks += 1
	_kinds[what] = int(_kinds.get(what, 0)) + 1
	if not same:
		diffs += 1
		print("[spike438-check] DIFF %s %s" % [what, detail])
	if not _hooked:
		_hooked = true
		var t := Engine.get_main_loop() as SceneTree
		if t: t.root.tree_exiting.connect(func(): print("[spike438-check] %d checks, %d differences %s" % [checks, diffs, str(_kinds)]))


## clip231's scene walk (with phonemem344 on, it keeps only "has it 3 points or more" of a mesh's faces): the same
## answer from the surfaces' array lengths, with no read of the triangles. -1 when it can't tell (not an ArrayMesh).
static func has_tris(mesh: Mesh) -> int:
	if not (mesh is ArrayMesh): return -1
	var am := mesh as ArrayMesh
	for s in am.get_surface_count():
		if am.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: continue
		var ni := am.surface_get_array_index_len(s)
		var n := (ni - ni % 3) if ni > 0 else am.surface_get_array_len(s) - am.surface_get_array_len(s) % 3
		if n >= 3: return 1
	return 0

## mem319.faces() a slice at a time (the same reads, the same snapping, in the same order; fly339's spike427 reader).
class Faces extends RefCounted:
	var mesh: Mesh
	var given = null        # o866: the surfaces' arrays, already read
	var out := PackedVector3Array()
	var _s := 0
	var _i := 0
	var _v = null
	var _ix = null
	var _base := 0
	var _n := 0
	func _init(m: Mesh) -> void: mesh = m
	## true once every surface is read (then `out` holds the faces)
	func step(until: int) -> bool:
		while _s < mesh.get_surface_count():
			if _v == null:
				if (mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(_s) != Mesh.PRIMITIVE_TRIANGLES) or mesh is PointMesh:
					_s += 1; continue
				var a: Array = mesh.surface_get_arrays(_s) if given == null else given[_s]
				if a.is_empty(): _s += 1; continue
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var idx = a[Mesh.ARRAY_INDEX]
				_ix = idx if (idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0) else null
				_n = ((_ix as PackedInt32Array).size() - (_ix as PackedInt32Array).size() % 3) if _ix != null else (v.size() - v.size() % 3)
				_v = v; _base = out.size(); _i = 0
				out.resize(out.size() + _n)
				if Time.get_ticks_usec() >= until: return false
			var vv: PackedVector3Array = _v
			if _ix != null:
				var ixx: PackedInt32Array = _ix
				while _i < _n:
					var e := mini(_n, _i + 1024)
					while _i < e: out[_base + _i] = vv[ixx[_i]].snappedf(0.0001); _i += 1
					if _i < _n and Time.get_ticks_usec() >= until: return false
			else:
				while _i < _n:
					var e := mini(_n, _i + 1024)
					while _i < e: out[_base + _i] = vv[_i].snappedf(0.0001); _i += 1
					if _i < _n and Time.get_ticks_usec() >= until: return false
			_v = null; _ix = null; _s += 1
		return true

## phonemem344's grid build: a mesh's faces as shapes of at most CHUNK triangles each. Jolt builds a concave shape's
## tree when its body goes into the space (one body of 16 shapes took up to 130 ms there); split, the same triangles
## are built a body at a time of at most BODY_TRIS new triangles. A box overlaps the pieces exactly where it overlaps
## the whole (the query only asks whether anything is hit). Each piece holds at least one triangle that is not collapsed
## (Jolt refuses a shape with none).
const CHUNK := 512
const BODY_TRIS := 768
static func chunks(f: PackedVector3Array) -> Array:
	var nt := f.size() / 3
	var cuts := PackedInt32Array()
	var k := 0
	while k < nt:
		var t := k       # each piece holds a triangle Jolt keeps (it welds points 0.0001 m apart and drops what collapses)
		while t < nt and not _kept(f, t): t += 1
		if t >= nt:
			if cuts.is_empty(): cuts.append(nt)
			else: cuts[cuts.size() - 1] = nt
			break
		k = maxi(mini(nt, k + CHUNK), t + 1)
		cuts.append(k)
	var out: Array = []
	var a := 0
	for e in cuts:
		out.append([null, e - a, true, a, e])
		a = e
	return out

static func chunk_shape(f: PackedVector3Array, a: int, e: int) -> ConcavePolygonShape3D:
	var cs := ConcavePolygonShape3D.new(); cs.backface_collision = true
	cs.set_faces(f.slice(a * 3, e * 3))
	return cs

static func _kept(f: PackedVector3Array, t: int) -> bool:
	var p := f[t * 3]; var q := f[t * 3 + 1]; var r := f[t * 3 + 2]
	return p.distance_squared_to(q) > 1e-6 and q.distance_squared_to(r) > 1e-6 and r.distance_squared_to(p) > 1e-6
