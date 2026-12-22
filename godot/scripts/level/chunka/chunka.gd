extends Node
## chunka: visual pass 1 items 2, 3 and 6 that Spencer approved 2026-12-09 (report: /mnt/project-files/manager/chunka/).
## `--no-chunka` skips all of it (areas/zzz_chunka.gd); `--no-chunka-boards|roof|cone|poke` skip one fix; `--chunka-log`
## prints what was changed.
##   boards: the blank cloth banners and steel sheets (react44/react71 swing props) on Pier A and Pier C are taken out
##   roof:   Depot 7's teal "top trim band" was one solid 28.6 x 32.6 m slab covering the real roof (grey slabs, skylights,
##           the vents stand on them); it becomes the band round the edge that the comment meant
##   cone:   the bare grey cone under the Twin Lines secret roost (w_secrets.gd), floating over the junkyard exit lane
##   poke:   below84's underside rock spikes, roots and pipes whose tops stick up through a deck below them (the brown
##           block and white hex prism on Market Terrace's upper tier; 39 pieces level-wide) are hidden. Multimesh
##           transforms read as identity under --headless, so this only acts in a rendered run.

const Rects := ["pier_a", "pier_c"]
var _log := OS.get_cmdline_user_args().has("--chunka-log")
var L: Node3D

func _ready() -> void:
	_run.call_deferred()

func _off(k: String) -> bool:
	return OS.get_cmdline_user_args().has("--no-chunka-" + k)

func _run() -> void:
	while Game.level == null or Game.player == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 5:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not _off("roof"): _roof()
	if not _off("cone"): _cone()
	if not _off("poke"): _poke()
	if not _off("boards"): _boards()

func _p(s: String) -> void:
	if _log: print("[chunka] ", s)

# ------------------------------------------------------------ Pier A / Pier C blank boards
func _boards() -> void:
	var systems: Array = []
	for n in ["React44", "React71"]:
		var r: Node = L.get_node_or_null(n)
		if r != null and "items" in r: systems.append(r)
	# the props are placed one cluster per physics frame: wait until every system has finished
	var t := 0
	while t < 1200:
		var ready := true
		for r in systems: if not r.stats.ready: ready = false
		if ready: break
		await get_tree().physics_frame; t += 1
	var rects: Array = []
	for k in Rects: if L.islands.has(k): rects.append((L.islands[k] as Rect2).grow(2.0))
	var n := 0
	for r in systems:
		for it in (r.items as Array).duplicate():
			if not (it.get("sub", "") in ["banner", "sheet"]) or not is_instance_valid(it.node): continue
			var root: Node3D = (it.node as Node3D).get_parent()
			var gp := root.global_position
			var hit := false
			for rc in rects: if (rc as Rect2).has_point(Vector2(gp.x, gp.z)): hit = true
			if not hit: continue
			for arr in [r.items, r.near, r.active, r.resting]: (arr as Array).erase(it)
			_p("board %s at %s (%s)" % [it.sub, gp.snapped(Vector3(.1, .1, .1)), r.name])
			root.queue_free(); n += 1
	_p("boards removed %d" % n)

# ------------------------------------------------------------ Depot 7 roof
func _roof() -> void:
	for node in L.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if not (mi.mesh is BoxMesh) or not ((mi.mesh as BoxMesh).size - Vector3(28.6, 0.5, 32.6)).is_zero_approx(): continue
		var m: Material = mi.get_active_material(0)
		var sx := 14.3; var sz := 16.3; var w := 0.6
		for b in [[Vector3(0, 0, -sz + w / 2), Vector3(sx * 2, 0.5, w)], [Vector3(0, 0, sz - w / 2), Vector3(sx * 2, 0.5, w)],
				[Vector3(-sx + w / 2, 0, 0), Vector3(w, 0.5, sz * 2 - w * 2)], [Vector3(sx - w / 2, 0, 0), Vector3(w, 0.5, sz * 2 - w * 2)]]:
			var bm := BoxMesh.new(); bm.size = b[1]
			var e := MeshInstance3D.new(); e.mesh = bm; e.material_override = m; e.name = "Chunka_roof_band"
			e.transform = mi.transform.translated_local(b[0])
			mi.get_parent().add_child(e)
		_p("roof slab -> band at %s" % mi.global_position.snapped(Vector3(.1, .1, .1)))
		mi.queue_free()

# ------------------------------------------------------------ the Twin Lines roost's cone
func _cone() -> void:
	for c in L.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null: continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		if b.get_center().distance_to(Vector3(13.3, 1.6, 80.0)) < 0.6 and absf(b.size.y - 3.8) < 0.3:
			_p("roost cone at %s" % b.get_center().snapped(Vector3(.1, .1, .1)))
			mi.queue_free()

# ------------------------------------------------------------ underside bits poking up through a deck
func _poke() -> void:
	var B: Node = L.get_node_or_null("Below84")
	if B == null: return
	var ss := L.get_world_3d().direct_space_state
	var hid := {}
	for nm in ["UnderSpikes", "UnderRoots", "UnderPipes"]:
		var mmi := B.get_node_or_null(nm) as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null: continue
		var mm := mmi.multimesh
		var ab: AABB = preload("res://scripts/level/dangle687/dangle687.gd").box(mm.mesh)      # dangle687: the box of the shape it stands in for, so the same ones are hidden
		var list: Array = []
		for i in mm.instance_count:
			var b: AABB = (mmi.global_transform * mm.get_instance_transform(i)) * ab
			if b.size.y < 0.05: continue
			var top := Vector3(b.get_center().x, b.end.y, b.get_center().z)
			# a buried top is fine (that's the slab it hangs from)
			var pq := PhysicsPointQueryParameters3D.new(); pq.position = top - Vector3(0, 0.1, 0)
			if not ss.intersect_point(pq, 1).is_empty(): continue
			var q := PhysicsRayQueryParameters3D.create(top + Vector3(0, 0.05, 0), Vector3(top.x, b.position.y + 0.2, top.z))
			var h := ss.intersect_ray(q)
			if h.is_empty() or h.normal.y < 0.7 or h.position.y > top.y - 0.15: continue
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), mm.get_instance_transform(i).origin))
			list.append(i)
			_p("%s #%d pokes %.1f m through the deck at %s" % [nm, i, top.y - h.position.y, top.snapped(Vector3(.1, .1, .1))])
		hid[nm] = list
		_p("%s hidden %d" % [nm, list.size()])
	# each pipe has a lamp bead at its end, made in the same order
	var lamps := B.get_node_or_null("UnderLamps") as MultiMeshInstance3D
	if lamps and lamps.multimesh and hid.has("UnderPipes"):
		for i in hid.UnderPipes:
			if i < lamps.multimesh.instance_count:
				lamps.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), lamps.multimesh.get_instance_transform(i).origin))
