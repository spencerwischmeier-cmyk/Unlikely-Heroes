extends Node
## clutter151 apply (--clutter151): walks clutter151_list.gd and removes or moves the listed things. Props are handled while the
## level is still being built (before the static batcher collects), scatter leftovers, fx and life spots a few frames later.
## --clutter151-log prints what each entry matched (and warns about entries that matched nothing).
const List := preload("res://scripts/level/clutter151/clutter151_list.gd")
var _log := OS.get_cmdline_user_args().has("--clutter151-log")
var _L: Node3D

func _ready() -> void:
	_L = get_parent()
	await get_tree().process_frame
	_run("prop")
	for i in 8: await get_tree().physics_frame
	_run("chaos"); _run("fx"); _run("life")
	for i in 150: await get_tree().physics_frame   # the scatter pass of far clusters can land a little later: sweep again
	_run("chaos", true)

func _run(kind: String, again := false) -> void:
	for it: Dictionary in List.ITEMS:
		if it.what != kind or it.get("on", true) == false: continue
		var n := 0
		match kind:
			"prop": n = _prop(it)
			"fx": n = _fx(it)
			"chaos": n = _chaos(it)
			"life": n = _life(it)
		if _log or (n == 0 and not again): print("[clutter151] ", it.id, " ", it.act, " matched ", n)

## model / box groups: the children of the docks node (or of the level) whose meshes' centre is near
func _prop(it: Dictionary) -> int:
	var best: Node3D = null; var bd := 1e9
	var roots := []
	for c in _L.get_children():
		if String(c.name).begins_with("Spread_docks"): roots.append_array(c.get_children())
		else: roots.append(c)
	for c in roots:
		if not (c is Node3D) or c == self: continue
		var box := _box(c)
		if box.size == Vector3.ZERO: continue
		if maxf(box.size.x, maxf(box.size.y, box.size.z)) > it.get("maxd", 8.0): continue
		var d: float = (box.get_center() - (it.at as Vector3)).length()
		if d > it.r or d >= bd: continue
		if it.hint != "" and not _sig(c).contains(it.hint): continue
		best = c; bd = d
	if best == null: return 0
	_act(best, it)
	return 1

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
	for k in _L.find_children("*", "Node3D", true, false):
		if not (k is GPUParticles3D or k is CPUParticles3D or k is OmniLight3D or k is SpotLight3D): continue
		if ((k as Node3D).global_position - (it.at as Vector3)).length() > it.r: continue
		_act(k as Node3D, it); n += 1
	return n

## panic leftovers (scatter pass): skycar models and the batched rubble / cone / luggage instances
func _chaos(it: Dictionary) -> int:
	var n := 0
	for k in _L.find_children("Chaos_*", "Node3D", true, false):
		if k is MultiMeshInstance3D:
			var mm := (k as MultiMeshInstance3D).multimesh
			for i in mm.instance_count:
				var tf := mm.get_instance_transform(i)
				if (k.global_transform * tf.origin - (it.at as Vector3)).length() > it.r: continue
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), tf.origin))
				n += 1
	for g in _L.get_children():
		if String(g.name).begins_with("Chaos_") and not (g is MultiMeshInstance3D):
			for c in g.get_children():
				if c is Node3D and (c as Node3D).visible and ((c as Node3D).global_position - (it.at as Vector3)).length() <= it.r:
					_hide(c as Node3D); n += 1
	return n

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
