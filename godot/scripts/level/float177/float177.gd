extends Node
## float177: level-wide cleanup of things that float, hang from nothing or paint the floor (Spencer's 9 Dec playtest).
## ROOT CAUSES found and what this does about them (runs a few times after the build so late spawns are covered):
##  - plaza lantern/bunting cables (areas/plaza.gd `_cables`) were hung between fixed points when the plaza had walls and posts there;
##    after the clutter/Spread passes several ends hang in mid-air = the "invisible strings" in front of the dock plaza sign and over
##    the market bridge. `plaza_cables()` (one line in plaza.gd) drops the five whose end touches nothing (the probe's PLAZACABLE list).
##    `cable_chains()` is the probe's MultiMesh chain census (the plaza's strings are static-batched by the time it runs).
##  - wayfinding (areas/zz_wayfind.gd) painted rows of yellow chevrons on floors and strung four bunting lines (a 1 px cord, two
##    thin poles, pennants) that the batching left unanchored: both are removed (the beacon, the HUD marker and the amber hook/rail glints stay).
##  - painted floor lettering: every flat Label3D (place names like DOCK PLAZA, SCRAPLINE HALT, `HOP >>`, `^ ^ ^`) and the ground decals that
##    carry words or arrows (MIND THE GAP, KEEP CLEAR, NO LOITERING, BAY 7, painted arrows). Nothing in the game reads them.
##    The one warning that matters in play (GUSTS: DUCK BEHIND THE BAFFLES) stays.
##  - floating grey leftovers: static-batched pieces whose supports were removed (flat grey plates with no prop, pot saucers). Removed
##    only when the piece has no collider below/around it and nothing visible touches it (same test as the probe), small ones only.
## `--no-float177` leaves all of it out; `--float177-log` prints what was removed; `--float177-probe=<file>` writes the census.
const B299 := preload("res://scripts/level/boot299/boot299.gd")   # boot299: the first pass's mesh boxes are listed once (--no-boot299)
const S504 := preload("res://scripts/level/spike504/spike504.gd")   # spike504: the first look's box list is made over a few frames (--no-spike504)
const KEEP_LABEL := "DUCK BEHIND"
const DECALS := ["pier_text", "yard_text", "mast_text", "bay_text", "arrow"]
var L: Node3D
var log_on := false
var stat := { chevrons = 0, bunting = 0, labels = 0, decals = 0, chains = 0, segs = 0, pieces = 0, batches = 0 }
var _passes := 0

func _ready() -> void:
	log_on = OS.get_cmdline_user_args().has("--float177-log")
	for t in [3.0, 9.0, 24.0]: get_tree().create_timer(t).timeout.connect(_pass)

func _pass() -> void:
	_passes += 1
	_wayfind()
	_labels()
	_decals()
	if _passes == 1: await _batches()   # only the first look: later floating pieces are things that move
	if log_on: print("[float177] pass %d removed %s" % [_passes, str(stat)])

# ------------------------------------------------------------------ wayfinding chevrons and bunting
func _wayfind() -> void:
	var w: Node = L.get_node_or_null("WayfindCues")
	if w == null: return
	var kids := w.get_children()
	var drop: Dictionary = {}
	for i in kids.size():
		var mi := kids[i] as MeshInstance3D
		if mi == null: continue
		if mi.mesh is ImmediateMesh:
			# a bunting string = [pennants, cord, pole, pole]
			for k in range(maxi(i - 1, 0), mini(i + 3, kids.size())): drop[kids[k]] = "b"
		elif mi.mesh is ArrayMesh and mi.material_override is ShaderMaterial and not drop.has(mi) and (mi.mesh as ArrayMesh).get_surface_count() == 1 and _is_chevron(mi):
			drop[mi] = "c"
	var snap: Array = w.get("snap") if "snap" in w else []
	for n in drop:
		if not is_instance_valid(n): continue
		if drop[n] == "c": stat.chevrons += 1
		else: stat.bunting += 1
		snap.erase(n)
		n.queue_free()

func _is_chevron(mi: MeshInstance3D) -> bool:
	var a := mi.mesh.get_aabb().size
	return a.y < 0.01 and a.x > 1.0 and a.z > 0.5 and a.z < 1.5

# ------------------------------------------------------------------ floor lettering
func _labels() -> void:
	for n in (B299.kept(L, "label") if B299.ON else L.find_children("*", "Label3D", true, false)):
		var l := n as Label3D
		if l.is_queued_for_deletion(): continue   # (boot299's kept list: one freed this pass is still listed)
		if absf(l.global_transform.basis.z.normalized().y) < 0.7: continue
		if l.text.find(KEEP_LABEL) >= 0: continue
		stat.labels += 1
		l.queue_free()

func _decals() -> void:
	for n in (B299.kept(L, "decal") if B299.ON else L.find_children("*", "Decal", true, false)):
		var d := n as Decal
		if d.is_queued_for_deletion(): continue
		if d.texture_albedo == null: continue
		var f := d.texture_albedo.resource_path.get_file().get_basename()
		if f in DECALS:
			stat.decals += 1
			d.queue_free()

# ------------------------------------------------------------------ loose cables
func _cables() -> void:
	var sp := L.get_world_3d().direct_space_state
	var r := cable_chains(L, sp, true)
	stat.chains += r.loose
	stat.segs += r.removed

## All thin-cylinder MultiMesh chains under `lvl`. A chain is loose when one end touches no collider and no (non-thin) mesh.
## remove = true zeroes loose chains and the flag / lantern instances hanging within 0.5 m of them in sibling MultiMeshes.
## returns { chains, loose, removed }
static func cable_chains(lvl: Node3D, sp: PhysicsDirectSpaceState3D, remove: bool) -> Dictionary:
	var out := { chains = 0, loose = 0, removed = 0 }
	var solid: Array = []   # AABBs of visible non-thin meshes (anchors that have no collider)
	for n in lvl.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null or not m.visible: continue
		var ab := m.mesh.get_aabb()
		var s := [ab.size.x, ab.size.y, ab.size.z]; s.sort()
		if s[2] > 3.0 or s[1] < 0.1: continue   # posts, lamps, small props only (a big mesh's box would make any air near it look held)
		solid.append(m.global_transform * ab)
	for n in lvl.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm == null or not (mm.mesh is CylinderMesh) or mm.instance_count < 2 or (remove and mmi.has_meta("f177_done")): continue
		var cm := mm.mesh as CylinderMesh
		if cm.top_radius > 0.05 or absf(cm.height - 1.0) > 0.01: continue
		# endpoints of every segment
		var segs: Array = []
		for i in mm.instance_count:
			var t: Transform3D = mmi.global_transform * mm.get_instance_transform(i)
			var h: Vector3 = t.basis.y * 0.5
			if h.length() < 0.01: segs.append(null); continue   # already removed
			segs.append([t.origin - h, t.origin + h, t.origin])
		# chain by shared endpoints (0.05 m grid)
		var grid := {}
		for i in segs.size():
			if segs[i] == null: continue
			for e in [0, 1]:
				var k := Vector3i((segs[i][e] * 20.0).round())
				if not grid.has(k): grid[k] = []
				grid[k].append(i)
		var seen := {}
		var chains: Array = []
		for i in segs.size():
			if seen.has(i) or segs[i] == null: continue
			var st := [i]; seen[i] = true
			var members: Array = []
			while not st.is_empty():
				var a: int = st.pop_back(); members.append(a)
				for e in [0, 1]:
					for k in _near(grid, segs[a][e]):
						for b in grid[k]:
							if not seen.has(b): seen[b] = true; st.append(b)
			chains.append(members)
		var removed_pts: Array = []
		for ch in chains:
			out.chains += 1
			# chain ends: endpoints that no other member shares
			var cnt := {}
			for a in ch:
				for e in [0, 1]:
					var k := Vector3i((segs[a][e] * 20.0).round())
					cnt[k] = cnt.get(k, 0) + 1
			var loose := false
			for a in ch:
				for e in [0, 1]:
					var p: Vector3 = segs[a][e]
					if cnt[Vector3i((p * 20.0).round())] != 1 and not _has_single(cnt, p): continue
					if not _anchored(sp, solid, p): loose = true
			if OS.get_cmdline_user_args().has("--float177-log"):
				var e0: Vector3 = segs[ch[0]][0]; var e1: Vector3 = segs[ch[ch.size() - 1]][1]
				print("[float177] cable chain segs=%d from %s ... %s loose=%s" % [ch.size(), str(e0.snapped(Vector3.ONE * 0.1)), str(e1.snapped(Vector3.ONE * 0.1)), str(loose)])
			if not loose: continue
			out.loose += 1
			for a in ch: removed_pts.append(segs[a][2]); out.removed += 1
			if remove:
				for a in ch:
					mm.set_instance_transform(a, Transform3D(Basis.from_scale(Vector3.ZERO), (segs[a][2] - mmi.global_position)))
		if remove and not removed_pts.is_empty():
			mmi.set_meta("f177_done", true)
			# pennants and lanterns hanging off those chains
			for sib in mmi.get_parent().get_children():
				var s2 := sib as MultiMeshInstance3D
				if s2 == null or s2 == mmi or s2.multimesh == null: continue
				var m2 := s2.multimesh
				for j in m2.instance_count:
					var q: Vector3 = (s2.global_transform * m2.get_instance_transform(j)).origin
					if q == s2.global_position: continue
					for rp in removed_pts:
						if q.distance_to(rp) < 0.55:
							m2.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3.ZERO), s2.to_local(q) * 0.0))
							break
	return out

static func _has_single(_cnt: Dictionary, _p: Vector3) -> bool: return false

static func _near(grid: Dictionary, p: Vector3) -> Array:
	var c := Vector3i((p * 20.0).round())
	var r := []
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				var k := c + Vector3i(dx, dy, dz)
				if grid.has(k): r.append(k)
	return r

static func _anchored(sp: PhysicsDirectSpaceState3D, solid: Array, p: Vector3) -> bool:
	var shp := SphereShape3D.new(); shp.radius = 0.6
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = shp; q.transform = Transform3D(Basis(), p)
	if not sp.intersect_shape(q, 1).is_empty(): return true
	var g := AABB(p - Vector3.ONE * 0.4, Vector3.ONE * 0.8)
	for b in solid:
		if (b as AABB).intersects(g): return true
	return false

## plaza.gd `_cables`: the indices whose end touches nothing (probe: PLAZACABLE ... LOOSE; 0 east end, 2 start, 4 east end, 5 end by the
## notices board, 7 both ends). Cable 6 (the long diagonal over the plaza centre, in front of the DOCK PLAZA sign) goes too: its ends hold only on a tree and a tower arm. Cables 1 and 3 stay.
const PLAZA_LOOSE := [0, 2, 4, 5, 6, 7]
static func plaza_cables(all: Array) -> Array:
	if OS.get_cmdline_user_args().has("--no-float177") or all.size() != 8: return all
	var out := []
	for i in all.size():
		if not PLAZA_LOOSE.has(i): out.append(all[i])
	return out

# ------------------------------------------------------------------ floating grey batches
var _boxes: Array = []
func _batches() -> void:
	var sb: Node = L.get_node_or_null("StaticBatches")
	if sb == null: return
	var sp := L.get_world_3d().direct_space_state
	_boxes = []
	if B299.ON:   # boot299: every candidate searched all ~8k meshes in the level (~450 ms in one frame): list their boxes once.
		# Same result: candidates are all StaticBatches children (skipped by the parent test), so hiding one changes no other's answer.
		var all: Array
		if S504.ON:
			var got = await S504.search(self, L, ["MeshInstance3D"], true)
			if got == null: return
			all = got[0]
		else: all = L.find_children("*", "MeshInstance3D", true, false)
		var t0 := Time.get_ticks_usec()
		for n in all:
			if S504.ON:
				if S504.due(t0):
					if not await preload("res://scripts/level/o870/o870.gd").frame(self, true): return
					t0 = Time.get_ticks_usec()
				if not is_instance_valid(n) or not n.is_inside_tree(): continue
			var o := n as MeshInstance3D
			if o.mesh == null or not o.visible or o.get_parent() == sb: continue
			var ob: AABB = o.global_transform * o.mesh.get_aabb()
			if ob.size.length() > 30.0: continue
			_boxes.append(ob)
		if not is_instance_valid(sb): return
	for n in sb.get_children():
		var m := n as MeshInstance3D
		if m == null or m.mesh == null or not m.visible: continue
		var bb: AABB = m.global_transform * m.mesh.get_aabb()
		if bb.size.y > 0.6 or maxf(bb.size.x, bb.size.z) > 3.2 or bb.size.length() < 0.5 or bb.position.y < 0.5 or bb.position.y > 25.0: continue   # flat plates / saucers only
		if _anchored_box(sp, bb, m): continue
		stat.batches += 1
		m.visible = false
		if log_on: print("[float177] batch hidden %s size %s at %s" % [m.name, str(bb.size.snapped(Vector3.ONE * 0.01)), str(bb.get_center().snapped(Vector3.ONE * 0.1))])

func _anchored_box(sp: PhysicsDirectSpaceState3D, bb: AABB, self_m: MeshInstance3D) -> bool:
	var sz := bb.size
	for p in [bb.get_center(), bb.position + Vector3(0.05, 0, 0.05), bb.position + Vector3(sz.x - 0.05, 0, sz.z - 0.05)]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, bb.position.y + 0.1, p.z), Vector3(p.x, bb.position.y - 1.0, p.z))
		if not sp.intersect_ray(q).is_empty(): return true
	var shp := BoxShape3D.new(); shp.size = sz + Vector3.ONE * 0.5
	var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = shp; sq.transform = Transform3D(Basis(), bb.get_center())
	if not sp.intersect_shape(sq, 1).is_empty(): return true
	var g := bb.grow(0.25)
	if B299.ON and self_m.get_parent() == L.get_node_or_null("StaticBatches"):
		for ob: AABB in _boxes:
			if g.intersects(ob): return true
		return false
	for n in L.find_children("*", "MeshInstance3D", true, false):
		var o := n as MeshInstance3D
		if o == self_m or o.mesh == null or not o.visible or o.get_parent() == self_m.get_parent(): continue
		var ob: AABB = o.global_transform * o.mesh.get_aabb()
		if ob.size.length() > 30.0: continue
		if g.intersects(ob): return true
	return false
