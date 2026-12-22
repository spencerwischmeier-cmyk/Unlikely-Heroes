extends Node
## walk162 (`--no-walk162` = off; `--walk162-log` prints what it did): the fall clusters from beta pass 32, plus one sign.
## What the clusters turned out to be (dumped meshes and colliders at each spot, then `--walk162-hammer` = the monkey restarted at each spot,
## with its path printed): none is a visible surface with no collider (`--walk162-audit` found no unsupported tops there).
##  - Pier B (cp8 side, x 80-96, z -16..0): jumps over the 1.1 m edge rail (the guards on the piers are fight-only on purpose: route hops
##    over the rails there), off the open pier end, and out of the 2.8 m grind-rail mouths. Open edges: left as they are.
##  - Mast landing and gallery (cp11): the same, over the rail gaps at the hop-up and the cableway terminal. Left.
##  - Scrapline viaduct (junkyard to plaza, z 47..93, y 0): the floor is whole, but its two side rails are plain edge railings whose
##    guard is up only while a fight is on, so a jump over the 1.1 m rail drops Vesk off the bridge (the ground-level falls at
##    (-2.6, 0, 52.9), (-3.4, 0, 54.2)). It is a walking route over a long drop, so those rails now have an always-up guard (rails31's
##    zone layer: the east rails carry rails66_zone, the west rail's is built here so the Pigeon Park hop-back at z 53.4..57.6 stays open).
##    The collapsed gap in the middle stays a jump.
##  - Sign: "OFF-WORLD BOARDING" (the pier side boarding steps): the lettering was lit, so the sun's shadow of the awning arm
##    lay across "OFF", and the lamp bulb hung right over the top line so its glare sat on the text. The lettering is unshaded
##    now, the dark enamel board is an unshaded copy of its colour (no shadow can lie across it) and the bulb sits 0.5 m higher.
## Colliders and positions only: nothing is added to the picture. Dev: `--walk162-test` (walk162_test.gd).

static var _board_mat: StandardMaterial3D

static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static func on() -> bool: return not a("--no-walk162")

## the viaduct's side rails (x +-4.0, z 47..66.5 and 73..92.5): thin upright boxes. The east ones get rails31's always-up guard (rails66_zone).
## The west one is a route: the stepping pad back from Pigeon Park (traversal case plaza_park_back, over the rail at z 53..58), so
## its guard is built here in two pieces (the same zone layer, 1.1..3.0 m over the foot) and leaves that stretch open.
const ZONE_LAYER := 1 << 10
const WEST_OPEN := Vector2(53.4, 57.6)

static func mark_viaduct_rails(L) -> int:
	var n := 0
	for sb in L.find_children("*", "StaticBody3D", true, false):
		var b := sb as StaticBody3D
		if b.has_meta("rails66_zone") or b.get_child_count() == 0: continue
		var cs := b.get_child(0) as CollisionShape3D
		if cs == null or not (cs.shape is BoxShape3D): continue
		var gt: Transform3D = b.global_transform * cs.transform
		var sz: Vector3 = (cs.shape as BoxShape3D).size
		if absf(gt.basis.x.x) < 0.99 or absf(gt.basis.y.y) < 0.99: continue
		if absf(absf(gt.origin.x) - 4.0) > 0.12 or sz.x > 0.4 or sz.y < 0.8 or sz.y > 1.6 or sz.z < 10.0: continue
		if gt.origin.z < 46.0 or gt.origin.z > 94.0 or absf(gt.origin.y - 0.55) > 0.3: continue
		if gt.origin.x > 0.0:
			b.set_meta("rails66_zone", true); n += 1
		else:
			var z0 := gt.origin.z - sz.z * 0.5; var z1 := gt.origin.z + sz.z * 0.5
			if gt.origin.z < 70.0:       # the south span (the north span's west rail has no way over it)
				for seg in [Vector2(z0, WEST_OPEN.x), Vector2(WEST_OPEN.y, z1)]:
					if seg.y - seg.x > 0.5: _guard(L, gt.origin.x, seg.x, seg.y); n += 1
			else:
				b.set_meta("rails66_zone", true); n += 1
	return n

static func _guard(L, x: float, z0: float, z1: float) -> void:
	var g := StaticBody3D.new(); g.name = "Walk162Guard"; g.collision_layer = ZONE_LAYER; g.collision_mask = 0
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(0.2, 1.9, z1 - z0); cs.shape = bx; g.add_child(cs)
	L.add_child(g); g.global_position = Vector3(x, 2.05, (z0 + z1) * 0.5)

func _ready() -> void:
	if not on(): return
	_apply.call_deferred()

func _apply() -> void:
	var L = get_parent()
	if L == null or not L.is_inside_tree(): return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var n := mark_viaduct_rails(L)
	var s := _sign(L)
	if a("--walk162-log"): print("[walk162] viaduct rails %d, sign fixed %s" % [n, s])

func _sign(L) -> bool:
	for l in L.find_children("*", "Label3D", true, false):
		var lb := l as Label3D
		if not lb.text.begins_with("OFF-WORLD") or lb.has_meta("walk162"): continue
		lb.shaded = false; lb.set_meta("walk162", true)
		var lp := lb.global_position
		# the enamel board behind the lettering: lit, it took the sun's awning-arm shadow as a black blob; an unshaded copy of its colour does not
		for bm in L.find_children("*", "MeshInstance3D", true, false):
			var bi := bm as MeshInstance3D
			if bi.mesh is BoxMesh and absf((bi.mesh as BoxMesh).size.z - 0.08) < 0.005 and bi.global_position.distance_to(lp) < 0.3:
				if _board_mat == null:
					_board_mat = StandardMaterial3D.new(); _board_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					_board_mat.albedo_color = Color(0.2, 0.145, 0.1)
				bi.material_override = _board_mat; break
		for m in L.find_children("*", "MeshInstance3D", false, false):
			var mi := m as MeshInstance3D
			if ((mi.mesh is SphereMesh and (mi.mesh as SphereMesh).radius < 0.2) or float(mi.get_meta("bulb531", 1.0)) < 0.2) and absf(mi.global_position.x - lp.x) < 0.2 and absf(mi.global_position.z - lp.z) < 0.4 and mi.global_position.y > lp.y and mi.global_position.y - lp.y < 1.0:
				mi.position.y += 0.5
				return true
		return false
	return false
