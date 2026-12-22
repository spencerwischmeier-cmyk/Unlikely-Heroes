extends Node
## clutter151 apply (--clutter151): walks clutter151_list.gd and removes or moves the listed things. Props are handled while the
## level is still being built (before the static batcher collects), scatter leftovers, fx and life spots a few frames later.
## --clutter151-log prints what each entry matched (and warns about entries that matched nothing).
const D506 := preload("res://scripts/level/draw506/draw506.gd")   # its put() moves an instance and its shadow
const List := preload("res://scripts/level/clutter151/clutter151_list.gd")
const S495 := preload("res://scripts/level/stuck495/stuck495.gd")   # stuck495
const P303 := preload("res://scripts/level/phys303/phys303.gd")
## phys303: the sweeps (every 12 physics ticks for the level's first ~12 s) walked the whole tree up to six times each
## (~75 ms, one tick in twelve). Chaos groups and decals use boot299's kept lists (--no-boot299); the fx entry's
## particles and lights use the same mechanism, kind "fx" (--no-phys303)
var _log := OS.get_cmdline_user_args().has("--clutter151-log")
var _test := OS.get_cmdline_user_args().has("--clutter151-test")
var _L: Node3D
var _hits := {}          # entry id -> total matches so far (all sweeps)
var _gone := {}          # "<multimesh id>:<index>" -> true (chaos instances already shrunk away)
const SWEEP_EVERY := 12  # physics frames between chaos sweeps
const B299 := preload("res://scripts/level/boot299/boot299.gd")   # boot299: kept node lists + cheap distance test first (--no-boot299)
const SWEEP_UNTIL := 1500   # fix158: keep watching for late panic spawns this long (about 25 s): the scatter pass can land late on a slow load

func _ready() -> void:
	_L = get_parent()
	var t := get_tree()   # fix158: the level can be freed while this waits (quit to title): check after every await
	await t.process_frame
	if not is_inside_tree(): return
	_run("prop")
	for i in 8:
		await t.physics_frame
		if not is_inside_tree(): return
	# fix158: the panic scatter (layout/scatter.gd) drops its props a few physics frames after IT is ready, which on a slow / headless load can be after
	# this node's first sweeps. So the chaos entries are swept again and again for a while (instances already removed are remembered) and the
	# one-off fx / life entries are retried until they find their thing.
	var f := 0
	while f < SWEEP_UNTIL:
		_run("chaos"); _run("fx"); _run("life")
		for i in SWEEP_EVERY:
			await t.physics_frame
			if not is_inside_tree(): return
		f += SWEEP_EVERY
	if _log or _test: _report()
	if _test: get_tree().quit(1 if _failed() else 0)

## an entry passes when it matched something, or when it matched nothing because the (random, physics-checked) scatter never dropped
## anything inside its radius this run: the scatter finished and nothing is left to see there
func _failed() -> bool:
	for it: Dictionary in List.ITEMS:
		if it.get("on", true) == false or _hits.get(it.id, 0) > 0: continue
		if not _scatter_done() or _left(it) > 0 or it.what != "chaos": return true
	return false

func _scatter_done() -> bool:
	var s := _L.get_node_or_null("ChaosScatter")
	return s == null or not s.is_physics_processing()

## chaos things still standing / visible inside the entry's radius
func _left(it: Dictionary) -> int:
	var n := 0
	var at: Vector3 = it.at
	for k in _L.find_children("Chaos_*", "Node3D", true, false):
		if k is MultiMeshInstance3D:
			var mmi := k as MultiMeshInstance3D
			if mmi.multimesh == null: continue
			var xfs: Array = mmi.get_meta("xfs", [])
			for i in mini(xfs.size(), mmi.multimesh.instance_count):
				if not _gone.has("%d:%d" % [mmi.multimesh.get_instance_id(), i]) and (mmi.global_transform * (xfs[i] as Transform3D).origin - at).length() <= it.r: n += 1
		elif k.get_parent() == _L:
			for c in k.get_children():
				if c is Node3D and (c as Node3D).visible and ((c as Node3D).global_position - at).length() <= it.r: n += 1
	return n

func _report() -> void:
	for it: Dictionary in List.ITEMS:
		if it.get("on", true) == false: continue
		print("[clutter151] ", it.id, " ", it.act, " matched ", _hits.get(it.id, 0))
		if it.what == "chaos" and _hits.get(it.id, 0) == 0:
			print("[clutter151]   nothing spawned inside the radius this run (scatter done: ", _scatter_done(), ", left: ", _left(it), ")")
			_nearest(it)
	print("[clutter151] TEST ", "FAIL" if _failed() else "PASS")

## why did a chaos entry match nothing: the closest few batched instances of any kind (dev output)
func _nearest(it: Dictionary) -> void:
	var c := []
	for k in _L.find_children("Chaos_*", "MultiMeshInstance3D", true, false):
		for t in (k as MultiMeshInstance3D).get_meta("xfs", []):
			var p: Vector3 = (k as Node3D).global_transform * (t as Transform3D).origin
			c.append([p.distance_to(it.at), String(k.name), p.snapped(Vector3.ONE * 0.1)])
	c.sort_custom(func(a, b): return a[0] < b[0])
	print("[clutter151]   nearest: ", c.slice(0, 4))

var _boxes := {}      # load614: instance id -> box, for the length of one pass (each of the 8 items measured the whole level again)
func _run(kind: String) -> void:
	_boxes.clear()
	for it: Dictionary in List.ITEMS:
		if it.what != kind or it.get("on", true) == false: continue
		if kind != "chaos" and kind != "prop" and _hits.get(it.id, 0) > 0: continue   # moves / removals happen once
		var n := 0
		match kind:
			"prop": n = _prop(it)
			"fx": n = _fx(it)
			"chaos": n = _chaos(it)
			"life": n = _life(it)
		_hits[it.id] = _hits.get(it.id, 0) + n

## model / box groups: the children of the docks node (or of the level) whose meshes' centre is near
func _prop(it: Dictionary) -> int:
	var best: Node3D = null; var bd := 1e9
	var roots := []
	for c in _L.get_children():
		if String(c.name).begins_with("Spread_docks"): roots.append_array(c.get_children())
		else: roots.append(c)
	for c in roots:
		if not (c is Node3D) or c == self: continue
		var id: int = c.get_instance_id()
		if not L614.ON or not _boxes.has(id): _boxes[id] = _box(c)
		var box: AABB = _boxes[id]
		if box.size == Vector3.ZERO: continue
		if maxf(box.size.x, maxf(box.size.y, box.size.z)) > it.get("maxd", 8.0): continue
		var d: float = (box.get_center() - (it.at as Vector3)).length()
		if d > it.r or d >= bd: continue
		if it.hint != "" and not _sig(c).contains(it.hint): continue
		best = c; bd = d
	if best == null: return 0
	_act(best, it)
	_boxes.erase(best.get_instance_id())
	return 1

const L614 := preload("res://scripts/level/load614/load614.gd")
func _box(n: Node3D) -> AABB:
	var out := AABB(); var have := false
	var st: Array = [n]
	while not st.is_empty():
		var k: Node = st.pop_back()
		for c in k.get_children(): st.append(c)
		var mi := k as MeshInstance3D
		if mi == null or mi.mesh == null: continue
		var tf := _to_level(mi)
		var a: AABB = tf * mi.mesh.get_aabb()
		out = a if not have else out.merge(a)
		have = true
	return out

## transform of a node relative to the level (works before the level is in the tree)
func _to_level(n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var k: Node = n
	while k != null and k != _L:
		if k is Node3D: t = (k as Node3D).transform * t
		k = k.get_parent()
	return _L.global_transform * t if _L.is_inside_tree() else _L.transform * t

func _sig(n: Node) -> String:
	var s := ""
	var st: Array = [n]
	while not st.is_empty():
		var k: Node = st.pop_back()
		for c in k.get_children(): st.append(c)
		if k.scene_file_path != "": s += k.scene_file_path.get_file() + " "
		s += String(k.name) + " "
	return s

func _act(n: Node3D, it: Dictionary) -> void:
	if it.act == "remove":
		n.get_parent().remove_child(n); n.queue_free()
	else:
		n.global_position += (it.to as Vector3) - (it.at as Vector3)

## particles and lights near a point
func _fx(it: Dictionary) -> int:
	var n := 0
	for k in (B299.kept(_L, "fx").duplicate() if P303.ON else _L.find_children("*", "Node3D", true, false)):
		if not (k is GPUParticles3D or k is CPUParticles3D or k is OmniLight3D or k is SpotLight3D): continue
		if P303.ON and not (is_instance_valid(k) and k.is_inside_tree()): continue   # (taken out by an earlier entry this sweep)
		if ((k as Node3D).global_position - (it.at as Vector3)).length() > it.r: continue
		_act(k as Node3D, it); n += 1
	return n

## panic leftovers (scatter pass): skycar models and the batched rubble / cone / luggage instances.
## fix158: batched instances are read from the "xfs" meta chaos.gd keeps (the headless renderer cannot read transforms back, which is why
## luggage never matched in headless runs), and each instance is only counted once.
func _chaos(it: Dictionary) -> int:
	var n := 0
	var at: Vector3 = it.at
	var hints: PackedStringArray = String(it.get("hint", "")).split("|", false)   # optional name filter, e.g. "cone|rubble"
	for k in (B299.kept(_L, "chaos") if B299.ON else _L.find_children("Chaos_*", "Node3D", true, false)):
		var kn := String(k.name).to_lower()
		if k is MultiMeshInstance3D:
			if not hints.is_empty() and not _named(kn, hints): continue
			var mmi := k as MultiMeshInstance3D
			var mm := mmi.multimesh
			if mm == null: continue
			var xfs: Array = mmi.get_meta("xfs", [])
			var cnt := mini(mm.instance_count, xfs.size()) if not xfs.is_empty() else mm.instance_count
			var gx := mmi.global_transform
			for i in cnt:
				if B299.ON:   # boot299: the same test in the cheap order (distance first, no key string for the far ones)
					var o0: Vector3 = (xfs[i] as Transform3D).origin if not xfs.is_empty() else mm.get_instance_transform(i).origin
					if (gx * o0 - at).length() > it.r: continue
				var key := "%d:%d" % [mm.get_instance_id(), i]
				if _gone.has(key): continue
				var o: Vector3 = (xfs[i] as Transform3D).origin if not xfs.is_empty() else mm.get_instance_transform(i).origin
				if (mmi.global_transform * o - at).length() > it.r: continue
				D506.put(mm, i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), o))
				_gone[key] = true
				S495.litter_gone(mmi, i)     # stuck495: its solid box goes with it
				n += 1
		elif k.get_parent() == _L:
			for c in k.get_children():
				if not hints.is_empty() and not _named(kn, hints) and not _named(String(c.name).to_lower(), hints): continue
				if c is Node3D and (c as Node3D).visible and ((c as Node3D).global_position - at).length() <= it.r:
					_hide(c as Node3D); n += 1
	if it.get("decals", false): _decals(it)
	return n

static func _named(n: String, hints: PackedStringArray) -> bool:
	for h in hints:
		if n.contains(h): return true
	return false

## fix158: the blue-grey spill left where the sky car was: oil / scorch ground decals (Forward+ only) inside the entry's radius
func _decals(it: Dictionary) -> void:
	for d in (B299.kept(_L, "decal") if B299.ON else _L.find_children("*", "Decal", true, false)):
		var dc := d as Decal
		if not dc.visible or (dc.global_position - (it.at as Vector3)).length() > it.r: continue
		var tex := dc.texture_albedo.resource_path.get_file() if dc.texture_albedo != null else ""
		if tex == "" or tex.begins_with("oil"): dc.visible = false

## hide (never free: the liberation pass keeps references to the chaos fires and smoke) and switch the colliders off
func _hide(c: Node3D) -> void:
	c.visible = false
	if c is CollisionObject3D: c.process_mode = Node.PROCESS_MODE_DISABLED
	for cs in c.find_children("*", "CollisionShape3D", true, false): (cs as CollisionShape3D).set_deferred("disabled", true)
	if c is GPUParticles3D: (c as GPUParticles3D).emitting = false
	if c is CPUParticles3D: (c as CPUParticles3D).emitting = false

## life43 ambient spots
func _life(it: Dictionary) -> int:
	var lf := _L.get_node_or_null("Life43")
	if lf == null: return 0
	var n := 0
	for g in lf.groups.duplicate():
		if g.d.get("k", "") != it.hint: continue
		if ((g.at as Vector3) - (it.at as Vector3)).length() > it.r: continue
		if it.act == "remove": lf.groups.erase(g)
		else:
			var d: Dictionary = g.d.duplicate(); d.at = it.to; g.d = d; g.at = it.to
		n += 1
	return n
