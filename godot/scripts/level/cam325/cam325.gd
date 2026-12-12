extends RefCounted
## cam325 (`--no-cam325` = off): camera blocks from beta pass 46, as more units for cam187's lens-cover director (cam187._refresh adds
## `units()` every 2 s; hidden and shown through lens_hide like every other unit).
##  - PLAZA SHOP AWNINGS (pass 46 item 2, ~18 s: the lens swung through a tan / teal striped awning, which filled the picture for 3
##    frames). The plaza merges every primitive into one mesh per material (areas/plaza.gd _merge_static), so the three shops' cloth
##    awnings (The Rusty Kettle f2e6c8 / 2a8c8a, Gizmart Bulk, Lucky Lug Nut) had no mesh of their own: cam187 registers awnings by
##    their own cloth mesh and found none, and cam254 only splits out the slats that have a collider (not the valances). Now the
##    merge puts each shop's awning cloth into meshes of its own (one per stripe colour, +6 draw calls), and each shop's awning is one
##    unit: those meshes plus the slat meshes cam254 split out under the slat bodies.
##  - CRANE DROPS (pass 46 item 1, ~55 s "a cream crate covering the left third"): the crates the arena trolley drops mid-fight
##    (yard_life._drop: a 1.3 m painted box with a hazard plate, no collider, 5 s on the ground) are made after cam187 / cam220 list
##    their units and have no body for cam146, so nothing could hide one. A landed drop is a unit (a falling one never is: it is the
##    attack's tell), and cam187 relists at once when one lands.
##  - ARENA BACK DRESSING: see _arena_back (bale stacks past cam220's arena rect).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cam325")

# ---------------------------------------------------------------- plaza awnings
static var _aw := {}          # shop title -> { meshes: [merged MeshInstance3D], src: [original MeshInstance3D] }

## plaza.gd shop(): a piece of a shop's awning cloth (slat or valance)
static func mark_awning(mi: MeshInstance3D, shop: String) -> void:
	if not ON or mi == null: return
	mi.set_meta(&"cam325_aw", shop)

## plaza.gd _merge_static: the merge group for this piece (its own per shop) and a note of the source piece
static func merge_key(mi: MeshInstance3D, m: Material) -> Variant:
	if not ON or not mi.has_meta(&"cam325_aw"): return m
	var shop := String(mi.get_meta(&"cam325_aw"))
	if not _aw.has(shop): _aw[shop] = { meshes = [], src = [] }
	_aw[shop].src.append(mi)
	return "%s|%d" % [shop, m.get_instance_id()]

## plaza.gd _merge_static: a merged mesh made from a merge_key group
static func merged(out: MeshInstance3D, key: Variant) -> void:
	if not (key is String): return
	var shop := String(key).get_slice("|", 0)
	out.name = "PlazaAwning"
	out.set_meta(&"cam187", true)        # the static batcher leaves it alone (hideable)
	out.set_meta(&"cam325_aw", shop)
	if _aw.has(shop): _aw[shop].meshes.append(out)

static func _awning_units() -> Array:
	var out: Array = []
	for shop in _aw:
		var e: Dictionary = _aw[shop]
		var ms: Array = []
		for m in e.meshes: if is_instance_valid(m) and (m as Node).is_inside_tree(): ms.append(m)
		if ms.is_empty(): continue
		# the slat triangles cam254 split out under the slat bodies (children of the original pieces)
		for s in e.src:
			if not is_instance_valid(s): continue
			for c in (s as Node).find_children("*", "MeshInstance3D", true, false):
				if (c as MeshInstance3D).mesh != null: ms.append(c)
		out.append({ ms = ms, box = AABB(), name = "awning325:" + String(shop), key = hash("awning325:" + String(shop)) })
	return out

# ---------------------------------------------------------------- crane drops
static func _drop_units(L: Node) -> Array:
	var out: Array = []
	var life: Node = L.get_node_or_null("Spread_yard/YardLife")
	if life == null or not ("drops" in life): return out
	for d in life.drops:
		if not d.landed or not is_instance_valid(d.node): continue
		var ms: Array = []
		for c in (d.node as Node).get_children(): if c is MeshInstance3D and (c as MeshInstance3D).mesh != null: ms.append(c)
		if not ms.is_empty(): out.append({ ms = ms, box = AABB(), name = "drop325", key = hash(d.node) })
	return out

## landed drops now (cam187 relists when this changes)
static func landed(L: Node) -> int:
	var life: Node = L.get_node_or_null("Spread_yard/YardLife") if L else null
	if life == null or not ("drops" in life): return 0
	var n := 0
	for d in life.drops: if d.landed: n += 1
	return n

# ---------------------------------------------------------------- arena back dressing
## (pass 46 item 1, ~45 s "a pallet stack in the bottom centre"): the Crane Bot stage runs from z -192 to -117 (arena_look.gd), but
## cam220 only makes units inside L.islands.arena grown 6 m (z -166 .. -108). The dressing at the foundry end (arena_look._dress:
## bale stacks three high at z -170 and -183.5, drums) lies past that, so no unit and nothing to hide. Its multimesh instances become
## units by cam220's own rules (1 m+, 0.5 m+ tall, under MAX_D), touching ones of one multimesh merged into a stack (cam293.stack_mm).
static var _back: Array = []
static var _back_done := false
static func _arena_back(L: Node) -> Array:
	if not _back_done:
		var host: Node = L.get_node_or_null("ArenaDress")
		if host == null or host.get_child_count() == 0: return []
		_back_done = true
		var C220 := preload("res://scripts/level/cam220/cam220.gd")
		var listed := {}
		for u in C220._units:
			for e in u.get("mm", []): listed["%d:%d" % [(e.n as Object).get_instance_id(), e.i]] = true
		for n in host.get_children():
			if not (n is MultiMeshInstance3D): continue
			var mmi := n as MultiMeshInstance3D
			var mm := mmi.multimesh
			if mm == null or mm.mesh == null or mm.instance_count > 64 or mmi.layers == 0: continue
			var ma: AABB = mm.mesh.get_aabb()
			for i in mm.instance_count:
				if listed.has("%d:%d" % [mmi.get_instance_id(), i]): continue
				var xf: Transform3D = mm.get_instance_transform(i)
				var g: Transform3D = mmi.global_transform * xf
				var bx: AABB = g * ma
				var big := maxf(bx.size.x, maxf(bx.size.y, bx.size.z))
				if big < 1.0 or bx.size.y < 0.5 or big > C220.MAX_D: continue
				_back.append({ ms = [], mm = [{ n = mmi, i = i, xf = xf, g = g }], lb = [], box = bx, c = bx.get_center(), name = "c220mm:" + String(mmi.name), key = hash("c325:%d:%d" % [mmi.get_instance_id(), i]) })
		preload("res://scripts/level/cam293/cam293.gd").stack_mm(_back, C220.MAX_D * 0.5)
		for u in _back: u.name = "back325:" + String(u.name).trim_prefix("c220mm:")
	var out: Array = []
	var pl: Node3D = Game.player
	if pl == null: return out
	var p := pl.global_position
	for u in _back:
		if not is_instance_valid(u.mm[0].n): continue
		var c: Vector3 = u.c
		if absf(c.x - p.x) < 14.0 and absf(c.z - p.z) < 14.0: out.append(u)
	return out

## cam187._refresh adds these
static func units(L: Node) -> Array:
	if not ON or L == null: return []
	return _awning_units() + _drop_units(L) + _arena_back(L)
