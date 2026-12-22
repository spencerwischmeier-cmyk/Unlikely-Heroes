extends RefCounted
## look272 (H272, 2026-12-16): look64's dressing no longer hangs in mid-air in the container canyon. Found in H268
## (/mnt/project-files/manager/t268/): from inside a container, cam146 hides it and its neighbour, but look64's wall
## dressing on them (batched into big MultiMeshes cam146 leaves alone) stayed drawn: a vent read as a floating black box,
## a notice board as a thin black slab. `--no-look272` turns all three parts off.
##   BURIED  look64 scans walls from floor points, and the floor under a container counts too, so it dressed container
##           faces that sit flush against the next container (the vent on @1511's east end, all of it inside @1519).
##           A wall spot whose front is inside another solid at both 0.5 m and 1.5 m is now left bare: the spot is
##           still rolled and counted as before (same random draws, same caps, same spacing), its pieces are just not
##           added, so every other piece stays where it was. `--look64-stats` prints how many spots were skipped.
##   HIDE    when cam146 hides a block it also hides the look64 pieces that touch the block's box grown 0.35 m (not
##           the floor decals at its foot), and puts them back with the block (counted per piece, so a piece on two
##           hidden blocks comes back with the last of them).
##   ORDER   look64's four shuffles used Godot's global random numbers, so which wall got which piece changed with
##           whatever else drew random numbers before it (another flag was enough). Each now has its own seeded RNG;
##           look64's own draws (_rng, seed 6464) are untouched.
const D506 := preload("res://scripts/level/draw506/draw506.gd")   # its put() moves an instance and its shadow
static var ON: bool = not OS.get_cmdline_user_args().has("--no-look272")
static var BURY: bool = ON and not OS.get_cmdline_user_args().has("--no-look272-bury")     # (check runs: ORDER alone)
static var LOG: bool = OS.get_cmdline_user_args().has("--look64-stats")
static var drop := false            # look64: the wall spot in hand is buried, add nothing
static var stats := { buried = 0, dropped = 0, hidden = 0 }

# ------------------------------------------------------------------ ORDER
static func shuffle(a: Array, salt: int) -> void:
	var r := RandomNumberGenerator.new(); r.seed = 272000 + salt
	for i in range(a.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = a[i]; a[i] = a[j]; a[j] = t

# ------------------------------------------------------------------ BURIED
## per wall spot: true when the space in front of it is inside another solid at 0.5 m and at 1.5 m up
static func buried_walls(space: PhysicsDirectSpaceState3D, walls: Array, ex: Array[RID]) -> Array:
	var out := []
	var q := PhysicsPointQueryParameters3D.new(); q.collide_with_areas = false; q.exclude = ex
	for w: Dictionary in walls:
		var n := 0
		for up: float in [0.5, 1.5]:
			q.position = (w.p as Vector3) + (w.n as Vector3) * 0.2 + Vector3(0, float(w.fy) + up - (w.p as Vector3).y, 0)
			var hit := space.intersect_point(q, 1)
			if not hit.is_empty():
				n += 1
				if n == 2 and LOG: print("[look272] buried %s n %s in %s" % [(w.p as Vector3).snapped(Vector3.ONE * 0.01), w.n, (hit[0].collider as Node).get_path() if hit[0].collider else "?"])
		out.append(n == 2)
	return out

# ------------------------------------------------------------------ HIDE (cam146)
static var _idx := {}               # Vector2i 4 m cell -> [[mm, i, xf, aabb]]
static var _root_id := 0          # the Look64 node indexed (a Quit to Title rebuild makes a new one)
static var _cnt := {}               # "multimesh instance id:i" -> blocks hiding it
static var _extra: Array = []       # instance ids of other dressing roots that ride the same hide (env477's Depot 7 pieces)

## env477: a node whose MultiMeshInstance3D children (batched dressing) hide with a cam146 block like look64's do
static func add_root(n: Node) -> void:
	if n == null: return
	_extra.append(n.get_instance_id())
	_root_id = -1           # index again on the next hide

## the nodes that hold the pieces: Look64, and the added ones
static func _roots(root: Node) -> Array:
	var out: Array = []
	if root != null: out.append(root)
	for id in _extra:
		var r := instance_from_id(id) as Node
		if r != null and r.is_inside_tree(): out.append(r)
	return out

## pieces from .. to - 1 of one multimesh into `idx`
static func _add(idx: Dictionary, mi: MultiMeshInstance3D, from: int, to: int) -> void:
	var mm := mi.multimesh
	var mab := mm.mesh.get_aabb()
	var gx := mi.global_transform
	var xfs = mi.get_meta("xforms") if mi.has_meta("xforms") else null
	for i in range(from, to):
		var xf: Transform3D = xfs[i] if xfs is Array else mm.get_instance_transform(i)
		var ab: AABB = (gx * xf) * mab
		var c := Vector2i(floori(ab.get_center().x / 4.0), floori(ab.get_center().z / 4.0))
		if not idx.has(c): idx[c] = []
		idx[c].append([mi, i, xf, ab])

static func _whole(root: Node) -> Dictionary:
	var idx := {}
	for r in _roots(root):
		for mi in r.get_children():
			if mi is MultiMeshInstance3D and (mi as MultiMeshInstance3D).multimesh != null: _add(idx, mi, 0, mi.multimesh.instance_count)
	return idx

static func _index(root: Node) -> void:
	var rid := root.get_instance_id() if root != null else 0
	if rid != _root_id and _root_id != -1: _cnt.clear()      # (a new Look64: the old counts are gone with it; not for an added root)
	_root_id = rid
	if S531.ON and _job != null and _job_root == rid:      # spike531: made a slice a frame since the level began
		_idx = _job.finish(_roots(root), _add)
		if S531.CHECK: S531.check("look272", _idx, _whole(root), _job.late)
	else: _idx = _whole(root)
	_job = null

const S531 := preload("res://scripts/level/spike531/spike531.gd")
static var _job: S531.Index
static var _job_root := 0
## spike531: once a frame (cam497) until the index is needed
static func ahead(L: Node) -> void:
	if not ON: return
	var root := L.get_node_or_null("Look64")
	var rid := root.get_instance_id() if root != null else 0
	if rid == _root_id or root == null: return
	if _job == null or _job_root != rid: _job = S531.Index.new(); _job_root = rid
	_job.step(_roots(root), _add)

## the look64 pieces touching a hidden block's box (grown 0.35 m), its floor decals left out
static func pieces_for(box: AABB) -> Array:
	if not ON: return []
	var L = Game.level
	var root: Node = L.get_node_or_null("Look64") if L else null
	if root == null and _extra.is_empty(): return []
	if (root.get_instance_id() if root != null else 0) != _root_id: _index(root)
	var g := box.grow(0.35)
	var out := []
	var c0 := Vector2i(floori((g.position.x - 4.0) / 4.0), floori((g.position.z - 4.0) / 4.0))
	var c1 := Vector2i(floori((g.end.x + 4.0) / 4.0), floori((g.end.z + 4.0) / 4.0))
	for x in range(c0.x, c1.x + 1):
		for z in range(c0.y, c1.y + 1):
			for it in _idx.get(Vector2i(x, z), []):
				var ab: AABB = it[3]
				if ab.end.y <= box.position.y + 0.15: continue
				if ab.intersects(g): out.append(it)
	return out

static func set_hidden(items: Array, off: bool) -> void:
	for it in items:
		if not is_instance_valid(it[0]): continue
		var mm := (it[0] as MultiMeshInstance3D).multimesh
		var k := "%d:%d" % [(it[0] as Object).get_instance_id(), int(it[1])]
		var n := int(_cnt.get(k, 0)) + (1 if off else -1)
		if n <= 0:
			_cnt.erase(k)
			if not off: D506.put(mm, int(it[1]), it[2])
		else:
			_cnt[k] = n
			if off and n == 1:
				D506.put(mm, int(it[1]), Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), (it[2] as Transform3D).origin))
				stats.hidden += 1

# ------------------------------------------------------------------ `--look272-dump=<file>`: every look64 piece, sorted
## one line a piece (mesh, material, place, colour), for comparing launches and flags with diff
static func dump(root: Node) -> void:
	var path := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--look272-dump="): path = a.substr(15)
	if path == "": return
	var lines := PackedStringArray()
	for mi in root.get_children():
		if not (mi is MultiMeshInstance3D): continue
		var mm := (mi as MultiMeshInstance3D).multimesh
		var mk := "%s/%s" % [mm.mesh.resource_path if mm.mesh.resource_path != "" else mm.mesh.get_class() + str(mm.mesh.get_aabb().size.snapped(Vector3.ONE * 0.001)), str((mi as GeometryInstance3D).material_override.get("albedo_color")) + (mi as GeometryInstance3D).material_override.resource_name]
		for i in mm.instance_count:
			var xf := mm.get_instance_transform(i) if mi.get_meta("xforms", null) == null else (mi.get_meta("xforms")[i] as Transform3D)
			lines.append("%s | %s %s %s %s | %s" % [mk, xf.origin.snapped(Vector3.ONE * 0.001), xf.basis.x.snapped(Vector3.ONE * 0.001), xf.basis.y.snapped(Vector3.ONE * 0.001), xf.basis.z.snapped(Vector3.ONE * 0.001), mm.get_instance_color(i)])
	lines.sort()
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	print("[look272] dumped %d look64 pieces to %s" % [lines.size(), path])

## `--look272-still=<png>`: the dev still (look272_still.gd)
static func still(root: Node) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look272-still="):
			var n: Node = load("res://scripts/level/look272/look272_still.gd").new(); n.name = "Look272Still"
			root.add_child.call_deferred(n)
