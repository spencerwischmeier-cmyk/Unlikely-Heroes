extends RefCounted
## i879 (level 1, PC tier; `--no-i879` = off, phones: off): on a model made of several materials the spot that was hit decides.
## i831 finds the piece a shot struck, but a market house, a lamp with a stone foot or a planter with brass bands always answered with
## the material of its first surface. Asking the mesh for its triangles in play makes the picture card send them back, a hitch in the
## middle of a fight. So the answer is baked (i879_bake.gd -> SURFACES): for each such mesh, which surface lies outermost in every
## small cell of its box, seen from six sides. A mesh the table doesn't know answers with its first surface, as before.
const SURFACES := "res://models/citizens/looks/i879_surfaces.res"
const DEPTH := 0.35              # look this far in front of and behind the hit
const ROOM := 16.0               # a hit deep inside the box of a model up to this big, and near no other piece, is the model's (hollow ones)
static var on := not OS.get_cmdline_user_args().has("--no-i879")
static var _table := {}          # print of a mesh -> [cell size, PackedInt32Array of (side, cell, surface), sorted]
static var _loaded := false

static func usable() -> bool: return on and preload("res://scripts/level/i831/i831.gd").usable()

## i657 asks for the table as the level starts (it is read on a thread) and takes it once its own index is ready
static func ask() -> void:
	if not _loaded and usable() and ResourceLoader.exists(SURFACES): ResourceLoader.load_threaded_request(SURFACES)

static func warm() -> void:
	if _loaded or not usable() or not ResourceLoader.exists(SURFACES): return
	_loaded = true
	var r: Resource = ResourceLoader.load_threaded_get(SURFACES) if ResourceLoader.load_threaded_get_status(SURFACES) == ResourceLoader.THREAD_LOAD_LOADED else load(SURFACES)
	_table = r.get_meta(&"t", {})

## the same mesh gives the same print at every launch, however it was put together
static func print_of(m: ArrayMesh) -> int:
	var b := m.get_aabb(); var a := [m.get_surface_count(), (b.position * 100.0).round(), (b.size * 100.0).round()]
	for s in m.get_surface_count(): a.append(m.surface_get_array_len(s)); a.append(m.surface_get_array_index_len(s))
	return a.hash()

static func key(side: int, c: Vector3i) -> int: return side << 15 | c.x << 10 | c.y << 5 | c.z

## the table of a mesh, or [] (one surface, or not baked)
static func table(m: Mesh) -> Array:
	if not m is ArrayMesh or m.get_surface_count() < 2: return []
	return _table.get(print_of(m), [])

## the surface of `m` standing at `x` that a shot meets at `p` on a side facing `n`; -1 = not known
static func surface(m: Mesh, t: Array, x: Transform3D, p: Vector3, n: Vector3) -> int:
	if t.is_empty() or absf(x.basis.determinant()) < 1e-9: return -1
	var q := x.affine_inverse() * p - m.get_aabb().position; var nl := (n * x.basis)      # (transposed: the way the side faces in the mesh)
	var ax := nl.abs().max_axis_index(); var side := ax * 2 + int(nl[ax] < 0.0)
	var cs: float = t[0]; var list: PackedInt32Array = t[1]
	var c := Vector3i((q / cs).floor()); var far := ceili(DEPTH / (cs * maxf(x.basis[ax].length(), 0.01)))
	var u := (ax + 1) % 3; var v := (ax + 2) % 3
	for ring in [[Vector2i.ZERO], [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]]:
		for d in far + 1:
			for sg in ([0] if d == 0 else [1, -1]):
				for o: Vector2i in ring:
					var k := c; k[ax] += d * sg; k[u] += o.x; k[v] += o.y
					if k.x < 0 or k.y < 0 or k.z < 0 or k.x > 31 or k.y > 31 or k.z > 31: continue
					var w := key(side, k) << 5; var i := list.bsearch(w)
					if i < list.size() and list[i] >> 5 == w >> 5: return list[i] & 31
	return -1
