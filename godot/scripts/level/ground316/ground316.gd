extends Node
## ground316 (H117, 2026-12-12): props that float above or sink into what they stand on.
## ground316_probe.gd measured every resting piece in level 1 (5,054 prop clusters) against the drawn floor under it.
## Most of its big numbers are by design (trees and shrubs set into soil, the junk heaps, crashed sky cars nosed in,
## sign posts carried down through decks, lanterns and lifebuoys hung on rails), and were left. The one repeated fault
## was the panic clutter (layout/chaos.gd): it turns a prop about its base, so
##   a tipped-over cone swung half its square foot (0.21 m) under the floor,
##   a suitcase laid on its side was lifted a flat 0.2 m and hovered 5-7 cm over the ground,
##   sandbags, sawhorses and kit crates sat a few cm off or into uneven decks.
## On the sixth physics frame (after layout/scatter.gd has dropped its clusters) each of those pieces is set down so its lowest point meets the floor under it (game
## collision, the clutter's own colliders left out), when the miss is 1.5 cm-40 cm up or 4 cm-40 cm down. The
## multimesh instance and its "xfs" record (systems/liberation.gd tidies from it) move together. Rubble, the stall
## wreck and the tipped luggage carts are left: they are meant to lie broken into the deck.
## PC only at first; ground321 turned it on for phones too (sync_batcher keeps the phone batcher's watch record right). `--no-ground316` leaves it all out; `--ground316-log` prints
## each move.
const Device := preload("res://scripts/device.gd")
const KINDS := ["Chaos_cone", "Chaos_suitcase_teal", "Chaos_suitcase_coral", "Chaos_suitcase_mustard", "Chaos_duffel",
	"Chaos_sandbags", "Chaos_sawhorse", "Chaos_kit_crate_small", "Chaos_kit_crate"]
const UP_MAX := 0.4
var L: Node3D
var _frames := 0
var log_on := OS.get_cmdline_user_args().has("--ground316-log")
var moved := 0
var _low := {}   # mesh -> its vertices

static func on() -> bool:
	var a := OS.get_cmdline_user_args()
	return not a.has("--no-ground316") and (not Device.phone() or not a.has("--no-ground321"))   # ground321: phones too

## the phone batcher watched instance 0 of each multimesh it will unroll and drops one that moved: tell it the new pose
static func sync_batcher(mi: MultiMeshInstance3D) -> void:
	var b: Node = Game.main.get_node_or_null("ZzzBatcher") if Game.main else null
	if b == null or not ("cands" in b): return
	for c in b.cands:
		if c.size() == 4 and c[0] == mi: c[3] = mi.multimesh.get_instance_transform(0)

static func build(L) -> void:
	var n := new(); n.name = "Ground316"; L.add_child(n)

func _ready() -> void:
	L = get_parent()

func _physics_process(_dt: float) -> void:
	_frames += 1
	if _frames < 6: return   # after layout/scatter.gd drops its clusters (its third physics frame)
	set_physics_process(false)
	var mmis: Array = []
	var ex: Array[RID] = []
	for n in L.get_children():
		if not String(n.name).begins_with("Chaos_"): continue
		for c in n.get_children():
			if c is MultiMeshInstance3D and (KINDS.has(String(c.name)) or (c.name == &"Chaos_kit_barrel" and not OS.get_cmdline_user_args().has("--no-ground321"))): mmis.append(c)   # ground321: + kit barrels (2 cm up)
			elif c is CollisionObject3D: ex.append((c as CollisionObject3D).get_rid())
	var space := L.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new(); q.exclude = ex; q.collide_with_areas = false
	for mi in mmis:
		var mm: MultiMesh = (mi as MultiMeshInstance3D).multimesh
		var verts := _verts(mm.mesh)
		if verts.is_empty(): continue
		var xfs: Array = mi.get_meta("xfs", [])
		var g: Transform3D = (mi as Node3D).global_transform
		for i in mm.instance_count:
			# the "xfs" record, not the multimesh: a headless run (the test battery) reads multimesh transforms back as identity
			var xf: Transform3D = xfs[i] if i < xfs.size() else mm.get_instance_transform(i)
			var w := g * xf
			var lo := INF; var at := Vector3.ZERO
			for v in verts:
				var p := w.basis * v
				if p.y < lo: lo = p.y; at = p
			var bottom := w.origin + at
			q.from = bottom + Vector3(0, UP_MAX + 0.05, 0); q.to = bottom - Vector3(0, UP_MAX + 0.05, 0)
			var h := space.intersect_ray(q)
			if h.is_empty() or (h.normal as Vector3).y < 0.7 or not (h.collider is StaticBody3D): continue
			var d: float = (h.position as Vector3).y - bottom.y   # + raise (sunk), - lower (floating)
			if (d < -0.015 and d > -UP_MAX) or (d > 0.04 and d < UP_MAX):
				var lift := g.basis.inverse() * Vector3(0, d, 0)
				xf.origin += lift
				mm.set_instance_transform(i, xf)
				if i < xfs.size(): xfs[i] = xf
				moved += 1
				if log_on: print("[ground316] %s/%s#%d %s %+.3f" % [mi.get_parent().name, mi.name, i, str(w.origin.snapped(Vector3.ONE * 0.01)), d])
		sync_batcher(mi)
	if log_on: print("[ground316] set down %d clutter pieces" % moved)

func _verts(m: Mesh) -> PackedVector3Array:
	if _low.has(m): return _low[m]
	var out := PackedVector3Array()
	if m is ArrayMesh or m is PrimitiveMesh:
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			if a.size() > Mesh.ARRAY_VERTEX and a[Mesh.ARRAY_VERTEX] is PackedVector3Array: out.append_array(a[Mesh.ARRAY_VERTEX])
	_low[m] = out
	return out
