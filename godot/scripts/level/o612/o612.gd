extends RefCounted
## o612 (`--no-o612` leaves it out; PC only): the far side of the 2026-12-22 close-up shapes. The pictures up close don't change.
##   far versions   lod511 lets the engine thin a mesh out until a twentieth of its surface is gone. Lamps, flower boxes and gantries
##                  made of many thin parts get there at once and were drawn nearly in full at any distance. From SWAP metres
##                  they are now drawn as the model they were shaped from (same place, size, materials), and so are their shadows.
##                  The reactive bushes, the wall dressing of trim530 and wire606 and the lantern bridge's cords had no far version at all.
##   route groups   a route's railings were one group 150 m long: always drawn whole at its nearest piece's detail, and gone as
##                  a whole 90 m from the group's middle, which could be 15 m from its end. They are now one group a stretch.
## A far version sits in the same mesh (more corners, a second index list), so nothing is made, swapped or checked while playing.
const L511 := preload("res://scripts/level/lod511/lod511.gd")
static var OFF := OS.get_cmdline_user_args().has("--no-o612")
const SWAP := {"rt_lamp_twin": 45.0, "rt_flood_mast": 60.0, "rt_sign_gantry": 90.0, "rt_garden_lamp": 45.0, "rt_flowers_a": 50.0, "rt_flowers_b": 50.0, "planter": 70.0, "rt_ticket_booth": 60.0}
## One pixel (the far versions' rule) of a 1920 wide picture at the game's 75 degrees, one metre away.
const PIXEL := 2.0 * 0.767327 * 16.0 / 9.0 / 1920.0
static var _old := {}      # mesh id -> [edge length, per surface: the old model's arrays, or null]

static func on() -> bool: return not OFF and L511.on()

## The "edge length" with which the engine changes over `metres` away, at the High setting.
static func edge(metres: float) -> float: return metres * PIXEL

# ------------------------------------------------------------------ far versions from the older model
## `am` was shaped from `was` (same surfaces in the same order): remember the old one until lod511 and draw506 make far versions.
static func remember(path: String, was: ArrayMesh, am: ArrayMesh) -> void:
	var key := path.get_file().get_basename()
	if not on() or am == was or not SWAP.has(key) or am.get_surface_count() != was.get_surface_count(): return
	var arrs := []; var box := am.get_aabb()
	for i in was.get_surface_count():
		var a := was.surface_get_arrays(i)
		if _count(a) >= _count(am.surface_get_arrays(i)): arrs.append(null); continue      # the same corners, or fewer now
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for k in v.size(): v[k] = v[k].clamp(box.position, box.end)       # the mesh's box stays as it was
		a[Mesh.ARRAY_VERTEX] = v; arrs.append(a)
	_old[am.get_instance_id()] = [edge(SWAP[key]), arrs]

static func _count(a: Array) -> int: return (a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX]).size() / 3

static func old_of(m: Mesh) -> Array: return _old.get(m.get_instance_id(), [])
static func forget() -> void: _old.clear()      # draw506 is the last to ask

## On lod511's worker thread: surface `i` of a mesh gets the old model as its last far version. `a` its arrays, `lods` so far.
static func add_old(old: Array, i: int, a: Array, lods: Dictionary) -> void:
	if old.is_empty() or i >= (old[1] as Array).size() or old[1][i] == null: return
	join(a, lods, old[1][i], old[0])

## The corners of `b` go behind those of `a`, and its triangles become the version from `at` on.
static func join(a: Array, lods: Dictionary, b: Array, at: float) -> void:
	var n := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(); var m := (b[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for c in Mesh.ARRAY_INDEX:
		if a[c] == null: continue
		var x = a[c]
		if b[c] != null: x.append_array(b[c])
		else:
			var per: int = x.size() / n; x.resize((n + m) * per)
			if c == Mesh.ARRAY_COLOR: for k in m: x[n + k] = Color.WHITE
			if c == Mesh.ARRAY_TANGENT: for k in m: x[(n + k) * 4] = 1.0; x[(n + k) * 4 + 3] = 1.0
		a[c] = x
	var ix := PackedInt32Array()
	if b[Mesh.ARRAY_INDEX] == null: for k in m: ix.append(n + k)
	else: for k: int in b[Mesh.ARRAY_INDEX]: ix.append(n + k)
	for e: float in lods.keys(): if e >= at: lods.erase(e)
	lods[at] = ix

## draw506's shadow copy of a kit, on its worker thread: the old model's surfaces of the same cull mode, joined, for the same distance.
static func add_old_shadow(old: Array, how: PackedInt32Array, cull: int, w: Array, lods: Dictionary, kept: Array) -> void:
	if old.is_empty(): return
	var v := PackedVector3Array(); var ix := PackedInt32Array()
	for s in how.size():
		if how[s] != cull: continue
		var a = old[1][s] if s < (old[1] as Array).size() else null
		var from: PackedVector3Array = a[Mesh.ARRAY_VERTEX] if a != null else kept[s][0]
		var fi = a[Mesh.ARRAY_INDEX] if a != null else kept[s][1]
		var base := v.size(); v.append_array(from)
		if fi == null or (fi as PackedInt32Array).is_empty(): for k in from.size(): ix.append(base + k)
		else: for k: int in fi: ix.append(base + k)
	if ix.size() >= (w[Mesh.ARRAY_INDEX] as PackedInt32Array).size(): return
	var b := []; b.resize(Mesh.ARRAY_MAX); b[Mesh.ARRAY_VERTEX] = v; b[Mesh.ARRAY_INDEX] = ix
	join(w, lods, b, old[0])

# ------------------------------------------------------------------ meshes made in one piece
## One surface with `far` as its version from `metres` on.
static func with_far(m: ArrayMesh, far: ArrayMesh, metres: float) -> ArrayMesh:
	if not on() or m.get_surface_count() != 1 or far.get_surface_count() != 1: return m
	var a := m.surface_get_arrays(0); var lods := {}
	if a[Mesh.ARRAY_INDEX] == null: a[Mesh.ARRAY_INDEX] = PackedInt32Array(range((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
	join(a, lods, far.surface_get_arrays(0), edge(metres))
	var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods)
	out.surface_set_material(0, m.surface_get_material(0))
	return out

## trim530's and wire606's wall pieces (one shared mesh each), once they are all made.
static func trim(made: Dictionary) -> void:
	if not on(): return
	for k in made: if made[k] is ArrayMesh and not L511.made.has(made[k].get_instance_id()): L511.far(made[k])

# ------------------------------------------------------------------ route groups
const WIDE := 25.0         # m, half of a group's box across: a smaller one stays whole
const DRAW := 4000.0       # triangles in full that a draw must at least stand for
const CELL := 40.0         # m

## The copies of one route prop, a list for each stretch: [[transforms, metres added to the draw distance]]. No piece stops
## being drawn sooner than it did: each stretch keeps the distance plus how far its middle is from the whole group's.
static func stretches(mesh: Mesh, xfs: Array) -> Array:
	var whole := [[xfs, 0.0]]
	if not on() or xfs.size() < 4: return whole
	var box := _box(mesh, xfs)
	if box.size.length() * 0.5 < WIDE: return whole
	var tris := 0
	for i in mesh.get_surface_count(): tris += _count(mesh.surface_get_arrays(i))
	var most := int(tris * xfs.size() / float(mesh.get_surface_count()) / DRAW)
	var size := CELL
	while most > 1:
		var cells := {}
		for x: Transform3D in xfs:
			var k := Vector2i(((Vector2(x.origin.x, x.origin.z) - Vector2(box.position.x, box.position.z)) / size).floor())
			if not cells.has(k): cells[k] = []
			cells[k].append(x)
		if cells.size() < 2: break
		if cells.size() > most: size *= 1.25; continue
		var out := []
		for k in cells: out.append([cells[k], _box(mesh, cells[k]).get_center().distance_to(box.get_center())])
		return out
	return whole

static func _box(mesh: Mesh, xfs: Array) -> AABB:
	var b := mesh.get_aabb(); var out: AABB = (xfs[0] as Transform3D) * b
	for x: Transform3D in xfs: out = out.merge(x * b)
	return out
